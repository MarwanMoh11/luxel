#!/usr/bin/env python3
"""Previews for the Sermon Bird (kind `lectern_eagle`, D4E): the bird where it stands in the demo (the Manor's
hall, pantry, foyer, vault and coal cellar), as the game draws those rooms at night today (the indoor branch of the
2026-12-04 darkness maths, copied from docs/fullgame/compete/work/d4d/night_composite.py `new_path`), in Wick's
lantern pool, and beside Wick, the Doorman and the Curfew Keeper. Writes the D4E deliverables.

  uv run --no-project --with pillow --with numpy python tools/epic/creatures/lectern_eagle_preview.py [out_dir]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[3]
LIGHTS = ROOT / "docs/fullgame/compete/work/d4c_n3/lights.json"
SHEET = ROOT / "luxel/art/enemies/lectern_eagle.png"
DAY = ROOT / "docs/fullgame/compete/work/d4c_n1/day/lectern_eagle.png"
BLACK = ROOT / "docs/fullgame/compete/work/d4e/lectern_eagle/black/lectern_eagle.png"
WICK = ROOT / "luxel/art/wick/wick.png"
FROG = ROOT / "luxel/art/enemies/warden.png"
KEEPER = ROOT / "luxel/art/enemies/curfew_keeper.png"
SPOTS = {"manor_r7": (188, 252), "manor_r3": (136, 112), "manor_r1": (160, 164), "manor_r10a": (112, 64),
         "manor_r10b": (264, 144)}
BG = (24, 20, 44)


def _c(h):
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (1, 3, 5)])


NIGHT, DEEP, GOLD, DUSK, PLUM = _c("#211a3b"), _c("#263873"), _c("#ffd98c"), _c("#3d2c5c"), _c("#6a3d6f")
P = dict(in_cool=[0.21, 0.175, 0.28], lift_in=0.06, far_dark=0.38, curve=1.25, lamp_mul=0.85, haze=0.16, wax=0.70,
         shape=0.40)


def _ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def darken(src: np.ndarray, L: list, dark: float = 0.56) -> np.ndarray:
    """Indoor night as darkness.gdshader draws it since 2026-12-04 (night_composite.new_path, indoor)."""
    H, W, _ = src.shape
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float64) + 0.5
    luma = src @ np.array([0.299, 0.587, 0.114])
    chroma = src.max(2) - src.min(2)
    fg = _ss(0.065, 0.115, luma)[..., None]
    bg = _ss(0.58, 0.84, luma)
    eff = np.clip(0.88 + dark * 0.20, 0.60, 0.97)
    lit = np.zeros((H, W)); lan = np.zeros((H, W)); haze = np.zeros((H, W)); near = np.zeros((H, W))
    for (lx, ly, R, w, is_l) in L:
        if not is_l:
            w = w * P["lamp_mul"]
        d = np.hypot(xx - lx, yy - ly); n = np.clip(1 - d / R, 0, 1)
        sn = n * n * (3 - 2 * n); pl = np.clip(np.power(sn, P["curve"]) * w * 1.35, 0, 1)
        lit = np.maximum(lit, pl)
        if is_l:
            lan = np.maximum(lan, pl)
            nd = np.clip(1 - d / (R * 2.3), 0, 1); near = np.maximum(near, nd * nd * (3 - 2 * nd))
        hz = np.clip(1 - d / (R * 1.45), 0, 1)
        haze = np.maximum(haze, hz * hz * hz * min(w, 1.2))
    shadow = np.clip((1 - lit) * eff, 0, 1)[..., None]
    shape = (1.0 - P["shape"] * 0.5 + P["shape"] * luma)[..., None]
    amb = np.maximum(src * np.array(P["in_cool"]) * shape + NIGHT * P["lift_in"] * fg, (DUSK * 0.5 + PLUM * 0.5) * 0.19 * fg)
    amb = amb * (1.0 - P["far_dark"] * (1.0 - near))[..., None]
    amb_old = np.maximum(src * np.array([0.36, 0.44, 0.64]) + NIGHT * 0.11 * fg, DEEP * 0.32 * fg)
    acc = np.maximum(_ss(0.40, 0.52, chroma), _ss(0.80, 0.92, luma))[..., None]
    amb = amb + (np.maximum(amb, amb_old) - amb) * acc
    out = src + (amb - src) * shadow * (1 - (bg * 0.38)[..., None])
    out = out + ((src * np.array([0.98, 0.89, 0.72]) + GOLD * 0.10) - out) * lan[..., None] * P["wax"]
    hz = (haze * shadow[..., 0])[..., None]
    out = out + GOLD * hz * P["haze"] * 0.45 + (out * np.array([1.12, 1.03, 0.88]) - out) * hz * P["haze"] * 2.0
    return np.clip(out, 0, 1)


def _arr(im):
    return np.asarray(im.convert("RGB")).astype(np.float64) / 255.0


def _img(a):
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))


def scene(sprites: list, room: str, mode: str, w: int = 120, h: int = 70, wick_at=None, at=None) -> Image.Image:
    """`sprites`: [(RGBA frame, (x, y) of its anchor in the crop, anchor)]. mode: lit | night | day."""
    D = json.load(open(LIGHTS))[room]
    cx, cy = at or SPOTS[room]
    x0, y0 = cx - w // 2, cy - h // 2
    pad = 160
    g = Image.open(ROOT / D["ground"][3].replace("res://", "")).convert("RGBA")
    big = Image.new("RGBA", (g.width + 2 * pad, g.height + 2 * pad), (13, 11, 30, 255))
    big.alpha_composite(g, (pad, pad))
    for (fr, (sx, sy), anc) in sprites:
        big.alpha_composite(fr, (int(x0 + sx - anc[0] + pad), int(y0 + sy - anc[1] + pad)))
    if mode != "day":
        L = [(p[0] + pad, p[1] + pad, p[2], p[3], False) for p in D["pools"]]
        if wick_at is None:
            wick_at = (w // 2 - 20, h // 2 + 10) if mode == "lit" else (w // 2 - 170, h // 2)
        L.append((x0 + wick_at[0] + pad, y0 + wick_at[1] - 2 + pad, 132.0 * 0.86, 1.42, True))
        big = _img(darken(_arr(big), L)).convert("RGBA")
    return big.crop((x0 + pad, y0 + pad, x0 + pad + w, y0 + pad + h))


def frame_of(sheet: Path, anim: str, d: str, i: int = 0):
    j = json.load(open(sheet.with_suffix(".json")))
    a = j["animations"][anim]
    r = a["dirs"][d]["rects"][min(i, len(a["dirs"][d]["rects"]) - 1)]
    im = Image.open(sheet).convert("RGBA").crop((r[0], r[1], r[0] + r[2], r[1] + r[3]))
    return im, tuple(a.get("anchor", j["anchor"]))


def label(im: Image.Image, txt: str, xy=(4, 2), col=(255, 244, 220)) -> Image.Image:
    d = ImageDraw.Draw(im)
    x, y = xy
    for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        d.text((x + ox, y + oy), txt, fill=(13, 11, 30))
    d.text((x, y), txt, fill=col)
    return im


def up(im: Image.Image, k: int) -> Image.Image:
    return im.resize((im.width * k, im.height * k), Image.NEAREST)


def stack(rows: list, w: int) -> Image.Image:
    o = Image.new("RGB", (w, sum(r.height for r in rows)), BG)
    y = 0
    for r in rows:
        o.paste(r, (0, y))
        y += r.height
    return o


# ------------------------------------------------------------------------------------------------- deliverables
def showcase(out: Path) -> None:
    """Then / rejected / now at 6x, lit and at night in the Hall of Eyes; key poses at 4x; true size beside Wick,
    the Doorman and the Keeper, in the hall and the coal cellar."""
    W = 1920
    rows = []
    t = Image.new("RGB", (W, 54), BG)
    label(t, "THE SERMON BIRD - the lectern eagle (D4E). Left to right: the storybook brass eagle, the black one you "
             "rejected, the new one (side and front).", (12, 8))
    label(t, "Top row: in Wick's lantern light. Second row: at night as the game draws the Manor today (outside the "
             "light). Floor: the Hall of Shifting Eyes (manor_r7), where it is taught.", (12, 30), (199, 229, 239))
    rows.append(t)
    for mode, txt in (("lit", "IN THE LANTERN'S LIGHT"), ("night", "AT NIGHT, OUTSIDE THE LIGHT")):
        r = Image.new("RGB", (W, 372), BG)
        x = 12
        for sheet, name in ((DAY, "BEFORE: BRASS"), (BLACK, "REJECTED: JUST BLACK"), (SHEET, "NEW: THE SERMON BIRD")):
            a = "idle" if sheet == SHEET else "routine"
            fs, fr = frame_of(sheet, a, "side"), frame_of(sheet, a, "front")
            sc = scene([(fs[0], (34, 50), fs[1]), (fr[0], (74, 50), fr[1])], "manor_r7", mode, w=104, h=60,
                       wick_at=(20, 64) if mode == "lit" else None, at=(250, 262))
            p = label(up(sc, 6), f"{name} - {txt}", (6, 4))
            r.paste(p.crop((0, 0, 620, 360)), (x, 6))
            x += 634
        rows.append(r)
    poses = [("IDLE (READING THE ROOM)", "idle", "side", 0), ("THE TIC: IT TURNS A PAGE", "idle", "side", 4),
             ("NOTICE: THE HOOK CATCHES LIGHT", "notice", "side", 2), ("HUNTING HOP", "hunt", "side", 2),
             ("TELL: COILS, GAPES, HOOK BLAZES", "tell", "side", 5), ("LUNGE", "commit", "side", 2),
             ("TELL FROM THE FRONT", "tell", "front", 5), ("FRONT: HOOD, HOOK, MANTLED (HARD)", "idle", "front", 0),
             ("BACK: THE OPEN BOOK (SOFT)", "idle", "back", 0), ("PECKING THE LANTERN", "peck", "side", 0),
             ("PECK FROM THE FRONT: PAGES SHOW", "peck", "front", 0), ("REELING", "stagger", "side", 1)]
    pr = Image.new("RGB", (W, 54 + 2 * 236), BG)
    label(pr, "KEY POSES at 4x, in the lantern's light in the Hall of Eyes (labels say what each pose is for).", (12, 10))
    for i, (txt, a, d, fi) in enumerate(poses):
        f = frame_of(SHEET, a, d, fi)
        sc = scene([(f[0], (24, 46), f[1])], "manor_r7", "lit", w=50, h=56, wick_at=(25, 64), at=(262, 262))
        p = label(up(sc, 4), txt)
        pr.paste(p.crop((0, 0, 200, 224)), (12 + (i % 6) * 316, 44 + (i // 6) * 236))
    rows.append(pr)
    tr = Image.new("RGB", (W, 300), BG)
    label(tr, "TRUE GAME SIZE (1x, then 2x): Wick, the new eagle (side, front, back, pecking), the Doorman, the Curfew "
              "Keeper. The Hall of Eyes, then the coal cellar (manor_r10b), at night.", (12, 8))
    x = 12
    for room in ("manor_r7", "manor_r10b"):
        wk, fg, kp = frame_of(WICK, "idle", "side"), frame_of(FROG, "routine", "side"), frame_of(KEEPER, "routine", "side")
        sp = [(wk[0], (16, 66), wk[1])]
        for i, (a, d) in enumerate((("idle", "side"), ("idle", "front"), ("idle", "back"), ("peck", "side"))):
            f = frame_of(SHEET, a, d)
            sp.append((f[0], (46 + i * 30, 66), f[1]))
        sp.append((fg[0], (176, 66), fg[1]))
        sp.append((kp[0], (214, 72), kp[1]))
        sc = scene(sp, room, "night", w=236, h=84, wick_at=(16, 66))
        tr.paste(sc, (x, 40))
        tr.paste(up(sc, 2), (x + 246, 40))
        x += 246 + 482 + 20
    rows.append(tr)
    o = stack(rows, W)
    out.mkdir(parents=True, exist_ok=True)
    o.save(out / "showcase.png")
    print("showcase ->", out / "showcase.png", o.size)


def motion_gif(out: Path) -> None:
    """The idle with its tic, the notice, the hunt, the tell into the lunge, the recovery; then a throw: the peck.
    At 4x in the Hall of Eyes at night, Wick's lantern to the right. Brain-side motion (the tell's pull-back, the
    lunge's travel) is copied from the brain's numbers."""
    j = json.load(open(SHEET.with_suffix(".json")))
    seq = [("idle", 2), ("notice", 1), ("hunt", 1), ("tell", 1), ("commit", 1), ("recover", 1), ("peck", 3)]
    frames, durs = [], []
    x_at = 40.0
    for (a, reps) in seq:
        dd = j["animations"][a]["dirs"]["side"]
        n = len(dd["ms"])
        for _ in range(reps):
            for i in range(n):
                f = frame_of(SHEET, a, "side", i)
                off = 0.0
                if a == "tell":
                    off = -2.0 * (i + 1) / n
                if a == "commit":
                    off = 34.0 * (i + 1) / n
                if a == "recover" and i == 0:
                    x_at += 34.0
                sc = scene([(f[0], (x_at + (off if a != "recover" and a != "peck" else 0.0), 48), f[1])], "manor_r7",
                           "lit", w=120, h=60, wick_at=(112, 50), at=(270, 262))
                frames.append(up(sc, 4).convert("P", palette=Image.ADAPTIVE, colors=255))
                durs.append(int(dd["ms"][i]))
    out.mkdir(parents=True, exist_ok=True)
    frames[0].save(out / "idle_tell.gif", save_all=True, append_images=frames[1:], duration=durs, loop=0, disposal=2)
    print("gif ->", out / "idle_tell.gif", len(frames))


def finals(out: Path) -> None:
    """final_4x: every room it stands in, lit and at night; with_keeper: the family at 3x."""
    rows = []
    for room in ("manor_r7", "manor_r1", "manor_r3", "manor_r10a", "manor_r10b"):
        for mode in ("lit", "night"):
            sp = []
            for i, (a, d, fi) in enumerate((("idle", "side", 0), ("idle", "front", 0), ("idle", "back", 0),
                                            ("tell", "side", 5), ("peck", "front", 0))):
                f = frame_of(SHEET, a, d, fi)
                sp.append((f[0], (20 + i * 36, 44), f[1]))
            sc = scene(sp, room, mode, w=190, h=50, wick_at=(95, 52) if mode == "lit" else None)
            rows.append(label(up(sc, 4), f"{room} {'LANTERN LIGHT' if mode == 'lit' else 'NIGHT TODAY'}: side, front, back, tell, peck"))
    stack(rows, rows[0].width).save(out / "final_4x.png")
    wk, fg, kp = frame_of(WICK, "idle", "side"), frame_of(FROG, "routine", "side"), frame_of(KEEPER, "routine", "side")
    sp = [(wk[0], (24, 62), wk[1]), (fg[0], (100, 62), fg[1]), (kp[0], (150, 68), kp[1])]
    for i, d in enumerate(("side", "front")):
        f = frame_of(SHEET, "idle", d)
        sp.append((f[0], (52 + i * 24, 62), f[1]))
    keep_rows = [label(up(scene(sp, "manor_r7", m, w=190, h=76, wick_at=(24, 62) if m == "lit" else None), 3), t)
                 for m, t in (("lit", "LANTERN LIGHT"), ("night", "NIGHT TODAY"))]
    stack(keep_rows, keep_rows[0].width).save(out / "with_keeper.png")
    print("finals ->", out)


if __name__ == "__main__":
    o = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "docs/fullgame/compete/work/d4e/lectern_eagle"
    showcase(o)
    motion_gif(o)
    finals(o)
