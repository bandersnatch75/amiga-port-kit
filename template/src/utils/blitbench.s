; BLITBENCH - what the blitter can take of a 320x88 c2p on the plain A1200: the time of one
; merge pass done by the blitter (D = A & C | (B >> s) & ~C, C a constant mask: the
; butterfly step of a c2p, over the 14080 words of a 320x88 8-plane view, two blits), and
; how much the CPU slows down while the blitter runs (blitter not "nasty"): an ALU loop in
; the I-cache, a chip RAM read-modify-write loop (as pl_span), straight code (fetches). An
; 8-plane 320x200 FMODE 3 display on, as in the race. RESULT.TXT: raster lines (64 us).

BB_WORDS equ    320*88*8/16             ; a 320x88 view's words (8 planes)
BB_H    equ     64                      ; a blit: BB_H words x BB_V rows = half the view
BB_V    equ     BB_WORDS/2/BB_H
BLTCON0 equ     $040
BLTCON1 equ     $042
BLTAFWM equ     $044
BLTALWM equ     $046
BLTBPT  equ     $04c
BLTAPT  equ     $050
BLTDPT  equ     $054
BLTSIZV equ     $05c
BLTSIZH equ     $05e
BLTBMOD equ     $062
BLTAMOD equ     $064
BLTDMOD equ     $066
BLTCDAT equ     $070

        include "amiga.i"
        include "text.i"

prepare:
        lea     copper,a0
        move.l  #$008e2c81,(a0)+        ; DIWSTRT, DIWSTOP: 320x200
        move.l  #$0090f4c1,(a0)+
        move.l  #$00920038,(a0)+
        move.l  #$009400b8,(a0)+
        move.l  #$01000211,(a0)+        ; 8 planes
        move.l  #$01020000,(a0)+
        move.l  #$01040000,(a0)+
        move.l  #$01080000+7*40,(a0)+   ; (interleaved: each plane's row, then the next row)
        move.l  #$010a0000+7*40,(a0)+
        move.l  #$01fc0003,(a0)+
        move.l  #screen,d0
        moveq   #40,d1
        bsr     copper_planes
        move.l  #$fffffffe,(a0)+
        moveq   #0,d0
        rts

main:
        lea     CUSTOM,a5
        move.l  #copper,COP1LC(a5)
        move.w  d0,COPJMP1(a5)
        bsr     wait_vbl
        ; the merge pass alone
        bsr     now_lines
        move.l  d0,d7
        moveq   #10-1,d6
.p:     bsr     merge_pass
        bsr     blit_wait
        dbra    d6,.p
        bsr     now_lines
        sub.l   d7,d0
        move.l  d0,r_pass               ; (10 passes)
        ; each CPU loop alone, then while a blit runs
        lea     r_alone,a3
        bsr     loops
        lea     r_busy,a3
        move.w  #1,with_blit
        bsr     loops
        rts

; the three loops, each timed (lines) -> (a3)+; with_blit: a long blit started before each,
; still running at its end (r_late counts those that were not)
loops:
        lea     loop_alu(pc),a4
        bsr.s   .one
        lea     loop_rmw(pc),a4
        bsr.s   .one
        lea     loop_code(pc),a4
.one:   bsr     wait_vbl
        tst.w   with_blit
        beq.s   .nb
        bsr     long_blit
.nb:    bsr     now_lines
        move.l  d0,d7
        jsr     (a4)
        bsr     now_lines
        sub.l   d7,d0
        move.l  d0,(a3)+
        tst.w   with_blit
        beq.s   .e
        tst.w   CUSTOM+DMACONR
        btst    #14-8,CUSTOM+DMACONR    ; (BBUSY: still running?)
        bne.s   .w
        addq.w  #1,r_late
.w:     bsr     blit_wait
.e:     rts

loop_alu:                               ; registers only (in the cache)
        move.w  #20000-1,d0
.l:     add.l   d1,d2
        eor.l   d2,d3
        ror.l   #3,d3
        dbra    d0,.l
        rts

