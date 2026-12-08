"""Sunken Foundry kit (sheet `foundry`, room 1:cliff_foundry): the gantry bell cart, the clay cope and the spent cores
that a War song breaks, the iron-flasked bell moulds, the great furnace (Grandma's hearth), the crane over the casting
pit, the stair-head arch, and the pattern bench.

Materials say what they do: fired clay is terracotta (coral, wine, apricot: War's own colours, so "the coral things
break"), iron is night/dusk with mauve edges (it only clinks), bronze is gold/apricot. Light falls from the top-left.
The toys draw the moving parts in code: the cart's bell (luxel/islands/1/foundry/cf_bell_cart.gd), the moulds' fire
(cf_mould.gd: cup mouth at sprite x 5..10, y 1..3), the furnace's flue glow and firebox (cf_furnace.gd: flues at sprite
x 11/27/43, y 26..28; firebox x 19..36, y 41..55).
Run (writes luxel/art/props/foundry.{png,json}; a 4x preview goes to argv[1] if given):
  uv run --no-project --with pillow --with numpy python -m tools.epic.themes.props.sets_foundry [preview_dir]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

from .draw_kit import PCanvas, PropDef, pack_atlas, static_prop


def _fin(c: PCanvas, w: int, h: int) -> Image.Image:
    return c.finalize(w + 2, h + 2, do_rim=False, align_bottom=1)


# ----------------------------------------------------------------------------------------------------- the bell cart
def cart_frame(f: int) -> Image.Image:
    """Gantry cart, 20 x 28: two iron uprights and a crossbeam with the hanger in the middle (the bell is drawn by the
    toy), on a low bogie with four flanged wheels. Frame f turns the wheels (the spoke glint moves)."""
    W, H = 20, 28
    c = PCanvas(W, H)
    # crossbeam with riveted ends and the hanger loop
    c.rect(0, 2, 20, 3, "dusk")
    c.hline(0, 19, 2, "mauve")
    c.hline(0, 19, 4, "night")
    for x in (1, 18):
        c.set(x, 3, "stone")
    c.rect(9, 5, 2, 2, "night")
    c.set(9, 5, "mauve")
    # uprights, lit on the left, with knee braces under the beam
    for x0 in (1, 17):
        c.rect(x0, 5, 2, 16, "dusk")
        c.vline(x0, 5, 20, "mauve")
    c.set(3, 5, "dusk"); c.set(4, 5, "dusk"); c.set(3, 6, "dusk")
    c.set(16, 5, "dusk"); c.set(15, 5, "dusk"); c.set(16, 6, "dusk")
    # the bogie: an oak bed on an iron chassis, buffers at both ends
    c.rect(0, 20, 20, 3, "plum")
    c.hline(0, 19, 20, "wine")
    c.hline(0, 19, 22, "night")
    for x in range(2, 19, 4):
        c.set(x, 21, "dusk")                                  # plank joints
    c.rect(1, 23, 18, 2, "night")
    c.set(0, 21, "stone"); c.set(19, 21, "stone")            # buffers
    # four wheels (two pairs seen), flanged, the spoke glint turning
    for x0 in (2, 13):
        c.rect(x0, 24, 5, 4, "night")
        c.hline(x0 + 1, x0 + 3, 24, "dusk")
        c.set(x0 + 2, 25, "mauve")                            # hub
        gx = x0 + (1 if f == 0 else 3)
        c.set(gx, 26 if f == 0 else 25, "stone")
        c.hline(x0, x0 + 4, 27, "void")
    return _fin(c, W, H)


# --------------------------------------------------------------------------------------------- the cope (fired clay)
def cope() -> Image.Image:
    """The unbroken bell mould in the casting pit, 32 x 40: a terracotta bell profile (lit top-left), two iron hoops, a
    pouring basin on the crown, soot on the shoulders and a crack running down from the basin."""
    W, H = 32, 40
    c = PCanvas(W, H)
    rows = [  # (y, half-width) of the profile, crown to lip
        (3, 4), (4, 5), (5, 6), (6, 7), (7, 8), (8, 8), (9, 9), (10, 9), (11, 10), (12, 10), (13, 11), (14, 11),
        (15, 11), (16, 12), (17, 12), (18, 12), (19, 12), (20, 12), (21, 12), (22, 13), (23, 13), (24, 13), (25, 13),
        (26, 13), (27, 14), (28, 14), (29, 14), (30, 15), (31, 15), (32, 15), (33, 16), (34, 16),
    ]
    cx = 16
    for (y, hw) in rows:
        c.hline(cx - hw, cx + hw - 1, y, "coral")
        c.set(cx - hw, y, "apricot")                           # lit left edge
        c.hline(cx + hw - 4, cx + hw - 1, y, "wine")          # shaded right side
        c.set(cx + hw - 1, y, "plum")
    # top-left light on the dome, soot on the crown
    for (y, hw) in rows[:10]:
        c.hline(cx - hw + 1, cx - hw + 3, y, "apricot")
    for y in range(3, 9):
        for x in range(cx - 4, cx + 5):
            if (x + y) % 3 == 0 and c.get_alpha(x, y):
                c.set(x, y, "wine")
    # iron hoops (night with a mauve glint) round the shoulder and the waist
    for (y, hw) in ((14, 11), (27, 14)):
        c.hline(cx - hw, cx + hw - 1, y, "night")
        c.hline(cx - hw, cx + hw - 1, y + 1, "dusk")
        c.set(cx - hw + 2, y, "mauve")
        c.set(cx - hw + 3, y, "mauve")
    # the lip: a wider foot ring, dark underneath
    c.hline(cx - 16, cx + 15, 35, "wine")
    c.hline(cx - 16, cx + 15, 36, "plum")
    c.hline(cx - 15, cx + 14, 37, "night")
    # pouring basin on the crown: a clay cup, dark mouth, a dribble of old bronze
    c.rect(cx - 3, 0, 6, 3, "coral")
    c.hline(cx - 3, cx + 2, 0, "apricot")
    c.rect(cx - 2, 1, 4, 1, "night")
    c.set(cx + 2, 2, "gold")
    c.set(cx + 2, 3, "apricot")
    # the crack from the basin down the dome, and a hairline off it
    for (x, y) in ((cx - 1, 4), (cx - 1, 5), (cx - 2, 6), (cx - 2, 7), (cx - 3, 8), (cx - 3, 9), (cx - 2, 10),
                   (cx - 2, 11), (cx - 3, 12), (cx - 4, 13), (cx - 3, 16), (cx - 3, 17), (cx - 4, 18), (cx - 5, 19),
                   (cx - 6, 20), (cx - 6, 21)):
        c.set(x, y, "night")
    for (x, y) in ((cx, 18), (cx + 1, 19), (cx + 1, 20), (cx + 2, 21)):
        c.set(x, y, "wine")
    # a scratched dawn sun on the mould's face (the Bellmaker's mark for the bell inside it)
    for (x, y) in ((cx + 3, 21), (cx + 4, 22), (cx + 5, 21), (cx + 4, 20), (cx + 4, 23), (cx + 2, 22), (cx + 6, 22)):
        c.set(x, y, "plum")
    return _fin(c, W, H)


def cope_broken() -> Image.Image:
    """What is left of the cope, 32 x 12: terracotta shards and a hoop, heaped round the pit's rim, the middle left clear
    for the cart."""
    W, H = 32, 12
    c = PCanvas(W, H)
    for (x, y, w, h, col) in ((0, 7, 6, 4, "coral"), (2, 5, 4, 3, "wine"), (5, 9, 4, 2, "apricot"), (25, 6, 6, 5, "coral"),
                              (27, 4, 4, 3, "wine"), (23, 9, 3, 2, "apricot"), (9, 10, 3, 1, "coral"), (20, 10, 3, 1, "wine")):
        c.rect(x, y, w, h, col)
        c.hline(x, x + w - 1, y, "apricot" if col != "apricot" else "gold")
        c.hline(x, x + w - 1, y + h - 1, "plum")
    c.hline(0, 7, 11, "night")
    c.hline(24, 31, 11, "night")
    for x in range(1, 7):                                       # a bent hoop on the left heap
        c.set(x, 6 - (1 if x in (3, 4) else 0), "night")
    c.set(2, 5, "mauve")
    return _fin(c, W, H)


def cores() -> Image.Image:
    """Spent mould cores dumped in the shutter's doorway, 20 x 12: two low sooty clay domes, cracked."""
    W, H = 20, 12
    c = PCanvas(W, H)

    def dome(x0: int, y0: int, wide: int) -> None:
        prof = ((0, 2), (1, 3), (2, 4), (3, 4), (4, 5), (5, 5), (6, 5))
        cx = x0 + wide // 2
        for (dy, hw) in prof:
            c.hline(cx - hw, cx + hw - 1, y0 + dy, "coral")
            c.set(cx - hw, y0 + dy, "apricot")
            c.hline(cx + hw - 2, cx + hw - 1, y0 + dy, "wine")
        c.hline(cx - 5, cx + 4, y0 + 7, "plum")
        c.set(cx - 1, y0 + 1, "wine")
        c.set(cx, y0 + 2, "night")
        c.set(cx, y0 + 3, "night")
        c.set(cx - 1, y0 + 4, "night")

    dome(0, 3, 10)
    dome(9, 2, 10)
    c.hline(0, 19, 11, "night")
    return _fin(c, W, H)


