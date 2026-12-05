"""Makes the sound and the letter timings of one voice.

    python make.py make --voice af_heart --books JHN,1EN --out out
    python make.py make --voice hays --books JHN --out out --release audio-hays
    python make.py index --voice hays --out out --release audio-hays

With --release, finished books are uploaded to that GitHub release as they are
made, and books already there are left alone, so a stopped run can be run again.
Needs ffmpeg, espeak-ng and requirements.txt.
"""

import argparse
import subprocess
import sys
import tempfile
import time
import urllib.request
from pathlib import Path

import torch
import torchaudio

import book_text
import catalog
import pack
from align import RATE as MATCH_RATE
from align import align
from spoken import for_speech
from synth import RATE, silence, speak

_ORDINALS = {"1": "First", "2": "Second", "3": "Third", "4": "Fourth"}


def decode(path):
    """Any sound file as mono at the aligner's rate."""
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", str(path), "-f", "f32le", "-ac", "1", "-ar", str(MATCH_RATE), "pipe:1"],
        check=True, capture_output=True).stdout
    return torch.frombuffer(bytearray(raw), dtype=torch.float32)


def encode(wave, path, options=("-c:a", "libopus", "-b:a", "32k")):
    subprocess.run(
        ["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "pipe:0",
         *options, str(path)],
        check=True, input=wave.numpy().tobytes())


def fetch(url, path, tries=4):
    for attempt in range(tries):
        try:
            with urllib.request.urlopen(url, timeout=120) as response:
                path.write_bytes(response.read())
            return
        except OSError as error:
            if attempt == tries - 1:
                raise
            print(f"  again after {error}", flush=True)
            time.sleep(10 * (attempt + 1))


def title(book, chapter):
    """What is said before a chapter."""
    name = book.name
    first, _, rest = name.partition(" ")
    if first in _ORDINALS and rest:
        name = f"{_ORDINALS[first]} {rest}"
    if book.code == "PSA":
        return f"Psalm {chapter}."
    if len(book.chapters) == 1:
        return f"{name}."
    return f"{name}, chapter {chapter}."


def spoken_chapter(book, chapter, voice):
    """Reads a chapter with a computer voice: (sound at 24 kHz, timed verses, sureness)."""
    parts = [silence(0.25), speak(for_speech(title(book, chapter)), voice), silence(0.55)]
    length = sum(len(p) for p in parts)
    timed, sureness = [], []
    for verse in book.chapters[chapter]:
        words = for_speech(verse.text)
        if not words:
            continue
        if verse.heading and timed:
            parts.append(silence(0.45))
            length += len(parts[-1])
        sound = speak(words, voice)
        padded = torch.cat([silence(0.2), sound, silence(0.2)])
        matched, sure = align(torchaudio.functional.resample(padded, RATE, MATCH_RATE), [(verse.ord, verse.text)])
        shift = round((length / RATE - 0.2) * 100)
        for entry in matched:
            entry["s"] = max(0, entry["s"] + shift)
            entry["e"] = max(entry["s"], entry["e"] + shift)
        timed += matched
        sureness += sure
        parts += [sound, silence(0.35)]
        length += len(sound) + len(parts[-1])
    return torch.cat(parts), timed, sureness


def recorded_chapter(book, chapter, voice, folder):
    """Times a person's recording: (timed verses, sureness, seconds)."""
    path = Path(folder) / "chapter.mp3"
    fetch(catalog.recording_url(voice, book.code, chapter), path)
    wave = decode(path)
    verses = [(v.ord, v.text) for v in book.chapters[chapter] if v.text.strip()]
    timed, sureness = align(wave, verses)
    return timed, sureness, len(wave) / MATCH_RATE


def make_book(book, voice, chapters=None):
    """{chapter: (sound bytes, timed verses)} for the chosen chapters."""
    made = {}
    with tempfile.TemporaryDirectory() as folder:
        for chapter in sorted(chapters or book.chapters):
            began = time.time()
            if voice in catalog.PEOPLE:
                timed, sureness, seconds = recorded_chapter(book, chapter, voice, folder)
                sound = b""
            else:
                wave, timed, sureness = spoken_chapter(book, chapter, voice)
                seconds = len(wave) / RATE
                path = Path(folder) / "chapter.ogg"
                encode(wave, path)
                sound = path.read_bytes()
            if not timed and any(for_speech(v.text) for v in book.chapters[chapter]):
                raise RuntimeError(f"No timings for {book.code} {chapter}")
            made[chapter] = (sound, timed)
            low = sum(1 for s in sureness if s < 0.3)
            took = time.time() - began
            print(f"{voice} {book.code} {chapter}: {seconds:.0f}s of sound in {took:.0f}s, "
                  f"{len(timed)} verses, sureness {sum(sureness) / max(1, len(sureness)):.2f}, "
                  f"{low} doubtful, {len(sound) // 1024} KB", flush=True)
    return made


def gh(*arguments):
    return subprocess.run(["gh", *arguments], check=True, capture_output=True, text=True).stdout


def assets(release):
    return set(gh("release", "view", release, "--json", "assets", "--jq", ".assets[].name").split())


def ensure_release(release, voice):
    if subprocess.run(["gh", "release", "view", release], capture_output=True).returncode == 0:
        return
    name = catalog.PEOPLE[voice][0] if voice in catalog.PEOPLE else catalog.COMPUTER[voice]
    kind = "Letter timings for the recordings read by" if voice in catalog.PEOPLE else "Computer voice:"
    # Never the latest release: that name belongs to the app's own updates.
    made = subprocess.run(
        ["gh", "release", "create", release, "--prerelease", "--latest=false", "--title", f"Voice: {name}",
         "--notes", f"{kind} {name}. The app downloads these files itself."],
        capture_output=True, text=True)
    # Another job may have made it meanwhile.
    if made.returncode and subprocess.run(["gh", "release", "view", release], capture_output=True).returncode:
        sys.exit(made.stderr)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("what", choices=["make", "index"])
    parser.add_argument("--voice", required=True, choices=[*catalog.PEOPLE, *catalog.COMPUTER])
    parser.add_argument("--books", help="codes, separated by commas")
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--release")
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)

    if args.what == "index":
        with tempfile.TemporaryDirectory() as folder:
            gh("release", "download", args.release, "--dir", folder, "--pattern", "*.json", "--clobber")
            listings = {p.stem: p.read_text() for p in Path(folder).glob("*.json") if p.name != "index.json"}
        path = args.out / "index.json"
        path.write_text(pack.index(args.voice, listings))
        gh("release", "upload", args.release, str(path), "--clobber")
        print(f"{args.voice}: {len(listings)} books listed")
        return

    books = book_text.load()
    done = set()
    if args.release:
        ensure_release(args.release, args.voice)
        done = assets(args.release)
    for code in args.books.split(","):
        if {f"{code}.pack", f"{code}.json"} <= done:
            print(f"{args.voice} {code}: already there", flush=True)
            continue
        paths = pack.write(args.out, code, make_book(books[code], args.voice))
        if args.release:
            gh("release", "upload", args.release, *map(str, paths), "--clobber")
            for path in paths:
                path.unlink()


if __name__ == "__main__":
    main()
