; modplay.i - our tracker module player (ProTracker "M.K.", 4 channels), the effects our
; modules use (tools-py/modlib.py). Mirrors tools-py/modref.py tick by tick: change both
; together (check: MODTEST + tools-py/check_mod.py).
;
; mod_init: a0 = module (in chip RAM: Paula reads the samples there). mod_tick: one tick (the
; CIA-B timer's interrupt calls it, mod_start / mod_stop; tests call it directly).
; MOD_NOHW = 1 (set before the include): no Paula writes (the log test).
; MOD_SFX = 1: a sound effect borrows channel sfx_ch (arace.i sfx_play: sfx_addr, sfx_len,
; sfx_per, sfx_vol, then sfx_new): started here with the music's own starts (the same DMA
; waits), the music's writes to that channel skipped while sfx_on (the caller clears it when
; the effect is over: the channel back to the music at its next note). The music's state is
; untouched (modref.py, the log test: the same).

CH_SAMPLE       equ 0           ; w instrument 1..31, 0 none
CH_PERIOD       equ 2           ; w base period
CH_OUT          equ 4           ; w period written this tick
CH_VOL          equ 6           ; w
CH_TARGET       equ 8           ; w tone portamento target
CH_PORTA        equ 10          ; w its speed
CH_VIBSPD       equ 12
CH_VIBDEP       equ 14
CH_VIBPOS       equ 16
CH_OFFMEM       equ 18          ; w sample offset memory (9xx)
CH_EFF          equ 20
CH_PARAM        equ 22
CH_DELAYPER     equ 24          ; w EDx: the delayed note's period, 0 none
CH_DELAYTICK    equ 26
CH_CUT          equ 28          ; w ECx: the tick, -1 none
CH_TRIG         equ 30          ; w a DMA start this tick
CH_TOFF         equ 32          ; l its offset in the sample
CH_TLEN         equ 36          ; l its length (bytes)
CH_HW           equ 40          ; l Paula registers of the channel
CH_DMABIT       equ 44          ; w
CH_SIZE         equ 48

SMP_START       equ 0           ; l address
SMP_LEN         equ 4           ; l bytes
SMP_LS          equ 8           ; l loop start address
SMP_LL          equ 12          ; w loop length (words), 1 = no loop
SMP_VOL         equ 14          ; w
SMP_SIZE        equ 16

        ifnd    MOD_NOHW
MOD_NOHW        equ 0
        endc

mod_init:
        movem.l d2-d4/a2-a3,-(sp)
        lea     mod_samples+SMP_SIZE,a1
        lea     20(a0),a2               ; sample headers
        moveq   #0,d0
        move.b  950(a0),d0
        move.w  d0,mod_nord
        lea     952(a0),a3
        move.l  a3,mod_order
        moveq   #0,d1                   ; patterns: the highest of the 128 orders + 1
        moveq   #128-1,d2
.ord:   cmp.b   (a3)+,d1
        bhs.s   .ordn
        move.b  -1(a3),d1
.ordn:  dbf     d2,.ord
        addq.w  #1,d1
        lea     1084(a0),a3
        move.l  a3,mod_patterns
        mulu.w  #1024,d1
        add.l   d1,a3                   ; first sample's data
        moveq   #31-1,d4
.smp:   moveq   #0,d0
        move.w  22(a2),d0
        add.l   d0,d0                   ; length in bytes
        move.l  a3,SMP_START(a1)
        move.l  d0,SMP_LEN(a1)
        moveq   #0,d1
        move.b  25(a2),d1
        move.w  d1,SMP_VOL(a1)
        moveq   #0,d1
        move.w  26(a2),d1
        add.l   d1,d1
        add.l   a3,d1
        move.l  d1,SMP_LS(a1)
        move.w  28(a2),d1
        bne.s   .ll
        moveq   #1,d1
.ll:    move.w  d1,SMP_LL(a1)
        add.l   d0,a3
        lea     30(a2),a2
        lea     SMP_SIZE(a1),a1
        dbf     d4,.smp
        ; channels
        lea     mod_chans,a1
        move.w  #4*CH_SIZE/2-1,d0
