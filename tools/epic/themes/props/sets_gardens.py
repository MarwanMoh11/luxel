"""Manor gardens kit (sheet `manor_gardens`, room 1:manor_gardens): the clipped yew arch over the court gate (the gate
bell hangs from its iron hook), the rose arbor over the rose garden's gate, yew finials that mark every gate in the
hedges, the Bellmaker's fountain (a bronze bell on a plinth, water spilling from its lip), and the rose beds the rose
butler keeps.

Materials: yew is pine/teal with jade and lime on its clipped tops (the same yew as Bell Isle's hedges), stone is
dusk/mauve with a stone highlight, iron is night, bronze is gold/apricot, roses are rose/coral/wine. Light falls from
the top left. Nothing here is a decal: every piece stands on its tile and has a job (gates, the fountain, the roses).
Run (writes luxel/art/props/manor_gardens.{png,json}; a 4x preview goes to argv[1] if given):
  uv run --no-project --with pillow --with numpy python -m tools.epic.themes.props.sets_gardens [preview_dir]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

from .draw_kit import PCanvas, PropDef, pack_atlas, static_prop


def _fin(c: PCanvas, w: int, h: int) -> Image.Image:
    return c.finalize(w + 2, h + 2, do_rim=False, align_bottom=1)


def _yew_block(c: PCanvas, x: int, y: int, w: int, h: int, face: int) -> None:
    """A clipped yew block: a leafy top (h - face rows) and a darker front face (face rows), lit top-left."""
    top_h = h - face
    for yy in range(y, y + top_h):
        for xx in range(x, x + w):
            k = (xx * 7 + yy * 13) % 11
            col = "jade" if k < 6 else ("teal" if k < 9 else "lime")
            if yy == y:
                col = "lime" if (xx % 3) else "jade"
            c.set(xx, yy, col)
    for yy in range(y + top_h, y + h):
        for xx in range(x, x + w):
            k = (xx * 5 + yy * 3) % 7
            c.set(xx, yy, "pine" if k < 5 else "teal")
    c.hline(x, x + w - 1, y + top_h, "jade")
    c.hline(x, x + w - 1, y + h - 1, "night")
    c.vline(x, y, y + h - 1, "jade")
    c.vline(x + w - 1, y, y + h - 1, "night")


# ----------------------------------------------------------------------------------------------- the yew arch (gate)
def yew_arch() -> Image.Image:
    """The arch of clipped yew over the court gate, 64 x 44: two piers (16 wide) and a curved crown over a 32 px
    opening. An iron hook hangs from the crown's middle (x 31-32, y 22-26); the gate bell (a toy) hangs under it."""
    W, H = 64, 44
    c = PCanvas(W, H)
    _yew_block(c, 0, 14, 16, 30, 10)
    _yew_block(c, 48, 14, 16, 30, 10)
    # the crown: a thick clipped band with a rounded top, its underside shadowed
    for xx in range(4, 60):
        d = abs(xx - 31.5) / 28.0
        top = int(round(2 + d * d * 10))
        for yy in range(top, 22):
            k = (xx * 7 + yy * 13) % 11
            col = "jade" if k < 6 else ("teal" if k < 9 else "lime")
            if yy == top:
                col = "lime"
            c.set(xx, yy, col)
        c.set(xx, 21, "pine")
        c.set(xx, 22 if 16 <= xx <= 47 else 21, "night")
    # the opening's inner face (the arch's soffit) in shadow
    for xx in range(16, 48):
        c.set(xx, 21, "pine")
    c.rect(31, 22, 2, 2, "night")      # the iron hook
    c.set(31, 22, "mauve")
    c.rect(30, 24, 1, 2, "night")
    c.rect(33, 24, 1, 2, "night")
    # a ball finial on each pier
    for cx in (8, 56):
        for yy in range(6, 14):
            for xx in range(cx - 4, cx + 4):
                if (xx - cx + 0.5) ** 2 + (yy - 10) ** 2 <= 17:
                    c.set(xx, yy, "lime" if (xx < cx and yy < 10) else ("jade" if yy < 12 else "teal"))
        c.set(cx - 2, 8, "lime")
    return _fin(c, W, H)


