#!/usr/bin/env python3
"""Reference player of our tracker modules (the effects of modlib.py), tick by tick as
ProTracker: the state of the 4 Paula channels at each tick (to check src/modplay.i against it)
and a WAV render (to listen on the Mac).
  modref.py FILE.MOD out.wav [SECONDS]      render
  modref.py FILE.MOD --log TICKS            the per-tick log (see log_line)"""
import struct
import sys
import wave

import numpy as np

PAULA = 3546895
CIA = 709379
SINE = [0, 24, 49, 74, 97, 120, 141, 161, 180, 197, 212, 224, 235, 244, 250, 253,
        255, 253, 250, 244, 235, 224, 212, 197, 180, 161, 141, 120, 97, 74, 49, 24]
PERIODS = None


def load(path):
    global PERIODS
    import modlib
    PERIODS = modlib.PERIODS
    d = open(path, "rb").read()
    samples = [None]
    pos = 20
    for _ in range(31):
        name = d[pos:pos + 22]
        ln, ft, vol, ls, ll = struct.unpack(">HBBHH", d[pos + 22:pos + 30])
        samples.append(dict(len=ln * 2, vol=vol, ls=ls * 2, ll=ll * 2))
        pos += 30
    nord = d[pos]
    order = list(d[pos + 2:pos + 2 + nord])
    pos += 130 + 4
    npat = max(d[952:1080]) + 1
    pats = []
    for _ in range(npat):
        rows = []
        for r in range(64):
            row = []
            for c in range(4):
                b = d[pos:pos + 4]
                pos += 4
                row.append(((b[0] & 0x0f) << 8 | b[1], (b[0] & 0xf0) | (b[2] >> 4),
                            b[2] & 0x0f, b[3]))
            rows.append(row)
        pats.append(rows)
    off = pos
    for s in samples[1:]:
        s["off"] = off
        off += s["len"]
    return d, samples, order, pats


class Chan:
    def __init__(self):
        self.sample = 0
        self.period = 0        # base period
        self.out = 0           # period written to Paula this tick
        self.vol = 0
        self.target = 0
        self.porta = 0
        self.vib_speed = self.vib_depth = self.vib_pos = 0
        self.offset_mem = 0
        self.eff = self.param = 0
        self.trigger = None    # (start, length) of a DMA start this tick
        self.delay_note = None
        self.cut_tick = -1


