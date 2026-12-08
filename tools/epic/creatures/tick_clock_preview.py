#!/usr/bin/env python3
"""Previews for the Mantel Valet (kind `tick_clock`, D4E): the clock on the Valet's Workshop floor (1:manor_r5) as
the game draws it indoors at night (the N3 darkness maths of docs/fullgame/compete/work/d4d/night_composite.py,
`new_path`, indoor, with the darker 2026-12-04 constants), inside Wick's lantern pool and outside it, beside Wick,
the Doorman and the Curfew Keeper. Writes the D4E deliverables (showcase.png, idle_tell.gif, concepts.png, finals).

  uv run --no-project --with pillow --with numpy python tools/epic/creatures/tick_clock_preview.py [out_dir]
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
LIGHTS = json.load(open(ROOT / "docs/fullgame/compete/work/d4c_n3/lights.json"))
ROOM = LIGHTS["manor_r5"]
GROUND = ROOT / ROOM["ground"][3].replace("res://", "")
SHEET = ROOT / "luxel/art/enemies/tick_clock.png"
DAY = ROOT / "docs/fullgame/compete/work/d4c_n1/day/tick_clock.png"
BLACK = ROOT / "docs/fullgame/compete/work/d4e/tick_clock/black/tick_clock.png"
WICK = ROOT / "luxel/art/wick/wick.png"
FROG = ROOT / "luxel/art/enemies/warden.png"
KEEPER = ROOT / "luxel/art/enemies/curfew_keeper.png"
OUT = ROOT / "docs/fullgame/compete/work/d4e/tick_clock"
BG = (24, 20, 44)


def _c(h):
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (1, 3, 5)])


NIGHT, DEEP, GOLD, DUSK, PLUM = _c("#211a3b"), _c("#263873"), _c("#ffd98c"), _c("#3d2c5c"), _c("#6a3d6f")
P = dict(in_cool=[0.21, 0.175, 0.28], lift_in=0.06, far_dark=0.38, curve=1.25, lamp_mul=0.85, haze=0.16, wax=0.70,
         shape=0.40)


def _ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def darken(src: np.ndarray, lights: list, dark: float = 0.56) -> np.ndarray:
    """The game's indoor night (N3 new_path, darker 2026-12-04 constants): plum ambient, far dark, the lantern pool."""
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
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))


