#!/usr/bin/env python3
"""Build assets/writings.db.gz: the New Testament-era books and book introductions.

Usage: python3 tool/build_writings.py SOURCES_DIR

This is kept apart from the main database so that adding books does not add
another copy of the large file to the repository. The app merges the two when it
first runs.
"""

import gzip
import re
import sqlite3
import sys
import tempfile
from pathlib import Path

import import_writings as parse
from import_names import names
from build_db import BOOKS
from editor_refs import mentioned, references
from book_dates import DATES, years
from book_info import INTROS, canons
from writings import WRITINGS

ASSETS = Path(__file__).resolve().parent.parent / "assets"
SCHEMA = """
CREATE TABLE book(id INTEGER PRIMARY KEY, code TEXT, name TEXT, section TEXT);
CREATE TABLE verse(book INTEGER, chapter INTEGER, ord INTEGER, label TEXT,
  heading TEXT, english TEXT, original TEXT, lang TEXT);
CREATE TABLE book_info(book INTEGER PRIMARY KEY, intro TEXT, canons TEXT,
  date TEXT, year_from INTEGER, year_to INTEGER);
CREATE TABLE link(book INTEGER, chapter INTEGER, verse INTEGER,
  to_book INTEGER, to_chapter INTEGER, to_verse INTEGER, to_end INTEGER,
  loose INTEGER);
CREATE TABLE note(book INTEGER, chapter INTEGER, verse INTEGER, body TEXT);
CREATE TABLE guess(book INTEGER, chapter INTEGER, verse INTEGER, name INTEGER);
CREATE TABLE name(id INTEGER PRIMARY KEY, name TEXT, kind TEXT, summary TEXT,
  latitude REAL, longitude REAL);
CREATE TABLE mention(book INTEGER, chapter INTEGER, verse INTEGER, name INTEGER);
"""
# The main database holds the books in BOOKS, then 1 Enoch and Jubilees.
CORE_CODES = [code for code, *_ in BOOKS] + ["1EN", "JUB"]


def core_verses():
    """Every (book id, chapter, verse) in the main database."""
    with tempfile.TemporaryDirectory() as scratch:
        path = Path(scratch) / "bible.db"
        path.write_bytes(gzip.decompress((ASSETS / "bible.db.gz").read_bytes()))
        db = sqlite3.connect(path)
        found = {(book, chapter, int(label)) for book, chapter, label in
                 db.execute("SELECT book, chapter, label FROM verse")
                 if label.isdigit()}
        db.close()
        return found


def ordinary_words():
    """Words the main Bible text uses in lower case."""
    with tempfile.TemporaryDirectory() as scratch:
        path = Path(scratch) / "bible.db"
        path.write_bytes(gzip.decompress((ASSETS / "bible.db.gz").read_bytes()))
        db = sqlite3.connect(path)
        words = set()
        for (text,) in db.execute("SELECT english FROM verse WHERE book <= 81"):
            words.update(re.findall(r"(?<![A-Za-z])[a-z]+", text))
        db.close()
        return words


def match_names(db, first_book):
    """Match people and places in the later books by spelling alone.

    Only names that are not ordinary words, and where one entry clearly
    accounts for most Bible mentions of that spelling, are used.
    """
    counts = {}
    for name_id, name, kind, total in db.execute(
            "SELECT name.id, name.name, kind, COUNT(*) FROM name "
            "JOIN mention ON mention.name = name.id GROUP BY name.id"):
        if kind != "Other":
            counts.setdefault(name, []).append((total, name_id))
    ordinary, chosen = ordinary_words(), {}
    for name, entries in counts.items():
        total, best = max(entries)
        if (len(name) > 2 and name.lower() not in ordinary
                and total >= 3 and total >= 0.8 * sum(n for n, _ in entries)):
            chosen[name] = best
    rows = set()
    for book, chapter, label, text in db.execute(
            "SELECT book, chapter, label, english FROM verse WHERE book >= ?",
            (first_book,)):
        if label.isdigit():
            for word in re.findall(r"(?<![A-Za-z])[A-Z][a-z]+", text):
                if word in chosen:
                    rows.add((book, chapter, int(label), chosen[word]))
    db.executemany("INSERT INTO guess VALUES(?,?,?,?)", sorted(rows))
    return len(rows)


