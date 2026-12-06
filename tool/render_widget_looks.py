#!/usr/bin/env python3
"""Draws the widget layouts in a browser, close to how Android lays them out.

    python3 tool/render_widget_looks.py   # rewrites assets/widget_looks/

These are the pictures on the app's "Home screen widgets" page. It reads the layout,
drawable and colour files written by tool/make_widgets.py and fills them the
way android_kotlin/Widgets.kt does, so run it again after changing a layout.
Needs Playwright and Pillow. The results are committed, so builds do not run it.
"""

import html
import re
import tempfile
from pathlib import Path
from xml.dom import minidom

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "android_res"
OUT = ROOT / "assets/widget_looks"
KINDS = ("verse", "continue", "plan")
LOOKS = ("art", "page", "words", "engraving")

SAMPLE = {
    "ref": "Psalm 119:105",
    "text": "Your word is a lamp to my feet and a light to my path.",
    "original": "נֵר־לְרַגְלִ֥י דְבָרֶ֑ךָ וְ֝א֗וֹר לִנְתִיבָתִֽי׃",
    "resume": {
        "title": "John", "number": "3", "detail": "Chapter 3 of 21",
        "short": "John 3", "of": "of 21 chapters", "original": "Ἦν δὲ ἄνθρωπος",
        "text": "Now there was a man of the Pharisees named Nicodemus, "
                "a leader of the Jews.",
        "percent": 14,
    },
    "plan": {
        "title": "John in 21 days", "readings": "John 3",
        "detail": "Day 3 of 21, about 4 minutes", "seals": "ddtoooo",
        "day": 3, "total": 21, "percent": 9,
    },
}


def values(file, tag):
    return dict(re.findall(
        rf'<{tag} name="(\w+)">([^<]*)<', (RES / file).read_text(encoding="utf-8")))


COLOURS = values("values/gw_colors.xml", "color")
STRINGS = {k: v.replace("\\'", "'") for k, v in values(
    "values/gw_strings.xml", "string").items()}


def colour(value):
    if value.startswith("@color/"):
        value = COLOURS[value[7:]]
    h = value[1:]
    if len(h) == 6:
        h = "FF" + h
    a, r, g, b = (int(h[i:i + 2], 16) for i in (0, 2, 4, 6))
    return f"rgba({r},{g},{b},{a / 255:.3f})"


def get(node, name, default=None):
    return node.getAttribute("android:" + name) or default


def number(value):
    return float(re.match(r"-?[\d.]+", value)[0])


def children(node):
    return [c for c in node.childNodes if c.nodeType == 1]


# Drawables


def shape_css(node):
    css = []
    if node.getAttribute("android:shape") == "oval":
        css.append("border-radius:50%")
    for child in children(node):
        if child.tagName == "corners":
            css.append(f"border-radius:{number(get(child, 'radius'))}px")
        if child.tagName == "solid":
            css.append(f"background:{colour(get(child, 'color'))}")
        if child.tagName == "stroke":
            css.append(
                f"border:{number(get(child, 'width'))}px solid "
                f"{colour(get(child, 'color'))}")
        if child.tagName == "gradient":
            start, end = colour(get(child, "startColor")), get(child, "endColor")
            end = colour(end)
            if get(child, "type") == "radial":
                radius = number(get(child, "gradientRadius"))
                css.append(
                    f"background:radial-gradient(circle {radius}px at 50% 0,"
                    f"{start},{end})")
            else:
                angle = float(get(child, "angle", "0"))
                # Android counts from left to right, turning anticlockwise.
                css.append(
                    f"background:linear-gradient({90 - angle}deg,{start},{end})")
    return ";".join(css)


def vector_svg(node, width, height):
    def draw(element):
        if element.tagName == "group":
            tx = float(get(element, "translateX", "0"))
            ty = float(get(element, "translateY", "0"))
            sx = float(get(element, "scaleX", "1"))
            sy = float(get(element, "scaleY", "1"))
            inside = "".join(draw(c) for c in children(element))
            return f'<g transform="translate({tx} {ty}) scale({sx} {sy})">{inside}</g>'
        fill = get(element, "fillColor")
        stroke = get(element, "strokeColor")
        return (
            f'<path d="{get(element, "pathData")}" '
            f'fill="{colour(fill) if fill else "none"}" '
            f'stroke="{colour(stroke) if stroke else "none"}" '
            f'stroke-width="{get(element, "strokeWidth", "0")}" '
            'stroke-linecap="round"/>')

    box = f'0 0 {get(node, "viewportWidth")} {get(node, "viewportHeight")}'
    body = "".join(draw(c) for c in children(node))
    return (f'<svg viewBox="{box}" width="{width}" height="{height}" '
            f'preserveAspectRatio="none" style="display:block">{body}</svg>')


