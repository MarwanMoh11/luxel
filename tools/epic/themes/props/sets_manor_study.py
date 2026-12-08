"""Fireplace Study kit (sheet `manor_study`, room 1:manor_r8): the great hearth, the iron fire screen that belongs in
front of it, the Coral Steward's portrait and coat (Clue #3), and the study's furniture.

Night interior lit by one fire. Light comes from the hearth on the north wall, so fire-facing (top) edges take an
apricot or gold rim and the far sides fall to night. Last Light palette only.
The hearth's firebox is left dark: luxel/islands/1/manor/mn_hearth.gd draws the flames and embers into it (its fire
point is the firebox's bottom centre, the sprite's anchor). The fire screen is drawn by mn_fire_screen.gd, which lights
its lattice (the centre leaf) when it stands on the hearthstone.
Run (writes luxel/art/props/manor_study.{png,json}; a 4x preview goes to argv[1] if given):
  uv run --no-project --with pillow --with numpy python -m tools.epic.themes.props.sets_manor_study [preview_dir]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

from .draw_kit import PCanvas, PropDef, pack_atlas, static_prop


# ----------------------------------------------------------------------------------------------- the great hearth
def great_hearth() -> Image.Image:
    """Chimney-breast fireplace, 48 x 46. Stone surround with a carved oak mantel; the firebox (x 17..30, y 33..45) is an
    open dark throat with an iron fireback and andirons. Bottom centre (24, 45) is the fire point."""
    W, H = 48, 46
    c = PCanvas(W, H)
    # chimney breast: dressed stone courses rising behind the mantel (we see its face)
    c.rect(4, 0, 40, 18, "dusk")
    for y in range(0, 18, 6):
        c.hline(4, 43, y, "night")
        off = 0 if (y // 6) % 2 == 0 else 6
        for x in range(4 + off, 44, 12):
            c.vline(x, y + 1, min(17, y + 5), "night")
        c.hline(5, 42, y + 1, "plum")                      # lit top of each course
    c.vline(4, 0, 17, "plum")
    c.vline(43, 0, 17, "night")
    # mantel shelf: carved oak, lit from below by the fire
    c.rect(1, 18, 46, 5, "plum")
    c.hline(1, 46, 18, "wine")
    c.hline(0, 47, 19, "coral")
    c.hline(1, 46, 22, "night")
    for x in range(4, 44, 6):                              # dentil carving under the shelf
        c.set(x, 21, "dusk")
        c.set(x + 1, 21, "dusk")
    # stone surround: two pilasters with capitals, a lintel with a keystone
    for x0 in (5, 35):
        c.rect(x0, 23, 8, 23, "mauve")
        c.vline(x0, 23, 45, "stone")
        c.vline(x0 + 7, 23, 45, "dusk")
        c.hline(x0, x0 + 7, 23, "stone")
        c.hline(x0, x0 + 7, 25, "dusk")                    # capital
        c.hline(x0 + 1, x0 + 6, 44, "dusk")                # plinth
        c.hline(x0, x0 + 7, 45, "night")
        for y in range(28, 43, 5):                         # fluting
            c.vline(x0 + 3, y, y + 3, "dusk")
            c.vline(x0 + 4, y, y + 3, "stone")
    c.rect(13, 23, 22, 9, "mauve")                         # lintel
    c.hline(13, 34, 23, "stone")
    c.hline(13, 34, 31, "dusk")
    c.rect(22, 24, 4, 5, "stone")                          # keystone
    c.hline(22, 25, 28, "dusk")
    c.set(23, 26, "apricot")                               # a gilt bell boss on the keystone (the Bellmaker's mark)
    c.set(24, 26, "gold")
    c.set(23, 27, "coral")
    c.set(24, 27, "apricot")
    # the firebox throat: void at the back, a cast-iron fireback with a sunburst, soot round the opening
    c.rect(13, 32, 22, 14, "night")
    c.rect(15, 33, 18, 13, "void")
    c.rect(18, 34, 12, 7, "night")                         # fireback plate
    c.box(18, 34, 12, 7, "dusk")
    for (x, y) in ((24, 35), (21, 37), (27, 37), (24, 39), (22, 35), (26, 35)):
        c.set(x, y, "plum")
    c.hline(13, 34, 32, "void")                            # soot shadow under the lintel
    # andirons: two brass firedogs either side of the grate
    for x in (15, 32):
        c.vline(x, 40, 45, "plum")
        c.set(x, 39, "gold")
        c.set(x, 40, "apricot")
        c.hline(x - 1, x + 1, 45, "night")
    c.hline(16, 31, 44, "dusk")                            # grate bars
    c.hline(16, 31, 45, "night")
    # mantel ornaments: a bracket clock in the middle, candlesticks at the ends
    c.rect(21, 12, 6, 6, "plum")
    c.box(21, 12, 6, 6, "night")
    c.rect(22, 13, 4, 4, "cream")
    c.set(23, 14, "night")
    c.set(24, 15, "night")
    c.set(23, 15, "night")
    c.hline(22, 25, 11, "apricot")
    c.set(23, 10, "gold")
    for x in (6, 41):
        c.vline(x, 13, 17, "gold")
        c.hline(x - 1, x + 1, 17, "apricot")
        c.vline(x, 10, 12, "cream")
        c.set(x, 9, "apricot")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


# ----------------------------------------------------------------------------------------------- the fire screen
def fire_screen() -> Image.Image:
    """Three-leaf folding fire screen, 22 x 26: a tall arched centre leaf and two shorter side leaves folded back on
    brass hinges, each an iron frame filled with an open lattice you can see the floor through (a crate is solid; a
    screen is not), on little scroll feet. The centre leaf's crest carries the Bellmaker's bell in brass.
    Anchor is the bottom centre; the centre leaf's lattice (x 7..14, y 4..21) is where mn_fire_screen.gd lights the
    fire through it."""
    W, H = 22, 26
    c = PCanvas(W, H)

    def lattice(x0: int, x1: int, y0: int, y1: int, col: str) -> None:
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if (x + y) % 3 == 0 or (x - y) % 3 == 0:
                    c.set(x, y, col)

    # side leaves, folded back (shorter, in shade): left x 1..5, right x 16..20; tops slant down away from the centre
    for (xa, xb, outer) in ((1, 5, 1), (16, 20, 20)):
        lattice(xa + 1, xb - 1, 8, 21, "night")
        c.vline(outer, 8, 22, "night")
        c.hline(xa, xb, 22, "night")
        for x in range(xa, xb + 1):
            top = 7 if x in (5, 16) else (8 if x in (4, 17) else 9 if x in (2, 3, 18, 19) else 9)
            c.set(x, top, "night")
        c.set(outer, 9, "plum")
        c.set(outer, 23, "night")
        c.set(outer + (-1 if outer == 1 else 1), 24, "night")
    # centre leaf: arched iron frame, open lattice
    lattice(7, 14, 4, 21, "night")
    c.vline(6, 4, 22, "night")
    c.vline(15, 4, 22, "night")
    c.hline(6, 15, 22, "night")
    c.hline(7, 14, 3, "night")
    c.hline(8, 13, 2, "night")
    c.hline(9, 12, 1, "night")
    c.hline(8, 13, 3, "apricot")                           # brass edging along the arch
    c.set(7, 4, "apricot")
    c.set(14, 4, "apricot")
    c.vline(7, 5, 20, "plum")                              # the lit inner edge of the left stile
    c.hline(7, 14, 12, "night")                            # mid rail
    c.set(10, 12, "gold")
    c.set(11, 12, "apricot")
    c.rect(10, 0, 2, 1, "gold")                            # the Bellmaker's bell on the crest
    c.set(10, 1, "apricot")
    c.set(11, 1, "coral")
    # lit frame faces and a brass mid rail, so the screen stands out from the dark parquet at 1x (compete WP5b: it read
    # as a black patch with the push brackets round it); the lattice stays dark, you see the floor through it
    c.vline(6, 5, 21, "mauve")
    c.vline(1, 10, 21, "dusk")
    c.vline(16, 9, 21, "dusk")
    c.hline(7, 14, 12, "apricot")
    c.set(10, 12, "gold")
    c.hline(7, 14, 21, "plum")
    # brass hinges where the leaves fold
    for y in (9, 19):
        c.set(5, y, "gold")
        c.set(16, y, "gold")
    # scroll feet and castors under the centre leaf
    for (x, d) in ((6, -1), (15, 1)):
        c.vline(x, 23, 24, "night")
        c.set(x + d, 24, "night")
        c.set(x, 25, "apricot")
    return c.finalize(W + 2, H + 2, do_outline=False, do_rim=False, align_bottom=1)


# ----------------------------------------------------------------------------------------------- the Coral Steward
def steward_portrait() -> Image.Image:
    """The Coral Steward, 22 x 26: a sleek man in a coral coat, one eyebrow up, in a heavy coral-and-gold frame."""
    W, H = 22, 26
    c = PCanvas(W, H)
    c.rect(0, 0, 22, 26, "coral")
    c.box(0, 0, 22, 26, "wine")
    c.box(1, 1, 20, 24, "gold")
    c.rect(3, 3, 16, 20, "deep")
    c.rect(3, 3, 16, 6, "night")                           # dark varnish at the top
    # coat and shoulders
    c.rect(5, 15, 12, 8, "coral")
    c.rect(5, 15, 2, 8, "wine")
    c.rect(15, 15, 2, 8, "wine")
    c.vline(10, 16, 22, "cream")                           # shirt front
    c.vline(11, 16, 22, "stone")
    c.set(10, 18, "gold")
    c.set(10, 20, "gold")
    # head: slicked hair, a knowing eye
    c.rect(8, 8, 6, 7, "apricot")
    c.hline(8, 13, 8, "night")
    c.hline(8, 13, 9, "dusk")
    c.set(8, 10, "dusk")
    c.set(9, 11, "night")
    c.set(12, 11, "night")
    c.set(12, 10, "night")                                 # the raised brow
    c.set(11, 13, "wine")
    c.hline(10, 12, 13, "coral")
    c.vline(8, 11, 14, "coral")
    # corner rosettes
    for (x, y) in ((1, 1), (20, 1), (1, 24), (20, 24)):
        c.set(x, y, "cream")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def steward_coat() -> Image.Image:
    """Clue #3, 18 x 30: the steward's coral-hemmed tailcoat on a valet stand; brass dust on the hem, a cut rope coiled
    at the stand's foot."""
    W, H = 18, 30
    c = PCanvas(W, H)
    # valet stand: a turned post on a cross foot
    c.vline(8, 2, 27, "plum")
    c.vline(9, 2, 27, "dusk")
    c.hline(4, 13, 28, "plum")
    c.hline(5, 12, 29, "night")
    c.rect(7, 0, 4, 2, "wine")                             # hanger knob
    c.set(8, 0, "apricot")
    # shoulders on the hanger and the coat body
    c.hline(3, 14, 3, "night")
    c.rect(3, 4, 12, 15, "wine")
    c.rect(4, 4, 3, 15, "coral")                           # lit lapel side (fire to the north-east)
    c.vline(3, 4, 18, "plum")
    c.vline(14, 4, 18, "plum")
    c.vline(9, 4, 18, "plum")                              # front opening
    c.set(10, 7, "gold")
    c.set(10, 10, "gold")
    c.set(10, 13, "gold")
    # tails and the coral hem, brass dust caught in it
    c.rect(4, 19, 4, 5, "wine")
    c.rect(10, 19, 4, 5, "wine")
    c.hline(4, 7, 23, "coral")
    c.hline(10, 13, 23, "coral")
    c.hline(4, 7, 24, "rose")
    c.hline(10, 13, 24, "rose")
    for (x, y) in ((5, 22), (7, 24), (11, 23), (13, 22), (6, 21)):
        c.set(x, y, "gold")
    # the cut rope: a coil with one frayed end
    c.rect(11, 26, 5, 3, "apricot")
    c.hline(12, 14, 26, "stone")
    c.set(13, 27, "plum")
    c.hline(11, 15, 28, "coral")
    c.set(16, 27, "apricot")
    c.set(17, 26, "stone")                                 # frayed, cut clean
    c.set(17, 27, "gold")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


