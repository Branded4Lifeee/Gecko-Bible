"""Writes docs/site/data.js: what the website shows, taken from the app's own data.

    python3 tool/make_site_data.py <voice-samples folder>

The folder is the "voice-samples" download of the Voices workflow; Psalm 23 on
the page uses its letter timings, and docs/site/audio/psalm23.mp3 is the sound
from the same sample.
"""

import gzip
import json
import re
import sqlite3
import sys
import tempfile
from pathlib import Path

root = Path(__file__).resolve().parent.parent
voices = Path(sys.argv[1])
work = tempfile.TemporaryDirectory()


def unpack(name):
    path = Path(work.name) / name
    path.write_bytes(gzip.decompress((root / "assets" / f"{name}.gz").read_bytes()))
    return sqlite3.connect(path)


b = unpack("bible.db")
w = unpack("writings.db")


# How to say the words of the two verses on the page, for an English reader.
SAID = {
    "hebrew": ["bay-ray-SHEET", "ba-RA", "el-o-HEEM", "et", "ha-sha-MA-yim", "ve-ET", "ha-A-rets"],
    "greek": ["en", "ar-KHAY", "ayn", "ho", "LO-gos", "kye", "ho", "LO-gos", "ayn",
              "pros", "ton", "the-ON", "kye", "the-OS", "ayn", "ho", "LO-gos"],
}
# Little words that have no plain English twin.
SENSE = {
    "(marks the object)": "It has no English word. It points to what was acted on.",
    "and (marks the object)": "It means “and”, and points to what was acted on.",
    "(the)": "It means “the”, which English leaves out here.",
}


def verses(book, chapter):
    source = w if w.execute("select 1 from verse where book=? limit 1", (book,)).fetchone() else b
    return source.execute(
        "select label, english, original from verse where book=? and chapter=? order by ord", (book, chapter)
    ).fetchall()


books = {}
for book, name, section in b.execute("select id, name, section from book"):
    books[book] = [name, section]
for book, name, section in w.execute("select id, name, section from book"):
    books[book] = [name, section]
info = {r[0]: r[1:] for r in w.execute("select book, intro, canons, date from book_info")}
by_name = {v[0]: k for k, v in books.items()}
def length(i):
    return len(verses_by_book(i))


def verses_by_book(i):
    source = w if w.execute("select 1 from verse where book=? limit 1", (i,)).fetchone() else b
    return source.execute("select english from verse where book=?", (i,)).fetchall()


shelf = [[books[i][0], books[i][1], info[i][1], info[i][2], info[i][0],
          sum(len(r[0] or "") for r in verses_by_book(i))] for i in sorted(books)]


def reference(text):
    name, _, spot = text.rpartition(" ")
    chapter, _, verse = spot.partition(":")
    name = {"Psalm": "Psalms"}.get(name, name)
    rows = verses(by_name[name], int(chapter))
    return next(r[1] for r in rows if r[0] == verse)


def whole(text):
    # A verse cut from a longer speech keeps a quotation mark with no partner.
    for opening, closing in (("“", "”"), ("‘", "’")):
        if closing == "”" and text.count(closing) > text.count(opening):
            text = text.rstrip(closing)
        if closing == "”" and text.count(opening) > text.count(closing):
            text = text.lstrip(opening)
    return text


# Words under a verse.
def words(book, chapter, verse):
    out = []
    for text, translit, gloss, strong in b.execute(
        "select text, translit, gloss, strong from word where book=? and chapter=? and verse=? order by pos",
        (book, chapter, verse),
    ):
        entry = b.execute("select lemma, translit, gloss from lexicon where strong=?", (strong,)).fetchone()
        count = b.execute("select count(*) from word where strong=?", (strong,)).fetchone()[0]
        tidy = lambda s: re.sub(r"\s+", " ", s).strip()
        out.append({
            "w": text.rstrip(".,;·"),
            "say": translit,
            "is": tidy(gloss).replace("<obj.>", "(marks the object)").replace("<the>", "(the)"),
            "root": entry[0] if entry else "",
            "rootIs": ("object marker" if entry and entry[2] == "[Obj.]" else entry[2]) if entry else "",
            "uses": count,
        })
    return out


original = {
    "hebrew": {"ref": "Genesis 1:1", "english": reference("Genesis 1:1"), "words": words(1, 1, 1)},
    "greek": {"ref": "John 1:1", "english": reference("John 1:1"), "words": words(by_name["John"], 1, 1)},
}
for language, passage in original.items():
    assert len(passage["words"]) == len(SAID[language]), language
    for word, said in zip(passage["words"], SAID[language]):
        word["say"] = said
        sense = word["is"].rstrip(".,;")
        word["is"] = SENSE.get(sense, f"Here it means “{sense.replace('[', '').replace(']', '')}”.")

