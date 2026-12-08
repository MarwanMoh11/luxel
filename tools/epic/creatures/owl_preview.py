#!/usr/bin/env python3
"""Previews for the Watcher (kind `owl`): the owl on the cliff lawn and by the bridge beacon, as the game draws them
at night today (the darker 2026-12-04 night: docs/fullgame/compete/work/d4d/night_composite.py `new_path`, outdoor),
inside Wick's lantern pool, and beside Wick, the Doorman and the Curfew Keeper. Flying poses are drawn lifted by the
brain's altitude over the round ground shadow the base draw puts under it. Writes the D4E owl images.

  uv run --no-project --with pillow --with numpy python tools/epic/creatures/owl_preview.py [out_dir]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from owl_parts import AX, AY, DISH, FH, FW, HOOD, PLUMAGE, Frame, Pose, leg, m_ell, m_poly, socket  # noqa: E402
from warden_parts import outline, rim  # noqa: E402

ROOT = Path(__file__).resolve().parents[3]
GROUND = ROOT / "luxel/art/islands/1/overworld_ground.png"
LIGHTS = ROOT / "docs/fullgame/compete/work/d4c_n3/lights.json"
SPOTS = {"cliff": (880, 432), "bridge": (1090, 404), "plaza": (574, 366)}
SHEET = ROOT / "luxel/art/enemies/owl.png"
DAY = ROOT / "docs/fullgame/compete/work/d4c_n1/day/owl.png"
BLACK = ROOT / "docs/fullgame/compete/work/d4e/owl/black/owl.png"
WICK = ROOT / "luxel/art/wick/wick.png"
FROG = ROOT / "luxel/art/enemies/warden.png"
KEEPER = ROOT / "luxel/art/enemies/curfew_keeper.png"
BG = (24, 20, 44)
ALT = {"routine": 0, "cruise": 20, "tell": 18, "commit": 6, "recover": 0, "stagger": 0}   # LxOwlBrain's altitudes


def _c(h):
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (1, 3, 5)])


NIGHT, DEEP, GOLD, VOID = _c("#211a3b"), _c("#263873"), _c("#ffd98c"), _c("#0d0b1e")


def _ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def darken(src: np.ndarray, lights: list, dark: float = 0.56) -> np.ndarray:
    """The game's outdoor night as of 2026-12-04 (night_composite.py new_path, outdoor branch)."""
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
    shape = (1.0 - 0.2 + 0.4 * luma)[..., None]
    amb = np.maximum(src * np.array([0.21, 0.26, 0.44]) * shape + NIGHT * 0.08 * fg, DEEP * 0.19 * fg)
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


