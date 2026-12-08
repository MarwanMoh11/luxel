#!/usr/bin/env python3
"""Kind `wax_waltzer` (D4J, 2026-12-04): the Chandelier's guests, two ball dancers melted into one candle, still
locked in a waltz hold. They rise out of the wax she pours, waltz on the spot, dip toward Wick (the tell), twirl down
their lane as a spinning top, reel dizzy, and melt back into a puddle when they die. The drawing is
wax_waltzer_parts.py; the brain's contract is docs/fullgame/compete/work/D4J_CHANDELIER.md (ART_CONTRACT B).

The sheet: 40x40 frames, anchor (20, 36), front / back / side (side faces right; the game mirrors it for left).
Every animation carries, per frame, where its flames are ("flames": [[x, y, size], ...] in frame pixels) so an
overlay can draw them above the dark where the sprite has them.

  uv run --no-project --with pillow python tools/epic/creatures/wax_waltzer.py
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from creature import ART_ENEMIES, PAL, assert_palette_clean  # noqa: E402
from wax_waltzer_parts import AX, AY, FH, FW, Pose, draw, with_  # noqa: E402

DIRS = ("front", "back", "side")
# per view: how the pair stands (spin), how far they turn to the camera (present), where their train runs (trail)
VIEW = {"front": (0.0, 40.0, 270.0), "back": (180.0, -40.0, 90.0), "side": (0.0, 0.0, 180.0)}
COLS = 16


def base(d: str) -> Pose:
    sp, pr, tr = VIEW[d]
    return Pose(spin=sp, present=pr, trail=tr)


# ------------------------------------------------------------------------------------------------------- schedule
def rise(d: str):
    """1.2 s out of a wax pool: the pool bulges, two wicks break the surface, the heads and shoulders push up,
    they straighten into the hold, and the flames catch (his first, then hers)."""
    b = base(d)
    ms = [150.0] * 8
    poses = [
        with_(b, rise=0.0, flames=(0.0, 0.0), extra={"bulge": 0.4}),
        with_(b, rise=0.0, flames=(0.0, 0.0), extra={"bulge": 1.0}),
        with_(b, rise=0.30, flames=(0.0, 0.0), eyes="shut", hold=0.0, melt=0.35, smoke=0.2),
        with_(b, rise=0.50, flames=(0.3, 0.0), eyes="shut", hold=0.0, melt=0.2, smoke=0.5),
        with_(b, rise=0.72, flames=(0.4, 0.3), eyes="down", hold=0.3, melt=0.08, bob=1.0),
        with_(b, rise=0.90, flames=(1.0, 0.4), eyes="open", hold=0.7, bob=0.5),
        with_(b, rise=1.0, flames=(1.3, 1.0), eyes="wide", hold=1.0, bob=-1.0),
        with_(b, rise=1.0, flames=(1.0, 1.0), eyes="open", hold=1.0),
    ]
    return ms, poses


def routine(d: str):
    """Waltzing on the spot, one-two-three: down on the one, up on two and three, turning a little each bar, the
    train swinging behind, her bead of wax running down."""
    b = base(d)
    ms = [150.0] * 6
    poses = []
    for i in range(6):
        beat = i % 3
        poses.append(with_(b, spin=b.spin + (-12.0, -5.0, 5.0, 12.0, 5.0, -5.0)[i], bob=(1.0, 0.0, -1.0)[beat],
                           sway=(0.0, 0.5, 1.0, 0.0, -0.5, -1.0)[i] * 0.0,
                           flames=(1.0 if i % 2 else 1.25, 1.25 if i % 2 else 1.0),
                           stream=((-0.6, 0.0) if i in (1, 2) else ((0.6, 0.0) if i in (4, 5) else (0.0, 0.0))),
                           drip=i / 5.0, eyes="open"))
    return ms, poses


def tic(d: str):
    """They bow to each other: they lean in, their heads dip together until the two flames touch and burn as one,
    hold it, and come back up."""
    b = base(d)
    ms = [160.0] * 5
    poses = [
        with_(b, bow=0.4, kiss=0.4, eyes="down"),
        with_(b, bow=0.9, kiss=0.8, eyes="shut"),
        with_(b, bow=1.0, kiss=1.0, eyes="shut", flames=(1.25, 1.25)),
        with_(b, bow=0.6, kiss=0.6, eyes="down"),
        with_(b, bow=0.0, kiss=0.0, eyes="open", bob=-1.0),
    ]
    return ms, poses


def tell(d: str):
    """0.6 s: he swings her into a deep dip toward Wick; both flames flare tall and light their crowns; their eyes
    go hot (the part that will hurt you is the whole pair coming at you)."""
    b = base(d)
    ms = [150.0] * 4
    poses = [
        with_(b, dip=0.35, flames=(1.3, 1.3), eyes="wide", lit_face=0.4, bob=-1.0),
        with_(b, dip=0.7, flames=(1.7, 1.5), eyes="hot", lit_face=0.7),
        with_(b, dip=1.0, flames=(1.8, 1.8), eyes="hot", lit_face=0.9, bob=1.0),
        with_(b, dip=1.0, flames=(2.0, 2.0), eyes="hot", lit_face=1.0, bob=1.0, shake=0.5),
    ]
    return ms, poses


def commit(d: str):
    """The twirl: a spinning top down the lane, 60 degrees a frame, the hem flung out into a disc, the flames
    streaming round."""
    ms = [50.0] * 6
    poses = []
    b = base(d)
    for i in range(6):
        a = b.spin + i * 60.0
        sx = -math.sin(math.radians(a))
        poses.append(with_(b, spin=a, present=0.0, flare=1.0, train=0.0, bob=-1.0, flames=(1.3, 1.3),
                           stream=(round(sx * 1.5), 0.5), eyes="hot", hold=1.0))
    return ms, poses


def recover(d: str):
    """Dizzy (open): the hold gone slack, heads lolling out from each other, wobbling on their puddle, the flames
    guttering down and catching again."""
    b = base(d)
    ms = [150.0] * 6
    poses = []
    for i in range(6):
        poses.append(with_(b, loll=(0.6, 1.0, 0.7, 0.4, 0.8, 1.0)[i], tilt=(-7.0, -3.0, 4.0, 8.0, 3.0, -4.0)[i],
                           hold=0.3, flames=((0.5, 1.0), (0.4, 0.5), (1.0, 0.4), (0.5, 0.5), (1.0, 1.0), (0.4, 1.0))[i],
                           eyes="dizzy", spin=b.spin + (10.0, 0.0, -10.0, -20.0, -10.0, 0.0)[i]))
    return ms, poses


def stagger(d: str):
    """War-cracked or Dawn-dazzled: jolted apart in the hold, heads thrown back, the wax split, the flames knocked
    down to embers, trembling."""
    b = base(d)
    ms = [120.0] * 4
    poses = []
    for i in range(4):
        poses.append(with_(b, loll=0.7, hold=0.6, crack=1.0, eyes="shut" if i % 2 == 0 else "wide",
                           flames=(0.4, 0.3) if i % 2 == 0 else (0.3, 0.4), shake=(1.0, -1.0, 0.5, -0.5)[i],
                           bob=-1.0 if i == 0 else 0.0))
    return ms, poses


def slide(d: str):
    """Skating downhill on their puddle while the floor leans: leaning back against it, the train streaming
    behind, the flames bent back."""
    b = base(d)
    ms = [200.0] * 2
    back = 1.0 if d == "side" else 0.0
    return ms, [with_(b, tilt=-9.0 * back, train=1.6, flames=(1.0, 1.25), stream=(-1.5 * back, 0.0), eyes="wide",
                      shake=0.0),
                with_(b, tilt=-11.0 * back, train=1.8, flames=(1.25, 1.0), stream=(-1.5 * back, 0.0), eyes="wide",
                      shake=1.0 if d != "side" else 0.0, bob=1.0)]


def melt(d: str):
    """Death: the flames gutter out to smoke, the hold falls, the heads run, they slump into one flat puddle."""
    b = base(d)
    ms = [100.0] * 6
    poses = [
        with_(b, flames=(0.4, 0.4), eyes="wide", hold=0.6, loll=0.5),
        with_(b, flames=(0.0, 0.3), smoke=0.0, eyes="shut", hold=0.2, melt=0.2, loll=0.6),
        with_(b, flames=(0.0, 0.0), smoke=0.25, eyes="shut", hold=0.0, melt=0.45),
        with_(b, flames=(0.0, 0.0), smoke=0.5, eyes="shut", hold=0.0, melt=0.7),
        with_(b, flames=(0.0, 0.0), smoke=0.75, eyes="shut", hold=0.0, melt=0.9),
        with_(b, rise=0.0, melt=0.7, flames=(0.0, 0.0), smoke=0.95),
    ]
    return ms, poses


ANIMS = [("rise", False, rise), ("routine", True, routine), ("tic", False, tic), ("tell", False, tell),
         ("commit", True, commit), ("recover", True, recover), ("stagger", True, stagger), ("slide", True, slide),
         ("melt", False, melt)]


def export(out_dir: Path = ART_ENEMIES) -> dict:
    cells = []
    anims_json: dict = {}
    for name, loop, fn in ANIMS:
        dirs_json = {}
        for d in DIRS:
            ms, poses = fn(d)
            rects, flames = [], []
            for p in poses:
                im, fl = draw(p)
                idx = len(cells)
                cells.append(im)
                rects.append([(idx % COLS) * FW, (idx // COLS) * FH, FW, FH])
                flames.append(fl)
            dirs_json[d] = {"row": rects[0][1] // FH, "frames": len(poses), "ms": ms, "rects": rects, "flames": flames}
        anims_json[name] = {"loop": loop, "frame": [FW, FH], "anchor": [AX, AY], "dirs": dirs_json}
    rows = (len(cells) + COLS - 1) // COLS
    sheet = Image.new("RGBA", (COLS * FW, rows * FH), (0, 0, 0, 0))
    for i, im in enumerate(cells):
        sheet.alpha_composite(im, ((i % COLS) * FW, (i // COLS) * FH))
    assert_palette_clean(sheet, "wax_waltzer")
    out_dir.mkdir(parents=True, exist_ok=True)
    sheet.save(out_dir / "wax_waltzer.png")
    manifest = {"id": "wax_waltzer", "name": "Wax Waltzers", "version": 1, "palette": PAL, "sheet": "wax_waltzer.png",
                "sheet_size": [sheet.width, sheet.height], "frame": [FW, FH], "anchor": [AX, AY],
                "directions": list(DIRS), "mirror_left": "side faces right; flip horizontally on anchor x for left",
                "animations": anims_json, "hit_radius": 10.0, "body_radius": 7.0, "body_centre": [20, 24]}
    (out_dir / "wax_waltzer.json").write_text(json.dumps(manifest, indent=1) + "\n")
    print(f"wax_waltzer: {sheet.width}x{sheet.height}, {len(cells)} frames")
    return manifest


if __name__ == "__main__":
    export()
