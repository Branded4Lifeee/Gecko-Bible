"""When each book was probably written, as "CODE|date" lines.

These are rounded scholarly estimates written for this app. They have not been
checked entry by entry against a cited reference, and religious traditions often
date books much earlier. They give the date of writing, not of the events told.
See docs/DATES.md.
"""

import re

_DATE_TEXT = """
GEN|Compiled about 950–450 BC from older traditions
EXO|Compiled about 950–450 BC from older traditions
LEV|About 700–400 BC
NUM|Compiled about 950–400 BC
DEU|Core about 7th century BC; completed later
JOS|About 640–500 BC
JDG|About 700–500 BC, with older poetry
RUT|About 500–350 BC; some date it earlier
1SA|About 630–540 BC, from older sources
2SA|About 630–540 BC, from older sources
1KI|About 600–540 BC
2KI|About 600–540 BC
1CH|About 400–300 BC
2CH|About 400–300 BC
EZR|About 400–300 BC
NEH|About 400–300 BC
EST|About 400–200 BC
JOB|About 600–300 BC
PSA|Collected over centuries, about 1000–200 BC
PRO|Collected about 900–300 BC
ECC|About 300–200 BC
SNG|Uncertain; often about 400–200 BC
ISA|About 740–450 BC, in stages
JER|About 625–500 BC
LAM|Soon after 586 BC
EZK|About 590–570 BC
DAN|About 165 BC; traditionally 6th century BC
HOS|About 750–720 BC
JOL|Uncertain; often about 500–350 BC
AMO|About 760–750 BC
OBA|Uncertain; often after 586 BC
JON|About 500–300 BC
MIC|About 735–700 BC, with later additions
NAM|About 660–612 BC
HAB|About 610–600 BC
ZEP|About 640–620 BC
HAG|520 BC
ZEC|About 520–518 BC; later chapters afterwards
MAL|About 480–430 BC
MAT|About AD 70–100
MRK|About AD 65–75
LUK|About AD 75–100
JHN|About AD 90–110
ACT|About AD 75–100
ROM|About AD 57
1CO|About AD 54–55
2CO|About AD 55–56
GAL|About AD 48–55
EPH|About AD 60–95; authorship debated
PHP|About AD 54–62
COL|About AD 60–90; authorship debated
1TH|About AD 50
2TH|About AD 50–100; authorship debated
1TI|About AD 62–120; authorship debated
2TI|About AD 62–120; authorship debated
TIT|About AD 62–120; authorship debated
PHM|About AD 54–62
HEB|About AD 60–95
JAS|About AD 45–100
1PE|About AD 62–100
2PE|About AD 60–130; authorship debated
1JN|About AD 90–110
2JN|About AD 90–110
3JN|About AD 90–110
JUD|About AD 60–100
REV|About AD 95
TOB|About 225–175 BC
JDT|About 150–100 BC
ESG|Additions about 2nd–1st century BC
WIS|About 100 BC–AD 40
SIR|About 190–175 BC
BAR|About 200–60 BC
DAG|Additions about 2nd–1st century BC
MAN|About 200 BC–AD 50
1MA|About 100 BC
2MA|About 124–63 BC
1ES|About 200–100 BC
2ES|Core about AD 100; additions about 3rd century
1EN|Written in parts, about 300 BC–AD 50
JUB|About 160–100 BC
3MA|About 100 BC–AD 50
4MA|About AD 20–130
PS2|Before the 1st century AD; exact date unknown
1CLEM|About AD 96
2CLEM|About AD 100–160
IGEPH|About AD 107–117
IGMAG|About AD 107–117
IGTRL|About AD 107–117
IGROM|About AD 107–117
IGPHL|About AD 107–117
IGSMY|About AD 107–117
IGPOL|About AD 107–117
POLYC|About AD 110–140
MPOL|About AD 155–170
DIDAC|About AD 70–120
BARN|About AD 70–135
HERM|About AD 90–150
DIOGN|About AD 130–200
GTHOM|About AD 60–180; strongly debated
GMARY|About AD 100–180
GPHIL|About AD 180–300
GTRU|About AD 140–180
GJUD|About AD 140–180
SJAS|About AD 100–200
STRAN|About AD 200–300
GPET|About AD 100–190
EGER2|About AD 100–150
P5575|Papyrus copy about 2nd century AD
SMARK|Disputed; known only from a letter reported in 1958
PROTJ|About AD 145–200
PSMAT|About AD 600–700
NATMA|About AD 800–1000
JOSEP|About AD 400–700
INFTA|Earliest form about AD 150–200
INFTB|Later form; date uncertain
INFTL|Later Latin form, about AD 400–600 or after
ARABI|About AD 500–700 or later
DORMJ|About AD 400–600
PASSM|About AD 400–700
APILA|About AD 320–450
APILB|Later than the first Greek form
DESCG|About AD 400–600
APILL|About AD 400–600
DESCL|About AD 400–600
LPILA|About AD 200–500
RPILA|Late antique or medieval; date uncertain
RPILB|Late antique or medieval; date uncertain
GUPIL|Late antique or medieval; date uncertain
DPILA|Medieval
NJOSA|Medieval; date uncertain
AVENG|About AD 700–900
APEPA|About AD 450–600
ATHEC|About AD 150–190
ABARN|About AD 450–500
APHIL|About AD 350–450
AANDR|About AD 400–600
AANMA|About AD 350–600
APEAN|About AD 400–600 or later
AMATT|Late antique; date uncertain
ATHOM|About AD 200–250
CTHOM|Later than the Acts of Thomas; date uncertain
MBART|About AD 400–600
ATHAD|About AD 500–700
AJOHN|About AD 400–600
AXANT|About AD 250–600
ADDAI|About AD 400–450
TAPOS|About AD 200–400
LAOD|About AD 200–400
PSEN|About AD 300–400
ABGAR|By about AD 300
APPET|About AD 100–150
APPAU|About AD 380–420
VPAUL|Latin form of a work from about AD 380–420
TAB1|About AD 1–200
TAB2|About AD 1–200
ZOSIM|About AD 300–500, using older material
APMOS|About 100 BC–AD 200
APESD|About AD 150–850; date very uncertain
APJOH|About AD 350–800
APVIR|About AD 800–1100
APSED|About AD 150–500 or later
EPAPO|About AD 120–180
3COR|About AD 150–200
AJNPK|About AD 150–250
GHEB|About AD 100–150
GEBI|About AD 100–170
2EN|Often 1st century AD; strongly debated
PSSOL|About 70–40 BC
ODES|About AD 70–200
SIB1|Jewish core, Christian revision; about 30 BC–AD 250
SIB2|Jewish core, Christian revision; about 30 BC–AD 250
SIB3|Mostly about 160–30 BC, with later additions
SIB4|About AD 80, using older material
SIB5|About AD 70–150
SIB6|About AD 100–300
SIB7|About AD 100–300
SIB8|About AD 150–300
SIB11|About 30 BC–AD 250
SIB12|About AD 235 or later
SIB13|About AD 265
SIB14|Very late; about AD 300–700
"""
DATES = dict(line.split("|", 1) for line in _DATE_TEXT.split("\n") if line)

