"""Draped Choir Parlour kit (sheet `manor_choir`, room 1:manor_r6): the loft organ, a choir stall, music stands, the
fork rack, a concert harp, audience chairs and the snapped tuning fork on its cushion (the choir's clue).

Night interior, Last Light palette. Light from the upper left: lit edges top/left, `night` shadow side right/bottom.
The drapes and the tuning forks that answer song are drawn by their toys (choir_drape_draw.gd, choir_fork_draw.gd).
Run (writes luxel/art/props/manor_choir.{png,json}; a 4x preview goes to argv[1] if given):
  uv run --no-project --with pillow --with numpy python -m tools.epic.themes.props.sets_manor_choir [preview_dir]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

from .draw_kit import PCanvas, PropDef, pack_atlas, static_prop


def organ_pipes() -> Image.Image:
    """A small pipe-organ case for the back of the loft: a dark oak case, a gilt crest, a fan of pewter pipes
    (stone/mauve, lit on the left, shaded right) with dark mouths, tallest in the middle."""
    W, H = 44, 46
    c = PCanvas(W, H)
    # case: side towers and base
    c.rect(0, 14, 5, 32, "plum")
    c.vline(0, 14, 45, "wine")
    c.vline(4, 14, 45, "night")
    c.rect(39, 14, 5, 32, "dusk")
    c.vline(39, 14, 45, "plum")
    c.vline(43, 14, 45, "night")
    for x0 in (0, 39):
        c.rect(x0, 11, 5, 3, "wine")
        c.hline(x0, x0 + 4, 11, "apricot")
        c.set(x0 + 2, 10, "gold")
    c.rect(5, 32, 34, 14, "plum")
    c.hline(5, 38, 32, "wine")
    c.hline(5, 38, 33, "apricot")
    c.rect(7, 36, 30, 8, "dusk")
    c.box(7, 36, 30, 8, "night")
    c.hline(8, 35, 37, "plum")
    c.hline(5, 38, 45, "night")
    # pipes, tallest in the middle; each 3 px: lit, mid, shade; a dark mouth 5 px above the base
    heights = [12, 16, 20, 24, 28, 30, 28, 24, 20, 16, 12]
    for i, h in enumerate(heights):
        x = 6 + i * 3
        top = 32 - h
        c.vline(x, top, 31, "stone")
        c.vline(x + 1, top, 31, "mauve")
        c.vline(x + 2, top, 31, "dusk")
        c.set(x, top, "cream")
        c.set(x + 1, top, "stone")
        c.hline(x, x + 2, 27, "night")      # the pipe mouth
        c.set(x + 1, 26, "night")
    # gilt crest across the pipe feet
    c.hline(5, 38, 31, "gold")
    return c.finalize(W + 2, H + 2, do_rim=False)


def choir_stall() -> Image.Image:
    """A carved oak choir stall seen from the front: a tall panelled back with a gilt rail, a seat, two scrolled ends."""
    W, H = 36, 22
    c = PCanvas(W, H)
    c.rect(2, 2, 32, 11, "plum")             # back panel
    c.hline(2, 33, 2, "apricot")
    c.hline(2, 33, 3, "wine")
    for px in range(4, 32, 7):
        c.rect(px, 5, 5, 6, "dusk")
        c.hline(px, px + 4, 5, "night")
        c.vline(px + 4, 5, 10, "night")
        c.set(px + 2, 7, "wine")
    c.rect(2, 13, 32, 4, "wine")             # seat
    c.hline(2, 33, 13, "rose")
    c.hline(2, 33, 16, "plum")
    c.rect(2, 17, 32, 3, "night")            # under the seat
    for ex in (0, 33):                        # scrolled ends
        c.rect(ex, 0, 3, 20, "plum")
        c.vline(ex, 0, 19, "wine" if ex == 0 else "dusk")
        c.set(ex + 1, 0, "gold")
        c.set(ex + 1, 1, "apricot")
    return c.finalize(W + 2, H + 2, do_rim=False)


def music_stand(tilt: int) -> Image.Image:
    """An iron music stand with an open score (cream pages, faint staff lines); `tilt` shifts the desk a pixel."""
    W, H = 14, 24
    c = PCanvas(W, H)
    c.vline(7, 9, 20, "night")               # shaft
    c.vline(6, 9, 20, "mauve")
    c.line(6, 20, 2, 23, "night")            # tripod
    c.line(7, 20, 11, 23, "night")
    c.set(6, 21, "dusk")
    # desk with the score
    x0 = 1 + tilt
    c.rect(x0, 2, 12, 8, "night")
    c.rect(x0 + 1, 2, 5, 7, "cream")
    c.rect(x0 + 6, 2, 5, 7, "ice")
    c.vline(x0 + 6, 2, 8, "stone")
    for yy in (3, 5, 7):
        c.hline(x0 + 1, x0 + 4, yy, "stone")
        c.hline(x0 + 7, x0 + 10, yy, "sky")
    c.set(x0 + 3, 4, "night")
    c.set(x0 + 8, 6, "night")
    c.hline(x0, x0 + 11, 9, "dusk")          # ledge
    return c.finalize(W + 2, H + 2, do_rim=False)


def fork_rack() -> Image.Image:
    """The choir's wall rack: an oak board on two brackets holding five tuning forks from tall to small."""
    W, H = 30, 26
    c = PCanvas(W, H)
    c.rect(0, 16, 30, 4, "plum")              # shelf board
    c.hline(0, 29, 16, "apricot")
    c.hline(0, 29, 19, "night")
    for bx in (3, 25):
        c.rect(bx, 20, 2, 5, "dusk")
        c.set(bx, 20, "plum")
    for i, h in enumerate([14, 12, 10, 8, 7]):
        x = 3 + i * 5
        top = 15 - h
        c.vline(x, top, 13, "gold")
        c.vline(x + 2, top, 13, "apricot")
        c.hline(x, x + 2, 13, "apricot")
        c.vline(x + 1, 14, 15, "gold")
        c.set(x, top, "cream")
    return c.finalize(W + 2, H + 2, do_rim=False)


