"""The voices, and where the recordings of the people are found."""

# Chapter files of the people who read the Berean Standard Bible. The text and
# these recordings are in the public domain (https://berean.bible/terms.htm).
PEOPLE = {
    "hays": ("Barry Hays", "https://openbible.com/audio/hays/BSB_{nn:02d}_{abbr}_{chapter:03d}_H.mp3"),
    "souer": ("Bob Souer", "https://openbible.com/audio/souer/BSB_{nn:02d}_{abbr}_{chapter:03d}.mp3"),
    "gilbert": ("Jordan Gilbert", "https://openbible.com/audio/gilbert/BSB_{nn:02d}_{abbr}_{chapter:03d}_G.mp3"),
}

# Voices made by the Kokoro speech engine (Apache-2.0). The key is the engine's
# own name for each, which also names the files.
COMPUTER = {
    "af_heart": "Hannah",
    "af_bella": "Bella",
    "bf_emma": "Emma",
    "am_michael": "Michael",
}

# The 66 books in the order the recordings number them, as the app's code and
# the short name in the file name.
RECORDED = [
    tuple(pair.split(":")) if ":" in pair else (pair.upper(), pair)
    for pair in (
        "Gen Exo Lev Num Deu Jos Jdg Rut 1Sa 2Sa 1Ki 2Ki 1Ch 2Ch Ezr Neh Est Job "
        "Psa Pro Ecc Sng Isa Jer Lam Ezk Dan Hos Jol Amo Oba Jon Mic Nam Hab Zep "
        "Hag Zec Mal Mat Mrk Luk Jhn Act Rom 1Co 2Co Gal Eph Php Col 1Th 2Th 1Ti "
        "2Ti TIT:Tts PHM:Phm Heb Jas 1Pe 2Pe 1Jn 2Jn 3Jn JUD:Jud Rev"
    ).split()
]


def recording_url(voice, code, chapter):
    for number, (book, abbr) in enumerate(RECORDED, 1):
        if book == code:
            return PEOPLE[voice][1].format(nn=number, abbr=abbr, chapter=chapter)
    raise KeyError(f"No recording of {code}")