def drawable(name):
    """The file for a drawable, as (kind, what it holds)."""
    bitmap = RES / f"drawable-nodpi/{name}.webp"
    if bitmap.exists():
        return "bitmap", bitmap.as_uri()
    node = minidom.parse(str(RES / f"drawable/{name}.xml")).documentElement
    return node.tagName, node


def background(reference):
    """Boxes to put behind an element's content."""
    if reference.startswith(("@color/", "#")):
        return f'<div style="position:absolute;inset:0;background:{colour(reference)}"></div>'
    kind, held = drawable(reference.split("/")[1])
    if kind == "bitmap":
        return (f'<div style="position:absolute;inset:0;'
                f'background:url(\'{held}\') center/100% 100%"></div>')
    if kind == "shape":
        return f'<div style="position:absolute;inset:0;box-sizing:border-box;{shape_css(held)}"></div>'
    boxes = ""
    for item in children(held):
        inset = number(get(item, "left", "0"))
        shape = children(item)[0]
        boxes += (f'<div style="position:absolute;inset:{inset}px;'
                  f'box-sizing:border-box;{shape_css(shape)}"></div>')
    return boxes


# Layouts


def side(node, what, edge):
    value = get(node, f"{what}{edge}") or get(node, what)
    return number(value) if value else 0


def box_css(node, fill):
    padding = fill.get("padding") or [
        side(node, "padding", e) for e in ("Top", "Right", "Bottom", "Left")]
    return f"box-sizing:border-box;padding:{' '.join(f'{p}px' for p in padding)}"


def margins(node):
    sides = []
    for edge in ("Top", "Right", "Bottom", "Left"):
        value = get(node, f"layout_margin{edge}") or get(node, "layout_margin")
        if not value and edge == "Left":
            value = get(node, "layout_marginStart")
        sides.append(number(value) if value else 0)
    return sides


