# True-colour shades to 256 AGA colours (Velocity AGA, 2026-12-13)

A Falcon (16-bit) or PC game draws with thousands of shades (Velocity: 872 per track: track
materials x fog levels, liveries x shades x fog, pads, decor). `make_pal.py N` reduces them to
256 by weighted k-means (weights: the track's own colours most, they fill the screen; distance
weights R 2, G 4, B 3), keeps reserved entries (240..247 the HUD's, the same on every track;
248 the sky, its colour changed per line by the copper), and writes the palette (256 x RGB)
and the table original colour -> index, applied when a polygon's colour is set up (no cost per
pixel). `--extra`: a second palette with the decor and the horizon band for the accelerated
Amigas, and the inverse table RGB555 -> index (32 KB) for textures' ramps.

Check: the Amiga picture compared to the source renderer through the table (0 pixels differ
in index, Velocity's check_track.py). Tied to Velocity: its track file layout.
