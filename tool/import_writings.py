"""Parsers for the New Testament-era writings.

Each parser returns {chapter: [[label, text, heading], ...]}. Where a source has
no verse numbers, paragraphs are numbered in order.
"""

import html
import json
import re

from import_study import roman

RULE = re.compile(r"^\s*_{10,}\s*$")
NOTE = re.compile(r"\s*\[\d+\]")


def _join(lines):
    return " ".join(" ".join(lines).split())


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


class _Chapters(dict):
    """Parsed chapters, with any (chapter, label, reference) links found."""

    def __init__(self, *args):
        super().__init__(*args)
        self.links = []
        self.notes = []  # (chapter, label, text of the footnote)


def _number_notes(segments):
    """Give each footnote marker in the text a unique number.

    Returns the new segments and {number: references in that footnote}. Markers
    are still removed from the text later, so the wording is unaffected.
    """
    waiting, notes, result, count = {}, {}, [], 1000000
    for segment in segments:
        start = next((line.strip() for line in segment if line.strip()), "")
        if re.match(r"\[\d+\]", start):
            for part in re.split(r"(?m)^\s*(?=\[\d+\] )", "\n".join(segment)):
                match = re.match(r"\[(\d+)\] (.*)", part, re.S)
                if match and waiting.get(match[1]):
                    notes[waiting[match[1]].pop(0)] = " ".join(match[2].split())
            continue
        lines = []
        for line in segment:
            def renumber(match):
                nonlocal count
                count += 1
                waiting.setdefault(match[1], []).append(count)
                return f"[{count}]"
            lines.append(re.sub(r"\[(\d+)\]", renumber, line))
        result.append(lines)
    return result, notes


class _Book:
    def __init__(self):
        self.chapters = _Chapters()
        self.chapter = 1
        self.heading = None

    def add(self, text, label=None):
        verses = self.chapters.setdefault(self.chapter, [])
        verses.append([label or str(len(verses) + 1), text, self.heading])
        self.heading = None

    def title(self, text):
        self.heading = f"{self.heading} {text}" if self.heading else text


def ccel(path, first, last):
    """A work in an Ante-Nicene Fathers volume, from line `first` up to `last`."""
    lines = path.read_text(encoding="utf-8").split("\n")[first - 1:last - 1]
    segments = [[]]
    for line in lines:
        if RULE.match(line):
            segments.append([])
        else:
            segments[-1].append(line)
    segments, notes = _number_notes(segments)
    body = []
    for segment in segments:
        body += segment + [""]

    book, numbered = _Book(), 0
    for index, block in enumerate(_paragraphs(body)):
        raw = NOTE.sub("", "\n".join(block)).split("\n")
        text = _join(raw)
        # The first paragraph is the work's title.
        if index == 0 or not text or set(text) <= set("-. *") \
                or re.match(r"A Note by the Translator|\[Translated by", text):
            continue
        chapter = re.fullmatch(r"(?:Chapter|Chap\.) (\d+)\.?", text)
        if chapter:
            book.chapter = numbered = int(chapter[1])
            continue
        if len(raw) == 1 and len(text) < 75 and re.match(
                r"(Part |Prologue|First |Second |Latin |The |Of |Concerning )|.*Form\.$", text):
            book.title(text)
            continue
        opening = re.match(r"(\d+)(?:\.\s+|\s{2,})", raw[0].strip())
        number = int(opening[1]) if opening else None
        if not opening:
            opening = re.match(r"([IVXL]+)\.\s+", raw[0].strip())
            number = roman(opening[1]) if opening else None
        if number == numbered + 1:
            numbered += 1
            book.chapter = numbered
            text = _join([raw[0].strip()[opening.end():], *raw[1:]])
        book.add(text)
        label = book.chapters[book.chapter][-1][0]
        for marker in re.findall(r"\[(\d{7})\]", "\n".join(block)):
            body = notes.get(int(marker))
            if body:
                book.chapters.notes.append((book.chapter, label, body))
    return book.chapters


def lightfoot(path, title, following):
    """A work from Lightfoot's Apostolic Fathers, between two capital titles."""
    lines = path.read_text(encoding="utf-8").split("\n")
    first = lines.index(title, lines.index("CONTENTS") + 3)
    last = lines.index(following, first + 1) if following else len(lines)

    work = lines[first + 1:last]
    footer = next((i for i, line in enumerate(work) if "This document is from" in line), None)
    work = [line for line in work[:footer] if not RULE.match(line)]

    book = _Book()
    for block in _paragraphs(work):
        if re.match(r"\s*\[\d+\] ", block[0]):  # translator's footnotes
            continue
        if block[0].startswith(" "):
            book.add(NOTE.sub("", _join(block)))
            continue
        text = _join(block)
        number = re.search(r"(?:\.[A-Za-z]*|^Vision|^Revelation|^Mandate|^Parable) (\d+)$", text)
        if number:
            book.chapter = int(number[1])
        elif text.startswith(("Another Parable", "Parables Which")):
            # The first five parables are titled rather than numbered.
            book.chapter = book.chapter + 1 if book.chapters else 1
            book.title(text)
        elif not text.endswith((" Prologue", "DIDACHE)")) and not text.startswith("Herm."):
            book.title(text)
    return book.chapters


