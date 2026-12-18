"""The Arcade's arena for the OpenGame jam: "Relight the night" (docs/fullgame/opengame/BRIEF_ARCADE_REDO.md).

Writes luxel/arcade/world/arena_ground.png (painted by the in-jam Bell Isle painter, tools/epic/themes/bell_isle.py)
and luxel/arcade/world/arena.json: the map size, Wick's spawn, the lamps, the props (from Bell Isle's own prop
sheets) and the walk grid (4 px cells, base64; bit 1 land, 2 blocked for walkers, 4 blocks shots).

The island: one open lawn in the night sky, a sundial plaza in the middle, four paved roads out to its edges, rings
of packed-earth paths between the lamps, copses and hedges that cut the lawn into lanes, a pond. Everything is laid
out from a fixed seed, so a run of this script gives the same files.

Run from the project root:  uv run --no-project --with pillow --with numpy python tools/arcade/arena_gen.py [preview.png]
"""
from __future__ import annotations

import base64
import json
import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "epic"))

from themes import bell_isle as bi  # noqa: E402
from themes import bell_isle_beacons as beacon_feet  # noqa: E402
from themes import bell_isle_sky as sky  # noqa: E402
from themes.base import buf_to_image  # noqa: E402

TS = 16
COLS, ROWS = 84, 60  # tiles: 1344 x 960 px
W, H = COLS * TS, ROWS * TS
CX, CY = W / 2, H / 2 + 16  # the plaza's centre
CELL = 4
SEED = 7031

OUT_DIR = ROOT / "luxel" / "arcade" / "world"
PROPS_JSON = ROOT / "luxel" / "art" / "props" / "island1_scenery.json"
LAMP_JSON = ROOT / "luxel" / "art" / "props" / "island1_props.json"

# Lamps: around the plaza and out on the lawn (px). Each gets a small paved footing.
LAMPS = [
    (CX - 120, CY - 64), (CX + 120, CY - 64), (CX - 120, CY + 80), (CX + 120, CY + 80),
    (CX - 330, CY - 210), (CX + 330, CY - 210), (CX - 330, CY + 230), (CX + 330, CY + 230),
    (CX, CY - 300), (CX, CY + 330), (CX - 470, CY + 10), (CX + 470, CY + 10),
]
# Copses (woods), as (cx, cy, rx, ry) in px, and hedge runs as polylines in px.
COPSES = [
    (CX - 250, CY - 90, 46, 30), (CX + 250, CY - 100, 50, 28), (CX - 230, CY + 160, 40, 32),
    (CX + 240, CY + 170, 44, 30), (CX - 430, CY - 170, 52, 36), (CX + 440, CY - 150, 48, 40),
    (CX - 120, CY - 250, 40, 26), (CX + 150, CY + 290, 44, 28),
]
HEDGES = [
    [(CX - 400, CY + 110), (CX - 330, CY + 120)], [(CX + 340, CY + 100), (CX + 410, CY + 92)],
    [(CX - 40, CY - 200), (CX + 40, CY - 200)],
]
POND = (CX + 120, CY - 250, 56, 30)


def island_mask() -> np.ndarray:
    """The island's outline per tile: an ellipse with a slow wobble (True = land)."""
    rng = random.Random(SEED)
    phases = [rng.uniform(0, math.tau) for _ in range(4)]
    m = np.zeros((ROWS, COLS), bool)
    for r in range(ROWS):
        for c in range(COLS):
            x = (c + 0.5) * TS - CX
            y = (r + 0.5) * TS - CY
            a = math.atan2(y, x)
            wob = 1.0 + 0.05 * math.sin(3 * a + phases[0]) + 0.035 * math.sin(5 * a + phases[1]) \
                + 0.02 * math.sin(9 * a + phases[2])
            rx, ry = 600.0 * wob, 410.0 * wob
            m[r, c] = (x / rx) ** 2 + (y / ry) ** 2 <= 1.0
    return m


