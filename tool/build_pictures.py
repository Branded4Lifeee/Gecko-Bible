"""Makes the story book pictures and the art that sits beside the scripture.

    python3 tool/build_pictures.py --text en_obs.zip --pictures obs-images-2160px.zip \
        --engravings pg8710-h.zip --out build/pictures [--assets]

The sources and their checksums are in notes/SOURCES.lock.md. The packs and
their lists in --out are what the "pictures-1" release holds, and the app
downloads from it. --assets also rewrites what ships inside the app: the words
of the stories, a small picture for each story and engraving, the story book
covers and the large pictures at the head of some pages. Needs Pillow.

Story words are copied exactly as published, which is what their license asks
of anyone who keeps the publisher's name on them.
"""

import argparse
import hashlib
import io
import json
import re
import zipfile
from pathlib import Path

from PIL import Image, ImageOps

root = Path(__file__).resolve().parent.parent

# The fifty story files, in order. The words must be exactly the published ones
# this was checked against; the zip around them may be made afresh each time.
WORDS_SHA256 = "196765c9ed7ad6963fe2dfe4b1bf4519d3797ba40c687e923dc204feb856ebd5"

# Which picture of each story makes its cover, counting from 1: chosen by hand,
# since a story's first picture is sometimes its most frightening.
COVERS = (
    8, 9, 13, 8, 5, 3, 10, 1, 12, 10,
    4, 8, 10, 1, 12, 5, 2, 2, 3, 13,
    2, 7, 5, 8, 1, 3, 8, 1, 1, 8,
    3, 11, 2, 2, 8, 2, 10, 6, 9, 6,
    8, 11, 12, 3, 9, 7, 2, 14, 17, 16,
)

# The cover of each story book: a story and which of its pictures, from 1.
BOOKS = (("01", 3), ("09", 12), ("18", 2), ("23", 5), ("30", 7), ("41", 8), ("43", 3))

# Engravings that ship large inside the app, as they head its pages.
# lib/art/art_content.dart holds the same numbers.
HEROES = (6, 15, 31, 36, 38, 44, 46, 52, 57, 58, 59, 61, 63, 64, 68, 69, 75, 78, 82, 84, 88, 91, 92, 93)

