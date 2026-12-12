#!/usr/bin/env python3
"""Home screen widget resources, in the app's own colours and fonts.

    python3 tool/make_widgets.py                  # rewrites android_res/
    python3 tool/make_widgets.py manifest <path>  # adds the receivers (CI)

There are four widgets, each in four looks and five themes:

    art        the app's icon artwork, the look a new widget starts with
    page       an illuminated manuscript page
    words      the Hebrew or Greek first
    engraving  a Doré engraving, in the colours of the app's pages

The pictures for "art" and "engraving" come from tool/make_widget_art.py.

The colours mirror lib/theme.dart; test/home_widgets_test.dart fails if they
drift apart. The Kotlin that fills the layouts is android_kotlin/Widgets.kt.
This also writes android_kotlin/WidgetLayouts.kt.
"""

import gzip
import shutil
import sqlite3
import sys
import tempfile
from pathlib import Path
from xml.sax.saxutils import escape

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "android_res"
KOTLIN = ROOT / "android_kotlin/WidgetLayouts.kt"
ANDROID = 'xmlns:android="http://schemas.android.com/apk/res/android"'
HEADER = '<?xml version="1.0" encoding="utf-8"?>\n<!-- Written by tool/make_widgets.py -->\n'

DARK = {
    # The app's own roles.
    "start": "#FF1E2D60",
    "end": "#FF15214A",
    "edge": "#59E2B65C",
    "text": "#FFF4F0E4",
    "muted": "#FFB3BCD9",
    "accent": "#FFE2B65C",
    "track": "#FF33447D",
    # For writing on the accent.
    "on": "#FF10183A",
    # Round buttons and the empty part of a ring.
    "chip": "#1FFFFFFF",
    "grow": "#FF7FBF3F",
    # The manuscript page.
    "rubric": "#FFE2B65C",
    "frame": "#FFC99A45",
    "initial": "#FF14204A",
    # The original words.
    "gold": "#FFF0CC7D",
    "stonestart": "#FF22232E",
    "stoneend": "#FF10111A",
    "glow": "#33E9C06A",
    # The engraving look: the app's page, its words and its gold.
    "eng_page": "#FF0B0908",
    "eng_rule": "#FF2F2824",
    "eng_text": "#FFF2EBDF",
    "eng_muted": "#FFA99E8F",
    "eng_accent": "#FFDCB36A",
    "eng_on": "#FF0B0908",
    # Round buttons lying on the picture.
    "eng_glass": "#CC1A1614",
}
# The woodsy look: dark bark, birch cream and the orange of a hot iron.
WOODSY = {
    **DARK,
    "start": "#FF3A2B1E",
    "end": "#FF241A12",
    "edge": "#59E48B45",
    "text": "#FFF1E7D3",
    "muted": "#FFCDBD9F",
    "accent": "#FFE48B45",
    "track": "#FF55422F",
    "on": "#FF1B1510",
    "grow": "#FFA3B87A",
    "rubric": "#FFE48B45",
    "frame": "#FFB9743A",
    "initial": "#FF241A12",
    "gold": "#FFF2B676",
    "stonestart": "#FF2B241C",
    "stoneend": "#FF15110D",
    "glow": "#33E48B45",
    "eng_page": "#FF1B1510",
    "eng_rule": "#FF4A3A2A",
    "eng_text": "#FFF1E7D3",
    "eng_muted": "#FFBFAE92",
    "eng_accent": "#FFE48B45",
    "eng_on": "#FF1B1510",
    "eng_glass": "#CC2A2018",
}
LIGHT = {
    "start": "#FFDDE1F9",
    "end": "#FFF4F3FA",
    "edge": "#594B5C92",
    "text": "#FF1A1B21",
    "muted": "#FF45464F",
    "accent": "#FF4B5C92",
    "track": "#FFC5C6D0",
    "on": "#FFFFFFFF",
    "chip": "#1A141E46",
    "grow": "#FF4E8C1F",
    "rubric": "#FF9B2D1F",
    "frame": "#FFA97C2C",
    "initial": "#FF7D1F14",
    "gold": "#FF765008",
    "stonestart": "#FFFBF7EC",
    "stoneend": "#FFEDE6D3",
    "glow": "#2EC99A45",
    "eng_page": "#FFFAF8F4",
    "eng_rule": "#FFE3DDD2",
    "eng_text": "#FF1C1814",
    "eng_muted": "#FF635B50",
    "eng_accent": "#FF9A4A17",
    "eng_on": "#FFFAF8F4",
    "eng_glass": "#E6FAF8F4",
}
SEPIA = {
    **LIGHT,
    "start": "#FFF4ECD8",
    "end": "#FFF4ECD8",
    "chip": "#1F3C230A",
    "eng_page": "#FFF4ECD8",
    "eng_rule": "#FFD6C9A8",
    # Sepia keeps the blue it always had.
    "eng_text": "#FF161B30",
    "eng_muted": "#FF565D78",
    "eng_accent": "#FF24398A",
    "eng_on": "#FFF4ECD8",
    "eng_glass": "#E6F4ECD8",
    "stonestart": "#FFF7EFDC",
    "stoneend": "#FFE9DCBC",
}

