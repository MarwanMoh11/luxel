"""Hollow scenery and shaft animation. Run from root with
uv run --no-project --with numpy --with pillow python -m tools.epic.themes.props.sets_hollow
after drawing Wick's bare rows. Every frame is on the Last Light grid.
"""
import json
import math
from PIL import Image
from .draw_kit import PCanvas, PROPS_OUT_DIR, anim_prop, pack_atlas, static_prop
from .sets_hollow_toys import hollow_toy_props


def lamp():
    c = PCanvas(16, 32)
    c.ellipse(8, 30, 7, 2, "void")
    c.bevel(5, 13, 5, 15, "plum", "mauve", "night")
    c.bevel(3, 26, 10, 4, "dusk", "mauve", "night")
    c.bevel(2, 28, 13, 2, "night", "plum", "night")
    c.bevel(3, 7, 10, 11, "void", "mauve", "night")
    c.rect(4, 8, 6, 7, "night")
    c.rect(5, 9, 4, 4, "deep")
    c.hline(5, 6, 9, "sky")
    c.vline(7, 10, 11, "void")
    c.set(8, 12, "void")
    c.vline(10, 8, 15, "plum")
    for i in range(4):
        c.hline(1 + i, 14 - i, 7 - i, ["night", "mauve", "plum", "dusk"][i])
    c.bevel(6, 1, 4, 4, "void", "stone", "night")
    c.hline(2, 6, 6, "stone")
    c.hline(3, 10, 17, "mauve")
    c.rect(5, 21, 3, 3, "night")
    c.vline(8, 14, 21, "void")
    return c.im


def roots(f):
    c = PCanvas(28, 36)
    for x, length, phase in [(4, 18, 2), (20, 25, 4), (13, 33, 0), (9, 24, 1), (24, 13, 3)]:
        for y in range(length):
            u = y / length
            dx = 2 * math.sin(phase + y * .3) + u * math.sin(f * math.pi / 4 + phase)
            a = x + round(dx)
            w = 1 + int(4 * (1 - u))
            c.rect(a, y, w, 1, "void")
            if w > 1:
                c.set(a, y, "plum" if y % 7 < 3 else "dusk")
            if w > 3:
                c.set(a + 1, y, "night")
            if y == length - 5:
                c.rect(a - 1, y, 4, 2, "night")
                c.set(a - 1, y, "mauve")
    return c.im


def drip(f):
    c = PCanvas(11, 32)
    c.ellipse(5, 3, 5, 3, "void")
    h = min(11, 4 + f)
    c.rect(4, 3, 3, h, "void")
    c.vline(4, 6, h, "dusk")
    y = 3 + h + max(0, f - 7) ** 2
    c.ellipse(5, y, 2, 2, "night")
    c.set(4, y, "mauve")
    if f == 11:
        c.hline(2, 8, 30, "dusk")
        c.set(2, 28, "mauve")
    return c.im


