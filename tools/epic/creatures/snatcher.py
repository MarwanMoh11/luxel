#!/usr/bin/env python3
"""Kind `snatcher`: the Collector (D4E, 2026-12-04), the Light Thief that takes Pip and the thrown lantern.

A thin magpie, all angles and sudden stops, that wears what it steals: lamp glass strung on a thread round its neck,
the only warm light on it, and a shard of a lamp's chimney hanging in the middle like a pendant. Its bill is a long
hooked mask, its toes are fingers far too long with pale nails, its tail is long, forked and frayed. It counts its
glass: the head dips, the bill taps each bead and the bead lights; the last is the shard; then the head snaps up and
cocks. The drawing is snatcher_parts.py (side) and snatcher_views.py (front, back, a frame).

The sheet keeps the brain's frame (48x44, anchor 24,34), directions (front / back / side, side faces right) and
names (routine, tell, commit, recover, stagger) and adds its own, picked by luxel/enemies/snatcher/snatcher_draw.gd:
  hop        moving on foot between perches (wing flick, tail bob)       flit       flying away from Wick (shy)
  carry      flying off with the lantern in its fingers                   baffled    the lantern lost: open, dimmed
  gulp       a bolt swallowed (its glass flares)                          pip_carry  flying with Pip in its fingers
  pip_perch  on a perch with Pip held down, peering at its prize
`recover` is the grab: hanging on the lantern's bail, tugging, wings beating. `commit` is the dive at the light.

  uv run --no-project --with pillow python tools/epic/creatures/snatcher.py
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from creature import ART_ENEMIES, PAL, assert_palette_clean  # noqa: E402
from snatcher_parts import AX, AY, FH, FW, Pose, with_  # noqa: E402
from snatcher_views import draw  # noqa: E402

DIRS = ("front", "back", "side")
COLS = 16
R = Pose()


def _d(p: Pose, d: str) -> Pose:
    return with_(p, d=d)


# ------------------------------------------------------------------------------------------------------- schedule
def routine():
    """On its perch: still; a look round; it counts its glass, bead by bead, the shard last; the head snaps up and
    cocks; a blink; the tail flicks; the long fingers flex."""
    ms = [700, 280, 70, 170, 170, 170, 260, 70, 520, 280, 80, 90, 230, 200]
    c = with_(R, feet="lift")
    poses = [R, with_(R, cock=-1, head=(1, -1)), with_(c, dip=0.6, count=0, glass=0.2), with_(c, dip=1, count=0),
             with_(c, dip=1, count=1, head=(0.5, 0)), with_(c, dip=1, count=2), with_(c, dip=1, count=3, beak=0.3),
             with_(R, cock=-1, head=(1, -1), eye="wide", glass=0.9), with_(R, cock=-1, head=(1, -1), glass=0.6),
             with_(R, cock=1, glass=0.5), with_(R, eye="shut", glass=0.4), with_(R, tail=10, fan=0.4),
             with_(R, feet="lift", finger=1.0), R]
    return ms, poses


def hop():
    return [150, 150], [with_(R, tail=6), with_(R, wing="spread", wa=24, tail=12, fan=0.3, head=(1, 0))]


def tell():
    """The spring at the light: it sinks, the wings come half open, the fingers lift and spread toward the lantern,
    and every bead it wears flares as if the light were already its."""
    b = with_(R, eye="wide", cock=-1)
    ms = [90, 100, 110, 140]
    return ms, [with_(b, crouch=0.35, glass=0.7, head=(1, -1)),
                with_(b, crouch=0.7, wing="spread", wa=30, feet="splay", finger=0.5, beak=0.4, glass=0.9, tail=6),
                with_(b, crouch=1.0, wing="spread", wa=62, feet="splay", finger=1.0, beak=0.9, glass=1.0, tail=12,
                      fan=0.5, head=(1.5, 0)),
                with_(b, crouch=1.0, wing="spread", wa=70, feet="splay", finger=1.0, beak=1.0, glass=1.0, tail=14,
                      fan=0.6, head=(2, 0), pitch=-30)]


def commit():
    """The dive: thrown long and low, wings swept back, the fingers thrust out ahead of it."""
    b = with_(R, alt=7, pitch=2, wing="swept", feet="reach", finger=1.0, beak=0.5, eye="wide", glass=1.0, streak=1.0,
              tail=-6)
    return [70, 70, 70, 70], [with_(b, wa=-4), with_(b, wa=4, streak=0.7), with_(b, wa=8, bob=-1), with_(b, wa=0, streak=0.85)]


def recover():
    """The grab: hanging off the lantern's bail, leaning back, wings beating, the fingers locked on it."""
    b = with_(R, alt=6, pitch=-52, wing="spread", feet="grab", finger=0.3, beak=0.3, eye="narrow", glass=1.0, tail=-10)
    return [90, 90, 90, 90], [with_(b, wa=78), with_(b, wa=25, bob=1), with_(b, wa=-34, bob=1), with_(b, wa=20)]


