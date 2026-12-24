; spanfill.i - flat spans written straight into 8 separate bitplanes (no chunky buffer, no
; conversion): the Velocity engine produces each row as spans of one colour, front to back,
; each pixel once. Per span and plane: the first and last longs masked (or.l for a 1 bit,
; and.l for a 0 bit), the longs between them filled with 0 or -1.
;
; Needs SF_PL (plane size in bytes), SF_ROW (bytes per row of a plane).
; span_row: a0 = row start in plane 0, a1 = spans (x0.w, x1.w exclusive, colour.w), ended
; by x0 = -1.

span_row:
        movem.l d2-d7/a2-a4,-(sp)
.span:  move.w  (a1)+,d0                ; x0
        bmi     .done
        move.w  (a1)+,d1                ; x1
        move.w  (a1)+,d7                ; colour
        subq.w  #1,d1                   ; last pixel
        moveq   #-1,d2
        move.w  d0,d3
        and.w   #31,d3
        lsr.l   d3,d2                   ; first mask
        moveq   #-1,d4
        move.w  d1,d3
        not.w   d3
        and.w   #31,d3
        lsl.l   d3,d4                   ; last mask
        lsr.w   #5,d0
        lsr.w   #5,d1
        lea     (a0,d0.w*4),a2          ; first long, plane 0
        sub.w   d0,d1                   ; longs after the first
        bne.s   .wide
        and.l   d4,d2                   ; one long
        move.l  d2,d3
        not.l   d3
        moveq   #8-1,d5
.p1:    lsr.b   #1,d7
        bcc.s   .p1z
        or.l    d2,(a2)
        bra.s   .p1n
.p1z:   and.l   d3,(a2)
.p1n:   add.l   #SF_PL,a2
        dbf     d5,.p1
        bra.s   .span
.wide:  subq.w  #1,d1                   ; longs between
        move.l  d2,d5
        not.l   d5                      ; first's clear mask
        move.l  d4,d6
        not.l   d6                      ; last's clear mask
        swap    d7
        move.w  #8-1,d7
.pw:    move.l  a2,a3
        move.w  d1,d0
        swap    d7
        lsr.b   #1,d7
        bcc.s   .pwz
        swap    d7
        or.l    d2,(a3)+
        moveq   #-1,d3
        bra.s   .mid
.pwz:   swap    d7
        and.l   d5,(a3)+
        moveq   #0,d3
        bra.s   .mid
.ml:    move.l  d3,(a3)+
.mid:   dbf     d0,.ml
        tst.l   d3
        beq.s   .lz
        or.l    d4,(a3)
        bra.s   .ln
.lz:    and.l   d6,(a3)
.ln:    add.l   #SF_PL,a2
        dbf     d7,.pw
        bra     .span
.done:  movem.l (sp)+,d2-d7/a2-a4
        rts
