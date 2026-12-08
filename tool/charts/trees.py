"""Family lines. Each node is (name, note, reference or None, [children])."""

ADAM = (
    "Adam",
    "The first man. Eve is his wife.",
    "Genesis 5:1",
    [
        (
            "Cain",
            "Murdered his brother Abel and was sent away.",
            "Genesis 4:1",
            [
                ("Enoch", "Cain named a city after him.", "Genesis 4:17", [
                    ("Irad", None, "Genesis 4:18", [
                        ("Mehujael", None, "Genesis 4:18", [
                            ("Methusael", None, "Genesis 4:18", [
                                ("Lamech", "Had two wives, Adah and Zillah.", "Genesis 4:19", [
                                    ("Jabal", "Father of those who live in tents and keep livestock.", "Genesis 4:20", []),
                                    ("Jubal", "Father of those who play the harp and flute.", "Genesis 4:21", []),
                                    ("Tubal-cain", "Forged tools of bronze and iron.", "Genesis 4:22", []),
                                ]),
                            ]),
                        ]),
                    ]),
                ]),
            ],
        ),
        ("Abel", "Killed by Cain.", "Genesis 4:2", []),
        (
            "Seth",
            "Born after Abel's death. Through him the line goes on.",
            "Genesis 4:25",
            [
                ("Enosh", "In his days people began to call on the name of the Lord.", "Genesis 4:26", [
                    ("Kenan", None, "Genesis 5:9", [
                        ("Mahalalel", None, "Genesis 5:12", [
                            ("Jared", None, "Genesis 5:15", [
                                ("Enoch", "Walked with God, and then was no more, for God took him.", "Genesis 5:18", [
                                    ("Methuselah", "The longest life in the Bible: 969 years.", "Genesis 5:21", [
                                        ("Lamech", "Noah's father.", "Genesis 5:25", [
                                            ("Noah", "Built the ark. His three sons became the fathers of the nations.", "Genesis 5:29", [
                                                ("Shem", "Ancestor of Abraham.", "Genesis 5:32", [
                                                    ("Arphaxad", None, "Genesis 11:10", [
                                                        ("Shelah", None, "Genesis 11:12", [
                                                            ("Eber", "The name Hebrew may come from him.", "Genesis 11:14", [
                                                                ("Peleg", "In his days the earth was divided.", "Genesis 10:25", [
                                                                    ("Reu", None, "Genesis 11:18", [
                                                                        ("Serug", None, "Genesis 11:20", [
                                                                            ("Nahor", None, "Genesis 11:22", [
                                                                                ("Terah", "Father of Abram, Nahor and Haran.", "Genesis 11:24", [
                                                                                    ("Abraham", "Called Abram at first. See the next family tree.", "Genesis 17:5", []),
                                                                                ]),
                                                                            ]),
                                                                        ]),
                                                                    ]),
                                                                ]),
                                                            ]),
                                                        ]),
                                                    ]),
                                                ]),
                                                ("Ham", "Father of Cush, Egypt, Put and Canaan.", "Genesis 10:6", []),
                                                ("Japheth", "Father of the peoples of the coasts, to the north and west.", "Genesis 10:2", []),
                                            ]),
                                        ]),
                                    ]),
                                ]),
                            ]),
                        ]),
                    ]),
                ]),
            ],
        ),
    ],
)

