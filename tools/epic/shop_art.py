"""D4H SHOP: the demo shop's sprites (docs/fullgame/compete/work/D4H_SHOP.md).

Writes luxel/art/ui/shop_kit.png and shop_kit.json: the five cards' item art (lit and dim), the picture wells
behind them (warm = you can buy it, cold = not yet, owned), the shard gem in two sizes and the OWNED check.
Last Light palette only (docs/ART_STYLE.md), lit-side outline from core.outline, glows as ordered dither.
The item pictures are big brothers of the HUD kit pictograms (luxel/art/ui/hud_kit_icons.png): the bolt, the
dash chevrons and the lantern read the same in the moves tray and on the cards.

Run from the repo root:
  uv run --no-project --with pillow python tools/epic/shop_art.py [--preview <png>]
"""
from __future__ import annotations

import json
import math
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "docs", "art_concepts", "lastlight"))
import core  # noqa: E402  (PAL, RGBA, outline, dither)

OUT_PNG = os.path.join(ROOT, "luxel", "art", "ui", "shop_kit.png")
OUT_JSON = os.path.join(ROOT, "luxel", "art", "ui", "shop_kit.json")
ART = 18  # item art drawn on 18x18, 20x20 with the outline
WELL = 26


class Cv:
    """A tiny palette canvas: (x, y) -> colour name."""

    def __init__(self, w: int, h: int) -> None:
        self.w, self.h, self.px = w, h, {}

    def put(self, x: float, y: float, c: str) -> None:
        xi, yi = int(round(x)), int(round(y))
        if 0 <= xi < self.w and 0 <= yi < self.h:
            self.px[(xi, yi)] = c

    def get(self, x: int, y: int) -> str | None:
        return self.px.get((x, y))

    def image(self) -> Image.Image:
        im = Image.new("RGBA", (self.w, self.h), (0, 0, 0, 0))
        p = im.load()
        for (x, y), c in self.px.items():
            p[x, y] = core.RGBA[c]
        return im


def disc(cv: Cv, cx: float, cy: float, rings: list[tuple[float, str]]) -> None:
    """Concentric filled disc: rings = [(radius, colour)] from the outside in."""
    for y in range(cv.h):
        for x in range(cv.w):
            d = math.hypot(x + 0.5 - cx, y + 0.5 - cy)
            for r, c in rings:
                if d <= r:
                    col = c
            if d <= rings[0][0]:
                cv.put(x, y, col)


def seg_dist(px: float, py: float, ax: float, ay: float, bx: float, by: float) -> tuple[float, float]:
    """Distance from p to segment ab and the position t (0 at a, 1 at b) of the nearest point."""
    dx, dy = bx - ax, by - ay
    t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
    return math.hypot(px - (ax + t * dx), py - (ay + t * dy)), t


def streak(cv: Cv, ax: float, ay: float, bx: float, by: float, w0: float, w1: float, ramp: list[str]) -> None:
    """A tapered light streak from a (tail, width w0) to b (head, width w1). `ramp` runs outside -> core."""
    for y in range(cv.h):
        for x in range(cv.w):
            d, t = seg_dist(x + 0.5, y + 0.5, ax, ay, bx, by)
            half = (w0 + (w1 - w0) * t) * 0.5
            if d > half:
                continue
            k = 1.0 - d / max(0.01, half)  # 0 at the edge, 1 on the core line
            k = min(0.999, k * (0.55 + 0.45 * t) + 0.25 * t)  # brighter toward the head
            cv.put(x, y, ramp[int(k * len(ramp))])


def star(cv: Cv, cx: int, cy: int, arm: int, c_tip: str, c_in: str) -> None:
    for i in range(1, arm + 1):
        c = c_in if i < arm else c_tip
        for dx, dy in ((i, 0), (-i, 0), (0, i), (0, -i)):
            if cv.get(cx + dx, cy + dy) is None:
                cv.put(cx + dx, cy + dy, c)


# ---------------------------------------------------------------- the five pictures

def art_power() -> Cv:
    """POWER: one heavy bolt, the HUD bolt grown up: a thick tapered tail and a four-point star head, a flare ring."""
    cv = Cv(ART, ART)
    streak(cv, 0.5, 17.0, 10.0, 7.5, 1.4, 6.6, ["wine", "coral", "apricot", "gold", "cream"])
    disc(cv, 11.0, 7.0, [(3.6, "apricot"), (2.6, "gold"), (1.5, "cream")])
    for i in range(1, 7):  # the star's four arms, long along the flight line's cross
        c = "cream" if i < 3 else ("gold" if i < 5 else "apricot")
        for dx, dy in ((i, 0), (-i, 0), (0, i), (0, -i)):
            x, y = 11 + dx, 7 + dy
            if 0 <= x < ART and 0 <= y < ART and cv.get(x, y) in (None, "apricot", "coral", "wine"):
                cv.put(x, y, c)
    for x, y in ((14, 4), (8, 4), (14, 10)):  # short diagonal glints
        cv.put(x, y, "gold")
    return cv


