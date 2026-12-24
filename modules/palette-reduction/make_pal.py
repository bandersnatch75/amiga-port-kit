#!/usr/bin/env python3
"""The Amiga palette of a track: its PAL16_N colours (T_PAL16 of the Falcon's trackN.bin:
track materials x fog, the ships' liveries x shades x fog, pads, decor) reduced to 256 by
weighted k-means; the track's own colours weigh most (the screen is mostly track). 240..247 are the HUD's
(ahud.i: band background and texts, the centre texts' sprites), the same on every track.
Writes build/data/PALn.BIN: 256 x RGB (8 bits), then PAL16_N bytes: Falcon colour -> Amiga
index (render.i ENGINE_AMIGA SPAN_SETUP; tools-py/check_track.py compares through it).
Usage: make_pal.py N [N...]
  --extra: the accelerated Amigas' palette PALnX.BIN (the same layout; the decor weighs
  more, the horizon band's colours in) and DATA/BANDn.DAT: the band's rows of scenery
  (TH_B0 .. TH_B1 - 1) as its indices (BAND_RW bytes a row; the row's sky colour: SKY_IDX,
  the copper's gradient), then their runs (the Falcon's T_BANDR rows, BAND_RW / BAND_CELL
  words: the run's end + $8000 scenery), then the inverse table of the palette (32768
  bytes: RGB555 -> index, texture.i tex_index: the textures' ramps), LZB (build/lzb)."""
import subprocess
import struct
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
FD = ROOT.parent / "velocity-falcon" / "build" / "data"
W = np.array([2.0, 4.0, 3.0])          # (distance weights of R, G, B)
RES0 = 240                              # 240..247: the HUD's (ahud.i), not the track's;
RES = [(0, 0, 0), (250, 210, 40), (0, 0, 0), (250, 250, 250),     # band background, sprite
       (235, 30, 170), (250, 210, 40), (0, 0, 0), (250, 250, 250),  # pair 0, weapon, pair 1
       (0, 0, 0)]                       # 248: the sky (racegame.i: its colour per line by the
SKY_IDX = 248                           #  copper, the track's gradient; here its flat colour)
NCOL = 256 - len(RES)


def consts(n):
    c = {}
    for line in (FD / f"track{n}.i").read_text().splitlines()[1:]:
        k, _, v = line.split("\t")
        c[k] = int(v)
    return c


