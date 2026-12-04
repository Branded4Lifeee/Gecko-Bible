#!/usr/bin/env python3
"""Build the app icon and launch resources into android_res/ (needs Pillow).

The artwork is tool/icon/source.png, supplied by the owner. The build copies
android_res/ over the generated Android project.
"""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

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


def faded(art, inset, radius, softness):
    """Fade out the edges, which removes the picture's own black corners."""
    mask = Image.new("L", art.size, 0)
    edge = art.width - inset
    ImageDraw.Draw(mask).rounded_rectangle([inset, inset, edge, edge], radius, fill=255)
    out = art.copy()
    out.putalpha(mask.filter(ImageFilter.GaussianBlur(softness)))
    return out


def main():
    art = Image.open(ROOT / "tool" / "icon" / "source.png").convert("RGBA")
    art = art.resize((1024, 1024), Image.LANCZOS)
    art = faded(art, 22, 190, 7)
    # A dark, blurred copy fills what launcher masks show around the picture.
    backdrop = Image.new("RGBA", art.size, (20, 12, 8, 255))
    backdrop.alpha_composite(art.filter(ImageFilter.GaussianBlur(60)))
    backdrop = Image.blend(backdrop, Image.new("RGBA", art.size, (20, 12, 8, 255)), .35)
    # Launchers show the middle two thirds, so the picture nearly fills them.
    foreground = Image.new("RGBA", art.size, (0, 0, 0, 0))
    foreground.paste(art.resize((688, 688), Image.LANCZOS), (168, 168))
    legacy = Image.new("RGBA", art.size, (20, 12, 8, 255))
    legacy.alpha_composite(art)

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
    write("values/gecko_colors.xml",
          '<resources>\n    <color name="gecko_deep">#140C08</color>\n</resources>\n')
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


if __name__ == "__main__":
    main()