def ground_shadow(base: Image.Image, x: float, y: float, alt: float, r: float = 7.0) -> None:
    """LxEnemyBrain._draw's round shadow under the feet (it shrinks with altitude)."""
    f = min(max(alt / 26.0, 0.0), 1.0)
    sc = 1.0 + (0.52 - 1.0) * f
    a = int(255 * 0.40 * (1.0 + (0.65 - 1.0) * f))
    ov = Image.new("RGBA", base.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    rx, ry = r * 0.9 * sc, r * 0.35 * sc
    d.ellipse((x - rx, y + r * 0.35 - ry, x + rx, y + r * 0.35 + ry), fill=(13, 11, 30, a))
    base.alpha_composite(ov)


def scene(sprites: list, spot: str, mode: str, w: int = 160, h: int = 90, wick_at=None) -> Image.Image:
    """`sprites`: [(RGBA frame, (x, y) ground point in the crop, anchor, altitude)]. mode: lit | night | day."""
    cx, cy = SPOTS[spot]
    x0, y0 = cx - w // 2, cy - h // 2
    base = Image.open(GROUND).convert("RGBA").crop((x0 - 200, y0 - 200, x0 + w + 200, y0 + h + 200))
    for s in sprites:
        fr, (sx, sy), anc = s[0], s[1], s[2]
        alt = s[3] if len(s) > 3 else 0
        if alt > 0:
            ground_shadow(base, sx + 200, sy + 200, alt)
        base.alpha_composite(fr, (int(sx - anc[0] + 200), int(sy - alt - anc[1] + 200)))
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
    r = a["dirs"][d]["rects"][min(i, len(a["dirs"][d]["rects"]) - 1)]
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


def _f(sheet, anim, d="side", i=0):
    fr, anc = frame_of(sheet, anim, d, i)
    return fr, anc


def _owl(anim, d, i, at, sheet=SHEET, alt=None):
    fr, anc = _f(sheet, anim, d, i)
    return (fr, at, anc, ALT.get(anim, 0) if alt is None else alt)


# ---------------------------------------------------------------------------------------------- concept thumbnails
def _finish(f: Frame) -> Image.Image:
    img = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    img.alpha_composite(outline(rim(f.cv, f.keep)).image())
    img.alpha_composite(f.fx.image())
    return img


def _spec(f: Frame, x: int, y: int) -> None:
    """A spectacle lens of lamp glass (concept C): a stone rim, a dim ember in the glass."""
    for yy in range(3):
        for xx in range(3):
            f.k(x + xx, y + yy, "stone" if (xx, yy) in ((1, 0), (0, 1)) else "void")
    f.k(x + 1, y + 1, "coral")


def concept_mourner(d: str) -> Image.Image:
    """B, the Mourner: a tall peaked veil-hood over a small mask, a cloak to the ground, no legs showing."""
    f = Frame()
    cx, base = AX, AY
    body = m_poly([(cx - 4, base - 12), (cx + 4, base - 12), (cx + 7, base - 1), (cx - 7, base - 1)])
    f.cv.shade(body, PLUMAGE, ks=2)
    hood = m_poly([(cx - 6, base - 11), (cx + 6, base - 11), (cx + 5, base - 19), (cx, base - 26), (cx - 5, base - 19)])
    f.cv.shade(hood, PLUMAGE, ks=1)
    hx = cx + (2 if d == "side" else 0)
    face = m_ell(hx, base - 16, 3.5 if d != "side" else 2.5, 3.5)
    f.cv.shade(face, DISH, ks=1)
    socket(f, hx - 2, base - 17, Pose())
    if d != "side":
        socket(f, hx + 1, base - 17, Pose())
    f.k(hx + (2 if d == "side" else 0), base - 14, "stone")
    return _finish(f)


def concept_clerk(d: str) -> Image.Image:
    """C, the Night Clerk: a round squat body, tall ear tufts like a bonnet, spectacles of lamp glass on both eyes."""
    f = Frame()
    cx, base = AX, AY
    leg(f, cx - 2, base - 3, cx - 2, base - 1, "grip", -1)
    leg(f, cx + 2, base - 3, cx + 2, base - 1, "grip", 1)
    body = m_ell(cx, base - 9, 8.0, 7.0)
    f.cv.shade(body, PLUMAGE, ks=2)
    tufts = m_poly([(cx - 7, base - 14), (cx - 8, base - 22), (cx - 4, base - 15)]) | m_poly([(cx + 7, base - 14), (cx + 8, base - 22), (cx + 4, base - 15)])
    f.cv.shade(tufts, HOOD, ks=1)
    if d == "side":
        plate = m_ell(cx + 5, base - 11, 2.5, 4)
        f.cv.shade(plate, DISH, ks=1)
        _spec(f, cx + 4, base - 13)
    else:
        face = m_ell(cx, base - 11, 6, 4.5)
        f.cv.shade(face, DISH, ks=1)
        for ex in (cx - 4, cx + 1):
            _spec(f, ex, base - 13)
        f.k(cx, base - 9, "stone")
    return _finish(f)


def concepts(out: Path) -> None:
    """Three silhouettes at final size (idle side + front), flat and filled, on the night lawn; A was picked."""
    from owl_pose import draw
    cands = [("A THE WATCHER: all face, stilt legs, a clay pipe (KEPT)", [draw(Pose(d="side")), draw(Pose(d="front"))]),
             ("B THE MOURNER: veil hood, cloak to the ground (too near the Keeper's coat)",
              [concept_mourner("side"), concept_mourner("front")]),
             ("C THE NIGHT CLERK: round, tufts, lamp-glass spectacles (glass is the Thief's)",
              [concept_clerk("side"), concept_clerk("front")])]
    tiles = []
    for name, frs in cands:
        sp = []
        for i, fr in enumerate(frs):
            sil = Image.new("RGBA", fr.size, (0, 0, 0, 0))
            sil.paste((13, 11, 30, 255), mask=fr.split()[3])
            sp.append((sil, (26 + i * 30, 50), (AX, AY), 0))
            sp.append((fr, (96 + i * 30, 50), (AX, AY), 0))
        wk = _f(WICK, "idle")
        sp.append((wk[0], (160, 50), wk[1], 0))
        lit = scene(sp, "cliff", "lit", w=180, h=60, wick_at=(110, 52))
        ngt = scene(sp, "cliff", "night", w=180, h=60, wick_at=(-60, 52))
        row = Image.new("RGB", (180 * 2 + 4, 60), BG)
        row.paste(lit, (0, 0))
        row.paste(ngt, (184, 0))
        tiles.append(label(up(row, 4), name + "  (silhouette | filled | Wick; lantern light, then night)", (6, 4)))
    o = Image.new("RGB", (tiles[0].width, sum(t.height for t in tiles)), BG)
    y = 0
    for t in tiles:
        o.paste(t, (0, y))
        y += t.height
    out.mkdir(parents=True, exist_ok=True)
    o.save(out / "concepts.png")
    print("[owl] concepts ->", out / "concepts.png")


if __name__ == "__main__":
    from owl_showcase import main
    main(Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "docs/fullgame/compete/work/d4e/owl")