# ----------------------------------------------------------------------------------------------- furniture
def wingback(lit_left: bool) -> Image.Image:
    """A wingback armchair seen from behind (it faces the fire), 20 x 22: buttoned wine velvet, wings, turned feet."""
    W, H = 20, 22
    c = PCanvas(W, H)
    c.rect(2, 2, 16, 14, "wine")
    c.rect(0, 4, 3, 12, "plum")                            # wings
    c.rect(17, 4, 3, 12, "plum")
    c.hline(3, 16, 1, "coral")                             # fire-lit crown of the back
    c.hline(4, 15, 0, "apricot")
    c.hline(0, 2, 3, "coral")
    c.hline(17, 19, 3, "coral")
    for y in (5, 9, 13):                                   # buttons
        for x in (6, 10, 14):
            c.set(x - (1 if y == 9 else 0), y, "plum")
    c.rect(2, 16, 16, 3, "plum")                           # seat apron (the back of it)
    c.hline(2, 17, 16, "night")
    c.hline(2, 17, 18, "night")
    for x in (3, 16):
        c.vline(x, 19, 21, "night")
        c.set(x, 21, "apricot")
    if not lit_left:
        c.im = c.im.transpose(Image.FLIP_LEFT_RIGHT)
        c.px = c.im.load()
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def writing_desk() -> Image.Image:
    """The steward's writing desk, 36 x 24: a dark kneehole desk, an open ledger, an inkwell and quill, a cold candle."""
    W, H = 36, 24
    c = PCanvas(W, H)
    c.rect(0, 6, 36, 4, "plum")                            # top
    c.hline(0, 35, 6, "wine")
    c.hline(0, 35, 9, "night")
    c.rect(1, 10, 11, 13, "plum")                          # pedestals
    c.rect(24, 10, 11, 13, "plum")
    c.rect(12, 10, 12, 3, "dusk")                          # kneehole apron
    c.vline(1, 10, 22, "wine")
    c.vline(24, 10, 22, "wine")
    for x0 in (1, 24):
        for y in (13, 17):
            c.hline(x0 + 2, x0 + 8, y, "night")
            c.set(x0 + 5, y + 1, "gold")                   # drawer pulls
        c.hline(x0, x0 + 10, 22, "night")
    # ledger open on the top, a ruled page lit by the fire
    c.rect(9, 3, 14, 5, "cream")
    c.vline(16, 3, 7, "stone")
    for y in (4, 6):
        c.hline(10, 14, y, "stone")
        c.hline(18, 21, y, "stone")
    c.set(19, 5, "coral")                                  # a coral seal on the page
    # inkwell + quill, candle
    c.rect(26, 3, 3, 3, "night")
    c.set(27, 2, "deep")
    c.line(28, 2, 31, -1, "cream")
    c.vline(4, 1, 5, "cream")
    c.set(4, 0, "night")
    c.hline(3, 5, 6, "apricot")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def wardrobe() -> Image.Image:
    """The steward's wardrobe, 30 x 40: tall plum doors with brass pulls, a carved cornice."""
    W, H = 30, 40
    c = PCanvas(W, H)
    c.rect(0, 0, 30, 4, "wine")
    c.hline(0, 29, 0, "coral")
    c.hline(0, 29, 3, "night")
    c.rect(1, 4, 28, 34, "plum")
    c.vline(14, 5, 36, "night")
    c.vline(15, 5, 36, "dusk")
    for x0 in (3, 17):
        c.box(x0, 7, 10, 26, "dusk")
        c.box(x0 + 2, 9, 6, 22, "night")
        c.vline(x0, 7, 32, "wine")
    c.set(12, 20, "gold")
    c.set(17, 20, "gold")
    c.hline(0, 29, 38, "night")
    c.set(2, 39, "night")
    c.set(27, 39, "night")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def side_table() -> Image.Image:
    """A small round table with a brass key dish, 14 x 14 (the Balcony Key sits on it)."""
    W, H = 14, 14
    c = PCanvas(W, H)
    c.ellipse(7, 3, 7, 3, "plum")
    c.hline(2, 11, 1, "wine")
    c.hline(1, 12, 5, "night")
    c.ellipse(7, 3, 3, 1.2, "apricot")                    # the key dish
    c.vline(6, 6, 12, "plum")
    c.vline(7, 6, 12, "dusk")
    c.hline(3, 10, 13, "night")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def fire_irons() -> Image.Image:
    """Poker, tongs and shovel on a brass stand, 9 x 24."""
    W, H = 9, 24
    c = PCanvas(W, H)
    c.vline(4, 3, 21, "night")
    c.hline(1, 7, 3, "apricot")
    c.set(4, 2, "gold")
    c.vline(2, 4, 20, "dusk")                              # poker
    c.set(2, 21, "plum")
    c.vline(6, 4, 19, "dusk")                              # shovel
    c.rect(5, 19, 3, 3, "night")
    c.hline(1, 7, 22, "apricot")
    c.hline(2, 6, 23, "night")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def coal_scuttle() -> Image.Image:
    """A brass coal scuttle, 12 x 10."""
    W, H = 12, 10
    c = PCanvas(W, H)
    c.rect(1, 3, 10, 6, "apricot")
    c.hline(1, 10, 3, "gold")
    c.rect(2, 2, 8, 2, "night")                            # coal
    c.set(4, 2, "dusk")
    c.vline(10, 4, 8, "coral")
    c.hline(1, 10, 9, "night")
    c.set(0, 2, "apricot")
    c.set(11, 2, "apricot")
    c.hline(1, 10, 0, "plum")                              # handle
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def globe() -> Image.Image:
    """A library globe on a tripod stand, 16 x 24."""
    W, H = 16, 24
    c = PCanvas(W, H)
    c.shaded_ellipse(8, 7, 6, 6, "deep", "blue", "sky")
    c.set(6, 5, "teal")
    c.set(7, 5, "jade")
    c.set(9, 8, "teal")
    c.set(10, 9, "jade")
    c.set(5, 8, "teal")
    c.vline(1, 3, 11, "apricot")                           # brass meridian
    c.set(2, 2, "apricot")
    c.set(2, 12, "apricot")
    c.hline(3, 13, 14, "apricot")
    c.vline(8, 14, 20, "plum")
    c.line(8, 20, 3, 23, "plum")
    c.line(8, 20, 13, 23, "plum")
    c.vline(8, 20, 23, "dusk")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def console_table() -> Image.Image:
    """A hall console with a vase of dried roses, 26 x 22."""
    W, H = 26, 22
    c = PCanvas(W, H)
    c.rect(0, 10, 26, 3, "plum")
    c.hline(0, 25, 10, "wine")
    c.hline(0, 25, 12, "night")
    for x in (2, 23):
        c.vline(x, 13, 21, "plum")
        c.set(x, 21, "night")
    c.hline(3, 22, 16, "dusk")                             # stretcher
    c.rect(10, 4, 6, 6, "deep")                            # vase
    c.hline(11, 14, 3, "blue")
    c.vline(10, 5, 8, "blue")
    for (x, y, col) in ((9, 1, "rose"), (12, 0, "wine"), (15, 1, "rose"), (11, 2, "plum"), (14, 2, "plum"),
                        (8, 3, "wine"), (17, 2, "wine")):
        c.set(x, y, col)
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def build_study() -> list[tuple[str, str, list[PropDef]]]:
    gh = great_hearth()
    props: list[PropDef] = [
        static_prop("great_hearth", gh, anchor=(25, 46), role="landmark", placement="north wall; anchor = fire point"),
        static_prop("fire_screen", fire_screen(), anchor=(12, 26), role="landmark", placement="mn_fire_screen sprite"),
        static_prop("steward_portrait", steward_portrait(), anchor=(12, 26), role="landmark", placement="over the mantel"),
        static_prop("steward_coat", steward_coat(), anchor=(10, 30), role="landmark", placement="mn_steward_coat sprite"),
        static_prop("wingback_l", wingback(True), anchor=(11, 22), placement="faces the fire"),
        static_prop("wingback_r", wingback(False), anchor=(11, 22), placement="faces the fire"),
        static_prop("writing_desk", writing_desk(), anchor=(19, 24), role="landmark", placement="the steward's desk"),
        static_prop("wardrobe", wardrobe(), anchor=(16, 40), placement="closet wall"),
        static_prop("side_table", side_table(), anchor=(8, 14), placement="the key's table"),
        static_prop("fire_irons", fire_irons(), anchor=(5, 24), placement="beside the hearth"),
        static_prop("coal_scuttle", coal_scuttle(), anchor=(7, 10), placement="beside the hearth"),
        static_prop("globe", globe(), anchor=(9, 24), placement="study corner"),
        static_prop("console_table", console_table(), anchor=(14, 22), placement="hall wall"),
    ]
    return [("manor_study", "Fireplace Study", props)]


if __name__ == "__main__":
    for sheet_id, title, props in build_study():
        meta = pack_atlas(sheet_id, title, props)
        if len(sys.argv) > 1:
            out = Path(sys.argv[1])
            out.mkdir(parents=True, exist_ok=True)
            bg = Image.new("RGBA", (330, 64), (61, 44, 92, 255))
            x = 4
            for p in props:
                im = p.frames[0]
                bg.alpha_composite(im, (x, 60 - im.height))
                x += im.width + 4
            bg.resize((bg.width * 4, bg.height * 4), Image.NEAREST).save(out / "study_preview.png")
        print(sheet_id, len(props), meta["sheet_size"])