.clr:   clr.w   (a1)+
        dbf     d0,.clr
        lea     mod_chans,a1
        move.l  #$dff0a0,d1
        moveq   #1,d2
        moveq   #4-1,d0
.ch:    move.l  d1,CH_HW(a1)
        move.w  d2,CH_DMABIT(a1)
        move.w  #-1,CH_CUT(a1)
        add.l   #16,d1
        add.w   d2,d2
        lea     CH_SIZE(a1),a1
        dbf     d0,.ch
        move.w  #6,mod_speed
        move.w  #125,mod_bpm
        clr.w   mod_pos
        clr.w   mod_row
        clr.w   mod_tickn
        move.w  #-1,mod_nextpos
        clr.w   mod_nextrow
        movem.l (sp)+,d2-d4/a2-a3
        rts

; ---- one tick
mod_tick:
        movem.l d2-d7/a2-a4,-(sp)
        lea     mod_chans,a4
        moveq   #4-1,d7
.clrt:  clr.w   CH_TRIG(a4)
        lea     CH_SIZE(a4),a4
        dbf     d7,.clrt
        tst.w   mod_tickn
        bne.s   .fx
        bsr     mod_row_start
.fx:    bsr     mod_effects
        if      MOD_NOHW=0
        bsr     mod_paula
        endc
        ; next tick, row, position
        addq.w  #1,mod_tickn
        move.w  mod_tickn,d0
        cmp.w   mod_speed,d0
        blo.s   .out
        clr.w   mod_tickn
        move.w  mod_nextpos,d0
        bmi.s   .norm
        move.w  d0,mod_pos
        move.w  mod_nextrow,mod_row
        move.w  #-1,mod_nextpos
        clr.w   mod_nextrow
        bra.s   .wrap
.norm:  addq.w  #1,mod_row
        cmp.w   #64,mod_row
        blo.s   .wrap
        clr.w   mod_row
        addq.w  #1,mod_pos
.wrap:  move.w  mod_pos,d0
        cmp.w   mod_nord,d0
        blo.s   .out
        clr.w   mod_pos
.out:   movem.l (sp)+,d2-d7/a2-a4
        rts

; ---- the row: notes, instruments, effects of tick 0
mod_row_start:
        move.l  mod_order,a0
        move.w  mod_pos,d0
        moveq   #0,d1
        move.b  (a0,d0.w),d1
        lsl.l   #8,d1
        lsl.l   #2,d1                   ; x 1024
        move.l  mod_patterns,a2
        add.l   d1,a2
        move.w  mod_row,d0
        lsl.w   #4,d0
        add.w   d0,a2                   ; the row: 4 x 4 bytes
        lea     mod_chans,a4
        moveq   #4-1,d7
.chan:  moveq   #0,d2
        move.w  (a2),d2
        and.w   #$0fff,d2               ; period
        moveq   #0,d3
        move.b  (a2),d3
        and.b   #$f0,d3
        move.b  2(a2),d0
        lsr.b   #4,d0
        or.b    d0,d3                   ; instrument
        moveq   #0,d4
        move.b  2(a2),d4
        and.b   #$0f,d4                 ; effect
        moveq   #0,d5
        move.b  3(a2),d5                ; parameter
        move.w  d4,CH_EFF(a4)
        move.w  d5,CH_PARAM(a4)
        clr.w   CH_DELAYPER(a4)
        move.w  #-1,CH_CUT(a4)
        tst.w   d3
        beq.s   .noinst
        move.w  d3,CH_SAMPLE(a4)
        lsl.w   #4,d3
        lea     mod_samples,a0
        move.w  SMP_VOL(a0,d3.w),CH_VOL(a4)
.noinst:
        tst.w   d2
        beq.s   .nonote
        cmp.w   #3,d4
        bne.s   .n1
        move.w  d2,CH_TARGET(a4)
        bra.s   .nonote
.n1:    cmp.w   #$e,d4
        bne.s   .n2
        move.w  d5,d0
        and.w   #$f0,d0
        cmp.w   #$d0,d0
        bne.s   .n2
        move.w  d5,d0
        and.w   #15,d0
        beq.s   .n2
        move.w  d2,CH_DELAYPER(a4)
        move.w  d0,CH_DELAYTICK(a4)
        bra.s   .nonote