def art_rapid() -> Cv:
    """RAPID: a volley of three bolts with speed ticks."""
    cv = Cv(ART, ART)
    for hx, hy in ((15.0, 3.5), (12.0, 9.0), (15.0, 14.5)):
        streak(cv, hx - 9.0, hy, hx - 1.0, hy, 0.8, 3.4, ["coral", "apricot", "gold"])
        disc(cv, hx, hy, [(2.3, "apricot"), (1.6, "gold"), (0.9, "cream")])
    for x0, y in ((0, 3), (1, 15), (0, 9)):
        cv.put(x0, y, "sky")
        cv.put(x0 + 1, y, "ice")
    return cv


def art_heart() -> Cv:
    """HEART: the HUD heart, big: coral with a rose lobe light and a wine shade, gold plus at the shoulder."""
    cv = Cv(ART, ART)
    for y in range(ART):
        for x in range(ART):
            u = (x + 0.5 - 8.0) / 7.6
            v = (8.6 - (y + 0.5)) / 7.4
            if (u * u + v * v - 1.0) ** 3 - u * u * v ** 3 <= 0.0:
                c = "coral"
                if (x - 4.0) ** 2 + (y - 4.5) ** 2 < 5.5:
                    c = "rose"
                elif x + y > 21 or (x > 13 and y > 7):
                    c = "wine"
                cv.put(x, y, c)
    for x, y in ((3, 3), (4, 3), (3, 4)):
        cv.put(x, y, "cream")
    for x, y in ((14, 0), (13, 1), (14, 1), (15, 1), (14, 2)):
        cv.put(x + 2, y, "gold")
    cv.put(16, 1, "cream")
    return cv


def art_dash() -> Cv:
    """DASH: the HUD dash chevrons, big, with the streak Wick leaves."""
    cv = Cv(ART, ART)
    for ox, ramp in ((5, ("plum", "wine", "coral")), (10, ("coral", "apricot", "gold"))):
        for y in range(3, 16):
            dy = abs(y - 9.0)
            x_mid = ox + (6.0 - dy) * 0.95
            for k, c in enumerate(ramp):
                cv.put(x_mid - 1 + k, y, c)
        cv.put(ox + 6.7, 9, "cream" if ox == 10 else "apricot")
    for y, x0, x1, c in ((6, 0, 4, "sky"), (9, 0, 5, "ice"), (12, 1, 4, "sky")):
        for x in range(x0, x1):
            cv.put(x, y, c)
    return cv


def art_throw() -> Cv:
    """THROW: the lantern in flight (the HUD throw lantern) on its arc, about to hit."""
    cv = Cv(ART, ART)
    # the arc it was thrown on, dotted gold
    for i, (x, y) in enumerate(((0, 15), (1, 12), (2, 10), (4, 8))):
        cv.put(x, y, "gold" if i % 2 else "apricot")
    # handle ring and cap
    for x, y in ((10, 0), (11, 0), (9, 1), (12, 1), (9, 2), (12, 2)):
        cv.put(x, y, "apricot")
    for x in range(8, 14):
        cv.put(x, 3, "plum")
    for x in range(7, 15):
        cv.put(x, 4, "apricot")
    # body: brass frame, glowing glass
    for y in range(5, 13):
        cv.put(7, y, "apricot")
        cv.put(14, y, "wine")
        for x in range(8, 14):
            cv.put(x, y, "gold")
    for y in range(6, 12):
        for x in range(9, 13):
            cv.put(x, y, "cream")
    for y in range(5, 13):
        cv.put(10, y, "apricot") if y in (5, 12) else None
    cv.put(9, 6, "gold"); cv.put(12, 11, "gold")
    for x in range(7, 15):
        cv.put(x, 13, "plum")
    for x in range(8, 14):
        cv.put(x, 14, "wine")
    # glints and the hit sparks ahead of it
    for x, y, c in ((16, 6, "cream"), (17, 8, "gold"), (16, 10, "apricot"), (15, 2, "gold"), (5, 5, "gold")):
        cv.put(x, y, c)
    return cv


ITEMS = {
    "bolt_damage": art_power,
    "bolt_rate": art_rapid,
    "heart": art_heart,
    "dash_cooldown": art_dash,
    "throw_damage": art_throw,
}

