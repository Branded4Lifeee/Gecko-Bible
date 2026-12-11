#!/usr/bin/env python3
"""Build the app and website icons from assets/brand/icon-source.png (the gold
cross in a ring of fire; needs Pillow). Writes the Android launch resources into
android_res/ (the build copies them over the generated Android project), the
website icons into assets/brand/web/ and the round mark used inside the app
and the site into assets/brand/mark.webp.
"""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "android_res"
SOURCE = ROOT / "assets/brand/icon-source.png"
WEB = ROOT / "assets/brand/web"
DEEP = (10, 6, 4)  # the near black behind the fire


def source(size):
    return Image.open(SOURCE).convert("RGB").resize((size, size), Image.LANCZOS)


def padded(size, share):
    """The picture at [share] of the width, its edges fading into the dark, for
    shapes that launchers and browsers cut (circles, squircles)."""
    inner = int(size * share)
    art = source(inner).convert("RGBA")
    fade = Image.new("L", (inner, inner), 0)
    edge = inner // 14
    ImageDraw.Draw(fade).ellipse([edge - inner * 0.12, edge - inner * 0.12,
                                  inner - edge + inner * 0.12, inner - edge + inner * 0.12], fill=255)
    art.putalpha(fade.filter(ImageFilter.GaussianBlur(edge)))
    page = Image.new("RGBA", (size, size), DEEP + (255,))
    page.alpha_composite(art, ((size - inner) // 2, (size - inner) // 2))
    return page


def rounded(image):
    size = image.width
    cut = Image.new("L", (size, size), 0)
    ImageDraw.Draw(cut).rounded_rectangle([0, 0, size - 1, size - 1], size // 5, fill=255)
    out = image.convert("RGBA")
    out.putalpha(cut)
    return out


def mark(size):
    """The picture cut to a soft circle, on a clear page."""
    art = source(size).convert("RGBA")
    cut = Image.new("L", (size, size), 0)
    pad = size // 40
    ImageDraw.Draw(cut).ellipse([pad, pad, size - pad, size - pad], fill=255)
    art.putalpha(cut.filter(ImageFilter.GaussianBlur(size // 300)))
    return art


def save(image, path, size):
    target = OUT / path
    target.parent.mkdir(parents=True, exist_ok=True)
    image.resize((size, size), Image.LANCZOS).save(target)


def write(path, text):
    target = OUT / path
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text('<?xml version="1.0" encoding="utf-8"?>\n' + text)


def main():
    legacy = rounded(source(1024))
    # Adaptive icons show the middle two thirds, so the ring is drawn inside it.
    backdrop = padded(1024, 0.68)
    foreground = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))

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
          '<resources>\n    <color name="brand_deep">#0A0604</color>\n</resources>\n')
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

    # The website: plain squares (browsers round them), a padded one for
    # "maskable", the home screen icon for iPhones and the tab icon.
    WEB.mkdir(parents=True, exist_ok=True)
    full = source(1024)
    full.resize((192, 192), Image.LANCZOS).save(WEB / "icon-192.png")
    full.resize((512, 512), Image.LANCZOS).save(WEB / "icon-512.png")
    padded(512, 0.80).convert("RGB").save(WEB / "icon-maskable-512.png")
    full.resize((180, 180), Image.LANCZOS).save(WEB / "apple-touch-icon.png")
    mark(256).resize((64, 64), Image.LANCZOS).save(WEB / "favicon.png")

    # The round mark on its own, for screens inside the app and the site.
    mark(1024).resize((512, 512), Image.LANCZOS).save(
        ROOT / "assets/brand/mark.webp", quality=90, method=6)


if __name__ == "__main__":
    main()
