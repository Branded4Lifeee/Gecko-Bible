"""Builds assets/charts.json.gz: family trees and reference tables.

The data lives in tool/charts/. Every reference is checked against the real
text, and each family tree name is checked against the verse it points to.
Luke's list is read straight from Luke 3:23-38.
Run: python3 tool/build_charts.py
"""

import gzip
import json
import os
import re
import sqlite3
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tool", "charts"))

import tables1  # noqa: E402
import tables2  # noqa: E402
import trees  # noqa: E402

FORBIDDEN = re.compile(r"\b(kids?|adults?|children|claude|anthropic)\b", re.I)


def open_db(name):
    path = os.path.join(tempfile.mkdtemp(), name + ".db")
    with open(path, "wb") as out:
        out.write(gzip.open(os.path.join(ROOT, "assets", name + ".db.gz")).read())
    return sqlite3.connect(path)


DB = open_db("bible")
BOOKS = {name: (code, bid) for bid, code, name in DB.execute("SELECT id, code, name FROM book")}
PROBLEMS = []
WARNINGS = []


def verse_text(book_id, chapter, verse):
    row = DB.execute(
        "SELECT english FROM verse WHERE book = ? AND chapter = ? AND CAST(label AS INTEGER) = ?",
        (book_id, chapter, verse),
    ).fetchone()
    return row[0] if row else None


def ref(text, where):
    """'1 Kings 14:21' -> [code, chapter, verse]."""
    match = re.match(r"^(.+?) (\d+):(\d+)$", text)
    if not match:
        PROBLEMS.append(f"{where}: cannot read reference {text!r}")
        return None
    name, chapter, verse = match.group(1), int(match.group(2)), int(match.group(3))
    if name not in BOOKS:
        PROBLEMS.append(f"{where}: unknown book {name!r}")
        return None
    code, book_id = BOOKS[name]
    if verse_text(book_id, chapter, verse) is None:
        PROBLEMS.append(f"{where}: {text} does not exist")
        return None
    return [code, chapter, verse]


def check_range(text, where):
    """Display text such as '2 Kings 11:21-12:21' or 'Judges 4-5' must run over real verses."""
    match = re.match(r"^(.+?) (\d+)(?::(\d+))?(?:[–-](?:(\d+):)?(\d+))?$", text)
    if not match or match.group(1) not in BOOKS:
        return
    book_id = BOOKS[match.group(1)][1]
    chapter, verse, end_chapter, end = match.group(2), match.group(3), match.group(4), match.group(5)
    chapter = int(chapter)
    if verse is None:
        if end is None:
            last = chapter
        else:
            last = int(end)
        for number in {chapter, last}:
            if DB.execute("SELECT 1 FROM verse WHERE book = ? AND chapter = ?", (book_id, number)).fetchone() is None:
                PROBLEMS.append(f"{where}: {text}: chapter {number} does not exist")
        return
    if end is not None:
        last_chapter = int(end_chapter) if end_chapter else chapter
        if verse_text(book_id, last_chapter, int(end)) is None:
            PROBLEMS.append(f"{where}: {text}: end does not exist")


def check_name(name, reference, where):
    """The person's name should appear in the verse the tree points to."""
    match = re.match(r"^(.+?) (\d+):(\d+)$", reference)
    if not match:
        return
    book_id = BOOKS[match.group(1)][1]
    text = verse_text(book_id, int(match.group(2)), int(match.group(3))) or ""
    first = re.split(r"[ -]", name)[0]
    if first.lower() not in text.lower():
        WARNINGS.append(f"{where}: {name!r} not found in {reference}: {text[:90]}")


def flatten(node, depth, rows, where):
    name, note, reference, kids = node
    rows.append({"d": depth, "n": name, "t": note or "", "r": ref(reference, where + "/" + name)})
    check_name(name, reference, where)
    for kid in kids:
        # A single child continues the line; several children branch.
        flatten(kid, depth + (1 if len(kids) > 1 else 0), rows, where)


def tree(tree_id, title, under, intro, node):
    rows = []
    flatten(node, 0, rows, tree_id)
    return {"id": tree_id, "title": title, "under": under, "intro": intro, "rows": rows}


def chain_tree(tree_id, title, under, intro, items):
    rows = []
    for item in items:
        if item[0] == "#":
            rows.append({"h": item[1]})
            continue
        name, note, reference = item
        rows.append({"d": 0, "n": name, "t": note or "", "r": ref(reference, tree_id + "/" + name)})
        check_name(name, reference, tree_id)
    return {"id": tree_id, "title": title, "under": under, "intro": intro, "rows": rows}


