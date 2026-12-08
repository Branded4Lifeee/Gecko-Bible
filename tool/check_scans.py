#!/usr/bin/env python3
"""List the words of the scanned books that the Bible text never uses.

Usage: python3 tool/check_scans.py SOURCES_DIR [book]

Run after tool/import_scans.py changes or before adding a correction to
tool/scan_fixes.py: a misread word is almost never one the Bible itself uses,
so what is listed here is mostly scanner mistakes plus names and rare words
that are right as they stand (add those to KNOWN below).
"""

import gzip
import re
import sqlite3
import sys
import tempfile
from collections import Counter
from pathlib import Path

import import_scans as scans

ASSETS = Path(__file__).resolve().parent.parent / "assets"
# Names and rare words that are right as they stand, found by reading.
KNOWN = set("""
    Josab Belchira Belachira Malchira Sammael Samnas Samna Galgala Aguaron Alagar Zagar Amada Chanani Chenaan
    Haguel Jalerjas Joaqem Leba Nasr Matanbuchus Mechembechus Tazon Tebon Tobia Only-begotten
    Cedron Shedim Lilin Adu Jabish Seriah Gedaliahs Salmanasar Barisat Merumath Azazel Jaoel Zucheus Joavon
    Nahon Fandana Ora Oron
    sawn password councillors stript adherent agency apostatizing auguration deriding execrated noised trifles
    forty-five thirty-two twenty-seven twenty-fifth twenty-sixth praise-giving praise-givings fulness
    astonied gracefulness principate causest exacteth ugliness vapour withholding long-suffering longsuffering
    getteth ageth arrangest attest befalleth besoughtest blottest breakest buildeth burthen carest changeable
    clamour colours compelling consoleth departest devoureth disproportioned drave earths eighty-five
    enormities entrammeling entreatment explores extents first-born first-fruits forgettest forsakest
    forty-eight generated hallelujahs healthinesses heroic impotence incantations inclineth inhabiters
    iniquitously instructest involuntarily involuntary languished laud lightest lightness loveliness
    meditations meed mercy-seat necromancers nods ofttimes perseveringly phantasmata planteth pre-eminent
    preparest preservest presideth primeval profoundness prospereth quicken quickenest respectively revenges
    rumours scrutinisest sedulously seizure slayings soweth spectres stillness summonest suppression
    thousandfold toilworn travelleth unwritten uplift voiceless weighest wittingly wrested self-same
    all-seeing she-goat to-morrow well-pleasing to-day brush-wood cloud-burst mid-day pine-wood turtle-dove
    under-world underworld camping-ground evil-entreat re-modelled righteous-dealing purchase-price
    self-complete self-illuminating self-originated uncreate assize begone cogitated confronting crimsoned
    dissolveth embarrass favourably foreshadowed fright hew illumineth inciteth inclineth inveighed lacerated
    lathes manufactured overpowereth planed praisest proceedeth provocations representeth ruination
    sacrificer satisfieth shinest shortening slandereth stareth straightforward terrestrial threateningly
    wended conquereth confusions adaptation alternate animate approximated ascendest atmospheres
    outgoing destructions
    Abel-Maul Ambram Gersam Eblaen Lomni Mouses Anoniram Barsaba Beelesath Kozeba Euna Asteho Abila Aretan
    Aspis Bathshua Canaanitish Makir Melcha Memphian Ozeel Pentephris Rabael Rotheus Thamna Troglodytes
    Madianites abominateth burnt-offerings callousness chicanery concealments contemn continency
    corrupting cowering cranes dabbled darkening day-time discriminating disorderliness double-faced
    earth-born embark enslavement evil-doing evil-speaking evildoings expend fantasy fellow-slaves fifthly
    filthily fourthly free-born freewill-offerings greaves hammock hares hastiness hind hinds hiring
    home-born humbleness imbeciles inebriated inordinate instil jests lascivious many-coloured minished
    necessaries nine-hundredth ninety-fourth obeisance obsequiousness officious outstripped paw
    peace-offerings potions procreation profligate purer roes sea-coast sea-monsters sheathed sickening
    single-handed sixthly spleen stags stiff-neckedness straked stunning sweet-smelling tare thirty-fifth
    thirty-seven threefold tributaries tributary unabated uncorrupt unlooked-for upbraided vain-glory
    valour vengeances venially vestment wedding-feast well-born well-watered  windpipe wintertime
    attractions beguiles beleaguering a-whoring tost womankind God-fearing High-priest
    harlot's eagle's stone's yesterday's watcher's thing's hundred-and-eighteenth sixty-fourth twenty-eight
    twenty-six twenty-five father-in-law harts perverseness conviviality messages twos slinging soberly
    seventhly achievement bowel overtaking sympathiseth indocolpitae overreacheth dispraiseth warding
""".split())
BOOKS = {
    "ABRAHAM": ("maqom_box.pdf", scans.abraham),
    "ASCENSION": ("ecw_ascension.html", scans.ascension),
    "BARUCH": ("baruch_djvu.txt", scans.baruch),
    "PETER": ("actspeter_lines.txt", scans.acts_of_peter),
    "PISTIS": ("pistis_pg76266.txt", scans.pistis_sophia),
    "ENOCH3": ("enoch3_raw.txt", scans.enoch3),
    "ANDREW": ("andrew_james.pdf", scans.acts_of_andrew),
}
for _name, _chapters in scans.TESTAMENTS:
    BOOKS["T_" + _name] = ("testaments_raw.txt", lambda path, _name=_name: scans.testament_of(path, _name))