# Dim (owned): the same picture in the HUD kit's dim row colours.
DIM = {
    "cream": "stone", "gold": "mauve", "apricot": "mauve", "ice": "stone", "sky": "mauve", "rose": "mauve",
    "lime": "mauve", "coral": "plum", "wine": "dusk", "plum": "dusk", "blue": "dusk", "jade": "dusk",
    "teal": "dusk", "stone": "mauve", "mauve": "dusk", "dusk": "night", "deep": "night", "pine": "night",
}


def dimmed(im: Image.Image) -> Image.Image:
    out = im.copy()
    p = out.load()
    for y in range(out.height):
        for x in range(out.width):
            if p[x, y][3]:
                n = core.NAME[p[x, y][:3]]
                p[x, y] = core.RGBA[DIM.get(n, n)]
    return out


# ---------------------------------------------------------------- wells, gem, check

def well(kind: str) -> Image.Image:
    """The recessed picture well: a dark pit with an ordered-dither glow behind the picture.
    warm = affordable (the lantern's light), cold = not yet (no light), owned = a calm pine glow."""
    ramps = {
        "warm": ["void", "night", "plum", "wine", "coral"],
        "cold": ["void", "night", "night", "dusk"],
        "owned": ["void", "night", "pine", "teal"],
    }[kind]
    cv = Cv(WELL, WELL)
    c = (WELL - 1) / 2.0
    for y in range(WELL):
        for x in range(WELL):
            d = math.hypot(x - c, y - c) / (WELL * (0.72 if kind == "warm" else 0.62))
            lvl = max(0.0, 1.0 - d) * (len(ramps) - 1)
            i = int(lvl)
            frac = lvl - i
            if i + 1 < len(ramps) and core.dither(x, y, frac):
                i += 1
            cv.put(x, y, ramps[min(i, len(ramps) - 1)])
    # the rim of the pit: a shadowed top-left lip, a lit bottom-right lip (it is sunk into the card)
    for i in range(WELL):
        cv.put(i, 0, "void"); cv.put(0, i, "void")
        cv.put(i, 1, "night") if i > 0 else None
        cv.put(1, i, "night") if i > 0 else None
        cv.put(i, WELL - 1, "mauve" if kind == "warm" else "dusk")
        cv.put(WELL - 1, i, "mauve" if kind == "warm" else "dusk")
    return cv.image()


GEM_BIG = """
...e...
..ege..
.egagg.
eggaagc
.gaacc.
..acw..
...w...
"""

GEM_SMALL = """
..e..
.ega.
egaac
.acw.
..w..
"""

CHECK = """
.......l
......ll
l....ll.
ll..ll..
.llll...
..ll....
"""


def gem(text: str) -> Image.Image:
    return core.outline(core.sprite(text))


# ---------------------------------------------------------------- sheet

def build() -> tuple[Image.Image, dict]:
    parts: list[tuple[str, Image.Image]] = []
    for name, fn in ITEMS.items():
        art = core.outline(fn().image())
        parts.append((name, art))
        parts.append((name + "_dim", dimmed(art)))
    for k in ("warm", "cold", "owned"):
        parts.append(("well_" + k, well(k)))
    parts.append(("gem", gem(GEM_BIG)))
    parts.append(("gem_dim", dimmed(gem(GEM_BIG))))
    parts.append(("gem_small", gem(GEM_SMALL)))
    parts.append(("check", core.outline(core.sprite(CHECK))))
    w = sum(im.width for _, im in parts) + len(parts)
    h = max(im.height for _, im in parts)
    sheet = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    regions = {}
    x = 0
    for name, im in parts:
        sheet.alpha_composite(im, (x, 0))
        regions[name] = [x, 0, im.width, im.height]
        x += im.width + 1
    return sheet, {"sheet": "shop_kit.png", "generator": "tools/epic/shop_art.py", "regions": regions}


def check_palette(im: Image.Image) -> None:
    ok = set(core.RGB.values())
    p = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = p[x, y]
            assert a in (0, 255), f"semi-transparent pixel at {x},{y}"
            assert a == 0 or (r, g, b) in ok, f"off-palette pixel at {x},{y}: {(r, g, b)}"


def main() -> None:
    sheet, meta = build()
    check_palette(sheet)
    sheet.save(OUT_PNG)
    with open(OUT_JSON, "w") as f:
        json.dump(meta, f, indent=1)
    print("shop_kit.png %dx%d, %d regions" % (sheet.width, sheet.height, len(meta["regions"])))
    if "--preview" in sys.argv:
        path = sys.argv[sys.argv.index("--preview") + 1]
        bg = Image.new("RGBA", sheet.size, core.RGBA["night"])
        bg.alpha_composite(sheet)
        bg.resize((sheet.width * 8, sheet.height * 8), Image.NEAREST).save(path)


if __name__ == "__main__":
    main()
