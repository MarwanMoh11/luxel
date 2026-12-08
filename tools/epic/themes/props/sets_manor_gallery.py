"""Hall of Shifting Eyes kit (sheet `manor_gallery`, room 1:manor_r7): rolling library bookcases, the gallery balustrade
and the great chandelier that hangs in the atrium.

Night interior, Last Light palette. Light from the upper left: lit edges top/left, `night` shadow side right/bottom.
The bookcases are drawn by phys_mover_wall (`look: "bookcase"`); their crown has an empty jewel socket at (16, 3) that
the toy fills with the colour of the portrait that moves it. The chandelier's ring ends (24 px either side of its centre)
are where the two hanging lantern hooks sit.
Run (writes luxel/art/props/manor_gallery.{png,json}; a 4x preview goes to argv[1] if given):
  uv run --no-project --with pillow --with numpy python -m tools.epic.themes.props.sets_manor_gallery [preview_dir]
"""
from __future__ import annotations

import random
import sys
from pathlib import Path

from PIL import Image

from .draw_kit import PCanvas, PropDef, pack_atlas, static_prop

SPINES = ["wine", "deep", "teal", "plum", "blue", "mauve", "pine", "wine", "deep"]


def _books(c: PCanvas, x0: int, x1: int, base_y: int, height: int, rng: random.Random) -> None:
    """One shelf of books standing on base_y (exclusive), filling x0..x1 with spines, a lean and a gap."""
    x = x0
    lean_done = False
    while x <= x1:
        w = rng.choice([2, 2, 2, 3])
        if x + w - 1 > x1:
            w = x1 - x + 1
        if w <= 0:
            break
        if rng.random() < 0.08 and x > x0 + 3 and x < x1 - 4:
            x += 2                     # a gap where a book was taken out
            continue
        h = height - rng.choice([0, 0, 1, 1, 2, 3])
        col = rng.choice(SPINES)
        top = base_y - h
        if not lean_done and x > x1 - 7 and rng.random() < 0.5 and h >= height - 1:
            # last book leans on its neighbour: a 2-step diagonal
            for i in range(h):
                xx = x + (1 if i < h // 2 else 0)
                c.hline(xx, xx + w - 1, base_y - 1 - i, col)
            lean_done = True
            x += w + 1
            continue
        c.rect(x, top, w, h, col)
        c.vline(x, top, base_y - 1, "night" if col in ("deep", "pine", "plum") else "dusk")  # spine shadow edge
        if w >= 2:
            c.vline(x + w - 1, top + 1, base_y - 2, {"wine": "coral", "deep": "blue", "teal": "jade", "plum": "mauve",
                                                    "blue": "sky", "mauve": "stone", "pine": "teal"}[col])
        if rng.random() < 0.45:        # gilt title band
            c.hline(x, x + w - 1, top + 2, "gold" if rng.random() < 0.6 else "apricot")
        if rng.random() < 0.25 and h > 5:
            c.hline(x, x + w - 1, base_y - 2, "apricot")
        x += w


def bookcase(seed: int) -> Image.Image:
    """Front-facing rolling library bookcase, 32 px wide, three shelves, gilt crown with an eye-jewel socket."""
    rng = random.Random(seed)
    c = PCanvas(32, 44)
    # top face (we look slightly down on it): dark wood plane
    c.rect(1, 0, 30, 4, "plum")
    c.hline(1, 30, 0, "wine")
    c.hline(2, 29, 3, "dusk")
    # carved crown molding
    c.rect(0, 4, 32, 4, "wine")
    c.hline(0, 31, 4, "apricot")
    c.hline(1, 30, 5, "gold")
    c.hline(0, 31, 7, "plum")
    for xx in range(2, 30, 4):
        c.set(xx, 6, "apricot")
    # jewel socket (filled by the toy): a dark rosette in the crown centre
    c.rect(13, 1, 6, 6, "night")
    c.rect(14, 2, 4, 4, "void")
    c.set(13, 1, "apricot"); c.set(18, 1, "apricot")
    # carcass sides
    c.rect(0, 8, 3, 33, "plum")
    c.vline(0, 8, 40, "wine")
    c.vline(2, 8, 40, "dusk")
    c.rect(29, 8, 3, 33, "dusk")
    c.vline(29, 8, 40, "plum")
    c.vline(31, 8, 40, "night")
    # back panel
    c.rect(3, 8, 26, 33, "void")
    # shelves: three bays of books
    bays = [(9, 18), (19, 28), (29, 38)]
    for (top, bottom) in bays:
        c.rect(3, top, 26, bottom - top, "night")
        _books(c, 4, 27, bottom, bottom - top - 1, rng)
        # shelf board with a lit front lip
        c.hline(3, 28, bottom, "wine")
        c.hline(3, 28, bottom + 1 if bottom + 1 < 39 else bottom, "plum")
        c.hline(3, 10, bottom, "coral")
    # plinth + brass castors (it rolls)
    c.rect(0, 39, 32, 3, "wine")
    c.hline(0, 31, 39, "apricot")
    c.hline(0, 31, 41, "plum")
    for cx in (4, 27):
        c.rect(cx - 1, 42, 3, 2, "night")
        c.set(cx, 42, "gold")
        c.set(cx - 1, 42, "apricot")
    return c.finalize(34, 46, do_rim=False)


def balustrade(kind: str) -> Image.Image:
    """Gallery parapet segment, 16 px: stone balusters under a wine handrail with a gilt cap."""
    c = PCanvas(16, 16)
    # plinth curb
    c.rect(0, 12, 16, 4, "dusk")
    c.hline(0, 15, 12, "mauve")
    c.hline(0, 15, 15, "night")
    if kind == "mid":
        for bx in (1, 6, 11):
            c.rect(bx, 5, 3, 7, "mauve")
            c.vline(bx, 5, 11, "stone")
            c.vline(bx + 2, 5, 11, "dusk")
            c.set(bx + 1, 8, "dusk")        # waist of the turned baluster
            c.set(bx, 8, "mauve")
        c.rect(0, 2, 16, 3, "wine")
        c.hline(0, 15, 2, "gold")
        c.hline(0, 15, 4, "plum")
    else:
        # newel post with a gilt finial; `left` stands at the west end of a run, `right` at the east end
        px = 3 if kind == "left" else 7
        for bx in ((11,) if kind == "left" else (1,)):
            c.rect(bx, 5, 3, 7, "mauve")
            c.vline(bx, 5, 11, "stone")
            c.vline(bx + 2, 5, 11, "dusk")
        rx0, rx1 = (px + 6, 15) if kind == "left" else (0, px - 1)
        c.rect(rx0, 2, rx1 - rx0 + 1, 3, "wine")
        c.hline(rx0, rx1, 2, "gold")
        c.hline(rx0, rx1, 4, "plum")
        c.rect(px, 1, 6, 11, "mauve")
        c.vline(px, 1, 11, "stone")
        c.vline(px + 5, 1, 11, "dusk")
        c.hline(px, px + 5, 1, "stone")
        c.rect(px + 1, 0, 4, 1, "apricot")
        c.set(px + 2, 0, "gold")
    return c.finalize(18, 18, do_rim=False)


def great_chandelier(f: int = 0) -> Image.Image:
    """Great unlit chandelier seen from the gallery: an iron ring (rx 24, ry 7) with candle cups, crystal drops and chains
    rising to a hub. Ring centre = sprite (29, 45) after the outline pad; the ring's west/east ends sit 24 px either side
    and carry the two lantern hooks."""
    W, H = 56, 56
    c = PCanvas(W, H)
    cx, cy = 28, 44
    # long chain rising out of view (dithered so it fades into the dark)
    for y in range(0, 22):
        if y % 2 == 0:
            c.set(cx, y, "dusk" if y < 9 else "plum")
        else:
            c.set(cx, y, "night")
    # hub crown
    c.rect(cx - 3, 22, 7, 5, "night")
    c.rect(cx - 2, 22, 5, 4, "apricot")
    c.hline(cx - 2, cx + 2, 22, "gold")
    c.set(cx, 21, "gold")
    c.set(cx, 27, "apricot")
    # three chains hub -> ring
    for (ex, ey) in ((cx - 20, cy - 3), (cx + 20, cy - 3), (cx, cy - 7)):
        steps = 14
        for i in range(1, steps):
            t = i / steps
            x = round(cx + (ex - cx) * t)
            y = round(27 + (ey - 27) * t)
            c.set(x, y, "dusk" if i % 2 else "mauve")
    # back half of the ring (behind the candles): night iron
    import math
    rx, ry = 24, 7
    for a in range(0, 360, 2):
        r = math.radians(a)
        x = round(cx + math.cos(r) * rx)
        y = round(cy + math.sin(r) * ry)
        if math.sin(r) < 0:
            c.set(x, y, "night")
            c.set(x, y - 1, "dusk")
    # candle cups on the ring (6), unlit: cream wax, dark wick
    for a in (200, 240, 300, 340, 20, 160):
        r = math.radians(a)
        x = round(cx + math.cos(r) * rx)
        y = round(cy + math.sin(r) * ry)
        c.rect(x - 1, y - 1, 3, 2, "apricot")
        c.set(x - 1, y - 1, "gold")
        c.rect(x, y - 5, 1, 4, "cream")
        c.set(x, y - 6, "night")
    # front half of the ring: lit brass edge
    for a in range(0, 360, 2):
        r = math.radians(a)
        x = round(cx + math.cos(r) * rx)
        y = round(cy + math.sin(r) * ry)
        if math.sin(r) >= 0:
            c.set(x, y, "apricot" if math.cos(r) < 0.2 else "plum")
            c.set(x, y + 1, "night")
    # crystal drops under the front of the ring
    for a in (40, 70, 90, 110, 140):
        r = math.radians(a)
        x = round(cx + math.cos(r) * rx)
        y = round(cy + math.sin(r) * ry) + 2
        c.set(x, y, "ice")
        c.set(x, y + 1, "sky")
        c.set(x, y + 2, "blue" if a != 90 else "ice")
        if f > 0 and (40, 70, 90, 110, 140)[(f - 1) % 5] == a:
            c.set(x, y, "cream")                           # motion pass (M5): a glint runs along the drops
            c.set(x, y + 1, "ice")
    # ring-end hook mounts (the lantern hooks hang from these)
    # brass bracket rings, bright enough to read in the unlit atrium at 1x (compete WP5b: r7's hooks were lost in the
    # dark ring); a cream glint marks each as the place a lantern hangs
    for x in (cx - rx, cx + rx):
        c.rect(x - 3, cy - 4, 7, 6, "night")
        c.rect(x - 2, cy - 3, 5, 4, "gold")
        c.rect(x - 1, cy - 2, 3, 2, "night")
        c.hline(x - 2, x + 2, cy - 3, "apricot")
        c.set(x, cy - 4, "cream")
        c.set(x - 2, cy, "apricot")
        c.set(x + 2, cy, "apricot")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=0)


