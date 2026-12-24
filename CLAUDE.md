# amiga-port-kit

Framework to bring games to the Amiga AGA (see `README.md`, `FRAMEWORK.md`). Explain the
choices to the owner in French. Everything in the kit (code, comments, docs, commit messages)
is in English, plain ASCII.

- Four places, kept apart: `template/` (generic, tested system code and tools, no game's
  name), `modules/` (a port's code still tied to it), `house/` (how our games are presented),
  `FRAMEWORK.md` (rules, each with its source in parentheses: project and version).
- `template/` is copied as it is by `new-port.sh`: every change there must be **tested in a
  created project** (scratchpad: `TOOLS=~/Projets/velocity-amiga ./new-port.sh <folder>
  "Test"`, then `make`, `scripts/uae.sh DEMOCHK a1200` and `030`, the PNG read,
  `TWICE=1 scripts/wbtest.sh DEMOCHK`). Check first that no FS-UAE runs (the owner may be
  testing): `ps -axo comm | grep "MacOS/fs-uae$"`; kill only your own, by PID.
- `modules/`: do not change their code without a port that uses them (generalise it then, and
  move it into `template/`).
- Keep `FRAMEWORK.md` short and measured; note each version in `CHANGELOG.md` (git tag).
- `house/` follows the Falcon kit's rules (`~/Projets/atari-port-kit`): keep them in step.
- The skill is in `skill/amiga-port/`; installed with `ln -s` into `~/.claude/skills/`.
