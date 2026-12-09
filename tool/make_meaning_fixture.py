#!/usr/bin/env python3
"""Write test/fixtures/meaning.json: how the original word splitter and the
search over assets/meaning.bin answer for some phrases, which test/meaning_test.dart
holds the Dart code to.

Usage: python3 tool/make_meaning_fixture.py SOURCES_DIR
"""

import json
import struct
import sys
from pathlib import Path

import numpy as np
from tokenizers import Tokenizer

ROOT = Path(__file__).resolve().parent.parent

PHRASES = [
    "I am afraid about tomorrow",
    "Don’t be afraid — it is I.",
    "café naïve résumé",
    "LORD God Almighty",
    "  spaces   and\ttabs\nand lines ",
    "price is $5.99 (approx.)",
    "state-of-the-art, well-known; semi-colon:colon",
    "“quoted” ‘single’ and «guillemets»",
    "a_b c#d e@f g%h",
    "1 John 3:16",
    "psalm 23",
    "supercalifragilisticexpialidocious",
    "Nebuchadnezzar and Melchizedek",
    "שלום and peace",
    "ΛΟΓΟΣ logos",
    "\U0001F600 hello",
    "",
    "!!!",
    "x" * 120,
    "ordinary words only",
    "forgiveness",
    "Āēīōū macrons",
    "á combining accent",
    "tab nbsp and zero​width",
    "end.",
]

QUERIES = [
    "I am afraid about tomorrow",
    "forgiving someone who hurt me",
    "being tired and exhausted",
    "how to pray",
    "marriage and love between husband and wife",
    "money and greed",
    "asdfgh qwerty zxcv",
]


def main(sources):
    tokenizer = Tokenizer.from_file(str(Path(sources) / "potion" / "tokenizer.json"))
    unknown = tokenizer.get_vocab()["[UNK]"]
    tokens = [
        [text, [i for i in tokenizer.encode(text, add_special_tokens=False).ids if i != unknown]]
        for text in PHRASES
    ]

    data = (ROOT / "assets" / "meaning.bin").read_bytes()
    version, dims, ntok, nverse, vocab_bytes = struct.unpack_from("<IIIII", data, 4)
    (scale,) = struct.unpack_from("<f", data, 24)
    at = 28 + vocab_bytes
    pieces = np.frombuffer(data, np.int8, ntok * dims, at).reshape(ntok, dims).astype(np.float64)
    at += ntok * dims
    places = [struct.unpack_from("<BHH", data, at + 5 * i) for i in range(nverse)]
    at += 5 * nverse
    vectors = np.frombuffer(data, np.int8, nverse * dims, at).reshape(nverse, dims).astype(np.int64)

    answers = []
    for query in QUERIES:
        ids = [i for i in tokenizer.encode(query, add_special_tokens=False).ids if i != unknown]
        total = pieces[ids].sum(0)
        unit = total / np.linalg.norm(total)
        weight = 127 / np.abs(unit).max()
        phrase = np.round(unit * weight).astype(np.int64)
        score = (vectors @ phrase) / (scale * weight)
        order = np.argsort(-score)[:10]
        answers.append(
            {
                "query": query,
                "best": [
                    [int(places[i][0]), int(places[i][1]), int(places[i][2]), round(float(score[i]), 3)]
                    for i in order
                    if score[i] >= 0.45
                ],
            }
        )
    out = ROOT / "test" / "fixtures" / "meaning.json"
    out.write_text(json.dumps({"tokens": tokens, "answers": answers}, ensure_ascii=False, indent=1))
    print(out)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
