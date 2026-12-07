"""Reads the print-layout pages of the 1979 Book of Common Prayer (the HTML of
the bcponline "BCP-Source" repository) into the app's service format.

A service is {"sections": [{"key": ..., "items": [...]}]}, each item
{"kind": text|rubric|heading|option|question|answer, "text": ...,
 "speaker": officiant|people|all (optional), "citation": ... (optional)}.

The pages are laid out for print: lines are broken where the printed line broke,
a page footer sits in the middle of a sentence, and speakers sit in table cells.
`blocks` turns a page into blocks of lines with page footers taken out, and each
page has a converter that knows its own shapes.
"""

import re
from pathlib import Path

from lxml import html as lxml_html

BLOCKS = {"p", "h1", "h2", "h3", "h4", "h5", "h6", "table", "div", "hr", "ul", "ol", "center"}
SKIP = {"script", "style", "head", "title", "meta", "link"}
_SPACE = re.compile(r"[\s ]+")


class Line:
    """One printed line: its text, and 'em' or 'strong' if all of it was."""

    def __init__(self, pieces):
        self.text = _SPACE.sub(" ", "".join(text for text, _ in pieces)).strip()
        styles = {style for text, style in pieces if text.strip()}
        self.style = styles.pop() if len(styles) == 1 else None

    def __repr__(self):
        return f"Line({self.text!r}, {self.style})"


class Block:
    def __init__(self, tag, cls, lines=None, rows=None):
        self.tag, self.cls = tag, cls
        self.lines = lines or []  # for p, h*: Lines, with None where a blank line falls
        self.rows = rows or []  # for table: list of rows, each a list of (class, [Line|None])
        self.after_footer = False

    def text(self):
        return " ".join(line.text for line in self.lines if line and line.text)

    def __repr__(self):
        return f"Block({self.tag}.{self.cls}, {self.text()[:60]!r}, rows={len(self.rows)})"


class _Lines:
    """Collects the lines of one block."""

    def __init__(self):
        self.lines, self.pieces = [], []

    def add(self, text, style):
        if text:
            self.pieces.append((text, style))

    def newline(self):
        line = Line(self.pieces)
        self.pieces = []
        self.lines.append(line if line.text else None)

    def finish(self):
        if any(text.strip() for text, _ in self.pieces):
            self.newline()
        while self.lines and self.lines[0] is None:
            self.lines.pop(0)
        while self.lines and self.lines[-1] is None:
            self.lines.pop()
        out = []
        for line in self.lines:  # one blank at most
            if line is None and out and out[-1] is None:
                continue
            out.append(line)
        return out


def _fill(node, into, style=None):
    """Poured into `into`: text with br as a line end, below a block-level node."""
    for child in node.iterchildren():
        tag = child.tag if isinstance(child.tag, str) else None
        if tag in SKIP:
            pass
        elif tag == "br":
            into.newline()
        elif tag == "u" and not "".join(child.itertext()).strip():
            into.add("____________", style)
        elif tag in ("em", "i", "strong", "b"):
            _fill_with(child, into, "em" if tag in ("em", "i") else "strong", style)
        elif tag is not None:
            _fill_with(child, into, style, style)
        if child.tail:
            into.add(child.tail, style)


def _fill_with(child, into, new_style, style):
    if child.text:
        into.add(child.text, new_style if new_style else style)
    saved = new_style if new_style else style
    _fill(child, into, saved)


def _cells(row):
    for cell in row.iterchildren():
        if cell.tag in ("td", "th"):
            lines = _Lines()
            if cell.text:
                lines.add(cell.text, None)
            _fill(cell, lines)
            yield cell.get("class") or "", lines.finish()


FOOTER = re.compile(r"(left|right)foot")


