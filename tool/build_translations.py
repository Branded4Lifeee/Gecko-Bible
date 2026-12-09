"""Build assets/translations.db.gz, the older English translations and the
public-domain Bibles in other languages that can be read beside the main text.

Usage: python3 tool/build_translations.py <sources-dir>
The directory holds the unzipped eBible USFM files, one folder for each edition
named in EDITIONS below. Prints where their verse numbers differ from the main
text's. Standard library only.

The English ones are kept whole, because the King James fills in the verses the
main text skips. The others must line up with the main text, whose verse
numbers are the English ones: a chapter that does not is left out (see
`aligned`) rather than shown under the wrong verses.
"""

import gzip
import re
import shutil
import sqlite3
import sys
import tempfile
from pathlib import Path

from build_db import BOOKS, parse_usfm

ROOT = Path(__file__).resolve().parent.parent

# (code in the app, folder, held to the main text's verse numbers). Only the Old
# and New Testament are taken.
EDITIONS = (
    ("kjv", "eng-kjv2006", False),
    ("asv", "eng-asv", False),
    ("spanish", "spaRV1909", True),
    ("german", "deu1912", True),
    ("french", "fraLSG", True),
    ("italian", "ita1927", True),
    ("vietnamese", "vie1934", True),
)


def aligned(book, found, wanted):
    """The verses of a chapter in the main text's numbering, or None.

    [found] is the edition's verse numbers and texts, [wanted] the main text's
    numbers. Where the edition counts a Psalm's title as one or two verses, as
    the Hebrew does, every number is moved back. A chapter that still has some
    verse the main text has missing, or runs on past where the main text ends,
    is numbered another way, and is dropped.
    """
    most = max(wanted) if wanted else 0
    over = max(found) - most if found else 0
    if book == "PSA" and over in (1, 2) and min(found) == 1:
        found = {n - over: t for n, t in found.items() if n > over}
    if not wanted <= set(found) or (found and max(found) > most):
        return None
    return found


def main(sources):
    with tempfile.TemporaryDirectory() as scratch:
        main_text = Path(scratch) / "bible.db"
        main_text.write_bytes(gzip.decompress((ROOT / "assets/bible.db.gz").read_bytes()))
        theirs = sqlite3.connect(main_text)
        out = Path(scratch) / "translations.db"
        db = sqlite3.connect(out)
        db.execute(
            "CREATE TABLE verse(code TEXT, book INTEGER, chapter INTEGER, "
            "number INTEGER, text TEXT, "
            "PRIMARY KEY(code, book, chapter, number)) WITHOUT ROWID"
        )
        for code, folder, held in EDITIONS:
            count = 0
            missing, extra, dropped = [], [], []
            for book_id, (usfm, _, section, _) in enumerate(BOOKS, 1):
                if section == "Apocrypha":
                    continue
                [path] = (sources / folder).glob(f"*-{usfm}{folder}.usfm")
                _, chapters = parse_usfm(path)
                for chapter, verses in chapters.items():
                    found = {}
                    for label, _, text in verses:
                        number = int(re.match(r"\d+", label).group())
                        # Paragraph marks belong to the printed page.
                        text = " ".join(text.replace("¶", " ").split())
                        # Psalm titles are not wanted in another language.
                        if text and (number or not held):
                            found[number] = f"{found.get(number, '')} {text}".strip()
                    wanted = {
                        int(re.match(r"\d+", label).group())
                        for (label,) in theirs.execute(
                            "SELECT label FROM verse WHERE book=? AND chapter=?",
                            (book_id, chapter),
                        )
                    }
                    if held:
                        wanted.discard(0)
                        found = aligned(usfm, found, wanted)
                        if found is None:
                            dropped.append((usfm, chapter))
                            continue
                    db.executemany(
                        "INSERT INTO verse VALUES(?,?,?,?,?)",
                        [(code, book_id, chapter, n, t) for n, t in found.items()],
                    )
                    count += len(found)
                    missing += [(usfm, chapter, n) for n in sorted(wanted - set(found))]
                    extra += [(usfm, chapter, n) for n in sorted(set(found) - wanted)]
            print(f"{code}: {count} verses")
            if held:
                print(f"  chapters left out: {len(dropped)} {dropped[:12]}")
            print(f"  in the main text only: {len(missing)} {missing[:12]}")
            print(f"  in this one only: {len(extra)} {extra[:24]}")
        db.commit()
        db.execute("VACUUM")
        db.close()
        theirs.close()
        target = ROOT / "assets/translations.db.gz"
        with out.open("rb") as raw, target.open("wb") as packed:
            # No file name or time inside, so the same input gives the same file.
            with gzip.GzipFile(filename="", mode="wb", fileobj=packed, mtime=0) as gz:
                shutil.copyfileobj(raw, gz)
        print(f"{target.name}: {target.stat().st_size:,} bytes")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
