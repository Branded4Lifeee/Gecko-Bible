"""Makes the website's fonts and icons, and the pictures README.md uses: the
moving banner, two buttons and the captioned screens.

    python3 tool/make_site_art.py

GitHub shows the banner and buttons as pictures, which cannot load fonts, so
their words are drawn as outlines. Needs fontTools and Pillow.
"""

import base64
import io
import random
from pathlib import Path

from fontTools import subset
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFont

root = Path(__file__).resolve().parent.parent
fonts = root / "assets/fonts"
web_fonts = root / "docs/site/fonts"
images = root / "docs/site/img"

DEEP, GOLD, IVORY, MIST, EMBER = "#0b1330", "#e2b65c", "#f4f0e4", "#b3bcd9", "#ee8a3d"


# The characters the page can show: Latin with its marks, and Hebrew.
LATIN = "U+0000-024F,U+02B0-036F,U+1E00-1EFF,U+2000-206F,U+20A0-20CF,U+2100-214F,U+2190-21FF,U+2212,U+25A0-25FF"
HEBREW = "U+0020,U+0591-05F4,U+200C-200F,U+25CC,U+FB1D-FB4F"


def shrink_fonts():
    """Smaller copies of the app's fonts, so the page loads quickly on a phone."""
    web_fonts.mkdir(parents=True, exist_ok=True)
    for name, characters in (("Spectral-Regular", LATIN), ("Spectral-SemiBold", LATIN), ("NotoSerifHebrew", HEBREW)):
        subset.main([
            str(fonts / f"{name}.ttf"), f"--unicodes={characters}", "--flavor=woff",
            "--layout-features=*", "--drop-tables+=meta", f"--output-file={web_fonts / name}.woff",
        ])


def small_hero():
    """The cover at the size a phone shows it, so that it arrives sooner."""
    picture = Image.open(images / "hero.webp").convert("RGBA").resize((640, 640), Image.LANCZOS)
    picture.save(images / "hero-640.webp", quality=82, method=6)


def icons():
    """The app icon in the sizes browsers and phones ask for."""
    source = Image.open(root / "tool/icon/source.png").convert("RGB")

    def sized(size, rounded):
        picture = source.resize((size, size), Image.LANCZOS)
        if rounded:
            mask = Image.new("L", (size * 4, size * 4), 0)
            ImageDraw.Draw(mask).rounded_rectangle((0, 0, size * 4 - 1, size * 4 - 1), size, fill=255)
            picture = picture.convert("RGBA")
            picture.putalpha(mask.resize((size, size), Image.LANCZOS))
        return picture

    sized(48, True).save(images / "favicon.png", optimize=True)
    sized(96, True).save(images / "icon-96.webp", quality=90, method=6)
    sized(180, False).save(images / "apple-touch-icon.png", optimize=True)
    sized(192, True).quantize(256, method=Image.FASTOCTREE).save(images / "icon.png", optimize=True)
    sized(512, False).quantize(256, method=Image.MEDIANCUT).save(images / "icon-512.png", optimize=True)


class Type:
    def __init__(self, name):
        self.font = TTFont(fonts / name)
        self.glyphs = self.font.getGlyphSet()
        self.map = self.font.getBestCmap()
        self.em = self.font["head"].unitsPerEm

    def width(self, text, size):
        return sum(self.font["hmtx"][self.map[ord(c)]][0] for c in text) * size / self.em

    def draw(self, text, x, y, size, fill):
        """The words as paths, with their baseline at [y]."""
        scale = size / self.em
        paths, at = [], 0
        for c in text:
            name = self.map[ord(c)]
            pen = SVGPathPen(self.glyphs, ntos=lambda v: f"{v:.0f}")
            self.glyphs[name].draw(pen)
            if pen.getCommands():
                paths.append(f'<path transform="translate({at})" d="{pen.getCommands()}"/>')
            at += self.font["hmtx"][name][0]
        return (
            f'<g fill="{fill}" transform="translate({x:.1f} {y}) scale({scale:.5f} {-scale:.5f})">'
            + "".join(paths)
            + "</g>"
        )


bold = Type("Spectral-SemiBold.ttf")
plain = Type("Spectral-Regular.ttf")


def art(size):
    picture = Image.open(images / "hero.webp").convert("RGBA").resize((size, size), Image.LANCZOS)
    out = io.BytesIO()
    picture.save(out, "WEBP", quality=86)
    return "data:image/webp;base64," + base64.b64encode(out.getvalue()).decode()