def main():
    sources = Path(sys.argv[1])
    target = ASSETS / "writings.db.gz"
    known, skipped = core_verses(), 0
    with tempfile.TemporaryDirectory() as scratch:
        path = Path(scratch) / "writings.db"
        db = sqlite3.connect(path)
        db.executescript(SCHEMA)
        for book_id, code in enumerate(CORE_CODES, 1):
            db.execute("INSERT INTO book_info VALUES(?,?,?,?,?,?)",
                       (book_id, INTROS[code], canons(code), DATES[code], *years(code)))
        for book_id, work in enumerate(WRITINGS, len(CORE_CODES) + 1):
            code, name, section, parser, source, arguments, intro = work
            parse.WIKI_NOTES.clear()
            chapters = getattr(parse, parser)(sources / source, *arguments)
            if not chapters:
                sys.exit(f"{name}: no text found")
            db.execute("INSERT INTO book VALUES(?,?,?,?)", (book_id, code, name, section))
            db.execute("INSERT INTO book_info VALUES(?,?,?,?,?,?)",
                       (book_id, intro, canons(code), DATES[code], *years(code)))
            numbers = {old: new for new, old in enumerate(sorted(chapters), 1)}
            notes = list(getattr(chapters, "notes", []))
            # Take Wikisource footnote markers out of the text, keeping notes.
            for chapter, verses in chapters.items():
                for verse in verses:
                    marks = parse.MARKER.findall(verse[1] + (verse[2] or ""))
                    notes += [(chapter, verse[0], parse.WIKI_NOTES[mark])
                              for mark in marks if mark in parse.WIKI_NOTES]
                    verse[1] = parse.MARKER.sub("", verse[1]).strip()
                    if verse[2]:
                        verse[2] = parse.MARKER.sub("", verse[2]).strip()
            # The app expects chapters numbered from 1 with no gaps.
            for number, (_, verses) in enumerate(sorted(chapters.items()), 1):
                db.executemany(
                    "INSERT INTO verse VALUES(?,?,?,?,?,?,NULL,NULL)",
                    [(book_id, number, order, label, heading, text)
                     for order, (label, text, heading) in enumerate(verses)])
            links = {}
            for chapter, label, body in notes:
                if not label.isdigit() or chapter not in numbers:
                    continue
                here = (book_id, numbers[chapter], int(label))
                db.execute("INSERT INTO note VALUES(?,?,?,?)", (*here, body))
                opening = references(body)
                for to, to_chapter, to_verse, end in opening + mentioned(body):
                    found = (CORE_CODES.index(to) + 1, to_chapter, to_verse)
                    if found not in known:
                        skipped += 1
                        continue
                    if end is not None and end <= to_verse:
                        end = None
                    loose = int((to, to_chapter, to_verse, end) not in opening
                                and not any(o[:3] == (to, to_chapter, to_verse)
                                            for o in opening))
                    key = (*here, *found)
                    if key not in links or loose < links[key][1]:
                        links[key] = (end, loose)
            db.executemany("INSERT INTO link VALUES(?,?,?,?,?,?,?,?)",
                           [(*key, *value) for key, value in sorted(links.items())])
            words = sum(len(v[1].split()) for c in chapters.values() for v in c)
            print(f"{name}: {len(chapters)} ch, "
                  f"{sum(map(len, chapters.values()))} v, {words} words")
        tipnr = next((sources / "tipnr").glob("TIPNR*.txt"))
        for name_id, (name, kind, summary, refs, position) in enumerate(names(tipnr), 1):
            db.execute("INSERT INTO name VALUES(?,?,?,?,?,?)",
                       (name_id, name, kind, summary, *(position or (None, None))))
            db.executemany("INSERT INTO mention VALUES(?,?,?,?)",
                           [(*ref, name_id) for ref in sorted(refs)])
        guessed = match_names(db, len(CORE_CODES) + 1)
        print("matched names:", guessed,
              "in books:", db.execute("SELECT COUNT(DISTINCT book) FROM guess").fetchone()[0])
        print("notes:", db.execute("SELECT COUNT(*) FROM note").fetchone()[0],
              "in books:", db.execute("SELECT COUNT(DISTINCT book) FROM note").fetchone()[0])
        print("names:", db.execute("SELECT COUNT(*) FROM name").fetchone()[0],
              "mentions:", db.execute("SELECT COUNT(*) FROM mention").fetchone()[0])
        print("links:", db.execute("SELECT COUNT(*) FROM link").fetchone()[0],
              "in books:", db.execute("SELECT COUNT(DISTINCT book) FROM link").fetchone()[0],
              "pointing nowhere:", skipped)
        db.commit()
        db.execute("VACUUM")
        db.close()
        target.write_bytes(gzip.compress(path.read_bytes(), 9, mtime=0))
    print(f"wrote {target} ({target.stat().st_size / 1e6:.1f} MB), {len(WRITINGS)} books")


if __name__ == "__main__":
    main()
