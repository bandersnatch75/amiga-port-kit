; lzb.i - LZB files (the atari-port-kit's format: tools-c/lzb.c): "LZB1",
; decompressed size U, gap D, then the stream, decompressed IN PLACE (the stream read at
; destination + D: the output never catches up with it). The buffer: max(U, D + stream), a
; generated constant (by the data converter, in build/data/*.i). OS alive (dos.library).
;   lzb_load  a0 = file name, a1 = destination, d0.l = buffer size -> d0.l = U, or -1 (missing,
;             not LZB1, too big)

lzb_load:
        movem.l d1-d7/a0-a6,-(sp)
        move.l  a1,a4                   ; a4 = destination
        move.l  d0,d7                   ; d7 = buffer size
        move.l  dosbase,a6
        move.l  a0,d1
        move.l  #MODE_OLDFILE,d2
        jsr     LVO_OPEN(a6)
        move.l  d0,d6                   ; d6 = handle
        beq     .err
        move.l  d6,d1                   ; the header
        move.l  #lzb_header,d2
        moveq   #12,d3
        jsr     LVO_READ(a6)
        cmp.l   #12,d0
        bne.s   .close
        cmp.l   #"LZB1",lzb_header
        bne.s   .close
        move.l  lzb_header+4,d0
        cmp.l   d7,d0
        bhi.s   .close
        move.l  a4,a3                   ; the stream: at destination + gap, the rest of the
        add.l   lzb_header+8,a3         ;  buffer
        move.l  d6,d1
        move.l  a3,d2
        move.l  d7,d3
        sub.l   lzb_header+8,d3
        jsr     LVO_READ(a6)
        move.l  d0,d5
        move.l  d6,d1
        jsr     LVO_CLOSE(a6)
        tst.l   d5
        ble.s   .err
        move.l  a3,a0                   ; decompression in one go
        move.l  a4,a1
        move.l  a4,a2
        add.l   lzb_header+4,a2
        move.l  lzb_header+4,d6
        bsr.s   lzb_chunk
        move.l  lzb_header+4,d0
        movem.l (sp)+,d1-d7/a0-a6
        rts
.close: move.l  d6,d1
        jsr     LVO_CLOSE(a6)
.err:   moveq   #-1,d0
        movem.l (sp)+,d1-d7/a0-a6
        rts

; Decompression: a0 = stream, a1 = output, a2 = end of the output, d6.l = bytes to produce at
; least (whole sequences) or up to a2. Returns a0 and a1 advanced. Longwords at odd addresses
; (the 68020 takes them). Destroys d0-d2/a3-a4. (The Falcon's lzb_chunk.)
lzb_chunk:
        move.l  a1,a3
        add.l   d6,a3                   ; a3 = limit of the slice
        cmp.l   a2,a3
        bls.s   .seq
        move.l  a2,a3
.seq:   cmp.l   a3,a1
        bhs     .end
        moveq   #0,d0
        move.b  (a0)+,d0                ; token: literals (high 4 bits), copy - 4 (low)
        move.l  d0,d1
        lsr.w   #4,d1
        beq.s   .copy
        cmp.w   #15,d1
        bne.s   .lit
.le:    moveq   #0,d2                   ; 15: bytes added while they are 255
        move.b  (a0)+,d2
        add.l   d2,d1
        cmp.b   #255,d2
        beq.s   .le
.lit:   subq.l  #4,d1                   ; literals: by 4, then the rest
        bcs.s   .lr
.l4:    move.l  (a0)+,(a1)+
        subq.l  #4,d1
        bcc.s   .l4
.lr:    addq.l  #4,d1
        beq.s   .lf
.l1:    move.b  (a0)+,(a1)+
        subq.l  #1,d1
        bne.s   .l1
.lf:    cmp.l   a2,a1
        bhs     .end
.copy:  moveq   #0,d1                   ; distance
        move.b  (a0)+,d1
        lsl.w   #8,d1
        move.b  (a0)+,d1
        move.l  a1,a4
        sub.l   d1,a4
        and.w   #15,d0
        cmp.w   #15,d0
        bne.s   .m
.me:    moveq   #0,d2
        move.b  (a0)+,d2
        add.l   d2,d0
        cmp.b   #255,d2
        beq.s   .me
.m:     addq.l  #4,d0
        cmp.w   #4,d1
        bhs.s   .c4
        cmp.w   #1,d1
        beq.s   .r1
.mc:    move.b  (a4)+,(a1)+             ; distance 2-3: byte by byte (overlap)
        subq.l  #1,d0
        bne.s   .mc
        bra     .seq
.c4:    subq.l  #4,d0                   ; distance >= 4: by 4
        bcs.s   .cr
.c44:   move.l  (a4)+,(a1)+
        subq.l  #4,d0
        bcc.s   .c44
.cr:    addq.l  #4,d0
        beq     .seq
.c1:    move.b  (a4)+,(a1)+
        subq.l  #1,d0
        bne.s   .c1
        bra     .seq
.r1:    move.b  (a4),d1                 ; distance 1: the previous byte, repeated
        move.b  d1,d2
        lsl.w   #8,d2
        move.b  d1,d2
        move.w  d2,d1
        swap    d1
        move.w  d2,d1
        subq.l  #4,d0
        bcs.s   .rr
.r4:    move.l  d1,(a1)+
        subq.l  #4,d0
        bcc.s   .r4
.rr:    addq.l  #4,d0
        beq     .seq
.rb:    move.b  d1,(a1)+
        subq.l  #1,d0
        bne.s   .rb
        bra     .seq
.end:   rts

        section lzbvars,bss
lzb_header:     ds.l    3               ; "LZB1", decompressed size, gap
        section text,code
