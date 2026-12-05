#!/usr/bin/env python3
"""The pictures on the home screen widgets, cut from the app's icon artwork.

    python3 tool/make_widget_art.py      # rewrites android_res/drawable-nodpi/

Needs Pillow and numpy. The results are committed, so builds do not run this.
"""

from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "android_res/drawable-nodpi"
SOURCE = ROOT / "tool/icon/source.png"


def ramp(length, start, end):
    """0 before [start], 1 after [end], eased between; both are fractions."""
    t = np.clip((np.linspace(0, 1, length) - start) / (end - start), 0, 1)
    return t * t * (3 - 2 * t)


def save(image, name):
    image.save(OUT / f"gw_{name}.webp", quality=84, method=6)


def cut(source, box, name, *, right=None, left=None, top=None):
    """A part of the artwork that fades out towards where the words go."""
    image = source.crop(box)
    width, height = image.size
    alpha = np.ones((height, width))
    if right:
        alpha *= 1 - ramp(width, *right)[None, :]
    if left:
        alpha *= ramp(width, *left)[None, :]
    if top:
        alpha *= ramp(height, *top)[:, None]
    image.putalpha(Image.fromarray((alpha * 255).astype("uint8")))
    save(image, name)


def noise(height, width, cell, rng):
    small = rng.random((height // cell + 2, width // cell + 2))
    grown = Image.fromarray((small * 255).astype("uint8"))
    return np.array(grown.resize((width, height), Image.BICUBIC)) / 255.0


def gold(width, height):
    rng = np.random.default_rng(5)
    y, x = np.mgrid[0:height, 0:width] / height
    t = x * 0.6 + y * 0.8
    t += (noise(height, width, 22, rng) - 0.5) * 0.55
    t += (noise(height, width, 6, rng) - 0.5) * 0.18
    stops = np.array(
        [[138, 100, 36], [226, 182, 92], [255, 236, 176],
         [196, 146, 62], [245, 209, 122], [150, 108, 40]],
        float,
    )
    at = np.linspace(0, 1.4, len(stops))
    leaf = np.stack([np.interp(t, at, stops[:, i]) for i in range(3)], axis=2)
    leaf += (rng.random((height, width, 1)) - 0.5) * 22
    return Image.fromarray(np.clip(leaf, 0, 255).astype("uint8")).convert("RGBA")


def rounded(image, radius):
    """Smoothly rounded corners."""
    big = (image.width * 4, image.height * 4)
    mask = Image.new("L", big, 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, big[0] - 1, big[1] - 1), radius * 4, fill=255
    )
    image.putalpha(mask.resize(image.size, Image.LANCZOS))
    return image


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    source = Image.open(SOURCE).convert("RGB")
    # The cross and its light, beside the verse.
    cut(source, (403, 150, 1010, 880), "art_cross", right=(0.586, 0.924))
    # The pages and red ribbon, under the place you left off.
    cut(source, (100, 862, 1160, 1236), "art_pages", top=(0.0, 0.5),
        left=(0.0, 0.04))
    # The new shoot, for a plan that grows.
    cut(source, (680, 42, 1140, 790), "art_shoot", left=(0.0, 0.55))
    # Gold leaf behind a first letter, and a seal for a day that is read.
    save(rounded(gold(168, 180), 20), "initial")
    save(rounded(gold(60, 60), 30), "seal_done")


if __name__ == "__main__":
    main()
