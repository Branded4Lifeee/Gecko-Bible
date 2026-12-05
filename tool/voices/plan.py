"""Splits the making of the voices into jobs of a few hours each.

    python plan.py <all|people|computer|voice,voice> >> "$GITHUB_OUTPUT"

Writes `matrix` (the jobs) and `voices` (to list afterwards).
"""

import json
import sys

import book_text
import catalog

# Letters of text to a job. Speaking is far slower than matching: runners have
# spoken and timed 22 to 27 letters a second, and matched about 90 of a
# recording, so a job takes three to four of the six hours allowed.
SPOKEN_PER_JOB = 300_000
RECORDED_PER_JOB = 1_000_000


def books_for(voice, books):
    recorded = [code for code, _ in catalog.RECORDED]
    if voice in catalog.PEOPLE:
        return recorded
    if voice == "am_michael":
        # Only where there is no recording of a person.
        return [code for code in books if code not in recorded]
    return list(books)


def shards(codes, books, limit):
    shard, size = [], 0
    for code in codes:
        letters = sum(len(v.text) for verses in books[code].chapters.values() for v in verses)
        if shard and size + letters > limit:
            yield shard
            shard, size = [], 0
        shard.append(code)
        size += letters
    if shard:
        yield shard


def main(chosen):
    books = book_text.load()
    groups = {"all": [*catalog.PEOPLE, *catalog.COMPUTER], "people": list(catalog.PEOPLE),
              "computer": list(catalog.COMPUTER)}
    voices = groups.get(chosen, chosen.split(","))
    jobs = []
    for voice in voices:
        limit = RECORDED_PER_JOB if voice in catalog.PEOPLE else SPOKEN_PER_JOB
        for n, shard in enumerate(shards(books_for(voice, books), books, limit), 1):
            jobs.append({"voice": voice, "release": f"audio-{voice}", "part": n, "books": ",".join(shard)})
    if len(jobs) > 256:
        sys.exit(f"{len(jobs)} jobs is more than GitHub allows")
    print("matrix=" + json.dumps({"include": jobs}, separators=(",", ":")))
    print("voices=" + json.dumps({"include": [{"voice": v, "release": f"audio-{v}"} for v in voices]},
                                 separators=(",", ":")))


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "all")
