# Pixel output: chunky + c2p, or straight into the planes

## Figures (320x176 or 320x88 views, 8 planes, FMODE 3)
| | plain A1200 | A1200 + fast RAM |
|---|---|---|
| fill 8 planes 320x176 (move.l) | 9.3 ms (6 MB/s) | |
| c2p 1x1 320x176 (`template/src/c2p.i`) | 88.5 ms | 73.7 ms |
| c2p 160x88 (2x2 pixels, lines doubled) | 22.1 ms | 19.6 ms |
| race, spans into planes 320x88 | 19.0 frames/s (+ fast RAM) | |
| race, chunky 320x88 + c2p | 12.7 frames/s (+ fast RAM) | |
The c2p is ALU-bound (~600 cycles per 32 pixels on the 68020), not bus-bound.

## Chosen
- **Plain A1200: spans of one colour written straight into the planes** (320x88, each line
  shown twice by the copper), through code generated per colour at the start (`fr_gen`: 8
  `or.l` / `and.l` for an edge long, 8 `move.l` for a middle long): 86.5 -> 79.3 ms at tick 100,
  race 13.9 -> 14.5 frames/s. A span costs 30-60 us, mostly the chip read-modify-writes of its
  two edge longs (~22 cycles each).
- **68030+ with fast RAM: a chunky frame** (a byte a pixel in fast RAM, c2p_box of the view
  rows), needed by the extras that read or blend pixels (textures, Gouraud, horizon band).
  Full 176-row view there (AUTO).
- First measures, same frames (2026-12-13): chunky 160x88 render + c2p 81-90 ms; planes 160x88
  76-98 ms; planes 320x88 90-116 ms with a first span writer (movem + bsr a span, 8 passes).
  Planes 320x88 were kept and tuned (full horizontal resolution); a tuned 160x88 chunky was
  not measured again (to be confirmed if a port needs the choice again).

## Abandoned (with why)
- **c2p partly by the blitter**: one merge pass over a 320x88 view = 15.6 ms of blitter; the
  last 3 of 5 passes ~47 ms. On the plain A1200 the CPU runs at 40-50% while the blitter works
  (its code is in chip RAM too): ~25 ms lost, more than saved. With fast RAM the blitter no
  longer slows the CPU's code: possible there, not needed. (BLITBENCH)
- **Spans listed then written at the end of the frame**: no gain by itself (the writer was not
  losing the I-cache). Kept only as the carrier of the per-colour code.
- **Coverage as bits** (10 longs a row, bfffo): exact but 79.3 -> 103.5 ms.
- **A write-only composition per row** (spans sorted, 8 planes of a long built in registers):
  estimated a third of the edge cost saved, minus the sort: not done.

## Traps
- The 68020's instruction cache is 256 bytes and the plain A1200's code is in chip RAM: an
  inlined span loop in the polygon's row loop was slower (63.1 -> 63.9 ms).