class Player:
    def __init__(self, path):
        self.data, self.samples, self.order, self.pats = load(path)
        self.ch = [Chan() for _ in range(4)]
        self.speed, self.bpm = 6, 125
        self.pos, self.row, self.tick = 0, 0, 0
        self.next_pos, self.next_row = None, None

    def tick_rate(self):
        return CIA / (1773447 // self.bpm)

    def trigger(self, c, note_per):
        s = self.samples[c.sample] if c.sample else None
        c.period = note_per
        c.vib_pos = 0
        if s and s["len"]:
            start = 0
            if c.eff == 9:
                if c.param:
                    c.offset_mem = c.param
                start = min(c.offset_mem * 256, s["len"])
            c.trigger = (start, s["len"] - start)

    def row_start(self):
        row = self.pats[self.order[self.pos]][self.row]
        for c, (per, inst, eff, param) in zip(self.ch, row):
            c.eff, c.param = eff, param
            c.delay_note = None
            c.cut_tick = -1
            if inst:
                c.sample = inst
                c.vol = self.samples[inst]["vol"]
            if per:
                if eff == 3:
                    c.target = per
                elif eff == 0xE and param >> 4 == 0xD and param & 15:
                    c.delay_note = (per, param & 15)
                else:
                    self.trigger(c, per)
            if eff == 3 and param:
                c.porta = param
            if eff == 4:
                if param >> 4:
                    c.vib_speed = param >> 4
                if param & 15:
                    c.vib_depth = param & 15
            if eff == 0xC:
                c.vol = min(param, 64)
            elif eff == 0xB:
                self.next_pos, self.next_row = param, 0
            elif eff == 0xD:
                if self.next_pos is None:
                    self.next_pos = self.pos + 1
                self.next_row = (param >> 4) * 10 + (param & 15)
            elif eff == 0xF and param:
                if param < 32:
                    self.speed = param
                else:
                    self.bpm = param
            elif eff == 0xE and param >> 4 == 0xC:
                c.cut_tick = param & 15

    def effects(self, t):
        for c in self.ch:
            c.out = c.period
            e, p = c.eff, c.param
            if c.cut_tick == t:
                c.vol = 0
            if c.delay_note and c.delay_note[1] == t:
                self.trigger(c, c.delay_note[0])
                c.delay_note = None
                c.out = c.period
            if t == 0:
                continue
            if e == 0 and p:
                k = t % 3
                if k:
                    semis = (p >> 4) if k == 1 else (p & 15)
                    i = PERIODS.index(c.period) if c.period in PERIODS else None
                    if i is not None:
                        c.out = PERIODS[min(i + semis, 35)]
            elif e == 1:
                c.period = max(113, c.period - p)
                c.out = c.period
            elif e == 2:
                c.period = min(856, c.period + p)
                c.out = c.period
            elif e == 3 and c.target:
                if c.period < c.target:
                    c.period = min(c.target, c.period + c.porta)
                else:
                    c.period = max(c.target, c.period - c.porta)
                c.out = c.period
            elif e == 4:
                d = SINE[c.vib_pos & 31] * c.vib_depth >> 7
                c.out = c.period + (d if (c.vib_pos & 32) == 0 else -d)
                c.vib_pos = (c.vib_pos + c.vib_speed) & 63
            elif e == 0xA:
                if p >> 4:
                    c.vol = min(64, c.vol + (p >> 4))
                else:
                    c.vol = max(0, c.vol - (p & 15))

    def step(self):
        """One tick: returns the state of the channels after it."""
        for c in self.ch:
            c.trigger = None
        if self.tick == 0:
            self.row_start()
        self.effects(self.tick)
        self.tick += 1
        if self.tick >= self.speed:
            self.tick = 0
            if self.next_pos is not None:
                self.pos, self.row = self.next_pos, self.next_row
                self.next_pos = self.next_row = None
            else:
                self.row += 1
                if self.row >= 64:
                    self.row, self.pos = 0, self.pos + 1
            if self.pos >= len(self.order):
                self.pos = 0

    def log_line(self):
        """Per channel: period out, volume, and the DMA start (sample, offset, length) or -."""
        parts = []
        for c in self.ch:
            t = f"{c.sample}:{c.trigger[0]}:{c.trigger[1]}" if c.trigger else "-"
            parts.append(f"{c.out} {c.vol} {t}")
        return " | ".join(parts)


def render(path, out, seconds=60.0, rate=44100):
    p = Player(path)
    n = int(seconds * rate)
    mix = np.zeros((n, 2))
    pos = [None] * 4           # per channel: [sample, position (float), end, loop start, loop len]
    t = 0
    while t < n:
        p.step()
        dur = int(round(rate / p.tick_rate()))
        for k, c in enumerate(p.ch):
            if c.trigger:
                s = p.samples[c.sample]
                pos[k] = [s, float(s["off"] + c.trigger[0]), s["off"] + s["len"]]
            st = pos[k]
            if not st or not c.out or c.vol == 0:
                continue
            s = st[0]
            step = PAULA / c.out / rate
            idx = st[1] + step * np.arange(dur)
            loop0 = s["off"] + s["ls"]
            looping = s["ll"] > 2
            if looping:
                over = idx >= st[2]
                idx[over] = loop0 + (idx[over] - st[2]) % s["ll"]
            valid = idx < st[2]
            raw = np.frombuffer(p.data, np.int8, offset=0)
            vals = np.zeros(dur)
            vi = idx[valid].astype(int)
            vals[valid] = raw[vi] / 128 * c.vol / 64
            nxt = st[1] + step * dur
            if looping and nxt >= st[2]:
                nxt = loop0 + (nxt - st[2]) % s["ll"]
                st[2] = loop0 + s["ll"]
            st[1] = nxt
            e = min(dur, n - t)
            side = 0 if k in (0, 3) else 1
            mix[t:t + e, side] += vals[:e] * 0.75
            mix[t:t + e, 1 - side] += vals[:e] * 0.25
        t += dur
    mix = np.clip(mix / 2, -1, 1)
    w = wave.open(out, "wb")
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(rate)
    w.writeframes((mix * 32767).astype("<i2").tobytes())
    w.close()


if __name__ == "__main__":
    sys.path.insert(0, __file__.rsplit("/", 1)[0])
    if sys.argv[2] == "--log":
        p = Player(sys.argv[1])
        for i in range(int(sys.argv[3])):
            p.step()
            print(f"{i} {p.log_line()}")
    else:
        render(sys.argv[1], sys.argv[2], float(sys.argv[3]) if len(sys.argv) > 3 else 60)
