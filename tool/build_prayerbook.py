#!/usr/bin/env python3
"""Builds assets/prayerbook.db.gz: the Book of Common Prayer (1979) as the app
reads it, and the Daily Office lectionary.

Reads the structured files of the "bcp" reader by Vittv (MIT), which are made from
the public domain E-text of the 1979 Book of Common Prayer (1993) and corrected
against the printed book, and the lectionary tables by Reuben L. Lillie (MIT).

    python3 tool/build_prayerbook.py <sources-dir>/vittv-bcp <sources-dir>/bcp-source

The second folder holds the print-layout pages of the 1979 Book of Common Prayer
(the "BCP-Source" repository of bcponline, public domain text). From them come the
prayers, the catechism, the pastoral offices, Holy Baptism, the Holy Eucharist
with its extra forms, the liturgies for special days and the episcopal services.

Tables
    psalm(num, verse, text)                 the Psalter, 150 psalms
    psalmday(day, am, pm)                   the Psalter in 30 days
    canticle(num, title, latin, source, note, body)
    service(id, kind, name, body)           the offices, the Great Litany, the devotions, and the rites
                                             of the print pages (kinds prayers, catechism, pastoral,
                                             baptism, eucharist, special, episcopal)
                                             (body is JSON: sections of items)
    collect(rite, grp, ord, title, text, notes)
    dolect(year, week, day, data)           the Daily Office lectionary (JSON)
    holyday(day, title, collect, data)      the fixed holy days (JSON)
    occasion(title, data)                   the special occasions (JSON)
"""

import gzip
import json
import re
import shutil
import sqlite3
import sys
import tempfile
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "assets" / "prayerbook.db.gz"

WEEKDAYS = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]

# The week names in the lectionary, as keys the app computes.
def week_key(name, title):
    if name is None:
        return "trinity"
    m = re.match(r"Week of (\d+) (\w+)", name)
    if m:
        return f"{m.group(2).lower()}{m.group(1)}"
    m = re.match(r"Proper (\d+)$", name)
    if m:
        return f"proper{m.group(1)}"
    fixed = {
        "Week of Last Epiphany": "epiphanyLast",
        "Christmas Day and Following": "christmas",
        "The Epiphany and Following": "epiphany0",
        "Ash Wednesday and Following": "ashwed",
        "Holy Week": "holy",
        "Easter Week": "easter1",
        "Pentecost": "pentecost",
        "Eve of Trinity Sunday": "trinity",
        "The First Sunday after Pentecost: Trinity Sunday": "trinity",
    }
    return fixed[name]


def day_key(entry):
    title = entry.get("title") or ""
    if entry.get("week") == "Christmas Day and Following":
        if title.startswith("The First Sunday after Christmas"):
            return "sun1"
        if title.startswith("The Second Sunday after Christmas"):
            return "sun2"
    return entry["day"]


LABELS = [
    ("first", "First reading"),
    ("altFirst", "Alternative first reading"),
    ("second", "Second reading"),
    ("altSecond", "Alternative second reading"),
    ("gospel", "Gospel"),
    ("altGospel", "Alternative gospel"),
    ("third", "Third reading"),
]


def readings(block):
    return [[label, block[key]] for key, label in LABELS if key in block]


def split_readings(lessons, year):
    """Morning and evening readings for one day.

    The book suggests two readings in the morning and one in the evening, with the
    Gospel in the evening in Year One and in the morning in Year Two."""
    if "morning" in lessons or "evening" in lessons:
        return (
            readings(lessons.get("morning", {})),
            readings(lessons.get("evening", {})),
        )
    first = {k: v for k, v in lessons.items() if k in ("first", "altFirst")}
    second = {k: v for k, v in lessons.items() if k in ("second", "altSecond")}
    last = {k: v for k, v in lessons.items() if k in ("gospel", "altGospel", "third")}
    if year == 1:
        return readings({**first, **second}), readings(last)
    return readings({**first, **last}), readings(second)


def clean_cite(text):
    text = text.replace("--", "–").replace("\u00a0", " ").strip()
    # One citation in the source has a stop for a dash: "5:11.21".
    return re.sub(r"(?<=\d)\.(?=\d)", "–", text)


def tidy(rows):
    return [[a, clean_cite(b)] for a, b in rows]