.n2:    move.w  d2,d0
        bsr     mod_trigger
.nonote:
        cmp.w   #3,d4
        bne.s   .e4
        tst.w   d5
        beq     .next
        move.w  d5,CH_PORTA(a4)
        bra     .next
.e4:    cmp.w   #4,d4
        bne.s   .ec
        move.w  d5,d0
        lsr.w   #4,d0
        beq.s   .e4b
        move.w  d0,CH_VIBSPD(a4)
.e4b:   move.w  d5,d0
        and.w   #15,d0
        beq     .next
        move.w  d0,CH_VIBDEP(a4)
        bra     .next
.ec:    cmp.w   #$c,d4
        bne.s   .eb
        cmp.w   #64,d5
        bls.s   .ec1
        moveq   #64,d5
.ec1:   move.w  d5,CH_VOL(a4)
        bra     .next
.eb:    cmp.w   #$b,d4
        bne.s   .ed
        move.w  d5,mod_nextpos
        clr.w   mod_nextrow
        bra     .next
.ed:    cmp.w   #$d,d4
        bne.s   .ef
        tst.w   mod_nextpos
        bpl.s   .ed1
        move.w  mod_pos,d0
        addq.w  #1,d0
        move.w  d0,mod_nextpos
.ed1:   move.w  d5,d0
        lsr.w   #4,d0
        mulu.w  #10,d0
        move.w  d5,d1
        and.w   #15,d1
        add.w   d1,d0
        move.w  d0,mod_nextrow
        bra     .next
.ef:    cmp.w   #$f,d4
        bne.s   .ee
        tst.w   d5
        beq     .next
        cmp.w   #32,d5
        bhs.s   .bpm
        move.w  d5,mod_speed
        bra     .next
.bpm:   move.w  d5,mod_bpm
        bsr     mod_set_timer
        bra     .next
.ee:    cmp.w   #$e,d4
        bne     .next
        move.w  d5,d0
        and.w   #$f0,d0
        cmp.w   #$c0,d0
        bne     .next
        move.w  d5,d0
        and.w   #15,d0
        move.w  d0,CH_CUT(a4)
.next:  addq.l  #4,a2
        lea     CH_SIZE(a4),a4
        dbf     d7,.chan
        rts

; ---- a note starts: d0 = period, a4 = channel
mod_trigger:
        move.w  d0,CH_PERIOD(a4)
        clr.w   CH_VIBPOS(a4)
        move.w  CH_SAMPLE(a4),d0
        beq.s   .out
        lsl.w   #4,d0
        lea     mod_samples,a0
        add.w   d0,a0
        move.l  SMP_LEN(a0),d1
        beq.s   .out
        moveq   #0,d0                   ; offset
        cmp.w   #9,CH_EFF(a4)
        bne.s   .go
        move.w  CH_PARAM(a4),d0
        beq.s   .mem
        move.w  d0,CH_OFFMEM(a4)
.mem:   moveq   #0,d0
        move.w  CH_OFFMEM(a4),d0
        lsl.l   #8,d0
        cmp.l   d1,d0
        bls.s   .go
        move.l  d1,d0
.go:    move.l  d0,CH_TOFF(a4)
        sub.l   d0,d1
        move.l  d1,CH_TLEN(a4)
        move.w  #1,CH_TRIG(a4)
.out:   rts

; ---- the effects of each tick (cut, delay; from tick 1: arpeggio, slides, vibrato, volume)
mod_effects:
        lea     mod_chans,a4
        moveq   #4-1,d7
        move.w  mod_tickn,d6
.chan:  move.w  CH_PERIOD(a4),CH_OUT(a4)
        move.w  CH_EFF(a4),d4
        move.w  CH_PARAM(a4),d5
        cmp.w   CH_CUT(a4),d6
        bne.s   .nocut
        clr.w   CH_VOL(a4)
.nocut: tst.w   CH_DELAYPER(a4)
        beq.s   .nodel
        cmp.w   CH_DELAYTICK(a4),d6
        bne.s   .nodel
        move.w  CH_DELAYPER(a4),d0
        bsr     mod_trigger
        clr.w   CH_DELAYPER(a4)
        move.w  CH_PERIOD(a4),CH_OUT(a4)
