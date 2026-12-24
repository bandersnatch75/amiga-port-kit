#!/usr/bin/env python3
"""PROF.BIN (src/prof.i) + the vasm listing of the same build -> where the time goes.
Usage: prof.py PROF.BIN listing.lst [TOP_LINES]
Per routine (the nearest global label at or before the sample, section 0) and the hottest
source lines (the listing's instruction at the sample's address)."""
import re
import struct
import sys
from collections import Counter

prof, lst = sys.argv[1], sys.argv[2]
top = int(sys.argv[3]) if len(sys.argv) > 3 else 25
d = open(prof, "rb").read()
tag, base, n, out = struct.unpack(">4sIII", d[:16])
hist = struct.unpack(f">{n}I", d[16:16 + 4 * n])
total = sum(hist) + out

syms, lines = [], []
for ln in open(lst, errors="replace"):
    m = re.match(r"^([A-Za-z_][\w]*)\s+00:([0-9A-F]{8})\s*$", ln)
    if m:
        syms.append((int(m.group(2), 16), m.group(1)))
        continue
    m = re.match(r"^00:([0-9A-F]{8}) [0-9A-F]+\s+\t\s*(\d+):\s?(.*)$", ln)
    if m:
        lines.append((int(m.group(1), 16), m.group(3).strip()))
syms = sorted(x for x in syms if not x[1].startswith("VP_"))   # (render.i patch sites)
lines.sort()
# local labels (".span:" at the start of a listed instruction): finer parts of a routine
locs = []
for a, txt in lines:
    m = re.match(r"^(\.\w+):", txt)
    if m:
        s0 = None
        lo = [x for x in syms if x[0] <= a]
        locs.append((a, (lo[-1][1] if lo else "?") + m.group(1)))
locs.sort()
for i, (a, txt) in enumerate(lines):                # a gap after a line: its macro / rept
    if i + 1 < len(lines) and lines[i + 1][0] - a > 10:   #  expansion (not in the listing)
        lines[i] = (a, txt + "   [+ expansion]")

def find(tab, a):
    lo, hi = 0, len(tab) - 1
    r = None
    while lo <= hi:
        mid = (lo + hi) // 2
        if tab[mid][0] <= a:
            r = tab[mid]
            lo = mid + 1
        else:
            hi = mid - 1
    return r

per, perl, perp = Counter(), Counter(), Counter()
for i, c in enumerate(hist):
    if c:
        a = i * 4
        s = find(syms, a)
        per[s[1] if s else "?"] += c
        lc = find(locs, a)
        perp[lc[1] if lc and s and lc[0] >= s[0] else (s[1] if s else "?")] += c
        l = find(lines, a)
        perl[(l[0], l[1]) if l else (a, "?")] += c
print(f"{total} samples ({out} outside the code)")
for name, c in per.most_common():
    if c * 1000 < total:
        break
    print(f"{100 * c / total:6.1f}%  {name}")
print("\nparts (local labels):")
for name, c in perp.most_common(top):
    print(f"{100 * c / total:6.1f}%  {name}")
print("\nhottest lines:")
for (a, txt), c in perl.most_common(top):
    s = find(syms, a)
    print(f"{100 * c / total:5.1f}%  {s[1] if s else '?':16s} {a:06x}  {txt[:70]}")