# Gustave Doré's engravings, in the order of Project Gutenberg 8710, with the
# passage each one pictures.
ENGRAVINGS = (
    ("The creation of Eve", "Genesis 2:18-24"),
    ("Sent out of the garden", "Genesis 3:22-24"),
    ("The murder of Abel", "Genesis 4:1-16"),
    ("The flood", "Genesis 7:11-24"),
    ("Noah’s curse", "Genesis 9:18-27"),
    ("The tower of Babel", "Genesis 11:1-9"),
    ("Abraham and the three visitors", "Genesis 18:1-8"),
    ("The destruction of Sodom", "Genesis 19:15-28"),
    ("Hagar sent away", "Genesis 21:9-14"),
    ("Hagar in the wilderness", "Genesis 21:15-19"),
    ("Abraham is tested", "Genesis 22:1-14"),
    ("The burial of Sarah", "Genesis 23:1-20"),
    ("Eliezer and Rebekah", "Genesis 24:10-28"),
    ("Isaac blesses Jacob", "Genesis 27:18-29"),
    ("Jacob keeps Laban’s flocks", "Genesis 29:9-30"),
    ("Joseph sold by his brothers", "Genesis 37:23-28"),
    ("Joseph explains Pharaoh’s dream", "Genesis 41:14-36"),
    ("Joseph makes himself known", "Genesis 45:1-15"),
    ("Moses in the reeds", "Exodus 2:1-10"),
    ("The battle for Gibeon", "Joshua 10:5-14"),
    ("Jael and Sisera", "Judges 4:17-22"),
    ("Deborah’s song", "Judges 5:1-5"),
    ("Jephthah met by his daughter", "Judges 11:29-34"),
    ("Jephthah’s daughter and her friends", "Judges 11:35-40"),
    ("Samson and the lion", "Judges 14:5-6"),
    ("Samson and Delilah", "Judges 16:4-20"),
    ("The death of Samson", "Judges 16:23-31"),
    ("Naomi and her daughters-in-law", "Ruth 1:6-18"),
    ("Ruth and Boaz", "Ruth 2:1-13"),
    ("The ark comes back", "1 Samuel 6:10-15"),
    ("Saul and David", "1 Samuel 18:6-11"),
    ("David spares Saul", "1 Samuel 24:1-12"),
    ("The death of Saul", "1 Samuel 31:1-6"),
    ("The death of Absalom", "2 Samuel 18:9-15"),
    ("David mourns Absalom", "2 Samuel 18:31-33"),
    ("Solomon", "1 Kings 4:29-34"),
    ("Solomon’s judgment", "1 Kings 3:16-28"),
    ("Cedars for the temple", "1 Kings 5:6-10"),
    ("The prophet and the lion", "1 Kings 13:23-28"),
    ("Fire on Ahaziah’s soldiers", "2 Kings 1:9-12"),
    ("Elijah taken up", "2 Kings 2:9-12"),
    ("The death of Jezebel", "2 Kings 9:30-37"),
    ("Esther exposes Haman", "Esther 7:1-7"),
    ("Isaiah", "Isaiah 6:1-8"),
    ("Sennacherib’s army destroyed", "2 Kings 19:35-37"),
    ("Baruch", "Jeremiah 36:1-8"),
    ("Ezekiel speaks", "Ezekiel 2:1-7"),
    ("The valley of dry bones", "Ezekiel 37:1-14"),
    ("Daniel", "Daniel 6:1-4"),
    ("The fiery furnace", "Daniel 3:19-27"),
    ("Belshazzar’s feast", "Daniel 5:1-9"),
    ("Daniel in the lions’ den", "Daniel 6:16-23"),
    ("Amos", "Amos 1:1"),
    ("Jonah preaches to Nineveh", "Jonah 3:1-10"),
    ("Daniel and the priests of Bel", "Daniel (Greek) 14:1-22"),
    ("Heliodorus driven from the temple", "2 Maccabees 3:23-29"),
    ("The birth of Jesus", "Luke 2:1-20"),
    ("The star in the east", "Matthew 2:1-11"),
    ("The escape to Egypt", "Matthew 2:13-15"),
    ("The killing of the children", "Matthew 2:16-18"),
    ("Jesus among the teachers", "Luke 2:41-52"),
    ("Jesus heals the sick", "Matthew 4:23-25"),
    ("The Sermon on the Mount", "Matthew 5:1-12"),
    ("Jesus calms the storm", "Matthew 8:23-27"),
    ("The man who could not speak", "Matthew 9:32-34"),
    ("Jesus in the synagogue", "Matthew 13:53-58"),
    ("Picking grain on the Sabbath", "Mark 2:23-28"),
    ("Jesus walks on the water", "Matthew 14:22-33"),
    ("The entry into Jerusalem", "Matthew 21:1-11"),
    ("The coin for Caesar", "Mark 12:13-17"),
    ("The widow’s offering", "Mark 12:41-44"),
    ("Jairus’s daughter raised", "Mark 5:35-43"),
    ("The good Samaritan", "Luke 10:30-35"),
    ("The Samaritan at the inn", "Luke 10:33-35"),
    ("The son who came home", "Luke 15:11-24"),
    ("Lazarus and the rich man", "Luke 16:19-31"),
    ("The Pharisee and the tax collector", "Luke 18:9-14"),
    ("The woman at the well", "John 4:5-26"),
    ("The woman accused", "John 8:3-11"),
    ("Lazarus raised", "John 11:38-44"),
    ("Mary Magdalene", "Luke 8:1-3"),
    ("The last supper", "Matthew 26:17-30"),
    ("Anguish in the garden", "Luke 22:39-46"),
    ("Jesus prays in Gethsemane", "Matthew 26:36-46"),
    ("The betrayal", "Mark 14:43-50"),
    ("Jesus falls under the cross", "John 19:16-18"),
    ("The flogging", "Matthew 27:26"),
    ("The crucifixion", "Luke 23:33-38"),
    ("The death of Jesus", "Matthew 27:45-56"),
    ("The burial of Jesus", "Matthew 27:57-61"),
    ("The angel at the tomb", "Matthew 28:1-8"),
    ("The road to Emmaus", "Luke 24:13-32"),
    ("Jesus is taken up", "Luke 24:50-53"),
    ("The stoning of Stephen", "Acts 7:54-60"),
    ("Saul on the Damascus road", "Acts 9:1-9"),
    ("Peter freed from prison", "Acts 12:5-11"),
    ("Paul at Ephesus", "Acts 19:17-20"),
    ("Paul seized in Jerusalem", "Acts 21:27-36"),
    ("The shipwreck", "Acts 27:39-44"),
    ("Death on the pale horse", "Revelation 6:7-8"),
)


def webp(picture, quality):
    out = io.BytesIO()
    picture.save(out, "WEBP", quality=quality, method=6)
    return out.getvalue()


def fitted(picture, wide):
    if picture.width <= wide:
        return picture
    return picture.resize((wide, round(picture.height * wide / picture.width)), Image.LANCZOS)


