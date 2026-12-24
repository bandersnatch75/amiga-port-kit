#!/usr/bin/env python3
"""Compares MODLOG.BIN (MODTEST -DMOD_LOG=1: per tick, per channel: period out, volume,
trigger, sample, offset, length) with the reference player modref.py.
  check_mod.py FILE.MOD MODLOG.BIN"""
import struct
import sys

sys.path.insert(0, __file__.rsplit("/", 1)[0])
import modref  # noqa: E402

p = modref.Player(sys.argv[1])
log = open(sys.argv[2], "rb").read()
ticks = len(log) // 64
bad = 0
for t in range(ticks):
    p.step()
    for k, c in enumerate(p.ch):
        out, vol, trig, smp, toff, tlen = struct.unpack(">HHHHII", log[t * 64 + k * 16:
                                                                        t * 64 + k * 16 + 16])
        ref = (c.out, c.vol, 1 if c.trigger else 0, c.sample,
               *(c.trigger if c.trigger else (toff, tlen) if not trig else (-1, -1)))
        got = (out, vol, trig, smp, toff, tlen)
        if not c.trigger:
            ref = ref[:4] + got[4:]
        if ref != got:
            bad += 1
            if bad <= 10:
                print(f"tick {t} channel {k}: Amiga {got} reference {ref}")
print(f"{ticks} ticks compared, {bad} channel states differ")
sys.exit(1 if bad else 0)
