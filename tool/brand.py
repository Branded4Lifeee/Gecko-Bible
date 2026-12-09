#!/usr/bin/env python3
"""Draws the Branded 4 Life tree of life, burned into dark wood (needs Pillow
and numpy). tool/make_icons.py and tool/make_site_art.py use it; run it alone
to write tool/icon/mark.png and a preview of the icon next to it.

The mark is a ring holding a tree: the crown spreads up and the roots spread
down, in the same shape, so that the two halves are one living thing.
"""

import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent

BARK = (27, 21, 16)
HOT = (228, 139, 69)
BRIGHT = (255, 205, 130)
SCORCH = (30, 14, 6)


def bezier(points, steps=60):
    """Points along a cubic curve through four control points."""
    (x0, y0), (x1, y1), (x2, y2), (x3, y3) = points
    out = []
    for i in range(steps + 1):
        t = i / steps
        a, b, c, d = (1 - t) ** 3, 3 * (1 - t) ** 2 * t, 3 * (1 - t) * t ** 2, t ** 3
        out.append((a * x0 + b * x1 + c * x2 + d * x3, a * y0 + b * y1 + c * y2 + d * y3))
    return out


def leaf(draw, at, angle, length, width):
    """A pointed leaf lying along [angle], its base at [at]."""
    ux, uy = math.cos(angle), math.sin(angle)
    px, py = -uy, ux
    shape = []
    for i in range(0, 21):
        t = i / 20
        half = math.sin(t * math.pi) * width / 2 * (1 - 0.25 * t)
        shape.append((at[0] + ux * length * t + px * half, at[1] + uy * length * t + py * half))
    for i in range(20, -1, -1):
        t = i / 20
        half = math.sin(t * math.pi) * width / 2 * (1 - 0.25 * t)
        shape.append((at[0] + ux * length * t - px * half, at[1] + uy * length * t - py * half))
    draw.polygon(shape, fill=255)


def stroke(draw, path, base, tip):
    """A line along [path] that thins from [base] to [tip] across its length."""
    n = len(path) - 1
    for i, (x, y) in enumerate(path):
        r = (base + (tip - base) * (i / n)) / 2
        draw.ellipse([x - r, y - r, x + r, y + r], fill=255)


def tree_mask(size):
    """The mark as a white shape on black, [size] pixels across."""
    scale = 4
    s = size * scale
    mask = Image.new("L", (s, s), 0)
    draw = ImageDraw.Draw(mask)
    c = s / 2
    u = s / 2  # one unit is the radius of the canvas

    def at(x, y):
        # y grows upward in the drawing, downward on the picture.
        return (c + x * u, c - y * u)

    # The ring.
    ring = 0.86
    draw.ellipse([c - ring * u, c - ring * u, c + ring * u, c + ring * u], fill=255)
    inner = ring - 0.075
    draw.ellipse([c - inner * u, c - inner * u, c + inner * u, c + inner * u], fill=0)

    # The trunk, a little wider at the foot of the crown and the head of the roots.
    trunk = [at(0, -0.50), at(0, -0.12), at(0, 0.12), at(0, 0.50)]
    path = bezier(trunk)
    n = len(path) - 1
    for i, (x, y) in enumerate(path):
        t = i / n
        waist = 0.052 + 0.03 * abs(t - 0.5) * 2
        r = waist * u
        draw.ellipse([x - r, y - r, x + r, y + r], fill=255)

    # Branches and roots are the same curves, one turned upside down.
    spreads = [
        # start height on the trunk, how far out and up the tip is, how wide a curve
        (0.06, 0.60, 0.30, 0.058),
        (0.18, 0.49, 0.45, 0.050),
        (0.30, 0.27, 0.56, 0.044),
    ]
    tips = []
    limbs = []
    for sign in (1, -1):  # crown, then roots
        for start, out, up, base in spreads:
            for side in (-1, 1):
                p0 = (0.0, sign * start)
                p3 = (side * out * (0.92 if sign < 0 else 1.0), sign * up * (0.95 if sign < 0 else 1.0))
                p1 = (side * out * 0.22, sign * (start + (up - start) * 0.35))
                p2 = (side * out * 0.62, sign * (up - 0.02))
                curve = bezier([at(*p0), at(*p1), at(*p2), at(*p3)])
                stroke(draw, curve, base * u, 0.020 * u)
                limbs.append(curve)
                a, b = curve[-4], curve[-1]
                tips.append((b, math.atan2(b[1] - a[1], b[0] - a[0])))
        # the centre limb
        top = bezier([at(0, sign * 0.30), at(0, sign * 0.46), at(0, sign * 0.54), at(0, sign * 0.62)])
        stroke(draw, top, 0.05 * u, 0.020 * u)
        tips.append((top[-1], math.atan2(top[-1][1] - top[-4][1], top[-1][0] - top[-4][0])))

    # Leaves at every tip, and two more along each upper limb.
    for (x, y), angle in tips:
        leaf(draw, (x, y), angle, 0.12 * u, 0.070 * u)
        leaf(draw, (x, y), angle + 0.8, 0.09 * u, 0.048 * u)
        leaf(draw, (x, y), angle - 0.8, 0.09 * u, 0.048 * u)
    for curve in limbs:
        for share in (0.50, 0.75):
            i = int(share * (len(curve) - 1))
            (x, y), (nx, ny) = curve[i], curve[i + 3]
            angle = math.atan2(ny - y, nx - x)
            leaf(draw, (x, y), angle + 0.95, 0.085 * u, 0.045 * u)
            leaf(draw, (x, y), angle - 0.95, 0.085 * u, 0.045 * u)

    return mask.resize((size, size), Image.LANCZOS)


