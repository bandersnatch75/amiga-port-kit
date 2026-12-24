# Every variant compared to the pixel

- The method: `~/Projets/atari-port-kit/techniques/reference-renderers.md`.
- The source game's Python reference renderer (the Falcon's `track_ref.py`) run at the Amiga's
  view and detail, compared to the Amiga's capture through the palette table: 0 pixels differ
  (`check_track.py`; `trackcheck.sh` runs the 20 tracks after each renderer change). Without
  it the optimisations above (per-colour code, detail, ring skipping) could not be trusted.
- Captures: SHOT.BIN (8 planes + palette) or CHUNKY.BIN from test builds (`RACECHK`,
  `TRACKVIEW -DTICK=n`), never by looking at the emulator's window.
- Films and animations: a checksum per frame (`filmcheck.py`).
- Flashes between screens are not in captures: `template/tools-py/wincap.swift` (FS-UAE's
  window at 120 Hz).
- A feature that costs nothing: look at its picture (`shading-textures.md`).
