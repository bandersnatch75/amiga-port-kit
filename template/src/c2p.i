; c2p.i - chunky to planar, 8 bitplanes, 1x1, for the 68020 .. 68060.
;
; The chunky buffer (one byte a pixel, rows of C2P_W pixels) is turned into 8 separate
; bitplanes (plane k at screen + k * C2P_PL). 32 pixels a turn: 8 longs read, a bit
; transpose by "merges" (t = ((b >> s) ^ a) & m; a ^= t; b ^= t << s), 8 longs written.
;
; Bit levels (pixel n of the 32, bit b of its colour; a long's bit q holds pixel 31 - q):
;   longs 0..3 (half A) and 4..7 (half B) first merged pairwise: 16 (swap of words) and 2;
;   then each half alone: 8, 4, 1. The loop and its half routine stay inside the 68020's
;   256-byte instruction cache (no reloading of code from chip RAM in the loop).
; Result: half A holds planes 7,3,6,2 (d0..d3), half B planes 5,1,4,0.
;
; Needs C2P_W, C2P_H (C2P_W * C2P_H a multiple of 32). c2p_run: a0 = chunky, a1 = planes.

C2P_PL  equ C2P_W*C2P_H/8

C2P_MERGE macro                 ; \1 = a, \2 = b, \3 = shift, \4 = mask register, \5 = temp
        move.l  \2,\5
        lsr.l   #\3,\5
        eor.l   \1,\5
        and.l   \4,\5
        eor.l   \5,\1
        lsl.l   #\3,\5
        eor.l   \5,\2
        endm

C2P_SWAP16 macro                ; \1 = a (keeps its high word, gets b's), \2 = b (gets the low words)
        swap    \2
        eor.w   \2,\1
        eor.w   \1,\2
        eor.w   \2,\1
        swap    \2
        endm

c2p_run:
        movem.l d2-d7/a2-a6,-(sp)
        lea     C2P_W*C2P_H(a0),a2
        move.l  a2,c2p_end
        move.l  a1,a6
        move.l  #$55555555,d7
        bra.s   c2p_loop
        cnop    0,16
c2p_loop:
        movem.l (a0)+,d0-d3
        move.l  #$33333333,d6
        move.l  (a0)+,d4
        C2P_SWAP16 d0,d4
        C2P_MERGE d0,d4,2,d6,d5
        move.l  d4,a2
        move.l  (a0)+,d4
        C2P_SWAP16 d1,d4
        C2P_MERGE d1,d4,2,d6,d5
        move.l  d4,a3
        move.l  (a0)+,d4
        C2P_SWAP16 d2,d4
        C2P_MERGE d2,d4,2,d6,d5
        move.l  d4,a4
        move.l  (a0)+,d4
        C2P_SWAP16 d3,d4
        C2P_MERGE d3,d4,2,d6,d5
        move.l  d4,a5
        move.l  #$00ff00ff,d5
        move.l  #$0f0f0f0f,d6
        lea     4*C2P_PL(a6),a1         ; half A: planes 7,3,6,2 around plane 4
        bsr.s   c2p_half
        move.l  a2,d0
        move.l  a3,d1
        move.l  a4,d2
        move.l  a5,d3
        lea     2*C2P_PL(a6),a1         ; half B: planes 5,1,4,0 around plane 2
        bsr.s   c2p_half
        addq.l  #4,a6
        cmp.l   c2p_end(pc),a0
        blo     c2p_loop
        movem.l (sp)+,d2-d7/a2-a6
        rts

c2p_half:                       ; d0..d3, masks d5 d6 d7, temp d4, a1 = middle plane
        C2P_MERGE d0,d2,8,d5,d4
        C2P_MERGE d1,d3,8,d5,d4
        C2P_MERGE d0,d1,4,d6,d4
        C2P_MERGE d2,d3,4,d6,d4
        C2P_MERGE d0,d2,1,d7,d4
        C2P_MERGE d1,d3,1,d7,d4
        move.l  d0,3*C2P_PL(a1)
        move.l  d1,-C2P_PL(a1)
        move.l  d2,2*C2P_PL(a1)
        move.l  d3,-2*C2P_PL(a1)
        rts
c2p_code_end:

c2p_end:        dc.l    0