def luke_tree():
    book_id = BOOKS["Luke"][1]
    names = []
    for verse in range(23, 39):
        text = verse_text(book_id, 3, verse)
        for name in re.findall(r"the son of ([A-Z][A-Za-z]+)", text):
            names.append((name, verse))
    names.reverse()  # God first, Joseph last
    notes = {
        "God": "Luke ends the list with Adam, the son of God.",
        "Adam": "The first man.",
        "Noah": "Built the ark.",
        "Abraham": "God's promise began with him.",
        "David": "Luke's list goes through David's son Nathan; Matthew's goes through Solomon.",
        "Nathan": "A son of David and Bathsheba, not Solomon's line.",
        "Zerubbabel": "Matthew's list and Luke's meet here.",
        "Shealtiel": "Matthew's list and Luke's meet here.",
        "Joseph": "Jesus was regarded as the son of Joseph.",
    }
    items = []
    seen_group = set()
    heads = {"Adam": "From Adam to Abraham", "Abraham": "From Abraham to David", "David": "From David to Jesus"}
    for name, verse in names:
        if name in heads and name not in seen_group:
            items.append(("#", heads[name]))
            seen_group.add(name)
        items.append((name, notes.get(name), f"Luke 3:{verse}"))
    items.append(("Jesus", "About thirty years old when he began his ministry.", "Luke 3:23"))
    # God has no reference problem: it is in Luke 3:38.
    return chain_tree(
        "luke-line",
        "Luke's line from Adam",
        "The family of Jesus, traced back to Adam and God",
        "Luke counts backward from Jesus to Adam, where Matthew counts forward from Abraham. "
        "The two lists agree from Abraham to David and then differ; both are read here straight from "
        "the text. People have long explained the difference in several ways, such as one list "
        "following Joseph's line and the other Mary's.",
        items,
    )


def table(spec):
    groups = []
    for title, rows in spec["groups"]:
        out_rows = []
        for row in rows:
            if len(row) != len(spec["columns"]):
                PROBLEMS.append(f"{spec['id']}: {row[0]!r} has {len(row)} cells, wants {len(spec['columns'])}")
            cells = []
            for cell in row:
                if isinstance(cell, tuple):
                    text, reference = cell
                    place = ref(reference, f"{spec['id']}/{row[0]}")
                    check_range(text, f"{spec['id']}/{row[0]}")
                    cells.append([text] + (place or []))
                else:
                    cells.append(cell)
            out_rows.append(cells)
        groups.append({"title": title, "rows": out_rows})
    return {
        "id": spec["id"],
        "title": spec["title"],
        "under": spec["under"],
        "intro": spec["intro"],
        "columns": spec["columns"],
        "chips": bool(spec.get("chips")),
        "groups": groups,
    }


def main():
    family = [
        tree(
            "adam",
            "Adam to Abraham",
            "The line from the first man to the father of Israel",
            "From Adam through Cain's family and Seth's, down to Noah and his sons, and then to Abraham. "
            "A single line means one son in the list; a branch means more than one. Where a name repeats, "
            "it is a different person.",
            trees.ADAM,
        ),
        tree(
            "abraham",
            "Abraham's family",
            "Isaac and Ishmael, Jacob and his twelve sons",
            "God promised Abraham descendants more than the stars. This is where they came from, down to "
            "the sons of Jacob who became the twelve tribes.",
            trees.ABRAHAM,
        ),
        tree(
            "lot",
            "Lot and his sons",
            "The Moabites and the Ammonites",
            "Abraham's nephew Lot is the father of two of Israel's neighbors.",
            trees.LOT,
        ),
        tree(
            "levi",
            "Levi, Moses and Aaron",
            "The family of the priests",
            "The tribe of Levi was set apart to serve at the tabernacle. Moses and Aaron came from the "
            "family of Kohath.",
            trees.LEVI,
        ),
        tree(
            "david",
            "David's family",
            "Jesse's sons and David's own",
            "The family of Israel's best-known king, as the books of Samuel give it.",
            trees.DAVID,
        ),
        chain_tree(
            "matthew-line",
            "Matthew's line from Abraham",
            "The family of Jesus, counted forward from Abraham",
            "Matthew opens his Gospel with the family of Jesus, grouped in three sets of fourteen "
            "(verse 17). Counting the names to get fourteen takes some care, and scholars count them in "
            "different ways. Matthew also leaves out some kings, and includes four women: Tamar, Rahab, "
            "Ruth and the wife of Uriah.",
            trees.MATTHEW_ROWS,
        ),
        luke_tree(),
    ]
    tables = [
        table(t)
        for t in (
            tables1.KINGS,
            tables1.JUDGES,
            tables1.TRIBES,
            tables2.TABERNACLE,
            tables2.FEASTS,
            tables1.RULERS,
            tables1.JOURNEYS,
            tables1.LETTERS,
            tables2.MEASURES,
            tables2.HARMONY,
        )
    ]
    data = {"trees": family, "tables": tables}
    blob = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    for match in FORBIDDEN.finditer(blob):
        PROBLEMS.append(f"forbidden word {match.group(0)!r}")
    for line in WARNINGS:
        print("check:", line)
    if PROBLEMS:
        print("\n".join(PROBLEMS))
        sys.exit(1)
    out = os.path.join(ROOT, "assets", "charts.json.gz")
    with open(out, "wb") as raw:
        with gzip.GzipFile(fileobj=raw, mode="wb", compresslevel=9, mtime=0) as handle:
            handle.write(blob.encode("utf-8"))
    rows = sum(len(t["rows"]) for t in family) + sum(len(g["rows"]) for t in tables for g in t["groups"])
    print(f"{len(family)} family trees, {len(tables)} tables, {rows} rows, {os.path.getsize(out)} bytes")


main()
