"""One-line introductions for the main books, and which canons include each book.

Canon letters: J Jewish (Tanakh), P Protestant, C Catholic, O Eastern Orthodox,
E Ethiopian Orthodox. Books with no letter are outside all five.
"""

from build_db import BOOKS

_INTRO_TEXT = """
GEN|Beginnings: creation, the flood and the family of Abraham.
EXO|Deliverance from Egypt, the covenant at Sinai and the tabernacle.
LEV|Laws of sacrifice, purity and holiness.
NUM|The wilderness years between Sinai and Canaan.
DEU|Moses restates the law before his death.
JOS|Israel enters and divides the land.
JDG|Cycles of oppression and rescue before the monarchy.
RUT|A Moabite widow's loyalty, and the ancestry of David.
1SA|Samuel, Saul and the rise of David.
2SA|The reign of David.
1KI|Solomon, the divided kingdom and Elijah.
2KI|Elisha and the fall of Israel and Judah.
1CH|Genealogies and David, retold with an eye to the temple.
2CH|The kings of Judah down to the exile.
EZR|The return from exile and rebuilding of the temple.
NEH|Rebuilding Jerusalem's walls and renewing the covenant.
EST|A Jewish queen averts destruction in Persia.
JOB|A poetic debate about suffering and God's justice.
PSA|Israel's hymns, laments and prayers.
PRO|Collections of wisdom sayings.
ECC|Reflections on the limits of human effort.
SNG|Love poetry.
ISA|Judgment and hope, spanning the Assyrian to Persian periods.
JER|Warnings before and during the fall of Jerusalem.
LAM|Laments over the destroyed city.
EZK|Visions and oracles from exile in Babylon.
DAN|Court tales and visions of coming kingdoms.
HOS|Israel's unfaithfulness pictured as a broken marriage.
JOL|A locust plague and the day of the Lord.
AMO|A demand for justice to the northern kingdom.
OBA|An oracle against Edom.
JON|A reluctant prophet sent to Nineveh.
MIC|Judgment on injustice and a ruler from Bethlehem.
NAM|The fall of Nineveh.
HAB|A prophet questions God about violence.
ZEP|The day of the Lord and a surviving remnant.
HAG|A call to rebuild the temple.
ZEC|Visions of restoration after exile.
MAL|Disputes with priests and people; a coming messenger.
MAT|Jesus as Messiah and teacher.
MRK|A brisk account of Jesus' ministry and death, often thought the earliest gospel.
LUK|An ordered account with attention to the poor and outsiders.
JHN|A reflective gospel centred on who Jesus is.
ACT|The spread of the church from Jerusalem to Rome.
ROM|Paul's fullest statement of his gospel.
1CO|Divisions and practical questions at Corinth.
2CO|Paul defends his ministry.
GAL|Freedom from requiring the law of gentile believers.
EPH|The unity of the church in Christ.
PHP|A warm letter written from prison.
COL|The supremacy of Christ.
1TH|Encouragement and hope; often thought Paul's earliest letter.
2TH|Questions about the day of the Lord.
1TI|Guidance on church order.
2TI|A farewell charge to Timothy.
TIT|Instructions for churches in Crete.
PHM|An appeal for the runaway Onesimus.
HEB|Christ as high priest; the author is unknown.
JAS|Practical wisdom on faith and action.
1PE|Hope for believers under pressure.
2PE|Warnings against false teachers.
1JN|Love, truth and assurance.
2JN|A short warning about deceivers.
3JN|A note about hospitality.
JUD|A warning that quotes 1 Enoch.
REV|Visions of judgment and a new creation.
TOB|A family story of faithfulness, healing and an angel guide.
JDT|A widow saves her city.
ESG|The Greek form of Esther, with additions.
WIS|Wisdom, righteousness and immortality, written in Greek.
SIR|Ben Sira's collection of wisdom, early second century BC.
BAR|Prayer and consolation in the name of Jeremiah's scribe, usually with the Letter of Jeremiah.
DAG|The Greek form of Daniel, with the Song of the Three, Susanna, and Bel and the Dragon.
MAN|A penitential prayer in the name of King Manasseh.
1MA|The Maccabean revolt told as history.
2MA|A theological account of the revolt, with martyr stories.
1ES|A Greek retelling of parts of Chronicles, Ezra and Nehemiah.
2ES|Ezra's visions, with Christian additions.
1EN|Visions in Enoch's name; quoted in Jude. Scripture in the Ethiopian church.
JUB|Genesis and Exodus retold in jubilee periods. Scripture in the Ethiopian church.
3MA|A deliverance of Egyptian Jews; not about the Maccabees.
4MA|A discourse on reason and martyrdom.
PS2|An extra psalm about David, found in Greek.
"""
INTROS = dict(line.split("|", 1) for line in _INTRO_TEXT.split("\n") if line)

_CATHOLIC = {"TOB", "JDT", "WIS", "SIR", "BAR", "1MA", "2MA", "ESG", "DAG"}
_ORTHODOX = _CATHOLIC | {"1ES", "MAN", "PS2", "3MA"}
_ETHIOPIAN = (_CATHOLIC - {"1MA", "2MA"}) | {"1ES", "2ES", "MAN", "PS2", "1EN", "JUB"}


def canons(code):
    section = next((section for c, _, section, _ in BOOKS if c == code), None)
    result = ""
    if section == "Old Testament":
        result = "JPCOE"
    elif section == "New Testament":
        result = "PCOE"
    else:
        for letter, codes in (("C", _CATHOLIC), ("O", _ORTHODOX), ("E", _ETHIOPIAN)):
            if code in codes:
                result += letter
    return result
