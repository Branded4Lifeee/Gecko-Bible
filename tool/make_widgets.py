#!/usr/bin/env python3
"""Home screen widget resources, in the app's own colours and fonts.

    python3 tool/make_widgets.py                  # rewrites android_res/
    python3 tool/make_widgets.py manifest <path>  # adds the receivers (CI)

The colours mirror lib/theme.dart; test/home_widgets_test.dart fails if they
drift apart. The Kotlin that fills the layouts is android_kotlin/Widgets.kt.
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
ANDROID = 'xmlns:android="http://schemas.android.com/apk/res/android"'
HEADER = '<?xml version="1.0" encoding="utf-8"?>\n<!-- Written by tool/make_widgets.py -->\n'

DARK = {
    "start": "#FF1E2D60",
    "end": "#FF15214A",
    "edge": "#59E2B65C",
    "text": "#FFF4F0E4",
    "muted": "#FFB3BCD9",
    "accent": "#FFE2B65C",
    "track": "#FF33447D",
}
LIGHT = {
    "start": "#FFDDE1F9",
    "end": "#FFF4F3FA",
    "edge": "#594B5C92",
    "text": "#FF1A1B21",
    "muted": "#FF45464F",
    "accent": "#FF4B5C92",
    "track": "#FFC5C6D0",
}
SEPIA = {**LIGHT, "start": "#FFF4ECD8", "end": "#FFF4ECD8"}

# "system" is light by day and dark by night.
THEMES = ("dark", "light", "sepia", "system")

# kind: (name in the widget list, description, label on the widget)
KINDS = {
    "verse": ("Verse of the day", "A new verse each day", "VERSE OF THE DAY"),
    "continue": ("Continue reading", "Return to where you left off", "CONTINUE READING"),
    "plan": ("Today's reading", "The next day of your reading plan", "TODAY'S READING"),
}

OPEN_FIRST = "Open Gecko Bible to fill this in"


def write(path, body):
    target = RES / path
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(HEADER + body, encoding="utf-8")


def colours(themes):
    rows = [
        f'    <color name="gw_{theme}_{role}">{value}</color>'
        for theme, roles in themes.items()
        for role, value in roles.items()
    ]
    return "<resources>\n" + "\n".join(rows) + "\n</resources>\n"


def background(theme):
    return f"""<shape {ANDROID} android:shape="rectangle">
    <corners android:radius="24dp" />
    <gradient
        android:angle="225"
        android:startColor="@color/gw_{theme}_start"
        android:endColor="@color/gw_{theme}_end" />
    <stroke
        android:width="1dp"
        android:color="@color/gw_{theme}_edge" />
</shape>
"""


def bar(theme):
    return f"""<layer-list {ANDROID}>
    <item android:id="@android:id/background">
        <shape>
            <corners android:radius="2dp" />
            <solid android:color="@color/gw_{theme}_track" />
        </shape>
    </item>
    <item android:id="@android:id/progress">
        <clip>
            <shape>
                <corners android:radius="2dp" />
                <solid android:color="@color/gw_{theme}_accent" />
            </shape>
        </clip>
    </item>
