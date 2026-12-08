#!/usr/bin/env python3
"""Kind `owl`: the Watcher (D4E, 2026-12-04), the Hush Owl that keeps watch over the cliff lawn and the bridge.

A small barn owl that is all face: a flat heart-shaped dish far too big for it, two dark holes for eyes with a cold
pupil in each, and clenched in its hooked beak a long clay pipe whose ember is its one warm light (it lights the dish
from below, puffs smoke in the idle, goes white-hot and spits sparks when it locks on, and trails smoke down the
dive). A small egg of a body tiled with slate-like feathers on stilt legs far too long for an owl, which dangle in
flight and reach out ahead, talons open, to strike. The tic: the head snaps a quarter turn, holds, and clicks back a
pixel too far (from behind it spins right round and looks at you). Parts: owl_parts.py (head, dish, pipe, legs),
owl_pose.py (bodies, wings, a frame from a pose), owl_preview.py / owl_showcase.py (the D4E images). No baked shadow,
no night_theme pass.

The sheet (48x48 frames, anchor 24,40, front / back / side; side faces right) keeps the brain's names and adds one:
  routine  perched on watch (the tic, a puff)   tell     the lock: wings spread at you, legs up, the pipe white-hot
  commit   the dive, talons first, smoke trail  recover  crashed in the grass, the pipe knocked out, dazed
  stagger  knocked down, feathers flying        cruise   flying its circle (picked by luxel/enemies/owl/brain.gd
                                                         while it is in the air outside a lock or a dive)
Frames are packed 8 to a row; every animation carries its rects.

  uv run --no-project --with pillow python tools/epic/creatures/owl.py [--concepts DIR]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from creature import ART_ENEMIES, PAL, RGBA, assert_palette_clean  # noqa: E402
from owl_parts import AX, AY, FH, FW, Pose, with_  # noqa: E402
from owl_pose import draw  # noqa: E402

DIRS = ("front", "back", "side")
COLS = 8
LOOPS = {"routine": True, "cruise": True, "commit": True, "recover": True, "stagger": True, "tell": False}


# ------------------------------------------------------------------------------------------------------- schedule
def routine(d: str):
    """On watch: a long still; the pupil slides; the head SNAPS a quarter turn and holds (from behind: spins right
    round to look at you); clicks back a pixel past where it was; a blink; it draws on the pipe and puffs."""
    b = Pose(d=d, ember=0.6)
    turned = with_(b, swivel=True) if d == "back" else with_(b, turn=1.0)
    ms = [700.0, 380.0, 520.0, 300.0, 70.0, 420.0, 90.0, 160.0, 160.0, 200.0]
    poses = [b, with_(b, look=(1, 0)), turned, with_(turned, look=(1, 0) if d != "front" else (0, 0)),
             with_(b, turn=-0.4, head_dy=0 if d != "back" else 1), b, with_(b, eyes="blink"),
             with_(b, ember=0.85), with_(b, ember=0.75, smoke=0), with_(b, ember=0.6, smoke=1)]
    return ms, poses


def cruise(d: str):
    """Flying its circle: the ragged wings beat, the long legs dangle and swing behind the beat."""
    b = Pose(d=d, body="fly", ember=0.6)
    ms = [90.0, 70.0, 100.0, 70.0, 150.0]
    st = ["up", "mid", "down", "mid", "glide"]
    bob = [0, 0, -1, 0, 0]
    sw = [0, -1, 0, 1, 0]
    return ms, [with_(b, stroke=s, bob=o, sway=w) for s, o, w in zip(st, bob, sw)]


def tell(d: str):
    """The lock (it holds the last frame to the dive): the wings spread at its mark showing their barred undersides,
    the head thrust at it, the long legs swung up with the talons opening, the pipe drawn from an ember to white-hot."""
    b = Pose(d=d, body="flare")
    ms = [90.0, 90.0, 90.0, 90.0]
    return ms, [with_(b, flare=0.5, reach=0.2, ember=0.75),
                with_(b, flare=0.7, reach=0.5, ember=0.9, eyes="wide", head_dy=1),
                with_(b, flare=1.0, reach=0.9, ember=1.0, eyes="wide", head_dy=2),
                with_(b, flare=1.0, reach=1.0, ember=1.0, eyes="wide", head_dy=2, shake=1)]


def commit(d: str):
    b = Pose(d=d, body="dive", ember=0.8, reach=1.0, eyes="wide")
    return [75.0] * 4, [with_(b, shake=s) for s in (0, 1, 0, -1)]


def recover(d: str):
    """Crashed after the dive: sprawled, the dish askew, the pupils rolling round their holes, the pipe knocked out
    and smouldering in the grass, a leg twitching."""
    b = Pose(d=d, body="sprawl", pipe_off=True, ember=0.3, tilt=1)
    looks = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    ms = [140.0] * 4
    return ms, [with_(b, look=lk, smoke=s, head_dy=h, extra={"kick": k, "wings": ("splay", "fold"), "wing": "splay",
                                                                       "daze": s})
                for lk, s, h, k in zip(looks, (0, 1, 2, 3), (0, 0, 1, 0), (0, 1, 0, 0))]


def stagger(d: str):
    """Hit hard and thrown down: wings flung anyhow, the head knocked round and back, feathers knocked loose, the
    ember guttering in the pipe."""
    b = Pose(d=d, body="knock", eyes="wide")
    turns = [1.0, 1.0, -1.0, 0.0]
    wings = [("fling", "splay"), ("splay", "fling"), ("fling", "fold"), ("splay", "fold")]
    emb = [0.5, 0.0, 0.3, 0.0]
    return [140.0] * 4, [with_(b, turn=t, ruffle=i, ember=lv, extra={"wings": w, "wing": "flare" if i % 2 == 0 else "splay",
                                                                    "kick": i % 2})
                         for i, (t, w, lv) in enumerate(zip(turns, wings, emb))]


SCHED = {"routine": routine, "tell": tell, "commit": commit, "recover": recover, "stagger": stagger, "cruise": cruise}


def all_anims():
    out = []
    for a in ("routine", "tell", "commit", "recover", "stagger", "cruise"):
        dirs, ms = {}, None
        for d in DIRS:
            ms, poses = SCHED[a](d)
            dirs[d] = poses
        out.append((a, LOOPS[a], ms, dirs))
    return out


def _gaze_at(fr: Image.Image):
    """Between its eyes (the wide-open pupils) in a frame, relative to the anchor: the lock's sightline starts here."""
    px = fr.load()
    ice = RGBA["ice"]
    pts = [(x, y) for y in range(FH) for x in range(FW) if px[x, y] == ice]
    if not pts:
        return None
    return [round(sum(p[0] for p in pts) / len(pts)) - AX, round(sum(p[1] for p in pts) / len(pts)) - AY]


