#!/usr/bin/env python3
"""The Clockwork Valet's previews (D4E): concepts, the showcase, the motion GIF, all on the workshop floor (manor_r5)
lit by Wick's lantern and at night with the game's indoor darkness maths (docs/fullgame/compete/work/d4d/
night_composite.py `new_path`, indoor branch; the sprite is darkened with the floor, as the game draws it).

  uv run --no-project --with pillow --with numpy python tools/epic/creatures/valet_preview.py [concepts|showcase|gif|all]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from warden_preview import _arr, _c, _img, _ss, frame_of, label, up  # noqa: E402

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "docs/fullgame/compete/work/d4e/valet"
GROUND = ROOT / "luxel/art/islands/1/manor_r5_ground.png"
LIGHTS = ROOT / "docs/fullgame/compete/work/d4c_n3/lights.json"
NEW = ROOT / "luxel/art/bosses/clockwork_valet.png"
DAY = ROOT / "docs/fullgame/compete/work/d4c_n4/before_sheets/clockwork_valet.png"
BLACK = OUT / "black/clockwork_valet.png"
WICK = ROOT / "luxel/art/wick/wick.png"
FROG = ROOT / "luxel/art/enemies/warden.png"
KEEPER = ROOT / "luxel/art/enemies/curfew_keeper.png"
SPOT = (250, 196)          # the workshop floor in the middle of his arena
BG = (24, 20, 44)
NIGHT, DEEP, GOLD, DUSK, PLUM = _c("#211a3b"), _c("#263873"), _c("#ffd98c"), _c("#3d2c5c"), _c("#6a3d6f")


def darken_in(src: np.ndarray, lights: list, dark: float = 0.56) -> np.ndarray:
    """The game's indoor night (N3 new_path, indoor): plum-cool ambient, far dark, the lantern's warm pool."""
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
    cool = np.array([0.21, 0.175, 0.28])
    shape = (1.0 - 0.2 + 0.4 * luma)[..., None]
    amb = np.maximum(src * cool * shape + NIGHT * 0.06 * fg, (DUSK * 0.5 + PLUM * 0.5) * 0.19 * fg)
    amb = amb * (1.0 - 0.38 * (1.0 - near))[..., None]
    amb_old = np.maximum(src * np.array([0.36, 0.44, 0.64]) + NIGHT * 0.11 * fg, DEEP * 0.32 * fg)
    acc = np.maximum(_ss(0.40, 0.52, chroma), _ss(0.80, 0.92, luma))[..., None]
    amb = amb + (np.maximum(amb, amb_old) - amb) * acc
    out = src + (amb - src) * shadow * (1 - (bg * 0.38)[..., None])
    out = out + ((src * np.array([0.98, 0.89, 0.72]) + GOLD * 0.10) - out) * lan[..., None] * 0.70
    hz = (haze * shadow[..., 0])[..., None]
    out = out + GOLD * hz * 0.16 * 0.45 + (out * np.array([1.12, 1.03, 0.88]) - out) * hz * 0.32
    return np.clip(out, 0, 1)


def scene(sprites: list, mode: str, w: int = 100, h: int = 80, wick_at=None, spot=SPOT) -> Image.Image:
    """`sprites`: [(RGBA frame, (x, y) of its anchor in the crop, anchor)]. mode: lit | night | plain."""
    cx, cy = spot
    x0, y0 = cx - w // 2, cy - h // 2
    pad = 160
    ground = Image.open(GROUND).convert("RGBA")
    big = Image.new("RGBA", (ground.width + 2 * pad, ground.height + 2 * pad), (13, 11, 30, 255))
    big.alpha_composite(ground, (pad, pad))
    base = big.crop((x0, y0, x0 + w + 2 * pad, y0 + h + 2 * pad))
    for (fr, (sx, sy), anc) in sprites:
        base.alpha_composite(fr, (int(sx - anc[0] + pad), int(sy - anc[1] + pad)))
    if mode in ("lit", "night"):
        pools = json.load(open(LIGHTS))["manor_r5"]["pools"]
        L = [(p[0] - x0 + pad, p[1] - y0 + pad, p[2], p[3], False) for p in pools]
        if wick_at is None:
            wick_at = (w // 2 - 14, h // 2 + 22) if mode == "lit" else (w // 2 - 150, h // 2 + 60)
        L.append((wick_at[0] + pad, wick_at[1] + pad - 2, 132.0 * 0.86, 1.42, True))
        base = _img(darken_in(_arr(base), L)).convert("RGBA")
    return base.crop((pad, pad, pad + w, pad + h))


def _tile(sprites, mode, w, h, k, text, wick_at=None):
    return label(up(scene(sprites, mode, w, h, wick_at), k), text, (6, 4))


def _grid(tiles, cols, gap=12, top=0):
    tw, th = tiles[0].width, tiles[0].height
    rows = (len(tiles) + cols - 1) // cols
    o = Image.new("RGBA", (cols * tw + (cols - 1) * gap, rows * th + (rows - 1) * gap + top), BG + (255,))
    for i, t in enumerate(tiles):
        o.alpha_composite(t, ((i % cols) * (tw + gap), top + (i // cols) * (th + gap)))
    return o


def _stack(parts, gap=16):
    w = max(p.width for p in parts)
    o = Image.new("RGBA", (w + 24, sum(p.height for p in parts) + gap * (len(parts) + 1)), BG + (255,))
    y = gap
    for p in parts:
        o.alpha_composite(p, (12, y))
        y += p.height + gap
    return o


def _caption(txt, w, h=26):
    return label(Image.new("RGBA", (w, h), BG + (255,)), txt, (2, 6))


def showcase() -> None:
    w, h = 104, 80
    cols = []
    for mode, tag in (("lit", "IN THE LANTERN'S LIGHT"), ("night", "AT NIGHT, OUTSIDE THE LIGHT")):
        row = []
        for sh, name in ((DAY, "BEFORE: DAY"), (BLACK, "REJECTED: JUST BLACK"), (NEW, "NEW: THE CLOCKWORK VALET")):
            a, aa = frame_of(sh, "routine", "front")
            b, ba = frame_of(sh, "routine", "side")
            sp = [(a, (30, 70), aa), (b, (76, 70), ba)]
            row.append(_tile(sp, mode, w, h, 6, f"{name} - {tag}"))
        cols.append(_grid(row, 3))
    poses = [("routine", "front", 0, "IDLE: STIFF AS A POST"), ("routine", "front", 4, "THE TIC: HEAD TICKS ROUND"),
             ("walk", "side", 3, "WALK (D4H): A STIFF TIN STEP"), ("tell", "front", 5, "TELL: TRAYS SNAP UP"),
             ("tell", "side", 5, "TELL (SIDE): TRAY ON FINGERTIPS"), ("lunge", "side", 3, "TRAY LUNGE"),
             ("serve", "side", 3, "RETURN SERVICE"), ("attend", "back", 1, "LURED: KEY TURNS WARM (HIT HERE)"),
             ("attend", "front", 1, "LURED, FROM THE FRONT"), ("stagger", "front", 2, "UNWINDING: KEY BURNS"),
             ("hurt", "front", 0, "HURT"), ("routine", "back", 0, "BACK")]
    tiles = []
    for (a, d, i, t) in poses:
        fr, anc = frame_of(NEW, a, d, i)
        tiles.append(_tile([(fr, (36, 72), anc)], "lit", 72, 80, 4, t))
    for n, t in ((1, "DAMAGE 1: HAT KNOCKED ASKEW, TRAY BITTEN"), (2, "DAMAGE 2: CHEST TORN, THE LIGHT SHOWS"),
                 (3, "DAMAGE 3: HAT GONE, MONOCLE CRACKED, KEY SNAPPED")):
        fr, anc = frame_of(ROOT / f"luxel/art/bosses/clockwork_valet_d{n}.png", "routine", "front", 0)
        tiles.append(_tile([(fr, (36, 72), anc)], "lit", 72, 80, 4, t))
    poses_img = _grid(tiles, 8)
    strips = []
    for mode in ("lit", "night"):
        sp = []
        wk, wa = frame_of(WICK, "idle", "front")
        sp.append((wk, (14, 92), wa))
        x = 46
        for (a, d) in (("routine", "front"), ("routine", "side"), ("routine", "back"), ("attend", "back")):
            fr, anc = frame_of(NEW, a, d)
            sp.append((fr, (x, 92), anc))
            x += 32
        fr, anc = frame_of(ROOT / "luxel/art/bosses/clockwork_valet_d3.png", "routine", "front")
        sp.append((fr, (x, 92), anc)); x += 34
        fr, anc = frame_of(FROG, "routine", "side")
        sp.append((fr, (x + 4, 92), anc)); x += 36
        fr, anc = frame_of(KEEPER, "routine", "side")
        sp.append((fr, (x + 10, 92), anc))
        im = scene(sp, mode, 340, 100, wick_at=(14, 88) if mode == "lit" else (-200, 88), spot=(220, 200))
        strips.append(im)
    s2 = _grid([up(strips[0], 2), up(strips[1], 2)], 1, gap=6)
    s1x = _grid([strips[0], strips[1]], 1, gap=4)
    head = _caption("THE CLOCKWORK VALET (D4E): a wind-up tin servant; his one light is the key in his back. Top: in Wick's "
                    "light. Second: at night (the workshop floor, the game's indoor darkness maths).", 1800)
    out = _stack([head, cols[0], cols[1], _caption("KEY POSES at 4x in the lantern's light (labels say each pose's job)", 1800),
                  poses_img, _caption("TRUE GAME SIZE (1x, then 2x): Wick, the Valet front / side / back / lured / "
                                      "damage 3, the Doorman, the Curfew Keeper. Lit, then at night.", 1800), s1x, s2])
    OUT.mkdir(parents=True, exist_ok=True)
    out.save(OUT / "showcase.png")
    print("[valet] showcase ->", OUT / "showcase.png", out.size)


def gif() -> None:
    """The idle tic into the main tell and the lunge, front then side, in the lantern's light at 4x."""
    j = json.load(open(NEW.with_suffix(".json")))
    frames, durs = [], []
    for d in ("front", "side"):
        for a in ("routine", "tell", "lunge", "recover"):
            dd = j["animations"][a]["dirs"][d]
            for i, ms in enumerate(dd["ms"]):
                fr, anc = frame_of(NEW, a, d, i)
                im = up(scene([(fr, (50, 72), anc)], "lit", 100, 80), 4)
                frames.append(label(im, f"{d.upper()}  {a.upper()}", (6, 4)).convert("P", palette=Image.ADAPTIVE))
                durs.append(int(ms) * (2 if a == "recover" else 1))
    frames[0].save(OUT / "idle_tell.gif", save_all=True, append_images=frames[1:], duration=durs, loop=0)
    print("[valet] gif ->", OUT / "idle_tell.gif", len(frames))


