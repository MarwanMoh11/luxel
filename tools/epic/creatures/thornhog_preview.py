#!/usr/bin/env python3
"""Previews for the Pincushion (kind `thornhog`, D4E): the hog on its demo grounds (the Observatory road, the Manor
gardens' lawn, the forecourt road) inside Wick's lantern pool and at night as the game draws it since the darker
world of 2026-12-04 (darkness.gdshader: cool (0.21, 0.26, 0.44), floor 0.19, night base 0.88, the lantern's reveal
(0.98, 0.89, 0.72) x 0.70; the maths of docs/fullgame/compete/work/d4d/night_composite.py `new_path`), beside Wick,
the Doorman and the Curfew Keeper. Writes the D4E deliverables to docs/fullgame/compete/work/d4e/thornhog/.

  uv run --no-project --with pillow --with numpy python tools/epic/creatures/thornhog_preview.py [out_dir]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[3]
ART = ROOT / "luxel/art/islands/1"
LIGHTS = ROOT / "docs/fullgame/compete/work/d4c_n3/lights.json"
SPOTS = {"road": ("overworld", (304, 384)), "lawn": ("manor_gardens", (192, 344)),
         "forecourt": ("belfry_forecourt", (200, 216)), "roses": ("manor_gardens", (544, 440))}
SHEET = ROOT / "luxel/art/enemies/thornhog.png"
DAY = ROOT / "docs/fullgame/compete/work/d4c_n1/day/thornhog.png"
BLACK = ROOT / "docs/fullgame/compete/work/d4e/thornhog/black/thornhog.png"
WICK = ROOT / "luxel/art/wick/wick.png"
FROG = ROOT / "luxel/art/enemies/warden.png"
KEEPER = ROOT / "luxel/art/enemies/curfew_keeper.png"
BG = (24, 20, 44)


def _c(h):
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (1, 3, 5)])


NIGHT, DEEP, GOLD = _c("#211a3b"), _c("#263873"), _c("#ffd98c")


def _ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def darken(src: np.ndarray, lights: list) -> np.ndarray:
    """Outdoor Bell Isle night since 2026-12-04 (N3 new_path with the darker constants)."""
    H, W, _ = src.shape
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float64) + 0.5
    luma = src @ np.array([0.299, 0.587, 0.114])
    chroma = src.max(2) - src.min(2)
    fg = _ss(0.065, 0.115, luma)[..., None]
    bg = _ss(0.58, 0.84, luma)
    eff = np.clip(0.88 + 0.56 * 0.20, 0.60, 0.97)
    lit = np.zeros((H, W)); lan = np.zeros((H, W)); haze = np.zeros((H, W)); near = np.zeros((H, W))
    for (lx, ly, R, w, is_l) in lights:
        if not is_l:
            w = w * 0.85
        d = np.hypot(xx - lx, yy - ly); n = np.clip(1 - d / R, 0, 1)
        sn = n * n * (3 - 2 * n); pl = np.clip(np.power(sn, 1.25) * w * 1.35, 0, 1)
        lit = np.maximum(lit, pl)
        if is_l:
            lan = np.maximum(lan, pl)
            nd = np.clip(1 - d / (R * 2.3), 0, 1); near = np.maximum(near, nd * nd * (3 - 2 * nd))
        hz = np.clip(1 - d / (R * 1.45), 0, 1)
        haze = np.maximum(haze, hz * hz * hz * min(w, 1.2))
    shadow = np.clip((1 - lit) * eff, 0, 1)[..., None]
    cool = np.array([0.21, 0.26, 0.44])
    shape = (1.0 - 0.2 + 0.4 * luma)[..., None]
    amb = np.maximum(src * cool * shape + NIGHT * 0.08 * fg, DEEP * 0.19 * fg)
    amb = amb * (1.0 - 0.38 * (1.0 - near))[..., None]
    amb_old = np.maximum(src * np.array([0.36, 0.44, 0.64]) + NIGHT * 0.11 * fg, DEEP * 0.32 * fg)
    acc = np.maximum(_ss(0.40, 0.52, chroma), _ss(0.80, 0.92, luma))[..., None]
    amb = amb + (np.maximum(amb, amb_old) - amb) * acc
    out = src + (amb - src) * shadow * (1 - (bg * 0.38)[..., None])
    out = out + ((src * np.array([0.98, 0.89, 0.72]) + GOLD * 0.10) - out) * lan[..., None] * 0.70
    hz = (haze * shadow[..., 0])[..., None]
    out = out + GOLD * hz * 0.16 * 0.45 + (out * np.array([1.12, 1.03, 0.88]) - out) * hz * 0.32
    return np.clip(out, 0, 1)


def _arr(im):
    return np.asarray(im.convert("RGB")).astype(np.float64) / 255.0


def _img(a):
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))


def scene(sprites: list, spot: str, mode: str, w: int = 160, h: int = 90, wick_at=None) -> Image.Image:
    """`sprites`: [(RGBA frame, (x, y) of its anchor in the crop, anchor)]. mode: lit | night | day."""
    room, (cx, cy) = SPOTS[spot]
    x0, y0 = cx - w // 2, cy - h // 2
    g = Image.open(ART / f"{room}_ground.png").convert("RGBA")
    big = Image.new("RGBA", (w + 400, h + 400), (13, 11, 30, 255))
    big.alpha_composite(g.crop((x0 - 200, y0 - 200, x0 + w + 200, y0 + h + 200)))
    for (fr, (sx, sy), anc) in sprites:
        big.alpha_composite(fr, (int(sx - anc[0] + 200), int(sy - anc[1] + 200)))
    if mode in ("lit", "night"):
        pools = json.load(open(LIGHTS))[room]["pools"]
        L = [(p[0] - x0 + 200, p[1] - y0 + 200, p[2], p[3], False) for p in pools]
        if wick_at is None:
            wick_at = (w // 2 - 10, h // 2 + 6) if mode == "lit" else (w // 2 - 130, h // 2 + 10)
        L.append((wick_at[0] + 200, wick_at[1] + 200 - 2, 118.0 * 0.86, 1.42, True))
        big = _img(darken(_arr(big), L)).convert("RGBA")
    return big.crop((200, 200, 200 + w, 200 + h))


def frame_of(sheet: Path, anim: str, d: str, i: int = 0):
    j = json.load(open(sheet.with_suffix(".json")))
    a = j["animations"][anim]
    dd = a["dirs"][d]
    if "rects" in dd:
        r = dd["rects"][min(i, len(dd["rects"]) - 1)]
    else:
        fw, fh = j["frame"]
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


def _f(sheet, anim, d="side", i=0):
    return frame_of(sheet, anim, d, i)


def _flipped(f):
    fr, anc = f
    return fr.transpose(Image.FLIP_LEFT_RIGHT), (fr.width - anc[0], anc[1])


def _stack(rows, W):
    o = Image.new("RGB", (W, sum(r.height for r in rows)), BG)
    y = 0
    for r in rows:
        o.paste(r, (0, y))
        y += r.height
    return o


def showcase(out: Path) -> None:
    W = 1920
    rows = []
    t = Image.new("RGB", (W, 54), BG)
    label(t, "THE PINCUSHION (thornhog, D4E). Left to right: the storybook hog, the black hog you rejected, the new one "
             "(side and front, standing).", (12, 8))
    label(t, "Top row: in Wick's lantern light on the Observatory road. Second row: at night as the game draws it now "
             "(the darker world, outside the light).", (12, 30), (199, 229, 239))
    rows.append(t)
    for mode, txt in (("lit", "IN THE LANTERN'S LIGHT"), ("night", "AT NIGHT, OUTSIDE THE LIGHT")):
        r = Image.new("RGB", (W, 372), BG)
        x = 12
        for sheet, name in ((DAY, "BEFORE: STORYBOOK"), (BLACK, "REJECTED: JUST BLACK"), (SHEET, "NEW: THE PINCUSHION")):
            fs = _f(sheet, "routine")
            fr = _f(sheet, "routine", "front")
            p = label(up(scene([(fs[0], (32, 40), fs[1]), (fr[0], (74, 40), fr[1])], "road", mode, w=104, h=60,
                               wick_at=(30, 70) if mode == "lit" else None), 6), f"{name} - {txt}", (6, 4))
            r.paste(p.crop((0, 0, 620, 360)), (x, 6))
            x += 634
        rows.append(r)
    poses = [("IDLE", "idle", "side", 0), ("THE TIC: SNIFF (THIMBLE UP)", "idle", "side", 2),
             ("THE TIC: PINS RATTLE", "idle", "side", 4), ("WADDLE (HOP)", "routine", "side", 1),
             ("TELL: STARTLED", "tell", "side", 0), ("TELL: CURLS, SEAM GLOWS", "tell", "side", 3),
             ("TELL: LOCKED BALL", "tell", "side", 5), ("ROLL", "commit", "side", 0),
             ("MISS: SKID (BRAKE)", "brake", "side", 1), ("MISSED: DIZZY (OPEN 1x)", "recover", "side", 0),
             ("HIT WICK: PINS UP (NOT OPEN)", "bounce", "side", 1), ("FLIPPED: OPEN 2x", "stagger", "side", 1),
             ("CRASHED: OPEN 1.5x", "crash", "side", 3), ("DAZZLED BY A LAMP: OPEN", "dazzle", "side", 4),
             ("FRONT", "idle", "front", 0), ("BACK", "idle", "back", 0), ("ROLL, FRONT", "commit", "front", 1),
             ("FLIPPED, FRONT", "stagger", "front", 0)]
    n_rows = (len(poses) + 5) // 6
    pr = Image.new("RGB", (W, 54 + n_rows * 236), BG)
    label(pr, "KEY POSES at 4x in the lantern's light on the gardens' lawn (labels say what each pose is for; "
              "the warm light shows only where it is open or about to roll).", (12, 10))
    for i, (txt, a, d, fi) in enumerate(poses):
        f = _f(SHEET, a, d, fi)
        p = label(up(scene([(f[0], (25, 44), f[1])], "lawn", "lit", w=50, h=56, wick_at=(25, 50)), 4), txt, (6, 4))
        pr.paste(p.crop((0, 0, 200, 224)), (12 + (i % 6) * 316, 44 + (i // 6) * 236))
    rows.append(pr)
    tr = Image.new("RGB", (W, 260), BG)
    label(tr, "TRUE GAME SIZE (1x, then 2x), at night: Wick, the new hog (side, front, ball, on its back), the Doorman, "
              "the Curfew Keeper. Observatory road, then the gardens' lawn.", (12, 8))
    x = 12
    for spot in ("road", "lawn"):
        sp = _lineup()
        sc = scene(sp, spot, "night", w=236, h=76, wick_at=(18, 62))
        tr.paste(sc, (x, 40))
        tr.paste(up(sc, 2), (x + 246, 40))
        x += 246 + 482 + 20
    rows.append(tr)
    o = _stack(rows, W)
    out.mkdir(parents=True, exist_ok=True)
    o.save(out / "showcase.png")
    print("showcase ->", out / "showcase.png", o.size)


def _lineup():
    wk, kp, fg = _f(WICK, "idle"), _f(KEEPER, "routine"), _f(FROG, "routine")
    sp = [(wk[0], (18, 62), wk[1])]
    for i, (a, d) in enumerate((("idle", "side"), ("idle", "front"), ("commit", "side"), ("stagger", "side"))):
        f = _f(SHEET, a, d)
        sp.append((f[0], (48 + i * 28, 60), f[1]))
    sp.append((fg[0], (166, 60), fg[1]))
    sp.append((kp[0], (212, 66), kp[1]))
    return sp


def motion_gif(out: Path) -> None:
    """The idle with its tic, the tell, a roll toward Wick's light, the miss (brake, dizzy), at 4x on the night lawn
    at the edge of the lantern's pool; the draw code's tell shiver and (slowed) the roll's travel are added."""
    j = json.load(open(SHEET.with_suffix(".json")))
    seq = []
    for a, reps in (("idle", 2), ("tell", 1), ("commit", 3), ("brake", 1), ("recover", 2), ("idle", 1)):
        dd = j["animations"][a]["dirs"]["side"]
        for _ in range(reps):
            for i in range(len(dd["ms"])):
                seq.append((a, i, dd["ms"][i], len(dd["ms"])))
    frames, durs = [], []
    x_at = 30.0
    for (a, i, ms, n) in seq:
        f = _f(SHEET, a, "side", i)
        dx = 0.0
        if a == "tell" and i >= 3:
            dx = 1.0 if i % 2 == 0 else -1.0
        if a == "commit":
            x_at += 320.0 * ms / 1000.0 * 0.28
        if a == "brake":
            x_at += 6.0
        sc = scene([(f[0], (x_at + dx, 40), f[1])], "lawn", "night", w=140, h=56, wick_at=(104, 40))
        frames.append(up(sc, 4).convert("P", palette=Image.ADAPTIVE, colors=255))
        durs.append(int(ms))
    out.mkdir(parents=True, exist_ok=True)
    frames[0].save(out / "idle_tell.gif", save_all=True, append_images=frames[1:], duration=durs, loop=0, disposal=2)
    print("gif ->", out / "idle_tell.gif", len(frames))


