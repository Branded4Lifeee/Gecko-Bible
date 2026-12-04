#!/usr/bin/env python3
"""Build assets/writings.db.gz: the New Testament-era books and book introductions.

Usage: python3 tool/build_writings.py SOURCES_DIR

This is kept apart from the main database so that adding books does not add
another copy of the large file to the repository. The app merges the two when it
first runs.
"""

import gzip
import sqlite3
import sys
import tempfile
from pathlib import Path

import import_writings as parse
from build_db import BOOKS
from book_info import INTROS, canons
from writings import WRITINGS

ASSETS = Path(__file__).resolve().parent.parent / "assets"
SCHEMA = """
CREATE TABLE book(id INTEGER PRIMARY KEY, code TEXT, name TEXT, section TEXT);
CREATE TABLE verse(book INTEGER, chapter INTEGER, ord INTEGER, label TEXT,
  heading TEXT, english TEXT, original TEXT, lang TEXT);
CREATE TABLE book_info(book INTEGER PRIMARY KEY, intro TEXT, canons TEXT);
"""
# The main database holds the books in BOOKS, then 1 Enoch and Jubilees.
CORE_CODES = [code for code, *_ in BOOKS] + ["1EN", "JUB"]


def main():
    sources = Path(sys.argv[1])
    target = ASSETS / "writings.db.gz"
    with tempfile.TemporaryDirectory() as scratch:
        path = Path(scratch) / "writings.db"
        db = sqlite3.connect(path)
        db.executescript(SCHEMA)
        for book_id, code in enumerate(CORE_CODES, 1):
            db.execute("INSERT INTO book_info VALUES(?,?,?)",
                       (book_id, INTROS[code], canons(code)))
        for book_id, work in enumerate(WRITINGS, len(CORE_CODES) + 1):
            code, name, section, parser, source, arguments, intro = work
            chapters = getattr(parse, parser)(sources / source, *arguments)
            if not chapters:
                sys.exit(f"{name}: no text found")
            db.execute("INSERT INTO book VALUES(?,?,?,?)", (book_id, code, name, section))
            db.execute("INSERT INTO book_info VALUES(?,?,?)", (book_id, intro, canons(code)))
            # The app expects chapters numbered from 1 with no gaps.
            for number, (_, verses) in enumerate(sorted(chapters.items()), 1):
                db.executemany(
                    "INSERT INTO verse VALUES(?,?,?,?,?,?,NULL,NULL)",
                    [(book_id, number, order, label, heading, text)
                     for order, (label, text, heading) in enumerate(verses)])
            words = sum(len(v[1].split()) for c in chapters.values() for v in c)
            print(f"{name}: {len(chapters)} ch, "
                  f"{sum(map(len, chapters.values()))} v, {words} words")
        db.commit()
        db.execute("VACUUM")
        db.close()
        target.write_bytes(gzip.compress(path.read_bytes(), 9, mtime=0))
    print(f"wrote {target} ({target.stat().st_size / 1e6:.1f} MB), {len(WRITINGS)} books")


if __name__ == "__main__":
    main()
