#!/usr/bin/env python3
"""Previews for the Doorman (kind `warden`): the frog on the plaza paving, the lawn and the Orchard, as the game
draws them at night today (the N3 darkness maths from docs/fullgame/compete/work/d4c_n3/n3_composite.py: the
sprite is darkened with the ground), inside Wick's lantern pool, and on the darker target night (floor at ~12%,
pushed to night blue). Beside Wick and the Curfew Keeper for scale and family. Writes the D4D images.

  uv run --no-project --with pillow --with numpy python tools/epic/creatures/warden_preview.py [out_dir]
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
SPOTS = {"plaza": (574, 366), "road": (884, 308), "orchard": (330, 176)}   # where the demo's frogs stand


def _c(h):
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (1, 3, 5)])


NIGHT, DEEP, GOLD, DUSK, PLUM = _c("#211a3b"), _c("#263873"), _c("#ffd98c"), _c("#3d2c5c"), _c("#6a3d6f")


def _ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def darken(src: np.ndarray, lights: list, dark: float = 0.56) -> np.ndarray:
    """The game's outdoor night today (N3 `new_path`): ambient cool, far dark, the lantern's warm pool."""
    H, W, _ = src.shape
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float64) + 0.5
    luma = src @ np.array([0.299, 0.587, 0.114])
    chroma = src.max(2) - src.min(2)
    fg = _ss(0.065, 0.115, luma)[..., None]
    bg = _ss(0.58, 0.84, luma)
    eff = np.clip(0.82 + dark * 0.20, 0.60, 0.97)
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
    cool = np.array([0.30, 0.36, 0.58])
    shape = (1.0 - 0.2 + 0.4 * luma)[..., None]
    amb = np.maximum(src * cool * shape + NIGHT * 0.08 * fg, DEEP * 0.26 * fg)
    amb = amb * (1.0 - 0.38 * (1.0 - near))[..., None]
    amb_old = np.maximum(src * np.array([0.36, 0.44, 0.64]) + NIGHT * 0.11 * fg, DEEP * 0.32 * fg)
    acc = np.maximum(_ss(0.40, 0.52, chroma), _ss(0.80, 0.92, luma))[..., None]
    amb = amb + (np.maximum(amb, amb_old) - amb) * acc
    out = src + (amb - src) * shadow * (1 - (bg * 0.38)[..., None])
    out = out + ((src * np.array([1.16, 1.05, 0.82]) + GOLD * 0.10) - out) * lan[..., None] * 0.78
    hz = (haze * shadow[..., 0])[..., None]
    out = out + GOLD * hz * 0.16 * 0.45 + (out * np.array([1.12, 1.03, 0.88]) - out) * hz * 0.32
    return np.clip(out, 0, 1)


def target_floor(src: np.ndarray) -> np.ndarray:
    """The darker target (ENV): the floor at ~12% brightness pushed to night blue. Sprites drawn over it as is."""
    return np.clip(src * 0.12 + NIGHT * 0.55 + DEEP * 0.12, 0, 1)


def _arr(im: Image.Image) -> np.ndarray:
    return np.asarray(im.convert("RGB")).astype(np.float64) / 255.0


def _img(a: np.ndarray) -> Image.Image:
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))


def scene(sprites: list, spot: str, mode: str, w: int = 160, h: int = 90, wick_at=None) -> Image.Image:
    """`sprites`: [(RGBA frame, (x, y) of its anchor in the crop, anchor)]. mode: lit | night | target | day."""
    cx, cy = SPOTS[spot]
    x0, y0 = cx - w // 2, cy - h // 2
    ground = Image.open(GROUND).convert("RGBA").crop((x0 - 200, y0 - 200, x0 + w + 200, y0 + h + 200))
    if mode == "target":
        base = _img(target_floor(_arr(ground))).convert("RGBA")
    else:
        base = ground.copy()
    for (fr, (sx, sy), anc) in sprites:
        base.alpha_composite(fr, (int(sx - anc[0] + 200), int(sy - anc[1] + 200)))
    if mode in ("lit", "night"):
        pools = json.load(open(LIGHTS))["overworld"]["pools"]
        L = [(p[0] - x0 + 200, p[1] - y0 + 200, p[2], p[3], False) for p in pools]
        if wick_at is None:
            wick_at = (w // 2 - 10, h // 2 + 6) if mode == "lit" else (w // 2 - 110, h // 2 + 10)
        L.append((wick_at[0] + 200, wick_at[1] + 200 - 2, 118.0 * 0.86, 1.42, True))
        base = _img(darken(_arr(base), L)).convert("RGBA")
    return base.crop((200, 200, 200 + w, 200 + h))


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


# ------------------------------------------------------------------------------------------------- the deliverables
SHEET = ROOT / "luxel/art/enemies/warden.png"
DAY = ROOT / "docs/fullgame/compete/work/d4c_n1/day/warden.png"
BLACK = ROOT / "docs/fullgame/compete/work/d4d/warden/black/warden.png"
WICK = ROOT / "luxel/art/wick/wick.png"
KEEPER = ROOT / "luxel/art/enemies/curfew_keeper.png"
BG = (24, 20, 44)


def _panel(sprites, spot, mode, w, h, k, text, wick_at=None):
    return label(up(scene(sprites, spot, mode, w=w, h=h, wick_at=wick_at), k), text, (6, 4))


def _f(sheet, anim, d="side", i=0, lift=0):
    fr, anc = frame_of(sheet, anim, d, i)
    return fr, (anc[0], anc[1] + lift)


def showcase(out: Path) -> None:
    """One image to judge at a glance: then / rejected / now at 6x, lit and at night; the key poses at 4x; the
    frog at true size beside Wick and the Keeper."""
    W = 1920
    rows = []
    t = Image.new("RGB", (W, 54), BG)
    label(t, "THE DOORMAN - the frog with the umbrella (D4D pilot). Left to right: the storybook frog, the black frog "
             "you rejected, the new one.", (12, 8))
    label(t, "Top row: in Wick's lantern light. Second row: at night as the game draws it today (outside the light).",
          (12, 30), (199, 229, 239))
    rows.append(t)
    for mode, txt in (("lit", "IN THE LANTERN'S LIGHT"), ("night", "AT NIGHT, OUTSIDE THE LIGHT")):
        r = Image.new("RGB", (W, 372), BG)
        x = 12
        for sheet, name in ((DAY, "BEFORE: STORYBOOK"), (BLACK, "REJECTED: JUST BLACK"), (SHEET, "NEW: THE DOORMAN")):
            fs = _f(sheet, "routine")
            fr = _f(sheet, "routine", "front")
            p = _panel([(fs[0], (28, 42), fs[1]), (fr[0], (76, 42), fr[1])], "road", mode, 104, 60, 6,
                       f"{name} - {txt}", wick_at=(30, 70) if mode == "lit" else None)
            r.paste(p.crop((0, 0, 620, 360)), (x, 6))
            x += 634
        rows.append(r)
    poses = [("IDLE", "routine", "side", 0, 0), ("THE TIC: THROAT SWELLS", "routine", "side", 4, 0),
             ("HOP (WALKING)", "routine", "side", 0, 3), ("TELL: SWING", "tell", "side", 4, 0),
             ("TELL: LUNGE", "lunge_tell", "side", 4, 0), ("LUNGE", "lunge_commit", "side", 1, 9),
             ("SHIELD CRACKED", "torn_routine", "side", 0, 0), ("SHIELD BREAKS", "shield_break", "side", 1, 0),
             ("BROKEN: BARE FROG", "bare_routine", "front", 0, 0), ("STAGGER", "stagger", "side", 1, 0),
             ("FRONT", "routine", "front", 0, 0), ("BACK", "routine", "back", 0, 0)]
    pr = Image.new("RGB", (W, 54 + 2 * 236), BG)
    label(pr, "KEY POSES at 4x, in the lantern's light on the lawn (labels say what each pose is for).", (12, 10))
    for i, (txt, a, d, fi, lift) in enumerate(poses):
        f = _f(SHEET, a, d, fi, lift)
        p = _panel([(f[0], (21 if a == "lunge_commit" else 25, 46), f[1])], "road", "lit", 50, 56, 4, txt, wick_at=(25, 50))
        pr.paste(p.crop((0, 0, 200, 224)), (12 + (i % 6) * 316, 44 + (i // 6) * 236))
    rows.append(pr)
    tr = Image.new("RGB", (W, 260), BG)
    label(tr, "TRUE GAME SIZE (1x, then 2x): Wick, the new frog (side, front, back, broken), the Curfew Keeper. "
              "Plaza paving, then the lawn, at night.", (12, 8))
    x = 12
    for spot in ("plaza", "road"):
        wk = _f(WICK, "idle")
        kp = _f(KEEPER, "routine")
        sp = [(wk[0], (18, 62), wk[1])]
        for i, (a, d) in enumerate((("routine", "side"), ("routine", "front"), ("routine", "back"), ("bare_routine", "front"))):
            f = _f(SHEET, a, d)
            sp.append((f[0], (52 + i * 34, 60), f[1]))
        sp.append((kp[0], (214, 66), kp[1]))
        sc = scene(sp, spot, "night", w=236, h=76, wick_at=(18, 62))
        tr.paste(sc, (x, 40))
        tr.paste(up(sc, 2), (x + 246, 40))
        x += 246 + 482 + 20
    rows.append(tr)
    H = sum(r.height for r in rows)
    o = Image.new("RGB", (W, H), BG)
    y = 0
    for r in rows:
        o.paste(r, (0, y))
        y += r.height
    out.mkdir(parents=True, exist_ok=True)
    o.save(out / "showcase.png")
    print("showcase ->", out / "showcase.png", o.size)


def motion_gif(out: Path) -> None:
    """The idle with its tic, then the tell into the lunge, at 4x on the night lawn, as the game moves the frames
    (the tell's gather-back and the leap's arc are drawing code in luxel/enemies/warden/warden_draw.gd)."""
    j = json.load(open(SHEET.with_suffix(".json")))
    seq = []
    for a, reps in (("routine", 2), ("lunge_tell", 1), ("lunge_commit", 1), ("recover", 1), ("routine", 1)):
        dd = j["animations"][a]["dirs"]["side"]
        for _ in range(reps):
            n = len(dd["ms"])
            for i in range(n):
                seq.append((a, i, dd["ms"][i], n))
    frames, durs = [], []
    x_at = 40.0
    for (a, i, ms, n) in seq:
        f = _f(SHEET, a, "side", i)
        off = (0.0, 0.0)
        fr = f[0]
        if a == "lunge_tell":
            pr = (i + 1) / n
            off = (-3.0 * pr, 0.0)
            fr = fr.resize((round(64 * (1 + 0.10 * pr)), round(60 * (1 - 0.14 * pr))), Image.NEAREST)
        if a == "lunge_commit":
            pr = (i + 1) / n
            off = (34.0 * pr, -9.0 * np.sin(pr * np.pi))
            if i == n - 1:
                x_at += 34.0
                off = (0.0, 0.0)
        anc = (f[1][0] * fr.width / 64.0, f[1][1] * fr.height / 60.0)
        sc = scene([(fr, (x_at + off[0], 46 + off[1]), anc)], "road", "night", w=120, h=60, wick_at=(112, 44))
        frames.append(up(sc, 4).convert("P", palette=Image.ADAPTIVE, colors=255))
        durs.append(int(ms))
    out.mkdir(parents=True, exist_ok=True)
    frames[0].save(out / "idle_tell.gif", save_all=True, append_images=frames[1:], duration=durs, loop=0, disposal=2)
    print("gif ->", out / "idle_tell.gif", len(frames))


def finals(out: Path) -> None:
    """final_4x (day | black | new on the lit, night and target floors), final_1x, with_keeper (D4D step 6)."""
    rows = []
    for mode, txt in (("lit", "LANTERN LIGHT"), ("night", "NIGHT TODAY"), ("target", "TARGET DARK")):
        sp = []
        for i, (sheet, a, d) in enumerate(((DAY, "routine", "side"), (BLACK, "routine", "side"), (SHEET, "routine", "side"),
                                           (SHEET, "routine", "front"), (SHEET, "routine", "back"), (SHEET, "bare_routine", "front"))):
            f = _f(sheet, a, d)
            sp.append((f[0], (24 + i * 46, 46), f[1]))
        rows.append(label(up(scene(sp, "road", mode, w=290, h=56, wick_at=(130, 52) if mode == "lit" else None), 4),
                          f"{txt}: day | rejected black | new side, front, back, broken", (6, 4)))
    o = Image.new("RGB", (rows[0].width, sum(r.height for r in rows)))
    y = 0
    for r in rows:
        o.paste(r, (0, y))
        y += r.height
    o.save(out / "final_4x.png")
    wk, kp = _f(WICK, "idle"), _f(KEEPER, "routine")
    strips = []
    for spot in ("plaza", "road", "orchard"):
        for mode in ("lit", "night", "target"):
            sp = [(wk[0], (20, 60), wk[1])]
            for i, (a, d) in enumerate((("routine", "side"), ("routine", "front"), ("tell", "side"), ("bare_routine", "front"))):
                f = _f(SHEET, a, d, 4 if a == "tell" else 0)
                sp.append((f[0], (54 + i * 34, 58), f[1]))
            sp.append((kp[0], (214, 64), kp[1]))
            strips.append(scene(sp, spot, mode, w=240, h=72, wick_at=(110, 56) if mode == "lit" else None))
    o1 = Image.new("RGB", (240 * 3 + 8, 72 * 3 + 8), BG)
    for i, sc in enumerate(strips):
        o1.paste(sc, ((i % 3) * 244, (i // 3) * 76))
    o1.save(out / "final_1x.png")
    sp = [(wk[0], (30, 62), wk[1]), (kp[0], (150, 66), kp[1])]
    for i, (a, d) in enumerate((("routine", "side"), ("routine", "front"))):
        f = _f(SHEET, a, d)
        sp.append((f[0], (70 + i * 36, 60), f[1]))
    keep_rows = [label(up(scene(sp, "road", m, w=200, h=76, wick_at=(60, 56) if m == "lit" else None), 3), t, (6, 4))
                 for m, t in (("night", "NIGHT TODAY"), ("target", "TARGET DARK"))]
    o2 = Image.new("RGB", (keep_rows[0].width, keep_rows[0].height * 2))
    o2.paste(keep_rows[0], (0, 0))
    o2.paste(keep_rows[1], (0, keep_rows[0].height))
    o2.save(out / "with_keeper.png")
    print("finals ->", out)


if __name__ == "__main__":
    o = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "docs/fullgame/compete/work/d4d/warden"
    showcase(o)
    motion_gif(o)
    finals(o)
