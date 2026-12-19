#!/usr/bin/env python3
"""Draw the launcher picture (assets/hero.png, 880x496) from scratch.

An original illustration for this project, direction "Aurora / glass": a soft
aurora gradient-mesh of blues and teal over deep navy, a faint woven grid, and
one luminous ring with a frosted-glass centre, echoing the program icon's ring.
No third-party or game artwork, so it is MIT like the code (see ASSETS.md).

Needs:  pip install cairocffi numpy pillow
Usage:  python tools/make_hero.py   then   python tools/make_background.py   then   python tools/embed_assets.py
"""
import math
from pathlib import Path

import numpy as np
import cairocffi as cairo
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "hero.png"


# ---- geometry ----------------------------------------------------------
OUT_W, OUT_H = 880, 496
SS = 2                      # supersample factor
W, H = OUT_W * SS, OUT_H * SS   # 1760 x 992

# ---- palette -----------------------------------------------------------
NAVY_DEEP = (0x06/255, 0x0b/255, 0x18/255)   # deepest ground
NAVY      = (0x0a/255, 0x12/255, 0x28/255)
BLUE      = (0x0A/255, 0x84/255, 0xFF/255)    # #0A84FF
BLUE_LT   = (0x4F/255, 0xA8/255, 0xFF/255)    # #4FA8FF
TEAL      = (0x30/255, 0xD1/255, 0x58/255)    # #30D158 teal-green hint

GRID_ALPHA = 0.16           # strength of the grid lines at the center; they fade toward the edges


def lerp(a, b, t):
    return a + (b - a) * t


# ---- 1. gradient-mesh aurora background (numpy) ------------------------
def aurora_background(w, h):
    """Smooth multi-blob radial aurora over a vertical navy gradient."""
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    nx = xx / w
    ny = yy / h

    # base vertical navy gradient (slightly brighter top-left)
    base = np.empty((h, w, 3), np.float32)
    vt = ny  # 0 top -> 1 bottom
    for c in range(3):
        base[..., c] = lerp(NAVY[c], NAVY_DEEP[c], vt)

    # soft radial blobs of colored light. (cx,cy in 0..1, radius, color, strength)
    blobs = [
        (0.30, 0.30, 0.55, BLUE,    0.75),
        (0.68, 0.40, 0.48, BLUE_LT, 0.60),
        (0.55, 0.72, 0.52, TEAL,    0.28),
        (0.15, 0.80, 0.45, BLUE,    0.25),
        (0.85, 0.78, 0.40, BLUE_LT, 0.22),
    ]
    out = base.copy()
    for cx, cy, rad, col, strength in blobs:
        d2 = ((nx - cx) * (w / h)) ** 2 + (ny - cy) ** 2   # aspect-corrected
        # smooth gaussian-ish falloff
        g = np.exp(-d2 / (2 * (rad * 0.5) ** 2)).astype(np.float32)
        g *= strength
        for c in range(3):
            # screen-ish additive blend toward the color
            out[..., c] = out[..., c] + (col[c] - out[..., c] * col[c]) * g

    # subtle top vignette brighten + bottom darken for depth
    vig = (1.0 - ((nx - 0.5) ** 2 + (ny - 0.45) ** 2) * 0.55).clip(0.55, 1.0)
    out *= vig[..., None]

    np.clip(out, 0.0, 1.0, out=out)

    # dither to kill banding, then to 8-bit
    noise = (np.random.random((h, w, 1)).astype(np.float32) - 0.5) * (1.5 / 255.0)
    out = out + noise
    np.clip(out, 0.0, 1.0, out=out)
    arr = (out * 255.0 + 0.5).astype(np.uint8)
    # add alpha channel
    rgba = np.dstack([arr, np.full((h, w), 255, np.uint8)])
    return np.ascontiguousarray(rgba)


