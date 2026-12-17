"""Grand Foyer kit (sheet `manor_foyer`, room 1:manor_r1): the Manor's hub.

Every prop here is one of the foyer's ways or the case it sets up:
- the three service and state doors that read open or shut without text (drawn by
  luxel/islands/1/manor_r1/mn_foyer_door.gd): the gallery-stair door (no handle on this side: it opens from the far
  side), the dumbwaiter (an empty shaft behind a brass lattice until the car is sent down), the balcony doors (two lock
  plates, lit by code when Wick holds their key). Doors stand in their wall gaps (LxDoorGapSnap rule);
- the brass door candle that stands by each way and burns only while that way is open (mn_door_candle.gd draws the
  flames into its cups);
- the servants' bell board (the case: three staff bells, one per suspect), the pantry chute's hatch (where the one-way
  chute from manor_r3 drops Wick), the stair's newel posts, and the great chandelier, cold, over the hall.
Night interior: the warm light comes from the ways that are open, so lit (top) edges take gold or apricot and the far
sides fall to night. Last Light palette only.
Run (writes luxel/art/props/manor_foyer.{png,json}; a 4x preview goes to argv[1] if given):
  uv run --no-project --with pillow --with numpy python -m tools.epic.themes.props.sets_manor_foyer [preview_dir]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

from .draw_kit import PCanvas, PropDef, pack_atlas, static_prop


# ----------------------------------------------------------------------------------------------- the great chandelier
def chandelier(f: int = 0) -> Image.Image:
    """The great chandelier, cold: a chain up out of sight, a crown ring, two tiers of brass arms with unlit candles and a
    bell-shaped boss under it (the Bellmaker's mark). 46 x 60; bottom centre is the anchor."""
    W, H = 46, 60
    c = PCanvas(W, H)
    cx = 23
    for y in range(0, 22):                                   # the chain: alternating links
        if y % 4 < 2:
            c.set(cx, y, "plum")
            c.set(cx - 1, y, "night")
        else:
            c.set(cx, y, "apricot" if y % 8 == 2 else "plum")
            c.set(cx + 1, y, "night")
    c.hline(cx - 5, cx + 5, 22, "gold")                      # crown ring and its spikes
    c.hline(cx - 5, cx + 5, 23, "apricot")
    c.hline(cx - 4, cx + 4, 24, "plum")
    for x in range(cx - 4, cx + 5, 2):
        c.set(x, 21, "apricot")
    c.vline(cx, 24, 52, "plum")                              # the stem
    c.vline(cx - 1, 25, 51, "apricot")
    c.vline(cx + 1, 25, 51, "night")
    for (y, rx) in ((30, 12), (44, 19)):                     # two tiers of arms: a brass hoop seen from the side
        c.hline(cx - rx, cx + rx, y, "gold")
        c.hline(cx - rx + 1, cx + rx - 1, y + 1, "plum")
        c.hline(cx - rx + 2, cx + rx - 2, y + 2, "night")
        for k in (-1, 1):                                    # arms curling up to the cups
            for i in range(rx // 2):
                c.set(cx + k * (rx - i // 2), y - 1 - (i % 2), "apricot")
    cups_hi = [cx - 10, cx - 4, cx + 4, cx + 10]
    cups_lo = [cx - 19, cx - 12, cx - 5, cx + 5, cx + 12, cx + 19]
    for (y, xs) in ((30, cups_hi), (44, cups_lo)):
        for x in xs:
            c.hline(x - 1, x + 1, y - 1, "gold")             # drip cup
            c.rect(x - 1, y - 6, 2, 5, "cream")              # the candle, cold
            c.vline(x + 1, y - 6, y - 2, "stone")
            c.set(x, y - 7, "night")                         # a dead wick
            c.set(x - 1, y - 3, "stone")                     # an old wax run
        for x in xs[::2]:
            c.set(x, y + 3, "ice")                           # a crystal drop under every other cup
            c.set(x, y + 4, "sky")
    # the boss: a small brass bell, the Bellmaker's mark
    c.rect(cx - 3, 52, 7, 5, "apricot")
    c.hline(cx - 4, cx + 4, 56, "gold")
    c.vline(cx - 3, 52, 55, "gold")
    c.vline(cx + 3, 52, 55, "plum")
    c.set(cx, 57, "night")
    c.set(cx, 58, "plum")
    if f > 0:
        # motion pass (M5): a glint runs along the crystal drops, left to right, then the chandelier rests (frame 0 is
        # the old still, byte-identical)
        drops = [(x, 30) for x in cups_hi[::2]] + [(x, 44) for x in cups_lo[::2]]
        drops.sort()
        dx, dy = drops[(f - 1) % len(drops)]
        c.set(dx, dy + 3, "cream")
        c.set(dx, dy + 4, "ice")
        c.set(dx + 1, dy + 3, "ice")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


# ----------------------------------------------------------------------------------------------- the stair's newels
def newel(flip: bool) -> Image.Image:
    """A square oak newel post with a carved acorn finial, 10 x 26, at the foot of the grand stair."""
    W, H = 10, 26
    c = PCanvas(W, H)
    c.rect(2, 8, 6, 17, "plum")
    c.vline(2, 8, 24, "wine")
    c.vline(7, 8, 24, "night")
    c.hline(1, 8, 8, "wine")                                 # cap
    c.hline(1, 8, 9, "night")
    c.rect(3, 12, 4, 8, "dusk")                              # sunk panel
    c.vline(3, 12, 19, "night")
    c.hline(1, 8, 24, "night")                               # plinth
    c.hline(1, 8, 23, "plum")
    c.rect(3, 2, 4, 5, "plum")                               # a carved oak acorn finial (no brass: only the
    c.hline(4, 5, 1, "wine")                                 # door candles carry flame colours in this room)
    c.set(3, 3, "wine")
    c.vline(6, 3, 6, "night")
    c.hline(3, 6, 5, "dusk")
    c.hline(4, 5, 7, "night")
    im = c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)
    return im.transpose(Image.FLIP_LEFT_RIGHT) if flip else im


# ----------------------------------------------------------------------------------------------- the gallery-stair door
def gallery_door(opened: bool) -> Image.Image:
    """The door in the west wall to the Hall of Eyes' gallery stair, 16 x 32, seen from above in its doorway.
    Shut: an oak slab with two iron straps and no handle or keyhole on this side (it is bolted from the stair).
    Open: the slab swung back against the north jamb; the stair's treads rise to the west with its velvet runner, lit."""
    W, H = 16, 32
    c = PCanvas(W, H)
    c.rect(0, 0, W, 2, "stone")                              # stone jamb caps
    c.hline(0, W - 1, 2, "mauve")
    c.rect(0, H - 2, W, 2, "dusk")
    c.hline(0, W - 1, H - 3, "mauve")
    if not opened:
        c.rect(1, 3, 14, 26, "plum")
        for x in range(3, 14, 3):                            # vertical boards
            c.vline(x, 3, 28, "dusk")
        c.vline(1, 3, 28, "wine")
        c.vline(14, 3, 28, "apricot")                        # its edge on the hall side catches the hall's light
        c.vline(15, 3, 28, "night")
        for y in (7, 22):                                    # iron straps with rivets, no handle
            c.hline(1, 14, y, "night")
            c.hline(1, 14, y + 1, "dusk")
            for x in (3, 8, 12):
                c.set(x, y, "mauve")
        c.hline(1, 14, 3, "wine")
        c.hline(1, 14, 28, "night")
    else:
        for x in range(0, W):                                # treads rising to the west: nosing, tread, riser
            st = (x + 1) % 4
            col = "apricot" if st == 0 else ("mauve" if st == 1 else ("plum" if st == 2 else "night"))
            c.vline(x, 3, H - 4, col)
        for x in range(0, W):                                # the runner carried down the middle
            st = (x + 1) % 4
            c.vline(x, 12, 19, "rose" if st == 0 else ("wine" if st < 3 else "plum"))
        c.hline(0, W - 1, 11, "gold")
        c.hline(0, W - 1, 20, "gold")
        c.rect(0, 3, W, 3, "night")                          # the leaf, folded back against the north jamb
        c.hline(0, W - 1, 3, "wine")
        c.hline(0, W - 1, 5, "void")
    return c.im


# ----------------------------------------------------------------------------------------------- the dumbwaiter
def lift(opened: bool) -> Image.Image:
    """The dumbwaiter in the east wall, 16 x 32. Shut: a brass lattice gate over an empty dark shaft, two ropes hanging in
    it. Open: the lattice folded to the jambs and the car standing in the shaft (oak floor, a small lamp on its back
    wall: mn_foyer_door.gd draws its flame and light)."""
    W, H = 16, 32
    c = PCanvas(W, H)
    c.rect(0, 0, W, 2, "gold")                               # brass head and sill rails
    c.hline(0, W - 1, 2, "plum")
    c.rect(0, H - 2, W, 2, "plum")
    c.hline(0, W - 1, H - 3, "gold")
    if not opened:
        c.rect(0, 3, W, H - 6, "void")                       # the empty shaft
        for x in (6, 10):
            c.vline(x, 3, H - 4, "dusk")                     # the ropes, going up
            for y in range(4, H - 4, 3):
                c.set(x, y, "mauve")
        for y in range(3, H - 3):                            # criss-cross lattice
            for x in range(0, W):
                if (x + y) % 6 == 0 or (x - y) % 6 == 0:
                    c.set(x, y, "apricot" if (x + y) % 12 == 0 else "plum")
        for y in (3, H - 4):
            c.hline(0, W - 1, y, "gold")
    else:
        c.rect(0, 3, W, H - 6, "plum")                       # the car's oak floor
        for y in range(5, H - 4, 4):
            c.hline(1, W - 2, y, "dusk")
        c.rect(W - 4, 6, 3, H - 12, "wine")                  # the car's back wall (east)
        c.vline(W - 1, 6, H - 7, "night")
        c.rect(W - 4, 13, 2, 3, "gold")                      # the lamp bracket (flame drawn by code)
        for y0 in (3, H - 7):                                # the lattice folded into the jambs
            c.rect(0, y0, W, 4, "plum")
            for x in range(0, W, 2):
                c.vline(x, y0, y0 + 3, "apricot")
    return c.im


# ----------------------------------------------------------------------------------------------- the balcony doors
def balcony_doors(opened: bool) -> Image.Image:
    """The double doors up to the Whispering Balustrade, 32 x 16, standing in their wall gap at the top of the gallery.
    Shut: two oak leaves under a stone lintel with a gilt bell keystone; the two lock plates at (11, 9) and (20, 9) are left
    as dark iron for mn_foyer_door.gd to light, one per key. Open: the leaves stand back against the jambs and the
    balustrade's warm boards show through."""
    W, H = 32, 16
    c = PCanvas(W, H)
    c.rect(0, 0, W, 2, "mauve")                              # the lintel
    c.hline(0, W - 1, 0, "stone")
    c.hline(0, W - 1, 2, "night")
    c.rect(14, 0, 4, 3, "stone")                             # keystone with the Bellmaker's bell
    c.set(15, 1, "gold")
    c.set(16, 1, "apricot")
    if not opened:
        for (x0, x1) in ((1, 15), (16, 30)):
            c.rect(x0, 3, x1 - x0 + 1, 13, "plum")
            c.vline(x0, 3, 15, "wine")
            c.vline(x1, 3, 15, "night")
            c.box(x0 + 2, 4, x1 - x0 - 3, 10, "apricot")    # one tall gilt panel per leaf
            c.hline(x0 + 2, x1 - 2, 4, "gold")
            c.rect(x0 + 3, 5, x1 - x0 - 5, 8, "wine")
            c.rect(x0 + 3, 10, x1 - x0 - 5, 3, "dusk")
        c.vline(15, 3, 15, "night")                          # the meeting stiles
        c.vline(16, 3, 15, "night")
        for (lx, ly) in ((11, 9), (20, 9)):                  # the two lock plates, cold (lit by code)
            c.rect(lx - 1, ly - 2, 3, 5, "night")
            c.set(lx, ly - 1, "dusk")
            c.set(lx, ly + 1, "void")
        c.hline(0, W - 1, 15, "void")
    else:
        c.rect(1, 3, 30, 13, "plum")                         # the balustrade's boards beyond, lit
        for y in range(4, 16, 3):
            c.hline(1, 30, y, "wine")
        c.hline(1, 30, 3, "apricot")
        for (x0, w) in ((0, 3), (29, 3)):                    # the leaves folded back against the jambs
            c.rect(x0, 3, w, 13, "dusk")
            c.vline(x0 + (0 if x0 == 0 else w - 1), 3, 15, "night")
            c.vline(x0 + (w - 1 if x0 == 0 else 0), 3, 15, "gold")
    return c.im


# ----------------------------------------------------------------------------------------------- the door candle
def door_candle() -> Image.Image:
    """A brass floor candelabrum with three cream candles, 12 x 24. Their wicks are at (2, 4), (6, 1), (10, 4) of the
    sprite; mn_door_candle.gd draws the flames there while its way is open and leaves the wicks dark while it is shut."""
    W, H = 12, 24
    c = PCanvas(W, H)
    c.hline(2, 9, 23, "night")                               # the foot
    c.hline(3, 8, 22, "plum")
    c.hline(4, 7, 21, "apricot")
    c.vline(6, 9, 20, "apricot")                             # the stem with a knop
    c.vline(5, 9, 20, "gold")
    c.rect(4, 15, 4, 2, "gold")
    c.set(7, 16, "plum")
    c.hline(1, 10, 9, "gold")                                # the arms
    c.hline(1, 10, 10, "plum")
    for x in (2, 10):
        c.vline(x, 7, 8, "apricot")
    c.vline(6, 6, 8, "apricot")
    for (x, y) in ((2, 5), (10, 5), (6, 2)):                 # cream candles
        c.rect(x - 1, y, 2, 3 if y > 2 else 4, "cream")
        c.vline(x, y, y + (2 if y > 2 else 3), "stone")
        c.set(x - 1, y - 1, "night")                         # the wick
    return c.im


# ----------------------------------------------------------------------------------------------- the servants' bell board
def bell_board() -> Image.Image:
    """The servants' bell board, 24 x 16, hung from the gallery's handrail (HANGFIX 2026-12-17: it floated over the
    balustrade with nothing holding it; mn_bell_board.gd draws the two brass rail hooks and chains down to the screw eyes
    in its top corners): a walnut board with three bells on coiled springs, each over a tab in its suspect's colour (the
    Butler plum, the Choir master blue, the Steward coral). Top edge = row 0 of the content."""
    W, H = 24, 16
    c = PCanvas(W, H)
    c.rect(0, 0, W, H, "plum")
    c.box(0, 0, W, H, "night")
    c.hline(1, W - 2, 1, "wine")
    for x in (3, 20):                                        # brass screw eyes the chains hook into
        c.set(x, 0, "gold")
        c.set(x, 1, "apricot")
    for i, (x, tab) in enumerate(((5, "mauve"), (12, "blue"), (19, "coral"))):
        c.vline(x, 2, 4, "stone")                            # the coiled spring
        c.set(x - 1, 3, "mauve")
        c.set(x + 1, 2, "mauve")
        c.rect(x - 2, 5, 5, 3, "apricot")                    # the bell
        c.hline(x - 3, x + 3, 8, "gold")
        c.vline(x - 2, 5, 7, "gold")
        c.set(x, 9, "night")
        c.rect(x - 2, 11, 5, 3, tab)                         # the name tab in the suspect's colour
        c.hline(x - 2, x + 2, 11, "cream" if i == 1 else "stone")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


# ----------------------------------------------------------------------------------------------- the pantry chute's hatch
def chute_hatch() -> Image.Image:
    """The mouth of the pantry chute in the entrance hall's north wall, 24 x 22: a dark opening framed in iron in the wall
    face (top 11 px) and its sheet-iron tongue sloping out onto the floor (bottom 11 px), worn bright where things slide
    out, a little coal dust spilled at its end. It is a way down only: you land here from the pantry, you never climb it."""
    W, H = 24, 22
    c = PCanvas(W, H)
    c.rect(3, 0, 18, 11, "night")                            # iron frame in the wall face
    c.hline(3, 20, 0, "mauve")
    c.vline(3, 0, 10, "dusk")
    c.vline(20, 0, 10, "void")
    c.rect(5, 2, 14, 9, "void")                              # the dark throat
    c.hline(5, 18, 2, "night")
    for y in range(11, 19):                                  # the tongue, widening as it comes out onto the floor
        k = (y - 11) // 2
        x0, x1 = 5 - k, 18 + k
        c.hline(x0, x1, y, "plum")
        c.set(x0, y, "night")
        c.set(x1, y, "night")
        c.hline(9, 14, y, "apricot" if y % 3 == 0 else "mauve")   # worn bright down the middle
    c.hline(1, 22, 19, "night")                              # its lip
    for (x, y) in ((4, 20), (8, 21), (13, 20), (17, 21), (20, 20), (11, 21)):
        c.set(x, y, "night")                                 # coal dust spilled off the end
    return c.im


def chandelier_shadow() -> Image.Image:
    """The chandelier's shadow on the rug straight below it, 30 x 8: a dithered oval (palette only, no alpha), so the
    chandelier above reads as hanging, not standing."""
    W, H = 30, 8
    c = PCanvas(W, H)
    for y in range(H):
        for x in range(W):
            dx = (x - (W - 1) / 2) / (W / 2)
            dy = (y - (H - 1) / 2) / (H / 2)
            d = dx * dx + dy * dy
            if d <= 0.45 or (d <= 1.0 and (x + y) % 2 == 0):
                c.set(x, y, "void")
    return c.im


def build_foyer() -> list[tuple[str, str, list[PropDef]]]:
    props: list[PropDef] = [
        PropDef(key="chandelier", frames=[chandelier(i) for i in range(6)], anchor=(24, 79), ms=[2600.0] + [110.0] * 5,
                layer="overhead", role="landmark",
                    placement="over the hall's rug, layer over; drawn 18 px above its floor point (it hangs)"),
        static_prop("chandelier_shadow", chandelier_shadow(), anchor=(15, 4), layer="ground",
                    placement="on the rug at the chandelier's floor point"),
        static_prop("newel_l", newel(False), anchor=(6, 27), placement="west foot of the grand stair"),
        static_prop("newel_r", newel(True), anchor=(5, 27), placement="east foot of the grand stair"),
        static_prop("gallery_door_shut", gallery_door(False), anchor=(8, 16), role="landmark", placement="mn_foyer_door"),
        static_prop("gallery_door_open", gallery_door(True), anchor=(8, 16), role="landmark", placement="mn_foyer_door"),
        # the same door in a north wall (the gallery's, D3_O2: the back stair leaves the gallery north, up to the Hall of
        # Eyes): the top-down doorway turned a quarter, the stair rising north
        static_prop("gallery_door_n_shut", gallery_door(False).rotate(-90, expand=True), anchor=(16, 8), role="landmark", placement="mn_foyer_door"),
        static_prop("gallery_door_n_open", gallery_door(True).rotate(-90, expand=True), anchor=(16, 8), role="landmark", placement="mn_foyer_door"),
        static_prop("lift_shut", lift(False), anchor=(8, 16), role="landmark", placement="mn_foyer_door"),
        static_prop("lift_open", lift(True), anchor=(8, 16), role="landmark", placement="mn_foyer_door"),
        static_prop("balcony_shut", balcony_doors(False), anchor=(16, 8), role="landmark", placement="mn_foyer_door"),
        static_prop("balcony_open", balcony_doors(True), anchor=(16, 8), role="landmark", placement="mn_foyer_door"),
        static_prop("door_candle", door_candle(), anchor=(6, 23), placement="mn_door_candle"),
        static_prop("bell_board", bell_board(), anchor=(13, 1), role="landmark", placement="mn_bell_board; anchor = the board's top edge, centre (it hangs from the handrail)"),
        static_prop("chute_hatch", chute_hatch(), anchor=(12, 11), placement="entrance hall north wall face; anchor = the wall foot"),
    ]
    return [("manor_foyer", "Grand Foyer", props)]


if __name__ == "__main__":
    for sheet_id, title, props in build_foyer():
        meta = pack_atlas(sheet_id, title, props)
        if len(sys.argv) > 1:
            out = Path(sys.argv[1])
            out.mkdir(parents=True, exist_ok=True)
            bg = Image.new("RGBA", (300, 70), (61, 44, 92, 255))
            x = 4
            for p in props:
                im = p.frames[0]
                bg.alpha_composite(im, (x, 66 - im.height))
                x += im.width + 4
            bg.resize((bg.width * 4, bg.height * 4), Image.NEAREST).save(out / "foyer_preview.png")
        print(sheet_id, len(props), meta["sheet_size"])
