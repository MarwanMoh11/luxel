#!/usr/bin/env python3
"""Kind `warden`: the Doorman (D4D, 2026-12-04), the frog with the umbrella, the first foe a player meets.

A sagging, too-heavy toad in a livery coat two sizes small, a pillbox cap too small for its head, eyes on the
corners of the head, a frown stitched shut at the corners, an ember of swallowed light in its throat, and a black
umbrella with bent ribs held out in front: the shield. Values follow the Curfew Keeper (Marwan, 2026-12-04); the
drawing is warden_parts.py (body, head) and warden_pose.py (umbrella, arms, a frame from a pose).

The sheet (64x60 frames, anchor 32,44, front / back / side) keeps the brain's names (routine, tell, commit, recover,
stagger) and adds the frog's own, picked by luxel/enemies/warden/warden_draw.gd:
  lunge_tell, lunge_commit     the hop-lunge (a deeper crouch behind the canopy, the throat flaring; the leap)
  counter_tell, counter_commit the counter-swing after a stagger (a yank back, a spinning chop)
  shield_break, shield_reform  one-shots: the umbrella buckles, blows inside out and dies; it is shaken and snaps open
  torn_<anim>                  the shield cracked (a gore ripped out, a rib snapped): <= 45% of the shield left
  bare_<anim>                  no shield (broken, or the plaza frog that never had one): the dead umbrella dragged
Frames are packed 16 to a row; every animation carries its rects.

  uv run --no-project --with pillow python tools/epic/creatures/warden.py [--concepts DIR]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from creature import ART_ENEMIES, PAL, assert_palette_clean  # noqa: E402
from warden_parts import AX, AY, FH, FW, Pose, with_  # noqa: E402
from warden_pose import draw  # noqa: E402

DIRS = ("front", "back", "side")
COLS = 16
FAMILIES = (("", "whole"), ("torn_", "torn"), ("bare_", "wreck"))
ATTACKS = ("routine", "tell", "commit", "recover", "stagger", "lunge_tell", "lunge_commit", "counter_tell",
           "counter_commit")
LOOPS = {"routine": True, "recover": True, "stagger": True}


def rest(d: str, umb: str) -> Pose:
    """How the Doorman stands on duty: the umbrella held out before him, tilted up a little (side); held low over
    the belly with his fingers hooked over the top (front); its inside showing past his head (back)."""
    if umb == "wreck":  # no shield: hunched lower, the gut out, the dead frame dragged
        return Pose(d=d, umb="wreck", ang=72.0, hand=(-1.0, 1.0), bob=1.0, squat=0.2)
    return Pose(d=d, umb=umb, ang=-8.0, hand=(0.0, 0.0))


def _u(p: Pose, umb: str) -> Pose:
    return p if umb != "wreck" else p


# ------------------------------------------------------------------------------------------------------- schedule
def routine(d: str, umb: str) -> tuple[list[float], list[Pose]]:
    """On duty: a long still, rain gathering on a rib; the throat sac swells, glows and holds; it collapses with a
    slump; the lids sink; a blink; then the eyes snap open and look."""
    b = rest(d, umb)
    dr = umb != "wreck"
    ms = [600.0, 280.0, 90.0, 90.0, 650.0, 70.0, 380.0, 90.0, 260.0]
    poses = [
        with_(b, drip=0.05 if dr else -1),
        with_(b, drip=0.3 if dr else -1, flap=0.5),
        with_(b, throat=0.45, glow=0.15, drip=0.5 if dr else -1, bob=-0.0),
        with_(b, throat=0.85, glow=0.3, drip=0.7 if dr else -1, eyes="open"),
        with_(b, throat=1.0, glow=0.45, drip=0.95 if dr else -1, eyes="open"),
        with_(b, throat=0.1, glow=0.1, bob=1.0),
        with_(b, bob=1.0, flap=1.0),
        with_(b, eyes="shut", bob=1.0),
        with_(b, eyes="open", look=1.0),
    ]
    return ms, poses


def _arm(b: Pose, d: str, ang: float, hand: tuple, disc: tuple, squish: float = 1.0, wreck_ang: float | None = None) -> Pose:
    """Where the umbrella is for one frame, per view (`ang`/`hand` side, `disc` front/back)."""
    if b.umb == "wreck":
        wa = wreck_ang if wreck_ang is not None else ang + 70.0
        return with_(b, ang=wa, hand=hand, disc=disc, squish=squish)
    return with_(b, ang=ang, hand=hand, disc=disc, squish=squish)


def tell(d: str, umb: str):
    """The swing: it rears back and hauls the umbrella up over its shoulder like a club, the mouth splitting open."""
    b = with_(rest(d, umb), eyes="wide")
    ms = [80.0, 90.0, 100.0, 110.0, 100.0]
    k = [(0.15, -1, -40, (-1, -3), (2, -4, 0.95), 0.2), (0.3, -2, -80, (-4, -7), (2, -9, 0.9), 0.45),
         (0.4, -3, -105, (-6, -11), (1, -13, 0.85), 0.7), (0.45, -3, -118, (-7, -13), (0, -15, 0.82), 0.9),
         (0.45, -3, -120, (-7, -13), (0, -15, 0.82), 1.0)]
    poses = []
    for (sq, ln, ang, hand, disc, mo) in k:
        p = _arm(b, d, ang, hand, disc, 1.0, wreck_ang=ang + 10)
        poses.append(with_(p, squat=sq, lean=ln, mouth=mo * 0.6, glow=0.0, throat=0.0, head_dy=-1 if mo > 0.6 else 0))
    poses[-1] = with_(poses[-1], eyes="squeeze" if d == "back" else "wide")
    return ms, poses


def commit(d: str, umb: str):
    """The chop: the canopy swept down and across in front, the arm stretched too long, a cold wet wake behind it."""
    b = with_(rest(d, umb), eyes="wide", mouth=0.5, glow=0.5)
    ms = [45.0, 50.0, 65.0, 90.0]
    k = [(-70, (-2, -5), (0, -12, 0.95), 0.9, 1, 0.3), (-5, (4, -1), (0, 1, 1.12), 1.0, 3, 0.8),
         (48, (5, 3), (4, 3, 1.08), 0.8, 3, 1.0), (50, (3, 3), (3, 2, 1.0), 0.9, 1, 0.0)]
    poses = []
    for (ang, hand, disc, squish, ln, sm) in k:
        p = _arm(b, d, ang, hand, disc, squish, wreck_ang=ang + 20)
        poses.append(with_(p, lean=ln, smear=sm if d == "side" else 0.0, squat=0.15))
    return ms, poses


def lunge_tell(d: str, umb: str):
    """The hop-lunge's tell, bigger than the swing: it sinks right down behind the canopy like a ram, spreads its
    feet, and the light in its throat flares up through its open mouth."""
    b = with_(rest(d, umb), eyes="wide")
    ms = [90.0, 100.0, 120.0, 130.0, 120.0]
    poses = []
    for i, sq in enumerate((0.35, 0.65, 0.85, 1.0, 1.0)):
        u = i / 4.0
        p = _arm(b, d, -8 + 8 * u, (-4 * u, 1 * u), (0, 2 * u, 0.96), 1.0, wreck_ang=40 - 30 * u)
        poses.append(with_(p, squat=sq, lean=-3.0 * u, feet="crouch", mouth=0.3 + 0.7 * u, glow=0.4 + 0.6 * u,
                           throat=0.3 + 0.7 * u, bob=3.0 * u))
    poses[-1] = with_(poses[-1], eyes="wide", look=1.0)
    return ms, poses


def lunge_commit(d: str, umb: str):
    """The leap: thrown long, canopy first, feet trailing; it lands squat and the canopy comes down."""
    b = with_(rest(d, umb), eyes="wide", mouth=0.6, glow=0.8, throat=0.4)
    ms = [50.0, 60.0, 70.0, 80.0]
    k = [("air", 1.0, 3, 0, (5, 0), (0, 3, 1.15), 0.0, 0.5), ("air", 0.8, 3, 8, (5, 1), (0, 3, 1.12), 0.0, 1.0),
         ("land", 0.0, 2, 42, (4, 3), (0, 2, 1.06), 0.7, 0.6), ("land", 0.0, 1, 50, (3, 3), (0, 1, 1.0), 0.4, 0.0)]
    poses = []
    for (ft, st, ln, ang, hand, disc, sq, sm) in k:
        p = _arm(b, d, ang, hand, disc, 1.0, wreck_ang=ang + 15)
        poses.append(with_(p, feet=ft, stretch=st if d == "side" else 0.0, lean=ln, squat=sq,
                           smear=sm if d == "side" else 0.0, bob=-1.0 if ft == "air" else 0.0))
    return ms, poses


def counter_tell(d: str, umb: str):
    """Struck while open, it comes back angry and fast: eyes screwed shut, then wide; the umbrella yanked back."""
    b = rest(d, umb)
    ms = [80.0, 90.0, 110.0]
    poses = [with_(_arm(b, d, -100, (-4, -6), (4, -12, 0.88), 0.8, wreck_ang=-80), eyes="squeeze", mouth=0.4, lean=-2, squat=0.3),
             with_(_arm(b, d, -135, (-6, -8), (2, -15, 0.82), 0.8, wreck_ang=-120), eyes="wide", mouth=0.8, lean=-3, squat=0.45),
             with_(_arm(b, d, -140, (-6, -8), (2, -15, 0.82), 0.8, wreck_ang=-125), eyes="wide", mouth=1.0, lean=-3, squat=0.5)]
    return ms, poses


def counter_commit(d: str, umb: str):
    """A spinning chop from high behind it, right round to the ground in front."""
    b = with_(rest(d, umb), eyes="wide", mouth=0.7, glow=0.8)
    ms = [45.0, 50.0, 60.0, 80.0]
    k = [(-80, (-2, -6), (3, -9, 0.95), 0.8, 0, 0.4), (10, (6, -1), (0, 1, 1.15), 1.0, 3, 1.0),
         (62, (5, 4), (-6, 3, 1.08), 0.6, 3, 1.0), (50, (3, 3), (-3, 2, 1.0), 0.9, 1, 0.0)]
    poses = []
    for (ang, hand, disc, squish, ln, sm) in k:
        p = _arm(b, d, ang, hand, disc, squish, wreck_ang=ang + 20)
        poses.append(with_(p, lean=ln, smear=sm if d == "side" else 0.0, squat=0.2))
    return ms, poses


def recover(d: str, umb: str):
    """The opening: the umbrella dropped point-down on the ground, the belly bare, it pants through its mouth and
    the ember in its throat pulses."""
    b = rest(d, umb)
    ms = [220.0, 170.0, 220.0, 170.0]
    poses = []
    for i in range(4):
        hi = i % 2 == 1
        p = _arm(b, d, 84, (1, 4), (-8, 9, 0.8), 0.45, wreck_ang=95)
        poses.append(with_(p, squat=0.35, bob=1.0 if hi else 0.0, mouth=0.5 if hi else 0.25, throat=0.35 if hi else 0.15,
                           glow=0.35 if hi else 0.15, eyes="half", feet="crouch"))
    return ms, poses


def stagger(d: str, umb: str):
    """Reeling: the cap knocked crooked, eyes rolling, the umbrella flung up and lolling, the body wobbling."""
    b = rest(d, umb)
    ms = [130.0] * 6
    poses = []
    for i in range(6):
        s = 1 if i % 2 == 0 else -1
        w = (2.0, 1.5, 1.0, 0.8, 0.5, 0.3)[i]
        p = _arm(b, d, 58 + 8 * s, (1, -1), (-7, 6, 0.82), 0.4, wreck_ang=62 + 8 * s)
        poses.append(with_(p, lean=-4.5 + s * w, tilt=s, eyes="roll" if i < 4 else "half", mouth=0.65, head_dy=-2.0,
                           cap_off=True, cap=(s * 1.0 - 1.0, -2.0), squat=0.0, bob=0.5 * (1 - s), flap=1.0 if s > 0 else 0.0))
    return ms, poses


def shield_break(d: str):
    """It buckles, blows inside out, a rib flies off; dismay; the dead thing sags down by its side."""
    b = with_(rest(d, "whole"), eyes="wide", mouth=0.3)
    ms = [60.0, 70.0, 90.0, 110.0, 150.0]
    w = with_(rest(d, "wreck"), eyes="wide", mouth=0.3)
    return ms, [with_(b, umb="dent", ang=-15, squat=0.2), with_(b, umb="flip", ang=-28, lean=-2, squat=0.3),
                with_(b, umb="snap", ang=-34, lean=-3, squat=0.35), with_(w, ang=30, lean=-1, flap=1.0),
                with_(w, ang=66, eyes="half", mouth=0.1, bob=1.0)]


def shield_reform(d: str):
    """Pride: it shakes the dead umbrella, it snaps open with a puff of the throat, and it settles back on duty."""
    w = rest(d, "wreck")
    b = rest(d, "whole")
    ms = [70.0, 70.0, 90.0, 130.0]
    return ms, [with_(w, ang=40, shake=1.0, flap=1.0, eyes="squeeze"),
                with_(b, umb="dent", ang=-40, hand=(-2, -5), disc=(0, -3, 1.1), eyes="wide", throat=0.7, glow=0.6),
                with_(b, ang=-14, disc=(0, -1, 0.96), eyes="open", throat=0.5, glow=0.4),
                with_(b, eyes="half", throat=0.1, glow=0.1)]


SCHED = {"routine": routine, "tell": tell, "commit": commit, "recover": recover, "stagger": stagger,
         "lunge_tell": lunge_tell, "lunge_commit": lunge_commit, "counter_tell": counter_tell,
         "counter_commit": counter_commit}


def all_anims():
    """[(json name, loop, ms, {dir: [Pose]})] in sheet order."""
    out = []
    for prefix, umb in FAMILIES:
        for a in ATTACKS:
            dirs = {}
            ms = None
            for d in DIRS:
                ms, poses = SCHED[a](d, umb)
                dirs[d] = poses
            out.append((prefix + a, LOOPS.get(a, False), ms, dirs))
        if prefix == "":
            for name, fn in (("shield_break", shield_break), ("shield_reform", shield_reform)):
                dirs = {}
                for d in DIRS:
                    ms, poses = fn(d)
                    dirs[d] = poses
                out.append((name, False, ms, dirs))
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
    assert_palette_clean(sheet, "warden")
    out_dir.mkdir(parents=True, exist_ok=True)
    sheet.save(out_dir / "warden.png")
    manifest = {
        "id": "warden", "name": "The Doorman (Parasol Toad Warden)", "version": 2, "palette": PAL,
        "sheet": "warden.png", "sheet_size": [sheet.width, sheet.height], "frame": [FW, FH], "anchor": [AX, AY],
        "directions": list(DIRS), "mirror_left": "side faces right; flip horizontally on anchor x for left",
        "animations": aj, "hit_radius": 9, "body_radius": 11, "body_centre": [0, -9],
        "families": {"whole": "", "torn": "torn_", "bare": "bare_"},
    }
    (out_dir / "warden.json").write_text(json.dumps(manifest, indent=1) + "\n")
    print(f"[warden] {sheet.width}x{sheet.height} frames={slot} anims={len(aj)}")
    return frames


def concepts(out: Path) -> None:
    """Three silhouette thumbnails (idle side + front, flat dark and filled), from which the Doorman was picked."""
    from warden_preview import label, up
    cands = [
        ("A THE DOORMAN", [rest("side", "whole"), rest("front", "whole")]),
        ("B THE RAM (low, head first)", [with_(rest("side", "whole"), squat=1.0, lean=3, ang=8, hand=(1, 3), feet="crouch"),
                                         with_(rest("front", "whole"), squat=1.0, disc=(0, 4, 1.1), feet="crouch")]),
        ("C THE SHELTER (umbrella overhead)", [with_(rest("side", "whole"), ang=-95, hand=(-6, -8)),
                                              with_(rest("front", "whole"), disc=(0, -14, 0.9), squish=1.0)]),
    ]
    tiles = []
    for name, poses in cands:
        row = Image.new("RGBA", (FW * 4, FH), (52, 74, 82, 255))
        for i, p in enumerate(poses):
            fr = draw(p)
            sil = Image.new("RGBA", fr.size, (0, 0, 0, 0))
            sil.paste((13, 11, 30, 255), mask=fr.split()[3])
            row.alpha_composite(sil, (i * FW, 0))
            row.alpha_composite(fr, ((i + 2) * FW, 0))
        tiles.append(label(up(row, 3), name))
    o = Image.new("RGBA", (tiles[0].width, sum(t.height for t in tiles)), (0, 0, 0, 255))
    y = 0
    for t in tiles:
        o.alpha_composite(t, (0, y))
        y += t.height
    out.mkdir(parents=True, exist_ok=True)
    o.save(out / "concepts.png")
    print("[warden] concepts ->", out / "concepts.png")


if __name__ == "__main__":
    if "--concepts" in sys.argv:
        concepts(Path(sys.argv[sys.argv.index("--concepts") + 1]))
    else:
        export()
