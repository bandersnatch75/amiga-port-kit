# {{TITLE}} -> Amiga AGA

{{TITLE}} on the Amiga AGA ({{ORIGIN}}). Target: a plain A1200 (68EC020 14 MHz, 2 MB chip RAM,
no fast RAM, started from the Workbench) must play it; faster machines (68030+ with fast RAM)
get extras. Tested under FS-UAE first, then on a real Amiga. Project built with the
amiga-port-kit ({{KIT}}): the method is in `{{KIT}}/FRAMEWORK.md`, the presentation of our
games in `{{KIT}}/house/README.md`. Code, comments, docs and commit messages in English;
explain the choices to the owner in French.

## Commands
- `make`: assembles `src/*.s` (vasm, Motorola syntax, `-Fhunkexe -m68020`) -> `build/NAME`
  (Amiga executables), copied to `emu/hd/` (= DH0: of FS-UAE); data into `emu/hd/DATA/`.
- `scripts/uae.sh PROG [MACHINE] [TIMEOUT]`: boots FS-UAE with PROG, waits for its RESULT.TXT,
  prints it. MACHINE: `a1200` (cycle exact: **the reference, the only speed that counts**),
  `a1200-fast`, `030`, `040`, `060` (pictures and behaviour only). `WINDOW=1`: interactive
  (the owner playing, with sound); `MUTE=1`: silent window; `ARGS=`: the program's arguments.
- `scripts/wbtest.sh PROG`: started from the Workbench (as by its icon) on the plain A1200;
  `TWICE=1`: twice from one boot, the free memory must come back (`MACHINE=030` too).
- `scripts/int2test.sh PROG [CPU]`: an IDE drive holding level 2 (A4000-like cards).
- Captures: SHOT.BIN (`src/shot.i`) -> `tools/venv/bin/python tools-py/shot.py emu/hd/SHOT.BIN
  shots/x.png`; compare folders with `tools-py/compare_png.py`. Flashes: `tools-py/wincap.swift`.
- `scripts/release.sh VERSION`: the release zip (readme.txt must say the version).
- `scripts/setup-tools.sh`: vasm, vlink, Python venv; the Kickstarts and the Workbench disk in
  `emu/rom/` are the owner's (`kick31.rom`, `kick31-a1200.rom`, `wb31-boot.adf`), never committed.
- Test variants (own names, never a `-D` over a Makefile target): `DEMOCHK` (`-DAUTOTEST=500`).
  {{VARIANTS}}

## Base (`src/amiga.i`, from the kit)
- The program defines `prepare` (OS alive: alloc, files; d0 = 0 to go on), `main` (system
  taken over) and `finish` (OS alive: results); with `OWN_FLOW`, `game` instead of `main`,
  calling `takeover` / `restore` around each part (`os_black`, `keep_cop`, `keep_aud`).
- Memory only through `alloc` (given back by `free_all`). Screens and copper lists in chip RAM,
  8-byte aligned (FMODE 3). Every copper list without sprites starts with `COP_NOSPR`.
- `vbl_count` (level 3), `vbl_hook`, `rawkeys[]` (level 2; `ATARI_KEYS`: `keys[]` by Atari
  scancode too), `input.i` (`joy_read`, `joy_read2`), `now_lines` (time in raster lines).
- `src/demo.s`: the model of the loop (50 Hz ticks, drawing apart, double buffer, AUTOTEST).

## Architecture decisions (to follow)
1. **Logic at a fixed 50 Hz**, one tick per VBL, independent of the frames drawn.
2. **Rendering separate from the logic**; the plain A1200's rendering first, the extras of the
   accelerated machines as options (AUTO / OFF / ON).
3. **Engine**: {{ENGINE}} (decided after measures on the cycle-exact a1200: docs/decisions.md).
{{DECISIONS}}

## Conventions
- vasm: **no `elseif`** (always taken as true); avoid labels that are directives; a variant
  must differ (`md5` of the program); check expressions in a `-L` listing.
- Constants shared by Python and the assembler: generated into `build/data/*.i`.
- numpy data for the Amiga: big-endian (`.astype(">u2")`).
- Never erase or overwrite the player's saves (`emu/hd/DATA/*.SAV`): tests use their own names.
- Comments in English, plain ASCII.
