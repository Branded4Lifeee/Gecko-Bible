"""Build assets/greek_apocrypha.db.gz: the Greek of the Apocrypha, set verse by verse
beside the app's English.

Usage: python3 tool/build_apocrypha_greek.py <sources-dir> [report-file]

The directory holds grcbrent/ (eBible, the Greek Septuagint compiled by Sir Lancelot
Brenton, public domain) and eng-Brenton/ (eBible, his English, public domain).

The app's English is the World English Bible, whose verse numbers do not always
follow Brenton's. Where both number a chapter alike the verses are paired by number.
Elsewhere each Greek verse is matched to the English verse it renders, by comparing
Brenton's English, which is numbered as his Greek is, with the app's English. A pair
is kept only when the two read alike; the rest stay English alone. The result and
what was left out are written to the report.

Standard library only.
"""

import gzip
import math
import os
import re
import sqlite3
import sys
import tempfile
from collections import Counter
from pathlib import Path

import build_db as source

ROOT = Path(__file__).resolve().parent.parent

# App book code -> [(Greek file, chapter the file's first chapter becomes)].
# The app sets the Letter of Jeremiah as Baruch 6, and Susanna and Bel as Daniel 13
# and 14.
FILES = {
    "TOB": [("41-TOB", 1)],
    "JDT": [("42-JDT", 1)],
    "ESG": [("43-ESG", 1)],
    "WIS": [("45-WIS", 1)],
    "SIR": [("46-SIR", 1)],
    "BAR": [("47-BAR", 1), ("48-LJE", 6)],
    "DAG": [("66-DAG", 1), ("50-SUS", 13), ("51-BEL", 14)],
    "1MA": [("52-1MA", 1)],
    "2MA": [("53-2MA", 1)],
    "1ES": [("54-1ES", 1)],
    "MAN": [("55-MAN", 1)],
    "3MA": [("57-3MA", 1)],
    "4MA": [("59-4MA", 1)],
    "PS2": [("20-PSA", 151)],
}
# Books with no Greek in Brenton's edition (2 Esdras is known in Latin and other
# languages only).
NO_GREEK = {"2ES": "known only in Latin and other languages"}

STOP = set(
    "the and that with for his her they them their him she you your are was were not "
    "but have had has this these those from will shall unto thou thee thy thine hath "
    "doth said when then there which who whom what upon into out all any one also its "
    "our over than been being would could should may might very more most such each "
    "both about after before because against while where whose".split()
)

# A pair needs this much likeness to be worth keeping, and the matcher a little more
# to pair verses of different number.
BASE = 0.12
KEEP = 0.20
# Displaced verses, matched across a book, must be much surer.
FAR_KEEP = 0.35
FAR_MARGIN = 0.12


def stem(word):
    for suffix in ("ings", "ing", "edly", "ed", "es", "s", "ly", "eth", "est", "th"):
        if len(word) > len(suffix) + 3 and word.endswith(suffix):
            return word[: -len(suffix)]
    return word


def tokens(text):
    return [
        stem(word)
        for word in re.findall(r"[a-z]+", text.lower())
        if len(word) > 2 and word not in STOP
    ]


class Likeness:
    """How alike two English passages read, from the words they share."""

    def __init__(self, texts):
        frequency = Counter()
        for text in texts:
            frequency.update(set(tokens(text)))
        total = len(texts)
        self.weight = {w: math.log(total / (1 + n)) + 1 for w, n in frequency.items()}
        self.cache = {}

    def vector(self, text):
        found = self.cache.get(text)
        if found is None:
            counts = Counter(tokens(text))
            raw = {w: (1 + math.log(n)) * self.weight.get(w, 1) for w, n in counts.items()}
            norm = math.sqrt(sum(x * x for x in raw.values())) or 1
            found = self.cache[text] = {w: x / norm for w, x in raw.items()}
        return found

    def between(self, one, other):
        a, b = self.vector(one), self.vector(other)
        if len(a) > len(b):
            a, b = b, a
        return sum(x * b.get(w, 0) for w, x in a.items())


def labels_in(label):
    """The verse numbers a label covers: "15-16" is 15 and 16."""
    match = re.fullmatch(r"(\d+)-(\d+)", label)
    if match:
        return [str(n) for n in range(int(match.group(1)), int(match.group(2)) + 1)]
    return [label]


