#!/usr/bin/env python3
"""Previews for the Lamp Staff (kind `lamp_butler`, D4E): the night staff on their own floors (the Manor gardens'
lawn for the garden staff, the banquet hall's boards for the hall staff), composited with the game's CURRENT night
maths (docs/fullgame/compete/work/d4d/night_composite.py `new_path`, the darker 2026-12-04 numbers: cool
(0.21, 0.26, 0.44) outdoors / (0.21, 0.175, 0.28) indoors, floor 0.19, NIGHT_BASE 0.88), each butler lit by his own
lamp pool (get_light_pool of the toys: 30 px garden, 24 px hall) with his gold cone drawn over the floor as the
toys' overlay does; in Wick's lantern light and outside it. Beside Wick, the Doorman and the Curfew Keeper.

  uv run --no-project --with pillow --with numpy python tools/epic/creatures/lamp_butler_preview.py [out_dir]
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from warden_preview import label, up  # noqa: E402

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "docs/fullgame/compete/work/d4e/lamp_butler"
SHEET = ROOT / "luxel/art/enemies/lamp_butler.png"
HALL = ROOT / "luxel/art/enemies/lamp_butler_hall.png"
DAY = ROOT / "docs/fullgame/compete/work/d4c_n1/day/lamp_butler.png"
BLACK = OUT / "black/lamp_butler.png"
WICK = ROOT / "luxel/art/wick/wick.png"
FROG = ROOT / "luxel/art/enemies/warden.png"
KEEPER = ROOT / "luxel/art/enemies/curfew_keeper.png"
LIGHTS = json.load(open(ROOT / "docs/fullgame/compete/work/d4c_n3/lights.json"))
ROOMS = {"garden": ("manor_gardens", ROOT / "luxel/art/islands/1/manor_gardens_ground.png", False, (184, 240)),
         "lawn": ("manor_gardens", ROOT / "luxel/art/islands/1/manor_gardens_ground.png", False, (556, 404)),
         "hall": ("manor_r2", ROOT / "luxel/art/islands/1/manor_r2_ground.png", True, (230, 190))}
BG = (24, 20, 44)


def _c(h):
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (1, 3, 5)])


NIGHT, DEEP, GOLD, DUSK, PLUM = _c("#211a3b"), _c("#263873"), _c("#ffd98c"), _c("#3d2c5c"), _c("#6a3d6f")
P = dict(out_cool=[0.21, 0.26, 0.44], in_cool=[0.21, 0.175, 0.28], lift_out=0.08, lift_in=0.06, far_dark=0.38,
         curve=1.25, lamp_mul=0.85, haze=0.16, wax=0.70, shape=0.40)


def _ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def night(src: np.ndarray, L: list, indoor: bool, dark: float = 0.56) -> np.ndarray:
    """night_composite.new_path with today's numbers (darkness.gdshader / darkness_layer.gd, 2026-12-04)."""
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


def cone(base: Image.Image, at: tuple, facing: float, col=(255, 217, 140), a0: float = 0.24, r: float = 108.0):
    """The toys' overlay: the lamp's gold cone on the floor from his feet (half angle 0.48), fading out."""
    ov = Image.new("RGBA", base.size, (0, 0, 0, 0))
    px = ov.load()
    cx, cy = at
    for y in range(max(0, int(cy - r)), min(base.height, int(cy + r))):
        for x in range(max(0, int(cx - r)), min(base.width, int(cx + r))):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            d = math.hypot(dx, dy)
            if d < 1 or d > r:
                continue
            da = (math.atan2(dy, dx) - facing + math.pi) % (2 * math.pi) - math.pi
            if abs(da) <= 0.48:
                a = a0 * (1.0 - d / r * 0.75)
                px[x, y] = col + (int(a * 255),)
    base.alpha_composite(ov)


