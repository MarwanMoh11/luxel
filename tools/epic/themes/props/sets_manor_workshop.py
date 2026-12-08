"""Valet's Workshop kit (sheet `manor_workshop`, room 1:manor_r5): the benches that carry the three oil lamps the
Clockwork Valet snuffs and trims, the board of spare winding keys (the shape of his weak point, on the wall where you
walk in), the tool rack, the dumbwaiter's cage and the winding drum that lifts it.

Night interior lit by the bench lamps (drawn by luxel/islands/1/workshop/ws_bench_lamp.gd on the bench's lamp spot,
x = centre, y = 5 of the bench sprites), so lamp-facing tops take a gold or apricot rim and far sides fall to night.
Manor material language: plum / wine / dusk woods, gold brass, night iron, stone for steel and silver. Last Light only.
Run (writes luxel/art/props/manor_workshop.{png,json}; a 4x preview goes to argv[1] if given):
  uv run --no-project --with pillow --with numpy python -m tools.epic.themes.props.sets_manor_workshop [preview_dir]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

from .draw_kit import PCanvas, PropDef, pack_atlas, static_prop
from .workshop_dial import dial_cog, dial_hatch


def _cog(c: PCanvas, cx: int, cy: int, r: int, body: str, hi: str, hub: str = "night") -> None:
    c.ellipse(cx, cy, r, r, body)
    for dx, dy in ((0, -r - 1), (0, r + 1), (-r - 1, 0), (r + 1, 0)):
        c.set(cx + dx, cy + dy, body)
    c.set(cx - 1, cy - r, hi)
    c.set(cx, cy - r, hi)
    c.set(cx, cy, hub)


def workbench(w: int = 46) -> Image.Image:
    """An oak workbench seen from the room, w x 22: a lit top with a vise at one end, a tray of cogs and a key
    blank, a dark apron with two drawers and brass pulls, stout legs. The lamp stands on the top's centre."""
    W, H = w, 22
    c = PCanvas(W, H)
    # top: plum boards, gold rim on the lamp-facing (top) edge, a night back edge
    c.rect(0, 2, W, 8, "plum")
    c.hline(0, W - 1, 2, "gold")
    c.hline(0, W - 1, 3, "wine")
    for x in range(5, W - 2, 9):
        c.vline(x, 4, 8, "dusk")                          # board joints
    c.hline(0, W - 1, 9, "night")
    # vise at the left end: iron jaws with a brass screw
    c.rect(1, 0, 7, 5, "night")
    c.rect(2, 1, 5, 2, "stone")
    c.hline(0, 8, 4, "dusk")
    c.set(4, 0, "gold")
    c.hline(8, 10, 3, "gold")
    # a tray of cogs and a key blank on the right
    c.rect(W - 13, 4, 10, 4, "night")
    c.rect(W - 12, 5, 8, 2, "dusk")
    _cog(c, W - 10, 5, 1, "gold", "cream")
    _cog(c, W - 6, 6, 1, "apricot", "gold")
    c.hline(W - 18, W - 15, 6, "gold")                    # key blank
    c.set(W - 18, 5, "gold")
    # apron with drawers
    c.rect(1, 10, W - 2, 6, "wine")
    c.hline(1, W - 2, 10, "dusk")
    for x0 in (5, W // 2 + 2):
        c.box(x0, 11, W // 2 - 8, 4, "night")
        c.set(x0 + (W // 2 - 8) // 2, 13, "gold")
    c.hline(1, W - 2, 16, "night")
    # legs
    for x0 in (1, W - 4):
        c.rect(x0, 16, 3, 5, "dusk")
        c.vline(x0, 16, 20, "plum")
        c.hline(x0, x0 + 2, 21, "night")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def key_board() -> Image.Image:
    """The board of spare winding keys, 30 x 18, hung on the wall: a plum panel with a gold bead, three brass keys on
    pegs, the middle one big, the same shape as the key in the Valet's back."""
    W, H = 30, 18
    c = PCanvas(W, H)
    c.rect(0, 0, W, H, "night")
    c.rect(1, 1, W - 2, H - 2, "plum")
    c.hline(1, W - 2, 1, "wine")
    c.box(2, 2, W - 4, H - 4, "dusk")

    def key(cx: int, top: int, big: bool) -> None:
        bow = 3 if big else 2
        c.ellipse(cx, top + bow, bow, bow, "gold")
        c.set(cx, top + bow, "night")
        c.set(cx - 1, top + 1, "cream")
        stem_end = top + bow * 2 + (6 if big else 4)
        c.vline(cx, top + bow * 2, stem_end, "apricot")
        c.hline(cx - 1, cx + 1, stem_end, "gold")
        c.hline(cx - 1, cx + 1, stem_end - 2, "gold")
        c.set(cx, top - 1, "stone")                    # the peg

    key(8, 4, False)
    key(15, 3, True)
    key(22, 4, False)
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def tool_rack() -> Image.Image:
    """A wall rack of watchmaker's tools, 26 x 16: a hammer, a file, a screwdriver, a coil of mainspring."""
    W, H = 26, 16
    c = PCanvas(W, H)
    c.rect(0, 2, W, 3, "wine")
    c.hline(0, W - 1, 2, "apricot")
    c.hline(0, W - 1, 4, "night")
    c.vline(3, 5, 14, "wine")                             # a hammer, head down
    c.rect(1, 12, 5, 3, "stone")
    c.hline(1, 5, 12, "cream")
    c.vline(9, 5, 14, "mauve")                            # file
    c.vline(9, 5, 7, "wine")
    c.vline(13, 5, 12, "stone")                           # screwdriver
    c.rect(12, 5, 3, 3, "wine")
    c.ellipse(20, 10, 4, 4, "dusk")                       # a coil of mainspring
    c.ellipse(20, 10, 3, 3, "night")
    c.ellipse(20, 10, 2, 2, "stone")
    c.ellipse(20, 10, 1, 1, "night")
    c.set(20, 6, "gold")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def lift_cage() -> Image.Image:
    """The dumbwaiter's brass cage on the east landing, 30 x 40: a gate of night bars in a gold frame, the dark shaft
    behind, a pulley wheel on top."""
    W, H = 30, 40
    c = PCanvas(W, H)
    c.rect(2, 6, W - 4, H - 7, "void")
    c.rect(4, 9, W - 8, H - 12, "night")
    for x in range(5, W - 5, 3):
        c.vline(x, 9, H - 4, "dusk")
    c.box(2, 6, W - 4, H - 7, "gold")
    c.hline(2, W - 3, 6, "cream")
    c.hline(2, W - 3, H - 2, "night")
    c.vline(2, 6, H - 2, "apricot")
    _cog(c, W // 2, 3, 3, "apricot", "cream")
    c.hline(W // 2 - 6, W // 2 + 6, 1, "stone")
    c.vline(W // 2, 6, 12, "stone")                       # the rope
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def _cog_tick(c: PCanvas, cx: int, cy: int, r: int, body: str, back: str) -> None:
    """A cog one notch on: the four teeth stand on the diagonals instead of the axes."""
    for dx, dy in ((0, -r - 1), (0, r + 1), (-r - 1, 0), (r + 1, 0)):
        c.set(cx + dx, cy + dy, back)
    d = round((r + 1) * 0.72)
    for dx, dy in ((-d, -d), (d, -d), (-d, d), (d, d)):
        c.set(cx + dx, cy + dy, body)


def winding_drum(f: int = 0) -> Image.Image:
    """The dumbwaiter's winding drum, 52 x 34, in the machinery housing: a rope drum, two big cogs, a ratchet and pawl,
    iron frame, lit from the north-west. Frame 1 (motion pass M5): the cogs stand one notch on and the pawl lifts, so
    the housing ticks like the house's clocks."""
    W, H = 52, 34
    c = PCanvas(W, H)
    c.rect(1, 6, W - 2, H - 8, "night")
    c.box(1, 6, W - 2, H - 8, "dusk")
    c.hline(1, W - 2, 6, "mauve")
    # the drum with wound rope
    c.rect(6, 12, 22, 12, "wine")
    for x in range(7, 27, 2):
        c.vline(x, 12, 23, "apricot")
    c.hline(6, 27, 12, "gold")
    c.hline(6, 27, 23, "night")
    c.rect(4, 11, 2, 14, "stone")
    c.rect(28, 11, 2, 14, "stone")
    # two cogs
    _cog(c, 38, 14, 6, "dusk", "gold", "stone")
    c.ellipse(38, 14, 3, 3, "plum")
    c.set(38, 14, "gold")
    _cog(c, 44, 24, 4, "plum", "apricot", "night")
    if f % 2 == 1:
        _cog_tick(c, 38, 14, 6, "dusk", "night")
        _cog_tick(c, 44, 24, 4, "plum", "night")
    # ratchet pawl
    if f % 2 == 1:
        c.line(30, 25, 36, 21, "stone")
        c.set(30, 25, "cream")
    else:
        c.line(30, 26, 36, 22, "stone")
        c.set(30, 26, "cream")
    # feet
    c.hline(1, W - 2, H - 3, "night")
    c.rect(3, H - 3, 4, 2, "dusk")
    c.rect(W - 7, H - 3, 4, 2, "dusk")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def build_workshop() -> list[tuple[str, str, list[PropDef]]]:
    props: list[PropDef] = [
        static_prop("workbench", workbench(46), anchor=(24, 23), role="landmark", placement="carries a bench lamp"),
        static_prop("workbench_long", workbench(58), anchor=(30, 23), role="landmark", placement="bay bench, carries a lamp"),
        static_prop("key_board", key_board(), anchor=(16, 19), role="landmark", placement="north wall by the door"),
        static_prop("tool_rack", tool_rack(), anchor=(14, 17), placement="north wall"),
        static_prop("lift_cage", lift_cage(), anchor=(16, 41), role="landmark", placement="the dumbwaiter, north-west landing"),
        PropDef(key="winding_drum", frames=[winding_drum(0), winding_drum(1)], anchor=(27, 35), ms=[640.0, 640.0],
                role="landmark", placement="machinery housing"),
        # D4J: the dial's well cog and the footmen's lift hatch (ART_CONTRACT C; drawn by the room's dial toy)
        PropDef(key="dial_cog", frames=[dial_cog(i) for i in range(8)], anchor=(16, 16), ms=[60.0] * 8, layer="ground",
                role="tell", placement="under an open well of the dial"),
        PropDef(key="dial_hatch", frames=[dial_hatch(i) for i in range(4)], anchor=(12, 8), ms=[100.0] * 4,
                layer="ground", role="crossing", placement="footman lift in a bay"),
    ]
    return [("manor_workshop", "Valet's Workshop", props)]


if __name__ == "__main__":
    for sheet_id, title, props in build_workshop():
        meta = pack_atlas(sheet_id, title, props)
        if len(sys.argv) > 1:
            out = Path(sys.argv[1])
            out.mkdir(parents=True, exist_ok=True)
            bg = Image.new("RGBA", (300, 56), (61, 44, 92, 255))
            x = 4
            for p in props:
                im = p.frames[0]
                bg.alpha_composite(im, (x, 52 - im.height))
                x += im.width + 4
            bg.resize((bg.width * 4, bg.height * 4), Image.NEAREST).save(out / "workshop_preview.png")
        print(sheet_id, len(props), meta["sheet_size"])
