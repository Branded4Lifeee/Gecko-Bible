"""The rites of the 1979 Book of Common Prayer that are read from the print
pages of the bcponline "BCP-Source" repository, and the groups they are shown in.

Each entry is (id, kind, name, [page files, in the order they are read]).
"""

import json
import re
from pathlib import Path

import bcp_print

PRAYERS = [
    ("prayers", "prayers", "Prayers", ["Misc/Prayers.html"]),
    ("thanksgivings", "prayers", "Thanksgivings", ["Misc/Thanksgivings.html"]),
]

CATECHISM = [
    ("catechism", "catechism", "An Outline of the Faith (the Catechism)", ["Misc/catechism.html"]),
]

PASTORAL = [
    ("confirmation", "pastoral", "Confirmation", ["PastoralOffices/concernconf.html", "PastoralOffices/confirmation.html"]),
    (
        "marriage",
        "pastoral",
        "The Celebration and Blessing of a Marriage",
        ["PastoralOffices/concernmarriage.html", "PastoralOffices/marriage.html", "PastoralOffices/adddirectmarriage.html"],
    ),
    ("marriage-order", "pastoral", "An Order for Marriage", ["PastoralOffices/an_order_for_marriage.html"]),
    ("marriage-civil", "pastoral", "The Blessing of a Civil Marriage", ["PastoralOffices/civilmarriage.html"]),
    (
        "birth",
        "pastoral",
        "A Thanksgiving for the Birth or Adoption of a Child",
        ["PastoralOffices/childthanks.html"],
    ),
    (
        "service-commitment",
        "pastoral",
        "A Form of Commitment to Christian Service",
        ["PastoralOffices/christianserv.html"],
    ),
    (
        "reconciliation",
        "pastoral",
        "The Reconciliation of a Penitent",
        ["PastoralOffices/concernreconciliation.html", "PastoralOffices/reconciliation.html"],
    ),
    ("sick", "pastoral", "Ministration to the Sick", ["PastoralOffices/ministration_to_the_sick.html"]),
    ("death", "pastoral", "Ministration at the Time of Death", ["PastoralOffices/death.html"]),
    (
        "burial-one",
        "pastoral",
        "The Burial of the Dead: Rite One",
        ["PastoralOffices/concernburial1.html", "PastoralOffices/BurialI.html"],
    ),
    (
        "burial-two",
        "pastoral",
        "The Burial of the Dead: Rite Two",
        ["PastoralOffices/concernburial2.html", "PastoralOffices/BurialII.html"],
    ),
    ("burial-order", "pastoral", "An Order for Burial", ["PastoralOffices/burialorder.html"]),
]

BAPTISM = [
    (
        "baptism",
        "baptism",
        "Holy Baptism",
        ["Baptism/concernbaptism.html", "Baptism/holybaptism.html", "Baptism/adddirectbaptism.html"],
    ),
]

EUCHARIST = [
    ("eucharist-one", "eucharist", "The Holy Eucharist: Rite One", ["HE/concernhe1.html", "HE/he1.html"]),
    ("eucharist-two", "eucharist", "The Holy Eucharist: Rite Two", ["HE/concernhe2.html", "HE/he2.html"]),
    ("eucharist-prayers", "eucharist", "The Prayers of the People", ["HE/pop.html"]),
    ("eucharist-alt-one", "eucharist", "Another Great Thanksgiving: Rite One", ["HE/he1-altgt.html"]),
    ("eucharist-alt-two", "eucharist", "Other Great Thanksgivings: Rite Two", ["HE/he2-altgt.html"]),
    ("penitential-one", "eucharist", "A Penitential Order: Rite One", ["HE/penord1.html"]),
    ("penitential-two", "eucharist", "A Penitential Order: Rite Two", ["HE/penord2.html"]),
    ("exhortation", "eucharist", "An Exhortation", ["HE/exhortation.html"]),
    ("decalogue-traditional", "eucharist", "The Decalogue: Traditional", ["HE/decaloguet.html"]),
    ("decalogue-contemporary", "eucharist", "The Decalogue: Contemporary", ["HE/decaloguec.html"]),
    ("offertory-one", "eucharist", "Offertory Sentences: Rite One", ["HE/offsenthe1.html"]),
    ("offertory-two", "eucharist", "Offertory Sentences: Rite Two", ["HE/offsenthe2.html"]),
    ("prefaces-one", "eucharist", "Proper Prefaces: Rite One", ["HE/pphe1.html"]),
    ("prefaces-two", "eucharist", "Proper Prefaces: Rite Two", ["HE/pphe2.html"]),
    ("communion-special", "eucharist", "Communion under Special Circumstances", ["HE/speccomm.html"]),
    ("eucharist-order", "eucharist", "An Order for Celebrating the Holy Eucharist", ["HE/ordhe.html"]),
    ("eucharist-directions", "eucharist", "Additional Directions for the Eucharist", ["HE/adddirect.html"]),
]

