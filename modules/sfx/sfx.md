# Sound effects for Paula (Velocity AGA, 2026-12-13)

- `make_sfx.py`: WAV files (the Falcon's, 8-bit, 24585 Hz) resampled to a Paula period
  (SFX_PER 288 = 12316 Hz) after a low-pass, scaled, signed 8 bits, even lengths ->
  `SFX.BIN` ("SFXA", count, period, offsets and lengths, then the data; 146 KB for 21 effects,
  in chip RAM).
- Playing: four channels only. With tracker music, the module's least needed channel is lent
  while an effect plays (`modplay.i MOD_SFX`, chosen per song); with the slices, channels 2 and
  3 are free (`slcplay.i slc_sfx_vbl`: off + block, on at the next VBL, then a silent loop).
  A new effect cuts the one playing; the end counted in VBLs.
- No engine loop in Velocity (no channel left for it).
- Plain A1200 from the Workbench: the effects buffer was the first thing to go when chip RAM
  ran short (0.9.5, silently): check `chip free` from the Workbench before a release.
