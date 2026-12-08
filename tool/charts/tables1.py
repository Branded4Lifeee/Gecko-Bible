"""Chart tables, part one. A cell is text, or (text, "Book chapter:verse")."""

KINGS = {
    "id": "kings",
    "title": "Kings of Israel and Judah",
    "under": "Every king, when he ruled and what is said of him",
    "intro": (
        "After Solomon the kingdom split: Judah in the south, kept by David's family, and Israel in the "
        "north, which had nine different families on the throne. The dates are about, and scholars "
        "differ by a few years. The verdict is the writer's own, from the books of Kings."
    ),
    "columns": ["King", "About", "Verdict", "Read"],
    "groups": [
        ("One kingdom", [
            ["Saul", "1050–1010 BC", "Rejected by God", ("1 Samuel 9–31", "1 Samuel 9:1")],
            ["David", "1010–970 BC", "A man after God's heart", ("2 Samuel 2–1 Kings 2", "2 Samuel 2:1")],
            ["Solomon", "970–931 BC", "Wise, then led astray", ("1 Kings 1–11", "1 Kings 1:1")],
        ]),
        ("Judah, in the south", [
            ["Rehoboam", "931–913 BC", "Did evil", ("1 Kings 12; 14:21–31", "1 Kings 14:21")],
            ["Abijam", "913–911 BC", "Did evil", ("1 Kings 15:1–8", "1 Kings 15:1")],
            ["Asa", "911–870 BC", "Did right", ("1 Kings 15:9–24", "1 Kings 15:9")],
            ["Jehoshaphat", "870–848 BC", "Did right", ("1 Kings 22:41–50", "1 Kings 22:41")],
            ["Jehoram", "848–841 BC", "Did evil", ("2 Kings 8:16–24", "2 Kings 8:16")],
            ["Ahaziah", "841 BC", "Did evil", ("2 Kings 8:25–29", "2 Kings 8:25")],
            ["Athaliah", "841–835 BC", "Seized the throne, did evil", ("2 Kings 11:1–20", "2 Kings 11:1")],
            ["Joash", "835–796 BC", "Did right while the priest Jehoiada lived", ("2 Kings 11:21–12:21", "2 Kings 11:21")],
            ["Amaziah", "796–767 BC", "Did right, but not like David", ("2 Kings 14:1–22", "2 Kings 14:1")],
            ["Azariah (Uzziah)", "767–740 BC", "Did right; struck with leprosy", ("2 Kings 15:1–7", "2 Kings 15:1")],
            ["Jotham", "740–732 BC", "Did right", ("2 Kings 15:32–38", "2 Kings 15:32")],
            ["Ahaz", "732–716 BC", "Did evil", ("2 Kings 16", "2 Kings 16:1")],
            ["Hezekiah", "716–687 BC", "Did right; the great reformer", ("2 Kings 18–20", "2 Kings 18:1")],
            ["Manasseh", "687–642 BC", "Did evil; Chronicles tells of his repentance", ("2 Kings 21:1–18", "2 Kings 21:1")],
            ["Amon", "642–640 BC", "Did evil", ("2 Kings 21:19–26", "2 Kings 21:19")],
            ["Josiah", "640–609 BC", "Did right; found the book of the law", ("2 Kings 22:1–23:30", "2 Kings 22:1")],
            ["Jehoahaz", "609 BC, three months", "Did evil", ("2 Kings 23:31–35", "2 Kings 23:31")],
            ["Jehoiakim", "609–598 BC", "Did evil", ("2 Kings 23:36–24:7", "2 Kings 23:36")],
            ["Jehoiachin", "598–597 BC, three months", "Did evil; taken to Babylon", ("2 Kings 24:8–17", "2 Kings 24:8")],
            ["Zedekiah", "597–586 BC", "Did evil; Jerusalem fell in his reign", ("2 Kings 24:18–25:21", "2 Kings 24:18")],
        ]),
        ("Israel, in the north", [
            ["Jeroboam I", "931–910 BC", "Did evil; set up golden calves", ("1 Kings 12:25–14:20", "1 Kings 12:25")],
            ["Nadab", "910–909 BC", "Did evil", ("1 Kings 15:25–31", "1 Kings 15:25")],
            ["Baasha", "909–886 BC", "Did evil", ("1 Kings 15:32–16:7", "1 Kings 15:32")],
            ["Elah", "886–885 BC", "Did evil", ("1 Kings 16:8–14", "1 Kings 16:8")],
            ["Zimri", "885 BC, seven days", "Did evil", ("1 Kings 16:15–20", "1 Kings 16:15")],
            ["Omri", "885–874 BC", "Did evil, worse than those before him", ("1 Kings 16:21–28", "1 Kings 16:21")],
            ["Ahab", "874–853 BC", "Did evil; married Jezebel; Elijah's time", ("1 Kings 16:29–22:40", "1 Kings 16:29")],
            ["Ahaziah", "853–852 BC", "Did evil", ("1 Kings 22:51–2 Kings 1:18", "1 Kings 22:51")],
            ["Joram (Jehoram)", "852–841 BC", "Did evil, but removed Baal's pillar", ("2 Kings 3:1–3", "2 Kings 3:1")],
            ["Jehu", "841–814 BC", "Ended Baal worship, but kept the calves", ("2 Kings 9–10", "2 Kings 9:1")],
            ["Jehoahaz", "814–798 BC", "Did evil", ("2 Kings 13:1–9", "2 Kings 13:1")],
            ["Jehoash (Joash)", "798–782 BC", "Did evil", ("2 Kings 13:10–25", "2 Kings 13:10")],
            ["Jeroboam II", "793–753 BC", "Did evil; Israel at its greatest", ("2 Kings 14:23–29", "2 Kings 14:23")],
            ["Zechariah", "753 BC, six months", "Did evil", ("2 Kings 15:8–12", "2 Kings 15:8")],
            ["Shallum", "752 BC, one month", "Did evil", ("2 Kings 15:13–15", "2 Kings 15:13")],
            ["Menahem", "752–742 BC", "Did evil; paid tribute to Assyria", ("2 Kings 15:16–22", "2 Kings 15:16")],
            ["Pekahiah", "742–740 BC", "Did evil", ("2 Kings 15:23–26", "2 Kings 15:23")],
            ["Pekah", "752–732 BC", "Did evil", ("2 Kings 15:27–31", "2 Kings 15:27")],
            ["Hoshea", "732–722 BC", "Did evil; Samaria fell in his reign", ("2 Kings 17:1–6", "2 Kings 17:1")],
        ]),
    ],
}

