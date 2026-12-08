#!/usr/bin/env python3
"""The D4E deliverables for the Grate Hound (kind `firedog`): showcase.png (day | black | new, lit and at night; key
poses at 4x; the true game size beside Wick, the Doorman and the Curfew Keeper), idle_tell.gif (the tic into the
bound), concepts.png (the three directions, at final size) and final_1x.png.

  uv run --no-project --with pillow --with numpy python tools/epic/creatures/firedog_preview.py [out_dir]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import firedog_preview as fp  # noqa: E402
from firedog_preview import (BG, BLACK, BLACK_COLD, COLD, DAY, DAY_COLD, FROG, KEEPER, SHEET, WICK, caption, f,  # noqa: E402
                             grid, label, scene, stack, up)


def _dogs(hot, cold, anim="routine", i=0):
    a, aa = f(hot, anim, "side", i)
    b, ba = f(hot, anim, "front", i)
    c, ca = f(cold, anim, "side", i, flip=True)
    return [(a, (-34, 10), aa), (b, (2, 10), ba), (c, (36, 10), ca)]


def _row(mode: str, k: int = 5):
    tiles = []
    for (hot, cold, name) in ((DAY, DAY_COLD, "BEFORE: STORYBOOK"), (BLACK, BLACK_COLD, "REJECTED: JUST BLACK"),
                              (SHEET, COLD, "NEW: THE GRATE HOUND")):
        where = "IN THE LANTERN'S LIGHT" if mode == "lit" else "AT NIGHT, OUTSIDE THE LIGHT"
        im = up(scene("study", _dogs(hot, cold, "routine"), mode, w=120, h=56, wick_at=(-58, 2) if mode == "lit" else None), k)
        tiles.append(label(im, f"{name} - {where}", (6, 4)))
    return grid(tiles, 3)


POSES = [  # (label, sheet, anim, dir, frame, spot)
    ("IDLE (HOT)", SHEET, "idle", "side", 0, "study"),
    ("THE TIC: BREATH FLARES THE COALS", SHEET, "idle", "side", 3, "study"),
    ("THE TIC: SNORTS ASH", SHEET, "idle", "side", 4, "study"),
    ("TROT", SHEET, "routine", "side", 2, "study"),
    ("TELL: CHEST TO THE FLOOR", SHEET, "tell", "side", 5, "study"),
    ("THE BOUND", SHEET, "commit", "side", 1, "study"),
    ("THE SLAM", SHEET, "commit", "side", 4, "study"),
    ("OPEN: HOT LANDING (PANTS)", SHEET, "recover", "side", 1, "study"),
    ("LANDED IN THE DARK: QUENCH", COLD, "quench", "side", 1, "study"),
    ("QUENCHED: WIDE OPEN", COLD, "recover", "side", 1, "study"),
    ("COLD: AN EMPTY GRATE", COLD, "routine", "side", 0, "study"),
    ("COLD TIC: SNIFFS FOR LIGHT", COLD, "idle", "side", 5, "study"),
    ("ASLEEP, COLD (ONE LAST COAL)", COLD, "sleep", "side", 2, "study"),
    ("STAGGER", SHEET, "stagger", "side", 0, "study"),
    ("FRONT (FACING YOU)", SHEET, "routine", "front", 0, "study"),
    ("FRONT TELL", SHEET, "tell", "front", 5, "study"),
    ("BACK (WALKING AWAY)", SHEET, "routine", "back", 0, "study"),
    ("COLD FRONT", COLD, "routine", "front", 0, "study"),
    ("THE KITCHEN'S ANDIRON (SIDE)", SHEET, "andiron", "side", 0, "copper"),
    ("ANDIRON (END ON)", SHEET, "andiron", "back", 0, "hearth"),
    ("WAKING: THE IRON GIVES", SHEET, "transform", "side", 1, "copper"),
    ("WAKING: A DARK HOUND", SHEET, "transform", "side", 2, "copper"),
    ("WAKING: THE COALS CATCH", SHEET, "transform", "side", 4, "copper"),
    ("NOTICE", SHEET, "notice", "side", 0, "study"),
]


def _pose_tiles(k: int = 4):
    out = []
    for (txt, sh, anim, d, i, spot) in POSES:
        fr, anc = f(sh, anim, d, i)
        im = up(scene(spot, [(fr, (0, 12), anc)], "lit", w=56, h=44, wick_at=(-30, 8)), k)
        out.append(label(im, txt, (4, 3)))
    return grid(out, 6)


def _lineup(spot: str, mode: str, k: int):
    items = [(WICK, "idle", "side", 0, False, -96), (SHEET, "idle", "side", 0, False, -68),
             (SHEET, "routine", "front", 0, False, -40), (SHEET, "routine", "back", 0, False, -18),
             (COLD, "routine", "side", 0, True, 8), (SHEET, "andiron", "side", 0, False, 36),
             (FROG, "routine", "side", 0, False, 64), (KEEPER, "routine", "side", 0, True, 104)]
    sp = []
    for (sh, a, d, i, fl, x) in items:
        fr, anc = f(sh, a, d, i, fl)
        sp.append((fr, (x, 34), anc))
    im = scene(spot, sp, mode, w=232, h=112, wick_at=(-96, 26) if mode == "lit" else (-300, 26))
    return up(im, k)


def showcase(out: Path) -> None:
    head = Image.new("RGBA", (1900, 40), BG + (255,))
    d = ImageDraw.Draw(head)
    d.text((8, 4), "THE GRATE HOUND - the firedog (D4E). Left to right: the storybook dog, the black dog you rejected, "
                   "the new one (hot side, hot front, cold side).", fill=(255, 244, 220))
    d.text((8, 20), "Top: in Wick's lantern light in the Fireplace Study. Second: at night as the game draws it now "
                    "(the 2026-12-04 darker night), outside the light.", fill=(255, 244, 220))
    poses = caption(_pose_tiles(4), "KEY POSES at 4x, in the lantern's light (the kitchen's andiron by its range)")
    l1 = _lineup("hearth", "lit", 1)
    l2 = _lineup("hearth", "lit", 2)
    n1 = _lineup("lawn", "night", 1)
    n2 = _lineup("lawn", "night", 2)
    strip = caption(grid([l1, l2, n1, n2], 4, gap=10), "TRUE GAME SIZE (1x, then 2x): Wick, the hound (side, front, back), "
                    "cold, the andiron, the Doorman, the Curfew Keeper. The kitchen in the light, then the lawn at night.")
    stack([head, _row("lit"), _row("night"), poses, strip]).save(out / "showcase.png")
    print("[firedog] showcase ->", out / "showcase.png")


def motion_gif(out: Path, k: int = 4) -> None:
    """The tic into the bound: idle (breath, snort, head snap, poker tick), then the tell, the leap, the slam, the
    pant; side view, lit, in the Fireplace Study. Frame times from the sheet (tell and leap at their game lengths)."""
    import json
    j = json.load(open(SHEET.with_suffix(".json")))
    seq = []
    for anim, scale in (("idle", 1.0), ("tell", 0.42 / 0.55), ("commit", 0.24 / 0.31), ("recover", 1.0)):
        ms = j["animations"][anim]["dirs"]["side"]["ms"]
        for i, m in enumerate(ms):
            seq.append((anim, i, max(40, int(m * scale))))
    frames, durs = [], []
    for (anim, i, m) in seq:
        fr, anc = f(SHEET, anim, "side", i)
        dx = 0
        if anim == "commit":
            dx = round(i * 6)
        elif anim == "recover":
            dx = 30
        im = scene("study", [(fr, (dx - 14, 12), anc)], "lit", w=96, h=52, wick_at=(-40, 8))
        frames.append(up(im, k).convert("P", palette=Image.ADAPTIVE, colors=64))
        durs.append(m)
    frames[0].save(out / "idle_tell.gif", save_all=True, append_images=frames[1:], duration=durs, loop=0, disposal=2)
    print("[firedog] gif ->", out / "idle_tell.gif")


def concepts(out: Path) -> None:
    """Three directions at final size (idle side + front), as silhouettes and filled, on the study floor at night."""
    from firedog_body import draw
    from firedog_parts import Pose, with_
    a = [Pose(d="side", fire=0.65), Pose(d="front", fire=0.65)]
    b = [with_(p, land=1.0, breath=1.0, tail=5.0, head=(0, 2)) for p in a]                  # low and heavy
    c = [with_(p, fire=0.0, eyes="wide", jaw=0.7, ears="up") for p in a]                    # fire only in the head
    rows = []
    for name, ps in (("A THE GRATE HOUND (kept): gaunt, a fire grate for a ribcage", a),
                     ("B THE ANDIRON MASTIFF: low, heavy, splayed", b),
                     ("C THE EMBER SKULL: dark iron, fire only in the eyes and mouth", c)):
        frs = [draw(p) for p in ps]
        sp = []
        for i, fr in enumerate(frs):
            sil = Image.new("RGBA", fr.size, (0, 0, 0, 0))
            sil.paste((13, 11, 30, 255), mask=fr.split()[3])
            sp += [(sil, (-50 + i * 30, 10), (24, 40)), (fr, (12 + i * 30, 10), (24, 40))]
        rows.append(label(up(scene("study", sp, "lit", w=150, h=50, wick_at=(-90, 6)), 4), name, (6, 4)))
    out.mkdir(parents=True, exist_ok=True)
    stack(rows).save(out / "concepts.png")
    print("[firedog] concepts ->", out / "concepts.png")


def main(out: Path) -> None:
    out.mkdir(parents=True, exist_ok=True)
    showcase(out)
    motion_gif(out)
    concepts(out)
    _lineup("study", "lit", 1).save(out / "final_1x.png")
    stack([_lineup("hearth", "lit", 3), _lineup("lawn", "night", 3)]).save(out / "with_keeper.png")
