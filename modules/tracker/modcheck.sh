#!/bin/bash
# Checks the Amiga player on modules: for each NAME, build/data/NAME.MOD copied to
# emu/hd/DATA/TEST.MOD, MODLOG run on the plain A1200 (cycle exact), its per-tick log
# compared with the reference player (tools-py/check_mod.py).
#   scripts/modcheck.sh NAME...       (PLAY=1: then plays the last one in a window)
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
make -s >/dev/null
st=0
for n in "$@"; do
  U=$(echo "$n" | tr a-z A-Z)
  cp "build/data/$U.MOD" emu/hd/DATA/TEST.MOD
  scripts/uae.sh MODLOG a1200 120 >/dev/null
  printf '%s: ' "$U"
  tools/venv/bin/python tools-py/check_mod.py "build/data/$U.MOD" emu/hd/MODLOG.BIN || st=1
done
[ -n "$PLAY" ] && WINDOW=1 scripts/uae.sh MODTEST a1200
exit $st
