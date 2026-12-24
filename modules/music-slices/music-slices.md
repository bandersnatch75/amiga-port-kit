# The music as slices of the original recordings (Velocity AGA, 2026-12-13)

**Why**: a plain A1200 has no room for minutes of sampled music (2 MB of chip RAM, the game
needs most of it) and no CPU for software mixing. Tracker remakes of our Suno tracks sounded
poor next to them (the owner's choice after a listening test). The slices keep the real
recording: the song is cut into bars on its beat grid, and only the K bars that best stand for
all the others are kept; the song is played as a sequence of those bars.

## Files
- `slice_music.py FILE.mp3 BPM --k 22 --out NAME.SLC [--xout NAMEX.SLC] [--intro N] [--nowav]`:
  beat grid refined on the onsets, bars, k-medoids on a spectral fingerprint, 8-bit mono at
  11015 Hz (Paula period 322), 2 ms fades at the seams. 395-474 KB a song with K = 22. Without
  `--nowav`: WAV previews of what Paula will play (listen before choosing K). `--xout`: the
  song's other bars, for machines with fast RAM (the whole song, ~2.2 MB in fast RAM).
- `slcplay.i`: the player, with the names of a tracker player (`mod_init` a0 = the file in chip
  RAM, `mod_start`, `mod_stop`, `mod_ticks` = bars started). Channels 0 and 1 play the same
  sound; each channel's audio interrupt (level 4) comes when Paula has latched its block: the
  next bar is written then, Paula chains it with no gap. No CPU otherwise. Channels 2 and 3:
  the effects (`slc_sfx_vbl` each VBL). With fast RAM: `slc_xload` (OS alive) and two 22 KB chip
  slots, each extra bar copied a bar before Paula reads it.

## Cost and traps
- CPU: one interrupt per bar (~2 s); none otherwise. Chip RAM: the base file (one buffer shared
  by every song: load the menu's song again after a game's) + 44 KB of slots with fast RAM.
- Loading a song while a menu is shown: amiga.i `keep_cop` (the page stays) and `keep_aud`
  (the music goes on through restore / takeover, its level 4 vector kept).
- A bar of 120 BPM at 11 kHz is 22 KB: the slot size follows the slowest song.
- Tied to Velocity: `SLC_XMAX`, file names, `sfx_play` / race_vbl for the effects.
