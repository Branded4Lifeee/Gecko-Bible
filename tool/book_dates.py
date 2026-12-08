"""When each book was probably written, as "CODE|date" lines.

These are rounded estimates. notes/DATES.md records which reference page each was
compared with, and which could not be checked. Religious traditions often date
books much earlier. The dates are of writing, not of the events told.
"""

import re

_DATE_TEXT = """
GEN|Final form after the exile, about 540–250 BC, from older material
EXO|Compiled over centuries; finished by about 250 BC
LEV|In the exile or later, about 580–250 BC
NUM|Older material; finished about 540–250 BC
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
EZR|About 400–200 BC
NEH|About 400–200 BC
EST|About 400–200 BC
JOB|About 600–300 BC
PSA|Collected over centuries, about 1000–200 BC
PRO|Very hard to date; collected over many centuries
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
PS2|About 300 BC–AD 100; exact date unknown
1CLEM|About AD 96
2CLEM|About AD 100–160
IGEPH|About AD 107–117; some date it later
IGMAG|About AD 107–117; some date it later
IGTRL|About AD 107–117; some date it later
IGROM|About AD 107–117; some date it later
IGPHL|About AD 107–117; some date it later
IGSMY|About AD 107–117; some date it later
IGPOL|About AD 107–117; some date it later
POLYC|About AD 110–140
MPOL|After AD 155, perhaps not until about 200
DIDAC|About AD 50–120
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
EGER2|Debated, about AD 50–150; the copy is about AD 200
P5575|Papyrus copy about 2nd century AD
SMARK|Disputed; known only from a letter said to be found in 1958
PROTJ|About AD 145–200
PSMAT|About AD 600–700
NATMA|About AD 870–1000
JOSEP|About AD 400–700
INFTA|Earliest form about AD 150–200
INFTB|Later form; date uncertain
INFTL|Later Latin form; date uncertain
ARABI|About AD 500–700 or later
DORMJ|About AD 400–600
PASSM|About AD 400–700
APILA|About AD 320–450
APILB|Later than the first Greek form
DESCG|About AD 400–600
APILL|About AD 400–600
DESCL|About AD 400–600
LPILA|About AD 200–500
RPILA|About AD 380–500; date uncertain
RPILB|About AD 380–500; date uncertain
GUPIL|About AD 300–500; date uncertain
DPILA|Medieval
NJOSA|After the 5th century; date unknown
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
ATHAD|About AD 600–900
AJOHN|About AD 400–600
AXANT|About AD 250–400
ADDAI|About AD 380–450
TAPOS|About AD 200–400
LAOD|About AD 200–400
PSEN|About AD 300–400
ABGAR|By about AD 300
APPET|About AD 100–150
APPAU|About AD 380–420
VPAUL|Latin form of a work from about AD 380–420
TAB1|About AD 1–200
TAB2|About AD 1–200
ZOSIM|About AD 300–600, using older material
APMOS|About 100 BC–AD 200
APESD|About AD 150–850; date very uncertain
APJOH|About AD 350–850; date uncertain
APVIR|About AD 800–1100
APSED|About AD 150–500 or later
EPAPO|About AD 120–180
3COR|About AD 150–200
AJNPK|About AD 150–250
GHEB|About AD 100–150
GEBI|About AD 100–170
2EN|Often 1st century AD; strongly debated
PSSOL|About 70–5 BC
ODES|About AD 70–200
SIB1|Jewish core, Christian revision; about 30 BC–AD 250
SIB2|Jewish core, Christian revision; about 30 BC–AD 250
SIB3|Mostly about 160–30 BC, with later additions
SIB4|About AD 80, using older material
SIB5|About AD 70–150
SIB6|About AD 100–300
SIB7|About AD 100–300
SIB8|About AD 150–300
SIB11|About 30 BC–AD 300; debated
SIB12|About AD 235 or later
SIB13|About AD 265
SIB14|Very late; about AD 300–700
APABR|About AD 70–150
2BAR|About AD 70–135
ASCIS|About AD 70–175; the Jewish and Christian parts were joined later
APETE|About AD 150–200
PISTI|About AD 200–300; debated
TREU|About 190–100 BC, with later Christian additions
TSIM|About 190–100 BC, with later Christian additions
TLEV|About 190–100 BC, with later Christian additions
TJUD|About 190–100 BC, with later Christian additions
TISS|About 190–100 BC, with later Christian additions
TZEB|About 190–100 BC, with later Christian additions
TDAN|About 190–100 BC, with later Christian additions
TNAP|About 190–100 BC, with later Christian additions
TGAD|About 190–100 BC, with later Christian additions
TASH|About 190–100 BC, with later Christian additions
TJOS|About 190–100 BC, with later Christian additions
TBEN|About 190–100 BC, with later Christian additions
ENOC3|About AD 450–850; debated
AANDJ|The lost Acts about AD 150–260; this summary about AD 590
AJ00|About AD 93–94, in Greek
AJ01|About AD 93–94, in Greek
AJ02|About AD 93–94, in Greek
AJ03|About AD 93–94, in Greek
AJ04|About AD 93–94, in Greek
AJ05|About AD 93–94, in Greek
AJ06|About AD 93–94, in Greek
AJ07|About AD 93–94, in Greek
AJ08|About AD 93–94, in Greek
AJ09|About AD 93–94, in Greek
AJ10|About AD 93–94, in Greek
AJ11|About AD 93–94, in Greek
AJ12|About AD 93–94, in Greek
AJ13|About AD 93–94, in Greek
AJ14|About AD 93–94, in Greek
AJ15|About AD 93–94, in Greek
AJ16|About AD 93–94, in Greek
AJ17|About AD 93–94, in Greek
AJ18|About AD 93–94, in Greek
AJ19|About AD 93–94, in Greek
AJ20|About AD 93–94, in Greek
BJ00|About AD 75–79; an earlier Aramaic version is lost
BJ01|About AD 75–79; an earlier Aramaic version is lost
BJ02|About AD 75–79; an earlier Aramaic version is lost
BJ03|About AD 75–79; an earlier Aramaic version is lost
BJ04|About AD 75–79; an earlier Aramaic version is lost
BJ05|About AD 75–79; an earlier Aramaic version is lost
BJ06|About AD 75–79; an earlier Aramaic version is lost
BJ07|About AD 75–79; an earlier Aramaic version is lost
AP01|About AD 94–100, after the Antiquities
AP02|About AD 94–100, after the Antiquities
VITA|About AD 94–100, added to the Antiquities
"""
DATES = dict(line.split("|", 1) for line in _DATE_TEXT.split("\n") if line)

# Years where the wording alone does not give them; None means no usable date.
_YEARS = {
    "LAM": (-586, -540), "DAN": (-167, -164), "OBA": (-586, -450),
    "JOL": (-500, -350), "SNG": (-400, -200), "REV": (90, 100),
    "HAG": (-520, -520), "DEU": (-700, -400), "ESG": (-200, -1),
    "DAG": (-200, -1), "2ES": (90, 300), "1EN": (-300, 50),
    "PS2": (-300, 100), "P5575": (100, 200), "SMARK": None, "INFTB": None,
    "INFTL": None, "APILB": None,
    "DPILA": None, "NJOSA": None, "AMATT": None,
    "CTHOM": None, "ABGAR": (200, 300), "VPAUL": None, "2EN": None,
    "SIB4": (75, 85), "SIB3": (-160, -30), "SIB13": (260, 270),
    "SIB12": (235, 300), "NATMA": (870, 1000), "EXO": (-950, -250),
    "PRO": None, "MPOL": (155, 200),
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