def banner():
    wide, tall = 1200, 460
    chance = random.Random(23)
    words = []
    order = 0
    for line, text in enumerate(("No one should have", "to pay to learn", "about God.")):
        x = 64
        for word in text.split():
            words.append(
                f'<g class="word" style="animation-delay:{0.2 + order * 0.13:.2f}s">'
                + bold.draw(word, x, 128 + line * 82, 72, IVORY)
                + "</g>"
            )
            x += bold.width(word + " ", 72)
            order += 1
    sparks = []
    for _ in range(46):
        x = chance.uniform(20, wide - 20) if chance.random() < 0.35 else chance.uniform(700, wide - 30)
        seconds = chance.uniform(5, 11)
        sparks.append(
            f'<circle class="spark" cx="{x:.0f}" cy="{chance.uniform(300, tall + 20):.0f}" '
            f'r="{chance.uniform(1.1, 3.2):.1f}" fill="{chance.choice((EMBER, EMBER, GOLD, "#ffd078"))}" '
            f'style="animation-duration:{seconds:.1f}s;animation-delay:{-chance.uniform(0, seconds):.1f}s"/>'
        )
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {wide} {tall}" width="{wide}" height="{tall}" role="img" aria-label="Gecko Bible. No one should have to pay to learn about God.">
<style>
.word {{ animation: rise .9s cubic-bezier(.2,.7,.2,1) both; }}
@keyframes rise {{ from {{ opacity: 0; transform: translateY(22px); }} }}
.late {{ animation: show 1.2s 1.7s both; }}
@keyframes show {{ from {{ opacity: 0; }} }}
.spark {{ opacity: 0; animation: float linear infinite; }}
@keyframes float {{ 0% {{ opacity: 0; transform: translate(0,0); }} 20% {{ opacity: .95; }} 60% {{ transform: translate(14px,-170px); }} 100% {{ opacity: 0; transform: translate(-6px,-300px); }} }}
.halo {{ transform-origin: 940px 220px; animation: glow 4.5s ease-in-out infinite; }}
@keyframes glow {{ 50% {{ opacity: .55; transform: scale(1.07); }} }}
.book {{ animation: breathe 7s ease-in-out infinite; }}
@keyframes breathe {{ 50% {{ transform: translateY(-8px); }} }}
@media (prefers-reduced-motion: reduce) {{ * {{ animation: none !important; }} }}
</style>
<defs>
<radialGradient id="g" cx="50%" cy="45%" r="50%">
<stop offset="0" stop-color="#ffc45c" stop-opacity=".55"/>
<stop offset=".45" stop-color="{EMBER}" stop-opacity=".2"/>
<stop offset="1" stop-color="{EMBER}" stop-opacity="0"/>
</radialGradient>
<clipPath id="c"><rect width="{wide}" height="{tall}" rx="28"/></clipPath>
</defs>
<g clip-path="url(#c)">
<rect width="{wide}" height="{tall}" fill="{DEEP}"/>
<circle class="halo" cx="940" cy="220" r="290" fill="url(#g)"/>
<g class="book"><image x="730" y="14" width="420" height="420" href="{art(600)}"/></g>
{"".join(sparks)}
{"".join(words)}
<g class="late">
<rect x="66" y="344" width="9" height="9" fill="{GOLD}" transform="rotate(45 70.5 348.5)"/>
{plain.draw("Gecko Bible is a free study Bible for Android", 92, 358, 30, MIST)}
{plain.draw("with the books most Bibles leave out.", 92, 398, 30, MIST)}
</g>
</g>
</svg>
"""


def button(text, filled):
    size, tall = 22, 56
    wide = round(bold.width(text, size) + 60)
    box = (
        f'<rect x="1" y="1" width="{wide - 2}" height="{tall - 2}" rx="{tall / 2 - 1}" '
        + (f'fill="{GOLD}" stroke="{GOLD}"' if filled else f'fill="{DEEP}" stroke="{GOLD}"')
        + ' stroke-width="2"/>'
    )
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {wide} {tall}" width="{wide}" height="{tall}" '
        f'role="img" aria-label="{text}">{box}{bold.draw(text, 30, 35, size, DEEP if filled else GOLD)}</svg>\n'
    )


SCREENS = (
    ("today", "Today", "Pick up where you left off"),
    ("read", "Read", "Art beside the verses"),
    ("verse", "Open a verse", "Words, links and notes"),
    ("listen", "Listen", "Letters light as they are said"),
    ("map", "Map", "The places on the page"),
    ("library", "Library", "Story books and every book"),
    ("storybooks", "Story books", "Seven books of stories"),
    ("story", "A story", "A picture and a few words"),
    ("art", "Engravings", "Doré, beside the verses"),
    ("study", "Study", "Every way of digging deeper"),
    ("connect", "Connect", "Follow one verse to the next"),
    ("feeling", "How are you?", "Verses for what you feel"),
    ("search", "One search", "Everything at once"),
    ("timeline", "Timeline", "About when each was written"),
    ("sidebyside", "Side by side", "One story, several tellings"),
    ("plans", "Plans", "Nothing to fall behind on"),
    ("paths", "Study paths", "Short readings in order"),
    ("step", "Each step", "Read, think, look closer"),
    ("shelf", "Bookshelf", "See what you have read"),
    ("offline", "Downloads", "Pictures and voices, offline"),
)


def screen(key, title, about):
    """A screenshot with its name under it, so rows of them wrap on any width."""
    wide, edge = 420, 10
    shot = Image.open(images / f"app-{key}.webp").convert("RGB")
    shot = shot.resize((wide - edge * 2, round(shot.height * (wide - edge * 2) / shot.width)), Image.LANCZOS)
    card = Image.new("RGBA", (wide, shot.height + edge + 108), (0, 0, 0, 0))
    draw = ImageDraw.Draw(card)
    draw.rounded_rectangle((0, 0, wide - 1, card.height - 1), 34, fill=DEEP, outline="#33447d", width=2)
    corners = Image.new("L", shot.size, 0)
    ImageDraw.Draw(corners).rounded_rectangle((0, 0, shot.width - 1, shot.height - 1), 26, fill=255)
    card.paste(shot, (edge, edge), corners)
    for text, face, size, fill, y in (
        (title, "Spectral-SemiBold.ttf", 36, IVORY, shot.height + edge + 38),
        (about, "Spectral-Regular.ttf", 27, MIST, shot.height + edge + 80),
    ):
        draw.text((wide / 2, y), text, font=ImageFont.truetype(str(fonts / face), size), fill=fill, anchor="mm")
    card.save(images / f"screen-{key}.webp", quality=84, method=6)


shrink_fonts()
small_hero()
icons()
for entry in SCREENS:
    screen(*entry)

(images / "banner.svg").write_text(banner())
(images / "button-download.svg").write_text(button("Download for Android", True))
(images / "button-website.svg").write_text(button("Visit the website", False))
for name in ("banner.svg", "button-download.svg", "button-website.svg"):
    print(name, (images / name).stat().st_size)
