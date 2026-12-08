#!/usr/bin/env python3
"""Previews for the Chandelet (kind `chandelet`, D4E): the brood on the Grand Ballroom's floor (manor_r11) as the game
draws it: the room's night (the indoor N3/D4C darkness maths, copied from docs/fullgame/compete/work/d4d/
night_composite.py), inside Wick's lantern pool, and in the Chandelier's blackout (the pillar sconces snuffed), where
the brood adds its own small light (chandelier_brood.gd: 44 px at pos - 12) and its three flames are redrawn above the
veil. Beside Wick, the Doorman and the Curfew Keeper for size and family. Writes the D4E images.

  uv run --no-project --with pillow --with numpy python tools/epic/creatures/chandelet_preview.py [out_dir]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
ROOT = Path(__file__).resolve().parents[3]
GROUND = ROOT / "luxel/art/islands/1/manor_r11_ground.png"
LIGHTS = ROOT / "docs/fullgame/compete/work/d4c_n3/lights.json"
SPOT = (168, 228)                    # by the south-west pillar (128, 256), where a snapped chain drops one
SHEET = ROOT / "luxel/art/enemies/chandelet.png"
DAY = ROOT / "docs/fullgame/compete/work/d4c_n1/day/chandelet.png"
BLACK = ROOT / "docs/fullgame/compete/work/d4e/chandelet/black/chandelet.png"
WICK = ROOT / "luxel/art/wick/wick.png"
KEEPER = ROOT / "luxel/art/enemies/curfew_keeper.png"
FROG = ROOT / "luxel/art/enemies/warden.png"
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
    """The indoor night today (night_composite.new_path, indoor): cool plum ambient, far dark, the lantern's warm pool."""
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
    cool = np.array(P["in_cool"])
    tint = DUSK * 0.5 + PLUM * 0.5
    shape = (1.0 - P["shape"] * 0.5 + P["shape"] * luma)[..., None]
    amb = np.maximum(src * cool * shape + NIGHT * P["lift_in"] * fg, tint * 0.19 * fg)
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
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).convert("RGBA")


FLAME_COLS = {(245, 169, 106), (255, 217, 140), (255, 244, 220), (226, 114, 91)}


