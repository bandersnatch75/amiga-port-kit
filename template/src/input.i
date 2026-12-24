; input.i - the controls of a tick (system taken over: amiga.i's level 2 fills rawkeys[]).
;   joy_read: d0 = the controls of player 1, bits JB_*: joystick port 2, or the arrows and
;   Space; joy_read2: player 2, joystick port 1 (where the mouse usually is: a mouse left
;   there reads as directions held, check its fire first).
; Joystick JOYxDAT: right = bit 1, left = bit 9, down = bit 1 xor bit 0, up = bit 9 xor bit 8.
; Fire: CIA-A PRA ($bfe001), bit 7 port 2, bit 6 port 1, low when pressed.

JB_UP           equ     0
JB_DOWN         equ     1
JB_LEFT         equ     2
JB_RIGHT        equ     3
JB_FIRE         equ     4
RK_UP           equ     $4c             ; raw key codes
RK_DOWN         equ     $4d
RK_RIGHT        equ     $4e
RK_LEFT         equ     $4f
RK_SPACE        equ     $40
RK_ESC          equ     $45
RK_RETURN       equ     $44

joy_read:
        movem.l d1-d2,-(sp)
        move.w  CUSTOM+JOY1DAT,d1
        bsr.s   joy_dirs
        btst    #7,$bfe001
        bne.s   .nf
        bset    #JB_FIRE,d0
.nf:    lea     rawkeys,a0
        tst.b   RK_UP(a0)
        beq.s   .k1
        bset    #JB_UP,d0
.k1:    tst.b   RK_DOWN(a0)
        beq.s   .k2
        bset    #JB_DOWN,d0
.k2:    tst.b   RK_LEFT(a0)
        beq.s   .k3
        bset    #JB_LEFT,d0
.k3:    tst.b   RK_RIGHT(a0)
        beq.s   .k4
        bset    #JB_RIGHT,d0
.k4:    tst.b   RK_SPACE(a0)
        beq.s   .k5
        bset    #JB_FIRE,d0
.k5:    movem.l (sp)+,d1-d2
        rts

joy_read2:
        movem.l d1-d2,-(sp)
        move.w  CUSTOM+JOY0DAT,d1
        bsr.s   joy_dirs
        btst    #6,$bfe001
        bne.s   .nf
        bset    #JB_FIRE,d0
.nf:    movem.l (sp)+,d1-d2
        rts

joy_dirs:                               ; d1 = JOYxDAT -> d0 = its directions (d2 changed)
        moveq   #0,d0
        btst    #1,d1
        beq.s   .nr
        bset    #JB_RIGHT,d0
.nr:    btst    #9,d1
        beq.s   .nl
        bset    #JB_LEFT,d0
.nl:    move.w  d1,d2
        lsr.w   #1,d2
        eor.w   d1,d2
        btst    #0,d2
        beq.s   .nd
        bset    #JB_DOWN,d0
.nd:    btst    #8,d2
        beq.s   .nu
        bset    #JB_UP,d0
.nu:    rts
