#!/bin/bash
# A program started from the Workbench, as by its icon, on a plain A1200 (Kickstart 3.1 40.068,
# Workbench 3.1 booted). From the Workbench there is ~50 KB less chip RAM than from the Shell:
# check there before every release (Velocity AGA 0.9.5 lost its sound effects there only).
# emu/wbhd is made from the Workbench 3.1 boot disk's C and libs (emu/rom/wb31-boot.adf,
# emu/rom/kick31-a1200.rom: the owner's, never in the repository); LoadWB, then build/WBRUN
# starts PROG with a WBStartup message (WBRun is not in 3.1) and waits for its end.
#   scripts/wbtest.sh PROG [TIMEOUT]   -> its RESULT.TXT (a test build that quits by itself)
#   TWICE=1 scripts/wbtest.sh PROG     -> started twice from one boot, `Avail FLUSH` before,
#       between and after: the free chip and fast RAM must be the same each time, within
#       4 KB (the system's own small blocks move: 1.6 KB seen with the kit's DEMOCHK;
#       memory not given back stays lost until a reboot). MACHINE=030: a 68030 with fast RAM.
#   WINDOW=1 scripts/wbtest.sh PROG    -> by hand, with sound: the Workbench only, PROG and its
#       icon on the drive "wbhd" (double-click it), nothing started.
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PROG="$1"; TIMEOUT="${2:-150}"
WB="$ROOT/emu/wbhd"
[ -n "$PROG" ] || { sed -n '2,16p' "$0"; exit 1; }
[ -f "$ROOT/build/$PROG" ] || { echo "no build/$PROG"; exit 1; }
[ -f "$ROOT/emu/rom/wb31-boot.adf" ] || { echo "no emu/rom/wb31-boot.adf"; exit 1; }
[ -f "$ROOT/emu/rom/kick31-a1200.rom" ] || { echo "no emu/rom/kick31-a1200.rom"; exit 1; }
if [ ! -d "$WB/C" ]; then
  "$ROOT/tools/venv/bin/python" "$ROOT/tools-py/adf_extract.py" "$ROOT/emu/rom/wb31-boot.adf" "$WB" C libs
fi
mkdir -p "$WB/S"
rm -rf "$WB/DATA"
[ -d "$ROOT/emu/hd/DATA" ] && cp -R "$ROOT/emu/hd/DATA" "$WB/"
rm -f "$WB"/DATA/*.uaem "$WB"/DATA/*.SAV "$WB/RESULT.TXT" "$WB/MEM.TXT" "$WB/DONE.TXT" "$WB/WBRUN"
cp "$ROOT/build/$PROG" "$WB/$PROG"
ICON="$(ls "$ROOT"/build/*.info 2>/dev/null | head -1)"
[ -n "$ICON" ] && cp "$ICON" "$WB/$PROG.info"
WAITFOR=RESULT.TXT
if [ -n "$WINDOW" ]; then
  RUN=""; SOUND=""
else
  SOUND=$'volume = 0\nuae_sound_output = interrupts'
  cp "$ROOT/build/WBRUN" "$WB/"
  if [ -n "$TWICE" ]; then
    A='C:Avail FLUSH >>MEM.TXT\n'      # (after C:Wait: LoadWB returns before its windows open)
    RUN="C:Wait 5\n${A}WBRUN $PROG\n${A}WBRUN $PROG\n${A}Echo >DONE.TXT done\n"
    WAITFOR=DONE.TXT
  else
    RUN="Run >NIL: <NIL: WBRUN $PROG\n"
  fi
fi
printf "C:SetPatch QUIET\nC:MakeDir RAM:ENV RAM:T\nAssign ENV: RAM:ENV\nAssign T: RAM:T\nC:LoadWB\n${RUN}EndCLI >NIL:\n" > "$WB/S/startup-sequence"
case "${MACHINE:-a1200}" in
  a1200) CPU=$'accuracy = 1\nfast_memory = 0' ;;
  030) CPU=$'cpu = 68030\naccuracy = 1\nuae_cpu_multiplier = 14\nzorro_iii_memory = 32768' ;;
  *) echo "MACHINE: a1200 or 030"; exit 1 ;;
esac
CFG="$ROOT/emu/wb.fs-uae"
cat > "$CFG" <<CONF
[fs-uae]
kickstart_file = $ROOT/emu/rom/kick31-a1200.rom
floppy_drive_0 =
hard_drive_0 = $WB
joystick_port_1 = keyboard
window_width = 960
window_height = 600
fullscreen = 0
$SOUND
base_dir = $ROOT/emu/fs-uae
amiga_model = A1200
$CPU
CONF
/Applications/FS-UAE.app/Contents/MacOS/fs-uae "$CFG" > "$ROOT/emu/fs-uae.log" 2>&1 &
PID=$!
if [ -n "$WINDOW" ]; then wait $PID; exit 0; fi
for ((i = 0; i < TIMEOUT * 4; i++)); do
  if [ -s "$WB/$WAITFOR" ]; then sleep 0.5; break; fi
  kill -0 $PID 2>/dev/null || break
  sleep 0.25
done
kill $PID 2>/dev/null || true
wait $PID 2>/dev/null || true
if [ -n "$TWICE" ]; then
  [ -s "$WB/DONE.TXT" ] || { echo "not finished after ${TIMEOUT}s"; cat "$WB/MEM.TXT" 2>/dev/null; exit 1; }
  echo "free memory: before, after the 1st run, after the 2nd (bytes)"
  for t in chip fast; do
    echo "$t: $(grep -i "^$t" "$WB/MEM.TXT" | awk '{printf "%s ", $2}')"
  done
  [ -s "$WB/RESULT.TXT" ] && cat "$WB/RESULT.TXT"
  for t in chip fast; do
    grep -i "^$t" "$WB/MEM.TXT" | awk '{gsub(",", "", $2); v = $2 + 0; if (NR == 1 || v < lo) lo = v;
      if (NR == 1 || v > hi) hi = v} END {exit (hi - lo > 4096)}' || { echo "$t memory not given back"; exit 1; }
  done
  exit 0
fi
if [ -s "$WB/RESULT.TXT" ]; then cat "$WB/RESULT.TXT"; else echo "no RESULT.TXT after ${TIMEOUT}s"; exit 1; fi
