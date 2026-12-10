"""Checks the website in docs/ before it is pushed.

    python3 tool/build_site_pages.py && python3 tool/check_site.py

It finds links and files that point nowhere, anchors that no page has, pictures
without a description, scripts or styles loaded from another site, and pages
that are missing a title or description.
"""

import json
import re
import sys
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import unquote, urlparse

docs = Path(__file__).resolve().parent.parent / "docs"
problems = []


class Page(HTMLParser):
    def __init__(self):
        super().__init__()
        self.ids, self.refs, self.title, self.meta, self.images = set(), [], "", {}, []
        self.in_title = False

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if "id" in a:
            self.ids.add(a["id"])
        if tag == "title":
            self.in_title = True
        if tag == "meta" and a.get("name"):
            self.meta[a["name"]] = a.get("content", "")
        if tag == "img":
            self.images.append(a)
        for key in ("href", "src", "srcset"):
            if a.get(key) and not (tag == "a" and key == "src"):
                if key == "srcset":
                    self.refs += [(tag, key, part.split()[0]) for part in a[key].split(",")]
                else:
                    self.refs.append((tag, key, a[key]))

    def handle_endtag(self, tag):
        if tag == "title":
            self.in_title = False

    def handle_data(self, data):
        if self.in_title:
            self.title += data


pages = {}
for path in sorted(docs.glob("*.html")):
    page = Page()
    page.feed(path.read_text())
    pages[path.name] = page

for name, page in pages.items():
    where = f"{name}"
    if not page.title.strip():
        problems.append(f"{where}: no title")
    if name != "404.html" and not page.meta.get("description"):
        problems.append(f"{where}: no description")
    for image in page.images:
        if "alt" not in image:
            problems.append(f"{where}: picture without alt: {image.get('src')}")
    for tag, key, ref in page.refs:
        url = urlparse(ref)
        if url.scheme in ("http", "https"):
            external_load = (tag == "script" and key == "src") or (tag == "link" and key == "href" and "github.com" not in ref and "schema" not in ref) or (tag == "img")
            allowed = ref.startswith("https://ghostkrampus.github.io/Gecko-Bible/") or tag == "a" or ref.startswith("https://github.com/")
            if external_load and not allowed:
                problems.append(f"{where}: loads from another site: {ref}")
            continue
        if url.scheme in ("mailto", "data") or ref.startswith("//"):
            continue
        target = url.path or name
        if target.startswith("/Gecko-Bible/"):
            target = target[len("/Gecko-Bible/"):]
        file = docs / (unquote(target) or "index.html")
        if file.is_dir() or target in ("", "./"):
            file = docs / "index.html"
        if not file.exists():
            problems.append(f"{where}: {tag} {key} points to a missing file: {ref}")
            continue
        if url.fragment and file.suffix == ".html":
            other = pages.get(file.name)
            if other and url.fragment not in other.ids:
                problems.append(f"{where}: no #{url.fragment} on {file.name}")

for path in docs.glob("*.html"):
    for block in re.findall(r'<script type="application/ld\+json">(.*?)</script>', path.read_text(), flags=re.S):
        try:
            json.loads(block)
        except ValueError as error:
            problems.append(f"{path.name}: bad JSON-LD: {error}")

# The pages leave nothing for another site to hold: fonts, sounds, pictures and data are local.
for script in (docs / "site").glob("*.js"):
    text = script.read_text()
    for url in re.findall(r"""(?:fetch|new Audio|Worker|import)\(\s*["'`](https?://[^"'`]+)""", text):
        problems.append(f"{script.name}: fetches {url}")

print(f"{len(pages)} pages checked")
if problems:
    print("\n".join(sorted(set(problems))))
    sys.exit(1)
print("no problems")
