; MODTEST - the module player.
;   -DMOD_LOG=1: no sound; the module run MT_TICKS ticks, the state of the 4 channels after
;   each tick written to MODLOG.BIN (tools-py/check_mod.py compares it to modref.py).
;   Otherwise: plays DATA/TEST.MOD (Esc quits; MT_SECONDS then RESULT.TXT).

        ifd     MOD_LOG
MOD_NOHW        equ 1
        endc
MT_TICKS        equ 12000
        ifnd    MT_SECONDS
MT_SECONDS      equ 20
        endc
MOD_MAX         equ 400*1024

        include "amiga.i"
        include "modplay.i"
        include "text.i"

prepare:
        move.l  #MOD_MAX,d0
        move.l  #MEMF_CHIP,d1
        bsr     alloc
        move.l  d0,mod_buf
        beq     .fail
        lea     mod_name(pc),a0
        move.l  mod_buf,a1
        move.l  #MOD_MAX,d0
        bsr     read_file
        tst.l   d0
        bmi     .fail
        move.l  mod_buf,a0
        bsr     mod_init
        ifd     MOD_LOG
        lea     log_buf,a3
        move.w  #MT_TICKS-1,d6
.tick:  bsr     mod_tick
        lea     mod_chans,a4
        moveq   #4-1,d5
.ch:    move.w  CH_OUT(a4),(a3)+
        move.w  CH_VOL(a4),(a3)+
        move.w  CH_TRIG(a4),(a3)+
        move.w  CH_SAMPLE(a4),(a3)+
        move.l  CH_TOFF(a4),(a3)+
        move.l  CH_TLEN(a4),(a3)+
        lea     CH_SIZE(a4),a4
        dbf     d5,.ch
        dbf     d6,.tick
        lea     log_name(pc),a0
        lea     log_buf,a1
        move.l  #MT_TICKS*64,d0
        bsr     write_file
        lea     done_txt(pc),a0
        lea     done_txt(pc),a1
        moveq   #done_end-done_txt,d0
        lea     result_name(pc),a0
        bsr     write_file
        moveq   #1,d0                   ; no take-over
        rts
        else
        moveq   #0,d0
        rts
        endc
.fail:  lea     fail_txt(pc),a1
        moveq   #fail_end-fail_txt,d0
        lea     result_name(pc),a0
        bsr     write_file
        moveq   #1,d0
        bsr     free_all
        moveq   #1,d0
        rts

main:
        bsr     mod_start
        move.w  #MT_SECONDS*50-1,d7
.w:     bsr     wait_vbl
        tst.b   rawkeys+$45
        bne.s   .out
        dbf     d7,.w
.out:   bsr     mod_stop
        rts

finish:
        lea     play_txt(pc),a1
        moveq   #play_end-play_txt,d0
        lea     result_name(pc),a0
        bsr     write_file
        bsr     free_all
        rts

mod_name:       dc.b    "DATA/TEST.MOD",0
log_name:       dc.b    "MODLOG.BIN",0
result_name:    dc.b    "RESULT.TXT",0
done_txt:       dc.b    "MODTEST log written",10
done_end:
fail_txt:       dc.b    "MODTEST: DATA/TEST.MOD not loaded",10
fail_end:
play_txt:       dc.b    "MODTEST played",10
play_end:
        even

        section vars,bss
mod_buf:         ds.l    1
        ifd     MOD_LOG
log_buf:        ds.b    MT_TICKS*64
        endc
