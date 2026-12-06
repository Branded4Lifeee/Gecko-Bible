"""Build assets/layout.db.gz: how each verse is set, and its footnotes.

Usage: python3 tool/build_layout.py <sources-dir>
The directory is the one tool/build_db.py reads (engbsb/ and eng-web/).

Covers the 66 books of the Berean Standard Bible (poetry, lists, paragraph
gaps and 4,800 footnotes) and the poetry and paragraphs of the Apocrypha. The
words are not copied: the file only says where a line breaks and where a note
belongs, as offsets into the verse text in assets/bible.db.gz, so voice
timings, search and every other use of the text are untouched. Each verse is
rebuilt here the way build_db.py builds it and checked against the database;
one that does not match is left out and reported.

Offsets count UTF-16 code units, which is how Dart indexes a String.
Standard library only.
"""

import gzip
import re
import sqlite3
import sys
import tempfile
from collections import defaultdict
from pathlib import Path

from build_db import BOOKS, SKIPPED_MARKERS, clean

SCHEMA = """
-- One row for each verse that is not plain running text. `lines` is a list
-- like "0:1,31:2" of where each line starts in the verse and how far it is
-- indented (1 to 4), or 7 for a line set at the right and 8 for one centered.
-- `gap` is 1 where a paragraph or stanza begins.
CREATE TABLE layout(book INTEGER, chapter INTEGER, ord INTEGER, gap INTEGER,
  lines TEXT, PRIMARY KEY(book, chapter, ord)) WITHOUT ROWID;
-- A footnote sits after the character at `at` - 1, in order of `n`.
CREATE TABLE note(book INTEGER, chapter INTEGER, ord INTEGER, n INTEGER,
  at INTEGER, text TEXT, PRIMARY KEY(book, chapter, ord, n)) WITHOUT ROWID;
"""

MARKER = re.compile(
    r"\\(qr|qc|qm\d?|q\d?|li\d?|pmo|pc|pi\d?|pm|mi|nb|m|p|b|d)(?=\s|$)"
)
GAP_AFTER = {"b", "m", "p", "pc", "pm", "mi"}
LEVELS = {"q": 1, "q1": 1, "q2": 2, "q3": 3, "q4": 4, "qm": 2, "qm1": 2,
          "qm2": 3, "qm3": 4, "qr": 7, "qc": 8, "li": 1, "li1": 1, "li2": 2,
          "li3": 3, "li4": 4}
NOTE = re.compile(r"\\f\s.*?\\f\*", re.S)
HERE = "\x01"


def level_of(kind):
    return LEVELS.get(kind, 0)


def note_text(raw):
    """What a footnote says, without its marks or the verse it names."""
    body = re.sub(r"^\\f\s+\S+\s*|\\f\*$", "", raw.strip())
    body = re.sub(r"\\fr\s+[^\\]*", "", body)
    body = re.sub(r"\\f[a-z]+\*?\s*", "", body)
    return clean(body)


def piece(text, notes):
    """Clean one stretch of a line the way build_db.clean does, and find where
    its footnotes were. Returns (text, [(offset, note), ...])."""
    found = []

    def mark(match):
        found.append(note_text(match.group()) if notes else "")
        return HERE

    parts = clean(NOTE.sub(mark, text)).split(HERE)
    # A note belongs after the word before it, whatever spaces were around.
    places, before = [], ""
    for part in parts[:-1]:
        before += part
        places.append(len(" ".join(before.split())))
    whole = " ".join("".join(parts).split())
    return whole, [(at, words) for at, words in zip(places, found) if words]


