"""Study material printed with the Apocrypha, 1 Enoch and Jubilees.

The main database holds only the verse text of these books. Their sources also
carry translators' footnotes (World English Bible), chapter outlines with
references (Charles, Jubilees) and section headings (Charles, 1 Enoch).
"""

import re

import import_study as study
from build_db import SKIPPED_MARKERS, clean

CHAPTER = -1  # a link that belongs to a whole chapter, not one verse

_NOTE = re.compile(r"\\(f|x)\s.*?\\\1\*")


def _plain_note(raw):
    body = re.sub(r"^\\[fx] \S+ ", "", raw)
    body = re.sub(r"\\(?:fr|xo) \S+ ", "", body)
    return clean(body)


def footnotes(path):
    """Yield (chapter, verse, kind, anchor, text) for each USFM note."""
    chapter, verse, said = 0, None, ""
    heading = []  # notes on a section heading go with the verse after it
    for line in path.read_text(encoding="utf-8-sig").splitlines():
        line = line.strip()
        if SKIPPED_MARKERS.match(line):
            continue
        if re.match(r"\\s\d? ", line):
            heading += [(note.group(1), _plain_note(note.group()))
                        for note in _NOTE.finditer(line)]
            continue
        if line.startswith("\\c "):
            chapter, verse, said = int(line.split()[1]), None, ""
            continue
        parts = re.split(r"\\v (\S+) ?", line)
        segments = [(None, parts[0])] + list(zip(parts[1::2], parts[2::2]))
        for label, text in segments:
            if label is not None:
                verse, said = int(re.match(r"\d+", label).group()), ""
                for kind, body in heading:
                    yield chapter, verse, kind, "", body
                heading = []
            end = 0
            for note in _NOTE.finditer(text):
                said = f"{said} {clean(text[end:note.start()])}".strip()
                end = note.end()
                if chapter:
                    anchor = " ".join(said.split()[-3:])
                    yield (chapter, verse or 1, note.group(1), anchor,
                           _plain_note(note.group()))
            said = f"{said} {clean(text[end:])}".strip()


def reference_finder(books):
    """A function listing (book id, chapter, verse, end) named in English text."""
    names = {name: book for book, name in books}
    for alias, name in (("Psalm", "Psalms"), ("Wisdom", "Wisdom of Solomon"),
                        ("Song of Songs", "Song"), ("Song of Solomon", "Song"),
                        ("Ecclesiasticus", "Sirach")):
        names[alias] = names[name]
    book_names = "|".join(sorted(map(re.escape, names), key=len, reverse=True))
    more = r"((?:,\s?\d+(?:[-–]\d+)?(?![\d:]|\s[A-Z]))*)"
    first = re.compile(
        rf"(?<![\w])({book_names})\.? (\d+)\s?[:.]\s?(\d+)(?:[-–](\d+)(?![\d:]))?"
        + more)
    again = re.compile(
        r"(?:\s*(?:;|,? and|,))\s*(\d+):(\d+)(?:[-–](\d+)(?![\d:]))?" + more)

    def find(text):
        found = []
        for match in first.finditer(text):
            book = names[match[1]]
            groups, position = match.groups()[1:], match.end()
            while True:
                chapter, verse, end, extra = groups
                found.append((book, int(chapter), int(verse),
                              int(end) if end else None))
                found += [(book, int(chapter), int(a), int(b) if b else None)
                          for a, b in re.findall(r"(\d+)(?:[-–](\d+))?", extra)]
                following = again.match(text, position)
                if not following:
                    break
                groups, position = following.groups(), following.end()
        return found

    return find


def apocrypha(sources, books, codes):
    """Notes and links from the footnotes of the Apocrypha.

    books is [(id, name)] for the main database; codes is {id: USFM code}.
    """
    find = reference_finder(books)
    notes, links = [], []
    for book, code in codes.items():
        [path] = (sources / "eng-web").glob(f"*-{code}eng-web.usfm")
        for chapter, verse, kind, anchor, text in footnotes(path):
            if kind == "f":
                where = f"At “…{anchor}”: " if anchor else ""
                notes.append((book, chapter, verse, where + text))
            # A cross reference, or a note that opens by telling the reader to
            # compare, is a link. Anything else only mentions the passage.
            loose = int(kind == "f" and not re.match(r"(?i)(see|compare)\b", text))
            links += [(book, chapter, verse, *target, loose)
                      for target in find(text)]
    return notes, links