def vocabulary():
    words = set()
    with tempfile.TemporaryDirectory() as scratch:
        for name in ("bible.db.gz", "writings.db.gz"):
            path = ASSETS / name
            if not path.exists():
                continue
            target = Path(scratch) / name[:-3]
            target.write_bytes(gzip.decompress(path.read_bytes()))
            db = sqlite3.connect(target)
            for (text,) in db.execute("SELECT english FROM verse"):
                words.update(re.findall(r"[a-z]+(?:'[a-z]+)?", (text or "").lower()))
            db.close()
    return words | {word.lower() for word in KNOWN}


SWAPS = [("h", "li"), ("li", "h"), ("rn", "m"), ("m", "rn"), ("tu", "m"), ("tl", "th"), ("tli", "th"), ("ii", "u"), ("c", "e"), ("e", "c"), ("1", "l"), ("l", "i"), ("i", "l"), ("o", "e"), ("u", "n"), ("n", "u"), ("tb", "th"), ("li", "k"), ("vv", "w"), ("-", ""), ("ni", "m"), ("m", "ni"), ("h", "b"), ("b", "h"), ("n", "ri"), ("ri", "n")]


def suggest(word, known):
    """Words the Bible uses that differ from `word` by one usual scanner mistake."""
    lower = word.lower().replace("\u2019", "'")
    found = set()
    for old, new in SWAPS:
        start = 0
        while True:
            index = lower.find(old, start)
            if index < 0:
                break
            candidate = lower[:index] + new + lower[index + len(old):]
            if candidate in known:
                found.add(candidate)
            start = index + 1
    return sorted(found)


def main():
    source = Path(sys.argv[1])
    only = sys.argv[2] if len(sys.argv) > 2 else None
    known = vocabulary()
    for key, (name, parse) in BOOKS.items():
        if only and key != only:
            continue
        chapters = parse(source / name)
        found = Counter()
        where = {}
        for chapter, verses in chapters.items():
            for label, text, _ in verses:
                for match in re.finditer(r"[A-Za-z][A-Za-z'’\-]*", text):
                    word = match[0].strip("'-’")
                    low = word.lower().replace("’", "'")
                    if re.search(r"e(?:th|st)$", low) and (low[:-3] in known or low[:-2] in known or low[:-4] + "y" in known or low[:-4] in known):
                        continue  # followeth, lovest: a form the Bible's own words explain
                    if low not in known and word:
                        found[word] += 1
                        where.setdefault(word, (chapter, label, text[max(0, match.start() - 30):match.end() + 30]))
        print(f"== {key}: {len(chapters)} chapters, {sum(len(v) for v in chapters.values())} verses, {len(found)} unfamiliar words")
        for word, count in sorted(found.items(), key=lambda item: (-item[1], item[0])):
            chapter, label, context = where[word]
            hint = suggest(word, known)
            print(f"{count:3} {word:22} {chapter}:{label} {'-> ' + '/'.join(hint) if hint else ''}  ...{context.replace(chr(10), ' ')}...")


if __name__ == "__main__":
    main()
