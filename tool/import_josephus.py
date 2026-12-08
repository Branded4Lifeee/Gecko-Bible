"""Parsers for Whiston's translation of Josephus, from Project Gutenberg.

The Antiquities, the Jewish War, Against Apion and the Life are cited by book,
chapter and section ("Antiquities 18.3.3"), so each book of Josephus becomes one
book of the library, his chapters become chapters and his numbered sections
become verses. Footnotes are Whiston's own.

Each parser returns {chapter: [[label, text, heading], ...]} with a list of
(chapter, label, note) on its `.notes`, like the parsers in import_writings.
"""

import re
from functools import lru_cache

from import_writings import _Chapters
from import_study import roman

SMALL = {"of", "the", "and", "in", "to", "a", "an", "at", "by", "for", "on",
         "with", "from", "into", "as", "or", "but", "nor", "upon", "after",
         "before", "between", "against", "over", "under"}
SECTION = re.compile(r"(\d+)\.\s+(.*)", re.S)
END = re.compile(r"\*\*\* END OF")
NOTES_HEADING = re.compile(r"^\s*(?:[A-Z]+ BOOK \d+ )?FOOTNOTES:?(?:\s*$|\s+(?=\d+ \(return\)))")
RETURN_NOTE = re.compile(r"^\d+ \(return\) \[")
BRACKET = re.compile(r"\s*\[(\d+)\]")


def title_case(text):
    """Whiston's titles capitalize every word; lower the small ones."""
    words, result = text.split(), []
    for index, word in enumerate(words):
        if index and word.lower() in SMALL:
            word = word.lower()
        result.append(word)
    return " ".join(result).rstrip(".")


def _paragraphs(lines):
    block = []
    for line in lines:
        if line.strip():
            block.append(line.rstrip())
        elif block:
            yield block
            block = []
    if block:
        yield block


def _words(lines):
    return " ".join(" ".join(lines).split())


def _split_notes(lines):
    """(body lines, note lines): the notes start at their heading or first note."""
    for index, line in enumerate(lines):
        if NOTES_HEADING.match(line) or RETURN_NOTE.match(line):
            return lines[:index], [NOTES_HEADING.sub("", line), *lines[index + 1:]]
    return lines, []


def _return_notes(lines):
    """Notes printed as "12 (return) [ text ]"."""
    text = "\n".join(lines)
    found = re.findall(
        r"(?ms)^(\d+) \(return\) \[ ?(.*?)\]\s*?(?=^\d+ \(return\) \[|\Z)", text)
    return {int(number): " ".join(re.sub(r"<[^>]+>", "", body).split())
            for number, body in found}


def _bracket_notes(lines):
    """Notes printed as paragraphs that start "[12] "."""
    notes, current = {}, None
    for block in _paragraphs(lines):
        first = re.match(r"\[(\d+)\] ?(.*)", block[0])
        if first:
            current = int(first[1])
            notes[current] = _words([first[2], *block[1:]])
        elif current is not None and not NOTES_HEADING.match(block[0]):
            notes[current] += " " + _words(block)
    return {number: body for number, body in notes.items() if body}


def _footnote_notes(lines):
    """Notes printed as "[Footnote 12: text]"."""
    text = "\n".join(lines)
    found = re.findall(
        r"(?ms)^\[Footnote (\d+): (.*?)\]\s*?(?=^\[Footnote \d+:|\Z)", text)
    return {int(number): " ".join(body.split()) for number, body in found}


def _split_inline(sections):
    """Split off a section the source printed inside the paragraph before it."""
    while True:
        number = int(sections[-1][0]) + 1
        found = re.search(
            rf"(?<=[.!?:;\]\)\"\u201d'])\s+{number}\.\s+(?=[A-Z\"\u201c\[])", sections[-1][1])
        if not found:
            return
        rest = sections[-1][1][found.end():]
        sections[-1][1] = sections[-1][1][:found.start()]
        sections.append([str(number), rest])


