#!/usr/bin/env python3
"""Previews for the Chandelier (D4E): the boss over the Grand Ballroom's floor (manor_r11) as the game draws it with
the pillar sconces lit (the fight), at night outside the light (the darkness maths of warden_preview.darken with
the darker indoor numbers of 2026-12-04: night_cool_in 0.21/0.175/0.28, NIGHT_BASE 0.88, the reveal x0.70), beside
Wick, the Doorman and the Curfew Keeper. Writes concepts, the showcase, the motion GIF and quick strips.

  uv run --no-project --with pillow --with numpy python tools/epic/creatures/chandelier_preview.py showcase [out_dir]
  ... quick <out.png> anim:dir:fi[:level] ...          (renders straight from the generator, no export)
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))
from creature import make_ctx  # noqa: E402
import chandelier as CH  # noqa: E402

ROOT = Path(__file__).resolve().parents[3]
GROUND = ROOT / "luxel/art/islands/1/manor_r11_ground.png"
LIGHTS = ROOT / "docs/fullgame/compete/work/d4c_n3/lights.json"
WORK = ROOT / "docs/fullgame/compete/work"
OUT = WORK / "d4e/chandelier"
BOSS_AT = (272, 168)
BG = (24, 20, 44)


def _c(h):
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (1, 3, 5)])


NIGHT, DEEP, GOLD = _c("#211a3b"), _c("#263873"), _c("#ffd98c")


def _ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def darken(src: np.ndarray, lights: list) -> np.ndarray:
    """The game's indoor night (N3 maths, today's darker numbers): cool plum ambient outside the light, the warm
    pools of the lit sconces and Wick's lantern."""
    H, W, _ = src.shape
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float64) + 0.5
    luma = src @ np.array([0.299, 0.587, 0.114])
    fg = _ss(0.065, 0.115, luma)[..., None]
    eff = np.clip(0.88 + 0.56 * 0.20, 0.60, 0.97)
    lit = np.zeros((H, W)); lan = np.zeros((H, W))
    for (lx, ly, R, w, is_l) in lights:
        d = np.hypot(xx - lx, yy - ly); n = np.clip(1 - d / R, 0, 1)
        sn = n * n * (3 - 2 * n); pl = np.clip(np.power(sn, 1.25) * w * (1.35 if is_l else 1.15), 0, 1)
        lit = np.maximum(lit, pl)
        lan = np.maximum(lan, pl * (1.0 if is_l else 0.8))
    shadow = np.clip((1 - lit) * eff, 0, 1)[..., None]
    cool = np.array([0.21, 0.175, 0.28])
    shape = (1.0 - 0.2 + 0.4 * luma)[..., None]
    amb = np.maximum(src * cool * shape + NIGHT * 0.08 * fg, DEEP * 0.19 * fg * 0.6)
    bg = _ss(0.58, 0.84, luma)                      # the shader keeps bright, self-lit pixels (flames, an open heart)
    out = src + (amb - src) * shadow * (1 - (bg * 0.38)[..., None])
    out = out + ((src * np.array([0.98, 0.89, 0.72]) + GOLD * 0.10) - out) * lan[..., None] * 0.70
    return np.clip(out, 0, 1)


def _arr(im):
    return np.asarray(im.convert("RGB")).astype(np.float64) / 255.0


def _img(a):
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))


def scene(sprites: list, mode: str, w: int = 150, h: int = 100, at=BOSS_AT, wick_at=None) -> Image.Image:
    """sprites: [(RGBA frame, (x, y) of its anchor in the crop, anchor)]. mode: lit | night | day."""
    cx, cy = at
    x0, y0 = cx - w // 2, cy - h // 2 - 12
    pad = 200
    g = Image.open(GROUND).convert("RGBA")
    big = Image.new("RGBA", (g.width + 2 * pad, g.height + 2 * pad), (13, 11, 30, 255))
    big.alpha_composite(g, (pad, pad))
    base = big.crop((x0, y0, x0 + w + 2 * pad, y0 + h + 2 * pad))
    for (fr, (sx, sy), anc) in sprites:
        base.alpha_composite(fr, (int(sx - anc[0] + pad), int(sy - anc[1] + pad)))
    if mode != "day":
        L = []
        if mode == "lit":
            for p in json.load(open(LIGHTS))["manor_r11"]["pools"]:
                L.append((p[0] - x0 + pad, p[1] - y0 + pad, p[2], p[3], False))
        if wick_at is None:
            wick_at = (w // 2 - 30, h - 6) if mode == "lit" else (w // 2 - 150, h // 2)
        L.append((wick_at[0] + pad, wick_at[1] + pad - 2, 132.0 * 0.86, 1.42, True))
        base = _img(darken(_arr(base), L)).convert("RGBA")
    return base.crop((pad, pad, pad + w, pad + h))


def frame_of(sheet: Path, anim: str, d: str, i: int = 0):
    j = json.load(open(sheet.with_suffix(".json")))
    a = j["animations"][anim]
    r = a["dirs"][d]["rects"][min(i, len(a["dirs"][d]["rects"]) - 1)]
    im = Image.open(sheet).convert("RGBA").crop((r[0], r[1], r[0] + r[2], r[1] + r[3]))
    return im, tuple(a.get("anchor", j["anchor"]))


def render(anim: str, d: str, fi: int, level: int = 0):
    nf = {a: len(ms) for a, _, ms in CH.SPEC.anims}[anim]
    CH.LEVEL[0] = level
    im = CH.draw_chandelier(make_ctx(anim, d, fi, nf))
    CH.LEVEL[0] = 0
    return im, (42, 62)


def label(im, txt, xy=(4, 2), col=(255, 244, 220)):
    dr = ImageDraw.Draw(im)
    x, y = xy
    for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        dr.text((x + ox, y + oy), txt, fill=(13, 11, 30))
    dr.text((x, y), txt, fill=col)
    return im


def up(im, k):
    return im.resize((im.width * k, im.height * k), Image.NEAREST)


def row(ims, gap=6, bg=BG):
    W = sum(i.width for i in ims) + gap * (len(ims) - 1)
    H = max(i.height for i in ims)
    o = Image.new("RGBA", (W, H), bg + (255,))
    x = 0
    for i in ims:
        o.paste(i, (x, 0))
        x += i.width + gap
    return o


def col(ims, gap=6, bg=BG):
    W = max(i.width for i in ims)
    H = sum(i.height for i in ims) + gap * (len(ims) - 1)
    o = Image.new("RGBA", (W, H), bg + (255,))
    y = 0
    for i in ims:
        o.paste(i, (0, y))
        y += i.height + gap
    return o


def cell(fr_anc, mode, k, text, w=96, h=76):
    fr, anc = fr_anc
    return label(up(scene([(fr, (w // 2, h - 8), anc)], mode, w=w, h=h), k), text, (4, 3))


def quick(out: Path, specs: list[str], k: int = 4) -> None:
    cells = []
    for s in specs:
        parts = s.split(":")
        a, d, fi = parts[0], parts[1], int(parts[2])
        lv = int(parts[3]) if len(parts) > 3 else 0
        fa = render(a, d, fi, lv)
        cells.append(col([cell(fa, "lit", k, f"{a} {d} {fi} L{lv}"), cell(fa, "night", k, "night")], gap=2))
    row(cells).save(out)


if __name__ == "__main__":
    cmd = sys.argv[1]
    if cmd == "quick":
        quick(Path(sys.argv[2]), sys.argv[3:])
    else:
        import chandelier_showcase as SC  # noqa: E402
        getattr(SC, cmd)(Path(sys.argv[2]) if len(sys.argv) > 2 else OUT)