def render(node, fills, parent):
    """[parent] is "column", "row" or "frame"."""
    ident = (get(node, "id") or "").split("/")[-1]
    fill = fills.get(ident, {})
    if fill.get("gone") or (get(node, "visibility") == "gone" and not fill.get("show")):
        return ""
    width, height = get(node, "layout_width"), get(node, "layout_height")
    weight = get(node, "layout_weight")
    top, right, bottom, left = margins(node)
    outer = []
    if get(node, "visibility") == "invisible" and not fill.get("show"):
        outer.append("visibility:hidden")
    if parent == "frame":
        gravity = get(node, "layout_gravity", "")
        outer.append("position:absolute")
        outer.append(f"right:{right}px" if "right" in gravity else f"left:{left}px")
        outer.append(f"bottom:{bottom}px" if "bottom" in gravity else f"top:{top}px")
        if width == "match_parent":
            outer.append(f"left:{left}px;right:{right}px")
        if height == "match_parent":
            outer.append(f"top:{top}px;bottom:{bottom}px")
    else:
        outer.append("position:relative")
        outer.append(f"margin:{top}px {right}px {bottom}px {left}px")
        outer.append("flex:1 1 0;min-width:0;min-height:0" if weight else "flex:0 0 auto")
        if (width == "match_parent" and parent == "column") or (
                height == "match_parent" and parent == "row"):
            outer.append("align-self:stretch")
        if get(node, "layout_gravity") == "center_horizontal":
            outer.append("align-self:center")
    for value, name in ((width, "width"), (height, "height")):
        if value not in ("match_parent", "wrap_content", "0dp"):
            outer.append(f"{name}:{number(value)}px")

    back = get(node, "background")
    behind = background(back) if back else ""
    tag = node.tagName
    inner = ""
    style = box_css(node, fill)

    if tag in ("LinearLayout", "FrameLayout"):
        if tag == "FrameLayout":
            kids = "".join(render(c, fills, "frame") for c in children(node))
            inner = f'<div style="position:relative;width:100%;height:100%">{kids}</div>'
        else:
            across = get(node, "orientation") != "horizontal"
            gravity = get(node, "gravity", "")
            flex = [f"display:flex;flex-direction:{'column' if across else 'row'}",
                    "width:100%;height:100%"]
            centred = gravity == "center"
            main = "center" if centred or gravity == ("center_vertical" if across else "center_horizontal") else "flex-start"
            cross = "flex-start"
            if centred or gravity == ("center_horizontal" if across else "center_vertical"):
                cross = "center"
            if gravity == "bottom":
                cross = "flex-end"
            flex += [f"justify-content:{main}", f"align-items:{cross}", style]
            kids = "".join(
                render(c, fills, "column" if across else "row") for c in children(node))
            inner = f'<div style="{";".join(flex)}">{kids}</div>'
    elif tag == "TextView":
        text = fill.get("text", get(node, "text", ""))
        if text.startswith("@string/"):
            text = STRINGS[text[8:]]
        size = fill.get("size", number(get(node, "textSize")))
        family = get(node, "fontFamily", "")
        font = {"@font/spectral_regular": "SR", "@font/spectral_semibold": "SB",
                "serif": "Original"}[family]
        lines = fill.get("lines", int(get(node, "maxLines", "1")))
        tight = get(node, "includeFontPadding") == "false"
        leading = 1.15 if tight else 1.45 if font == "Original" else 1.52
        gravity = get(node, "gravity", "")
        align = "center" if gravity in ("center", "center_horizontal") else "left"
        down = "center" if gravity in ("center", "center_vertical") else (
            "flex-end" if gravity == "bottom" else "flex-start")
        css = (f"font-family:{font};font-size:{size}px;line-height:{leading};"
               f"color:{colour(get(node, 'textColor'))};text-align:{align}")
        inner = (
            f'<div style="position:relative;display:flex;flex-direction:column;'
            f'justify-content:{down};height:100%;overflow:hidden;{style};{css}">'
            f'<div dir="auto" style="display:-webkit-box;-webkit-box-orient:vertical;'
            f'-webkit-line-clamp:{lines};overflow:hidden;flex:0 0 auto">'
            f"{html.escape(text)}</div></div>")
    elif tag == "ProgressBar":
        value = fill.get("progress", int(get(node, "progress", "0")))
        picture = get(node, "progressDrawable").split("/")[1]
        theme = picture.rsplit("_", 1)[1]
        chip = colour(f"@color/gw_{theme}_chip")
        if picture.startswith("gw_ring"):
            around = 2 * 3.14159 * 41.5
            accent = colour(f"@color/gw_{theme}_accent")
            inner = (
                '<svg width="92" height="92" viewBox="0 0 92 92">'
                f'<circle cx="46" cy="46" r="41.5" fill="none" stroke="{chip}" stroke-width="7"/>'
                f'<circle cx="46" cy="46" r="41.5" fill="none" stroke="{accent}" stroke-width="7" '
                f'stroke-dasharray="{around * value / 100} {around}" transform="rotate(-90 46 46)"/></svg>')
        else:
            role = "grow" if picture.startswith("gw_grow") else "accent"
            if picture.startswith("gw_eng_"):
                chip, role = colour(f"@color/gw_{theme}_eng_rule"), "eng_accent"
            inner = (
                f'<div style="height:4px;border-radius:2px;background:{chip};overflow:hidden">'
                f'<div style="height:4px;width:{value}%;background:{colour(f"@color/gw_{theme}_{role}")}"></div></div>')
    elif tag == "ImageView":
        source = fill.get("src", get(node, "src", ""))
        if source:
            kind, held = drawable(source.split("/")[1])
            padding = [side(node, "padding", e) for e in ("Top", "Right", "Bottom", "Left")]
            scale = get(node, "scaleType", "fitCenter")
            place = {"fitStart": "left top", "fitEnd": "right bottom"}.get(scale, "center")
            fit = "fill" if scale == "fitXY" else "contain"
            alpha = fill.get("alpha", 255) / 255
            if kind == "bitmap":
                if get(node, "adjustViewBounds") == "true" and height == "match_parent":
                    inner = (f'<img src="{held}" style="display:block;height:100%;'
                             f'width:auto;opacity:{alpha}">')
                elif width in ("match_parent",) or width.endswith("dp"):
                    inner = (f'<img src="{held}" style="display:block;width:100%;height:100%;'
                             f'object-fit:{fit};object-position:{place};opacity:{alpha}">')
                else:
                    inner = f'<img src="{held}" style="display:block">'
            else:
                w = (number(width) if width.endswith("dp") else number(get(held, "width"))) - padding[1] - padding[3]
                h = (number(height) if height.endswith("dp") else number(get(held, "height"))) - padding[0] - padding[2]
                inner = (f'<div style="position:relative;box-sizing:border-box;'
                         f'padding:{" ".join(f"{p}px" for p in padding)}">'
                         f"{vector_svg(held, w, h)}</div>")
    stretch = "display:flex;flex-direction:column" if tag != "ImageView" else ""
    return f'<div style="{";".join(outer)};{stretch}">{behind}{inner}</div>'