.nodel: tst.w   d6
        beq     .next
        tst.w   d4
        bne.s   .f1
        tst.w   d5                      ; 0xy arpeggio
        beq     .next
        moveq   #0,d0
        move.w  d6,d0
        divu.w  #3,d0
        swap    d0                      ; tick % 3
        tst.w   d0
        beq     .next
        move.w  d5,d1
        lsr.w   #4,d1
        cmp.w   #1,d0
        beq.s   .a1
        move.w  d5,d1
        and.w   #15,d1
.a1:    lea     mod_periods(pc),a0      ; the base period's index
        move.w  CH_PERIOD(a4),d2
        moveq   #0,d3
.af:    cmp.w   (a0,d3.w*2),d2
        beq.s   .afound
        addq.w  #1,d3
        cmp.w   #36,d3
        blo.s   .af
        bra     .next
.afound:
        add.w   d1,d3
        cmp.w   #35,d3
        bls.s   .a2
        moveq   #35,d3
.a2:    move.w  (a0,d3.w*2),CH_OUT(a4)
        bra     .next
.f1:    cmp.w   #1,d4
        bne.s   .f2
        move.w  CH_PERIOD(a4),d0
        sub.w   d5,d0
        cmp.w   #113,d0
        bge.s   .f1b
        moveq   #113,d0
.f1b:   move.w  d0,CH_PERIOD(a4)
        move.w  d0,CH_OUT(a4)
        bra     .next
.f2:    cmp.w   #2,d4
        bne.s   .f3
        move.w  CH_PERIOD(a4),d0
        add.w   d5,d0
        cmp.w   #856,d0
        ble.s   .f2b
        move.w  #856,d0
.f2b:   move.w  d0,CH_PERIOD(a4)
        move.w  d0,CH_OUT(a4)
        bra     .next
.f3:    cmp.w   #3,d4
        bne.s   .f4
        move.w  CH_TARGET(a4),d1
        beq     .next
        move.w  CH_PERIOD(a4),d0
        cmp.w   d1,d0
        bge.s   .f3dn
        add.w   CH_PORTA(a4),d0
        cmp.w   d1,d0
        ble.s   .f3s
        move.w  d1,d0
        bra.s   .f3s
.f3dn:  sub.w   CH_PORTA(a4),d0
        cmp.w   d1,d0
        bge.s   .f3s
        move.w  d1,d0
.f3s:   move.w  d0,CH_PERIOD(a4)
        move.w  d0,CH_OUT(a4)
        bra     .next
.f4:    cmp.w   #4,d4
        bne.s   .fa
        move.w  CH_VIBPOS(a4),d1
        move.w  d1,d2
        and.w   #31,d2
        lea     mod_sine(pc),a0
        moveq   #0,d0
        move.b  (a0,d2.w),d0
        mulu.w  CH_VIBDEP(a4),d0
        lsr.w   #7,d0
        btst    #5,d1
        beq.s   .f4p
        neg.w   d0
.f4p:   add.w   CH_PERIOD(a4),d0
        move.w  d0,CH_OUT(a4)
        add.w   CH_VIBSPD(a4),d1
        and.w   #63,d1
        move.w  d1,CH_VIBPOS(a4)
        bra     .next
.fa:    cmp.w   #$a,d4
        bne     .next
        move.w  CH_VOL(a4),d0
        move.w  d5,d1
        lsr.w   #4,d1
        beq.s   .fadn
        add.w   d1,d0
        cmp.w   #64,d0
        bls.s   .fas
        moveq   #64,d0
        bra.s   .fas
.fadn:  move.w  d5,d1
        and.w   #15,d1
        sub.w   d1,d0
        bpl.s   .fas
        moveq   #0,d0
.fas:   move.w  d0,CH_VOL(a4)
.next:  lea     CH_SIZE(a4),a4
        dbf     d7,.chan
        rts

; ---- Paula: the notes started (DMA off, start and length, DMA on, then the loop), the
; periods and volumes of all
mod_paula:
        lea     $dff000,a3
        lea     mod_chans,a4
        moveq   #0,d5                   ; d5 = DMA bit of the channel lent to an effect
        ifd     MOD_SFX
        move.w  sfx_on,d0
        or.w    sfx_new,d0
        beq.s   .nsf
        move.w  sfx_ch,d0
        bset    d0,d5
