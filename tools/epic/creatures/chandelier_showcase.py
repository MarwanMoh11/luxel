#!/usr/bin/env python3
"""The D4E deliverables for the Chandelier: showcase.png (laid out like the Doorman's), idle_tell.gif, concepts.png.
Run through chandelier_preview.py:

  uv run --no-project --with pillow --with numpy python tools/epic/creatures/chandelier_preview.py showcase
  ... chandelier_preview.py gif      ... chandelier_preview.py concepts
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image

import chandelier_preview as V

ROOT = V.ROOT
NEW = ROOT / "luxel/art/bosses/chandelier.png"
DAY = ROOT / "docs/fullgame/compete/work/d4c_n4/before_sheets/chandelier.png"
BLACK = ROOT / "docs/fullgame/compete/work/d4e/chandelier/black/chandelier.png"
WICK = ROOT / "luxel/art/wick/wick.png"
FROG = ROOT / "luxel/art/enemies/warden.png"
KEEPER = ROOT / "luxel/art/enemies/curfew_keeper.png"


def _sheet(level: int) -> Path:
    return NEW if level == 0 else NEW.with_name(f"chandelier_d{level}.png")


def _f(sheet, anim, d="front", i=0):
    return V.frame_of(sheet, anim, d, i)


def _text_row(txt: str, w: int, h: int = 22) -> Image.Image:
    im = Image.new("RGBA", (w, h), V.BG + (255,))
    return V.label(im, txt, (6, 5))


def showcase(out: Path) -> None:
    rows = []
    W = 1900
    rows.append(_text_row("THE CHANDELIER - the Last Dancer (D4E). Left to right: the storybook boss, this morning's black clean-up, "
                          "the new one. Top: the ballroom lit (the fight). Second: at night outside the light.", W))
    for mode, name in (("lit", "IN THE LIT BALLROOM"), ("night", "AT NIGHT, OUTSIDE THE LIGHT")):
        cells = []
        for sheet, tag in ((DAY, "BEFORE: STORYBOOK"), (BLACK, "REJECTED STYLE: JUST BLACK"), (NEW, "NEW: THE LAST DANCER")):
            sp = []
            for k, d in enumerate(("front", "side")):
                fr, anc = _f(sheet, "routine", d)
                sp.append((fr, (52 + k * 54, 84), anc))
            cells.append(V.label(V.up(V.scene(sp, mode, w=158, h=92), 4), f"{tag} - {name}", (6, 4)))
        rows.append(V.row(cells, gap=8))
    rows.append(_text_row("KEY POSES at 4x in the lit ballroom (labels say what each pose is for).", W))
    poses = [
        ("routine", "front", 0, 0, "IDLE: HANGING BY HER TIARA"), ("routine", "side", 2, 0, "IDLE SIDE"),
        ("routine", "back", 0, 0, "BACK: THE BOW, THE BUN"), ("tic", "front", 1, 0, "TIC 1: CHIN UP"),
        ("tic", "front", 3, 0, "TIC 2: THE CURTSEY"), ("tic", "front", 5, 0, "TIC 3: THE COLD STARE"),
        ("tell", "front", 5, 0, "TELL: CANDLES FLUNG UP, FLARING"), ("swing", "side", 2, 0, "SWING (A WALTZ)"),
        ("wax", "front", 3, 0, "WAX POUR"), ("stagger", "front", 1, 0, "CHAIN SNAPS: HEART OPEN"),
        ("hurt", "front", 0, 0, "A LANDED HIT"), ("phase2", "front", 1, 2, "PHASE 2: GLARING"),
        ("routine", "front", 0, 1, "DAMAGE 1: A SCONCE GONE"), ("routine", "front", 0, 2, "DAMAGE 2: AN ARM, HAIR LOOSE"),
        ("routine", "front", 0, 3, "DAMAGE 3: RIB AND HEM SPLIT"), ("routine", "front", 0, 4, "DAMAGE 4: TIARA ASKEW"),
        ("routine", "front", 0, 5, "FALLEN: ONLY THE HEART"), ("spin", "front", 2, 5, "FALLEN: THE PIROUETTE"),
    ]
    cells = []
    for (a, d, i, lv, txt) in poses:
        fr, anc = _f(_sheet(lv), a, d, i)
        cells.append(V.label(V.up(V.scene([(fr, (40, 66), anc)], "lit", w=80, h=74), 4), txt, (5, 4)))
    for k in range(0, len(cells), 6):
        rows.append(V.row(cells[k:k + 6], gap=8))
    rows.append(_text_row("TRUE GAME SIZE (1x, then 2x): Wick, the Doorman, the Chandelier (front, side, tell, open), the "
                          "Curfew Keeper. The ballroom lit, then at night.", W))
    tr = []
    for mode in ("lit", "night"):
        wk = _f(WICK, "idle", "front") if "idle" in json.load(open(WICK.with_suffix(".json")))["animations"] else _f(WICK, "routine", "front")
        fg = _f(FROG, "routine", "side")
        kp = _f(KEEPER, "routine", "side")
        sp = [(wk[0], (16, 92), wk[1]), (fg[0], (42, 92), fg[1])]
        for k, (a, d, i) in enumerate((("routine", "front", 0), ("routine", "side", 0), ("tell", "front", 5), ("stagger", "front", 1))):
            fr, anc = _f(NEW, a, d, i)
            sp.append((fr, (96 + k * 54, 92), anc))
        sp.append((kp[0], (330, 96), kp[1]))
        sc = V.scene(sp, mode, w=360, h=100, wick_at=(16, 90))
        tr.append(V.row([sc, V.up(sc, 2)], gap=8))
    rows.append(V.col(tr, gap=8))
    o = V.col(rows, gap=8)
    out.mkdir(parents=True, exist_ok=True)
    o.convert("RGB").save(out / "showcase.png")
    print("showcase ->", out / "showcase.png", o.size)


def gif(out: Path) -> None:
    """The idle (hanging, swaying), her curtsey and cold stare, then the tell into the swing, at 4x, lit."""
    j = json.load(open(NEW.with_suffix(".json")))
    seq = []
    for a, d, reps in (("routine", "front", 2), ("tic", "front", 1), ("routine", "front", 1), ("tell", "side", 1),
                       ("swing", "side", 1), ("recover", "side", 1)):
        dd = j["animations"][a]["dirs"][d]
        for _ in range(reps):
            for i, ms in enumerate(dd["ms"]):
                seq.append((a, d, i, ms))
    frames, durs = [], []
    for (a, d, i, ms) in seq:
        fr, anc = _f(NEW, a, d, i)
        sc = V.scene([(fr, (44, 70), anc)], "lit", w=88, h=78)
        frames.append(V.up(sc, 4).convert("RGB").convert("P", palette=Image.ADAPTIVE, colors=255))
        durs.append(int(ms) if a not in ("swing",) else int(ms) * 2)
    out.mkdir(parents=True, exist_ok=True)
    frames[0].save(out / "idle_tell.gif", save_all=True, append_images=frames[1:], duration=durs, loop=0, disposal=2)
    print("gif ->", out / "idle_tell.gif", len(frames))


def concepts(out: Path) -> None:
    """A: the Hoarder (a dust-sheet shroud, a face in its hood; dropped: too close to the Keeper's coat, the owl's
    cloak and the butler's hood). B: the Last Dancer (kept). C: this morning's black cage (the starting point)."""
    work = out / "work"
    rows = [_text_row("CONCEPTS at final size (1x and 3x), idle front + side, in the lit ballroom.", 1100)]
    a_src = work / "concept_a_hoarder.png"
    cells = []
    if a_src.exists():
        a = Image.open(a_src).convert("RGBA")
        cells.append(V.label(a, "A THE HOARDER (DROPPED: KEEPER'S COAT / OWL'S CLOAK / BUTLER'S HOOD)", (5, 4)))
    for sheet, txt in ((NEW, "B THE LAST DANCER (KEPT)"), (BLACK, "C THE BLACK CAGE (THIS MORNING)")):
        sp = []
        for k, d in enumerate(("front", "side")):
            fr, anc = _f(sheet, "routine", d)
            sp.append((fr, (44 + k * 52, 84), anc))
        sc = V.scene(sp, "lit", w=140, h=92)
        cells.append(V.label(V.row([sc, V.up(sc, 3)], gap=6), txt, (5, 4)))
    rows.append(V.col(cells, gap=8))
    o = V.col(rows, gap=6)
    o.convert("RGB").save(out / "concepts.png")
    print("concepts ->", out / "concepts.png", o.size)