def build_gallery() -> list[tuple[str, str, list[PropDef]]]:
    props: list[PropDef] = [
        static_prop("bookcase_a", bookcase(7), anchor=(17, 44), role="landmark", placement="rolling shelf (mover_wall look)"),
        static_prop("bookcase_b", bookcase(19), anchor=(17, 44), role="landmark", placement="rolling shelf (mover_wall look)"),
        static_prop("bookcase_c", bookcase(31), anchor=(17, 44), role="landmark", placement="rolling shelf (mover_wall look)"),
        static_prop("balustrade_mid", balustrade("mid"), anchor=(9, 16), placement="gallery edge over the atrium"),
        static_prop("balustrade_left", balustrade("left"), anchor=(9, 16), placement="west end of a balustrade run"),
        static_prop("balustrade_right", balustrade("right"), anchor=(9, 16), placement="east end of a balustrade run"),
        PropDef(key="great_chandelier", frames=[great_chandelier(i) for i in range(6)], anchor=(29, 45),
                ms=[2800.0] + [110.0] * 5, role="landmark", placement="hangs in the atrium"),
    ]
    return [("manor_gallery", "Hall of Shifting Eyes", props)]


if __name__ == "__main__":
    for sheet_id, title, props in build_gallery():
        meta = pack_atlas(sheet_id, title, props)
        if len(sys.argv) > 1:
            out = Path(sys.argv[1])
            out.mkdir(parents=True, exist_ok=True)
            bg = Image.new("RGBA", (260, 80), (61, 44, 92, 255))
            x = 6
            for p in props:
                im = p.frames[0]
                bg.alpha_composite(im, (x, 76 - im.height))
                x += im.width + 6
            bg.resize((bg.width * 4, bg.height * 4), Image.NEAREST).save(out / "gallery_preview.png")
        print(sheet_id, len(props), meta["sheet_size"])
