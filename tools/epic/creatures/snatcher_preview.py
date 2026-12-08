#!/usr/bin/env python3
"""Previews for the Collector (kind `snatcher`): the bird on the Orchard lawn and the plaza paving, in Wick's lantern
light and at night with the darker world of 2026-12-04 (the night maths of docs/fullgame/compete/work/d4d/
night_composite.py `new_path`, the current darkness.gdshader numbers), beside Wick, the Doorman and the Keeper.

  uv run --no-project --with pillow --with numpy python tools/epic/creatures/snatcher_preview.py [out_dir]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[3]
GROUND = ROOT / "luxel/art/islands/1/overworld_ground.png"
LIGHTS = ROOT / "docs/fullgame/compete/work/d4c_n3/lights.json"
SPOTS = {"plaza": (600, 372), "orchard": (300, 190), "road": (884, 308)}
SHEET = ROOT / "luxel/art/enemies/snatcher.png"
DAY = ROOT / "docs/fullgame/compete/work/d4c_n1/day/snatcher.png"
BLACK = ROOT / "docs/fullgame/compete/work/d4e/snatcher/black/snatcher.png"
WICK = ROOT / "luxel/art/wick/wick.png"
FROG = ROOT / "luxel/art/enemies/warden.png"
KEEPER = ROOT / "luxel/art/enemies/curfew_keeper.png"
BG = (24, 20, 44)


def _c(h):
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (1, 3, 5)])


NIGHT, DEEP, GOLD = _c("#211a3b"), _c("#263873"), _c("#ffd98c")
P = dict(out_cool=[0.21, 0.26, 0.44], lift_out=0.08, far_dark=0.38, curve=1.25, lamp_mul=0.85, haze=0.16, wax=0.70,
         shape=0.40)


def _ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def darken(src: np.ndarray, lights: list, dark: float = 0.56) -> np.ndarray:
    """Outdoor night as darkness.gdshader draws it since 2026-12-04 (night_composite.py new_path, outdoors)."""
    H, W, _ = src.shape
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float64) + 0.5
    luma = src @ np.array([0.299, 0.587, 0.114])
    chroma = src.max(2) - src.min(2)
    fg = _ss(0.065, 0.115, luma)[..., None]
    bg = _ss(0.58, 0.84, luma)
    eff = np.clip(0.88 + dark * 0.20, 0.60, 0.97)
    lit = np.zeros((H, W)); lan = np.zeros((H, W)); haze = np.zeros((H, W)); near = np.zeros((H, W))
    for (lx, ly, R, w, is_l) in lights:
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
    cool = np.array(P["out_cool"])
    shape = (1.0 - P["shape"] * 0.5 + P["shape"] * luma)[..., None]
    amb = np.maximum(src * cool * shape + NIGHT * P["lift_out"] * fg, DEEP * 0.19 * fg)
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


def scene(sprites: list, spot: str, mode: str, w: int = 160, h: int = 90, wick_at=None) -> Image.Image:
    """`sprites`: [(RGBA frame, (x, y) of its anchor in the crop, anchor)]. mode: lit | night | day."""
    cx, cy = SPOTS[spot]
    x0, y0 = cx - w // 2, cy - h // 2
    base = Image.open(GROUND).convert("RGBA").crop((x0 - 200, y0 - 200, x0 + w + 200, y0 + h + 200))
    for (fr, (sx, sy), anc) in sprites:
        base.alpha_composite(fr, (int(sx - anc[0] + 200), int(sy - anc[1] + 200)))
    if mode in ("lit", "night"):
        pools = json.load(open(LIGHTS))["overworld"]["pools"]
        L = [(p[0] - x0 + 200, p[1] - y0 + 200, p[2], p[3], False) for p in pools]
        if wick_at is None:
            wick_at = (w // 2 - 10, h // 2 + 6) if mode == "lit" else (w // 2 - 120, h // 2 + 10)
        L.append((wick_at[0] + 200, wick_at[1] + 200 - 2, 118.0 * 0.86, 1.42, True))
        base = _img(darken(_arr(base), L)).convert("RGBA")
    return base.crop((200, 200, 200 + w, 200 + h))


def frame_of(sheet: Path, anim: str, d: str, i: int = 0):
    j = json.load(open(sheet.with_suffix(".json")))
    a = j["animations"][anim]
    rs = a["dirs"][d]["rects"]
    r = rs[min(i, len(rs) - 1)]
    im = Image.open(sheet).convert("RGBA").crop((r[0], r[1], r[0] + r[2], r[1] + r[3]))
    return im, tuple(a.get("anchor", j["anchor"]))


def label(im, txt, xy=(4, 2), col=(255, 244, 220)):
    d = ImageDraw.Draw(im)
    x, y = xy
    for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        d.text((x + ox, y + oy), txt, fill=(13, 11, 30))
    d.text((x, y), txt, fill=col)
    return im


def up(im, k):
    return im.resize((im.width * k, im.height * k), Image.NEAREST)


def cast(sheet_frames: list, spot: str, mode: str, w: int, h: int, gap: int = 30, y: int | None = None, wick=True):
    """Wick, the Doorman, then the given frames in a row on the ground; returns the scene."""
    y = y if y is not None else h - 14
    sp = []
    x = 14
    if wick:
        wk = frame_of(WICK, "idle", "side")
        sp.append((wk[0], (x, y), wk[1]))
        x += 26
        fr = frame_of(FROG, "routine", "side")
        sp.append((fr[0], (x + 4, y), fr[1]))
        x += 40
    for (im, anc) in sheet_frames:
        sp.append((im, (x, y), anc))
        x += gap
    return scene(sp, spot, mode, w=w, h=h, wick_at=(14, y) if mode == "lit" else None)


# ----------------------------------------------------------------------------------------- the code-drawn companions
RGB = {k: tuple(int(v[i:i + 2], 16) for i in (1, 3, 5)) + (255,) for k, v in json.load(open(SHEET.with_suffix(".json")))["palette"].items()} \
    if SHEET.with_suffix(".json").exists() else {}


def _rect(im, x, y, w, h, c):
    ImageDraw.Draw(im).rectangle((x, y, x + w - 1, y + h - 1), fill=RGB[c])


def with_lantern(fr: Image.Image, anc, sway: int = 0) -> Image.Image:
    """The carried lantern exactly as LxSnatcherDraw.draw_extra draws it under the bird (centre anchor + (0, 5))."""
    im = fr.copy()
    lx, ly = anc[0] + sway, anc[1] + 5
    _rect(im, lx, ly - 5, 1, 1, "night"); _rect(im, lx - 1, ly - 4, 3, 1, "apricot")
    _rect(im, lx - 3, ly - 3, 7, 7, "void"); _rect(im, lx - 2, ly - 2, 5, 5, "night")
    _rect(im, lx - 2, ly - 3, 5, 1, "apricot"); _rect(im, lx - 2, ly + 3, 5, 1, "apricot")
    _rect(im, lx - 1, ly - 1, 3, 3, "gold"); _rect(im, lx, ly, 1, 2, "cream")
    return im


def with_pip(fr: Image.Image, anc, dx: int = 2) -> Image.Image:
    """Pip held at the talons (LxSnatcherBrain.pip_talon_pos: anchor + (2 cos facing, 5)), as the firefly draws
    itself squeezed: a void square, its lime glow, a cream core."""
    im = fr.copy()
    x, y = anc[0] + dx, anc[1] + 5
    _rect(im, x - 3, y - 3, 6, 6, "void"); _rect(im, x - 2, y - 2, 4, 4, "lime"); _rect(im, x - 1, y - 1, 2, 2, "cream")
    return im


# --------------------------------------------------------------------------------------------------- deliverables
KEYS = [("IDLE ON ITS PERCH", "routine", "side", 0, None), ("COUNTS ITS GLASS", "routine", "side", 5, None),
        ("THE SHARD, LAST", "routine", "side", 6, None), ("SNAPS UP, COCKED", "routine", "side", 7, None),
        ("TELL: THE HAND OPENS", "tell", "side", 3, None), ("DIVE AT THE LIGHT", "commit", "side", 0, None),
        ("GRAB: TUGS THE BAIL", "recover", "side", 1, None), ("AWAY WITH THE LANTERN", "carry", "side", 0, "lantern"),
        ("BAFFLED: OPEN, DIMMED", "baffled", "side", 2, None), ("GULPS A BOLT", "gulp", "side", 1, None),
        ("STRUCK", "stagger", "side", 2, None), ("PIP HELD DOWN", "pip_perch", "side", 1, "pip"),
        ("FLIES OFF WITH PIP", "pip_carry", "side", 0, "pip"), ("FRONT", "routine", "front", 0, None),
        ("BACK", "routine", "back", 0, None), ("TELL, FRONT", "tell", "front", 3, None)]


def _key(a, d, i, extra):
    fr, anc = frame_of(SHEET, a, d, i)
    if extra == "lantern":
        fr = with_lantern(fr, anc)
    elif extra == "pip":
        fr = with_pip(fr, anc, 2 if d == "side" else 0)
    return fr, anc


def showcase(out: Path) -> None:
    W = 1920
    rows = []
    t = Image.new("RGB", (W, 54), BG)
    label(t, "THE COLLECTOR - the Light Thief (snatcher), D4E. Left to right: the storybook magpie, the black one you "
             "rejected, the new one (side and front).", (12, 8))
    label(t, "Top row: in Wick's lantern light on the Orchard lawn. Second row: at night, outside the light (the darker "
             "world of Dec 4).", (12, 30), (199, 229, 239))
    rows.append(t)
    for mode, txt in (("lit", "IN THE LANTERN'S LIGHT"), ("night", "AT NIGHT, OUTSIDE THE LIGHT")):
        r = Image.new("RGB", (W, 372), BG)
        x = 12
        for sheet, name in ((DAY, "BEFORE: STORYBOOK"), (BLACK, "REJECTED: JUST BLACK"), (SHEET, "NEW: THE COLLECTOR")):
            fs, fa = frame_of(sheet, "routine", "side")
            ff, _ = frame_of(sheet, "routine", "front")
            sc = scene([(fs, (36, 44), fa), (ff, (78, 44), fa)], "orchard", mode, w=104, h=60,
                       wick_at=(56, 52) if mode == "lit" else None)
            r.paste(label(up(sc, 6), f"{name} - {txt}", (6, 4)).crop((0, 0, 620, 360)), (x, 6))
            x += 634
        rows.append(r)
    n = 8
    pr = Image.new("RGB", (W, 44 + 2 * 236), BG)
    label(pr, "KEY POSES at 4x, in the lantern's light on the lawn (the carried lantern and Pip drawn where the game "
              "draws them).", (12, 10))
    for i, (txt, a, d, fi, extra) in enumerate(KEYS):
        fr, anc = _key(a, d, fi, extra)
        sc = scene([(fr, (25, 44), anc)], "orchard", "lit", w=50, h=56, wick_at=(25, 52))
        pr.paste(label(up(sc, 4), txt, (4, 4)), (12 + (i % n) * 237, 40 + (i // n) * 236))
    rows.append(pr)
    tr = Image.new("RGB", (W, 260), BG)
    label(tr, "TRUE GAME SIZE (1x, then 2x), at night: Wick, the Doorman, the Collector (side, front, back, carrying the "
              "lantern), the Curfew Keeper. The plaza paving, then the lawn.", (12, 8))
    x = 12
    for spot in ("plaza", "orchard"):
        wk = frame_of(WICK, "idle", "side")
        fg = frame_of(FROG, "routine", "side")
        kp = frame_of(KEEPER, "routine", "side")
        sp = [(wk[0], (18, 62), wk[1]), (fg[0], (48, 62), fg[1])]
        for i, (a, d, e) in enumerate((("routine", "side", None), ("routine", "front", None), ("routine", "back", None),
                                       ("carry", "side", "lantern"))):
            fr, anc = _key(a, d, 0, e)
            sp.append((fr, (84 + i * 30, 62), anc))
        sp.append((kp[0], (214, 66), kp[1]))
        sc = scene(sp, spot, "night", w=236, h=76, wick_at=(18, 62))
        tr.paste(sc, (x, 40))
        tr.paste(up(sc, 2), (x + 246, 40))
        x += 246 + 482 + 20
    rows.append(tr)
    o = Image.new("RGB", (W, sum(r.height for r in rows)), BG)
    y = 0
    for r in rows:
        o.paste(r, (0, y))
        y += r.height
    out.mkdir(parents=True, exist_ok=True)
    o.save(out / "showcase.png")
    print("showcase ->", out / "showcase.png", o.size)


def motion_gif(out: Path) -> None:
    """The idle with its counting tic, then the tell into the dive, at 4x on the lawn in the lantern's light, frame
    times from the sheet (the tell squeezed to the brain's 0.5 s like the game does; the crouch offset is code)."""
    j = json.load(open(SHEET.with_suffix(".json")))
    seq = []
    for a, reps in (("routine", 1), ("tell", 1), ("commit", 3)):
        dd = j["animations"][a]["dirs"]["side"]
        ms = dd["ms"]
        scale = min(1.0, 500.0 / sum(ms)) if a == "tell" else 1.0
        for _ in range(reps):
            for i in range(len(ms)):
                seq.append((a, i, max(20, int(ms[i] * scale))))
    frames, durs = [], []
    for (a, i, ms) in seq:
        fr, anc = frame_of(SHEET, a, "side", i)
        x = 30 + (12 if a == "commit" else 0)
        sc = scene([(fr, (x, 44), anc)], "orchard", "lit", w=80, h=52, wick_at=(64, 48))
        frames.append(up(sc, 4).convert("RGB"))
        durs.append(ms)
    strip = Image.new("RGB", (frames[0].width, frames[0].height * len(frames)))   # one palette for every frame
    for k, f in enumerate(frames):
        strip.paste(f, (0, k * f.height))
    pal = strip.quantize(colors=255, method=Image.Quantize.MEDIANCUT)
    frames = [f.quantize(palette=pal, dither=Image.Dither.NONE) for f in frames]
    frames[0].save(out / "idle_tell.gif", save_all=True, append_images=frames[1:], duration=durs, loop=0, optimize=False)
    print("gif ->", out / "idle_tell.gif", len(frames))


if __name__ == "__main__":
    o = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "docs/fullgame/compete/work/d4e/snatcher"
    showcase(o)
    motion_gif(o)
