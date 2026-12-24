# Gouraud, textures, horizon band: accelerated Amigas only

All three read or blend pixels, so they need the chunky frame (fast RAM, c2p of the view):
`pixel-output.md`. Options AUTO / OFF / ON; AUTO on a 68030+ with fast RAM.

## Gouraud (SHIP SHADING)
- Only the mid-detail ships, into the chunky frame (`gfrag`: a byte a pixel, the light per row;
  the flat faces' row loop untouched); the shade ramps are palette indices found through the
  inverse table RGB555 -> index (`modules/palette-reduction`).
- Plain A1200: the same frames with the code built in (466 / 466): off there.
- **A feature that costs nothing is suspect** (the owner, 2026-12-14): the first version showed
  ships merely darker. Cause: the Amiga's earlier back-face test jumped past the copy of the
  points' light, so every shaded pixel took the dark end of its ramp. Check a picture of the
  feature itself, against the reference, before believing a free cost.

## Textures and billboards
- The Falcon's texture code (`texture.i`) with 64-byte ramps of palette indices
  (`ENGINE_AMIGA`); the Falcon's TEXTURES.DAT as it is.
- A1200 + fast RAM, full view: 12.5 frames/s with or without (the frame already took 3 to 4
  VBLs and swaps at a VBL: the textures fit the margin). TEXTURES AUTO = OFF, as on the Falcon
  (the player turns them on).
- Built in but off on the plain A1200: 2% (the tests left in the polygon loop).

## Horizon band
- The Falcon's true-colour band converted to palette indices and runs (`BANDn.DAT`, a joint
  palette `PALnX.BIN` when an extra is on). 12.5 frames/s on an A1200 + fast RAM.

## Two players
- Split view, two renders a frame: accelerated only (68030+ with fast RAM), no horizon band,
  detail 16 / 4.
