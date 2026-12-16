"""The Arcade booth (sheet `arcade_booth`, Bell Isle overworld beside the river road east of the Sundial Plaza).

A night-fair lantern booth: a striped canopy over a wooden counter, a lamp-ringed marquee that reads ARCADE in the
game's 3x5 font, a lantern hanging inside, firefly jars on the shelf, and beside it a little lantern wheel on a
wooden trestle with six coloured lanterns riding its rim. Bunting runs from the marquee to the wheel.
Eight frames (110 ms): the marquee's lamps chase round the board, a glint sweeps the letters, the wheel turns one
car's spacing, the inside lantern and the jars flicker. The toy (luxel/arcade/arcade_booth.gd) draws the sparkles,
the light pool and the jackpot flourish on top; it reads the anchor (the counter's front, middle) as its `pos`.
Wood is night / plum / wine / coral, canvas wine and cream, brass gold and apricot; light falls from the top-left.
Run (writes luxel/art/props/arcade_booth.{png,json}; a 4x preview strip goes to argv[1] if given):
  uv run --no-project --with pillow --with numpy python -m tools.epic.themes.props.sets_arcade_booth [preview.png]
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

from PIL import Image

from .draw_kit import RGBA, PCanvas, PropDef, pack_atlas

FRAMES = 8
FRAME_MS = 110.0
CW, CH = 72, 70          # drawing canvas; finalize pads 1 px for the outline
FW, FH = CW + 2, CH + 2  # sheet frame
BOOTH_CX = 22            # counter middle (canvas x)
BASE_Y = CH - 1          # the ground line (canvas y)
WHEEL_C = (58, 38)
WHEEL_R = 11

# The game's 3x5 font (LxPixelFont.GLYPH_BITS), row by row.
GLYPHS = {
    "A": ".#.#.#####.##.#", "R": "##.#.###.#.##.#", "C": ".###..#..#...##",
    "D": "##.#.##.##.###.", "E": "####..##.#..###",
}
CAR_COLS = [("gold", "cream"), ("rose", "cream"), ("lime", "cream"), ("apricot", "gold"), ("ice", "cream"),
            ("coral", "apricot")]


def _sign(c: PCanvas, f: int) -> None:
    """The marquee board (x 6..39, y 6..17) with its chasing lamps and the lettering."""
    x0, y0, x1, y1 = 6, 6, 39, 17
    c.rect(x0, y0 + 1, x1 - x0 + 1, y1 - y0, "plum")
    c.hline(x0 + 1, x1 - 1, y0, "plum")
    c.rect(x0 + 1, y0 + 1, x1 - x0 - 1, y1 - y0 - 1, "night")
    c.hline(x0 + 1, x1 - 1, y0, "wine")             # lit top edge
    c.vline(x0, y0 + 1, y1, "wine")
    c.hline(x0, x1, y1, "dusk")
    # the lamps round the board, numbered clockwise from the top-left
    ring: list[tuple[int, int]] = []
    for x in range(x0 + 2, x1 - 1, 3):
        ring.append((x, y0 + 1))
    for y in (y0 + 4, y0 + 7):
        ring.append((x1 - 1, y))
    for x in range(x1 - 2, x0 + 1, -3):
        ring.append((x, y1 - 1))
    for y in (y0 + 7, y0 + 4):
        ring.append((x0 + 1, y))
    for i, (x, y) in enumerate(ring):
        k = (i - f) % 4
        c.set(x, y, "cream" if k == 0 else ("gold" if k == 1 else ("apricot" if k == 2 else "wine")))
    # ARCADE, gold with a wine drop, a cream glint sweeping one letter a frame
    word = "ARCADE"
    tx = x0 + (x1 - x0 + 1 - (len(word) * 4 - 1)) // 2
    ty = y0 + 3
    cells = []
    for li, ch in enumerate(word):
        bits = GLYPHS[ch]
        for r in range(5):
            for col in range(3):
                if bits[r * 3 + col] == "#":
                    cells.append((li, r, tx + li * 4 + col, ty + r))
    for _li, _r, px, py in cells:
        c.set(px, py + 1, "wine")
    for li, r, px, py in cells:
        glint = (f % FRAMES) == li + 1
        c.set(px, py, "cream" if glint else ("gold" if r < 3 else "apricot"))
    # the finial: a brass lantern on the board's crown with a four-point star over it
    c.rect(BOOTH_CX - 1, y0 - 3, 3, 3, "gold")
    c.set(BOOTH_CX, y0 - 2, "cream")
    c.hline(BOOTH_CX - 2, BOOTH_CX + 2, y0 - 1, "apricot")
    s = 1 + (1 if f % 4 in (1, 2) else 0)
    c.set(BOOTH_CX, y0 - 5, "cream")
    for d in range(1, s + 1):
        c.set(BOOTH_CX - d, y0 - 5, "gold"); c.set(BOOTH_CX + d, y0 - 5, "gold")
        if y0 - 5 - d >= 0:
            c.set(BOOTH_CX, y0 - 5 - d, "gold")
    c.set(BOOTH_CX, y0 - 4, "gold")


def _canopy(c: PCanvas) -> None:
    """The striped canopy (y 19..31) with its scalloped hem and tassels, a brass ridge on top."""
    top, bot = 19, 30
    stripes = 9
    for y in range(top, bot + 1):
        k = (y - top) / (bot - top)
        left = round(10 - 7 * k)
        right = round(35 + 7 * k)
        for x in range(left, right + 1):
            t = (x - left) / max(1, right - left)
            idx = min(stripes - 1, int(t * stripes))
            if idx % 2 == 0:
                col = "wine" if y > top + 1 else "plum"
                if t > 0.82:
                    col = "plum"
            else:
                col = "cream" if t < 0.6 else "stone"
                if y <= top + 1:
                    col = "stone"
            c.set(x, y, col)
        c.set(left, y, "plum")
    # scallops: one bulge per stripe below the hem line
    left, right = 3, 42
    w = (right - left + 1) / stripes
    for i in range(stripes):
        cx = left + w * (i + 0.5)
        col = "wine" if i % 2 == 0 else ("cream" if i < 6 else "stone")
        for dx in range(-2, 3):
            depth = 2 if abs(dx) <= 1 else 1
            for dy in range(1, depth + 1):
                c.set(round(cx + dx), bot + dy, col)
        c.set(round(left + w * i), bot + 1, "gold")       # a tassel at each join
        c.set(round(left + w * i), bot + 2, "apricot")
    c.set(right + 1, bot + 1, "gold"); c.set(right + 1, bot + 2, "apricot")
    # brass ridge with finials
    c.hline(10, 35, top - 1, "gold")
    c.hline(11, 34, top - 2, "apricot")
    for fx in (9, 36):
        c.rect(fx - 1, top - 3, 2, 3, "gold")
        c.set(fx - 1, top - 3, "cream")


def _body(c: PCanvas, f: int) -> None:
    """Posts, the lit inside with its lantern and jars, and the counter (y 53..69)."""
    # inside: the back wall, warm where the lantern lights it
    lx, ly = BOOTH_CX, 41
    for y in range(32, 53):
        for x in range(7, 39):
            d = math.hypot(x - lx, (y - ly) * 1.2)
            if d < 6:
                col = "wine" if (x + y) % 2 == 0 else "plum"
            elif d < 11:
                col = "plum" if (x + y) % 2 == 0 else "dusk"
            else:
                col = "dusk" if (x * 3 + y) % 5 else "night"
            c.set(x, y, col)
    for x in range(10, 38, 6):                        # plank seams
        c.vline(x, 33, 52, "night")
    c.hline(7, 38, 32, "void")                        # shade under the canopy
    c.hline(7, 38, 33, "night")
    # the hanging lantern
    c.vline(lx, 33, 35, "stone")
    c.rect(lx - 2, 36, 5, 1, "night")
    flick = f % 3
    c.rect(lx - 2, 37, 5, 6, "night")
    c.rect(lx - 1, 37, 3, 5, "apricot")
    c.set(lx, 38 + (1 if flick == 1 else 0), "cream")
    c.set(lx, 39, "cream" if flick != 2 else "gold")
    c.set(lx - 1, 37, "gold")
    c.rect(lx - 2, 43, 5, 1, "night")
    c.set(lx, 44, "gold")
    # the shelf with firefly jars
    c.hline(8, 37, 49, "wine")
    c.hline(8, 37, 50, "plum")
    jar_cols = ["lime", "gold", "rose", "lime"]
    for j, jx in enumerate((10, 15, 28, 33)):
        c.hline(jx + 1, jx + 2, 44, "stone")          # cork
        c.rect(jx, 45, 4, 4, "deep")
        c.vline(jx, 45, 48, "sky")                    # lit glass side
        c.hline(jx, jx + 3, 48, "blue")
        if (f + j * 3) % 4 != 3:                      # the firefly inside blinks
            c.rect(jx + 1, 46, 2, 2, jar_cols[j])
            c.set(jx + 1 + ((f + j) % 2), 46, "cream")
    # posts with brass rings
    for px, lit in ((5, True), (38, False)):
        c.vline(px, 30, 54, "wine" if lit else "plum")
        c.vline(px + 1, 30, 54, "plum" if lit else "night")
        for ry in (36, 46):
            c.set(px, ry, "gold"); c.set(px + 1, ry, "apricot")
    # counter
    c.hline(3, 42, 53, "coral")
    c.hline(3, 42, 54, "wine")
    c.hline(3, 42, 55, "plum")
    c.set(3, 53, "apricot")
    for y in range(56, BASE_Y + 1):
        for x in range(4, 42):
            c.set(x, y, "plum")
    for x in range(4, 42, 5):
        c.vline(x, 56, BASE_Y - 2, "wine")
        c.vline(x + 4, 56, BASE_Y - 2, "dusk")
    c.vline(41, 56, BASE_Y, "night")
    c.hline(4, 41, BASE_Y - 1, "dusk")
    c.hline(4, 41, BASE_Y, "night")
    # the medallion: a brass ring with a lantern in it, and a painted moon either side
    mx, my = BOOTH_CX, 61
    for y in range(my - 5, my + 6):
        for x in range(mx - 5, mx + 6):
            d = math.hypot(x - mx, y - my)
            if 3.6 <= d <= 4.9:
                c.set(x, y, "gold" if (x - mx) + (y - my) < 1 else "apricot")
            elif d < 3.6:
                c.set(x, y, "night")
    c.rect(mx - 1, my - 2, 3, 4, "apricot")
    c.set(mx, my - 1, "cream")
    c.set(mx, my - 3, "gold")
    for dx in (11, 33):                               # two brass studs in diamond plates
        c.set(dx, 59, "apricot"); c.set(dx - 1, 60, "apricot"); c.set(dx + 1, 60, "wine"); c.set(dx, 61, "wine")
        c.set(dx, 60, "gold")
    c.hline(4, 41, 56, "wine")                        # a trim line under the counter top


def _wheel(c: PCanvas, f: int) -> None:
    """The lantern wheel on its trestle: six cars ride the rim, one car's spacing over the eight frames."""
    cx, cy = WHEEL_C
    # trestle legs
    for lx in (50, 66):
        c.line(cx, cy, lx, BASE_Y, "plum")
        c.line(cx + (1 if lx > cx else -1), cy + 1, lx + (1 if lx > cx else -1), BASE_Y, "night" if lx > cx else "wine")
    c.hline(53, 63, 56, "plum")
    c.hline(50, 54, BASE_Y, "dusk"); c.hline(63, 67, BASE_Y, "dusk")
    # rim
    for i in range(96):
        a = i / 96 * math.tau
        x = round(cx + math.cos(a) * WHEEL_R)
        y = round(cy + math.sin(a) * WHEEL_R)
        c.set(x, y, "gold" if math.cos(a) + math.sin(a) < 0 else "apricot")
    base = f / FRAMES * (math.tau / 6)
    # spokes
    for k in range(6):
        a = base + k * math.tau / 6
        c.line(cx, cy, round(cx + math.cos(a) * (WHEEL_R - 1)), round(cy + math.sin(a) * (WHEEL_R - 1)), "mauve")
    # hub
    c.rect(cx - 1, cy - 1, 3, 3, "gold")
    c.set(cx, cy, "cream")
    # cars: little lanterns hanging from the rim
    for k in range(6):
        a = base + k * math.tau / 6
        px = round(cx + math.cos(a) * WHEEL_R)
        py = round(cy + math.sin(a) * WHEEL_R)
        glass, core = CAR_COLS[k]
        c.set(px, py + 1, "stone")
        c.hline(px - 1, px + 1, py + 2, "night")
        c.rect(px - 1, py + 3, 3, 2, glass)
        c.set(px, py + 3, core)
        c.hline(px - 1, px + 1, py + 5, "night")


