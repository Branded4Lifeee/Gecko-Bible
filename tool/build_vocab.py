"""Builds assets/vocab.json.gz: the Greek and Hebrew alphabets, with an
example word for each letter, and the commonest nouns, verbs and adjectives
of each language to practice.

Everything is checked against the app's own text: each example word and each
practice word must be in the lexicon, and the counts come from the word
table. Run: python3 tool/build_vocab.py
"""

import collections
import gzip
import json
import os
import re
import sqlite3
import sys
import tempfile
import unicodedata

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PER_LANGUAGE = 120
FORBIDDEN = re.compile(r"\b(kids?|adults?|children|claude|anthropic)\b", re.I)

# Plain glosses where the lexicon's own would be confusing, thin or too like
# another word's.
GLOSS = {
    "G1096": "to become, to happen",
    "G1510": "to be",
    "G2036": "to say",
    "G3004G": "to say, to speak",
    "G2192": "to have",
    "G2064": "to come, to go",
    "G4160G": "to do, to make",
    "G1492H": "to see, to perceive",
    "G3195": "to be about to",
    "G3870": "to urge, to comfort",
    "G1484": "nation, Gentile",
    "G0749": "high priest",
    "G2992": "people",
    "G0444": "human being",
    "G2398": "one's own, private",
    "G5056": "end, goal",
    "G4198": "to go, to travel",
    "G5087": "to put, to place",
    "G1453": "to raise, to wake",
    "G0450": "to rise, to raise up",
    "G1080": "to father, to give birth",
    "G3860": "to hand over",
    "G4487": "word, saying",
    "G3581": "stranger, foreign",
    "G1410": "to be able",
    "G2309": "to want, to desire",
    "G4100": "to believe, to trust",
    "G2147": "to find",
    "G6063": "to know, to see",
    "G1097": "to know, to come to know",
    "G1163": "it is necessary",
    "G2570G": "good, fine",
    "G0018": "good",
    "H3068G": "the LORD (YHWH)",
    "H2896A": "good",
    "H5612H": "book, scroll",
    "H6310G": "mouth",
    "H8451": "law, instruction",
    "H2617A": "steadfast love, kindness",
    "H5315G": "soul, life",
    "H5769G": "forever, long time",
    "H7704G": "field",
    "H0776G": "land, earth",
    "H5650": "servant",
    "H3205": "to bear, to father",
    "H5221": "to strike",
    "H0120G": "man, humankind, Adam",
    "H0376G": "man, husband",
    "H0582": "man, human being",
    "H5002": "utterance, declaration",
    "H3627": "vessel, article",
    "H0802H": "woman, wife",
    "H6944G": "holiness, what is holy",
    "H8269": "prince, ruler",
    "H6965B": "to rise, to stand up",
    "H5674A": "to pass over, to cross",
    "H5927G": "to go up",
    "H3318G": "to go out",
    "H0935G": "to come, to go in",
    "H4191": "to die",
}

# Entries that are not worth a card: inflected forms of another word, little
# words that the lexicon counts as nouns, and the Aramaic "that".
LEAVE_OUT = {
    "G1511",
    "H1768",
    "H0369",
    "H5750",
    "H0310A",
    "H0996G",
    "H8432",
    "H3966",
    "H3069",
    "H7969",
    "H2568",
    "H0702",
    "H6240",
    "H6242",
}

