"""Build assets/translations.db.gz, the older English translations that can be
read beside the main text.

Usage: python3 tool/build_translations.py <sources-dir>
The directory holds eng-kjv2006/ and eng-asv/, the unzipped eBible USFM files.
Prints where their verse numbers differ from the main text's. Standard library
only.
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

# (code in the app, folder). Only the Old and New Testament are taken.
EDITIONS = (("kjv", "eng-kjv2006"), ("asv", "eng-asv"))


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
        for code, folder in EDITIONS:
            count = 0
            missing, extra = [], []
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
                        if text:
                            found[number] = f"{found.get(number, '')} {text}".strip()
                    db.executemany(
                        "INSERT INTO verse VALUES(?,?,?,?,?)",
                        [(code, book_id, chapter, n, t) for n, t in found.items()],
                    )
                    count += len(found)
                    wanted = {
                        int(re.match(r"\d+", label).group())
                        for (label,) in theirs.execute(
                            "SELECT label FROM verse WHERE book=? AND chapter=?",
                            (book_id, chapter),
                        )
                    }
                    missing += [(usfm, chapter, n) for n in sorted(wanted - set(found))]
                    extra += [(usfm, chapter, n) for n in sorted(set(found) - wanted)]
            print(f"{code}: {count} verses")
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