def scene(sprites: list, mode: str, w: int = 120, h: int = 68, spot=SPOT, wick_at=None) -> Image.Image:
    """sprites: [(RGBA frame, (x, y) of its anchor in the crop, anchor[, brood])]. mode: lit | night | blackout | day.
    A brood sprite (4th item True) carries the brood's small light and, in the blackout, its flames over the veil."""
    cx, cy = spot
    x0, y0 = cx - w // 2, cy - h // 2
    pad = 160
    ground = Image.open(GROUND).convert("RGBA").crop((x0 - pad, y0 - pad, x0 + w + pad, y0 + h + pad))
    base = ground.copy()
    flames = []
    own_light = []
    for spr in sprites:
        fr, (sx, sy), anc = spr[0], spr[1], spr[2]
        ox, oy = int(sx - anc[0] + pad), int(sy - anc[1] + pad)
        base.alpha_composite(fr, (ox, oy))
        if not (len(spr) > 3 and spr[3]):
            continue
        own_light.append((sx, sy))
        px = fr.load()
        for yy in range(fr.height):
            for xx in range(fr.width):
                q = px[xx, yy]
                if q[3] and q[:3] in FLAME_COLS:
                    flames.append((ox + xx, oy + yy, q))
    if mode == "day":
        return base.crop((pad, pad, pad + w, pad + h))
    L = []
    if mode != "blackout":
        for p_ in json.load(open(LIGHTS))["manor_r11"]["pools"]:
            L.append((p_[0] - x0 + pad, p_[1] - y0 + pad, p_[2], p_[3], False))
    if wick_at is None:
        wick_at = (w // 2 - 20, h // 2 + 8) if mode == "lit" else (w // 2 - 150, h // 2 + 10)
    L.append((wick_at[0] + pad, wick_at[1] + pad - 2, 132.0 * 0.86, 1.42, True))
    for (lx, ly) in own_light:
        L.append((lx + pad, ly + pad - 12, 44.0 if mode == "blackout" else 32.0, 1.0 if mode == "blackout" else 0.8, False))
    out = _img(darken(_arr(base), L, dark=0.56 if mode != "blackout" else 0.95))
    if mode == "blackout":   # the brood's overlay: the flames redrawn above the veil
        o = out.load()
        for (x, y, q) in flames:
            o[x, y] = q
    return out.crop((pad, pad, pad + w, pad + h))


def frame_of(sheet: Path, anim: str, d: str, i: int = 0):
    j = json.load(open(sheet.with_suffix(".json")))
    a = j["animations"][anim]
    dd = a["dirs"][d]
    if "rects" in dd:
        r = dd["rects"][min(i, len(dd["rects"]) - 1)]
    else:
        fw, fh = a.get("frame", j["frame"])
        r = [min(i, dd["frames"] - 1) * fw, dd["row"] * fh, fw, fh]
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


def stack(rows: list, gap: int = 8, bg=BG) -> Image.Image:
    W = max(r.width for r in rows)
    H = sum(r.height for r in rows) + gap * (len(rows) - 1)
    o = Image.new("RGBA", (W, H), bg + (255,))
    y = 0
    for r in rows:
        o.alpha_composite(r, (0, y))
        y += r.height + gap
    return o


def row(tiles: list, gap: int = 8, bg=BG) -> Image.Image:
    W = sum(t.width for t in tiles) + gap * (len(tiles) - 1)
    H = max(t.height for t in tiles)
    o = Image.new("RGBA", (W, H), bg + (255,))
    x = 0
    for t in tiles:
        o.alpha_composite(t, (x, 0))
        x += t.width + gap
    return o


# ------------------------------------------------------------------------------------------------- the deliverables
def _f(sheet, anim, d="side", i=0):
    return frame_of(sheet, anim, d, i)


def _pair(sheet, anim="routine", i=0, w=72, h=40):
    a, aa = _f(sheet, anim, "side", i)
    b, ba = _f(sheet, anim, "front", i)
    return [(a, (22, h - 8), aa, True), (b, (52, h - 8), ba, True)]


def showcase(out: Path) -> None:
    W, H, K = 72, 40, 6
    cols = [("BEFORE: STORYBOOK", DAY), ("REJECTED: JUST BLACK", BLACK), ("NEW: THE CHANDELET", SHEET)]
    modes = [("lit", "IN THE LANTERN'S LIGHT"), ("night", "THE BALLROOM AT NIGHT (sconces lit)"),
             ("blackout", "THE BLACKOUT: only its own flames (drawn over the veil)")]
    rows = []
    for mode, mt in modes:
        tiles = []
        for name, sh in cols:
            sp = _pair(sh, w=W, h=H)
            im = scene(sp, mode, w=W, h=H, wick_at=(W // 2, H + 14) if mode == "lit" else None)
            tiles.append(label(up(im, K), f"{name} - {mt}", (6, 4)))
        rows.append(row(tiles))
    head = Image.new("RGBA", (rows[0].width, 34), BG + (255,))
    label(head, "THE CHANDELET - the Chandelier's brood (D4E). Left to right: the storybook brass ring, the black one you "
          "rejected, the new one: a candle-kneed iron spider with a melted wax face.", (6, 4))
    label(head, "Its three flames are the light it stole: two ride on its knees, one burns on its crown. Ballroom floor "
          "(manor_r11) with the game's indoor night maths.", (6, 18))
    poses = [("SCUTTLE (it never stands still)", "routine", "side", 1), ("TIC: FLAME GUTTERS, IT FLINCHES", "flinch", "front", 2),
             ("...THE FLAME CATCHES AGAIN", "flinch", "front", 3), ("NOTICE: IT JERKS UP", "notice", "side", 0),
             ("TELL: REARS, FLAMES CLIMB", "tell", "front", 1), ("TELL: COILED, FLARED, LIT", "tell", "front", 4),
             ("LEAP: PUSH-OFF", "commit", "side", 0), ("LEAP: LEGS FLUNG WIDE", "commit", "front", 2),
             ("COMING DOWN ON THE MARK", "commit", "side", 4), ("CRASH: FLAT, WAX SPLASHED", "crash", "front", 1),
             ("RECOVER (OPEN): ON ITS BACK", "recover", "side", 1), ("STAGGER (WAR CRACK): SNUFFED", "stagger", "front", 2),
             ("WAKE: LANDS AS A DEAD FITTING", "wake", "side", 0), ("WAKE: ROLLS OVER", "wake", "front", 3),
             ("FRONT", "routine", "front", 0), ("BACK: CHAIN STUB, HOOP", "routine", "back", 0)]
    ptiles = []
    for (txt, anim, d, i) in poses:
        fr, anc = _f(SHEET, anim, d, i)
        lift = 5 if anim == "commit" and i in (1, 2, 3) else 0
        im = scene([(fr, (24, 30 - lift), anc, True)], "lit", w=48, h=38, wick_at=(24, 52))
        ptiles.append(label(up(im, 4), txt, (4, 3)))
    prow = [row(ptiles[k:k + 8]) for k in (0, 8)]
    strip = size_strip()
    parts = [head] + rows + [label(Image.new("RGBA", (rows[0].width, 18), BG + (255,)), "KEY POSES at 4x, in the lantern's light", (6, 3))] \
        + prow + [label(Image.new("RGBA", (rows[0].width, 18), BG + (255,)),
                        "TRUE GAME SIZE (1x, then 2x): Wick, the chandelet (side, front, back, tell), the Doorman, the Keeper. "
                        "Ballroom at night, then the blackout.", (6, 3)), strip]
    out.mkdir(parents=True, exist_ok=True)
    stack(parts, gap=6).save(out / "showcase.png")
    print("[chandelet] showcase ->", out / "showcase.png")


def size_strip() -> Image.Image:
    wick, wa = _f(WICK, "idle", "side")
    frog, fa = _f(FROG, "routine", "side")
    keep, ka = _f(KEEPER, "routine", "side")
    Y = 116
    sp = [(wick, (14, Y), wa), (_f(SHEET, "routine", "side")[0], (42, Y), (24, 42), True),
          (_f(SHEET, "routine", "front")[0], (66, Y), (24, 42), True), (_f(SHEET, "routine", "back")[0], (90, Y), (24, 42), True),
          (_f(SHEET, "tell", "front", 4)[0], (114, Y), (24, 42), True), (frog, (146, Y), fa), (keep, (190, Y), ka)]
    tiles = []
    for mode in ("night", "blackout"):
        im = scene(sp, mode, w=220, h=124, spot=(240, 200), wick_at=(14, Y))
        tiles += [im, up(im, 2)]
    return row(tiles)


def motion_gif(out: Path) -> None:
    """The scuttle, the tic (a flame gutters, it flinches), the notice, then the tell, the leap (the brain's 22 px arc),
    the crash and the guttering recovery, at 30 fps on the ballroom floor at night, 3x. The landing ring is a mock
    of the game's (LxTellFx.ring): coral while it follows, cream once locked."""
    import math
    seq = [("routine", 0.70), ("flinch", 0.89), ("routine", 0.35), ("notice", 0.23), ("routine", 0.35),
           ("tell", 0.42), ("commit", 0.40), ("crash", 0.21), ("recover", 0.76), ("routine", 0.35)]
    j = json.load(open(SHEET.with_suffix(".json")))
    frames = []
    for anim, dur in seq:
        a = j["animations"][anim]["dirs"]["side"]
        ms = a["ms"]
        n = int(round(dur * 30))
        for k in range(n):
            t = k / 30.0
            tot = sum(ms) / 1000.0
            tt = (t % tot) if j["animations"][anim]["loop"] else min(t, tot - 1e-3)
            acc, idx = 0.0, 0
            for ii, m in enumerate(ms):
                acc += m / 1000.0
                if tt < acc:
                    idx = ii
                    break
            fr, anc = frame_of(SHEET, anim, "side", idx)
            lift = round(math.sin(min(1.0, t / 0.4) * math.pi) * 22) if anim == "commit" else 0
            sink = 0
            if anim == "tell":
                sink = round(2.0 * t / 0.42)
            x = 30 + (round(46 * min(1.0, t / 0.4)) if anim == "commit" else 0) + (46 if anim in ("crash", "recover") else 0)
            if seq.index((anim, dur)) > 6 and anim == "routine":
                x = 76
            im = scene([(fr, (x, 44 - lift + sink), anc, True)], "night", w=110, h=56)
            if anim in ("tell", "commit"):
                dr = ImageDraw.Draw(im)
                col = (255, 244, 220) if (anim == "commit" or t > 0.26) else (226, 114, 91)
                for q in range(12):
                    a0 = q * 30 + t * 40
                    dr.arc((76 - 14, 44 - 7, 76 + 14, 44 + 7), a0, a0 + 13, fill=col)
            frames.append(up(im, 3).convert("RGB").quantize(colors=255, method=Image.Quantize.MEDIANCUT))
    out.mkdir(parents=True, exist_ok=True)
    frames[0].save(out / "idle_tell.gif", save_all=True, append_images=frames[1:], duration=33, loop=0, disposal=2)
    print("[chandelet] gif ->", out / "idle_tell.gif", len(frames), "frames")


if __name__ == "__main__":
    o = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "docs/fullgame/compete/work/d4e/chandelet"
    showcase(o)
    motion_gif(o)
