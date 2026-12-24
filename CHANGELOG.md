# History of the kit

## 0.1 (2026-12-24)
- First version, from Velocity AGA 0.9.7 (`~/Projets/velocity-amiga`), on the model of the
  atari-port-kit but kept in four places from the start: `template/` (system code and tools),
  `modules/` (code tied to a port), `house/` (presentation of our games), `FRAMEWORK.md`.
- template: `amiga.i` (Velocity's base, its strings in `config.i`, `NO_AGA_CHECK`), new
  `demo.s` (50 Hz ticks, chunky + c2p_box, double buffer, AUTOTEST), `input.i`, `shot.i`;
  Velocity's `c2p.i`, `c2pbox.i` (width `CB_PL`), `spanfill.i`, `lzb.i`, `prof.i`, `wbrun.s`,
  benches; scripts `uae.sh`, `wbtest.sh` (new `TWICE=1` memory check, `MACHINE=030`),
  `int2test.sh`, `release.sh`, `setup-tools.sh`; tools `shot.py`, `make_icon.py` (any PNG),
  `adf_extract.py`, `prof.py`, `wincap.swift`, `compare_png.py`, `lzb.c`.
- modules: music-slices, tracker, sfx, palette-reduction, falcon-to-amiga.
- Checked: a created project, DEMOCHK on a1200 and 030, twice from the Workbench.