</layer-list>
"""


def text(theme, name, size, role, value="", bold=False, serif=True, extra=()):
    """A TextView; [name] gives it an id the Kotlin can fill."""
    lines = []
    if name:
        lines.append(f'android:id="@+id/{name}"')
    if not any(item.startswith("android:layout_width") for item in extra):
        lines.append('android:layout_width="match_parent"')
    if not any(item.startswith("android:layout_height") for item in extra):
        lines.append('android:layout_height="wrap_content"')
    if serif:
        font = "spectral_semibold" if bold else "spectral_regular"
        lines.append(f'android:fontFamily="@font/{font}"')
    elif bold:
        lines.append('android:textStyle="bold"')
    lines += [
        'android:ellipsize="end"',
        f'android:textColor="@color/gw_{theme}_{role}"',
        f'android:textSize="{size}sp"',
    ]
    if value:
        lines.append(f'android:text="{value}"')
    lines += extra
    return "<TextView\n    " + "\n    ".join(lines) + " />"


def progress(theme, percent):
    return f"""<ProgressBar
    android:id="@+id/gw_bar"
    style="?android:attr/progressBarStyleHorizontal"
    android:layout_width="match_parent"
    android:layout_height="4dp"
    android:layout_marginTop="6dp"
    android:max="100"
    android:maxHeight="4dp"
    android:minHeight="4dp"
    android:progress="{percent}"
    android:progressDrawable="@drawable/gw_bar_{theme}" />"""


def label(theme, kind):
    return text(
        theme,
        None,
        11,
        "accent",
        f"@string/gw_{kind}_label",
        bold=True,
        serif=False,
        extra=['android:letterSpacing="0.14"', 'android:maxLines="1"'],
    )


ONE = 'android:maxLines="1"'
FILL = ['android:layout_height="0dp"', 'android:layout_weight="1"']


def parts(theme, kind, shown):
    """The rows of one widget. [shown] holds the words it starts with."""
    if kind == "verse":
        return [
            label(theme, kind),
            text(theme, "gw_text", 16, "text", shown["text"], extra=FILL + [
                'android:gravity="center_vertical"',
                'android:maxLines="5"',
            ]),
            text(theme, "gw_ref", 13, "muted", shown["ref"], bold=True, extra=[
                'android:gravity="end"',
                ONE,
            ]),
        ]
    if kind == "continue":
        names = "\n".join([
            text(theme, "gw_title", 22, "text", shown["title"], bold=True, extra=[ONE]),
            text(theme, "gw_detail", 13, "muted", shown["detail"], extra=[ONE]),
        ])
        number = text(theme, "gw_number", 40, "accent", shown["number"], extra=[
            'android:layout_width="wrap_content"',
            'android:layout_marginStart="12dp"',
            'android:includeFontPadding="false"',
            ONE,
        ])
        head = f"""<LinearLayout
    android:layout_width="match_parent"
    android:layout_height="wrap_content"
    android:orientation="horizontal">

    <LinearLayout
        android:layout_width="0dp"
        android:layout_height="wrap_content"
        android:layout_weight="1"
        android:orientation="vertical">

{indent(names, 8)}
    </LinearLayout>

{indent(number, 4)}
</LinearLayout>"""
        return [
            label(theme, kind),
            head,
            text(theme, "gw_text", 14, "text", shown["text"], extra=FILL + [
                'android:layout_marginTop="4dp"',
                'android:maxLines="2"',
            ]),
            progress(theme, shown["percent"]),
        ]
    return [
        label(theme, kind),
        text(theme, "gw_title", 15, "text", shown["title"], bold=True, extra=[ONE]),
        text(theme, "gw_detail", 12, "muted", shown["detail"], extra=[ONE]),
        text(theme, "gw_readings", 19, "accent", shown["readings"], extra=FILL + [
            'android:gravity="center_vertical"',
            'android:maxLines="2"',
        ]),
        progress(theme, shown["percent"]),
    ]


def indent(block, by):
    return "\n".join(" " * by + line if line else line for line in block.split("\n"))


def layout(theme, kind, shown):
    rows = "\n\n".join(indent(row, 4) for row in parts(theme, kind, shown))
    return f"""<LinearLayout {ANDROID}
    android:id="@android:id/background"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:background="@drawable/gw_bg_{theme}"
    android:orientation="vertical"
    android:paddingBottom="14dp"
    android:paddingLeft="18dp"
    android:paddingRight="18dp"
    android:paddingTop="14dp">

{rows}
</LinearLayout>
"""


def info(kind):
    return f"""<appwidget-provider {ANDROID}
    android:description="@string/gw_{kind}_description"
    android:initialLayout="@layout/gw_{kind}_dark"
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