def lines_for(height, taken, line):
    return int((height - taken) / line)


def clamp(value, low, high):
    return max(low, min(high, value))


def beside_engraving(out, width, height, bottom=12):
    if width >= 240:
        right = clamp(int(height * 0.62), 96, width * 42 // 100)
    else:
        right, out["gw_art"] = 18, {"gone": True}
    out["gw_content"] = {"padding": [12, right, bottom, 18]}


def fills(look, kind, theme, width, height, sample=SAMPLE):
    """What Widgets.kt would put in each element at this size."""
    out = {}
    if kind == "verse":
        text, original = sample["text"], sample["original"]
        long = len(text) > 140
        words = look == "words"
        picture = width >= 240
        shown = bool(original) and height >= (140 if words else 170) and (
            picture or look != "engraving")
        initial = text[0] if look == "page" and width >= 240 and text[0].isupper() else ""
        big = 15 if words else 16
        original_lines = 2 if height >= 170 else 1
        taken = {
            "words": 58 + (original_lines * 28 + 8 if shown else 0),
            "page": 74 + (36 if shown else 0),
            "engraving": 88 if shown or not picture else 50,
        }.get(look, 66 + (38 if shown else 0))
        out["gw_text"] = {
            "text": text[1:].lstrip() if initial else text,
            "size": big - 2 if long else big,
            "lines": clamp(lines_for(height, taken, (20 if long else 23) if words else (21 if long else 24)), 1, 14),
        }
        out["gw_initial"] = {"text": initial, "show": True} if initial else {"gone": True}
        ref = sample["ref"]
        out["gw_ref"] = {"text": f"❦  {ref}  ❦" if look == "page" else ref}
        out["gw_original"] = {"text": original} if shown else {"gone": True}
        if words:
            out["gw_original"]["lines"] = original_lines
            if not shown:
                out["gw_rule"] = {"gone": True}
        elif not shown:
            out["gw_rule"] = {"gone": True}
        out["gw_share"] = out["gw_another"] = {"show": True}
        if look == "art":
            if width >= 240:
                left = clamp(int(height * 0.64), 84, width * 45 // 100)
            else:
                left, out["gw_art"] = 16, {"gone": True}
            out["gw_content"] = {"padding": [14, 14, 12, left]}
        elif look == "engraving":
            beside_engraving(out, width, height, 12 if picture else 50)
    elif kind == "continue":
        r = sample["resume"]
        out["gw_bar"] = {"progress": r["percent"]}
        narrow = width < 260
        if look == "words":
            shown = bool(r["original"]) and height >= 130
            room = lines_for(height, 108 if shown else 72, 18)
            out["gw_original"] = {"text": r["original"]} if shown else {"gone": True}
            out["gw_text"] = {"text": r["text"] if room > 0 else "", "lines": clamp(room, 1, 4)}
            out["gw_title"] = {"text": r["short"], "size": 18 if narrow or len(r["short"]) > 12 else 22}
            out["gw_detail"] = {"gone": True} if narrow else {"text": r["of"]}
        elif look == "engraving":
            out["gw_title"] = {"text": r["short"], "size": 20 if narrow or len(r["short"]) > 12 else 28}
            out["gw_detail"] = {"text": r["detail"]}
            out["gw_hint"] = {"show": True} if height >= 145 else {"gone": True}
            beside_engraving(out, width, height)
        else:
            out.update({f"gw_{k}": {"text": r[k]} for k in ("title", "detail", "number")})
            out["gw_title"]["size"] = 17 if narrow else 20 if len(r["title"]) > 9 and width < 380 else 28
            if look == "page":
                if height < 130:
                    out["gw_hint"] = {"gone": True}
                out["gw_content"] = {"padding": [16, 70 if narrow else 86, 16, 18 if narrow else 28]}
            if look == "art":
                out["gw_number"]["size"] = 34 if narrow else 50
            if look == "art":
                out["gw_art"] = {"alpha": 110 if height < 150 else 255}
    else:
        p = sample["plan"]
        low = height < 150
        out["gw_title"] = {"text": p["title"]}
        out["gw_readings"] = {"text": p["readings"]}
        out["gw_detail"] = {"text": p["detail"]}
        out["gw_bar"] = {"progress": p["percent"]}
        out["gw_mark"] = {"show": True}
        long = len(p["readings"]) > 14
        out["gw_readings"]["lines"] = 2 if long and height >= (200 if look == "page" else 175) else 1
        out["gw_readings"]["size"] = 19 if low or long else 24 if look == "words" else 26
        if look == "art":
            if low:
                out["gw_detail"] = {"gone": True}
            if height < 130:
                out["gw_bar"]["gone"] = True
            if width >= 240:
                right = clamp(int(height * 0.5), 56, width * 34 // 100)
            else:
                right, out["gw_art"] = 16, {"gone": True}
            out["gw_content"] = {"padding": [12, right, 12, 18]}
        elif look == "engraving":
            if low:
                out["gw_detail"] = {"gone": True}
                out["gw_bar"]["gone"] = True
            beside_engraving(out, width, height)
        elif look == "page":
            if low:
                out["gw_seals"] = {"gone": True}
            if width < 260:
                out["gw_detail"] = {"gone": True}
            for i, state in enumerate(p["seals"]):
                name = {"d": "gw_seal_done", "t": "gw_seal_today"}.get(state, "gw_seal_todo")
                out[f"gw_seal{i + 1}"] = {"gone": True} if state == "x" else {"src": f"@drawable/{name}"}
        else:
            if width < 250:
                out["gw_ring_box"] = {"gone": True}
            out["gw_ring"] = {"progress": p["percent"]}
            out["gw_number"] = {"text": str(p["day"])}
            out["gw_total"] = {"text": f"of {p['total']}"}
    return out


def widget(look, kind, theme, width, height, sample=SAMPLE):
    node = minidom.parse(str(RES / f"layout/gw_{kind}_{look}_{theme}.xml")).documentElement
    filled = fills(look, kind, theme, width, height, sample)
    kids = "".join(render(c, filled, "frame") for c in children(node))
    return (f'<div class="widget" style="position:relative;width:{width}px;height:{height}px;'
            f'border-radius:24px;overflow:hidden">{background(get(node, "background"))}{kids}</div>')


def page(body, extra=""):
    fonts = "".join(
        f'@font-face{{font-family:{name};src:url("{(RES / f"font/spectral_{weight}.ttf").as_uri()}")}}'
        for name, weight in (("SR", "regular"), ("SB", "semibold")))
    # Stands in for the phone's own serif.
    fonts += (
        '@font-face{font-family:Original;src:url("'
        + (ROOT / "assets/fonts/NotoSerifHebrew.ttf").as_uri()
        + '");unicode-range:U+0590-05FF}'
        "@font-face{font-family:Original;src:local('Cardo'),local('Noto Serif'),"
        "local('DejaVu Serif')}")
    return (f'<meta charset="utf-8"><style>{fonts}body{{margin:0;{extra}}}</style>{body}')


def main():
    from PIL import Image
    from playwright.sync_api import sync_playwright

    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as folder, sync_playwright() as play:
        browser = play.chromium.launch()
        tab = browser.new_page(device_scale_factor=2, viewport={"width": 400, "height": 400})
        for kind in KINDS:
            for look in LOOKS:
                file = Path(folder) / f"{kind}_{look}.html"
                file.write_text(page(widget(look, kind, "dark", 340, 180)), encoding="utf-8")
                tab.goto(file.as_uri())
                tab.evaluate("document.fonts.ready")
                tab.wait_for_timeout(250)
                shot = Path(folder) / f"{kind}_{look}.png"
                tab.locator(".widget").screenshot(path=str(shot), omit_background=True)
                Image.open(shot).save(OUT / f"{kind}_{look}.webp", quality=82, method=6)
        browser.close()


if __name__ == "__main__":
    main()