# Years where the wording alone does not give them; None means no usable date.
_YEARS = {
    "LAM": (-586, -540), "DAN": (-167, -164), "OBA": (-586, -450),
    "JOL": (-500, -350), "SNG": (-400, -200), "REV": (90, 100),
    "HAG": (-520, -520), "DEU": (-700, -400), "ESG": (-200, -1),
    "DAG": (-200, -1), "2ES": (90, 300), "1EN": (-300, 50),
    "PS2": (-300, 1), "P5575": (100, 200), "SMARK": None, "INFTB": None,
    "INFTL": (400, 600), "APILB": None, "RPILA": None, "RPILB": None,
    "GUPIL": None, "DPILA": None, "NJOSA": None, "AMATT": None,
    "CTHOM": None, "ABGAR": (200, 300), "VPAUL": None, "2EN": None,
    "SIB4": (75, 85), "SIB3": (-160, -30), "SIB13": (260, 270),
    "SIB12": (235, 300), "NATMA": (800, 1000),
}


def years(code):
    """(first, last) year of writing, BC negative, or (None, None)."""
    if code in _YEARS:
        return _YEARS[code] or (None, None)
    found = re.search(r"(AD )?(\d+)(?: (BC))?(?:\u2013(AD )?(\d+)(?: (BC))?)?",
                      DATES[code])
    if not found:
        raise ValueError(f"no years for {code}: {DATES[code]}")
    ad, first, bc, ad_last, last, bc_last = found.groups()
    if last is None:
        value = -int(first) if bc else int(first)
        return value, value
    # "950-450 BC" puts the era after the second year; it covers both.
    before = bool(bc) or (bool(bc_last) and not ad)
    return (-int(first) if before else int(first),
            -int(last) if bc_last else int(last))