def _chapters(lines, preface=False):
    """Chapters from one book: [(number, title, [[label, text], ...])] and problems.

    A chapter is only real once text follows its heading, so a table of contents
    at the start of a book is passed over. A chapter of a single paragraph has no
    number on it. Sections are numbered as printed; a gap means the source skips
    a number, and a number that does not follow on is part of the text.
    """
    result, pending, waiting, sections = [], None, False, None
    if preface:
        pending = (1, "")
    problems = []
    blocks = list(_paragraphs(lines))
    for position, block in enumerate(blocks):
        text = _words(block)
        if re.fullmatch(r"PREFACE(\.\d+)?\.?", text):
            continue
        chapter = re.match(r"CHAPTER (\d+|[IVXL]+)\.?\s*(.*)", text)
        if chapter:
            number = int(chapter[1]) if chapter[1].isdigit() else roman(chapter[1])
            pending, waiting = (number, chapter[2]), not chapter[2]
            continue
        section = re.match(r"(\d+)[.,]\s+(.*)", text)
        if waiting and not section:
            pending, waiting = (pending[0], text), False
            continue
        if re.match(r"BOOK ", text):
            continue
        following = _words(blocks[position + 1]) if position + 1 < len(blocks) else ""
        if pending and not section and re.match(r"1[.,]\s", following):
            # The rest of a chapter title that runs on after a blank line.
            pending = (pending[0], f"{pending[1]} {text}")
            continue
        if pending:
            number = int(section[1]) if section else 1
            body = section[2] if section else re.sub(r"^1\s+(?=[A-Z])", "", text)
            sections = [[str(number), body]]
            result.append((pending[0], title_case(pending[1]), sections))
            pending = waiting = None
            _split_inline(sections)
        elif sections is not None:
            last = int(sections[-1][0])
            if section and last < int(section[1]) <= last + 3:
                if int(section[1]) != last + 1:
                    problems.append((result[-1][0], f"{last} then {section[1]}"))
                sections.append([section[1], section[2]])
            else:
                if section:
                    problems.append((result[-1][0], f"joined '{text[:30]}'"))
                sections[-1][1] += " " + text
            _split_inline(sections)
    return result, problems


ANCHOR = re.compile(r"\s*<a [^>]*>(\d+)</a>")
TOKEN = re.compile(
    r"(?<!\d)(?<!\d\.)(\s?)(?:\[([1-9]\d?)\]|([1-9]\d?)(?=[\s,;:)\]\u2014\"\u201dA-Za-z]|$|\.(?:\s+[A-Z]|[\"\u201d])))(?!\.\d)")


def _is_marker(text, match, last):
    """Whether a number in the text is the next footnote marker."""
    value = int(match[2] or match[3])
    if not last < value <= last + 3:
        return False
    if match[2]:
        return True
    after = text[match.end():match.end() + 1]
    before = text[match.start() - 1:match.start()] if match.start() else " "
    if after == ".":
        # "of those three 14. There was": the full stop comes after the marker.
        return value == last + 1 and before.isalpha()
    if after.isalpha():
        return bool(match[1])
    return True