def _web_lines(path):
    page = path.read_text(encoding="utf-8")
    page = re.sub(r"(?s)<(script|style).*?</\1>", "", page)
    page = re.sub(r"</(p|h\d|li|div)>|<br[^>]*>", "\n", page)
    page = html.unescape(re.sub(r"<[^>]+>", "", page))
    return [" ".join(line.split()) for line in page.split("\n") if line.strip()]


def gospels_net(path, start):
    """A translation page from gospels.net, beginning at the line `start`."""
    lines = _web_lines(path)
    licence = next(i for i, line in enumerate(lines) if "committed to the public domain" in line)
    first = lines.index(start, licence)
    book, sayings = _Book(), False
    for line, after in zip(lines[first:], lines[first + 1:] + [""]):
        # "The Gospel / According to ..." is the closing title, not a section.
        if line in ("Notes", "A Dramatization", "The Stranger's Book") \
                or line.startswith("Notes on ") \
                or (line == "The Gospel" and after.startswith("According to")):
            break
        saying = re.fullmatch(r"Saying (\d+): (.*)", line)
        if saying:
            if not sayings:  # what precedes the first saying is the prologue
                book.chapters[1][-1][0] = "0"
                sayings = True
            book.add("", saying[1])
            book.chapters[1][-1][2] = saying[2]
        elif sayings:
            verse = book.chapters[1][-1]
            verse[1] = f"{verse[1]} {line}".strip()
        elif line.endswith(("(→)", "(↓)")) \
                or (len(line) < 60 and not re.search(r"[.!?:,;\"”’\])]$", line)):
            book.title(line)
        else:
            book.add(line)
    return book.chapters


def hone(path, first, last):
    """Letters from Hone's Apocryphal New Testament (Project Gutenberg 6516)."""
    lines = path.read_text(encoding="utf-8-sig").split("\n")[first - 1:last - 1]
    book, chapter = _Book(), 0
    for block in _paragraphs(lines):
        text = _join(block)
        if block[0].startswith(" ") or re.match(r"CHAP", text):
            continue  # chapter headings and verse summaries
        if len(block) == 1 and re.search(r" to .*[Gg]reeting", text):
            book.title(text)
            continue
        verse = re.match(r"(\d+) ", text)
        if verse:
            book.add(text[verse.end():], verse[1])
        else:  # an unnumbered paragraph opens each chapter
            chapter += 1
            book.chapter = chapter
            book.add(text, "1")
    return book.chapters


# Footnote bodies of the Wikisource page being parsed, keyed by marker.
WIKI_NOTES = {}
MARKER = re.compile("[\ue000-\uf8ff]")


def _wiki_lines(path, notes=True):
    """Text lines of a saved Wikisource page, without footnotes or page furniture."""
    page = json.loads(path.read_text(encoding="utf-8"))["text"]
    page = re.sub(r"(?s)<!--.*?-->|<(style|script|table).*?</\1>", "", page)
    page = page.replace("&#95;", "_")
    for number, body in re.findall(
            r'(?s)<li id="cite_note-[^"]*?(\d+)">.*?'
            r'<span class="reference-text">(.*?)</li>', page):
        body = html.unescape(re.sub(r"(?s)<style.*?</style>|<[^>]+>", "", body))
        WIKI_NOTES[chr(0xE000 + int(number))] = " ".join(body.split())
    page = re.sub(r'(?s)<ol class="references".*?</ol>', "", page)
    page = re.sub(
        r'(?s)<sup[^>]*cite_ref-[^"]*?(\d+)"[^>]*reference.*?</sup>',
        lambda match: chr(0xE000 + int(match[1])) if notes else "", page)
    page = re.sub(r"(?s)<sup[^>]*reference.*?</sup>", "", page)
    page = re.sub(r"</(p|h\d|li|div|dd)>|<br[^>]*>", "\n", page)
    page = html.unescape(re.sub(r"<[^>]+>", "", page)).replace("​", "")
    page = re.sub(r"(?s)<ref>.*?</ref>", "", page)  # mistyped footnotes
    lines = []
    for line in (" ".join(line.split()) for line in page.split("\n")):
        if line == "Footnotes" or line.startswith("↑"):
            break
        if line and line != "[edit]":
            lines.append(line)
    return lines


def _starting(lines, prefix):
    return next(i for i, line in enumerate(lines) if line.startswith(prefix))


