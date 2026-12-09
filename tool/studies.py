"""Ready-made studies for the website: each one is a reading list that the app
can open from a code (see lib/data/study_share.dart for the format).

    python3 tool/studies.py        prints every study and checks its places

build_site_pages.py calls cards() to fill the Studies page. Places are checked
against the books in the app, so a code never points at a chapter that is not
there.
"""

import base64
import gzip
import html
import json
import sqlite3
import tempfile
from pathlib import Path

root = Path(__file__).resolve().parent.parent


def open_db(name):
    folder = tempfile.mkdtemp()
    target = Path(folder) / "db"
    target.write_bytes(gzip.decompress((root / "assets" / name).read_bytes()))
    return sqlite3.connect(target)


_bible = open_db("bible.db.gz")
_writings = open_db("writings.db.gz")
_books = {}
for _db in (_bible, _writings):
    for _id, _code, _name in _db.execute("SELECT id, code, name FROM book"):
        _books[_name] = (_db, _id, _code)
        _books[_code] = (_db, _id, _code)

# (title, what it is, what it is for, [places]). A place is (book, chapter) for
# a whole chapter or (book, chapter, verse) for one verse; a book alone is the
# whole book. Books are named as the app names them, or by their short code.
STUDIES = [
    (
        "Advent in seven readings",
        "Seven chapters that lead from the promise to the birth.",
        [("Isaiah", 9), ("Isaiah", 11), ("Isaiah", 40), ("Micah", 5), ("Matthew", 1), ("Luke", 1), ("Luke", 2)],
    ),
    (
        "Easter morning in the four Gospels",
        "The same morning as Matthew, Mark, Luke and John tell it.",
        [("Matthew", 28), ("Mark", 16), ("Luke", 24), ("John", 20)],
    ),
    (
        "The seven “I am” sayings",
        "What Jesus says about himself in John, one verse each.",
        [("John", 6, 35), ("John", 8, 12), ("John", 10, 9), ("John", 10, 11), ("John", 11, 25), ("John", 14, 6), ("John", 15, 1)],
    ),
    (
        "Psalms for hard days",
        "Seventeen psalms to turn to when words are hard to find.",
        [("Psalms", n) for n in (3, 13, 22, 23, 27, 31, 34, 42, 43, 46, 51, 62, 77, 91, 121, 130, 139)],
    ),
    (
        "The Sermon on the Mount",
        "Three chapters of Matthew, from the Beatitudes to the two builders.",
        [("Matthew", 5), ("Matthew", 6), ("Matthew", 7)],
    ),
    (
        "Parables of the kingdom",
        "The chapters where Jesus tells most of his parables.",
        [("Mark", 4), ("Matthew", 13), ("Matthew", 18), ("Matthew", 20), ("Matthew", 22), ("Matthew", 25), ("Luke", 15)],
    ),
    (
        "Hebrews, a chapter a day",
        "All thirteen chapters of the letter to the Hebrews.",
        [("Hebrews", n) for n in range(1, 14)],
    ),
    (
        "Passover and the Last Supper",
        "From the first Passover in Egypt to the supper in the upper room.",
        [("Exodus", 12), ("Deuteronomy", 16), ("Luke", 22), ("John", 13), ("1 Corinthians", 11)],
    ),
    (
        "Hanukkah",
        "The story of the cleansed temple in the books of Maccabees, in Josephus, and the feast Jesus attended.",
        [("1MA", 4), ("2MA", 10), ("AJ12", 7), ("John", 10)],
    ),
    (
        "The watchers and the Flood",
        "Genesis 6 beside the books that tell more, and the letter of Jude, which quotes one of them.",
        [("Genesis", 6), ("1EN", 6), ("1EN", 7), ("JUB", 5), ("Jude",)],
    ),
]


def resolve(place):
    book, *rest = place
    db, ident, code = _books[book]
    chapter = rest[0] if rest else 0
    verse = rest[1] if len(rest) > 1 else 0
    count = db.execute("SELECT MAX(chapter) FROM verse WHERE book = ?", (ident,)).fetchone()[0]
    assert count and chapter <= count, f"{book} {chapter}: the book has {count} chapters"
    if verse:
        found = db.execute(
            "SELECT 1 FROM verse WHERE book = ? AND chapter = ? AND CAST(label AS INTEGER) = ?",
            (ident, chapter, verse)).fetchone()
        assert found, f"{book} {chapter}:{verse} does not exist"
    return code, chapter, verse


def code_of(title, places):
    study = {
        "geckoStudy": 1,
        "kind": "list",
        "title": title,
        "entries": [list(resolve(place)) for place in places],
    }
    raw = json.dumps(study, separators=(",", ":"), ensure_ascii=False).encode()
    return "gecko-study:" + base64.urlsafe_b64encode(gzip.compress(raw, 9, mtime=0)).decode()


def label(place):
    book, *rest = place
    name = _books[book][0].execute("SELECT name FROM book WHERE id = ?", (_books[book][1],)).fetchone()[0]
    if name.startswith(("Antiquities", "Jewish War")):
        name = name.replace(", Book ", " ")
        return f"{name}:{rest[0]}"
    if not rest:
        return name
    return f"{name} {rest[0]}" + (f":{rest[1]}" if len(rest) > 1 else "")


def cards():
    out = []
    for number, (title, about, places) in enumerate(STUDIES, 1):
        code = code_of(title, places)
        places_text = ", ".join(label(p) for p in places)
        out.append(
            f'<article class="study" id="study-{number}">\n'
            f'  <h2>{html.escape(title)}</h2>\n'
            f'  <p>{html.escape(about)}</p>\n'
            f'  <p class="places">{html.escape(places_text)}</p>\n'
            f'  <div class="copy"><button type="button" class="btn small" data-copy="study-code-{number}">Copy the code</button>'
            f'<span class="copied" role="status" aria-live="polite"></span></div>\n'
            f'  <textarea id="study-code-{number}" class="code" readonly rows="2" aria-label="Code for {html.escape(title, quote=True)}">{code}</textarea>\n'
            f'</article>')
    return "\n".join(out)


if __name__ == "__main__":
    for title, about, places in STUDIES:
        code = code_of(title, places)
        print(f"{title}: {len(places)} places, {len(code)} characters")
