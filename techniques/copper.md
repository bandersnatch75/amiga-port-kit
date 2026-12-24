# What the copper gives for nothing

- **Lines doubled**: each line's modulo set before its fetch, so a 320x88 render fills a
  320x176 view. The modulo must be written before the line's fetch (at h $0f), or the last
  line shows the next screen (a bug met in Velocity).
- **Sky gradient**: the sky in its own palette entry (248); each view line's copper sets it to
  the track's gradient from the camera's horizon (4 moves a line: bank, high, LOCT, low),
  rewritten only when the gradient's row changed. The CPU never draws the sky's colour: 16.7
  -> 16.5 frames/s for the copper's bus cycles.
- **Palette per screen**: each screen's copper list carries its 256 colours (`copper_palette`),
  so palette and screen change together at the VBL: no wrong colours for a frame.
- **Triple buffering**: the frame drawn waits for the next VBL (its list written to COP1LC
  then), the next frame starts at once in the third screen: 12.5 -> 13.5 frames/s (no wait).
- **No sprites**: `COP_NOSPR` at the top of every list without sprites (sprites left armed:
  `hud-sprites.md`).