# "system" is light by day and dark by night.
THEMES = ("dark", "light", "sepia", "system", "woodsy")
LOOKS = ("art", "page", "words", "engraving")

# kind: (name in the widget list, description, receiver class)
KINDS = {
    "verse": ("Verse of the day", "A new verse each day", "VerseWidget"),
    "continue": ("Continue reading", "Return to where you left off", "ContinueWidget"),
    "plan": ("Today's reading", "The next day of your reading plan", "PlanWidget"),
    "memory": ("Verse to learn", "A verse you are learning by heart", "MemoryWidget"),
}

# A widget laid out like another: the verse to learn is drawn as a verse.
SHAPE = {"memory": "verse"}

OPEN_FIRST = "Open Branded 4 Life to fill this in"


def write(path, body):
    target = RES / path
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(HEADER + body, encoding="utf-8")


# Colours and drawings


def colours(themes):
    rows = [
        f'    <color name="gw_{theme}_{role}">{value}</color>'
        for theme, roles in themes.items()
        for role, value in roles.items()
    ]
    return "<resources>\n" + "\n".join(rows) + "\n</resources>\n"


def gradient(theme, start, end, radius=24, angle=225, stroke=None):
    line = (
        f'\n    <stroke android:width="1dp" android:color="@color/gw_{theme}_{stroke}" />'
        if stroke
        else ""
    )
    return f"""<shape android:shape="rectangle">
    <corners android:radius="{radius}dp" />
    <gradient
        android:angle="{angle}"
        android:startColor="@color/gw_{theme}_{start}"
        android:endColor="@color/gw_{theme}_{end}" />{line}
</shape>"""


def frame_line(theme, width, radius):
    return f"""<shape android:shape="rectangle">
    <corners android:radius="{radius}dp" />
    <stroke android:width="{width}dp" android:color="@color/gw_{theme}_frame" />
</shape>"""


def layers(*items):
    rows = []
    for inset, shape in items:
        sides = "".join(
            f' android:{side}="{inset}dp"' for side in ("left", "top", "right", "bottom")
        ) if inset else ""
        rows.append(f"    <item{sides}>\n{indent(shape, 8)}\n    </item>")
    return f"<layer-list {ANDROID}>\n" + "\n".join(rows) + "\n</layer-list>\n"


def backgrounds(theme):
    glow = f"""<shape android:shape="rectangle">
    <corners android:radius="24dp" />
    <gradient
        android:type="radial"
        android:centerX="0.5"
        android:centerY="0.0"
        android:gradientRadius="180dp"
        android:startColor="@color/gw_{theme}_glow"
        android:endColor="#00000000" />
</shape>"""
    return {
        "art": layers((0, gradient(theme, "start", "end", stroke="edge"))),
        "page": layers(
            (0, gradient(theme, "start", "end")),
            (9, frame_line(theme, 1.5, 15)),
            (13, frame_line(theme, 0.7, 12)),
        ),
        "words": layers(
            (0, gradient(theme, "stonestart", "stoneend", angle=270)),
            (0, glow),
        ),
        "engraving": layers(
            (0, gradient(theme, "eng_page", "eng_page", stroke="eng_rule")),
        ),
    }


def bar(theme, colour, empty="chip"):
    return f"""<layer-list {ANDROID}>
    <item android:id="@android:id/background">
        <shape>
            <corners android:radius="2dp" />
            <solid android:color="@color/gw_{theme}_{empty}" />
        </shape>
    </item>
    <item android:id="@android:id/progress">
        <clip>
            <shape>
                <corners android:radius="2dp" />
                <solid android:color="@color/gw_{theme}_{colour}" />
            </shape>
        </clip>
    </item>
</layer-list>
"""


def ring(theme):
    def circle(colour, level):
        return f"""<shape
    android:innerRadius="38dp"
    android:shape="ring"
    android:thickness="7dp"
    android:useLevel="{level}">
    <solid android:color="@color/gw_{theme}_{colour}" />
</shape>"""

    return f"""<layer-list {ANDROID}>
    <item android:id="@android:id/background">
{indent(circle("chip", "false"), 8)}
    </item>
    <item android:id="@android:id/progress">
        <rotate
            android:fromDegrees="270"
            android:toDegrees="270">
{indent(circle("accent", "true"), 12)}
        </rotate>
    </item>
</layer-list>
"""


