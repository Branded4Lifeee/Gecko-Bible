#!/usr/bin/env python3
"""Build assets/meaning.bin: what the app needs to find verses by meaning.

Usage: python3 tool/build_meaning.py SOURCES_DIR

SOURCES_DIR holds potion/ (config.json, model.safetensors, tokenizer.json of
minishlab/potion-base-8M, MIT license). The model gives every word piece a
vector, and a sentence is the average of its pieces, so the phone only needs
a table and an average. Every verse of the bundled books is turned into one
vector here, once.

The vectors are cut from 256 numbers to DIMS by keeping the directions in which
the verses differ most, and stored as bytes. The file is read as it is.

Layout, all little-endian:
  "GMNG"  u32 version  u32 dims  u32 tokens  u32 verses  u32 vocab_bytes
  f32 scale          (stored verse values are cosine * scale)
  vocab: the word pieces, one a line, in order (vocab_bytes of UTF-8)
  token vectors: tokens * dims signed bytes
  verses: per verse u8 book, u16 chapter, u16 number
  verse vectors: verses * dims signed bytes
"""

import gzip
import json
import re
import sqlite3
import struct
import sys
import tempfile
from pathlib import Path

import numpy as np
from safetensors.numpy import load_file
from tokenizers import Tokenizer

ASSETS = Path(__file__).resolve().parent.parent / "assets"
DIMS = 128
VERSION = 1


def unpack(name, into):
    path = Path(into) / name.removesuffix(".gz")
    path.write_bytes(gzip.decompress((ASSETS / name).read_bytes()))
    return sqlite3.connect(path)


def verses():
    """Every verse as the app has it after merging the later books."""
    with tempfile.TemporaryDirectory() as folder:
        main = unpack("bible.db.gz", folder)
        later = unpack("writings.db.gz", folder)
        # The later database carries newer copies of a few of the main books.
        replaced = {row[0] for row in later.execute("SELECT DISTINCT book FROM verse")}
        query = (
            "SELECT book, chapter, ord, label, english FROM verse "
            "WHERE english <> '' ORDER BY book, chapter, ord"
        )
        rows = [row for row in main.execute(query) if row[0] not in replaced]
        rows += list(later.execute(query))
    out = []
    for book, chapter, _, label, text in sorted(rows, key=lambda r: r[:3]):
        # A psalm's title is verse 0; headings have no number.
        number = re.match(r"\d+", label)
        if not number or int(number.group()) == 0:
            continue
        out.append((book, chapter, int(number.group()), text))
    return out


def main(sources):
    folder = Path(sources) / "potion"
    config = json.loads((folder / "config.json").read_text())
    assert config["normalize"] and config["hidden_dim"] == 256
    table = load_file(str(folder / "model.safetensors"))["embeddings"].astype(np.float32)
    tokenizer = Tokenizer.from_file(str(folder / "tokenizer.json"))
    vocab = tokenizer.get_vocab()
    assert sorted(vocab.values()) == list(range(len(vocab))) == list(range(table.shape[0]))
    by_id = [token for token, _ in sorted(vocab.items(), key=lambda item: item[1])]

    rows = verses()
    print(len(rows), "verses")
    assert all(b < 256 and c < 65536 and n < 65536 for b, c, n, _ in rows)

    unknown = vocab["[UNK]"]

    def embed(texts):
        out = np.zeros((len(texts), 256), np.float32)
        for index, encoding in enumerate(
            tokenizer.encode_batch(texts, add_special_tokens=False)
        ):
            ids = [i for i in encoding.ids if i != unknown]
            if ids:
                vector = table[ids].mean(0)
                norm = np.linalg.norm(vector)
                out[index] = vector / norm if norm else vector
        return out

    vectors = embed([text for *_, text in rows])
    # The directions in which the verses differ most.
    _, _, basis = np.linalg.svd(vectors[::2], full_matrices=False)
    cut = basis[:DIMS].T.astype(np.float32)

    projected = vectors @ cut
    norms = np.linalg.norm(projected, axis=1, keepdims=True)
    projected = projected / np.maximum(norms, 1e-9)
    scale = 127.0 / float(np.abs(projected).max())
    stored = np.round(projected * scale).astype(np.int8)

    pieces = table @ cut
    tokens = np.round(pieces / float(np.abs(pieces).max()) * 127).astype(np.int8)

    vocab_text = "\n".join(by_id).encode("utf-8")
    assert "\n" not in "".join(by_id)
    out = bytearray()
    out += b"GMNG"
    out += struct.pack(
        "<IIIII", VERSION, DIMS, len(by_id), len(rows), len(vocab_text)
    )
    out += struct.pack("<f", scale)
    out += vocab_text
    out += tokens.tobytes()
    for book, chapter, number, _ in rows:
        out += struct.pack("<BHH", book, chapter, number)
    out += stored.tobytes()
    target = ASSETS / "meaning.bin"
    target.write_bytes(bytes(out))
    print(target, len(out) // 1024, "KB")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
