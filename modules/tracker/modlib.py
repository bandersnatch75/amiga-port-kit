"""Tracker modules for Velocity AGA: our own instruments (synthesised here), our own
arrangements of the owner's tracks (assets/music/*.py), written as ProTracker "M.K." modules,
4 channels.

Only the effects our player supports (src/modplay.i, tools-py/modref.py):
  0xy arpeggio, 1xx / 2xx slide up / down, 3xx tone portamento, 4xy vibrato, 9xx sample
  offset, Axy volume slide, Bxx position jump, Cxx volume, Dxx pattern break,
  Fxx speed (< 32) / tempo (>= 32, CIA timing), ECx note cut, EDx note delay.

A pattern is built row by row: Pattern().put(row, channel, note, instrument, effect, param).
Notes: "C-1" .. "B-3" (ProTracker octaves), or None (no note)."""
import struct

import numpy as np

PERIODS = [
    856, 808, 762, 720, 678, 640, 604, 570, 538, 508, 480, 453,   # octave 1
    428, 404, 381, 360, 339, 320, 302, 285, 269, 254, 240, 226,   # octave 2
    214, 202, 190, 180, 170, 160, 151, 143, 135, 127, 120, 113,   # octave 3
]
NAMES = ["C-", "C#", "D-", "D#", "E-", "F-", "F#", "G-", "G#", "A-", "A#", "B-"]
PAULA_PAL = 3546895          # clock / period = sample rate
C3_RATE = PAULA_PAL / 214    # 16574 Hz: the rate of a sample played at C-3


def note_index(n):
    """'C#2' -> 0 .. 35 (C-1 = 0)."""
    return NAMES.index(n[:2]) + 12 * (int(n[2]) - 1)


