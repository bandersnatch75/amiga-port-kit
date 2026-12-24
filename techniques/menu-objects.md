# Turning 3D objects in the menus

Logos with ships, planets, track views, title ships, trophies, drawn live as on the Falcon.

- Each object drawn into a chunky buffer of its box (convex polygons, spans filled inline),
  then `c2p_box` into the hidden screen (box x a multiple of 16, width a multiple of 32);
  arrows drawn into the box first, texts outside the boxes.
- Redrawn only when the angle that screen shows changed (each screen remembers its own).
- Faces sorted by counting sort of their depth sums (title ship).
- Plain A1200 (raster lines of 64 us a redraw): team page 946, planet 1109, circuit 1605
  (2439 with a podium's trophy: ~6 images/s), title 1504 (~10 images/s; drawing 375, fill
  ~740, c2p ~390). The pages step the angle every 2 to 4 VBLs and skip angles when late.
- A new page is drawn with its objects before it is shown (no half-drawn page).
- Accelerated: the team's race ship instead of the small orbit ship.
