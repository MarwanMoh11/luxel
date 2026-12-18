#!/usr/bin/env python3
"""The Curfew Keeper's shadow brood (FINALE, session FISTS, 2026-12-17): sheets for brood_wisp, brood_husk, brood_maw.
Drawing in brood_parts.py; brains in luxel/enemies/brood_*/ (the anim names they ask for: routine, walk, tic,
notice, tell_<atk>, commit_<atk>, recover_<atk>, stagger, death; the husk's guard_break). front / back / side (side
faces right; the game mirrors it for left).

  uv run --no-project --with pillow python tools/epic/creatures/brood.py [wisp|husk|maw]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from creature import ART_ENEMIES, PAL, assert_palette_clean  # noqa: E402
import brood_parts as bp  # noqa: E402
from brood_parts import P, w_  # noqa: E402

DIRS = ("front", "back", "side")
COLS = 12


# ---------------------------------------------------------------------------------------------------- brood_wisp
def wisp_anims() -> list:
    b = P()
    return [
        ("routine", True, [160.0] * 4, [w_(b, glow=1.0), w_(b, bob=1, glow=1.2), w_(b, bob=1, sq=-0.2, glow=1.0), w_(b, glow=0.8)]),
        ("walk", True, [85.0] * 4, [w_(b, sq=0.3), w_(b, bob=2, sq=-0.3), w_(b, bob=3, sq=-0.2), w_(b, bob=1)]),
        ("tic", False, [120.0] * 6, [w_(b, hat=1), w_(b, hat=3, eye="wide", sq=-0.3, bob=1), w_(b, hat=3, eye="wide", sq=-0.4, bob=2),
                                      w_(b, hat=3, eye="open", sq=-0.3, bob=1, glow=1.4), w_(b, hat=1), w_(b)]),
        ("notice", False, [90.0, 110.0, 140.0], [w_(b, hat=3, eye="wide", bob=2, sq=-0.3), w_(b, hat=2, eye="wide", bob=1), w_(b, eye="hot")]),
        ("tell_lunge", False, [105.0] * 4, [w_(b, sq=0.3, hat=-1, eye="hot", glow=1.3), w_(b, sq=0.5, hat=-2, eye="hot", glow=1.6, lean=1),
                                             w_(b, sq=0.6, hat=-2, eye="hot", glow=2.0, lean=2, shake=0.6), w_(b, sq=0.7, hat=-2, eye="hot", glow=2.0, lean=2)]),
        ("commit_lunge", False, [70.0] * 3, [w_(b, sq=-0.5, reach=3, hat=-1, eye="hot", glow=1.8, bob=3),
                                             w_(b, sq=-0.6, reach=4, hat=-1, eye="hot", glow=1.6, bob=5), w_(b, sq=-0.2, reach=2, hat=0, eye="hot", glow=1.4, bob=2)]),
        ("recover_lunge", False, [120.0, 220.0, 220.0, 190.0], [w_(b, splat=1.0, hat_tilt=24, eye="dazed", glow=0.4), w_(b, splat=0.9, hat_tilt=30, eye="dazed", glow=0.3),
                                                                   w_(b, splat=0.7, hat_tilt=18, eye="dazed", glow=0.5), w_(b, splat=0.2, hat_tilt=6, eye="open", glow=0.8)]),
        ("stagger", True, [120.0] * 3, [w_(b, sq=0.3, hat_tilt=-26, eye="shut", glow=0.4, shake=1), w_(b, sq=0.1, hat_tilt=-18, eye="shut", glow=0.5, shake=-1),
                                         w_(b, hat_tilt=-10, eye="dazed", glow=0.6)]),
        ("death", False, [70.0, 80.0, 90.0, 100.0, 110.0, 120.0], [w_(b, sq=0.6, eye="wide", glow=2.0), w_(b, splat=0.6, melt=0.2, glow=1.6, eye="shut"),
                                                                   w_(b, splat=0.9, melt=0.45, glow=1.0, eye="none"), w_(b, splat=1.0, melt=0.65, eye="none"),
                                                                   w_(b, splat=1.0, melt=0.85, eye="none"), w_(b, splat=1.0, melt=1.0, eye="none")]),
    ]


# ---------------------------------------------------------------------------------------------------- brood_husk
def husk_anims() -> list:
    b = P()
    return [
        ("routine", True, [200.0] * 4, [w_(b), w_(b, bob=1, tongue=0.5), w_(b, bob=1, tongue=1.0, glow=1.2), w_(b, tongue=0.3)]),
        ("walk", True, [120.0] * 4, [w_(b, sq=0.2, tongue=-0.6), w_(b, bob=1, tongue=0.0), w_(b, sq=0.2, tongue=0.6), w_(b, bob=1, tongue=0.0)]),
        ("tic", False, [120.0] * 5, [w_(b, tongue=-1.0), w_(b, tongue=1.0, glow=1.5, shake=0.5), w_(b, tongue=-1.0, glow=1.5),
                                      w_(b, tongue=1.0, glow=1.3), w_(b, tongue=0.0)]),
        ("notice", False, [100.0, 140.0, 140.0], [w_(b, eye="wide", bob=1, extra={"stretch": 1.0}), w_(b, eye="wide"), w_(b, eye="hot")]),
        ("tell_drop", False, [155.0] * 4, [w_(b, bell=0.3, eye="hot", extra={"stretch": 0.5}), w_(b, bell=0.6, eye="hot", glow=1.3, extra={"stretch": 1.0}),
                                            w_(b, bell=0.9, eye="hot", glow=1.6, extra={"stretch": 1.5}), w_(b, bell=1.0, eye="hot", glow=1.8, shake=0.5, extra={"stretch": 1.5})]),
        ("commit_drop", False, [50.0, 60.0], [w_(b, bell=0.4, eye="hot", lean=2), w_(b, bell=-1, eye="hot", sq=0.4, lean=2)]),
        ("recover_drop", False, [200.0, 260.0, 260.0, 280.0], [w_(b, bell=-1, sq=0.4, eye="dazed", lean=2), w_(b, bell=-1, sq=0.2, eye="dazed", lean=1, shake=0.5),
                                                                 w_(b, bell=-1, eye="open", lean=1, shake=-0.5), w_(b, bell=0.0, eye="open")]),
        ("stagger", True, [120.0] * 3, [w_(b, sq=0.3, eye="shut", shake=1), w_(b, eye="shut", shake=-1), w_(b, eye="dazed")]),
        ("guard_break", False, [90.0, 140.0, 260.0, 360.0, 360.0], [w_(b, bell_off=1.0, eye="wide", sq=0.3, shake=1.5, glow=2.0), w_(b, bell_off=1.0, eye="shut", sq=0.2, shake=-1),
                                                                     w_(b, bell_off=1.0, eye="dazed", lean=-1), w_(b, bell_off=1.0, eye="dazed", bob=1),
                                                                     w_(b, bell_off=1.0, eye="open")]),
        ("death", False, [80.0, 100.0, 110.0, 120.0, 140.0, 160.0], [w_(b, bell_off=1.0, eye="wide", glow=2.0, shake=1), w_(b, bell_off=1.0, melt=0.25, eye="shut", glow=0.6),
                                                                     w_(b, bell_off=1.0, melt=0.5, eye="none", glow=0.3), w_(b, bell_off=1.0, melt=0.7, eye="none", glow=0.0),
                                                                     w_(b, bell_off=1.0, melt=0.85, eye="none", glow=0.0), w_(b, bell_off=1.0, melt=1.0, eye="none", glow=0.0)]),
    ]


# ----------------------------------------------------------------------------------------------------- brood_maw
def maw_anims() -> list:
    b = P()
    return [
        ("routine", True, [220.0] * 4, [w_(b), w_(b, bob=1, glow=1.1), w_(b, bob=1, sq=-0.1, glow=1.2), w_(b, glow=0.9)]),
        ("walk", True, [140.0] * 4, [w_(b, sq=0.15), w_(b, bob=1), w_(b, sq=0.15, shake=0.5), w_(b, bob=1)]),
        ("tic", False, [140.0] * 5, [w_(b, glow=1.0), w_(b, glow=1.5, sq=0.1), w_(b, glow=1.8, jaw=0.2), w_(b, glow=1.5, sq=0.1), w_(b)]),
        ("notice", False, [120.0, 160.0, 160.0], [w_(b, eye="wide", rear=0.6, jaw=0.3), w_(b, eye="wide", rear=0.3), w_(b, eye="hot")]),
        ("tell_bite", False, [140.0] * 4, [w_(b, lean=-1, jaw=0.3, eye="hot", glow=1.3), w_(b, lean=-2, jaw=0.6, eye="hot", glow=1.6, rear=0.4),
                                            w_(b, lean=-3, jaw=1.0, eye="hot", glow=2.0, rear=0.6), w_(b, lean=-3, jaw=1.0, eye="hot", glow=2.0, rear=0.6, shake=0.6)]),
        ("commit_bite", False, [90.0] * 3, [w_(b, lean=3, jaw=1.0, reach=3, eye="hot", glow=1.8, sq=-0.2), w_(b, lean=4, jaw=0.5, reach=5, eye="hot", glow=1.6, sq=-0.3),
                                            w_(b, lean=4, jaw=0.0, reach=5, eye="hot", glow=1.4)]),
        ("recover_bite", False, [220.0, 330.0, 330.0, 300.0], [w_(b, lean=4, jaw=0.0, eye="dazed", sq=0.3, bob=-1, glow=0.6), w_(b, lean=3, eye="dazed", sq=0.2, shake=1, glow=0.5),
                                                                w_(b, lean=3, eye="open", sq=0.2, shake=-1, glow=0.6), w_(b, lean=1, eye="open", glow=0.8)]),
        ("tell_slam", False, [180.0] * 4, [w_(b, rear=0.4, glow=1.3, eye="hot"), w_(b, rear=0.9, glow=1.7, eye="hot", bob=1),
                                            w_(b, rear=1.3, glow=2.0, eye="hot", bob=2, jaw=0.4), w_(b, rear=1.5, glow=2.0, eye="hot", bob=3, jaw=0.6, shake=0.6)]),
        ("commit_slam", False, [70.0, 70.0], [w_(b, rear=0.4, eye="hot", bob=1, glow=1.6), w_(b, splat=0.6, sq=0.5, eye="hot", glow=1.8)]),
        ("recover_slam", False, [200.0, 240.0, 240.0, 220.0], [w_(b, splat=0.6, sq=0.5, eye="dazed", glow=0.8), w_(b, splat=0.4, sq=0.3, eye="dazed", glow=0.7),
                                                                 w_(b, splat=0.2, sq=0.1, eye="open", glow=0.8), w_(b, eye="open")]),
        ("stagger", True, [130.0] * 3, [w_(b, sq=0.2, eye="shut", shake=1, glow=0.6), w_(b, eye="shut", shake=-1, glow=0.7), w_(b, eye="dazed", glow=0.8)]),
        ("death", False, [90.0, 110.0, 120.0, 130.0, 140.0, 150.0, 200.0], [w_(b, eye="wide", glow=2.0, rear=0.6, jaw=0.8), w_(b, eye="shut", glow=2.0, sq=0.2, melt=0.15, jaw=0.6),
                                                                             w_(b, eye="shut", melt=0.35, glow=1.6, splat=0.3), w_(b, eye="none", melt=0.5, glow=1.0, splat=0.5),
                                                                             w_(b, eye="none", melt=0.7, glow=0.5, splat=0.7), w_(b, eye="none", melt=0.85, glow=0.2, splat=0.9),
                                                                             w_(b, eye="none", melt=1.0, glow=0.0, splat=1.0)]),
    ]


KINDS = {
    "wisp": ("brood_wisp", "The Snufflet (brood_wisp)", bp.wisp, wisp_anims, bp.WISP_W, bp.WISP_H, (bp.WISP_AX, bp.WISP_AY), 6.0, 4.5, [bp.WISP_AX, bp.WISP_AY - 6]),
    "husk": ("brood_husk", "The Bell-Husk (brood_husk)", bp.husk, husk_anims, bp.HUSK_W, bp.HUSK_H, (bp.HUSK_AX, bp.HUSK_AY), 9.0, 6.5, [bp.HUSK_AX, bp.HUSK_AY - 8]),
    "maw": ("brood_maw", "The Larder Maw (brood_maw)", bp.maw, maw_anims, bp.MAW_W, bp.MAW_H, (bp.MAW_AX, bp.MAW_AY), 13.0, 10.0, [bp.MAW_AX, bp.MAW_AY - 12]),
}


def export(key: str, out_dir: Path = ART_ENEMIES) -> dict:
    kid, name, fn, anims, fw, fh, anchor, hit_r, body_r, centre = KINDS[key]
    cells: list = []
    anims_json: dict = {}
    for aname, loop, ms, poses in anims():
        dirs_json = {}
        for d in DIRS:
            rects = []
            for i, p in enumerate(poses):
                im = fn(d, p, i * 0.9) if key == "maw" else fn(d, p)
                x0, y0, x1, y1 = im.getbbox()
                assert x0 > 0 and y0 > 0 and x1 < fw and y1 < fh, (kid, aname, d, i, im.getbbox())
                idx = len(cells)
                cells.append(im)
                rects.append([(idx % COLS) * fw, (idx // COLS) * fh, fw, fh])
            dirs_json[d] = {"row": rects[0][1] // fh, "frames": len(poses), "ms": ms, "rects": rects}
        anims_json[aname] = {"loop": loop, "frame": [fw, fh], "anchor": list(anchor), "dirs": dirs_json}
    rows = (len(cells) + COLS - 1) // COLS
    sheet = Image.new("RGBA", (COLS * fw, rows * fh), (0, 0, 0, 0))
    for i, im in enumerate(cells):
        sheet.alpha_composite(im, ((i % COLS) * fw, (i // COLS) * fh))
    assert_palette_clean(sheet, kid)
    out_dir.mkdir(parents=True, exist_ok=True)
    sheet.save(out_dir / f"{kid}.png")
    manifest = {"id": kid, "name": name, "version": 1, "palette": PAL, "sheet": f"{kid}.png",
                "sheet_size": [sheet.width, sheet.height], "frame": [fw, fh], "anchor": list(anchor),
                "directions": list(DIRS), "mirror_left": "side faces right; flip horizontally on anchor x for left",
                "animations": anims_json, "hit_radius": hit_r, "body_radius": body_r, "body_centre": centre}
    (out_dir / f"{kid}.json").write_text(json.dumps(manifest, indent=1) + "\n")
    print(f"{kid}: {sheet.width}x{sheet.height}, {len(cells)} frames")
    return manifest


if __name__ == "__main__":
    for k in (sys.argv[1:] or list(KINDS.keys())):
        export(k)
