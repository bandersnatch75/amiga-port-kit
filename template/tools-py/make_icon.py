#!/usr/bin/env python3
"""The Workbench icons (the classic format any Workbench 2.0+ reads: a DiskObject and two
4-colour images, normal and selected, in the Workbench 3.1 palette: grey, black, white, blue).
From Velocity AGA (its picture was a title ship drawn flat from the game's meshes: a game can
draw its own picture() the same way, or give a PNG).

  make_icon.py OUT.info [--png PICTURE]           the game (a tool) -> also build/icon_preview.png
  make_icon.py --drawer OUT.info [--png PICTURE]  its drawer
  make_icon.py --readme OUT.info                  README.TXT (a page; opened by MultiView)
"""
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
W, H = 56, 30
WB = np.array([(170, 170, 170), (0, 0, 0), (255, 255, 255), (102, 136, 187)], float)
STACK = 16384


def picture(png=None):
    """the tool's and drawer's picture: PNG (any size: scaled into 56 x 30, each pixel the
    nearest of the 4 Workbench colours), or a plain one: a screen, a square on it"""
    if png:
        im = Image.open(png).convert("RGB")
        im.thumbnail((W, H), Image.LANCZOS)
        a = np.asarray(im, float)
        d = ((a[:, :, None, :] - WB[None, None]) ** 2).sum(3)
        img = np.zeros((H, W), int)
        y0, x0 = (H - a.shape[0]) // 2, (W - a.shape[1]) // 2
        img[y0:y0 + a.shape[0], x0:x0 + a.shape[1]] = d.argmin(2)
        return img
    img = np.zeros((H, W), int)
    img[2:26, 8:48] = 1                        # the screen, its frame black
    img[4:24, 10:46] = 3                       # blue inside
    img[10:18, 24:32] = 2                      # a white square
    img[26:29, 22:34] = 1                      # the stand
    return img


def page():
    """a sheet of text, its top right corner folded"""
    h, w = 30, 28
    img = np.zeros((h, w), int)
    x0, x1, y0, y1, f = 4, 23, 1, 28, 6
    img[y0:y1 + 1, x0:x1 + 1] = 2
    img[y0, x0:x1 - f + 1] = 1
    img[y1, x0:x1 + 1] = 1
    img[y0:y1 + 1, x0] = 1
    img[y0 + f:y1 + 1, x1] = 1
    for i in range(f + 1):                     # the fold: the corner cut, its triangle grey
        img[y0 + i, x1 - f + i] = 1
        img[y0 + i, x1 - f + i + 1:x1 + 1] = 0
        img[y0 + i:y0 + f + 1, x1 - f + i] = np.where(i == 0, 1, img[y0 + i:y0 + f + 1, x1 - f + i])
    img[y0 + f, x1 - f:x1 + 1] = 1
    img[y0:y0 + f + 1, x1 - f] = 1
    for k, y in enumerate(range(y0 + 4, y1 - 2, 3)):   # the lines of text, blue
        img[y, x0 + 3:(x1 - f - 2 if y < y0 + f else x1 - 3) - (k % 3) * 2] = 3
    return img


def planes(img):
    """4 colours -> 2 bit planes, rows of words."""
    H, W = img.shape
    wpr = (W + 15) // 16
    data = b""
    for p in range(2):
        for y in range(H):
            bits = 0
            for x in range(wpr * 16):
                v = int(img[y, x]) if x < W else 0
                bits = (bits << 1) | ((v >> p) & 1)
            data += bits.to_bytes(wpr * 2, "big")
    return data


def image(img):
    # struct Image: LeftEdge, TopEdge, Width, Height, Depth, ImageData (non zero: present),
    # PlanePick, PlaneOnOff, NextImage
    h, w = img.shape
    return struct.pack(">hhhhhIBBI", 0, 0, w, h, 2, 1, 3, 0, 0) + planes(img)


def bstr(t):
    """a string of the icon file: its length with the 0, then it"""
    b = t.encode("latin1") + b"\0"
    return struct.pack(">I", len(b)) + b


def main():
    args = sys.argv[1:]
    png = None
    if "--png" in args:
        i = args.index("--png")
        png = args[i + 1]
        del args[i:i + 2]
    kind = "tool"
    if args and args[0] in ("--drawer", "--readme"):
        kind = args.pop(0)[2:]
    if not args:
        sys.exit(__doc__)
    out = Path(args[0])
    img = page() if kind == "readme" else picture(png)
    h, w = img.shape
    sel = np.where(img == 0, 1, np.where(img == 1, 0, img))   # selected: grey and black swapped
    # struct Gadget (44 bytes): NextGadget, Left, Top, Width, Height, Flags (GADGHIMAGE |
    # GADGIMAGE), Activation (RELVERIFY | GADGIMMEDIATE), GadgetType (BOOLGADGET),
    # GadgetRender, SelectRender (non zero: present), GadgetText, MutualExclude, SpecialInfo,
    # GadgetID, UserData (WB_DISKREVISION 1)
    gadget = struct.pack(">IhhhhHHHIIIIIHI", 0, 0, 0, w, h + 1, 0x0006, 0x0003, 0x0001,
                         1, 1, 0, 0, 0, 0, 1)
    NO_POS = 0x80000000
    # struct DiskObject: magic $E310, version 1, the gadget, type (WBDRAWER 2, WBTOOL 3,
    # WBPROJECT 4), pad, DefaultTool, ToolTypes, CurrentX, CurrentY, DrawerData, ToolWindow,
    # StackSize (non zero pointers: present after the images)
    dtype = {"drawer": 2, "tool": 3, "readme": 4}[kind]
    head = struct.pack(">HH", 0xE310, 1) + gadget + struct.pack(
        ">BBIIIIIII", dtype, 0, 1 if kind == "readme" else 0, 0, NO_POS, NO_POS,
        1 if kind == "drawer" else 0, 0, STACK if kind == "tool" else 0)
    data = head
    if kind == "drawer":
        # struct DrawerData: its window (struct NewWindow: Left, Top, Width, Height, pens,
        # IDCMP, Flags, 5 pointers, MinWidth, MinHeight, MaxWidth, MaxHeight, Type
        # WBENCHSCREEN), then CurrentX, CurrentY
        data += struct.pack(">hhhhBBIIIIIIIhhHHH", 80, 40, 320, 110, 255, 255, 0, 0,
                            0, 0, 0, 0, 0, 90, 40, 0xFFFF, 0xFFFF, 1) + struct.pack(">ii", 0, 0)
    data += image(img) + image(sel)
    if kind == "readme":
        data += bstr("SYS:Utilities/MultiView")             # DefaultTool
    if kind == "drawer":
        data += struct.pack(">IH", 0, 0)       # DrawerData 2.0+: Flags, ViewModes (default)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_bytes(data)
    (ROOT / "build").mkdir(exist_ok=True)
    if kind == "tool":
        prev = np.concatenate([WB[img], np.full((h, 4, 3), 255.0), WB[sel]], 1).astype(np.uint8)
        Image.fromarray(prev).resize(((2 * w + 4) * 4, h * 4), Image.NEAREST).save(
            ROOT / "build" / "icon_preview.png")
    else:
        prev = WB[img].astype(np.uint8)
        Image.fromarray(prev).resize((w * 4, h * 4), Image.NEAREST).save(
            ROOT / "build" / f"icon_{kind}.png")
    print(f"{out}: {len(data)} bytes, {w}x{h}, 4 colours")


if __name__ == "__main__":
    main()