def scene(room: str, sprites: list, mode: str, w=160, h=90, centre=None, wick_at=None, pools=(), cones=()):
    """`sprites`: [(frame, (x, y) of its anchor in the crop, anchor)]; mode lit | night | day. `pools`: extra lights
    (x, y, R, w) in crop coords (the butlers' own lamps); `cones`: (x, y, facing) gold cones drawn after the light."""
    name, ground, indoor, spot = ROOMS[room]
    cx, cy = centre or spot
    x0, y0 = cx - w // 2, cy - h // 2
    pad = 160
    g = Image.open(ground).convert("RGBA")
    big = Image.new("RGBA", (w + 2 * pad, h + 2 * pad), (13, 11, 30, 255))
    big.alpha_composite(g.crop((max(0, x0 - pad), max(0, y0 - pad), x0 + w + pad, y0 + h + pad)),
                        (max(0, pad - x0), max(0, pad - y0)))
    for (fr, (sx, sy), anc) in sorted(sprites, key=lambda s: s[1][1]):
        big.alpha_composite(fr, (int(sx - anc[0] + pad), int(sy - anc[1] + pad)))
    if mode in ("lit", "night"):
        L = [(p[0] - x0 + pad, p[1] - y0 + pad, p[2], p[3], False) for p in LIGHTS[name]["pools"]]
        L += [(px_ + pad, py_ + pad, R, ww, False) for (px_, py_, R, ww) in pools]
        if wick_at is None:
            wick_at = (w // 2 - 14, h // 2 + 8) if mode == "lit" else (w // 2 - 150, h // 2 + 40)
        L.append((wick_at[0] + pad, wick_at[1] + pad - 2, (132.0 if indoor else 118.0) * 0.86, 1.42, True))
        big = _img(night(_arr(big), L, indoor))
    for (cx_, cy_, f) in cones:
        cone(big, (cx_ + pad, cy_ + pad), f)
    return big.crop((pad, pad, pad + w, pad + h))


def frame_of(sheet: Path, anim: str, d: str, i: int = 0):
    """A frame and its anchor. The day sheet's JSON copy has no animations: it shares the black sheet's layout."""
    j = json.load(open(sheet.with_suffix(".json")))
    if "animations" not in j:
        j = json.load(open(BLACK.with_suffix(".json")))
    a = j["animations"][anim]
    r = a["dirs"][d]["rects"][min(i, len(a["dirs"][d]["rects"]) - 1)]
    im = Image.open(sheet).convert("RGBA").crop((r[0], r[1], r[0] + r[2], r[1] + r[3]))
    return im, tuple(a.get("anchor", j["anchor"]))


def F(sheet, anim, d="side", i=0, flip=False):
    fr, anc = frame_of(sheet, anim, d, i)
    if flip:
        fr = fr.transpose(Image.FLIP_LEFT_RIGHT)
        anc = (fr.width - anc[0], anc[1])
    return fr, anc


def _panel(room, sprites, mode, w, h, k, text, **kw):
    return label(up(scene(room, sprites, mode, w=w, h=h, **kw), k), text, (6, 4))


def _pair(sheet, anim="idle", i=0, room="garden", lamp=True):
    """Side + front of one sheet in a 92x60 crop, each lit by his own lamp (as get_light_pool) with his cone."""
    a = F(sheet, anim, "side", i)
    b = F(sheet, anim, "front", i)
    sp = [(a[0], (30, 46), a[1]), (b[0], (64, 46), b[1])]
    pools = [(33, 44, 30.0 if room == "garden" else 24.0, 0.8 if room == "garden" else 0.7), (64, 47, 30.0, 0.8)] if lamp else []
    cones = [(30, 46, 0.0), (64, 46, math.pi / 2)] if lamp else []
    return sp, pools, cones


def showcase(out: Path) -> None:
    W, H, K = 92, 60, 6
    cols = [("BEFORE: STORYBOOK", DAY, False), ("REJECTED: JUST BLACK", BLACK, False), ("NEW: THE LAMP STAFF", SHEET, True)]
    rows = []
    for mode, txt in (("lit", "IN THE LANTERN'S LIGHT"), ("night", "AT NIGHT, OUTSIDE THE LIGHT")):
        tiles = []
        for (name, sh, new) in cols:
            sp, pools, cones = _pair(sh, "idle", 0, lamp=True)
            tiles.append(_panel("garden", sp, mode, W, H, K, f"{name} - {txt}", wick_at=(46, 56) if mode == "lit" else None,
                                pools=pools, cones=cones))
        rows.append(tiles)
    poses = [("IDLE (ON DUTY)", SHEET, "idle", "side", 0), ("THE TIC: TUGS A GLOVE", SHEET, "idle", "side", 3),
             ("THE WICK TURNED UP", SHEET, "idle", "front", 5), ("TIPTOE WALK", SHEET, "routine", "side", 2),
             ('"?" NOTICE', SHEET, "notice", "side", 1), ("SEARCHING", SHEET, "search", "side", 1),
             ('"!" CAUGHT', SHEET, "caught", "side", 2), ("FOE TELL: THE CLAW", SHEET, "tell", "side", 4),
             ("FOE SWIPE", SHEET, "commit", "side", 2), ("DAZZLED (DAWN BELL)", HALL, "dazzled", "front", 2),
             ("OFF DUTY", HALL, "off_duty", "front", 1), ("FRONT (HOODED: THE LAMP)", SHEET, "idle", "front", 0),
             ("BACK (OPEN: THE HATCH LEAKS)", SHEET, "idle", "back", 0), ("HALL STAFF: SHADE + APRON", HALL, "idle", "side", 0),
             ("HALL STAFF FRONT", HALL, "idle", "front", 0), ("HALL STAFF BACK", HALL, "idle", "back", 0)]
    ptiles = []
    for (txt, sh, an, d, i) in poses:
        room = "hall" if sh == HALL else "garden"
        fr, anc = F(sh, an, d, i)
        lightlv = 0 if an == "dazzled" else 1
        pools = [(25, 38, 30.0 if room == "garden" else 24.0, 0.8 * lightlv)] if lightlv else []
        ptiles.append(_panel(room, [(fr, (25, 40), anc)], "lit", 50, 52, 4, txt, wick_at=(10, 50), pools=pools))
    # true size: Wick, the garden staff (side, front, back, caught), the hall staff, the Doorman, the Keeper
    strip = []
    for room, mode in (("garden", "night"), ("hall", "night")):
        sh = SHEET if room == "garden" else HALL
        items = [(F(WICK, "idle", "side"), 14), (F(sh, "idle", "side"), 36), (F(sh, "idle", "front"), 58),
                 (F(sh, "idle", "back"), 78), (F(sh, "caught", "side", 2), 100), (F(FROG, "routine", "side"), 132),
                 (F(KEEPER, "routine", "side"), 176)]
        sp = [(fr, (x, 66), anc) for ((fr, anc), x) in items]
        pools = [(x + 2, 62, 30.0, 0.8) for (_, x) in items[1:5]]
        s1 = scene(room, sp, mode, w=210, h=80, wick_at=(14, 66), pools=pools)
        strip.append((s1, up(s1, 2)))
    title = ("THE LAMP STAFF - the Manor's night staff (D4E). Left to right: the storybook butler, the black one you "
             "rejected, the new one (side, front), each lit by his own lamp, his cone on the lawn.")
    pw = rows[0][0].width
    ph = rows[0][0].height
    tw, th = ptiles[0].width, ptiles[0].height
    per = 8
    width = max(3 * pw + 40, per * (tw + 8) + 16)
    height = 56 + 2 * (ph + 12) + 30 + 2 * (th + 10) + 30 + strip[0][1].height + 20
    o = Image.new("RGBA", (width, height), BG + (255,))
    label(o, title, (12, 8))
    label(o, "Top row: in Wick's lantern light. Second row: at night as the game draws it today (darker world, "
          "2026-12-04), outside Wick's light.", (12, 26))
    y = 48
    for r in rows:
        for i, t in enumerate(r):
            o.alpha_composite(t, (12 + i * (pw + 8), y))
        y += ph + 12
    label(o, "KEY POSES at 4x (labels say what each pose is for; the last three: the hall staff, a variation for "
          "indoors).", (12, y + 4))
    y += 26
    for i, t in enumerate(ptiles):
        o.alpha_composite(t, (12 + (i % per) * (tw + 8), y + (i // per) * (th + 10)))
    y += 2 * (th + 10) + 6
    label(o, "TRUE GAME SIZE (1x, then 2x), at night: Wick, the garden staff (side, front, back, caught), the "
          "Doorman, the Curfew Keeper. Gardens lawn, then the banquet hall with the hall staff.", (12, y))
    y += 22
    x = 12
    for (s1, s2) in strip:
        o.alpha_composite(s1, (x, y))
        o.alpha_composite(s2, (x + s1.width + 8, y))
        x += s1.width + s2.width + 24
    o = o.crop((0, 0, width, y + strip[0][1].height + 12))
    out.mkdir(parents=True, exist_ok=True)
    o.save(out / "showcase.png")
    print("[lamp_butler] showcase ->", out / "showcase.png", o.size)


def motion_gif(out: Path) -> None:
    """The idle tic (the glove, the wick) into "?" then "!" (the toys' tell), then the foe's claw and swipe, side
    view at 4x on the gardens lawn at night, lit by his own lamp with his cone."""
    j = json.load(open(SHEET.with_suffix(".json")))
    seq = []
    for an, reps in (("idle", 1), ("notice", 1), ("caught", 1), ("tell", 1), ("commit", 1), ("recover", 1)):
        a = j["animations"][an]["dirs"]["side"]
        for _ in range(reps):
            for i, ms in enumerate(a["ms"]):
                seq.append((an, i, ms))
    frames, durs = [], []
    for (an, i, ms) in seq:
        fr, anc = F(SHEET, an, "side", i)
        s = scene("garden", [(fr, (40, 44), anc)], "night", w=96, h=56, pools=[(42, 42, 30.0, 0.8)], cones=[(40, 44, 0.0)])
        frames.append(up(s, 4).convert("P", palette=Image.ADAPTIVE))
        durs.append(int(ms * (2.0 if an in ("tell", "commit") else 1.0)))
    frames[0].save(out / "idle_tell.gif", save_all=True, append_images=frames[1:], duration=durs, loop=0)
    print("[lamp_butler] gif ->", out / "idle_tell.gif", len(frames))


def concept_sheet(out: Path) -> None:
    """Three concepts at the final size: idle side + front at night on the gardens' gravel (lit by his own lamp),
    their flat silhouettes, and the pair in the lantern's light on the lawn."""
    from lamp_butler_parts import Pose, draw
    cands = [("A THE FOOTMAN ON TIPTOE (carriage lantern, tailcoat) - KEPT, garden", "garden"),
             ("B THE WAITER (fringed lampshade, apron) - KEPT as the hall staff", "hall"),
             ("C THE GAS-GLOBE (round globe on the stem)", "globe")]
    tiles = []
    for name, var in cands:
        fr = [draw(Pose(d="side", var=var)), draw(Pose(d="front", var=var))]
        sp = [(f, (18 + i * 26, 50), (34, 49)) for i, f in enumerate(fr)]
        s = scene("garden", sp, "night", w=130, h=58, pools=[(20, 46, 30.0, 0.8), (46, 46, 30.0, 0.8)])
        sl = scene("lawn", sp, "lit", w=130, h=58, wick_at=(36, 56))
        for i, f in enumerate(fr):   # the flat silhouette, on a plain mid-tone ground
            sil = Image.new("RGBA", f.size, (0, 0, 0, 0))
            sil.paste((13, 11, 30, 255), mask=f.split()[3])
            plate = Image.new("RGBA", (26, 58), (64, 92, 100, 255))
            plate.alpha_composite(sil, (13 - 34, 50 - 49))
            s.paste(plate, (74 + i * 26, 0))
        s = Image.fromarray(np.concatenate([np.asarray(s), np.asarray(sl.crop((0, 0, 60, 58)))], axis=1))
        tiles.append(label(up(s, 4), name, (6, 4)))
    o = Image.new("RGBA", (tiles[0].width, sum(t.height + 6 for t in tiles)), BG + (255,))
    y = 0
    for t in tiles:
        o.alpha_composite(t, (0, y))
        y += t.height + 6
    out.mkdir(parents=True, exist_ok=True)
    o.save(out / "concepts.png")
    print("[lamp_butler] concepts ->", out / "concepts.png")


if __name__ == "__main__":
    o = Path(sys.argv[1]) if len(sys.argv) > 1 else OUT
    which = sys.argv[2] if len(sys.argv) > 2 else "all"
    if which in ("all", "showcase"):
        showcase(o)
    if which in ("all", "gif"):
        motion_gif(o)
    if which in ("all", "concepts"):
        concept_sheet(o)
