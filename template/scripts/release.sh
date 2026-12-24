#!/bin/bash
# The release archive for a real Amiga: build/{{SLUG}}-VERSION.zip =
#   {{DRAWER}}.info (the drawer's icon), {{DRAWER}}/ : {{GAME}} + {{GAME}}.info, README.TXT +
#   README.TXT.info (opened by MultiView), DATA/ (emu/hd/DATA: the files the game loads, no
#   saves, no test files).
#   scripts/release.sh VERSION      (readme.txt must say "version VERSION")
# Before publishing (FRAMEWORK.md, release): the zip unpacked into emu/wbhd and started from the
# Workbench on the plain A1200 and the 030; TWICE=1 scripts/wbtest.sh; the 4 machines of uae.sh.
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
V="$1"; GAME={{GAME}}; DRAWER="{{DRAWER}}"; PROG="${PROG:-$GAME}"   # (PROG=DEMO: try it before the game exists)
[ -n "$V" ] || { echo "usage: release.sh VERSION"; exit 1; }
grep -q "version $V\$" "$ROOT/readme.txt" || { echo "readme.txt does not say version $V"; exit 1; }
cd "$ROOT"
make
[ -f "build/$PROG" ] || { echo "no build/$PROG: the game's program (add its Makefile rule)"; exit 1; }
PY=tools/venv/bin/python
OUT=build/release; rm -rf "$OUT"; mkdir -p "$OUT/$DRAWER"
D="$OUT/$DRAWER"
cp "build/$PROG" "$D/$GAME"
cp "build/$GAME.info" "$D/$GAME.info"
cp readme.txt "$D/README.TXT"
$PY tools-py/make_icon.py --readme "$D/README.TXT.info" > /dev/null
$PY tools-py/make_icon.py --drawer "$OUT/$DRAWER.info" ${ICON_PNG:+--png "$ICON_PNG"} > /dev/null
if [ -d emu/hd/DATA ]; then
  mkdir -p "$D/DATA"
  find emu/hd/DATA -maxdepth 1 -type f ! -name '*.uaem' ! -name '*.SAV' ! -name '.*' -exec cp {} "$D/DATA/" \;
fi
ZIP="$ROOT/build/{{SLUG}}-$V.zip"; rm -f "$ZIP"
(cd "$OUT" && zip -q -X -r "$ZIP" "$DRAWER.info" "$DRAWER")
unzip -l "$ZIP"
echo "$ZIP"
