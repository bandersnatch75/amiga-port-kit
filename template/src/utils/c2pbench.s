; C2PBENCH - measure of the chunky to planar conversion of a 320x176 view, 256 colours.
; A test picture in the chunky buffer, converted C2P_RUNS times, timed by the beam; shown
; for a few seconds; then RESULT.TXT (the measure), SHOT.BIN (the planes, the palette) and
; CHUNKY.BIN (the source) for tools-py/check_c2p.py.

C2P_W   equ 320
C2P_H   equ 176
C2P_RUNS equ 50
SHOW_VBL equ 100

        include "amiga.i"
        include "c2p.i"
        include "text.i"

prepare:
        lea     shot_head,a0
        move.l  #"VSHT",(a0)+
        move.w  #C2P_W,(a0)+
        move.w  #C2P_H,(a0)+
        ; test picture: diagonal bands and a grid
        lea     chunky,a0
        moveq   #0,d1                   ; y
.y:     moveq   #0,d0                   ; x
.x:     move.w  d0,d2
        add.w   d1,d2
        lsr.w   #1,d2
        move.w  d0,d3
        and.w   #31,d3
        bne.s   .nogrid
        move.w  #255,d2
.nogrid:
        move.b  d2,(a0)+
        addq.w  #1,d0
        cmp.w   #C2P_W,d0
        blo.s   .x
        addq.w  #1,d1
        cmp.w   #C2P_H,d1
        blo.s   .y
        ; palette: a hue ramp
        lea     palette,a0
        moveq   #0,d0
.pal:   move.b  d0,(a0)+                ; R
        move.b  d0,d1
        not.b   d1
        move.b  d1,(a0)+                ; G
        move.b  d0,d1
        add.b   d1,d1
        move.b  d1,(a0)+                ; B
        addq.w  #1,d0
        cmp.w   #256,d0
        blo.s   .pal
        ; copper list
        lea     copper,a0
        move.l  #$008e5481,(a0)+        ; DIWSTRT: 176 lines from line $54
        move.l  #$009004c1,(a0)+        ; DIWSTOP
        move.l  #$00920038,(a0)+        ; DDFSTRT
        move.l  #$009400b8,(a0)+        ; DDFSTOP (FMODE 3: 5 fetches of 64 pixels)
        move.l  #$01000211,(a0)+        ; BPLCON0: 8 planes, colour, ECSENA
        move.l  #$01020000,(a0)+
        move.l  #$01040000,(a0)+
        move.l  #$010c0011,(a0)+        ; BPLCON4
        move.l  #$01080000,(a0)+
        move.l  #$010a0000,(a0)+
        move.l  #$01fc0003,(a0)+        ; FMODE: 64-bit bitplane fetch
        move.l  #screen,d0
        move.l  #C2P_PL,d1
        bsr     copper_planes
        lea     palette,a1
        bsr     copper_palette
        move.l  #$fffffffe,(a0)+
        moveq   #0,d0
        rts

main:
        move.l  execbase,a6
        lea     get_cacr(pc),a5
        jsr     LVO_SUPERVISOR(a6)
        move.l  d0,cacr_game
        lea     CUSTOM,a5
        move.l  #copper,COP1LC(a5)
        move.w  d0,COPJMP1(a5)
        bsr     wait_vbl
        bsr     now_lines
        move.l  d0,t_start
        moveq   #C2P_RUNS-1,d7
.run:
        ifd     CLEARONLY
        lea     screen,a1               ; the bus alone: 8 planes filled by longs
        move.w  #C2P_PL*8/64-1,d6
        moveq   #0,d0
.cl:    rept    16
        move.l  d0,(a1)+
        endr
        dbf     d6,.cl
        else
        lea     chunky,a0
        lea     screen,a1
        bsr     c2p_run
        endc
        dbf     d7,.run
        bsr     now_lines
        sub.l   t_start,d0
        move.l  d0,t_total
        move.w  #SHOW_VBL-1,d7
.show:  bsr     wait_vbl
        tst.b   rawkeys+$45                ; Esc
        bne.s   .out
        dbf     d7,.show
.out:   rts

finish:
        lea     shot_name(pc),a0
        lea     shot_head,a1
        move.l  #shot_end-shot_head,d0
        bsr     write_file
        lea     chunky_name(pc),a0
        lea     chunky,a1
        move.l  #C2P_W*C2P_H,d0
        bsr     write_file
        ; text of the measure
        lea     text_buf,a0
        lea     txt_c2p(pc),a1
        bsr     str_cat
        move.l  t_total,d0
        bsr     dec_cat
        lea     txt_runs(pc),a1
        bsr     str_cat
        move.l  #C2P_RUNS,d0
        bsr     dec_cat
        lea     txt_us(pc),a1
        bsr     str_cat
        move.l  t_total,d0
        lsl.l   #6,d0                   ; x 64 us
        divu.l  #C2P_RUNS,d0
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
        lea     txt_cacr(pc),a1
        bsr     str_cat
        move.l  cacr,d0
        bsr     dec_cat
        lea     txt_slash(pc),a1
        bsr     str_cat
        move.l  cacr_game,d0
        bsr     dec_cat
        lea     txt_end(pc),a1
        bsr     str_cat
        move.b  #0,(a0)
        move.l  a0,d0
        lea     text_buf,a1
        sub.l   a1,d0
        lea     result_name(pc),a0
        bsr     write_file
        lea     text_buf,a0
        bsr     print
        rts

txt_c2p:        dc.b    "C2PBENCH 320x176 1x1: lines ",0
txt_runs:       dc.b    " runs ",0
txt_us:         dc.b    " us/run ",0
txt_cpu:        dc.b    " cpu 680",0
txt_fast:       dc.b    " fastKB ",0
txt_cacr:       dc.b    " cacr ",0
txt_slash:      dc.b    "/",0
txt_end:        dc.b    10,0
result_name:    dc.b    "RESULT.TXT",0
shot_name:      dc.b    "SHOT.BIN",0
chunky_name:    dc.b    "CHUNKY.BIN",0
        even

        section vars,bss
t_start:        ds.l    1
t_total:        ds.l    1
text_buf:       ds.b    256
chunky:         ds.b    C2P_W*C2P_H

        section chipbss,bss_c
        cnop    0,8
copper:         ds.b    3000

        section shot,bss_c
        cnop    0,8
shot_head:      ds.b    8               ; "VSHT", w, h (filled by prepare)
palette:        ds.b    256*3
        cnop    0,8
screen:         ds.b    C2P_PL*8
shot_end:
