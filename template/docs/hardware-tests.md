# {{TITLE}} (Amiga AGA): tests on real hardware

FS-UAE hides some things (below, from Velocity AGA). Each feature that depends on the hardware
adds its test here, as the work goes.

## Machines
- Plain A1200 (68EC020, 2 MB chip, no fast RAM), started from the Workbench: the reference.
- An accelerator card (68030 / 040 / 060, fast RAM); an A4000 if possible (its cards on INT2).

## Every release
1. Unpack the zip, start the game from its icon on the Workbench: the opening, the menus, a
   game, quit: the Workbench is back, its colours right, no stray sprite or bars.
2. Start it again without rebooting: no "not enough memory" (memory given back).
3. Accelerated: the extras on, then quit with Esc from inside a game (sprites cut mid-frame:
   bars down the screen were seen only on a real 68030 card, Velocity AGA 0.9.5).
4. Sound: music and effects together, no click at the joins, the music going on while loading.
5. Joystick in port 2, a mouse left in port 1 (read as directions held: must be ignored).

## Measures for a real machine (`make`: in emu/hd, copy them to the Amiga)
- `C2PBENCH`: the c2p of 320x176 (RESULT.TXT: raster lines, us a run, CPU, fast RAM, CACR).
- `SPANBENCH`: spans written straight into the planes.
- `BLITBENCH`: a c2p merge pass by the blitter, and how much the CPU slows down meanwhile.

## Results
| date | machine | test | result |
|---|---|---|---|
