"""Builds assets/quotes.json.gz: where the New Testament uses the words of the
Old Testament, found by comparing the two texts, plus a short hand-checked
list of places that echo books outside the Old Testament.

A New Testament verse is matched to an Old Testament verse the cross-reference
list already joins it to, when the two share a run of words that is not a
phrase found all over the Old Testament. Long runs, or shorter ones after
a phrase such as "it is written", count as quotations; the rest as echoes.

Run: python3 tool/build_quotes.py
"""

import collections
import gzip
import json
import os
import re
import sqlite3
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
STOP = set(
    "the of and to in a an is are was were be been will shall you your i my me we our he his him "
    "she her it its they their them who whom that this these those for with on at by from as but or "
    "not no do does did have has had so then when what which there here all up out into upon".split()
)
FORMULA = re.compile(
    r"(it is written|it was written|is written|as it is written|written in|scripture|the prophet|"
    r"prophets|spoken through|spoken by|fulfilled|fulfill|he says|she says|it says|says,|said,|"
    r"david says|david said|moses says|isaiah says|did you never read|have you not read|"
    r"have you never read|the law says|in the law|what does the scripture)",
    re.I,
)


def open_db(name):
    path = os.path.join(tempfile.mkdtemp(), name + ".db")
    with open(path, "wb") as out:
        out.write(gzip.open(os.path.join(ROOT, "assets", name + ".db.gz")).read())
    return sqlite3.connect(path)


def words(text):
    return re.findall(r"[a-z']+", text.lower().replace("’", "'"))


def best_run(a, b):
    index = collections.defaultdict(list)
    for j, word in enumerate(b):
        index[word].append(j)
    best, at = 0, None
    for i, word in enumerate(a):
        for j in index.get(word, ()):
            k = 0
            while i + k < len(a) and j + k < len(b) and a[i + k] == b[j + k]:
                k += 1
            if k > best:
                best, at = k, i
    return best, at


def main():
    bible = open_db("bible")
    writings = open_db("writings")
    names = {}
    for db in (bible, writings):
        for book_id, name in db.execute("SELECT id, name FROM book"):
            names[name] = book_id
    names["2 Enoch"] = names["2 Enoch (Secrets of Enoch)"]
    text = {}
    for book, chapter, label, english in bible.execute(
        "SELECT book, chapter, label, english FROM verse WHERE book <= 81 AND book NOT BETWEEN 40 AND 54"
    ):
        try:
            text[(book, chapter, int(label))] = english
        except ValueError:
            pass
    tokens = {key: words(value) for key, value in text.items()}
    seen = collections.defaultdict(set)
    for key, ws in tokens.items():
        if key[0] <= 39:
            for i in range(len(ws) - 5):
                seen[" ".join(ws[i : i + 6])].add(key)
            for n in (4, 5):
                for i in range(len(ws) - n + 1):
                    seen[" ".join(ws[i : i + n])].add(key)
    rows = bible.execute(
        "SELECT book, chapter, verse, to_book, to_chapter, to_verse, to_end, votes "
        "FROM xref WHERE book BETWEEN 55 AND 81 AND to_book <= 39"
    ).fetchall()
    best = {}
    for book, chapter, verse, to_book, to_chapter, to_verse, to_end, votes in rows:
        a = tokens.get((book, chapter, verse))
        b = tokens.get((to_book, to_chapter, to_verse))
        if not a or not b:
            continue
        n, at = best_run(a, b)
        if n < 3:
            continue
        run = a[at : at + n]
        content = [w for w in run if w not in STOP]
        rarity = len(seen.get(" ".join(run[: min(n, 6)]), ())) if n >= 4 else 99
        formula = bool(
            FORMULA.search(text[(book, chapter, verse)])
            or FORMULA.search(text.get((book, chapter, verse - 1), ""))
        )
        keep = (
            n >= 8
            or (n >= 6 and rarity <= 5)
            or (n >= 5 and rarity <= 3)
            or (n >= 4 and formula and rarity <= 2)
            or (n >= 3 and formula and votes >= 20 and rarity <= 1)
        )
        if n >= 5 and formula and rarity <= 2:
            keep = keep and len(content) >= 1
        elif n >= 5:
            keep = keep and len(content) >= 2
        elif n >= 4:
            keep = keep and len(content) >= 3
        else:
            keep = keep and len(content) >= 2
        if not keep:
            continue
        end = None
        if to_end:
            last_chapter, _, last_verse = str(to_end).partition(":")
            if int(last_chapter) == to_chapter and int(last_verse) > to_verse:
                end = int(last_verse)
        kind = 1 if (n >= 8 or (formula and n >= 5)) else 0
        slot = (book, chapter, verse, to_book, to_chapter)
        row = [book, chapter, verse, to_book, to_chapter, to_verse, end, kind, " ".join(run), n]
        if slot not in best or best[slot][9] < n:
            best[slot] = row
    per_verse = collections.defaultdict(list)
    for row in best.values():
        per_verse[tuple(row[:3])].append(row)
    out = []
    for key in sorted(per_verse):
        for row in sorted(per_verse[key], key=lambda r: -r[9])[:3]:
            out.append(row[:9])
    # Places that echo books outside the Old Testament.
    for line in open(os.path.join(ROOT, "tool", "quotes_outside.txt")):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        left, right, how, note = (part.strip() for part in line.split("|"))
        nt = re.match(r"(.+) (\d+):(\d+)(?:-\d+)?$", left)
        src = re.match(r"(.+) (\d+):(\d+)$", right)
        nt_book, nt_chapter, nt_verse = nt.group(1), int(nt.group(2)), int(nt.group(3))
        s_book, s_chapter, s_verse = src.group(1), int(src.group(2)), int(src.group(3))
        for label, book, chapter, verse in (
            (left, nt_book, nt_chapter, nt_verse),
            (right, s_book, s_chapter, s_verse),
        ):
            db = writings if names[book] > 83 else bible
            found = db.execute(
                "SELECT 1 FROM verse WHERE book = ? AND chapter = ? AND CAST(label AS INTEGER) = ?",
                (names[book], chapter, verse),
            ).fetchone()
            if not found:
                sys.exit(f"missing verse in outside list: {label}")
        out.append(
            [
                names[nt_book], nt_chapter, nt_verse,
                names[s_book], s_chapter, s_verse, None,
                2 if how == "quoted" else 3, note,
            ]
        )
    data = json.dumps(out, ensure_ascii=False, separators=(",", ":")).encode()
    target = os.path.join(ROOT, "assets", "quotes.json.gz")
    with gzip.GzipFile(target, "wb", compresslevel=9, mtime=0) as f:
        f.write(data)
    counts = collections.Counter(row[7] for row in out)
    print(len(out), "rows", dict(counts), os.path.getsize(target), "bytes")


if __name__ == "__main__":
    main()
