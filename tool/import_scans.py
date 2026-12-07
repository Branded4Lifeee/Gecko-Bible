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
from scan_fixes import FIXES, TYPED_WORDS, WORDS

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


def _fuzzy_roman(number, loose=True):
    """A pattern for a Roman numeral as the scanner may have misread it.

    The scanner turns I into l, L, H or 1, two I together into n, and now and
    then puts a space inside the numeral.
    """
    one = "[ILl1H|!i]" if loose else "[ILH|!1]"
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
          "6": "[6G]", "7": "[7j]", "8": "[8B]", "9": "[9gq]"}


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


def _find_chapters(paragraphs, last_chapter):
    """[(chapter, text)] by looking for each Roman numeral in turn.

    A chapter opens where its numeral stands at the head of a paragraph or
    after the end of a sentence, followed by a capital letter. The numerals
    are looked for in order, so a misread numeral cannot start a chapter early.
    """
    text = "\n".join(paragraphs)
    marks, position = [], 0
    for chapter in range(1, last_chapter + 1):
        pattern = re.compile(
            rf"(?:^|(?<=[\n.!?\]\u201c\u201d\u2019]) ?)(?:{_fuzzy_roman(chapter, False)}[.,]?|{_fuzzy_roman(chapter)}[.,])\s+(?=[A-Z\u201c\[(])")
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


def chapters_with_verses(paragraphs, last_chapter):
    """Chapters headed by a Roman numeral, with verse numbers in the text.

    The verses are the numbers 2, 3, ... that follow in order. A chapter's
    first verse has no number; "I. I. And it came" repeats the numeral in
    front of it.
    """
    book = _Book()
    for chapter, text in _find_chapters(paragraphs, last_chapter):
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