def harp() -> Image.Image:
    """A concert harp: a gilt column and crown, a curved neck, a wine soundboard and cream strings."""
    W, H = 20, 34
    c = PCanvas(W, H)
    c.rect(1, 2, 3, 30, "gold")               # column
    c.vline(1, 2, 31, "cream")
    c.vline(3, 2, 31, "apricot")
    c.rect(0, 0, 5, 3, "apricot")             # crown
    c.hline(0, 4, 0, "gold")
    for x in range(4, 18):                    # neck curve
        y = 2 + (x - 4) * (x - 4) // 20
        c.set(x, y, "gold")
        c.set(x, y + 1, "apricot")
    for x in range(14, 19):                   # soundboard (diagonal)
        pass
    c.line(17, 12, 6, 31, "wine")
    c.line(18, 12, 7, 31, "plum")
    c.line(18, 13, 8, 31, "night")
    for x in range(5, 17, 2):                 # strings: from the neck down to the soundboard
        top = 3 + (x - 4) * (x - 4) // 20 + 1
        bot = 31 - int((x - 6) * 19 / 11)
        bot = max(top + 2, min(31, bot))
        c.vline(x, top, bot, "cream" if x % 4 == 1 else "stone")
    c.rect(0, 31, 10, 3, "plum")              # base
    c.hline(0, 9, 31, "apricot")
    c.hline(0, 9, 33, "night")
    return c.finalize(W + 2, H + 2, do_rim=False)


def audience_chair(flip: bool) -> Image.Image:
    """A small gilt chair seen from behind (it faces the loft): a velvet back pad, a gilt frame, splayed legs."""
    W, H = 12, 16
    c = PCanvas(W, H)
    c.rect(1, 0, 10, 9, "apricot")            # frame
    c.hline(1, 10, 0, "gold")
    c.rect(2, 1, 8, 7, "wine")                # back pad
    c.vline(2, 1, 7, "rose")
    c.vline(9, 1, 7, "plum")
    c.rect(1, 9, 10, 2, "plum")               # seat edge seen past the back
    c.hline(1, 10, 9, "wine")
    for lx in (1, 10):
        c.vline(lx, 11, 15, "apricot")
    c.set(1, 15, "plum")
    c.set(10, 15, "plum")
    im = c.finalize(W + 2, H + 2, do_rim=False)
    return im.transpose(Image.FLIP_LEFT_RIGHT) if flip else im


def snapped_fork() -> Image.Image:
    """The choir's evidence: a velvet cushion with a tuning fork snapped at the stem, the broken tine lying apart."""
    W, H = 18, 10
    c = PCanvas(W, H)
    c.rect(1, 3, 16, 6, "wine")
    c.hline(2, 15, 3, "rose")
    c.hline(1, 16, 8, "plum")
    for tx in (1, 16):
        c.set(tx, 3, "gold")
        c.set(tx, 8, "apricot")
    c.vline(6, 1, 6, "gold")                  # the standing half: one tine and the stem stub
    c.vline(7, 1, 6, "apricot")
    c.hline(6, 9, 6, "apricot")
    c.set(6, 1, "cream")
    c.line(10, 4, 14, 2, "gold")              # the snapped-off tine lying on the cushion
    c.set(14, 2, "cream")
    c.set(10, 5, "night")
    return c.finalize(W + 2, H + 2, do_rim=False)


def build_choir() -> list[tuple[str, str, list[PropDef]]]:
    props: list[PropDef] = [
        static_prop("organ_pipes", organ_pipes(), role="landmark", placement="back of the choir loft"),
        static_prop("choir_stall", choir_stall(), placement="choir loft"),
        static_prop("music_stand_a", music_stand(0), placement="by a bell or fork"),
        static_prop("music_stand_b", music_stand(1), placement="by a bell or fork"),
        static_prop("fork_rack", fork_rack(), placement="against a north wall"),
        static_prop("concert_harp", harp(), placement="parlour corner"),
        static_prop("audience_chair_a", audience_chair(False), placement="rows facing the loft"),
        static_prop("audience_chair_b", audience_chair(True), placement="rows facing the loft"),
        static_prop("snapped_fork", snapped_fork(), placement="beside the choir clue"),
    ]
    return [("manor_choir", "Draped Choir Parlour", props)]


if __name__ == "__main__":
    for sheet_id, title, props in build_choir():
        meta = pack_atlas(sheet_id, title, props)
        if len(sys.argv) > 1:
            out = Path(sys.argv[1])
            out.mkdir(parents=True, exist_ok=True)
            bg = Image.new("RGBA", (260, 60), (61, 44, 92, 255))
            x = 4
            for p in props:
                im = p.frames[0]
                bg.alpha_composite(im, (x, 56 - im.height))
                x += im.width + 4
            bg.resize((bg.width * 4, bg.height * 4), Image.NEAREST).save(out / "choir_preview.png")
        print(sheet_id, len(props), meta["sheet_size"])
