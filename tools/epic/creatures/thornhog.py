#!/usr/bin/env python3
"""Roster foe (DASH), kind `thornhog`: the Pincushion (D4E, 2026-12-04). Taught in 1:manor_gardens; also on the
Observatory road and the forecourt road. 48x44 frames, anchor [24, 38], front / back / side (side faces right).

A housekeeper's pincushion that crawled off the sewing table: a round, too-heavy dome of black velvet with a plum
felt trim, stuck with dressmaker's pins and two pearl hatpins, on legs far too small for it; a tiny pointed face
with a pewter thimble over the snout and black buttons for eyes; a loose thread with the needle still on it trails
behind. It swallowed a light and it is sewn up in its belly. Drawing: thornhog_parts.py (parts, colours) and
thornhog_pose.py (a frame from a pose). Values follow the Curfew Keeper and the Doorman (BRIEF_D4E); no night_theme
remap, no baked long shadow.

The brain's names (luxel/enemies/thornhog/brain.gd reads them through the base draw and LxRosterAnim):
  routine  waddling, a hop in every step, the pins jiggling on each landing
  idle     standing (custom anim): it sniffs (the thimble lifts), holds, then shudders and the pins rattle; a blink.
           One stitch of the seam leaks an ember at rest (routine and idle)
  tell     startled up, it hunches and curls; the belly seam strains and its light leaks out (coral to gold); bristles
  commit   the rolling ball: the felt band with its dim seam and the pins turn round it, the hatpins ride round
  recover  a plain miss: sat back on its rump, dizzy, the belly seam gaping a little (open)
  stagger  flipped by Wick's dash: on its back, the belly split and blazing with the stolen light, legs paddling
And its own, picked by luxel/enemies/thornhog/draw.gd (views of the one sheet under the brain's names):
  brake    the miss: skidding half uncurled, legs thrown out, eyes spinning (commit while braking)
  bounce   it rolled over Wick: still half a ball, pins up, rattling, no light showing (recover after a hit: not open)
  crash    rolled into a wall or hedge: knocked onto its back, a hatpin flies off, button eyes crossed (stagger, crashed)
  dazzle   a garden lamp's glare: it rears up, paws over its eyes, the belly seam showing (stagger, dazzled)

  uv run --no-project --with pillow python tools/epic/creatures/thornhog.py [--concepts DIR]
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
from thornhog_parts import AX, AY, FH, FW, Pose, with_  # noqa: E402
from thornhog_pose import draw  # noqa: E402

DIRS = ("front", "back", "side")
COLS = 12
TAU = math.tau


def routine(d: str):
    """The waddle: two hops a cycle, each landing squashes it and jiggles the pins and hatpins; the snout low."""
    ms = [140.0] * 6
    poses = []
    for i in range(6):
        ph = i * TAU / 3.0                       # two steps (hops) per six frames
        up = i % 3 == 1
        land = i % 3 == 0
        poses.append(Pose(d=d, step=ph, bob=-1.0 if up else 0.0, sx=1.04 if land else 1.0, sy=0.96 if land else 1.0,
                          rattle=(1 + i // 3) if land else 0, wobble=(1.0 if i < 3 else -1.0) if land else 0.0,
                          sniff=-0.5 if up else 0.0, tail=(1.0 if i < 3 else -1.0), light=0.12))
    return ms, poses


def idle(d: str):
    """Standing: a long still; it sniffs (the thimble lifts, twice), holds with its nose up; then it shudders, the
    pins rattle and the hatpins wobble, and it blinks. Six frames (roster_anim_check)."""
    b = Pose(d=d, light=0.12)
    ms = [700.0, 110.0, 90.0, 420.0, 70.0, 90.0]
    poses = [b, with_(b, sniff=1.0, reach=0.5), with_(b, sniff=2.0, reach=0.5, eyes="shut"),
             with_(b, sniff=1.5, reach=0.5),
             with_(b, rattle=1, sx=1.03, sy=0.98, wobble=1.0, tail=1.0),
             with_(b, rattle=2, eyes="shut", wobble=-1.0, tail=-1.0)]
    return ms, poses


def tell(d: str):
    """Startled up; it hunches, tucks its face and curls; the seam strains and the swallowed light leaks out of it,
    coral then gold; the pins rise and it tightens (the draw code shivers it in the second half)."""
    ms = [70.0, 70.0, 75.0, 80.0, 90.0, 110.0]
    k = [(0.0, 1.3, 0.3, "wide", -2.0), (0.3, 1.0, 0.35, "wide", 0.0), (0.55, 1.1, 0.5, "open", 0.0),
         (0.82, 1.2, 0.65, "peek", 0.0), (1.0, 1.3, 0.85, "peek", 0.0), (1.0, 1.4, 1.0, "peek", 0.0)]
    poses = []
    for i, (c, br, lt, ey, bob) in enumerate(k):
        poses.append(Pose(d=d, curl=c, bristle=br, light=lt, eyes=ey, bob=bob, sniff=2.0 if i == 0 else 0.0,
                          rattle=(i - 3) if i >= 4 else 0, sx=(0.94 if i == 0 else (0.96 if i == 5 else 1.0)),
                          sy=(1.08 if i == 0 else (1.04 if i == 5 else 1.0)), tail=-1.0 if i == 0 else 0.0))
    return ms, poses


def commit(d: str):
    """The roll: a quarter turn a frame (the felt band and its seam, the pins and the hatpins go round), a bounce on
    its pins; the light stays dim (wine) while it rolls: warm and bright means open."""
    ms = [55.0] * 4
    return ms, [Pose(d=d, mode="ball", spin=0.4 + i * TAU / 4.0, light=0.28, bristle=1.0, bob=-1.0 if i % 2 else 0.0,
                     fx=("dust",) if i % 2 == 0 else ()) for i in range(4)]


def brake(d: str):
    """A plain miss: it skids half uncurled, the little legs thrown out, the snout popping out, eyes spinning."""
    ms = [75.0] * 4
    return ms, [Pose(d=d, curl=0.5 - 0.05 * i, splay=1.5, eyes="dizzy", light=0.22, bristle=0.6, rattle=1 + i % 2,
                     sx=1.08, sy=0.93, fx=("skid",)) for i in range(4)]


def recover(d: str):
    """Sat back on its rump after a miss, dizzy: the head lolls side to side, cold sparks circle it, the belly seam
    gapes a little (the 1x opening)."""
    ms = [170.0] * 4
    return ms, [Pose(d=d, mode="sit", light=0.7, eyes="dizzy", rock=(-1.0, 0.0, 1.0, 0.0)[i], wobble=(0, 1, 0, -1)[i],
                     kick=i * TAU / 4.0, fx=("stars",)) for i in range(4)]


def bounce(d: str):
    """It rolled over Wick: still half a ball, pins up and rattling, skidding back; no light shows (not open)."""
    ms = [150.0] * 4
    return ms, [Pose(d=d, curl=0.68, bristle=1.0, rattle=1 + i % 2, eyes="wide", light=0.0, sx=1.05 if i % 2 else 1.0,
                     sy=0.96 if i % 2 else 1.0, fx=("skid",) if i < 2 else ()) for i in range(4)]


def stagger(d: str):
    """Flipped by the dash: on its back, the belly seam split and blazing, four little legs paddling at nothing,
    rocking on its pins (the 2x opening)."""
    ms = [110.0] * 6
    return ms, [Pose(d=d, mode="back", light=1.0, kick=i * TAU / 6.0, rock=(1.0, 0.0, -1.0, -1.0, 0.0, 1.0)[i],
                     eyes="squeeze", rattle=1 + i % 2) for i in range(6)]


def crash(d: str):
    """Rolled into a wall: slammed onto its back (squashed flat), a bounce, a hatpin flying off; then limp and
    wedged on its shoulder, nose down, button eyes crossed, sparks circling, a leg twitching; a smaller glow than
    the flip's (the 1.5x opening against the flip's 2x)."""
    ms = [70.0, 90.0, 120.0, 240.0, 240.0, 240.0]
    b = Pose(d=d, mode="back", eyes="x", light=0.7)
    return ms, [with_(b, sx=1.14, sy=0.84, light=0.6, fx=("pin_fly",), t=0.15),
                with_(b, bob=-2.0, fx=("pin_fly",), t=0.5),
                with_(b, sx=1.06, sy=0.94, fx=("pin_fly",), t=0.9),
                with_(b, fx=("pin_gone", "stars"), kick=0.0, spin=0.0, tilt=-16.0, light=0.6),
                with_(b, fx=("pin_gone", "stars"), kick=0.6, spin=2.1, tilt=-16.0, light=0.6),
                with_(b, fx=("pin_gone", "stars"), kick=0.0, spin=4.2, tilt=-16.0, light=0.6)]


def dazzle(d: str):
    """A lamp's glare finds it: it rears up, throws its paws over its eyes and trembles; the belly seam shows
    (the 1.5x opening)."""
    ms = [60.0, 80.0, 100.0, 160.0, 900.0]
    b = Pose(d=d, mode="rear", light=0.75, bristle=-0.4)
    return ms, [Pose(d=d, mode="sit", eyes="wide", light=0.3), with_(b, paws=0.5, light=0.55),
                with_(b, paws=1.0), with_(b, paws=1.0, rattle=1), with_(b, paws=1.0, rattle=2)]


SCHED = [("routine", True, routine), ("tell", False, tell), ("commit", True, commit), ("recover", True, recover),
         ("stagger", True, stagger), ("idle", True, idle), ("brake", True, brake), ("bounce", True, bounce),
         ("crash", False, crash), ("dazzle", False, dazzle)]


def all_anims():
    out = []
    for name, loop, fn in SCHED:
        dirs, ms = {}, None
        for d in DIRS:
            ms, poses = fn(d)
            dirs[d] = poses
        out.append((name, loop, ms, dirs))
    return out


def export(out_dir: Path = ART_ENEMIES) -> dict:
    anims = all_anims()
    total = sum(len(ms) for (_, _, ms, _) in anims) * len(DIRS)
    rows = (total + COLS - 1) // COLS
    sheet = Image.new("RGBA", (COLS * FW, rows * FH), (0, 0, 0, 0))
    slot, aj, frames = 0, {}, {}
    for (name, loop, ms, dirs) in anims:
        dj = {}
        for d in DIRS:
            rects = []
            for i, p in enumerate(dirs[d]):
                fr = draw(p)
                x0, y0 = (slot % COLS) * FW, (slot // COLS) * FH
                slot += 1
                sheet.alpha_composite(fr, (x0, y0))
                rects.append([x0, y0, FW, FH])
                frames[(name, d, i)] = fr
            dj[d] = {"row": rects[0][1] // FH, "frames": len(rects), "ms": ms, "rects": rects}
        aj[name] = {"loop": loop, "frame": [FW, FH], "anchor": [AX, AY], "dirs": dj}
    assert_palette_clean(sheet, "thornhog")
    out_dir.mkdir(parents=True, exist_ok=True)
    sheet.save(out_dir / "thornhog.png")
    manifest = {
        "id": "thornhog", "name": "The Pincushion (Thornhog)", "version": 2, "palette": PAL,
        "sheet": "thornhog.png", "sheet_size": [sheet.width, sheet.height], "frame": [FW, FH], "anchor": [AX, AY],
        "directions": list(DIRS), "mirror_left": "side faces right; flip horizontally on anchor x for left",
        "animations": aj, "hit_radius": 10.0, "body_radius": 7.5, "body_centre": [24, 30],
    }
    (out_dir / "thornhog.json").write_text(json.dumps(manifest, indent=1) + "\n")
    print(f"[thornhog] {sheet.width}x{sheet.height} frames={slot} anims={len(aj)}")
    return frames


def concepts(out: Path) -> None:
    """Three thumbnails at final size (idle side + front, flat silhouette then filled) on the lawn, lit and dark."""
    from thornhog_preview import label, up
    cands = [("A THE PINCUSHION (kept): pins, two pearl hatpins, a thimble on its snout, button eyes", "pin"),
             ("B THE BOOT BRUSH: stiff bristles, a plain snout", "brush"),
             ("C THE CANDLE-BACK: snuffed candles all over it (dropped: the chandelet's language)", "wax")]
    tiles = []
    for name, st in cands:
        row = Image.new("RGBA", (FW * 6, FH), (52, 74, 82, 255))
        for i, d in enumerate(("side", "front")):
            fr = draw(Pose(d=d, style=st))
            sil = Image.new("RGBA", fr.size, (0, 0, 0, 0))
            sil.paste((13, 11, 30, 255), mask=fr.split()[3])
            row.alpha_composite(sil, (i * FW, 0))
            row.alpha_composite(fr, ((i + 2) * FW, 0))
            dark = Image.new("RGBA", fr.size, (26, 30, 52, 255))
            dark.alpha_composite(fr)
            row.paste(dark, ((i + 4) * FW, 0))
        tiles.append(label(up(row, 4), name))
    o = Image.new("RGBA", (tiles[0].width, sum(t.height for t in tiles)), (0, 0, 0, 255))
    y = 0
    for t in tiles:
        o.alpha_composite(t, (0, y))
        y += t.height
    out.mkdir(parents=True, exist_ok=True)
    o.save(out / "concepts.png")
    print("[thornhog] concepts ->", out / "concepts.png")


if __name__ == "__main__":
    if "--concepts" in sys.argv:
        concepts(Path(sys.argv[sys.argv.index("--concepts") + 1]))
    else:
        export()