def read_greek(sources, code):
    """{chapter: [(label, greek, brenton english)]} in the app's chapter numbers."""
    chapters = {}
    for stem_, first in FILES[code]:
        [greek_path] = (sources / "grcbrent").glob(f"{stem_}grcbrent.usfm")
        [english_path] = (sources / "eng-Brenton").glob(f"{stem_}eng-Brenton.usfm")
        _, greek = source.parse_usfm(greek_path)
        _, english = source.parse_usfm(english_path)
        for chapter, verses in greek.items():
            if code == "PS2" and chapter != 151:
                continue
            own = {label: text for label, _, text in english.get(chapter, [])}
            mapped = chapter - 1 + first if code != "PS2" else 1
            chapters[mapped] = [
                (label, text, own.get(label, "")) for label, _, text in verses if text
            ]
            if code == "PS2":
                # Brenton runs the title into the first verse; the app has them apart.
                label, text, theirs = chapters[mapped][0]
                title, _, rest = text.partition(". ")
                title_english, _, rest_english = theirs.partition(". ")
                chapters[mapped][0:1] = [
                    ("0", title + ".", title_english + "."),
                    ("1", rest, rest_english),
                ]
    return chapters


def align(web, greek, likeness):
    """Pair app verses with Greek verses, keeping their order.

    web is [(ord, label, english)], greek is [(label, greek, english)]. One verse may
    answer to several on the other side. Returns [(web indexes, greek indexes,
    likeness)]. Leaving a verse out costs in proportion to its length, so that a long
    verse is not matched by only a part of what it renders."""
    n, m = len(web), len(greek)
    web_cost = [0.003 * len(w[2].split()) for w in web]
    greek_cost = [0.003 * len(g[2].split()) for g in greek]
    shapes = (
        [(1, b) for b in range(1, 21)] + [(a, 1) for a in range(2, 7)] + [(2, 2), (3, 2), (2, 3)]
    )
    best = {(0, 0): (0.0, None)}

    def group(i, j, a, b):
        english = " ".join(w[2] for w in web[i : i + a])
        theirs = " ".join(g[2] for g in greek[j : j + b])
        score = likeness.between(english, theirs)
        same = a == 1 and b == 1 and web[i][1] == greek[j][0]
        extra = 0.01 * (a + b - 2)
        return score, score - BASE - extra + (0.10 if same else 0)

    for i in range(n + 1):
        for j in range(m + 1):
            here = best.get((i, j))
            if here is None:
                continue
            moves = []
            if i < n:
                moves.append((1, 0, -web_cost[i]))
            if j < m:
                moves.append((0, 1, -greek_cost[j]))
            for a, b in shapes:
                if i + a <= n and j + b <= m:
                    moves.append((a, b, group(i, j, a, b)[1]))
            for a, b, gain in moves:
                key = (i + a, j + b)
                value = here[0] + gain
                if key not in best or value > best[key][0] + 1e-12:
                    best[key] = (value, (i, j, a, b))
    pairs, key = [], (n, m)
    while key != (0, 0):
        _, step = best[key]
        i, j, a, b = step
        if a and b:
            pairs.append((list(range(i, i + a)), list(range(j, j + b)), group(i, j, a, b)[0]))
        key = (i, j)
    return pairs[::-1]


