"""WIDE LOOK round 2, FINALE: the sky art at 2x density (luxel/art_wide/_luxel/finale/sky/art/).

tools/finale/sky_art.py's drawings redrawn at D=2 by the same code paths (same random draws, same shapes in world px),
with what was one world px drawn one art px where it is a line or a light (glints, rims, edges, streaks):
  bell_isle_far_night / _dawn  the far island: graded from Bell Isle's own 2x ground twin (GROUND-OUT) when it exists,
                               its feathered coast dithered per art px, the skyline silhouettes redrawn at 2x;
  clouds                       the six cloud silhouettes, night and dawn rows;
  sea, crown                   the round-1 stinger's sunrise sea and the Keeper's sinking crown (fallback card only).
Footprint: every twin keeps the 1x alpha exactly (each 2x2 block opaque where the 1x pixel is); inside it the colours
are the 2x drawing's (a block the 2x drawing left empty takes its nearest drawn colour).
"""
from __future__ import annotations

import json
import math
import os
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/finale"))
sys.dont_write_bytecode = True
import sky_art as S  # noqa: E402

D = 2
SRC_DIR = ROOT / "luxel/finale/sky/art"
OUT_DIR = ROOT / "luxel/art_wide/_luxel/finale/sky/art"
RGB = S.RGB


def R(b):
    """A 1x inclusive PIL box -> the 2x inclusive box covering the same world px."""
    x0, y0, x1, y1 = b
    return (x0 * D, y0 * D, x1 * D + D - 1, y1 * D + D - 1)


def P(pts):
    return [(x * D + 0.5, y * D + 0.5) for x, y in pts]


def box(d, b, col):
    d.rectangle(R(b), fill=RGB[col])


def oval(d, b, col):
    d.ellipse(R(b), fill=RGB[col])


def poly(d, pts, col):
    d.polygon(P(pts), fill=RGB[col])


def line1(d, x0, y0, x1, y1, col):
    """A one-art-px line (art px coordinates)."""
    d.rectangle((x0, y0, x1, y1), fill=RGB[col])


# ---------------------------------------------------------------- the far island

