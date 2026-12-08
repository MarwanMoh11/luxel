#!/usr/bin/env python3
"""Kind `chandelet`: the Chandelier's brood (D4E, 2026-12-04), a candle-kneed iron spider with a melted wax face.

One arm-ring of the great Chandelier, shaken loose when a guy chain snaps. Its legs are the ring's bent arms (too long
and too thin for the little hub), its front pair still carry their candle cups at the knee, its head is a fat candle
stub melted down over a face (two hollow sockets with cold pins, two tiny spider eyes, a sagging mouth, drips off the
chin), a snapped chain sticks up out of its back and a crystal drop swings under its belly. Its three flames are the
light it stole. The drawing is chandelet_parts.py; values follow the Curfew Keeper; no baked shadow; about 16 px tall.

The sheet (48x48 frames, anchor 24,42, front / back / side) keeps the brain's names (routine, tell, commit, recover,
stagger) and adds its own, picked by luxel/enemies/chandelet/chandelet_draw.gd:
  flinch   the idle tic: a knee-flame gutters, it snatches that leg in and squeezes its eyes; the flame catches again
  notice   startled: it jerks up, the flames jump
  wake     the brood's landing: it lies on its back as a dead fitting, a leg twitches, it rolls over and stands
  crash    the leap's landing: flattened, wax splashed, the flames knocked down to embers
  fall     curled up and tumbling (for the Chandelier's brood fall, if it wants to draw the sprite)
Every animation carries its rects and, per frame, where its three flames are ("flames": [[x, y, size], ...] in frame
pixels) so the brood's overlay can draw them above the blackout exactly where the sprite has them.

  uv run --no-project --with pillow python tools/epic/creatures/chandelet.py [--concepts DIR]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from creature import ART_ENEMIES, PAL, assert_palette_clean  # noqa: E402
from chandelet_parts import AX, AY, FH, FW, Pose, draw, with_  # noqa: E402

DIRS = ("front", "back", "side")
COLS = 16
LIT = (1.0, 1.0, 1.0)


def rest(d: str) -> Pose:
    return Pose(d=d)


def _fl(a: float, b: float, c: float) -> tuple:
    return (a, b, c)


# ------------------------------------------------------------------------------------------------------- schedule
def routine(d: str):
    """Scuttling (it never stands still): alternate legs, the knee-lights bobbing out of step, the chain and the
    crystal lagging, the flames streaming back a little and breathing."""
    side = d == "side"
    ms = [58.0] * 6
    poses = []
    for i in range(6):
        s = i / 6.0
        fl = _fl(1.0 if i % 3 else 1.25, 1.25 if i % 2 else 1.0, 1.0 if i % 3 != 1 else 1.25)
        poses.append(Pose(d=d, step=s, bob=(0.5 if i in (1, 4) else 0.0), flames=fl,
                          stream=(-1.0 if side and i % 2 else 0.0, 0.0), chain=(-1.0 if i < 3 else 0.0),
                          pendant=(-1.0 if side and i in (2, 3, 4) else 0.0), eyes="open"))
    return ms, poses


def flinch(d: str):
    """The tic: the near knee's flame gutters and leans; it flinches, snatches that leg in and squeezes its eyes
    shut (held); the flame catches with a pop; it eases the leg out; a bead of wax runs down its cheek and drops."""
    b = rest(d)
    ms = [110.0, 70.0, 260.0, 70.0, 110.0, 150.0, 120.0]
    poses = [
        with_(b, flames=_fl(0.5, 1.0, 1.0), stream=(1.0, 0.0), eyes="open", look=0.4),
        with_(b, flames=_fl(0.3, 1.0, 1.0), snatch=1, snatch_amt=0.7, tuck=0.25, crouch=0.6, bob=1.0,
              eyes="squeeze", shake=-0.5),
        with_(b, flames=_fl(0.3, 1.0, 1.0), snatch=1, snatch_amt=1.0, tuck=0.3, crouch=0.8, bob=1.0, eyes="squeeze",
              drip=0.15),
        with_(b, flames=_fl(1.7, 1.25, 1.0), snatch=1, snatch_amt=0.9, tuck=0.15, crouch=0.4, eyes="wide", drip=0.35),
        with_(b, flames=_fl(1.25, 1.0, 1.0), snatch=1, snatch_amt=0.4, crouch=0.1, eyes="open", drip=0.55),
        with_(b, flames=LIT, eyes="open", drip=0.72),
        with_(b, flames=_fl(1.0, 1.25, 1.0), eyes="open", drip=0.9),
    ]
    return ms, poses


def notice(d: str):
    b = rest(d)
    ms = [70.0, 70.0, 90.0]
    poses = [with_(b, rise=0.5, flames=_fl(1.5, 1.6, 1.5), eyes="wide", chain=-1.0, pendant=1.0),
             with_(b, crouch=0.3, flames=_fl(1.3, 1.3, 1.3), eyes="hot", chain=1.0),
             with_(b, flames=LIT, eyes="open")]
    return ms, poses


def wake(d: str):
    """It lands as a dead fitting on its back, embers on its knees; a leg twitches, it rolls over, it stands and
    shakes itself, the flames catch."""
    ms = [180.0, 90.0, 110.0, 100.0, 100.0, 90.0, 120.0, 110.0]
    e = _fl(0.3, 0.35, 0.3)
    poses = [
        Pose(d=d, lie=1.0, flames=e, eyes="shut"),
        Pose(d=d, lie=0.85, snatch=-1, snatch_amt=0.5, flames=e, eyes="shut"),
        Pose(d=d, lie=0.6, flames=_fl(0.5, 0.35, 0.5), eyes="roll"),
        Pose(d=d, lie=0.25, tuck=0.5, flames=_fl(0.5, 0.5, 0.5), eyes="open", shake=1.0),
        Pose(d=d, crouch=0.8, flames=_fl(0.7, 0.6, 0.7), eyes="open", shake=-1.0),
        Pose(d=d, crouch=0.5, flames=_fl(1.0, 1.0, 1.0), eyes="wide", shake=1.0, chain=1.0),
        Pose(d=d, rise=0.3, flames=_fl(1.5, 1.6, 1.5), eyes="hot", chain=-1.0, pendant=1.0),
        Pose(d=d, flames=LIT, eyes="open"),
    ]
    return ms, poses


def tell(d: str):
    """0.42 s: it rears, its flames climb and flare and light its brow, then it coils hard on its knees, trembling,
    the sockets lit cold: the part that will hurt you is the whole of it coming down."""
    b = rest(d)
    ms = [70.0] * 6
    poses = [
        with_(b, rise=0.4, flames=_fl(1.3, 1.3, 1.3), eyes="wide", look=1.0, chain=-1.0),
        with_(b, rise=0.6, flames=_fl(1.6, 1.6, 1.6), eyes="wide", look=1.0, lit_face=0.4, chain=1.0),
        with_(b, crouch=0.5, flames=_fl(1.8, 1.8, 1.8), eyes="hot", lit_face=0.6),
        with_(b, crouch=0.9, flames=_fl(2.0, 2.0, 2.0), eyes="hot", lit_face=0.9, pendant=1.0),
        with_(b, crouch=1.0, flames=_fl(2.0, 2.0, 2.0), eyes="hot", lit_face=0.9, shake=0.5),
        with_(b, crouch=1.0, flames=_fl(2.0, 2.0, 2.0), eyes="hot", lit_face=0.9, shake=-0.5),
    ]
    return ms, poses


def commit(d: str):
    """0.4 s leap (the brain arcs the sprite 22 px): push off, legs flung wide at the top like a dropped spider, then
    stretched down to grab the mark, flames squashed going up and streaming up coming down."""
    b = rest(d)
    ms = [60.0, 60.0, 70.0, 70.0, 70.0, 70.0]
    hot = dict(eyes="hot", look=-1.0)
    poses = [
        with_(b, rise=1.0, flames=_fl(1.6, 1.6, 1.6), stream=(0.0, 1.0), eyes="hot"),
        with_(b, splay=0.6, flames=_fl(1.3, 1.3, 1.3), stream=(0.0, 1.0), **hot),
        with_(b, splay=1.0, flames=_fl(1.3, 1.6, 1.3), stream=(0.0, 0.0), **hot, chain=-1.0),
        with_(b, splay=0.6, reach=0.5, pitch=0.6, flames=_fl(1.3, 1.3, 1.3), stream=(-1.0, -1.0), **hot, chain=1.0),
        with_(b, reach=1.0, pitch=1.0, flames=_fl(1.3, 1.6, 1.3), stream=(-1.0, -2.0), **hot, pendant=-1.0),
        with_(b, flat=0.5, flames=_fl(1.0, 1.0, 1.0), stream=(0.0, -1.0), eyes="squeeze"),
    ]
    return ms, poses


def crash(d: str):
    b = rest(d)
    ms = [90.0, 120.0]
    return ms, [with_(b, flat=1.0, splash=0.0, flames=_fl(0.4, 0.45, 0.4), eyes="squeeze", melt=0.3),
                with_(b, flat=0.9, splash=0.45, flames=_fl(0.3, 0.35, 0.3), eyes="squeeze", melt=0.3)]


def recover(d: str):
    """Open: the crash threw it on its back; legs flailing in the air, the flames sputtering low at the wicks, its
    face upside down. Nothing reads more helpless than a spider on its back."""
    b = rest(d)
    ms = [150.0] * 4
    fl = [_fl(0.3, 0.45, 0.35), _fl(0.5, 0.3, 0.3), _fl(0.35, 0.5, 0.45), _fl(0.3, 0.35, 0.5)]
    return ms, [with_(b, lie=0.8, step=i / 4.0, splash=1.0, flames=fl[i], eyes=("roll" if i % 2 else "open"),
                      melt=0.3, shake=(0.5 if i == 1 else (-0.5 if i == 3 else 0.0))) for i in range(4)]


def stagger(d: str):
    """Reeling (the War bell's crack, a stun): every flame out and smoking, the face running, legs buckling as it
    lurches side to side."""
    b = rest(d)
    ms = [110.0] * 6
    sw = [2.0, 3.0, 1.0, -2.0, -3.0, -1.0]
    return ms, [with_(b, flames=(0.0, 0.0, 0.0), smoke=i / 6.0, eyes="roll", melt=0.6 + 0.07 * i, lean=sw[i],
                      shake=sw[i] * 0.6, flat=0.35 if i % 3 == 1 else 0.2, step=i / 6.0,
                      chain=sw[i], pendant=-sw[i])
                for i in range(6)]


def fall(d: str):
    """Curled up and tumbling (front, side, back, side: a quarter turn a frame), the flames streaming up."""
    ms = [80.0] * 4
    seq = ["front", "side", "back", "side"]
    return ms, [Pose(d=seq[(i + DIRS.index(d)) % 4], tuck=1.0, flames=_fl(1.0, 1.0, 1.0), stream=(0.0, -2.0),
                     eyes="squeeze") for i in range(4)]


SCHED = [("routine", True, routine), ("tell", False, tell), ("commit", False, commit), ("recover", True, recover),
         ("stagger", True, stagger), ("flinch", False, flinch), ("notice", False, notice), ("wake", False, wake),
         ("crash", False, crash), ("fall", True, fall)]


def all_anims():
    out = []
    for name, loop, fn in SCHED:
        dirs = {}
        ms = None
        for d in DIRS:
            ms, poses = fn(d)
            dirs[d] = poses
        out.append((name, loop, ms, dirs))
    return out


# --------------------------------------------------------------------------------------------------------- export
def export(out_dir: Path = ART_ENEMIES) -> dict:
    anims = all_anims()
    total = sum(len(ms) for (_, _, ms, _) in anims) * len(DIRS)
    rows = (total + COLS - 1) // COLS
    sheet = Image.new("RGBA", (COLS * FW, rows * FH), (0, 0, 0, 0))
    slot = 0
    aj = {}
    frames = {}
    for (name, loop, ms, dirs) in anims:
        dj = {}
        for d in DIRS:
            rects, fls = [], []
            for i, p in enumerate(dirs[d]):
                fr, fl = draw(p)
                x0, y0 = (slot % COLS) * FW, (slot // COLS) * FH
                slot += 1
                sheet.alpha_composite(fr, (x0, y0))
                rects.append([x0, y0, FW, FH])
                fls.append([[x, y, s] for (x, y, s) in fl])
                frames[(name, d, i)] = fr
            dj[d] = {"row": rects[0][1] // FH, "frames": len(rects), "ms": ms, "rects": rects, "flames": fls}
        aj[name] = {"loop": loop, "frame": [FW, FH], "anchor": [AX, AY], "dirs": dj}
    assert_palette_clean(sheet, "chandelet")
    out_dir.mkdir(parents=True, exist_ok=True)
    sheet.save(out_dir / "chandelet.png")
    manifest = {
        "id": "chandelet", "name": "Chandelet (the Chandelier's brood)", "version": 2, "palette": PAL,
        "sheet": "chandelet.png", "sheet_size": [sheet.width, sheet.height], "frame": [FW, FH], "anchor": [AX, AY],
        "directions": list(DIRS), "mirror_left": "side faces right; flip horizontally on anchor x for left",
        "animations": aj, "hit_radius": 10.0, "body_radius": 6.5, "body_centre": [24, 26],
    }
    (out_dir / "chandelet.json").write_text(json.dumps(manifest, indent=1) + "\n")
    print(f"[chandelet] {sheet.width}x{sheet.height} frames={slot} anims={len(aj)}")
    return frames


def concepts(out: Path) -> None:
    """Three concepts at final size (idle side + front) on the ballroom floor: at night, in the lantern, blackout."""
    from chandelet_preview import WICK, frame_of, label, row, scene, stack, up
    wick, wanc = frame_of(WICK, "idle", "front")
    tiles = []
    for var, name in (("A", "A  CANDLE-KNEES: the ring's arms are its legs, the cups still on its knees (KEPT)"),
                      ("B", "B  THE CANDELABRA: two arms hold its candles up"),
                      ("C", "C  THE CROWN CRAWLER: three candles stand on its back")):
        fs = draw(Pose(d="side", extra={"variant": var}))[0]
        ff = draw(Pose(d="front", extra={"variant": var}))[0]
        sp = [(fs, (34, 40), (AX, AY), True), (ff, (66, 40), (AX, AY), True), (wick, (96, 40), wanc, False)]
        panels = [label(up(scene(sp, m, w=120, h=52), 3), m.upper(), (6, 4)) for m in ("night", "lit", "blackout")]
        tiles.append(label(row(panels), name, (6, 140)))
    out.mkdir(parents=True, exist_ok=True)
    stack(tiles).save(out / "concepts.png")
    print("[chandelet] concepts ->", out / "concepts.png")


if __name__ == "__main__":
    if "--concepts" in sys.argv:
        concepts(Path(sys.argv[sys.argv.index("--concepts") + 1]))
    else:
        export()
