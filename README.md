# amiga-port-kit

Personal framework to bring games to the Amiga AGA (a plain A1200 first, accelerated Amigas
get more), in 68020 assembler, checked under FS-UAE. From Velocity AGA
(`~/Projets/velocity-amiga`, 0.9.7), our own Falcon game brought to the A1200. The sister kit
for the Atari Falcon / TT / CT60 is `~/Projets/atari-port-kit`.

| | content |
|---|---|
| `FRAMEWORK.md` | **the method**: principles, the base, display, rendering figures, memory, sound, checks, real hardware, release |
| `new-port.sh` | creates a project from the template |
| `template/` | the skeleton of a project: system base (`amiga.i`), demo loop, c2p, LZB, captures, FS-UAE scripts, tools, template docs |
| `modules/` | code proven in a port but still tied to it (music, effects, palette reduction, Falcon to Amiga) |
| `techniques/` | the rendering techniques tried on the Amiga: figures, what was kept, what was abandoned and why |
| `house/` | how our games are presented (publisher logo, screen order, icons, readme, release, videos) |
| `skill/amiga-port/` | Claude Code skill (linked into `~/.claude/skills/amiga-port`) |
| `CHANGELOG.md` | history of the kit |

## Getting started
```bash
TOOLS=~/Projets/velocity-amiga ~/Projets/amiga-port-kit/new-port.sh ~/Projets/xxx-amiga "Title" XXX
cd ~/Projets/xxx-amiga && make && scripts/uae.sh DEMOCHK
tools/venv/bin/python tools-py/shot.py emu/hd/SHOT.BIN shots/demo.png
```
(`TOOLS`: reuses the tools built by another port and the owner's Kickstarts and Workbench disk;
without it `setup-tools.sh` builds vasm and vlink and says which ROM files to copy.)

## The skeleton (template/)
- `src/amiga.i`: Shell or Workbench start, AGA check, CloseWorkBench, take-over and restore
  (OS alive between parts: `OWN_FLOW`, `os_black`, `keep_cop`, `keep_aud`), caches, VBL counter,
  keyboard (shared level 2 handed to the system), sprites disarmed, `alloc` / `free_all`,
  copper palette and planes, `now_lines`, files.
- `src/demo.s`: the model of a program (50 Hz ticks, chunky drawing, c2p_box, double buffer,
  AUTOTEST writing RESULT.TXT and SHOT.BIN). `src/config.i`: the game's title.
- `src/c2p.i`, `src/c2pbox.i` (chunky to planar), `src/spanfill.i`, `src/lzb.i`, `src/input.i`
  (joysticks, arrows), `src/shot.i` (captures), `src/text.i`, `src/prof.i` (profiler),
  `src/wbrun.s` (a Workbench start for the tests), `src/utils/` (benches for a real machine).
- `scripts/`: `uae.sh` (a1200 cycle exact, a1200-fast, 030, 040, 060), `wbtest.sh` (from the
  Workbench; `TWICE=1` the memory check), `int2test.sh`, `release.sh`, `setup-tools.sh`.
- `tools-py/`: `shot.py`, `compare_png.py`, `make_icon.py`, `adf_extract.py`, `prof.py`,
  `wincap.swift`; `tools-c/lzb.c`.
- `docs/`: `decisions.md`, `measures.md`, `hardware-tests.md`, `analysis.md`.

Checked on 2026-12-24 (FS-UAE 3.2.35, Kickstart 3.1): a project made by `new-port.sh`, DEMOCHK
on the plain A1200 (504 ticks, 63 frames, the PNG read) and the 68030 (500 / 500), twice from
the Workbench with the free memory back within 1.6 KB.
