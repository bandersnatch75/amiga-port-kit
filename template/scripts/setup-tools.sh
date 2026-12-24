#!/bin/bash
# Installs the tools of the project: vasm + vlink (built into tools/bin), the Python venv
# (numpy, pillow). FS-UAE: /Applications/FS-UAE.app (https://fs-uae.net). The Kickstart and
# Workbench files are the owner's (emu/rom, never in the repository): kick31.rom,
# kick31-a1200.rom, wb31-boot.adf.
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$ROOT/tools/src" "$ROOT/tools/bin" "$ROOT/emu/rom"
cd "$ROOT/tools/src"
[ -x "$ROOT/tools/bin/vasmm68k_mot" ] || {
  curl -fsSL http://sun.hasenbraten.de/vasm/release/vasm.tar.gz | tar xz
  make -C vasm CPU=m68k SYNTAX=mot -j8 >/dev/null && cp vasm/vasmm68k_mot "$ROOT/tools/bin/"; }
[ -x "$ROOT/tools/bin/vlink" ] || {
  curl -fsSL http://sun.hasenbraten.de/vlink/release/vlink.tar.gz | tar xz
  make -C vlink -j8 >/dev/null && cp vlink/vlink "$ROOT/tools/bin/"; }
echo "Tools OK"
[ -x "$ROOT/tools/venv/bin/python" ] || {
  python3 -m venv "$ROOT/tools/venv" && "$ROOT/tools/venv/bin/pip" install -q pillow numpy; }
echo "Python venv OK"
[ -x /Applications/FS-UAE.app/Contents/MacOS/fs-uae ] || echo "FS-UAE missing: /Applications/FS-UAE.app"
for f in kick31.rom kick31-a1200.rom wb31-boot.adf; do
  [ -f "$ROOT/emu/rom/$f" ] || echo "emu/rom/$f missing (the owner's: copy it there)"
done