def stagger():
    """Struck: knocked back, eyes rolling, feathers out, the glass rattling dark and bright."""
    b = with_(R, ruff=1.0, eye="roll", beak=0.8, pitch=-56, head=(-2, -1), wing="droop", wa=20, fan=0.8)
    lo = ((-9, -6, "deep"), (8, -9, "plum"), (-6, 4, "night"), (10, 2, "deep"))
    out = []
    for i, k in enumerate((0.4, 0.7, 1.0, 1.25, 1.4)):
        loose = tuple((round(x * k), round(y * k + i * 0.8), c) for (x, y, c) in lo[: 2 + min(i, 2)])
        out.append(with_(b, loose=loose, glass=0.2 if i % 2 else 0.85, head=(-2 + i * 0.4, -1), cock=1 if i % 2 else -1,
                         eye="roll" if i < 4 else "narrow"))
    return [80, 90, 100, 95, 90], out


def flit():
    b = with_(R, alt=5, pitch=-10, wing="spread", feet="tuck", tail=-2, glass=0.35)
    return [80, 80, 80, 80], [with_(b, wa=72), with_(b, wa=22, bob=1), with_(b, wa=-36, bob=1), with_(b, wa=12)]


def carry():
    """Away with the lantern: heavy wingbeats, the fingers locked round its bail, the head up, eyes narrowed,
    the beads warm in the light of what it has."""
    b = with_(R, alt=4, pitch=-24, wing="spread", feet="clutch", tail=-4, glass=0.95, eye="narrow", cock=-1,
              extra={"reach": 5.5})
    return [110, 110, 110, 110], [with_(b, wa=82), with_(b, wa=30, bob=1), with_(b, wa=-42, bob=2), with_(b, wa=18, bob=1)]


def baffled():
    """The light gone from its fingers: down on the ground, wings hanging open (the belly bare), feathers up, bill
    agape, its glass gone dark; the head jerks this way and that."""
    b = with_(R, wing="droop", ruff=1.0, beak=1.0, eye="wide", glass=0.0, fan=1.0, pitch=-22, tail=-12, crouch=0.4)
    return [130, 130, 130, 130], [with_(b, head=(-2, -3), cock=-1), with_(b, head=(0, -2), cock=1, beak=0.7, wa=-8),
                                  with_(b, head=(-1, -4), cock=-1), with_(b, head=(0, -2), cock=1, wa=-8)]


def gulp():
    return [60, 100, 120], [with_(R, beak=1.0, eye="wide", head=(1, -1)),
                            with_(R, gulp=0.3, ruff=0.4, glass=1.0, eye="wide"),
                            with_(R, gulp=1.0, glass=0.8, eye="narrow", cock=-1)]


def pip_carry():
    """Pip in its fingers, flying: Pip hangs below it (the companion is drawn there by its own code)."""
    b = with_(R, alt=1, pitch=-18, wing="spread", feet="clutch", tail=-2, glass=0.8, eye="narrow", cock=-1,
              extra={"reach": 5.5})
    return [85, 85, 85, 85], [with_(b, wa=78), with_(b, wa=24, bob=1), with_(b, wa=-38, bob=1), with_(b, wa=14)]


