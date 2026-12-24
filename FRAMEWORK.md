# The method: a game on the Amiga AGA (A1200 first)

From Velocity AGA (`~/Projets/velocity-amiga`, 0.9 to 0.9.7, 2026-12): our own Falcon game
brought to the A1200. Rules first; where a rule was learnt, the source is in parentheses
(project and version), so that it can be checked. Measured figures are Velocity's, under
FS-UAE 3.2.35 cycle exact, unless said otherwise. The kit grows with each port (last section).

## 0. Principles
1. **The plain A1200 is the reference**: 68EC020 14 MHz, 2 MB chip RAM, no fast RAM, started
   from the Workbench. Everything must play there. Faster machines (68030+ with fast RAM) get
   extras, each an option AUTO / OFF / ON, AUTO deciding by the machine.
2. **Logic at a fixed 50 Hz, rendering separate** (`src/demo.s`): one tick per VBL counted by
   amiga.i, however long a frame takes. Speeds never depend on the machine.
3. **Measure before deciding, on the cycle-exact a1200 only.** The 030 / 040 / 060
   configurations of FS-UAE are not cycle exact: their pictures and behaviour count, never
   their speed (the owner, Velocity 2026-12-14).
4. **The reference rendering does not move**: every optimisation keeps the picture identical
   (captures compared to the pixel, or to the source game's Python renderer).
5. **Everything is checked by a result**: the program writes RESULT.TXT and SHOT.BIN, the
   scripts read them; never "it should work".
6. **What FS-UAE does not show goes into `docs/hardware-tests.md`**, as the work goes.
7. **The documents live with the code**: `CLAUDE.md` (switches, tests), `docs/measures.md`,
   `docs/decisions.md` (dated, with the figures and the abandoned attempts).

## 1. Starting a port
```bash
TOOLS=~/Projets/velocity-amiga ~/Projets/amiga-port-kit/new-port.sh ~/Projets/<game>-amiga "Title" GAME
cd ~/Projets/<game>-amiga && make && scripts/uae.sh DEMOCHK
tools/venv/bin/python tools-py/shot.py emu/hd/SHOT.BIN shots/demo.png
```
- `TOOLS=`: copies the built tools and the owner's Kickstarts / Workbench disk from another
  port (they are the owner's: never in a repository).
- The demo shows a gradient and a white square; RESULT.TXT says `ticks 504 frames 63` on the
  plain A1200 (6 frames/s: a full-screen c2p each frame) and `ticks 500 frames 500` on the 030.
- Fill in the `{{...}}` left in `CLAUDE.md`, `readme.txt`, `docs/`.
- A game of ours from the Falcon: `modules/falcon-to-amiga/`.

## 2. The base (`template/src/amiga.i`)
- `start`: Shell or Workbench (the WBStartup message taken, CurrentDir to the icon's
  directory, replied under Forbid at the end), dos / graphics / intuition, `machine_info`
  (`cpu_type` 20/30/40/60, `fast_free`, `is_aga` by LISAID = $f8: graphics' flag is not set by
  every Kickstart), a non-AGA machine refused with a message, `CloseWorkBench` (its screen's
  chip RAM ours; refused while another window is open: then it stays), `prepare` (OS alive),
  `main` between `takeover` / `restore`, `finish` (OS alive), `free_all`, `OpenWorkBench`.
- `OWN_FLOW`: the game calls takeover / restore around each part; the OS loads files between
  them with the screen black (`os_black`) or the page kept (`keep_cop`), the music going on
  (`keep_aud`). The OS's view is saved at the first takeover and given back only at the end.
- takeover: LoadView(0) once, OwnBlitter, caches on by CacheControl (CACR is 0 at boot without
  SetPatch), Forbid, the VBR found, interrupts and DMA saved, our level 3 (VBL counter,
  `vbl_hook`) and level 2 (keyboard into `rawkeys[]`), FMODE 3.
- **Level 2 is shared** (a tester's A4000 68060 froze after ~15 s, the music going on: Velocity
  0.9.7): what is not CIA-A's goes to the system's handler, at most LEV2_MAX times a VBL, then
  level 2 is cut until the next VBL; the CIA-A timer bits read are given back by restore
  (SetICR); SOFTINT requests are kept. Test: `scripts/int2test.sh` (an IDE drive holding INT2).
- **Sprites**: cutting sprite DMA while the beam is inside one leaves it armed, its last line
  repeated down the screen (black bars, a real 68030 Amiga only: Velocity 0.9.5). `spr_disarm`
  after every DMA cut; `COP_NOSPR` at the top of every copper list without sprites.
- **No flash between parts**: no LoadView(0) while the OS is alive (it shows a frame of
  graphics' own list, white); our list put into graphics' LOFlist meanwhile (`lof_ours`).
  Captures miss such frames: `tools-py/wincap.swift` films FS-UAE's window at 120 Hz and prints
  the frames whose brightness jumps (Velocity 0.9, the owner saw a white flash per load).
- **A user program never touches SR** (`move sr`: privilege violation; exec's alert waits behind
  our screen, the game looks frozen: Velocity two players, found from an FS-UAE save state).

## 3. The AGA display
- Lores 320 wide, 8 planes, FMODE 3 (64-bit fetch): DDFSTRT $38, DDFSTOP $b8 ($d0 fetches 384
  pixels: garbled lines). Screens and copper lists in chip RAM, 8-byte aligned.
- Palette in the copper list (`copper_palette`: 8 banks of 32, high nibbles then low with LOCT):
  each screen its own list, so a palette changes with the screen, never mid-frame.
- Interleaved planes (a row's 8 planes one after the other): one blit or one c2p_box per box.
- Free effects by the copper: lines doubled (each line's modulo set before its fetch: 2x
  vertical for nothing), a sky gradient (one palette entry changed per line).
- Double or triple buffering by copper lists: the next list written to COP1LC takes effect at
  the next frame; draw into a screen only once the VBL after its replacement has passed. Three
  screens let the next frame start at once (Velocity race: 12.5 -> 13.5 frames/s).
- Sprites for texts in front of a 3D view (nothing to restore): 64 pixels wide with FMODE $f,
  BPLCON4 for their colours, BPLCON2 for their priority.

## 4. Rendering: figures for the choice (plain A1200)
Each technique in detail (variants, figures, kept / abandoned): `techniques/README.md`.
| | time |
|---|---|
| fill 8 planes 320x176 (move.l) | 9.3 ms (6 MB/s) |
| c2p 1x1 320x176 (`c2p.i`, merges, loop in the 256-byte I-cache) | 88.5 ms (73.7 with fast RAM) |
| c2p_box | ~1.56 us a pixel |
| a 3D view, flat polygons 160x88 chunky: geometry + span buffer alone | 53-59 ms |
- The plain A1200 cannot c2p a full screen per frame: 2x2 pixels (160x88, lines doubled by the
  copper), or spans straight into the planes; the accelerated machines 1x1 chunky + c2p.
- Geometry costs more than the pixels: cut work there first (detail by distance, fewer
  sections), each step checked identical.
- Short inner loops: the 68020's instruction cache is 256 bytes and a plain A1200's code is in
  chip RAM (an inlined span loop was slower: Velocity).
- Precomputed animations (a film) on the plain A1200: store what changes in planes (edges and
  plane flips, blitter fill) rather than chunky frames to c2p (Velocity opening: 91 -> 185 of
  197 frames shown).
- A profiler: `src/prof.i` (CIA-B timer A samples the PC; `tools-py/prof.py PROF.BIN listing`):
  not together with a level 6 music player.

## 5. Memory
- Everything through `alloc`, given back by `free_all` at the end. A block not given back is lost
  until a reboot: Velocity before 0.9.7 lost 1 MB of chip RAM a launch, the second launch said
  "not enough memory". Check: `TWICE=1 scripts/wbtest.sh PROGCHK` (two launches, `Avail FLUSH`
  around them, within 4 KB).
- Chip RAM from the Workbench is ~50 KB less than from the Shell: count it there (Velocity
  0.9.5 lost its effects and its opening on a plain A1200 from the Workbench only, silently).
  Print `chip free` in RESULT.TXT of a test build that has allocated everything.
- Share buffers between parts (the title's music buffer = the game's; a film's pictures in the
  track buffer), and say in a comment who uses which.
- Fast RAM: code, chunky buffers, tables; never what Paula, the copper or the blitter read.

## 6. Sound (Paula)
- Four 8-bit channels, no mixing on the plain A1200: plan the channels (music, effects).
- Music: slices of the original recording (`modules/music-slices`) or tracker modules
  (`modules/tracker`); effects: `modules/sfx`.
- Audio interrupts (level 4) chain blocks with no gap and no CPU in between.
- FS-UAE's sound is off for Claude's runs (`MUTE=1`, the timed runs) and on only when the owner
  plays (`WINDOW=1`). "No sound" from the owner: check the Mac's audio output first.

## 7. Data and files
- One program, data in `DATA/`; files loaded only with the OS alive (between parts), the
  screen kept or black; LZB-compressed (`tools-c/lzb.c`, `src/lzb.i` decompresses in place).
- Constants shared by Python and the assembler: generated into `build/data/*.i`, never copied.
- Saves (`*.SAV`): written with the OS alive; never erased or overwritten by tests (tests use
  their own names); never in a release.

## 8. Checking under FS-UAE
- `scripts/uae.sh PROG MACHINE`: boots `emu/hd` (DH0:) with PROG as the startup-sequence, waits
  for RESULT.TXT, kills its own FS-UAE by PID, prints it. Machines: a1200 (reference), a1200-fast,
  030, 040, 060.
- Test builds under their own names (`DEMOCHK`, `RACECHK`, `VELOCHK`), never a `-D` option over
  a Makefile target (make would not rebuild it). Hooks: `AUTOTEST` (quits by itself), `..._TEST`
  variants that show a page and quit, `..._HOLD` to keep a moment on screen.
- Captures: SHOT.BIN (`src/shot.i`) -> `tools-py/shot.py` -> PNG, then read it; compare folders
  with `tools-py/compare_png.py` (two files give 0 differences without comparing).
- Keys sent to the FS-UAE window from outside do not arrive when it is in the background: test
  input with code (a variant that holds a key) rather than by remote control.
- One FS-UAE per project at a time (`run.fs-uae` is shared): check none runs (`ps -axo comm |
  grep "MacOS/fs-uae$"`), never during the owner's own test, never `pkill`.
- After a run: `git checkout emu/hd/S/startup-sequence` (uae.sh does it).
- From the Workbench: `scripts/wbtest.sh` (Kickstart 3.1 40.068 + the Workbench 3.1 boot disk,
  `WBRUN` sends the WBStartup message as a double-click does).
- `Date` does not advance while a program has the machine (interrupts off): time a run with
  raster lines (`now_lines`), not with AmigaDOS.

## 9. Real hardware
- The owner has a real Amiga with a 68030 at 50 MHz (no RTG card); a plain A1200 without a
  card is still to be tried. Tests: `docs/hardware-tests.md`.
- Seen only on real machines so far: sprites left armed (68030), level 2 held by a card (A4000).
- Do not ask the owner to test on the real machine at each step: FS-UAE first, the real
  machine for releases and for what FS-UAE cannot show.

## 10. Release
- `scripts/release.sh VERSION` (readme.txt says the version): the zip of `house/README.md`.
- Before publishing: the 4 machine configurations (a1200, a1200-fast, 030, 060) up to the
  title and through a game; the zip itself unpacked into `emu/wbhd` and started from the
  Workbench on the a1200 and the 030; `TWICE=1 scripts/wbtest.sh` on both; `chip free` from
  the Workbench on the a1200; no stray files in the zip (`.DS_Store`, saves).
- The owner decides when to publish; "publish now, test after" is allowed when they say so.

## 11. Working with Claude Code
- Explanations to the owner in French; code, comments, docs, commits, release notes in English.
- "ok", "lance", "continue", "oui" = go on with what was proposed.
- Silent tests; the owner's own test sessions are never disturbed.
- A deduction not observed is "to be confirmed"; say what was checked and on which machine.

## 12. Evolving the kit
When a piece of work produces something reusable (base code, script, tool, trap, figure):
code into `template/` (tested in a project made by `new-port.sh`: `make`, DEMOCHK on a1200 and
030, `TWICE=1 scripts/wbtest.sh DEMOCHK`), a port's code still tied to it into `modules/`,
knowledge into this file with its source, a rendering technique's variants and figures into
`techniques/`, presentation into `house/`; a line in `CHANGELOG.md`.
