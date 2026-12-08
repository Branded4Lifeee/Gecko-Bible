"""Parsers for books taken from the page-by-page text of scanned editions.

The text of a scan holds the book, but also page headers, page numbers, the
notes at the foot of each page and marks left by the type. `scan_text` takes
those out. What is left is checked word by word against the Bible's own
vocabulary (see tool/check_scans.py), and the mistakes found are corrected in
tool/scan_fixes.py, so that the same text comes out every time.

Each parser returns {chapter: [[label, text, heading], ...]}, like those in
import_writings.py.
"""

import re
from pathlib import Path

from import_writings import _Book
from scan_fixes import ANDREW_WORDS, FIXES, TYPED_WORDS, WORDS

# A footnote at the foot of a page starts with a mark, then its words.
NOTE_START = re.compile(r"^(?:\d{1,2}|[*^'\u2022\-\u2014]+|[a-z]\))\s*[A-Za-z(\[+\u2020\u2021*^'\"\u201c]")
CHAPTER_WORD = re.compile(r"^(?:[IVXLilnHlY]{1,8}\.)\s+\S")
PART_HEADING = re.compile(r"^PART\s+[IVXn]+$")


def _lines(path, start, stop):
    raw = path.read_text(encoding="utf-8", errors="replace").split("\n")
    lines = [" ".join(line.split()) for line in raw]
    first = next(i for i, line in enumerate(lines) if line.startswith(start))
    last = next(i for i in range(first + 1, len(lines)) if lines[i].startswith(stop))
    return lines[first:last]


def _pages(lines, header):
    page, pages = [], []
    for line in lines:
        if header.match(line):
            pages.append(page)
            page = []
        else:
            page.append(line)
    pages.append(page)
    return pages


def _blocks(page, notes, skip=None):
    """Paragraphs of a page; with `notes`, the footnotes at its foot are dropped.

    Notes start at a block that opens with a mark and last until a chapter or
    part heading shows that the text has come back.
    """
    blocks, block = [], []
    for line in page:
        if line:
            block.append(line)
        elif block:
            blocks.append(block)
            block = []
    if block:
        blocks.append(block)
    kept, in_notes = [], False
    for number, block in enumerate(blocks):
        first = block[0]
        if re.fullmatch(r"\d{1,3}", first) and len(block) == 1:
            continue  # a page number
        if in_notes:
            if CHAPTER_WORD.match(first) or PART_HEADING.match(first):
                in_notes = False
            else:
                continue
        elif notes and number and NOTE_START.match(first) and not CHAPTER_WORD.match(first):
            in_notes = True
            continue
        if skip and skip.search(" ".join(block)):
            continue
        kept.append(" ".join(block))
    return kept


def _unmark(text, digits):
    """Remove the footnote marks left in the line of text."""
    text = re.sub(r"\^+['\"\d]*", " ", text)
    text = re.sub(r"(?<![\w\]])['\u2019]{1,2}(?=\s|[.,;:!?)\]]|$)", " ", text)
    text = text.replace('""', " ").replace("''", " ")
    text = re.sub(r"(?<![\w])\*+|\*+(?![\w])", " ", text).replace("*", "")
    if digits:
        text = re.sub(r"(?<![\w.\-\u2013])\d{1,2}(?![\w.\u2013\-])", " ", text)
    return text


def _tidy(text):
    """Spacing and quotation marks, which the scans set in the old open way."""
    text = re.sub(r"(\w)- (?=[a-z])", r"\1", text)  # a word broken at a line's end
    text = re.sub(r"\s+([:;!?,.)\]])", r"\1", text)
    text = re.sub(r"([(\[])\s+", r"\1", text)
    # a quotation that opens right after a chapter or verse number
    text = re.sub(r'(^|[.!?\]]\s)([IVXLCnH]{1,9}[.,]|\d{1,3}\.)\s*"\s*', "\\1\\2 \u201c ", text)
    open_quote, pieces = True, []
    parts = re.split(r'(")', text)
    for number, part in enumerate(parts):
        if part != '"':
            pieces.append(part)
            continue
        before = "".join(parts[:number]).rstrip()[-1:]
        after = parts[number + 1].lstrip()[:1] if number + 1 < len(parts) else ""
        if before in ("", ":", ",", "\u2014", "[", "(", "\u201c", ";") or (before == "." and after and after.islower()):
            opening = True
        elif before in (".", "!", "?", ")", "]", "\u201d") or before.isalpha() and not after.isalpha():
            opening = False
        else:
            opening = open_quote
        pieces.append("\u201c" if opening else "\u201d")
        open_quote = not opening
    text = "".join(pieces)
    text = re.sub("\u201c\\s+", "\u201c", text)
    text = re.sub("\\s+\u201d", "\u201d", text)
    return " ".join(text.split())


def scan_text(path, key, start, stop, header, notes=True, digits=False, skip=None):
    """The paragraphs of a book from a scan, between two lines, cleaned."""
    lines = _lines(path, start, stop)
    paragraphs = []
    for page in _pages(lines, header):
        paragraphs += _blocks(page, notes, skip)
    cleaned = []
    for paragraph in paragraphs:
        text = _tidy(_unmark(paragraph, digits))
        for old, new in FIXES.get(key, ()):
            text = text.replace(old, new)
        text = re.sub(r"[A-Za-z]+", lambda word: WORDS.get(word[0], word[0]), text)
        if not text:
            continue
        previous = cleaned[-1] if cleaned else ""
        if re.search(r"\w-$", previous) and text[:1].islower():
            cleaned[-1] = previous[:-1] + text  # a word broken across two pages
        elif previous and not re.search(r"[.!?:;\u201d\])]$", previous) and text[:1].islower() \
                and not CHAPTER_WORD.match(text):
            cleaned[-1] = previous + " " + text  # a sentence that carries on to the next page
        else:
            cleaned.append(text)
    return cleaned


def _numeral(number):
    """Roman numerals for a whole number up to 399."""
    result = ""
    for value, letter in ((100, "C"), (90, "XC"), (50, "L"), (40, "XL"), (10, "X"), (9, "IX"), (5, "V"), (4, "IV"), (1, "I")):
        while number >= value:
            result += letter
            number -= value
    return result


def _fuzzy_roman(number, loose=True, digit=True):
    """A pattern for a Roman numeral as the scanner may have misread it.

    The scanner turns I into l, L, H or 1, two I together into n, and now and
    then puts a space inside the numeral.
    """
    one = "[ILl1H|!i]" if loose else "[ILH|!1]"
    if not digit:
        one = one.replace("1", "")
    double = "[nH]" if loose else "H"
    classes = {"V": "[VY]", "X": "[X]", "L": "[L]", "C": "[C]"}
    numeral, parts, index = _numeral(number), [], 0
    while index < len(numeral):
        letter = numeral[index]
        if letter != "I":
            parts.append(classes[letter])
            index += 1
            continue
        run = 0
        while index + run < len(numeral) and numeral[index + run] == "I":
            run += 1
        index += run
        # a run of I may be printed as n for each pair
        options = [r"\s?".join([one] * run)]
        if run >= 2:
            options.append(r"\s?".join([double] + [one] * (run - 2)))
            options.append(r"\s?".join([one] * (run - 2) + [double]))
        parts.append("(?:" + "|".join(options) + ")")
    return r"\s?".join(parts)


# How the scanner misreads the digits of a verse number.
DIGITS = {"0": "[0Oo]", "1": "[1Iil!|]", "2": "[2Z]", "3": "3", "4": "4", "5": "[5S]",
          "6": "[6G]", "7": "[7j]", "8": "[8BS]", "9": "[9gq]"}


def _verse_mark(number):
    return rf"(?:(?<=\s)|^)(?P<quote>[\u201c\u2018\[(]?)" + "".join(DIGITS[digit] for digit in str(number)) + r"[.,](?P<glued>[\u201c\u201d\"]?)\s+(?=\S)"


def _next_mark(text, verse):
    """(number, match) of the next verse number in the text, allowing a gap of one."""
    for step in (1, 2):
        found = re.search(_verse_mark(verse + step), text)
        if found:
            return verse + step, found
    return None, None


def _split_numbered(book, text, expect):
    """Add the verses of a paragraph that carries its own verse numbers."""
    if not expect["verse"]:
        expect["verse"] = 1  # the text before the first number is verse 1
    pieces = [(expect.pop("pending", None), text)]
    while True:
        wanted, found = _next_mark(pieces[-1][1], expect["verse"])
        if not found:
            break
        before, after = pieces[-1][1][:found.start()], pieces[-1][1][found.end():]
        pieces[-1] = (pieces[-1][0], before)
        pieces.append((str(wanted), (found["quote"] or ("\u201c" if found["glued"] else "")) + after))
        expect["verse"] = wanted
    for step in (1, 2):  # a number that ends the paragraph belongs to the next one
        ending = re.search(_verse_mark(expect["verse"] + step).replace(r"\s+(?=\S)", r"\s*$"), pieces[-1][1])
        if ending:
            pieces[-1] = (pieces[-1][0], pieces[-1][1][:ending.start()])
            expect["pending"] = str(expect["verse"] + step)
            expect["verse"] += step
            break
    for label, piece in pieces:
        piece = piece.strip()
        if label is None:
            if piece:
                if book.chapters.get(book.chapter):
                    book.chapters[book.chapter][-1][1] += "\n" + piece
                else:
                    book.add(piece, "1")
        else:
            book.add(piece, label)


def _find_chapters(paragraphs, last_chapter, before="", digit=True):
    """[(chapter, text)] by looking for each Roman numeral in turn.

    A chapter opens where its numeral stands at the head of a paragraph or
    after the end of a sentence, followed by a capital letter. The numerals
    are looked for in order, so a misread numeral cannot start a chapter early.
    """
    text = "\n".join(paragraphs)
    marks, position = [], 0
    for chapter in range(1, last_chapter + 1):
        pattern = re.compile(
            rf"(?:^|(?<=[\n.!?\]\u201c\u201d\u2019{before}]) ?)(?:{_fuzzy_roman(chapter, False, digit)}[.,]?|{_fuzzy_roman(chapter, True, digit)}[.,])\s+(?=[A-Z\u201c\[(])")
        found = pattern.search(text, position)
        if not found:
            raise ValueError(f"chapter {chapter} not found after character {position}")
        marks.append((chapter, found.start(), found.end()))
        position = found.end()
    pieces = []
    for number, (chapter, start, end) in enumerate(marks):
        stop = marks[number + 1][1] if number + 1 < len(marks) else len(text)
        pieces.append((chapter, text[end:stop].strip()))
    return pieces


def chapters_with_verses(paragraphs, last_chapter, before="", digit=True):
    """Chapters headed by a Roman numeral, with verse numbers in the text.

    The verses are the numbers 2, 3, ... that follow in order. A chapter's
    first verse has no number; "I. I. And it came" repeats the numeral in
    front of it.
    """
    book = _Book()
    for chapter, text in _find_chapters(paragraphs, last_chapter, before, digit):
        book.chapter = chapter
        text = re.sub(rf"^(?:[Il1]|{_fuzzy_roman(chapter)})\.\s+(?=\S)", "", text) if chapter == 1 else text
        expect = {"verse": 0}
        for part in text.split("\n"):
            if part.strip():
                _split_numbered(book, part.strip(), expect)
    return book.chapters


def _by_sentences(book, text, size=600):
    """Add `text` to the book's chapter, cut after a sentence once it has run
    to about `size` letters (and never inside square brackets)."""
    run = ""
    for sentence in re.split(r"(?<=[.!?\u201d])\s+(?=[A-Z\u201c\[(])", " ".join(text.split("\n"))):
        run = f"{run} {sentence}".strip()
        if len(run) >= size and (run.count("[") == run.count("]") or len(run) >= 3 * size):
            book.add(run)
            run = ""
    if run:
        book.add(run)


def chapters_only(paragraphs, last_chapter, size=600):
    """Chapters headed by a Roman numeral and no verse numbers.

    The source numbers only its chapters, so the verses here are the app's: a
    chapter is cut after a sentence once it has run to about `size` letters.
    """
    book = _Book()
    for chapter, text in _find_chapters(paragraphs, last_chapter):
        book.chapter = chapter
        _by_sentences(book, text, size)
    return book.chapters


