"""Build assets/daily_light.json.gz from Daily Light on the Daily Path.

Usage: python3 tool/build_daily.py <sources-dir>
The directory holds daily-light/dlvol1.htm and dlvol2.htm, the Christian
Classics Ethereal Library's copy of Samuel Bagster's book (public domain), a
morning and an evening reading for every day of the year. Standard library only.

Each reading is a text for the day, then passages quoted one after another with
"—" between them, then the places they come from. Where there are as many
places as quotations, each quotation is matched to its place; otherwise the
places are listed together at the foot.
"""

import gzip
import html
import json
import re
import sqlite3
import sys
import tempfile
from pathlib import Path

MONTHS = ("JANUARY FEBRUARY MARCH APRIL MAY JUNE JULY AUGUST SEPTEMBER OCTOBER "
          "NOVEMBER DECEMBER").split()
DAYS = [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
HEADER = re.compile(
    r"(?:(MORNING|EVENING)\s+(" + "|".join(MONTHS) + r")\s+(\d+)"
    r"|(" + "|".join(MONTHS) + r")\s+(\d+)\s+(MORNING|EVENING))"
)
HERE = Path(__file__).resolve().parent.parent

# How the book writes a name, to the app's book.
ALIASES = {
    "gen": 1, "ex": 2, "exo": 2, "exod": 2, "lev": 3, "num": 4, "deut": 5,
    "de": 5, "dt": 5, "josh": 6, "jos": 6, "judg": 7, "jdg": 7, "ruth": 8,
    "ezr": 15, "ezra": 15, "neh": 16, "est": 17, "esth": 17, "job": 18,
    "ps": 19, "psa": 19, "psalm": 19, "psalms": 19, "pro": 20, "prov": 20,
    "ecc": 21, "eccl": 21, "eccles": 21, "song": 22, "sol": 22, "cant": 22,
    "isa": 23, "jer": 24, "lam": 25, "eze": 26, "ezek": 26, "dan": 27,
    "hos": 28, "joel": 29, "joe": 29, "amos": 30, "amo": 30, "obad": 31,
    "oba": 31, "jonah": 32, "jon": 32, "mic": 33, "micah": 33, "nah": 34,
    "hab": 35, "zeph": 36, "zep": 36, "hag": 37, "zech": 38, "zec": 38,
    "mal": 39, "matt": 55, "mat": 55, "mark": 56, "mar": 56, "mr": 56,
    "luke": 57, "lu": 57, "john": 58, "joh": 58, "jn": 58, "acts": 59,
    "rom": 60, "gal": 63, "eph": 64, "phi": 65, "phil": 65, "col": 66,
    "tit": 71, "titus": 71, "phile": 72, "philem": 72, "heb": 73, "jas": 74,
    "jam": 74, "james": 74, "jude": 80, "jud": 80, "rev": 81,
}
# Books with a number in front: the name, then the books it can be.
NUMBERED = {
    "sam": (9, 10), "kin": (11, 12), "kings": (11, 12), "kgs": (11, 12),
    "ki": (11, 12), "chr": (13, 14), "chron": (13, 14), "ch": (13, 14),
    "cor": (61, 62), "thes": (67, 68), "thess": (67, 68), "th": (67, 68),
    "tim": (69, 70), "ti": (69, 70), "pet": (75, 76), "pe": (75, 76),
    "john": (77, 78, 79), "joh": (77, 78, 79), "jn": (77, 78, 79),
}
ROMAN = {"i": 1, "ii": 2, "iii": 3, "1": 1, "2": 2, "3": 3}
PLACE = re.compile(
    r"(?<![A-Za-z0-9])(?:(?:(III|II|I)\s+|([123])\s*))?([A-Za-z]{2,})\.?\s*"
    r"(\d+)(?:\s*:\s*([\d,\s:\-–]*\d))?",
    re.I,
)


def read(path):
    raw = path.read_text(encoding="cp1252", errors="replace")
    body = raw[raw.index("<body"):]
    body = re.sub(r"<br[^>]*>", " ", body)
    body = re.sub(r"</?p[ >][^>]*>|</p>", "\0", body)
    text = html.unescape(re.sub(r"<[^>]+>", "", body)).replace("\xa0", " ")
    return [re.sub(r"\s+", " ", each).strip() for each in text.split("\0")]


def readings(sources):
    found = []
    for volume in ("dlvol1.htm", "dlvol2.htm"):
        text = "\n".join(read(sources / "daily-light" / volume))
        marks = list(HEADER.finditer(text))
        for here, after in zip(marks, marks[1:] + [None]):
            body = text[here.end():after.start() if after else len(text)]
            # A stray full stop on a line of its own is not a paragraph.
            found.append([line.strip() for line in body.split("\n")
                          if re.search(r"\w", line)])
    order = [(m, d, p) for m, n in enumerate(DAYS, 1)
             for d in range(1, n + 1) for p in "ME"]
    assert len(found) == len(order) == 732, (len(found), len(order))
    return dict(zip(order, found))


def vocabulary():
    """Every word of the King James Version, and the words of each chapter."""
    packed = HERE / "assets" / "translations.db.gz"
    with tempfile.TemporaryDirectory() as scratch:
        path = Path(scratch) / "t.db"
        path.write_bytes(gzip.decompress(packed.read_bytes()))
        db = sqlite3.connect(path)
        words, chapters = set(), {}
        for book, chapter, text in db.execute(
            "SELECT book, chapter, text FROM verse WHERE code = 'kjv'"
        ):
            found = re.findall(r"[A-Za-z]+(?:-[A-Za-z]+)*", text.lower())
            words.update(found)
            chapters.setdefault((book, chapter), set()).update(found)
        db.close()
    return words, chapters


def agrees(quote, place, chapters):
    """Whether the words of a quotation are mostly found in the chapter it is
    said to come from."""
    wanted = [w for w in re.findall(r"[a-z]{4,}", quote.lower())]
    here = chapters.get((place["b"], place["c"]), set())
    if not wanted or not here:
        return True
    return sum(w in here for w in wanted) / len(wanted) >= 0.5


def mend(text, words, changed):
    """Join a word the book broke across two lines with a hyphen."""
    def join(match):
        first, second = match.group(1), match.group(2)
        both = f"{first}-{second}".lower()
        whole = f"{first}{second}".lower()
        if both not in words and whole in words and second.islower():
            changed.append(match.group())
            return first + second
        return match.group()
    return re.sub(r"\b([A-Za-z]{2,})-([A-Za-z]{2,})\b", join, text)


def places(line, names):
    """The places a line names, as [{b, c, v, l}]. Returns (list, unknown)."""
    line = re.sub(r"\b([A-Za-z]{2,})\.?\s+l:(\d)", r"\1 1:\2", line)
    line = re.sub(r"\bCo1\.", "Col.", line)
    line = line.replace("\u2011", "-").replace("\u2010", "-")
    found, unknown = [], []
    for match in PLACE.finditer(line):
        roman, digit, name, chapter, spec = match.groups()
        number = roman or digit
        key = name.lower()
        book = None
        if key in NUMBERED and number:
            book = NUMBERED[key][ROMAN[number.lower()] - 1]
        elif key in ALIASES and not number:
            book = ALIASES[key]
        elif key in ALIASES and number:
            unknown.append(match.group())
            continue
        if book is None:
            unknown.append(match.group())
            continue
        verses = (spec or "").replace(" ", "").replace("–", "-")
        first = re.match(r"\d+", verses)
        label = f"{names[book]} {chapter}" + (f":{verses.replace(chr(45), chr(8211))}" if verses else "")
        found.append({"b": book, "c": int(chapter),
                      "v": int(first.group()) if first else None, "l": label})
    return found, unknown


def main():
    sources = Path(sys.argv[1])
    words, chapters = vocabulary()
    packed = HERE / "assets" / "bible.db.gz"
    with tempfile.TemporaryDirectory() as scratch:
        path = Path(scratch) / "b.db"
        path.write_bytes(gzip.decompress(packed.read_bytes()))
        db = sqlite3.connect(path)
        names = {i: n for i, n in db.execute("SELECT id, name FROM book WHERE id <= 81")}
        last = {(b, c): v for b, c, v in db.execute(
            "SELECT book, chapter, MAX(CAST(label AS INTEGER)) FROM verse "
            "WHERE book <= 81 GROUP BY book, chapter")}
        db.close()
    changed, unknown, matched, listed, doubtful = [], [], 0, 0, []
    out = []
    for (month, day, period), paras in readings(sources).items():
        refs_line = paras[-1]
        found, lost = places(refs_line, names)
        unknown += [(month, day, period, each) for each in lost]
        found = [p for p in found if (p["b"], p["c"]) in last
                 and (p["v"] is None or p["v"] <= last[(p["b"], p["c"])])]
        key, body = paras[0], paras[1:-1]
        clean = lambda t: mend(
            t.replace("\u2011", "-").replace(" ,", ",").replace(" .", "."), words, changed
        )
        quotes = [[clean(q.strip()) for q in re.split(r"\s+—\s+", para)] for para in body]
        count = 1 + sum(len(each) for each in quotes)
        fits = count == len(found)
        if fits:
            flat = [clean(key)] + [t for each in quotes for t in each]
            if not all(agrees(t, p, chapters) for t, p in zip(flat, found)):
                fits = False
                doubtful.append((month, day, period))
        matched += fits
        listed += not fits
        index = iter(range(len(found)))
        entry = {
            "m": month, "d": day, "p": period,
            "k": [clean(key), next(index) if fits else None],
            "q": [[[t, next(index) if fits else None] for t in each] for each in quotes],
            "r": found,
        }
        out.append(entry)
    print(f"{len(out)} readings; {matched} matched to their places, {listed} listed together")
    print(f"{len(doubtful)} where a quotation did not fit its place:", doubtful[:12])
    print(f"{len(changed)} broken words joined:", sorted(set(changed)))
    print(f"{len(unknown)} places not understood:")
    for each in unknown[:40]:
        print("  ", each)
    target = HERE / "assets" / "daily_light.json.gz"
    data = json.dumps(out, ensure_ascii=False, separators=(",", ":")).encode()
    target.write_bytes(gzip.compress(data, 9, mtime=0))
    print(f"wrote {target} ({target.stat().st_size / 1e3:.0f} KB, {len(data) / 1e3:.0f} KB raw)")


if __name__ == "__main__":
    main()
