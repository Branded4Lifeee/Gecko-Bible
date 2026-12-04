#!/usr/bin/env python3
"""Build assets/map.json.gz from Natural Earth GeoJSON (public domain).

Usage: python3 tool/build_map.py FOLDER_WITH_GEOJSON

Keeps the coasts, rivers and lakes of the lands in the Bible, thinned.
"""

import gzip
import json
import sys
from pathlib import Path

# West, south, east, north.
BOX = (-10.0, 10.0, 65.0, 46.0)
LAYERS = {"coast": "ne_10m_coastline", "river": "ne_10m_rivers_lake_centerlines",
          "lake": "ne_10m_lakes"}
STEP = 0.02  # points closer than this many degrees are dropped


def lines(geometry):
    kind, points = geometry["type"], geometry["coordinates"]
    if kind == "LineString":
        yield points
    elif kind in ("MultiLineString", "Polygon"):
        yield from points
    elif kind == "MultiPolygon":
        for polygon in points:
            yield from polygon


def clipped(line):
    """The runs of a line inside the box, thinned."""
    run = []
    for index, (x, y, *_) in enumerate(line):
        if BOX[0] <= x <= BOX[2] and BOX[1] <= y <= BOX[3]:
            last = index == len(line) - 1
            if not run or last or abs(x - run[-1][0]) + abs(y - run[-1][1]) >= STEP:
                run.append((round(x, 3), round(y, 3)))
        else:
            if len(run) > 1:
                yield run
            run = []
    if len(run) > 1:
        yield run


def main():
    folder = Path(sys.argv[1])
    result = {}
    for layer, name in LAYERS.items():
        data = json.loads((folder / f"{name}.geojson").read_text(encoding="utf-8"))
        result[layer] = [
            [value for point in run for value in point]
            for feature in data["features"] if feature["geometry"]
            for line in lines(feature["geometry"])
            for run in clipped(line)
        ]
    target = Path(__file__).resolve().parent.parent / "assets" / "map.json.gz"
    target.write_bytes(gzip.compress(
        json.dumps(result, separators=(",", ":")).encode(), 9, mtime=0))
    print({k: len(v) for k, v in result.items()}, target.stat().st_size)


if __name__ == "__main__":
    main()