def cores_broken() -> Image.Image:
    W, H = 20, 6
    c = PCanvas(W, H)
    for (x, y, w, h, col) in ((0, 3, 4, 2, "coral"), (6, 4, 3, 1, "wine"), (11, 2, 4, 3, "coral"), (17, 3, 3, 2, "apricot")):
        c.rect(x, y, w, h, col)
        c.hline(x, x + w - 1, y, "apricot" if col != "apricot" else "gold")
    c.hline(0, 19, 5, "night")
    return _fin(c, W, H)


# --------------------------------------------------------------------------------------------------------- moulds
def mould() -> Image.Image:
    """A bell mould packed in its iron casting flask, 16 x 18: riveted iron sides with trunnion lugs, packed sand on top
    and the clay pouring cup (its mouth x 5..10, y 1..3 is where cf_mould.gd draws the fire). A gold sun on the flask:
    the mould waits for Dawn."""
    W, H = 16, 18
    c = PCanvas(W, H)
    c.rect(1, 5, 14, 12, "dusk")                                # the flask
    c.vline(1, 5, 16, "mauve")
    c.vline(14, 5, 16, "night")
    c.hline(1, 14, 5, "mauve")
    c.hline(1, 14, 10, "night")                                 # the flange between the two halves
    c.hline(1, 14, 11, "mauve")
    for x in (3, 7, 12):
        c.set(x, 7, "stone")
        c.set(x, 13, "stone")
    c.rect(0, 7, 1, 3, "night")                                 # trunnion lugs
    c.rect(15, 7, 1, 3, "night")
    c.hline(1, 14, 16, "night")
    c.rect(2, 3, 12, 2, "plum")                                 # packed moulding sand
    c.hline(2, 13, 3, "mauve")
    c.rect(5, 1, 6, 3, "coral")                                 # the clay pouring cup
    c.hline(5, 10, 1, "apricot")
    c.rect(6, 2, 4, 1, "night")
    c.set(10, 2, "wine")
    for (x, y) in ((7, 13), (8, 13), (7, 14), (8, 14), (6, 13), (9, 14), (7, 12), (8, 15)):   # gold sun
        c.set(x, y, "gold")
    c.set(7, 13, "cream")
    return _fin(c, W, H)


