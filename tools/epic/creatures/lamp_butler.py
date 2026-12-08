#!/usr/bin/env python3
"""Kind `lamp_butler`: the Lamp Staff (D4E, 2026-12-04), the Manor's night staff.

A household lamp that took a footman's body: rake-thin, on tiptoe in pointed pumps (he moves like a waiter carrying
a full tray through a dark house: the body level, knees lifted high, each foot set down on its point), the lamp
standing on a brass stem out of a high collar, gloved hands far too big at the end of arms too long. There is no
face: the lamp's smoked glass (or shade) is dark, and the stolen light sits low inside it. When he sees you the
glass floods with it. His tic: he tugs a glove straight, finger by finger, then turns his wick up a notch.
Drawing: lamp_butler_parts.py (body), lamp_butler_hoods.py (the two lamps); previews: lamp_butler_preview.py.

Two sheets, the same frames (68x60, anchor 34,49, front / back / side), the same names:
  lamp_butler.png       the garden staff: a carriage lantern, a tailcoat with two tails (gardens toy, the foe)
  lamp_butler_hall.png  the hall staff: a fringed lampshade, a short jacket and a long apron (banquet hall toy)
Names the brain and the toys read: routine (the tiptoe walk), tell, commit, recover, stagger, idle (the glove tic),
and the extra poses the toys and the foe pick: notice (the "?": cocked, peering), search (bent low, the lamp held
out and swept), caught (the "!": up on his toes, pointing, the lamp flaring), dazzled (one-shot: hands up, the
shutter snapped shut, held), off_duty (hands folded, a small bow, the wick turned down).

  uv run --no-project --with pillow python tools/epic/creatures/lamp_butler.py [--concepts DIR]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from creature import ART_ENEMIES, PAL, assert_palette_clean  # noqa: E402
from lamp_butler_parts import AX, AY, FH, FW, Pose, draw, with_  # noqa: E402

DIRS = ("front", "back", "side")
COLS = 12
VARIANTS = (("lamp_butler", "garden", "The Lamp Staff (garden)"), ("lamp_butler_hall", "hall", "The Lamp Staff (hall)"))


def rest(d: str, var: str) -> Pose:
    return Pose(d=d, var=var)


def _arm(d: str, side_dx: int, dy: int, front_dx: int | None = None) -> tuple:
    """A hand offset: side views take `side_dx` (forward +), front/back `front_dx` (toward the middle +)."""
    return (side_dx if d == "side" else (front_dx if front_dx is not None else side_dx), dy)


def A(shape: str, d: str, sdx: int, dy: int, fdx: int | None = None) -> tuple:
    dx, dy = _arm(d, sdx, dy, fdx)
    return (shape, dx, dy)


# ------------------------------------------------------------------------------------------------------- schedule
def routine(d, var):
    """The tiptoe walk: the body level, a knee lifted high and set down on the point of the toe."""
    b = rest(d, var)
    ms = [150.0] * 6
    steps = [((-2, 0), (2, 0), 0, 0), ((-1, 2), (1, 0), -1, 1), ((1, 3), (0, 0), -1, 1),
             ((2, 0), (-2, 0), 0, 0), ((1, 0), (-1, 2), -1, -1), ((0, 0), (1, 3), -1, -1)]
    poses = []
    for (far, near, bob, sw) in steps:
        if d == "side":
            feet = (far, near)
        else:
            feet = ((0, far[1] * 0.7), (0, near[1] * 0.7))
        poses.append(with_(b, feet=feet, bob=bob, lag=-sw * 0.6, near=A("hang", d, sw, 0, 0), far=A("hang", d, -sw, 0, 0)))
    return ms, poses


def idle(d, var):
    """On duty at his post: a long stillness; he raises a hand and tugs the glove straight, finger by finger (the
    lamp dips to look), lets go and flexes the fingers, then turns his wick up a notch and stands a little taller."""
    b = rest(d, var)
    ms = [950.0, 240.0, 110.0, 120.0, 320.0, 560.0]
    poses = [
        b,
        with_(b, tilt=1, near=A("hang", d, 3, -6, 4)),
        with_(b, tilt=1, near=A("tug", d, 3, -6, 4), far=A("pinch", d, 4, -6, 5)),
        with_(b, tilt=1, near=A("tug", d, 2, -6, 3), far=A("pinch", d, 6, -6, 7)),
        with_(b, near=A("spread", d, 1, -2, 1)),
        with_(b, light=3, bob=-1),
    ]
    return ms, poses


def tell(d, var):
    """The swipe's tell: he rocks back on his toes and lifts the long arm high over the lamp, the glove opening into
    a claw, and the lamp floods with light as it finds you (the part that will hurt you is the hand)."""
    b = with_(rest(d, var), light=3)
    ms = [85.0, 85.0, 85.0, 90.0, 95.0, 110.0]
    k = [(1, -11, -2, 3, 0), (2, -18, -4, 3, 0), (2, -24, -5, 4, -1), (2, -27, -6, 4, -1), (2, -27, -5, 4, 1),
         (2, -26, -6, 4, 1)]
    poses = []
    for (lb, dy, dx, light, tilt) in k:
        fdy = max(dy, -23)
        poses.append(with_(b, lean_back=lb, light=light, tilt=tilt, bob=-1,
                           near=("spread", dx, dy) if d == "side" else ("spread", -3, fdy),
                           feet=((-1, 0), (1, 0)) if d == "side" else b.feet))
    return ms, poses


def commit(d, var):
    """The swipe: the long arm comes down and across in front as he lunges onto the front toe, a pale wake behind."""
    b = with_(rest(d, var), light=4)
    ms = [60.0, 65.0, 70.0, 75.0, 85.0, 95.0]
    k = [(3, 4, -15, 9, 0.3, "spread"), (4, 7, -8, 10, 0.8, "spread"), (4, 5, -1, 8, 1.0, "spread"),
         (3, 1, 0, 5, 0.6, "limp"), (2, 0, 0, 2, 0.0, "limp"), (1, 0, 0, 0, 0.0, "hang")]
    poses = []
    for (st, dx, dy, fdx, sm, shape) in k:
        poses.append(with_(b, stoop=1 + st, smear=sm, light=4 if sm > 0.2 else 3, near=(shape, dx if d == "side" else fdx, dy),
                           feet=((-2, 0), (4, 0)) if d == "side" else ((0, 0), (0, 1)), tilt=1 if d == "side" else 0))
    return ms, poses


def recover(d, var):
    """Spent: bent at the waist, the arm hanging limp past the knee, the wick guttering low; he pants."""
    b = with_(rest(d, var), light=1, bow=0.35, knees=0.4, near=A("limp", d, 1, 2, 0))
    return [190.0] * 4, [with_(b, bob=0), with_(b, bob=1, tilt=1), with_(b, bob=1, tilt=1, light=2), with_(b, bob=0)]


def stagger(d, var):
    """Struck: knocked back off his toes, the lamp tipped back on its stem and sputtering, the gloves flung out."""
    b = with_(rest(d, var), knees=0.6, lean_back=2, tilt=-1)
    ms = [110.0] * 6
    flail = [(("spread", -2, -8), ("spread", -1, -4)), (("spread", -1, -11), ("hang", 0, -1)),
             (("spread", -3, -6), ("spread", 0, -7)), (("hang", -1, -2), ("spread", -2, -10)),
             (("spread", -2, -9), ("hang", 0, 0)), (("limp", 0, -1), ("spread", -1, -6))]
    poses = []
    for i, (nr, fr) in enumerate(flail):
        poses.append(with_(b, light=i % 2, bob=i % 2, lean_back=2 + (i % 2), near=nr, far=fr,
                           hood=(-1 if d == "side" else 0, 0), tilt=-1 if (d == "side" or i % 2) else 1))
    return ms, poses


def notice(d, var):
    """The "?": he snaps up onto his toes, the lamp cocks toward what he heard, a hand rises to the stem; holds,
    ticks, holds."""
    b = with_(rest(d, var), light=3, bob=-1, near=A("pinch", d, 2, -12, 2))
    crane = (2, 0) if d == "side" else (0, 0)     # the lamp craned out toward the sound on its stem
    return [140.0, 520.0, 110.0, 620.0], [with_(b, tilt=0, bob=0, near=A("hang", d, 1, -5, 1)), with_(b, tilt=1, hood=crane),
                                          with_(b, tilt=0, hood=(1 if d == "side" else 0, 0)), with_(b, tilt=1, hood=crane)]


def search(d, var):
    """Searching: bent low from the hips, the lamp held out on its stem and swept left and right, one glove cupped
    beside it, the feet stepping on the spot."""
    b = with_(rest(d, var), light=3, bow=0.55, stoop=2, near=A("cover", d, 4, -9, 3))
    ms = [260.0, 300.0, 260.0, 260.0, 300.0, 260.0]
    tilts = [1, 1, 0, -1 if d != "side" else 0, -1 if d != "side" else 1, 0]
    feet = [((0, 0), (0, 0)), ((0, 1.5), (0, 0)), ((0, 0), (0, 0)), ((0, 0), (0, 0)), ((0, 0), (0, 1.5)), ((0, 0), (0, 0))]
    return ms, [with_(b, tilt=t, feet=f, hood=(1 if d == "side" and t > 0 else 0, 1 if t else 0)) for t, f in zip(tilts, feet)]


def caught(d, var):
    """The "!": up on the points of his toes, the long arm thrust out straight at you, the lamp flaring full."""
    b = with_(rest(d, var), light=4, bob=-2, near=A("point", d, 7, -11, -2), tilt=1 if d == "side" else 0)
    return [70.0, 90.0, 320.0, 320.0], [with_(b, light=3, bob=-1, near=A("hang", d, 3, -7, 0)), b,
                                       with_(b, near=A("point", d, 8, -11, -2)), b]


def dazzled(d, var):
    """Dazzled by the light bell: he reels back off his toes, both gloves up before the lamp, the shutter snapped
    shut (the light goes out); held (one-shot: the last frame holds while the stun lasts)."""
    b = with_(rest(d, var), light=0, lean_back=2, knees=0.5)
    up_n = A("cover", d, 4, -18, 4)
    up_f = A("cover", d, 3, -17, 4)
    return [70.0, 110.0, 2000.0], [with_(b, light=2, lean_back=1, near=A("spread", d, 2, -12, 2)),
                                   with_(b, light=1, lean_back=3, near=up_n, far=A("spread", d, 1, -12, 2)),
                                   with_(b, near=up_n, far=up_f, tilt=1 if d != "side" else -1)]


def off_duty(d, var):
    """Off duty: the gloves folded over the waist, a small bow held, the wick turned right down; he dozes."""
    fold_n = A("fold", d, 2, -6, 4)
    fold_f = A("fold", d, 3, -7, 3)
    b = with_(rest(d, var), light=1, bow=0.4, near=fold_n, far=fold_f)
    return [1200.0, 220.0, 950.0, 220.0], [b, with_(b, bow=0.55, bob=1), with_(b, bow=0.55, bob=1, tilt=1), with_(b, bow=0.3)]


SCHED = {"routine": (routine, True), "tell": (tell, False), "commit": (commit, False), "recover": (recover, True),
         "stagger": (stagger, True), "idle": (idle, True), "notice": (notice, True), "search": (search, True),
         "caught": (caught, True), "dazzled": (dazzled, False), "off_duty": (off_duty, True)}


def all_anims(var: str):
    out = []
    for name, (fn, loop) in SCHED.items():
        dirs = {}
        ms = None
        for d in DIRS:
            ms, poses = fn(d, var)
            dirs[d] = poses
        out.append((name, loop, ms, dirs))
    return out


# --------------------------------------------------------------------------------------------------------- export
def export(out_dir: Path = ART_ENEMIES) -> dict:
    frames = {}
    for sheet_id, var, title in VARIANTS:
        anims = all_anims(var)
        total = sum(len(ms) for (_, _, ms, _) in anims) * len(DIRS)
        rows = (total + COLS - 1) // COLS
        sheet = Image.new("RGBA", (COLS * FW, rows * FH), (0, 0, 0, 0))
        slot = 0
        aj = {}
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
                    frames[(var, name, d, i)] = fr
                dj[d] = {"row": rects[0][1] // FH, "frames": len(rects), "ms": ms, "rects": rects}
            aj[name] = {"loop": loop, "frame": [FW, FH], "anchor": [AX, AY], "dirs": dj}
        assert_palette_clean(sheet, sheet_id)
        out_dir.mkdir(parents=True, exist_ok=True)
        sheet.save(out_dir / f"{sheet_id}.png")
        manifest = {
            "id": sheet_id, "name": title, "version": 2, "palette": PAL, "sheet": f"{sheet_id}.png",
            "sheet_size": [sheet.width, sheet.height], "frame": [FW, FH], "anchor": [AX, AY],
            "directions": list(DIRS), "mirror_left": "side faces right; flip horizontally on anchor x for left",
            "animations": aj, "hit_radius": 11.0, "body_radius": 6.5, "body_centre": [34, 30],
        }
        (out_dir / f"{sheet_id}.json").write_text(json.dumps(manifest, indent=1) + "\n")
        print(f"[{sheet_id}] {sheet.width}x{sheet.height} frames={slot} anims={len(aj)}")
    return frames


def concepts(out: Path) -> None:
    """Three thumbnails at the final size (idle side + front, flat silhouette then filled), on a night lawn tone."""
    from lamp_butler_preview import concept_sheet
    concept_sheet(out)


if __name__ == "__main__":
    if "--concepts" in sys.argv:
        concepts(Path(sys.argv[sys.argv.index("--concepts") + 1]))
    else:
        export()
