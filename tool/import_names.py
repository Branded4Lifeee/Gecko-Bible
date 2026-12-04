"""People and places from STEPBible's TIPNR file (CC BY 4.0)."""

import re

from import_study import STEP_NT, STEP_OT, plain

REF = re.compile(r"\b(\w{3})\.(\d+)\.(\d+)")
# The main database puts the 15 Apocrypha books (40-54) between the Testaments.
BOOK_IDS = {code: number for number, code in enumerate(STEP_OT, 1)}
BOOK_IDS.update({code: number for number, code in enumerate(STEP_NT, 55)})


def names(path):
    """Yield (name, kind, summary, refs, (latitude, longitude) or None)."""
    text = path.read_text(encoding="utf-8-sig")
    text = text[text.index("\n$========== PERSON"):]
    for record in re.split(r"(?m)^\$=+", text)[1:]:
        kind, _, body = record.partition("\n")
        lines = body.split("\n")
        name = lines[0].split("\t")[0].split("@")[0].strip()
        summary, refs = "", set()
        found = re.search(r"google\.com/maps/@(-?\d+\.\d+),(-?\d+\.\d+)", lines[0])
        position = (float(found[1]), float(found[2])) if found else None
        for line in lines[1:]:
            if line.startswith("@Short="):
                summary = plain(line[7:].split("\t")[0])
            # "Total" lines abbreviate the references listed in full above them.
            elif line.startswith("\u2013") and not line.startswith("\u2013 Total"):
                cells = line.split("\t")
                if len(cells) > 4:
                    refs.update((BOOK_IDS[book], int(chapter), int(verse))
                                for book, chapter, verse in REF.findall(cells[4])
                                if book in BOOK_IDS)
        if name and refs:
            kind = "Place" if "PLACE" in kind else "Person" if "PERSON" in kind else "Other"
            yield name, kind, summary.lstrip("# "), refs, position
