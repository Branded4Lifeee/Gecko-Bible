"""Build assets/bible.db.gz from downloaded sources.

Usage: python3 tool/build_db.py <sources-dir>
The directory holds: engbsb/ and eng-web/ (eBible USFM), morphhb/ and SBLGNT/
(git clones), xref/cross_references.txt (OpenBible.info), STEPBible-Data/
(git clone), enoch/pg77935.txt (Gutenberg), jub/1.htm..50.htm (CCEL), and the
unzipped SWORD modules mhcc/ and easton/ (CrossWire).
Standard library only.
"""

import gzip
import re
import sqlite3
import sys
import tempfile
import xml.etree.ElementTree as ET
from collections import defaultdict
from pathlib import Path

import import_study as study

# (USFM code, OSIS code or None, section). Order here is the order in the app.
OT = "GEN:Gen EXO:Exod LEV:Lev NUM:Num DEU:Deut JOS:Josh JDG:Judg RUT:Ruth 1SA:1Sam 2SA:2Sam 1KI:1Kgs 2KI:2Kgs 1CH:1Chr 2CH:2Chr EZR:Ezra NEH:Neh EST:Esth JOB:Job PSA:Ps PRO:Prov ECC:Eccl SNG:Song ISA:Isa JER:Jer LAM:Lam EZK:Ezek DAN:Dan HOS:Hos JOL:Joel AMO:Amos OBA:Obad JON:Jonah MIC:Mic NAM:Nah HAB:Hab ZEP:Zeph HAG:Hag ZEC:Zech MAL:Mal"
APOCRYPHA = "TOB JDT ESG WIS SIR BAR DAG 1MA 2MA 1ES MAN PS2 3MA 2ES 4MA"
NT = "MAT:Matt MRK:Mark LUK:Luke JHN:John ACT:Acts ROM:Rom 1CO:1Cor 2CO:2Cor GAL:Gal EPH:Eph PHP:Phil COL:Col 1TH:1Thess 2TH:2Thess 1TI:1Tim 2TI:2Tim TIT:Titus PHM:Phlm HEB:Heb JAS:Jas 1PE:1Pet 2PE:2Pet 1JN:1John 2JN:2John 3JN:3John JUD:Jude REV:Rev"

BOOKS = (
    [(*pair.split(":"), "Old Testament", "engbsb") for pair in OT.split()]
    + [(code, None, "Apocrypha", "eng-web") for code in APOCRYPHA.split()]
    + [(*pair.split(":"), "New Testament", "engbsb") for pair in NT.split()]
)

SCHEMA = """
CREATE TABLE book(id INTEGER PRIMARY KEY, code TEXT, name TEXT, section TEXT);
CREATE TABLE verse(book INTEGER, chapter INTEGER, ord INTEGER, label TEXT,
  heading TEXT, english TEXT, original TEXT, lang TEXT,
  PRIMARY KEY(book, chapter, ord)) WITHOUT ROWID;
CREATE TABLE xref(book INTEGER, chapter INTEGER, verse INTEGER,
  to_book INTEGER, to_chapter INTEGER, to_verse INTEGER, to_end TEXT,
  votes INTEGER);
"""

MIN_VOTES = 3
SKIPPED_MARKERS = re.compile(r"\\(id|ide|h|toc\d|mt\d?|ms\d?|mr|r|rem|cl|cp|qa|sp|ip|is\d?|ili\d?)\b")


def clean(text):
    """Strip USFM notes and inline markers, leaving readable text."""
    text = re.sub(r"\\(f|x)\s.*?\\\1\*", "", text)
    text = re.sub(r"\|[^\\]*?(?=\\\+?\w+\*)", "", text)
    text = re.sub(r"\\\+?[a-z]+\d?\*", "", text)
    text = re.sub(r"\\\+?[a-z]+\d? ?", "", text)
    return " ".join(text.split())


