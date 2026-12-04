"""Word data, lexicons, Enoch, Jubilees, commentary and dictionary imports."""

import html
import re
import struct
import zlib

STUDY_SCHEMA = """
CREATE TABLE word(book INTEGER, chapter INTEGER, verse INTEGER, pos INTEGER,
  text TEXT, translit TEXT, gloss TEXT, strong TEXT, morph TEXT);
CREATE TABLE lexicon(strong TEXT PRIMARY KEY, lemma TEXT, translit TEXT,
  gloss TEXT, definition TEXT);
CREATE TABLE commentary(book INTEGER, chapter INTEGER, verse INTEGER, body TEXT);
CREATE TABLE dictionary(term TEXT, body TEXT);
"""

# STEPBible book codes in canonical order (39 Old Testament, 27 New Testament).
STEP_OT = "Gen Exo Lev Num Deu Jos Jdg Rut 1Sa 2Sa 1Ki 2Ki 1Ch 2Ch Ezr Neh Est Job Psa Pro Ecc Sng Isa Jer Lam Ezk Dan Hos Jol Amo Oba Jon Mic Nam Hab Zep Hag Zec Mal".split()
STEP_NT = "Mat Mrk Luk Jhn Act Rom 1Co 2Co Gal Eph Php Col 1Th 2Th 1Ti 2Ti Tit Phm Heb Jas 1Pe 2Pe 1Jn 2Jn 3Jn Jud Rev".split()

WORD_REF = re.compile(r"^(\w{3})\.(\d+)\.(\d+)[^#\t]*#(\d+)=([^\t]*)\t")


def plain(markup):
    """Turn HTML, OSIS or TEI markup into readable plain text."""
    text = re.sub(r"(?i)<(br|/p|lb|/item)\b[^>]*>", "\n", markup)
    text = html.unescape(re.sub(r"<[^>]*>", "", text))
    lines = (" ".join(line.split()) for line in text.split("\n"))
    return "\n".join(line for line in lines if line)


def step_words(folder, book_ids):
    """Yield word rows from the STEPBible TAHOT and TAGNT files."""
    for path in sorted(folder.glob("TA[HG]*.txt")):
        greek = path.name.startswith("TAGNT")
        for line in path.read_text(encoding="utf-8-sig").splitlines():
            match = WORD_REF.match(line)
            if not match:
                continue
            code, chapter, verse, pos, edition = match.groups()
            cells = line.split("\t")
            if greek:
                # Keep only words found in the SBL edition shown by the app.
                if "SBL" not in cells[5].split("+"):
                    continue
                text, _, translit = cells[1].partition(" (")
                translit = translit.rstrip(")")
                strong, _, morph = cells[3].partition("=")
                gloss = cells[2]
            else:
                text = cells[1].replace("/", "").split("\\")[0]
                translit, gloss, morph = cells[2], cells[3], cells[5]
                root = re.search(r"\{(H\d+\w?)", cells[4])
                strong = root.group(1) if root else cells[4]
            yield (book_ids[code], int(chapter), int(verse), int(pos), text,
                   translit.replace("/", ""), gloss.replace("/", " "), strong.strip(), morph)


def step_lexicon(folder):
    """Yield (strong, lemma, translit, gloss, definition) from TBESH/TBESG."""
    for path in sorted(folder.glob("TBES*.txt")):
        for line in path.read_text(encoding="utf-8-sig").splitlines():
            cells = line.split("\t")
            if len(cells) < 8 or not re.match(r"[HG]\d{4}", cells[0]):
                continue
            strong = re.match(r"[HG]\d+\w?", cells[1]) or re.match(r"[HG]\d+\w?", cells[0])
            yield (strong.group(), cells[3], cells[4], cells[6], plain(cells[7]))
            # The base number is the fallback for unlettered references.
            yield (cells[0], cells[3], cells[4], cells[6], plain(cells[7]))


def sword_commentary(folder, testament, books):
    """Yield (book_id, chapter, verse, text) from a SWORD zCom testament.

    books is [(book_id, [verses in chapter 1, ...])] in KJV order.
    """
    base = folder / "modules/comments/zcom/mhcc" / testament
    blocks = list(struct.iter_unpack("<III", base.with_suffix(".bzs").read_bytes()))
    index = list(struct.iter_unpack("<IIH", base.with_suffix(".bzv").read_bytes()))
    packed = base.with_suffix(".bzz").read_bytes()
    expected = 2 + sum(1 + len(counts) + sum(counts) for _, counts in books)
    if len(index) != expected:
        raise ValueError(f"{testament}: {len(index)} index entries, expected {expected}")
    cache, position = {}, 2
    for book_id, counts in books:
        position += 1  # book introduction
        for chapter, count in enumerate(counts, 1):
            position += 1  # chapter introduction
            previous = None
            for verse in range(1, count + 1):
                entry = index[position]
                position += 1
                block, start, size = entry
                if not size or entry == previous:
                    continue
                previous = entry
                if block not in cache:
                    offset, length, _ = blocks[block]
                    cache[block] = zlib.decompress(packed[offset:offset + length])
                text = plain(cache[block][start:start + size].decode("utf-8"))
                if text:
                    yield book_id, chapter, verse, text