def _attach(chapters, notes, style):
    """Take footnote markers out of the text. Returns the chapters and their notes.

    chapters is [(number, title, [[label, text], ...])]. In the Antiquities and
    the War a marker is a bare number printed after a word, counting up through
    the book; a few are missing from the source, and a few numbers in the text
    are real numbers, so a number is only taken when it follows on from the last
    marker. The other works print markers as [12].
    """
    book, found, last, report = _Chapters(), {}, 0, []
    top = max(notes, default=0)

    def take(number, chapter, label):
        if number in notes:
            found[number] = (chapter, label)

    def strip(text, chapter, label):
        nonlocal last
        for anchor in ANCHOR.finditer(text):
            take(int(anchor[1]), chapter, label)
            last = max(last, int(anchor[1]))
        text = ANCHOR.sub("", text)
        position = 0
        while last < top:
            marker = next((m for m in TOKEN.finditer(text, position)
                           if _is_marker(text, m, last)), None)
            if not marker:
                break
            value = int(marker[2] or marker[3])
            report.append((chapter, label, value,
                           text[max(0, marker.start() - 25):marker.end() + 15]))
            take(value, chapter, label)
            last = value
            keep = " " if marker[1] and text[marker.end():marker.end() + 1] == " " else ""
            text = text[:marker.start()] + keep + text[marker.end():]
            position = marker.start()
        # One marker is printed twice in a row at the end of a section.
        return re.sub(rf"(?<=[A-Za-z.]){last}$", "", text) if last else text

    for number, title, sections in chapters:
        rows = []
        first = sections[0][0]
        if style == "bracket":
            for marker in BRACKET.finditer(title):
                take(int(marker[1]), number, first)
            title = BRACKET.sub("", title)
        else:
            stuck = re.match(r"\[(\d+)\]$", title)
            if stuck:
                take(int(stuck[1]), number, first)
                last = int(stuck[1])
                title = ""
            else:
                title = strip(title, number, first)
        title = " ".join(title.split())
        for index, (label, text) in enumerate(sections):
            if style == "bracket":
                for marker in BRACKET.finditer(text):
                    take(int(marker[1]), number, label)
                text = BRACKET.sub("", text)
            else:
                text = strip(text, number, label)
            rows.append([label, " ".join(text.split()), title if index == 0 and title else None])
        book[number] = rows

    # A note whose marker is missing goes with the marker before it, when the
    # marker after it is in the same chapter; otherwise it is dropped.
    book.dropped, book.guessed = [], []
    for number in sorted(set(notes) - set(found)):
        before = max((n for n in found if n < number), default=None)
        after = min((n for n in found if n > number), default=None)
        if before and after and found[before][0] == found[after][0]:
            found[number] = found[before]
            book.guessed.append(number)
        else:
            book.dropped.append(number)
    book.notes = [(*found[n], notes[n]) for n in sorted(found)]
    book.markers = report
    book.expected = len(found)
    book.unplaced = book.dropped
    return book


def _segments(lines, heading):
    """Split lines at each line matching `heading`, keeping the heading with its book."""
    starts = [i for i, line in enumerate(lines) if heading.match(line)]
    cuts = starts + [len(lines)]
    return [(lines[a], lines[a:b]) for a, b in zip(starts, cuts[1:])]


def _read(path):
    lines = path.read_text(encoding="utf-8").replace("\r", "").split("\n")
    for index, line in enumerate(lines):
        if END.match(line):
            return lines[:index]
    return lines


@lru_cache(maxsize=None)
def _greek_books(path, start, heading, preface_marker):
    """{book number: Chapters}; 0 is the preface. For the Antiquities and the War."""
    lines = _read(path)
    begin = next(i for i, line in enumerate(lines) if line == start)
    lines = lines[begin:]
    first = next(i for i, line in enumerate(lines) if heading.match(line))
    pieces = [(0, lines[:first])]
    for head, body in _segments(lines[first:], heading):
        pieces.append((roman(re.match(r"BOOK ([IVXL]+)", head)[1]), body))
    books = {}
    for number, body in pieces:
        body, notes_lines = _split_notes(body)
        chapters, problems = _chapters(body, preface=number == 0)
        if not chapters:
            # A table of contents, or a heading with nothing under it.
            continue
        if number == 0:
            # A note can stand on the word PREFACE itself.
            stuck = re.match(r"PREFACE\.(\d+)", body[0])
            if stuck:
                chapters[0] = (chapters[0][0], f"[{stuck[1]}]", chapters[0][2])
        notes = _return_notes(notes_lines)
        built = _attach(chapters, notes, "number")
        built.problems = problems
        built.notes_count = len(notes)
        books[number] = built
    return books


def antiquities(path, number):
    """Book `number` of the Antiquities of the Jews (0 is the preface)."""
    return _greek_books(path, "PREFACE.1", re.compile(r"^BOOK ([IVXL]+)\."), None)[number]


def wars(path, number):
    """Book `number` of the Jewish War (0 is the preface)."""
    return _greek_books(path, "PREFACE", re.compile(r"^BOOK ([IVXL]+)\.\s*$"), None)[number]


@lru_cache(maxsize=None)
def _apion_books(path):
    lines = _read(path)
    begin = next(i for i, line in enumerate(lines) if re.match(r"BOOK 1\.", line))
    lines = lines[begin:]
    books = {}
    parts = [(i, int(m[1]) if m[1].isdigit() else roman(m[1]))
             for i, line in enumerate(lines)
             if (m := re.match(r"BOOK ([0-9IVX]+)\.\s*$", line))]
    cuts = [i for i, _ in parts] + [len(lines)]
    # The first note is on the work's title.
    for (start, number), end in zip(parts, cuts[1:]):
        body, notes_lines = _split_notes(lines[start:end])
        chapters, problems = _chapters(body, preface=True)
        if number == 1:
            # The first note is on the work's title, so it goes with section 1.
            chapters[0] = (chapters[0][0], "[1]", chapters[0][2])
        notes = _bracket_notes(notes_lines[1:])
        built = _attach(chapters, notes, "bracket")
        built.problems = problems
        built.notes_count = len(notes)
        books[number] = built
    return books


