"""The file a book's chapters travel in, and the list of what is where in it.

A pack is each chapter's sound (none for the recordings the app fetches from
their own home) followed by that chapter's timings, gzipped. The app fetches a
chapter as one range of bytes.
"""

import gzip
import hashlib
import json


def times_blob(verses):
    data = json.dumps({"v": 1, "verses": verses}, separators=(",", ":"))
    return gzip.compress(data.encode(), mtime=0)


def write(folder, code, chapters):
    """[chapters] is {number: (sound bytes, timed verses)}.

    Writes <code>.pack and <code>.json, and returns their paths.
    """
    entries, offset = {}, 0
    path = folder / f"{code}.pack"
    with path.open("wb") as out:
        for number in sorted(chapters):
            sound, verses = chapters[number]
            times = times_blob(verses)
            blob = sound + times
            out.write(blob)
            entries[str(number)] = [offset, len(sound), len(times), hashlib.sha256(blob).hexdigest()]
            offset += len(blob)
    listing = folder / f"{code}.json"
    listing.write_text(json.dumps({"asset": path.name, "size": offset, "chapters": entries},
                                  separators=(",", ":")))
    return path, listing


def index(voice, listings):
    """The whole voice's list, from {code: the text of <code>.json}."""
    return json.dumps(
        {"v": 1, "voice": voice, "books": {code: json.loads(text) for code, text in sorted(listings.items())}},
        separators=(",", ":"))
