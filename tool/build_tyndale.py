"""Build assets/tyndale.db.gz from the Tyndale Open Study Notes.

Usage: python3 tool/build_tyndale.py <folder with the five XML files>

The folder is the unzipped "Tyndale Open Study Notes" (tyndaleopenresources.com,
Copyright 2022 Tyndale House Publishers, CC BY-SA 4.0): StudyNotes.xml,
BookIntroSummaries.xml, BookIntros.xml, Profiles.xml and ThemeNotes.xml.

This adapts the work, and says so wherever the app shows it. What is changed is
formatting only: the markup is replaced by a small one of the app's own, a link to
a verse points at the app's own books, and a note's sub-notes, which the source
joins with bullets inside one paragraph, are set as paragraphs of their own. The
words are not changed.

The markup, written one block to a line:
  a line starting "# "  a heading        "- "  a list item      "> "  a quotation
  any other line        a paragraph
Inside a line: <b> <i> bold and italic, <q> a quoted word of the Bible text,
<sc> small capitals, <h> Hebrew letters, <a r="book.chapter.verse"> a link to a
passage of the app. "&", "<" and ">" in the words are written &amp; &lt; &gt;.

Standard library only.
"""

import gzip
import re
import sqlite3
import sys
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# Tyndale's names for the books, and the codes the app's database uses.
CODES = (
    "Gen:GEN Exod:EXO Lev:LEV Num:NUM Deut:DEU Josh:JOS Judg:JDG Ruth:RUT 1Sam:1SA "
    "2Sam:2SA 1Kgs:1KI 2Kgs:2KI 1Chr:1CH 2Chr:2CH Ezra:EZR Neh:NEH Esth:EST Job:JOB "
    "Ps:PSA Pr:PRO Eccl:ECC Song:SNG Isa:ISA Jer:JER Lam:LAM Ezek:EZK Dan:DAN Hos:HOS "
    "Joel:JOL Amos:AMO Obad:OBA Jon:JON Mic:MIC Nah:NAM Hab:HAB Zeph:ZEP Hagg:HAG "
    "Zech:ZEC Mal:MAL Matt:MAT Mark:MRK Luke:LUK John:JHN Acts:ACT Rom:ROM 1Cor:1CO "
    "2Cor:2CO Gal:GAL Eph:EPH Phil:PHP Col:COL 1Thes:1TH 2Thes:2TH 1Tim:1TI 2Tim:2TI "
    "Titus:TIT Phlm:PHM Heb:HEB Jas:JAS 1Pet:1PE 2Pet:2PE 1Jn:1JN 2Jn:2JN 3Jn:3JN "
    "Jude:JUD Rev:REV 2Macc:2MA"
)
CODE_OF = dict(pair.split(":") for pair in CODES.split())

SCHEMA = """
CREATE TABLE note(seq INTEGER PRIMARY KEY, book INTEGER, c1 INTEGER, v1 INTEGER,
  c2 INTEGER, v2 INTEGER, body TEXT);
CREATE INDEX note_start ON note(book, c1, v1);
CREATE TABLE intro(book INTEGER PRIMARY KEY, purpose TEXT, author TEXT, date TEXT,
  setting TEXT, body TEXT);
CREATE TABLE article(id INTEGER PRIMARY KEY, kind TEXT, title TEXT, body TEXT);
"""

REF = re.compile(r"^([1-3]?[A-Za-z]+)\.(\d+)\.(\d+)")
RANGE = re.compile(r"^([1-3]?[A-Za-z]+)\.(\d+)\.(\d+)(?:-(?:(\d+)\.)?(\d+))?$")


def escape(text):
    return text.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


class Converter:
    def __init__(self, ids):
        self.ids = ids
        self.dropped = 0

    def link(self, href):
        # "?item=Gen.7.11-12_StudyNote_Filament" is another note, on that passage.
        match = REF.match(href.replace("?bref=", "").replace("?item=", ""))
        if not match:
            return None
        code = CODE_OF.get(match.group(1))
        if code not in self.ids:
            return None
        return f"{self.ids[code]}.{match.group(2)}.{match.group(3)}"

    def inline(self, node):
        """The marked-up text of one element's content."""
        out = escape(node.text or "")
        for child in node:
            out += self.element(child) + escape(child.tail or "")
        return out

    def element(self, node):
        kind = node.get("class") or ""
        inner = self.inline(node)
        if node.tag == "a":
            target = self.link(node.get("href") or "")
            if target is None:
                self.dropped += 1
                return inner
            return f'<a r="{target}">{inner}</a>'
        if node.tag != "span":
            return inner
        if kind in ("ital", "hebrew", "greek", "latin", "aramaic", "divine-name-ital"):
            return f"<i>{inner}</i>" if kind != "divine-name-ital" else f"<i><sc>{inner}</sc></i>"
        if kind == "sn-ref":
            return "<b>" + re.sub(r"</?a[^>]*>", "", inner) + "</b>"
        if kind in ("bold", "bold-era", "intro-h2"):
            return f"<b>{inner}</b>"
        if kind == "ital-bold":
            return f"<b><i>{inner}</i></b>"
        if kind in ("sn-excerpt", "sn-excerpt-roman", "sn-excerpt-sc"):
            return f"<q>{inner}</q>"
        if kind == "sn-excerpt-divine-name":
            return f"<q><sc>{inner}</sc></q>"
        if kind in ("divine-name", "sc"):
            return f"<sc>{inner}</sc>"
        if kind == "sn-hebrew-chars":
            return f"<h>{inner}</h>"
        return inner

    def block(self, node):
        """One paragraph as a line of the app's markup, or None to leave it out."""
        kind = node.get("class") or ""
        if kind.endswith("-title") and not kind.endswith("refs-title"):
            return None
        text = " ".join(self.inline(node).split())
        if not text:
            return None
        if kind in ("intro-h1", "profile-h1", "theme-h2", "profile-refs-title", "theme-refs-title"):
            return "# " + re.sub(r"</?b>", "", text)
        if "list" in kind:
            return "- " + text
        if kind in ("intro-extract", "intro-poetry-1-sp", "intro-poetry-2"):
            return "> " + text
        return text

    def body(self, item, split_notes=False):
        lines = []
        for p in item.find("body"):
            line = self.block(p)
            if line is None:
                continue
            if split_notes:
                lines.extend(split_subnotes(line))
            else:
                lines.append(line)
        return "\n".join(lines)