def close_paragraphs(text):
    """The pages leave some paragraphs open; close each where the next block begins."""
    text = re.sub(r"</?font\b[^>]*>", "", text, flags=re.I)
    # A row closed twice leaves the next row's cells outside any row.
    text = re.sub(r"</tr>\s*</tr>", "</tr><tr>", text, flags=re.I)
    # ... and a row that was never opened.
    text = re.sub(r"(</tr>\s*)(<t[dh]\b)", r"\1<tr>\2", text, flags=re.I)
    out, last, open_p = [], 0, False
    for m in re.finditer(r"<(/?)(p|table|h[1-6]|div|hr)\b[^>]*>", text, re.I):
        closing, tag = bool(m.group(1)), m.group(2).lower()
        if tag == "p" and closing:
            open_p = False
        elif not closing and open_p:
            out.append(text[last : m.start()] + "</p>")
            last = m.start()
            open_p = False
        if tag == "p" and not closing:
            open_p = True
    out.append(text[last:])
    return "".join(out)


def blocks(path):
    text = Path(path).read_bytes().decode("utf-8", "replace")
    root = lxml_html.fromstring(close_paragraphs(text))
    body = root.find("body")
    result = []
    current = [None, None, _Lines()]  # tag, class, lines for a run of bare text

    def flush_bare():
        lines = current[2].finish()
        if lines:
            result.append(Block("p", None, lines))
        current[2] = _Lines()

    def visit(node):
        if node.text:
            current[2].add(node.text, None)
        for child in node.iterchildren():
            tag = child.tag if isinstance(child.tag, str) else None
            if tag in SKIP or tag is None:
                pass
            elif tag in BLOCKS and tag != "hr" and (tag == "table" or not _has_blocks(child)):
                flush_bare()
                cls = child.get("class") or ""
                if tag == "table":
                    rows = []
                    for tr in child.iter("tr"):
                        cells = list(_cells(tr))
                        if cells:
                            rows.append(cells)
                    result.append(Block("table", cls, rows=rows))
                else:
                    lines = _Lines()
                    if child.text:
                        lines.add(child.text, None)
                    _fill(child, lines)
                    block = Block(tag, cls, lines.finish())
                    if FOOTER.search(cls):
                        block.footer = True
                    result.append(block)
            elif tag == "hr":
                flush_bare()
                result.append(Block("hr", ""))
            elif tag in BLOCKS:  # a block that holds blocks
                flush_bare()
                visit(child)
                flush_bare()
            elif tag == "br":
                current[2].newline()
            elif tag == "u" and not "".join(child.itertext()).strip():
                current[2].add("____________", None)
            else:  # inline: strong, em, a, span...
                style = "em" if tag in ("em", "i") else "strong" if tag in ("strong", "b") else None
                if child.text:
                    current[2].add(child.text, style)
                _fill(child, current[2], style)
            if child.tail:
                current[2].add(child.tail, None)

    visit(body)
    flush_bare()
    return _without_footers(result)


def _has_blocks(node):
    return any(
        isinstance(child.tag, str) and child.tag in BLOCKS and child.tag != "hr"
        for child in node.iterdescendants()
    )


def _without_footers(result):
    out, after = [], False
    for block in result:
        if getattr(block, "footer", False) or block.tag == "hr":
            after = True
            continue
        if not block.lines and not block.rows:
            continue
        block.after_footer = after
        after = False
        out.append(block)
    return out


# ---------------------------------------------------------------------------
# From blocks to service items.

LEADERS = {"celebrant", "officiant", "minister", "priest", "bishop", "question"}
RESPONDERS = {"people", "answer", "all"}
TERMINAL = re.compile(r"[.?!:;\"”’)]$")