def bell():
    c = PCanvas(32, 24)
    c.ellipse(16, 21, 13, 2, "void")
    c.bevel(23, 7, 8, 7, "void", "stone", "plum")
    for x in range(8, 26):
        r = 5 + round(5 * ((25 - x) / 17) ** 3)
        y = 14 - x // 7
        c.vline(x, y - r, y + r, "mauve")
        c.vline(x, y + 1, y + r, "plum")
        c.vline(x, y + r - 1, y + r, "night")
        c.vline(x, y - r, y - r + 1, "stone")
        if x <= 17:
            c.set(x, y - r, "cream")
        if x in [12, 13, 22]:
            c.vline(x, y - r + 1, y + r - 1, "stone" if x == 12 else "dusk")
    for x, rx, ry, col in [(8, 7, 11, "night"), (8, 6, 10, "stone"), (7, 5, 9, "mauve"),
                            (7, 4, 8, "dusk"), (7, 4, 6, "void")]:
        c.ellipse(x, 12, rx, ry, col)
    c.ellipse(5, 16, 2, 3, "plum")
    c.hline(4, 5, 14, "stone")
    for y in range(10):
        x = 16 + (y // 3) % 2 + y // 4
        c.rect(x, y + 6, 2, 1, "night")
        c.set(x - 1, y + 6, "mauve")
    c.hline(11, 25, 20, "night")
    c.hline(19, 24, 18, "dusk")
    return c.im


def shelf(f):
    c = PCanvas(34, 37)
    for row in range(2):
        y = 16 + row * 17
        c.bevel(0, y, 34, 4, "dusk", "mauve", "void")
        c.hline(3, 9, y, "stone")
        for i in range(3):
            x = 2 + 10 * i + row
            h = [10, 12, 8, 11, 9, 13][row * 3 + i]
            c.bevel(x + 2, y - h - 3, 5, 5, "plum", "mauve", "void")
            c.bevel(x, y - h, 9, h, "deep", "dusk", "void")
            c.rect(x + 1, y - h + 2, 6, h - 3, "night")
            c.rect(x + 1, y - h + 1, 1, 3, "sky")
            c.hline(x + 1, x + 6, y - 2, "deep")
            t = (f + 3 * i + row) % 8
            c.rect(x + 3, y - 5 - (t in [3, 4]), 2, 2, ["plum", "mauve", "coral", "apricot", "coral", "mauve", "plum", "dusk"][t])
    return c.im


def broken(glass):
    c = PCanvas(18, 9)
    # Contact shadows under irregular shattered fragments (no identical geometric triangles)
    c.ellipse(9, 7, 8, 2, "void")
    if glass:
        # Curved broken apothecary jar shards + glint
        c.rect(2, 4, 5, 3, "night")
        c.hline(3, 6, 4, "sky")
        c.hline(3, 5, 5, "deep")
        c.set(3, 4, "ice")
        c.rect(9, 3, 4, 4, "night")
        c.vline(10, 3, 5, "sky")
        c.set(10, 3, "ice")
        c.set(11, 5, "blue")
        c.rect(14, 5, 3, 2, "deep")
        c.set(15, 5, "sky")
    else:
        # Curved broken bell-metal rim fragments
        c.rect(1, 4, 6, 3, "night")
        c.hline(2, 6, 4, "stone")
        c.hline(2, 5, 5, "mauve")
        c.set(3, 4, "cream")
        c.rect(9, 3, 5, 4, "night")
        c.hline(10, 12, 3, "stone")
        c.hline(10, 13, 4, "mauve")
        c.hline(10, 13, 5, "plum")
        c.rect(15, 5, 2, 2, "mauve")
        c.set(15, 5, "stone")
    return c.im


def tumble():
    # A complete somersault: tuck, show the back of the hood, unfurl. Sample the original
    # sprites on the game grid once, so the spin never acquires hi-res edges on a large display.
    src = PROPS_OUT_DIR.parent / "wick"
    anim = json.loads((src / "wick.json").read_text())["animations"]
    wick = Image.open(src / "wick.png").convert("RGBA")

    def frame(i):
        kind = "bare_dash" if 3 <= i < 10 else "bare_walk"
        direction = "front" if i in (0, 1, 14, 15) else "back" if 6 <= i <= 9 else "side"
        data = anim[kind]["dirs"][direction]
        x, y, w, h = data["rects"][(i // 2) % data["frames"]]
        body = wick.crop((x, y, x + w, y + h))
        body = body.crop(body.getbbox())
        im = Image.new("RGBA", (40, 40))
        im.paste(body, (20 - body.width // 2, 20 - body.height // 2))
        return im.rotate(-22.5 * i, resample=Image.Resampling.NEAREST)

    return anim_prop("tumble", frame, 16, 70, (20, 20), role="cinematic")


if __name__ == "__main__":
    pack_atlas("hollow", "The Hollow under the Bell", [
        static_prop("dead_lamp", lamp()), anim_prop("root_hang", roots, 8, 250),
        anim_prop("tar_drip", drip, 12, 166.667), static_prop("fallen_bell", bell()),
        anim_prop("jar_shelf", shelf, 8, 250), static_prop("bell_shard", broken(False)),
        static_prop("jar_broken", broken(True)), tumble(),
    ] + hollow_toy_props())