def shape(theme, form, colour, radius=0):
    corners = f'\n    <corners android:radius="{radius}dp" />' if radius else ""
    return f"""<shape {ANDROID} android:shape="{form}">{corners}
    <solid android:color="@color/gw_{theme}_{colour}" />
</shape>
"""


def vector(size, viewport, body):
    return f"""<vector {ANDROID}
    android:width="{size[0]}dp"
    android:height="{size[1]}dp"
    android:viewportWidth="{viewport[0]}"
    android:viewportHeight="{viewport[1]}">
{indent(body, 4)}
</vector>
"""


def path(data, fill=None, stroke=None, width=None):
    rows = [f'android:pathData="{data}"']
    if fill:
        rows.append(f'android:fillColor="{fill}"')
    if stroke:
        rows += [
            f'android:strokeColor="{stroke}"',
            f'android:strokeWidth="{width}"',
            'android:strokeLineCap="round"',
        ]
    return "<path\n    " + "\n    ".join(rows) + " />"


def dot(x, y, r, **paint):
    return path(f"M{x - r},{y}a{r},{r} 0,1 0,{2 * r},0a{r},{r} 0,1 0,-{2 * r},0z", **paint)


def share_icon(theme):
    colour = f"@color/gw_{theme}_text"
    return vector((18, 18), (24, 24), "\n".join([
        path("M8.3,10.7L15.7,6.4M8.3,13.3L15.7,17.6", stroke=colour, width=1.8),
        dot(18, 5, 2.8, fill=colour),
        dot(6, 12, 2.8, fill=colour),
        dot(18, 19, 2.8, fill=colour),
    ]))


def next_icon(theme):
    colour = f"@color/gw_{theme}_text"
    return vector((18, 18), (24, 24), "\n".join([
        path("M20,12a8,8 0,1 1,-2.4,-5.7", stroke=colour, width=2),
        path("M18,2.5V6.7H13.8", stroke=colour, width=2),
    ]))


def corner(theme, flip_x, flip_y):
    colour = f"@color/gw_{theme}_frame"
    body = "\n".join([
        path("M2,26V9Q2,2 9,2H26M7,20Q7,7 20,7M9,9L14,14", stroke=colour, width=1.6),
        dot(15, 15, 2.4, fill=colour),
    ])
    turns = []
    if flip_x:
        turns += ['android:scaleX="-1"', 'android:translateX="28"']
    if flip_y:
        turns += ['android:scaleY="-1"', 'android:translateY="28"']
    if turns:
        body = "<group " + " ".join(turns) + ">\n" + indent(body, 4) + "\n</group>"
    return vector((28, 28), (28, 28), body)


CORNERS = {"tl": (False, False), "tr": (True, False), "bl": (False, True), "br": (True, True)}


def drawings():
    """Drawings that are the same in every theme."""
    write("drawable/gw_ribbon.xml", vector((44, 96), (44, 96), "\n".join([
        path("M0,0H44V96L22,77L0,96Z", fill="#FF8E2218"),
        path("M5,0V84M39,0V84", stroke="#FFE9C06A", width=1),
    ])))
    write("drawable/gw_seal_today.xml", vector((20, 20), (20, 20), "\n".join([
        dot(10, 10, 9, fill="#FFE9C06A"),
        dot(10, 10, 7, fill="#FF9B2418"),
    ])))
    write("drawable/gw_seal_todo.xml", vector((20, 20), (20, 20),
          dot(10, 10, 6, stroke="#FFC99A45", width=1.4)))


# Layouts


def indent(block, by):
    return "\n".join(" " * by + line if line else line for line in block.split("\n"))


def element(tag, attributes, children=()):
    rows = "\n    ".join(f'{name}="{value}"' for name, value in attributes)
    if not children:
        return f"<{tag}\n    {rows} />"
    inside = "\n\n".join(indent(child, 4) for child in children)
    return f"<{tag}\n    {rows}>\n\n{inside}\n</{tag}>"


def attributes(name=None, w="match_parent", h="wrap_content", **more):
    """Android attributes; [more] is written without the android: prefix."""
    rows = []
    if name:
        rows.append(("android:id", f"@+id/{name}"))
    rows.append(("android:layout_width", w))
    rows.append(("android:layout_height", h))
    rows += [(f"android:{key}", value) for key, value in more.items()]
    return rows


def column(*children, name=None, w="match_parent", h="wrap_content", **more):
    return element(
        "LinearLayout", attributes(name, w, h, orientation="vertical", **more), children
    )


