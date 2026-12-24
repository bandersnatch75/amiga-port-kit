; text.i - building text: a0 = end of the text (moves on)

; append the zero-terminated string a1
str_cat:
.c:     move.b  (a1)+,(a0)+
        bne.s   .c
        subq.l  #1,a0
        rts

; append d0 (unsigned long) in decimal
dec_cat:
        movem.l d0-d2/a1,-(sp)
        lea     -12(sp),sp
        move.l  sp,a1
        lea     12(a1),a1
        clr.b   -(a1)
.d:     move.l  d0,d1
        divul.l #10,d2:d1               ; d1 = d0 / 10, d2 = remainder
        add.b   #'0',d2
        move.b  d2,-(a1)
        move.l  d1,d0
        bne.s   .d
        bsr     str_cat
        lea     12(sp),sp
        movem.l (sp)+,d0-d2/a1
        rts
