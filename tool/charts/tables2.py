"""Chart tables, part two."""

FEASTS = {
    "id": "feasts",
    "title": "The feasts of Israel",
    "under": "When each is kept, and what it remembers",
    "intro": (
        "The set times of the Jewish year, as the law gives them. The months follow the Hebrew calendar and "
        "fall at different times in the modern year."
    ),
    "columns": ["Feast", "When", "What it remembers", "Read"],
    "groups": [
        ("", [
            ["Sabbath", "Every seventh day", "God's rest after creation, and rescue from Egypt", ("Exodus 20:8–11", "Exodus 20:8")],
            ["Passover", "Nisan 14 (spring)", "The night the angel passed over Israelite homes in Egypt", ("Exodus 12", "Exodus 12:1")],
            ["Unleavened Bread", "Nisan 15–21", "The haste of leaving Egypt", ("Leviticus 23:6–8", "Leviticus 23:6")],
            ["Firstfruits", "The day after the Sabbath during Unleavened Bread", "The first of the barley harvest", ("Leviticus 23:9–14", "Leviticus 23:9")],
            ["Weeks (Pentecost)", "Fifty days after Firstfruits", "The wheat harvest. In Jewish tradition it also remembers the giving of the law. The Spirit came on this day", ("Leviticus 23:15–22", "Leviticus 23:15")],
            ["Trumpets", "Tishri 1 (autumn)", "A day of blowing trumpets; in later Jewish practice, the new year", ("Leviticus 23:23–25", "Leviticus 23:23")],
            ["Day of Atonement", "Tishri 10", "The one day the high priest enters the Most Holy Place to make atonement", ("Leviticus 16", "Leviticus 16:1")],
            ["Booths (Tabernacles)", "Tishri 15–21", "Living in shelters, as in the wilderness; the end of the harvest", ("Leviticus 23:33–43", "Leviticus 23:33")],
            ["Sabbath year and Jubilee", "Every seventh year; every fiftieth", "Rest for the land, release of debts and return of property", ("Leviticus 25", "Leviticus 25:1")],
            ["Purim", "Adar 14–15 (late winter)", "The rescue of the Jews in the days of Esther", ("Esther 9:20–32", "Esther 9:20")],
            ["Dedication (Hanukkah)", "Kislev 25 (winter)", "The cleansing of the temple after Antiochus", ("John 10:22–23", "John 10:22")],
        ]),
    ],
}

TABERNACLE = {
    "id": "tabernacle",
    "title": "The tabernacle and the temples",
    "under": "The furnishings, and the three houses of God",
    "intro": (
        "The tent of meeting that Moses built, and the temples that took its place. The first table lists the "
        "furnishings in the order a priest met them, from the courtyard inward."
    ),
    "columns": ["Item", "What it was", "Its place", "Read"],
    "groups": [
        ("Inside the tabernacle", [
            ["Bronze altar", "Where animals were sacrificed, in the courtyard", "In the courtyard, at the entrance", ("Exodus 27:1–8", "Exodus 27:1")],
            ["Basin (laver)", "A bronze basin where the priests washed", "Between the altar and the tent", ("Exodus 30:17–21", "Exodus 30:17")],
            ["Table of showbread", "Twelve loaves, one for each tribe", "In the Holy Place, on the north", ("Exodus 25:23–30", "Exodus 25:23")],
            ["Lampstand", "A gold lampstand of seven lamps", "In the Holy Place, on the south", ("Exodus 25:31–40", "Exodus 25:31")],
            ["Altar of incense", "Where incense burned morning and evening", "In the Holy Place, before the veil", ("Exodus 30:1–10", "Exodus 30:1")],
            ["The veil", "A curtain that screened the Most Holy Place", "Between the Holy Place and the Most Holy Place", ("Exodus 26:31–35", "Exodus 26:31")],
            ["Ark of the covenant", "A gold-covered chest holding the tablets of the law, with a cover (the mercy seat) between golden cherubim", "In the Most Holy Place", ("Exodus 25:10–22", "Exodus 25:10")],
        ]),
        ("The temples", [
            ["Solomon's temple", "Built about 966–959 BC; destroyed by Babylon in 586 BC", "Jerusalem, on Mount Moriah", ("1 Kings 6–8", "1 Kings 6:1")],
            ["The second temple", "Finished and dedicated in 516–515 BC, after the exile", "Jerusalem, rebuilt under Zerubbabel", ("Ezra 3–6", "Ezra 3:1")],
            ["Herod's temple", "Begun about 20 BC and still being built in Jesus' day; destroyed by Rome in AD 70", "Jerusalem, the temple Jesus knew", ("John 2:13–22", "John 2:13")],
            ["Ezekiel's vision", "A temple shown in a vision, with a river flowing from it", "A vision whose meaning is still debated", ("Ezekiel 40–48", "Ezekiel 40:1")],
        ]),
    ],
}

