#!/usr/bin/env python3
"""Draw the app icon and launch resources into android_res/ (needs Pillow).

The build copies that folder over the generated Android project.
"""

from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / "android_res"
DEEP, GOLD = (11, 19, 48, 255), (226, 182, 92, 255)
SIZE = 1728  # drawn large, then scaled down for smooth edges


def curve(draw, points, widths):
    """A tapering stroke along a cubic curve, in a 432-unit square."""
    steps = 240
    for i in range(steps + 1):
        t = i / steps
        weights = ((1 - t) ** 3, 3 * t * (1 - t) ** 2, 3 * t * t * (1 - t), t ** 3)
        x, y = (sum(w * p[k] for w, p in zip(weights, points)) for k in (0, 1))
        r = (widths[0] + (widths[1] - widths[0]) * t) / 2
        draw.ellipse([(x - r) * 4, (y - r) * 4, (x + r) * 4, (y + r) * 4], fill=GOLD)


def gecko():
    image = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(image)
    curve(d, [(216, 128), (250, 175), (182, 215), (216, 262)], (46, 38))  # body
    curve(d, [(216, 262), (250, 310), (300, 322), (292, 275)], (36, 5))  # tail
    curve(d, [(216, 108), (216, 116), (216, 126), (216, 140)], (62, 40))  # head
    legs = [((214, 162), (165, 170), (150, 122)), ((228, 168), (272, 188), (292, 146)),
            ((201, 238), (158, 240), (136, 282)), ((214, 250), (246, 262), (240, 298))]
    for hip, knee, foot in legs:
        curve(d, [hip, knee, knee, foot], (19, 12))
        x, y = foot
        away = (1 if x > knee[0] else -1, 1 if y > knee[1] else -1)
        for dx, dy in ((0, 20), (15, 15), (20, 0)):
            end = (x + dx * away[0], y + dy * away[1])
            curve(d, [foot, foot, end, end], (8, 6))
            curve(d, [end, end, end, end], (12, 12))
    for x in (199, 233):  # eyes
        d.ellipse([(x - 7) * 4, 97 * 4, (x + 7) * 4, 111 * 4], fill=DEEP)
    return image


def save(image, path, size):
    target = OUT / path
    target.parent.mkdir(parents=True, exist_ok=True)
    image.resize((size, size), Image.LANCZOS).save(target)


def write(path, text):
    target = OUT / path
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text('<?xml version="1.0" encoding="utf-8"?>\n' + text)


def main():
    art = gecko()
    flat = Image.new("RGBA", art.size, DEEP)
    flat.alpha_composite(art)
    for name, size in (("mdpi", 48), ("hdpi", 72), ("xhdpi", 96),
                       ("xxhdpi", 144), ("xxxhdpi", 192)):
        save(flat, f"mipmap-{name}/ic_launcher.png", size)
    save(art, "drawable-xxxhdpi/ic_launcher_foreground.png", 432)
    write("mipmap-anydpi-v26/ic_launcher.xml",
          '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
          '    <background android:drawable="@color/gecko_deep"/>\n'
          '    <foreground android:drawable="@drawable/ic_launcher_foreground"/>\n'
          '</adaptive-icon>\n')
    write("values/gecko_colors.xml",
          '<resources>\n    <color name="gecko_deep">#0B1330</color>\n</resources>\n')
    launch = ('<layer-list xmlns:android="http://schemas.android.com/apk/res/android">\n'
              '    <item android:drawable="@color/gecko_deep"/>\n'
              '    <item><bitmap android:gravity="center" '
              'android:src="@mipmap/ic_launcher"/></item>\n'
              '</layer-list>\n')
    for folder in ("drawable", "drawable-v21"):
        write(f"{folder}/launch_background.xml", launch)
    for folder, parent in (("values-v31", "Light"), ("values-night-v31", "Black")):
        write(f"{folder}/styles.xml",
              '<resources>\n    <style name="LaunchTheme" '
              f'parent="@android:style/Theme.{parent}.NoTitleBar">\n'
              '        <item name="android:windowSplashScreenBackground">'
              '@color/gecko_deep</item>\n    </style>\n</resources>\n')
    return art, flat


if __name__ == "__main__":
    main()