loop_rmw:                               ; chip RAM: or / and in place (pl_span's writes)
        move.w  #400-1,d0
.r:     lea     work,a0
        moveq   #8-1,d1
.l:     or.l    d2,(a0)
        and.l   d3,4(a0)
        lea     40(a0),a0
        dbra    d1,.l
        dbra    d0,.r
        rts

loop_code:                              ; straight code, 2 KB a turn (beyond the I-cache)
        move.w  #100-1,d0
.l:     rept    1024
        add.w   d1,d2
        endr
        dbra    d0,.l
        rts

; one merge pass: the two halves of the view (src_a, src_b -> dst), shift 4, mask $f0f0
merge_pass:
        lea     CUSTOM,a5
        bsr     blit_wait
        move.l  #src_a,d0
        move.l  #src_b,d1
        move.l  #dst,d2
        bsr.s   blit_one
        bsr     blit_wait
        add.l   #BB_WORDS,d0            ; (the second half: BB_WORDS bytes on)
        add.l   #BB_WORDS,d1
        add.l   #BB_WORDS,d2
blit_one:
        move.w  #$0de4,BLTCON0(a5)      ; A, B, D; D = A C + B ~C
        move.w  #$4000,BLTCON1(a5)      ; B shifted 4
        move.l  #-1,BLTAFWM(a5)
        move.w  #$f0f0,BLTCDAT(a5)
        move.l  d0,BLTAPT(a5)
        move.l  d1,BLTBPT(a5)
        move.l  d2,BLTDPT(a5)
        clr.w   BLTAMOD(a5)
        clr.w   BLTBMOD(a5)
        clr.w   BLTDMOD(a5)
        move.w  #BB_V,BLTSIZV(a5)
        move.w  #BB_H,BLTSIZH(a5)       ; (starts it)
        rts

; a blit of the whole view at once (for the loops: running all along)
long_blit:
        lea     CUSTOM,a5
        bsr.s   blit_wait
        move.l  #src_a,d0
        move.l  #src_b,d1
        move.l  #dst,d2
        bsr.s   blit_one
        move.w  #2*BB_V,BLTSIZV(a5)     ; (again, twice the rows)
        move.w  #BB_H,BLTSIZH(a5)
        rts

blit_wait:
        tst.w   CUSTOM+DMACONR
.w:     btst    #14-8,CUSTOM+DMACONR
        bne.s   .w
        rts

finish:
        lea     text_buf,a0
        lea     txt_head(pc),a1
        bsr     str_cat
        move.l  r_pass,d0
        bsr     dec_cat
        lea     txt_alone(pc),a1
        bsr     str_cat
        lea     r_alone,a2
        bsr.s   .three
        lea     txt_busy(pc),a1
        bsr     str_cat
        lea     r_busy,a2
        bsr.s   .three
        lea     txt_late(pc),a1
        bsr     str_cat
        moveq   #0,d0
        move.w  r_late,d0
        bsr     dec_cat
        move.b  #10,(a0)+
        clr.b   (a0)
        move.l  a0,d0
        lea     text_buf,a1
        sub.l   a1,d0
        lea     result_name(pc),a0
        bra     write_file
.three: moveq   #3-1,d2
.t:     move.l  (a2)+,d0
        bsr     dec_cat
        move.b  #' ',(a0)+
        dbra    d2,.t
        rts

txt_head:       dc.b    "BLITBENCH lines: 10 merge passes ",0
txt_alone:      dc.b    " | alu rmw code alone ",0
txt_busy:       dc.b    "| with a blit ",0
txt_late:       dc.b    "| blits ended early ",0
result_name:    dc.b    "RESULT.TXT",0
        even

        section vars,bss
r_pass:         ds.l    1
r_alone:        ds.l    3
r_busy:         ds.l    3
r_late:         ds.w    1
with_blit:      ds.w    1
text_buf:       ds.b    256

        section chipbss,bss_c
        cnop    0,8
copper:         ds.b    400
        cnop    0,8
screen:         ds.b    320*200
src_a:          ds.b    2*BB_WORDS
src_b:          ds.b    2*BB_WORDS
dst:            ds.b    2*BB_WORDS
work:           ds.b    400