SPECIAL = [
    ("ash-wednesday", "special", "Ash Wednesday", ["SpecialDays/ashwed.html"]),
    ("palm-sunday", "special", "The Sunday of the Passion: Palm Sunday", ["SpecialDays/palmsunday.html"]),
    ("maundy-thursday", "special", "Maundy Thursday", ["SpecialDays/thursday.html"]),
    ("good-friday", "special", "Good Friday", ["SpecialDays/friday.html"]),
    ("holy-saturday", "special", "Holy Saturday", ["SpecialDays/saturday.html"]),
    (
        "easter-vigil",
        "special",
        "The Great Vigil of Easter",
        ["SpecialDays/concernvigil.html", "SpecialDays/EasterVigil.html"],
    ),
]

EPISCOPAL = [
    (
        "ordination-preface",
        "episcopal",
        "Preface to the Ordination Rites",
        ["EpiscopalServices/preface_to_the_ordination_rites.html"],
    ),
    (
        "ordination-deacon",
        "episcopal",
        "The Ordination of a Deacon",
        ["EpiscopalServices/concerning_the_service_deacon.html", "EpiscopalServices/ordination_of_a_deacon.html"],
    ),
    (
        "ordination-priest",
        "episcopal",
        "The Ordination of a Priest",
        ["EpiscopalServices/concerning_the_service_priest.html", "EpiscopalServices/ordination_of_a_priest.html"],
    ),
    (
        "ordination-bishop",
        "episcopal",
        "The Ordination of a Bishop",
        ["EpiscopalServices/concerning_the_ordination_of_a_bishop.html", "EpiscopalServices/ordination_of_a_bishop.html"],
    ),
    ("ordination-litany", "episcopal", "The Litany for Ordinations", ["EpiscopalServices/litany_for_ordinations.html"]),
    (
        "ordination-directions",
        "episcopal",
        "Additional Directions for Ordinations",
        ["EpiscopalServices/additional_directions_ordinations.html"],
    ),
    (
        "new-ministry",
        "episcopal",
        "Celebration of a New Ministry",
        ["EpiscopalServices/concerning_the_service_new_ministry.html", "EpiscopalServices/newministry.html", "EpiscopalServices/letter_of_institution.html"],
    ),
    (
        "church-dedication",
        "episcopal",
        "The Dedication and Consecration of a Church",
        [
            "EpiscopalServices/concerning_the_service - churchdedication.html",
            "EpiscopalServices/churchdedication.html",
            "EpiscopalServices/additional_directions_churchdedication.html",
        ],
    ),
]

SERVICES = PRAYERS + CATECHISM + PASTORAL + BAPTISM + EUCHARIST + SPECIAL + EPISCOPAL


def _plain(text):
    return re.sub(r"[^a-z]+", " ", text.lower()).strip()


def build(root, entry):
    """The service JSON (as text) for one entry."""
    sid, kind, name, files = entry
    items = []
    for n, file in enumerate(files):
        page = bcp_print.assign_speakers(bcp_print.page_items(Path(root) / file))
        if n == 0 and page and page[0]["kind"] == "heading":
            title = _plain(page[0]["text"])
            if title and (title in _plain(name) or _plain(name) in title):
                page = page[1:]
        items.extend(page)
    if kind == "catechism":
        for item in items:
            if item.get("speaker") == "officiant":
                item["kind"] = "question"
            elif item.get("speaker") == "people":
                item["kind"] = "answer"
            else:
                continue
            del item["speaker"]
        if items and items[0]["kind"] == "heading" and "outline" in items[0]["text"].lower():
            items = items[1:]
    body = {"sections": [{"key": "main", "items": items}]}
    return json.dumps(body, ensure_ascii=False, separators=(",", ":"))
