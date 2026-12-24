# The house: how our games are presented

What is not technique but the same for every game of ours, whatever the machine (the Falcon
kit has the same rules, `~/Projets/atari-port-kit`: keep the two in step).

## Original games and ports
- **Our original games** (Velocity...): the publisher is Bandersnatch Games, a fictional label
  (`branding/`: `bandersnatch-big.webp` the wide logo, first screen before the opening or the
  title, in silence, fading in and out; `bandersnatch-badge.webp` the square badge for small
  places). Convert it with the game's tools (never load a WebP on the Amiga).
- **Ports of existing games**: no logo of ours; the original's credits kept whole; the player
  brings the game's data when it is not ours (the Falcon kit's "bring your own data" method).

## The order of the screens
1. The publisher's logo (original games only), in silence.
2. The opening (if any), with the title music; fire or Esc skips to the title.
3. The title, "PRESS FIRE", then the menus. Esc goes back one step, from the title quits.
4. Quitting: back to the Workbench, as it was (its screen, colours, memory).

## The program and its files
- One program, its data in `DATA/` next to it (read as `DATA/NAME`); the player's saves there
  too (`*.SAV`), never in the release, never erased by a new version.
- Started from the Workbench (its icon) or the Shell. A machine that is not a target gets a
  message in a window and the Workbench back, never a crash (amiga.i: no AGA).
- Workbench icons (`tools-py/make_icon.py`): the program (a tool), its drawer, README.TXT (a
  project opened by `SYS:Utilities/MultiView`), in the four Workbench 3.1 colours.

## The release
- `scripts/release.sh VERSION`: a zip with the drawer's icon and the drawer (program + icon,
  README.TXT + icon, DATA/). Unpacked over the old version: records and saves kept.
- README.TXT (`readme.txt`, plain ASCII, 78 columns): the game, requirements (the plain A1200
  first, what faster machines add), controls, options, what is new in this version, credits,
  third-party code, tools used.
- Version numbers: 0.9.x until the owner says 1.0; every release says what is new, in English.
- GitHub: a private repository per game unless the owner decides otherwise; a release = the
  zip as an asset, notes in English, never a draft left behind.

## YouTube videos
The owner's preferences and tools are in the Falcon kit, `modules/youtube-video/youtube-video.md`
(read it before any video; an Amiga film follows the same rules, recorded from FS-UAE).