def make(n, extra=False):
    c = consts(n)
    b = (FD / f"track{n}.bin").read_bytes()
    npal = c["PAL16_N"]
    v = np.array(struct.unpack(f">{npal}H", b[c["T_PAL16"]:c["T_PAL16"] + 2 * npal]))
    rgb = np.stack([(v >> 11) << 3, ((v >> 5) & 63) << 2, (v & 31) << 3], 1).astype(float)
    rgb += rgb // 32 * 0                # (kept as the Falcon shows them: low bits zero)
    wt = np.ones(npal)
    wt[:256] = 8.0                      # the track (materials, pads) x fog
    ships = np.arange(256, c["DEC_BASE"])
    fog = (ships - 256) % 8             # (OPP_BASE + 32 id + 8 shade + fog)
    wt[ships] = np.where(fog < 3, 6.0, np.where(fog < 6, 2.0, 0.7))   # the near ships: sharp
    wt[c["DEC_BASE"]:] = 3.0 if extra else 0.5    # the decor (fast machines only)
    nreal = npal
    if extra:                           # the horizon band's scenery pixels
        b0, b1 = struct.unpack(">HH", b[c["TH_B0"]:c["TH_B0"] + 4])
        rw = c["BAND_RW"]
        bp = np.array(struct.unpack(f">{(b1 - b0) * rw}H",
                      b[c["T_BAND"] + 2 * b0 * rw:c["T_BAND"] + 2 * b1 * rw])).reshape(-1, rw)
        sky = np.array(struct.unpack(f">{c['SKY_N']}H", b[c["T_SKY"]:c["T_SKY"] + 2 * c["SKY_N"]]))
        rows_sky = sky[c["BAND_E0"] + np.arange(b0, b1)][:, None]
        isky = bp == rows_sky
        bv = bp[~isky]
        bu, bc = np.unique(bv, return_counts=True)
        brgb = np.stack([(bu >> 11) << 3, ((bu >> 5) & 63) << 2, (bu & 31) << 3], 1).astype(float)
        rgb = np.concatenate([rgb, brgb])
        wt = np.concatenate([wt, bc / bc.sum() * 1500.0])
    uniq, inv = np.unique(rgb, axis=0, return_inverse=True)
    inv = inv.reshape(-1)
    uw = np.bincount(inv, weights=wt)
    if len(uniq) <= NCOL:
        cent = uniq.copy()
    else:                               # k-means from the heaviest colours
        order = np.argsort(-uw)
        cent = uniq[order[:NCOL]].copy()
        for _ in range(60):
            d = (((uniq[:, None, :] - cent[None]) ** 2) * W).sum(-1)
            lab = d.argmin(1)
            for k in range(len(cent)):
                m = lab == k
                if m.any():
                    cent[k] = (uniq[m] * uw[m, None]).sum(0) / uw[m].sum()
    cent = np.clip(np.round(cent), 0, 255)
    d = (((uniq[:, None, :] - cent[None]) ** 2) * W).sum(-1)
    lab = d.argmin(1)
    near = lab[inv]
    err = np.sqrt(((rgb - cent[near]) ** 2).sum(1))
    idx = np.where(np.arange(len(cent)) < RES0, np.arange(len(cent)),
                   np.arange(len(cent)) + len(RES))     # (around the HUD's entries)
    remap = idx[near[:nreal]].astype(np.uint8)
    pal = np.zeros((256, 3), np.uint8)
    pal[idx] = cent
    pal[RES0:RES0 + len(RES)] = RES
    pal[SKY_IDX] = cent[near[c["SKY_COL"]]]
    out = pal.tobytes() + remap.tobytes()
    if len(out) & 1:
        out += b"\0"
    (ROOT / "build" / "data").mkdir(parents=True, exist_ok=True)
    (ROOT / "build" / "data" / f"PAL{n}{'X' if extra else ''}.BIN").write_bytes(out)
    if extra:                           # the band's indices: its scenery, the sky 248
        bidx = idx[near[nreal:]]
        lut = dict(zip(bu.tolist(), bidx.tolist()))
        band = np.vectorize(lambda v: lut.get(v, SKY_IDX))(bp)
        band[isky] = SKY_IDX
        cw = rw // c["BAND_CELL"]
        runs = b[c["T_BANDR"] + 2 * b0 * cw:c["T_BANDR"] + 2 * b1 * cw]
        raw = ROOT / "build" / "data" / f"band{n}.raw"
        # the inverse table (texture.i tex_index): RGB555 -> the nearest of the track's
        # entries (not the HUD's nor the sky's), as the Falcon shows RGB565 (low bits 0)
        q = np.arange(32768)
        q8 = np.stack([(q >> 10) << 3, ((q >> 5) & 31) << 3, (q & 31) << 3], 1).astype(float)
        inv = np.zeros(32768, np.uint8)
        for k in range(0, 32768, 4096):
            dd = (((q8[k:k + 4096, None, :] - cent[None]) ** 2) * W).sum(-1)
            inv[k:k + 4096] = idx[dd.argmin(1)]
        raw.write_bytes(band.astype(np.uint8).tobytes() + runs + inv.tobytes())
        dat = ROOT / "emu" / "hd" / "DATA" / f"BAND{n}.DAT"
        subprocess.run([str(ROOT / "build" / "lzb"), str(raw), str(dat)], check=True,
                       stdout=subprocess.DEVNULL)
        berr = np.sqrt(((brgb - cent[near[nreal:]]) ** 2).sum(1))
        print(f"  band rows {b0}..{b1 - 1}: {len(bu)} colours, error mean "
              f"{(berr * bc).sum() / bc.sum():.1f}; {dat.stat().st_size} bytes")
    print(f"track {n}: {len(uniq)} distinct colours -> {min(NCOL, len(uniq))}; error (RGB "
          f"distance) track mean {err[:256].mean():.1f} max {err[:256].max():.1f}, ships "
          f"mean {err[256:c['DEC_BASE']].mean():.1f} max {err[256:c['DEC_BASE']].max():.1f}")


args = sys.argv[1:]
ext = "--extra" in args
for a in args:
    if a != "--extra":
        make(int(a), ext)