.nsf:
        endc
        moveq   #0,d6                   ; DMA bits of the starts
        moveq   #4-1,d7
.off:   tst.w   CH_TRIG(a4)
        beq.s   .offn
        or.w    CH_DMABIT(a4),d6
.offn:  lea     CH_SIZE(a4),a4
        dbf     d7,.off
        move.w  d5,d0                   ; (not the lent channel's, but the effect's start)
        not.w   d0
        and.w   d0,d6
        ifd     MOD_SFX
        tst.w   sfx_new
        beq.s   .nsn
        or.w    d5,d6
.nsn:
        endc
        move.w  d6,$96(a3)              ; DMA off for them
        lea     mod_chans,a4
        lea     mod_samples,a2
        moveq   #4-1,d7
.set:   move.l  CH_HW(a4),a0
        move.w  CH_DMABIT(a4),d0
        and.w   d5,d0
        bne.s   .setn                   ; (lent to an effect)
        tst.w   CH_TRIG(a4)
        beq.s   .sets
        move.w  CH_SAMPLE(a4),d0
        lsl.w   #4,d0
        move.l  SMP_START(a2,d0.w),d1
        add.l   CH_TOFF(a4),d1
        move.l  d1,(a0)                 ; AUDxLC
        move.l  CH_TLEN(a4),d1
        lsr.l   #1,d1
        bne.s   .len
        moveq   #1,d1
.len:   move.w  d1,4(a0)                ; AUDxLEN
.sets:  move.w  CH_OUT(a4),6(a0)        ; AUDxPER
        move.w  CH_VOL(a4),8(a0)        ; AUDxVOL
.setn:  lea     CH_SIZE(a4),a4
        dbf     d7,.set
        ifd     MOD_SFX
        tst.w   sfx_new                 ; the effect's start
        beq.s   .nse
        move.w  sfx_ch,d0
        lsl.w   #4,d0
        lea     $a0(a3,d0.w),a0
        move.l  sfx_addr,(a0)
        move.w  sfx_len,4(a0)
        move.w  sfx_per,6(a0)
        move.w  sfx_vol,8(a0)
.nse:
        endc
        tst.w   d6
        beq     .out
        ; Paula takes the new start once the DMA has seen it off: wait 5 raster lines
        moveq   #5-1,d1
.w:     move.b  6(a3),d0
.w1:    cmp.b   6(a3),d0
        beq.s   .w1
        dbf     d1,.w
        or.w    #$8000,d6
        move.w  d6,$96(a3)              ; DMA on
        moveq   #5-1,d1
.w2:    move.b  6(a3),d0
.w3:    cmp.b   6(a3),d0
        beq.s   .w3
        dbf     d1,.w2
        ; the loop (or the silent word) for when the first pass ends
        lea     mod_chans,a4
        moveq   #4-1,d7
.loop:  move.w  CH_DMABIT(a4),d0
        and.w   d5,d0
        bne.s   .loopn
        tst.w   CH_TRIG(a4)
        beq.s   .loopn
        move.l  CH_HW(a4),a0
        move.w  CH_SAMPLE(a4),d0
        lsl.w   #4,d0
        move.w  SMP_LL(a2,d0.w),d1
        cmp.w   #1,d1
        bne.s   .lp
        move.l  #mod_silence,(a0)
        move.w  #1,4(a0)
        bra.s   .loopn
.lp:    move.l  SMP_LS(a2,d0.w),(a0)
        move.w  d1,4(a0)
.loopn: lea     CH_SIZE(a4),a4
        dbf     d7,.loop
        ifd     MOD_SFX
        tst.w   sfx_new                 ; the effect: silence once played
        beq.s   .out
        move.w  sfx_ch,d0
        lsl.w   #4,d0
        lea     $a0(a3,d0.w),a0
        move.l  #mod_silence,(a0)
        move.w  #1,4(a0)
        clr.w   sfx_new
        move.w  #1,sfx_on
        addq.w  #1,sfx_starts           ; (the checks)
        endc
