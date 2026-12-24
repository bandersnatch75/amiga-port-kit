# A game of ours from the Falcon to the A1200 (Velocity AGA, 2026-12)

The Falcon version is the reference (rules, values, data); the Amiga version reuses its code
where it can and its data through converters.

## What is kept
- The game's logic and renderer, copied as they are (`render.i`, `ships.i` in Velocity), Amiga
  changes under `ifd ENGINE_AMIGA`: keep them close to the Falcon's files (diff them to follow
  its changes). 68030 code runs on the 68020 (no `movec` of 030-only registers, no MMU).
- The Falcon's keys: amiga.i `ATARI_KEYS` fills `keys[]` by Atari scancode, so its code reads
  the keyboard unchanged.
- Data: the Falcon's build outputs read by Python converters in the Amiga project (Makefile
  rules pointing into `../<game>-falcon/build/data`); LZB (the same format, `src/lzb.i`).
- Checks: the Falcon's Python reference renderer at the Amiga's resolution, compared to the
  pixel through the palette table (`tools-py/shot.py` + a game-specific check).

## What changes
- 16-bit colour -> 256 (`../palette-reduction`). Sky gradients by the copper (one palette entry
  changed per line: free).
- Pixel budget: the plain A1200 cannot c2p a full screen per frame (88.5 ms for 320x176): 2x2
  pixels or spans straight into the planes; 1x1 chunky + c2p on 68030+ with fast RAM.
- The 68020's 256-byte instruction cache: short inner loops (an inlined span loop was slower).
  Code in chip RAM on a plain A1200: each fetch competes with the display.
- Memory: 2 MB chip for everything on a plain A1200; buffers shared between parts (the title's
  music buffer = a game's music buffer; the film's pictures in the track buffer).
- Field of view: keep the Falcon's at any resolution (focal x view width / 320).
- HUD texts that change rarely: redrawn only when they change, per screen; centre texts as
  sprites (in front, nothing to restore).
