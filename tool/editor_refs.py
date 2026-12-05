"""Bible references printed in the footnotes of the Ante-Nicene Fathers.

Only footnotes that begin with a reference (optionally after "Comp.", "See" or
"Cf.") are used, so that passing mentions inside longer discussions are not
turned into links.
"""

import re

from import_study import roman

_NAMES = """
Gen GEN|Ex EXO|Exod EXO|Lev LEV|Num NUM|Deut DEU|Josh JOS|Judg JDG|Ruth RUT
1 Sam 1SA|2 Sam 2SA|1 Kings 1KI|2 Kings 2KI|1 Chron 1CH|2 Chron 2CH|Ezra EZR
Neh NEH|Esth EST|Job JOB|Ps PSA|Prov PRO|Eccles ECC|Eccl ECC|Cant SNG|Isa ISA
Jer JER|Lam LAM|Ezek EZK|Dan DAN|Hos HOS|Joel JOL|Amos AMO|Jonah JON|Mic MIC
Nah NAM|Hab HAB|Zeph ZEP|Hag HAG|Zech ZEC|Mal MAL|Matt MAT|Mark MRK|Luke LUK
John JHN|Acts ACT|Rom ROM|1 Cor 1CO|2 Cor 2CO|Gal GAL|Eph EPH|Phil PHP
Col COL|1 Thess 1TH|2 Thess 2TH|1 Tim 1TI|2 Tim 2TI|Tit TIT|Heb HEB|Jas JAS
Jas JAS|James JAS|1 Pet 1PE|2 Pet 2PE|1 John 1JN|Rev REV|Wisd WIS|Wisdom WIS
Ecclus SIR|Tob TOB|1 Macc 1MA|2 Macc 2MA
"""
CODES = dict(entry.strip().rsplit(" ", 1)
             for entry in _NAMES.replace("\n", "|").split("|") if entry.strip())

_REFERENCE = re.compile(
    r"(?:(?P<book>(?:[1-3] )?[A-Z][a-z]+)\.? )?"
    r"(?P<chapter>[ivxlc]+)[.,] (?P<verse>\d+)(?:\s?[-–]\s?(?P<end>\d+))?"
    r"(?P<more>(?:, \d+(?![\d.]| [A-Z]))*)")
_BETWEEN = re.compile(r"[;,]?\s*(?:and\s+)?(?:(?:comp|cf|also)\.?\s+)?")


def references(note):
    """(book code, chapter, verse, end) for each reference a note opens with."""
    text = " ".join(note.split()).lstrip("[ ")
    text = re.sub(r"^(?:Comp|Compare|See|Cf)\.?,? (?:also )?", "", text)
    found, position, book = [], 0, None
    while match := _REFERENCE.match(text, position):
        book = CODES.get(match["book"]) if match["book"] else book
        if book is None:
            break
        chapter = roman(match["chapter"].upper())
        end = int(match["end"]) if match["end"] else None
        found.append((book, chapter, int(match["verse"]), end))
        found += [(book, chapter, int(verse), None)
                  for verse in re.findall(r"\d+", match["more"])]
        position = _BETWEEN.match(text, match.end()).end()
    return found


def mentioned(note):
    """References named anywhere in a note, where the book is spelled out."""
    found = []
    for match in _REFERENCE.finditer(" ".join(note.split())):
        book = CODES.get(match["book"]) if match["book"] else None
        if book:
            end = int(match["end"]) if match["end"] else None
            found.append((book, roman(match["chapter"].upper()),
                          int(match["verse"]), end))
    return found