.out:   rts

; ---- CIA-B timer A: the tick rate of the tempo (1773447 / BPM E-clock periods)
mod_set_timer:
        if      MOD_NOHW=0
        move.l  #1773447,d0
        divu.w  mod_bpm,d0
        move.b  d0,$bfd400              ; TALO
        lsr.w   #8,d0
        move.b  d0,$bfd500              ; TAHI
        endc
        rts

; start: the timer running, its interrupt (level 6) calling mod_tick; audio DMA on
mod_start:
        move.l  vbr,a0
        move.l  $78(a0),mod_old_lev6
        move.l  #mod_lev6,$78(a0)
        move.b  $bfde00,mod_old_cra
        move.b  #$7f,$bfdd00            ; ICR: all CIA-B sources off
        tst.b   $bfdd00
        move.b  #$10,$bfde00            ; CRA: stopped, continuous, load
        bsr     mod_set_timer
        move.b  #$81,$bfdd00            ; ICR: timer A on
        move.b  #$11,$bfde00            ; CRA: start, load
        move.w  #$a000,$dff09a          ; INTENA: EXTER (level 6)
        rts

mod_stop:
        move.w  #$2000,$dff09a
        move.b  #$7f,$bfdd00
        move.b  #0,$bfde00
        move.w  #$000f,$dff096          ; audio DMA off
        lea     $dff0a8,a0
        moveq   #4-1,d0
.v:     clr.w   (a0)
        lea     16(a0),a0
        dbf     d0,.v
        move.l  vbr,a0
        move.l  mod_old_lev6,$78(a0)
        move.b  mod_old_cra,d0
        and.b   #$fe,d0                 ; the OS restarts its own timers
        move.b  d0,$bfde00
        rts

mod_lev6:
        movem.l d0-d1/a0-a1,-(sp)
        move.b  $bfdd00,d0              ; CIA-B ICR (read clears it)
        btst    #0,d0
        beq.s   .ack
        movem.l (sp)+,d0-d1/a0-a1
        movem.l d0-d7/a0-a6,-(sp)
        bsr     mod_tick
        addq.l  #1,mod_ticks            ; (ticks played: the checks)
        movem.l (sp)+,d0-d7/a0-a6
        move.w  #$2000,$dff09c
        move.w  #$2000,$dff09c
        rte
.ack:   move.w  #$2000,$dff09c
        move.w  #$2000,$dff09c
        movem.l (sp)+,d0-d1/a0-a1
        rte

mod_periods:
        dc.w    856,808,762,720,678,640,604,570,538,508,480,453
        dc.w    428,404,381,360,339,320,302,285,269,254,240,226
        dc.w    214,202,190,180,170,160,151,143,135,127,120,113
mod_sine:
        dc.b    0,24,49,74,97,120,141,161,180,197,212,224,235,244,250,253
        dc.b    255,253,250,244,235,224,212,197,180,161,141,120,97,74,49,24

        section modvars,bss
mod_ticks:      ds.l    1               ; (mod_lev6) ticks played
        ifd     MOD_SFX
sfx_addr:       ds.l    1               ; the effect to start (chip RAM)
sfx_len:        ds.w    1               ;  its length in words
sfx_per:        ds.w    1
sfx_vol:        ds.w    1
sfx_ch:         ds.w    1               ; the channel lent to the effects
sfx_new:        ds.w    1               ; 1: to start at the next tick
sfx_on:         ds.w    1               ; 1: playing (the music's writes skipped)
sfx_starts:     ds.w    1               ; effects started
        endc
mod_samples:    ds.b    32*SMP_SIZE
mod_chans:      ds.b    4*CH_SIZE
mod_order:      ds.l    1
mod_patterns:   ds.l    1
mod_old_lev6:   ds.l    1
mod_nord:       ds.w    1
mod_speed:      ds.w    1
mod_bpm:        ds.w    1
mod_pos:        ds.w    1
mod_row:        ds.w    1
mod_tickn:      ds.w    1
mod_nextpos:    ds.w    1
mod_nextrow:    ds.w    1
mod_old_cra:    ds.b    1
        even

        section modchip,bss_c
mod_silence:    ds.w    2

        section text,code
