#!/usr/bin/env python3
"""Build assets/peshitta.db.gz: the Syriac Bible and Murdock's English.

Usage: python3 tool/build_peshitta.py SOURCES_DIR [report]

SOURCES_DIR holds Peshitta.zip and Murdock.zip, the CrossWire SWORD modules
(https://www.crosswire.org/ftpmirror/pub/sword/packages/rawzip/). They are read
with pysword (pip install pysword).

- Peshitta: the Syriac Peshitta as the British and Foreign Bible Society
  printed it in 1905, 39 Old Testament and 27 New Testament books, unpointed.
  Public domain.
- Murdock: James Murdock's literal English of the Syriac New Testament (1852).
  Public domain.

Both use the King James numbering, which is the app's, so a verse is found by
book, chapter and verse. The table `verse(book, chapter, verse, syriac,
english)` has no English for the Old Testament: the app shows its own English
beside it, and says that it is not a translation of the Syriac.
"""

import gzip
import re
import sqlite3
import sys
import tempfile
from pathlib import Path

from pysword.modules import SwordModules

from build_db import BOOKS

ASSETS = Path(__file__).resolve().parent.parent / "assets"
SCHEMA = """
CREATE TABLE verse(book INTEGER, chapter INTEGER, verse INTEGER, syriac TEXT,
  english TEXT, PRIMARY KEY(book, chapter, verse)) WITHOUT ROWID;
"""
# The app's book ids run Old Testament (1-39), Apocrypha (40-54), New Testament (55-81).
OT_FIRST, NT_FIRST = 1, 55


def book_id(testament, index):
    first = OT_FIRST if testament == "ot" else NT_FIRST
    code, _, section, _ = BOOKS[first - 1 + index]
    assert section == ("Old Testament" if testament == "ot" else "New Testament"), code
    return first + index


def read(path, module):
    mods = SwordModules(str(path))
    mods.parse_modules()
    bible = mods.get_bible_from_module(module)
    result = {}
    for testament, books in bible.get_structure().get_books().items():
        for index, book in enumerate(books):
            number = book_id(testament, index)
            for chapter, length in enumerate(book.chapter_lengths, 1):
                for verse in range(1, length + 1):
                    text = bible.get(books=[book.osis_name], chapters=[chapter], verses=[verse], clean=True)
                    result[number, chapter, verse] = clean(text)
    return result


def clean(text):
    text = re.sub(r"<[^>]*>", "", text)  # any markup left over
    text = re.sub(r"\{[^}]*\}", "", text)
    text = text.replace("\x0f", "\u2014")  # Murdock's dash, as the module stores it
    text = re.sub(r"\s*\u2020", "", text)  # a note mark with nothing to point to
    text = re.sub(r"\[\s+", "[", re.sub(r"\s+\]", "]", text))
    return " ".join(text.split())


MEM = "\u0721"  # the module has a Latin V where Hebrews 6:20 to 10:37 end a word in mem


def main():
    sources = Path(sys.argv[1])
    syriac = read(sources / "Peshitta.zip", "Peshitta")
    english = read(sources / "Murdock.zip", "Murdock")
    syriac = {key: text.replace("V", MEM) for key, text in syriac.items()}
    # Mark 9:49 carries verse 50 inside it, after its own number.
    first, _, second = syriac[56, 9, 49].partition(" 50 ")
    syriac[56, 9, 49], syriac[56, 9, 50] = first.strip(), second.strip()
    report = []
    rows = []
    for key in sorted(syriac):
        text = syriac[key]
        if not text:
            report.append(f"no Syriac at {key}")
            continue
        rows.append((*key, text, english.get(key) or None))
    stray = [key for key in english if key not in syriac]
    if stray:
        report.append(f"Murdock verses with no Syriac verse: {len(stray)} (first {stray[:5]})")
    missing = [key for key, text in english.items() if not text]
    report.append(f"Murdock verses empty: {len(missing)} (first {missing[:8]})")
    with tempfile.TemporaryDirectory() as scratch:
        path = Path(scratch) / "peshitta.db"
        db = sqlite3.connect(path)
        db.executescript(SCHEMA)
        db.executemany("INSERT INTO verse VALUES(?,?,?,?,?)", rows)
        db.commit()
        db.execute("VACUUM")
        db.close()
        target = ASSETS / "peshitta.db.gz"
        target.write_bytes(gzip.compress(path.read_bytes(), 9, mtime=0))
    print(f"wrote {target} ({target.stat().st_size / 1e6:.1f} MB): {len(rows)} verses, "
          f"{sum(1 for row in rows if row[4])} with English")
    print("\n".join(report))
    if len(sys.argv) > 2:
        Path(sys.argv[2]).write_text("\n".join(report) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