# Greek letters: capital, small, name, sound, and a word to meet it in.
GREEK = [
    ("Α", "α", "alpha", "a as in father", "ἀγάπη"),
    ("Β", "β", "beta", "b as in boy", "βίβλος"),
    ("Γ", "γ", "gamma", "g as in go. Before γ, κ, ξ or χ it sounds like n in sing", "γῆ"),
    ("Δ", "δ", "delta", "d as in dog", "δόξα"),
    ("Ε", "ε", "epsilon", "e as in met", "ἔργον"),
    ("Ζ", "ζ", "zeta", "z as in zoo, or dz", "ζωή"),
    ("Η", "η", "eta", "a long e, like ay in day", "ἡμέρα"),
    ("Θ", "θ", "theta", "th as in thin", "θεός"),
    ("Ι", "ι", "iota", "i as in machine", "Ἰησοῦς"),
    ("Κ", "κ", "kappa", "k as in king", "κύριος"),
    ("Λ", "λ", "lambda", "l as in love", "λόγος"),
    ("Μ", "μ", "mu", "m as in man", "μήτηρ"),
    ("Ν", "ν", "nu", "n as in new", "νόμος"),
    ("Ξ", "ξ", "xi", "x as in box", "ξένος"),
    ("Ο", "ο", "omicron", "o as in off, a short o", "οἶκος"),
    ("Π", "π", "pi", "p as in pen", "πίστις"),
    ("Ρ", "ρ", "rho", "r, rolled a little", "ῥῆμα"),
    ("Σ", "σ ς", "sigma", "s as in sun. The form ς comes at the end of a word", "σοφία"),
    ("Τ", "τ", "tau", "t as in top", "τέλος"),
    ("Υ", "υ", "upsilon", "u as in French tu, or like the i in sit", "υἱός"),
    ("Φ", "φ", "phi", "ph as in phone", "φῶς"),
    ("Χ", "χ", "chi", "ch as in Scottish loch", "χάρις"),
    ("Ψ", "ψ", "psi", "ps as in lips", "ψυχή"),
    ("Ω", "ω", "omega", "a long o, as in go", "ὥρα"),
]

# Hebrew letters: the letter, its final form (if any), name, sound, and a word.
HEBREW = [
    ("א", "", "alef", "no sound of its own. It holds a vowel", "אב"),
    ("ב", "", "bet", "b as in boy, or v after a vowel", "בית"),
    ("ג", "", "gimel", "g as in go", "גדול"),
    ("ד", "", "dalet", "d as in dog", "דבר"),
    ("ה", "", "he", "h as in hat. At the end of a word it is often silent", "היכל"),
    ("ו", "", "vav", "v as in van, or the vowel o or u", "וו"),
    ("ז", "", "zayin", "z as in zoo", "זהב"),
    ("ח", "", "chet", "ch as in Scottish loch, from the throat", "חסד"),
    ("ט", "", "tet", "t as in top", "טוב"),
    ("י", "", "yod", "y as in yes, or the vowel i", "יד"),
    ("כ", "ך", "kaf", "k as in king, or ch as in loch after a vowel", "כהן"),
    ("ל", "", "lamed", "l as in love", "לב"),
    ("מ", "ם", "mem", "m as in man", "מלך"),
    ("נ", "ן", "nun", "n as in new", "נפש"),
    ("ס", "", "samekh", "s as in sun", "ספר"),
    ("ע", "", "ayin", "a sound from deep in the throat, or silent. It holds a vowel", "עם"),
    ("פ", "ף", "pe", "p as in pen, or f after a vowel", "פה"),
    ("צ", "ץ", "tsade", "ts as in cats", "צדיק"),
    ("ק", "", "qof", "k, said farther back in the mouth", "קול"),
    ("ר", "", "resh", "r, rolled a little", "רוח"),
    ("ש", "", "shin", "sh as in shine. With a dot on the left (שׂ) it is s, and it is called sin", "שלום"),
    ("ת", "", "tav", "t as in top", "תורה"),
]


def open_db():
    path = os.path.join(tempfile.mkdtemp(), "bible.db")
    with open(path, "wb") as out:
        out.write(gzip.open(os.path.join(ROOT, "assets", "bible.db.gz")).read())
    return sqlite3.connect(path)


def consonants(text):
    """Hebrew letters only: no vowel points or accents, final forms made plain."""
    plain = "".join(c for c in unicodedata.normalize("NFD", text) if "א" <= c <= "ת")
    return plain.translate(str.maketrans("ךםןףץ", "כמנפצ"))


def stripped(text):
    """Greek without accents or breathings, lowercase, final sigma made plain."""
    plain = "".join(
        c for c in unicodedata.normalize("NFD", text) if not unicodedata.combining(c)
    ).lower()
    return plain.replace("ς", "σ")


def part_of_speech(language, morph):
    if language == "G":
        return morph[:1] if morph[:2] in ("N-", "V-", "A-") else ""
    segments = morph.split("/")
    core = segments[-1]
    if core.startswith("S") and len(segments) > 1:
        core = segments[-2]
    core = core.lstrip("H")
    return core[:1]