# ---- cairo surface from numpy -----------------------------------------
def surface_from_rgba(rgba):
    h, w = rgba.shape[:2]
    # cairo ARGB32 premultiplied, little-endian BGRA
    bgra = np.empty_like(rgba)
    bgra[..., 0] = rgba[..., 2]
    bgra[..., 1] = rgba[..., 1]
    bgra[..., 2] = rgba[..., 0]
    bgra[..., 3] = rgba[..., 3]
    data = bytearray(bgra.tobytes())
    stride = cairo.ImageSurface.format_stride_for_width(cairo.FORMAT_ARGB32, w)
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h, data, stride)
    return surf, data


def main():
    np.random.seed(7)
    bg = aurora_background(W, H)
    surface, _buf = surface_from_rgba(bg)
    ctx = cairo.Context(surface)
    ctx.set_antialias(cairo.ANTIALIAS_BEST)

    cx, cy = W * 0.5, H * 0.47

    # ---- 2. faint woven grid texture ----------------------------------
    # perspective-ish fade: grid brighter near center, dissolving outward
    ctx.save()
    grid_step = 44 * SS
    # radial mask via clipping with a soft overlay: draw lines with low alpha,
    # modulated by distance using multiple passes isn't trivial in cairo, so
    # vary alpha per line by its distance from center.
    maxd = math.hypot(W, H) * 0.5
    ctx.set_line_width(1.0 * SS)
    # vertical lines
    x = grid_step / 2
    while x < W:
        d = abs(x - cx) / (W * 0.5)
        a = max(0.0, GRID_ALPHA * (1.0 - d * 0.9))
        ctx.set_source_rgba(BLUE_LT[0], BLUE_LT[1], BLUE_LT[2], a)
        ctx.move_to(x, 0)
        ctx.line_to(x, H)
        ctx.stroke()
        x += grid_step
    # horizontal lines
    y = grid_step / 2
    while y < H:
        d = abs(y - cy) / (H * 0.5)
        a = max(0.0, GRID_ALPHA * (1.0 - d * 0.9))
        ctx.set_source_rgba(BLUE_LT[0], BLUE_LT[1], BLUE_LT[2], a)
        ctx.move_to(0, y)
        ctx.line_to(W, y)
        ctx.stroke()
        y += grid_step
    ctx.restore()

    # ---- 3. the luminous ring -----------------------------------------
    R = H * 0.30          # ring radius
    ring_w = R * 0.11     # ring thickness

    # 3a. outer glow / aura behind the ring (soft radial)
    ctx.save()
    glow = cairo.RadialGradient(cx, cy, R * 0.55, cx, cy, R * 1.9)
    glow.add_color_stop_rgba(0.0, BLUE_LT[0], BLUE_LT[1], BLUE_LT[2], 0.45)
    glow.add_color_stop_rgba(0.45, BLUE[0], BLUE[1], BLUE[2], 0.22)
    glow.add_color_stop_rgba(1.0, BLUE[0], BLUE[1], BLUE[2], 0.0)
    ctx.set_source(glow)
    ctx.arc(cx, cy, R * 1.9, 0, 2 * math.pi)
    ctx.fill()
    ctx.restore()

    # 3b. frosted-glass disc inside the ring
    ctx.save()
    ctx.arc(cx, cy, R - ring_w * 0.5, 0, 2 * math.pi)
    ctx.clip()
    disc = cairo.RadialGradient(cx, cy - R * 0.25, R * 0.1,
                                cx, cy + R * 0.3, R * 1.3)
    disc.add_color_stop_rgba(0.0, 0.62, 0.80, 1.0, 0.22)
    disc.add_color_stop_rgba(0.55, BLUE[0], BLUE[1], BLUE[2], 0.10)
    disc.add_color_stop_rgba(1.0, NAVY_DEEP[0], NAVY_DEEP[1], NAVY_DEEP[2], 0.14)
    ctx.set_source(disc)
    ctx.paint()
    # a soft diagonal glass highlight streak inside the disc
    hl = cairo.LinearGradient(cx - R, cy - R, cx + R * 0.3, cy + R * 0.3)
    hl.add_color_stop_rgba(0.0, 1.0, 1.0, 1.0, 0.0)
    hl.add_color_stop_rgba(0.42, 1.0, 1.0, 1.0, 0.16)
    hl.add_color_stop_rgba(0.55, 1.0, 1.0, 1.0, 0.0)
    ctx.set_source(hl)
    ctx.paint()
    ctx.restore()

    # 3c. the ring stroke itself — conic-like multi-stop via angular sampling
    # cairo has no conic gradient; emulate by drawing short arc segments that
    # blend blue -> light blue -> teal -> blue around the circle.
    def ring_color(t):  # t 0..1 around circle
        # keyframes: blue, light-blue, teal, light-blue, blue
        stops = [
            (0.00, BLUE),
            (0.28, BLUE_LT),
            (0.50, TEAL),
            (0.72, BLUE_LT),
            (1.00, BLUE),
        ]
        for i in range(len(stops) - 1):
            t0, c0 = stops[i]
            t1, c1 = stops[i + 1]
            if t0 <= t <= t1:
                f = (t - t0) / (t1 - t0)
                return tuple(lerp(c0[k], c1[k], f) for k in range(3))
        return BLUE

    ctx.save()
    ctx.set_line_width(ring_w)
    ctx.set_line_cap(cairo.LINE_CAP_BUTT)
    N = 720
    start_ang = -math.pi / 2  # start at top
    for i in range(N):
        t0 = i / N
        t1 = (i + 1) / N
        a0 = start_ang + t0 * 2 * math.pi
        a1 = start_ang + t1 * 2 * math.pi + 0.004  # tiny overlap, no seams
        col = ring_color(t0)
        ctx.set_source_rgba(col[0], col[1], col[2], 0.98)
        ctx.arc(cx, cy, R, a0, a1)
        ctx.stroke()
    ctx.restore()

    # 3d. bright inner + outer rim lines on the ring for a crisp glass edge
    ctx.save()
    ctx.set_line_width(1.6 * SS)
    ctx.set_source_rgba(0.85, 0.93, 1.0, 0.55)
    ctx.arc(cx, cy, R - ring_w * 0.5, 0, 2 * math.pi)
    ctx.stroke()
    ctx.set_source_rgba(0.85, 0.93, 1.0, 0.30)
    ctx.arc(cx, cy, R + ring_w * 0.5, 0, 2 * math.pi)
    ctx.stroke()
    ctx.restore()

    # 3e. a few floating specular glints / soft particles for premium feel
    ctx.save()
    rng = np.random.RandomState(42)
    for _ in range(26):
        ang = rng.uniform(0, 2 * math.pi)
        rr = R * rng.uniform(1.05, 1.75)
        px = cx + math.cos(ang) * rr
        py = cy + math.sin(ang) * rr * 0.9
        sz = rng.uniform(1.0, 3.0) * SS
        a = rng.uniform(0.10, 0.45)
        pg = cairo.RadialGradient(px, py, 0, px, py, sz * 3)
        pg.add_color_stop_rgba(0.0, 0.8, 0.9, 1.0, a)
        pg.add_color_stop_rgba(1.0, 0.8, 0.9, 1.0, 0.0)
        ctx.set_source(pg)
        ctx.arc(px, py, sz * 3, 0, 2 * math.pi)
        ctx.fill()
    ctx.restore()

    # ---- flush and downscale ------------------------------------------
    surface.flush()
    buf = surface.get_data()
    arr = np.ndarray((H, W, 4), dtype=np.uint8, buffer=buf).copy()
    # BGRA (premultiplied) -> RGBA straight
    rgba = np.empty_like(arr)
    rgba[..., 0] = arr[..., 2]
    rgba[..., 1] = arr[..., 1]
    rgba[..., 2] = arr[..., 0]
    rgba[..., 3] = arr[..., 3]
    img = Image.fromarray(rgba, "RGBA").convert("RGB")
    img = img.resize((OUT_W, OUT_H), Image.LANCZOS)
    out_path = str(OUT)
    img.save(out_path)

    chk = Image.open(out_path)
    print("saved:", out_path)
    print("size:", chk.size)


if __name__ == "__main__":
    main()