def sword_dictionary(folder):
    """Yield (term, body) from the SWORD zLD Easton module."""
    base = folder / "modules/lexdict/zld/easton"
    read = lambda name: (base / name).read_bytes()
    keys, packed = read("easton.dat"), read("easton.zdt")
    blocks = list(struct.iter_unpack("<II", read("easton.zdx")))
    cache = {}
    for offset, size in struct.iter_unpack("<II", read("easton.idx")):
        term, _, location = keys[offset:offset + size].partition(b"\r\n")
        block, entry = struct.unpack("<II", location[:8])
        if block not in cache:
            start, length = blocks[block]
            cache[block] = zlib.decompress(packed[start:start + length])
        data = cache[block]
        start, length = struct.unpack_from("<II", data, 4 + entry * 8)
        body = plain(data[start:start + length].rstrip(b"\0").decode("utf-8"))
        if body:
            yield term.decode("utf-8"), body


def roman(numeral):
    values = [{"I": 1, "V": 5, "X": 10, "L": 50, "C": 100}[c] for c in numeral]
    return sum(-v if v < max(values[i:]) else v for i, v in enumerate(values))


def enoch(path):
    """Return {chapter: [[label, text]]} from the Gutenberg Charles edition."""
    text = path.read_text(encoding="utf-8-sig").replace("\r", "")
    text = text[re.search(r"^I\. 1\. The words of the blessing", text, re.M).start():]
    text = text[:text.index("PRINTED IN GREAT BRITAIN")]
    chapters, current, pending = {}, None, None
    for paragraph in re.split(r"\n\s*\n", text):
        joined = " ".join(paragraph.split())
        # Section headings are italic, optionally led by chapter numerals.
        if re.fullmatch(r"([IVXLC]+([-–][IVXLC]+)?\.\s+)*_[^_]+_\.?", joined):
            # Some chapters are numbered only in their heading.
            single = re.match(r"([IVXLC]+)\. _", joined)
            pending = roman(single.group(1)) if single else None
            continue
        if re.fullmatch(r"[IVXLC]+([-–][IVXLC]+)?\.( [A-Z ]+\.?)?", joined):
            continue
        marker = r"(?m)^\s*\[?([IVXLC]+)\. (?=\[?\d|[A-Z‘“〚⌜])"
        pieces = re.split(marker, paragraph)
        if pending and len(pieces) == 1 and joined.startswith("1. "):
            if pending not in chapters:
                current = chapters[pending] = []
        pending = None
        for index, piece in enumerate(pieces):
            if index % 2:
                current = chapters.setdefault(roman(piece), [])
                continue
            if current is None:
                continue
            parts = re.split(r"(?<![\w.,])[\[〚⌜(†]*(\d{1,3})[a-d]?\. ", " ".join(piece.split()))
            lead = parts[0].strip()
            if lead:
                if current:
                    current[-1][1] += " " + lead
                else:
                    current.append(["1", lead])
            for label, body in zip(parts[1::2], parts[2::2]):
                previous = int(current[-1][0]) if current else 0
                # A large jump is a number inside the prose, not a verse.
                if int(label) > previous + 12:
                    current[-1][1] += f" {label}. {body.strip()}"
                else:
                    current.append([label, body.strip()])
    for verses in chapters.values():
        for verse in verses:
            verse[1] = re.sub(r"[_=]", "", verse[1]).strip()
    return chapters


def jubilees(folder):
    """Return {chapter: [[label, text]]} from the CCEL Charles pages."""
    chapters = {}
    for number in range(1, 51):
        page = (folder / f"{number}.htm").read_text(encoding="utf-8", errors="replace")
        page = re.sub(r"(?is)<h[1-6]>.*?</h[1-6]>|<head>.*?</head>|<em>\s*.*?</em>", "", page, count=3)
        page = re.split(r"(?i)<hr", page)[0]  # navigation and site credit
        before, *items = re.split(r"(?i)<li[^>]*>", page)
        verses = [["0", plain(before).replace("\n", " ")]] if number == 1 else []
        verses += [[str(n), plain(item).replace("\n", " ")] for n, item in enumerate(items, 1)]
        chapters[number] = [v for v in verses if v[1]]
    return chapters