def stories(text):
    """The words of the 50 stories, exactly as published."""
    with zipfile.ZipFile(text) as source:
        files = [source.read(f"en_obs/content/{number:02d}.md") for number in range(1, 51)]
        if hashlib.sha256(b"".join(files)).hexdigest() != WORDS_SHA256:
            raise SystemExit("these are not the story files this was checked against")
        found = []
        for number, content in enumerate(files, 1):
            lines = content.decode("utf-8")
            title = re.search(r"^# \d+\. (.*)$", lines, re.M)[1].strip()
            told_from = re.search(r"^_(.*)_\s*$", lines, re.M)[1].strip()
            body = lines.split("\n", 1)[1]
            body = body[: body.rindex("_" + told_from)]
            parts = re.split(r"!\[OBS Image\]\([^)]*/(obs-en-\d\d-\d\d)\.jpg\)", body)
            if parts[0].strip():
                raise SystemExit(f"story {number}: words before the first picture")
            frames = [(name, " ".join(words.split())) for name, words in zip(parts[1::2], parts[2::2])]
            if not frames or any(not words for _, words in frames):
                raise SystemExit(f"story {number}: a picture has no words")
            found.append({"id": f"{number:02d}", "title": title, "from": told_from, "frames": frames})
    return found


class Pack:
    def __init__(self, folder, name):
        self.folder, self.name = folder, name
        self.bytes = bytearray()
        self.items = {}

    def add(self, key, parts):
        whole = b"".join(parts)
        self.items[key] = {
            "at": len(self.bytes),
            "parts": [len(part) for part in parts],
            "sha256": hashlib.sha256(whole).hexdigest(),
        }
        self.bytes += whole

    def write(self):
        (self.folder / f"{self.name}.pack").write_bytes(self.bytes)
        listing = {"v": 1, "asset": f"{self.name}.pack", "items": self.items}
        (self.folder / f"{self.name}.json").write_text(json.dumps(listing, separators=(",", ":")))
        print(f"{self.name}.pack {len(self.bytes) / 1e6:.1f} MB, {len(self.items)} items")


def main():
    options = argparse.ArgumentParser()
    options.add_argument("--text", required=True)
    options.add_argument("--pictures", required=True)
    options.add_argument("--engravings", required=True)
    options.add_argument("--out", required=True)
    options.add_argument("--assets", action="store_true")
    args = options.parse_args()

    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    small = root / "assets/stories"
    thumbs = root / "assets/art/thumb"
    heroes = root / "assets/art/hero"
    if args.assets:
        for folder in (small, thumbs, heroes):
            folder.mkdir(parents=True, exist_ok=True)
            for old in folder.glob("*.webp"):
                old.unlink()

    told = stories(args.text)
    pages = Pack(out, "stories")
    with zipfile.ZipFile(args.pictures) as source:
        for story in told:
            parts = []
            for index, (name, _) in enumerate(story["frames"], 1):
                picture = Image.open(io.BytesIO(source.read(f"2160px/{name}.jpg"))).convert("RGB")
                parts.append(webp(fitted(picture, 1080), 70))
                if not args.assets:
                    continue
                if index == COVERS[int(story["id"]) - 1]:
                    (small / f"story-{story['id']}.webp").write_bytes(webp(fitted(picture, 400), 68))
                if (story["id"], index) in BOOKS:
                    number = BOOKS.index((story["id"], index)) + 1
                    (small / f"book-{number}.webp").write_bytes(webp(fitted(picture, 800), 66))
            pages.add(story["id"], parts)
    pages.write()

    art = Pack(out, "art")
    with zipfile.ZipFile(args.engravings) as source:
        for number, _ in enumerate(ENGRAVINGS, 1):
            picture = Image.open(io.BytesIO(source.read(f"images/{number:03d}.jpg"))).convert("L")
            # The scans are washed out; stretch them back to black and white.
            picture = ImageOps.autocontrast(picture, cutoff=0.5)
            art.add(f"{number:03d}", [webp(picture, 78)])
            if args.assets:
                (thumbs / f"{number:03d}.webp").write_bytes(webp(fitted(picture, 240), 62))
                if number in HEROES:
                    (heroes / f"{number:03d}.webp").write_bytes(webp(fitted(picture, 720), 46))
    art.write()

    if args.assets:
        words = {
            "stories": [
                {"id": s["id"], "title": s["title"], "from": s["from"], "frames": [w for _, w in s["frames"]]}
                for s in told
            ],
        }
        (root / "assets/stories.json").write_text(json.dumps(words, ensure_ascii=False, separators=(",", ":")) + "\n")
        size = sum(f.stat().st_size for folder in (small, thumbs, heroes) for f in folder.iterdir())
        print(f"assets: stories.json {(root / 'assets/stories.json').stat().st_size / 1e3:.0f} KB, pictures {size / 1e6:.2f} MB")


if __name__ == "__main__":
    main()
