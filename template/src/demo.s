; DEMO - the model of a program of the port (amiga-port-kit): read it before writing the
; game's loop. A gradient and a square moved by the joystick (port 2) or the arrows; fire or
; Space changes the square's colour; Esc quits.
;   - prepare (OS alive): memory through alloc (given back by free_all at the end), the
;     palette, the copper lists; finish (OS alive): the files of the checks.
;   - logic at 50 Hz (`tick`, one per VBL counted by amiga.i's level 3), however long a frame
;     takes to draw: speeds never depend on the machine;
;   - drawing into a chunky buffer (fast RAM if any), turned into planes by c2p_box into the
;     hidden screen, shown at the next VBL (its copper list), double buffered.
; AUTOTEST=n: the square moves by itself, the program quits after n VBLs and writes RESULT.TXT
; and SHOT.BIN (scripts/uae.sh DEMOCHK a1200; tools-py/shot.py emu/hd/SHOT.BIN out.png).

SCR_W   equ     320
SCR_H   equ     200
SCR_BPR equ     SCR_W/8                 ; a plane's row
SCR_LINE equ    8*SCR_BPR               ; interleaved: a row's 8 planes one after the other
SCR_SIZE equ    SCR_LINE*SCR_H
SQ      equ     32                      ; the square's side

        include "amiga.i"
        include "c2pbox.i"
        include "input.i"
        include "text.i"
        include "shot.i"

prepare:
        move.l  #SCR_SIZE,d0            ; the two screens (chip RAM, 8-byte aligned: FMODE 3)
        move.l  #MEMF_CHIP|MEMF_CLEAR,d1
        bsr     alloc
        move.l  d0,screens
        beq     .nomem
        move.l  #SCR_SIZE,d0
        move.l  #MEMF_CHIP|MEMF_CLEAR,d1
        bsr     alloc
        move.l  d0,screens+4
        beq     .nomem
        move.l  #SCR_W*SCR_H,d0         ; the chunky buffer: any memory (fast RAM first)
        moveq   #MEMF_ANY,d1
        bsr     alloc
        move.l  d0,chunky
        beq     .nomem
        bsr     make_palette
        lea     copper1,a0              ; a copper list per screen
        move.l  screens,d0
        bsr     make_copper
        lea     copper2,a0
        move.l  screens+4,d0
        bsr     make_copper
        move.w  #(SCR_W-SQ)/2,sq_x
        move.w  #(SCR_H-SQ)/2,sq_y
        move.w  #255,sq_col
        moveq   #0,d0
        rts
.nomem: lea     msg_nomem(pc),a0
        bsr     print
        moveq   #-1,d0
        rts

; palette: a gradient (0..254: blue -> violet -> orange), 255 white
make_palette:
        lea     palette,a0
        moveq   #0,d0
.p:     move.b  d0,(a0)+                ; R
        move.w  d0,d1
        lsr.w   #2,d1
        move.b  d1,(a0)+                ; G
        move.b  d0,d1
        not.b   d1
        move.b  d1,(a0)+                ; B
        addq.w  #1,d0
        cmp.w   #255,d0
        blo.s   .p
        move.b  #255,(a0)+
        move.b  #255,(a0)+
        move.b  #255,(a0)+
        rts

; a copper list: a0 = its place, d0 = its screen. 320x200 lores, 8 planes interleaved, FMODE 3.
make_copper:
        move.l  d0,-(sp)
        COP_NOSPR                       ; (no sprites, none left armed)
        move.l  #$008e2c81,(a0)+        ; DIWSTRT: line $2c, 200 lines
        move.l  #$0090f4c1,(a0)+        ; DIWSTOP
        move.l  #$00920038,(a0)+        ; DDFSTRT
        move.l  #$009400b8,(a0)+        ; DDFSTOP (FMODE 3: $b8, not $d0)
        move.l  #$01000211,(a0)+        ; BPLCON0: 8 planes, colour, ECSENA
        move.l  #$01020000,(a0)+
        move.l  #$01040000,(a0)+
        move.l  #$010c0011,(a0)+        ; BPLCON4
        move.l  #$01080000+SCR_LINE-SCR_BPR,(a0)+ ; modulos: the 7 other planes' rows
        move.l  #$010a0000+SCR_LINE-SCR_BPR,(a0)+
        move.l  #$01fc0003,(a0)+        ; FMODE: 64-bit bitplane fetch
        move.l  (sp)+,d0
        move.l  #SCR_BPR,d1             ; (interleaved: the next plane a row's width on)
        bsr     copper_planes
        lea     palette,a1
        bsr     copper_palette
        move.l  #$fffffffe,(a0)+
        rts

main:
        lea     CUSTOM,a5
        move.l  #copper1,COP1LC(a5)     ; screen 1 shown (black: cleared), screen 2 drawn
        move.w  d0,COPJMP1(a5)
        move.w  #1,hidden
        move.l  vbl_count,last_vbl
.frame:
        move.l  vbl_count,d7            ; the logic: one tick per VBL gone since the last
        sub.l   last_vbl,d7             ;  frame (at most 8: a long stop is not replayed)
        add.l   d7,last_vbl
        cmp.l   #8,d7
        bls.s   .t0
        moveq   #8,d7
.t0:    bra.s   .tn
.t:     bsr     tick
.tn:    dbf     d7,.t
        tst.w   quit
        bne.s   .out
        bsr     draw                    ; into the hidden screen
        move.w  hidden,d0               ; shown from the next VBL on
        lea     copper1,a0
        tst.w   d0
        beq.s   .c1
        lea     copper2,a0
.c1:    move.l  a0,COP1LC(a5)
        bsr     wait_vbl                ; (the other screen is shown until this VBL)
        eor.w   #1,hidden
        addq.l  #1,frames
        bra.s   .frame
.out:   rts

; one tick of the logic (50 Hz)
tick:
        addq.l  #1,ticks
        ifd     AUTOTEST
        move.l  ticks,d0                ; the square goes round by itself
        and.w   #127,d0
        moveq   #1<<JB_RIGHT,d1
        cmp.w   #32,d0
        blo.s   .a
        moveq   #1<<JB_DOWN,d1
        cmp.w   #64,d0
        blo.s   .a
        moveq   #1<<JB_LEFT,d1
        cmp.w   #96,d0
        blo.s   .a
        moveq   #1<<JB_UP,d1
.a:     move.l  d1,d0
        cmp.l   #AUTOTEST,ticks
        blo.s   .go
        move.w  #1,quit
        else
        tst.b   rawkeys+RK_ESC
        beq.s   .ne
        move.w  #1,quit
.ne:    bsr     joy_read
        endc
.go:    move.w  joy_last,d1             ; fire: a new colour on each press
        move.w  d0,joy_last
        not.w   d1
        and.w   d0,d1
        btst    #JB_FIRE,d1
        beq.s   .nf
        sub.w   #37,sq_col
        and.w   #255,sq_col
.nf:    move.w  sq_x,d1
        btst    #JB_LEFT,d0
        beq.s   .l
        subq.w  #2,d1
.l:     btst    #JB_RIGHT,d0
        beq.s   .r
        addq.w  #2,d1
.r:     tst.w   d1
        bge.s   .x0
        moveq   #0,d1
.x0:    cmp.w   #SCR_W-SQ,d1
        ble.s   .x1
        move.w  #SCR_W-SQ,d1
.x1:    move.w  d1,sq_x
        move.w  sq_y,d1
        btst    #JB_UP,d0
        beq.s   .u
        subq.w  #2,d1
.u:     btst    #JB_DOWN,d0
        beq.s   .d
        addq.w  #2,d1
.d:     tst.w   d1
        bge.s   .y0
        moveq   #0,d1
.y0:    cmp.w   #SCR_H-SQ,d1
        ble.s   .y1
        move.w  #SCR_H-SQ,d1
.y1:    move.w  d1,sq_y
        rts

; the frame: the gradient (colour = x / 2 + y / 4), the square, then c2p into the hidden screen
draw:
        move.l  chunky,a0
        moveq   #0,d1                   ; y
.y:     move.w  d1,d2
        lsr.w   #2,d2                   ; y / 4
        moveq   #0,d0                   ; x
.x:     move.w  d0,d3
        lsr.w   #1,d3
        add.w   d2,d3
        move.b  d3,(a0)+
        addq.w  #1,d0
        cmp.w   #SCR_W,d0
        blo.s   .x
        addq.w  #1,d1
        cmp.w   #SCR_H,d1
        blo.s   .y
        move.l  chunky,a0               ; the square
        move.w  sq_y,d0
        mulu.w  #SCR_W,d0
        add.l   d0,a0
        add.w   sq_x,a0
        move.w  sq_col,d0
        moveq   #SQ-1,d1
.sy:    moveq   #SQ-1,d2
        move.l  a0,a1
.sx:    move.b  d0,(a1)+
        dbf     d2,.sx
        lea     SCR_W(a0),a0
        dbf     d1,.sy
        move.l  chunky,a0
        lea     screens,a1
        move.w  hidden,d0
        lsl.w   #2,d0
        move.l  (a1,d0.w),a1
        moveq   #SCR_W/32,d0
        move.w  #SCR_H,d1
        bra     c2p_box

finish:
        ifd     AUTOTEST
        lea     screens,a0              ; the screen shown last (not the hidden one)
        move.w  hidden,d0
        eor.w   #1,d0
        lsl.w   #2,d0
        move.l  (a0,d0.w),a0
        lea     palette,a1
        move.l  chunky,a2
        move.w  #SCR_W,d0
        move.w  #SCR_H,d1
        bsr     shot_save
        lea     text_buf,a0             ; RESULT.TXT: what the checks read
        lea     txt_head(pc),a1
        bsr     str_cat
        move.l  ticks,d0
        bsr     dec_cat
        lea     txt_frames(pc),a1
        bsr     str_cat
        move.l  frames,d0
        bsr     dec_cat
        lea     txt_cpu(pc),a1
        bsr     str_cat
        moveq   #0,d0
        move.w  cpu_type,d0
        bsr     dec_cat
        lea     txt_fast(pc),a1
        bsr     str_cat
        move.l  fast_free,d0
        moveq   #10,d1
        lsr.l   d1,d0
        bsr     dec_cat
        lea     txt_sq(pc),a1
        bsr     str_cat
        moveq   #0,d0
        move.w  sq_x,d0
        bsr     dec_cat
        move.b  #',',(a0)+
        move.w  sq_y,d0
        bsr     dec_cat
        move.b  #10,(a0)+
        move.b  #0,(a0)
        move.l  a0,d0
        lea     text_buf,a1
        sub.l   a1,d0
        lea     result_name(pc),a0
        bsr     write_file
        endc
        rts

msg_nomem:      dc.b    "Not enough memory.",10,0
txt_head:       dc.b    "DEMO ticks ",0
txt_frames:     dc.b    " frames ",0
txt_cpu:        dc.b    " cpu 680",0
txt_fast:       dc.b    " fastKB ",0
txt_sq:         dc.b    " square ",0
result_name:    dc.b    "RESULT.TXT",0
        even

        section vars,bss
screens:        ds.l    2
chunky:         ds.l    1
hidden:         ds.w    1               ; the screen being drawn (0 / 1)
quit:           ds.w    1
ticks:          ds.l    1
frames:         ds.l    1
last_vbl:       ds.l    1
joy_last:       ds.w    1
sq_x:           ds.w    1
sq_y:           ds.w    1
sq_col:         ds.w    1
palette:        ds.b    256*3
text_buf:       ds.b    256

        section chipbss,bss_c
        cnop    0,8
copper1:        ds.b    2400
copper2:        ds.b    2400
