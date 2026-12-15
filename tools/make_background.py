#!/usr/bin/env python3
"""Build the launcher pictures (assets/background.jpg 960x1440, assets/background_nomedia.jpg 960x1280).

Layout, top to bottom: a hero card with the author's pencil drawing (assets/drawing.png),
five flat rows with a vector icon and a chevron, and a quiet footer for the version and the
pin toggle. The labels and their one-line descriptions are NOT in the picture: src/Launcher.ahk
puts real Text controls on the rows, so they use the same font as the other windows.

The row geometry below must match LAUNCHER_LAYOUT and the LAUNCHER_* fractions in
src/Launcher.ahk (every number there is the number here divided by 960 or 1440).

Needs:  pip install opencv-python-headless cairocffi numpy pillow
Usage:  python tools/make_background.py     then   python tools/embed_assets.py
"""
import math
from pathlib import Path

import cairocffi as cairo
import cv2
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "assets" / "drawing.png"
OUT = ROOT / "assets" / "background.jpg"
W, H = 960, 1440                          # 2:3, like the launcher window

# --- palette (the UI_* colours in src/Common.ahk): iOS-style dark "inset grouped" ---
BG = "000000"                             # UI_GROUND
ROW_FILL = "1C1C1E"                       # UI_BG: the card that holds the rows
ROW_LINE = "38383A"                       # UI_LINE: hairlines between rows
CHEVRON = "5A5A5E"
GLYPH = "FFFFFF"
# one colour per tool, like the icons in iOS Settings: Grid, Egg, Honey, Media, Subway
ICON_COLORS = ["0A84FF", "30D158", "FF9F0A", "FF375F", "BF5AF2"]

# --- geometry (8 px grid) ---
MARGIN = 40
HERO = (MARGIN, MARGIN, W - 2 * MARGIN, 496)          # x, y, w, h
HERO_RADIUS = 20
CROP = (0, 140, 720, 546)                             # left, top, right, bottom in drawing.png (880:496)
ROW_X, ROW_W, ROW_H = MARGIN, W - 2 * MARGIN, 144    # two lines of text per row: label and description
ROW_TOPS = [568, 728, 888, 1048, 1208]                # Grid, Egg, Honey, Media, Subway (pitch 160, gap 16)
ROW_RADIUS = 16
ICON_BOX = 56
ICON_X = ROW_X + 24                                   # left edge of the icon square (32 px clear of the text at 176)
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


# ---------------------------------------------------------------- hero picture
def hero_image():
    """The pencil drawing, cropped to head and shoulders, with the photo's uneven light removed."""
    img = cv2.imread(str(SRC), cv2.IMREAD_COLOR)
    l, t, r, b = CROP
    gray = cv2.cvtColor(img[t:b, l:r], cv2.COLOR_BGR2GRAY).astype(np.float32)
    paper = cv2.GaussianBlur(cv2.dilate(gray, np.ones((15, 15), np.uint8)), (0, 0), 35)
    flat = np.clip(gray / np.maximum(paper, 1) * 255, 0, 255)
    flat = np.clip((flat - 35) / (236 - 35), 0, 1) ** 1.05 * 255          # paper white, keep the shading
    hw, hh = HERO[2], HERO[3]
    up = cv2.resize(flat, (hw, hh), interpolation=cv2.INTER_LANCZOS4)
    up = np.clip(up + 0.6 * (up - cv2.GaussianBlur(up, (0, 0), 1.6)), 0, 255)   # unsharp mask
    tint = np.array([0.975, 0.968, 0.948], np.float32)                    # warm paper, not clinical white
    return Image.fromarray((up[:, :, None] * tint).astype(np.uint8), "RGB")


def rounded_mask(w, h, r):
    s = cairo.ImageSurface(cairo.FORMAT_A8, w, h)
    c = cairo.Context(s)
    c.set_antialias(cairo.ANTIALIAS_BEST)
    rounded(c, 0, 0, w, h, r)
    c.set_source_rgba(0, 0, 0, 1)
    c.fill()
    s.flush()
    stride = s.get_stride()
    a = np.frombuffer(s.get_data(), np.uint8).reshape(h, stride)[:, :w].copy()
    return Image.fromarray(a, "L")


# ----------------------------------------------------------------------- icons
# Each icon is drawn in a 56x56 box with its origin at the top-left of the box.
def icon_grid(c):
    rounded(c, 3, 3, 50, 50, 8)                          # frame, thirds, one marked cell
    c.stroke()
    c.set_line_width(3)
    for p in (3 + 50 / 3, 3 + 100 / 3):
        c.move_to(p, 3)
        c.line_to(p, 53)
        c.move_to(3, p)
        c.line_to(53, p)
    c.stroke()
    rounded(c, 3 + 100 / 3 + 1.5, 3 + 1.5, 50 / 3 - 3, 50 / 3 - 3, 3)
    c.fill()


def icon_egg(c):
    c.move_to(28, 4)
    c.curve_to(38, 4, 47, 24, 47, 35)
    c.curve_to(47, 45, 38, 52, 28, 52)
    c.curve_to(18, 52, 9, 45, 9, 35)
    c.curve_to(9, 24, 18, 4, 28, 4)
    c.close_path()
    c.stroke()
    c.move_to(28, 23)                                    # clock hands
    c.line_to(28, 35)
    c.line_to(35, 39)
    c.stroke()