def rough(mask, grain=2.2, seed=11):
    """Gives the edges the unevenness of a hot iron on wood."""
    rng = np.random.default_rng(seed)
    size = mask.size[0]
    noise = rng.random((size // 6, size // 6)).astype("float32")
    noise = Image.fromarray((noise * 255).astype("uint8")).resize(mask.size, Image.BICUBIC)
    noise = noise.filter(ImageFilter.GaussianBlur(1.2))
    soft = np.asarray(mask.filter(ImageFilter.GaussianBlur(grain)), dtype="float32") / 255
    jitter = (np.asarray(noise, dtype="float32") / 255 - 0.5) * 0.55
    return Image.fromarray((np.clip((soft + jitter - 0.5) * 6 + 0.5, 0, 1) * 255).astype("uint8"))


def wood(size, seed=5):
    """Dark boards with grain: two planks and a seam between them."""
    rng = np.random.default_rng(seed)
    rows = size
    streaks = np.zeros((rows, size), dtype="float32")
    for layer, (wide, weight) in enumerate(((3, 0.55), (11, 0.30), (40, 0.15))):
        low = rng.random((rows // 2, max(2, size // (wide * 6)))).astype("float32")
        img = Image.fromarray((low * 255).astype("uint8")).resize((size, rows), Image.BICUBIC)
        streaks += weight * np.asarray(img, dtype="float32") / 255
    # Planks: each takes its own tone and its own grain.
    tone = np.ones((rows, 1), dtype="float32")
    seam = rows // 2
    tone[:seam] = 1.03
    tone[seam:] = 0.97
    base = np.array((66, 46, 30), dtype="float32")
    dark = np.array((34, 23, 15), dtype="float32")
    mix = np.clip(streaks, 0, 1)[..., None]
    pixels = dark + (base - dark) * mix
    pixels *= tone[..., None]
    # Edges fall into shadow so that the middle glows.
    yy, xx = np.mgrid[0:rows, 0:size].astype("float32")
    r = np.hypot((xx - size / 2) / (size / 2), (yy - rows / 2) / (rows / 2))
    pixels *= (1.12 - 0.55 * np.clip(r, 0, 1.4) ** 2)[..., None]
    return Image.fromarray(np.clip(pixels, 0, 255).astype("uint8")).convert("RGBA")


def burn(size, onto=None):
    """The mark glowing on wood. With no [onto] the wood is left out: only the
    glow and the iron, on a clear page, for an icon's foreground."""
    mask = rough(tree_mask(size))
    glow_big = mask.filter(ImageFilter.GaussianBlur(size * 0.035))
    glow_small = mask.filter(ImageFilter.GaussianBlur(size * 0.010))
    core = mask.filter(ImageFilter.GaussianBlur(size * 0.012))
    grown = mask.filter(ImageFilter.MaxFilter(max(3, (size // 90) | 1)))
    scorch = ImageChops.subtract(grown.filter(ImageFilter.GaussianBlur(size * 0.006)), mask)

    page = onto.copy() if onto is not None else Image.new("RGBA", (size, size), (0, 0, 0, 0))
    layers = (
        (SCORCH, scorch, 0.80),
        (HOT, glow_big, 0.40),
        (HOT, glow_small, 0.55),
        (HOT, mask, 1.00),
        (BRIGHT, core, 0.75),
    )
    for colour, shape, strength in layers:
        paint = Image.new("RGBA", (size, size), colour + (255,))
        alpha = shape.point(lambda v, k=strength: int(v * k))
        paint.putalpha(alpha)
        page.alpha_composite(paint)
    return page


def icon(size, shape=0.62, rounded=True):
    """A launcher icon: the tree on wood, [shape] of the way across."""
    page = wood(size)
    inner = int(size * shape / 0.86 * 0.86 / 0.86)
    mark = burn(int(size * shape / 0.86))
    placed = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    placed.alpha_composite(mark, ((size - mark.width) // 2, (size - mark.height) // 2))
    page.alpha_composite(placed)
    if rounded:
        cut = Image.new("L", (size, size), 0)
        ImageDraw.Draw(cut).rounded_rectangle([0, 0, size - 1, size - 1], size // 5, fill=255)
        page.putalpha(cut)
    return page


if __name__ == "__main__":
    out = ROOT / "tool/icon"
    out.mkdir(exist_ok=True)
    burn(1024).save(out / "mark.png")
    icon(512).save(out / "preview.png")
