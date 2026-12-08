# Book dates

`tool/book_dates.py` gives every book an approximate date of writing. The build
fails if a book has none. Traditional religious dating is often earlier.

## How far they have been checked

Compared on 4 December 2026 (the five books added in 0.25.0, on 7 December, and the 32 books of Josephus added in 0.32.0, on 8 December) with the pages below. These are general reference
pages, mostly Wikipedia, read as summaries of what each page states. That is a
sanity check, not scholarly review: a knowledgeable reader should still go
through them before the app is promoted widely.

- **agrees** (160): the date shown fits what the page gives.
- **changed** (32): the date or its wording was changed to follow the page.
- **partly** (4): the page gives only a related fact, such as the first mention.
- **not checked** (36): no date for the work was found, or (the 14 books added in 0.28.0) no reference page has been read yet. Their dates come from the translators' introductions and general scholarly summaries as I know them, so check them first.

Notes: a second report of Pilate is not told apart on the page used, so both
forms share its date. Several Wikipedia entries rest on one scholar's view.

| Code | Book | Date shown | Check | Page |
| --- | --- | --- | --- | --- |
| GEN | Gen | Final form after the exile, about 540–250 BC, from older material | changed | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| EXO | Exod | Compiled over centuries; finished by about 250 BC | changed | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| LEV | Lev | In the exile or later, about 580–250 BC | changed | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| NUM | Num | Older material; finished about 540–250 BC | changed | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| DEU | Deut | Core about 7th century BC; completed later | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| JOS | Josh | About 640–500 BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| JDG | Judg | About 700–500 BC, with older poetry | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| RUT | Ruth | About 500–350 BC; some date it earlier | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| 1SA | 1Sam | About 630–540 BC, from older sources | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| 2SA | 2Sam | About 630–540 BC, from older sources | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| 1KI | 1Kgs | About 600–540 BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| 2KI | 2Kgs | About 600–540 BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| 1CH | 1Chr | About 400–300 BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| 2CH | 2Chr | About 400–300 BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| EZR | Ezra | About 400–200 BC | changed | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| NEH | Neh | About 400–200 BC | changed | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| EST | Esth | About 400–200 BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| JOB | Job | About 600–300 BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| PSA | Ps | Collected over centuries, about 1000–200 BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| PRO | Prov | Very hard to date; collected over many centuries | changed | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| ECC | Eccl | About 300–200 BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| SNG | Song | Uncertain; often about 400–200 BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| ISA | Isa | About 740–450 BC, in stages | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| JER | Jer | About 625–500 BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| LAM | Lam | Soon after 586 BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| EZK | Ezek | About 590–570 BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| DAN | Dan | About 165 BC; traditionally 6th century BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| HOS | Hos | About 750–720 BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| JOL | Joel | Uncertain; often about 500–350 BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| AMO | Amos | About 760–750 BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| OBA | Obad | Uncertain; often after 586 BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| JON | Jonah | About 500–300 BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| MIC | Mic | About 735–700 BC, with later additions | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| NAM | Nah | About 660–612 BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| HAB | Hab | About 610–600 BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| ZEP | Zeph | About 640–620 BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| HAG | Hag | 520 BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| ZEC | Zech | About 520–518 BC; later chapters afterwards | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| MAL | Mal | About 480–430 BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| MAT | Matt | About AD 70–100 | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| MRK | Mark | About AD 65–75 | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| LUK | Luke | About AD 75–100 | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| JHN | John | About AD 90–110 | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| ACT | Acts | About AD 75–100 | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| ROM | Rom | About AD 57 | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| 1CO | 1Cor | About AD 54–55 | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| 2CO | 2Cor | About AD 55–56 | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| GAL | Gal | About AD 48–55 | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| EPH | Eph | About AD 60–95; authorship debated | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| PHP | Phil | About AD 54–62 | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| COL | Col | About AD 60–90; authorship debated | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| 1TH | 1Thess | About AD 50 | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| 2TH | 2Thess | About AD 50–100; authorship debated | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| 1TI | 1Tim | About AD 62–120; authorship debated | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| 2TI | 2Tim | About AD 62–120; authorship debated | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| TIT | Titus | About AD 62–120; authorship debated | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| PHM | Phlm | About AD 54–62 | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| HEB | Heb | About AD 60–95 | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| JAS | Jas | About AD 45–100 | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| 1PE | 1Pet | About AD 62–100 | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| 2PE | 2Pet | About AD 60–130; authorship debated | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| 1JN | 1John | About AD 90–110 | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| 2JN | 2John | About AD 90–110 | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| 3JN | 3John | About AD 90–110 | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| JUD | Jude | About AD 60–100 | partly | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| REV | Rev | About AD 95 | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| TOB | None | About 225–175 BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| JDT | None | About 150–100 BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| ESG | None | Additions about 2nd–1st century BC | not checked |  |
| WIS | None | About 100 BC–AD 40 | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| SIR | None | About 190–175 BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| BAR | None | About 200–60 BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| DAG | None | Additions about 2nd–1st century BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| MAN | None | About 200 BC–AD 50 | agrees | <https://en.wikipedia.org/wiki/List_of_Old_Testament_Pseudepigrapha> |
| 1MA | None | About 100 BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| 2MA | None | About 124–63 BC | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| 1ES | None | About 200–100 BC | agrees | <https://en.wikipedia.org/wiki/1_Esdras> |
| 2ES | None | Core about AD 100; additions about 3rd century | agrees | <https://en.wikipedia.org/wiki/List_of_Old_Testament_Pseudepigrapha> |
| 1EN | 1 Enoch | Written in parts, about 300 BC–AD 50 | agrees | <https://en.wikipedia.org/wiki/List_of_Old_Testament_Pseudepigrapha> |
| JUB | Jubilees | About 160–100 BC | agrees | <https://en.wikipedia.org/wiki/List_of_Old_Testament_Pseudepigrapha> |
| 3MA | None | About 100 BC–AD 50 | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| 4MA | None | About AD 20–130 | agrees | <https://en.wikipedia.org/wiki/Dating_the_Bible> |
| PS2 | None | About 300 BC–AD 100; exact date unknown | changed | <https://en.wikipedia.org/wiki/List_of_Old_Testament_Pseudepigrapha> |
| 1CLEM | 1 Clement | About AD 96 | agrees | <https://en.wikipedia.org/wiki/Apostolic_Fathers> |
| 2CLEM | 2 Clement | About AD 100–160 | agrees | <https://en.wikipedia.org/wiki/Apostolic_Fathers> |
| IGEPH | Ignatius to the Ephesians | About AD 107–117; some date it later | changed | <https://en.wikipedia.org/wiki/Ignatius_of_Antioch> |
| IGMAG | Ignatius to the Magnesians | About AD 107–117; some date it later | changed | <https://en.wikipedia.org/wiki/Ignatius_of_Antioch> |
| IGTRL | Ignatius to the Trallians | About AD 107–117; some date it later | changed | <https://en.wikipedia.org/wiki/Ignatius_of_Antioch> |
| IGROM | Ignatius to the Romans | About AD 107–117; some date it later | changed | <https://en.wikipedia.org/wiki/Ignatius_of_Antioch> |
| IGPHL | Ignatius to the Philadelphians | About AD 107–117; some date it later | changed | <https://en.wikipedia.org/wiki/Ignatius_of_Antioch> |
| IGSMY | Ignatius to the Smyrnaeans | About AD 107–117; some date it later | changed | <https://en.wikipedia.org/wiki/Ignatius_of_Antioch> |
| IGPOL | Ignatius to Polycarp | About AD 107–117; some date it later | changed | <https://en.wikipedia.org/wiki/Ignatius_of_Antioch> |
| POLYC | Polycarp to the Philippians | About AD 110–140 | agrees | <https://en.wikipedia.org/wiki/Epistle_of_Polycarp_to_the_Philippians> |
| MPOL | Martyrdom of Polycarp | After AD 155, perhaps not until about 200 | changed | <https://en.wikipedia.org/wiki/Martyrdom_of_Polycarp> |
| DIDAC | Didache | About AD 50–120 | changed | <https://en.wikipedia.org/wiki/Apostolic_Fathers> |
| BARN | Epistle of Barnabas | About AD 70–135 | agrees | <https://en.wikipedia.org/wiki/Epistle_of_Barnabas> |
| HERM | Shepherd of Hermas | About AD 90–150 | agrees | <https://en.wikipedia.org/wiki/The_Shepherd_of_Hermas> |
| DIOGN | Epistle to Diognetus | About AD 130–200 | agrees | <https://en.wikipedia.org/wiki/Apostolic_Fathers> |
| GTHOM | Gospel of Thomas | About AD 60–180; strongly debated | agrees | <https://en.wikipedia.org/wiki/New_Testament_apocrypha> |
| GMARY | Gospel of Mary | About AD 100–180 | agrees | <https://en.wikipedia.org/wiki/Gospel_of_Mary> |
| GPHIL | Gospel of Philip | About AD 180–300 | agrees | <https://en.wikipedia.org/wiki/Gospel_of_Philip> |
| GTRU | Gospel of Truth | About AD 140–180 | agrees | <https://en.wikipedia.org/wiki/Gospel_of_Truth> |
| GJUD | Gospel of Judas | About AD 140–180 | agrees | <https://en.wikipedia.org/wiki/Gospel_of_Judas> |
| SJAS | Secret Book of James | About AD 100–200 | agrees | <https://en.wikipedia.org/wiki/Apocryphon_of_James> |
| STRAN | The Stranger's Book | About AD 200–300 | not checked |  |
| GPET | Gospel of Peter | About AD 100–190 | agrees | <https://en.wikipedia.org/wiki/Gospel_of_Peter> |
| EGER2 | Egerton Gospel | Debated, about AD 50–150; the copy is about AD 200 | changed | <https://en.wikipedia.org/wiki/Egerton_Gospel> |
| P5575 | Sayings of Jesus (P.Oxy. 5575) | Papyrus copy about 2nd century AD | agrees | <https://portal.sds.ox.ac.uk/articles/online_resource/P_Oxy_LXXXVII_5575_Sayings_of_Jesus/23610168> |
| SMARK | Secret Gospel of Mark | Disputed; known only from a letter said to be found in 1958 | changed | <https://en.wikipedia.org/wiki/Secret_Gospel_of_Mark> |
| PROTJ | Protevangelium of James | About AD 145–200 | agrees | <https://en.wikipedia.org/wiki/Gospel_of_James> |
| PSMAT | Gospel of Pseudo-Matthew | About AD 600–700 | agrees | <https://en.wikipedia.org/wiki/Gospel_of_Pseudo-Matthew> |
| NATMA | Nativity of Mary | About AD 870–1000 | changed | <https://en.wikipedia.org/wiki/Libellus_de_Nativitate_Sanctae_Mariae> |
| JOSEP | History of Joseph the Carpenter | About AD 400–700 | agrees | <https://en.wikipedia.org/wiki/History_of_Joseph_the_Carpenter> |
| INFTA | Infancy Gospel of Thomas (Greek A) | Earliest form about AD 150–200 | agrees | <https://en.wikipedia.org/wiki/Infancy_Gospel_of_Thomas> |
| INFTB | Infancy Gospel of Thomas (Greek B) | Later form; date uncertain | not checked |  |
| INFTL | Infancy Gospel of Thomas (Latin) | Later Latin form; date uncertain | changed | <https://en.wikipedia.org/wiki/Infancy_Gospel_of_Thomas> |
| ARABI | Arabic Infancy Gospel | About AD 500–700 or later | agrees | <https://en.wikipedia.org/wiki/Arabic_Infancy_Gospel> |
| DORMJ | John on the Falling Asleep of Mary | About AD 400–600 | agrees | <https://en.wikipedia.org/wiki/Transitus_Mariae> |
| PASSM | The Passing of Mary | About AD 400–700 | not checked |  |
| APILA | Acts of Pilate (Greek A) | About AD 320–450 | agrees | <https://en.wikipedia.org/wiki/Gospel_of_Nicodemus> |
| APILB | Acts of Pilate (Greek B) | Later than the first Greek form | not checked |  |
| DESCG | Descent into Hell (Greek) | About AD 400–600 | agrees | <https://en.wikipedia.org/wiki/Pilate_cycle> |
| APILL | Gospel of Nicodemus (Latin) | About AD 400–600 | not checked |  |
| DESCL | Descent into Hell (Latin) | About AD 400–600 | not checked |  |
| LPILA | Letter of Pilate to Claudius | About AD 200–500 | agrees | <https://en.wikipedia.org/wiki/Pilate_cycle> |
| RPILA | Report of Pilate (first form) | About AD 380–500; date uncertain | changed | <https://en.wikipedia.org/wiki/Pilate_cycle> |
| RPILB | Report of Pilate (second form) | About AD 380–500; date uncertain | changed | <https://en.wikipedia.org/wiki/Pilate_cycle> |
| GUPIL | Giving Up of Pontius Pilate | About AD 300–500; date uncertain | changed | <https://en.wikipedia.org/wiki/Pilate_cycle> |
| DPILA | Death of Pilate | Medieval | agrees | <https://en.wikipedia.org/wiki/Pilate_cycle> |
| NJOSA | Narrative of Joseph of Arimathea | After the 5th century; date unknown | changed | <https://en.wikipedia.org/wiki/Pilate_cycle> |
| AVENG | Avenging of the Saviour | About AD 700–900 | agrees | <https://en.wikipedia.org/wiki/Vindicta_Salvatoris> |
| APEPA | Acts of Peter and Paul | About AD 450–600 | agrees | <https://en.wikipedia.org/wiki/Pilate_cycle> |
| ATHEC | Acts of Paul and Thecla | About AD 150–190 | agrees | <https://en.wikipedia.org/wiki/Acts_of_Paul_and_Thecla> |
| ABARN | Acts of Barnabas | About AD 450–500 | agrees | <https://en.wikipedia.org/wiki/New_Testament_apocrypha> |
| APHIL | Acts of Philip | About AD 350–450 | agrees | <https://en.wikipedia.org/wiki/Acts_of_Philip> |
| AANDR | Acts and Martyrdom of Andrew | About AD 400–600 | not checked |  |
| AANMA | Acts of Andrew and Matthias | About AD 350–600 | agrees | <https://en.wikipedia.org/wiki/Acts_of_Andrew_and_Matthias> |
| APEAN | Acts of Peter and Andrew | About AD 400–600 or later | not checked |  |
| AMATT | Acts and Martyrdom of Matthew | Late antique; date uncertain | not checked |  |
| ATHOM | Acts of Thomas | About AD 200–250 | agrees | <https://en.wikipedia.org/wiki/Acts_of_Thomas> |
| CTHOM | Consummation of Thomas | Later than the Acts of Thomas; date uncertain | not checked |  |
| MBART | Martyrdom of Bartholomew | About AD 400–600 | not checked |  |
| ATHAD | Acts of Thaddaeus | About AD 600–900 | changed | <https://en.wikipedia.org/wiki/Acts_of_Thaddeus> |
| AJOHN | Acts of John (later form) | About AD 400–600 | not checked |  |
| AXANT | Acts of Xanthippe and Polyxena | About AD 250–400 | changed | <https://en.wikipedia.org/wiki/Acts_of_Xanthippe,_Polyxena,_and_Rebecca> |
| ADDAI | Teaching of Addai | About AD 380–450 | changed | <https://en.wikipedia.org/wiki/Doctrine_of_Addai> |
| TAPOS | Teaching of the Apostles (Syriac) | About AD 200–400 | not checked |  |
| LAOD | Laodiceans | About AD 200–400 | partly | <https://en.wikipedia.org/wiki/Epistle_to_the_Laodiceans> |
| PSEN | Paul and Seneca | About AD 300–400 | agrees | <https://en.wikipedia.org/wiki/Correspondence_of_Paul_and_Seneca> |
| ABGAR | Christ and Abgar | By about AD 300 | partly | <https://en.wikipedia.org/wiki/Doctrine_of_Addai> |
| APPET | Apocalypse of Peter | About AD 100–150 | agrees | <https://en.wikipedia.org/wiki/Apocalypse_of_Peter> |
| APPAU | Revelation of Paul | About AD 380–420 | agrees | <https://en.wikipedia.org/wiki/Apocalypse_of_Paul> |
| VPAUL | Vision of Paul (Latin) | Latin form of a work from about AD 380–420 | agrees | <https://en.wikipedia.org/wiki/Apocalypse_of_Paul> |
| TAB1 | Testament of Abraham (longer) | About AD 1–200 | agrees | <https://en.wikipedia.org/wiki/List_of_Old_Testament_Pseudepigrapha> |
| TAB2 | Testament of Abraham (shorter) | About AD 1–200 | agrees | <https://en.wikipedia.org/wiki/List_of_Old_Testament_Pseudepigrapha> |
| ZOSIM | Narrative of Zosimus | About AD 300–600, using older material | changed | <https://en.wikipedia.org/wiki/List_of_Old_Testament_Pseudepigrapha> |
| APMOS | Revelation of Moses | About 100 BC–AD 200 | agrees | <https://en.wikipedia.org/wiki/List_of_Old_Testament_Pseudepigrapha> |
| APESD | Revelation of Esdras | About AD 150–850; date very uncertain | agrees | <https://en.wikipedia.org/wiki/List_of_Old_Testament_Pseudepigrapha> |
| APJOH | Revelation of John the Theologian | About AD 350–850; date uncertain | changed | <https://en.wikipedia.org/wiki/Second_Apocalypse_of_John> |
| APVIR | Apocalypse of the Virgin | About AD 800–1100 | not checked |  |
| APSED | Apocalypse of Sedrach | About AD 150–500 or later | agrees | <https://en.wikipedia.org/wiki/List_of_Old_Testament_Pseudepigrapha> |
| EPAPO | Epistle of the Apostles | About AD 120–180 | agrees | <https://en.wikipedia.org/wiki/Epistula_Apostolorum> |
| 3COR | 3 Corinthians | About AD 150–200 | agrees | <https://en.wikipedia.org/wiki/Third_Epistle_to_the_Corinthians> |
| AJNPK | Acts of John | About AD 150–250 | agrees | <https://en.wikipedia.org/wiki/Acts_of_John> |
| GHEB | Gospel of the Hebrews | About AD 100–150 | agrees | <https://en.wikipedia.org/wiki/Gospel_of_the_Hebrews> |
| GEBI | Gospel of the Ebionites | About AD 100–170 | agrees | <https://en.wikipedia.org/wiki/Gospel_of_the_Ebionites> |
| 2EN | 2 Enoch (Secrets of Enoch) | Often 1st century AD; strongly debated | agrees | <https://en.wikipedia.org/wiki/List_of_Old_Testament_Pseudepigrapha> |
| PSSOL | Psalms of Solomon | About 70–5 BC | changed | <https://en.wikipedia.org/wiki/List_of_Old_Testament_Pseudepigrapha> |
| ODES | Odes of Solomon | About AD 70–200 | agrees | <https://en.wikipedia.org/wiki/List_of_Old_Testament_Pseudepigrapha> |
| SIB1 | Sibylline Oracles, Book 1 | Jewish core, Christian revision; about 30 BC–AD 250 | not checked |  |
| SIB2 | Sibylline Oracles, Book 2 | Jewish core, Christian revision; about 30 BC–AD 250 | not checked |  |
| SIB3 | Sibylline Oracles, Book 3 | Mostly about 160–30 BC, with later additions | agrees | <https://en.wikipedia.org/wiki/Sibylline_Oracles> |
| SIB4 | Sibylline Oracles, Book 4 | About AD 80, using older material | not checked |  |
| SIB5 | Sibylline Oracles, Book 5 | About AD 70–150 | not checked |  |
| SIB6 | Sibylline Oracles, Book 6 | About AD 100–300 | agrees | <https://en.wikipedia.org/wiki/Sibylline_Oracles> |
| SIB7 | Sibylline Oracles, Book 7 | About AD 100–300 | not checked |  |
| SIB8 | Sibylline Oracles, Book 8 | About AD 150–300 | agrees | <https://en.wikipedia.org/wiki/Sibylline_Oracles> |
| SIB11 | Sibylline Oracles, Book 11 | About 30 BC–AD 300; debated | changed | <https://en.wikipedia.org/wiki/Sibylline_Oracles> |
| SIB12 | Sibylline Oracles, Book 12 | About AD 235 or later | not checked |  |
| SIB13 | Sibylline Oracles, Book 13 | About AD 265 | not checked |  |
| SIB14 | Sibylline Oracles, Book 14 | Very late; about AD 300–700 | agrees | <https://en.wikipedia.org/wiki/Sibylline_Oracles> |
| APABR | Apocalypse of Abraham | About AD 70–150 | agrees | <https://en.wikipedia.org/wiki/Apocalypse_of_Abraham> |
| 2BAR | 2 Baruch (Syriac Apocalypse) | About AD 70–135 | agrees | <https://en.wikipedia.org/wiki/2_Baruch> |
| ASCIS | Ascension of Isaiah | About AD 70–175; the Jewish and Christian parts were joined later | agrees | <https://en.wikipedia.org/wiki/Ascension_of_Isaiah> |
| APETE | Acts of Peter | About AD 150–200 | agrees | <https://en.wikipedia.org/wiki/Acts_of_Peter> |
| PISTI | Pistis Sophia | About AD 200–300; debated | partly | <https://en.wikipedia.org/wiki/Pistis_Sophia> |
| TREU | Testament of Reuben | About 190–100 BC, with later Christian additions | not checked |  |
| TSIM | Testament of Simeon | About 190–100 BC, with later Christian additions | not checked |  |
| TLEV | Testament of Levi | About 190–100 BC, with later Christian additions | not checked |  |
| TJUD | Testament of Judah | About 190–100 BC, with later Christian additions | not checked |  |
| TISS | Testament of Issachar | About 190–100 BC, with later Christian additions | not checked |  |
| TZEB | Testament of Zebulun | About 190–100 BC, with later Christian additions | not checked |  |
| TDAN | Testament of Dan | About 190–100 BC, with later Christian additions | not checked |  |
| TNAP | Testament of Naphtali | About 190–100 BC, with later Christian additions | not checked |  |
| TGAD | Testament of Gad | About 190–100 BC, with later Christian additions | not checked |  |
| TASH | Testament of Asher | About 190–100 BC, with later Christian additions | not checked |  |
| TJOS | Testament of Joseph | About 190–100 BC, with later Christian additions | not checked |  |
| TBEN | Testament of Benjamin | About 190–100 BC, with later Christian additions | not checked |  |
| ENOC3 | 3 Enoch (Hebrew Book of Enoch) | About AD 450–850; debated | not checked |  |
| AANDJ | Acts of Andrew (Gregory of Tours) | The lost Acts about AD 150–260; this summary about AD 590 | not checked |  |
| AJ00 | Antiquities, Preface | About AD 93–94, in Greek | agrees | <https://en.wikipedia.org/wiki/Josephus> and <https://www.britannica.com/question/What-did-Flavius-Josephus-write> |
| AJ01 | Antiquities, Book 1 | About AD 93–94, in Greek | agrees | <https://en.wikipedia.org/wiki/Josephus> and <https://www.britannica.com/question/What-did-Flavius-Josephus-write> |
| AJ02 | Antiquities, Book 2 | About AD 93–94, in Greek | agrees | <https://en.wikipedia.org/wiki/Josephus> and <https://www.britannica.com/question/What-did-Flavius-Josephus-write> |
| AJ03 | Antiquities, Book 3 | About AD 93–94, in Greek | agrees | <https://en.wikipedia.org/wiki/Josephus> and <https://www.britannica.com/question/What-did-Flavius-Josephus-write> |
| AJ04 | Antiquities, Book 4 | About AD 93–94, in Greek | agrees | <https://en.wikipedia.org/wiki/Josephus> and <https://www.britannica.com/question/What-did-Flavius-Josephus-write> |
| AJ05 | Antiquities, Book 5 | About AD 93–94, in Greek | agrees | <https://en.wikipedia.org/wiki/Josephus> and <https://www.britannica.com/question/What-did-Flavius-Josephus-write> |
| AJ06 | Antiquities, Book 6 | About AD 93–94, in Greek | agrees | <https://en.wikipedia.org/wiki/Josephus> and <https://www.britannica.com/question/What-did-Flavius-Josephus-write> |
| AJ07 | Antiquities, Book 7 | About AD 93–94, in Greek | agrees | <https://en.wikipedia.org/wiki/Josephus> and <https://www.britannica.com/question/What-did-Flavius-Josephus-write> |
| AJ08 | Antiquities, Book 8 | About AD 93–94, in Greek | agrees | <https://en.wikipedia.org/wiki/Josephus> and <https://www.britannica.com/question/What-did-Flavius-Josephus-write> |
| AJ09 | Antiquities, Book 9 | About AD 93–94, in Greek | agrees | <https://en.wikipedia.org/wiki/Josephus> and <https://www.britannica.com/question/What-did-Flavius-Josephus-write> |
| AJ10 | Antiquities, Book 10 | About AD 93–94, in Greek | agrees | <https://en.wikipedia.org/wiki/Josephus> and <https://www.britannica.com/question/What-did-Flavius-Josephus-write> |
| AJ11 | Antiquities, Book 11 | About AD 93–94, in Greek | agrees | <https://en.wikipedia.org/wiki/Josephus> and <https://www.britannica.com/question/What-did-Flavius-Josephus-write> |
| AJ12 | Antiquities, Book 12 | About AD 93–94, in Greek | agrees | <https://en.wikipedia.org/wiki/Josephus> and <https://www.britannica.com/question/What-did-Flavius-Josephus-write> |
| AJ13 | Antiquities, Book 13 | About AD 93–94, in Greek | agrees | <https://en.wikipedia.org/wiki/Josephus> and <https://www.britannica.com/question/What-did-Flavius-Josephus-write> |
| AJ14 | Antiquities, Book 14 | About AD 93–94, in Greek | agrees | <https://en.wikipedia.org/wiki/Josephus> and <https://www.britannica.com/question/What-did-Flavius-Josephus-write> |
| AJ15 | Antiquities, Book 15 | About AD 93–94, in Greek | agrees | <https://en.wikipedia.org/wiki/Josephus> and <https://www.britannica.com/question/What-did-Flavius-Josephus-write> |
| AJ16 | Antiquities, Book 16 | About AD 93–94, in Greek | agrees | <https://en.wikipedia.org/wiki/Josephus> and <https://www.britannica.com/question/What-did-Flavius-Josephus-write> |
| AJ17 | Antiquities, Book 17 | About AD 93–94, in Greek | agrees | <https://en.wikipedia.org/wiki/Josephus> and <https://www.britannica.com/question/What-did-Flavius-Josephus-write> |
| AJ18 | Antiquities, Book 18 | About AD 93–94, in Greek | agrees | <https://en.wikipedia.org/wiki/Josephus> and <https://www.britannica.com/question/What-did-Flavius-Josephus-write> |
| AJ19 | Antiquities, Book 19 | About AD 93–94, in Greek | agrees | <https://en.wikipedia.org/wiki/Josephus> and <https://www.britannica.com/question/What-did-Flavius-Josephus-write> |
| AJ20 | Antiquities, Book 20 | About AD 93–94, in Greek | agrees | <https://en.wikipedia.org/wiki/Josephus> and <https://www.britannica.com/question/What-did-Flavius-Josephus-write> |
| BJ00 | Jewish War, Preface | About AD 75–79; an earlier Aramaic version is lost | agrees | <https://en.wikipedia.org/wiki/Josephus> |
| BJ01 | Jewish War, Book 1 | About AD 75–79; an earlier Aramaic version is lost | agrees | <https://en.wikipedia.org/wiki/Josephus> |
| BJ02 | Jewish War, Book 2 | About AD 75–79; an earlier Aramaic version is lost | agrees | <https://en.wikipedia.org/wiki/Josephus> |
| BJ03 | Jewish War, Book 3 | About AD 75–79; an earlier Aramaic version is lost | agrees | <https://en.wikipedia.org/wiki/Josephus> |
| BJ04 | Jewish War, Book 4 | About AD 75–79; an earlier Aramaic version is lost | agrees | <https://en.wikipedia.org/wiki/Josephus> |
| BJ05 | Jewish War, Book 5 | About AD 75–79; an earlier Aramaic version is lost | agrees | <https://en.wikipedia.org/wiki/Josephus> |
| BJ06 | Jewish War, Book 6 | About AD 75–79; an earlier Aramaic version is lost | agrees | <https://en.wikipedia.org/wiki/Josephus> |
| BJ07 | Jewish War, Book 7 | About AD 75–79; an earlier Aramaic version is lost | agrees | <https://en.wikipedia.org/wiki/Josephus> |
| AP01 | Against Apion, Book 1 | About AD 94–100, after the Antiquities | agrees | <https://en.wikipedia.org/wiki/Josephus> |
| AP02 | Against Apion, Book 2 | About AD 94–100, after the Antiquities | agrees | <https://en.wikipedia.org/wiki/Josephus> |
| VITA | The Life of Josephus | About AD 94–100, added to the Antiquities | agrees | <https://en.wikipedia.org/wiki/Josephus> |

Only books have dates. People, places and individual events do not: no dated
source for them is bundled yet.