ABRAHAM = (
    "Abraham",
    "Called Abram until God renamed him. Wife: Sarah. Called to leave his land and become a blessing to all nations.",
    "Genesis 17:5",
    [
        (
            "Ishmael",
            "Son of Abraham and Hagar. God promised to make him a great nation.",
            "Genesis 16:15",
            [("Nebaioth", "The first of twelve sons, who became twelve princes.", "Genesis 25:13", [])],
        ),
        (
            "Isaac",
            "Son of Abraham and Sarah, born in Abraham's old age. Wife: Rebekah.",
            "Genesis 21:3",
            [
                ("Esau", "The elder twin. Also called Edom; father of the Edomites.", "Genesis 25:25", []),
                (
                    "Jacob",
                    "The younger twin. God renamed him Israel.",
                    "Genesis 25:26",
                    [
                        ("Reuben", "Leah's firstborn.", "Genesis 29:32", []),
                        ("Simeon", "Leah.", "Genesis 29:33", []),
                        ("Levi", "Leah. The tribe of the priests; it received no land of its own.", "Genesis 29:34", []),
                        ("Judah", "Leah. Ancestor of David and of Jesus.", "Genesis 29:35", []),
                        ("Dan", "Bilhah, Rachel's servant.", "Genesis 30:6", []),
                        ("Naphtali", "Bilhah.", "Genesis 30:8", []),
                        ("Gad", "Zilpah, Leah's servant.", "Genesis 30:11", []),
                        ("Asher", "Zilpah.", "Genesis 30:13", []),
                        ("Issachar", "Leah.", "Genesis 30:18", []),
                        ("Zebulun", "Leah.", "Genesis 30:20", []),
                        (
                            "Joseph",
                            "Rachel's firstborn. Sold into Egypt, then second to Pharaoh.",
                            "Genesis 30:24",
                            [
                                ("Manasseh", "Joseph's firstborn, born in Egypt.", "Genesis 41:51", []),
                                ("Ephraim", "Jacob blessed him ahead of his older brother.", "Genesis 41:52", []),
                            ],
                        ),
                        ("Benjamin", "Rachel's second son. She died at his birth.", "Genesis 35:18", []),
                        ("Dinah", "Leah's daughter.", "Genesis 30:21", []),
                    ],
                ),
            ],
        ),
        ("Keturah's sons", "Six sons by another wife, Keturah, after Sarah's death. Among them Midian.", "Genesis 25:2", []),
    ],
)

LOT = (
    "Lot",
    "Abraham's nephew, son of Haran. He lived in Sodom and was rescued from its fall.",
    "Genesis 11:27",
    [
        ("Moab", "Ancestor of the Moabites. Ruth was from Moab.", "Genesis 19:37", []),
        ("Ben-ammi", "Ancestor of the Ammonites.", "Genesis 19:38", []),
    ],
)

MATTHEW_ROWS = [
    ("#", "From Abraham to David"),
    ("Abraham", "The promise to Abraham begins the list.", "Matthew 1:2"),
    ("Isaac", None, "Matthew 1:2"),
    ("Jacob", None, "Matthew 1:2"),
    ("Judah", "With Perez and Zerah, whose mother was Tamar.", "Matthew 1:3"),
    ("Perez", None, "Matthew 1:3"),
    ("Hezron", None, "Matthew 1:3"),
    ("Ram", None, "Matthew 1:4"),
    ("Amminadab", None, "Matthew 1:4"),
    ("Nahshon", None, "Matthew 1:4"),
    ("Salmon", "His wife was Rahab.", "Matthew 1:5"),
    ("Boaz", "His wife was Ruth.", "Matthew 1:5"),
    ("Obed", None, "Matthew 1:5"),
    ("Jesse", None, "Matthew 1:5"),
    ("David", "The king.", "Matthew 1:6"),
    ("#", "From David to the exile"),
    ("Solomon", "His mother had been the wife of Uriah.", "Matthew 1:6"),
    ("Rehoboam", None, "Matthew 1:7"),
    ("Abijah", None, "Matthew 1:7"),
    ("Asa", None, "Matthew 1:7"),
    ("Jehoshaphat", None, "Matthew 1:8"),
    ("Joram", "Matthew leaves out three kings here: Ahaziah, Joash and Amaziah.", "Matthew 1:8"),
    ("Uzziah", None, "Matthew 1:8"),
    ("Jotham", None, "Matthew 1:9"),
    ("Ahaz", None, "Matthew 1:9"),
    ("Hezekiah", None, "Matthew 1:9"),
    ("Manasseh", None, "Matthew 1:10"),
    ("Amon", None, "Matthew 1:10"),
    ("Josiah", None, "Matthew 1:10"),
    ("Jeconiah", "Also called Jehoiachin. The line passes through the exile to Babylon.", "Matthew 1:11"),
    ("#", "After the exile to Babylon"),
    ("Shealtiel", None, "Matthew 1:12"),
    ("Zerubbabel", None, "Matthew 1:12"),
    ("Abiud", None, "Matthew 1:13"),
    ("Eliakim", None, "Matthew 1:13"),
    ("Azor", None, "Matthew 1:13"),
    ("Zadok", None, "Matthew 1:14"),
    ("Achim", None, "Matthew 1:14"),
    ("Eliud", None, "Matthew 1:14"),
    ("Eleazar", None, "Matthew 1:15"),
    ("Matthan", None, "Matthew 1:15"),
    ("Jacob", None, "Matthew 1:15"),
    ("Joseph", "The husband of Mary.", "Matthew 1:16"),
    ("Jesus", "Called the Christ. Matthew arranges the line in three sets of fourteen.", "Matthew 1:16"),
]

