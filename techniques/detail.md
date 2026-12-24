# Detail by machine: sections in view, far sections merged

`detail_set` d0 = sections in view (the Falcon draws 20), d1 = first section merged two by two
(LOD); the fog table rebuilt for them so the far track fades where it ends. Each setting
exact against the Falcon's reference at that same detail.

## Figures (race, track 1, plain A1200)
| sections / merged from | frames/s |
|---|---|
| 16 / 6 | 14.8 |
| 14 / 5 | 15.8 |
| 12 / 4 (LOW, kept) | 16.7 (three VBLs a frame) |
Tracks with LOW: 16.2 to 19.0 frames/s. The picture hardly changes (far track coarser, fog
nearer: compared side by side before choosing).

## Chosen
- AUTO by the machine: plain 68020 LOW 12 / 4; fast RAM HIGH 20 / 8; the options page lets
  the player force LOW / HIGH and the view (lines doubled / full 176 rows).
- The full view costs ~65% more render: AUTO only on a 68030+ with fast RAM.
- The extras (ship detail, track decor, scenery) AUTO on a 68030+ with fast RAM only: on an
  A1200 + fast RAM (cycle exact) they took 20.0 -> 13.5 frames/s.
