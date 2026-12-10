"""Builds the pages of the website (docs/*.html) from tool/site.

    python3 tool/build_site_pages.py [--released 0.19.0]

Each page in tool/site/pages starts with a few lines of settings between two
lines of three dashes, then holds the page's own HTML. tool/site/layout.html
wraps every page in the same head, top bar and foot.

The site describes the newest version of the app, and the Android download is
the newest version that has been published. Anything the download does not have
yet gets a "Next update" tag. The published version is the newest v-tag of the
repository (run `git fetch --tags` first), or the number given with --released.
After a new version is published, run this again and the tags go away on their
own, and the book counts follow.

Words in a page that this script replaces:
    {{books}}          how many books the published app has
    {{books_all}}      how many books the newest version has
    {{books_new}}      how many of them the published app does not have yet
    {{new:0.24.0}}     a "Next update" tag if that version is not published yet
    {{if-next}} ... {{/if-next}}   shown only while something is unpublished
    {{when:0.24.0}} ... {{/when}}  shown only while that version is unpublished
    {{latest}}, {{released}}       version numbers
    {{changelog}}, {{credits}}     the lists on the What's new and Sources pages
    {{studies}}                    the ready-made studies, from tool/studies.py
    {{arcs:home}}, {{arcs:full}}   the picture of every cross-reference
"""

import html
import json
import re
import subprocess
import sys
from datetime import date
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import studies  # noqa: E402

root = Path(__file__).resolve().parent.parent
source = root / "tool/site"
docs = root / "docs"
base = "https://ghostkrampus.github.io/Gecko-Bible/"


def version(text):
    return tuple(int(n) for n in text.split("."))


def published():
    if "--released" in sys.argv:
        return sys.argv[sys.argv.index("--released") + 1]
    tags = subprocess.run(["git", "tag"], cwd=root, capture_output=True, text=True).stdout.split()
    found = [t[1:] for t in tags if re.fullmatch(r"v\d+\.\d+\.\d+", t)]
    return max(found, key=version)


released = published()


def newer(text):
    return version(text) > version(released)


# ---------- the data the pages share ----------
raw = (docs / "site/data.js").read_text()
shelf = json.loads(raw[raw.index("{"): raw.rindex("}") + 1])["shelf"]
books_all = len(shelf)
books_now = sum(1 for row in shelf if not row[6] or not newer(row[6]))


def smart(text):
    text = re.sub(r"(\w)'(\w)", "\\1’\\2", text)
    text = re.sub(r"(\s|^|\()'", "\\1‘", text)
    text = text.replace("'", "’")
    text = re.sub(r'(\s|^|\()"', "\\1“", text)
    return text.replace('"', "”")


def esc(text):
    return html.escape(smart(text), quote=False)


# ---------- the change log ----------
versions = []
for block in re.split(r"^## ", (root / "CHANGELOG.md").read_text(), flags=re.M)[1:]:
    head, *lines = block.strip().splitlines()
    number, _, day = head.partition(" (")
    versions.append((number.strip(), day.rstrip(")"), [l[2:] for l in lines if l.startswith("- ")]))
latest = versions[0][0]


def american(day):
    try:
        return date.fromisoformat(day).strftime("%B ") + str(date.fromisoformat(day).day) + date.fromisoformat(day).strftime(", %Y")
    except ValueError:
        return day


def changelog():
    out = []
    for number, day, items in versions:
        tag = '<span class="soon">Next update</span>' if newer(number) else ""
        out.append(f'<article class="release" id="v{number}"><h2>Version {number} {tag}</h2>'
                   f'<p class="when">{esc(american(day))}</p><ul>')
        out += [f"<li>{esc(item)}</li>" for item in items]
        out.append("</ul></article>")
    return "\n".join(out)


# ---------- the credits, as the app lists them ----------
def credits():
    text = (root / "lib/about_screen.dart").read_text()
    block = text[text.index("static const _credits = ["): text.index("];", text.index("static const _credits = ["))]
    literal = r"""(?:'((?:[^'\\]|\\.)*)'|"((?:[^"\\]|\\.)*)")"""
    rows = re.findall(r"\(\s*" + literal + r"\s*,\s*" + literal + r"\s*,?\s*\)", block)
    assert len(rows) == block.count("\n    ("), (len(rows), block.count("\n    ("))
    out = ["<dl class=\"credits\">"]
    for a1, a2, b1, b2 in rows:
        name, detail = (a1 or a2), (b1 or b2)
        unescape = lambda s: re.sub(r"\\(.)", lambda m: {"n": "\n"}.get(m.group(1), m.group(1)), s)
        out.append(f"<dt>{esc(unescape(name))}</dt><dd>{esc(unescape(detail))}</dd>")
    out.append("</dl>")
    return "\n".join(out)


