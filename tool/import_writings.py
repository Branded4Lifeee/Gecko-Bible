"""Parsers for the New Testament-era writings.

Each parser returns {chapter: [[label, text, heading], ...]}. Where a source has
no verse numbers, paragraphs are numbered in order.
"""

import html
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


class _Book:
    def __init__(self):
        self.chapters = {}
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
    body = []
    for segment in segments:
        start = next((line.strip() for line in segment if line.strip()), "")
        if not re.match(r"\[\d+\]", start):  # footnote blocks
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