def parse_usfm(path):
    """Return (book name, {chapter: [[label, heading, text], ...]})."""
    name, chapters, chapter, heading = "", defaultdict(list), 0, []
    current = None
    for line in path.read_text(encoding="utf-8-sig").splitlines():
        line = line.strip()
        if line.startswith("\\h "):
            name = line[3:].strip()
        if SKIPPED_MARKERS.match(line):
            continue
        if line.startswith("\\c "):
            chapter, current, heading = int(line.split()[1]), None, []
        elif re.match(r"\\s\d? ", line):
            heading.append(clean(line))
        elif chapter:
            if line.startswith("\\d "):
                # Psalm titles are stored as verse 0.
                current = ["0", " / ".join(heading), ""]
                chapters[chapter].append(current)
                heading = []
            # A verse marker may follow other markers on the same line.
            parts = re.split(r"\\v (\S+) ?", line)
            if current is not None and clean(parts[0]):
                current[2] = f"{current[2]} {clean(parts[0])}".strip()
            for label, text in zip(parts[1::2], parts[2::2]):
                current = [label, " / ".join(heading), clean(text)]
                chapters[chapter].append(current)
                heading = []
    return name, chapters


def local(tag):
    return tag.rsplit("}", 1)[-1]


def hebrew_verses(path, verse_map):
    """Yield ((chapter, verse) in English numbering, text, is_aramaic)."""
    for verse in ET.parse(path).iter():
        if local(verse.tag) != "verse" or "osisID" not in verse.attrib:
            continue
        ref = verse_map.get(verse.get("osisID"), verse.get("osisID"))
        _, chapter, number = ref.split("!")[0].split(".")
        text, aramaic, words = "", 0, 0
        for child in verse:
            kind = local(child.tag)
            if kind == "w":
                word = "".join(child.itertext()).replace("/", "")
                joiner = "" if not text or text.endswith("\u05be") else " "
                text += joiner + word
                words += 1
                aramaic += child.get("morph", "").startswith("A")
            elif kind == "seg" and child.get("type") in ("x-maqqef", "x-sof-pasuq"):
                text += child.text
            elif kind == "seg" and child.get("type") == "x-paseq":
                text += f" {child.text}"
        yield (int(chapter), int(number)), text, aramaic * 2 > words


def greek_verses(path):
    """Yield ((chapter, verse), text) from an SBLGNT book."""
    ref, text = None, ""
    for node in ET.parse(path).iter():
        if node.tag == "verse-number":
            if ref:
                yield ref, " ".join(text.split())
            chapter, number = node.get("id").rsplit(" ", 1)[1].split(":")
            ref, text = (int(chapter), int(number)), ""
        elif node.tag in ("prefix", "w", "suffix") and ref:
            text += node.text or ""
            if node.tag == "suffix" and not (node.text or "").strip():
                text += " "
    if ref:
        yield ref, " ".join(text.split())


def load_verse_map(path):
    return {
        node.get("wlc").split("!")[0]: node.get("kjv")
        for node in ET.parse(path).iter()
        if local(node.tag) == "verse"
    }


def originals(sources, osis, section, verse_map):
    """Return {(chapter, verse): (text, language)} for one book."""
    found = {}
    if section == "Old Testament":
        for ref, text, aramaic in hebrew_verses(sources / f"morphhb/wlc/{osis}.xml", verse_map):
            previous = found.get(ref, ("", ""))[0]
            found[ref] = (f"{previous} {text}".strip(), "arc" if aramaic else "he")
    elif section == "New Testament":
        for ref, text in greek_verses(sources / f"SBLGNT/data/sblgnt/xml/{osis}.xml"):
            found[ref] = (re.sub("[\u2e00-\u2e0f]", "", text), "el")
    return found


def add_books(db, sources):
    verse_map = load_verse_map(sources / "morphhb/wlc/VerseMap.xml")
    osis_ids = {}
    for book_id, (code, osis, section, edition) in enumerate(BOOKS, 1):
        [path] = (sources / edition).glob(f"*-{code}{edition}.usfm")
        name, chapters = parse_usfm(path)
        db.execute("INSERT INTO book VALUES(?,?,?,?)", (book_id, code, name, section))
        original = originals(sources, osis, section, verse_map) if osis else {}
        if osis:
            osis_ids[osis] = book_id
        used = set()
        for chapter, verses in chapters.items():
            for order, (label, heading, text) in enumerate(verses):
                number = int(re.match(r"\d+", label).group())
                source, lang = original.get((chapter, number), (None, None))
                used.add((chapter, number))
                db.execute(
                    "INSERT INTO verse VALUES(?,?,?,?,?,?,?,?)",
                    (book_id, chapter, order, label, heading or None, text, source, lang),
                )
        unplaced = sorted(set(original) - used)
        if unplaced:
            print(f"warning: {code}: original verses with no English slot: {unplaced[:8]} ({len(unplaced)})")
    return osis_ids


