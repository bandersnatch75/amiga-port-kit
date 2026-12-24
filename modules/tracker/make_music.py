#!/usr/bin/env python3
"""Builds the tracker modules: assets/music/NAME.py -> build/data/NAME.MOD (and with --wav,
build/music/NAME.wav, the reference player's render, to listen).
  make_music.py NAME... [--wav SECONDS]"""
import importlib.util
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import modref  # noqa: E402

args = sys.argv[1:]
secs = None
if "--wav" in args:
    i = args.index("--wav")
    secs = float(args[i + 1])
    del args[i:i + 2]
for name in args:
    spec = importlib.util.spec_from_file_location(name, f"{ROOT}/assets/music/{name}.py")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    os.makedirs(f"{ROOT}/build/data", exist_ok=True)
    out = f"{ROOT}/build/data/{name.upper()}.MOD"
    mod.song.save(out)
    print(f"{out}: {os.path.getsize(out)} bytes, {len(mod.song.patterns)} patterns, "
          f"{len(mod.song.order)} positions")
    if secs:
        os.makedirs(f"{ROOT}/build/music", exist_ok=True)
        modref.render(out, f"{ROOT}/build/music/{name}.wav", secs)
