# Tracker modules made in Python, and their player (Velocity AGA, 2026-12-13)

Replaced in Velocity by the slices (`../music-slices`), kept for games whose music is written
for 4 channels, or when memory is too short for samples.

## Files
- `modlib.py` (song, patterns, the effects it knows), `arrange.py` (arrangement helpers),
  `make_music.py NAME [--wav S]`: `assets/music/NAME.py` builds a `song` with our own
  instruments synthesised in Python -> `NAME.MOD` (ProTracker M.K., 4 channels) + a WAV.
- `modplay.i`: the player (CIA-B timer A, level 6; `mod_init` / `mod_tick` / `mod_start` /
  `mod_stop`; tempo by Fxx >= 32); only the effects modlib.py writes. `MOD_SFX`: one channel
  lent to an effect, the music's writes to it skipped, its state unchanged.
- `modref.py`: the same player in Python. **The two are kept identical tick by tick: change
  both together.** `modcheck.sh NAME...` runs `MODLOG` (modtest.s with `-DMOD_LOG=1`) on the
  plain A1200 and `check_mod.py` compares its log with modref.py (0 states differ over 12000
  ticks in Velocity).

## Traps
- The note starts wait 2 x 5 raster lines (DMA off / on, as ProTracker): a CIA-B timer B
  one-shot instead if the time counts.
- Level 6 is shared with the profiler (`prof.i`): not both.
