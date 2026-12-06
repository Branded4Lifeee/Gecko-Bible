"""Build assets/topics.db.gz from Nave's Topical Bible.

Usage: python3 tool/build_topics.py <sources-dir>
The directory holds nave/Nave.zip, the CrossWire SWORD module (zLD, TEI,
public domain), unpacked here to read. Standard library only.

Each topic is a list of parts: a line such as "Lineage of" with the passages
that bear on it, or a "See" that points to another topic. A part can sit under
another one (depth 1). A part keeps its passages as a line of text; the passages
are also kept in a table of their own, so the app can ask which topics speak of
a verse.
"""

import gzip
import re
import sqlite3
import struct
import sys
import tempfile
import zipfile
import zlib
from pathlib import Path

from build_db import BOOKS

SCHEMA = """
CREATE TABLE topic(id INTEGER PRIMARY KEY, term TEXT);
-- `refs` lists the passages of a part, like "7.12.13-15 9.3.4": the book, then
-- chapter and verse, with "-" and the end of the range when it is more than a
-- verse. A verse of 0 means the whole chapter.
CREATE TABLE part(topic INTEGER, ord INTEGER, depth INTEGER, text TEXT,
  see TEXT, refs TEXT, PRIMARY KEY(topic, ord)) WITHOUT ROWID;
-- Every passage once for each topic, to find the topics that speak of a verse:
-- from verse v1 of chapter c1 to verse v2 of chapter c2.
CREATE TABLE ref(book INTEGER, c1 INTEGER, v1 INTEGER, c2 INTEGER, v2 INTEGER,
  topic INTEGER, PRIMARY KEY(book, c1, v1, c2, v2, topic)) WITHOUT ROWID;
CREATE INDEX topic_term ON topic(term COLLATE NOCASE);
"""

# OSIS book name to the app's book number.
OSIS = {
    osis: number
    for number, (_, osis, section, _) in enumerate(BOOKS, 1)
    if osis and section != "Apocrypha"
}

# The module's own short names for the books that have a number in front.
NUMBERED = {"Ch": "Chr", "Ki": "Kgs", "Sa": "Sam", "Co": "Cor", "Th": "Thess",
            "Ti": "Tim", "Pe": "Pet", "Jo": "John"}

SMALL = {"of", "the", "and", "in", "to", "for", "on", "by", "with", "a", "an",
         "or", "at", "from"}

PART = re.compile(r"<ref osisRef=\"([^\"]*)\">([^<]*)</ref>")
SEE = re.compile(r"<ref target=\"Nave:([^\"]*)\">([^<]*)</ref>")


def read_module(path):
    """Yield (term, markup) from the zLD module in Nave.zip."""
    with zipfile.ZipFile(path) as archive:
        read = lambda name: archive.read(f"modules/lexdict/zld/nave/{name}")
        keys, packed = read("dict.dat"), read("dict.zdt")
        blocks = list(struct.iter_unpack("<II", read("dict.zdx")))
        cache = {}
        for offset, size in struct.iter_unpack("<II", read("dict.idx")):
            term, _, location = keys[offset:offset + size].partition(b"\r\n")
            block, entry = struct.unpack("<II", location[:8])
            if block not in cache:
                start, length = blocks[block]
                cache[block] = zlib.decompress(packed[start:start + length])
            data = cache[block]
            start, length = struct.unpack_from("<II", data, 4 + entry * 8)
            yield (term.decode("utf-8"),
                   data[start:start + length].rstrip(b"\0").decode("utf-8"))


def limits():
    """The last verse of every chapter, from assets/bible.db.gz, to check each
    passage against the text the app shows."""
    packed = Path(__file__).resolve().parent.parent / "assets" / "bible.db.gz"
    with tempfile.TemporaryDirectory() as scratch:
        path = Path(scratch) / "bible.db"
        path.write_bytes(gzip.decompress(packed.read_bytes()))
        db = sqlite3.connect(path)
        found = {
            (book, chapter): last
            for book, chapter, last in db.execute(
                "SELECT book, chapter, MAX(CAST(label AS INTEGER)) FROM verse "
                "WHERE book <= 81 GROUP BY book, chapter"
            )
        }
        db.close()
    return found


def real(found, book, c1, v1, c2, v2):
    """Whether a passage lies in chapters and verses that exist."""
    return all(
        (book, chapter) in found and verse <= found[(book, chapter)]
        for chapter, verse in ((c1, v1), (c2, v2))
    ) and (c1, v1) <= (c2, v2 or 999)


def title(term):
    words = []
    for index, word in enumerate(term.split(" ")):
        word = re.sub(r"[A-Z][A-Z']*", lambda m: m.group().capitalize(), word)
        words.append(word.lower() if index and word.lower() in SMALL else word)
    return " ".join(words)


def passages(osis):
    """Turn an osisRef such as "Exod.6.16-Exod.6.20" into rows
    (book, c1, v1, c2, v2). Returns [] for what it cannot place."""
    def place(text):
        pieces = text.split(".")
        # "2Co 8:16" after a chapter number was read as Colossians, which has
        # four chapters.
        if pieces[0] == "Col" and len(pieces) > 1 and pieces[1].isdigit() and int(pieces[1]) > 4:
            pieces[0] = "2Cor"
        if pieces[0] not in OSIS or not all(p.isdigit() for p in pieces[1:]):
            return None
        numbers = [int(p) for p in pieces[1:]]
        return OSIS[pieces[0]], *numbers

    start, _, end = osis.partition("-")
    first = place(start)
    if first is None or len(first) < 2:
        return []
    book, chapter, *verse = first
    v1 = verse[0] if verse else 0
    if not end:
        return [(book, chapter, v1, chapter, verse[0] if verse else 0)]
    last = place(end)
    if last is None or len(last) < 2:
        return [(book, chapter, v1, chapter, verse[0] if verse else 0)]
    other, c2, *rest = last
    v2 = rest[0] if rest else 0
    if other != book:
        # A range across two books is rare: keep both ends.
        return [(book, chapter, v1, chapter, v1), (other, c2, v2, c2, v2)]
    return [(book, chapter, v1, c2, v2)]


