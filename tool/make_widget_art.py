#!/usr/bin/env python3
"""The pictures on the home screen widgets.

    python3 tool/make_widget_art.py      # rewrites android_res/drawable-nodpi/
                                         # and assets/widget_looks/piece_*.webp

The "art" look is cut from the app's icon artwork; the "engraving" look from
Doré engravings that ship inside the app (assets/art/hero/). Needs Pillow and
numpy. The results are committed, so builds do not run this.
"""

from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "android_res/drawable-nodpi"
# The few pictures that the shared verse picture draws again in the app itself.
PIECES = ROOT / "assets/widget_looks"
SHARED = {"art_cross": "cross", "engraving_verse": "engraving", "initial": "initial"}
SOURCE = ROOT / "tool/icon/source.png"
ENGRAVINGS = ROOT / "assets/art/hero"

# kind: (engraving, left, top and side of the square taken from it)
SCENES = {
    # The Sermon on the Mount, for the verse of the day.
    "verse": (63, 100, 120, 450),
    # Solomon among his scrolls, for where you left off.
    "continue": (36, 20, 270, 600),
    # The road to Emmaus, for the next day of a plan.
    "plan": (92, 25, 150, 600),
}


def ramp(length, start, end):
    """0 before [start], 1 after [end], eased between; both are fractions."""
    t = np.clip((np.linspace(0, 1, length) - start) / (end - start), 0, 1)
    return t * t * (3 - 2 * t)


def save(image, name):
    image.save(OUT / f"gw_{name}.webp", quality=84, method=6)
    if name in SHARED:
        image.save(PIECES / f"piece_{SHARED[name]}.webp", quality=84, method=6)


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


def engraving(number, left, top, side, name):
    """A square of an engraving that fades out towards the words on its left."""
    source = Image.open(ENGRAVINGS / f"{number:03d}.webp").convert("RGB")
    image = source.crop((left, top, left + side, top + side))
    image = image.resize((440, 440), Image.LANCZOS)
    # Round on the right only, to sit inside the widget's own corners.
    mask = rounded(Image.new("RGBA", (500, 440)), 60).getchannel("A")
    alpha = np.array(mask.crop((60, 0, 500, 440)), float) / 255
    alpha *= ramp(440, 0.08, 0.74)[None, :]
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
    for kind, scene in SCENES.items():
        engraving(*scene, f"engraving_{kind}")


if __name__ == "__main__":
    main()
