#!/usr/bin/env python3
"""A test: one of the owner's original tracks (Suno MP3) cut into bars, the K bars that best
stand for all the others kept (k-medoids on a spectral fingerprint: 16 steps x 24 bands),
the song played again as a chain of those (each bar replaced by its representative), as
Paula would play it: 8-bit signed, mono, at a Paula rate (period 322: 11015 Hz), no
interpolation (each sample held: the WAV at 4 x that rate).
Writes build/music/slice_NAME_K.wav (and slice_NAME_full.wav: the song uncut, as Paula would
play it: the witness of the 8-bit sound alone) and prints the memory the K bars take.
  slice_music.py FILE.mp3 BPM [--k 12 20] [--period 322] [--first S]
The beat grid: BPM and the first beat (analyse_music.py) refined on the onsets."""
import argparse
import struct
import subprocess
import wave
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
PAL_CLOCK = 3546895


def decode(path, sr):
    raw = subprocess.run(["ffmpeg", "-v", "quiet", "-i", str(path), "-ac", "1", "-ar",
                          str(sr), "-f", "s16le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.int16).astype(np.float64) / 32768


def onsets(x, sr, hop=256):
    n = len(x) // hop
    fr = x[:n * hop].reshape(n, hop)
    e = np.log1p(100 * (fr ** 2).sum(1))
    o = np.maximum(np.diff(e, prepend=e[0]), 0)
    return o, sr / hop


def refine_grid(x, sr, bpm, first):
    """BPM and the first beat that put the most onset energy on the beats."""
    o, fps = onsets(x, sr)
    best = None
    for b in np.arange(bpm - 0.3, bpm + 0.301, 0.01):
        period = 60 / b * fps
        nb = int((len(o) - first * fps) / period) - 1
        for ph in np.arange(-0.06, 0.0601, 0.005):
            idx = np.round((first + ph) * fps + np.arange(nb) * period).astype(int)
            idx = idx[(idx >= 0) & (idx < len(o))]
            s = o[idx].mean()
            if best is None or s > best[0]:
                best = (s, b, first + ph)
    return best[1], best[2]


def fingerprint(seg):
    f = []
    for s in np.array_split(seg, 16):
        sp = np.abs(np.fft.rfft(s * np.hanning(len(s))))
        bands = np.geomspace(2, len(sp), 25).astype(int)
        f.append(np.log1p(50 * np.array([sp[a:max(a + 1, c)].mean()
                                         for a, c in zip(bands[:-1], bands[1:])])))
    f = np.concatenate(f)
    return f / (np.linalg.norm(f) + 1e-9)


def kmedoids(d, k, iters=50, fixed=0):
    """fixed: the first bars kept as their own (an intro whose bars match nothing else)."""
    n = len(d)
    med = list(range(fixed)) or [int(np.argmin(d.sum(1)))]  # greedy start
    while len(med) < k:
        cur = d[:, med].min(1)
        gain = [(cur - np.minimum(cur, d[:, j])).sum() if j not in med else -1
                for j in range(n)]
        med.append(int(np.argmax(gain)))
    for _ in range(iters):                           # swaps while they lower the cost
        cost = d[:, med].min(1).sum()
        better = False
        for i in range(fixed, k):
            for j in range(n):
                if j in med:
                    continue
                m2 = med[:i] + [j] + med[i + 1:]
                c2 = d[:, m2].min(1).sum()
                if c2 < cost - 1e-12:
                    med, cost, better = m2, c2, True
        if not better:
            break
    return med, d[:, med].argmin(1)


def write_slc(path, period, med, lab, slices, lead, blen):
    """The player's file (src/slcplay.i): "SLC1", period, slices, slice bytes, lead bytes,
    bars; the bars' slice numbers (bytes, even count); the lead (before the first beat:
    played once), the slices (8-bit signed)."""
    seq = bytes(med.index(med[l]) for l in lab)
    if len(seq) & 1:
        seq += seq[-1:]                              # (even: a bar more of the last)
    lead = lead[:len(lead) & ~1]
    head = b"SLC1" + struct.pack(">5H", period, len(med), blen, len(lead), len(seq))
    body = seq + lead.astype(np.int8).tobytes()
    body += b"".join(slices[m].astype(np.int8).tobytes() for m in med)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(head + body)
    print(f"  -> {path} ({(len(head) + len(body)) // 1024} KB)")
    return head


def write_slx(path, base_head, med, bars, nbar, fade):
    """The rest of the song for machines with fast RAM (src/slcplay.i, racegame.i
    slc_xload): "SLX1", bars, extra slices, the base file's 14-byte header (the match),
    per bar of the whole song a word: < K its slice in the base file, else K + its slice
    here; then the extra slices (8-bit signed, faded as the base's). Each bar of the song
    once: none of the base's slices again."""
    ramp = np.linspace(0, 1, fade)
    k = len(med)
    seq, extra = [], []
    for i in range(nbar):
        if i in med:
            seq.append(med.index(i))
        else:
            seq.append(k + len(extra))
            b = bars[i].copy()
            b[:fade] *= ramp
            b[-fade:] *= ramp[::-1]
            extra.append(np.clip(np.round(b * 127), -128, 127).astype(np.int8).tobytes())
    data = (b"SLX1" + struct.pack(">2H", nbar, len(extra)) + base_head
            + struct.pack(f">{nbar}H", *seq) + b"".join(extra))
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)
    print(f"  -> {path} ({len(data) // 1024} KB: {len(extra)} bars more, {nbar} in the song)")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("mp3")
    ap.add_argument("bpm", type=float)
    ap.add_argument("--first", type=float, default=None)
    ap.add_argument("--k", type=int, nargs="+", default=[12, 20])
    ap.add_argument("--period", type=int, default=322)
    ap.add_argument("--intro", type=int, default=0, help="the first N bars kept as they are")
    ap.add_argument("--out", help="also write this .SLC (the first K's slices)")
    ap.add_argument("--xout", help="with --out: the rest of the song, its other bars (fast RAM)")
    ap.add_argument("--nowav", action="store_true")
    a = ap.parse_args()
    name = Path(a.mp3).stem
    rate = PAL_CLOCK / a.period
    xa = decode(a.mp3, 22050)
    first = a.first
    if first is None:
        out = subprocess.run([str(ROOT / "tools" / "venv" / "bin" / "python"),
                              str(ROOT / "tools-py" / "analyse_music.py"), a.mp3],
                             capture_output=True, text=True).stdout
        first = float(out.split("first beat ")[1].split(" ")[0])
    bpm, first = refine_grid(xa, 22050, a.bpm, first)
    sr = int(round(rate))
    x = decode(a.mp3, sr)                            # (ffmpeg's resampler: the anti-alias)
    x = x / (np.abs(x).max() + 1e-9) * 0.98
    bar = 4 * 60 / bpm * sr
    blen = int(round(bar)) & ~1                      # (Paula: words)
    lead = int(round(first * sr)) & ~1               # the part before the first beat: kept
    nbar = (len(x) - lead) // blen
    bars = [x[lead + i * blen: lead + (i + 1) * blen] for i in range(nbar)]
    fp = np.array([fingerprint(b) for b in bars])
    d = 1 - fp @ fp.T
    print(f"{name}: {bpm:.2f} BPM, first beat {first:.3f} s, {nbar} bars of {blen} samples"
          f" ({blen / sr:.3f} s) at {rate:.0f} Hz, lead {lead} samples")
    outdir = ROOT / "build" / "music"
    outdir.mkdir(parents=True, exist_ok=True)
    def write(y, p):
        held = np.repeat(y, 4) / 128                 # Paula: each sample held
        with wave.open(str(p), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(int(round(rate * 4)))
            w.writeframes((held * 32767).astype("<i2").tobytes())
    if not a.nowav:
        full = np.clip(np.round(x * 127), -128, 127)  # the witness: the whole song, uncut
        write(full, outdir / f"slice_{name}_full.wav")
        print(f"  uncut (8 bits, {rate:.0f} Hz): {len(full) // 1024} KB -> "
              f"build/music/slice_{name}_full.wav")
    fade = 24                                        # (the seams: 2 ms in, 2 ms out)
    ramp = np.linspace(0, 1, fade)
    for k in a.k:
        med, lab = kmedoids(d, k, fixed=a.intro)
        slices = {}
        for m in med:
            s = bars[m].copy()
            s[:fade] *= ramp
            s[-fade:] *= ramp[::-1]
            slices[m] = np.clip(np.round(s * 127), -128, 127)
        song = [np.clip(np.round(x[:lead] * 127), -128, 127)]
        song += [slices[med[l]] for l in lab]
        y = np.concatenate(song)
        mem = lead + k * blen
        p = outdir / f"slice_{name}_{k}.wav"
        if not a.nowav:
            write(y, p)
        if a.out and k == a.k[0]:
            head = write_slc(Path(a.out), a.period, med, lab, slices, song[0], blen)
            if a.xout:
                write_slx(Path(a.xout), head, med, bars, nbar, fade)
        err = d[np.arange(nbar), [med[l] for l in lab]]
        print(f"  K {k}: {mem // 1024} KB, mean distance {err.mean():.4f} max {err.max():.4f}"
              f" -> {p.relative_to(ROOT)}")
        print("   sequence:", " ".join(chr(65 + med.index(med[l])) if med.index(med[l]) < 26
                                       else chr(97 + med.index(med[l]) - 26) for l in lab))


if __name__ == "__main__":
    main()