def parse(path, notes):
    """Return {chapter: [verse, ...]} where a verse is a dict holding what
    build_db.parse_usfm makes for it: label, heading, text, and the layout."""
    chapters = defaultdict(list)
    chapter, current, heading = 0, None, []
    kind, pending, gap = "", False, False
    for line in path.read_text(encoding="utf-8-sig").splitlines():
        line = line.strip()
        if SKIPPED_MARKERS.match(line):
            continue
        if line.startswith("\\c "):
            chapter, current, heading = int(line.split()[1]), None, []
            kind, pending, gap = "", True, False
        elif re.match(r"\\s\d? ", line):
            heading.append(clean(line))
            gap = False
        elif chapter:
            if line.startswith("\\d "):
                current = {"label": "0", "text": "", "lines": [], "gap": False,
                           "notes": []}
                chapters[chapter].append(current)
                heading = []
            style = MARKER.match(line)
            if style:
                kind = style.group(1)
                if kind in GAP_AFTER:
                    gap = True
                if kind not in ("d", "nb", "pmo"):
                    pending = True
            parts = re.split(r"\\v (\S+) ?", line)
            head, found = piece(parts[0], notes)
            if current is not None and (head or found):
                if head:
                    if pending and current["label"] != "0":
                        start = len(current["text"]) + 1 if current["text"] else 0
                        if current["lines"] and current["lines"][-1][0] == start:
                            current["lines"][-1] = (start, level_of(kind))
                        else:
                            current["lines"].append((start, level_of(kind)))
                    pending = False
                had = len(current["text"])
                for at, words in found:
                    # Before the first word of a new line it belongs to the last.
                    spot = had + 1 + at if had and head and at else had if had else at
                    current["notes"].append((spot, words))
                if head:
                    current["text"] = f"{current['text']} {head}".strip()
            for label, text in zip(parts[1::2], parts[2::2]):
                words, found = piece(text, notes)
                current = {
                    "label": label,
                    "heading": " / ".join(heading),
                    "text": words,
                    "lines": [(0, level_of(kind))],
                    "gap": gap,
                    "notes": list(found),
                }
                chapters[chapter].append(current)
                heading, pending, gap = [], False, False
    return chapters


def units(text, offset):
    return len(text[:offset].encode("utf-16-le")) // 2


def rows_for(verse, book, chapter, order):
    text = verse["text"]
    lines = verse["lines"]
    # Plain paragraphs are running text; lines matter only where there is poetry.
    if not any(level for _, level in lines):
        lines = []
    elif lines[0][0] != 0:
        lines = [(0, 0)] + lines
    layout = None
    if lines or verse["gap"]:
        packed = ",".join(f"{units(text, at)}:{level}" for at, level in lines)
        layout = (book, chapter, order, int(verse["gap"]), packed)
    notes = [
        (book, chapter, order, n, units(text, min(at, len(text))), words)
        for n, (at, words) in enumerate(sorted(verse["notes"]))
    ]
    return layout, notes


def stored_text(sources):
    """The English of every verse, as assets/bible.db.gz holds it."""
    packed = Path(__file__).resolve().parent.parent / "assets" / "bible.db.gz"
    with tempfile.TemporaryDirectory() as scratch:
        path = Path(scratch) / "bible.db"
        path.write_bytes(gzip.decompress(packed.read_bytes()))
        db = sqlite3.connect(path)
        found = {
            (book, chapter, order): (label, english)
            for book, chapter, order, label, english in db.execute(
                "SELECT book, chapter, ord, label, english FROM verse"
            )
        }
        db.close()
    return found


def main():
    sources = Path(sys.argv[1])
    target = Path(__file__).resolve().parent.parent / "assets" / "layout.db.gz"
    stored = stored_text(sources)
    layouts, notes, skipped, checked = [], [], [], 0
    for book_id, (code, _, section, edition) in enumerate(BOOKS, 1):
        [path] = (sources / edition).glob(f"*-{code}{edition}.usfm")
        chapters = parse(path, notes=edition == "engbsb")
        for chapter, verses in chapters.items():
            for order, verse in enumerate(verses):
                key = (book_id, chapter, order)
                label, english = stored.get(key, (None, None))
                checked += 1
                if verse["text"] != english or verse["label"] != label:
                    skipped.append((code, chapter, verse["label"]))
                    continue
                layout, found = rows_for(verse, *key)
                if layout:
                    layouts.append(layout)
                notes.extend(found)
    with tempfile.TemporaryDirectory() as scratch:
        path = Path(scratch) / "layout.db"
        db = sqlite3.connect(path)
        db.executescript(SCHEMA)
        db.executemany("INSERT INTO layout VALUES(?,?,?,?,?)", layouts)
        db.executemany("INSERT INTO note VALUES(?,?,?,?,?,?)", notes)
        db.commit()
        db.execute("VACUUM")
        db.close()
        target.write_bytes(gzip.compress(path.read_bytes(), 9, mtime=0))
    print(f"{checked} verses checked, {len(skipped)} left out")
    print(f"{len(layouts)} laid out, {len(notes)} notes")
    for code, chapter, label in skipped[:20]:
        print("  left out:", code, chapter, label)
    print(f"wrote {target} ({target.stat().st_size / 1e3:.0f} KB)")


if __name__ == "__main__":
    main()
