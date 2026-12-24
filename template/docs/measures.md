# {{TITLE}} (Amiga AGA): measures

Times under FS-UAE on the cycle-exact a1200 configuration only (`scripts/uae.sh PROG a1200`);
the 030 / 040 / 060 configurations are not cycle exact: never a speed from them. Raster lines
(64 us) by `now_lines` (amiga.i), written into RESULT.TXT. Every optimisation keeps the
rendering identical (shot.py / compare_png.py).

## Base figures (Velocity AGA, 2026-12-13, FS-UAE 3.2.35, plain A1200)
| Test | time |
|---|---|
| Raw fill of 8 planes 320x176 (move.l) | 9.3 ms (6 MB/s) |
| C2P 1x1 320x176, 8 planes (c2p.i, merges, loop in the I-cache) | 88.5 ms (73.7 with fast RAM) |
| c2p_box | ~1.56 us a pixel |
A plain A1200 cannot output 320x176 chunky pixels in a frame: 2x2 (160x88, lines doubled by
the copper for nothing) or spans straight into the planes.
