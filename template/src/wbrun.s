; WBRUN - a test tool: starts a program as the Workbench does for its icon (its own process,
; a WBStartup message with one argument: its directory and name), waits for the message's
; reply (the program's end). Workbench 3.1 has no such command (WBRun came with 3.5); the
; game's icon start is checked with it under FS-UAE (scripts/wbtest.sh: emu/wb.fs-uae, emu/wbhd).
; From Velocity AGA.
;   WBRUN DIR/NAME     runs NAME (default GAMECHK of the current directory), after 2 s
; (the 2 s: the boot CLI's window closed first, as with nothing but the Workbench open).

LVO_OPENLIB     equ -552
LVO_CLOSELIB    equ -414
LVO_FINDTASK    equ -294
LVO_PUTMSG      equ -366
LVO_GETMSG      equ -372
LVO_WAITPORT    equ -384
LVO_CREATEMSGPORT equ -666
LVO_DELETEMSGPORT equ -672
LVO_LOCK        equ -84
LVO_UNLOCK      equ -90
LVO_CREATEPROC  equ -138
LVO_LOADSEG     equ -150
LVO_UNLOADSEG   equ -156
LVO_DELAY       equ -198
ACCESS_READ     equ -2
NT_MESSAGE      equ 5
WBS_SIZE        equ 40              ; struct WBStartup: Message (20), sm_Process, sm_Segment,
                                    ;  sm_NumArgs, sm_ToolWindow, sm_ArgList
        section code,code
start:
        lea     arg,a1                  ; the argument (a0, d0: the command line) -> arg, its
        lea     arg,a2                  ;  name part after the last '/' (a2)
        subq.w  #1,d0
        bmi.s   .a2
.a1:    move.b  (a0)+,d1
        cmp.b   #' ',d1
        bls.s   .a2
        move.b  d1,(a1)+
        cmp.b   #'/',d1
        bne.s   .a3
        move.l  a1,a2
.a3:    dbf     d0,.a1
.a2:    clr.b   (a1)
        cmp.l   #arg,a1
        bne.s   .a4
        lea     progname(pc),a0         ; (none: GAMECHK)
        lea     arg,a1
        move.l  a1,a2                   ; (its name in arg: cut there to have its directory)
.a5:    move.b  (a0)+,(a1)+
        bne.s   .a5
.a4:    move.l  a2,nameptr
        move.l  4.w,a6
        lea     dosname(pc),a1
        moveq   #36,d0
        jsr     LVO_OPENLIB(a6)
        move.l  d0,a5                   ; a5 = dos
        tst.l   d0
        beq     .e
        move.l  a5,a6
        move.l  #100,d1                 ; (2 s: the boot CLI gone)
        jsr     LVO_DELAY(a6)
        move.l  #arg,d1
        jsr     LVO_LOADSEG(a6)
        move.l  d0,d7                   ; d7 = the segment list (BPTR)
        beq     .cl
        move.l  nameptr,a0              ; its directory: the argument's (cut at its name)
        move.b  (a0),d5
        clr.b   (a0)
        move.l  #arg,d1
        moveq   #ACCESS_READ,d2
        jsr     LVO_LOCK(a6)
        move.l  d0,d6                   ; d6 = the lock
        move.l  nameptr,a0
        move.b  d5,(a0)
        move.l  4.w,a6
        jsr     LVO_CREATEMSGPORT(a6)
        move.l  d0,a4                   ; a4 = the reply port
        move.l  nameptr,d1              ; its process
        moveq   #0,d2
        move.l  d7,d3
        move.l  #16384,d4
        move.l  a5,a6
        jsr     LVO_CREATEPROC(a6)
        lea     wbs,a0                  ; the message
        move.b  #NT_MESSAGE,8(a0)
        move.l  a4,14(a0)               ; mn_ReplyPort
        move.w  #WBS_SIZE,18(a0)        ; mn_Length
        move.l  d0,20(a0)               ; sm_Process
        move.l  d7,24(a0)               ; sm_Segment
        move.l  #1,28(a0)               ; sm_NumArgs
        clr.l   32(a0)                  ; sm_ToolWindow
        lea     wbarg,a1
        move.l  a1,36(a0)               ; sm_ArgList
        move.l  d6,(a1)                 ; wa_Lock
        move.l  nameptr,4(a1)           ; wa_Name
        move.l  d0,a0                   ; PutMsg(its process's port, the message)
        lea     wbs,a1
        move.l  4.w,a6
        jsr     LVO_PUTMSG(a6)
        move.l  a4,a0                   ; its end: the message back
        jsr     LVO_WAITPORT(a6)
        move.l  a4,a0
        jsr     LVO_GETMSG(a6)
        move.l  a4,a0
        jsr     LVO_DELETEMSGPORT(a6)
        move.l  a5,a6
        move.l  d7,d1
        jsr     LVO_UNLOADSEG(a6)
        move.l  d6,d1
        jsr     LVO_UNLOCK(a6)
.cl:    move.l  4.w,a6
        move.l  a5,a1
        jsr     LVO_CLOSELIB(a6)
.e:     moveq   #0,d0
        rts

dosname:        dc.b    "dos.library",0
progname:       dc.b    "GAMECHK",0
        even

        section vars,bss
wbs:            ds.b    WBS_SIZE
wbarg:          ds.l    2
nameptr:        ds.l    1
arg:            ds.b    256
