#!/usr/bin/env python3
"""Build the app icon and launch resources into android_res/ (needs Pillow and
numpy). The mark is the tree of life drawn by tool/brand.py, burned into dark
wood. The build copies android_res/ over the generated Android project.
"""

import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import brand  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "android_res"


def save(image, path, size):
    target = OUT / path
    target.parent.mkdir(parents=True, exist_ok=True)
    image.resize((size, size), Image.LANCZOS).save(target)


def write(path, text):
    target = OUT / path
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text('<?xml version="1.0" encoding="utf-8"?>\n' + text)


def main():
    legacy = brand.icon(1024)
    # Launchers show the middle two thirds, so the tree sits well inside it.
    foreground = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    mark = brand.burn(int(1024 * 0.62 / 0.86))
    foreground.alpha_composite(mark, ((1024 - mark.width) // 2, (1024 - mark.height) // 2))
    backdrop = brand.wood(1024)

    for name, size in (("mdpi", 48), ("hdpi", 72), ("xhdpi", 96),
                       ("xxhdpi", 144), ("xxxhdpi", 192)):
        save(legacy, f"mipmap-{name}/ic_launcher.png", size)
    save(foreground, "drawable-xxxhdpi/ic_launcher_foreground.png", 432)
    save(backdrop, "drawable-xxxhdpi/ic_launcher_backdrop.png", 432)

    write("mipmap-anydpi-v26/ic_launcher.xml",
          '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
          '    <background android:drawable="@drawable/ic_launcher_backdrop"/>\n'
          '    <foreground android:drawable="@drawable/ic_launcher_foreground"/>\n'
          '</adaptive-icon>\n')
    write("values/brand_colors.xml",
          '<resources>\n    <color name="brand_deep">#1B1510</color>\n</resources>\n')
    launch = ('<layer-list xmlns:android="http://schemas.android.com/apk/res/android">\n'
              '    <item android:drawable="@color/brand_deep"/>\n'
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
              '@color/brand_deep</item>\n    </style>\n</resources>\n')

    # The mark on its own, for screens inside the app.
    inside = ROOT / "assets/brand"
    inside.mkdir(parents=True, exist_ok=True)
    brand.burn(1024).resize((512, 512), Image.LANCZOS).save(inside / "mark.webp", quality=90, method=6)


if __name__ == "__main__":
    main()