def lectionary_data(entry, year):
    am, pm = split_readings(entry["lessons"], year)
    if "morning" not in entry["psalms"] and "evening" in entry["psalms"]:
        # An eve has an evening office only: it reads everything it has.
        am, pm = [], am + pm
    data = {
        "title": entry.get("title") or "",
        "psalms": {
            "am": entry["psalms"].get("morning", []),
            "pm": entry["psalms"].get("evening", []),
        },
        "read": {"am": tidy(am), "pm": tidy(pm)},
    }
    if entry.get("notes"):
        data["note"] = " ".join(entry["notes"])
    return data


HOLY_COLLECT = {
    "Apr 25": "Saint Mark", "Aug 15": "Saint Mary the Virgin",
    "Aug 24": "Saint Bartholomew", "Aug 6": "The Transfiguration",
    "Dec 21": "Saint Thomas", "Dec 26": "Saint Stephen", "Dec 27": "Saint John",
    "Dec 28": "The Holy Innocents", "Feb 2": "The Presentation",
    "Feb 24": "Saint Matthias", "Jan 18": "Confession of Saint Peter",
    "Jan 25": "Conversion of Saint Paul", "Jul 22": "Saint Mary Magdalene",
    "Jul 25": "Saint James", "Jun 11": "Saint Barnabas",
    "Jun 24": "The Nativity of Saint John the Baptist",
    "Jun 29": "Saint Peter and Saint Paul", "Mar 19": "Saint Joseph",
    "Mar 25": "The Annunciation", "May 1": "Saint Philip and Saint James",
    "May 31": "The Visitation", "Nov 1": "All Saints’ Day",
    "Nov 30": "Saint Andrew", "Oct 18": "Saint Luke",
    "Oct 23": "Saint James of Jerusalem", "Oct 28": "Saint Simon and Saint Jude",
    "Sep 14": "Holy Cross Day", "Sep 21": "Saint Matthew",
    "Sep 29": "Saint Michael and All Angels",
}


def norm_title(title):
    title = re.sub(r"\s+", " ", title).strip()
    title = title.replace("All Saint's Day", "All Saints’ Day")
    title = re.sub(r"^(\d+)\.\s+", r"\1. ", title)
    return title


