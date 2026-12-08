"""Belfry Forecourt kit (sheet `belfry_forecourt`, room 1:belfry_forecourt): the Belfry's great door (the Twin Clapper
Seal) closed and open, the vow lamp, and the two gate piers that frame the roads to Chime Town and the Manor gardens.

The door is the seal made visible. Its two pilasters each hold a niche: the west one waits for the Undercroft's Spade,
the east one for the Manor's Clapper. The toy draws what sits in them (luxel/islands/1/forecourt/bf_belfry_door.gd:
niches at sprite x 3..12 and 67..76, y 18..31), so the sheet keeps the niches empty. The leaves cover exactly the seal's
solid rect (sprite x 16..63, y 32..47 = the seal's 48 x 16). Oak is wine and plum, iron dusk and mauve, bronze gold and
apricot, stone mauve and stone; light falls from the top-left.
The vow lamp's glass and the pip in its plinth are drawn by bf_vow_lamp.gd (glass x 4..9, y 4..10; pip x 5..8, y 26..29).
Run (writes luxel/art/props/belfry_forecourt.{png,json}; a 4x preview goes to argv[1] if given):
  uv run --no-project --with pillow --with numpy python -m tools.epic.themes.props.sets_forecourt [preview_dir]
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

from PIL import Image

from .draw_kit import PCanvas, PropDef, pack_atlas, static_prop

DOOR_W, DOOR_H = 80, 48


def _pilaster(c: PCanvas, x0: int, lit_left: bool) -> None:
    """A 16-wide ashlar pilaster from y 6 to 47 with a capital, a plinth and an arched niche (y 18..31)."""
    c.rect(x0, 6, 16, 42, "dusk")
    for y in range(6, 42, 8):                       # ashlar courses, joints staggered
        c.hline(x0, x0 + 15, y, "night")
        jx = x0 + (5 if (y // 8) % 2 == 0 else 10)
        c.vline(jx, y + 1, y + 7, "night")
        c.hline(x0 + 1, x0 + 14, y + 1, "mauve")
    edge_x = x0 if lit_left else x0 + 15
    c.vline(x0, 6, 41, "stone" if lit_left else "mauve")
    c.vline(x0 + 15, 6, 41, "night")
    _ = edge_x
    # capital: a moulded band
    c.rect(x0 - 1 if lit_left else x0, 6, 17, 3, "mauve")
    c.hline(x0, x0 + 15, 6, "stone")
    c.hline(x0, x0 + 15, 9, "night")
    # plinth
    c.rect(x0, 40, 16, 8, "mauve")
    c.hline(x0, x0 + 15, 40, "stone")
    c.hline(x0, x0 + 15, 47, "night")
    c.vline(x0 + 15, 40, 47, "dusk")
    # the niche: a round-headed recess with a stone sill
    nx = x0 + 3
    c.rect(nx, 18, 10, 14, "mauve")                 # reveal
    c.rect(nx + 1, 20, 8, 12, "void")
    c.rect(nx + 2, 19, 6, 1, "void")
    c.set(nx + 1, 19, "mauve"); c.set(nx + 8, 19, "mauve")
    c.hline(nx + 2, nx + 7, 18, "stone")
    c.hline(nx, nx + 9, 32, "stone")                # sill
    c.hline(nx, nx + 9, 33, "night")
    c.vline(nx + 8, 20, 31, "night")


def _arch(c: PCanvas) -> None:
    """The archivolt over the leaves: voussoirs between two half-ellipses, a keystone, a tympanum with a carved bell."""
    cx, cy = 40.0, 16.0
    for y in range(0, 16):
        for x in range(8, 72):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            outer = (dx / 32.0) ** 2 + (dy / 16.0) ** 2 <= 1.0
            inner = (dx / 24.0) ** 2 + (dy / 10.0) ** 2 <= 1.0
            if outer and not inner:
                ang = math.atan2(-dy, dx)
                seg = int(ang / (math.pi / 9.0))
                joint = abs(ang - (seg + 0.5) * math.pi / 9.0) > math.pi / 9.0 * 0.40
                col = "night" if joint else ("stone" if (seg % 2 == 0 and dx < 0) else "mauve")
                c.set(x, y, col)
            elif inner:
                c.set(x, y, "night")
    # outer moulding line and the shadow under the arch
    for x in range(8, 72):
        for y in range(0, 16):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            r = (dx / 32.0) ** 2 + (dy / 16.0) ** 2
            if 0.90 <= r <= 1.0:
                c.set(x, y, "stone" if dx < 0 else "mauve")
            ri = (dx / 24.0) ** 2 + (dy / 10.0) ** 2
            if 0.84 <= ri <= 1.0 and dy < 0:
                c.set(x, y, "void")
    # keystone
    c.rect(37, 0, 6, 6, "stone")
    c.vline(42, 0, 5, "mauve")
    c.hline(37, 42, 5, "night")
    c.set(39, 2, "apricot"); c.set(40, 2, "apricot")
    # the carved bell in the tympanum (relief in plum, a bronze glint)
    c.rect(38, 8, 4, 1, "plum")
    c.rect(37, 9, 6, 3, "plum")
    c.rect(36, 12, 8, 2, "plum")
    c.set(39, 14, "plum"); c.set(40, 14, "plum")
    c.set(38, 9, "apricot"); c.set(37, 12, "apricot")
    c.set(39, 7, "dusk"); c.set(40, 7, "dusk")


def _threshold(c: PCanvas) -> None:
    c.rect(8, 46, 64, 2, "mauve")
    c.hline(8, 71, 46, "stone")


def door_closed() -> Image.Image:
    c = PCanvas(DOOR_W, DOOR_H)
    _arch(c)
    # two oak leaves, iron-strapped, bronze-studded
    for lx in (16, 40):
        c.rect(lx, 16, 24, 30, "wine")
        for px in range(lx + 4, lx + 24, 5):        # planks
            c.vline(px, 17, 44, "plum")
        c.box(lx, 16, 24, 30, "plum")
        c.vline(lx, 16, 45, "night" if lx == 40 else "plum")
        for sy in (21, 38):                          # straps
            c.rect(lx + 1, sy, 22, 3, "dusk")
            c.hline(lx + 1, lx + 22, sy, "mauve")
            c.hline(lx + 1, lx + 22, sy + 2, "night")
            for sx in range(lx + 3, lx + 23, 5):
                c.set(sx, sy + 1, "gold")
    c.vline(39, 16, 45, "night")                     # the meeting stiles
    c.vline(40, 16, 45, "void")
    # ring pulls
    for (rx, ry) in ((35, 29), (44, 29)):
        c.box(rx - 1, ry - 1, 3, 4, "apricot")
        c.set(rx - 1, ry - 1, "gold")
    c.hline(16, 63, 16, "night")                     # head of the leaves under the arch
    _pilaster(c, 0, True)
    _pilaster(c, 64, False)
    _threshold(c)
    return c.im


def door_open() -> Image.Image:
    """The leaves swung back against the jambs (seen edge-on); the doorway itself is left clear for the painted stair."""
    c = PCanvas(DOOR_W, DOOR_H)
    _arch(c)
    for lx in (16, 60):
        c.rect(lx, 16, 4, 30, "wine")
        c.vline(lx + (0 if lx == 16 else 3), 16, 45, "plum")
        c.vline(lx + (3 if lx == 16 else 0), 16, 45, "night")
        for sy in (21, 38):
            c.hline(lx, lx + 3, sy, "mauve")
            c.set(lx + 1, sy + 1, "gold")
    _pilaster(c, 0, True)
    _pilaster(c, 64, False)
    c.rect(20, 46, 40, 2, "mauve")                   # the worn threshold step inside
    c.hline(20, 59, 46, "stone")
    c.rect(8, 46, 8, 2, "mauve"); c.rect(64, 46, 8, 2, "mauve")
    return c.im


def vow_lamp() -> Image.Image:
    """Bronze bell-lantern on a stone post; a square plinth with an inset for its dungeon's colour."""
    W, H = 14, 32
    c = PCanvas(W, H)
    # plinth
    c.rect(2, 24, 10, 8, "mauve")
    c.hline(2, 11, 24, "stone")
    c.vline(2, 24, 31, "stone")
    c.hline(2, 11, 31, "night")
    c.vline(11, 25, 31, "dusk")
    c.rect(5, 26, 4, 4, "night")                     # the inset (pip drawn by the toy)
    # post
    c.rect(5, 12, 4, 12, "dusk")
    c.vline(5, 12, 23, "mauve")
    c.vline(8, 12, 23, "night")
    c.hline(4, 9, 12, "mauve")
    # cage: bell-shaped roof, bronze frame, dark glass
    c.rect(4, 2, 6, 1, "dusk"); c.rect(3, 3, 8, 1, "dusk")
    c.hline(4, 9, 2, "mauve")
    c.set(6, 1, "gold"); c.set(7, 1, "gold"); c.set(6, 0, "apricot")
    c.rect(4, 4, 6, 7, "night")
    c.vline(3, 3, 11, "apricot")
    c.vline(10, 3, 11, "wine")
    c.hline(3, 10, 11, "apricot")
    c.vline(6, 4, 10, "dusk")
    return c.finalize(W + 2, H + 2, do_outline=True, do_rim=False, align_bottom=1)


