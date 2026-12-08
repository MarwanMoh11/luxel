#!/usr/bin/env python3
"""Kind `lectern_eagle`: the Sermon Bird (D4E, 2026-12-04), the foe that sees only light.

The house's reading eagle, come off its stand: a creature of paper and leather. Feathers cut square like page edges,
cold indigo off the Manor's plum; a blind falconer's hood stitched over its eyes (no eyes at all: its head jerks to
light like a needle); the house's great book strapped open on its hunched back, as big as the bird (the wrong
proportion); short heavy legs in shaggy trousers, big talons. Its one stolen light sits on its weapon: the hook of its
beak is gilded like an illuminated letter, a dull coral glint while it reads the room, lit when it finds a light,
blazing gold in the strike. Facing you it is hood, hook and mantled wings (hard); from behind it is the open book, the
lightest mass on it (soft). It can stand in a hall, a pantry or a coal cellar: nothing about it is brass on a column.
Values follow the Curfew Keeper; drawing in lectern_eagle_parts.py (hood, beak, book, legs) and lectern_eagle_pose.py
(body, wings, a frame); previews in lectern_eagle_preview.py.

The sheet (52x56 frames, anchor 26,50, front / back / side) keeps the brain's names and timing (routine, tell,
commit, recover, stagger; idle and peck on its own clocks) and adds two, picked by luxel/enemies/lectern_eagle/brain.gd:
  notice   the hooded head snaps round to a light, the gilded hook catches it (the 0.3 s NOTICE)
  hunt     hopping in on the light, head low, the hook lit (routine stays the dim walk home)
The idle (at its post) has the tic: it snaps its head round over its shoulder and turns a page of its book.
The peck is redrawn as a real bow: the beak strikes the floor where the lantern lies, from every side (front: it
bows at you and the open book tips up into view; back: its head drops out of sight behind the book).

  uv run --no-project --with pillow python tools/epic/creatures/lectern_eagle.py [--concepts DIR]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from creature import ART_ENEMIES, PAL, assert_palette_clean  # noqa: E402
from lectern_eagle_parts import AX, AY, FH, FW, Pose, with_  # noqa: E402
from lectern_eagle_pose import draw  # noqa: E402

DIRS = ("front", "back", "side")
COLS = 8


def rest(d: str) -> Pose:
    """Reading the room at its post: hunched, the hood still, the gilded hook dull."""
    return Pose(d=d, gilt="dim")


# ------------------------------------------------------------------------------------------------------- schedule
def idle(d: str):
    """The tic: a long still; the hood cocks to listen; holds; it SNAPS its head round over its shoulder to the book
    on its back and turns a page with the hook of its beak; snaps back to the room; settles."""
    b = rest(d)
    ms = [700.0, 140.0, 380.0, 70.0, 170.0, 170.0, 70.0, 520.0]
    ck = with_(b, hpitch=-14.0, tilt=-0.5) if d == "side" else with_(b, tilt=1.0)
    rc = with_(b, reach=1.0, hpitch=10.0 if d == "side" else 0.0)
    return ms, [b, ck, ck, with_(rc, page=0.05), with_(rc, page=0.45, hpitch=16.0 if d == "side" else 0.0),
                with_(rc, page=0.9), with_(b, bob=-0.5, wing=0.15), b]


def notice(d: str):
    """The 0.3 s NOTICE: the hood snaps round to the light, the hook catches it, the neck draws in, the wings stir."""
    b = rest(d)
    ms = [70.0, 90.0, 140.0]
    if d == "side":
        return ms, [with_(b, turn=0.6, hpitch=-8, neck=-0.3, gilt="lit", wing=0.2),
                    with_(b, neck=0.2, gilt="lit", wing=0.35, riffle=0.4, legs="crouch"),
                    with_(b, neck=0.35, pitch=6, gilt="lit", wing=0.15, legs="crouch")]
    return ms, [with_(b, tilt=-2.0, neck=-0.3, gilt="lit", wing=0.2), with_(b, gilt="lit", wing=0.4, riffle=0.4, legs="crouch"),
                with_(b, gilt="lit", wing=0.2, legs="crouch")]


def _hop(d: str, lit: bool):
    b = with_(rest(d), gilt="lit" if lit else "dim", neck=0.15 if lit else 0.0, pitch=12.0 if lit else 3.0,
              hpitch=8.0 if lit else 0.0)
    ms = [150.0] * 6
    out = []
    for i in range(6):
        ph = i % 3
        out.append(with_(b, legs=("crouch", "stand", "air")[ph], step=i // 3, bob=(0.0, -1.0, -2.0)[ph],
                         wing=(0.0, 0.1, 0.3)[ph], pitch=b.pitch + (2.0, 0.0, -2.0)[ph]))
    return ms, out


def routine(d: str):
    """Walking home (it lost the light): upright hops, the hook dull."""
    return _hop(d, False)


def hunt(d: str):
    """Hopping in on the light (or to the thrown lantern): head low and forward, the hook lit."""
    return _hop(d, True)


def tell(d: str):
    """The strike's tell (stretched by the brain over the real 0.45 s): it rears up and back, the wings mantle up
    behind it, the hooded head lifts and the beak gapes wider and wider, the gilded hook blazing: the part that will
    hurt you."""
    ms = [85.0, 85.0, 85.0, 90.0, 95.0, 110.0]
    out = []
    for i in range(6):
        u = i / 5.0
        out.append(Pose(d=d, pitch=-16.0 * u, neck=0.25 * u, hpitch=-34.0 * u, wing=min(1.0, u * 1.4),
                        beak=max(0.0, u * 1.25 - 0.2), riffle=0.45 * u, gilt="lit" if u < 0.4 else "flare",
                        legs="crouch" if u > 0.25 else "stand", bob=-1.0 * u if d == "side" else 0.0))
    return ms, out


def commit(d: str):
    """The lunge: thrown forward beak first like a spear along its lane, wings swept back, legs trailing; it plants."""
    ms = [60.0, 65.0, 70.0, 75.0, 85.0, 95.0]
    k = [(34, 1.0, 1.0, "trail", 1.0, "speed"), (48, 1.0, 0.8, "trail", 1.0, "speed"), (50, 1.0, 0.6, "trail", 0.9, "speed"),
         (42, 0.8, 0.4, "air", 0.6, ""), (28, 0.6, 0.2, "crouch", 0.3, ""), (18, 0.4, 0.1, "crouch", 0.1, "")]
    out = []
    for (pi, nk, bk, lg, sw, f) in k:
        if d == "side":
            out.append(Pose(d=d, pitch=pi, neck=nk, hpitch=-pi * 0.75 + 4, beak=bk, sweep=sw, legs=lg, fx=f,
                            gilt="flare" if bk > 0.5 else "lit"))
        else:
            out.append(Pose(d=d, bow=0.25 * nk if d == "front" else 0.3 * nk, beak=bk, sweep=sw, gilt="flare" if bk > 0.5 else "lit",
                            legs="crouch" if lg != "air" else "air", bob=-1.0 if lg == "air" else 0.0))
    return ms, out


def recover(d: str):
    """The opening after a strike: slumped forward, the head hanging, panting through the beak, wings dragging, the
    hook guttering; the hood comes slowly back round."""
    ms = [190.0] * 4
    out = []
    for i in range(4):
        hi = i % 2 == 1
        out.append(Pose(d=d, pitch=16.0 + (2.0 if hi else 0.0), neck=0.4, hpitch=22.0, beak=0.45 if hi else 0.15,
                        wing=-1.0, legs="crouch", gilt="lit" if hi else "dim", bow=0.0, bob=0.5 if hi else 0.0))
    return ms, out


def stagger(d: str):
    """Reeling (a heavy blow, or caught pecking): the hood knocked askew and the beak flung skyward, the hook dark,
    the book slipping off its back, two loose leaves flying, the legs buckling."""
    ms = [110.0] * 6
    out = []
    for i in range(6):
        s = 1 if i % 2 == 0 else -1
        w = (1.0, 0.8, 0.6, 0.45, 0.3, 0.2)[i]
        out.append(Pose(d=d, askew=s * w, pitch=-12.0 + 3.0 * s * w, hpitch=-40.0 + 8.0 * s * w,
                        gilt="out" if i % 3 != 2 else "dim", slip=1.6 * s * w, wing=0.5 if s > 0 else -0.5,
                        legs="buckle" if i < 3 else "crouch", beak=0.6, tilt=s * w * 0.5, fx="pages", fxk=i / 6.0))
    return ms, out


PECK_K = (1.0, 0.62, 0.15, -0.45, -0.6, 0.55)


def peck(d: str):
    """One peck on the brain's 0.34 s clock: 0 the beak strikes the floor where the lantern lies, 1 recoil,
    2 rising, 3-4 cocked back (the hook lit, fixed on it), 5 driving down again. A real bow from every side."""
    ms = [60.0, 60.0, 60.0, 60.0, 50.0, 50.0]
    out = []
    for i, k in enumerate(PECK_K):
        kk = max(0.0, k)
        if d == "side":
            p = Pose(d=d, pitch=52.0 * kk - 8.0 * max(0.0, -k), neck=0.85 * kk - 0.7 * max(0.0, -k),
                     hpitch=20.0 * kk - 10.0 * max(0.0, -k), beak=0.35 if k < 0 else 0.0, wing=0.35 * kk)
        else:
            p = Pose(d=d, bow=kk, neck=-0.8 * max(0.0, -k), wing=0.3 * kk, beak=0.35 if k < 0 else 0.0)
        out.append(with_(p, gilt="fix", fx="strike" if i == 0 else "", riffle=0.5 if i in (0, 1) else 0.0,
                         legs="crouch" if kk > 0.5 else "stand"))
    return ms, out


SCHED = (("routine", True, routine), ("tell", False, tell), ("commit", False, commit), ("recover", True, recover),
         ("stagger", True, stagger), ("idle", True, idle), ("peck", True, peck), ("notice", False, notice),
         ("hunt", True, hunt))


# --------------------------------------------------------------------------------------------------------- export
def export(out_dir: Path = ART_ENEMIES) -> dict:
    anims = []
    for (name, loop, fn) in SCHED:
        dirs, ms = {}, None
        for d in DIRS:
            ms, poses = fn(d)
            dirs[d] = poses
        anims.append((name, loop, ms, dirs))
    total = sum(len(ms) for (_, _, ms, _) in anims) * len(DIRS)
    rows = (total + COLS - 1) // COLS
    sheet = Image.new("RGBA", (COLS * FW, rows * FH), (0, 0, 0, 0))
    slot = 0
    aj, frames = {}, {}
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
    assert_palette_clean(sheet, "lectern_eagle")
    out_dir.mkdir(parents=True, exist_ok=True)
    sheet.save(out_dir / "lectern_eagle.png")
    manifest = {
        "id": "lectern_eagle", "name": "The Sermon Bird (Lectern Eagle)", "version": 2, "palette": PAL,
        "sheet": "lectern_eagle.png", "sheet_size": [sheet.width, sheet.height], "frame": [FW, FH], "anchor": [AX, AY],
        "directions": list(DIRS), "mirror_left": "side faces right; flip horizontally on anchor x for left",
        "animations": aj, "hit_radius": 11.0, "body_radius": 7.0, "body_centre": [26, 30],
    }
    (out_dir / "lectern_eagle.json").write_text(json.dumps(manifest, indent=1) + "\n")
    print(f"[lectern_eagle] {sheet.width}x{sheet.height} frames={slot} anims={len(aj)}")
    return frames


def concepts(out: Path) -> None:
    """Three concepts at final size, side and front, as flat silhouettes and filled, on the Hall of Eyes floor at
    night and in the lantern's light."""
    from lectern_eagle_preview import label, scene, up
    cands = [
        ("A THE SERMON BIRD (KEPT): blind hooded eagle of paper and leather, gilded hook, the great book open on its back", {}),
        ("B THE BOOKBINDER: the wings ARE the book (boards in front, pages behind)", {"variant": "binder"}),
        ("C THE READING STAND: stilt legs, the book a desk on its back", {"leg": 5.0}),
    ]
    tiles = []
    for name, kw in cands:
        fr = [draw(with_(rest(d), **kw)) for d in ("side", "front", "back")]
        sil = []
        for f in fr[:2]:
            s = Image.new("RGBA", f.size, (0, 0, 0, 0))
            s.paste((13, 11, 30, 255), mask=f.split()[3])
            sil.append(s)
        sp = [(sil[0], (16, 46), (AX, AY)), (sil[1], (44, 46), (AX, AY))]
        sp += [(fr[i], (76 + i * 28, 46), (AX, AY)) for i in range(3)]
        row = []
        for mode in ("lit", "night"):
            row.append(scene(sp, "manor_r7", mode, w=160, h=50, wick_at=(110, 56) if mode == "lit" else None, at=(262, 262)))
        img = Image.new("RGB", (320 * 4 + 8, 50 * 4), (24, 20, 44))
        img.paste(up(row[0], 4).crop((0, 0, 640, 200)), (0, 0))
        img.paste(up(row[1], 4).crop((0, 0, 640, 200)), (648, 0))
        tiles.append(label(img, name, (6, 4)))
    o = Image.new("RGB", (tiles[0].width, sum(t.height + 6 for t in tiles)), (24, 20, 44))
    y = 0
    for t in tiles:
        o.paste(t, (0, y))
        y += t.height + 6
    out.mkdir(parents=True, exist_ok=True)
    o.save(out / "concepts.png")
    print("[lectern_eagle] concepts ->", out / "concepts.png")


if __name__ == "__main__":
    if "--concepts" in sys.argv:
        concepts(Path(sys.argv[sys.argv.index("--concepts") + 1]))
    else:
        export()