def smart(text):
    """Typographic quotes and dashes, as the rest of the book is set."""
    text = text.replace("\u00a0", " ").replace("N.N..", "N.N.")
    text = re.sub(r"(?<=\w)'(?=\w)", "\u2019", text)
    text = re.sub(r"(^|[\s(\[\u2014])'", "\\1\u2018", text)
    text = text.replace("'", "\u2019")
    text = re.sub(r'(^|[\s(\[\u2014])"', "\\1\u201c", text)
    text = re.sub(r'(?<=[A-Za-z,.;:])"(?=[A-Z])', " \u201c", text)
    text = text.replace('"', "\u201d")
    text = re.sub(r"\s+--\s+|--", "\u2014", text)
    return _SPACE.sub(" ", text).strip()


KEEP_HYPHEN = {"only-begotten", "never-failing", "post-communion", "four-letter"}


def _join(lines, keep=False):
    texts = [line.text for line in lines if line]
    if keep:
        return smart("\n".join(texts)).replace(" \n", "\n")
    out = ""
    for text in texts:
        if out.endswith("-") and not out.endswith(" -") and text[:1].islower():
            # A word broken at the end of a printed line: "every-where" is one
            # word, "only-begotten" is two joined.
            word = out.rsplit(" ", 1)[-1].lower() + re.sub(r"[^a-z]", "", text.split(" ", 1)[0].lower())
            keep_hyphen = word in KEEP_HYPHEN
            out = out if keep_hyphen else out[:-1]
            out += text
        else:
            out += (" " if out else "") + text
    return smart(out)


def _paragraphs(lines):
    group = []
    for line in lines:
        if line is None:
            if group:
                yield group
            group = []
        else:
            group.append(line)
    if group:
        yield group


def first_lower(block):
    return bool(block.lines and block.lines[0] and block.lines[0].text[:1].islower())


def merge_pages(blocks):
    """Joins a paragraph the page footer cut in two."""
    out = []
    for block in blocks:
        prev = out[-1] if out else None
        if (
            block.after_footer
            and prev is not None
            and prev.tag == block.tag == "table"
            and prev.rows
            and block.rows
            and len(block.rows[0]) >= 2
            and not any(line for line in block.rows[0][0][1])
            and len(prev.rows[-1]) >= 2
        ):
            # A table row the page break cut: its second half has no speaker.
            cont = block.rows[0]
            prev.rows[-1][-1] = (prev.rows[-1][-1][0], prev.rows[-1][-1][1] + cont[-1][1])
            block.rows = block.rows[1:]
            if block.rows:
                out.append(block)
            continue
        if (
            block.after_footer
            and prev is not None
            and prev.tag == block.tag == "p"
            and ((prev.cls or "") == (block.cls or "") or (not block.cls and first_lower(block)))
            and prev.lines
            and prev.lines[-1] is not None
        ):
            last = prev.lines[-1].text
            first = block.lines[0].text if block.lines[0] else ""
            if not (TERMINAL.search(last) and first[:1].isupper()):
                prev.lines = prev.lines + block.lines
                continue
            prev.lines = prev.lines + [None] + block.lines
            continue
        out.append(block)
    return out


def _numbered(text):
    return re.match(r"^\d+[a-z]?\.\s", text) is not None


def speaker_of(label):
    """(speaker, prefix, kind) for the label of a speaker's table cell."""
    name = _SPACE.sub(" ", label).strip(" :").strip()
    low = name.lower()
    if low in ("", "celebrant", "officiant", "minister", "priest", "bishop", "question", "q.", "q,"):
        return "officiant", "", "text"
    if low in ("people", "answer", "a.", "all", "people and celebrant", "all together"):
        return ("all" if low.startswith(("all", "people and")) else "people"), "", "text"
    if low == "or":
        return None, "", "option"
    if low == "deacon":
        return "officiant", "Deacon: ", "text"
    return "people", name + ": ", "text"


LEADER_LABELS = {
    "celebrant", "bishop", "priest", "minister", "officiant", "presiding bishop",
    "deacon", "deacon or other leader", "leader", "reader",
}
RESPONDER_LABELS = {
    "candidate", "candidates", "presenters", "presenter", "sponsors", "sponsor",
    "parents and godparents", "answer", "penitent", "bishop-elect", "woman", "man",
    "people", "the people", "congregation",
}
ROLE_WORDS = re.compile(
    r"\b(says?|continues?|adds?|concludes?|answers?|begins?|asks?|prays?|greets?|reads?|"
    r"sung|said|follows?|exchanged|sit|stand|kneel|kneels?|may)\b"
)