def rose_arbor() -> Image.Image:
    """The iron arbor over the rose garden's gate, 48 x 40: two iron posts and a hooped top grown over with roses."""
    W, H = 48, 40
    c = PCanvas(W, H)
    for x0 in (6, 40):
        c.rect(x0, 10, 2, 30, "night")
        c.vline(x0, 10, 39, "dusk")
        c.rect(x0 - 2, 38, 6, 2, "night")
    for xx in range(6, 42):
        d = abs(xx - 23.5) / 18.0
        yy = int(round(4 + d * d * 6))
        c.set(xx, yy, "night")
        c.set(xx, yy + 1, "dusk")
    # rose growth along the hoop and down the posts: leaves (pine/teal) with roses (rose, coral, a wine heart)
    seeds = [(4 + i * 3, 0) for i in range(14)] + [(5, 14 + i * 5) for i in range(5)] + [(39, 14 + i * 5) for i in range(5)]
    for (sx, sy) in seeds:
        if sy == 0:
            d = abs(sx + 1 - 23.5) / 18.0
            sy = int(round(2 + d * d * 6))
        for (dx, dy, col) in ((0, 0, "pine"), (1, 0, "teal"), (2, 1, "pine"), (0, 1, "teal"), (1, 1, "pine"), (1, 2, "pine")):
            c.set(sx + dx, sy + dy, col)
        if (sx + sy) % 2 == 0:
            c.set(sx + 1, sy, "rose")
            c.set(sx + 2, sy, "coral")
            c.set(sx + 1, sy + 1, "wine")
    return _fin(c, W, H)


def yew_finial() -> Image.Image:
    """A clipped yew ball on a square stone plinth, 14 x 22: it stands on a hedge pier beside a gate."""
    W, H = 14, 22
    c = PCanvas(W, H)
    c.rect(2, 14, 10, 8, "dusk")
    c.hline(2, 11, 14, "stone")
    c.hline(2, 11, 15, "mauve")
    c.vline(2, 14, 21, "mauve")
    c.hline(2, 11, 21, "night")
    for yy in range(1, 14):
        for xx in range(1, 13):
            r2 = (xx - 6.5) ** 2 + (yy - 7) ** 2
            if r2 <= 34:
                lit = (xx - 6.5) + (yy - 7) < -2
                k = (xx * 7 + yy * 5) % 9
                col = ("lime" if k < 4 else "jade") if lit else ("jade" if k < 3 else ("teal" if k < 7 else "pine"))
                if r2 > 26 and not lit:
                    col = "pine"
                c.set(xx, yy, col)
    return _fin(c, W, H)


def fountain_frame(f: int) -> Image.Image:
    """The Bellmaker's fountain centerpiece, 28 x 40: a stone plinth with a stone urn on top; water wells over its rim
    and runs down into the basin (frame f moves the water). D4M PUZZLE2 (blind round 2: "the big fountain bell draws
    the eye away from the small doorbell"): it was a bronze bell, the biggest and brightest bell in a room whose goal
    is the four real ones; now cold stone and water, no gold."""
    W, H = 28, 40
    c = PCanvas(W, H)
    # the plinth: stepped stone, lit left
    c.rect(7, 20, 14, 18, "dusk")
    c.vline(7, 20, 37, "stone")
    c.vline(8, 20, 37, "mauve")
    c.vline(20, 20, 37, "night")
    c.rect(5, 34, 18, 4, "dusk")
    c.hline(5, 22, 34, "stone")
    c.hline(5, 22, 37, "night")
    c.rect(6, 18, 16, 3, "mauve")
    c.hline(6, 21, 18, "stone")
    c.hline(6, 21, 20, "night")
    # the urn: a wide stone bowl on a short foot, lit from the top left
    prof = [(6, 10), (7, 10), (8, 9), (9, 9), (10, 8), (11, 7), (12, 6), (13, 4), (14, 3), (15, 3), (16, 4), (17, 5)]
    for (yy, hw) in prof:
        for xx in range(14 - hw, 14 + hw):
            col = "mauve"
            if xx < 14 - hw + 2:
                col = "stone"
            elif xx >= 14 + hw - 2:
                col = "dusk"
            c.set(xx, yy, col)
        c.set(14 - hw - 1, yy, "night")
        c.set(14 + hw, yy, "night")
    c.hline(4, 23, 5, "stone")                       # the rim, lit
    c.hline(6, 21, 9, "dusk")                        # a carved band round the bowl
    # water welling over the rim and a small jet in the middle
    for xx in range(5, 23):
        c.set(xx, 4, "ice" if (xx + f) % 3 else "sky")
    c.set(14, 3, "sky")
    c.set(14, 2 - (f % 2), "ice")
    # water spilling from the rim on both sides, sky/ice streaks that move with f
    for side in (3, 24):
        for yy in range(5, 36):
            on = (yy + f * 2) % 4 < 2
            c.set(side, yy, "ice" if on else "sky")
            if (yy + f) % 5 == 0:
                c.set(side + (1 if side < 14 else -1), yy, "sky")
    for xx in (2, 4, 23, 25):
        c.set(xx, 36 + (f % 2), "ice")
    return _fin(c, W, H)