def mended(chunk):
    """The module's own link finder read "Ch 34:20" after "Micah 2" as a
    reference to Micah 2 and left "Ch 34:20" bare, when "Micah" was text and
    "2Ch 34:20" the reference. Put the pieces back, and return (text, refs)."""
    refs = []
    pattern = re.compile(
        r"<ref osisRef=\"[^\"]*\">([^<]*?)(\d)</ref>(Ch|Ki|Sa|Co|Th|Ti|Pe|Jo)"
        r"\s?([^;<\n]*(?:;\s?\d+[:,\d\-\s]*)*)"
    )

    def fix(match):
        label, number, short, spec = match.groups()
        book = f"{number}{NUMBERED[short]}"
        for part in spec.split(";"):
            part = part.strip()
            found = re.fullmatch(r"(\d+):([\d,\-\s]+)", part)
            if not found:
                continue
            chapter, verses = found.groups()
            for run in verses.split(","):
                run = run.strip()
                low, _, high = run.partition("-")
                if not low.isdigit() or (high and not high.isdigit()):
                    continue
                osis = f"{book}.{chapter}.{low}"
                if high:
                    osis += f"-{book}.{chapter}.{high}"
                refs.extend(passages(osis))
        return label.rstrip()

    return pattern.sub(fix, chunk), refs


def parts_of(markup):
    """Yield (depth, text, see, [passage, ...]) for each line of an entry."""
    body = re.sub(r"</?(entryFree|def)[^>]*>", "", markup)
    depth, current, pieces = 0, None, re.split(r"(<lb/>|</?list>|</?item>)", body)
    lines = []

    def close():
        nonlocal current
        if current is not None:
            lines.append(current)
        current = None

    for piece in pieces:
        if piece == "<lb/>":
            close()
            current, depth = [0, ""], 0
        elif piece == "<item>":
            close()
            current, depth = [1, ""], 1
        elif piece in ("</item>", "<list>", "</list>"):
            close()
        elif piece.strip():
            if current is None:
                current = [depth, ""]
            current[1] += piece
    close()
    for depth, chunk in lines:
        chunk, extra = mended(chunk)
        found = [p for osis, _ in PART.findall(chunk) for p in passages(osis)]
        found += extra
        see = [target for target, _ in SEE.findall(chunk)]
        text = SEE.sub("", PART.sub("", chunk))
        text = re.sub(r"<[^>]*>", "", text).replace("→", " ")
        text = " ".join(text.split()).strip(" ;,")
        text = re.sub(r"\s+([;,.])", r"\1", text)
        if len(text) > 2 and text == text.upper() and text != text.lower():
            text = title(text)
        # Names the source sets in capitals inside a line: "Also called ACHBOR".
        text = re.sub(r"\b[A-Z][A-Z'’-]{2,}\b", lambda m: title(m.group()), text)
        if text or found or see:
            yield depth, text, "; ".join(see) or None, found


def main():
    sources = Path(sys.argv[1])
    target = Path(__file__).resolve().parent.parent / "assets" / "topics.db.gz"
    with tempfile.TemporaryDirectory() as scratch:
        path = Path(scratch) / "topics.db"
        db = sqlite3.connect(path)
        db.executescript(SCHEMA)
        topics = parts = refs = 0
        names, last, dropped = {}, limits(), []
        entries = list(read_module(sources / "nave" / "Nave.zip"))
        for term, markup in entries:
            names[term] = title(term)
        for number, (term, markup) in enumerate(entries, 1):
            rows = list(parts_of(markup))
            if not rows:
                continue
            db.execute("INSERT INTO topic VALUES(?,?)", (number, names[term]))
            topics += 1
            for order, (depth, text, see, found) in enumerate(rows):
                if see:
                    see = "; ".join(names.get(each, title(each)) for each in see.split("; "))
                listed = []
                for book, c1, v1, c2, v2 in found:
                    if not real(last, book, c1, v1, c2, v2):
                        dropped.append((term, book, c1, v1, c2, v2))
                        continue
                    listed.append(
                        f"{book}.{c1}.{v1}"
                        if (c1, v1) == (c2, v2)
                        else f"{book}.{c1}.{v1}-{c2}.{v2}"
                    )
                    db.execute("INSERT OR IGNORE INTO ref VALUES(?,?,?,?,?,?)",
                               (book, c1, v1, c2, v2, number))
                    refs += 1
                db.execute("INSERT INTO part VALUES(?,?,?,?,?,?)",
                           (number, order, depth, text, see, " ".join(listed) or None))
                parts += 1
        db.commit()
        db.execute("VACUUM")
        db.close()
        target.write_bytes(gzip.compress(path.read_bytes(), 9, mtime=0))
    print(f"{topics} topics, {parts} parts, {refs} passages")
    for term, *place in dropped:
        print("  left out (not in the text):", term, place)
    print(f"wrote {target} ({target.stat().st_size / 1e3:.0f} KB)")


if __name__ == "__main__":
    main()
