#!/usr/bin/env python3
"""Redraw the rows of the launcher picture (assets/background.jpg, 960x1280, four rows).

Layout, top to bottom: a card with the program's own mark (the three tool icons, drawn here), four
rows (Grid, Egg, Honey, Subway) with a coloured icon and a chevron, and a quiet footer for the version
and the pin toggle. Everything is drawn by this script, so the picture is MIT like the code.
The labels and their descriptions are NOT in the picture: src/Launcher.ahk
puts real Text controls on the rows, so they use the same font as the other windows.

The row geometry below must match LAUNCHER_LAYOUT and the LAUNCHER_* fractions in
src/Launcher.ahk (every number there is the number here divided by 960 or 1280).
The picture is drawn from scratch on every run.

Needs:  pip install cairocffi numpy pillow
Usage:  python tools/make_background.py     then   python tools/embed_assets.py
"""
import math
from pathlib import Path

import cairocffi as cairo
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "background.jpg"
W, H = 960, 1280                          # 3:4, like the launcher window

# --- palette (the UI_* colours in src/Common.ahk): iOS-style dark "inset grouped" ---
BG = "000000"                             # UI_GROUND
ROW_FILL = "1C1C1E"                       # UI_BG: the card that holds the rows
ROW_LINE = "38383A"                       # UI_LINE: hairlines between rows
CHEVRON = "5A5A5E"
GLYPH = "FFFFFF"
# one colour per tool, like the icons in iOS Settings: Grid, Egg, Honey, Subway
ICON_COLORS = ["0A84FF", "30D158", "FF9F0A", "BF5AF2"]

# --- geometry (8 px grid) ---
MARGIN = 40
HERO = (MARGIN, MARGIN, W - 2 * MARGIN, 496)          # x, y, w, h
HERO_RADIUS = 20
ROW_X, ROW_W, ROW_H = MARGIN, W - 2 * MARGIN, 144    # two lines of text per row: label and description
ROW_TOPS = [568, 728, 888, 1048]                      # Grid, Egg, Honey, Subway (pitch 160, gap 16)
ICON_BOX = 56
ICON_X = ROW_X + 24                                   # left edge of the icon square (32 px clear of the text)
TEXT_X = 176                                          # where the label text starts (LAUNCHER_LABEL_X)
STROKE = 4.5


def rgb(hexstr, a=1.0):
    return (int(hexstr[0:2], 16) / 255, int(hexstr[2:4], 16) / 255, int(hexstr[4:6], 16) / 255, a)


def rounded(c, x, y, w, h, r):
    c.new_sub_path()
    c.arc(x + w - r, y + r, r, -math.pi / 2, 0)
    c.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
    c.arc(x + r, y + h - r, r, math.pi / 2, math.pi)
    c.arc(x + r, y + r, r, math.pi, 3 * math.pi / 2)
    c.close_path()


# ----------------------------------------------------------------------- icons
# Solid glyphs in the spirit of iOS SF Symbols, drawn in a 56x56 box (white on the coloured square).
def solid_grid(c):
    cell, gap = 14, 5                                  # 3x3 rounded squares
    o = (56 - 3 * cell - 2 * gap) / 2
    for i in range(3):
        for j in range(3):
            rounded(c, o + i * (cell + gap), o + j * (cell + gap), cell, cell, 3.5)
    c.fill()


def solid_egg(c):
    c.move_to(28, 5)                                   # a plain egg, wider at the bottom
    c.curve_to(40, 5, 48, 25, 48, 35)
    c.curve_to(48, 46, 39, 53, 28, 53)
    c.curve_to(17, 53, 8, 46, 8, 35)
    c.curve_to(8, 25, 16, 5, 28, 5)
    c.close_path()
    c.fill()


def hexagon(c, cx, cy, r):
    for k in range(6):
        a = math.radians(-90 + 60 * k)                 # pointy-top hexagon (honeycomb rows)
        (c.move_to if k == 0 else c.line_to)(cx + r * math.cos(a), cy + r * math.sin(a))
    c.close_path()


def solid_honey(c):
    r = 12.5                                           # three honeycomb cells, with thin gaps
    w = r * math.sqrt(3)
    g = 1.6
    for cx, cy in ((28 - w / 2 - g, 17), (28 + w / 2 + g, 17), (28, 17 + 1.5 * r + g * 1.7)):
        hexagon(c, cx, cy + 3, r)
    c.fill()


def solid_train(c):
    rounded(c, 11, 4, 34, 40, 10)                      # carriage front with windscreen and lights cut out
    c.new_sub_path()
    rounded(c, 17, 11, 22, 12, 3)
    for x in (21, 35):
        c.new_sub_path()
        c.arc(x, 34, 3.2, 0, 2 * math.pi)
    c.set_fill_rule(cairo.FILL_RULE_EVEN_ODD)
    c.fill()
    c.set_fill_rule(cairo.FILL_RULE_WINDING)
    c.set_line_width(4.5)                              # rails
    c.set_line_cap(cairo.LINE_CAP_ROUND)
    for x0, x1 in ((19, 14), (37, 42)):
        c.move_to(x0, 46)
        c.line_to(x1, 53)
    c.stroke()


