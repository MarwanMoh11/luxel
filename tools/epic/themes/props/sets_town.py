"""Chime Town architecture (sheet `town_chime`): cottages, Wick's house, garden walls, fences, hedges, a lantern stall.

Night scene, Last Light palette. Light from the upper left: lit edges top/left, `night` shadow side right/bottom.
Run (writes luxel/art/props/town_chime.{png,json} and a 4x preview in the scratch dir given as argv[1]):
  uv run --no-project --with pillow --with numpy python -m tools.epic.themes.props.sets_town [preview_dir]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

from .draw_kit import PCanvas, PropDef, anim_prop, draw_flame, pack_atlas, static_prop
from ..kit import verify_image_palette  # noqa: F401

ROOFS = {
    "wine": ("plum", "wine", "coral", "rose"),
    "slate": ("night", "deep", "blue", "sky"),
    "moss": ("pine", "teal", "jade", "lime"),
    "amber": ("wine", "coral", "apricot", "gold"),
}


def _roof(c: PCanvas, x: int, y: int, w: int, h: int, kind: str, hip: int = 12) -> None:
    """Hipped roof in 3/4 view: a shingled front trapezoid between two side triangles (lit left, dark right)."""
    dk, mid, hi, top = ROOFS[kind]
    for r in range(h):
        yy = y + r
        ins = int(round(hip * (1.0 - r / max(1, h - 1))))
        # side faces
        c.hline(x, x + ins - 1, yy, hi if r % 4 else top) if ins > 0 else None
        c.hline(x + w - ins, x + w - 1, yy, dk) if ins > 0 else None
        # front face
        col = hi if r < 2 else (dk if r > h - 4 else mid)
        c.hline(x + ins, x + w - 1 - ins, yy, col)
        if 2 <= r <= h - 4 and r % 4 == 0:
            c.hline(x + ins + 1, x + w - 2 - ins, yy, dk)
        if 2 <= r <= h - 4 and r % 4 == 2:
            off = 2 if (r // 4) % 2 else 0
            for xx in range(x + ins + 2 + off, x + w - 2 - ins, 5):
                c.set(xx, yy, dk)
        # hip lines
        c.set(x + ins, yy, top)
        c.set(x + w - 1 - ins, yy, dk)
    c.hline(x + hip, x + w - 1 - hip, y, top)  # ridge catches the moon
    c.hline(x - 1, x + w, y + h - 1, "night")  # eave shadow line
    c.hline(x, x + w - 1, y + h, "night")


def _gable(c: PCanvas, cx: int, y: int, half: int, kind: str) -> None:
    """Small front gable over the door, pushing down out of the roof."""
    dk, mid, hi, top = ROOFS[kind]
    for r in range(half + 1):
        c.hline(cx - r, cx + r, y + r, mid)
        c.set(cx - r, y + r, top)
        c.set(cx - r + 1, y + r, hi)
        c.set(cx + r, y + r, dk)
    c.rect(cx - half + 3, y + half - 4, 2 * half - 5, 4, "dusk")  # gable wall
    c.rect(cx - 2, y + half - 4, 4, 3, "apricot")
    c.set(cx - 1, y + half - 4, "gold")
    c.hline(cx - half - 1, cx + half + 1, y + half + 1, "night")


def _ivy(c: PCanvas, x: int, y0: int, y1: int) -> None:
    for yy in range(y0, y1):
        dx = (yy * 5) % 3 - 1
        c.set(x + dx, yy, "teal")
        if yy % 3 == 0:
            c.set(x + dx + 1, yy, "jade")
        if yy % 5 == 0:
            c.set(x + dx - 1, yy, "pine")


def _chimney(c: PCanvas, x: int, y: int, h: int) -> None:
    c.bevel(x, y, 7, h, "mauve", "stone", "dusk")
    c.rect(x - 1, y, 9, 2, "stone")
    c.hline(x - 1, x + 7, y + 2, "dusk")
    for yy in range(y + 4, y + h, 3):
        c.hline(x + 1, x + 5, yy, "dusk")


def _window(c: PCanvas, x: int, y: int, w: int = 8, h: int = 8, box: bool = True) -> None:
    c.rect(x - 1, y - 1, w + 2, h + 2, "plum")
    c.rect(x, y, w, h, "apricot")
    c.rect(x + 1, y + 1, w - 3, h - 3, "gold")
    c.set(x + 1, y + 1, "cream")
    c.set(x + 2, y + 1, "cream")
    c.vline(x + w // 2, y, y + h - 1, "plum")
    c.hline(x, x + w - 1, y + h // 2, "plum")
    c.hline(x - 1, x + w, y - 2, "dusk")  # lintel
    if box:
        c.bevel(x - 1, y + h + 1, w + 2, 3, "wine", "coral", "plum")
        for xx in range(x, x + w, 2):
            c.set(xx, y + h, "lime" if (xx // 2) % 2 else "rose")


def _door(c: PCanvas, x: int, y: int, w: int = 9, h: int = 13, col: str = "wine") -> None:
    c.rect(x - 1, y - 1, w + 2, h + 1, "dusk")
    c.rect(x, y, w, h, col)
    c.vline(x, y, y + h - 1, "coral" if col == "wine" else "sky")
    c.vline(x + w - 1, y, y + h - 1, "plum")
    c.hline(x + 1, x + w - 2, y + h // 2, "plum")
    c.set(x + w - 3, y + h // 2 + 2, "gold")
    c.bevel(x - 2, y + h, w + 4, 2, "mauve", "stone", "dusk")  # step


def _walls(c: PCanvas, x: int, y: int, w: int, h: int, plaster: str = "mauve") -> None:
    hi = "stone" if plaster == "mauve" else "mauve"
    c.rect(x, y, w, h, plaster)
    c.vline(x, y, y + h - 1, hi)
    c.rect(x + w - 2, y, 2, h, "dusk")  # shadow side
    # timber frame
    c.hline(x, x + w - 1, y, "plum")
    c.hline(x, x + w - 1, y + h // 2 - 1, "plum")
    for xx in (x + 1, x + w - 3):
        c.vline(xx, y, y + h - 1, "plum")
    c.rect(x - 1, y + h - 3, w + 2, 3, "dusk")  # stone plinth
    for xx in range(x, x + w, 4):
        c.set(xx, y + h - 2, "mauve")


def cottage(width: int, roof: str, plaster: str = "mauve", chimney: bool = True, windows: int = 2, ivy: bool = False) -> Image.Image:
    w, h = width, 72
    c = PCanvas(w + 4, h + 4)
    wx, wy, ww, wh = 4, 40, w - 6, 30
    _walls(c, wx, wy, ww, wh, plaster)
    if chimney:
        _chimney(c, w - 22, 0, 16)
    _roof(c, 1, 8, w, 34, roof, hip=max(10, w // 6))
    door_x = wx + ww // 2 - 4
    dk, mid, hi, top = ROOFS[roof]
    c.rect(door_x - 3, wy + wh - 20, 15, 3, mid)  # door canopy
    c.hline(door_x - 3, door_x + 11, wy + wh - 20, hi)
    c.hline(door_x - 3, door_x + 11, wy + wh - 18, dk)
    c.hline(door_x - 2, door_x + 10, wy + wh - 17, "night")
    if ivy:
        _ivy(c, wx + 2, wy + 4, wy + wh - 3)
    _door(c, door_x, wy + wh - 16, 9, 13)
    if windows >= 1:
        _window(c, wx + 6, wy + 8)
    if windows >= 2:
        _window(c, wx + ww - 16, wy + 8)
    return c.finalize(w + 6, h + 6)


def wick_house() -> Image.Image:
    """Wider, warmer cottage; the doorway is left dark: the hub portal stands in it."""
    w, h = 96, 80
    c = PCanvas(w + 4, h + 4)
    wx, wy, ww, wh = 4, 44, w - 6, 34
    _walls(c, wx, wy, ww, wh, "stone")
    _chimney(c, 14, 2, 18)
    _roof(c, 1, 12, w, 34, "amber", hip=16)
    # round attic window glowing
    c.ellipse(w / 2, 26, 6, 6, "plum")
    c.ellipse(w / 2, 26, 4.5, 4.5, "gold")
    c.ellipse(w / 2 - 1, 25, 2, 2, "cream")
    c.vline(w // 2, 21, 31, "plum")
    c.hline(w // 2 - 5, w // 2 + 5, 26, "plum")
    # dark doorway (portal goes here), arched
    # doorway sized to the hub portal it frames: 22x26 inner opening (portal draws x -11..+10, y -24..+1)
    dx = wx + ww // 2 - 11
    c.rect(dx, wy + 6, 24, wh - 6, "dusk")
    c.rect(dx + 1, wy + 8, 22, wh - 8, "void")
    c.bevel(dx - 3, wy + 3, 30, 4, "coral", "apricot", "wine")  # porch beam
    c.rect(dx - 3, wy + 7, 2, wh - 7, "plum")
    c.rect(dx + 25, wy + 7, 2, wh - 7, "plum")
    _window(c, wx + 7, wy + 10, 10, 9)
    _window(c, wx + ww - 19, wy + 10, 10, 9)
    # hanging lantern sign
    c.vline(wx + ww - 4, wy + 2, wy + 6, "plum")
    c.bevel(wx + ww - 7, wy + 6, 6, 7, "plum", "wine", "night")
    c.rect(wx + ww - 6, wy + 8, 4, 3, "gold")
    return c.finalize(w + 6, h + 6)


def chimney_smoke(f: int) -> Image.Image:
    c = PCanvas(14, 22)
    for i in range(3):
        yy = 18 - ((f * 3 + i * 7) % 20)
        xx = 6 + (1 if (yy // 4) % 2 else -1) + i % 2
        r = 1.5 + (18 - yy) / 10
        c.ellipse(xx, yy, r, r * 0.8, "mauve" if i % 2 else "dusk")
    return c.finalize(14, 22, do_outline=False, do_rim=False)


def garden_wall(length: int = 32) -> Image.Image:
    c = PCanvas(length, 14)
    c.bevel(0, 4, length, 9, "mauve", "stone", "dusk")
    for xx in range(0, length, 8):
        c.vline(xx, 5, 11, "dusk")
        c.vline(xx + 4, 8, 11, "dusk")
    c.hline(0, length - 1, 8, "dusk")
    # moss cap
    for xx in range(0, length):
        if (xx * 7) % 5 < 3:
            c.set(xx, 4, "jade")
            if (xx * 3) % 4 == 0:
                c.set(xx, 3, "teal")
    return c.finalize(length + 2, 16)


def picket_fence(length: int = 32) -> Image.Image:
    c = PCanvas(length, 14)
    c.hline(0, length - 1, 6, "plum")
    c.hline(0, length - 1, 10, "plum")
    for xx in range(1, length, 4):
        c.vline(xx, 3, 12, "stone")
        c.vline(xx + 1, 4, 12, "mauve")
        c.set(xx, 2, "cream")
    return c.finalize(length + 2, 16)


def hedge(length: int = 32) -> Image.Image:
    c = PCanvas(length, 16)
    for xx in range(2, length - 1, 6):
        c.shaded_ellipse(xx + 2, 8, 5, 6, "pine", "teal", "jade")
    c.rect(1, 9, length - 2, 5, "teal")
    c.hline(1, length - 2, 13, "pine")
    for xx in range(3, length - 2, 5):
        c.set(xx, 5, "lime")
    return c.finalize(length + 2, 18)


def lantern_stall() -> Image.Image:
    """The lamplighters' stall: striped awning, a counter of little lanterns (Wick's trade)."""
    c = PCanvas(44, 40)
    # posts
    c.rect(4, 10, 3, 26, "plum")
    c.rect(37, 10, 3, 26, "plum")
    # counter
    c.bevel(2, 24, 40, 12, "wine", "coral", "plum")
    c.hline(2, 41, 28, "plum")
    # awning stripes
    for i, xx in enumerate(range(0, 44, 6)):
        c.rect(xx, 4, 6, 9, "cream" if i % 2 else "wine")
        c.rect(xx, 13, 6, 2, "stone" if i % 2 else "plum")
    c.hline(0, 43, 4, "rose")
    # little lanterns on the counter
    for xx in (8, 16, 24, 32):
        c.rect(xx, 18, 4, 6, "plum")
        c.rect(xx + 1, 19, 2, 4, "gold")
        c.set(xx + 1, 19, "cream")
        c.set(xx + 1, 17, "plum")
    return c.finalize(46, 42)


def stepping_stones() -> Image.Image:
    c = PCanvas(28, 12)
    for xx, yy in ((3, 7), (11, 4), (19, 8), (25, 4)):
        c.shaded_ellipse(xx, yy, 3, 2, "dusk", "mauve", "stone")
    return c.finalize(30, 14, do_outline=False)


def notice_board() -> Image.Image:
    c = PCanvas(22, 26)
    c.rect(3, 8, 2, 18, "plum")
    c.rect(17, 8, 2, 18, "plum")
    c.bevel(1, 3, 20, 13, "wine", "coral", "plum")
    c.rect(3, 5, 7, 5, "cream")
    c.rect(11, 6, 6, 7, "stone")
    c.hline(4, 8, 7, "mauve")
    c.hline(12, 15, 8, "dusk")
    c.hline(12, 15, 10, "dusk")
    return c.finalize(24, 28)


def town_gate() -> Image.Image:
    """Chime Town's south gate: two dressed-stone pillars with lit lanterns and an iron arch over a 32 px road."""
    w, h = 64, 50
    c = PCanvas(w, h)
    for px in (0, 50):  # pillars, 14 wide, standing on the wall stubs either side of the road
        c.bevel(px, 18, 14, 32, "mauve", "stone", "dusk")
        for yy in range(22, 48, 6):
            c.hline(px + 1, px + 12, yy, "dusk")
            c.vline(px + (4 if (yy // 6) % 2 else 9), yy - 5, yy - 1, "dusk")
        c.bevel(px - 1, 15, 16, 4, "stone", "cream", "mauve")  # cap
        # lantern on the cap
        c.rect(px + 4, 7, 6, 8, "plum")
        c.rect(px + 5, 8, 4, 6, "gold")
        c.set(px + 5, 8, "cream")
        c.hline(px + 3, px + 10, 6, "night")
        c.set(px + 6, 5, "plum")
        c.set(px + 7, 5, "plum")
    # iron arch between the pillars
    for x in range(14, 50):
        t = (x - 31.5) / 18.0
        y = int(round(20 - 9 * (1 - t * t)))
        c.set(x, y, "night")
        c.set(x, y + 1, "plum")
        c.set(x, y + 2, "night")
    # little hanging lantern at the crown
    c.vline(32, 12, 15, "night")
    c.rect(30, 15, 5, 6, "plum")
    c.rect(31, 16, 3, 4, "gold")
    c.set(31, 16, "cream")
    return c.finalize(w + 2, h + 2)


def build_town() -> list[tuple[str, str, list[PropDef]]]:
    props: list[PropDef] = [
        static_prop("cottage_wine", cottage(72, "wine"), role="landmark", placement="lines a street, door to the road"),
        static_prop("cottage_slate", cottage(64, "slate", "stone", chimney=False, ivy=True), role="landmark", placement="lines a street"),
        static_prop("cottage_moss", cottage(56, "moss", windows=1, ivy=True), role="landmark", placement="garden edge"),
        static_prop("wick_house", wick_house(), anchor=(51, 75), role="landmark", placement="hub portal in its doorway"),
        anim_prop("chimney_smoke", chimney_smoke, n_frames=6, frame_ms=220.0, layer="sort", role="ambient", placement="above a chimney"),
        static_prop("garden_wall", garden_wall(32), placement="edges a garden or yard"),
        static_prop("garden_wall_short", garden_wall(16), placement="wall ends"),
        static_prop("picket_fence", picket_fence(32), placement="front gardens"),
        static_prop("hedge", hedge(32), placement="garden backs"),
        static_prop("lantern_stall", lantern_stall(), role="landmark", placement="market corner"),
        static_prop("stepping_stones", stepping_stones(), layer="ground", placement="garden paths"),
        static_prop("notice_board", notice_board(), placement="by a waystone or square"),
        static_prop("town_gate", town_gate(), layer="over", role="landmark", placement="over a road gap in a wall"),
    ]
    return [("town_chime", "Chime Town Architecture", props)]


if __name__ == "__main__":
    for sheet_id, title, props in build_town():
        meta = pack_atlas(sheet_id, title, props)
        if len(sys.argv) > 1:
            out = Path(sys.argv[1])
            out.mkdir(parents=True, exist_ok=True)
            bg = Image.new("RGBA", (440, 260), (43, 107, 104, 255))
            x = y = 8
            rowh = 0
            for p in props:
                im = p.frames[0]
                if x + im.width > 432:
                    x, y = 8, y + rowh + 8
                    rowh = 0
                bg.alpha_composite(im, (x, y))
                x += im.width + 8
                rowh = max(rowh, im.height)
            bg.resize((bg.width * 3, bg.height * 3), Image.NEAREST).save(out / "town_preview.png")
        print(sheet_id, len(props), meta["sheet_size"])