# Cross-references: the best attested links between chapters of the 66.
canon = [i for i in sorted(books) if i <= 39 or 55 <= i <= 81]
start, total, spans = {}, 0, []
for book in canon:
    chapters = b.execute("select max(chapter) from verse where book=?", (book,)).fetchone()[0]
    start[book] = total
    spans.append([books[book][0], total, chapters, 0 if book <= 39 else 1])
    total += chapters
strength = {}
for book, chapter, to_book, to_chapter, votes in b.execute(
    "select book, chapter, to_book, to_chapter, votes from xref"
):
    if book in start and to_book in start:
        pair = tuple(sorted((start[book] + chapter - 1, start[to_book] + to_chapter - 1)))
        if pair[0] != pair[1]:
            strength[pair] = strength.get(pair, 0) + votes
top = sorted(strength, key=strength.get, reverse=True)[:1500]
links = {
    "chapters": total,
    "count": b.execute("select count(*) from xref").fetchone()[0],
    "books": spans,
    "arcs": [n for pair in sorted(top, key=lambda p: p[1] - p[0]) for n in pair],
}

# Map: the lands of Acts 13 and 14.
shapes = json.load(gzip.open(root / "assets/map.json.gz"))
WEST, EAST, SOUTH, NORTH = 19.0, 40.0, 27.5, 41.5


def inside(line):
    points = list(zip(line[::2], line[1::2]))
    runs, run = [], []
    for x, y in points:
        if WEST - 1 <= x <= EAST + 1 and SOUTH - 1 <= y <= NORTH + 1:
            run += [round(x, 2), round(y, 2)]
        else:
            if len(run) >= 4:
                runs.append(run)
            run = []
    if len(run) >= 4:
        runs.append(run)
    return runs


land = {kind: [run for line in shapes[kind] for run in inside(line)] for kind in ("coast", "river", "lake")}
acts = by_name["Acts"]
journey = []
# The stops of the journey told in Acts 13:1-14, in order.
for name, verse, label in (
    ("Antioch", "1", "Antioch"), ("Seleucia", "4", "Seleucia"), ("Salamis", "5", "Salamis"),
    ("Paphos", "6", "Paphos"), ("Perga", "13", "Perga"), ("Pisidia", "14", "Pisidian Antioch"),
):
    row = w.execute(
        "select n.latitude, n.longitude from mention m join name n on n.id=m.name "
        "where m.book=? and m.chapter=13 and m.verse=? and n.name=? and n.latitude is not null",
        (acts, int(verse), name),
    ).fetchone()
    assert row, (name, verse)
    text = reference(f"Acts 13:{verse}")
    journey.append({"name": label, "lat": round(row[0], 3), "lon": round(row[1], 3), "verse": f"Acts 13:{verse}", "text": whole(text)})
map_ = {"bounds": [WEST, SOUTH, EAST, NORTH], **land, "places": journey}

feelings = [
    ("Anxious", "Philippians 4:6"),
    ("Afraid", "Isaiah 41:10"),
    ("Grieving", "Matthew 5:4"),
    ("Tired", "Matthew 11:28"),
    ("Lonely", "Deuteronomy 31:8"),
    ("Thankful", "Psalm 100:4"),
]
guide_source = (root / "lib/guide/guide_content.dart").read_text()
for feeling, ref in feelings:
    block = guide_source[guide_source.index(f"'{feeling}'"):]
    block = block[: block.index("),\n  Feeling(") if "),\n  Feeling(" in block else None]
    assert f"'{ref}'" in block, (feeling, ref)
guide = [{"feeling": f, "ref": r, "text": whole(reference(r))} for f, r in feelings]

# Psalm 23 with the moment of every letter, as made for the app.
times = json.loads((voices / "af_heart/PSA-23.times.json").read_text())["verses"]
psalm = verses(by_name["Psalms"], 23)
listen = []
for verse in times:
    label, english, _ = psalm[verse["o"]]
    marks, at = [], 0
    marks.append(verse["s"])
    for step in verse["d"][1:]:
        marks.append(marks[-1] + step)
    assert len(marks) == len(english)
    listen.append({"n": label, "text": english, "t": marks, "e": verse["e"]})

data = {"shelf": shelf, "original": original, "links": links, "map": map_, "guide": guide, "psalm": listen}
(root / "docs/site/data.js").write_text(
    "const DATA = " + json.dumps(data, ensure_ascii=False, separators=(",", ":")) + ";\n"
)