def pip_perch():
    """On a perch with Pip held down under its long fingers: it bends to peer at its prize, nudges it, then snaps
    up to watch Wick; Pip's light catches in its glass."""
    b = with_(R, feet="pin", pitch=-34, glass=0.5)
    return [600, 300, 160, 500, 200, 300], [b, with_(b, dip=0.7, cock=1), with_(b, dip=1.0, beak=0.4),
                                            with_(b, cock=-1, eye="wide", head=(1, -1)), with_(b, glass=1.0, cock=-1),
                                            with_(b, glass=0.6)]


ANIMS = (("routine", True, routine), ("tell", False, tell), ("commit", True, commit), ("recover", True, recover),
         ("stagger", False, stagger), ("hop", True, hop), ("flit", True, flit), ("carry", True, carry),
         ("baffled", True, baffled), ("gulp", False, gulp), ("pip_carry", True, pip_carry),
         ("pip_perch", True, pip_perch))


def front_back(p: Pose, d: str) -> Pose:
    """The side pose seen from in front / behind: side-only fields are harmless; a few need translating."""
    q = _d(p, d)
    if p.wing == "swept":       # the dive coming at us: wings back and down, half shut
        q = with_(q, wing="spread", wa=-38)
    if p.wing == "spread" and p.alt == 0:   # on the ground: the wings open out to the sides like a cloak, not up
        q = with_(q, wa=min(p.wa * 0.45, 28))
    elif p.wing == "spread" and p.wa > 70:
        q = with_(q, wa=58)
    return q


# --------------------------------------------------------------------------------------------------------- export
def export(out_dir: Path = ART_ENEMIES) -> dict:
    total = 0
    plan = []
    for (name, loop, fn) in ANIMS:
        ms, poses = fn()
        assert len(ms) == len(poses), name
        plan.append((name, loop, ms, poses))
        total += len(ms) * len(DIRS)
    rows = (total + COLS - 1) // COLS
    sheet = Image.new("RGBA", (COLS * FW, rows * FH), (0, 0, 0, 0))
    slot = 0
    aj = {}
    frames = {}
    for (name, loop, ms, poses) in plan:
        dj = {}
        for d in DIRS:
            rects = []
            for i, p in enumerate(poses):
                q = p if d == "side" else front_back(p, d)
                fr = draw(q)
                x0, y0 = (slot % COLS) * FW, (slot // COLS) * FH
                slot += 1
                sheet.alpha_composite(fr, (x0, y0))
                rects.append([x0, y0, FW, FH])
                frames[(name, d, i)] = fr
            dj[d] = {"row": rects[0][1] // FH, "frames": len(rects), "ms": [float(m) for m in ms], "rects": rects,
                     "altitude": [float(p.alt) for p in poses]}
        aj[name] = {"loop": loop, "frame": [FW, FH], "anchor": [AX, AY], "dirs": dj}
    assert_palette_clean(sheet, "snatcher")
    out_dir.mkdir(parents=True, exist_ok=True)
    sheet.save(out_dir / "snatcher.png")
    manifest = {
        "id": "snatcher", "name": "The Collector (Magpie Snatcher, the Light Thief)", "version": 2, "palette": PAL,
        "sheet": "snatcher.png", "sheet_size": [sheet.width, sheet.height], "frame": [FW, FH], "anchor": [AX, AY],
        "directions": list(DIRS), "mirror_left": "side faces right; flip horizontally on anchor x for left",
        "animations": aj, "hit_radius": 8, "body_radius": 9,
    }
    (out_dir / "snatcher.json").write_text(json.dumps(manifest, indent=1) + "\n")
    print(f"[snatcher] {sheet.width}x{sheet.height} frames={slot} anims={len(aj)}")
    return frames


if __name__ == "__main__":
    export(Path(sys.argv[1]) if len(sys.argv) > 1 else ART_ENEMIES)
