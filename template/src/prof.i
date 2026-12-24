; prof.i - sampling profiler: CIA-B timer A (level 6) every PROF_PERIOD E-clock ticks
; (709379 Hz) while prof_on; each sample counts the interrupted PC into prof_hist (one
; longword per 4 bytes of code from prof_base = the start of the code section). Written as
; PROF.BIN by prof_save: "PROF", base, buckets, samples outside, then the counts;
; tools-py/prof.py PROF.BIN listing.lst -> time per routine (and per line).
; Not with the music (modplay.i uses the same timer).
        ifnd    PROF_PERIOD
PROF_PERIOD equ 71                      ; about 100 us
        endc
PROF_N  equ     65536/4                 ; 64 KB of code covered

prof_start:                             ; (OS dead: after takeover)
        lea     start,a0
        move.l  a0,prof_base
        move.l  vbr,a0
        move.l  $78(a0),prof_old6
        move.l  #prof_lev6,$78(a0)
        move.b  $bfde00,prof_ocra
        move.b  #$7f,$bfdd00            ; ICR: CIA-B sources off
        tst.b   $bfdd00
        move.b  #$10,$bfde00            ; CRA: stopped, continuous, load
        move.b  #PROF_PERIOD&255,$bfd400
        move.b  #PROF_PERIOD>>8,$bfd500
        move.b  #$81,$bfdd00            ; ICR: timer A
        move.b  #$11,$bfde00            ; start
        move.w  #$a000,$dff09a          ; INTENA: EXTER
        rts

prof_stop:
        move.w  #$2000,$dff09a
        move.b  #$7f,$bfdd00
        move.b  #0,$bfde00
        move.l  vbr,a0
        move.l  prof_old6,$78(a0)
        move.b  prof_ocra,d0
        and.b   #$fe,d0
        move.b  d0,$bfde00
        rts

prof_lev6:
        movem.l d0/a0,-(sp)
        tst.b   $bfdd00                 ; (read: acknowledged)
        tst.w   prof_on
        beq.s   .e
        move.l  8+2(sp),d0              ; the interrupted PC (frame: SR, PC)
        sub.l   prof_base,d0
        cmp.l   #PROF_N*4,d0
        bhs.s   .out
        and.w   #$fffc,d0
        lea     prof_hist,a0
        addq.l  #1,(a0,d0.l)
        bra.s   .e
.out:   addq.l  #1,prof_outn
.e:     move.w  #$2000,$dff09c
        move.w  #$2000,$dff09c
        movem.l (sp)+,d0/a0
        rte

prof_save:                              ; (OS alive)
        lea     prof_head,a1
        move.l  #"PROF",(a1)
        move.l  prof_base,4(a1)
        move.l  #PROF_N,8(a1)
        move.l  prof_outn,12(a1)
        lea     prof_fname(pc),a0
        move.l  #16+PROF_N*4,d0
        bra     write_file

prof_fname:     dc.b    "PROF.BIN",0
        even

        section vars,bss
prof_on:        ds.w    1
prof_ocra:      ds.w    1
prof_old6:      ds.l    1
prof_head:      ds.l    3
prof_outn:      ds.l    1
prof_hist:      ds.l    PROF_N
prof_base:      ds.l    1
        section text,code
