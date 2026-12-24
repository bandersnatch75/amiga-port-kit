#!/usr/bin/env python3
"""Copies directories of an Amiga floppy image (ADF, OFS or FFS) into a folder of the Mac.
  adf_extract.py DISK.adf DEST DIR [DIR ...]   (top-level directories, e.g. C libs)
Used by scripts/wbtest.sh: the Workbench 3.1 boot disk's commands and libraries."""
import os
import struct
import sys

B = 512


def main():
    d = open(sys.argv[1], "rb").read()
    ffs = d[3] & 1
    blk = lambda n: d[n * B:(n + 1) * B]                       # noqa: E731
    lng = lambda b, i: struct.unpack(">i", b[i * 4:i * 4 + 4])[0]  # noqa: E731

    def name(b):
        return b[B - 79:B - 79 + b[B - 80]].decode("latin1")

    def listdir(n):
        b, out = blk(n), []
        for i in range(6, 78):                                 # the hash table
            h = lng(b, i)
            while h:
                e = blk(h)
                out.append((name(e), lng(e, 127), h))          # (secondary type 2: a dir)
                h = lng(e, 124)
        return out

    def readfile(h):
        hdr = blk(h)
        size = struct.unpack(">I", hdr[B - 188:B - 184])[0]
        data = b""
        while True:
            for i in range(lng(hdr, 2)):                       # data blocks, listed backwards
                db = blk(lng(hdr, 77 - i))
                data += db if ffs else db[24:]
            if not lng(hdr, 126):
                break
            hdr = blk(lng(hdr, 126))                           # (extension block)
        return data[:size]

    def extract(n, dest):
        os.makedirs(dest, exist_ok=True)
        for nm, t, h in listdir(n):
            p = os.path.join(dest, nm)
            if t == 2:
                extract(h, p)
            else:
                open(p, "wb").write(readfile(h))

    for nm, t, h in listdir(880):                              # (the root block)
        if nm in sys.argv[3:]:
            extract(h, os.path.join(sys.argv[2], nm))


if __name__ == "__main__":
    main()
