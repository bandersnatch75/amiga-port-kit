#!/bin/bash
# A program run on an accelerated A1200 whose IDE drive holds INT2 (from Velocity AGA: a
# tester's A4000 froze, its cards share level 2) (a build with -DINT2_TEST=n,
# amiga.i int2_raise), as an A4000's cards can. Its own copy of emu/hd: runs can go side by side.
#   scripts/int2test.sh PROG [CPU] [TIMEOUT]    CPU: 68030, 68040, 68060 (default)
# -> its RESULT.TXT, or "frozen". Needs emu/rom/kick31-a1200.rom (the IDE driver in ROM).
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PROG="$1"; CPU="${2:-68060}"; TIMEOUT="${3:-60}"
W="$(mktemp -d "${TMPDIR:-/tmp}/int2.XXXXXX")"
trap 'rm -rf "$W"' EXIT
mkdir -p "$W/hd/S" "$W/base"
[ -d "$ROOT/emu/hd/DATA" ] && { cp -cR "$ROOT/emu/hd/DATA" "$W/hd/"; rm -f "$W"/hd/DATA/*.SAV; }
cp "$ROOT/build/$PROG" "$W/hd/"
echo "$PROG" > "$W/hd/S/startup-sequence"
dd if=/dev/zero of="$W/ide.hdf" bs=1m count=8 2>/dev/null
cat > "$W/c.fs-uae" <<C
[fs-uae]
kickstart_file = $ROOT/emu/rom/kick31-a1200.rom
floppy_drive_0 =
hard_drive_0 = $W/hd
hard_drive_1 = $W/ide.hdf
hard_drive_1_controller = ide
hard_drive_1_type = rdb
window_width = 480
window_height = 300
fullscreen = 0
volume = 0
uae_sound_output = interrupts
base_dir = $W/base
amiga_model = A1200
cpu = $CPU
uae_cpu_speed = max
zorro_iii_memory = 65536
C
/Applications/FS-UAE.app/Contents/MacOS/fs-uae "$W/c.fs-uae" > "$W/log" 2>&1 &
PID=$!
for ((i = 0; i < TIMEOUT * 4; i++)); do
  [ -s "$W/hd/RESULT.TXT" ] && { sleep 0.5; break; }
  kill -0 $PID 2>/dev/null || break
  sleep 0.25
done
kill $PID 2>/dev/null || true
for i in 1 2 3 4 5 6 7 8; do kill -0 $PID 2>/dev/null || break; sleep 0.25; done
kill -9 $PID 2>/dev/null || true; wait $PID 2>/dev/null || true
if [ -s "$W/hd/RESULT.TXT" ]; then echo "$PROG $CPU: $(tr '\n' ' ' < "$W/hd/RESULT.TXT")"; else echo "$PROG $CPU: frozen (no RESULT.TXT after ${TIMEOUT}s)"; exit 1; fi