def rose_bed() -> Image.Image:
    """A rose bed, 44 x 22: a box-hedge edging round three rose bushes in bloom (the rose butler's charge)."""
    W, H = 44, 22
    c = PCanvas(W, H)
    c.rect(0, 6, 44, 16, "pine")                      # the box edging
    c.hline(0, 43, 6, "jade")
    c.hline(0, 43, 7, "teal")
    c.hline(0, 43, 21, "night")
    c.vline(0, 6, 21, "jade")
    c.vline(43, 6, 21, "night")
    c.rect(3, 9, 38, 9, "plum")                       # the soil
    c.hline(3, 40, 9, "wine")
    for bx in (9, 22, 35):                            # three bushes
        for yy in range(0, 16):
            for xx in range(bx - 7, bx + 7):
                if ((xx - bx + 0.5) / 7.0) ** 2 + ((yy - 8) / 8.0) ** 2 <= 1.0:
                    k = (xx * 5 + yy * 7) % 9
                    c.set(xx, yy, "teal" if k < 3 else ("pine" if k < 7 else "jade"))
        for (dx, dy) in ((-4, 4), (1, 2), (4, 7), (-2, 9), (3, 12), (-5, 11), (0, 6)):
            c.set(bx + dx, dy, "rose")
            c.set(bx + dx + 1, dy, "coral")
            c.set(bx + dx, dy + 1, "wine")
    return _fin(c, W, H)


def build_gardens() -> list[tuple[str, str, list[PropDef]]]:
    fr = [fountain_frame(i) for i in range(4)]
    props: list[PropDef] = [
        static_prop("yew_arch", yew_arch(), anchor=(33, 45), layer="over", role="landmark", placement="over the court gate"),
        static_prop("rose_arbor", rose_arbor(), anchor=(25, 41), layer="over", role="landmark", placement="over the rose garden gate"),
        static_prop("yew_finial", yew_finial(), anchor=(8, 22), role="decor", placement="hedge piers beside a gate"),
        PropDef(key="fountain", frames=fr, anchor=(15, 40), ms=[220.0] * 4, layer="sort", role="landmark",
                placement="the fountain's centre"),
        static_prop("rose_bed", rose_bed(), anchor=(23, 20), role="decor", placement="the rose garden"),
    ]
    return [("manor_gardens", "Manor Gardens", props)]


if __name__ == "__main__":
    for sheet_id, title, props in build_gardens():
        meta = pack_atlas(sheet_id, title, props)
        if len(sys.argv) > 1:
            out = Path(sys.argv[1])
            out.mkdir(parents=True, exist_ok=True)
            bg = Image.new("RGBA", (260, 56), (61, 44, 92, 255))
            x = 4
            for p in props:
                im = p.frames[0]
                bg.alpha_composite(im, (x, 52 - im.height))
                x += im.width + 4
            bg.resize((bg.width * 4, bg.height * 4), Image.NEAREST).save(out / "gardens_preview.png")
        print(sheet_id, len(props), meta["sheet_size"])