def wiki_numbered(path, first):
    """A work divided into numbered chapters that open their first paragraph."""
    lines = _wiki_lines(path)
    book, current = _Book(), 0
    for line in lines[_starting(lines, first):]:
        # A new chapter sometimes starts in the middle of a paragraph.
        while True:
            opening = rf"(?:^|(?<= )){current + 1} (?=[A-Z(\[])"
            found = re.search(opening, line)
            if not found:
                break
            if line[:found.start()].strip():
                book.add(line[:found.start()].strip())
            book.chapter = current = current + 1
            line = line[found.end():]
        if line:
            book.add(line)
    return book.chapters


def wiki_sections(path, first):
    """Numbered sections kept in one chapter, so gaps in the numbering survive."""
    lines = _wiki_lines(path, notes=False)
    book = _Book()
    for line in lines[_starting(lines, first):]:
        number = re.match(r"(\d+)\. ", line)
        if number:
            book.add(line[number.end():], number[1])
        elif line.startswith("(Acta") or line.isupper():
            continue
        elif len(line) < 60 and not re.search(r"[.!?:\"”)]$", line):
            book.title(line)
        else:
            verse = book.chapters[1][-1]
            verse[1] = f"{verse[1]}\n{line}"
    return book.chapters


def wiki_3corinthians(path):
    """James's three parts (I-III), each with verse numbers inside the paragraphs."""
    lines = _wiki_lines(path)
    book, verse = _Book(), 0
    for line in lines[_starting(lines, "I. 1 "):]:
        part = re.match(r"(I{1,3})\. ", line)
        if part:
            book.chapter, verse = len(part[1]), 0
            line = line[part.end():]
        pieces = re.split(r"(?:^|(?<= ))(\d+) ", line)
        if pieces[0].strip():
            if verse:
                book.chapters[book.chapter][-1][1] += " " + pieces[0].strip()
            else:
                book.add(pieces[0].strip(), "0")
        for number, text in zip(pieces[1::2], pieces[2::2]):
            verse = int(number)
            book.add(text.strip(), number)
    return book.chapters


def wiki_between(path, start, end):
    """The paragraphs between two capital headings."""
    lines = _wiki_lines(path)
    book = _Book()
    for line in lines[lines.index(start) + 1:lines.index(end)]:
        book.add(line)
    return book.chapters


def wiki_verses(path):
    """Chapters marked "Chapter N", with numbered or unnumbered lines."""
    lines = _wiki_lines(path)
    book = _Book()
    for line in lines[lines.index("Chapter 1"):]:
        chapter = re.fullmatch(r"Chapter (\d+)", line)
        number = re.match(r"(\d+)\.? ", line)
        verses = book.chapters.get(book.chapter)
        if chapter:
            book.chapter = int(chapter[1])
        elif number:
            book.add(line[number.end():], number[1])
        elif verses:
            verses[-1][1] += "\n" + line
        elif book.chapter > 1 and line.startswith(("Why ", "When ")):
            book.add(line)
        elif len(line) < 200 and not line.endswith((",", ";")):
            book.title(line)
        else:
            book.add(line)
    return book.chapters


def wiki_poem(path):
    """Verse with a line number every fifth line; grouped in fives under it."""
    lines = _wiki_lines(path)
    headings = [i for i, line in enumerate(lines) if re.fullmatch(r"BOOK [IVXL]+\.", MARKER.sub("", line))]
    book, label, group = _Book(), "1", []
    for line in lines[headings[-1] + 1:]:
        number = re.match(r"(\d+) ", line)
        if number and int(number[1]) % 5 == 0:
            if group:
                book.add("\n".join(group), label)
            label, group = number[1], []
            line = line[number.end():]
        group.append(line)
    book.add("\n".join(group), label)
    return book.chapters


def other_gospels(path):
    """A translation file from othergospels.com."""
    raw = path.read_text(encoding="utf-8").replace("\t", " ")
    data = json.loads(re.sub(r",(\s*[\]}])", r"\1", raw), strict=False)
    book = _Book()
    for number, chapter in enumerate(data["chapters"], 1):
        book.chapter = number
        book.heading = chapter.get("title")
        # Where versions run side by side, the first is the main one.
        body = chapter["body"] if "body" in chapter else chapter["bodies"][0]["body"]
        text = "\n".join(body)
        text = re.sub(r"\{([^{}|]*?)\s*\|[^{}]*\}", r"\1", text)  # links
        text = re.sub(r"\{([^{}]*?):\d+\}", r"\1", text)  # footnote anchors
        text = re.sub(r"<[^>]*>", "", text)
        pieces = re.split(r"\*\*(\d+)\.\*\*", text)
        if pieces[0].strip():
            book.add(pieces[0].strip(), "0")
        for label, verse in zip(pieces[1::2], pieces[2::2]):
            book.add("\n".join(line.strip() for line in verse.strip().split("\n")), label)
    return book.chapters
