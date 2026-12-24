# Modules: code proven in a port, to adapt

Copied as they are from a port (so far `~/Projets/velocity-amiga`, Velocity AGA 0.9.7). They
work there but keep its names and constants. For a new port: copy what is useful, adapt it;
when a second port uses a module, generalise it and move it into `template/` (FRAMEWORK.md,
"Evolving the kit"). Each module's document says what it does, its measured cost, and what it
is still tied to.

| module | what | tied to |
|---|---|---|
| `music-slices/` | the music as slices of the original recordings (MP3 -> the bars that stand for the others), played by Paula with no CPU | Velocity's file names, its buffers |
| `tracker/` | ProTracker modules made in Python (our own instruments) and their player, checked tick by tick against a Python reference | the effects modlib.py knows |
| `sfx/` | sound effects for Paula from WAV files; a music channel lent while one plays | Velocity's effect list |
| `palette-reduction/` | thousands of true-colour shades (Falcon, PC) to 256 AGA colours by weighted k-means, with reserved entries | Velocity's track files |
| `falcon-to-amiga/` | how a game of ours written for the Falcon (68030) is brought to the A1200: what is kept, what changes | method only (pointers into Velocity) |
