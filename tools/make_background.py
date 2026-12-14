#!/usr/bin/env python3
"""Build the launcher background (assets/background.jpg) from the author's pencil drawing
(assets/drawing.png): cleans up the photo, crops it square, and adds a dark glass plate
behind each launcher label so the text stays readable.

The plates line up with LAUNCHER_LAYOUT and the PiP toggle in src/Launcher.ahk
(fractions of the window), so keep the numbers below in sync with that file.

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
S = 1024                                  # the picture is square, like the launcher window
CROP = (0, 150, 720, 870)                 # left, top, right, bottom: head and shoulders, square

TEAL = (0.0, 1.0, 0.8)                    # ACCENT 00FFCC
UI_BG = (0x18 / 255, 0x18 / 255, 0x18 / 255)

# (left, top, right, bottom) as fractions of the window
PLATES = [
    (0.05, 0.035, 0.67, 0.135),           # title (the title label is 72% of the window wide)
    (0.735, 0.030, 0.985, 0.095),         # PiP toggle
    (0.13, 0.50, 0.87, 0.60),             # Grid Overlay      (LAUNCHER_LAYOUT 0.50 / 0.10)
    (0.13, 0.62, 0.87, 0.72),             # Egg Timer
    (0.13, 0.74, 0.87, 0.84),             # Honey Tree Timer
    (0.13, 0.86, 0.87, 0.96),             # Subway Surfers
]


def clean_drawing():
    """Flatten the photo's uneven lighting, whiten the paper, strengthen the pencil, upscale."""
    img = cv2.imread(str(SRC), cv2.IMREAD_COLOR)
    l, t, r, b = CROP
    img = img[t:b, l:r]
    gray = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY).astype(np.float32)
    # paper brightness = a heavily blurred copy with the pencil removed
    paper = cv2.dilate(gray, np.ones((15, 15), np.uint8))
    paper = cv2.GaussianBlur(paper, (0, 0), 35)
    flat = np.clip(gray / np.maximum(paper, 1) * 255, 0, 255)
    # levels: paper to white, pencil darker, slightly stronger mid-tones
    flat = np.clip((flat - 35) / (236 - 35), 0, 1) ** 1.05 * 255
    up = cv2.resize(flat, (S, S), interpolation=cv2.INTER_LANCZOS4)
    soft = cv2.GaussianBlur(up, (0, 0), 1.6)
    up = np.clip(up + 0.6 * (up - soft), 0, 255)          # unsharp mask
    rgb = np.dstack([up, up, up * 0.985 + 255 * 0.015]).astype(np.float32)  # faint warm paper
    # fade the lower part towards the app's dark colour, so the plates sit in it naturally
    y = np.linspace(0, 1, S, dtype=np.float32)[:, None, None]
    fade = np.clip((y - 0.42) / 0.5, 0, 1) ** 1.2 * 0.62
    dark = np.array([c * 255 for c in UI_BG], np.float32)[None, None, :]
    rgb = rgb * (1 - fade) + dark * fade
    return rgb.astype(np.uint8)


def rounded(ctx, x, y, w, h, r):
    ctx.new_sub_path()
    ctx.arc(x + w - r, y + r, r, -math.pi / 2, 0)
    ctx.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
    ctx.arc(x + r, y + h - r, r, math.pi / 2, math.pi)
    ctx.arc(x + r, y + r, r, math.pi, 3 * math.pi / 2)
    ctx.close_path()


def plate_layer():
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, S, S)
    c = cairo.Context(surf)
    c.set_antialias(cairo.ANTIALIAS_BEST)
    for fl, ft, fr, fb in PLATES:
        x, y, w, h = fl * S, ft * S, (fr - fl) * S, (fb - ft) * S
        r = h / 2
        for grow, alpha in ((10, 0.05), (6, 0.07), (3, 0.10)):      # soft teal glow
            rounded(c, x - grow, y - grow, w + 2 * grow, h + 2 * grow, r + grow)
            c.set_source_rgba(*TEAL, alpha)
            c.fill()
        rounded(c, x, y, w, h, r)
        c.set_source_rgba(0.055, 0.065, 0.065, 0.84)                # dark glass, the drawing shows through
        c.fill_preserve()
        c.set_source_rgba(*TEAL, 0.55)
        c.set_line_width(2.2)
        c.stroke()
    surf.flush()
    buf = np.frombuffer(surf.get_data(), np.uint8).reshape(S, S, 4).copy()
    return Image.fromarray(buf[:, :, [2, 1, 0, 3]], "RGBA")           # cairo is BGRA


def main():
    base = Image.fromarray(clean_drawing(), "RGB").convert("RGBA")
    out = Image.alpha_composite(base, plate_layer()).convert("RGB")
    out.save(OUT, quality=93, subsampling=0)
    print(OUT, OUT.stat().st_size if hasattr(OUT, "stat") else OUT.stat(), "bytes")


if __name__ == "__main__":
    main()
