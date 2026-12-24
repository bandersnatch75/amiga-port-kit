#!/bin/bash
# Creates a new Amiga AGA port project from the model (template/).
# Usage: new-port.sh FOLDER "Title of the game" [GAME]
#   GAME: name of the program (upper case, letters and digits; default: derived from the folder)
# TOOLS=folder of another Amiga port (e.g. ~/Projets/velocity-amiga): copies its built tools
# (tools/bin) and the owner's Kickstarts and Workbench disk (emu/rom) instead of asking for them;
# the Python venv is always recreated (absolute paths).
set -e
KIT="$(cd "$(dirname "$0")" && pwd)"
DEST="$1"; TITLE="$2"
[ -n "$DEST" ] && [ -n "$TITLE" ] || { sed -n '2,7p' "$0"; exit 1; }
[ -e "$DEST" ] && [ -n "$(ls -A "$DEST" 2>/dev/null)" ] && { echo "$DEST already exists and is not empty" >&2; exit 1; }
GAME="${3:-$(basename "$DEST" | tr '[:lower:]' '[:upper:]' | tr -cd 'A-Z0-9' | cut -c1-12)}"
SLUG="$(basename "$DEST")"
DRAWER="$(printf '%s' "$TITLE" | tr -d '/:*?"')"
mkdir -p "$DEST"
cp -R "$KIT/template/." "$DEST/"
DEST="$(cd "$DEST" && pwd)"
# Known replacements; the other {{...}} remain to be filled in (list at the end)
for f in "$DEST"/CLAUDE.md "$DEST"/readme.txt "$DEST"/Makefile "$DEST"/docs/*.md "$DEST"/src/config.i "$DEST"/scripts/*.sh; do
  sed -i '' -e "s|{{TITLE}}|$TITLE|g" -e "s|{{GAME}}|$GAME|g" -e "s|{{KIT}}|$KIT|g" \
    -e "s|{{SLUG}}|$SLUG|g" -e "s|{{DRAWER}}|$DRAWER|g" "$f"
done
echo "$(git -C "$KIT" describe --tags --always --dirty 2>/dev/null || echo unknown)" > "$DEST/.kit-version"
if [ -n "$TOOLS" ]; then
  mkdir -p "$DEST/tools/bin" "$DEST/emu/rom"
  cp "$TOOLS"/tools/bin/* "$DEST/tools/bin/" 2>/dev/null || true
  for f in kick31.rom kick31-a1200.rom wb31-boot.adf; do
    cp "$TOOLS/emu/rom/$f" "$DEST/emu/rom/" 2>/dev/null || true
  done
fi
"$DEST/scripts/setup-tools.sh"
git -C "$DEST" init -q
echo
echo "Project created: $DEST (program $GAME; kit $(cat "$DEST/.kit-version"))"
echo "To fill in:"; (cd "$DEST" && grep -o "{{[A-Z_]*}}" CLAUDE.md readme.txt docs/*.md | sort -u | sed "s/^/  /")
echo "Then: make && scripts/uae.sh DEMOCHK && tools/venv/bin/python tools-py/shot.py emu/hd/SHOT.BIN shots/demo.png"
echo "(a gradient and a white square; RESULT.TXT: ticks ~500, frames 63 on the plain A1200)."