MEASURES = {
    "id": "measures",
    "title": "Weights, measures and money",
    "under": "What the old units come to today",
    "intro": (
        "The Bible's units were never exact, and they changed over the centuries. These are rough "
        "equivalents, enough to picture what is being measured."
    ),
    "columns": ["Unit", "About", "Used for", "Read"],
    "groups": [
        ("Length", [
            ["Handbreadth", "3 inches (8 cm)", "The width of the palm", ("Exodus 25:25", "Exodus 25:25")],
            ["Span", "9 inches (23 cm)", "A hand stretched wide", ("Exodus 28:16", "Exodus 28:16")],
            ["Cubit", "18 inches (45 cm)", "The forearm; the main unit of building", ("Genesis 6:15", "Genesis 6:15")],
            ["Reed", "About 9 to 10 feet (3 m)", "A measuring rod, six cubits long in Ezekiel", ("Ezekiel 40:5", "Ezekiel 40:5")],
            ["Stadion", "About 600 feet (185 m)", "A Greek and Roman unit for distance", ("John 6:19", "John 6:19")],
            ["Sabbath day's journey", "About 2,000 cubits (a little over half a mile)", "The farthest one might walk on the Sabbath", ("Acts 1:12", "Acts 1:12")],
            ["Mile", "About 4,850 feet (1.5 km)", "The Roman mile", ("Matthew 5:41", "Matthew 5:41")],
        ]),
        ("Weight", [
            ["Shekel", "About 0.4 ounce (11 g)", "The common unit of silver and gold", ("Genesis 23:15", "Genesis 23:15")],
            ["Mina", "About 1.25 pounds (0.6 kg)", "A larger weight", ("Luke 19:13", "Luke 19:13")],
            ["Talent", "About 75 pounds (34 kg)", "A very large sum of silver or gold", ("Matthew 25:15", "Matthew 25:15")],
        ]),
        ("Volume", [
            ["Log", "About 0.3 liter", "The smallest liquid measure", ("Leviticus 14:10", "Leviticus 14:10")],
            ["Hin", "About 3.7 liters (1 gallon)", "Oil and wine for offerings", ("Exodus 29:40", "Exodus 29:40")],
            ["Bath", "About 22 liters (6 gallons)", "Liquids, the same size as the ephah", ("1 Kings 7:26", "1 Kings 7:26")],
            ["Omer", "About 2.2 liters (2 quarts)", "A day's portion of manna", ("Exodus 16:16", "Exodus 16:16")],
            ["Ephah", "About 22 liters (two-thirds of a bushel)", "Grain", ("Ruth 2:17", "Ruth 2:17")],
            ["Homer", "About 220 liters (six bushels)", "A donkey's load of grain", ("Leviticus 27:16", "Leviticus 27:16")],
        ]),
        ("Money in the New Testament", [
            ["Lepton (mite)", "The smallest coin", "The widow's two small coins", ("Mark 12:42", "Mark 12:42")],
            ["Denarius", "A day's wage for a laborer", "The common silver coin", ("Matthew 20:2", "Matthew 20:2")],
            ["Drachma", "About a denarius", "A Greek silver coin", ("Luke 15:8", "Luke 15:8")],
            ["Stater", "Four drachmas, the temple tax for two people", "A Greek silver coin", ("Matthew 17:24–27", "Matthew 17:24")],
        ]),
    ],
}

