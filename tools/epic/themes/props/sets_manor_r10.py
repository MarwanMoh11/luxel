"""The verdict's two roads (rooms 1:manor_r10a and 1:manor_r10b): two prop sheets.

`manor_vault` (the Velvet Vault, r10a): the Coral Steward's hiding place under the ballroom. Velvet-lined bell shelves,
the empty clapper cradle where he hid the stolen Clapper (brass dust, the cut bell-rope), his strongbox with the coral
ribbon, the lamp-cage he hung Lost Moth #7 in (whole and broken; mv_chain.gd draws them), velvet drapes, a spare bell.
`manor_cellar` (the Coal-Chute Cellar, r10b): the boiler and its two fireboxes the coal belts feed (cc_belt.gd draws the
fire in the firebox mouth), the coal heap under the chute Wick slides down, the chute hopper, the coal bunker, the
lift cage up to the ballroom, a shovel rack.
Manor material language (r6/r7/r8): plum/wine/dusk woods, gold for brass, coral for the Steward, night for iron.
Last Light palette only. Run (writes luxel/art/props/manor_vault.* and manor_cellar.*; a 4x preview to argv[1]):
  uv run --no-project --with pillow --with numpy python -m tools.epic.themes.props.sets_manor_r10 [preview_dir]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

from .draw_kit import PCanvas, PropDef, draw_flame, pack_atlas, static_prop


# ============================================================================================ the Velvet Vault
def clapper_cradle() -> Image.Image:
    """A long casket on a low dais, lid thrown back, velvet lining with a clapper-shaped hollow (empty), brass dust
    in the hollow and a coil of cut bell-rope beside it. 40 x 26."""
    W, H = 40, 26
    c = PCanvas(W, H)
    c.rect(1, 18, 38, 7, "dusk")                           # dais
    c.hline(1, 38, 18, "mauve")
    c.hline(1, 38, 24, "night")
    for x in range(4, 38, 8):
        c.vline(x, 19, 23, "night")
    c.rect(4, 2, 30, 6, "plum")                            # the lid, thrown back
    c.hline(4, 33, 2, "wine")
    c.box(4, 2, 30, 6, "night")
    c.rect(6, 4, 26, 2, "wine")
    c.rect(4, 8, 30, 11, "plum")                           # the casket body
    c.box(4, 8, 30, 11, "night")
    c.hline(5, 32, 9, "gold")
    c.rect(6, 10, 26, 7, "wine")                           # velvet lining
    c.dither_rect(6, 10, 26, 7, "wine", "rose", 0.12)
    # the hollow: a clapper's shape pressed into the velvet (ball end east, shaft west), empty
    c.rect(9, 12, 15, 3, "night")
    c.ellipse(27, 13.5, 3.2, 2.6, "night")
    c.hline(9, 23, 12, "void")
    for (x, y) in ((11, 13), (15, 14), (19, 13), (26, 13), (28, 14), (22, 14)):
        c.set(x, y, "gold")                                # brass dust
    for x in (4, 33):
        c.rect(x, 8, 1, 11, "gold")                        # brass corner straps
    # the cut bell-rope coiled on the dais
    c.ellipse(36, 19.5, 2.5, 1.5, "apricot")
    c.ellipse(36, 19.5, 1.2, 0.6, "night")
    c.set(38, 20, "coral")
    c.set(39, 21, "coral")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def bell_shelf() -> Image.Image:
    """Velvet-lined wall shelf with three niches: two spare bells and one empty niche. 42 x 30."""
    W, H = 42, 30
    c = PCanvas(W, H)
    c.rect(0, 0, 42, 30, "plum")
    c.box(0, 0, 42, 30, "night")
    c.hline(1, 40, 1, "wine")
    for i, x0 in enumerate((3, 16, 29)):
        c.rect(x0, 5, 11, 20, "wine")
        c.dither_rect(x0, 5, 11, 20, "wine", "plum", 0.25)
        c.box(x0 - 1, 4, 13, 22, "night")
        c.hline(x0, x0 + 10, 25, "gold")                   # brass sill
        if i == 1:
            c.set(x0 + 5, 21, "gold")                      # the empty niche: a ring of dust where a bell stood
            c.set(x0 + 3, 22, "gold")
            c.set(x0 + 7, 22, "gold")
            continue
        c.rect(x0 + 3, 12, 5, 7, "apricot")                # a small bell
        c.hline(x0 + 2, x0 + 8, 19, "gold")
        c.hline(x0 + 4, x0 + 6, 11, "gold")
        c.vline(x0 + 3, 12, 18, "gold")
        c.vline(x0 + 7, 12, 18, "coral")
        c.set(x0 + 5, 10, "night")
        c.set(x0 + 5, 20, "night")
    c.rect(0, 26, 42, 4, "dusk")
    c.hline(0, 41, 26, "mauve")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def strongbox() -> Image.Image:
    """The Steward's iron-bound strongbox, tied with a coral ribbon. 20 x 15."""
    W, H = 20, 15
    c = PCanvas(W, H)
    c.rect(1, 3, 18, 11, "plum")
    c.rect(1, 3, 18, 4, "wine")
    c.box(1, 3, 18, 11, "night")
    for x in (4, 15):
        c.vline(x, 3, 13, "night")
        c.vline(x + 1, 3, 13, "stone")
    c.hline(1, 18, 7, "night")
    c.vline(10, 3, 13, "coral")                            # the coral ribbon
    c.hline(1, 18, 9, "coral")
    c.set(9, 2, "coral")
    c.set(11, 2, "coral")
    c.set(10, 3, "rose")
    c.rect(9, 10, 3, 2, "gold")                            # lock plate
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def velvet_drape(f: int = 0) -> Image.Image:
    """Wine velvet lining hung on the vault wall from a brass rod. 18 x 36. Frames 1-3 (motion pass M5): a draught from
    the stairwell walks the folds' sheen down the cloth and lifts the hem a pixel."""
    W, H = 18, 36
    c = PCanvas(W, H)
    c.hline(0, 17, 1, "gold")
    c.hline(0, 17, 2, "apricot")
    for x in range(1, 17):
        fold = (x + f) % 4
        col = "rose" if fold == 1 else ("wine" if fold in (0, 2) else "plum")
        c.vline(x, 3, 33 - (1 if fold == 3 else 0), col)
    c.hline(1, 16, 34, "night")
    for x in range(2, 16, 4):
        c.set(x, 33 - (1 if f % 2 == 1 and x % 8 == 2 else 0), "gold")   # tassels
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def moth_cage(broken: bool = False) -> Image.Image:
    """The Steward's brass lamp-cage (Lost Moth #7 inside: its glow is drawn by mv_chain.gd). Whole 13 x 18 with a
    hanging ring; broken 18 x 9 on the floor with its door sprung."""
    if broken:
        W, H = 18, 9
        c = PCanvas(W, H)
        c.ellipse(8, 6, 6.5, 2.5, "night")
        for x in (3, 6, 9, 12):
            c.line(x, 6, x + 2, 2, "gold")
        c.hline(2, 13, 7, "apricot")
        c.line(13, 6, 17, 3, "gold")                       # the sprung door
        c.line(14, 7, 17, 5, "apricot")
        c.set(5, 1, "gold")
        return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)
    W, H = 13, 18
    c = PCanvas(W, H)
    c.ellipse(6, 1.5, 1.6, 1.4, "gold")                    # hanging ring
    c.set(6, 1, "void")
    c.rect(2, 3, 9, 2, "apricot")                          # cap
    c.hline(1, 11, 4, "gold")
    for x in (2, 4, 6, 8, 10):
        c.vline(x, 5, 15, "gold")
    c.rect(3, 5, 7, 10, "night")
    for x in (2, 4, 6, 8, 10):
        c.vline(x, 5, 15, "gold")
    c.vline(10, 5, 15, "apricot")
    c.rect(1, 15, 11, 2, "apricot")                        # base
    c.hline(1, 11, 16, "wine")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def spare_bell() -> Image.Image:
    """A spare hand-bell cast by the Bellmaker, on a timber stand. 16 x 24."""
    W, H = 16, 24
    c = PCanvas(W, H)
    c.vline(3, 3, 22, "plum")
    c.vline(12, 3, 22, "plum")
    c.hline(2, 13, 3, "wine")
    c.hline(2, 13, 22, "dusk")
    c.rect(5, 7, 6, 9, "apricot")
    c.hline(4, 11, 16, "gold")
    c.hline(6, 9, 6, "gold")
    c.vline(5, 7, 15, "gold")
    c.vline(10, 7, 15, "coral")
    c.set(7, 5, "night")
    c.set(8, 4, "night")
    c.set(7, 17, "night")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def build_vault() -> list[PropDef]:
    return [
        static_prop("clapper_cradle", clapper_cradle(), anchor=(21, 27), role="landmark", placement="the vault's centre"),
        static_prop("bell_shelf", bell_shelf(), anchor=(22, 31), placement="north wall"),
        static_prop("strongbox", strongbox(), anchor=(11, 16), placement="by the cradle"),
        PropDef(key="velvet_drape", frames=[velvet_drape(i) for i in (0, 1, 0, 3)], anchor=(10, 37), ms=[1100.0, 520.0, 1100.0, 520.0],
                placement="vault walls"),
        static_prop("moth_cage", moth_cage(False), anchor=(7, 19), role="landmark", placement="mv_chain sprite"),
        static_prop("moth_cage_broken", moth_cage(True), anchor=(10, 10), placement="mv_chain sprite"),
        static_prop("spare_bell", spare_bell(), anchor=(9, 25), placement="vault floor"),
    ]