def gloss_of(strong, text):
    if strong in GLOSS:
        return GLOSS[strong]
    return text.split(":")[0].replace("/", ", ").strip()


def tidy(language, lemma):
    """One form of the word, without the stress marks some lemmas carry."""
    lemma = lemma.split(",")[0].strip()
    if language == "H":
        lemma = "".join(c for c in lemma if not "\u0591" <= c <= "\u05af")
    return lemma


def main():
    db = open_db()
    problems = []

    counts = {
        strong: n
        for strong, n in db.execute("SELECT strong, COUNT(*) FROM word GROUP BY strong")
    }
    morphs = collections.defaultdict(collections.Counter)
    for strong, morph in db.execute("SELECT strong, morph FROM word"):
        morphs[strong][morph or ""] += 1
    lexicon = {
        strong: (lemma, translit, gloss)
        for strong, lemma, translit, gloss in db.execute(
            "SELECT strong, lemma, translit, gloss FROM lexicon"
        )
    }

    def example(language, lemma_key):
        """The lexicon entry, most used first, whose plain spelling is [lemma_key]."""
        key = stripped(lemma_key) if language == "G" else consonants(lemma_key)
        best = None
        for strong, (lemma, translit, gloss) in lexicon.items():
            if not strong.startswith(language):
                continue
            plain = stripped(lemma) if language == "G" else consonants(lemma)
            if plain == key and counts.get(strong, 0) > 0:
                if best is None or counts[strong] > counts[best]:
                    best = strong
        return best

    def letters(table, language):
        out = []
        for row in table:
            strong = example(language, row[-1])
            if strong is None:
                problems.append(f"{language}: no example found for {row[-1]!r}")
                continue
            lemma, translit, gloss = lexicon[strong]
            out.append(
                list(row[:-1])
                + [strong, tidy(language, lemma), translit, gloss_of(strong, gloss)]
            )
        return out

    greek_letters = letters(GREEK, "G")
    hebrew_letters = letters(HEBREW, "H")

    def words(language):
        picked, seen = [], set()
        ranked = sorted(
            (s for s in counts if s.startswith(language) and s in lexicon),
            key=lambda s: -counts[s],
        )
        for strong in ranked:
            pos = part_of_speech(language, morphs[strong].most_common(1)[0][0])
            if pos not in ("N", "V", "A") or strong in LEAVE_OUT:
                continue
            lemma, translit, gloss = lexicon[strong]
            lemma = tidy(language, lemma)
            text = gloss_of(strong, gloss)
            if not lemma or not text or text.startswith("[") or len(text) > 40:
                continue
            key = (lemma, text)
            if lemma in seen:
                continue
            seen.add(lemma)
            picked.append([strong, lemma, translit, text, counts[strong]])
            if len(picked) == PER_LANGUAGE:
                break
        return picked

    greek_words = words("G")
    hebrew_words = words("H")

    data = {
        "greek": {"letters": greek_letters, "words": greek_words},
        "hebrew": {"letters": hebrew_letters, "words": hebrew_words},
    }
    blob = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    for match in FORBIDDEN.finditer(blob):
        problems.append(f"forbidden word {match.group(0)!r}")
    if len(greek_letters) != 24 or len(hebrew_letters) != 22:
        problems.append("a letter is missing")
    if problems:
        print("\n".join(problems))
        sys.exit(1)
    if "--show" in sys.argv:
        for language in ("greek", "hebrew"):
            print(language)
            for row in data[language]["letters"]:
                print("  ", row)
            for row in data[language]["words"]:
                print("  ", row)
    out = os.path.join(ROOT, "assets", "vocab.json.gz")
    with open(out, "wb") as raw:
        with gzip.GzipFile(fileobj=raw, mode="wb", compresslevel=9, mtime=0) as handle:
            handle.write(blob.encode("utf-8"))
    print(
        f"{len(greek_letters)} Greek and {len(hebrew_letters)} Hebrew letters, "
        f"{len(greek_words)} Greek and {len(hebrew_words)} Hebrew words, "
        f"{os.path.getsize(out)} bytes"
    )


main()