def main():
    sources = Path(sys.argv[1])
    report_path = Path(sys.argv[2]) if len(sys.argv) > 2 else None
    with tempfile.TemporaryDirectory() as scratch:
        copy = Path(scratch) / "bible.db"
        copy.write_bytes(gzip.decompress((ROOT / "assets/bible.db.gz").read_bytes()))
        app = sqlite3.connect(copy)
        ids = {}
        names = {}
        for book, code, name in app.execute(
            "SELECT id, code, name FROM book WHERE section = 'Apocrypha'"
        ):
            ids[code], names[code] = book, name
        english = {}
        for code in list(FILES) + list(NO_GREEK):
            english[code] = {}
            for chapter, order, label, text in app.execute(
                "SELECT chapter, ord, label, english FROM verse WHERE book = ? "
                "ORDER BY chapter, ord",
                (ids[code],),
            ):
                english[code].setdefault(chapter, []).append((order, label, text))
        app.close()

        greek = {code: read_greek(sources, code) for code in FILES}
        corpus = [t for code in english for ch in english[code].values() for _, _, t in ch]
        corpus += [e for code in greek for ch in greek[code].values() for _, _, e in ch]
        likeness = Likeness(corpus)

        rows, summary = [], []
        review = [] if os.environ.get("GREEK_REVIEW") else None
        for code in FILES:
            # (chapter, index in chapter) -> (Greek text, likeness, how)
            found = {}
            used = set()  # (chapter, Greek index)
            for chapter, web in sorted(english[code].items()):
                theirs = greek[code].get(chapter, [])
                if not theirs:
                    continue
                # A chapter numbered alike in both is paired by number, provided the
                # two read alike on the whole.
                if [w[1] for w in web] == [g[0] for g in theirs]:
                    mean = sum(
                        likeness.between(w[2], g[2]) for w, g in zip(web, theirs)
                    ) / len(web)
                    if mean >= 0.25:
                        for w, g in enumerate(theirs):
                            found[(chapter, w)] = (g[1], mean, "number", g[2])
                            used.add((chapter, w))
                        continue
                for ws, gs, score in align(web, theirs, likeness):
                    same = (
                        len(ws) == 1
                        and len(gs) == 1
                        and web[ws[0]][1] == theirs[gs[0]][0]
                    )
                    if score >= KEEP or (same and score >= BASE - 0.02):
                        text = " ".join(theirs[g][1] for g in gs)
                        also = " ".join(theirs[g][2] for g in gs)
                        also = f"[{' '.join(theirs[g][0] for g in gs)}] {also}"
                        for w in ws:
                            found[(chapter, w)] = (
                                text,
                                score,
                                "number" if same else "match",
                                also,
                            )
                        used.update((chapter, g) for g in gs)
            # Verses the order did not place (a displaced passage): pair what is left
            # across the book, only where each is the other's clear first choice.
            loose_web = [
                (chapter, w)
                for chapter, web in english[code].items()
                for w in range(len(web))
                if (chapter, w) not in found
            ]
            loose_greek = [
                (chapter, g)
                for chapter, items in greek[code].items()
                for g in range(len(items))
                if (chapter, g) not in used
            ]
            if loose_web and loose_greek:

                def rank(own, others, pick_own, pick_other):
                    result = {}
                    for key in own:
                        scores = sorted(
                            (
                                (likeness.between(pick_own(key), pick_other(o)), o)
                                for o in others
                            ),
                            key=lambda pair: pair[0],
                            reverse=True,
                        )
                        if scores and scores[0][0] >= FAR_KEEP:
                            second = scores[1][0] if len(scores) > 1 else 0
                            if scores[0][0] - second >= FAR_MARGIN:
                                result[key] = scores[0]
                    return result

                web_text = lambda k: english[code][k[0]][k[1]][2]
                greek_text = lambda k: greek[code][k[0]][k[1]][2]
                forward = rank(loose_web, loose_greek, web_text, greek_text)
                backward = rank(loose_greek, loose_web, greek_text, web_text)
                for key, (score, other) in forward.items():
                    if backward.get(other, (0, None))[1] == key:
                        found[key] = (
                            greek[code][other[0]][other[1]][1],
                            score,
                            "far",
                            f"[{other[0]}:{greek[code][other[0]][other[1]][0]}] "
                            + greek[code][other[0]][other[1]][2],
                        )
            for (chapter, w), (text, score, how, theirs_) in sorted(found.items()):
                rows.append((ids[code], chapter, english[code][chapter][w][0], text))
                if how != "number" and review is not None:
                    web_ = english[code][chapter][w]
                    review.append(
                        f"{code} {chapter}:{web_[1]} {how} {score:.2f}\n"
                        f"   app     {web_[2][:150]}\n   brenton {theirs_[:150]}"
                    )
            unplaced = [
                f"{chapter}:{web[w][1]}"
                for chapter, web in sorted(english[code].items())
                for w in range(len(web))
                if (chapter, w) not in found
            ]
            total = sum(len(web) for web in english[code].values())
            by = Counter(value[2] for value in found.values())
            summary.append((code, total, len(found), by["number"], by["match"], by["far"], unplaced))
        for code, why in NO_GREEK.items():
            total = sum(len(web) for web in english[code].values())
            summary.append((code, total, 0, 0, 0, 0, [why]))

        target = ROOT / "assets/greek_apocrypha.db.gz"
        out = Path(scratch) / "greek.db"
        db = sqlite3.connect(out)
        db.execute(
            "CREATE TABLE greek(book INTEGER, chapter INTEGER, ord INTEGER, "
            "original TEXT, PRIMARY KEY(book, chapter, ord)) WITHOUT ROWID"
        )
        db.executemany("INSERT INTO greek VALUES(?,?,?,?)", sorted(rows))
        db.commit()
        db.execute("VACUUM")
        db.close()
        target.write_bytes(gzip.compress(out.read_bytes(), 9, mtime=0))

    if review is not None:
        Path(os.environ["GREEK_REVIEW"]).write_text("\n".join(review), encoding="utf-8")
    report = [
        "| Book | Verses | With Greek | Same number | Matched by reading | Matched across the book | English only |",
        "|---|---|---|---|---|---|---|",
    ]
    for code, total, kept, number, match, far, unplaced in summary:
        report.append(
            f"| {names.get(code, code)} | {total} | {kept} | {number} | {match} | {far} | {total - kept} |"
        )
    detail = [
        f"- {names.get(code, code)}: " + ", ".join(unplaced)
        for code, _, _, _, _, _, unplaced in summary
        if unplaced
    ]
    text = "\n".join(report) + "\n\nEnglish only:\n" + "\n".join(detail) + "\n"
    print(text)
    print(f"wrote {target} ({target.stat().st_size / 1e6:.2f} MB)")
    if report_path:
        report_path.write_text(text, encoding="utf-8")


if __name__ == "__main__":
    main()