# ============================================================================================ the Coal-Chute Cellar
def firebox(f: int = 0) -> Image.Image:
    """An iron firebox let into the east wall where a coal belt ends: a riveted door frame round an open mouth (the
    flames are drawn by cc_belt.gd). 22 x 34; the mouth is x 5..16, y 9..28."""
    W, H = 22, 34
    c = PCanvas(W, H)
    c.rect(1, 2, 20, 31, "night")
    c.box(1, 2, 20, 31, "void")
    c.hline(2, 19, 3, "mauve")
    c.vline(2, 3, 31, "dusk")
    c.rect(4, 8, 14, 22, "void")                           # the mouth
    c.box(4, 8, 14, 22, "dusk")
    # the fire inside, painted so it reads as fire at 1x even behind the belt's own flames (compete WP5b: the
    # fireboxes read pitch-black): a wine glow up the back, coral and apricot tongues, a gold bed of coals.
    # Frames 1-3 (motion pass M5): the tongues rise and fall in turn and the hot coal moves.
    c.rect(5, 12, 12, 16, "wine")
    lift = ((0, 0, 0, 0, 0), (2, -1, 1, -2, 1), (-1, 2, -2, 1, -1), (1, -2, 2, 0, 2))[f % 4]
    for i, (x, top) in enumerate(((6, 17), (8, 13), (10, 15), (12, 12), (14, 16))):
        top = max(10, top - lift[i])
        c.rect(x, top, 2, 28 - top, "coral")
        c.rect(x, top + 4, 1, 24 - top, "apricot")
    c.rect(5, 24, 12, 4, "apricot")
    hot = (11, 6, 14, 9)[f % 4]
    for x in (6, 9, 11, 14):
        c.set(x, 25, "gold")
        c.set(x + 1, 26, "cream" if x == hot else "gold")
    for (x, y) in ((3, 5), (18, 5), (3, 31), (18, 31), (3, 18), (18, 18)):
        c.set(x, y, "stone")                               # rivets
    c.rect(7, 0, 8, 3, "wine")                             # flue collar
    c.hline(7, 14, 0, "coral")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def boiler(f: int = 0) -> Image.Image:
    """The cellar's copper boiler over the fireboxes: a riveted drum with a pressure gauge and a steam pipe to the
    lift. 46 x 30."""
    W, H = 46, 30
    c = PCanvas(W, H)
    c.ellipse(23, 15, 21, 13, "night")
    c.ellipse(23, 14, 20, 11, "plum")
    c.ellipse(22, 11, 15, 6, "wine")
    c.ellipse(20, 9, 8, 2, "coral")
    for x in range(6, 42, 6):
        c.set(x, 15, "night")
        c.set(x, 21, "night")
    c.hline(4, 42, 18, "dusk")
    c.hline(6, 40, 8, "gold")
    c.ellipse(34, 9, 4, 4, "cream")                        # gauge
    c.ellipse(34, 9, 3, 3, "stone")
    c.line(34, 9, (36, 37, 36, 35)[f % 4], (7, 8, 7, 7)[f % 4], "night")   # the needle quivers (M5)
    c.rect(0, 4, 4, 3, "night")                            # steam pipe west
    c.rect(1, 0, 2, 5, "night")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def coal_heap() -> Image.Image:
    """The heap at the bottom of the chute (where Wick lands from manor_r9). 44 x 16."""
    W, H = 44, 16
    c = PCanvas(W, H)
    c.ellipse(22, 11, 21, 5, "void")
    c.ellipse(21, 9, 17, 6, "night")
    for (x, y) in ((8, 9), (13, 6), (19, 5), (24, 7), (30, 8), (35, 10), (16, 10), (27, 11), (10, 12), (33, 12)):
        c.set(x, y, "dusk")
        c.set(x + 1, y, "mauve")
    c.set(20, 4, "stone")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def chute() -> Image.Image:
    """The iron coal chute's mouth on the south wall, scuffed where Wick slid out. 30 x 18."""
    W, H = 30, 18
    c = PCanvas(W, H)
    c.rect(2, 0, 26, 16, "night")
    c.box(2, 0, 26, 16, "void")
    c.rect(6, 4, 18, 12, "void")
    c.hline(3, 26, 1, "mauve")
    c.vline(5, 3, 15, "dusk")
    c.vline(24, 3, 15, "dusk")
    for x in (9, 14, 19):
        c.set(x, 15, "stone")                              # scuff marks on the lip
    c.hline(4, 25, 16, "dusk")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def coal_bunker() -> Image.Image:
    """A slatted timber bunker of coal against a wall. 30 x 22."""
    W, H = 30, 22
    c = PCanvas(W, H)
    c.rect(1, 6, 28, 15, "plum")
    for y in range(8, 21, 4):
        c.hline(1, 28, y, "night")
    c.vline(1, 6, 20, "wine")
    c.vline(28, 6, 20, "night")
    c.ellipse(15, 6, 12, 4, "night")
    for x in range(5, 26, 4):
        c.set(x, 5, "dusk")
        c.set(x + 1, 4, "mauve")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def lift_cage() -> Image.Image:
    """The service lift up to the ballroom: an iron cage in its shaft, brass gate, counterweight chain. 40 x 34."""
    W, H = 40, 34
    c = PCanvas(W, H)
    c.rect(0, 0, 40, 34, "night")
    c.box(0, 0, 40, 34, "void")
    c.rect(4, 4, 32, 28, "void")
    for x in range(6, 36, 4):
        c.vline(x, 4, 31, "gold" if x % 8 == 6 else "apricot")
    c.hline(4, 35, 4, "gold")
    c.hline(4, 35, 18, "apricot")
    c.hline(4, 35, 31, "gold")
    c.vline(38, 2, 30, "stone")                            # counterweight chain
    for y in range(3, 30, 3):
        c.set(38, y, "mauve")
    c.rect(36, 24, 3, 6, "dusk")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def shovel_rack() -> Image.Image:
    """Stoker's shovels and a rake on a wall rack. 16 x 26."""
    W, H = 16, 26
    c = PCanvas(W, H)
    c.hline(0, 15, 4, "plum")
    c.hline(0, 15, 5, "night")
    for x, blade in ((3, True), (8, True), (12, False)):
        c.vline(x, 1, 18, "wine")
        if blade:
            c.rect(x - 2, 18, 5, 6, "stone")
            c.hline(x - 2, x + 2, 23, "mauve")
        else:
            c.hline(x - 2, x + 2, 19, "stone")
            for xx in range(x - 2, x + 3, 2):
                c.set(xx, 20, "stone")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def build_cellar() -> list[PropDef]:
    return [
        PropDef(key="firebox", frames=[firebox(i) for i in range(4)], anchor=(12, 35), ms=[130.0] * 4, role="landmark",
                placement="east wall, at a belt's end"),
        PropDef(key="boiler", frames=[boiler(i) for i in range(4)], anchor=(24, 31), ms=[1400.0, 90.0, 120.0, 90.0],
                role="landmark", placement="north-east, over the fireboxes"),
        static_prop("coal_heap", coal_heap(), anchor=(23, 17), placement="under the chute"),
        static_prop("chute", chute(), anchor=(16, 19), role="landmark", placement="south wall"),
        static_prop("coal_bunker", coal_bunker(), anchor=(16, 23), placement="against a wall"),
        static_prop("lift_cage", lift_cage(), anchor=(21, 35), role="landmark", placement="north wall, the lift"),
        static_prop("shovel_rack", shovel_rack(), anchor=(9, 27), placement="wall"),
    ]


def build_r10() -> list[tuple[str, str, list[PropDef]]]:
    return [("manor_vault", "Velvet Vault", build_vault()), ("manor_cellar", "Coal-Chute Cellar", build_cellar())]


if __name__ == "__main__":
    for sheet_id, title, props in build_r10():
        meta = pack_atlas(sheet_id, title, props)
        if len(sys.argv) > 1:
            out = Path(sys.argv[1])
            out.mkdir(parents=True, exist_ok=True)
            wsum = sum(p.frames[0].width + 4 for p in props) + 8
            bg = Image.new("RGBA", (wsum, 48), (61, 44, 92, 255))
            x = 4
            for p in props:
                im = p.frames[0]
                bg.alpha_composite(im, (x, 44 - im.height))
                x += im.width + 4
            bg.resize((bg.width * 4, bg.height * 4), Image.NEAREST).save(out / f"{sheet_id}_preview.png")
        print(sheet_id, len(props), meta["sheet_size"])
