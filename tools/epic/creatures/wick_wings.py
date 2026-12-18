"""Wick's wings in the air, redrawn so they really beat (Marwan, 2026-12-18: "his wings should flap while he is in the air").

What read wrong: wick_chain.py's `fly` swung its small wings down BEHIND his body (they only fill air), so on the
downstroke they vanished and the beat read as two still poses; `glide` and `descend` barely moved. Now each wing is a
moth forewing (mauve, rose leading edge, one rose spot, dusk trailing edge) over a plum hind lobe (wine edge), hinged
at the shoulder and swung through a real stroke angle, so the wing always reaches past his silhouette:
  fly (6)      a full beat: wings high in a V over his shoulders, a fast downstroke to below his elbows, back up;
               his body is pushed up a pixel on the downstroke, feet trail the stroke
  glide (4)    hovering in place: a slower, shallower beat (the sky fight's "still" pose; the round 1 `float` row no
               longer plays in the air: luxel/finale/fists/fists.gd sky_anim)
  descend (4)  drifting down holding Pip: a slow, soft beat
Same rows, frame counts and anchor as before (wick_chain.py's anims() builds the same frames from here).
Marwan (same day): the round pads on his back ARE his wings, so no second pair: in the air the forewings carry the
pads' own look (wine, coral rim, rose-ringed dark eye) and in the back view the pads leave his back while open.
On the ground (Marwan: "wick should be more animated"): his lower body is the folded wings, so it flares out a pixel
  walk, empty_walk   at the top of each hop (frames 2-3)
  idle               once per ~2 s loop (frame 10, a shiver)
  empty_idle         4 -> 8 frames: breathing twice, then the shiver (frame 6)
Each row is flared once (a `wings` marker in the json), so re-running changes nothing.
ORDER: run LAST, after wick_side.py (which rebuilds the empty_* rows). Then tools/hd_art/wide_cast_wick.py.
20-colour Last Light palette only (Wick's plum family).

Run from the repo root:  uv run --no-project --with pillow python tools/epic/creatures/wick_wings.py
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

from PIL import Image

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import wick_chain as C  # noqa: E402

FW, FH = C.FW, C.FH
ROOT = Path(__file__).resolve().parents[3]
PNG = ROOT / "luxel/art/wick/wick.png"
JSON = ROOT / "luxel/art/wick/wick.json"

# (stroke angle in degrees: negative = wing raised, body bob: + = lifted) per frame, and the frame times
FLY = ([-50, -22, 12, 38, 22, -24], [1, 0, 0, -1, -1, 0], [75.0, 45.0, 45.0, 70.0, 55.0, 55.0])
GLIDE = ([-34, -10, 18, -6], [0, 0, -1, 0], [140.0, 110.0, 140.0, 110.0])
DESCEND = ([-30, -8, 16, -8], [0, 0, -1, 0], [180.0, 150.0, 180.0, 150.0])


def _wing(add: dict, root: tuple, ang: float, length: float, width: float, dd: int, hind: bool) -> None:
    """One wing rasterised into `add`: leading edge along the stroke angle, the trailing edge swelling to a round tip."""
    a = math.radians(ang)
    ex, ey = dd * math.cos(a), math.sin(a)
    nx, ny = -dd * ey, dd * ex  # toward the trailing edge (down / back)
    rx, ry = root
    r = int(length + width + 2)
    for y in range(int(ry) - r, int(ry) + r + 1):
        for x in range(int(rx) - r, int(rx) + r + 1):
            px, py = x + 0.5 - rx, y + 0.5 - ry
            u = px * ex + py * ey
            v = px * nx + py * ny
            if u < 0.0 or u > length:
                continue
            f = u / length
            w = width * math.pow(max(f, 0.08), 0.55) * math.sqrt(max(0.0, 1.0 - math.pow(f, 5.0)))
            if v < -0.5 or v > w:
                continue
            if hind:  # the hind lobe: the pad's plum fold, a wine edge
                c = "wine" if v < 0.7 else ("dusk" if v > w - 1.0 else "plum")
            else:  # the forewing is the back pad opened out: wine, a coral rim, the rose-ringed eye near the tip
                c = "coral" if v < 0.7 else ("dusk" if v > w - 1.0 else "wine")
                fc = 0.64
                wc = width * math.pow(fc, 0.55) * math.sqrt(1.0 - math.pow(fc, 5.0))
                dist = math.hypot(u - fc * length, v - wc * 0.5)
                if width >= 4.0 and 0.7 < v < w - 1.0:
                    if dist < 1.0:
                        c = "night"
                    elif dist < 2.2:
                        c = "rose"
            add[(x, y)] = c


def wings(im: Image.Image, ang: float, side: bool, origin: tuple, size: float = 1.0) -> Image.Image:
    """Both wings behind him (they only fill air: Wick is always in front). From the side the far wing is small."""
    add: dict = {}
    ox, oy = origin
    for dd in ((-1, 1) if not side else (1, -1)):
        far = 0.55 if (side and dd > 0) else 1.0
        L = 13.0 * size * far
        root = (ox + dd * (3 if side else 5), oy)
        _wing(add, (root[0], root[1] + 2), ang + 24.0, L * 0.66, 4.2 * size * far, dd, hind=True)
        fore: dict = {}
        _wing(fore, root, ang, L, 5.2 * size * far, dd, hind=False)
        add.update(fore)
        for k in range(2):  # the root strut into his back
            add[(ox + dd * (1 + k), oy)] = "plum"
    return C.put(im, add, behind=True)


def frames(b: Image.Image, d: str, keys: tuple, cupped: bool = False, size: float = 1.0) -> list:
    angs, bobs, _ = keys
    out = []
    side = d == "side"
    for i, (ang, bob) in enumerate(zip(angs, bobs)):
        body = C.hop(b, bob) if bob > 0 else (C.shifted(b, 0, -bob) if bob < 0 else b.copy())
        body = C.cup(body, d) if cupped else C.lantern_hand(body, d)
        trail = 1 if ang < 0 else 0  # feet swing back up on the upstroke
        for j, hp in enumerate(((18, 35), (24, 35))):
            body = C.limb(body, (hp[0], hp[1] - bob), (hp[0] - 1 + j - (trail if side else 0), 37 - trail - (j + i) % 2 * (1 - trail) - bob))
        org = (22 if d != "side" else 19, 25 - bob)
        out.append(C.clip(wings(body, ang, side, org, size)))
    return out


PAD_INK = {C.PAL[k] for k in ("coral", "rose", "ice", "night", "apricot", "sky")}


def pads_open(b: Image.Image) -> Image.Image:
    """Back view: the two folded wing pads (rose-ringed eyes on his lower back) are the wings now open, so their
    pattern goes: inner pad pixels become the plain wine of his back; the coral rim on his outline stays."""
    out = b.copy()
    for y in range(26, 35):
        for x in range(14, 31):
            p = b.getpixel((x, y))
            if p[3] and p[:3] in PAD_INK and all(b.getpixel((x + dx, y + dy))[3] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out.putpixel((x, y), C.rgba("wine"))
    return out


def rows(b: Image.Image, d: str) -> dict:
    if d == "back":
        b = pads_open(b)
    return {
        "fly": (frames(b, d, FLY), FLY[2], True),
        "glide": (frames(b, d, GLIDE, size=0.95), GLIDE[2], True),
        "descend": (frames(b, d, DESCEND, cupped=True, size=0.85), DESCEND[2], True),
    }


REST = {  # anim: frames whose folded wings flare out a pixel (the top of a hop; a shiver at rest)
    "walk": (2, 3),
    "empty_walk": (2, 3),
    "idle": (10,),
    "empty_idle": (6,),
}


def flare(im: Image.Image, d: str, top: int) -> Image.Image:
    """His lower body IS his folded wings: below the collar (top + 17) the left half moves out a pixel and the right
    half too (from the side only the back edge), the middle column kept, so the cloak of wings flicks open."""
    out = im.copy()
    for y in range(top + 17, FH):
        line = [im.getpixel((x, y)) for x in range(FW)]
        for x in range(FW):
            out.putpixel((x, y), (0, 0, 0, 0))
        for x in range(FW):
            if not line[x][3]:
                continue
            nx = x - 1 if x < 22 else (x + 1 if (x > 22 and d != "side") else x)
            out.putpixel((nx, y), line[x])
        if d != "side" and line[22][3]:
            out.putpixel((22, y), line[22])
        for x in (21, 23):  # close the seam the move opened
            if line[x][3] and not out.getpixel((x, y))[3]:
                out.putpixel((x, y), line[x])
    return out


def rest_pass(sheet: Image.Image, anims: dict) -> None:
    """Ground flicks, once (a `wings` marker in the json; wick_side.py rebuilds empty_* without it). empty_idle grows
    from 4 to 8 frames: breathing twice, then the shiver."""
    for name, keys in REST.items():
        for d in C.DIRS:
            e = anims[name]["dirs"][d]
            if e.get("wings"):
                continue
            row = e["row"]
            cells = [sheet.crop((i * FW, row * FH, i * FW + FW, row * FH + FH)) for i in range(e["frames"])]
            if name == "empty_idle":
                cells = cells[:4] + [c.copy() for c in cells[:4]]
                e["frames"] = 8
                e["ms"] = [220.0, 220.0, 220.0, 220.0, 220.0, 240.0, 110.0, 200.0]
                e["rects"] = [[i * FW, row * FH, FW, FH] for i in range(8)]
                if "emit" in e:
                    e["emit"] = (e["emit"] * 2)[:8]
            for i in keys:
                cells[i] = C.clip(flare(cells[i], d, cells[i].getbbox()[1]))
            for i, c in enumerate(cells):
                sheet.paste(Image.new("RGBA", (FW, FH), (0, 0, 0, 0)), (i * FW, row * FH))
                sheet.paste(c, (i * FW, row * FH))
            e["wings"] = True


def main() -> None:
    meta = json.loads(JSON.read_text())
    anims = meta["animations"]
    sheet = Image.open(PNG).convert("RGBA")
    old = sheet.crop((0, 0, sheet.width, C.KEEP_ROWS * FH))
    for d in C.DIRS:
        made = rows(C.base_of(old, d), d)
        for name, (frs, ms, _loop) in made.items():
            e = anims[name]["dirs"][d]
            assert len(frs) == e["frames"], (name, d)
            row = e["row"]
            for i, fr in enumerate(frs):
                bb = fr.getbbox()
                assert bb and bb[0] > 0 and bb[1] > 0 and bb[2] < FW and bb[3] < FH, (name, d, i, bb)
                sheet.paste(Image.new("RGBA", (FW, FH), (0, 0, 0, 0)), (i * FW, row * FH))
                sheet.paste(fr, (i * FW, row * FH))
            e["ms"] = list(ms)
    rest_pass(sheet, anims)
    allowed = {tuple(bytes.fromhex(v[1:])) for v in meta["palette"].values()}
    for name in ("fly", "glide", "descend", *REST.keys()):
        for d in C.DIRS:
            for r in anims[name]["dirs"][d]["rects"]:
                for y in range(r[1], r[1] + FH):
                    for x in range(r[0], r[0] + FW):
                        p = sheet.getpixel((x, y))
                        assert p[3] in (0, 255) and (p[3] == 0 or p[:3] in allowed), (name, d, x, y, p)
    sheet.save(PNG)
    JSON.write_text(json.dumps(meta, indent=1) + "\n")
    print("wick_wings: fly / glide / descend redrawn in place")


if __name__ == "__main__":
    main()
