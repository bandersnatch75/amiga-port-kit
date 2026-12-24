#!/usr/bin/env python3
"""The race's sound effects for Paula, from the Falcon's (../velocity-falcon/tools-py/
make_sfx.py: its build/sfx/*.wav, 8-bit unsigned, 24585 Hz, in its sfx_tab order: the boost,
the voice of the 14 weapons, the pulse fired, a mine dropped, "three", "two", "one", "go").
The Falcon's engine loop is left out (no channel for it: the music has all four).
Resampled to SFX_PER (Paula period, PAL: 3546895 / SFX_PER Hz) after a low-pass, scaled by
GAIN (the Falcon's effects peak at half scale), signed 8 bits, each even in length.
Writes build/data/SFX.BIN: "SFXA", w count, w period, then per effect l offset (from the
data's start), l length (bytes), then the data. Usage: make_sfx.py"""
import struct
import wave
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT.parent / "velocity-falcon" / "build" / "sfx"
RATE_IN = 24585
SFX_PER = 288                           # 12316 Hz
RATE = 3546895 / SFX_PER
GAIN = 1.8
NAMES = (["boost"] + [f"voice_{w}" for w in (
    "pulse", "mines", "shield", "autopilot", "boost_w", "thunder", "overclock", "scramble",
    "spore", "ram", "regen", "decrypt", "plasma", "gravity")] + ["pulse_c", "mine_a"] +
    [f"voice_{w}" for w in ("three", "two", "one", "go")])


def load(name):
    with wave.open(str(SRC / f"{name}.wav")) as w:
        assert w.getframerate() == RATE_IN and w.getsampwidth() == 1
        return (np.frombuffer(w.readframes(w.getnframes()), np.uint8).astype(float) - 128) / 128


def resample(x):
    n = int(len(x) * RATE / RATE_IN)
    spec = np.fft.rfft(x, 2 * len(x))   # (zero-padded: no wrap-around)
    f = np.fft.rfftfreq(2 * len(x), 1 / RATE_IN)
    spec *= np.clip((RATE * 0.45 - f) / (RATE * 0.05) + 0.5, 0, 1)   # low-pass at ~0.45 x rate
    y = np.fft.irfft(spec)[:len(x)]
    return np.interp(np.arange(n) * RATE_IN / RATE, np.arange(len(x)), y)


def main():
    data, tab = b"", []
    for name in NAMES:
        y = np.clip(np.round(resample(load(name)) * GAIN * 127), -128, 127).astype(np.int8)
        b = y.tobytes()
        if len(b) & 1:
            b += b"\0"
        tab.append((len(data), len(b)))
        data += b
    head = b"SFXA" + struct.pack(">HH", len(NAMES), SFX_PER)
    head += b"".join(struct.pack(">LL", o, n) for o, n in tab)
    (ROOT / "build" / "data").mkdir(parents=True, exist_ok=True)
    (ROOT / "build" / "data" / "SFX.BIN").write_bytes(head + data)
    print(f"SFX.BIN: {len(NAMES)} effects, {len(data)} bytes at {RATE:.0f} Hz")


main()
