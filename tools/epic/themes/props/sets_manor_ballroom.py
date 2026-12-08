"""Grand Ballroom kit (sheet `manor_ballroom`, room 1:manor_r11): the four pillars that hold the Chandelier's guy chains
and carry the sconces, the tall moonlit windows of the north wall, the Stolen Clapper, and (D4J) the fight's pieces
from sets_ballroom_fight.py: the pulley clamp, chain links, the wax bead and pools, a floor candle, a crystal drop.

Night interior: cool moonlight from the north windows, warm candlelight from the sconces. Marble is cool (stone, mauve,
dusk), brass is gold, iron is night with a stone glint, the Bellmaker's coral marks the steward's work. Last Light
palette only. The pillar's sconce candles and flames are drawn by luxel/islands/1/ballroom/mb_pillar.gd (it also
draws a broken chain end hanging from the pulley); the sprite leaves the bracket's cups empty.
Pillar geometry the toy relies on (anchor = base centre): pulley groove at y -40 (CAPITAL_Y), sconce cups at y -21.
Run (writes luxel/art/props/manor_ballroom.{png,json}; a 4x preview goes to argv[1] if given):
  uv run --no-project --with pillow --with numpy python -m tools.epic.themes.props.sets_manor_ballroom [preview_dir]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

from .draw_kit import PCanvas, PropDef, pack_atlas, static_prop
from .sets_ballroom_fight import fight_props


def ballroom_pillar() -> Image.Image:
    """Marble column 20 x 50. Base at the bottom row; the capital's iron pulley groove sits 40 px above the base."""
    W, H = 20, 50
    c = PCanvas(W, H)
    base = H - 1
    # plinth: two stepped blocks
    c.rect(2, base - 4, 16, 5, "dusk")
    c.hline(2, 17, base - 4, "stone")
    c.hline(2, 17, base, "night")
    c.rect(4, base - 7, 12, 3, "mauve")
    c.hline(4, 15, base - 7, "stone")
    # shaft: fluted marble, lit from the west (sconce side), dark to the east
    top = base - 36
    c.rect(5, top, 10, base - 7 - top, "mauve")
    for x in (6, 9, 12):
        c.vline(x, top + 1, base - 8, "dusk")
    c.vline(5, top, base - 8, "stone")
    c.vline(14, top, base - 8, "dusk")
    c.vline(15, top, base - 8, "night")
    # a coral ribbon wound round the shaft (the Bellmaker's colours on the dance floor)
    for y in range(top + 6, base - 9, 7):
        c.hline(6, 13, y, "wine")
        c.set(7, y - 1, "coral")
    # capital: a scrolled block with a brass collar
    c.rect(3, top - 5, 14, 5, "stone")
    c.hline(3, 16, top - 5, "cream")
    c.hline(3, 16, top - 1, "dusk")
    c.hline(4, 15, top, "gold")
    c.set(3, top - 3, "mauve")
    c.set(16, top - 3, "dusk")
    # the iron pulley on top: a wheel in a fork, its groove at base - 40
    py = base - 40
    c.rect(8, py - 3, 4, 3, "night")
    c.ellipse(10, py - 2, 2.6, 2.6, "night")
    c.ellipse(10, py - 2, 1.4, 1.4, "stone")
    c.set(10, py - 2, "gold")
    # the sconce bracket on the west face: two brass arms, two cups (candles drawn by the toy)
    sy = base - 21
    c.hline(4, 15, sy + 1, "gold")
    c.set(4, sy, "gold")
    c.set(15, sy, "gold")
    c.hline(5, 8, sy + 2, "wine")
    c.hline(12, 15, sy + 2, "wine")
    c.rect(6, sy - 1, 3, 2, "apricot")
    c.rect(12, sy - 1, 3, 2, "apricot")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def tall_window(f: int = 0) -> Image.Image:
    """Arched window 28 x 40 in the north wall: moonlit leaded glass between wine drapes, a stone sill. Frames 1-4
    (motion pass M5): a star twinkles in one pane after another."""
    W, H = 28, 40
    c = PCanvas(W, H)
    # stone frame and arch
    c.rect(4, 6, 20, 32, "dusk")
    c.ellipse(14, 8, 10, 7, "dusk")
    # glass: deep night sky with moonlight in the leads
    c.rect(6, 9, 16, 27, "deep")
    c.ellipse(14, 9, 8, 5.5, "deep")
    for y in range(12, 36, 5):
        c.hline(6, 21, y, "blue")
    for x in (10, 14, 18):
        c.vline(x, 6, 35, "blue")
    c.set(16, 8, "ice")
    c.set(17, 9, "sky")
    c.set(15, 9, "sky")
    c.rect(11, 17, 2, 2, "sky")
    if f > 0:
        sx, sy = ((8, 14), (20, 25), (16, 20), (8, 30))[(f - 1) % 4]
        c.set(sx, sy, "ice")
        c.set(sx - 1, sy, "blue")
        c.set(sx + 1, sy, "blue")
    # sill
    c.rect(3, 36, 22, 3, "stone")
    c.hline(3, 24, 36, "cream")
    c.hline(3, 24, 38, "night")
    # drapes: wine velvet tied back with gold cord
    for x0, x1 in ((1, 6), (22, 27)):
        c.rect(x0, 2, x1 - x0, 34, "wine")
        c.vline(x0 + 1, 3, 34, "plum")
        c.vline(x1 - 2, 3, 34, "coral")
        c.hline(x0, x1 - 1, 24, "gold")
    c.rect(0, 0, 28, 3, "plum")
    c.hline(0, 27, 0, "coral")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def stolen_clapper() -> Image.Image:
    """The Belfry's clapper, 10 x 20: an iron shank with a bronze ball, a broken shackle at the top."""
    W, H = 10, 20
    c = PCanvas(W, H)
    c.rect(4, 2, 2, 11, "night")
    c.vline(4, 3, 12, "stone")
    c.ellipse(5, 2, 2.2, 1.6, "night")
    c.set(6, 1, "stone")
    c.ellipse(5, 15, 3.6, 3.6, "wine")
    c.ellipse(5, 15, 3.0, 3.0, "apricot")
    c.ellipse(4, 14, 1.6, 1.6, "gold")
    c.set(3, 13, "cream")
    c.hline(2, 8, 19, "night")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def build_ballroom() -> list[tuple[str, str, list[PropDef]]]:
    pil = ballroom_pillar()
    props: list[PropDef] = [
        static_prop("ballroom_pillar", pil, anchor=(pil.width // 2, pil.height - 2), role="landmark",
                    placement="mb_pillar sprite; anchor = base centre, pulley groove 40 px above"),
        PropDef(key="tall_window", frames=[tall_window(i) for i in range(5)], anchor=(15, 41),
                ms=[1800.0, 260.0, 900.0, 260.0, 900.0], layer="sort", role="landmark", placement="north wall face"),
        static_prop("stolen_clapper", stolen_clapper(), anchor=(6, 21), role="landmark", placement="mb_clapper sprite"),
    ] + fight_props()   # D4J: the fight's pieces (sets_ballroom_fight.py)
    return [("manor_ballroom", "Grand Ballroom", props)]


if __name__ == "__main__":
    for sheet_id, title, props in build_ballroom():
        meta = pack_atlas(sheet_id, title, props)
        if len(sys.argv) > 1:
            out = Path(sys.argv[1])
            out.mkdir(parents=True, exist_ok=True)
            bg = Image.new("RGBA", (90, 60), (61, 44, 92, 255))
            x = 4
            for p in props:
                im = p.frames[0]
                bg.alpha_composite(im, (x, 56 - im.height))
                x += im.width + 4
            bg.resize((bg.width * 4, bg.height * 4), Image.NEAREST).save(out / "ballroom_preview.png")
        print(sheet_id, len(props), meta["sheet_size"])