def short_kind(text):
    """A short italic line that opens a paragraph: a heading or a direction."""
    low = text.lower().strip(" .:")
    if low in LEADER_LABELS or low in RESPONDER_LABELS or low in CHORUS:
        return "rubric"
    if text.endswith((".", ":")) or len(text.split()) > 8:
        return "rubric"
    if low.startswith(("silence", "the ", "then ", "when ", "after ", "if ", "at the", "facing", "all ", "or ", "here ")):
        return "rubric"
    if ROLE_WORDS.search(low):
        return "rubric"
    return "heading"


def _italic_lines(chunk, first):
    """Lines set wholly in italics: a prayer's number and title, a note, or the
    people's reply."""
    items, title = [], []

    def flush():
        if title:
            items.append({"kind": "heading", "text": _join(title)})
            title.clear()

    # A printed line that stops short of the end of a sentence goes on below.
    merged = []
    for line in chunk:
        if merged and not _numbered(line.text) and (
            not re.search(r"[.?!:\u201d\"]$", merged[-1]) or line.text[:1].islower()
        ):
            merged[-1] += " " + line.text
        else:
            merged.append(line.text)
    for n, text in enumerate(merged):
        line = Line([(text, "em")])
        if _numbered(text):
            flush()
            title.append(line)
        elif title and not text.startswith("See "):
            title.append(line)
        else:
            flush()
            if re.match(r"^or( this)?\.?$", text, re.I):
                items.append({"kind": "option", "text": "or this"})
            elif text.startswith(("and may", "and then", "may ")):
                items.append({"kind": "rubric", "text": smart(text)})
            elif re.match(r"^(amen|all)\.?$", text, re.I) or not (first and n == 0):
                items.append({"kind": "text", "text": smart(text), "speaker": "people"})
            else:
                kind = short_kind(text) if first and n == 0 else "rubric"
                items.append({"kind": kind, "text": smart(text)})
    flush()
    return items


def text_items(group, mono=False):
    """The items of one run of lines in a plain paragraph."""
    items = []
    run = []
    kinds = []
    for line in group:
        kinds.append("strong" if line.style == "strong" else "em" if line.style == "em" else "plain")

    def flush_plain():
        if run:
            items.append({"kind": "text", "text": _join(run, keep=mono)})
            run.clear()

    i = 0
    while i < len(group):
        line, kind = group[i], kinds[i]
        if kind == "plain":
            run.append(line)
            i += 1
            continue
        flush_plain()
        j = i
        while j < len(group) and kinds[j] == kind:
            j += 1
        chunk = group[i:j]
        if kind == "strong":
            items.append({"kind": "heading", "text": _join(chunk)})
        else:
            items.extend(_italic_lines(chunk, first=i == 0))
        i = j
    flush_plain()
    return items


