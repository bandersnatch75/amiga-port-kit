# Techniques on the Amiga AGA: what was tried, kept, abandoned

One file per technique, with the figures that decided it on the Amiga. Figures: FS-UAE 3.2.35,
**plain A1200 cycle exact** unless said otherwise (the 030 / 040 / 060 configurations are not
cycle exact: never a speed from them). Source of everything so far: Velocity AGA
(`~/Projets/velocity-amiga`, `docs/measures.md` and its git history, 2026-12-13 to 12-20).

What does not depend on the machine is described once in the Falcon kit, where it was born;
these files say only what changes on the Amiga:
- `~/Projets/atari-port-kit/techniques/3d-pipeline.md`: transform (fixed point 1.14), projection, near clipping, guard band;
- `~/Projets/atari-port-kit/techniques/visibility-order.md`: painter's order, front to back with a span buffer, depth sorting;
- `~/Projets/atari-port-kit/techniques/meshes-converters.md`: mesh formats and their Python converters;
- `~/Projets/atari-port-kit/techniques/reference-renderers.md`: Python reference renderers compared to the pixel.
The Falcon's own figures for the same techniques (true colour, DSP) are in the other files of
`~/Projets/atari-port-kit/techniques/`: compare, never copy them here.

| technique | one line | machines |
|---|---|---|
| `pixel-output.md` | chunky + c2p, or spans straight into the planes; the blitter does not help | plain A1200 / accelerated |
| `span-buffer.md` | front to back with a span buffer: each pixel written once | all |
| `detail.md` | sections in view and merged far away, chosen by the machine | all |
| `shading-textures.md` | Gouraud, textures, horizon band: only in the chunky frame of accelerated Amigas | accelerated |
| `copper.md` | what the copper gives for nothing: lines doubled, sky gradient, palette per screen, triple buffer | all |
| `hud-sprites.md` | texts redrawn only when they change; centre texts as sprites | all |
| `films.md` | a precomputed film stored as plane changes, drawn by the blitter | plain A1200 / accelerated |
| `menu-objects.md` | turning 3D objects in menu boxes: chunky box + c2p_box, redrawn when the angle changes | all |
| `checking.md` | every renderer variant compared to the pixel with the reference | all |
| palette | 256 colours from true colour: `../modules/palette-reduction/` | all |