def row(*children, name=None, w="match_parent", h="wrap_content", **more):
    return element(
        "LinearLayout", attributes(name, w, h, orientation="horizontal", **more), children
    )


def frame(*children, name=None, w="match_parent", h="match_parent", **more):
    return element("FrameLayout", attributes(name, w, h, **more), children)


class Theme:
    """The parts of a widget layout in one theme.

    [words] are what each element starts with. A [preview] is the picture in
    Android's list of widgets; otherwise buttons stay hidden until the app has
    handed over something for them to act on.
    """

    def __init__(self, theme, words, preview):
        self.theme = theme
        self.words = words
        self.preview = preview

    def colour(self, role):
        return f"@color/gw_{self.theme}_{role}"

    def text(self, name, size, role="text", *, font="regular", lines=1,
             w="match_parent", h="wrap_content", value=None, **more):
        extra = {}
        if font == "original":
            # The phone's serif has Greek and Hebrew; Spectral does not.
            extra["fontFamily"] = "serif"
        else:
            extra["fontFamily"] = f"@font/spectral_{font}"
        extra["ellipsize"] = "end"
        extra["maxLines"] = str(lines)
        extra["textColor"] = self.colour(role) if not role.startswith("#") else role
        extra["textSize"] = f"{size}sp"
        words = value if value is not None else self.words.get(name, "")
        if words:
            extra["text"] = words
        extra.update(more)
        return element("TextView", attributes(name, w, h, **extra))

    def fill(self, name, size, role="text", **more):
        """Text taking whatever height is left."""
        more.setdefault("gravity", "center_vertical")
        return self.text(name, size, role, h="0dp", layout_weight="1", **more)

    def picture(self, drawable, name=None, w="wrap_content", h="wrap_content", **more):
        more.setdefault("importantForAccessibility", "no")
        return element(
            "ImageView", attributes(name, w, h, src=f"@drawable/{drawable}", **more)
        )

    def button(self, name, icon, label, chip=True, **more):
        """A round button; hidden until there is something for it to act on."""
        extra = {
            "contentDescription": f"@string/{label}",
            "importantForAccessibility": "yes",
            "padding": "8dp",
            "scaleType": "fitCenter",
        }
        if chip:
            extra["background"] = f"@drawable/gw_chip_{self.theme}"
        if not self.preview:
            extra["visibility"] = "invisible"
        extra.update(more)
        return self.picture(f"{icon}_{self.theme}", name, "34dp", "34dp", **extra)

    def share(self, **more):
        return self.button("gw_share", "gw_ic_share", "gw_share_label", **more)

    def another(self, **more):
        more.setdefault("layout_marginStart", "8dp")
        return self.button("gw_another", "gw_ic_next", "gw_another_label", **more)

    def mark(self, **more):
        extra = {
            "background": f"@drawable/gw_pill_{self.theme}",
            "paddingLeft": "14dp",
            "paddingRight": "14dp",
            "paddingTop": "6dp",
            "paddingBottom": "6dp",
        }
        if not self.preview:
            extra["visibility"] = "gone"
        extra.update(more)
        return self.text("gw_mark", 13, "on", font="semibold", w="wrap_content",
                         value="@string/gw_mark_read", **extra)

    def progress(self, drawable="gw_bar", **more):
        more.setdefault("layout_marginTop", "6dp")
        rows = [("style", "?android:attr/progressBarStyleHorizontal")]
        rows += attributes(
            "gw_bar", "match_parent", "4dp", max="100", maxHeight="4dp",
            minHeight="4dp", progress=str(self.words.get("percent", 0)),
            progressDrawable=f"@drawable/{drawable}_{self.theme}", **more,
        )
        return element("ProgressBar", rows)

    def ring(self):
        rows = [("style", "?android:attr/progressBarStyleHorizontal")]
        rows += attributes(
            "gw_ring", "92dp", "92dp", indeterminate="false", max="100",
            maxHeight="92dp", minHeight="92dp",
            progress=str(self.words.get("percent", 0)),
            progressDrawable=f"@drawable/gw_ring_{self.theme}",
        )
        return element("ProgressBar", rows)

    def corners(self):
        places = {"tl": "top|left", "tr": "top|right", "bl": "bottom|left", "br": "bottom|right"}
        return [
            self.picture(f"gw_corner_{key}_{self.theme}", w="28dp", h="28dp",
                         layout_gravity=where, layout_margin="5dp")
            for key, where in places.items()
        ]

    # art

    def art_verse(self):
        return [
            self.picture("gw_art_cross", "gw_art", h="match_parent",
                         adjustViewBounds="true", scaleType="fitStart"),
            column(
                self.fill("gw_text", 16, lines=5),
                self.text("gw_original", 12, "muted", font="original", lines=2,
                          layout_marginTop="4dp"),
                row(
                    self.text("gw_ref", 14, "accent", font="semibold", w="0dp",
                              layout_weight="1"),
                    self.share(),
                    self.another(),
                    gravity="center_vertical", layout_marginTop="6dp",
                ),
                name="gw_content", h="match_parent", paddingLeft="144dp",
                paddingTop="14dp", paddingRight="14dp", paddingBottom="12dp",
            ),
        ]

    def art_continue(self):
        return [
            self.picture("gw_art_pages", "gw_art", "match_parent", "match_parent",
                         scaleType="fitEnd"),
            column(
                row(
                    column(
                        self.text("gw_title", 28, font="semibold", lines=2),
                        self.text("gw_detail", 14, "muted", lines=2),
                        w="0dp", layout_weight="1",
                    ),
                    self.text("gw_number", 50, "accent", w="wrap_content",
                              includeFontPadding="false",
                              layout_marginStart="12dp"),
                ),
                self.progress(),
                paddingLeft="18dp", paddingTop="10dp", paddingRight="18dp",
                paddingBottom="10dp",
            ),
        ]

    def art_plan(self):
        return [
            self.picture("gw_art_shoot", "gw_art", h="match_parent",
                         adjustViewBounds="true", layout_gravity="right",
                         scaleType="fitEnd"),
            column(
                self.text("gw_title", 15, font="semibold"),
                self.text("gw_detail", 12, "muted", lines=2),
                self.fill("gw_readings", 26, "accent", lines=2),
                self.progress("gw_grow"),
                self.mark(layout_marginTop="8dp"),
                name="gw_content", h="match_parent", paddingLeft="18dp",
                paddingTop="12dp", paddingRight="104dp", paddingBottom="12dp",
            ),
        ]

    # page

    def page_verse(self):
        initial = {
            "background": "@drawable/gw_initial",
            "gravity": "center",
            "includeFontPadding": "false",
        }
        if not self.preview:
            initial["visibility"] = "gone"
        return [
            *self.corners(),
            column(
                row(
                    self.text("gw_initial", 38, "initial", font="semibold",
                              w="50dp", h="54dp", layout_marginRight="10dp",
                              **initial),
                    self.text("gw_text", 16, w="0dp", h="match_parent",
                              layout_weight="1", lines=5),
                    h="0dp", layout_weight="1",
                ),
                self.text("gw_original", 12, "muted", font="original", lines=2,
                          gravity="center_horizontal", layout_marginTop="4dp"),
                row(
                    self.share(chip=False),
                    self.text("gw_ref", 14, "rubric", font="semibold", w="0dp",
                              layout_weight="1", gravity="center"),
                    self.another(chip=False, layout_marginStart="0dp"),
                    gravity="center_vertical",
                ),
                name="gw_content", h="match_parent", paddingLeft="28dp",
                paddingTop="24dp", paddingRight="26dp", paddingBottom="16dp",
            ),
        ]

    def page_continue(self):
        return [
            *self.corners(),
            self.picture("gw_ribbon", w="44dp", h="96dp", layout_gravity="top|right",
                         layout_marginRight="30dp", scaleType="fitXY"),
            self.text("gw_number", 28, "#FFF7E3B0", font="semibold", w="44dp",
                      h="80dp", gravity="center", layout_gravity="top|right",
                      layout_marginRight="30dp"),
            column(
                self.text("gw_title", 28, font="semibold", lines=2),
                self.text("gw_detail", 14, "muted", lines=2),
                self.text("gw_hint", 13, "rubric", value="@string/gw_continue_reading",
                          layout_marginTop="8dp"),
                name="gw_content", h="match_parent", gravity="center_vertical",
                paddingLeft="28dp",
                paddingTop="16dp", paddingRight="86dp", paddingBottom="16dp",
            ),
        ]

    def page_plan(self):
        seals = [
            self.picture("gw_seal_todo", f"gw_seal{n}", "17dp", "17dp",
                         layout_marginLeft="4dp", layout_marginRight="4dp")
            for n in range(1, 8)
        ]
        return [
            *self.corners(),
            column(
                self.text("gw_title", 13, "muted", gravity="center_horizontal"),
                self.text("gw_readings", 26, font="semibold",
                          gravity="center_horizontal"),
                row(*seals, name="gw_seals", gravity="center",
                    layout_marginTop="6dp"),
                row(
                    self.text("gw_detail", 12, "rubric", w="0dp", layout_weight="1",
                              lines=2, gravity="center"),
                    self.mark(layout_marginStart="8dp"),
                    gravity="center", layout_marginTop="6dp",
                ),
                h="match_parent", gravity="center", paddingLeft="24dp",
                paddingTop="16dp", paddingRight="24dp", paddingBottom="16dp",
            ),
        ]

    # words

    def words_verse(self):
        return [
            column(
                self.text("gw_original", 21, "gold", font="original", lines=2,
                          gravity="center_horizontal"),
                element("ImageView", attributes(
                    "gw_rule", "80dp", "1dp", background=self.colour("frame"),
                    layout_gravity="center_horizontal", layout_marginTop="6dp",
                    importantForAccessibility="no",
                )),
                self.fill("gw_text", 15, lines=4, gravity="center"),
                row(
                    self.text("gw_ref", 14, "accent", font="semibold", w="0dp",
                              layout_weight="1"),
                    self.share(),
                    self.another(),
                    gravity="center_vertical",
                ),
                name="gw_content", h="match_parent", paddingLeft="18dp",
                paddingTop="12dp", paddingRight="14dp", paddingBottom="12dp",
            ),
        ]

    def words_continue(self):
        return [
            column(
                self.text("gw_original", 26, "gold", font="original",
                          gravity="center_horizontal"),
                self.fill("gw_text", 13, "muted", lines=2, gravity="center"),
                row(
                    self.text("gw_title", 22, font="semibold", w="0dp",
                              layout_weight="1"),
                    self.text("gw_detail", 13, "muted", w="wrap_content"),
                    gravity="bottom",
                ),
                self.progress(),
                h="match_parent", paddingLeft="18dp", paddingTop="12dp",
                paddingRight="18dp", paddingBottom="14dp",
            ),
        ]

    def words_plan(self):
        return [
            row(
                frame(
                    self.ring(),
                    column(
                        self.text("gw_number", 22, "accent", font="semibold",
                                  gravity="center_horizontal",
                                  includeFontPadding="false"),
                        self.text("gw_total", 11, "muted",
                                  gravity="center_horizontal"),
                        h="match_parent", gravity="center",
                    ),
                    name="gw_ring_box", w="92dp", h="92dp",
                    layout_marginRight="18dp",
                ),
                column(
                    self.text("gw_title", 13, "muted"),
                    self.text("gw_readings", 24, font="semibold", lines=2),
                    self.mark(layout_marginTop="8dp"),
                    w="0dp", layout_weight="1",
                ),
                h="match_parent", gravity="center_vertical", paddingLeft="18dp",
                paddingTop="10dp", paddingRight="14dp", paddingBottom="10dp",
            ),
        ]

    # engraving

    def engraved(self, kind):
        """The picture down the right side, fading out towards the words."""
        return self.picture(f"gw_engraving_{kind}", "gw_art", h="match_parent",
                            adjustViewBounds="true", layout_gravity="right",
                            scaleType="fitEnd")

    def pill(self):
        """The shape of a gold button in the engraving look."""
        return {
            "background": f"@drawable/gw_eng_pill_{self.theme}",
            "textColor": self.colour("eng_on"),
        }

    def engraving_words(self, *children, **more):
        """The column of words, clear of the picture's brighter side."""
        more.setdefault("paddingRight", "106dp")
        return column(*children, name="gw_content", h="match_parent",
                      paddingLeft="18dp", paddingTop="12dp",
                      paddingBottom="12dp", **more)

    def engraving_verse(self):
        glass = {"chip": False, "background": f"@drawable/gw_eng_glass_{self.theme}"}
        return [
            self.engraved("verse"),
            self.engraving_words(
                self.text("gw_ref", 15, "eng_accent", font="semibold"),
                self.fill("gw_text", 16, "eng_text", lines=5),
                self.text("gw_original", 12, "eng_muted", font="original", lines=2,
                          layout_marginTop="4dp"),
            ),
            row(
                self.share(**glass),
                self.another(**glass),
                w="wrap_content", layout_gravity="bottom|right",
                layout_margin="10dp",
            ),
        ]

    def engraving_continue(self):
        resume = dict(self.pill(), paddingLeft="14dp", paddingRight="14dp",
                      paddingTop="6dp", paddingBottom="6dp",
                      layout_marginTop="10dp")
        if not self.preview:
            resume["visibility"] = "gone"
        return [
            self.engraved("continue"),
            self.engraving_words(
                self.text("gw_title", 28, "eng_text", font="semibold", lines=2),
                self.text("gw_detail", 13, "eng_muted", lines=2),
                self.progress("gw_eng_bar", layout_marginTop="8dp"),
                self.text("gw_hint", 13, font="semibold", w="wrap_content",
                          value="@string/gw_continue_reading", **resume),
                gravity="center_vertical",
            ),
        ]

    def engraving_plan(self):
        return [
            self.engraved("plan"),
            self.engraving_words(
                self.text("gw_title", 13, "eng_muted"),
                self.text("gw_readings", 26, "eng_text", font="semibold", lines=2),
                self.text("gw_detail", 12, "eng_muted", lines=2),
                self.progress("gw_eng_bar"),
                self.mark(layout_marginTop="8dp", **self.pill()),
                gravity="center_vertical",
            ),
        ]