def block_items(block, mono=False):
    items = []
    if block.tag == "table":
        for row in block.rows:
            cells = [(cls, " ".join(l.text for l in lines if l)) for cls, lines in row]
            classes = [cls for cls, _ in row]
            if len(row) == 1:
                cls, lines = row[0]
                text = _join(lines)
                if not text:
                    continue
                kind = "rubric" if "rubric" in cls else "text"
                items.append({"kind": kind, "text": text})
            elif all(c in ("pn", "ke", "ce", "or") or c == "" for c in classes) and (
                "pn" in classes or "ke" in classes or "ce" in classes
            ):
                first = True
                for cls, lines in row:
                    text = _join(lines, keep=cls == "pn")
                    if not text:
                        continue
                    if text.lower() == "or":
                        continue
                    if not first:
                        items.append({"kind": "option", "text": "or"})
                    items.append({"kind": "text", "text": text, "speaker": "all"})
                    first = False
            elif len(row) == 3 and re.fullmatch(r"[IVX]+", cells[1][1].strip()) and not cells[0][1].strip():
                text = _join(row[2][1])
                if text:
                    items.append({"kind": "text", "text": f"{cells[1][1].strip()}. {text}", "speaker": "people"})
            elif len(row) >= 2:
                label = " ".join(l.text for l in row[0][1] if l)
                text = _join([l for _, ls in row[1:] for l in ls])
                if not text:
                    continue
                speaker, prefix, kind = speaker_of(label)
                if kind == "option":
                    items.append({"kind": "option", "text": "or"})
                    items.append({"kind": "text", "text": text})
                    continue
                item = {"kind": "text", "text": prefix + text}
                if speaker:
                    item["speaker"] = speaker
                items.append(item)
        return items

    cls = block.cls or ""
    if block.tag in ("h1", "h2", "h3", "h4", "h5", "h6") or cls in ("articlehead", "cattopic", "large", "larger", "x-large"):
        text = _join(block.lines)
        if text:
            items.append({"kind": "heading", "text": text})
        return items
    if "topmenu" in cls:
        return items
    if cls == "rubric" or cls == "direct":
        for group in _paragraphs(block.lines):
            items.append({"kind": "rubric", "text": _join(group)})
        return items
    if cls in ("small", "vsnum", "smaller"):
        for group in _paragraphs(block.lines):
            items.append({"kind": "text", "text": _join(group, keep=True)})
        return items
    for group in _paragraphs(block.lines):
        items.extend(text_items(group, mono=mono))
    return items


def page_items(path, mono=False):
    items = []
    for block in merge_pages(blocks(path)):
        items.extend(block_items(block, mono=mono))
    return items


CHORUS = {
    "celebrant and people": "all",
    "people and celebrant": "all",
    "minister and people": "all",
    "people and minister": "all",
    "officiant and people": "all",
    "people and officiant": "all",
    "priest and people": "all",
    "bishop and people": "all",
    "all": "all",
    "all together": "all",
    "the people": "people",
}


def assign_speakers(items):
    """A rubric such as "Celebrant and People" says who reads what follows."""
    merged = []
    for item in items:
        prev = merged[-1] if merged else None
        if (
            prev is not None
            and item["kind"] == "text"
            and "speaker" not in item
            and item["text"][:1].islower()
            and prev["kind"] == "text"
            and prev.get("speaker") == "people"
            and prev["text"].endswith(",")
        ):
            prev["text"] += " " + item["text"]  # the people's reply ran over two lines
        else:
            merged.append(item)
    items[:] = merged
    # An antiphon said again is set in italics: it is a prayer, not a direction.
    said = [item["text"][:30] for item in items if item["kind"] == "text" and len(item["text"]) > 30]
    for item in items:
        if item["kind"] == "rubric" and len(item["text"]) > 30 and item["text"][:30] in said:
            item["kind"], item["speaker"] = "text", "all"
    mode, once = None, None
    for item in items:
        if item["kind"] == "rubric":
            label = item["text"].lower().strip(" .:")
            mode = CHORUS.get(label)
            once = "officiant" if label in LEADER_LABELS else "people" if label in RESPONDER_LABELS else None
            if re.match(r"^the (people|congregation) (respond|answer|say)", label):
                once = "people"
        elif item["kind"] == "text":
            if "speaker" not in item and re.match(r"^Penitent\s+[A-Z]", item["text"]):
                item["text"] = "Penitent: " + item["text"][len("Penitent"):].strip()
                item["speaker"] = "people"
            if "speaker" not in item:
                if once:
                    item["speaker"] = once
                elif mode:
                    item["speaker"] = mode
            once = None
        else:
            mode = once = None
    return items