def ellipse_tiles(cx: float, cy: float, rx: float, ry: float) -> list[tuple[int, int]]:
    out = []
    for r in range(ROWS):
        for c in range(COLS):
            x = (c + 0.5) * TS - cx
            y = (r + 0.5) * TS - cy
            if (x / rx) ** 2 + (y / ry) ** 2 <= 1.0:
                out.append((r, c))
    return out


def line_tiles(pts: list[tuple[float, float]], half: float) -> list[tuple[int, int]]:
    out = set()
    for (ax, ay), (bx, by) in zip(pts, pts[1:]):
        n = int(max(abs(bx - ax), abs(by - ay)) / 4) + 1
        for k in range(n + 1):
            x = ax + (bx - ax) * k / n
            y = ay + (by - ay) * k / n
            for r in range(int((y - half) // TS), int((y + half) // TS) + 1):
                for c in range(int((x - half) // TS), int((x + half) // TS) + 1):
                    out.add((r, c))
    return sorted(out)


def runs(tiles: list[tuple[int, int]]) -> list[list[int]]:
    """Tiles as the painter's per-class runs: [row, col0, col1]."""
    by_row: dict[int, list[int]] = {}
    for r, c in tiles:
        if 0 <= r < ROWS and 0 <= c < COLS:
            by_row.setdefault(r, []).append(c)
    out = []
    for r, cs in sorted(by_row.items()):
        cs = sorted(set(cs))
        a = b = cs[0]
        for c in cs[1:]:
            if c == b + 1:
                b = c
            else:
                out.append([r, a, b])
                a = b = c
        out.append([r, a, b])
    return out


def build_grid() -> tuple[list[list[str]], dict]:
    land = island_mask()
    grid = [["ground" if land[r, c] else "void" for c in range(COLS)] for r in range(ROWS)]
    tiles: dict[str, list[tuple[int, int]]] = {"coast": [], "woods": [], "hedge": [], "pond": [], "bowl_paving": []}
    # the coast: land tiles next to the sky
    for r in range(ROWS):
        for c in range(COLS):
            if not land[r, c]:
                continue
            edge = any(not (0 <= r + dr < ROWS and 0 <= c + dc < COLS and land[r + dr, c + dc])
                       for dr in (-1, 0, 1) for dc in (-1, 0, 1))
            if edge:
                grid[r][c] = "wall"
                tiles["coast"].append((r, c))
    for cx, cy, rx, ry in COPSES:
        for r, c in ellipse_tiles(cx, cy, rx, ry):
            if land[r, c] and grid[r][c] == "ground":
                grid[r][c] = "wall"
                tiles["woods"].append((r, c))
    for pts in HEDGES:
        for r, c in line_tiles(pts, 6):
            if land[r, c] and grid[r][c] == "ground":
                grid[r][c] = "wall"
                tiles["hedge"].append((r, c))
    px, py, prx, pry = POND
    for r, c in ellipse_tiles(px, py, prx, pry):
        if land[r, c] and grid[r][c] == "ground":
            grid[r][c] = "water"
            tiles["pond"].append((r, c))
    for r, c in ellipse_tiles(CX, CY, 84, 84):
        if grid[r][c] == "ground":
            tiles["bowl_paving"].append((r, c))
    # roads: four dressed roads out of the plaza, earth paths ringing the lamps
    main = {
        "n": [[CX, CY - 70], [CX - 10, CY - 170], [CX, CY - 300], [CX + 6, CY - 370]],
        "s": [[CX, CY + 70], [CX + 12, CY + 200], [CX, CY + 330], [CX - 6, CY + 380]],
        "w": [[CX - 70, CY], [CX - 220, CY + 14], [CX - 470, CY + 10], [CX - 520, CY + 6]],
        "e": [[CX + 70, CY], [CX + 230, CY - 10], [CX + 470, CY + 10], [CX + 520, CY + 12]],
    }
    side = {
        "inner": [[CX - 120, CY - 64], [CX, CY - 116], [CX + 120, CY - 64], [CX + 150, CY + 10],
                  [CX + 120, CY + 80], [CX, CY + 130], [CX - 120, CY + 80], [CX - 150, CY + 10],
                  [CX - 120, CY - 64]],
        "nw": [[CX - 470, CY + 10], [CX - 420, CY - 110], [CX - 330, CY - 210], [CX - 200, CY - 270], [CX, CY - 300]],
        "ne": [[CX, CY - 300], [CX + 200, CY - 280], [CX + 330, CY - 210], [CX + 420, CY - 100], [CX + 470, CY + 10]],
        "se": [[CX + 470, CY + 10], [CX + 430, CY + 140], [CX + 330, CY + 230], [CX + 180, CY + 310], [CX, CY + 330]],
        "sw": [[CX, CY + 330], [CX - 180, CY + 310], [CX - 330, CY + 230], [CX - 430, CY + 140], [CX - 470, CY + 10]],
    }
    feats = {
        "sundial": {"centre": [CX, CY], "radius": 60, "gnomon": [CX, CY - 22]},
        "bowl": {"centre": [CX, CY], "paving_r": 74},
        "beacon_terraces": {f"lamp{i}": [x, y + 2] for i, (x, y) in enumerate(LAMPS)},
        "moon": [W - 120, 60],
    }
    plan = {"main_roads": main, "side_roads": side, "road_widths_px": {"main": 30, "side": 18},
            "features": feats, "tiles": {k: runs(v) for k, v in tiles.items()}}
    return grid, {"ground_plan": plan, "interactables": []}


def paint(grid: list[list[str]], meta: dict):
    """bell_isle.BellIslePainter.paint_buffer, step by step, keeping its context for the walk grid."""
    C = bi._setup(grid, TS, meta)
    sky.paint_sky(C)
    sky.paint_clouds(C)
    sky.paint_stars(C)
    sky.paint_moon(C)
    sky.paint_islets(C)
    C.sky_buf = C.buf.copy()
    bi.paint_lawn(C)
    bi.paint_roads(C)
    bi.paint_floors(C)
    bi.paint_bowl(C)
    bi.paint_water(C)
    bi.paint_walls(C)
    feet = beacon_feet.paint_footings(C, C.meta)
    C.lawn_mask = C.land & ~C.wallvis & ~C.water & ~C.bridge & ~C.main_road & ~C.side_road & ~C.bowl_floor \
        & ~C.px("court_paving") & ~C.px("glass_floor") & ~C.px("launch_pad") & ~C.px("foundry_stair") & ~feet
    bi.lawn_details(C)
    bi.paint_shadows(C)  # paint_narrows was removed from bell_isle.py (NATURALEDGE, Dec 17)
    bi.paint_bridges(C)
    bi.paint_edges(C)
    sky.paint_skirt(C)
    return C


def place_props(rng: random.Random, walk: np.ndarray, C) -> list[dict]:
    """Bell Isle scenery on the lawn: a few landmarks, benches by the plaza, flower beds by the paths, lanterns."""
    sheet = json.loads(PROPS_JSON.read_text())["props"]
    props: list[dict] = []

    def add(name: str, x: float, y: float, foot: tuple[int, int], shots: bool = False) -> None:
        props.append({"sheet": "island1_scenery", "name": name, "pos": [round(x), round(y)],
                      "foot": list(foot), "shots": shots})

    add("sundial_pillar", CX, CY + 6, (14, 6), True)
    for dx, dy in ((-46, -40), (46, -40), (-46, 52), (46, 52)):
        add("stone_bench", CX + dx, CY + dy, (18, 4))
    for i, (x, y) in enumerate([(CX - 300, CY - 40), (CX + 300, CY + 40), (CX - 60, CY + 220),
                                (CX + 60, CY - 160), (CX - 380, CY + 200), (CX + 380, CY - 260)]):
        add("flower_bed_warm" if i % 2 == 0 else "flower_bed_cool", x, y, (0, 0))
    for x, y in [(CX - 180, CY - 150), (CX + 190, CY + 70), (CX - 200, CY + 60), (CX + 180, CY - 170),
                 (CX - 520, CY - 60), (CX + 520, CY + 100)]:
        add("mossy_column" if (x + y) % 3 else "broken_column", x, y, (10, 6), True)
    for x, y in [(CX - 300, CY + 330), (CX + 300, CY - 320), (CX - 400, CY - 300), (CX + 420, CY + 290)]:
        add(rng.choice(["orchard_tree_warm", "orchard_tree_bloom"]), x, y, (12, 6), True)
    add("weeping_willow", POND[0] - 80, POND[1] + 10, (14, 6), True)
    for x, y in [(CX - 70, CY - 280), (CX + 80, CY + 300)]:
        add("stone_lantern_garden", x, y, (8, 4), True)
    keep = []
    for p in props:  # never on a wall, the water or a road (the beds may stand by them)
        x, y = p["pos"]
        if 0 <= y < H and 0 <= x < W and walk[int(y), int(x)]:
            keep.append(p)
    for p in keep:
        p["frames"] = int(sheet[p["name"]]["frames"])
    return keep


def main() -> None:
    grid, meta = build_grid()
    C = paint(grid, meta)
    im = buf_to_image(C.buf)
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    im.save(OUT_DIR / "arena_ground.png")
    walk = C.land & ~C.wallvis & ~C.water & ~C.water_t
    rng = random.Random(SEED)
    props = place_props(rng, walk, C)
    cols, rows = W // CELL, H // CELL
    cells = np.zeros((rows, cols), np.uint8)
    sub = walk[: rows * CELL, : cols * CELL].reshape(rows, CELL, cols, CELL)
    centre = sub[:, CELL // 2, :, CELL // 2]
    cells[centre] |= 1
    cells[~centre] |= 2
    trees = (C.woods_vis if hasattr(C, "woods_vis") else np.zeros((H, W), bool))
    tsub = trees[: rows * CELL, : cols * CELL].reshape(rows, CELL, cols, CELL)
    cells[tsub[:, CELL // 2, :, CELL // 2]] |= 4
    for p in props:
        fw, fh = p["foot"]
        if fw <= 0:
            continue
        x, y = p["pos"]
        c0, c1 = int((x - fw / 2) // CELL), int((x + fw / 2) // CELL)
        r0, r1 = int((y - fh) // CELL), int(y // CELL)
        cells[r0:r1 + 1, c0:c1 + 1] |= 2 | (4 if p["shots"] else 0)
    lamps = []
    for x, y in LAMPS:
        lamps.append({"pos": [round(x), round(y)]})
        c, r = int(x // CELL), int(y // CELL)
        cells[r - 1:r + 1, c - 1:c + 1] |= 2  # the post
    data = {
        "about": "Generated by tools/arcade/arena_gen.py; never edit by hand.",
        "map_size": [W, H], "spawn": [round(CX), round(CY + 40)], "cell": CELL, "cols": cols, "rows": rows,
        "cells": base64.b64encode(cells.tobytes()).decode(), "lamps": lamps, "props": props,
    }
    (OUT_DIR / "arena.json").write_text(json.dumps(data, indent=1))
    if len(sys.argv) > 1:
        prev = im.convert("RGBA")
        from PIL import ImageDraw
        d = ImageDraw.Draw(prev)
        for x, y in LAMPS:
            d.rectangle([x - 3, y - 20, x + 3, y], outline=(255, 217, 140))
        for p in props:
            x, y = p["pos"]
            d.rectangle([x - 6, y - 12, x + 6, y], outline=(236, 159, 168))
        prev.save(sys.argv[1])
    print("arena", W, H, "lamps", len(lamps), "props", len(props), "walkable %.0f%%" % (100 * (cells & 1).mean()))


if __name__ == "__main__":
    main()