def scene(sprites: list, at=(250, 200), mode: str = "night", w: int = 120, h: int = 68, wick_at=None) -> Image.Image:
    """`sprites`: [(RGBA frame, (x, y) of its anchor in the crop, anchor)]. mode: lit | night | day."""
    cx, cy = at
    x0, y0 = cx - w // 2, cy - h // 2
    pad = 160
    g = Image.open(GROUND).convert("RGBA")
    base = Image.new("RGBA", (w + 2 * pad, h + 2 * pad), (13, 11, 30, 255))
    base.alpha_composite(g.crop((x0 - pad, y0 - pad, x0 + w + pad, y0 + h + pad)))
    for (fr, (sx, sy), anc) in sprites:
        base.alpha_composite(fr, (int(sx - anc[0] + pad), int(sy - anc[1] + pad)))
    if mode in ("lit", "night"):
        L = [(p[0] - x0 + pad, p[1] - y0 + pad, p[2], p[3], False) for p in ROOM["pools"]]
        if wick_at is None:
            wick_at = (w // 2 - 14, h // 2 + 8) if mode == "lit" else (w // 2 - 150, h // 2 + 10)
        L.append((wick_at[0] + pad, wick_at[1] + pad - 2, 132.0 * 0.86, 1.42, True))
        base = _img(darken(_arr(base), L)).convert("RGBA")
    return base.crop((pad, pad, pad + w, pad + h))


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


def label(im, txt, xy=(4, 2), col=(255, 244, 220)):
    d = ImageDraw.Draw(im)
    x, y = xy
    for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        d.text((x + ox, y + oy), txt, fill=(13, 11, 30))
    d.text((x, y), txt, fill=col)
    return im


def up(im, k):
    return im.resize((im.width * k, im.height * k), Image.NEAREST)


def strip(frames: list, mode: str, k: int, at=(250, 200), gap: int = 26, w: int | None = None, h: int = 48, wick=True):
    """Wick then the given [(frame, anchor)] in a row on the workshop floor, at true size x k."""
    sprites = []
    x = 18
    if wick:
        wf, wa = frame_of(WICK, "idle", "side")
        sprites.append((wf, (x, h - 8), wa))
        x += gap
    for (fr, anc) in frames:
        sprites.append((fr, (x, h - 8), anc))
        x += gap
    w = w or x + 6
    return up(scene(sprites, at=at, mode=mode, w=w, h=h, wick_at=(18, h - 8) if mode == "lit" else None), k)


# ------------------------------------------------------------------------------------------------- the deliverables
def _f(sheet, anim, d="side", i=0):
    return frame_of(sheet, anim, d, i)


def _panel(sprites, mode, w, h, k, text, at=(250, 160), wick_at=None):
    return label(up(scene(sprites, at=at, mode=mode, w=w, h=h, wick_at=wick_at), k), text, (6, 4))


def _stack(rows, gap=8, bg=BG):
    W = max(sum(t.width for t in r) + gap * (len(r) - 1) for r in rows)
    H = sum(max(t.height for t in r) for r in rows) + gap * (len(rows) - 1)
    o = Image.new("RGBA", (W, H), bg + (255,))
    y = 0
    for r in rows:
        x = 0
        for t in r:
            o.alpha_composite(t, (x, y))
            x += t.width + gap
        y += max(t.height for t in r) + gap
    return o


def _title(w, lines):
    im = Image.new("RGBA", (w, 14 * len(lines) + 6), BG + (255,))
    for i, t in enumerate(lines):
        label(im, t, (6, 4 + 14 * i))
    return im


def showcase(out: Path) -> None:
    W, H, K = 96, 46, 6
    trio = []
    for mode, txt in (("lit", "IN WICK'S LANTERN LIGHT"), ("night", "AT NIGHT, OUTSIDE THE LIGHT")):
        row = []
        for sheet, name in ((DAY, "BEFORE: STORYBOOK"), (BLACK, "REJECTED: JUST BLACK"), (SHEET, "NEW: THE MANTEL VALET")):
            spr = [(*_f(sheet, "routine", "side"), ), (*_f(sheet, "routine", "front"), )]
            sprites = [(spr[0][0], (W // 2 - 18, H - 6), spr[0][1]), (spr[1][0], (W // 2 + 18, H - 6), spr[1][1])]
            row.append(_panel(sprites, mode, W, H, K, f"{name} - {txt}", wick_at=(W // 2, H - 2) if mode == "lit" else None))
        trio.append(row)
    poses = [("IDLE", "routine", "front", 0), ("THE TIC: HANDS SLIP", "routine", "front", 4),
             ("TWITCH, SNAP BACK", "routine", "front", 6), ("WALK (TICK-TOCK)", "walk", "front", 0),
             ("NOTICE: ALARM", "notice", "front", 0), ("TELL: WINDING", "tell", "front", 2),
             ("TELL: HANDS DRAWN", "tell", "front", 5), ("TELL: AIMED (SIDE)", "tell", "side", 5),
             ("THROW: 1ST HAND", "commit", "side", 0), ("THROW: 2ND HAND", "commit", "side", 2),
             ("RUN DOWN = OPEN", "recover", "front", 1), ("RUN DOWN (SIDE)", "recover", "side", 1),
             ("STAGGER", "stagger", "front", 0), ("BACK: THE KEY", "routine", "back", 0),
             ("ON THE BENCH", "bench_sleep", "front", 0), ("BEING WOUND", "bench_wind", "front", 6)]
    tiles = []
    for (txt, a, d, i) in poses:
        fr, anc = _f(SHEET, a, d, i)
        tiles.append(_panel([(fr, (26, 34), anc)], "lit", 52, 40, 4, txt, wick_at=(8, 36)))
    pose_rows = [tiles[i:i + 8] for i in range(0, len(tiles), 8)]
    true = []
    fr = [_f(SHEET, "routine", "side"), _f(SHEET, "routine", "front"), _f(SHEET, "routine", "back"),
          _f(SHEET, "tell", "side", 5), _f(SHEET, "recover", "front", 1),
          _f(FROG, "routine", "front"), _f(KEEPER, "routine", "front")]
    for k in (1, 2):
        true.append([strip(fr, "lit", k, gap=24, h=64), strip(fr, "night", k, gap=24, h=64)])
    pair = [_f(SHEET, "walk", "side", 0), _f(SHEET, "tell", "front", 5)]
    try:
        valet = frame_of(ROOT / "luxel/art/bosses/clockwork_valet.png", "routine", "front")
        group = scene([(pair[0][0], (30, 52), pair[0][1]), (valet[0], (74, 54), valet[1]), (pair[1][0], (118, 50), pair[1][1])],
                      at=(250, 150), mode="lit", w=150, h=64, wick_at=(74, 70))
        true.append([label(up(group, 3), "TWO OF THEM BESIDE THE VALET (his sheet as it is now), 3x")])
    except Exception as e:  # the Valet's sheet is another session's, mid-rebuild
        print("[tick_clock] no Valet panel:", e)
    w = max(sum(t.width for t in r) + 8 * (len(r) - 1) for r in trio + pose_rows + true)
    o = _stack([[_title(w, ["THE MANTEL VALET - the Clockwork Valet's spare clock (kind tick_clock, D4E). Left to right: "
                            "the storybook clock, the black one you rejected, the new one.",
                            "A drum mantel clock on legs too long for it; the Valet's key, too big for it, is its one "
                            "warm light; the winding holes are its eyes; it throws its hands."])]]
               + trio + [[_title(w, ["KEY POSES at 4x in the lantern's light on the workshop floor (labels say what each "
                                     "pose is for)."])]] + pose_rows
               + [[_title(w, ["TRUE GAME SIZE (1x, then 2x), lit then at night: Wick, the clock (side, front, back, "
                              "tell, run down), the Doorman, the Curfew Keeper."])]] + true)
    out.mkdir(parents=True, exist_ok=True)
    o.save(out / "showcase.png")
    print("[tick_clock] showcase ->", out / "showcase.png", o.size)


def motion_gif(out: Path) -> None:
    """The idle tic into the main tell and the throw, front and side, 4x in the lantern's light."""
    j = json.load(open(SHEET.with_suffix(".json")))
    seq = [("routine", i) for i in range(8)] + [("tell", i) for i in range(6)] + [("commit", i) for i in range(4)] \
        + [("recover", i) for i in range(4)] + [("walk", i) for i in range(4)]
    frames, durs = [], []
    for (a, i) in seq:
        tiles = []
        for d in ("front", "side"):
            fr, anc = _f(SHEET, a, d, i)
            tiles.append(up(scene([(fr, (28, 36), anc)], at=(250, 160), mode="lit", w=56, h=42, wick_at=(6, 40)), 4))
        im = Image.new("RGBA", (tiles[0].width * 2 + 4, tiles[0].height), BG + (255,))
        im.alpha_composite(tiles[0], (0, 0))
        im.alpha_composite(tiles[1], (tiles[0].width + 4, 0))
        label(im, a.upper(), (6, 4))
        frames.append(im.convert("RGB"))
        durs.append(int(j["animations"][a]["dirs"]["front"]["ms"][i]) * (2 if a in ("tell", "commit") else 1))
    frames[0].save(out / "idle_tell.gif", save_all=True, append_images=frames[1:], duration=durs, loop=0)
    print("[tick_clock] gif ->", out / "idle_tell.gif", "(tell and throw at half speed)")


def concepts(out: Path) -> None:
    """Three shapes at final size (idle side + front, flat silhouette then filled) on the workshop floor."""
    from tick_clock_parts import Pose, draw
    rows = []
    for st, name in (("tambour", "A THE TAMBOUR (camel-back case)"), ("drum", "B THE DRUM ON ITS PLINTH (kept)"),
                     ("lancet", "C THE LANCET (tall arched case)")):
        fr = [draw(Pose(d="side", style=st, key=60.0)), draw(Pose(d="front", style=st, key=60.0))]
        sil = []
        for f in fr:
            s2 = Image.new("RGBA", f.size, (0, 0, 0, 0))
            s2.paste((13, 11, 30, 255), mask=f.split()[3])
            sil.append(s2)
        sprites = [(sil[0], (22, 40), (24, 43)), (sil[1], (52, 40), (24, 43)), (fr[0], (92, 40), (24, 43)),
                   (fr[1], (122, 40), (24, 43))]
        rows.append([label(up(scene(sprites, at=(250, 160), mode="lit", w=144, h=46, wick_at=(108, 44)), 3), name)])
    o = _stack(rows)
    out.mkdir(parents=True, exist_ok=True)
    o.save(out / "concepts.png")
    print("[tick_clock] concepts ->", out / "concepts.png")


def deliver(out: Path | None = None) -> None:
    out = out or OUT
    concepts(out)
    showcase(out)
    motion_gif(out)


if __name__ == "__main__":
    deliver(Path(sys.argv[1]) if len(sys.argv) > 1 else None)