def town_pier() -> Image.Image:
    """Chime Town's gate pier: dressed stone with a stepped cap and an iron bracket (the town's grey stone)."""
    W, H = 16, 30
    c = PCanvas(W, H)
    c.rect(2, 6, 12, 24, "mauve")
    for y in (12, 18, 24):
        c.hline(2, 13, y, "dusk")
    c.vline(2, 6, 29, "stone")
    c.vline(13, 6, 29, "dusk")
    c.rect(0, 2, 16, 4, "stone")
    c.hline(0, 15, 5, "dusk")
    c.vline(15, 2, 5, "mauve")
    c.rect(4, 0, 8, 2, "mauve")
    c.hline(4, 11, 0, "stone")
    c.rect(5, 15, 6, 4, "dusk")                      # a carved town bell on the face
    c.set(7, 14, "dusk"); c.set(8, 14, "dusk")
    c.set(6, 15, "plum")
    c.hline(2, 13, 29, "night")
    return c.finalize(W + 2, H + 2, do_outline=True, do_rim=False, align_bottom=1)


def estate_pier() -> Image.Image:
    """The Manor estate's gate pier: wine brick, stone coping and a stone ball (the gardens' brick)."""
    W, H = 16, 32
    c = PCanvas(W, H)
    c.rect(2, 10, 12, 22, "wine")
    for y in range(12, 31, 3):
        c.hline(2, 13, y, "plum")
        off = 4 if (y // 3) % 2 == 0 else 1
        for x in range(2 + off, 14, 6):
            c.vline(x, y - 2, y - 1, "plum")
    c.vline(2, 10, 31, "coral")
    c.vline(13, 10, 31, "plum")
    c.rect(0, 7, 16, 3, "stone")
    c.hline(0, 15, 9, "dusk")
    c.shaded_ellipse(8, 3.5, 3.5, 3.5, "dusk", "mauve", "stone")
    c.hline(2, 13, 31, "night")
    return c.finalize(W + 2, H + 2, do_outline=True, do_rim=False, align_bottom=1)


def yew() -> Image.Image:
    """A clipped yew cone (the west bed: the graveyard road's tree), dark, lit from the top-left."""
    W, H = 12, 22
    c = PCanvas(W, H)
    for y in range(0, 18):
        half = 1 + (y * 5) // 17
        x0, x1 = 6 - half, 5 + half
        c.hline(x0, x1, y, "pine")
        c.set(x0, y, "teal")
        if y % 4 == 1:
            c.hline(x0 + 1, min(x1, x0 + 2), y, "teal")
        if y % 4 == 3 and x1 - x0 > 3:
            c.set(x1 - 1, y, "night")
    c.set(5, 0, "jade"); c.set(4, 3, "jade"); c.set(3, 8, "jade"); c.set(2, 13, "jade")
    c.hline(1, 10, 17, "night")
    c.rect(5, 18, 2, 3, "dusk")
    c.set(5, 18, "mauve")
    return c.finalize(W + 2, H + 2, do_outline=True, do_rim=False, align_bottom=1)


def rose_standard() -> Image.Image:
    """A standard rose on a stake (the east bed: the Manor's coral roses)."""
    W, H = 12, 20
    c = PCanvas(W, H)
    c.ellipse(6, 5, 5.5, 4.5, "pine")
    c.ellipse(5.5, 4.5, 4.5, 3.5, "teal")
    for (x, y) in ((3, 3), (6, 2), (8, 4), (4, 6), (7, 6), (5, 4)):
        c.set(x, y, "coral")
        c.set(x, y - 1, "rose")
    c.set(9, 5, "wine"); c.set(2, 5, "wine")
    c.vline(6, 9, 19, "dusk")
    c.vline(5, 10, 19, "plum")
    c.hline(4, 7, 19, "night")
    return c.finalize(W + 2, H + 2, do_outline=True, do_rim=False, align_bottom=1)


def build_forecourt() -> list[tuple[str, str, list[PropDef]]]:
    props: list[PropDef] = [
        static_prop("door_closed", door_closed(), anchor=(40, 47), role="landmark", placement="bf_belfry_door sprite"),
        static_prop("door_open", door_open(), anchor=(40, 47), role="landmark", placement="bf_belfry_door sprite, open"),
        static_prop("vow_lamp", vow_lamp(), anchor=(8, 32), role="landmark", placement="bf_vow_lamp sprite"),
        static_prop("town_pier", town_pier(), anchor=(9, 31), placement="the road to Chime Town, either side"),
        static_prop("estate_pier", estate_pier(), anchor=(9, 33), placement="the road to the Manor gardens"),
        static_prop("yew", yew(), anchor=(7, 23), placement="the west bed (the graveyard road's side)"),
        static_prop("rose_standard", rose_standard(), anchor=(7, 21), placement="the east bed (the Manor's side)"),
    ]
    return [("belfry_forecourt", "Belfry Forecourt", props)]


if __name__ == "__main__":
    for sheet_id, title, props in build_forecourt():
        meta = pack_atlas(sheet_id, title, props)
        if len(sys.argv) > 1:
            out = Path(sys.argv[1])
            out.mkdir(parents=True, exist_ok=True)
            bg = Image.new("RGBA", (240, 56), (61, 44, 92, 255))
            x = 4
            for p in props:
                im = p.frames[0]
                bg.alpha_composite(im, (x, 52 - im.height))
                x += im.width + 4
            bg.resize((bg.width * 4, bg.height * 4), Image.NEAREST).save(out / "forecourt_preview.png")
        print(sheet_id, len(props), meta["sheet_size"])
