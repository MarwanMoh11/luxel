"""The Chandelier fight's pieces for the Grand Ballroom (D4J, 2026-12-04; ART_CONTRACT D in
docs/fullgame/compete/work/D4J_CHANDELIER.md). Packed into the `manor_ballroom` sheet by sets_manor_ballroom.py.

- pulley_clamp 14x10 (7,5): the Dusk brake on each pillar's pulley: open / clamping / clamped (frost-blue shoes).
- chain_link 7x7 (3,3): one shackle link of a guy chain: cold, brittle, crack1, crack2, through (a glowing seam),
  sealed (fresh wax), broken (an open hook). Drawn upright (axis-aligned) on the chain line; each has a void ring
  so it reads on the parquet and in the dark (the through seam is the brightest thing on a chain).
- wax_bead 5x5 (2,2): the hot drop that runs down a cracked chain to re-forge a link (3 wobble frames).
- wax_pool 24x12 (12,6): her wax on the floor: hot, cooling, hard (Dusk-doused), bulge (about to rise).
- floor_candle 9x5 (4,3): a candle rolling downhill while the floor leans (4 turn frames, a lit flame).
- crystal_drop 7x11 (3,10): a crystal shaken from her crown: falling, landed, shattered.
Floor pieces never use coral, gold or cream (BOSS-9: they belong to the tells); apricot only in a flame. Pieces in the
air (links, the bead, the clamp) may glow warm: they are the fight's reads.
"""
from __future__ import annotations

import math

from PIL import Image

from .draw_kit import PCanvas, PropDef


# One shackle link, 7x7, as a grid: v outline, L lit shoulder, b body, d shadow side, . the hole, space = empty.
LINK = ("  vvv  ",
        " vLbbv ",
        "vLb.bdv",
        "vLb.bdv",
        "vbb.bdv",
        " vbddv ",
        "  vvv  ")
# per state: (L, b, d, hole). Each reads by its shape and how much of it glows (agy 2026-12-05: steps must differ
# in shape, not only colour): cold = dark iron with the moon rim; brittle = the iron runs coral; crack1 = a cream slash
# across its shoulder; crack2 = an X, both sides split; through = the whole link glows gold round a cream seam;
# sealed = hot wax has filled it (no hole) and drips; broken = an open C, the torn end still hot.
LINK_COL = {0: ("blue", "dusk", "night", None), 1: ("apricot", "coral", "wine", None), 2: ("apricot", "coral", "wine", None),
            3: ("apricot", "coral", "wine", None), 4: ("cream", "gold", "apricot", "cream"),
            5: ("rose", "plum", "dusk", "plum"), 6: ("blue", "dusk", "night", None)}


def chain_link(f: int) -> Image.Image:
    c = PCanvas(7, 7)
    L, b, d, hole = LINK_COL[f]
    for y, row in enumerate(LINK):
        for x, ch in enumerate(row):
            col = {"v": "void", "L": L, "b": b, "d": d, ".": hole}.get(ch)
            if col is not None:
                c.set(x, y, col)
    if f == 0:
        c.set(4, 1, "stone")                  # the cold glint
    elif f == 2:                              # crack 1: a cream slash breaking out through the shoulder (agy r2:
        c.set(4, 1, "cream")                  # the step must change the silhouette, not only the inside)
        c.set(5, 1, "cream")
        c.set(6, 0, "cream")
        c.set(4, 0, None)
    elif f == 3:                              # crack 2: an X: split top and bottom, a spark in the seam
        for q in ((4, 1), (5, 2), (1, 4), (2, 5)):
            c.set(q[0], q[1], "cream")
        c.set(4, 0, None)
        c.set(2, 6, None)
        c.set(5, 3, "gold")
        for q, col in (((6, 0), "cream"), ((0, 6), "cream"), ((0, 0), "apricot"), ((6, 6), "apricot"), ((5, 1), "cream"),
                       ((1, 5), "cream")):
            c.set(q[0], q[1], col)            # the X flares out past all four corners
    elif f == 4:
        c.set(1, 2, "cream")
    elif f == 5:                              # sealed: a plug of wax with a wet stone glint, a drip hanging off it
        c.set(3, 2, "rose")
        c.set(3, 3, "stone")
        c.set(3, 6, "wine")
        c.set(4, 6, "void")
    elif f == 6:                              # broken: the right side gone, the torn ends hot
        for q in ((4, 1), (5, 1), (4, 2), (5, 2), (6, 2), (4, 3), (5, 3), (6, 3), (4, 4), (5, 4), (6, 4), (4, 5), (5, 5),
                  (4, 0), (4, 6)):
            c.set(q[0], q[1], None)
        c.set(3, 0, "void")
        c.set(3, 1, "apricot")
        c.set(3, 5, "coral")
        c.set(3, 6, "void")
        c.set(3, 2, None)
        c.set(3, 3, None)
        c.set(3, 4, None)
    return c.im


