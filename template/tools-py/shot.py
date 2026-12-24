#!/usr/bin/env python3
"""SHOT.BIN of an Amiga program (header "VSHT", w, h; palette 256 x RGB; 8 bitplanes) ->
PNG, and its chunky pixels.
  shot.py SHOT.BIN out.png [CHUNKY.BIN]   (with CHUNKY.BIN: compares the planes to it)"""
import struct
import sys

import numpy as np
from PIL import Image


def read(path):
    d = open(path, "rb").read()
    assert d[:4] == b"VSHT", "not a shot"
    w, h = struct.unpack(">HH", d[4:8])
    pal = np.frombuffer(d[8:8 + 768], np.uint8).reshape(256, 3)
    pl = w * h // 8
    planes = np.frombuffer(d[776:776 + 8 * pl], np.uint8).reshape(8, h, w // 8)
    bits = np.unpackbits(planes, axis=2)            # (8, h, w), msb first
    pix = np.zeros((h, w), np.uint8)
    for k in range(8):
        pix |= bits[k] << k
    return pix, pal


if __name__ == "__main__":
    pix, pal = read(sys.argv[1])
    Image.fromarray(pal[pix]).save(sys.argv[2])
    if len(sys.argv) > 3:
        ref = np.frombuffer(open(sys.argv[3], "rb").read(), np.uint8).reshape(pix.shape)
        bad = np.count_nonzero(ref != pix)
        print(f"{bad} pixels differ out of {pix.size}")
        if bad:
            y, x = np.argwhere(ref != pix)[0]
            print(f"first at {x},{y}: chunky {ref[y, x]} planes {pix[y, x]}")
            sys.exit(1)
