# Front to back with a span buffer

The method itself: `~/Projets/atari-port-kit/techniques/visibility-order.md`. The Falcon's
renderer (`render.i`, FTB) is kept on the Amiga: sections drawn near to far, each
row keeps the intervals already covered, a new span writes only the gaps; the sky is written
only where the last frame had geometry (each pixel written once a frame). Exact against the
Falcon's reference (0 pixels differ).

## Figures (chunky 160x88, then planes 320x88, plain A1200)
- Geometry and span buffer alone (no pixel written): 53-59 ms a frame, more than any pixel
  output: cut work there first.
- Per frame, track 1: 110 polygons, 59 drawn, 633 rows, 600 spans; intervals met in a row
  mostly 0 to 2 (rows met fully covered: none, so no early-out to gain).
- Profile of a race: poly ~26% (its span loop with the buffer ~15%), writes ~8%, camera
  transform ~8%, game logic ~13% (spread thin, every VBL, code beyond the I-cache).

## Kept small gains (each checked identical)
- Back faces rejected before their points are copied: 0.3%.
- Only the rings the drawing uses transformed (far merged sections skip every other ring):
  79.0 -> 77.3 ms.
- Gouraud tests taken out of the flat loops when the 8-bit engine has none (`NO_GOURAUD`):
  68.4 -> 64.2 ms.
- Camera matrix patched into the code as immediates (`XFORM_IMM`): ~2%.

## Not done
- A strip renderer (the five quads of a section's ring as one strip): estimated 9-17% of the
  render (4-7 ms), exact only if spans go in as the sequential path would.