LEVI = (
    "Levi",
    "Jacob's third son. His descendants served as priests and helpers at the tabernacle.",
    "Genesis 46:11",
    [
        ("Gershon", "His family cared for the tent's curtains and coverings.", "Exodus 6:16", []),
        ("Merari", "His family carried the frames and posts.", "Exodus 6:16", []),
        (
            "Kohath",
            "His family carried the holy furnishings.",
            "Exodus 6:16",
            [
                (
                    "Amram",
                    "Married Jochebed, his father's sister.",
                    "Exodus 6:18",
                    [
                        ("Miriam", "A prophet. She watched over baby Moses and led the women in song.", "Exodus 15:20", []),
                        (
                            "Aaron",
                            "Israel's first high priest. Wife: Elisheba.",
                            "Exodus 6:20",
                            [
                                ("Nadab", "Died when he offered unauthorized fire.", "Exodus 6:23", []),
                                ("Abihu", "Died with Nadab.", "Exodus 6:23", []),
                                ("Eleazar", "Became high priest after Aaron.", "Exodus 6:23", []),
                                ("Ithamar", "Also served as a priest.", "Exodus 6:23", []),
                            ],
                        ),
                        ("Moses", "Led Israel out of Egypt and received the law at Sinai.", "Exodus 6:20", []),
                    ],
                ),
            ],
        ),
    ],
)

DAVID = (
    "Jesse",
    "Of Bethlehem, in the tribe of Judah. His youngest son was chosen to be king.",
    "1 Samuel 16:1",
    [
        ("Eliab", "The oldest brother.", "1 Samuel 16:6", []),
        ("Abinadab", None, "1 Samuel 16:8", []),
        ("Shammah", None, "1 Samuel 16:9", []),
        (
            "David",
            "The youngest, a shepherd. Samuel anointed him; he became king of Israel.",
            "1 Samuel 16:13",
            [
                ("Amnon", "Firstborn, by Ahinoam.", "2 Samuel 3:2", []),
                ("Chileab", "By Abigail.", "2 Samuel 3:3", []),
                ("Absalom", "By Maacah. He rebelled against his father.", "2 Samuel 3:3", []),
                ("Adonijah", "By Haggith. He tried to take the throne.", "2 Samuel 3:4", []),
                ("Shephatiah", "By Abital.", "2 Samuel 3:4", []),
                ("Ithream", "By Eglah.", "2 Samuel 3:5", []),
                ("Shammua", "Born in Jerusalem.", "2 Samuel 5:14", []),
                ("Shobab", "Born in Jerusalem.", "2 Samuel 5:14", []),
                ("Nathan", "Born in Jerusalem. Luke's list of Jesus' ancestors goes through him.", "2 Samuel 5:14", []),
                ("Solomon", "Born in Jerusalem. He followed David as king. Matthew's list goes through him.", "2 Samuel 5:14", []),
                ("Tamar", "Absalom's sister.", "2 Samuel 13:1", []),
            ],
        ),
    ],
)
