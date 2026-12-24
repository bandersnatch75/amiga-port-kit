; shot.i - a capture of an interleaved 8-plane screen, for the checks under FS-UAE (OS alive:
; in `finish`, or between two parts with OWN_FLOW).
;   shot_save  a0 = screen (rows of 8 planes, width / 8 bytes each), a1 = palette (256 x R,G,B),
;              a2 = scratch buffer of width x height bytes, d0.w = width, d1.w = height
;              -> SHOT.BIN: "VSHT", w, h, the palette, the 8 planes one after the other
;              (tools-py/shot.py SHOT.BIN out.png). d0 = 0 if written.

shot_save:
        movem.l d1-d7/a0-a6,-(sp)
        move.w  d0,shot_w
        move.w  d1,shot_h
        move.l  a1,shot_pal
        move.l  a2,shot_buf
        moveq   #0,d2
        move.w  d0,d2
        lsr.w   #3,d2                   ; d2 = bytes a plane's row
        move.w  d1,d3
        mulu.w  d2,d3                   ; d3 = bytes a plane
        moveq   #0,d4                   ; plane
.pl:    move.l  a0,a3
        move.w  d4,d5
        mulu.w  d2,d5
        add.l   d5,a3                   ; the plane's first row in the screen
        move.l  a2,a4
        move.w  d4,d5
        mulu.w  d3,d5
        add.l   d5,a4                   ; its place in the buffer
        move.w  shot_h,d6
        subq.w  #1,d6
.row:   move.l  a3,a5
        move.w  d2,d7
        subq.w  #1,d7
.b:     move.b  (a5)+,(a4)+
        dbf     d7,.b
        move.l  d2,d5
        lsl.l   #3,d5
        add.l   d5,a3                   ; next row: 8 planes on
        dbf     d6,.row
        addq.w  #1,d4
        cmp.w   #8,d4
        blo.s   .pl
        move.l  dosbase,a6              ; the file: header, palette, planes
        lea     shot_name(pc),a0
        move.l  a0,d1
        move.l  #MODE_NEWFILE,d2
        jsr     LVO_OPEN(a6)
        move.l  d0,d7
        beq.s   .fail
        lea     shot_hd,a0
        move.l  #"VSHT",(a0)
        move.w  shot_w,4(a0)
        move.w  shot_h,6(a0)
        move.l  d7,d1
        move.l  a0,d2
        moveq   #8,d3
        jsr     LVO_WRITE(a6)
        move.l  d7,d1
        move.l  shot_pal,d2
        move.l  #768,d3
        jsr     LVO_WRITE(a6)
        move.l  d7,d1
        move.l  shot_buf,d2
        moveq   #0,d3
        move.w  shot_w,d3
        mulu.w  shot_h,d3               ; 8 planes of w x h / 8
        jsr     LVO_WRITE(a6)
        move.l  d7,d1
        jsr     LVO_CLOSE(a6)
        moveq   #0,d0
        bra.s   .out
.fail:  moveq   #-1,d0
.out:   movem.l (sp)+,d1-d7/a0-a6
        rts

shot_name:      dc.b    "SHOT.BIN",0
        even

        section shotvars,bss
shot_hd:        ds.b    8
shot_pal:       ds.l    1
shot_buf:       ds.l    1
shot_w:         ds.w    1
shot_h:         ds.w    1
        section text,code
