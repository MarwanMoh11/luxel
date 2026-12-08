"""Manor Kitchen kit (sheet `manor_kitchen`, room 1:manor_r4): the cast-iron range built into the chimney breast, the
scullery copper, the dresser, the stone sink and pump,
the larder shelves, the flour sacks and the warming settles.

Night interior lit by the range on the north wall and the copper in the scullery, so fire-facing edges take an apricot
or gold rim. The Manor's material language: plum, wine and dusk woods, gold for brass, night and mauve for iron, coral
for copper (the metal and the steward's colour). Last Light palette only.
The range's firebox (x 22..41, y 34..41 of the content) and the copper's (x 8..15, y 15..19) are left dark:
luxel/islands/1/kitchen/kn_range.gd draws the flames, the dead grate and the steam into them.
Run (writes luxel/art/props/manor_kitchen.{png,json}; a 4x preview goes to argv[1] if given):
  uv run --no-project --with pillow --with numpy python -m tools.epic.themes.props.sets_manor_kitchen [preview_dir]
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

from .draw_kit import PCanvas, PropDef, pack_atlas, static_prop


def _bricks(c: PCanvas, x0: int, y0: int, w: int, h: int, base: str = "wine", mortar: str = "night", seed: int = 0) -> None:
    """Running-bond brick, 6 x 3 courses."""
    c.rect(x0, y0, w, h, base)
    for y in range(y0, y0 + h):
        row = (y - y0) // 3
        if (y - y0) % 3 == 2:
            c.hline(x0, x0 + w - 1, y, mortar)
            continue
        off = 0 if row % 2 == 0 else 3
        for x in range(x0 + off, x0 + w, 6):
            c.set(x, y, mortar)
        for x in range(x0 + off + 1, x0 + w, 12):
            if ((x * 7 + row * 13 + seed) % 5) == 0:
                c.hline(x, min(x0 + w - 1, x + 3), y, "plum")


# ----------------------------------------------------------------------------------------------- the range
def kitchen_range() -> Image.Image:
    """Cast-iron range, 64 x 48: a brick chimney breast with a plate shelf and a brass hanging rail of copper pans;
    below, the iron range: an oven door each side, the open firebox in the middle (left dark for kn_range), the hotplate
    along the top with a kettle, and a brass towel rail across the front. Bottom centre (32, 48) = the footprint's
    bottom edge."""
    W, H = 64, 48
    c = PCanvas(W, H)
    # chimney breast in brick, the flue darkening upwards
    _bricks(c, 2, 0, 60, 22, seed=3)
    c.vline(2, 0, 21, "plum")
    c.vline(61, 0, 21, "night")
    # brass rail with three copper pans hanging from it (coral bodies, apricot rims lit from below by the fire)
    c.hline(6, 57, 4, "gold")
    c.hline(6, 57, 5, "apricot")
    for (px, r) in ((14, 3), (32, 4), (49, 3)):
        c.vline(px, 6, 6, "night")                         # S-hook
        c.set(px + 1, 7, "night")
        # a saucepan seen from the side: rounded copper body, a lit rim, a long handle up to the rail
        for dy in range(0, r + 1):
            half = r - (1 if dy == r else 0)
            c.hline(px - half, px + half, 8 + dy, "coral")
        c.hline(px - r, px + r, 8, "apricot")
        c.set(px - r + 1, 9, "gold")
        c.hline(px - r + 1, px + r - 1, 8 + r, "wine")
        c.line(px + r, 8, px + r + 3, 6, "mauve")          # handle
    # plate shelf    # plate shelf (oak, lit edge) with plates standing on it
    c.rect(1, 18, 62, 4, "plum")
    c.hline(1, 62, 18, "apricot")
    c.hline(1, 62, 21, "night")
    for x in range(5, 60, 7):
        c.rect(x, 14, 4, 4, "stone")
        c.hline(x, x + 3, 14, "cream")
        c.set(x + 1, 16, "mauve")
        c.set(x + 2, 16, "mauve")
    # the range: iron body
    c.rect(0, 22, 64, 26, "night")
    c.hline(0, 63, 22, "mauve")           # hotplate edge
    c.hline(0, 63, 23, "stone")
    c.hline(1, 62, 24, "dusk")
    c.rect(1, 25, 62, 22, "dusk")
    c.vline(0, 22, 47, "night")
    c.vline(63, 22, 47, "night")
    # kettle on the hob
    c.rect(44, 18, 7, 4, "night")
    c.hline(45, 49, 17, "dusk")
    c.set(51, 19, "night")
    c.set(52, 18, "night")
    c.hline(45, 49, 18, "mauve")
    # oven doors each side, with brass handles and a plum enamel panel
    for x0 in (4, 45):
        c.rect(x0, 27, 15, 15, "night")
        c.rect(x0 + 1, 28, 13, 13, "plum")
        c.box(x0 + 2, 29, 11, 11, "dusk")
        c.hline(x0 + 1, x0 + 13, 28, "mauve")
        c.hline(x0 + 4, x0 + 10, 34, "gold")
        c.set(x0 + 4, 35, "apricot")
        c.set(x0 + 10, 35, "apricot")
    # the firebox: an arched iron mouth, dark inside (kn_range draws the fire), bars across the grate
    c.rect(21, 31, 22, 12, "night")
    c.hline(22, 41, 30, "mauve")
    c.hline(23, 40, 29, "dusk")
    c.rect(22, 32, 20, 10, "void")
    for x in range(24, 41, 4):
        c.set(x, 42, "dusk")
    c.hline(21, 42, 43, "dusk")
    # brass towel rail across the front, plinth and feet
    c.hline(2, 61, 44, "gold")
    c.hline(2, 61, 45, "apricot")
    c.set(2, 43, "gold")
    c.set(61, 43, "gold")
    c.hline(0, 63, 47, "void")
    for x in (3, 60):
        c.rect(x, 46, 2, 1, "night")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def copper() -> Image.Image:
    """The scullery copper, 24 x 22: a brick-built boiler with a hammered copper bowl and a lid, and a small iron
    fire door below (x 8..15, y 15..19 left dark for kn_range). Bottom centre (12, 22)."""
    W, H = 24, 22
    c = PCanvas(W, H)
    _bricks(c, 1, 7, 22, 15, seed=7)
    c.vline(1, 7, 21, "plum")
    c.vline(22, 7, 21, "night")
    c.hline(0, 23, 7, "stone")             # stone coping
    c.hline(0, 23, 8, "mauve")
    # the copper bowl and its wooden lid
    c.rect(3, 3, 18, 4, "coral")
    c.hline(3, 20, 3, "apricot")
    c.hline(4, 19, 6, "wine")
    c.set(6, 4, "gold")
    c.set(14, 5, "apricot")
    c.rect(5, 0, 14, 3, "plum")
    c.hline(5, 18, 0, "apricot")
    c.set(11, 0, "gold")
    c.set(12, 0, "gold")
    # fire door
    c.rect(7, 14, 10, 7, "night")
    c.hline(7, 16, 14, "mauve")
    c.rect(8, 15, 8, 5, "void")
    c.hline(0, 23, 21, "void")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def dresser() -> Image.Image:
    """Kitchen dresser, 30 x 36: open plate rack above (blue-and-cream plates, two copper jelly moulds), a worktop,
    and two cupboard doors below. Bottom centre (15, 36)."""
    W, H = 30, 36
    c = PCanvas(W, H)
    c.rect(0, 0, 30, 36, "plum")
    c.box(0, 0, 30, 36, "night")
    c.hline(1, 28, 1, "wine")
    for y in (10, 18):
        c.hline(1, 28, y, "dusk")
        c.hline(1, 28, y + 1, "night")
    c.rect(2, 2, 26, 8, "night")
    c.rect(2, 12, 26, 6, "night")
    for x in range(3, 27, 5):              # plates leaning in the rack
        c.rect(x, 3, 4, 6, "blue")
        c.box(x, 3, 4, 6, "sky")
        c.set(x + 1, 5, "cream")
        c.set(x + 2, 6, "ice")
    for x in (5, 17):                      # copper jelly moulds on the middle shelf
        c.rect(x, 14, 6, 4, "coral")
        c.hline(x, x + 5, 14, "apricot")
        c.set(x + 1, 15, "gold")
    c.rect(1, 20, 28, 2, "wine")           # worktop
    c.hline(0, 29, 20, "apricot")
    for x0 in (2, 16):
        c.rect(x0, 23, 12, 11, "wine")
        c.box(x0, 23, 12, 11, "night")
        c.box(x0 + 2, 25, 8, 7, "plum")
        c.set(x0 + (10 if x0 == 2 else 1), 28, "gold")
    c.hline(0, 29, 35, "void")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def sink(f: int = 0) -> Image.Image:
    """Stone sink with an iron hand pump, 28 x 24. Bottom centre (14, 24). Frames 1-4 (motion pass M5): the pump's
    spout drips into the basin, a ring on the water."""
    W, H = 28, 24
    c = PCanvas(W, H)
    c.rect(1, 10, 26, 10, "mauve")
    c.hline(1, 26, 10, "stone")
    c.rect(4, 12, 20, 5, "night")          # basin
    c.hline(4, 23, 12, "deep")
    c.hline(5, 22, 13, "blue")
    c.set(10, 14, "sky")
    c.rect(3, 20, 3, 4, "dusk")            # stone legs
    c.rect(22, 20, 3, 4, "dusk")
    c.rect(18, 0, 3, 11, "night")          # pump
    c.vline(18, 0, 10, "dusk")
    c.hline(13, 18, 3, "night")            # spout
    c.set(13, 4, "night")
    c.line(20, 1, 26, -1, "night")
    c.hline(21, 25, 1, "night")            # handle
    c.set(25, 0, "gold")
    if 1 <= f <= 3:
        c.set(13, (6, 8, 10)[f - 1], "ice")
    elif f == 4:
        c.hline(12, 14, 13, "ice")
        c.set(13, 12, "sky")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def larder_shelves() -> Image.Image:
    """Larder shelves on the back wall of the alcove, 44 x 26: jars, a cheese, a ham hanging from a hook, crocks.
    Bottom centre (22, 26)."""
    W, H = 44, 26
    c = PCanvas(W, H)
    c.rect(0, 0, 44, 26, "dusk")
    for y in (8, 17):
        c.hline(0, 43, y, "plum")
        c.hline(0, 43, y + 1, "night")
    for x in range(3, 40, 6):              # jars, top shelf
        col = "coral" if (x // 6) % 3 == 0 else ("gold" if (x // 6) % 3 == 1 else "jade")
        c.rect(x, 3, 4, 5, col)
        c.hline(x, x + 3, 2, "stone")
        c.set(x + 1, 4, "cream")
    c.rect(4, 12, 10, 5, "gold")           # cheese wheel
    c.hline(4, 13, 12, "cream")
    c.rect(18, 13, 6, 4, "plum")           # crocks
    c.rect(26, 12, 6, 5, "wine")
    c.vline(37, 10, 11, "night")           # ham on a hook
    c.rect(35, 12, 5, 5, "coral")
    c.set(36, 13, "rose")
    for x in range(2, 42, 8):              # bottom shelf: sacks of oats, a basket of eggs
        c.rect(x, 21, 6, 5, "stone" if x % 16 == 2 else "apricot")
        c.hline(x + 1, x + 4, 21, "cream")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def flour_sacks() -> Image.Image:
    """Two flour sacks slumped together, 18 x 12. Bottom centre (9, 12)."""
    W, H = 18, 12
    c = PCanvas(W, H)
    c.ellipse(5.5, 7.0, 5.0, 4.5, "stone")
    c.ellipse(12.0, 7.5, 5.0, 4.0, "mauve")
    c.hline(3, 7, 3, "cream")
    c.hline(10, 14, 4, "stone")
    c.set(5, 2, "dusk")
    c.set(12, 3, "dusk")
    c.hline(1, 16, 11, "night")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def settle() -> Image.Image:
    """A plain oak box settle seen from behind, 36 x 26: a high planked back with a cap rail rimmed by the range's
    light, square end posts and a low plinth. No knobs, no glint: nothing like the Pew Mimic. Bottom centre (18, 26)."""
    W, H = 36, 26
    c = PCanvas(W, H)
    c.rect(2, 3, 32, 19, "plum")           # the planked back
    for x in range(7, 33, 5):              # plank seams
        c.vline(x, 5, 20, "dusk")
    c.hline(3, 32, 12, "wine")             # the middle rail
    c.hline(3, 32, 13, "dusk")
    c.rect(0, 1, 36, 3, "wine")            # cap rail, its top edge in the firelight
    c.hline(0, 35, 0, "apricot")
    c.hline(1, 34, 3, "dusk")
    for x0 in (0, 33):                     # square end posts
        c.rect(x0, 1, 3, 23, "dusk")
        c.vline(x0 + 1, 1, 22, "plum")
        c.set(x0 + 1, 0, "apricot")
    c.rect(1, 21, 34, 3, "night")          # plinth
    c.hline(2, 33, 21, "dusk")
    c.rect(1, 24, 3, 2, "night")           # feet
    c.rect(32, 24, 3, 2, "night")
    return c.finalize(W + 2, H + 2, do_rim=False, align_bottom=1)


def build_kitchen() -> list[tuple[str, str, list[PropDef]]]:
    props: list[PropDef] = [
        static_prop("range", kitchen_range(), anchor=(33, 49), role="landmark", placement="kn_range sprite; anchor = footprint bottom"),
        static_prop("copper", copper(), anchor=(13, 23), role="landmark", placement="kn_range sprite (look copper)"),
        static_prop("dresser", dresser(), anchor=(16, 37), placement="against a wall"),
        PropDef(key="sink", frames=[sink(i) for i in range(5)], anchor=(15, 25), ms=[2400.0, 80.0, 80.0, 80.0, 220.0],
                placement="scullery wall"),
        static_prop("larder_shelves", larder_shelves(), anchor=(23, 27), placement="larder back wall"),
        static_prop("flour_sacks", flour_sacks(), anchor=(10, 13), placement="larder or by the table"),
        static_prop("settle", settle(), anchor=(19, 27), placement="kn_settle sprite; anchor = footprint bottom"),
    ]
    return [("manor_kitchen", "Manor Kitchen", props)]


if __name__ == "__main__":
    for sheet_id, title, props in build_kitchen():
        meta = pack_atlas(sheet_id, title, props)
        if len(sys.argv) > 1:
            out = Path(sys.argv[1])
            out.mkdir(parents=True, exist_ok=True)
            bg = Image.new("RGBA", (360, 60), (61, 44, 92, 255))
            x = 4
            for p in props:
                im = p.frames[0]
                bg.alpha_composite(im, (x, 56 - im.height))
                x += im.width + 4
            bg.resize((bg.width * 4, bg.height * 4), Image.NEAREST).save(out / "kitchen_preview.png")
        print(sheet_id, len(props), meta["sheet_size"])