def layout(theme, look, kind, words, preview=False):
    parts = Theme(theme, words, preview)
    children = getattr(parts, f"{look}_{SHAPE.get(kind, kind)}")()
    rows = "\n\n".join(indent(child, 4) for child in children)
    return f"""<FrameLayout {ANDROID}
    android:id="@android:id/background"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:background="@drawable/gw_bg_{look}_{theme}">

{rows}
</FrameLayout>
"""


def info(kind):
    return f"""<appwidget-provider {ANDROID}
    android:description="@string/gw_{kind}_description"
    android:initialLayout="@layout/gw_{kind}_art_dark"
    android:minHeight="110dp"
    android:minResizeHeight="110dp"
    android:minResizeWidth="180dp"
    android:minWidth="250dp"
    android:previewLayout="@layout/gw_{kind}_preview"
    android:resizeMode="horizontal|vertical"
    android:targetCellHeight="2"
    android:targetCellWidth="4"
    android:updatePeriodMillis="14400000"
    android:widgetCategory="home_screen" />
"""


def sample_words():
    """Real text for the pictures in Android's list of widgets."""
    with tempfile.TemporaryDirectory() as folder:
        file = Path(folder) / "bible.db"
        file.write_bytes(gzip.decompress((ROOT / "assets/bible.db.gz").read_bytes()))
        database = sqlite3.connect(file)
        found = database.execute(
            "SELECT english, original FROM verse JOIN book ON book.id = verse.book "
            "WHERE book.name = ? AND chapter = ? AND label = ?",
            ("Psalms", 119, "105"),
        ).fetchone()
        database.close()
    return found


