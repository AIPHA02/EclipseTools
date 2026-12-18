#!/usr/bin/env python3
"""Draw the launcher picture (assets/hero.png, 880x496) from scratch.

An original illustration for this project: a little ringed planet above a
perspective grid, in the app's blue palette, echoing the program icon (a disc
with a grid and a ring). It contains no third-party or game artwork, so it is
MIT like the code (see ASSETS.md).

Needs:  pip install cairocffi numpy pillow
Usage:  python tools/make_hero.py     then   python tools/make_background.py   then   python tools/embed_assets.py
"""
import math
from pathlib import Path

import cairocffi as cairo
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "hero.png"
W, H = 880, 496
SCALE = 2                                  # render big, then shrink for clean edges

# palette, keyed to the UI accent (0A84FF) and the icon's blue square
SKY_TOP = (0x07, 0x14, 0x2E)
SKY_BOT = (0x0B, 0x24, 0x4C)
GRID = (0x3A, 0x7B, 0xD6)
HALO = (0x4F, 0xA8, 0xFF)
DISC_TOP = (0xFF, 0xFF, 0xFF)
DISC_BOT = (0xCF, 0xE4, 0xFF)
RING = (0xBF, 0xDE, 0xFF)
STAR = (0xFF, 0xFF, 0xFF)


def c01(rgb, a=1.0):
    return (rgb[0] / 255, rgb[1] / 255, rgb[2] / 255, a)


def sky(c):
    g = cairo.LinearGradient(0, 0, 0, H)
    g.add_color_stop_rgba(0, *c01(SKY_TOP))
    g.add_color_stop_rgba(1, *c01(SKY_BOT))
    c.rectangle(0, 0, W, H)
    c.set_source(g)
    c.fill()


def grid(c, horizon, vx):
    """A perspective floor below the horizon, lines converging on the vanishing point."""
    c.save()
    c.rectangle(0, horizon, W, H - horizon)
    c.clip()
    c.set_line_width(1.4)
    # converging verticals
    for i in range(-10, 11):
        x_far = vx + i * 24
        x_near = vx + i * 150
        fade = max(0.0, 0.30 - abs(i) * 0.018)
        c.set_source_rgba(*c01(GRID, fade))
        c.move_to(x_far, horizon)
        c.line_to(x_near, H)
        c.stroke()
    # receding horizontals, spacing growing toward the viewer
    y = horizon
    step = 6.0
    while y < H:
        t = (y - horizon) / (H - horizon)
        c.set_source_rgba(*c01(GRID, 0.05 + 0.22 * t))
        c.move_to(0, y)
        c.line_to(W, y)
        c.stroke()
        step *= 1.34
        y += step
    c.restore()


def stars(c, horizon):
    rng = np.random.default_rng(7)
    for _ in range(90):
        x = rng.uniform(0, W)
        y = rng.uniform(0, horizon - 10)
        r = rng.uniform(0.5, 2.1)
        a = rng.uniform(0.15, 0.85) * (1 - y / horizon) ** 0.5
        c.set_source_rgba(*c01(STAR, a))
        c.arc(x, y, r, 0, 2 * math.pi)
        c.fill()


def halo(c, cx, cy, r):
    g = cairo.RadialGradient(cx, cy, 0, cx, cy, r)
    g.add_color_stop_rgba(0, *c01(HALO, 0.55))
    g.add_color_stop_rgba(0.5, *c01(HALO, 0.18))
    g.add_color_stop_rgba(1, *c01(HALO, 0.0))
    c.set_source(g)
    c.arc(cx, cy, r, 0, 2 * math.pi)
    c.fill()


def ring_path(c, cx, cy, rx, ry, tilt):
    c.save()
    c.translate(cx, cy)
    c.rotate(tilt)
    c.scale(rx, ry)
    c.arc(0, 0, 1, 0, 2 * math.pi)
    c.restore()


def ring_stroke(c, cx, cy, rx, ry, tilt, width, a, half=None):
    c.save()
    if half is not None:
        c.rectangle(0, cy if half == "front" else 0, W, cy if half == "back" else H - cy)
        c.clip()
    c.set_line_width(width)
    c.set_source_rgba(*c01(RING, a))
    ring_path(c, cx, cy, rx, ry, tilt)
    c.stroke()
    c.restore()


def disc(c, cx, cy, r):
    g = cairo.LinearGradient(0, cy - r, 0, cy + r)
    g.add_color_stop_rgba(0, *c01(DISC_TOP))
    g.add_color_stop_rgba(1, *c01(DISC_BOT))
    c.set_source(g)
    c.arc(cx, cy, r, 0, 2 * math.pi)
    c.fill()
    # a faint grid on the disc, nodding to the Grid Overlay and the icon
    c.save()
    c.arc(cx, cy, r, 0, 2 * math.pi)
    c.clip()
    c.set_line_width(1.2)
    c.set_source_rgba(*c01(GRID, 0.22))
    for k in range(-3, 4):
        c.move_to(cx + k * r / 3.2, cy - r)
        c.line_to(cx + k * r / 3.2, cy + r)
        c.move_to(cx - r, cy + k * r / 3.2)
        c.line_to(cx + r, cy + k * r / 3.2)
    c.stroke()
    # a small ring mark near the centre, like the icon
    c.set_line_width(3.2)
    c.set_source_rgba(*c01(GRID, 0.5))
    c.arc(cx, cy, r * 0.28, 0, 2 * math.pi)
    c.stroke()
    c.restore()
    # soft top-left sheen
    sg = cairo.RadialGradient(cx - r * 0.35, cy - r * 0.4, 0, cx - r * 0.35, cy - r * 0.4, r * 1.1)
    sg.add_color_stop_rgba(0, 1, 1, 1, 0.45)
    sg.add_color_stop_rgba(1, 1, 1, 1, 0.0)
    c.save()
    c.arc(cx, cy, r, 0, 2 * math.pi)
    c.clip()
    c.set_source(sg)
    c.paint()
    c.restore()


def vignette(c):
    g = cairo.RadialGradient(W / 2, H / 2, H * 0.35, W / 2, H / 2, W * 0.75)
    g.add_color_stop_rgba(0, 0, 0, 0, 0.0)
    g.add_color_stop_rgba(1, 0, 0, 0, 0.35)
    c.set_source(g)
    c.rectangle(0, 0, W, H)
    c.fill()


def build():
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, W * SCALE, H * SCALE)
    c = cairo.Context(s)
    c.scale(SCALE, SCALE)
    c.set_antialias(cairo.ANTIALIAS_BEST)

    horizon = 322
    vx = W / 2
    cx, cy, r = W / 2, 214, 96
    rx, ry, tilt = 168, 150, math.radians(-16)

    sky(c)
    stars(c, horizon)
    grid(c, horizon, vx)
    halo(c, cx, cy, 250)
    ring_stroke(c, cx, cy, rx, ry, tilt, 13, 0.85, half="back")
    disc(c, cx, cy, r)
    ring_stroke(c, cx, cy, rx, ry, tilt, 13, 0.95, half="front")
    vignette(c)

    s.flush()
    buf = np.frombuffer(s.get_data(), np.uint8).reshape(H * SCALE, s.get_stride() // 4, 4)[:, :W * SCALE]
    rgb = buf[:, :, [2, 1, 0]].copy()                       # cairo BGRA -> RGB
    img = Image.fromarray(rgb, "RGB").resize((W, H), Image.LANCZOS)
    img.save(OUT)
    print(OUT, OUT.stat().st_size, "bytes")


if __name__ == "__main__":
    build()
