# A precomputed film (Velocity's opening)

The Falcon's film (race frames and still pictures on a timeline) replayed at 50 Hz, frames
skipped when late.

## Plain A1200: plane changes drawn by the blitter (kept)
- Stored per frame as the edges where planes flip (colours ordered so that few planes flip
  between neighbours), filled by the blitter's exclusive fill; the sky's band stored in planes
  and blitted through a mask. 185 of 197 frames shown (91 with chunky frames + c2p). Lines
  doubled by the copper (88 rows).
- Still pictures: chunky LZB, c2p_box into a hidden screen while another is shown.
- Memory: the film in the track's buffer, the pictures in its rest, the effects' buffer and a
  menu screen borrowed (the effects reloaded after).
## Accelerated: chunky frames
- 176 rows, textured (3 MB, LZB a frame) with ~4 MB of fast RAM free, else the flat version.
## Check
- `-DFILM_SUM=1` writes a sum per frame, `filmcheck.py` compares with the source: 197 of 197.