# ---------- one page ----------
NAV = [
    ("features.html", "Features"),
    ("library.html", "Library"),
    ("studies.html", "Studies"),
    ("connections.html", "Connections"),
    ("updates.html", "What’s new"),
]


def settings_and_body(text):
    _, head, body = text.split("---\n", 2)
    settings = dict(line.split(": ", 1) for line in head.strip().splitlines())
    return settings, body.strip()


def arcs(mode):
    eager = " data-eager" if mode == "full" else ""
    return f"""<div class="arcs" data-arcs data-mode="{mode}" data-src="site/arcs.bin.gz" data-count="216,365"{eager}>
  <div class="arcs-key" role="group" aria-label="Kinds of link to show"></div>
  <div class="arcs-scroll" tabindex="0" role="region" aria-label="Arcs for every link between verses">
    <div class="arcs-inner">
      <div class="arcs-stage">
        <img class="arcs-poster" src="site/img/arcs.webp" width="2000" height="660" alt="Arcs joining each pair of verses that refer to one another, from Genesis on the left to Revelation on the right. Gold arcs join the Old Testament to itself, blue the New Testament to itself and rose the Old Testament to the New." loading="lazy">
        <canvas class="arcs-canvas" hidden aria-hidden="true"></canvas>
        <div class="arcs-tip" hidden></div>
      </div>
      <div class="arcs-strip" aria-hidden="true"></div>
      <div class="arcs-groups" aria-hidden="true"></div>
    </div>
  </div>
  <p class="arcs-slide">Slide the picture sideways to see all of it.</p>
  <div class="arcs-tools">
    <label class="arcs-pick">Choose a book <select class="arcs-book" disabled><option>The whole Bible</option></select></label>
    <p class="arcs-status" role="status" aria-live="polite"></p>
  </div>
  <div class="arcs-panel" aria-live="polite"></div>
</div>"""


def fill(text):
    text = text.replace("{{arcs:home}}", arcs("home")).replace("{{arcs:full}}", arcs("full"))
    text = re.sub(r"\{\{new:(\d+\.\d+\.\d+)\}\}",
                  lambda m: ' <span class="soon">Next update</span>' if newer(m.group(1)) else "", text)
    text = re.sub(r"\{\{when:(\d+\.\d+\.\d+)\}\}(.*?)\{\{/when\}\}",
                  lambda m: m.group(2) if newer(m.group(1)) else "", text, flags=re.S)
    text = re.sub(r"\{\{if-next\}\}(.*?)\{\{/if-next\}\}",
                  lambda m: m.group(1) if newer(latest) else "", text, flags=re.S)
    for key, value in (("books_all", books_all), ("books_new", books_all - books_now), ("books", books_now), ("latest", latest), ("released", released)):
        text = text.replace("{{" + key + "}}", str(value))
    # The file is named for the new brand from 0.36.0 on; until that version is
    # published the download is still the one earlier versions have.
    apk = "branded-4-life.apk" if version(released) >= version("0.36.0") else "gecko-bible.apk"
    text = text.replace("{{apk}}", apk)
    text = text.replace("{{changelog}}", changelog()).replace("{{credits}}", credits())
    text = text.replace("{{studies}}", studies.cards())
    return text


def build(name):
    settings, body = settings_and_body((source / "pages" / f"{name}.html").read_text())
    head = ""
    found = re.search(r"<!-- head -->(.*?)<!-- /head -->", body, flags=re.S)
    if found:
        head, body = found.group(1), body.replace(found.group(0), "")
    wide = "".join(
        f'<a href="{href}"{" aria-current=\"page\"" if settings["page"] == href[:-5] else ""}>{label}</a>'
        for href, label in NAV)
    menu = "".join(f'<a href="{href}">{label}</a>' for href, label in NAV)
    scripts = f'<script>window.RELEASED = "{released}";</script>\n'
    scripts += "".join(f'<script src="site/{s}.js"></script>\n' for s in settings.get("scripts", "common").split())
    page = (source / "layout.html").read_text()
    url = base + ("" if name == "index" else f"{name}.html")
    for key, value in {
        "title": html.escape(settings["title"]), "description": html.escape(settings["description"], quote=True),
        "url": url, "head": head, "body": body, "nav": wide, "menu": menu, "scripts": scripts,
        "class": settings.get("class", ""),
    }.items():
        page = page.replace("{{" + key + "}}", value)
    (docs / f"{name}.html").write_text(fill(page).replace("\n\n\n", "\n\n"))
    return url


pages = sorted(p.stem for p in (source / "pages").glob("*.html"))
urls = [build(name) for name in pages]
(docs / "sitemap.xml").write_text(
    '<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'
    + "".join(f"  <url><loc>{u}</loc></url>\n" for u in urls if not u.endswith("404.html"))
    + "</urlset>\n")
print(f"{len(pages)} pages; published {released}, newest {latest}; {books_now} of {books_all} books in the download")