def string(value):
    """Android reads quotes and apostrophes in strings as its own marks."""
    return escape(value).replace("'", "\\'").replace('"', '\\"')


# What shows before the app has handed anything over, by element.
EMPTY = {
    "verse": {"gw_text": "@string/gw_open_first"},
    "continue": {"gw_title": "Branded 4 Life", "gw_detail": "@string/gw_open_first"},
    "plan": {"gw_title": "Branded 4 Life", "gw_detail": "@string/gw_open_first",
             "gw_readings": ""},
    "memory": {"gw_text": "@string/gw_open_first"},
}


def empty(look, kind):
    words = dict(EMPTY[kind])
    if look == "words" and kind == "continue":
        # Its detail sits beside the title, with no room for a sentence.
        words = {"gw_title": "Branded 4 Life", "gw_text": "@string/gw_open_first"}
    if look == "words" and kind == "plan":
        words = {"gw_title": "@string/gw_open_first", "gw_readings": "Branded 4 Life"}
    return words


SAMPLE = {
    "verse": {"gw_text": "@string/gw_sample_verse", "gw_ref": "Psalm 119:105",
              "gw_original": "@string/gw_sample_original"},
    "memory": {"gw_text": "@string/gw_sample_verse", "gw_ref": "Psalm 119:105  \u00b7  due today",
               "gw_original": "@string/gw_sample_original"},
    "continue": {"gw_title": "John", "gw_detail": "Chapter 3 of 21",
                 "gw_number": "3", "percent": 14},
    "plan": {"gw_title": "John in 21 days", "gw_detail": "Day 3 of 21",
             "gw_readings": "John 3", "percent": 10},
}