def verse_rows(book, chapters, headings):
    """Rows for the verse table; headings is {(chapter, position): title}."""
    return [(book, chapter, position, label, headings.get((chapter, position)), text)
            for chapter, verses in sorted(chapters.items())
            for position, (label, text) in enumerate(verses)]


def enoch(sources, ids):
    """Text, notes and links from the 1917 Charles edition of 1 Enoch."""
    book = ids["1EN"]
    headings, remarks = {}, []
    chapters = study.enoch(sources / "enoch/pg77935.txt", headings, remarks)
    # Both statements are in the printed introduction (footnote 15 and the
    # section on the book's importance for Christian origins).
    quoted = ("From the introduction of this edition: “i. 9, v. 4, xxvii. 2 are "
              "quoted in the Epistle of St. Jude 14, 15.”")
    compared = ("The introduction of this edition notes Burkitt’s remarks on the "
                "relationship between 1 Enoch lxii and Matthew xxv. 31–46.")
    notes = [(book, chapter, verse, quoted)
             for chapter, verse in ((1, 9), (5, 4), (27, 2))]
    notes.append((book, 62, 1, compared))
    notes += [(book, chapter, verse, f"Editors’ note: {text.removesuffix('—EDD.')}")
              for chapter, verse, text in remarks]
    links = [(book, chapter, verse, ids["JUD"], 1, 14, 15, 0)
             for chapter, verse in ((1, 9), (5, 4), (27, 2))]
    links.append((book, 62, CHAPTER, ids["MAT"], 25, 31, 46, 1))
    return verse_rows(book, chapters, headings), notes, links


# Slips in the typed copy of the Jubilees outlines.
_TYPOS = (("Creaton", "Creation"), ("convenant", "covenant"),
          ("Offersa", "Offers a"), ("scuds Esau", "sends Esau"),
          ("marries leah", "marries Leah"), ("blessees", "blesses"),
          ("Pharoah", "Pharaoh"), ("spirits leads", "spirits lead"),
          ("to run Terah", "to turn Terah"), ("Jacob, departs", "Jacob departs"),
          ("Japeth", "Japheth"), ("eighty day of", "eighth day of"),
          ("Jacob's son's", "Jacob's sons"), ("Shem,Ham", "Shem, Ham"))
# Where the outline leaves words to be understood from the entry before.
_ELLIPSES = {(8, 22): "Ham's inheritance", (8, 25): "Japheth's inheritance",
             (9, 2): "Amongst Shem's children",
             (9, 7): "Amongst Japheth's children",
             (31, 18): "Isaac blesses Judah"}
# The page for chapter 6 prints "vii.20-2" for Noah's sacrifice (Gen. viii).
# Chapter 41 (Judah and Tamar) ends with "xli.13", which is about Pharaoh's
# baker; the intended reference is unclear, so it is left out.
_REFERENCE_FIXES = {(6, "Gen. vii.20-2"): "Gen. viii.20-2",
                    (41, "; xli.13"): ""}

_SPEC = r"\d+[ab]?(?:-\d+[ab]?)?"
_SEGMENT = re.compile(
    rf"\s*(.+?),\s*({_SPEC}(?:,\s*{_SPEC})*)"
    r"(?:\s*\(cf\.\s*((?:Gen|Exod)[^)]*)\))?"
    r"\s*(?:[.:;]|,(?= and)|$)")


def _full(start, end):
    """Expand an abbreviated range: 20-2 means 20 to 22."""
    if end < start:
        end += start - start % 10 ** len(str(end))
    return end


def _verse_numbers(spec):
    for part in spec.split(","):
        start, _, end = re.sub(r"[ab]", "", part).strip().partition("-")
        start = int(start)
        yield from range(start, _full(start, int(end)) + 1 if end else start + 1)


