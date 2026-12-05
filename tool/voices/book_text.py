"""The text exactly as the app shows it, read from the databases it ships."""

import gzip
import sqlite3
import tempfile
from dataclasses import dataclass
from pathlib import Path

ASSETS = Path(__file__).resolve().parents[2] / "assets"


@dataclass
class Verse:
    ord: int
    label: str
    heading: str
    text: str


@dataclass
class Book:
    id: int
    code: str
    name: str
    section: str
    chapters: dict  # number -> [Verse]


def _open(name, folder):
    path = Path(folder) / name
    path.write_bytes(gzip.decompress((ASSETS / f"{name}.gz").read_bytes()))
    return sqlite3.connect(path)


def load():
    """Every book by its code, merged as the app merges them on first start."""
    with tempfile.TemporaryDirectory() as folder:
        books = {}
        by_id = {}
        verses = {}
        for name in ("bible.db", "writings.db"):
            db = _open(name, folder)
            for id_, code, title, section in db.execute("SELECT id, code, name, section FROM book"):
                by_id[id_] = books[code] = Book(id_, code, title, section, {})
            rows = {}
            for book, chapter, ord_, label, heading, text in db.execute(
                    "SELECT book, chapter, ord, label, heading, english FROM verse ORDER BY book, chapter, ord"):
                rows.setdefault(book, []).append((chapter, Verse(ord_, label or "", heading or "", text or "")))
            # The smaller database replaces whole books of the larger one.
            verses.update(rows)
            db.close()
        for id_, rows in verses.items():
            for chapter, verse in rows:
                by_id[id_].chapters.setdefault(chapter, []).append(verse)
        return books