def pulley_clamp(f: int) -> Image.Image:
    """The Dusk brake: two iron jaws either side of the pulley wheel, frost-blue shoes. The middle stays open (the
    pillar's own pulley shows through) until the jaws close on it."""
    c = PCanvas(14, 10)
    gap = (2, 1, 0)[f]                     # how far each jaw stands off the wheel
    shoe = ("deep", "blue", "sky")[f]
    for side in (-1, 1):
        inner = 7 + side * (3 + gap) - (1 if side > 0 else 0)
        for k, col in enumerate((shoe, "dusk", "night", "void")):
            x = inner + side * k
            c.vline(x, 2, 8, col)
        c.set(inner, 2, "night")
        c.set(inner + side, 1, "night")         # the jaw's lip hooks over the wheel
        c.set(inner, 1, "void")
        if f == 2:                              # frost: rime on the shoes and creeping over the rim
            c.set(inner, 3, "ice")
            c.set(inner, 7, "ice")
            c.set(inner - side, 2, "ice")
            c.set(inner - side, 8, "sky")
        c.set(inner + side * 2, 8, "stone" if side < 0 else "mauve")   # the jaw's pin
    c.hline(1, 12, 9, "void")          # the bracket the jaws hang from
    c.hline(2, 11, 8, "night")
    if f == 1:                          # clamping: a blue spark where a shoe meets the rim
        c.set(5, 2, "ice")
        c.set(9, 6, "sky")
    if f == 2:
        for x in (3, 6, 10):
            c.set(x, 8, "ice")
    return c.im


def wax_bead(f: int) -> Image.Image:
    """A hot drop of her wax running down a chain: bright (it is the thing to shoot), wobbling."""
    c = PCanvas(5, 5)
    shape = ((2.5, 2.6, 2.1, 2.1), (2.5, 2.4, 1.7, 2.5), (2.5, 2.8, 2.5, 1.7))[f]
    c.ellipse(shape[0], shape[1], shape[2] + 0.4, shape[3] + 0.4, "wine")
    c.ellipse(shape[0], shape[1], shape[2] - 0.4, shape[3] - 0.4, "apricot")
    c.set(2, 2, "gold")
    c.set(1 + (1 if f == 2 else 0), 1 if f != 1 else 0, "cream")
    c.set(2, 4 if f != 2 else 3, "coral")
    return c.im


def wax_pool(f: int) -> Image.Image:
    """Her wax on the dance floor, in floor colours only (no coral, gold or cream, those are the tells'): hot = plum
    with a wine lip, rose wet glints and a wisp of steam; cooling = dusk, a skin forming; hard = Dusk-doused, a dull
    crust cracked across with the night's cold in it; bulge = hot, its middle swelling, two wick tips breaking the
    skin (the guests are coming)."""
    W, H = 24, 12
    c = PCanvas(W, H)
    cx, cy = 12.0, 6.5
    lobes = ((0.0, 0.0, 9.0, 3.6), (-5.5, 1.2, 4.6, 3.0), (5.8, -0.6, 4.4, 2.8), (1.5, 1.8, 5.5, 2.8))
    splats = ((1.5, 9.5), (22.0, 4.5), (20.5, 10.0))
    body, lip, dark, glint = {0: ("plum", "wine", "dusk", "stone"), 1: ("dusk", "plum", "night", "mauve"),
                              2: ("night", "deep", "void", "blue"), 3: ("plum", "wine", "dusk", "stone")}[f]
    for (dx, dy, rx, ry) in lobes:
        c.ellipse(cx + dx, cy + dy, rx + 0.8, ry + 0.8, "void")
    for (x, y) in splats:
        c.ellipse(x, y, 1.4, 1.0, "void")
    for (dx, dy, rx, ry) in lobes:
        c.ellipse(cx + dx, cy + dy, rx, ry, dark)
    for (x, y) in splats:
        c.set(int(x), int(y), dark)
    for (dx, dy, rx, ry) in lobes:
        c.ellipse(cx + dx - 0.6, cy + dy - 0.6, rx - 1.1, ry - 1.0, body)
    for (x, y) in ((5, 4), (6, 3), (7, 3), (8, 3), (4, 5), (14, 3), (15, 3)):
        c.set(x, y, lip)                       # the lit lip of the pool
    if f == 0:
        for q in ((8, 5), (16, 5), (11, 8)):
            c.set(q[0], q[1], glint)
        c.set(12, 1, "mauve")                  # a wisp of steam
        c.set(13, 0, "stone")
    elif f == 1:
        for x in (9, 10, 14, 15):              # a skin forming: dull flecks
            c.set(x, 7, "night")
        c.set(8, 5, glint)
    elif f == 2:
        for (x, y) in ((6, 6), (7, 7), (8, 7), (9, 8), (13, 5), (14, 6), (15, 6), (16, 7), (11, 9), (12, 9)):
            c.set(x, y, "void")                # cracks across the crust
        c.set(7, 5, glint)
        c.set(17, 5, "deep")                   # the cold of the Dusk song left on it
        c.set(10, 5, "deep")
    else:
        c.ellipse(12.0, 5.0, 4.4, 3.2, "void")
        c.ellipse(12.0, 5.4, 3.8, 2.7, "plum")
        c.ellipse(11.3, 4.8, 2.4, 1.6, "wine")
        c.set(10, 3, "stone")
        c.set(10, 1, "void")                   # two wick tips breaking the skin
        c.set(14, 2, "void")
        c.set(16, 7, glint)
    return c.im


