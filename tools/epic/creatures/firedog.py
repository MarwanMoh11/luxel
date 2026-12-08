#!/usr/bin/env python3
"""Kind `firedog`: the Grate Hound (D4E, 2026-12-04), the roster's LIGHT foe (foundry, Fireplace Study, the Manor
Kitchen's two andirons).

A gaunt cast-iron hound off a hearth: the riveted billet-bar spine of an andiron, a ribcage that is a fire grate far too
deep for its stick legs, scroll feet for paws, the hearth poker for a tail. Its stolen light is a grate of live coals
seen between the ribs (and through its eye holes and its mouth). Hot it prowls stiff and quick, the coals sloshing;
cold it is an empty black cage dropping ash. Drawing: firedog_parts.py (pose, helpers), firedog_body.py (the three
views), firedog_iron.py (the andiron and the wake). Previews: firedog_preview.py, firedog_showcase.py.

Two sheets with the same names: `firedog` (hot) and `firedog_cold` (the brain swaps them on heat; quenched = cold).
52x44 frames, anchor 24,40, front / back / side, 16 frames a row, every animation carries its rects. The brain's names
(routine, tell, commit, recover, stagger) plus sleep, andiron, transform (read by brain.gd / andiron.gd), and the
hound's own, picked by luxel/enemies/firedog/draw.gd:
  idle    standing still (no step taken): hot, it draws a breath that flares the coals and snorts ash, shakes a spark
          off its ear, the poker ticks; cold, it shivers ash out of the grate and lifts its nose toward light
  quench  one-shot as a bound comes down in the dark: the coals hiss out in a burst of steam and it sags
  notice  one-shot: the head snaps round, ears up

  uv run --no-project --with pillow python tools/epic/creatures/firedog.py [--concepts DIR]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from creature import ART_ENEMIES, PAL, assert_palette_clean  # noqa: E402
from firedog_body import draw  # noqa: E402
from firedog_iron import andiron, transform  # noqa: E402
from firedog_parts import AX, AY, FH, FW, Pose, with_  # noqa: E402

DIRS = ("front", "back", "side")
COLS = 16
LOOPS = {"routine": True, "idle": True, "recover": True, "stagger": True, "sleep": True, "andiron": True}


def stand(d: str, cold: bool) -> Pose:
    """At rest: hot, head level and the coals at a working glow; cold, head hung, ears down, the poker drooping."""
    if cold:
        return Pose(d=d, cold=True, fire=0.0, head=(1, 2), ears="down", tail=12.0, eyes="half")
    return Pose(d=d, fire=0.65, tail=35.0)


def routine(d, cold):
    """The trot: diagonal pairs, head carried low and level; hot it is quick and the coals slosh, cold a stiff limp."""
    b = stand(d, cold)
    ms, poses = [150.0] * 6, []
    for i in range(6):
        ph = i * 1.0472
        if cold:
            poses.append(with_(b, gait=ph, extra={"step": 1.4}, bob=1.0 if i in (1, 4) else 0.0, seed=i))
        else:
            poses.append(with_(b, gait=ph, extra={"step": 2.4}, head=(0, 1 if i % 3 == 1 else 0), seed=i * 7,
                               fire=0.6 + 0.1 * (i % 2), sparks=2 if i in (2, 5) else 0))
    return ms, poses


def idle(d, cold):
    """Standing still, its tic. Hot: a long still; ears prick; it draws a breath through the grate, the coals flare and
    hold; it snorts the ash out; a snap of the head throws a spark off its ear; it settles; the poker ticks up.
    Cold: it shivers, ash sifts out of the empty grate, it lifts its nose and sniffs toward the nearest light, holds,
    and hangs its head again."""
    b = stand(d, cold)
    if cold:
        ms = [900.0, 80.0, 80.0, 380.0, 120.0, 420.0, 160.0, 300.0]
        return ms, [b, with_(b, shake=1, ash=0.1), with_(b, shake=-1, ash=0.45), with_(b, ash=0.9),
                    with_(b, head=(1, -1), ears="up", eyes="open"), with_(b, head=(2, -2), ears="up", eyes="open"),
                    with_(b, head=(1, 1)), with_(b, tail=4.0)]
    ms = [1100.0, 90.0, 120.0, 460.0, 80.0, 70.0, 300.0, 260.0]
    return ms, [with_(b, eyes="half", seed=1), with_(b, ears="up", head=(0, -1), seed=2),
                with_(b, breath=1.0, fire=0.9, core=0.25, ears="up", head=(0, -1), seed=3),
                with_(b, breath=1.0, fire=1.0, core=0.45, ears="up", head=(0, -1), eyes="wide", seed=4),
                with_(b, fire=0.55, smoke=1.0, sparks=3, seed=5),
                with_(b, head=(1, 0), ears="down", shake=1, sparks=1, seed=6),
                with_(b, eyes="half", seed=7), with_(b, tail=58.0, seed=8)]


def tell(d, cold):
    """The bound's tell, the slam's weight: it drops its chest to the floor with the rump up, the poker flat out
    behind, and (hot) the grate flares white-hot and the jaw opens on the fire; the last frames shiver."""
    b = with_(stand(d, cold), ears="back", head=(1, 1), eyes="wide", tail=8.0)
    ms = [85.0, 85.0, 85.0, 90.0, 95.0, 110.0]
    out = []
    for i, (cr, co, jw, sp, sh) in enumerate(((0.2, 0.0, 0.1, 0, 0), (0.45, 0.3, 0.25, 1, 0), (0.7, 0.6, 0.5, 2, 0),
                                              (0.9, 0.85, 0.8, 3, 0), (1.0, 1.0, 1.0, 4, 1), (1.0, 1.0, 1.0, 4, -1))):
        out.append(with_(b, crouch=cr, core=0.0 if cold else co, fire=0.0 if cold else 0.8 + 0.2 * co, jaw=jw,
                         sparks=0 if cold else sp, shake=sh, seed=20 + i, steam=0.3 * cr if cold else 0.0))
    return ms, out


def commit(d, cold):
    """The bound: thrown long, forelegs reaching, a trail of embers off the grate; it comes down splayed and flat."""
    b = with_(stand(d, cold), ears="back", eyes="wide", jaw=0.5, fire=0.0 if cold else 1.0, core=0.0 if cold else 0.5,
              tail=0.0, head=(1, 0))
    ms = [40.0, 45.0, 45.0, 45.0, 60.0, 75.0]
    k = [dict(stretch=0.5, air=0.5), dict(stretch=1.0, air=1.0, sparks=3), dict(stretch=1.0, air=1.0, sparks=2),
         dict(stretch=0.5, air=0.6), dict(land=1.0, sparks=6, jaw=0.2, core=0.0, head=(1, 2)),
         dict(land=0.5, jaw=0.0, core=0.0, head=(1, 1))]
    return ms, [with_(b, seed=40 + i, **({x: y for x, y in kk.items() if not (cold and x in ("sparks", "core"))}))
                for i, kk in enumerate(k)]


def recover(d, cold):
    """The opening. Hot: head down, panting sparks, the coals spent and dull. Cold (and quenched): slumped, head
    hanging, steam leaking out between the dead bars."""
    b = stand(d, cold)
    poses = []
    for i in range(4):
        hi = i % 2 == 1
        if cold:
            poses.append(with_(b, head=(1, 3), ears="down", eyes="dim", crouch=0.15, bob=1.0 if hi else 0.0,
                               steam=0.7 if hi else 0.4, seed=60 + i, tail=0.0))
        else:
            poses.append(with_(b, head=(1, 2), eyes="half", fire=0.5 if hi else 0.35, breath=1.0 if hi else 0.0,
                               jaw=0.6 if hi else 0.3, pant=1.0 if hi else 0.0, seed=60 + i, tail=20.0))
    return [190.0] * 4, poses


def stagger(d, cold):
    """Knocked reeling: it lurches side to side, a rib bar sprung loose and swinging, the coals spilling sparks."""
    b = stand(d, cold)
    poses = []
    for i in range(6):
        s = 1 if i % 2 == 0 else -1
        w = (1.0, 0.8, 0.6, 0.5, 0.4, 0.3)[i]
        poses.append(with_(b, tilt=9.0 * s * w, loose=float(s), head=(0, 1), eyes="shut" if i % 3 == 0 else "wide",
                           ears="up" if s > 0 else "down", fire=0.0 if cold else 0.5 + 0.2 * (i % 2),
                           sparks=0 if cold else (2 if s > 0 else 0), ash=(i / 5.0) if cold else -1.0, seed=80 + i))
    return [110.0] * 6, poses


def sleep(d, cold):
    """Lying down by its fire, chin on its paws, the poker along the floor: the ribcage rises and falls, and one coal
    deep in the grate (or, cold, a last ember) brightens with each breath."""
    b = with_(stand(d, cold), head=(0, 0), eyes="shut", ears="down", tail=-8.0)
    ms = [420.0] * 6
    out = []
    for i, br in enumerate((0.0, 0.5, 1.0, 1.0, 0.5, 0.0)):
        out.append(with_(b, breath=br, fire=0.0 if cold else 0.25 + 0.2 * br, seed=90 + i,
                         extra={"lie": 1.0, "ember": br}))
    return ms, out


def quench(d, cold):
    """A bound comes down in the dark: the coals hiss out in a burst of steam, the iron goes black, it sags."""
    b = stand(d, False)
    return [60.0, 90.0, 110.0, 140.0], [
        with_(b, land=1.0, fire=0.35, steam=1.0, eyes="wide", ears="up", head=(1, 2), seed=101),
        with_(b, land=0.6, fire=0.12, steam=1.0, eyes="half", head=(1, 2), seed=102),
        with_(stand(d, True), land=0.3, steam=0.8, eyes="dim", head=(1, 3), ash=0.2, seed=103),
        with_(stand(d, True), steam=0.5, eyes="dim", head=(1, 3), crouch=0.15, bob=1.0, ash=0.7, seed=104)]


def notice(d, cold):
    """Startled: the head snaps round and up, ears pricked, a beat held."""
    b = stand(d, cold)
    return [60.0, 190.0], [with_(b, head=(0, -2), ears="up", eyes="wide", shake=1, sparks=0 if cold else 2),
                           with_(b, head=(1, -1), ears="up", eyes="wide")]


SCHED = [("routine", routine), ("idle", idle), ("tell", tell), ("commit", commit), ("recover", recover),
         ("stagger", stagger), ("sleep", sleep), ("quench", quench), ("notice", notice)]


def all_anims(cold: bool):
    """[(name, loop, ms, {dir: [frame image]})] in sheet order."""
    out = []
    for name, fn in SCHED:
        dirs, ms = {}, None
        for d in DIRS:
            ms, poses = fn(d, cold)
            dirs[d] = [draw(p) for p in poses]
        out.append((name, LOOPS.get(name, False), ms, dirs))
    out.append(("andiron", True, [1000.0], {d: [andiron(d, cold=cold)] for d in DIRS}))
    tms = [110.0, 110.0, 120.0, 130.0, 140.0, 150.0]   # = andiron.gd UNFOLD_SECS (0.76 s)
    out.append(("transform", False, tms,
                {d: [transform(d, i, cold, routine(d, cold)[1][0]) for i in range(6)] for d in DIRS}))
    return out


def export(sheet_id: str, cold: bool, out_dir: Path = ART_ENEMIES) -> dict:
    anims = all_anims(cold)
    total = sum(len(ms) for (_, _, ms, _) in anims) * len(DIRS)
    rows = (total + COLS - 1) // COLS
    sheet = Image.new("RGBA", (COLS * FW, rows * FH), (0, 0, 0, 0))
    slot, aj, frames = 0, {}, {}
    for (name, loop, ms, dirs) in anims:
        dj = {}
        for d in DIRS:
            rects = []
            for i, fr in enumerate(dirs[d]):
                x0, y0 = (slot % COLS) * FW, (slot // COLS) * FH
                slot += 1
                sheet.alpha_composite(fr, (x0, y0))
                rects.append([x0, y0, FW, FH])
                frames[(name, d, i)] = fr
            dj[d] = {"row": rects[0][1] // FH, "frames": len(rects), "ms": ms, "rects": rects}
        aj[name] = {"loop": loop, "frame": [FW, FH], "anchor": [AX, AY], "dirs": dj}
    assert_palette_clean(sheet, sheet_id)
    out_dir.mkdir(parents=True, exist_ok=True)
    sheet.save(out_dir / f"{sheet_id}.png")
    manifest = {
        "id": sheet_id, "name": "The Grate Hound (Firedog)" + (", cold" if cold else ""), "version": 2, "palette": PAL,
        "sheet": f"{sheet_id}.png", "sheet_size": [sheet.width, sheet.height], "frame": [FW, FH], "anchor": [AX, AY],
        "directions": list(DIRS), "mirror_left": "side faces right; flip horizontally on anchor x for left",
        "animations": aj, "hit_radius": 10.0, "body_radius": 7.0, "body_centre": [24, 26],
    }
    (out_dir / f"{sheet_id}.json").write_text(json.dumps(manifest, indent=1) + "\n")
    print(f"[firedog] {sheet_id}: {sheet.width}x{sheet.height} frames={slot} anims={len(aj)}")
    return frames


if __name__ == "__main__":
    if "--concepts" in sys.argv:
        from firedog_showcase import concepts
        concepts(Path(sys.argv[sys.argv.index("--concepts") + 1]))
    else:
        export("firedog", False)
        export("firedog_cold", True)