def add_cross_references(db, path, osis_ids):
    with path.open(encoding="utf-8") as lines:
        next(lines)
        for line in lines:
            source, target, votes = line.split("\t")[:3]
            if int(votes) < MIN_VOTES:
                continue
            start, _, end = target.partition("-")
            book, chapter, verse = source.split(".")
            to_book, to_chapter, to_verse = start.split(".")
            to_end = ":".join(end.split(".")[1:]) if end else None
            db.execute(
                "INSERT INTO xref VALUES(?,?,?,?,?,?,?,?)",
                (osis_ids[book], chapter, verse, osis_ids[to_book], to_chapter,
                 to_verse, to_end, votes),
            )
    db.execute("CREATE INDEX xref_source ON xref(book, chapter, verse, votes)")


def add_other_writings(db, sources):
    books = (("1EN", "1 Enoch", study.enoch(sources / "enoch/pg77935.txt")),
             ("JUB", "Jubilees", study.jubilees(sources / "jub")))
    for book_id, (code, name, chapters) in enumerate(books, len(BOOKS) + 1):
        db.execute("INSERT INTO book VALUES(?,?,?,?)", (book_id, code, name, "Other writings"))
        for chapter, verses in sorted(chapters.items()):
            db.executemany(
                "INSERT INTO verse VALUES(?,?,?,?,NULL,?,NULL,NULL)",
                [(book_id, chapter, order, label, text)
                 for order, (label, text) in enumerate(verses)])


def add_study_data(db, sources):
    ids = {code: book_id for book_id, (code, *_) in enumerate(BOOKS, 1)}
    protestant = [ids[code] for code, _, section, _ in BOOKS if section != "Apocrypha"]
    step_ids = dict(zip(study.STEP_OT + study.STEP_NT, protestant))
    step = sources / "STEPBible-Data"
    db.executemany("INSERT INTO word VALUES(?,?,?,?,?,?,?,?,?)",
                   study.step_words(step / "Translators Amalgamated OT+NT", step_ids))
    db.executemany("INSERT OR IGNORE INTO lexicon VALUES(?,?,?,?,?)",
                   study.step_lexicon(step / "Lexicons"))
    for testament, books in (("ot", protestant[:39]), ("nt", protestant[39:])):
        counts = [
            (book_id, [row[0] for row in db.execute(
                "SELECT MAX(CAST(label AS INTEGER)) FROM verse WHERE book=? "
                "GROUP BY chapter ORDER BY chapter", (book_id,))])
            for book_id in books
        ]
        db.executemany("INSERT INTO commentary VALUES(?,?,?,?)",
                       study.sword_commentary(sources / "mhcc", testament, counts))
    db.executemany("INSERT INTO dictionary VALUES(?,?)",
                   study.sword_dictionary(sources / "easton"))
    db.executescript("""
        CREATE INDEX word_verse ON word(book, chapter, verse, pos);
        CREATE INDEX word_strong ON word(strong);
        CREATE INDEX commentary_verse ON commentary(book, chapter, verse);
        CREATE INDEX dictionary_term ON dictionary(term COLLATE NOCASE);
        -- Lettered numbers without their own entry use the base entry.
        INSERT OR IGNORE INTO lexicon
          SELECT w.strong, l.lemma, l.translit, l.gloss, l.definition
          FROM (SELECT DISTINCT strong FROM word) w
          JOIN lexicon l ON l.strong = substr(w.strong, 1, 5);
        DELETE FROM lexicon WHERE strong NOT IN (SELECT strong FROM word);
    """)


def main():
    sources = Path(sys.argv[1])
    target = Path(__file__).resolve().parent.parent / "assets" / "bible.db.gz"
    with tempfile.TemporaryDirectory() as scratch:
        path = Path(scratch) / "bible.db"
        db = sqlite3.connect(path)
        db.executescript(SCHEMA + study.STUDY_SCHEMA)
        add_cross_references(db, sources / "xref/cross_references.txt", add_books(db, sources))
        add_other_writings(db, sources)
        add_study_data(db, sources)
        db.commit()
        db.execute("VACUUM")
        db.close()
        target.write_bytes(gzip.compress(path.read_bytes(), 9, mtime=0))
    print(f"wrote {target} ({target.stat().st_size / 1e6:.1f} MB)")


if __name__ == "__main__":
    main()
