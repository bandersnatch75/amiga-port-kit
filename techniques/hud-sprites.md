# The HUD: texts in bands, centre texts as sprites

- Lap, position, weapon, speed in 12-line bands above and below the view (their own colours
  240-247, the same on every track: reserved by the palette reduction). Each half band
  redrawn only when its text changed in that screen (each of the three screens remembers what
  it shows). Cost: none measurable.
- Countdown, GO, FINISHED + place: sprites 0-3, 64 pixels wide (FMODE $f), colours by BPLCON4,
  in front by BPLCON2: nothing to restore in the 3D view. Two players: two instances.
- **Trap, seen only on a real 68030 Amiga** (0.9.5): sprite DMA cut while the beam is inside a
  sprite leaves it armed, its last line repeated down the screen (black bars after a race).
  `spr_disarm` after every DMA cut, `COP_NOSPR` in lists without sprites. Test:
  `-DHUD_TEST=1 -DSPR_ARM=line` cuts the DMA inside the centre text.
