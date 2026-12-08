#!/usr/bin/env python3
"""Previews for the Grate Hound (kind `firedog`, D4E): the dog in its own rooms (the Fireplace Study, the Manor
Kitchen's hearth, the Sunken Foundry), in Wick's lantern light and at night outside it, with the darker night of
2026-12-04 (the offline copy of darkness.gdshader's demo path, docs/fullgame/compete/work/d4d/night_composite.py,
with its new P values), beside Wick, the Doorman and the Curfew Keeper. Writes the D4E deliverables.

  uv run --no-project --with pillow --with numpy python tools/epic/creatures/firedog_preview.py [out_dir]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
from warden_preview import frame_of, label, up  # noqa: E402

ROOT = Path(__file__).resolve().parents[3]
LIGHTS = json.load(open(ROOT / "docs/fullgame/compete/work/d4c_n3/lights.json"))
SHEET = ROOT / "luxel/art/enemies/firedog.png"
COLD = ROOT / "luxel/art/enemies/firedog_cold.png"
DAY = ROOT / "docs/fullgame/compete/work/d4c_n1/day/firedog.png"
DAY_COLD = ROOT / "docs/fullgame/compete/work/d4c_n1/day/firedog_cold.png"
BLACK = ROOT / "docs/fullgame/compete/work/d4e/firedog/black/firedog.png"
BLACK_COLD = ROOT / "docs/fullgame/compete/work/d4e/firedog/black/firedog_cold.png"
WICK = ROOT / "luxel/art/wick/wick.png"
FROG = ROOT / "luxel/art/enemies/warden.png"
KEEPER = ROOT / "luxel/art/enemies/curfew_keeper.png"
BG = (24, 20, 44)
SPOTS = {"study": ("manor_r8", (168, 136)), "hearth": ("manor_r4", (288, 98)), "copper": ("manor_r4", (228, 240)),
         "foundry": ("cliff_foundry", (448, 344)), "lawn": ("overworld", (884, 308))}


def _c(h):
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (1, 3, 5)])


NIGHT, DEEP, GOLD, DUSK, PLUM = _c("#211a3b"), _c("#263873"), _c("#ffd98c"), _c("#3d2c5c"), _c("#6a3d6f")
P = dict(out_cool=[0.21, 0.26, 0.44], in_cool=[0.21, 0.175, 0.28], lift_out=0.08, lift_in=0.06,
         far_dark=0.38, curve=1.25, lamp_mul=0.85, haze=0.16, wax=0.70, shape=0.40)


def _ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def night(src: np.ndarray, L: list, indoor: bool, dark: float = 0.56) -> np.ndarray:
    """darkness.gdshader's demo path (night_composite.new_path, 2026-12-04 values)."""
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
    cool = np.array(P["in_cool"] if indoor else P["out_cool"])
    lift = P["lift_in"] if indoor else P["lift_out"]
    tint = (DUSK * 0.5 + PLUM * 0.5) if indoor else DEEP
    shape = (1.0 - P["shape"] * 0.5 + P["shape"] * luma)[..., None]
    amb = np.maximum(src * cool * shape + NIGHT * lift * fg, tint * 0.19 * fg)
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


def scene(spot: str, sprites: list, mode: str, w: int = 120, h: int = 68, wick_at=None, at=None) -> Image.Image:
    """`sprites`: [(RGBA frame, (dx, dy) of its anchor from the spot, anchor)]. mode: lit | night | day."""
    room, (cx, cy) = SPOTS[spot]
    if at:
        cx, cy = at
    v = LIGHTS[room]
    g = Image.open(ROOT / v["ground"][3].replace("res://", "")).convert("RGBA")
    pad = 160
    big = Image.new("RGBA", (g.width + 2 * pad, g.height + 2 * pad), (13, 11, 30, 255))
    big.alpha_composite(g, (pad, pad))
    for (fr, (dx, dy), anc) in sprites:
        big.alpha_composite(fr, (int(pad + cx + dx - anc[0]), int(pad + cy + dy - anc[1])))
    x0, y0 = pad + cx - w // 2, pad + cy - h // 2
    m = 70
    crop = big.crop((x0 - m, y0 - m, x0 + w + m, y0 + h + m))
    if mode != "day":
        L = [(p[0] + pad - (x0 - m), p[1] + pad - (y0 - m), p[2], p[3], False) for p in v["pools"]]
        wa = wick_at if wick_at is not None else ((-22, 10) if mode == "lit" else (-170, 30))
        r = (132.0 if v["dng"] else 118.0) * 0.86
        L.append((m + w // 2 + wa[0], m + h // 2 + wa[1] - 2, r, 1.42, True))
        crop = _img(night(_arr(crop), L, bool(v["dng"])))
    return crop.crop((m, m, m + w, m + h))


def f(sheet: Path, anim: str, d: str = "side", i: int = 0, flip: bool = False):
    fr, anc = frame_of(sheet, anim, d, i)
    if flip:
        fr = fr.transpose(Image.FLIP_LEFT_RIGHT)
        anc = (fr.width - anc[0], anc[1])
    return fr, anc


def tile(sheet, anim, d, i, spot, mode, k=4, text="", w=60, h=44, flip=False, wick=None):
    fr, anc = f(sheet, anim, d, i, flip)
    sp = [(fr, (0, 8), anc)]
    if wick:
        wf, wa = f(WICK, "idle", "side", 0)
        sp.append((wf, wick, wa))
    im = up(scene(spot, sp, mode, w=w, h=h, wick_at=(wick[0], wick[1] - 8) if wick else None), k)
    return label(im, text, (4, 3)) if text else im


def grid(tiles: list, cols: int, gap: int = 6, bg=BG) -> Image.Image:
    rows = (len(tiles) + cols - 1) // cols
    tw = max(t.width for t in tiles)
    th = max(t.height for t in tiles)
    o = Image.new("RGBA", (cols * (tw + gap) + gap, rows * (th + gap) + gap), bg + (255,))
    for i, t in enumerate(tiles):
        o.alpha_composite(t, (gap + (i % cols) * (tw + gap), gap + (i // cols) * (th + gap)))
    return o


def stack(ims: list, gap: int = 8, bg=BG) -> Image.Image:
    w = max(i.width for i in ims)
    o = Image.new("RGBA", (w + 2 * gap, sum(i.height + gap for i in ims) + gap), bg + (255,))
    y = gap
    for i in ims:
        o.alpha_composite(i, (gap, y))
        y += i.height + gap
    return o


def caption(im: Image.Image, txt: str, h: int = 18) -> Image.Image:
    o = Image.new("RGBA", (im.width, im.height + h), BG + (255,))
    ImageDraw.Draw(o).text((4, 3), txt, fill=(255, 244, 220))
    o.alpha_composite(im, (0, h))
    return o


if __name__ == "__main__":
    from firedog_showcase import main
    main(Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "docs/fullgame/compete/work/d4e/firedog")