ICONS = [solid_grid, solid_egg, solid_honey, solid_train]


# ------------------------------------------------------------------------ main
ICON_SQUIRCLE = 80                                    # the coloured rounded square behind each glyph
GROUP_PAD = 8                                         # the card reaches 8 px above the first and below the last row


def draw_hero(c):
    """The top card: the three tool icons (grid, egg, honey) side by side, big and quiet."""
    hx, hy, hw, hh = HERO
    rounded(c, hx, hy, hw, hh, HERO_RADIUS)
    c.set_source_rgba(*rgb(ROW_FILL))
    c.fill()
    size, gap = 200, 56                                # three squircles, centred in the card
    x0 = hx + (hw - (3 * size + 2 * gap)) / 2
    y0 = hy + (hh - size) / 2
    k = size / ICON_BOX * 0.62
    for i in range(3):
        sx = x0 + i * (size + gap)
        rounded(c, sx, y0, size, size, 48)
        c.set_source_rgba(*rgb(ICON_COLORS[i]))
        c.fill()
        c.save()
        c.translate(sx + (size - ICON_BOX * k) / 2, y0 + (size - ICON_BOX * k) / 2)
        c.scale(k, k)
        c.set_source_rgba(*rgb(GLYPH))
        ICONS[i](c)
        c.restore()


def ui_layer():
    """The grouped card with one row per tool: coloured icon, hairline, chevron (labels are real text)."""
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, H)
    c = cairo.Context(s)
    c.set_antialias(cairo.ANTIALIAS_BEST)
    draw_hero(c)
    top = ROW_TOPS[0] - GROUP_PAD
    bottom = ROW_TOPS[-1] + ROW_H + GROUP_PAD
    rounded(c, ROW_X, top, ROW_W, bottom - top, 28)
    c.set_source_rgba(*rgb(ROW_FILL))
    c.fill()
    for i, row_top in enumerate(ROW_TOPS):
        cy = row_top + ROW_H / 2
        if i:                                         # hairline from the text to the right edge, iOS style
            c.rectangle(TEXT_X, row_top - GROUP_PAD - 1, ROW_X + ROW_W - TEXT_X, 2)
            c.set_source_rgba(*rgb(ROW_LINE))
            c.fill()
        sx, sy = ICON_X, cy - ICON_SQUIRCLE / 2
        rounded(c, sx, sy, ICON_SQUIRCLE, ICON_SQUIRCLE, 20)
        c.set_source_rgba(*rgb(ICON_COLORS[i]))
        c.fill()
        c.save()                                      # the white glyph, scaled into the squircle
        k = 0.70
        c.translate(sx + (ICON_SQUIRCLE - ICON_BOX * k) / 2, sy + (ICON_SQUIRCLE - ICON_BOX * k) / 2)
        c.scale(k, k)
        c.set_source_rgba(*rgb(GLYPH))
        c.set_line_width(STROKE)
        c.set_line_cap(cairo.LINE_CAP_ROUND)
        c.set_line_join(cairo.LINE_JOIN_ROUND)
        ICONS[i](c)
        c.restore()
        c.save()                                      # chevron
        c.translate(ROW_X + ROW_W - 56, cy)
        c.set_source_rgba(*rgb(CHEVRON))
        c.set_line_width(STROKE)
        c.set_line_cap(cairo.LINE_CAP_ROUND)
        c.set_line_join(cairo.LINE_JOIN_ROUND)
        c.move_to(-6, -13)
        c.line_to(7, 0)
        c.line_to(-6, 13)
        c.stroke()
        c.restore()
    s.flush()
    buf = np.frombuffer(s.get_data(), np.uint8).reshape(H, s.get_stride() // 4, 4)[:, :W].copy()
    return Image.fromarray(buf[:, :, [2, 1, 0, 3]], "RGBA")      # cairo is BGRA, premultiplied


def build(out):
    """The launcher picture: the black ground, the hero card and the rows."""
    ui = ui_layer()
    base = Image.new("RGB", (W, H), "#" + BG)
    arr = np.asarray(base, np.float32)
    u = np.asarray(ui, np.float32)
    a = u[:, :, 3:4] / 255
    img = np.clip(u[:, :, :3] + arr * (1 - a), 0, 255).astype(np.uint8)
    Image.fromarray(img, "RGB").save(out, quality=93, subsampling=0)
    print(out, out.stat().st_size, "bytes")


def main():
    build(OUT)


if __name__ == "__main__":
    main()