def island(world):
    wide = ROOT / "luxel/art_wide/islands/1/overworld_ground.png"
    src = Image.open(wide if wide.exists() else ROOT / S.SRC).convert("RGBA")
    small = src.resize((256 * D, 108 * D), Image.Resampling.BOX)
    night = S.grade(small, (0.48, 0.47, 0.64), (0, 0, 10), ["void", "night", "dusk", "plum", "deep", "pine", "teal"])
    dawn = S.grade(small, (1.12, 0.92, 0.8), (24, 14, 7), ["night", "dusk", "plum", "wine", "coral", "apricot", "gold",
                                                          "teal", "jade", "lime", "pine", "stone", "mauve", "rose", "blue", "sky", "deep"])
    mask = small.convert("L").point(lambda v: 255 if v > 50 else 0).filter(ImageFilter.MedianFilter(9))
    mask = mask.filter(ImageFilter.MaxFilter(17)).filter(ImageFilter.GaussianBlur(4))
    mk = np.asarray(mask).astype(np.int32)
    H, W = mk.shape
    yy, xx = np.mgrid[0:H, 0:W]
    edge = np.minimum(np.minimum(xx, yy), np.minimum(W - xx - 1, H - yy - 1))
    cover = np.minimum(mk, edge * 18)
    clear = cover <= ((xx % 2) * 2 + ((xx + yy) % 2)) * 64 + 27
    out = {}
    for img, light in ((night, False), (dawn, True)):
        a = np.asarray(img).copy()
        a[clear] = 0
        pic = Image.new("RGBA", (320 * D, 180 * D))
        pic.paste(Image.fromarray(a), (32 * D, 38 * D))
        d = ImageDraw.Draw(pic)
        shade, mid, edgec = ("plum", "wine", "apricot") if light else ("void", "night", "dusk")
        for it in world["scenery"]:
            x, y = S.project(it["pos"])
            if "tree" in it["prop"] or "willow" in it["prop"]:
                box(d, (x - 1, y - 5, x, y), shade)
                oval(d, (x - 3, y - 8, x + 3, y - 3), shade)
                oval(d, (x - 1, y - 8, x + 3, y - 5), "jade" if light else "pine")
                line1(d, (x + 1) * D, (y - 8) * D, (x + 2) * D + 1, (y - 8) * D, "lime" if light else "teal")  # 1-art-px crown light
        for x, y, w, h in [(154, 60, 4, 9), (166, 60, 4, 11), (160, 59, 6, 16), (131, 122, 4, 5), (186, 122, 4, 5)]:
            box(d, (x - w // 2, y - h, x + w // 2, y), shade)
            box(d, (x, y - h, x + w // 2, y), mid)
            poly(d, [(x - w, y - h), (x, y - h - 6), (x + w, y - h)], shade)
            poly(d, [(x, y - h), (x, y - h - 6), (x + w, y - h)], mid)
            ex = (x + w // 2) * D + 1                                   # the lit edge: one art px
            line1(d, ex, (y - h + 1) * D, ex, (y - 1) * D + 1, edgec)
            box(d, (x - 1, y - h + 2, x, y - h + 4), "gold" if light else "void")
            if light:
                line1(d, (x - 1) * D, (y - h + 2) * D, (x - 1) * D, (y - h + 2) * D, "cream")  # a lit pane's glint
        out["bell_isle_far_" + ("dawn" if light else "night") + ".png"] = pic
    return out


# ---------------------------------------------------------------- clouds

def clouds():
    atlas = Image.new("RGBA", (112 * 3 * D, 36 * 4 * D))
    for day in (0, 1):
        rng = random.Random(912)
        dark, body, rim, glint = ("plum", "wine", "coral", "gold") if day else ("night", "deep", "blue", "sky")
        for i in range(6):
            img = Image.new("RGBA", (112 * D, 36 * D))
            d = ImageDraw.Draw(img)
            width = [64, 84, 104, 42, 54, 60][i]
            for j in range(8):
                x = 56 + int(width * (j - 3.5) * .105)
                r = int(width * (.075 + .11 * math.sin(j / 7 * math.pi)) * rng.uniform(.7, 1.1))
                y = 23 - rng.randrange(1, 6) - int(.21 * r)
                # the 1x bands (glint 1 px, rim 2, body 4, dark below), with the glint one art px
                for dya, color in ((-1, glint), (0, rim), (4, body), (12, dark)):
                    top = (y - r) * D + min(dya, r * D)
                    d.ellipse(((x - r) * D, top, (x + r) * D + 1, (y + r // 2) * D + 1), fill=RGB[color])
            img.paste((0, 0, 0, 0), (0, 27 * D, 112 * D, 36 * D))
            for j in range(14):
                x = rng.randrange(56 - width // 2, 56 + width // 2 - 7)
                y = rng.randrange(23, 31)
                ln = rng.randrange(4, 11)
                box(d, (x, y, x + ln, y + 1), dark if j % 4 else body)
                if j % 4 == 0:
                    line1(d, x * D + 1, y * D, (x + ln) * D - 1, y * D, rim)  # a lit top on the lighter wisps
            atlas.paste(img, (112 * D * (i % 3), 36 * D * (2 * day + i // 3)))
    return {"clouds.png": atlas}


# ---------------------------------------------------------------- the stinger's sea and crown

def sea_crown():
    rng = random.Random(57)
    pic = Image.new("RGBA", (480 * D, 200 * D))
    d = ImageDraw.Draw(pic)
    for top, color in [(0, "dusk"), (27, "plum"), (49, "wine"), (62, "coral"), (78, "apricot"), (86, "gold")]:
        box(d, (0, top, 479, 95), color)
    oval(d, (285, 58, 331, 104), "gold")
    oval(d, (289, 62, 327, 100), "cream")
    for _ in range(28):
        x, y = rng.randrange(480), rng.randrange(40, 89)
        width = rng.randrange(8, 64)
        box(d, (x, y, x + width, y + 1), "wine" if y < 62 else "coral")
        line1(d, (x + 5) * D, (y + 2) * D, (x + width - 2) * D + 1, (y + 2) * D, "apricot" if y < 62 else "gold")
    crest = []
    for x in range(0, 480, 2):
        crest.append(94 - max(0, 1 - abs(x - 152) / 94) * (12 + 7 * math.sin(x * .085) + rng.random() * 4) - max(0, x - 340) * .12)
    for X in range(0, 480 * D):               # the hills' crest, one art px at a time between the 1x samples
        u = X / (2.0 * D)
        i0 = min(len(crest) - 1, int(u))
        i1 = min(len(crest) - 1, i0 + 1)
        y = crest[i0] + (crest[i1] - crest[i0]) * (u - i0)
        d.rectangle((X, round(y * D), X, 96 * D + 1), fill=RGB["plum"])
    for top, color in [(95, "apricot"), (97, "wine"), (102, "plum"), (110, "deep"), (120, "night"), (143, "void")]:
        box(d, (0, top, 479, 199), color)
    for i in range(380):
        y = rng.randrange(96, 173)
        x = rng.randrange(480)
        length = rng.randrange(2, 13)
        if y < 144 and abs(x - 308) < (y - 94) * 0.4 + 18:
            color = "gold" if i % 2 else "apricot"
        else:
            color = "coral" if y < 110 else ("blue" if y < 120 else ("deep" if y < 143 else "night"))
        line1(d, x * D, y * D, (x + length) * D + 1, y * D + (2 if i % 3 == 0 else 0), color)
    crown = Image.new("RGBA", (40 * D, 32 * D))
    d = ImageDraw.Draw(crown)
    poly(d, [(1, 5), (9, 11), (13, 2), (20, 10), (27, 1), (31, 12), (38, 6), (34, 26), (6, 26)], "void")
    poly(d, [(3, 9), (11, 15), (13, 5), (20, 14), (27, 5), (30, 16), (36, 10), (32, 23), (8, 23)], "wine")
    poly(d, [(3, 9), (11, 15), (13, 5), (20, 14), (27, 5), (30, 16), (36, 10), (29, 19), (26, 10), (20, 18), (14, 10), (11, 18)], "apricot")
    for x in (11, 20, 29):
        box(d, (x - 1, 18, x + 1, 20), "gold")
        line1(d, x * D - 2, 18 * D, x * D - 2, 18 * D, "cream")      # a glint on each jewel
    for y, color in [(22, "plum"), (24, "gold"), (26, "night"), (28, "void")]:
        box(d, (5, y, 35, y + 1), color)
    line1(d, 5 * D, 24 * D, 35 * D + 1, 24 * D, "cream")                 # the band's lit edge
    return {"sea.png": pic, "crown.png": crown}


# ---------------------------------------------------------------- the 1x footprint, kept exactly

def keep_footprint(twin: Image.Image, src: Path) -> tuple[Image.Image, int]:
    a1 = np.asarray(Image.open(src).convert("RGBA"))
    want = np.repeat(np.repeat(a1[..., 3] > 0, D, 0), D, 1)
    t = np.asarray(twin.convert("RGBA")).copy()
    have = t[..., 3] > 0
    hole = want & ~have
    filled = int(hole.sum())
    if filled:  # nearest drawn colour (grow the drawing into its own footprint)
        from scipy import ndimage as ndi
        _d, (iy, ix) = ndi.distance_transform_edt(~have, return_indices=True)
        t[hole] = t[iy[hole], ix[hole]]
    t[~want] = 0
    t[want, 3] = 255
    return Image.fromarray(t), filled


def main():
    with open(ROOT / S.MAP) as f:
        world = json.load(f)
    pics = {}
    pics.update(island(world))
    pics.update(clouds())
    pics.update(sea_crown())
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for name, pic in pics.items():
        src = SRC_DIR / name
        pic, filled = keep_footprint(pic, src)
        s1 = Image.open(src).size
        assert pic.size == (s1[0] * D, s1[1] * D), name
        cols = {c[:3] for _n, c in pic.getcolors(1 << 16) if c[3]}
        assert cols <= set(RGB.values()), name
        pic.save(OUT_DIR / name, optimize=True)
        print("finale/sky/art/%-24s %4dx%-4d -> %4dx%-4d  blocks filled from the drawing: %d" % (name, s1[0], s1[1], pic.width, pic.height, filled))


if __name__ == "__main__":
    main()