def kotlin_layouts():
    rows = "".join(
        f'        "{kind}_{look}_{theme}" -> R.layout.gw_{kind}_{look}_{theme}\n'
        for kind in KINDS
        for look in LOOKS
        for theme in THEMES
    )
    KOTLIN.write_text(f"""// Written by tool/make_widgets.py
package io.github.ghostkrampus.gecko_bible

/** Each widget layout by name, spelled out so that the build keeps them all. */
internal fun widgetLayout(kind: String, look: String, theme: String): Int =
    when ("${{kind}}_${{look}}_$theme") {{
{rows}        else -> when (kind) {{
            "continue" -> R.layout.gw_continue_art_dark
            "plan" -> R.layout.gw_plan_art_dark
            else -> R.layout.gw_verse_art_dark
        }}
    }}
""", encoding="utf-8")


def resources():
    # Start clean, so that nothing from an earlier design is left behind.
    for folder in ("layout", "xml"):
        shutil.rmtree(RES / folder, ignore_errors=True)
    for old in (RES / "drawable").glob("gw_*.xml"):
        old.unlink()

    day = {"dark": DARK, "light": LIGHT, "sepia": SEPIA, "system": LIGHT, "woodsy": WOODSY}
    write("values/gw_colors.xml", colours(day))
    write("values-night/gw_colors.xml", colours({"system": DARK}))

    verse, original = sample_words()
    strings = {
        "gw_no_plan": "No reading plan yet",
        "gw_no_plan_detail": "Tap to choose one",
        "gw_open_first": OPEN_FIRST,
        "gw_continue_reading": "Continue reading",
        "gw_mark_read": "✓  Mark read",
        "gw_share_label": "Share this verse",
        "gw_another_label": "Show another verse",
        "gw_finished": "Finished",
        "gw_finished_detail": "Every day is ticked",
        "gw_more": "Open the app to go on",
        "gw_sample_verse": verse,
        "gw_sample_original": original,
    }
    for kind, (name, description, _) in KINDS.items():
        strings[f"gw_{kind}_name"] = name
        strings[f"gw_{kind}_description"] = description
    rows = "\n".join(
        f'    <string name="{key}">{string(value)}</string>'
        for key, value in strings.items()
    )
    write("values/gw_strings.xml", f"<resources>\n{rows}\n</resources>\n")

    drawings()
    for theme in THEMES:
        for look, body in backgrounds(theme).items():
            write(f"drawable/gw_bg_{look}_{theme}.xml", body)
        write(f"drawable/gw_bar_{theme}.xml", bar(theme, "accent"))
        write(f"drawable/gw_grow_{theme}.xml", bar(theme, "grow"))
        write(f"drawable/gw_ring_{theme}.xml", ring(theme))
        write(f"drawable/gw_chip_{theme}.xml", shape(theme, "oval", "chip"))
        write(f"drawable/gw_pill_{theme}.xml", shape(theme, "rectangle", "accent", 16))
        write(f"drawable/gw_eng_bar_{theme}.xml", bar(theme, "eng_accent", "eng_rule"))
        write(f"drawable/gw_eng_pill_{theme}.xml",
              shape(theme, "rectangle", "eng_accent", 16))
        write(f"drawable/gw_eng_glass_{theme}.xml", shape(theme, "oval", "eng_glass"))
        write(f"drawable/gw_ic_share_{theme}.xml", share_icon(theme))
        write(f"drawable/gw_ic_next_{theme}.xml", next_icon(theme))
        for key, (flip_x, flip_y) in CORNERS.items():
            write(f"drawable/gw_corner_{key}_{theme}.xml", corner(theme, flip_x, flip_y))
        for look in LOOKS:
            for kind in KINDS:
                write(f"layout/gw_{kind}_{look}_{theme}.xml",
                      layout(theme, look, kind, empty(look, kind)))
    for kind in KINDS:
        write(f"layout/gw_{kind}_preview.xml", layout("dark", "art", kind, SAMPLE[kind], preview=True))
        write(f"xml/gw_{kind}_info.xml", info(kind))

    (RES / "font").mkdir(exist_ok=True)
    for weight in ("Regular", "SemiBold"):
        shutil.copyfile(
            ROOT / f"assets/fonts/Spectral-{weight}.ttf",
            RES / f"font/spectral_{weight.lower()}.ttf",
        )
    kotlin_layouts()


def receiver(kind, name):
    actions = ["android.appwidget.action.APPWIDGET_UPDATE"]
    if kind in ("verse", "memory"):
        # A changed clock can change which day's verse is due.
        actions += ["android.intent.action.TIME_SET",
                    "android.intent.action.TIMEZONE_CHANGED"]
    rows = "".join(f'\n                <action android:name="{a}"/>' for a in actions)
    return f"""        <receiver android:name=".{name}" android:exported="false" android:label="@string/gw_{kind}_name">
            <intent-filter>{rows}
            </intent-filter>
            <meta-data android:name="android.appwidget.provider" android:resource="@xml/gw_{kind}_info"/>
        </receiver>
"""


def manifest(file):
    file = Path(file)
    text_ = file.read_text(encoding="utf-8")
    if ".VerseWidget" in text_:
        return
    if text_.count("</application>") != 1:
        sys.exit(f"{file}: expected one </application>")
    added = "".join(receiver(kind, name) for kind, (_, _, name) in KINDS.items())
    file.write_text(
        text_.replace("</application>", added + "    </application>"),
        encoding="utf-8",
    )


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "manifest":
        manifest(sys.argv[2])
    elif len(sys.argv) == 1:
        resources()
    else:
        sys.exit(__doc__)