def _without_title_lines(paragraphs):
    """Drop a short title line ("XLIII. Baruch is told of his Death.") that
    the next paragraph repeats the numeral of."""
    result = []
    for number, paragraph in enumerate(paragraphs):
        here = re.match(r"[IVXLCnHl]+", paragraph)
        after = re.match(r"[IVXLCnHl]+", paragraphs[number + 1]) if number + 1 < len(paragraphs) else None
        if here and after and here[0] == after[0] and len(paragraph) < 110:
            continue
        result.append(paragraph)
    return result


def pdf_paragraphs(path, first, last):
    """Paragraphs of a typeset book in a PDF, without its footnotes.

    Pages are counted from 0. Footnotes are set small. Each starts with a
    tiny number, and the numbers inside the text are tiny too. A footnote that
    does not fit under its page carries over to the top of the next page,
    ahead of the text.
    """
    import pdfplumber
    from pdfplumber.utils import extract_text

    rows = []
    in_notes = False
    with pdfplumber.open(path) as pdf:
        for number in range(first, last + 1):
            page = pdf.pages[number]
            lines = page.extract_text_lines(return_chars=True, x_tolerance=1.5)
            # A note that was cut off at the foot of the last page goes on here.
            in_notes = in_notes and number != first
            for line in lines:
                marks = [each for each in line["chars"] if each["text"].strip()]
                if not marks:
                    continue
                tiny = [each for each in marks if each["size"] <= 7.5]
                if tiny and marks[0]["size"] <= 7.5 and line["x0"] > 85:
                    in_notes = True  # the number that begins a note
                    continue
                if in_notes:
                    if any(each["size"] > 10.5 for each in marks) or (tiny and line["text"].lstrip().startswith("[")):
                        in_notes = False
                    else:
                        continue
                text = extract_text([each for each in line["chars"] if each["size"] > 7.5],
                                    x_tolerance=2.3 if marks[len(marks) // 2]["size"] < 11 else 1.5).strip()
                if text:
                    rows.append((round(line["x0"]), text))
            # Only a note that reached the foot of the page can carry over.
            last_line = lines[-1] if lines else None
            if in_notes and last_line is not None:
                in_notes = last_line["top"] > 696
    # A heading is a short line or two that ends "(Chapter IX.)"; its first
    # line is indented like a paragraph, the rest further in or centered.
    ending = re.compile(r"\(Chapters?\s[^)]*\)\.?$")
    drop = set()
    for number, (indent, text) in enumerate(rows):
        if ending.search(text):
            drop.add(number)
            back = number - 1
            while back >= 0 and rows[back][0] >= 100:
                drop.add(back)
                back -= 1
            if back >= 0 and 90 <= rows[back][0] <= 96 and not re.match(r"[IVXL]+\.\s", rows[back][1]):
                drop.add(back)
    paragraphs = []
    for number, (indent, text) in enumerate(rows):
        if number in drop:
            continue
        if 90 <= indent <= 96 or not paragraphs:
            paragraphs.append(text)
        else:
            paragraphs[-1] += " " + text
    return paragraphs


def abraham(path):
    """The Apocalypse of Abraham, in G. H. Box's translation (1918)."""
    paragraphs = pdf_paragraphs(path, 21, 54)
    first = next(number for number, each in enumerate(paragraphs) if each.startswith("I. On the day"))
    last = next(number for number, each in enumerate(paragraphs) if "ADDITIONAL NOTES" in each)
    paragraphs[last] = paragraphs[last].split("ADDITIONAL NOTES")[0]
    cleaned = []
    for each in paragraphs[first:last + 1]:
        text = _tidy(each)
        for old, new in FIXES.get("ABRAHAM", ()):
            text = text.replace(old, new)
        cleaned.append(text)
    return chapters_only(cleaned, 32)


def ascension(path):
    """The Ascension of Isaiah, in R. H. Charles's translation (1900).

    Typed out on the Early Christian Writings page, saved as HTML. Each
    chapter's verses carry their numbers; the first verse of a chapter has
    none.
    """
    import html

    page = Path(path).read_text(encoding="utf-8", errors="ignore")
    page = re.sub(r"(?s)<script.*?</script>|<style.*?</style>", "", page)
    page = re.sub(r"(?i)<br\s*/?>|</p>|</div>|</li>", "\n", page)
    page = html.unescape(re.sub(r"<[^>]+>", "", page))
    lines = [" ".join(line.split()) for line in page.split("\n")]
    lines = [line for line in lines if line]
    first = lines.index("CHAPTER 1")
    last = next(number for number, line in enumerate(lines) if line.startswith("Go to the Chronological"))
    book, chapters, chapter = _Book(), {}, 0
    for line in lines[first:last]:
        found = re.fullmatch(r"CHAPTER (\d+)", line)
        if found:
            chapter = int(found[1])
            chapters[chapter] = []
        else:
            chapters[chapter].append(line)
    for chapter, rows in chapters.items():
        if len(rows[0]) < 70 and rows[0].endswith(":"):
            rows = rows[1:]  # a heading, not a verse
        text = _typed(" ".join(rows))
        text = re.sub(r"^AND\b", "And", text)
        for old, new in FIXES.get("ASCENSION", ()):
            text = text.replace(old, new)
        for word, right in TYPED_WORDS.get("ASCENSION", {}).items():
            text = re.sub(rf"\b{word}\b", right, text)
        book.chapter = chapter
        position, verse = 0, 1
        while True:
            following = re.compile(rf"(?:(?<=\s)|^){verse + 1}\.\s+(?=\S)").search(text, position)
            if not following:
                break
            book.add(text[position:following.start()].strip(), str(verse))
            position, verse = following.end(), verse + 1
        book.add(text[position:].strip(), str(verse))
    return book.chapters


def _fixed(key, text):
    for old, new in FIXES.get(key, ()):
        text = text.replace(old, new)
    return text


def _typed(text):
    """Quotation marks of a typed page, set the way the other books are."""
    text = re.sub(r'(^|[\s(\[\u2014])"(?=\S)', "\\1\u201c", text)
    text = text.replace('"', "\u201d")
    text = text.replace("...", "\u2026").replace("`", "\u2018")
    # a dash typed as a hyphen: "servants -that" and "servants- that"
    text = re.sub(r"\s+-(?=[A-Za-z])", "\u2014", text)
    text = re.sub(r"(?<=[A-Za-z.,;:)\u2019])-\s+", "\u2014", text)
    text = re.sub(r"(?<![A-Za-z0-9\u2019.,;:!?)])'(?=\S)", "\u2018", text)
    text = text.replace("'", "\u2019")
    return _tidy(text)


def baruch(path):
    """The Apocalypse of Baruch, in R. H. Charles's translation (1918)."""
    header = re.compile(r"^(\d+\s+)?THE APOCALYPSE OF BARUCH\b.*$")
    paragraphs = scan_text(
        path, "BARUCH", "I. And it came to pass in the twenty-fifth year", "Printed in Great Britain", header,
        notes=False)
    heading = re.compile(r"^[IVXLCnH]+[.,]?\s+[\dilIVX]+\s?[-\u2013\u2014]|^[IVXLCnH]+[.,]?\s?[-\u2013\u2014]\s?[IVXLCnH]+[.,]?\s")
    kept = [each for each in paragraphs if not heading.match(each)]
    # a running header the page parser left inside a sentence
    kept = [re.sub(r"^\S{1,3} THE APOCALYPSE OF BARUCH(?=\s|$)\s*", "", each) for each in kept]
    joined = []
    for each in kept:
        if each and joined and each[:1].islower() and not re.search(r"[.!?:;\u201d\])]$", joined[-1]):
            joined[-1] += " " + each
        elif each:
            joined.append(each)
    kept = joined
    return chapters_with_verses(_without_title_lines(kept), 87)


def acts_of_peter(path):
    """The Acts of Peter, in M. R. James's translation (1924), as typed for
    Early Christian Writings and saved as plain lines.

    Chapters 1-41 are the Vercelli Acts, which carry their own numbers.
    Chapter 42 is the Coptic fragment and chapter 43 what the Epistle of Titus
    and a medieval collection report of the Gardener's Daughter. James's
    remarks on the sources are left out.
    """
    lines = [" ".join(line.split()) for line in Path(path).read_text(encoding="utf-8").split("\n")]

    def at(prefix, after=0):
        return next(number for number in range(after, len(lines)) if lines[number].startswith(prefix))

    def cut(text, begin, end):
        return text[text.index(begin):text.index(end) + len(end)]

    coptic, gardener, vercelli = at("THE COPTIC FRAGMENT"), at("THE GARDENER'S DAUGHTER"), at("THE VERCELLI ACTS")
    finish = at("Go to the Chronological List")
    book = _Book()
    remarks = [  # James's own remarks between the chapters: (first words, last words)
        ("There has been great dispute about these three chapters", "living two years at least in the city)."),
        ("Here begins the original Greek text as preserved", "followed in the translation."),
        ("[This episode, inserted most abruptly", "I incline to favour this view.)"),
        ("[This last chapter, and the last sentence of XL", "Vercelli Acts.]"),
        ("[Here the Martyrdom proper begins", "versions.]"),
    ]
    body = "\n".join(lines[vercelli + 1:finish])
    for first, last in remarks:
        pattern = r"\s+".join(map(re.escape, first.split())) + ".*?" + r"\s+".join(map(re.escape, last.split())) + r"\n?"
        body, count = re.subn(pattern, "", body, count=1, flags=re.S)
        assert count == 1, first
    paragraphs = []
    for line in body.split("\n"):
        if re.match(r"[IVXL]+\. ", line) or not paragraphs:
            paragraphs.append(line)
        else:
            paragraphs[-1] += " " + line
    book.chapters.update(chapters_only([_fixed("PETER", _typed(each)) for each in paragraphs], 41))
    book.chapters[1][0][2] = "The Vercelli Acts"
    book.chapter = 42
    book.title("The Coptic fragment")
    _by_sentences(book, _typed(cut(" ".join(lines[coptic + 1:gardener - 1]),
                                   "On the first day of the week", "went unto his house.")))
    book.chapter = 43
    book.title("The Gardener's Daughter")
    _by_sentences(book, _typed(cut(" ".join(lines[gardener + 1:vercelli - 1]),
                                   "A certain gardener had a daughter", "both of them disappeared.")))
    book.add(_typed(cut(" ".join(lines[gardener + 1:vercelli - 1]),
                        "That the dead are not to be mourned", "(what good hath befallen thee).")))
    return book.chapters


def pistis_sophia(path):
    """Pistis Sophia in G. Horner's literal translation (1924), from Project
    Gutenberg's typed copy.

    The five Documents run on through about sixty chapters. The source
    numbers neither chapters nor verses, so both are the app's: a Document
    starts a new chapter, a chapter is cut between paragraphs once it has run
    to about 6,500 letters, and a paragraph longer than 1,300 letters is
    cut after a sentence. The folios, Legge's footnote, and the notes about
    ornament are left out; the editor's notes on what the manuscript lacks
    are kept.
    """
    text = Path(path).read_text(encoding="utf-8")
    body = text[re.search(r"^ +THE FIRST DOCUMENT *$", text, re.M).start():
                re.search(r"^ +INDEX OF PSALMS AND ODES *$", text, re.M).start()]
    body = re.sub(r"^Footnote \d+:\n(?:\n|  \S.*\n)+", "", body, flags=re.M)
    body = re.sub(r"^ +\*( +\*)+ *\n\n\[Half this[^\]]*\]\n", "", body, flags=re.M)
    body = re.sub(r"\[\d+\]", "", body)
    body = re.sub(r"[ \t]*\[\d+\^[ab]\][ \t]*", " ", body)
    body = body.replace("_", "").replace("...", "\u2026")
    titles = {
        "THE FIRST DOCUMENT": "The First Document",
        "THE SECOND DOCUMENT": "The Second Document",
        "THE SECOND TOME OF THE PISTIS SOPHIA": "The Second Tome of the Pistis Sophia",
        "THE THIRD DOCUMENT": "The Third Document",
        "A PART OF THE BOOKS OF THE SAVIOUR": "A Part of the Books of the Saviour",
        "[The Interposed Fragment]": "The interposed fragment",
        "THE FOURTH DOCUMENT": "The Fourth Document",
        "THE FIFTH DOCUMENT": "The Fifth Document",
    }
    book = _Book()
    book.chapter = 0
    run = 0
    for block in re.split(r"\n\s*\n", body):
        lines = [" ".join(line.split()) for line in block.split("\n") if line.strip()]
        if not lines:
            continue
        if all(line in titles for line in lines):
            book.chapter += 1
            run = 0
            heading = titles[lines[0]]
            if len(lines) > 1:
                heading += f": {titles[lines[1]]}"
            if len(lines) > 2:
                heading += f" ({titles[lines[2]]})"
            book.title(heading)
            continue
        block = " ".join(lines)
        if run >= 6500 or not book.chapter:
            book.chapter += 1
            run = 0
        run += len(block)
        if len(block) > 1300:
            _by_sentences(book, block, 650)
        else:
            book.add(block)
    return book.chapters


TESTAMENT_HEADING = re.compile(
    r"^(?:[iIVXLCYnHl1|!>]\s?){1,7}[.,]?\s+[\dilIgoS>]{1,3}\s?[-\u2013\u2014]\s?[\dilIVXLHg>]")
TESTAMENT_MARKER = re.compile(r"^(?:\d{1,2}[.,]|[IVXLCYnHl1|!>]{1,7}[.,]?)\s+\S")
TESTAMENT_HEADER = re.compile(r"PATRIARCH|^\S{0,5}\s*THE TESTAMENTS\s+O[FE]\s*$")


def testament_paragraphs(path, key, start, stop):
    """The text of one of the twelve Testaments as one line, with the page
    headers, the page numbers and the editor's headings taken out."""
    lines = [" ".join(line.split()) for line in path.read_text(encoding="utf-8", errors="replace").split("\n")]
    first = next(i for i, line in enumerate(lines) if line.startswith(start))
    last = next((i for i in range(first + 1, len(lines)) if lines[i].startswith(stop)), len(lines))
    kept, tail, seen_heading = [], 0, False
    for line in lines[first:last]:
        if not line:
            continue
        if TESTAMENT_HEADER.search(line) and len(line) < 50 and not re.search(r"[a-z]{4}", line):
            continue
        if re.fullmatch(r"[\d\sA-Za-z]{1,4}", line) and re.search(r"\d", line):
            continue  # a page number
        if re.fullmatch(r"[B-HJ-Z]", line):
            continue  # a stray letter from the page's signature mark
        if TESTAMENT_HEADING.match(line):
            tail, seen_heading = 2, True  # up to two more lines of the title may follow
            continue
        if tail and len(line) < 60 and not TESTAMENT_MARKER.match(line):
            tail -= 1
            continue
        tail = 0
        if seen_heading:  # what comes before the first heading is the Testament's title
            kept.append(line)
    return " ".join(kept)


def _testament_marks(text):
    """The type marks a corner bracket leaves in the scan: ^ and runs of quotes."""
    text = re.sub(r"\^+", " ", text)
    text = re.sub(r"(?<=[A-Za-z])'(?=s\b)", "’", text)  # father's, Levi's
    text = re.sub(r"[\"'`‘’“”]+", lambda m: "’" if m.group(0) == "’" else " ", text)
    return text


def testament_text(path, key, start, stop):
    text = testament_paragraphs(path, key, start, stop)
    text = _testament_marks(text)
    text = re.sub(r"(\w)- (?=[a-z])", r"\1", text)
    text = re.sub(r"(?<=[a-z])\}", "y", text)
    text = " ".join(text.split())
    text = re.sub(r"\s+([:;!?,.)\]])", r"\1", text)
    text = re.sub(r"([(\[])\s+", r"\1", text)
    text = _fixed("T_" + key, text)
    # The scanner reads a y or v of the small type as another mark and sets a
    # space after it: "pra3 er", "Egj pt", "hea\ en", "glor\.", "w hile".
    text = re.sub(r"\bEg pt", "Egypt", text)
    text = re.sub(r"\\\\(?=[a-z])", "w", text)  # "\\ent", "\\ill": a w
    text = re.sub(r"(?<![A-Za-z0-9\\])[\\5}] (?=(?:e|ou|our)\b)", "y", text)  # "\ e", "5 e": ye, you
    text = re.sub(r"(?<![A-Za-z0-9\\])\\ (?=[a-z])", "y", text)
    text = re.sub(r"(?<=[a-z])[3j\\] (?=s\b)", "y", text)  # "da3 s", "da\ s"
    text = re.sub(r"(?<=[a-z])\\ (?=(?:en|e|ercome)\b)", "v", text)  # "hea\ en", "gi\ en", "o\ ercome"
    text = re.sub(r"(?<=[a-z])\\ ", "y ", text)  # "awa\ his"
    text = re.sub(r"(?<=[a-z])\\(?=[^A-Za-z\\])", "y", text)
    text = re.sub(r"\b([Ww]) (?=[a-z])", r"\1", text)
    text = re.sub(r"(?<=[a-z])[3j] (?=(?:er|ed|est|eth|e|pt|ptian|ing)\b)", "y", text)
    text = re.sub(r"(?<=[a-z])[3j](?= )", "y", text)  # "holj temple"
    text = re.sub(r"\b[3j] (?=[a-z])", "y", text)
    text = re.sub(r"(?<=[a-z])-Y\b", "y", text)
    text = re.sub(r"\br(?=[A-Z][a-z])", "", text)  # a corner mark read as an r
    text = re.sub(r"[A-Za-z]+", lambda word: WORDS.get(word[0], word[0]), text)
    text = text.replace("\\-e also", "ye also").replace("i -was", "I was").replace("merCy", "mercy").replace("souL", "soul")
    text = re.sub(r"\s?[*•]", "", text)
    # what is left of a quotation mark or corner bracket: a lone i, f or x
    text = re.sub(r"(?<![A-Za-z’0-9])i(?![A-Za-z’.0-9])\s?", "", text)
    text = re.sub(r"(?<![A-Za-z’0-9])[fx] (?=[A-Z])", "", text)
    text = re.sub(r"\s+([:;!?,.)\]])", r"\1", text)
    text = re.sub(r"(?<=[a-z]),(?=[A-Za-z])", ", ", text)
    text = " ".join(text.split())
    # the first chapter's numeral is in the editor's heading, so it is put back
    return "I. " + re.sub(rf"^(?:{_fuzzy_roman(1)}|1)(?:[.,]\s*|\s+(?=[A-Z]))", "", text)


def testament(path, key, start, stop, last_chapter):
    """One of the Testaments of the Twelve Patriarchs, in R. H. Charles's
    translation (1917)."""
    return chapters_with_verses([testament_text(path, key, start, stop)], last_chapter, ":;,", digit=False)


# The twelve Testaments in the order of the book, with the number of chapters each has.
TESTAMENTS = [
    ("REUBEN", 7), ("SIMEON", 9), ("LEVI", 19), ("JUDAH", 26), ("ISSACHAR", 7), ("ZEBULUN", 10),
    ("DAN", 7), ("NAPHTALI", 9), ("GAD", 8), ("ASHER", 8), ("JOSEPH", 20), ("BENJAMIN", 12),
]


def testament_of(path, key):
    """One of the twelve Testaments, found by the patriarch's name."""
    names = [name for name, _ in TESTAMENTS]
    number = names.index(key)
    stop = f"THE TESTAMENT OF {names[number + 1]}" if number + 1 < len(names) else "Printed in G"
    return testament(path, key, f"THE TESTAMENT OF {key}", stop, TESTAMENTS[number][1])


ENOCH3_MARK = re.compile(r"^\s*\(\s*(\d+|[iIl][0-9iIlo]*|n)\s*\)\s*")
ENOCH3_REFS = ("Gen", "Ex", "Is", "Ps", "Dan", "Jer", "Ezek", "Deut", "Num", "Lev", "Prov", "Job", "Hos", "Mic",
               "Zech", "Hab", "Mal", "Amos", "Joel", "Neh", "Eccl", "Cant", "Isa", "Zeph", "Hag", "Nah", "Obad")


def _enoch3_quotes(text):
    """Quotation marks of the typed page: the typist set a space before a closing mark."""
    result, state = [], False
    for number, mark in enumerate(text):
        if mark != '"':
            result.append(mark)
            continue
        before = text[number - 1] if number else " "
        after = text[number + 1] if number + 1 < len(text) else " "
        if before in " (—[" and after not in " .,;:!?)":
            state = True
        elif before not in " (—[":
            state = False
        elif after in ".,;:!?)":
            state = False
        else:
            state = not state  # a space on both sides: the other kind from the last
        result.append("“" if state else "”")
    return "".join(result)


def _enoch3_text(text):
    text = " ".join(text.replace("“", '"').replace("”", '"').split())
    text = re.sub(r"\s+([:;!?,.)\]])", r"\1", text)
    text = re.sub(r"([(\[])\s+", r"\1", text)
    text = _fixed("ENOCH3", text)
    text = text.replace("{", "(").replace("}", ")")
    text = re.sub(r"\(([^()\[\]]*?)\]", r"(\1)", text)  # a bracket typed as the wrong kind
    text = re.sub(r"\b(Ps|Is|Isa)\.\s?I([xvi]+)\b", r"\1. l\2", text)  # "lxviii" typed with a capital i
    text = re.sub(rf"\b({'|'.join(ENOCH3_REFS)})\.(?=[A-Za-z0-9])", r"\1. ", text)
    text = re.sub(r"(\b[ivxlc]+\.\s?)[nu](?=\))", r"\g<1>11", text)  # verse 11 typed as "n" or "u"
    text = re.sub(r"(\b[ivxlc]+\.\s?)i(?=\))", r"\g<1>1", text)  # verse 1 typed as "i"
    text = re.sub(r"(?<=[a-z])([.,])(?=[A-Z][a-z])", r"\1 ", text)
    text = _enoch3_quotes(text)
    text = re.sub(r"“\s+", "“", text)
    text = re.sub(r"\s+”", "”", text)
    text = re.sub(r"(?<![A-Za-z])< ", "‘", text)
    text = text.replace("...", "…")
    text = re.sub(r"(?<![A-Za-z0-9’.,;:!?)”])'(?=\S)", "‘", text)
    text = text.replace("'", "’")
    text = re.sub(r"’ ’ (.+?) ’ ’", r"“\1”", text)
    text = re.sub(r"(?<![A-Za-z])’ ([A-Za-z][^’]{0,40}?) ’", r"‘\1’", text)
    text = re.sub(r"’ ”", "’”", text)
    text = re.sub(r"(?<=[A-Za-z0-9.,;:)”])\s+-\s+(?=\S)", "—", text)
    text = re.sub(r"[A-Za-z]+", lambda word: WORDS.get(word[0], word[0]), text)
    return " ".join(text.split())


def _enoch3_blocks(lines):
    """[(chapter number, [lines])] for each "CHAPTER" heading, in order."""
    blocks = []
    for line in lines:
        found = re.match(r"^CHAPTER\s+([IVXL]+)\b", line)
        if re.match(r"^FRAGMENT OF\b", line) and blocks:
            blocks.append((blocks[-1][0], [line]))  # a second part of the same chapter
        elif found:
            number = sum({"I": 1, "V": 5, "X": 10, "L": 50}[c] * (-1 if i + 1 < len(found[1]) and {"I": 1, "V": 5, "X": 10, "L": 50}[found[1][i + 1]] > {"I": 1, "V": 5, "X": 10, "L": 50}[c] else 1) for i, c in enumerate(found[1]))
            blocks.append((number, []))
        elif blocks:
            blocks[-1][1].append(line)
    return blocks


def enoch3(path):
    """3 Enoch (the Hebrew Book of Enoch), in Hugo Odeberg's translation (1928),
    from a typed copy. The chapters have Odeberg's own numbers; where he splits a
    chapter (15, 22 and 48) the parts get a letter in their headings and the verse
    numbers run straight through the chapter."""
    lines = [_fixed("ENOCH3_LINES", line.replace("\f", "").rstrip())
             for line in Path(path).read_text(encoding="utf-8", errors="replace").split("\n")]
    start = next(i for i, line in enumerate(lines) if line.startswith("CHAPTER I"))
    stop = next(i for i, line in enumerate(lines) if line.startswith("(Ended and finished"))
    blocks = _enoch3_blocks(lines[start:stop + 1])
    book = _Book()
    seen, running = {}, {}
    for number, body in blocks:
        count = sum(1 for each, _ in blocks if each == number)
        part = seen.get(number, 0)
        seen[number] = part + 1
        letter = "abcd"[part] if count > 1 else ""
        first = next((i for i, line in enumerate(body) if ENOCH3_MARK.match(line)), len(body))
        before = [line for line in body[:first] if line.strip()]
        said = next((i for i, line in enumerate(before) if re.match(r"R\.?\s?Ishmael said|Rabbi Ishmael said", line)), len(before))
        alt = [line for line in before[:said] if re.fullmatch(r"ALT \d", line.strip())]
        heading = " ".join(line.strip() for line in before[:said] if not re.fullmatch(r"ALT \d", line.strip()))
        lead = " ".join(line.strip() for line in before[said:])
        book.chapter = number
        title = _enoch3_text(heading)
        if alt:
            title = f"{title} Alternative reading {alt[0].strip()[-1]}".strip()
        if letter:
            title = f"{number}{letter}. {title}" if title else f"{number}{letter}"
        if title:
            book.title(title)
        verses, current, version, last, runs = [], None, ("a" if alt else ""), 0, 0
        for line in body[first:]:
            if re.fullmatch(r"ALT (\d)", line.strip()):
                version, last, current = "abc"[int(line.strip()[-1]) - 1], 0, None
                verses.append(("ALT", f"Alternative reading {line.strip()[-1]}", ""))
                continue
            mark = ENOCH3_MARK.match(line)
            if mark:
                value = int({"n": "11"}.get(mark[1], re.sub(r"[iIl]", "1", mark[1]).replace("o", "0")))
                lead_in = ""
                if value <= last and not alt:  # the numbers start again: a second run in the same part
                    runs += 1
                    version = "bcd"[runs - 1]
                    said_at = current[1].rfind(" R. Ishmael said") if current else -1
                    if said_at >= 0:
                        lead_in, current[1] = current[1][said_at + 1:], current[1][:said_at]
                last = value
                label = f"{letter.upper()}{value}{version}" if (letter or version) else str(value)
                current = [label, line[mark.end():], lead_in]
                verses.append(current)
            elif current is not None:
                current[1] += " " + line.strip()
        started = False
        for entry in verses:
            if entry[0] == "ALT":
                book.title(entry[1])
                continue
            text = entry[1]
            if entry[2]:
                text = entry[2] + " " + text
            elif lead and not started:
                text = lead + " " + text
            started = True
            label = entry[0]
            if count > 1:  # the parts of one chapter each number from 1; here they run on
                running[number] = running.get(number, 0) + 1
                label = str(running[number])
            book.add(_enoch3_text(text), label)
    return book.chapters


# ---------------------------------------------------------------------------
# Acts of Andrew, in M. R. James's abstract and translation (1924), read from
# a scanned copy of pages 337-363.

ANDREW_EDGES = {  # page: (left edge, right edge) of the text; the notes in the margin lie outside
    22: (214, None), 24: (217, None), 26: (212, None), 23: (None, 391), 25: (None, 396)}
ANDREW_HEADER = re.compile(r"^(?:\d{1,3}\s+)?ACTS OF ANDRE ?W(?:\s+\d{1,3})?$|^\d{3}(?:\s+A8)?$")
ANDREW_NOTE = re.compile(r"^[•*1]?\s*\d{2}\s+(?:This occurs|I[nto]\s+Laud)|^1$")
ANDREW_DIGITS = {"0": "[0O9]", "1": "[1Iil|]", "2": "[2Z]", "3": "[38]", "4": "4", "5": "[5S]",
                 "6": "[6G]", "7": "7", "8": "[8B3]", "9": "[90]"}


def andrew_paragraphs(path):
    """Paragraphs of the scan as (page, text), without running heads and the
    notes in the margin. A paragraph begins on an indented line."""
    import html
    import subprocess

    output = subprocess.run(["pdftotext", "-bbox-layout", str(path), "-"], capture_output=True, text=True, check=True).stdout
    paragraphs = []
    for number, page in enumerate(re.split(r"<page ", output)[1:], start=1):
        left, right = ANDREW_EDGES.get(number, (None, None))
        rows = []
        for line in re.findall(r"<line [^>]*>(.*?)</line>", page, re.S):
            words = [(float(x), html.unescape(word)) for x, word in re.findall(r'<word xMin="([\d.]+)"[^>]*>([^<]*)</word>', line)]
            words = [(x, word) for x, word in words if (left is None or x >= left) and (right is None or x <= right)]
            if words:
                text = re.sub(r"^(?:\d{1,3}\s+)?ACTS OF ANDR ?E ?W(?:\s+\d{1,3})?\s*", "", " ".join(word for _, word in words))
                if text:
                    rows.append((words[0][0], text))
        body = sorted(x for x, text in rows if len(text.split()) >= 6)
        margin = body[len(body) // 2] if body else 0
        for x, text in rows:
            if ANDREW_HEADER.match(text) or ANDREW_NOTE.match(text):
                continue
            if x > margin + 5 or not paragraphs:
                paragraphs.append([number, text])
            else:
                paragraphs[-1][1] += " " + text
    merged = []
    for page, text in paragraphs:
        text = " ".join(text.split())
        if re.match(r"^(?:[•*] What follows is a full abstract|i;;o$)", text):
            continue  # a note at the foot of the page, and a printer's mark
        text = re.sub(r"^z (?=give a short abstract)", "", text)
        if merged and (text[:1].islower() or re.match(r"^0 [a-z]", text)):
            merged[-1][1] += " " + text  # a line that was set a little in from the margin
        else:
            merged.append([page, text])
    return [(page, text) for page, text in merged]


ANDREW_COMPOUNDS = {"passers-by", "to-day", "to-morrow", "foster-brother", "sea-shore", "fellow-feeling",
                    "storm-tossed", "well-nigh", "evil-willer", "right-hand"}


def _andrew_join(text):
    """A word broken at the end of a line is made whole again; a compound keeps its hyphen."""
    def mend(found):
        first, second = found.group(1), found.group(2)
        whole = (first + "-" + second).lower()
        return whole if whole in ANDREW_COMPOUNDS else first + second
    return re.sub(r"([A-Za-z]+)-\s([a-z]+)", mend, text)


def _andrew_text(text):
    text = _fixed("ANDREW", _andrew_join(text))
    text = re.sub(r"(?<=[a-z])<[lI1]", "d", text)  # "an<l": a d read as "<l"
    text = re.sub(r"[lJ]\\[IlJ]", "M", text)  # "l\Iany": an M read as "l\I"
    text = text.replace("{", "(").replace("}", ")").replace("\u2022", "'")
    text = re.sub(r"[\\~\u00b7<>$]", "", text)  # marks the scan left beside the letters
    text = re.sub(r"(?<=[a-z])!+(?=[,:;])", "", text)
    text = re.sub(r"(?<=[a-z])!(?=[a-z])", " ", text)
    text = re.sub(r"(?<=[a-z]) I (?=(?:Well|O|0)\b)", "! ", text)  # an exclamation mark read as "I"
    text = re.sub(r"\s[.,](?=J(?:esus|ohn))", " ", text)
    text = re.sub(r"(?<![\w.])0(?= [A-Za-z])", "O", text)
    text = _typed(text)
    text = re.sub(r"[A-Za-z]+", lambda word: ANDREW_WORDS.get(word[0]) or WORDS.get(word[0], word[0]), text)
    text = re.sub(r"(?<=[a-z])\s?!(?=[a-z])", " ", text)
    text = re.sub(r"^!fail\b", "Hail", text)
    text = re.sub(r"\b11(?=nor\b)", "", text)
    text = re.sub(r",:\.’(?=Maximilla)", ", ‘", text)
    text = text.replace("t ormented", "tormented")
    text = re.sub(r"\bt (?=[a-z])", "t", text)  # a space after the first letter of a word
    text = re.sub(r"(?<=[a-z]),(?=[a-z])", ", ", text)
    text = text.replace("o, ’er", "o’er").replace("o,’er", "o’er").replace("&e", "&c")
    text = re.sub(r"(?<!\bSt)(?<!\bCor)(?<!\bvii)(?<!\blit)(?<!\bMS)(?<!\bLaud)(?<!\bNarr)(?<!\bMart)(?<!\bGr)(?<!\bEp)\. (?=[a-z])", ", ", text)  # a comma read as a full stop
    text = text.replace("said: ’ Why", "said: ‘Why").replace("‘1 This is the devil", "‘This is the devil").replace("that°by", "that by").replace("son ‘i’ ‘I", "son?’ ‘I")
    return " ".join(text.split())


def _andrew_number(number):
    return r"\s?".join(ANDREW_DIGITS[digit] for digit in str(number))


def acts_of_andrew(path):
    """Gregory of Tours's epitome of the Acts of Andrew (chapters 1-38, with his
    prologue in chapter 1), the pieces quoted by others (39), the Vatican fragment
    of Andrew's last discourses (40) and the Martyrdom (41)."""
    paragraphs = [text for _, text in andrew_paragraphs(path)]

    def find(prefix, after=0):
        return next(number for number in range(after, len(paragraphs)) if paragraphs[number].startswith(prefix))

    prologue = find("The famous triumphs")
    quotes = find("Ofthe detached") if any(p.startswith("Ofthe detached") for p in paragraphs) else find("Of the detached")
    fragment = find("The next passage is a fragment")
    martyrdom_head = find("THE MARTYRDOM")
    martyrdom = find("And after he had thus discoursed")
    book = _Book()

    # Gregory: the prologue, then chapters that begin with their own numbers
    book.chapter = 1
    book.title("Gregory's prologue")
    for label, text in (("1", paragraphs[prologue]), ("2", paragraphs[prologue + 1])):
        book.add(_andrew_text(text), label)
    current, verse = 0, 0
    for text in paragraphs[prologue + 2:quotes]:
        found = re.match(rf"^(?:{_andrew_number(current + 1)})(?:\s+[\d•*])?\s+(?=\S)", text) if current < 38 else None
        if found:
            current, verse = current + 1, 0
            text = text[found.end():]
            book.chapter = current
        elif current == 0:
            continue
        verse += 1
        if current == 1:  # the prologue took verses 1 and 2
            book.title("The summary begins")
        book.add(_andrew_text(text), str(verse + 2 if current == 1 else verse))
    assert current == 38, current

    # Pieces quoted by other writers
    book.chapter = 39
    book.title("Fragments and quotations")
    for number, text in enumerate(paragraphs[quotes:fragment], 1):
        book.add(_andrew_text(text), str(number))

    # The Vatican fragment: sections 1-18, which carry their own numbers
    book.chapter = 40
    section = 0
    for text in paragraphs[fragment + 1:martyrdom_head]:
        if section == 0 and not re.match(r"^1\s", text):
            book.title(_andrew_text(text).rstrip("."))
            continue
        found = re.match(rf"^(?:{_andrew_number(section + 1)})\s+(?=\S)", text)
        if found:
            section += 1
            text = text[found.end():]
            book.add(_andrew_text(text), str(section))
        else:
            book.chapters[40][-1][1] += " " + _andrew_text(text)
    assert section == 18, section

    # The Martyrdom
    book.chapter = 41
    book.title("The Martyrdom")
    for number, text in enumerate(paragraphs[martyrdom:], 1):
        book.add(_andrew_text(text), str(number))
    return book.chapters
