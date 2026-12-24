; c2pbox.i - chunky to planar into a box of an interleaved screen (8 planes, a row's planes
; CB_PL bytes apart, rows 8 x CB_PL apart: 320 pixels wide by default; Velocity AGA's menus). The core of src/c2p.i (its merges,
; its plane order, 32 pixels a turn), the planes MN_RB apart.
;   c2p_box  a0 = chunky (rows of W bytes, longword aligned), a1 = the box's first byte in
;            the screen (x a multiple of 16), d0.w = W / 32, d1.w = rows

        ifnd    C2PBOX_I                ; (may be included by several files: once)
C2PBOX_I equ    1
        ifnd    CB_PL
CB_PL   equ     40                      ; (a plane's row: 320 pixels)
        endc

CB_MERGE macro                  ; \1 = a, \2 = b, \3 = shift, \4 = mask register, \5 = temp
        move.l  \2,\5
        lsr.l   #\3,\5
        eor.l   \1,\5
        and.l   \4,\5
        eor.l   \5,\1
        lsl.l   #\3,\5
        eor.l   \5,\2
        endm

CB_SWAP16 macro                 ; \1 = a (keeps its high word, gets b's), \2 = b
        swap    \2
        eor.w   \2,\1
        eor.w   \1,\2
        eor.w   \2,\1
        swap    \2
        endm

c2p_box:
        movem.l d0-d7/a0-a6,-(sp)
        move.l  a1,cbx_line
        move.w  d0,cbx_w
        move.w  d1,cbx_rows
        move.l  #$55555555,d7
.row:   move.l  cbx_line,a6
        move.w  cbx_w,cbx_n
.blk:   movem.l (a0)+,d0-d3
        move.l  #$33333333,d6
        move.l  (a0)+,d4
        CB_SWAP16 d0,d4
        CB_MERGE d0,d4,2,d6,d5
        move.l  d4,a2
        move.l  (a0)+,d4
        CB_SWAP16 d1,d4
        CB_MERGE d1,d4,2,d6,d5
        move.l  d4,a3
        move.l  (a0)+,d4
        CB_SWAP16 d2,d4
        CB_MERGE d2,d4,2,d6,d5
        move.l  d4,a4
        move.l  (a0)+,d4
        CB_SWAP16 d3,d4
        CB_MERGE d3,d4,2,d6,d5
        move.l  d4,a5
        move.l  #$00ff00ff,d5
        move.l  #$0f0f0f0f,d6
        lea     4*CB_PL(a6),a1          ; half A: planes 7,3,6,2 around plane 4
        bsr.s   cbx_half
        move.l  a2,d0
        move.l  a3,d1
        move.l  a4,d2
        move.l  a5,d3
        lea     2*CB_PL(a6),a1          ; half B: planes 5,1,4,0 around plane 2
        bsr.s   cbx_half
        addq.l  #4,a6
        subq.w  #1,cbx_n
        bne     .blk
        add.l   #8*CB_PL,cbx_line
        subq.w  #1,cbx_rows
        bne     .row
        movem.l (sp)+,d0-d7/a0-a6
        rts

cbx_half:                                ; d0..d3, masks d5 d6 d7, temp d4, a1 = middle plane
        CB_MERGE d0,d2,8,d5,d4
        CB_MERGE d1,d3,8,d5,d4
        CB_MERGE d0,d1,4,d6,d4
        CB_MERGE d2,d3,4,d6,d4
        CB_MERGE d0,d2,1,d7,d4
        CB_MERGE d1,d3,1,d7,d4
        move.l  d0,3*CB_PL(a1)
        move.l  d1,-CB_PL(a1)
        move.l  d2,2*CB_PL(a1)
        move.l  d3,-2*CB_PL(a1)
        rts

        section c2pboxvars,bss
cbx_line:        ds.l    1
cbx_w:           ds.w    1
cbx_n:           ds.w    1
cbx_rows:        ds.w    1
        section text,code
        endc
