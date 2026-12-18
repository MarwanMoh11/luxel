"""Wick at the density of candidate C, using the same frame rectangles as the game.

uv run --no-project --with pillow --with numpy python tools/hd_art/wide_cast_wick.py
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
LOOK = ROOT / "docs/fullgame/hdlook"
PROOFS = LOOK / "wide/cast_wick"
SOURCE = ROOT / "luxel/art/wick"
TARGET = ROOT / "luxel/art_wide/wick"
# Use the approved line and dither passes directly. Leave the mock directory untouched.
sys.dont_write_bytecode = True
sys.path.insert(0, str(LOOK / "stardew"))
import faithful2x as art

LIGHT = {"apricot", "gold", "coral", "cream", "sky", "ice"}


def lift_sparks(g):
    # Separate loose sparks BEFORE the underlay can connect diagonally adjacent
    # motes into a thick ribbon (especially the zip and muzzle flashes).
    dots = []
    for y in range(1, len(g) - 1):
        for x in range(1, len(g[y]) - 1):
            c = g[y][x]
            if c not in LIGHT:
                continue
            sides = (g[y][x-1], g[y][x+1], g[y-1][x], g[y+1][x])
            # The inner ring of lantern sparks touches the lamp's dark edge.
            if not any(sides) or (c in ("gold", "apricot") and None in sides
                                  and all(s in (None, "night", "void", "plum", "gold", "apricot") for s in sides)):
                dots.append((2*x, 2*y, c))
    for X, Y, _ in dots:
        g[Y//2][X//2] = None
    return dots


def join_pose(g, name, direction):
    # In the original the bob leaves 1-2 blank scanlines between head and
    # collar in these two poses. Continue the cloth across the gap, inside
    # the overlap of the two parts. No movement of head, hands or feet.
    if (name, direction) in {("bare_dash", "back"), ("brace", "front")}:
        for y, row in enumerate(g[:-1]):
            if any(row) or not any(g[y+1]) or g[y+1].count("ice") < 2:
                continue
            top = y-1
            while top >= 0 and not any(g[top]):
                top -= 1
            if top >= 0 and y-top <= 2:
                band = [c if g[top][x] else None for x, c in enumerate(g[y+1])]
                for k in range(top+1, y+1):
                    g[k] = band.copy()
    # Let the shaded sleeve reach the scarf even when it was joined only
    # at a corner that the finer outline cuts away.
    if direction == "front" and (name.startswith("crawl") or name == "rise"):
        for row in g:
            for x in range(2, len(row)-1):
                if row[x-2:x+2] == ["plum", "void", None, "stone"]:
                    row[x] = "night"
    if direction == "side" and name == "rise":
        for row in g:
            for x in range(2, len(row)-2):
                if row[x-2:x+3] == ["dusk", "night", None, "night", "wine"]:
                    row[x] = "plum"
    if direction == "back" and name == "crawl_try":
        # The feet kick below the lifted wings. Join to the two notches
        # in the wing outline when the kick opens a gap.
        for y in range(2, len(g)-1):
            for x, c in enumerate(g[y]):
                if c != "wine" or g[y+1][x] != "plum" or g[y-1][x]:
                    continue
                if "void" in g[y-1][x-1:x+2] or "void" in g[y-2][x-1:x+2]:
                    g[y-1][x] = "plum"
                    if g[y-2][x-1:x+2] == ["void", None, "void"]:
                        g[y-2][x] = "void"


def ink_corners(o, underlay):
    # Where two perpendicular strokes both lost their outside pixel, put
    # back the missing elbow rather than leaving holes at feet and antennae.
    for y in range(1, len(o)-1):
        for x in range(1, len(o[y])-1):
            if o[y][x] or underlay[y][x] not in art.DARK:
                continue
            sides = (o[y][x-1], o[y][x+1], o[y-1][x], o[y+1][x])
            if any(c and c not in art.DARK for c in sides):
                o[y][x] = underlay[y][x]


def face_and_scarf(g, o):
    """Match the shine against the face plate, never the moth eyes on the wings."""
    for y in range(1, len(g) - 1):
        row = g[y]
        for x in range(1, len(row) - 2):
            if row[x+1] != "night" or g[y+1][x] != "night":
                continue
            # The Keeper cloak uses a cream plate with mauve glints.
            if ((row[x] == "ice" and row[x-1] == "stone") or
                    (row[x] == "mauve" and row[x-1] == "cream")):
                if o[2*y][2*x+1] in ("ice", "night", "mauve"):
                    o[2*y][2*x+1] = "cream"
                if o[2*y+1][2*x] in ("night", "mauve"):
                    o[2*y+1][2*x] = "ice"

        # The ribbing begins one fine pixel below the scarf's leading edge.
        # Require a band of ice, even when the flare lights part of it cream.
        if row.count("ice") >= 5 and g[y+1].count("ice") >= 3:
            band = [x for x in range(len(row)-2) if row[x:x+3] == ["ice"]*3]
            if not band:
                continue
            left, right = band[0], band[-1]+3
            for X in range(max(0, 2*left-1), 2*right, 3):
                for Y in range(2*y + 1, 2*y + 4):
                    if o[Y][X] == "ice":
                        o[Y][X] = "sky"
            break


def coat(g, o):
    # Start at the diagonal rose braid over the plum lining. The lit crease
    # sits just right of the centre fold. Do not embroider wing spots or hands.
    for y, row in enumerate(g[:-1]):
        braid = [x for x, c in enumerate(row) if c == "rose" and g[y+1][x] == "plum"]
        if len(braid) < 2 or y < 3:
            continue
        left = 2 * braid[0]
        for Y in range(2*y-6, 2*y+3, 2):
            for X in range(left, min(left + 22, len(o[Y]))):
                if o[Y][X] == "wine" and o[Y][X-1] == "plum":
                    o[Y][X] = "coral"
        for r in range(y, min(y+3, len(g)-1)):
            for x, c in enumerate(g[r]):
                if c != "rose" or g[r+1][x] != "plum":
                    continue
                for X in (2*x, 2*x+1):
                    for Y in (2*r, 2*r+1):
                        if o[Y][X] == "rose" and (X-left + Y-2*y) % 3 == 1:
                            o[Y][X] = "coral"
        break


def hood(g, o):
    # Keep the blue cowl and dark face intact. Sharpen the west rim and
    # the descending shutter, leaving the blink as drawn on the original.
    for y, row in enumerate(g):
        for x, c in enumerate(row):
            X, Y = 2*x, 2*y
            if c == "sky" and x+1 < len(row) and row[x+1] in ("deep", "blue"):
                for line in o[Y:Y+2]:
                    if line[X+1] == "sky":
                        line[X+1] = row[x+1]
            if c == "sky" and row.count("sky") > 5 and y and g[y-1][x] == "night":
                o[Y][X] = o[Y][X+1] = "deep"
            if c == "ice" and x and row[x-1] == "blue" and o[Y][X+1] == "ice":
                o[Y][X+1] = "cream"


def paint(frame, name, direction, index):
    # Tumble is four quarter turns. Work upright, then put the drawing back in
    # the same rectangle without a resampling or a second rotation about the rig.
    angle = (90 if direction == "back" else -90) * index if name == "tumble" else 0
    g = art.grid(frame.rotate(-angle, expand=True) if angle else frame)
    join_pose(g, name, direction)
    dots = lift_sparks(g)
    o = art.epx(g)
    underlay = [line.copy() for line in o]
    art.redither(g, o)
    art.thin(o)
    ink_corners(o, underlay)
    art.sparks(o)
    if name.startswith("hood_"):
        hood(g, o)
    face_and_scarf(g, o)
    if direction == "front" and not name.startswith("kcloak_"):
        coat(g, o)
    # A single remnant of dark outline can be left behind by a tight turn.
    for y in range(1, len(o)-1):
        for x in range(1, len(o[y])-1):
            if o[y][x] in art.DARK and sum(bool(c) for r in o[y-1:y+2] for c in r[x-1:x+2]) == 1:
                o[y][x] = None
    for x, y, c in dots:
        o[y][x] = c
    assert o != underlay, (name, direction, index, "untouched underlay")
    result = art.img(o)
    return result.rotate(angle, expand=True) if angle else result


def crop(sheet, rect, density=1):
    x, y, w, h = rect
    return sheet.crop(tuple(v * density for v in (x, y, x+w, y+h)))


def contacts(rows, source, wide):
    """Three matched frames per row. Both versions use the very same crop."""
    PROOFS.mkdir(parents=True, exist_ok=True)
    font = ImageFont.load_default(size=19)
    small = ImageFont.load_default(size=15)
    for start in range(0, len(rows), 9):
        page = rows[start:start+9]
        samples = []
        for row, name, direction, rects in page:
            last = len(rects) - 1
            picks = [0, (last+1)//2, last]
            if name == "idle":
                picks = [0, 5, 10]  # the blink
            frames = [crop(source, rects[i]) for i in picks]
            bounds = [frame.getbbox() for frame in frames]
            box = tuple((min if k < 2 else max)(b[k] for b in bounds) for k in range(4))
            pairs = [(fr.crop(box), crop(wide, rects[i], 2).crop(tuple(2*v for v in box)))
                     for i, fr in zip(picks, frames)]
            samples.append((row, name, direction, picks, pairs))
        step = max(a.width for *_, pairs in samples for a, b in pairs) * 8 + 20
        width = 208 + 6*step
        height = 54 + sum(pairs[0][0].height * 8 + 24 for *_, pairs in samples)
        canvas = Image.new("RGB", (width, height), art.C["void"])
        draw = ImageDraw.Draw(canvas)
        draw.text((14, 14), "WICK    /    %03d - %03d" % (start, page[-1][0]), art.C["cream"], font)
        for j in range(6):
            draw.text((204 + step*j + step//2, 25), "WIDE   2x" if j % 2 else "TODAY",
                      art.C["gold" if j % 2 else "stone"], font, anchor="mm")
        top = 50
        for row, name, direction, picks, pairs in samples:
            h = pairs[0][0].height * 8 + 24
            mid = top + h//2
            draw.text((14, mid-39), f"{row:03}    {direction}", art.C["sky"], small)
            draw.text((14, mid-13), name, art.C["cream"], font)
            draw.text((14, mid+16), "Frames   " + "   /   ".join(map(str, picks)), art.C["stone"], small)
            for j, pair in enumerate(pairs):
                x = 204 + 2*step*j
                draw.rectangle((x, top, x + 2*step-6, top+h-6), art.C["dusk"])
                for k, fr in enumerate(pair):
                    zoom = 8 if k == 0 else 4
                    img = fr.resize((fr.width*zoom, fr.height*zoom), Image.Resampling.NEAREST)
                    canvas.paste(img, (x+k*step+(step-img.width)//2-3, top+9), img)
            top += h
        canvas.save(PROOFS / f"wick_{start:03}-{page[-1][0]:03}.png")


def main():
    data = json.loads((SOURCE / "wick.json").read_text())
    assert list(SOURCE.rglob("*.png")) == [SOURCE / data["sheet"]]
    source = Image.open(SOURCE / data["sheet"]).convert("RGBA")
    assert list(source.size) == data["sheet_size"]
    size = tuple(2*v for v in source.size)
    assert max(size) <= 16384
    wide = Image.new("RGBA", size)
    covered = Image.new("RGBA", source.size)
    rows = sorted((d["row"], name, direction, d["rects"])
                  for name, a in data["animations"].items() for direction, d in a["dirs"].items())
    for number, (row, name, direction, rects) in enumerate(rows):
        assert row == number
        for i, rect in enumerate(rects):
            x, y, w, h = rect
            assert (x, y) == (i*w, row*h) and x+w <= source.width and y+h <= source.height
            frame = crop(source, rect)
            twin = paint(frame, name, direction, i)
            assert twin.size == (2*w, 2*h) and twin.getbbox()
            assert twin.tobytes() != frame.resize(twin.size, Image.Resampling.NEAREST).tobytes()
            covered.paste(frame, (x, y))
            wide.paste(twin, (2*x, 2*y))
    assert covered.tobytes() == source.tobytes(), "Pixels outside declared frames"
    allowed = {c + (255,) for c in art.C.values()} | {(0, 0, 0, 0)}
    assert all(c in allowed for _, c in wide.getcolors())
    TARGET.mkdir(parents=True, exist_ok=True)
    wide.save(TARGET / data["sheet"])
    contacts(rows, source, wide)
    print(f"WICK PASS  {len(rows)} rows, {sum(len(r[-1]) for r in rows)} frames, {wide.size}")


if __name__ == "__main__":
    main()
