; amiga.i - base of every program of the port (amiga-port-kit, from Velocity AGA): start from
; the Shell or the Workbench, machine check, system take-over and restore, AGA screen helpers,
; vertical blank counter, keyboard, timing by the beam, memory given back on exit.
;
; The program defines `main` (called with the system taken over, supervisor not needed) and
; `prepare` (called before the take-over, the OS alive: allocations, file loading; d0 = 0 to
; go on, else abort) and `finish` (called after the restore: write results). The CLI start
; jumps to `start`. With OWN_FLOW the program defines `game` instead of `main`, and calls
; takeover / restore itself around each part (the OS alive between them: files).
; Strings: src/config.i (GAME_TITLE, the window and the refusal message).
; Options: NO_AGA_CHECK (an OCS / ECS machine accepted), NO_WBCLOSE (the Workbench left open),
; ATARI_KEYS (keys[] by Atari scancode too: code ported from the Falcon), INT2_TEST /
; INT2_NOSYS (scripts/int2test.sh).

; ---- exec / graphics / dos offsets
EXEC_ATTN       equ 296         ; ExecBase.AttnFlags (word)
LVO_SUPERVISOR  equ -30
LVO_FORBID      equ -132
LVO_PERMIT      equ -138
LVO_ALLOCMEM    equ -198
LVO_FREEMEM     equ -210
LVO_AVAILMEM    equ -216
LVO_CLOSELIB    equ -414
LVO_FINDTASK    equ -294
LVO_GETMSG      equ -372
LVO_REPLYMSG    equ -378
LVO_WAITPORT    equ -384
LVO_CLOSEWB     equ -78                 ; (intuition)
LVO_OPENWB      equ -210
LVO_CURRENTDIR  equ -126                ; (dos)
PR_MSGPORT      equ $5c                 ; struct Process: pr_MsgPort, pr_CLI
PR_CLI          equ $ac
SM_ARGLIST      equ 36                  ; struct WBStartup: sm_ArgList
LVO_OPENLIB     equ -552
LVO_OPENRES     equ -498
LVO_SETICR      equ -24                 ; (ciaa.resource)
LEV2_MAX        equ 16                  ; (lev2) the system's servers called per VBL at most
LVO_CACHECLEARU equ -636
LVO_CACHECONTROL equ -648
CACRF_ENABLEI   equ $1
CACRF_IBURST    equ $10
CACRF_ENABLED   equ $100
CACRF_DBURST    equ $1000
GFX_ACTIVIEW    equ 34
GFX_COPINIT     equ 38
GFX_LOFLIST     equ 50                  ; (gb_LOFlist: the list graphics' VBL loads)
GFX_CHIPREV     equ 236
LVO_LOADVIEW    equ -222
LVO_WAITBLIT    equ -228
LVO_WAITTOF     equ -270
LVO_OWNBLITTER  equ -456
LVO_DISOWNBLIT  equ -462
LVO_OPEN        equ -30
LVO_CLOSE       equ -36
LVO_READ        equ -42
LVO_WRITE       equ -48
LVO_OUTPUT      equ -60
MODE_OLDFILE    equ 1005
MODE_NEWFILE    equ 1006
MEMF_ANY        equ 0
MEMF_CHIP       equ 2
MEMF_FAST       equ 4
MEMF_CLEAR      equ $10000
MEMF_LARGEST    equ $20000

; ---- custom chips
CUSTOM          equ $dff000
DMACONR         equ $002
VPOSR           equ $004
VHPOSR          equ $006
JOY0DAT         equ $00a
JOY1DAT         equ $00c
INTENAR         equ $01c
INTREQR         equ $01e
COP1LC          equ $080
COPJMP1         equ $088
DMACON          equ $096
INTENA          equ $09a
INTREQ          equ $09c
FMODE           equ $1fc
LISAID          equ $07c

; AttnFlags bits
AFB_68010       equ 0
AFB_68020       equ 1
AFB_68030       equ 2
AFB_68040       equ 3
AFB_68060       equ 7

        include "config.i"

        section text,code

start:
        move.l  a0,cli_args             ; (the CLI's arguments: a0 = text, d0 = length)
        move.l  d0,cli_len
        move.l  4.w,a6
        move.l  a6,execbase
        sub.l   a1,a1                   ; started from the Workbench (its icon): its message
        jsr     LVO_FINDTASK(a6)        ;  taken (replied when quitting), no arguments
        move.l  d0,a4
        tst.l   PR_CLI(a4)
        bne.s   .cli
        lea     PR_MSGPORT(a4),a0
        jsr     LVO_WAITPORT(a6)
        lea     PR_MSGPORT(a4),a0
        jsr     LVO_GETMSG(a6)
        move.l  d0,wb_msg
        clr.l   cli_len
.cli:   lea     dosname(pc),a1
        moveq   #36,d0
        jsr     LVO_OPENLIB(a6)
        move.l  d0,dosbase
        beq     .nodos
        move.l  wb_msg,d0               ; (from the Workbench: its directory the current one,
        beq.s   .nwd                    ;  for DATA/)
        move.l  d0,a0
        move.l  SM_ARGLIST(a0),a0
        move.l  (a0),d1                 ; (wa_Lock)
        move.l  dosbase,a6
        jsr     LVO_CURRENTDIR(a6)
        move.l  d0,old_dir
        move.w  #1,dir_set
        move.l  execbase,a6
.nwd:   lea     gfxname(pc),a1
        moveq   #39,d0                  ; AGA graphics (3.0+)
        jsr     LVO_OPENLIB(a6)
        move.l  d0,gfxbase
        beq     .nogfx
        lea     intname(pc),a1          ; (none: the Workbench stays)
        moveq   #36,d0
        jsr     LVO_OPENLIB(a6)
        move.l  d0,intbase
        bsr     machine_info
        ifd     NO_AGA_CHECK
        bra.s   .aga
        endc
        tst.w   is_aga
        bne.s   .aga
        lea     msg_noaga(pc),a0
        bsr     print
        bra     .close
.aga:
        ifd     NO_WBCLOSE              ; (the measure: the Workbench left open)
        bra.s   .nwb
        endc
        move.l  intbase,d0              ; the Workbench closed: its screen's chip RAM ours
        beq.s   .nwb                    ;  (refused while another program's window is on it,
        move.l  d0,a6                   ;  as the Shell's that started us: it stays)
        jsr     LVO_CLOSEWB(a6)
        move.l  d0,wb_closed
.nwb:
        bsr     prepare
        tst.l   d0
        bne.s   .close
        ifd     OWN_FLOW                ; (the game: takeover / restore around each part,
        bsr     game                    ;  the OS alive between them to load files)
        else
        bsr     takeover
        bsr     main
        bsr     restore
        endc
        bsr     finish
.close:
        bsr     free_all                ; (also when prepare had too little: what it took)
        tst.l   wb_closed               ; the Workbench back
        beq.s   .nwo
        move.l  intbase,a6
        jsr     LVO_OPENWB(a6)
.nwo:   move.l  execbase,a6
        move.l  intbase,d0
        beq.s   .nint
        move.l  d0,a1
        jsr     LVO_CLOSELIB(a6)
.nint:  move.l  gfxbase,a1
        jsr     LVO_CLOSELIB(a6)
.nogfx: move.l  dosbase,a6
        move.l  con_fh,d1               ; (the messages' window, from the Workbench)
        beq.s   .ncon
        jsr     LVO_CLOSE(a6)
.ncon:  tst.w   dir_set
        beq.s   .nd
        move.l  old_dir,d1
        jsr     LVO_CURRENTDIR(a6)
.nd:    move.l  execbase,a6
        move.l  dosbase,a1
        jsr     LVO_CLOSELIB(a6)
.nodos: move.l  wb_msg,d0               ; (the Workbench's message replied, under Forbid: our
        beq.s   .nwm                    ;  code unloaded only after we return)
        move.l  execbase,a6
        jsr     LVO_FORBID(a6)
        move.l  wb_msg,a1
        jsr     LVO_REPLYMSG(a6)
.nwm:   moveq   #0,d0
        rts

; ---- machine: CPU, fast RAM, AGA
machine_info:
        move.l  execbase,a6
        move.w  EXEC_ATTN(a6),d0
        moveq   #20,d1
        btst    #AFB_68030,d0
        beq.s   .c1
        moveq   #30,d1
.c1:    btst    #AFB_68040,d0
        beq.s   .c2
        moveq   #40,d1
.c2:    btst    #AFB_68060,d0
        beq.s   .c3
        moveq   #60,d1
.c3:    move.w  d1,cpu_type
        move.l  #MEMF_FAST,d1
        jsr     LVO_AVAILMEM(a6)
        move.l  d0,fast_free
        ; AGA: Lisa answers $f8 in the low byte of LISAID (OCS / ECS: bus noise); the
        ; graphics.library flag is not reliable (not set by every Kickstart 3.x)
        moveq   #0,d0
        moveq   #16-1,d1
.lisa:  move.w  CUSTOM+LISAID,d2
        cmp.b   #$f8,d2
        bne.s   .nolisa
        dbf     d1,.lisa
        moveq   #-1,d0
.nolisa:
        move.w  d0,is_aga
        rts

; ---- console text (OS alive): a0 = zero-terminated string
print:
        movem.l d2-d3/a2/a6,-(sp)
        move.l  a0,a2
        moveq   #-1,d3
.len:   addq.l  #1,d3
        tst.b   (a0)+
        bne.s   .len
        move.l  dosbase,a6
        jsr     LVO_OUTPUT(a6)
        move.l  d0,d1
        bne.s   .w
        move.l  con_fh,d1               ; (none: started from the Workbench: a window)
        bne.s   .w
        lea     con_name(pc),a0
        move.l  a0,d1
        move.l  #MODE_NEWFILE,d2
        jsr     LVO_OPEN(a6)
        move.l  d0,con_fh
        move.l  d0,d1
        beq.s   .out
.w:     move.l  a2,d2                   ; (d3 = the length)
        jsr     LVO_WRITE(a6)
.out:   movem.l (sp)+,d2-d3/a2/a6
        rts

; ---- write a file (OS alive): a0 = name, a1 = data, d0 = length; d0 = 0 if done
write_file:
        movem.l d2-d4/a2-a3/a6,-(sp)
        move.l  a1,a2
        move.l  d0,d4
        move.l  dosbase,a6
        move.l  a0,d1
        move.l  #MODE_NEWFILE,d2
        jsr     LVO_OPEN(a6)
        move.l  d0,d3
        beq.s   .fail
        move.l  d3,d1
        move.l  a2,d2
        move.l  d4,d3
        move.l  d0,a3
        jsr     LVO_WRITE(a6)
        move.l  a3,d1
        jsr     LVO_CLOSE(a6)
        moveq   #0,d0
        bra.s   .out
.fail:  moveq   #-1,d0
.out:   movem.l (sp)+,d2-d4/a2-a3/a6
        rts

; ---- read a whole file (OS alive): a0 = name, a1 = buffer, d0 = max length; d0 = length
; read, -1 if not found
read_file:
        movem.l d2-d4/a2-a3/a6,-(sp)
        move.l  a1,a2
        move.l  d0,d4
        move.l  dosbase,a6
        move.l  a0,d1
        move.l  #MODE_OLDFILE,d2
        jsr     LVO_OPEN(a6)
        move.l  d0,a3
        tst.l   d0
        beq.s   .fail
        move.l  a3,d1
        move.l  a2,d2
        move.l  d4,d3
        jsr     LVO_READ(a6)
        move.l  d0,d4
        move.l  a3,d1
        jsr     LVO_CLOSE(a6)
        move.l  d4,d0
        bra.s   .out
.fail:  moveq   #-1,d0
.out:   movem.l (sp)+,d2-d4/a2-a3/a6
        rts

; ---- memory (OS alive): d0 = size, d1 = flags; d0 = block or 0. Every block is listed and
; given back by free_all when the program ends (start's .close). Never AllocMem directly: a
; block not given back stays lost until a reboot (Velocity AGA before 0.9.7: 1 MB of chip RAM
; per launch, "not enough memory" at the second launch on a plain A1200).
alloc:
        movem.l d2/a6,-(sp)
        move.l  d0,d2
        move.l  execbase,a6
        jsr     LVO_ALLOCMEM(a6)
        tst.l   d0
        beq.s   .out
        lea     mem_list,a0
        move.w  mem_count,d1
        cmp.w   #MEM_SLOTS,d1
        bhs.s   .out
        lsl.w   #3,d1
        move.l  d0,(a0,d1.w)
        move.l  d2,4(a0,d1.w)
        addq.w  #1,mem_count
.out:   movem.l (sp)+,d2/a6
        rts

free_all:
        move.l  execbase,a6
        lea     mem_list,a2
        move.w  mem_count,d2
        bra.s   .next
.loop:  move.l  (a2)+,a1
        move.l  (a2)+,d0
        jsr     LVO_FREEMEM(a6)
.next:  dbf     d2,.loop
        clr.w   mem_count
        rts

; ---- take-over: the OS stopped, our copper list, interrupts and keyboard
takeover:
        move.l  gfxbase,a6
        tst.w   lof_ours                ; (our list shown since restore: no view, left alone)
        bne.s   .vk
        tst.w   view_saved              ; (the OS's view: the first takeover's; os_black
        bne.s   .vs                     ;  between them leaves none loaded)
        move.l  GFX_ACTIVIEW(a6),old_view
        move.w  #1,view_saved
.vs:
        sub.l   a1,a1
        jsr     LVO_LOADVIEW(a6)
        jsr     LVO_WAITTOF(a6)
        jsr     LVO_WAITTOF(a6)
.vk:    jsr     LVO_OWNBLITTER(a6)
        jsr     LVO_WAITBLIT(a6)
        move.l  execbase,a6
        ; caches on (nothing turns them on at boot without SetPatch): instructions, and
        ; data where the OS allows it (fast RAM; chip RAM is never cached)
        move.l  #CACRF_ENABLEI|CACRF_IBURST|CACRF_ENABLED|CACRF_DBURST,d0
        move.l  d0,d1
        jsr     LVO_CACHECONTROL(a6)
        move.l  d0,old_cache
        jsr     LVO_FORBID(a6)
        moveq   #0,d0
        btst    #AFB_68010,EXEC_ATTN+1(a6)
        beq.s   .novbr
        lea     get_vbr(pc),a5
        jsr     LVO_SUPERVISOR(a6)
.novbr: move.l  d0,vbr
        lea     CUSTOM,a5
        moveq   #-1,d1                  ; (keep_aud: the music's channels and interrupts
        tst.w   keep_aud                ;  left running, not the OS's to restore)
        beq.s   .ka
        move.w  #~$0780,d1
.ka:    move.w  INTENAR(a5),d0
        and.w   d1,d0
        or.w    #$8000,d0
        move.w  d0,old_intena
        move.w  DMACONR(a5),d0
        tst.w   keep_aud
        beq.s   .kd
        and.w   #~$000f,d0
.kd:    or.w    #$8000,d0
        move.w  d0,old_dmacon
        move.w  #$7fff,d0
        and.w   d1,d0
        move.w  d0,INTENA(a5)
        and.w   #~$0004,d0              ; (SOFTINT kept: exec's queued ones would never run)
        move.w  d0,INTREQ(a5)
        move.w  d0,INTREQ(a5)
        move.w  #$7fff,d0
        tst.l   keep_cop                ; (keep_cop: the display left on, as it is: the page
        beq.s   .dm                     ;  stays shown, no flash)
        move.w  #$7c7f,d0               ; (all but DMAEN, BPLEN, COPEN)
.dm:    tst.w   keep_aud
        beq.s   .dm2
        and.w   #~$000f,d0
.dm2:   move.w  d0,DMACON(a5)
        bsr     spr_disarm
        tst.w   lof_ours                ; (graphics' LOFlist back, its VBL stopped)
        beq.s   .nl
        clr.w   lof_ours
        move.l  gfxbase,a0
        move.l  old_lof,GFX_LOFLIST(a0)
.nl:    move.l  vbr,a0
        move.l  $68(a0),old_lev2
        move.l  $6c(a0),old_lev3
        clr.w   lev2_n
        clr.b   ciaa_lost
        move.l  #lev2,$68(a0)
        move.l  #lev3,$6c(a0)
        lea     rawkeys,a0
        moveq   #128/4-1,d0
.clr:   clr.l   (a0)+
        dbf     d0,.clr
        ifd     ATARI_KEYS              ; (and the Atari scancodes': a key released while
        lea     keys,a0                 ;  the OS had it, Esc leaving a part, stayed down)
        moveq   #128/4-1,d0
.clk:   clr.l   (a0)+
        dbf     d0,.clk
        endc
        move.l  #blank_copper,d0        ; (keep_cop: that copper list, not the black one)
        tst.l   keep_cop
        beq.s   .bc
        move.l  keep_cop,d0
.bc:    move.l  d0,COP1LC(a5)
        tst.l   keep_cop                ; (keep_cop: that list runs already; a restart
        bne.s   .nj                     ;  mid-frame showed the page's top lower down)
        move.w  d0,COPJMP1(a5)
.nj:
        move.w  #$0003,FMODE(a5)
        move.w  #$83c0,DMACON(a5)       ; DMAEN BPLEN COPEN BLTEN
        move.w  #$c028,INTENA(a5)       ; VERTB, PORTS (keyboard)
        rts

get_vbr:
        movec   vbr,d0
        rte

get_cacr:
        movec   cacr,d0
        rte

restore:
        lea     CUSTOM,a5
        move.w  #$7fff,d0               ; (keep_aud: the music goes on while the OS loads
        tst.w   keep_aud                ;  files: its channels, its level 4 interrupt)
        beq.s   .ka
        move.w  #$787f,d0
.ka:    move.w  d0,INTENA(a5)
        and.w   #~$0004,d0              ; (SOFTINT: a driver's, from lev2's system servers)
        move.w  d0,INTREQ(a5)
        move.w  d0,INTREQ(a5)
        ifd     SPR_ARM                 ; (test: the DMA cut while the beam is at line
.sa:    move.l  4(a5),d0                ;  SPR_ARM, inside a sprite shown: spr_disarm's check)
        lsr.l   #8,d0
        and.w   #$1ff,d0
        cmp.w   #SPR_ARM,d0
        bne.s   .sa
        endc
        move.w  #$7fff,d0
        tst.l   keep_cop                ; (keep_cop: the display left on, no flash)
        beq.s   .dm
        move.w  #$7c7f,d0
.dm:    tst.w   keep_aud
        beq.s   .dm2
        and.w   #~$000f,d0
.dm2:   move.w  d0,DMACON(a5)
        bsr     spr_disarm
        move.l  vbr,a0
        move.l  old_lev2,$68(a0)
        move.l  old_lev3,$6c(a0)
        move.l  gfxbase,a6
        move.l  keep_cop,d1             ; d1 = our list to show while the OS is alive:
        bne.s   .kc                     ;  keep_cop (FMODE 3: a file loaded with our page
        move.w  #0,FMODE(a5)            ;  shown), or with os_black the black one; else 0
        tst.w   os_black
        beq.s   .ki
        move.l  #blank_copper,d1
        bra.s   .kc
.ki:    move.l  GFX_COPINIT(a6),COP1LC(a5)
        move.w  d0,COPJMP1(a5)
        bra.s   .kl
.kc:    move.w  #1,lof_ours             ; (graphics' VBL loads COP1LC from LOFlist: ours
        move.l  GFX_LOFLIST(a6),old_lof ;  meanwhile, before its interrupt is back; takeover
        move.l  d1,GFX_LOFLIST(a6)      ;  puts its own back. No LoadView(0): no view since
        move.l  d1,COP1LC(a5)           ;  the first takeover's, and it showed a frame of
.kl:    move.w  old_dmacon,d0           ;  graphics' own list, white over our page)
        tst.w   lof_ours
        beq.s   .kd
        and.w   #~$0020,d0              ; (no sprites: the OS's pointer; bitplanes, copper)
        or.w    #$8180,d0
.kd:    move.w  d0,DMACON(a5)
        move.w  old_intena,INTENA(a5)
        moveq   #0,d0                   ; the CIA-A interrupts lev2 took from the system (its
        move.b  ciaa_lost,d0            ;  timers: a request of timer.device never ended, a
        beq.s   .nci                    ;  driver waiting for it): given back
        move.l  d0,-(sp)
        move.l  execbase,a6
        lea     ciaaname(pc),a1
        jsr     LVO_OPENRES(a6)
        move.l  (sp)+,d1
        tst.l   d0
        beq.s   .ncr
        move.l  d0,a6
        move.w  d1,d0
        or.w    #$80,d0
        jsr     LVO_SETICR(a6)
.ncr:   lea     CUSTOM,a5
        move.l  gfxbase,a6
.nci:
        tst.w   lof_ours
        bne.s   .wt
        move.l  old_view,a1
        jsr     LVO_LOADVIEW(a6)
        clr.w   view_saved
.wt:    jsr     LVO_WAITTOF(a6)
        jsr     LVO_WAITTOF(a6)
        jsr     LVO_DISOWNBLIT(a6)
        move.l  execbase,a6
        jsr     LVO_PERMIT(a6)
        move.l  old_cache,d0
        move.l  #CACRF_ENABLEI|CACRF_IBURST|CACRF_ENABLED|CACRF_DBURST,d1
        jsr     LVO_CACHECONTROL(a6)
        rts

; ---- interrupts
lev3:   btst    #5,CUSTOM+INTREQR+1
        beq     .ack
        addq.l  #1,vbl_count
        clr.w   lev2_n                  ; (level 2 on again, if lev2 cut it: always written, a
        move.w  #$8008,CUSTOM+INTENA    ;  VBL can come between its count and its cut)
        ifd     INT2_TEST               ; (test: a device holding INT2 from that VBL on: a
        cmp.l   #INT2_TEST,vbl_count    ;  command to the A1200's IDE drive, its status not
        bne.s   .nide                   ;  read; scripts/int2test.sh)
        bsr     int2_raise
.nide:
        endc
        move.l  a0,-(sp)
        move.l  vbl_hook,a0
        cmp.l   #0,a0
        beq.s   .nohook
        movem.l d0-d7/a1-a6,-(sp)
        jsr     (a0)
        movem.l (sp)+,d0-d7/a1-a6
.nohook:
        move.l  (sp)+,a0
.ack:   move.w  #$0070,CUSTOM+INTREQ    ; VERTB COPER BLIT (twice: A4000 bus)
        move.w  #$0070,CUSTOM+INTREQ
        rte

        ifd     INT2_TEST
int2_raise:
        move.b  #0,$da1018              ; (device control: its interrupt on)
        move.b  #$a0,$da001a            ; (drive 0)
        move.b  #$ec,$da001e            ; IDENTIFY
        or.b    #$80,$daa000            ; (Gayle: the IDE interrupt on)
        rts
        endc

; Level 2 is shared: the keyboard (CIA-A), and any card or disk controller on INT2 (an A4000's
; IDE, SCSI, network, USB). Its line stays held until its own driver clears it: taken by us
; alone, the interrupt came back for ever, the program stopped, the music (level 4) going on (a
; 68060 A4000, 2026-12-21). So what is not CIA-A's goes to the system's own handler (exec's
; servers), and, if none clears it, the interrupt is cut until the next VBL.
lev2:   movem.l d0-d1/a0,-(sp)
        move.b  $bfed01,d0              ; CIA-A ICR (read clears it)
        move.b  d0,d1
        and.b   #$17,d1                 ; (the system's timers, alarm, FLAG: restore)
        or.b    d1,ciaa_lost
        btst    #3,d0                   ; serial port: a key
        bne.s   .key
        tst.b   d0
        bmi     .ack                    ; (another CIA-A source)
        addq.w  #1,lev2_n
        cmp.w   #LEV2_MAX,lev2_n
        blo.s   .sys
        move.w  #$0008,CUSTOM+INTENA    ; (too many in this VBL)
        bra     .ack
.sys:
        ifd     INT2_NOSYS              ; (test: no driver clears it, the cut alone)
        bra     .ack
        endc
        movem.l (sp)+,d0-d1/a0
        move.l  old_lev2,-(sp)          ; (it acknowledges INTREQ and ends with rte)
        rts
.key:
        move.b  $bfec01,d0
        bset    #6,$bfee01              ; handshake: SP output, low
        not.b   d0
        ror.b   #1,d0                   ; raw key code, bit 7 = released
        moveq   #0,d1
        move.b  d0,d1
        and.w   #$7f,d1
        lea     rawkeys,a0
        tst.b   d0
        smi     d0
        not.b   d0                      ; $ff pressed, 0 released
        move.b  d0,(a0,d1.w)
        move.b  d1,last_key
        ifd     ATARI_KEYS              ; (code from the Falcon reads keys[] by Atari scancode)
        lea     atari_key,a0
        move.b  (a0,d1.w),d1
        beq.s   .na
        lea     keys,a0
        move.b  d0,(a0,d1.w)
.na:
        endc
        moveq   #3-1,d1                 ; >= 85 us: three raster lines
.hs:    move.b  CUSTOM+VHPOSR,d0
.hs1:   cmp.b   CUSTOM+VHPOSR,d0
        beq.s   .hs1
        dbf     d1,.hs
        bclr    #6,$bfee01
.ack:   move.w  #$0008,CUSTOM+INTREQ
        move.w  #$0008,CUSTOM+INTREQ
        movem.l (sp)+,d0-d1/a0
        rte

; ---- time: d0 = raster lines since the start (64 us each), from the VBL count and the beam
now_lines:
        movem.l d1-d2,-(sp)
.again: move.l  vbl_count,d1
        move.l  CUSTOM+VPOSR,d0
        cmp.l   vbl_count,d1
        bne.s   .again
        lsr.l   #8,d0
        and.l   #$1ff,d0
        mulu.l  #313,d1                 ; PAL frame (short frames: 312, 0.3 %)
        add.l   d1,d0
        movem.l (sp)+,d1-d2
        rts

; ---- the 8 sprites disarmed (a5 = CUSTOM). Their DMA cut while the beam is in one leaves it
; armed: its last line shown on every line from then on (black bars down the screen, seen on a
; real Amiga with a 68030 in Velocity AGA 0.9.5). A write to SPRxCTL disarms it. Our copper lists without sprites do it too,
; at the top of each frame (COP_NOSPR).
spr_disarm:
        move.w  #0,$142(a5)
        move.w  #0,$14a(a5)
        move.w  #0,$152(a5)
        move.w  #0,$15a(a5)
        move.w  #0,$162(a5)
        move.w  #0,$16a(a5)
        move.w  #0,$172(a5)
        move.w  #0,$17a(a5)
        rts

NOSPR_SIZE      equ     9*4
COP_NOSPR       macro                   ; into the copper list (a0)+: no sprite DMA, disarmed
        move.l  #$00960020,(a0)+
        move.l  #$01420000,(a0)+
        move.l  #$014a0000,(a0)+
        move.l  #$01520000,(a0)+
        move.l  #$015a0000,(a0)+
        move.l  #$01620000,(a0)+
        move.l  #$016a0000,(a0)+
        move.l  #$01720000,(a0)+
        move.l  #$017a0000,(a0)+
        endm

; ---- wait for the next vertical blank
wait_vbl:
        move.l  vbl_count,d0
.w:     cmp.l   vbl_count,d0
        beq.s   .w
        rts

; ---- a copper list: palette of 256 colours. a0 = copper list position, a1 = palette (256 x
; R,G,B bytes); a0 = after it. 8 banks of 32: the high nibbles, then the low nibbles (LOCT).
copper_palette:
        movem.l d0-d5/a1,-(sp)
        moveq   #0,d5                   ; bank
.bank:  move.w  d5,d0
        ror.w   #3,d0                   ; bank << 13
        or.w    #$0c20,d0               ; BPLCON3: PF2OF 3, BRDRBLNK
        move.w  #$0106,(a0)+
        move.w  d0,(a0)+
        move.l  a1,-(sp)
        moveq   #2-1,d4                 ; high then low nibbles
.half:  move.w  #$0180,d3
        moveq   #32-1,d2
.col:   move.w  d3,(a0)+
        addq.w  #2,d3
        moveq   #0,d0
        move.b  (a1)+,d0
        moveq   #0,d1
        move.b  (a1)+,d1
        tst.w   d4
        bne.s   .hi1
        and.w   #$f,d0                  ; low nibbles
        lsl.w   #8,d0
        and.w   #$f,d1
        lsl.w   #4,d1
        or.w    d1,d0
        move.b  (a1)+,d1
        and.w   #$f,d1
        bra.s   .put
.hi1:   and.w   #$f0,d0
        lsl.w   #4,d0
        and.w   #$f0,d1
        or.w    d1,d0
        move.b  (a1)+,d1
        lsr.b   #4,d1
.put:   or.w    d1,d0
        move.w  d0,(a0)+
        dbf     d2,.col
        tst.w   d4
        beq.s   .done
        move.l  (sp),a1                 ; the same 32 colours again, low nibbles
        move.w  d5,d0
        ror.w   #3,d0
        or.w    #$0e20,d0               ; LOCT
        move.w  #$0106,(a0)+
        move.w  d0,(a0)+
.done:  dbf     d4,.half
        addq.l  #4,sp
        addq.w  #1,d5
        cmp.w   #8,d5
        blo     .bank
        movem.l (sp)+,d0-d5/a1
        rts

; ---- a copper list: bitplane pointers. a0 = position, d0 = first plane, d1 = plane size
copper_planes:
        movem.l d0/d2-d3,-(sp)
        move.w  #$00e0,d3
        moveq   #8-1,d2
.pl:    move.w  d3,(a0)+
        swap    d0
        move.w  d0,(a0)+
        addq.w  #2,d3
        move.w  d3,(a0)+
        swap    d0
        move.w  d0,(a0)+
        addq.w  #2,d3
        add.l   d1,d0
        dbf     d2,.pl
        movem.l (sp)+,d0/d2-d3
        rts

        ifd     ATARI_KEYS
; Amiga raw key code -> Atari scancode (0: none): digits, letters, Return, Space, Esc,
; arrows, F1-F10, Help, shifts, Ctrl, Alt.
atari_key:
        dc.b    $00,$02,$03,$04,$05,$06,$07,$08,$09,$0a,$0b,$0c,$0d,$00,$00,$00
        dc.b    $10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$1a,$1b,$00,$00,$00,$00
        dc.b    $1e,$1f,$20,$21,$22,$23,$24,$25,$26,$27,$28,$00,$00,$00,$00,$00
        dc.b    $00,$2c,$2d,$2e,$2f,$30,$31,$32,$33,$34,$35,$00,$00,$00,$00,$00
        dc.b    $39,$0e,$0f,$00,$1c,$01,$00,$00,$00,$00,$00,$00,$48,$50,$4d,$4b
        dc.b    $3b,$3c,$3d,$3e,$3f,$40,$41,$42,$43,$44,$00,$00,$00,$00,$00,$62
        dc.b    $2a,$36,$00,$1d,$38,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
        dc.b    $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
        endc
dosname:        dc.b    "dos.library",0
gfxname:        dc.b    "graphics.library",0
intname:        dc.b    "intuition.library",0
ciaaname:       dc.b    "ciaa.resource",0
con_name:       dc.b    "CON:20/40/600/80/"
        GAME_TITLE
        dc.b    "/CLOSE/WAIT",0
msg_noaga:
        GAME_TITLE
        dc.b    " needs an AGA Amiga (A1200, A4000, CD32).",10,0
        even

        section vars,bss
execbase:       ds.l    1
dosbase:        ds.l    1
gfxbase:        ds.l    1
old_view:       ds.l    1
vbr:            ds.l    1
cacr:           ds.l    1
old_cache:      ds.l    1
cacr_game:      ds.l    1
old_lev2:       ds.l    1
old_lev3:       ds.l    1
lev2_n:         ds.w    1               ; (lev2) the system's servers called since the VBL
ciaa_lost:      ds.b    1               ; (lev2) CIA-A interrupts not ours, for restore
                ds.b    1
vbl_count:      ds.l    1
vbl_hook:       ds.l    1
fast_free:      ds.l    1
cli_args:       ds.l    1
wb_msg:         ds.l    1               ; the Workbench's start message (0: from a CLI)
intbase:        ds.l    1
wb_closed:      ds.l    1               ; CloseWorkBench done: OpenWorkBench when quitting
old_dir:        ds.l    1               ; (from the Workbench) the current directory before
dir_set:        ds.w    1
con_fh:         ds.l    1               ; (from the Workbench) the messages' window
lof_ours:       ds.w    1               ; 1: restore left our copper list shown (LOFlist)
view_saved:     ds.w    1               ; old_view taken (takeover)
keep_cop:       ds.l    1               ; restore / takeover: this copper list kept shown
keep_aud:       ds.w    1               ; 1: restore / takeover leave the music playing
old_lof:        ds.l    1               ; (keep_cop) graphics' LOFlist meanwhile
os_black:       ds.w    1               ; 1: restore keeps the screen black (between parts)
cli_len:        ds.l    1
old_intena:     ds.w    1
old_dmacon:     ds.w    1
cpu_type:       ds.w    1
is_aga:         ds.w    1
mem_count:      ds.w    1
MEM_SLOTS       equ 32
mem_list:       ds.l    MEM_SLOTS*2
rawkeys:        ds.b    128             ; key down ($ff) by Amiga raw code
last_key:       ds.b    1
        even
        ifd     ATARI_KEYS
keys:           ds.b    128             ; key down ($ff) by Atari scancode (lev2: atari_key)
        endc

        section chipdata,data_c
        cnop    0,8
blank_copper:
        dc.w    $0100,$0200,$010c,$0000         ; (no planes; BPLCON3, 4 whatever was left)
        dc.w    $0142,0,$014a,0,$0152,0,$015a,0 ; (no sprite left armed: spr_disarm)
        dc.w    $0162,0,$016a,0,$0172,0,$017a,0
        dc.w    $0106,$0000,$0180,$0000         ; colour 0, high then low nibbles
        dc.w    $0106,$0200,$0180,$0000,$0106,$0000
        dc.w    $ffff,$fffe

        section text,code