def sample_verses():
    """Real text for the pictures in Android's list of widgets."""
    with tempfile.TemporaryDirectory() as folder:
        path = Path(folder) / "bible.db"
        path.write_bytes(gzip.decompress((ROOT / "assets/bible.db.gz").read_bytes()))
        database = sqlite3.connect(path)
        found = [
            database.execute(
                "SELECT english FROM verse JOIN book ON book.id = verse.book "
                "WHERE book.name = ? AND chapter = ? AND label = ?",
                where,
            ).fetchone()[0]
            for where in (("Psalms", 119, "105"), ("John", 3, "1"))
        ]
        database.close()
    return found


def string(value):
    """Android reads quotes and apostrophes in strings as its own marks."""
    return escape(value).replace("'", "\\'").replace('"', '\\"')


def resources():
    day = {"dark": DARK, "light": LIGHT, "sepia": SEPIA, "system": LIGHT}
    write("values/gw_colors.xml", colours(day))
    write("values-night/gw_colors.xml", colours({"system": DARK}))

    lamp, opening = sample_verses()
    strings = {
        "gw_no_plan": "No reading plan yet",
        "gw_no_plan_detail": "Tap to choose one",
        "gw_open_first": OPEN_FIRST,
        "gw_sample_verse": lamp,
        "gw_sample_opening": opening,
    }
    for kind, (name, description, heading) in KINDS.items():
        strings[f"gw_{kind}_name"] = name
        strings[f"gw_{kind}_description"] = description
        strings[f"gw_{kind}_label"] = heading
    rows = "\n".join(
        f'    <string name="{key}">{string(value)}</string>'
        for key, value in strings.items()
    )
    write("values/gw_strings.xml", f"<resources>\n{rows}\n</resources>\n")

    # What shows before the app has handed anything over.
    empty = {
        "verse": {"text": "@string/gw_open_first", "ref": ""},
        "continue": {"title": "Gecko Bible", "detail": "@string/gw_open_first",
                     "number": "", "text": "", "percent": 0},
        "plan": {"title": "Gecko Bible", "detail": "@string/gw_open_first",
                 "readings": "", "percent": 0},
    }
    sample = {
        "verse": {"text": "@string/gw_sample_verse", "ref": "Psalm 119:105"},
        "continue": {"title": "John", "detail": "Chapter 3 of 21", "number": "3",
                     "text": "@string/gw_sample_opening", "percent": 14},
        "plan": {"title": "Start here: John in 21 days", "detail": "Day 3 of 21",
                 "readings": "John 3", "percent": 10},
    }
    for theme in THEMES:
        write(f"drawable/gw_bg_{theme}.xml", background(theme))
        write(f"drawable/gw_bar_{theme}.xml", bar(theme))
        for kind in KINDS:
            write(f"layout/gw_{kind}_{theme}.xml", layout(theme, kind, empty[kind]))
    for kind in KINDS:
        write(f"layout/gw_{kind}_preview.xml", layout("dark", kind, sample[kind]))
        write(f"xml/gw_{kind}_info.xml", info(kind))

    (RES / "font").mkdir(exist_ok=True)
    for weight in ("Regular", "SemiBold"):
        shutil.copyfile(
            ROOT / f"assets/fonts/Spectral-{weight}.ttf",
            RES / f"font/spectral_{weight.lower()}.ttf",
        )


def receiver(kind, name):
    actions = ["android.appwidget.action.APPWIDGET_UPDATE"]
    if kind == "verse":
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


def manifest(path):
    path = Path(path)
    text_ = path.read_text(encoding="utf-8")
    if ".VerseWidget" in text_:
        return
    if text_.count("</application>") != 1:
        sys.exit(f"{path}: expected one </application>")
    added = "".join(
        receiver(kind, name)
        for kind, name in (("verse", "VerseWidget"),
                           ("continue", "ContinueWidget"),
                           ("plan", "PlanWidget"))
    )
    path.write_text(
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