# --------------------------------------------------------------------------------------------------------- export
def export(out_dir: Path = ART_ENEMIES) -> dict:
    anims = all_anims()
    total = sum(len(ms) for (_, _, ms, _) in anims) * len(DIRS)
    rows = (total + COLS - 1) // COLS
    sheet = Image.new("RGBA", (COLS * FW, rows * FH), (0, 0, 0, 0))
    slot = 0
    aj, frames, gaze = {}, {}, {}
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
                if name == "tell" and i == len(dirs[d]) - 1:
                    gaze[d] = _gaze_at(fr)
            dj[d] = {"row": rects[0][1] // FH, "frames": len(rects), "ms": ms, "rects": rects}
        aj[name] = {"loop": loop, "frame": [FW, FH], "anchor": [AX, AY], "dirs": dj}
    assert_palette_clean(sheet, "owl")
    out_dir.mkdir(parents=True, exist_ok=True)
    sheet.save(out_dir / "owl.png")
    manifest = {
        "id": "owl", "name": "The Watcher (Hush Owl Sentinel)", "version": 2, "palette": PAL,
        "sheet": "owl.png", "sheet_size": [sheet.width, sheet.height], "frame": [FW, FH], "anchor": [AX, AY],
        "directions": list(DIRS), "mirror_left": "side faces right; flip horizontally on anchor x for left",
        "animations": aj, "hit_radius": 9, "body_radius": 10, "body_centre": [0, -10],
        "gaze": gaze,
    }
    (out_dir / "owl.json").write_text(json.dumps(manifest, indent=1) + "\n")
    print(f"[owl] {sheet.width}x{sheet.height} frames={slot} anims={len(aj)} gaze={gaze}")
    return frames


if __name__ == "__main__":
    if "--concepts" in sys.argv:
        from owl_preview import concepts
        concepts(Path(sys.argv[sys.argv.index("--concepts") + 1]))
    else:
        export()