JUDGES = {
    "id": "judges",
    "title": "The judges",
    "under": "Who rescued Israel, and from whom",
    "intro": (
        "Between Joshua and the kings, Israel fell into a cycle: they turned from God, an enemy oppressed "
        "them, they cried out, and God raised up a judge. The years are the book's own and some may "
        "overlap."
    ),
    "columns": ["Judge", "From", "Years", "Read"],
    "groups": [
        ("", [
            ["Othniel", "Cushan-rishathaim of Mesopotamia", "40 years of peace", ("Judges 3:7–11", "Judges 3:7")],
            ["Ehud", "Eglon king of Moab", "80 years of peace", ("Judges 3:12–30", "Judges 3:12")],
            ["Shamgar", "The Philistines", "Not stated", ("Judges 3:31", "Judges 3:31")],
            ["Deborah and Barak", "Jabin and Sisera of Canaan", "40 years of peace", ("Judges 4–5", "Judges 4:1")],
            ["Gideon", "Midian", "40 years of peace", ("Judges 6–8", "Judges 6:1")],
            ["Abimelech", "A king of his own making, not a judge", "3 years", ("Judges 9", "Judges 9:1")],
            ["Tola", "Not stated", "23 years", ("Judges 10:1–2", "Judges 10:1")],
            ["Jair", "Not stated", "22 years", ("Judges 10:3–5", "Judges 10:3")],
            ["Jephthah", "Ammon", "6 years", ("Judges 10:6–12:7", "Judges 10:6")],
            ["Ibzan", "Not stated", "7 years", ("Judges 12:8–10", "Judges 12:8")],
            ["Elon", "Not stated", "10 years", ("Judges 12:11–12", "Judges 12:11")],
            ["Abdon", "Not stated", "8 years", ("Judges 12:13–15", "Judges 12:13")],
            ["Samson", "The Philistines", "20 years", ("Judges 13–16", "Judges 13:1")],
            ["Eli and Samuel", "The Philistines", "Eli 40 years", ("1 Samuel 1–7", "1 Samuel 1:1")],
        ]),
    ],
}

