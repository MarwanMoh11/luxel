"""Banquet Screen Hall kit (sheet `manor_banquet`, room 1:manor_r2): the long banquet table laid for a dinner nobody
ate, the dinner gong (a Dusk bell) in its carved frame, the arch in the carved hall screen, the sideboard, the servants'
plate rack, and the vestibule's coat stand and console.

Night interior with no fire: the only light is the butlers' lamps, so props keep a cool night base with gold kept for
brass. The Manor's woods (plum, wine, dusk), gold for brass, coral kept for the Coral Steward (not used here).
The gong's disc is its own prop (`gong_disc`) so luxel/islands/1/manor_r2/mn2_gong.gd can swing it.
Run (writes luxel/art/props/manor_banquet.{png,json}; a 4x preview goes to argv[1] if given):
  uv run --no-project --with pillow --with numpy python -m tools.epic.themes.props.sets_manor_banquet [preview_dir]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

from .draw_kit import PCanvas, PropDef, pack_atlas, static_prop


def banquet_table() -> Image.Image:
    """The long table, 84 x 36: four chair backs behind, a pale cloth laid with plates, two cold candelabra and a
    silver tureen, the cloth's skirt, and four chair backs in front. Its solid footprint is 80 x 24 (the toy)."""
    W, H = 84, 36
    c = PCanvas(W, H)
    xs = (11, 31, 53, 73)
    for x in xs:                                             # the far chairs: tall backs over the table
        c.rect(x - 4, 0, 9, 8, "plum")
        c.box(x - 4, 0, 9, 8, "night")
        c.rect(x - 2, 2, 5, 4, "wine")
        c.set(x, 0, "gold")
    c.rect(0, 7, W, 14, "stone")                             # the cloth
    c.hline(0, W - 1, 7, "cream")
    c.hline(0, W - 1, 20, "mauve")
    for x in xs:                                             # place settings, near and far
        for py in (10, 17):
            c.ellipse(x, py, 3, 1.4, "cream")
            c.set(x, py, "stone")
        c.set(x + 5, 9, "rose")
        c.set(x + 5, 16, "rose")
    for cx in (21, 63):                                      # cold candelabra: no flame tonight
        c.hline(cx - 3, cx + 3, 12, "gold")
        c.vline(cx, 12, 15, "apricot")
        c.hline(cx - 2, cx + 2, 15, "night")
        for dx in (-3, 0, 3):
            c.vline(cx + dx, 8, 11, "cream")
            c.set(cx + dx, 7, "dusk")
    c.ellipse(42, 13, 5, 2.6, "ice")                         # the silver tureen
    c.ellipse(42, 12, 4, 1.6, "stone")
    c.hline(39, 45, 15, "mauve")
    c.set(42, 10, "gold")
    c.rect(0, 21, W, 6, "mauve")                             # the cloth's skirt, falling in folds
    for x in range(3, W, 6):
        c.vline(x, 21, 26, "dusk")
    c.hline(0, W - 1, 26, "night")
    for x in xs:                                             # the near chairs: their backs to us
        c.rect(x - 4, 24, 9, 11, "plum")
        c.box(x - 4, 24, 9, 11, "night")
        c.rect(x - 2, 26, 5, 6, "wine")
        c.vline(x, 27, 30, "plum")
        c.set(x - 4, 24, "gold")
        c.set(x + 4, 24, "gold")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def sideboard() -> Image.Image:
    """The serving sideboard, 48 x 24: a plum cabinet, silver salvers and a cold candlestick on top, brass pulls."""
    W, H = 48, 24
    c = PCanvas(W, H)
    c.rect(0, 9, W, 4, "wine")
    c.hline(0, W - 1, 9, "rose")
    c.hline(0, W - 1, 12, "night")
    c.rect(1, 13, W - 2, 10, "plum")
    for x0 in (2, 17, 32):
        c.box(x0, 14, 14, 7, "night")
        c.set(x0 + 7, 17, "gold")
    c.hline(0, W - 1, 23, "night")
    c.ellipse(11, 7, 6, 2, "ice")                            # salvers
    c.ellipse(11, 7, 4, 1, "stone")
    c.ellipse(34, 7, 5, 2, "ice")
    c.rect(31, 2, 7, 4, "stone")                             # a covered dish
    c.hline(31, 37, 2, "ice")
    c.set(34, 1, "gold")
    c.vline(22, 1, 7, "gold")                                # candlestick, unlit
    c.vline(22, 0, 1, "cream")
    c.hline(20, 24, 8, "apricot")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def screen_arch() -> Image.Image:
    """The arch in the carved oak hall screen, 40 x 16: two moulded posts on the screen's face and a lintel with the
    Bellmaker's bell carved in its middle. Drawn over Wick as he walks under it."""
    W, H = 40, 16
    c = PCanvas(W, H)
    for x0 in (0, 34):
        c.rect(x0, 0, 6, 16, "plum")
        c.vline(x0, 0, 15, "night")
        c.vline(x0 + 5, 0, 15, "night")
        c.vline(x0 + 2, 3, 14, "wine")
        c.hline(x0, x0 + 5, 2, "gold")
    c.rect(6, 0, 28, 4, "plum")                              # the lintel
    c.hline(6, 33, 0, "wine")
    c.hline(6, 33, 3, "night")
    for x in range(8, 33, 4):
        c.set(x, 1, "dusk")
    c.rect(17, 0, 6, 5, "night")                             # the carved bell
    c.rect(18, 1, 4, 3, "gold")
    c.set(20, 4, "apricot")
    for x in range(6, 34):                                   # the arch's curve under the lintel
        d = abs(x - 19.5)
        if d > 9:
            c.set(x, 4, "plum")
            c.set(x, 5, "night")
        elif d > 6:
            c.set(x, 4, "night")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def gong_frame() -> Image.Image:
    """The dinner gong's frame, 26 x 32: two carved posts on feet, a crossbar with the Dusk crescent, two cords for the
    disc (drawn separately so it can swing)."""
    W, H = 26, 32
    c = PCanvas(W, H)
    for x0 in (1, 22):
        c.rect(x0, 3, 3, 27, "plum")
        c.vline(x0, 3, 29, "wine")
        c.vline(x0 + 2, 3, 29, "night")
        c.rect(x0 - 1, 29, 5, 2, "night")
        c.set(x0 + 1, 2, "gold")
    c.rect(0, 3, W, 3, "plum")                               # crossbar
    c.hline(0, W - 1, 3, "wine")
    c.hline(0, W - 1, 5, "night")
    c.rect(10, 0, 6, 5, "night")                             # the Dusk crescent on the crossbar
    c.rect(11, 1, 4, 3, "ice")
    c.rect(12, 1, 3, 2, "night")
    c.vline(9, 6, 9, "stone")                                # cords
    c.vline(16, 6, 9, "stone")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def gong_disc() -> Image.Image:
    """The gong itself, 15 x 15: hammered brass, a raised boss, a crescent stamped on the boss."""
    W, H = 15, 15
    c = PCanvas(W, H)
    c.ellipse(7, 7, 7, 7, "apricot")
    c.ellipse(7, 7, 6, 6, "gold")
    c.ellipse(7, 7, 4, 4, "apricot")
    c.ellipse(7, 7, 2, 2, "gold")
    c.set(6, 6, "dusk")
    c.set(6, 7, "dusk")
    c.set(7, 8, "dusk")
    c.set(4, 3, "cream")
    c.set(3, 4, "cream")
    c.set(10, 11, "coral")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def plate_rack() -> Image.Image:
    """The servants' plate rack on the passage wall, 32 x 20: two shelves of plates standing on edge."""
    W, H = 32, 20
    c = PCanvas(W, H)
    c.rect(0, 0, W, 20, "dusk")
    c.box(0, 0, W, 20, "plum")
    for y0 in (2, 11):
        for x in range(3, 30, 5):
            c.ellipse(x + 1, y0 + 3, 2, 3, "cream" if (x // 5) % 3 else "ice")
            c.set(x + 1, y0 + 3, "stone")
        c.hline(1, W - 2, y0 + 7, "wine")
        c.hline(1, W - 2, y0 + 8, "night")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def coat_stand() -> Image.Image:
    """The vestibule's coat stand, 12 x 30: a turned pole with brass hooks, a dark coat and a hat."""
    W, H = 12, 30
    c = PCanvas(W, H)
    c.vline(6, 2, 28, "plum")
    c.vline(5, 2, 28, "wine")
    c.hline(2, 9, 28, "night")
    c.hline(3, 8, 29, "night")
    c.set(3, 4, "gold")
    c.set(9, 4, "gold")
    c.rect(2, 5, 6, 12, "night")                             # a coat
    c.vline(2, 5, 16, "dusk")
    c.rect(6, 0, 5, 3, "dusk")                               # a hat
    c.hline(5, 11, 3, "night")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def hall_console() -> Image.Image:
    """The vestibule's half-moon console, 30 x 18: a bowl for calling cards and a cold candlestick."""
    W, H = 30, 18
    c = PCanvas(W, H)
    c.ellipse(15, 8, 14, 3, "plum")
    c.hline(2, 27, 6, "wine")
    c.hline(1, 28, 10, "night")
    c.vline(4, 11, 17, "plum")
    c.vline(25, 11, 17, "plum")
    c.vline(15, 11, 17, "dusk")
    c.ellipse(10, 6, 4, 1.4, "stone")                        # card bowl
    c.set(10, 5, "cream")
    c.vline(21, 1, 6, "gold")
    c.vline(21, 0, 1, "cream")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def build_banquet() -> list[tuple[str, str, list[PropDef]]]:
    props: list[PropDef] = [
        static_prop("banquet_table", banquet_table(), anchor=(43, 37), role="landmark", placement="the hall's centre; footprint 80 x 24 above the anchor"),
        static_prop("sideboard", sideboard(), anchor=(25, 25), placement="north wall of the sideboard bay"),
        static_prop("screen_arch", screen_arch(), anchor=(21, 17), role="landmark", placement="over the arch in the hall screen"),
        static_prop("gong_frame", gong_frame(), anchor=(14, 33), role="landmark", placement="mn2_gong sprite"),
        static_prop("gong_disc", gong_disc(), anchor=(8, 16), role="landmark", placement="mn2_gong disc"),
        static_prop("plate_rack", plate_rack(), anchor=(17, 21), placement="passage north wall"),
        static_prop("coat_stand", coat_stand(), anchor=(7, 31), placement="vestibule"),
        static_prop("hall_console", hall_console(), anchor=(16, 19), placement="vestibule wall"),
    ]
    return [("manor_banquet", "Banquet Screen Hall", props)]


if __name__ == "__main__":
    for sheet_id, title, props in build_banquet():
        meta = pack_atlas(sheet_id, title, props)
        if len(sys.argv) > 1:
            out = Path(sys.argv[1])
            out.mkdir(parents=True, exist_ok=True)
            bg = Image.new("RGBA", (300, 48), (61, 44, 92, 255))
            x = 4
            for p in props:
                im = p.frames[0]
                bg.alpha_composite(im, (x, 44 - im.height))
                x += im.width + 4
            bg.resize((bg.width * 4, bg.height * 4), Image.NEAREST).save(out / "banquet_preview.png")
        print(sheet_id, len(props), meta["sheet_size"])
