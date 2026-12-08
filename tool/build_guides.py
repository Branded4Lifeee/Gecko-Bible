"""Builds assets/guides.json.gz from the plain-text guides in tool/guides/.

Each entry in a guide file looks like this:

    GEN
    who: Who wrote it and when.
    about: A few sentences on what the book is.
    parts: 1-11 Creation | 12-25 Abraham | 25:19-36 Isaac and Jacob
    verses: 1:1 | 12:1-3
    watch: One thing to look out for.

Every entry is checked against the real text: each part and key verse must
exist, parts must run in order, and all 200 books must be covered once.
Run: python3 tool/build_guides.py
"""

import glob
import gzip
import json
import os
import re
import sqlite3
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FORBIDDEN = re.compile(r"\b(kids?|adults?|claude|anthropic)\b", re.I)


def open_db(name):
    path = os.path.join(tempfile.mkdtemp(), name + ".db")
    with open(path, "wb") as out:
        out.write(gzip.open(os.path.join(ROOT, "assets", name + ".db.gz")).read())
    return sqlite3.connect(path)


def load_books():
    books = {}
    for name in ("bible", "writings"):
        db = open_db(name)
        for book_id, code, title in db.execute("SELECT id, code, name FROM book"):
            labels = {}
            for chapter, label in db.execute(
                "SELECT chapter, label FROM verse WHERE book = ?", (book_id,)
            ):
                try:
                    number = int(label)
                except ValueError:
                    continue
                labels.setdefault(chapter, set()).add(number)
            books[code] = (book_id, title, labels)
    return books


def parse_entries():
    entries = {}
    for path in sorted(glob.glob(os.path.join(ROOT, "tool", "guides", "*.txt"))):
        for block in re.split(r"\n\s*\n", open(path).read().strip()):
            lines = [line for line in block.strip().split("\n") if line.strip()]
            code = lines[0].strip()
            fields = {}
            for line in lines[1:]:
                key, _, value = line.partition(":")
                fields[key.strip()] = value.strip()
            if code in entries:
                sys.exit(f"{code} appears twice")
            entries[code] = fields
    return entries


def resolve(token, labels, problems, where):
    """A place such as 3, 3:16, 3:16-18 or 3:16-4:2. Returns (chapter, verse)."""
    single = len(labels) == 1
    token = token.strip()
    first = token
    if "-" in token:
        first = token.split("-")[0]
        # A chapter range such as 1-11, or a verse range such as 3:16-18.
    if ":" in first:
        chapter, verse = (int(x) for x in first.split(":"))
    elif single:
        chapter, verse = next(iter(labels)), int(first)
    else:
        chapter, verse = int(first), None
    if chapter not in labels:
        problems.append(f"{where}: no chapter {chapter}")
    elif verse is not None and verse not in labels[chapter]:
        problems.append(f"{where}: no verse {chapter}:{verse}")
    return chapter, verse


def check_end(token, labels, problems, where):
    if "-" not in token:
        return
    start, end = token.split("-", 1)
    if ":" in end:
        chapter, verse = (int(x) for x in end.split(":"))
    elif ":" in start:
        chapter, verse = int(start.split(":")[0]), int(end)
    elif len(labels) == 1:
        chapter, verse = next(iter(labels)), int(end)
    else:
        chapter, verse = int(end), None
    if chapter not in labels:
        problems.append(f"{where}: no chapter {chapter} (end)")
    elif verse is not None and verse not in labels[chapter]:
        problems.append(f"{where}: no verse {chapter}:{verse} (end)")


def build():
    books = load_books()
    entries = parse_entries()
    problems = []
    for code in books:
        if code not in entries:
            problems.append(f"{code}: no guide")
    for code in entries:
        if code not in books:
            problems.append(f"{code}: not a book")
    out = {}
    for code, fields in entries.items():
        if code not in books:
            continue
        _, title, labels = books[code]
        for key in ("who", "about", "watch", "verses"):
            if not fields.get(key) and not (key == "verses"):
                problems.append(f"{code}: missing {key}")
        for key, value in fields.items():
            if FORBIDDEN.search(value):
                problems.append(f"{code}: forbidden word in {key}")
        parts = []
        last = (0, 0)
        for item in filter(None, (p.strip() for p in fields.get("parts", "").split("|"))):
            token, _, label = item.partition(" ")
            where = f"{code} part '{item[:30]}'"
            chapter, verse = resolve(token, labels, problems, where)
            check_end(token, labels, problems, where)
            here = (chapter, verse or 0)
            if here < last:
                problems.append(f"{where}: out of order")
            last = here
            if not label.strip():
                problems.append(f"{where}: no label")
            show = token.replace("-", "–")
            if len(labels) == 1 and ":" not in token:
                show = "verses " + show if "-" in token else "verse " + show
            elif ":" not in token:
                show = ("chapters " if "-" in token else "chapter ") + show
            parts.append([label.strip(), chapter, verse, show])
        verses = []
        for item in filter(None, (v.strip() for v in fields.get("verses", "").split("|"))):
            where = f"{code} verse '{item}'"
            chapter, verse = resolve(item, labels, problems, where)
            check_end(item, labels, problems, where)
            end = None
            if "-" in item:
                end = int(item.split("-")[1].split(":")[-1])
            verses.append([chapter, verse, end])
        if len(fields.get("about", "")) > 800:
            problems.append(f"{code}: about is long")
        out[code] = [
            fields.get("who", ""),
            fields.get("about", ""),
            fields.get("watch", ""),
            parts,
            verses,
        ]
    if problems:
        print("\n".join(problems))
        sys.exit(f"{len(problems)} problems")
    data = json.dumps(out, ensure_ascii=False, separators=(",", ":")).encode()
    target = os.path.join(ROOT, "assets", "guides.json.gz")
    with gzip.GzipFile(target, "wb", compresslevel=9, mtime=0) as f:
        f.write(data)
    print(f"{len(out)} guides, {len(data)} bytes, {os.path.getsize(target)} compressed")


if __name__ == "__main__":
    build()
