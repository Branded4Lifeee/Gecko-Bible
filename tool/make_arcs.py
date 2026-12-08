"""Every cross-reference in the app, as one small file for the arc diagram.

    python3 tool/make_arcs.py

reads the xref table of assets/bible.db.gz and writes assets/arcs.bin.gz (the
app) and docs/site/arcs.bin.gz (the website). The two are the same bytes.

Inside the gzip: the letters GBA1, the length of the header as a 32-bit
number, the header (JSON: the books in reading order with the first place of
each on the line and its chapters' verse counts), then three lists of one
entry per link: where it starts (16-bit), where it ends (16-bit, never before
the start) and how well attested it is (8 bits, 1 to 255, on a log scale of
the votes). The line has one place for each verse of the books that have links
(the 66; the Apocrypha have none); a verse the main text skips takes the
place of the nearest one.
"""

import gzip
import json
import math
import re
import sqlite3
import struct
import tempfile
from pathlib import Path

root = Path(__file__).resolve().parent.parent

with tempfile.TemporaryDirectory() as scratch:
    path = Path(scratch) / "bible.db"
    path.write_bytes(gzip.decompress((root / "assets/bible.db.gz").read_bytes()))
    db = sqlite3.connect(path)
    books = db.execute("SELECT id, code, name, section FROM book WHERE id <= 81 ORDER BY id").fetchall()
    chapters = {}  # book -> chapter -> (verses, highest number)
    for book, chapter, label in db.execute("SELECT book, chapter, label FROM verse WHERE book <= 81 AND label != '0'"):
        found = re.match(r"\d+(?:-(\d+))?", label)
        high = int((found.group(1) or found.group(0)) if found else 0)
        count, top = chapters.setdefault(book, {}).get(chapter, (0, 0))
        chapters[book][chapter] = (count + 1, max(top, high))
    rows = db.execute("SELECT book, chapter, verse, to_book, to_chapter, to_verse, votes FROM xref").fetchall()

# OpenBible's links cover the 66 books only, so the Apocrypha have no place on the line.
linked = {row[0] for row in rows} | {row[3] for row in rows}
first, header_books, total = {}, [], 0
for book, code, name, section in books:
    if book not in linked:
        continue
    counts = chapters.get(book, {})
    last = max(counts, default=0)
    first[book] = {}
    start = total
    for chapter in range(1, last + 1):
        count, top = counts.get(chapter, (0, 0))
        first[book][chapter] = (total, count, top)
        total += count
    header_books.append([code, name, section, start, total - start, [counts.get(c, (0, 0))[0] for c in range(1, last + 1)]])
assert total < 65536, total


def place(book, chapter, verse):
    start, count, top = first[book][chapter]
    return start + min(count - 1, (max(verse, 1) - 1) * count // max(top, 1))


links = []
low, high = math.log(3), math.log(max(votes for *_, votes in rows))
for book, chapter, verse, to_book, to_chapter, to_verse, votes in rows:
    a, b = sorted((place(book, chapter, verse), place(to_book, to_chapter, to_verse)))
    strength = 1 + int(254 * (math.log(max(votes, 3)) - low) / (high - low))
    links.append((a, b, strength))
links.sort()

header = json.dumps({"verses": total, "links": len(links), "books": header_books}, ensure_ascii=False, separators=(",", ":")).encode()
body = bytearray(b"GBA1" + struct.pack("<I", len(header)) + header)
body += struct.pack(f"<{len(links)}H", *(a for a, _, _ in links))
body += struct.pack(f"<{len(links)}H", *(b for _, b, _ in links))
body += bytes(w for _, _, w in links)
packed = gzip.compress(bytes(body), 9, mtime=0)
for target in (root / "assets/arcs.bin.gz", root / "docs/site/arcs.bin.gz"):
    target.write_bytes(packed)
print(f"{len(links)} links over {total} verses in {len(header_books)} books: {len(packed) / 1e6:.2f} MB")
