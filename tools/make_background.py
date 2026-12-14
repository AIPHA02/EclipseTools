#!/usr/bin/env python3
"""Draw the launcher background (assets/background.jpg). Original artwork, MIT licensed.

A dark panel with a faint teal box grid, one pink highlighted cell, and a soft
plate behind each launcher button. The plates line up with LAUNCHER_LAYOUT in
src/Launcher.ahk (top and height are fractions of the window), so keep the two in sync.

Needs:  pip install cairocffi numpy pillow
Usage:  python tools/make_background.py     then   python tools/embed_assets.py
"""
import math
from pathlib import Path

import cairocffi as cairo
import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "assets" / "background.jpg"
S = 1024                      # the picture is square, like the launcher window
CELL = 64                     # grid cell size

TEAL = (0.0, 1.0, 0.8)        # ACCENT 00FFCC
PINK = (1.0, 0.24, 0.6)
BG_TOP, BG_BOTTOM = (0.125, 0.14, 0.14), (0.075, 0.08, 0.08)

# name -> (top, height) as fractions of the window, same numbers as LAUNCHER_LAYOUT
BUTTON_ROWS = [(0.28, 0.11), (0.41, 0.11), (0.54, 0.11), (0.67, 0.11)]
TITLE_ROW = (0.08, 0.15)


def rounded(ctx, x, y, w, h, r):
    ctx.new_sub_path()
    ctx.arc(x + w - r, y + r, r, -math.pi / 2, 0)
    ctx.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
    ctx.arc(x + r, y + h - r, r, math.pi / 2, math.pi)
    ctx.arc(x + r, y + r, r, math.pi, 3 * math.pi / 2)
    ctx.close_path()


def main():
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, S, S)
    c = cairo.Context(surf)
    c.set_antialias(cairo.ANTIALIAS_BEST)

    # base: soft vertical gradient plus a faint teal halo behind the buttons
    g = cairo.LinearGradient(0, 0, 0, S)
    g.add_color_stop_rgb(0, *BG_TOP)
    g.add_color_stop_rgb(1, *BG_BOTTOM)
    c.set_source(g)
    c.paint()
    halo = cairo.RadialGradient(S / 2, S * 0.5, 40, S / 2, S * 0.5, S * 0.75)
    halo.add_color_stop_rgba(0, *TEAL, 0.10)
    halo.add_color_stop_rgba(1, *TEAL, 0.0)
    c.set_source(halo)
    c.paint()

    # box grid: thin lines that fade out towards the corners
    c.set_line_width(1.4)
    for i in range(0, S + 1, CELL):
        for horizontal in (True, False):
            lg = cairo.LinearGradient(0, 0, S, 0) if horizontal else cairo.LinearGradient(0, 0, 0, S)
            lg.add_color_stop_rgba(0.0, *TEAL, 0.05)
            lg.add_color_stop_rgba(0.5, *TEAL, 0.16)
            lg.add_color_stop_rgba(1.0, *TEAL, 0.05)
            c.set_source(lg)
            if horizontal:
                c.move_to(0, i + 0.5)
                c.line_to(S, i + 0.5)
            else:
                c.move_to(i + 0.5, 0)
                c.line_to(i + 0.5, S)
            c.stroke()

    # a few outlined cells in the free strip at the bottom, one of them highlighted pink
    def cell(col, row, color, fill, line, glow):
        x, y = col * CELL + 5, row * CELL + 5
        w = CELL - 10
        if glow:
            for k, a in ((18, 0.05), (12, 0.08), (7, 0.12), (3, 0.18)):
                rounded(c, x - k, y - k, w + 2 * k, w + 2 * k, 10 + k)
                c.set_source_rgba(*color, a)
                c.fill()
        rounded(c, x, y, w, w, 10)
        c.set_source_rgba(*color, fill)
        c.fill_preserve()
        c.set_source_rgba(*color, line)
        c.set_line_width(2.2)
        c.stroke()

    for col, row in ((3, 13), (4, 13), (3, 14), (4, 14), (5, 14)):
        cell(col, row, TEAL, 0.05, 0.35, False)
    cell(11, 13, PINK, 0.30, 0.95, True)
    cell(12, 13, TEAL, 0.05, 0.30, False)

    # plates behind the four buttons
    for top, height in BUTTON_ROWS:
        y = (top + 0.012) * S
        h = (height - 0.024) * S
        x, w = S * 0.13, S * 0.74
        for k, a in ((16, 0.025), (10, 0.04), (5, 0.06)):          # soft teal glow around the plate
            rounded(c, x - k, y - k, w + 2 * k, h + 2 * k, h / 2 + k)
            c.set_source_rgba(*TEAL, a)
            c.fill()
        rounded(c, x, y, w, h, h / 2)
        pg = cairo.LinearGradient(0, y, 0, y + h)
        pg.add_color_stop_rgba(0, 0.05, 0.06, 0.06, 0.80)
        pg.add_color_stop_rgba(1, 0.03, 0.04, 0.04, 0.88)
        c.set_source(pg)
        c.fill_preserve()
        c.set_source_rgba(*TEAL, 0.45)
        c.set_line_width(2.0)
        c.stroke()

    # thin accent line under the title
    ty = (TITLE_ROW[0] + TITLE_ROW[1] + 0.012) * S
    lg = cairo.LinearGradient(S * 0.22, 0, S * 0.78, 0)
    lg.add_color_stop_rgba(0.0, *TEAL, 0.0)
    lg.add_color_stop_rgba(0.5, *TEAL, 0.75)
    lg.add_color_stop_rgba(1.0, *TEAL, 0.0)
    c.set_source(lg)
    c.set_line_width(2.5)
    c.move_to(S * 0.22, ty)
    c.line_to(S * 0.78, ty)
    c.stroke()

    # to an array, add a whisper of noise so the dark gradients don't band, save as JPEG
    buf = np.frombuffer(surf.get_data(), np.uint8).reshape(S, S, 4)[:, :, :3][:, :, ::-1].astype(np.int16)
    rng = np.random.default_rng(7)
    buf = np.clip(buf + rng.integers(-1, 2, (S, S, 1)), 0, 255).astype(np.uint8)
    Image.fromarray(buf, "RGB").save(OUT, quality=90, subsampling=0, optimize=True)
    print(OUT, OUT.stat().st_size, "bytes")


if __name__ == "__main__":
    main()