def _bunting(c: PCanvas, f: int) -> None:
    """Pennants on a sagging cord from the marquee's corner to the wheel's crown."""
    ax, ay = 39, 10
    bx, by = WHEEL_C[0] - 2, WHEEL_C[1] - WHEEL_R - 1
    cols = ["coral", "jade", "gold", "rose"]
    n = 18
    pts = []
    for i in range(n + 1):
        t = i / n
        x = ax + (bx - ax) * t
        y = ay + (by - ay) * t + math.sin(t * math.pi) * 5.0
        pts.append((round(x), round(y)))
    for x, y in pts:
        if c.get_alpha(x, y) == 0:
            c.set(x, y, "stone")
    for j, i in enumerate(range(2, n, 4)):
        x, y = pts[i]
        col = cols[(j + (f // 4)) % len(cols)]
        sway = 1 if (f + j) % 4 < 2 else 0
        c.hline(x - 1, x + 1, y + 1, col)
        c.set(x + sway - (1 if sway else 0), y + 2, col)


def frame(f: int) -> Image.Image:
    c = PCanvas(CW, CH)
    _wheel(c, f)
    _body(c, f)
    _canopy(c)
    _sign(c, f)
    _bunting(c, f)
    return c.finalize(FW, FH, do_outline=True, do_rim=False, align_bottom=1)


EMISSIVE = {"cream", "gold", "apricot", "lime", "rose"}
GLOW_BOTTOM = 51  # frame rows from here down stay in the body only


def glow(im: Image.Image) -> Image.Image:
    """The lit pixels only (lamps, letters, lanterns, jars, the wheel's cars and hub, the medallion), for the toy to
    draw again above the night. The canopy's cream stripes and its brass ridge are cloth and trim: left out, and so is
    everything below frame row GLOW_BOTTOM (the counter's medallion, the wheel's lowest car), where Wick in front of
    the booth would be drawn over."""
    lit = {RGBA[n][:3] for n in EMISSIVE}
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    src, dst = im.load(), out.load()
    for y in range(im.height):
        for x in range(im.width):
            p = src[x, y]
            if p[3] and p[:3] in lit and y < GLOW_BOTTOM and not (15 <= y <= 34 and 3 <= x <= 45):
                dst[x, y] = p
    return out


def build() -> list[PropDef]:
    frames = [frame(i) for i in range(FRAMES)]
    # anchor = the counter's front middle on the ground line (canvas + the 1 px pad)
    anchor = (BOOTH_CX + 1, FH - 2)
    body = PropDef(key="arcade_booth", frames=frames, anchor=anchor, ms=[FRAME_MS] * FRAMES, layer="sort",
                   role="landmark", placement="beside a main road")
    lit = PropDef(key="arcade_booth_glow", frames=[glow(f) for f in frames], anchor=anchor, ms=[FRAME_MS] * FRAMES,
                  layer="overhead", role="ambient", placement="over arcade_booth")
    return [body, lit]


def main() -> None:
    props = build()
    prop = props[0]
    pack_atlas("arcade_booth", "The Arcade booth", props)
    if len(sys.argv) > 1:
        out = Path(sys.argv[1])
        strip = Image.new("RGBA", (FW * FRAMES, FH), (33, 26, 59, 255))
        for i, im in enumerate(prop.frames):
            strip.alpha_composite(im, (i * FW, 0))
        strip = strip.resize((strip.width * 4, strip.height * 4), Image.NEAREST)
        out.parent.mkdir(parents=True, exist_ok=True)
        strip.save(out)


if __name__ == "__main__":
    main()
