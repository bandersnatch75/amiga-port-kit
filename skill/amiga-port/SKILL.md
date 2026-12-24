---
name: amiga-port
description: Method and skeleton to bring a game to the Amiga AGA (a plain A1200 first, accelerated Amigas get more), in 68020 assembler checked under FS-UAE, including our own Falcon / PC games. Use it to start a new Amiga project, or to work in a project created by the amiga-port-kit (a .kit-version file and a CLAUDE.md that mentions the amiga-port-kit, or ~/Projets/velocity-amiga): organisation, system take-over, AGA display, c2p or planes, memory, Paula sound, checks under FS-UAE, real hardware, release.
---

# The Amiga AGA (amiga-port-kit)

The kit is in `~/Projets/amiga-port-kit` (git repository). **Read `FRAMEWORK.md`** before
proposing an organisation, an engine or an optimisation: it holds the principles, the figures
measured on the cycle-exact A1200 and the traps already met (Velocity AGA). How our games are
presented (logo, screens, icons, readme, release): `house/README.md`. Rendering techniques
already tried on the Amiga, with their figures (c2p or planes, span buffer, detail, Gouraud,
textures, copper effects, sprites, films, menu objects): **read `techniques/README.md`
before choosing or optimising a renderer**.

## New project
1. Ask (if missing): title, the source (one of our Falcon / PC games, or an original to port),
   folder, program name.
2. `TOOLS=~/Projets/velocity-amiga ~/Projets/amiga-port-kit/new-port.sh <folder> "<Title>" <GAME>`
3. Check: no FS-UAE running (`ps -axo comm | grep "MacOS/fs-uae$"`), then `make &&
   scripts/uae.sh DEMOCHK`, `tools-py/shot.py emu/hd/SHOT.BIN shots/demo.png`, read the PNG
   (gradient + white square).
4. Fill in the `{{...}}` with the owner. A game of ours from the Falcon:
   `modules/falcon-to-amiga/falcon-to-amiga.md`.
5. Measure the worst screen on the cycle-exact a1200 before choosing the engine (c2p 2x2,
   planes, 1x1 for accelerated machines); write the decision in `docs/decisions.md`.

## In a project of the kit
- The plain A1200 from the Workbench is the reference; extras for 68030+ with fast RAM as
  options. Speed only from the `a1200` configuration; 030 / 040 / 060: pictures only.
- Memory through `alloc` only; every copper list without sprites starts with `COP_NOSPR`;
  files only with the OS alive; level 2 shared with the system (amiga.i).
- Check by RESULT.TXT and SHOT.BIN (test builds under their own names), the PNG read;
  silent runs (`MUTE=1`), never during the owner's own test, kill only your own FS-UAE.
- Before a release: the 4 configurations, the zip from the Workbench, `TWICE=1
  scripts/wbtest.sh`, `chip free` from the Workbench.
- What FS-UAE cannot show: `docs/hardware-tests.md`.
- Code, comments, docs and commits in English; explanations to the owner in French.

## Evolving the kit
Something reusable (code, script, tool, trap, figure): code into `template/` (tested in a
project made by `new-port.sh`), a port's code into `modules/`, a rule into `FRAMEWORK.md` with
its source, a technique's variants and figures into `techniques/`, presentation into `house/`; a line in `CHANGELOG.md`.
