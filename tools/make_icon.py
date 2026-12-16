#!/usr/bin/env python3
"""Draw assets/icon.ico: a white disc with a flat 4x4 grid and a small ring in the middle on a blue rounded square.
Drawn from scratch here, so it is MIT like the code.

Needs:  pip install cairocffi numpy pillow
Usage:  python tools/make_icon.py
"""
import math
from pathlib import Path

import cairocffi as cairo
import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "assets" / "icon.ico"
SIZE = 256
BLUE_TOP, BLUE_BOTTOM = (0.25, 0.52, 0.95), (0.10, 0.30, 0.72)
LINE = (0.05, 0.12, 0.35)           # dark navy: grid, ring and outline
CELLS = 4                           # 4x4 cells, three lines in each direction


def rounded(c, x, y, w, h, r):
    c.new_sub_path()
    c.arc(x + w - r, y + r, r, -math.pi / 2, 0)
    c.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
    c.arc(x + r, y + h - r, r, math.pi / 2, math.pi)
    c.arc(x + r, y + r, r, math.pi, 3 * math.pi / 2)
    c.close_path()


def draw():
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, SIZE, SIZE)
    c = cairo.Context(s)
    c.set_antialias(cairo.ANTIALIAS_BEST)
    # blue rounded square with a soft vertical gradient
    g = cairo.LinearGradient(0, 8, 0, SIZE - 8)
    g.add_color_stop_rgb(0, *BLUE_TOP)
    g.add_color_stop_rgb(1, *BLUE_BOTTOM)
    rounded(c, 8, 8, SIZE - 16, SIZE - 16, 56)
    c.set_source(g)
    c.fill()
    cx = cy = SIZE / 2
    r = 90
    # soft shadow under the disc
    c.arc(cx, cy + 6, r, 0, 2 * math.pi)
    c.set_source_rgba(0, 0, 0, 0.22)
    c.fill()
    # white disc
    c.arc(cx, cy, r, 0, 2 * math.pi)
    c.set_source_rgb(1, 1, 1)
    c.fill()
    # flat grid, clipped to the disc
    c.save()
    c.arc(cx, cy, r, 0, 2 * math.pi)
    c.clip()
    c.set_source_rgb(*LINE)
    c.set_line_width(11)
    for k in range(1, CELLS):
        off = -r + 2 * r * k / CELLS
        c.move_to(cx + off, cy - r)
        c.line_to(cx + off, cy + r)
        c.move_to(cx - r, cy + off)
        c.line_to(cx + r, cy + off)
    c.stroke()
    c.restore()
    # centre mark: a circle with a smaller white circle inside
    c.arc(cx, cy, 25, 0, 2 * math.pi)
    c.set_source_rgb(*LINE)
    c.fill()
    c.arc(cx, cy, 12, 0, 2 * math.pi)
    c.set_source_rgb(1, 1, 1)
    c.fill()
    # outline of the disc
    c.arc(cx, cy, r, 0, 2 * math.pi)
    c.set_source_rgb(*LINE)
    c.set_line_width(10)
    c.stroke()
    s.flush()
    buf = np.frombuffer(s.get_data(), np.uint8).reshape(SIZE, s.get_stride() // 4, 4)[:, :SIZE].copy()
    return Image.fromarray(buf[:, :, [2, 1, 0, 3]], "RGBA")      # cairo is BGRA, premultiplied


def main():
    img = draw()
    img.save(OUT, format="ICO", sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    print(OUT, OUT.stat().st_size, "bytes")


if __name__ == "__main__":
    main()
