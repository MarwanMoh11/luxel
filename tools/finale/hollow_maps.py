"""The Hollow under the Bell: the five room maps (1:hollow_r1 .. 1:hollow_r5).

Each room is carved out of solid tar-rock by a few soft shapes (ellipses, rectangles), so the caves read organic, not
boxed. Writes luxel/islands/1/hollow_r<N>.map. Positions used by the room JSONs live in hollow_rooms.py.
Run: python3 tools/finale/hollow_maps.py   (prints each map)
"""
from __future__ import annotations

import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "luxel" / "islands" / "1"


def carve(w: int, h: int, shapes: list[tuple], paths: list[tuple[int, int]]) -> list[str]:
    g = [["#"] * w for _ in range(h)]
    for s in shapes:
        kind = s[0]
        if kind == "e":  # ellipse: centre (tile units, cell centres), radii
            _, cx, cy, rx, ry = s
            for y in range(h):
                for x in range(w):
                    if ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1.0:
                        g[y][x] = "."
        elif kind == "r":  # rectangle x0, y0, x1, y1 inclusive
            _, x0, y0, x1, y1 = s
            for y in range(y0, y1 + 1):
                for x in range(x0, x1 + 1):
                    g[y][x] = "."
        elif kind == "w":  # wall rectangle (put rock back)
            _, x0, y0, x1, y1 = s
            for y in range(y0, y1 + 1):
                for x in range(x0, x1 + 1):
                    g[y][x] = "#"
    for (x, y) in paths:
        g[y][x] = ","
    # the outer ring is always rock (exits are the only openings)
    for y in range(h):
        for x in range(w):
            if (x in (0, w - 1) or y in (0, h - 1)) and g[y][x] != ",":
                g[y][x] = "#"
    return ["".join(r) for r in g]


ROOMS: dict[str, tuple[int, int, list[tuple], list[tuple[int, int]]]] = {
    # r1 "where he fell": a round cave under the shaft, a neck choked by tar roots, a small chamber, out east.
    "hollow_r1": (22, 13, [
        ("e", 8.0, 6.6, 6.6, 4.9),
        ("r", 13, 6, 16, 8),
        ("e", 18.6, 7.2, 2.9, 3.1),
        ("r", 19, 6, 21, 8),
    ], [(21, 6), (21, 7), (21, 8)]),
    # r2 "the larder": a long low gallery of hanging jars; in from the west, the way on is a gullet in the north wall.
    "hollow_r2": (24, 14, [
        ("e", 12.0, 8.2, 10.4, 4.7),
        ("r", 0, 8, 3, 10),
        ("r", 11, 2, 13, 5),
    ], [(0, 8), (0, 9), (0, 10), (11, 0), (12, 0), (13, 0), (11, 1), (12, 1), (13, 1)]),
    # r3 "the eye": a long hall under a continuous north wall where his eye watches from a fissure; bell causeway below.
    "hollow_r3": (28, 13, [
        ("e", 14.0, 6.6, 12.6, 4.3),
        ("w", 0, 0, 27, 2),
        ("r", 12, 9, 14, 12),
        ("r", 25, 5, 27, 7),
    ], [(12, 12), (13, 12), (14, 12), (27, 5), (27, 6), (27, 7)]),
    # r4 "the dead bells": a round floor of fallen bells; in from the west, the way on (east) sealed by a tar membrane.
    "hollow_r4": (24, 15, [
        ("e", 11.6, 7.6, 9.6, 5.6),
        ("r", 0, 7, 3, 9),
        ("r", 19, 6, 23, 8),
    ], [(0, 7), (0, 8), (0, 9), (23, 6), (23, 7), (23, 8)]),
    # r5 "the gullet": the hoard. An open floor (SKYFALL's first arena, 20 x 12 tiles clear); in from the south-west.
    "hollow_r5": (30, 20, [
        ("e", 15.0, 10.6, 13.6, 8.6),
        ("r", 4, 5, 25, 17),
        ("r", 0, 14, 5, 16),
    ], [(0, 14), (0, 15), (0, 16)]),
}


def main() -> None:
    for rid, (w, h, shapes, paths) in ROOMS.items():
        rows = carve(w, h, shapes, paths)
        (OUT / f"{rid}.map").write_text("\n".join(rows) + "\n")
        print(rid, w, h)
        print("\n".join(rows))


if __name__ == "__main__":
    main()