def concepts(out: Path = OUT) -> None:
    """Three directions at final size, idle front + side, flat silhouette then filled, on the workshop floor."""
    import valet_parts as VP
    import valet_body as VB
    from valet_parts import Pose
    cands = []
    for name, knobs, poses in (
            ("A  THE WIND-UP VALET (kept): small head on a clock neck, trays as shields, key over the shoulder",
             {}, [Pose(d="front"), Pose(d="side")]),
            ("B  THE BUTLER PROPER: a big head, no neck (reads as any servant: too close to the lamp staff)",
             {"HEAD_K": 1.45, "NECK": 0.0}, [Pose(d="front"), Pose(d="side")]),
            ("C  THE WAITER: a tray always up on his fingertips (lovely, but his front is open: the trays must guard)",
             {}, [Pose(d="front", trays="up"), Pose(d="side", trays="up")])):
        old = {k: getattr(VB, k) for k in knobs}
        for k, v in knobs.items():
            setattr(VB, k, v)
        frs = [VB.frame(p) for p in poses]
        for k, v in old.items():
            setattr(VB, k, v)
        sils = []
        for fr in frs:
            s = Image.new("RGBA", fr.size, (0, 0, 0, 0))
            s.paste((13, 11, 30, 255), mask=fr.split()[3])
            sils.append(s)
        sp = [(sils[0], (24, 72), (40, 68)), (sils[1], (64, 72), (40, 68)), (frs[0], (112, 72), (40, 68)),
              (frs[1], (152, 72), (40, 68))]
        cands.append(label(up(scene(sp, "lit", 180, 80, wick_at=(90, 90)), 3), name, (6, 4)))
    o = _stack(cands, gap=8)
    out.mkdir(parents=True, exist_ok=True)
    o.save(out / "concepts.png")
    print("[valet] concepts ->", out / "concepts.png")


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    if what in ("concepts", "all"):
        concepts()
    if what in ("showcase", "all"):
        showcase()
    if what in ("gif", "all"):
        gif()
