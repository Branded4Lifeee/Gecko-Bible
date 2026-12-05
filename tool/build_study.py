#!/usr/bin/env python3
"""Build assets/study.db.gz: a second commentary and a second dictionary.

Usage: python3 tool/build_study.py SOURCES_DIR

SOURCES_DIR holds the unzipped CrossWire SWORD modules JFB (in jfb/) and Smith
(in smith/), both public domain.
"""

import gzip
import sqlite3
import struct
import sys
import tempfile
import zlib
from pathlib import Path

from build_db import BOOKS
from import_study import plain

ASSETS = Path(__file__).resolve().parent.parent / "assets"


def commentary(folder, testament, books):
    """Yield (book, chapter, verse, text) from a SWORD zCom4 testament."""
    base = folder / "modules/comments/zcom/jfb" / testament
    blocks = list(struct.iter_unpack("<III", base.with_suffix(".bzs").read_bytes()))
    index = list(struct.iter_unpack("<III", base.with_suffix(".bzv").read_bytes()))
    packed = base.with_suffix(".bzz").read_bytes()
    expected = 2 + sum(1 + len(counts) + sum(counts) for _, counts in books)
    if len(index) != expected:
        raise ValueError(f"{testament}: {len(index)} entries, expected {expected}")
    cache, position = {}, 2
    for book, counts in books:
        position += 1  # book introduction
        for chapter, count in enumerate(counts, 1):
            position += 1  # chapter introduction
            previous = None
            for verse in range(1, count + 1):
                entry = index[position]
                position += 1
                block, start, size = entry
                if not size or entry == previous:
                    continue
                previous = entry
                if block not in cache:
                    offset, length, _ = blocks[block]
                    cache[block] = zlib.decompress(packed[offset:offset + length])
                text = plain(cache[block][start:start + size].decode("utf-8", "replace"))
                if text:
                    yield book, chapter, verse, text


def dictionary(folder):
    """Yield (term, body) from the SWORD RawLD Smith module."""
    base = folder / "modules/lexdict/rawld/smith"
    data = (base / "smith.dat").read_bytes()
    for offset, size in struct.iter_unpack("<IH", (base / "smith.idx").read_bytes()):
        entry = data[offset:offset + size]
        term, _, body = entry.partition(b"\n")
        try:
            text = body.decode("utf-8")
        except UnicodeDecodeError:
            text = body.decode("cp1252", "replace")
        text = plain(text.rstrip("\0"))
        if text:
            yield term.decode("utf-8", "replace").strip(), text


def main():
    sources = Path(sys.argv[1])
    with tempfile.TemporaryDirectory() as scratch:
        main_db = Path(scratch) / "bible.db"
        main_db.write_bytes(gzip.decompress((ASSETS / "bible.db.gz").read_bytes()))
        bible = sqlite3.connect(main_db)
        protestant = [book_id for book_id, (_, _, section, *_) in
                      enumerate(BOOKS, 1) if section != "Apocrypha"]
        path = Path(scratch) / "study.db"
        db = sqlite3.connect(path)
        db.executescript("""
            CREATE TABLE jfb(book INTEGER, chapter INTEGER, verse INTEGER, body TEXT);
            CREATE TABLE smith(term TEXT, body TEXT);
        """)
        for testament, books in (("ot", protestant[:39]), ("nt", protestant[39:])):
            counts = [(book, [row[0] for row in bible.execute(
                "SELECT MAX(CAST(label AS INTEGER)) FROM verse WHERE book=? "
                "GROUP BY chapter ORDER BY chapter", (book,))]) for book in books]
            db.executemany("INSERT INTO jfb VALUES(?,?,?,?)",
                           commentary(sources / "jfb", testament, counts))
        db.executemany("INSERT INTO smith VALUES(?,?)",
                       dictionary(sources / "smith"))
        for table in ("jfb", "smith"):
            print(table, db.execute(f"SELECT COUNT(*) FROM {table}").fetchone()[0])
        for row in db.execute("SELECT * FROM jfb WHERE book=1 AND verse=1 LIMIT 1"):
            print(row[:3], row[3][:600])
        for row in db.execute("SELECT * FROM smith WHERE term LIKE 'AAR%' LIMIT 2"):
            print(row[0], "|", row[1][:200])
        db.commit()
        db.execute("VACUUM")
        db.close()
        bible.close()
        target = ASSETS / "study.db.gz"
        target.write_bytes(gzip.compress(path.read_bytes(), 9, mtime=0))
        print(f"wrote {target} ({target.stat().st_size / 1e6:.1f} MB)")


if __name__ == "__main__":
    main()