TRIBES = {
    "id": "tribes",
    "title": "The twelve tribes",
    "under": "Jacob's sons, their mothers and their land",
    "intro": (
        "Jacob's twelve sons became the twelve tribes of Israel. Levi received no land but towns among the "
        "others, and Joseph's share was split between his two sons, Ephraim and Manasseh."
    ),
    "columns": ["Tribe", "Mother", "Jacob's blessing", "Land"],
    "groups": [
        ("", [
            ["Reuben", "Leah", ("Genesis 49:3–4", "Genesis 49:3"), ("East of the Jordan", "Joshua 13:15")],
            ["Simeon", "Leah", ("Genesis 49:5–7", "Genesis 49:5"), ("Inside Judah's land", "Joshua 19:1")],
            ["Levi", "Leah", ("Genesis 49:5–7", "Genesis 49:5"), ("48 towns among the tribes", "Joshua 21:1")],
            ["Judah", "Leah", ("Genesis 49:8–12", "Genesis 49:8"), ("The south", "Joshua 15:1")],
            ["Dan", "Bilhah", ("Genesis 49:16–18", "Genesis 49:16"), ("The northwest, later the far north", "Joshua 19:40")],
            ["Naphtali", "Bilhah", ("Genesis 49:21", "Genesis 49:21"), ("Northeast, by Galilee", "Joshua 19:32")],
            ["Gad", "Zilpah", ("Genesis 49:19", "Genesis 49:19"), ("East of the Jordan", "Joshua 13:24")],
            ["Asher", "Zilpah", ("Genesis 49:20", "Genesis 49:20"), ("The northern coast", "Joshua 19:24")],
            ["Issachar", "Leah", ("Genesis 49:14–15", "Genesis 49:14"), ("The Jezreel valley", "Joshua 19:17")],
            ["Zebulun", "Leah", ("Genesis 49:13", "Genesis 49:13"), ("Lower Galilee", "Joshua 19:10")],
            ["Joseph (Ephraim and Manasseh)", "Rachel", ("Genesis 49:22–26", "Genesis 49:22"), ("The center, and east of the Jordan", "Joshua 16:1")],
            ["Benjamin", "Rachel", ("Genesis 49:27", "Genesis 49:27"), ("Between Judah and Ephraim", "Joshua 18:11")],
        ]),
    ],
}

RULERS = {
    "id": "rulers",
    "title": "Rulers in the New Testament",
    "under": "The Herods, the emperors and the governors",
    "intro": "The people in power around Jesus and the apostles, with the first place each is named. Dates are about.",
    "columns": ["Who", "About", "Role", "Read"],
    "groups": [
        ("The Herods", [
            ["Herod the Great", "37–4 BC", "King of Judea when Jesus was born; the massacre at Bethlehem", ("Matthew 2", "Matthew 2:1")],
            ["Archelaus", "4 BC–AD 6", "Ruled Judea, Samaria and Idumea after his father; Joseph avoided him", ("Matthew 2:22", "Matthew 2:22")],
            ["Herod Antipas", "4 BC–AD 39", "Ruler of Galilee; had John the Baptist beheaded; tried Jesus", ("Mark 6:14–29", "Mark 6:14")],
            ["Philip the tetrarch", "4 BC–AD 34", "Ruled the northeast", ("Luke 3:1", "Luke 3:1")],
            ["Herod Agrippa I", "AD 37–44", "Killed James and arrested Peter; died in Caesarea", ("Acts 12", "Acts 12:1")],
            ["Herod Agrippa II", "AD 50–about 93", "Heard Paul's defense with his sister Bernice", ("Acts 25:13–26:32", "Acts 25:13")],
        ]),
        ("The emperors", [
            ["Augustus", "27 BC–AD 14", "Ordered the census when Jesus was born", ("Luke 2:1", "Luke 2:1")],
            ["Tiberius", "AD 14–37", "Emperor when John and Jesus began their work", ("Luke 3:1", "Luke 3:1")],
            ["Claudius", "AD 41–54", "A famine in his reign; expelled the Jews from Rome", ("Acts 18:2", "Acts 18:2")],
            ["Nero", "AD 54–68", "The Caesar Paul appealed to", ("Acts 25:11", "Acts 25:11")],
        ]),
        ("Governors and others", [
            ["Pontius Pilate", "AD 26–36", "Roman governor of Judea; sentenced Jesus", ("Matthew 27:11–26", "Matthew 27:11")],
            ["Caiaphas", "AD 18–36", "High priest at Jesus' trial", ("Matthew 26:57", "Matthew 26:57")],
            ["Sergius Paulus", "About AD 46", "Governor of Cyprus; believed through Paul", ("Acts 13:7", "Acts 13:7")],
            ["Gallio", "AD 51–52", "Governor of Achaia; dismissed the case against Paul", ("Acts 18:12–17", "Acts 18:12")],
            ["Felix", "AD 52–59", "Governor of Judea; kept Paul in prison two years", ("Acts 24", "Acts 24:1")],
            ["Festus", "AD 59–62", "Governor after Felix; sent Paul to Rome", ("Acts 25", "Acts 25:1")],
        ]),
    ],
}