def floor_candle(f: int) -> Image.Image:
    """One of her candles rolling downhill on its side: old dark wax (mauve, a stone run of drips that turns with
    it), its flame bent up off the end (apricot only)."""
    c = PCanvas(9, 5)
    c.rect(1, 1, 6, 3, "mauve")
    c.hline(1, 6, 1, "stone")
    c.hline(1, 6, 3, "dusk")
    c.hline(0, 7, 4, "void")
    c.vline(0, 1, 3, "night")
    c.vline(7, 1, 3, "dusk")
    # the drip runs turn round the candle as it rolls
    for k in range(2):
        x = 2 + ((f + k * 2) % 4)
        y = (1, 2, 3, 2)[(f + k) % 4]
        c.set(x, y, "plum" if y == 3 else "stone")
    c.set(8, 2, "night")                       # the wick
    fy = (1, 1, 2, 1)[f]
    c.set(8, fy - 1 if fy > 0 else 0, "apricot")
    c.set(8, fy, "apricot")
    return c.im


def crystal_drop(f: int) -> Image.Image:
    """A crystal drop off her crown: a faceted teardrop of ice. Falling (point down, a streak above), landed (stuck
    point-first in the parquet, chips round it), shattered (shards on the floor)."""
    c = PCanvas(7, 11)
    if f == 0:
        for (x, y) in ((3, 0), (3, 1)):
            c.set(x, y, "deep")                # its fall streak
        c.ellipse(3.5, 5.0, 2.4, 2.4, "void")
        c.ellipse(3.5, 5.0, 1.8, 1.8, "blue")
        for y in range(7, 11):
            w = 10 - y
            c.hline(3 - w // 2, 3 + (w - 1) // 2, y, "blue")
        c.set(3, 10, "sky")
        c.set(2, 4, "ice")
        c.set(4, 6, "deep")
        c.set(2, 5, "sky")
    elif f == 1:
        c.ellipse(3.5, 6.0, 2.4, 2.4, "void")
        c.ellipse(3.5, 6.0, 1.8, 1.8, "blue")
        c.hline(2, 4, 8, "blue")
        c.set(3, 9, "deep")
        c.set(2, 5, "ice")
        c.set(4, 7, "deep")
        for (x, y) in ((0, 10), (6, 10), (1, 9), (5, 10)):
            c.set(x, y, "sky")                 # chips thrown out round it
        c.hline(2, 4, 10, "void")
    else:
        for (x, y, col) in ((0, 9, "blue"), (1, 10, "sky"), (3, 8, "deep"), (4, 10, "blue"), (5, 9, "ice"),
                            (6, 10, "sky"), (2, 10, "void"), (3, 10, "blue"), (5, 10, "void")):
            c.set(x, y, col)
    return c.im


def fight_props() -> list[PropDef]:
    return [
        PropDef(key="pulley_clamp", frames=[pulley_clamp(i) for i in range(3)], anchor=(7, 5), ms=[120.0] * 3,
                layer="sort", role="tell", placement="pillar capital = pillar pos + (0,-40); frame by brake state"),
        PropDef(key="chain_link", frames=[chain_link(i) for i in range(7)], anchor=(3, 3), ms=[1000.0] * 7,
                layer="overhead", role="tell",
                placement="3 per guy chain at 30/55/80% crown->pillar; frame = cold, brittle, crack1, crack2, through, sealed, broken"),
        PropDef(key="wax_bead", frames=[wax_bead(i) for i in range(3)], anchor=(2, 2), ms=[90.0] * 3,
                layer="overhead", role="tell", placement="runs down a cracked chain (1.6 s)"),
        PropDef(key="wax_pool", frames=[wax_pool(i) for i in range(4)], anchor=(12, 6), ms=[1000.0] * 4,
                layer="ground", role="obstacle", placement="frame = hot, cooling, hard (doused), bulge"),
        PropDef(key="floor_candle", frames=[floor_candle(i) for i in range(4)], anchor=(4, 3), ms=[90.0] * 4,
                layer="sort", role="ambient", placement="rolls downhill while the floor leans"),
        PropDef(key="crystal_drop", frames=[crystal_drop(i) for i in range(3)], anchor=(3, 10), ms=[1000.0] * 3,
                layer="sort", role="tell", placement="frame = falling, landed, shattered"),
    ]
