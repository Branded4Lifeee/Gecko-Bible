"""A short listen to each voice that could be offered, and a check of the timings.

    python sample.py out
"""

import json
import sys
import tempfile
import time
from pathlib import Path

import torch

import book_text
import catalog
import pack
from make import encode, make_book, recorded_chapter, title
from spoken import for_speech
from synth import RATE, silence, speak

FEMALE = ["af_heart", "af_bella", "bf_emma", "af_nicole", "af_sarah"]
MALE = ["am_michael", "am_fenrir", "bm_george"]
PASSAGES = [("JHN", 3, 16, 17), ("1EN", 1, 1, 2)]


def main(out):
    out.mkdir(parents=True, exist_ok=True)
    books = book_text.load()

    for voice in FEMALE + MALE:
        began, parts = time.time(), []
        for code, chapter, first, last in PASSAGES:
            book = books[code]
            parts += [speak(for_speech(title(book, chapter)), voice), silence(0.5)]
            for verse in book.chapters[chapter]:
                if first <= verse.ord + 1 <= last:
                    parts += [speak(for_speech(verse.text), voice), silence(0.35)]
            parts.append(silence(0.6))
        wave = torch.cat(parts)
        encode(wave, out / f"{voice}.mp3", ("-c:a", "libmp3lame", "-b:a", "64k"))
        print(f"{voice}: {len(wave) / RATE:.0f}s of sound in {time.time() - began:.0f}s", flush=True)

    # Whole chapters made as the app will receive them.
    for voice in ("af_heart", "hays"):
        for code, chapter in (("JHN", 3), ("PSA", 23)):
            folder = out / voice
            folder.mkdir(exist_ok=True)
            if voice in catalog.PEOPLE:
                with tempfile.TemporaryDirectory() as temp:
                    began = time.time()
                    timed, sureness, seconds = recorded_chapter(books[code], chapter, voice, temp)
                    print(f"{voice} {code} {chapter}: {seconds:.0f}s matched in {time.time() - began:.0f}s, "
                          f"{len(timed)} verses, sureness {sum(sureness) / len(sureness):.2f}")
                (folder / f"{code}-{chapter}.times.json").write_text(json.dumps({"v": 1, "verses": timed}))
                print("  verse starts:", " ".join(f"{v['s'] / 100:.1f}" for v in timed))
            else:
                made = make_book(books[code], voice, [chapter])
                sound, timed = made[chapter]
                (folder / f"{code}-{chapter}.ogg").write_bytes(sound)
                (folder / f"{code}-{chapter}.times.json").write_text(json.dumps({"v": 1, "verses": timed}))
                pack.write(folder, code, made)


if __name__ == "__main__":
    main(Path(sys.argv[1]))
