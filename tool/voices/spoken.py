"""How a verse is said: for the speech engine, and for matching letters to sound."""

import re
import unicodedata

# Editors' marks that are read past.
_MARKS = "[]⌜⌝〚〛<>‹›⟨⟩†*^~_`\\"
_LIGATURES = {"æ": "ae", "Æ": "Ae", "œ": "oe", "Œ": "Oe"}

_ONES = ("zero one two three four five six seven eight nine ten eleven twelve "
         "thirteen fourteen fifteen sixteen seventeen eighteen nineteen").split()
_TENS = "x x twenty thirty forty fifty sixty seventy eighty ninety".split()
_NUMBER = re.compile(r"\d+(?:,\d{3})*(?:st|nd|rd|th)?")


def number_words(value):
    if value < 20:
        return _ONES[value]
    if value < 100:
        rest = value % 10
        return _TENS[value // 10] + (f" {_ONES[rest]}" if rest else "")
    for size, name in ((1_000_000, "million"), (1000, "thousand"), (100, "hundred")):
        if value >= size:
            rest = value % size
            return f"{number_words(value // size)} {name}" + (f" {number_words(rest)}" if rest else "")
    return ""


def for_speech(text):
    """The words to hand the speech engine."""
    text = "".join(_LIGATURES.get(c, c) for c in text)
    text = "".join(" " if c in _MARKS else c for c in text)
    text = text.replace("&", " and ").replace("/", " ")
    text = re.sub(r"(?:\.\s*){3,}|…", ", ", text)
    text = " ".join(text.split())
    # Nothing but stops and brackets is left of a verse that is all gap.
    return text if any(c.isalnum() for c in text) else ""


def _letters(char):
    """The capital letters one character is matched as."""
    if char in "'’":
        return "'"
    plain = _LIGATURES.get(char, char)
    plain = unicodedata.normalize("NFKD", plain)
    return "".join(c for c in plain.upper() if "A" <= c <= "Z")


def for_matching(text):
    """Words as lists of (letter, index of the character in [text] it stands for).

    Indexes count code points, as the app counts them with Dart's runes.
    """
    words, word = [], []

    def end():
        nonlocal word
        if any(letter != "'" for letter, _ in word):
            words.append(word)
        word = []

    i = 0
    while i < len(text):
        number = _NUMBER.match(text, i)
        if number:
            end()
            digits = number[0].rstrip("stndrh").replace(",", "")
            spoken = number_words(int(digits)).split()
            for n, part in enumerate(spoken):
                # The letters are spread over the figures they are read from.
                start = i + n * len(number[0]) // len(spoken)
                words.append([(c.upper(), start) for c in part])
            i = number.end()
            continue
        letters = _letters(text[i])
        if letters:
            word.extend((c, i) for c in letters)
        elif text[i] not in _MARKS:
            end()
        i += 1
    end()
    return words