def main(root, print_pages=None):
    vendor = Path(root) / "src" / "lib" / "content" / "vendor"
    bcp, dol = vendor / "bcp", vendor / "dol"
    load = lambda path: json.loads(path.read_text(encoding="utf-8"))

    tmp = Path(tempfile.mkdtemp()) / "prayerbook.db"
    db = sqlite3.connect(tmp)
    db.executescript(
        """
        CREATE TABLE psalm(num INTEGER, verse INTEGER, text TEXT, PRIMARY KEY(num, verse));
        CREATE TABLE psalmday(day INTEGER PRIMARY KEY, am TEXT, pm TEXT);
        CREATE TABLE canticle(num INTEGER PRIMARY KEY, title TEXT, latin TEXT, source TEXT, note TEXT, body TEXT);
        CREATE TABLE service(id TEXT PRIMARY KEY, kind TEXT, name TEXT, body TEXT);
        CREATE TABLE collect(rite TEXT, grp TEXT, ord INTEGER, title TEXT, text TEXT, notes TEXT);
        CREATE TABLE dolect(year INTEGER, week TEXT, day TEXT, data TEXT, PRIMARY KEY(year, week, day));
        CREATE TABLE holyday(day TEXT PRIMARY KEY, title TEXT, collect TEXT, data TEXT);
        CREATE TABLE occasion(title TEXT PRIMARY KEY, data TEXT);
        """
    )

    # The Psalter.
    psalter = load(bcp / "psalter.min.json")
    count = 0
    for num, psalm in psalter.items():
        seen = set()
        for part in psalm["parts"]:
            for verse, text in part["verses"].items():
                assert (num, verse) not in seen, (num, verse)
                seen.add((num, verse))
                db.execute("INSERT INTO psalm VALUES (?,?,?)", (int(num), int(verse), text.strip()))
                count += 1
    assert len(psalter) == 150 and count == 2507, (len(psalter), count)
    for row in load(bcp / "psalter-days.min.json"):
        db.execute(
            "INSERT INTO psalmday VALUES (?,?,?)",
            (row["day"], ",".join(row["morning"]), ",".join(row["evening"])),
        )

    # The canticles, one verse to a line, the sections' titles as headings.
    for num, c in load(bcp / "canticles.min.json").items():
        lines = []
        for section in c["sections"]:
            if section.get("title"):
                lines.append("# " + section["title"])
            lines.extend(section["verses"])
        db.execute(
            "INSERT INTO canticle VALUES (?,?,?,?,?,?)",
            (int(num), c["title"], c.get("latin") or "", c.get("source") or "",
             c.get("note") or "", "\n".join(lines)),
        )

    # The offices, the devotions and the Great Litany.
    for oid, o in load(bcp / "offices.min.json").items():
        db.execute(
            "INSERT INTO service VALUES (?,?,?,?)",
            (oid, "office", o["name"] + (f": Rite {o['rite']}" if o.get("rite") else ""),
             json.dumps({"sections": o["sections"]}, ensure_ascii=False, separators=(",", ":"))),
        )
    for did, o in load(bcp / "daily-devotions.min.json").items():
        db.execute(
            "INSERT INTO service VALUES (?,?,?,?)",
            (did, "devotion", o["name"].replace("Daily Devotion: ", ""),
             json.dumps({"sections": o["sections"]}, ensure_ascii=False, separators=(",", ":"))),
        )
    litany = load(bcp / "litany.min.json")
    db.execute(
        "INSERT INTO service VALUES (?,?,?,?)",
        ("litany", "litany", "The Great Litany",
         json.dumps({"sections": [{"key": "litany", "items": litany["lines"]}]},
                    ensure_ascii=False, separators=(",", ":"))),
    )

    # The rest of the book, from the print pages.
    if print_pages:
        import bcp_services

        for entry in bcp_services.SERVICES:
            sid, kind, name, _ = entry
            db.execute("INSERT INTO service VALUES (?,?,?,?)", (sid, kind, name, bcp_services.build(print_pages, entry)))

    # The collects.
    for rite, groups in load(bcp / "collects.min.json").items():
        for grp, items in groups.items():
            for n, item in enumerate(items):
                notes = item.get("notes") or ""
                if isinstance(notes, list):
                    notes = " ".join(notes)
                notes = re.sub(r"\s+", " ", notes).strip()
                db.execute(
                    "INSERT INTO collect VALUES (?,?,?,?,?,?)",
                    (rite, grp, n, norm_title(item["title"]), item["text"].strip(), notes),
                )

    # The lectionary.
    for year, name in ((1, "dol-year-1.min.json"), (2, "dol-year-2.min.json")):
        rows = {}
        for entry in load(dol / name):
            entry = {**entry, "week": entry.get("week")}
            key = (year, week_key(entry["week"], entry.get("title")), day_key({**entry}))
            assert key not in rows, key
            rows[key] = lectionary_data(entry, year)
        for (y, week, day), data in rows.items():
            db.execute(
                "INSERT INTO dolect VALUES (?,?,?,?)",
                (y, week, day, json.dumps(data, ensure_ascii=False, separators=(",", ":"))),
            )

    holy = load(dol / "dol-holy-days.min.json")
    for entry in holy:
        data = lectionary_data({**entry, "title": entry["title"]}, 1)
        # A holy day has its own morning and evening readings: no year rule.
        db.execute(
            "INSERT INTO holyday VALUES (?,?,?,?)",
            (entry["day"], entry["title"], HOLY_COLLECT.get(entry["day"], ""),
             json.dumps(data, ensure_ascii=False, separators=(",", ":"))),
        )
    for entry in load(dol / "dol-special-occasions.min.json"):
        data = lectionary_data(entry, 1)
        db.execute(
            "INSERT INTO occasion VALUES (?,?)",
            (entry["title"], json.dumps(data, ensure_ascii=False, separators=(",", ":"))),
        )

    db.commit()
    db.execute("VACUUM")
    db.close()
    OUT.parent.mkdir(exist_ok=True)
    with open(tmp, "rb") as src, gzip.open(OUT, "wb", compresslevel=9) as dst:
        shutil.copyfileobj(src, dst)
    print(f"wrote {OUT} ({OUT.stat().st_size / 1e6:.2f} MB)")
    for table in ("psalm", "psalmday", "canticle", "service", "collect", "dolect", "holyday", "occasion"):
        n = sqlite3.connect(tmp).execute(f"SELECT COUNT(*) FROM {table}").fetchone()[0]
        print(f"  {table}: {n}")


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit("usage: python3 tool/build_prayerbook.py <folder of the bcp reader> [<folder of the print pages>]")
    main(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else None)