JOURNEYS = {
    "id": "journeys",
    "title": "Paul's journeys",
    "under": "Where he went, and when",
    "intro": "From the book of Acts. Years are about, and scholars place some of them a year or two apart.",
    "columns": ["Journey", "About", "Route", "Read"],
    "groups": [
        ("", [
            ["Called on the road to Damascus", "AD 33–35", "Damascus, Arabia, Jerusalem, Tarsus", ("Acts 9:1–30", "Acts 9:1")],
            ["First journey with Barnabas", "AD 46–48", "Antioch, Cyprus, Perga, Antioch in Pisidia, Iconium, Lystra, Derbe", ("Acts 13–14", "Acts 13:1")],
            ["The council at Jerusalem", "AD 49", "Whether gentile believers must keep the law", ("Acts 15", "Acts 15:1")],
            ["Second journey with Silas", "AD 49–52", "Galatia, Troas, Philippi, Thessalonica, Berea, Athens, Corinth (18 months)", ("Acts 15:36–18:22", "Acts 15:36")],
            ["Third journey", "AD 53–57", "Galatia, Ephesus (about three years), Macedonia, Greece, Troas, Miletus", ("Acts 18:23–21:17", "Acts 18:23")],
            ["Arrest and trials", "AD 57–59", "Jerusalem, Caesarea (two years), appeal to Caesar", ("Acts 21:18–26:32", "Acts 21:18")],
            ["Voyage to Rome", "AD 59–60", "Crete, storm, shipwreck on Malta, Puteoli, Rome", ("Acts 27:1–28:16", "Acts 27:1")],
            ["Two years in Rome", "AD 60–62", "Under guard in his own rented house, welcoming all", ("Acts 28:30–31", "Acts 28:30")],
        ]),
    ],
}

LETTERS = {
    "id": "letters",
    "title": "Paul's letters in order",
    "under": "The order they were probably written",
    "intro": (
        "A common order, with approximate dates. Scholars agree that Paul wrote seven of these for certain "
        "(Romans, 1 and 2 Corinthians, Galatians, Philippians, 1 Thessalonians and Philemon) and differ over "
        "the rest, which some think a follower wrote in his name."
    ),
    "columns": ["Letter", "About", "Written from", "Read"],
    "groups": [
        ("", [
            ["Galatians", "AD 49–55", "Antioch or Ephesus", ("Galatians 1", "Galatians 1:1")],
            ["1 Thessalonians", "AD 50–51", "Corinth", ("1 Thessalonians 1", "1 Thessalonians 1:1")],
            ["2 Thessalonians", "AD 51", "Corinth", ("2 Thessalonians 1", "2 Thessalonians 1:1")],
            ["1 Corinthians", "AD 53–55", "Ephesus", ("1 Corinthians 1", "1 Corinthians 1:1")],
            ["2 Corinthians", "AD 55–56", "Macedonia", ("2 Corinthians 1", "2 Corinthians 1:1")],
            ["Romans", "AD 56–57", "Corinth", ("Romans 1", "Romans 1:1")],
            ["Philippians", "AD 55–62", "Prison, in Ephesus or Rome", ("Philippians 1", "Philippians 1:1")],
            ["Philemon", "AD 55–62", "Prison", ("Philemon 1", "Philemon 1:1")],
            ["Colossians", "AD 55–62", "Prison", ("Colossians 1", "Colossians 1:1")],
            ["Ephesians", "AD 55–62", "Prison", ("Ephesians 1", "Ephesians 1:1")],
            ["1 Timothy", "AD 62–67", "After the first trial, if Paul's", ("1 Timothy 1", "1 Timothy 1:1")],
            ["Titus", "AD 62–67", "After the first trial, if Paul's", ("Titus 1", "Titus 1:1")],
            ["2 Timothy", "AD 64–67", "Prison in Rome, near the end", ("2 Timothy 1", "2 Timothy 1:1")],
        ]),
    ],
}