def note_name(i):
    return NAMES[i % 12] + str(i // 12 + 1)


def transpose(n, semis):
    return note_name(note_index(n) + semis)


# ---------------------------------------------------------------- instruments
class Sample:
    def __init__(self, name, data, volume=64, loop=None):
        """data: float array in -1..1; loop: (start, length) in samples, even."""
        d = np.clip(np.round(np.asarray(data) * 127), -128, 127).astype(np.int8)
        if len(d) & 1:
            d = np.append(d, np.int8(0))
        self.name, self.data, self.volume = name, d, volume
        self.loop = loop


def _t(n):
    return np.arange(n) / C3_RATE


def kick(length=0.22):
    t = _t(int(length * C3_RATE))
    f = 45 + 110 * np.exp(-t * 28)
    ph = 2 * np.pi * np.cumsum(f) / C3_RATE
    env = np.exp(-t * 9)
    click = np.exp(-t * 400) * 0.6
    return Sample("kick", np.tanh(1.8 * (np.sin(ph) * env + click)))


def snare(length=0.2, seed=1):
    rng = np.random.default_rng(seed)
    t = _t(int(length * C3_RATE))
    noise = rng.uniform(-1, 1, len(t))
    noise = noise - 0.6 * np.concatenate(([0], noise[:-1]))      # brighter
    tone = np.sin(2 * np.pi * 190 * t) * np.exp(-t * 30)
    return Sample("snare", np.tanh(1.5 * (noise * np.exp(-t * 16) * 0.8 + tone * 0.7)))


def hihat(length=0.06, seed=2, open_=False, gain=0.8):
    rng = np.random.default_rng(seed)
    n = int((0.25 if open_ else length) * C3_RATE)
    t = _t(n)
    noise = rng.uniform(-1, 1, n)
    hp = noise - np.concatenate(([0], noise[:-1]))
    env = np.exp(-t * (9 if open_ else 60))
    hp = hp / np.abs(hp).max()
    return Sample("ohat" if open_ else "hat", gain * hp * env)


def mix(name, *samples, volume=64):
    """Two drums at once in one channel (a kick and a clap)."""
    n = max(len(x.data) for x in samples)
    acc = np.zeros(n)
    for x in samples:
        acc[:len(x.data)] += x.data / 127
    return Sample(name, np.tanh(acc), volume)


def clap(seed=3):
    rng = np.random.default_rng(seed)
    t = _t(int(0.25 * C3_RATE))
    noise = rng.uniform(-1, 1, len(t))
    env = np.zeros(len(t))
    for d in (0, 0.011, 0.022):
        env += (t >= d) * np.exp(-np.maximum(t - d, 0) * 70) * 0.5
    env += (t >= 0.033) * np.exp(-np.maximum(t - 0.033, 0) * 14)
    bp = noise - np.concatenate(([0, 0], noise[:-2]))
    return Sample("clap", np.tanh(1.3 * bp * env))


def _wave(kind, n, cycles, detune_cycles=None, pw=0.5, harmonics=24):
    """A loop of n samples holding `cycles` periods (and a second voice of detune_cycles)."""
    x = np.arange(n) / n

    def one(c):
        ph = (x * c) % 1.0
        if kind == "saw":
            # band-limited saw: sum of harmonics
            return sum(np.sin(2 * np.pi * k * c * x) / k for k in range(1, harmonics + 1)) * 0.6
        if kind == "square":
            return sum(np.sin(2 * np.pi * k * c * x) / k
                       for k in range(1, harmonics + 1, 2)) * 0.9
        if kind == "pulse":
            return np.where(ph < pw, 1.0, -1.0) * 0.7
        if kind == "sine":
            return np.sin(2 * np.pi * c * x)
        if kind == "tri":
            return 2 * np.abs(2 * ph - 1) - 1
        raise ValueError(kind)
    w = one(cycles)
    if detune_cycles:
        w = 0.6 * (w + one(detune_cycles))
    return w / max(1e-9, np.abs(w).max())


def looped(name, kind, volume=48, cycles=1, detune=None, attack=0, harmonics=24, pw=0.5,
           cycle=128):
    """A sustained instrument: an optional attack, then a loop. cycle = samples a period:
    128 -> C-3 plays 129.5 Hz (bass, played at octave 2: 65 Hz), 64 -> C-3 plays 259 Hz."""
    n = cycle * cycles
    loop = _wave(kind, n, cycles, detune, pw, harmonics)
    if attack:
        a = np.tile(loop, attack)
        ramp = np.linspace(0, 1, len(a)) ** 0.7
        data = np.concatenate((a * ramp, loop))
        return Sample(name, data, volume, (len(a), n))
    return Sample(name, loop, volume, (0, n))


def pluck(name, kind="saw", decay=6.0, length=0.6, volume=56, harmonics=16, cycle=64):
    """A decaying note (arpeggios): the harmonics fade faster than the fundamental."""
    n = int(length * C3_RATE)
    t = _t(n)
    f = C3_RATE / cycle
    w = np.zeros(n)
    for k in range(1, harmonics + 1):
        if kind == "square" and k % 2 == 0:
            continue
        w += np.sin(2 * np.pi * k * f * t) / k * np.exp(-t * decay * (1 + 0.35 * k))
    return Sample(name, w / np.abs(w).max(), volume)


# ---------------------------------------------------------------- patterns, song
class Pattern:
    def __init__(self):
        self.rows = [[(None, 0, 0, 0) for _ in range(4)] for _ in range(64)]

    def put(self, row, ch, note=None, inst=0, eff=0, param=0):
        self.rows[row][ch] = (note, inst, eff, param)
        return self

    def effect(self, row, ch, eff, param):
        n, i, _, _ = self.rows[row][ch]
        self.rows[row][ch] = (n, i, eff, param)
        return self

    def copy(self):
        p = Pattern()
        p.rows = [list(r) for r in self.rows]
        return p

    def merge(self, other, channels):
        """Take the given channels from another pattern."""
        for r in range(64):
            for c in channels:
                self.rows[r][c] = other.rows[r][c]
        return self


class Song:
    def __init__(self, title, samples):
        self.title, self.samples = title, samples   # samples: list of Sample (instr 1..)
        self.patterns, self.order = [], []

    def inst(self, name):
        return 1 + [s.name for s in self.samples].index(name)

    def add(self, pattern):
        """Adds a pattern (once) and returns its number."""
        for i, p in enumerate(self.patterns):
            if p.rows == pattern.rows:
                return i
        self.patterns.append(pattern)
        return len(self.patterns) - 1

    def play(self, *patterns):
        for p in patterns:
            self.order.append(self.add(p))

    def to_bytes(self):
        out = bytearray(self.title.encode()[:20].ljust(20, b"\0"))
        for k in range(31):
            if k < len(self.samples):
                s = self.samples[k]
                ls, ll = s.loop if s.loop else (0, 2)
                out += s.name.encode()[:22].ljust(22, b"\0")
                out += struct.pack(">HBBHH", len(s.data) // 2, 0, s.volume, ls // 2, ll // 2)
            else:
                out += bytes(22) + struct.pack(">HBBHH", 0, 0, 0, 0, 1)
        assert len(self.order) <= 128
        out += bytes([len(self.order), 127])
        out += bytes(self.order + [0] * (128 - len(self.order)))
        out += b"M.K."
        for p in self.patterns:
            for row in p.rows:
                for note, inst, eff, param in row:
                    per = PERIODS[note_index(note)] if note else 0
                    out += struct.pack(">BBBB", (inst & 0xf0) | (per >> 8), per & 0xff,
                                       ((inst & 0x0f) << 4) | eff, param)
        for s in self.samples:
            out += s.data.tobytes()
        return bytes(out)

    def save(self, path):
        open(path, "wb").write(self.to_bytes())


# ---------------------------------------------------------------- instruments matched to
# an original's measures (tools-py/transcribe.py, docs/music.md)
def kick_sweep(f0=140, f1=52, tau=0.03, length=0.34, decay=7.0, drive=2.5):
    """A kick whose pitch falls from f0 to f1 (time constant tau), a click, saturation."""
    t = _t(int(length * C3_RATE))
    f = f1 + (f0 - f1) * np.exp(-t / tau)
    ph = 2 * np.pi * np.cumsum(f) / C3_RATE
    body = np.sin(ph) * np.exp(-t * decay)
    click = np.exp(-t * 500) * 0.8
    return Sample("kick", np.tanh(drive * (body + click)) / np.tanh(drive))


def snare_body(f=200, length=0.26, seed=4, tone=0.75):
    rng = np.random.default_rng(seed)
    t = _t(int(length * C3_RATE))
    noise = rng.uniform(-1, 1, len(t))
    bright = noise - 0.85 * np.concatenate(([0], noise[:-1]))
    tone_amp = tone
    tone_w = np.sin(2 * np.pi * f * t * (1 + 0.3 * np.exp(-t * 40))) * np.exp(-t * 22)
    return Sample("snare", np.tanh(1.6 * (tone_amp * tone_w + 0.8 * bright * np.exp(-t * 13))))


def harmonic_loop(name, db, volume=56, cycle=128):
    """A one-period loop with the given harmonic levels (dB relative to the fundamental)."""
    x = np.arange(cycle) / cycle
    w = sum(10 ** (d / 20) * np.sin(2 * np.pi * (k + 1) * x + 0.4 * k)
            for k, d in enumerate(db) if (k + 1) < cycle // 2)
    return Sample(name, w / np.abs(w).max(), volume, (0, cycle))


def supersaw_pluck(name, cycle=64, detune_cents=14, length=0.38, decay=7.0, bright=0.35,
                   volume=48, harmonics=40, tilt=1.0, fund=1.0):
    """Two detuned saws, the high harmonics fading faster (a bright synth pluck)."""
    n = int(length * C3_RATE)
    t = _t(n)
    f = C3_RATE / cycle
    w = np.zeros(n)
    for dt in (-detune_cents / 2, detune_cents / 2):
        fd = f * 2 ** (dt / 1200)
        for k in range(1, harmonics + 1):
            if k * fd > C3_RATE / 2:
                break
            a = (fund if k == 1 else 1.0) / k ** tilt
            w += np.sin(2 * np.pi * k * fd * t + k) * a * np.exp(-t * decay * (1 + bright * k / 4))
    w *= np.minimum(1, t / 0.002)
    return Sample(name, w / np.abs(w).max(), volume)