# ------------------------------------------------------------------------------------------------- the great furnace
def furnace() -> Image.Image:
    """The great furnace, 56 x 56, built into the hall's north wall: a stepped brick hood with three flue mouths (where
    the moulds' fire shows), a chimney stack, iron bands, the bell emblem, and the arched firebox (x 19..36, y 41..55)
    left dark for cf_furnace.gd's fire."""
    W, H = 56, 56
    c = PCanvas(W, H)
    # chimney stack
    c.rect(22, 0, 12, 8, "wine")
    c.hline(21, 34, 0, "mauve")
    c.hline(21, 34, 1, "night")
    c.vline(22, 2, 7, "coral")
    c.vline(33, 2, 7, "plum")
    for y in (3, 6):
        c.hline(23, 32, y, "plum")
    # stepped hood: courses widening downward, lit edge left
    steps = [(8, 16, 39), (11, 12, 43), (14, 9, 46), (17, 6, 49), (20, 4, 51), (23, 3, 52)]
    for (y, x0, x1) in steps:
        c.rect(x0, y, x1 - x0 + 1, 3, "wine")
        c.hline(x0, x1, y, "coral")
        c.set(x0, y + 1, "apricot")
        c.hline(x0, x1, y + 2, "plum")
        for x in range(x0 + 3 + (y % 2) * 3, x1, 6):
            c.set(x, y + 1, "plum")
    # the flue course: three dark arched mouths
    c.rect(2, 26, 52, 4, "plum")
    c.hline(2, 53, 26, "wine")
    for fx in (11, 27, 43):
        c.rect(fx - 2, 26, 5, 3, "void")
        c.hline(fx - 1, fx + 1, 25, "night")
        c.set(fx - 2, 29, "night"); c.set(fx + 2, 29, "night")
    # body: brick courses with an iron band, lit left
    c.rect(2, 30, 52, 24, "wine")
    for y in range(30, 54, 3):
        c.hline(2, 53, y, "plum")
        off = 0 if (y // 3) % 2 == 0 else 4
        for x in range(2 + off, 54, 8):
            c.set(x, y + 1, "plum")
            c.set(x, y + 2, "plum")
    c.vline(2, 26, 53, "coral")
    c.vline(53, 26, 53, "night")
    c.rect(2, 35, 52, 2, "night")                               # iron band with rivets
    c.hline(2, 53, 35, "dusk")
    for x in range(5, 52, 7):
        c.set(x, 35, "mauve")
    # the bell emblem over the firebox (bronze, the Bellmaker's mark)
    for (x, y, col) in ((27, 30, "gold"), (28, 30, "gold"), (26, 31, "apricot"), (27, 31, "gold"), (28, 31, "gold"),
                        (29, 31, "apricot"), (26, 32, "apricot"), (29, 32, "coral"), (25, 33, "apricot"), (30, 33, "coral"),
                        (26, 33, "gold"), (27, 33, "gold"), (28, 33, "gold"), (29, 33, "apricot"), (27, 34, "night"), (28, 34, "night")):
        c.set(x, y, col)
    # the firebox: a round-headed arch with an iron frame, dark throat, a grate
    c.rect(19, 41, 18, 15, "night")
    c.rect(21, 43, 14, 13, "void")
    c.hline(21, 34, 40, "dusk")
    c.hline(20, 35, 41, "dusk")
    c.set(19, 42, "dusk"); c.set(36, 42, "dusk")
    c.hline(22, 33, 39, "mauve")                                # the arch's lit keystone course
    c.vline(19, 42, 55, "mauve")
    c.vline(36, 42, 55, "night")
    c.hline(21, 34, 54, "dusk")                                 # grate bar
    # plinth
    c.hline(1, 54, 55, "night")
    return _fin(c, W, H)


# ------------------------------------------------------------------------------------------- crane, arch, furniture
def crane() -> Image.Image:
    """The pit crane, 18 x 44: an iron wall bracket, a short jib, a pulley and a chain ending in the hook the bell hung
    from. Placed on the north wall over the casting pit (anchor = hook tip)."""
    W, H = 18, 44
    c = PCanvas(W, H)
    c.rect(6, 0, 6, 6, "dusk")                                  # wall plate
    c.box(6, 0, 6, 6, "night")
    c.set(7, 1, "stone"); c.set(10, 1, "stone"); c.set(7, 4, "mauve"); c.set(10, 4, "mauve")
    c.rect(1, 6, 16, 2, "dusk")                                 # jib
    c.hline(1, 16, 6, "mauve")
    c.hline(1, 16, 7, "night")
    c.line(3, 8, 7, 5, "dusk")                                  # strut
    c.rect(7, 8, 4, 4, "night")                                 # pulley
    c.set(8, 9, "mauve"); c.set(9, 10, "stone")
    for y in range(12, 38):                                     # chain links, alternating
        c.set(9, y, "mauve" if y % 3 == 0 else "dusk")
        if y % 3 == 1:
            c.set(8, y, "night")
            c.set(10, y, "night")
    c.vline(9, 38, 40, "dusk")                                  # hook
    c.hline(7, 9, 41, "mauve")
    c.set(7, 40, "mauve")
    c.set(10, 39, "night")
    c.hline(7, 10, 42, "night")
    return _fin(c, W, H)


def entry_arch() -> Image.Image:
    """The stair-head arch from the Glasshouse cliff stair, 48 x 40 (drawn over Wick): two brick piers and a lintel with
    a bronze bell boss; the opening (x 8..39) matches the 32 px stair."""
    W, H = 48, 40
    c = PCanvas(W, H)
    for x0 in (0, 40):
        c.rect(x0, 8, 8, 32, "wine")
        c.vline(x0, 8, 39, "coral")
        c.vline(x0 + 7, 8, 39, "plum")
        for y in range(10, 39, 4):
            c.hline(x0 + 1, x0 + 6, y, "plum")
            c.set(x0 + (2 if (y // 4) % 2 else 5), y + 1, "plum")
        c.rect(x0, 36, 8, 4, "dusk")                            # plinths
        c.hline(x0, x0 + 7, 36, "mauve")
    c.rect(0, 0, 48, 9, "wine")                                 # lintel
    c.hline(0, 47, 0, "apricot")
    c.hline(0, 47, 1, "coral")
    c.hline(0, 47, 8, "night")
    for x in range(3, 46, 6):
        c.vline(x, 2, 7, "plum")
    c.rect(20, 1, 8, 8, "dusk")                                 # bell boss
    c.box(20, 1, 8, 8, "night")
    for (x, y, col) in ((23, 2, "gold"), (24, 2, "gold"), (22, 3, "apricot"), (23, 3, "gold"), (24, 3, "gold"),
                        (25, 3, "apricot"), (22, 4, "apricot"), (25, 4, "coral"), (21, 5, "apricot"), (22, 5, "gold"),
                        (23, 5, "gold"), (24, 5, "gold"), (25, 5, "apricot"), (26, 5, "coral"), (23, 6, "night"), (24, 6, "night")):
        c.set(x, y, col)
    return _fin(c, W, H)


def pattern_bench() -> Image.Image:
    """The loam bench, 36 x 22: where the copes were made. An oak bench with a tub of wet clay and, on its spindle, the
    strickle board cut to a bell's profile."""
    W, H = 36, 22
    c = PCanvas(W, H)
    c.rect(0, 12, 36, 4, "plum")                                # bench top
    c.hline(0, 35, 12, "wine")
    c.hline(0, 35, 15, "night")
    for x0 in (2, 31):
        c.rect(x0, 16, 3, 6, "dusk")
        c.vline(x0, 16, 21, "plum")
    c.rect(4, 6, 12, 6, "wine")                                 # clay tub (staves and a hoop)
    c.hline(4, 15, 6, "plum")
    c.rect(5, 6, 10, 2, "coral")                                # wet clay
    c.hline(5, 14, 6, "apricot")
    c.hline(4, 15, 9, "night")
    c.vline(4, 6, 11, "coral")
    c.vline(24, 1, 11, "dusk")                                  # spindle
    c.set(24, 0, "mauve")
    prof = [(1, 1), (2, 2), (3, 2), (4, 3), (5, 3), (6, 3), (7, 4), (8, 5), (9, 6), (10, 7), (11, 7)]
    for (y, w) in prof:                                         # the strickle board: oak, its edge a bell's profile
        c.hline(25, 25 + w, y, "plum")
        c.set(25 + w, y, "stone")
    c.hline(25, 32, 11, "night")
    return _fin(c, W, H)


def build_foundry() -> list[tuple[str, str, list[PropDef]]]:
    f0, f1 = cart_frame(0), cart_frame(1)
    props: list[PropDef] = [
        PropDef(key="cart_frame", frames=[f0, f1], anchor=(11, 28), ms=[1000.0, 1000.0], layer="sort", role="landmark",
                placement="cf_bell_cart sprite"),
        static_prop("cope", cope(), anchor=(17, 40), role="landmark", placement="cf_clay look cope"),
        static_prop("cope_broken", cope_broken(), anchor=(17, 12), role="landmark", placement="cf_clay look cope, broken"),
        static_prop("cores", cores(), anchor=(11, 12), placement="cf_clay look cores"),
        static_prop("cores_broken", cores_broken(), anchor=(11, 6), placement="cf_clay look cores, broken"),
        static_prop("mould", mould(), anchor=(9, 18), role="landmark", placement="cf_mould sprite"),
        static_prop("furnace", furnace(), anchor=(29, 56), role="landmark", placement="cf_furnace sprite (north wall)"),
        static_prop("crane", crane(), anchor=(10, 43), layer="ground", placement="north wall over the casting pit"),
        static_prop("entry_arch", entry_arch(), anchor=(25, 40), layer="over", role="landmark", placement="stair head"),
        static_prop("pattern_bench", pattern_bench(), anchor=(19, 22), placement="hall, west"),
    ]
    return [("foundry", "Sunken Foundry", props)]


if __name__ == "__main__":
    for sheet_id, title, props in build_foundry():
        meta = pack_atlas(sheet_id, title, props)
        if len(sys.argv) > 1:
            out = Path(sys.argv[1])
            out.mkdir(parents=True, exist_ok=True)
            bg = Image.new("RGBA", (440, 70), (61, 44, 92, 255))
            x = 4
            for p in props:
                for im in p.frames[:1]:
                    bg.alpha_composite(im, (x, 66 - im.height))
                    x += im.width + 4
            bg.resize((bg.width * 4, bg.height * 4), Image.NEAREST).save(out / "foundry_preview.png")
        print(sheet_id, len(props), meta["sheet_size"])
