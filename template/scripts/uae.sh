#!/bin/bash
# Runs a program of build/ in FS-UAE, booting from emu/hd (drive DH0: = a folder of the Mac).
#   scripts/uae.sh PROG [MACHINE] [TIMEOUT]
# MACHINE: a1200 (default: 68EC020 14 MHz, 2 MB chip, no fast RAM, cycle exact: THE reference,
#          the only one whose speed counts), a1200-fast (the same + 8 MB fast RAM),
#          030 (68030 + 32 MB fast RAM), 040 (68040), 060 (68060 + 64 MB): not cycle exact,
#          their pictures and behaviour only, never their speed.
# ARGS: the program's arguments. WINDOW=1: interactive (no timeout, the window stays).
# Otherwise the run ends when the program has written RESULT.TXT (or after TIMEOUT seconds,
# default 120): its contents are printed.
# Sound: off for the timed runs and with MUTE=1 (Claude's checks: the owner hears none of
# them); on with WINDOW=1 alone (the owner playing).
# Kickstart: emu/rom/kick31.rom (3.1 40.063: fine under UAE; graphics does not flag AGA with
# it, amiga.i reads LISAID) or else emu/rom/kick31-a1200.rom; KICK=file to choose.
# Only one FS-UAE of this project at a time (run.fs-uae is shared): never start one while the
# owner is trying the game; this script kills only its own (by PID).
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PROG="$1"; MACHINE="${2:-a1200}"; TIMEOUT="${3:-120}"
HD="$ROOT/emu/hd"
[ -n "$PROG" ] || { sed -n '2,17p' "$0"; exit 1; }
[ -f "$ROOT/build/$PROG" ] || { echo "no build/$PROG"; exit 1; }
KICK="${KICK:-$ROOT/emu/rom/kick31.rom}"
[ -f "$KICK" ] || KICK="$ROOT/emu/rom/kick31-a1200.rom"
[ -f "$KICK" ] || { echo "no Kickstart in emu/rom (kick31.rom or kick31-a1200.rom: the owner's)"; exit 1; }
mkdir -p "$HD/S"
cp "$ROOT/build/$PROG" "$HD/"
printf '%s\n' "$PROG${ARGS:+ $ARGS}" > "$HD/S/startup-sequence"
rm -f "$HD/RESULT.TXT"
CFG="$ROOT/emu/run.fs-uae"
{
  echo "[fs-uae]"
  echo "kickstart_file = $KICK"
  echo "hard_drive_0 = $HD"
  echo "floppy_drive_0 ="
  echo "joystick_port_1 = keyboard"
  echo "window_width = 960"
  echo "window_height = 600"
  echo "fullscreen = 0"
  if [ -z "$WINDOW" ] || [ -n "$MUTE" ]; then echo "volume = 0"; echo "uae_sound_output = interrupts"; fi
  echo "base_dir = $ROOT/emu/fs-uae"
  case "$MACHINE" in
    a1200) echo "amiga_model = A1200"; echo "accuracy = 1"; echo "fast_memory = 0" ;;
    a1200-fast) echo "amiga_model = A1200"; echo "accuracy = 1"; echo "fast_memory = 8192" ;;
    030) echo "amiga_model = A1200"; echo "cpu = 68030"; echo "accuracy = 1";
         echo "uae_cpu_multiplier = 14"; echo "zorro_iii_memory = 32768" ;;
    040) echo "amiga_model = A1200"; echo "cpu = 68040"; echo "accuracy = 1";
         echo "uae_cpu_multiplier = 14"; echo "zorro_iii_memory = 32768" ;;
    060) echo "amiga_model = A1200"; echo "cpu = 68060"; echo "uae_cpu_speed = max";
         echo "zorro_iii_memory = 65536" ;;
    *) echo "unknown machine $MACHINE" >&2; exit 1 ;;
  esac
} > "$CFG"
mkdir -p "$ROOT/emu/fs-uae"
/Applications/FS-UAE.app/Contents/MacOS/fs-uae "$CFG" > "$ROOT/emu/fs-uae.log" 2>&1 &
PID=$!
if [ -n "$WINDOW" ]; then wait $PID; git -C "$ROOT" checkout -q emu/hd/S/startup-sequence 2>/dev/null || true; exit 0; fi
for ((i = 0; i < TIMEOUT * 4; i++)); do
  if [ -s "$HD/RESULT.TXT" ]; then sleep 0.5; break; fi
  kill -0 $PID 2>/dev/null || break
  sleep 0.25
done
kill $PID 2>/dev/null || true
wait $PID 2>/dev/null || true
git -C "$ROOT" checkout -q emu/hd/S/startup-sequence 2>/dev/null || true
if [ -s "$HD/RESULT.TXT" ]; then cat "$HD/RESULT.TXT"; else echo "no RESULT.TXT after ${TIMEOUT}s"; exit 1; fi