# The Gospels side by side. Each cell is (what to show, reference to open);
# an empty string means the Gospel does not tell it.
HARMONY_ROWS = [
    ("The Word became flesh", "", "", "", "John 1:1"),
    ("Jesus' birth announced to Mary", "", "", "Luke 1:26", ""),
    ("The birth of Jesus", "Matthew 1:18", "", "Luke 2:1", ""),
    ("The wise men and the flight to Egypt", "Matthew 2:1", "", "", ""),
    ("Jesus in the temple at twelve", "", "", "Luke 2:41", ""),
    ("John the Baptist preaches", "Matthew 3:1", "Mark 1:1", "Luke 3:1", "John 1:19"),
    ("The baptism of Jesus", "Matthew 3:13", "Mark 1:9", "Luke 3:21", ""),
    ("The temptation in the wilderness", "Matthew 4:1", "Mark 1:12", "Luke 4:1", ""),
    ("Jesus calls the first disciples", "Matthew 4:18", "Mark 1:16", "Luke 5:1", "John 1:35"),
    ("The wedding at Cana", "", "", "", "John 2:1"),
    ("Cleansing the temple", "Matthew 21:12", "Mark 11:15", "Luke 19:45", "John 2:13"),
    ("Nicodemus; \"God so loved the world\"", "", "", "", "John 3:1"),
    ("The woman at the well", "", "", "", "John 4:1"),
    ("Jesus preaches in Nazareth", "Matthew 13:53", "Mark 6:1", "Luke 4:16", ""),
    ("Healing Peter's mother-in-law", "Matthew 8:14", "Mark 1:29", "Luke 4:38", ""),
    ("Healing the paralytic", "Matthew 9:1", "Mark 2:1", "Luke 5:17", ""),
    ("The call of Matthew (Levi)", "Matthew 9:9", "Mark 2:13", "Luke 5:27", ""),
    ("Lord of the Sabbath", "Matthew 12:1", "Mark 2:23", "Luke 6:1", ""),
    ("The twelve are chosen", "Matthew 10:1", "Mark 3:13", "Luke 6:12", ""),
    ("The Sermon on the Mount (or the Plain)", "Matthew 5:1", "", "Luke 6:17", ""),
    ("Jesus calms the storm", "Matthew 8:23", "Mark 4:35", "Luke 8:22", ""),
    ("The man with the legion of demons", "Matthew 8:28", "Mark 5:1", "Luke 8:26", ""),
    ("Jairus' daughter and the woman who touched him", "Matthew 9:18", "Mark 5:21", "Luke 8:40", ""),
    ("The parable of the sower", "Matthew 13:1", "Mark 4:1", "Luke 8:4", ""),
    ("The twelve are sent out", "Matthew 10:5", "Mark 6:7", "Luke 9:1", ""),
    ("The death of John the Baptist", "Matthew 14:1", "Mark 6:14", "Luke 9:7", ""),
    ("Feeding the five thousand", "Matthew 14:13", "Mark 6:30", "Luke 9:10", "John 6:1"),
    ("Jesus walks on water", "Matthew 14:22", "Mark 6:45", "", "John 6:16"),
    ("The bread of life", "", "", "", "John 6:22"),
    ("Peter's confession", "Matthew 16:13", "Mark 8:27", "Luke 9:18", ""),
    ("The transfiguration", "Matthew 17:1", "Mark 9:2", "Luke 9:28", ""),
    ("Who is the greatest?", "Matthew 18:1", "Mark 9:33", "Luke 9:46", ""),
    ("The Lord's Prayer", "Matthew 6:9", "", "Luke 11:1", ""),
    ("The good Samaritan", "", "", "Luke 10:25", ""),
    ("The prodigal son", "", "", "Luke 15:11", ""),
    ("The man born blind", "", "", "", "John 9:1"),
    ("The good shepherd", "", "", "", "John 10:1"),
    ("The raising of Lazarus", "", "", "", "John 11:1"),
    ("The rich young man", "Matthew 19:16", "Mark 10:17", "Luke 18:18", ""),
    ("Zacchaeus", "", "", "Luke 19:1", ""),
    ("The triumphal entry", "Matthew 21:1", "Mark 11:1", "Luke 19:28", "John 12:12"),
    ("The greatest commandment", "Matthew 22:34", "Mark 12:28", "Luke 10:25", ""),
    ("The widow's offering", "", "Mark 12:41", "Luke 21:1", ""),
    ("Teaching about the last days", "Matthew 24:1", "Mark 13:1", "Luke 21:5", ""),
    ("The anointing at Bethany", "Matthew 26:6", "Mark 14:3", "", "John 12:1"),
    ("The last supper", "Matthew 26:17", "Mark 14:12", "Luke 22:7", "John 13:1"),
    ("Washing the disciples' feet", "", "", "", "John 13:4"),
    ("The farewell teaching", "", "", "", "John 14:1"),
    ("Gethsemane", "Matthew 26:36", "Mark 14:32", "Luke 22:39", "John 18:1"),
    ("The arrest", "Matthew 26:47", "Mark 14:43", "Luke 22:47", "John 18:2"),
    ("Peter denies Jesus", "Matthew 26:69", "Mark 14:66", "Luke 22:54", "John 18:15"),
    ("Jesus before Pilate", "Matthew 27:11", "Mark 15:1", "Luke 23:1", "John 18:28"),
    ("The crucifixion", "Matthew 27:32", "Mark 15:21", "Luke 23:26", "John 19:17"),
    ("The death of Jesus", "Matthew 27:45", "Mark 15:33", "Luke 23:44", "John 19:28"),
    ("The burial", "Matthew 27:57", "Mark 15:42", "Luke 23:50", "John 19:38"),
    ("The empty tomb", "Matthew 28:1", "Mark 16:1", "Luke 24:1", "John 20:1"),
    ("The road to Emmaus", "", "", "Luke 24:13", ""),
    ("Jesus appears to the disciples", "", "", "Luke 24:36", "John 20:19"),
    ("Thomas believes", "", "", "", "John 20:24"),
    ("Breakfast by the lake", "", "", "", "John 21:1"),
    ("The great commission", "Matthew 28:16", "", "", ""),
    ("The ascension", "", "", "Luke 24:50", ""),
]

def _harmony_rows():
    rows = []
    for title, m, mk, lk, jn in HARMONY_ROWS:
        def cell(ref):
            if not ref:
                return ""
            name, _, place = ref.rpartition(" ")
            return (place, ref)
        rows.append([title, cell(m), cell(mk), cell(lk), cell(jn)])
    return rows

HARMONY = {
    "id": "harmony",
    "title": "The Gospels side by side",
    "under": "Where each Gospel tells the same events",
    "intro": (
        "The main events of the life of Jesus, with where each of the four Gospels tells them. Tap a place "
        "to read it. A gap means that Gospel does not tell it. The order is a common one; the Gospels "
        "themselves do not always agree on it."
    ),
    "columns": ["Event", "Matthew", "Mark", "Luke", "John"],
    "chips": True,
    "groups": [("", _harmony_rows())],
}