def icon_honey(c):
    cx, cy, r = 28, 28, 25                               # pointy-top hexagon
    for k in range(6):
        a = math.radians(-90 + 60 * k)
        (c.move_to if k == 0 else c.line_to)(cx + r * math.cos(a), cy + r * math.sin(a))
    c.close_path()
    c.stroke()
    c.move_to(28, 16)                                    # drop
    c.curve_to(28, 16, 19, 26, 19, 33)
    c.curve_to(19, 38.5, 23, 42, 28, 42)
    c.curve_to(33, 42, 37, 38.5, 37, 33)
    c.curve_to(37, 26, 28, 16, 28, 16)
    c.close_path()
    c.fill()


def icon_train(c):
    rounded(c, 10, 5, 36, 37, 10)                        # carriage front
    c.stroke()
    rounded(c, 16, 12, 24, 13, 3)                        # windscreen
    c.stroke()
    for x in (20, 36):                                   # headlights
        c.arc(x, 33.5, 2.6, 0, 2 * math.pi)
        c.fill()
    for x0, x1 in ((17, 12), (39, 44)):                  # rails
        c.move_to(x0, 42)
        c.line_to(x1, 52)
        c.stroke()


def icon_music(c):
    for x in (13, 39):                                   # two note heads, tilted
        c.save()
        c.translate(x, 43)
        c.rotate(-0.35)
        c.scale(1, 0.75)
        c.arc(0, 0, 7.5, 0, 2 * math.pi)
        c.restore()
        c.fill()
    c.move_to(19.5, 42)                                  # stems and the beam
    c.line_to(19.5, 10)
    c.line_to(45.5, 4)
    c.line_to(45.5, 36)
    c.stroke()
    c.move_to(19.5, 18)
    c.line_to(45.5, 12)
    c.stroke()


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


def solid_play(c):
    c.arc(28, 28, 24, 0, 2 * math.pi)                  # play button: a disc with the triangle cut out
    c.move_to(22, 16)
    c.line_to(22, 40)
    c.line_to(41, 28)
    c.close_path()
    c.set_fill_rule(cairo.FILL_RULE_EVEN_ODD)
    c.fill()
    c.set_fill_rule(cairo.FILL_RULE_WINDING)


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


ICONS = [solid_grid, solid_egg, solid_honey, solid_play, solid_train]


# ------------------------------------------------------------------------ main
ICON_SQUIRCLE = 80                                    # the coloured rounded square behind each glyph
GROUP_PAD = 8                                         # the card reaches 8 px above the first and below the last row


def ui_layer(height, rows):
    """The grouped card with one row per tool: coloured icon, hairline, chevron (labels are real text)."""
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, height)
    c = cairo.Context(s)
    c.set_antialias(cairo.ANTIALIAS_BEST)
    top = ROW_TOPS[0] - GROUP_PAD
    bottom = ROW_TOPS[rows - 1] + ROW_H + GROUP_PAD
    rounded(c, ROW_X, top, ROW_W, bottom - top, 28)
    c.set_source_rgba(*rgb(ROW_FILL))
    c.fill()
    icons = ICONS[:rows - 1] + [ICONS[-1]]            # without Media: Grid, Egg, Honey, Subway
    colors = ICON_COLORS[:rows - 1] + [ICON_COLORS[-1]]
    for i in range(rows):
        row_top = ROW_TOPS[i]
        cy = row_top + ROW_H / 2
        if i:                                         # hairline from the text to the right edge, iOS style
            c.rectangle(176, row_top - GROUP_PAD - 1, ROW_X + ROW_W - 176, 2)
            c.set_source_rgba(*rgb(ROW_LINE))
            c.fill()
        sx, sy = ICON_X, cy - ICON_SQUIRCLE / 2
        rounded(c, sx, sy, ICON_SQUIRCLE, ICON_SQUIRCLE, 20)
        c.set_source_rgba(*rgb(colors[i]))
        c.fill()
        c.save()                                      # the white glyph, scaled into the squircle
        k = 0.70
        c.translate(sx + (ICON_SQUIRCLE - ICON_BOX * k) / 2, sy + (ICON_SQUIRCLE - ICON_BOX * k) / 2)
        c.scale(k, k)
        c.set_source_rgba(*rgb(GLYPH))
        c.set_line_width(STROKE)
        c.set_line_cap(cairo.LINE_CAP_ROUND)
        c.set_line_join(cairo.LINE_JOIN_ROUND)
        icons[i](c)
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
    buf = np.frombuffer(s.get_data(), np.uint8).reshape(height, s.get_stride() // 4, 4)[:, :W].copy()
    return Image.fromarray(buf[:, :, [2, 1, 0, 3]], "RGBA")      # cairo is BGRA, premultiplied


def build(out, height, rows):
    """One launcher picture. The hero (the author's drawing) is copied pixel for pixel from the existing
    picture, so it is never redrawn; only the ground and the rows are new."""
    hx, hy, hw, hh = HERO
    hero = Image.open(out).convert("RGB").crop((hx, hy, hx + hw, hy + hh))
    base = Image.new("RGB", (W, height), "#" + BG)
    base.paste(hero, (hx, hy), rounded_mask(hw, hh, HERO_RADIUS))
    ui = ui_layer(height, rows)
    arr = np.asarray(base, np.float32)
    u = np.asarray(ui, np.float32)
    a = u[:, :, 3:4] / 255
    img = np.clip(u[:, :, :3] + arr * (1 - a), 0, 255).astype(np.uint8)
    Image.fromarray(img, "RGB").save(out, quality=93, subsampling=0)
    print(out, out.stat().st_size, "bytes")


def main():
    build(OUT, H, 5)                                             # with Media Controls: 960x1440
    build(ROOT / "assets" / "background_nomedia.jpg", 1280, 4)   # without: 960x1280


if __name__ == "__main__":
    main()