def finals(out: Path) -> None:
    """final_4x (day | black | new in light, at night) and final_1x (every ground, lit and night)."""
    rows = []
    for mode, txt in (("lit", "LANTERN LIGHT"), ("night", "NIGHT NOW")):
        sp = []
        for i, (sheet, a, d) in enumerate(((DAY, "routine", "side"), (BLACK, "routine", "side"), (SHEET, "idle", "side"),
                                           (SHEET, "idle", "front"), (SHEET, "commit", "side"), (SHEET, "stagger", "side"))):
            f = _f(sheet, a, d)
            sp.append((f[0], (22 + i * 42, 44), f[1]))
        rows.append(label(up(scene(sp, "road", mode, w=270, h=54, wick_at=(130, 50) if mode == "lit" else None), 4),
                          f"{txt}: day | rejected black | new side, front, rolling, on its back", (6, 4)))
    _stack(rows, rows[0].width).save(out / "final_4x.png")
    strips = []
    for spot in ("road", "lawn", "forecourt"):
        for mode in ("lit", "night"):
            strips.append(scene(_lineup(), spot, mode, w=240, h=72, wick_at=(110, 56) if mode == "lit" else None))
    o1 = Image.new("RGB", (244 * 2, 76 * 3), BG)
    for i, sc in enumerate(strips):
        o1.paste(sc, ((i % 2) * 244, (i // 2) * 76))
    o1.save(out / "final_1x.png")
    print("finals ->", out)


if __name__ == "__main__":
    o = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "docs/fullgame/compete/work/d4e/thornhog"
    showcase(o)
    motion_gif(o)
    finals(o)
