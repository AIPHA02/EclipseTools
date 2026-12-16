#!/usr/bin/env python3
"""Draw assets/icon.ico: the grid glyph (the same 3x3 squares as the launcher row) on a blue rounded square.
Drawn from scratch here, so it is MIT like the code.

Needs:  pip install cairocffi numpy pillow
Usage:  python tools/make_icon.py
"""
import sys
from pathlib import Path

import cairocffi as cairo
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import make_background as mb                    # rounded(), solid_grid(), the palette

OUT = mb.ROOT / "assets" / "icon.ico"
SIZE = 256


def draw():
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, SIZE, SIZE)
    c = cairo.Context(s)
    c.set_antialias(cairo.ANTIALIAS_BEST)
    mb.rounded(c, 8, 8, SIZE - 16, SIZE - 16, 56)
    c.set_source_rgba(*mb.rgb(mb.ICON_COLORS[0]))
    c.fill()
    k = (SIZE - 16) / mb.ICON_BOX * 0.62
    c.translate(8 + (SIZE - 16 - mb.ICON_BOX * k) / 2, 8 + (SIZE - 16 - mb.ICON_BOX * k) / 2)
    c.scale(k, k)
    c.set_source_rgba(*mb.rgb(mb.GLYPH))
    mb.solid_grid(c)
    s.flush()
    buf = np.frombuffer(s.get_data(), np.uint8).reshape(SIZE, s.get_stride() // 4, 4)[:, :SIZE].copy()
    return Image.fromarray(buf[:, :, [2, 1, 0, 3]], "RGBA")      # cairo is BGRA, premultiplied


def main():
    img = draw()
    img.save(OUT, format="ICO", sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    print(OUT, OUT.stat().st_size, "bytes")


if __name__ == "__main__":
    main()