def split_subnotes(line):
    """A study note's sub-notes are joined by bullets; set each apart, if the markup
    allows."""
    pieces = line.split(" • ")
    if len(pieces) == 1:
        return [line]
    for piece in pieces:
        for tag in ("b", "i", "q", "sc", "h", "a"):
            if len(re.findall(rf"<{tag}[ >]", piece)) != piece.count(f"</{tag}>"):
                return [line]
    return pieces


def sidebar(item, converter):
    """The Purpose, Author, Date and Setting of a book's summary."""
    found, label = {}, None
    for p in item.find("body"):
        kind = p.get("class") or ""
        text = " ".join(converter.inline(p).split())
        if kind == "intro-sidebar-h1":
            label = text.lower()
        elif kind == "intro-sidebar-body-fl" and label:
            found[label] = text
    return found


def main():
    folder = Path(sys.argv[1])
    with tempfile.TemporaryDirectory() as scratch:
        copy = Path(scratch) / "bible.db"
        copy.write_bytes(gzip.decompress((ROOT / "assets/bible.db.gz").read_bytes()))
        app = sqlite3.connect(copy)
        ids = dict(app.execute("SELECT code, id FROM book"))
        app.close()
        converter = Converter(ids)

        out = Path(scratch) / "tyndale.db"
        db = sqlite3.connect(out)
        db.executescript(SCHEMA)

        notes = 0
        for item in ET.parse(folder / "StudyNotes.xml").getroot():
            match = RANGE.match(item.find("refs").text.strip())
            code = CODE_OF[match.group(1)]
            c1, v1 = int(match.group(2)), int(match.group(3))
            c2 = int(match.group(4)) if match.group(4) else c1
            v2 = int(match.group(5)) if match.group(5) else v1
            db.execute(
                "INSERT INTO note(book, c1, v1, c2, v2, body) VALUES(?,?,?,?,?,?)",
                (ids[code], c1, v1, c2, v2, converter.body(item, split_notes=True)),
            )
            notes += 1

        summaries = {}
        for item in ET.parse(folder / "BookIntroSummaries.xml").getroot():
            book = ids[CODE_OF[item.find("refs").text.split(".")[0]]]
            summaries[book] = sidebar(item, converter)
        intros = 0
        for item in ET.parse(folder / "BookIntros.xml").getroot():
            book = ids[CODE_OF[item.find("refs").text.split(".")[0]]]
            facts = summaries[book]
            db.execute(
                "INSERT INTO intro VALUES(?,?,?,?,?,?)",
                (
                    book,
                    facts.get("purpose", ""),
                    facts.get("author", ""),
                    facts.get("date", ""),
                    facts.get("setting", ""),
                    converter.body(item),
                ),
            )
            intros += 1

        articles = []
        for name in ("Profiles.xml", "ThemeNotes.xml"):
            for item in ET.parse(folder / name).getroot():
                kind = "person" if item.get("typename") == "Profile" else "theme"
                title = " ".join("".join(item.find("title").itertext()).split())
                articles.append((kind, title, converter.body(item)))
        articles.sort(key=lambda a: re.sub(r"^(the|a|an) ", "", a[1].lower()))
        db.executemany(
            "INSERT INTO article(kind, title, body) VALUES(?,?,?)", articles
        )
        db.commit()
        db.execute("VACUUM")
        db.close()
        target = ROOT / "assets/tyndale.db.gz"
        target.write_bytes(gzip.compress(out.read_bytes(), 9, mtime=0))
    print(
        f"{notes} notes, {intros} introductions, {len(articles)} articles "
        f"({sum(1 for a in articles if a[0] == 'person')} people, "
        f"{sum(1 for a in articles if a[0] == 'theme')} themes); "
        f"{converter.dropped} links left as plain words"
    )
    print(f"wrote {target} ({target.stat().st_size / 1e6:.2f} MB)")


if __name__ == "__main__":
    main()
