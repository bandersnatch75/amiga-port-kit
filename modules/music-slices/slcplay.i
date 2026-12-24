; slcplay.i - the music as slices of the original tracks (tools-py/slice_music.py: DATA/NAME.SLC,
; the K bars that stand for all the others and the order of the bars), played by Paula on
; channels 0 (left) and 1 (right), the same sound: each channel's audio interrupt (level 4)
; comes when it has taken its block (AUDxLC / AUDxLEN latched): the next bar is written then,
; Paula goes on to it at the end of this one with no gap and no CPU else. The song loops (the
; lead, before the first beat, once). The effects on channels 2 and 3 (slc_sfx_vbl).
;   mod_init    a0 = the file (in chip RAM) -> d0 = 0, or -1 if not a slice file
;   mod_start   the interrupt installed, the lead started
;   mod_stop    silence, the interrupt off and the system's back
;   slc_sfx_vbl (each VBL, the race) an effect asked for by sfx_play started: channels 2-3
;               off, its block, on at the next VBL, then a silent loop at the one after
;   slc_xload   (OS alive) a0 = the base file's name: NAMEX.SLC, the rest of the song, into
;               slc_xmem (fast RAM, racegame.i rg_alloc; 0: none, the plain A1200), unless there
; With it (mod_init: its copy of the base's header the same) the whole song is played: each
; bar once in its order, the base's slices where they are its, the others copied from fast
; RAM into one of two chip slots (slc_slots) when its turn is set (the interrupt: Paula
; reads it one bar later; the other slot playing meanwhile).
; (the names of modplay.i: the callers unchanged.)

SLC_HEAD equ    14                      ; "SLC1", period, slices, slice bytes, lead, bars
SLC_XMAX equ    2240*1024               ; (fast RAM) the largest NAMEX.SLC (RACE2X: 2185 KB)
SLC_SLOT equ    22*1024                 ; (chip RAM, two) a bar (120.2 BPM: 21992 bytes)

mod_init:
        movem.l d1/a0-a1,-(sp)
        moveq   #-1,d0
        cmp.l   #"SLC1",(a0)
        bne     .e
        move.w  4(a0),slc_per
        move.w  8(a0),d1
        lsr.w   #1,d1
        move.w  d1,slc_len              ; (words)
        move.w  10(a0),d1
        lsr.w   #1,d1
        move.w  d1,slc_lead_len
        move.w  12(a0),slc_nbars
        lea     SLC_HEAD(a0),a1
        move.l  a1,slc_seq
        add.w   12(a0),a1
        move.l  a1,slc_lead
        add.w   10(a0),a1
        move.l  a1,slc_data
        clr.l   mod_ticks
        move.w  #-1,slc_cbar
        clr.w   slc_full                ; the whole song: its NAMEX.SLC loaded, this one's
        move.l  slc_xmem,d1
        beq.s   .nx
        tst.w   slc_xok
        beq.s   .nx
        move.l  d1,a1
        cmp.l   #"SLX1",(a1)
        bne.s   .nx
        movem.l d2/a2,-(sp)
        lea     8(a1),a1
        move.l  a0,a2
        moveq   #SLC_HEAD/2-1,d2
.cm:    cmpm.w  (a1)+,(a2)+
        dbne    d2,.cm
        movem.l (sp)+,d2/a2
        bne.s   .nx
        move.l  slc_xmem,a1
        move.w  4(a1),slc_nbars
        move.w  6(a0),slc_k
        lea     8+SLC_HEAD(a1),a1
        move.l  a1,slc_xseq
        add.w   slc_nbars,a1
        add.w   slc_nbars,a1
        move.l  a1,slc_xdata
        move.w  #1,slc_full
.nx:    moveq   #0,d0
.e:     movem.l (sp)+,d1/a0-a1
        rts

mod_start:
        movem.l d0/a0-a1,-(sp)
        lea     CUSTOM,a1
        move.w  #$000f,DMACON(a1)       ; (all four off: the effects' too)
        move.w  #$0780,INTENA(a1)
        move.w  #$0780,INTREQ(a1)
        move.l  vbr,a0
        move.l  $70(a0),slc_old_lev4
        move.l  #slc_lev4,$70(a0)
        lea     $a0(a1),a0              ; channels 0, 1: the lead (or the first bar)
        bsr.s   .ch
        lea     $b0(a1),a0
        bsr.s   .ch
        lea     $c0(a1),a0              ; channels 2, 3 (the effects): silent
        bsr.s   .q
        lea     $d0(a1),a0
        bsr.s   .q
        clr.w   slc_next                ; (channel 0's next bar, channel 1's)
        clr.w   slc_next+2
        tst.w   slc_lead_len
        bne.s   .l
        move.w  #1,slc_next             ; (no lead: bar 0 given, 1 next)
        move.w  #1,slc_next+2
.l:     clr.w   sfx_state
        move.w  #$8180,INTENA(a1)       ; AUD0, AUD1
        move.w  #$8003,DMACON(a1)       ; channels 0, 1 on together
        movem.l (sp)+,d0/a0-a1
        rts
.ch:    move.w  slc_per,6(a0)
        move.w  #64,8(a0)
        tst.w   slc_lead_len
        beq.s   .b0
        move.l  slc_lead,(a0)
        move.w  slc_lead_len,4(a0)
        rts
.b0:    moveq   #0,d0                   ; bar 0's slice
        bsr     slc_block
        move.l  d0,(a0)
        move.w  slc_len,4(a0)
        rts
.q:     move.l  #slc_silence,(a0)
        move.w  #1,4(a0)
        move.w  #124,6(a0)
        clr.w   8(a0)
        rts

mod_stop:
        movem.l d0/a0,-(sp)
        move.w  #$0780,CUSTOM+INTENA
        move.w  #$000f,CUSTOM+DMACON
        move.w  #$0780,CUSTOM+INTREQ
        lea     $dff0a8,a0
        moveq   #4-1,d0
.v:     clr.w   (a0)
        lea     16(a0),a0
        dbf     d0,.v
        move.l  vbr,a0
        move.l  slc_old_lev4,$70(a0)
        movem.l (sp)+,d0/a0
        rts

; d0.w = a bar (0 .. bars - 1) -> d0.l = its slice's address
slc_block:
        tst.w   slc_full
        bne.s   slc_xblock
        movem.l d1/a0,-(sp)
        move.l  slc_seq,a0
        moveq   #0,d1
        move.b  (a0,d0.w),d1            ; its slice
        mulu    slc_len,d1
        add.l   d1,d1
        add.l   slc_data,d1
        move.l  d1,d0
        movem.l (sp)+,d1/a0
        rts

; (the whole song) the same: a base slice, or the extra one copied into the next chip slot
; (once a bar: both channels ask for it)
slc_xblock:
        cmp.w   slc_cbar,d0
        bne.s   .new
        move.l  slc_caddr,d0
        rts
.new:   movem.l d1-d2/a0-a1,-(sp)
        move.w  d0,slc_cbar
        move.l  slc_xseq,a0
        moveq   #0,d1
        move.w  (a0,d0.w*2),d1
        sub.w   slc_k,d1
        bcc.s   .x
        add.w   slc_k,d1                ; a base slice
        mulu    slc_len,d1
        add.l   d1,d1
        add.l   slc_data,d1
        move.l  d1,d0
        bra.s   .e
.x:     addq.l  #1,slc_ncopy
        mulu    slc_len,d1              ; an extra one: into the next slot
        add.l   d1,d1
        move.l  slc_xdata,a0
        add.l   d1,a0
        eor.w   #4,slc_slot
        move.w  slc_slot,d1
        lea     slc_slots,a1
        move.l  (a1,d1.w),a1
        move.l  a1,d0
        move.w  slc_len,d2              ; (words: longwords, then the odd word)
        lsr.w   #1,d2
        bcc.s   .ev
        move.w  (a0)+,(a1)+
.ev:    subq.w  #1,d2
        bmi.s   .e
.cp:    move.l  (a0)+,(a1)+
        dbra    d2,.cp
.e:     move.l  d0,slc_caddr
        movem.l (sp)+,d1-d2/a0-a1
        rts
; (OS alive) a0 = "DATA/NAME.SLC": DATA/NAMEX.SLC into slc_xmem, unless there (slc_xname)
slc_xload:
        movem.l d0-d1/a0-a2,-(sp)
        tst.l   slc_xmem
        beq.s   .e
        lea     slc_xbuf,a1             ; its name: "X" before the dot
        moveq   #24-3,d1
.n:     move.b  (a0)+,d0
        cmp.b   #".",d0
        bne.s   .n1
        move.b  #"X",(a1)+
.n1:    move.b  d0,(a1)+
        beq.s   .cmp
        dbra    d1,.n
        bra.s   .e                      ; (too long: none)
.cmp:   lea     slc_xbuf,a0             ; there already?
        lea     slc_xname,a1
        tst.w   slc_xok
        beq.s   .ld
.c:     move.b  (a0)+,d0
        cmp.b   (a1)+,d0
        bne.s   .ld
        tst.b   d0
        bne.s   .c
        bra.s   .e
.ld:    clr.w   slc_xok
        lea     slc_xbuf,a0
        move.l  slc_xmem,a1
        move.l  #SLC_XMAX,d0
        bsr     read_file
        cmp.l   #8+SLC_HEAD,d0
        blt.s   .e
        lea     slc_xbuf,a0
        lea     slc_xname,a1
.cp:    move.b  (a0)+,(a1)+
        bne.s   .cp
        move.w  #1,slc_xok
.e:     movem.l (sp)+,d0-d1/a0-a2
        rts

slc_lev4:
        movem.l d0-d2/a0-a1,-(sp)
        lea     CUSTOM,a1
        move.w  INTREQR(a1),d1
        and.w   INTENAR(a1),d1
        btst    #7,d1                   ; channel 0 took its block: its next one
        beq.s   .c1
        lea     $a0(a1),a0
        lea     slc_next,a1
        bsr.s   .next
        lea     CUSTOM,a1
        move.w  #$0080,INTREQ(a1)
        move.w  #$0080,INTREQ(a1)
        addq.l  #1,mod_ticks            ; (bars started: the checks)
.c1:    btst    #8,d1
        beq.s   .e
        lea     $b0(a1),a0
        lea     slc_next+2,a1
        bsr.s   .next
        lea     CUSTOM,a1
        move.w  #$0100,INTREQ(a1)
        move.w  #$0100,INTREQ(a1)
.e:     movem.l (sp)+,d0-d2/a0-a1
        rte
.next:  move.w  (a1),d0                 ; bar d0 -> the channel a0's registers; then d0 + 1
        move.w  d0,d2                   ;  (after the last: bar 0 again)
        addq.w  #1,d2
        cmp.w   slc_nbars,d2
        blo.s   .n1
        moveq   #0,d2
.n1:    move.w  d2,(a1)
        bsr     slc_block
        move.l  d0,(a0)
        move.w  slc_len,4(a0)
        rts

        section vars,bss
mod_ticks:      ds.l    1               ; (slc_lev4) bars started on channel 0
slc_per:        ds.w    1
slc_len:        ds.w    1               ; a slice's words
slc_lead_len:   ds.w    1               ; the lead's words (0: none)
slc_nbars:      ds.w    1
slc_seq:        ds.l    1               ; the bars' slice numbers (bytes)
slc_lead:       ds.l    1
slc_data:       ds.l    1               ; the slices
slc_next:       ds.w    2               ; each channel's next bar
slc_old_lev4:   ds.l    1
slc_xmem:       ds.l    1               ; (rg_alloc, fast RAM) the NAMEX.SLC loaded; 0: none
slc_slots:      ds.l    2               ; (rg_alloc, chip RAM) SLC_SLOT each
slc_xok:        ds.w    1               ; it holds slc_xname
slc_full:       ds.w    1               ; (mod_init) the whole song played
slc_k:          ds.w    1               ; the base's slices
slc_xseq:       ds.l    1               ; the song's bars: a word each
slc_xdata:      ds.l    1               ; the extra slices
slc_cbar:       ds.w    1               ; the bar last given, its block
slc_caddr:      ds.l    1
slc_slot:       ds.w    1               ; the slot last filled (0, 4)
slc_ncopy:      ds.l    1               ; (the tests) bars copied into the slots
slc_xname:      ds.b    24
slc_xbuf:       ds.b    24
sfx_addr:       ds.l    1               ; (sfx_play) the effect to start (chip RAM)
sfx_len:        ds.w    1               ;  its length in words
sfx_per:        ds.w    1
sfx_vol:        ds.w    1
sfx_state:      ds.w    1               ; 1: to start, 2: to turn on, 3: to loop on silence
sfx_starts:     ds.w    1               ; effects started
        section chipdata,data_c
slc_silence:    dc.w    0
        section text,code

; (each VBL, the race) the effect asked for (sfx_state 1, sfx_play): channels 2 and 3 off and
; given its block; at the next VBL on (they restart from it); at the one after, a silent loop
; written (taken at its end: played once)
slc_sfx_vbl:
        move.w  sfx_state,d0
        beq     .e
        movem.l d1/a0-a1,-(sp)
        lea     CUSTOM,a1
        subq.w  #2,d0
        bmi.s   .s1
        beq.s   .s2
        lea     $c0(a1),a0              ; 3: the silent loop
        move.l  #slc_silence,(a0)
        move.w  #1,4(a0)
        move.l  #slc_silence,$10(a0)
        move.w  #1,$14(a0)
        clr.w   sfx_state
        bra.s   .d
.s2:    move.w  #$800c,DMACON(a1)       ; 2: on
        move.w  #3,sfx_state
        bra.s   .d
.s1:    move.w  #$000c,DMACON(a1)       ; 1: off, its block
        lea     $c0(a1),a0
        moveq   #2-1,d1
.c:     move.l  sfx_addr,(a0)
        move.w  sfx_len,4(a0)
        move.w  sfx_per,6(a0)
        move.w  sfx_vol,8(a0)
        lea     $10(a0),a0
        dbra    d1,.c
        move.w  #2,sfx_state
        addq.w  #1,sfx_starts
.d:     movem.l (sp)+,d1/a0-a1
.e:     rts