def apion(path, number):
    """Book 1 or 2 of Against Apion, as one chapter of numbered sections."""
    return _apion_books(path)[number]


def life(path):
    """The Life of Flavius Josephus, as one chapter of 76 numbered sections."""
    lines = _read(path)
    begin = next(i for i, line in enumerate(lines) if line.startswith("1. The family"))
    body, notes_lines = [], []
    for index in range(begin, len(lines)):
        if lines[index].strip() == "Footnotes":
            body, notes_lines = lines[begin:index], lines[index + 1:]
            break
    chapters, problems = _chapters(body, preface=True)
    notes = _footnote_notes(notes_lines)
    built = _attach(chapters, notes, "bracket")
    built.problems = problems
    built.notes_count = len(notes)
    return built


# The translator's notes cite the Bible in full ("Matthew 24:21; Mark 13:19").
_BIBLE = """
Genesis GEN|Exodus EXO|Leviticus LEV|Numbers NUM|Deuteronomy DEU|Joshua JOS
Judges JDG|Ruth RUT|1 Samuel 1SA|2 Samuel 2SA|1 Kings 1KI|2 Kings 2KI
1 Chronicles 1CH|2 Chronicles 2CH|Ezra EZR|Nehemiah NEH|Esther EST|Job JOB
Psalms PSA|Psalm PSA|Proverbs PRO|Ecclesiastes ECC|Isaiah ISA|Jeremiah JER
Lamentations LAM|Ezekiel EZK|Daniel DAN|Hosea HOS|Joel JOL|Amos AMO
Obadiah OBA|Jonah JON|Micah MIC|Nahum NAM|Habakkuk HAB|Zephaniah ZEP
Haggai HAG|Zechariah ZEC|Malachi MAL|Tobit TOB|Judith JDT|Wisdom WIS
1 Maccabees 1MA|2 Maccabees 2MA|Matthew MAT|Mark MRK|Luke LUK|John JHN
Acts ACT|Romans ROM|1 Corinthians 1CO|2 Corinthians 2CO|Galatians GAL
Ephesians EPH|Philippians PHP|Colossians COL|1 Thessalonians 1TH
2 Thessalonians 2TH|1 Timothy 1TI|2 Timothy 2TI|Titus TIT|Philemon PHM
Hebrews HEB|James JAS|1 Peter 1PE|2 Peter 2PE|1 John 1JN|Jude JUD|Revelation REV
"""
BIBLE_CODES = dict(entry.strip().rsplit(" ", 1)
                   for entry in _BIBLE.replace("\n", "|").split("|") if entry.strip())
_CITE = re.compile(
    r"(?<![\w])(" + "|".join(sorted(map(re.escape, BIBLE_CODES), key=len, reverse=True)) +
    r")\s(\d{1,3}):(\d{1,3})(?:\s?[-\u2013]\s?(\d{1,3})(?![\d:]))?")
_MORE = re.compile(r"(?:,\s?(\d{1,3})(?![\d:\w])|;\s?(\d{1,3}):(\d{1,3})(?:\s?[-\u2013]\s?(\d{1,3})(?![\d:]))?)")


def bible_references(note):
    """(book code, chapter, verse, end) for each Bible passage a note names."""
    found = []
    for cite in _CITE.finditer(note):
        book, chapter = BIBLE_CODES[cite[1]], int(cite[2])
        found.append((book, chapter, int(cite[3]), int(cite[4]) if cite[4] else None))
        position = cite.end()
        while more := _MORE.match(note, position):
            if more[1]:
                found.append((book, chapter, int(more[1]), None))
            else:
                chapter = int(more[2])
                found.append((book, chapter, int(more[3]),
                              int(more[4]) if more[4] else None))
            position = more.end()
    return found