def chapter_references(text, lengths):
    """(book code, chapter, verse, end) from "Gen. vi-viii.19; xi.31, 33-7"."""
    tokens = re.findall(r"Gen|Exod|seqq|[ivxlc]+(?![a-z])|\d+|[-,;.]", text)
    found, book, chapter, position = [], None, None, 0

    def point():
        """One "chapter.verse", "chapter" or "verse" starting at position."""
        nonlocal position
        numeral = number = None
        if position < len(tokens) and re.fullmatch(r"[ivxlc]+", tokens[position]):
            numeral = study.roman(tokens[position].upper())
            position += 1
            if position < len(tokens) and tokens[position] == ".":
                position += 1
        if position < len(tokens) and tokens[position].isdigit():
            number = int(tokens[position])
            position += 1
        return numeral, number

    while position < len(tokens):
        token = tokens[position]
        if token in ("Gen", "Exod"):
            book = "GEN" if token == "Gen" else "EXO"
            position += 1
            if position < len(tokens) and tokens[position] == ".":
                position += 1
            continue
        if token in (",", ";", ".", "-", "seqq"):
            position += 1
            continue
        numeral, verse = point()
        chapter = numeral or chapter
        last_chapter, last_verse = chapter, None
        if position < len(tokens) and tokens[position] == "-":
            position += 1
            numeral_end, number = point()
            if numeral_end:
                last_chapter, last_verse = numeral_end, number
            elif verse is None:
                last_chapter = number
            else:
                last_verse = _full(verse, number)
        elif verse is not None:
            last_verse = verse
        for each in range(chapter, last_chapter + 1):
            length = lengths.get((book, each))
            if not length:
                continue
            start = verse if each == chapter and verse else 1
            end = last_verse if each == last_chapter and last_verse else length
            found.append((book, each, start, end if end > start else None))
        chapter = last_chapter
    return found


def jubilees(sources, ids, lengths):
    """Text, headings and links from Charles's Jubilees.

    The headings and references are the chapter outlines printed with it.
    """
    book = ids["JUB"]
    headings, links = {}, []

    def link(chapter, verse, text):
        links.extend((book, chapter, verse, ids[to], to_chapter, start, end, 0)
                     for to, to_chapter, start, end
                     in chapter_references(text, lengths))

    for chapter in range(1, 51):
        page = (sources / f"jub/{chapter}.htm").read_text(
            encoding="utf-8", errors="replace")
        outline = re.search(r"(?is)<blockquote>\s*<em>(.*?)</em>", page)
        outline = outline or re.search(r"(?is)<em>(.*?)</em>", page)
        outline = " ".join(study.plain(outline.group(1)).split())
        for wrong, right in _TYPOS:
            outline = outline.replace(wrong, right)
        for (number, wrong), right in _REFERENCE_FIXES.items():
            if number == chapter:
                outline = outline.replace(wrong, right)
        # A reference after the final full stop covers the whole chapter.
        closing = re.search(r"(?i)\.\s*\(cf\.\s*([^)]*)\)\s*$", outline)
        if closing:
            link(chapter, CHAPTER, closing.group(1))
            outline = outline[:closing.start() + 1]
        position, found = 0, False
        for match in _SEGMENT.finditer(outline):
            title, spec, compare = match.groups()
            title = title.strip(" .:;")
            title = title.removeprefix("and ").removeprefix("And ")
            title = title[0].upper() + title[1:]
            verses = list(_verse_numbers(spec))
            headings.setdefault((chapter, verses[0]), []).append(title)
            if compare:
                for verse in verses:
                    link(chapter, verse, compare)
            position, found = match.end(), True
        if not found:  # an outline with no verse numbers
            headings[(chapter, 1)] = [outline[position:].strip(" .")]
    headings.update({key: [title] for key, title in _ELLIPSES.items()})
    chapters = study.jubilees(sources / "jub")
    placed = {}
    for (chapter, verse), titles in sorted(headings.items()):
        # An outline can count a verse more than the typed text does.
        verses = chapters[chapter]
        position = next((position for position, (label, _) in enumerate(verses)
                         if int(label) >= verse), len(verses) - 1)
        placed.setdefault((chapter, position), []).extend(titles)
    joined = {key: " / ".join(titles) for key, titles in placed.items()}
    return verse_rows(book, chapters, joined), links
