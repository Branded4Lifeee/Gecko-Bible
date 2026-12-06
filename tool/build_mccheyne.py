"""Build lib/data/mccheyne_days.dart from M'Cheyne's calendar of Bible readings.

Usage: python3 tool/build_mccheyne.py <calendar.pdf>
The PDF is David Haslam's table of the calendar (1842, public domain). It is
read with pdftotext (poppler). Each day has four readings: two for the family
and two in secret. Where the table gives part of a chapter, the whole chapter is
kept, so a day that splits one is read in two goes over it twice.

Each of the four readings in a day must carry on from the one before it in
that column, and a column that breaks the run is reported; the table has a
slip or two, and they are mended here so that the chapters run in order.
"""

import re
import subprocess
import sys
from pathlib import Path

from build_db import BOOKS

# How the table misspells a name.
NAMES = {"Phillipians": "Philippians"}
MONTHS = ("January February March April May June July August September "
          "October November December").split()
ROW = re.compile(r"\s{2,}")


def book_numbers():
    """Book names as the table spells them, to the app's numbers."""
    names = {}
    packed = Path(__file__).resolve().parent.parent / "assets" / "bible.db.gz"
    import gzip, sqlite3, tempfile
    with tempfile.TemporaryDirectory() as scratch:
        path = Path(scratch) / "bible.db"
        path.write_bytes(gzip.decompress(packed.read_bytes()))
        db = sqlite3.connect(path)
        for number, name, chapters in db.execute(
            "SELECT id, name, (SELECT MAX(chapter) FROM verse WHERE book = id) "
            "FROM book WHERE id <= 81"
        ):
            names[name] = (number, chapters)
        db.close()
    return names


def chapters_of(text):
    """"11 , 12:1-21" is chapters 11 and 12; "1:39-80" is chapter 1."""
    found = []
    for piece in text.split(","):
        chapter = int(piece.strip().split(":")[0].split("-")[0])
        if chapter not in found:
            found.append(chapter)
    return found


def main():
    text = subprocess.run(
        ["pdftotext", "-layout", sys.argv[1], "-"],
        capture_output=True, text=True, check=True,
    ).stdout
    books = book_numbers()
    month, days = None, []
    for line in text.splitlines():
        found = re.search(r"Cheyne's\s+(" + "|".join(MONTHS) + r")\s+calendar", line)
        if found:
            month = found.group(1)
            continue
        cells = ROW.split(line.strip())
        if month and len(cells) == 9 and cells[4].isdigit():
            days.append([
                (cells[0], cells[1]), (cells[2], cells[3]),
                (cells[5], cells[6]), (cells[7], cells[8]),
            ])
    assert len(days) == 365, len(days)

    columns = [[] for _ in range(4)]
    for day, readings in enumerate(days, 1):
        for column, (name, chapters) in enumerate(readings):
            number, size = books[NAMES.get(name, name)]
            for chapter in chapters_of(chapters):
                assert 1 <= chapter <= size, (day, name, chapter)
                columns[column].append([day, number, chapter])

    # A column reads on in order: the same chapter again only where a table
    # row splits it, and otherwise the next one, or the first of the next book.
    for column in columns:
        for index in range(1, len(column) - 1):
            day, book, chapter = column[index]
            _, last_book, last = column[index - 1]
            _, next_book, following = column[index + 1]
            if (book, chapter) in ((last_book, last),):
                continue
            if last_book == book and chapter != last + 1:
                if following == last + 2 and next_book == book:
                    print(f"day {day}: chapter {chapter} should be {last + 1}")
                    column[index][2] = last + 1

    lines = []
    for day in range(1, 366):
        parts = []
        for column in columns:
            each = [(book, chapter) for d, book, chapter in column if d == day]
            parts.append(
                f"{each[0][0]}.{','.join(str(c) for _, c in each)}"
            )
        lines.append(" ".join(parts))
    target = Path(__file__).resolve().parent.parent / "lib" / "data" / "mccheyne_days.dart"
    body = "".join(f"  '{line}',\n" for line in lines)
    target.write_text(
        "// Robert Murray M'Cheyne's calendar of Bible readings (1842), a day on each\n"
        "// line: the four readings, as book.chapter or book.chapter,chapter.\n"
        "// Made by tool/build_mccheyne.py.\n"
        "const mcCheyneDays = [\n" + body + "];\n"
    )
    print(f"wrote {target} ({len(lines)} days)")


if __name__ == "__main__":
    main()
