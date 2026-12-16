"""Arcade character sheets: the playable cast beyond Wick, drawn for the Arcade's walk (front, back and side, idle and
walk), in Wick's sheet format (luxel/art/wick/wick.json: 44x40 frames, feet at 22,36, side faces right, an emit point
per frame for the light).

  pip          Pip the firefly: a hovering firefly, wings beating, its tail the glow (drawn here).
  mini_keeper  the Curfew Keeper as a small chibi: a big bell head, one cold eye, a tiny cloaked body, his snuffer,
               an ember glowing in the bell's mouth (drawn here).
  valet_mini   the Clockwork Valet at half size, taken from his boss sheet (luxel/art/bosses/clockwork_valet.json)
               with a 2x2 majority filter, so every pixel is one of his own colours.

Palette: the 20 Last Light colours only, opaque. Run from the project root:
  uv run --no-project --with pillow python tools/arcade/char_gen.py
Writes luxel/arcade/art/chars/<id>.png + <id>.json, and a preview at docs/fullgame/opengame/work/arcmeta/chars_sheet.png.
"""
import json
import os
from collections import Counter

from PIL import Image

HEX = {
    "void": "#0d0b1e", "night": "#211a3b", "dusk": "#3d2c5c", "plum": "#6a3d6f", "wine": "#a0466a",
    "coral": "#e2725b", "apricot": "#f5a96a", "gold": "#ffd98c", "cream": "#fff4dc", "pine": "#1d3d4c",
    "teal": "#2b6b68", "jade": "#4c9e78", "lime": "#a3cf7d", "deep": "#263873", "blue": "#3e6db0",
    "sky": "#78a9da", "ice": "#c7e5ef", "mauve": "#8a6e91", "stone": "#c2a7ae", "rose": "#ec9fa8",
}
C = {k: tuple(int(v[i:i + 2], 16) for i in (1, 3, 5)) + (255,) for k, v in HEX.items()}
FW, FH = 44, 40
AX, AY = 22, 36
DIRS = ["front", "back", "side"]
OUT = "luxel/arcade/art/chars"
PREVIEW = "docs/fullgame/opengame/work/arcmeta/chars_sheet.png"


class Frame:
    """One 44x40 frame; px(x, y) are offsets from the feet (y up is negative)."""

    def __init__(self):
        self.im = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))

    def px(self, x, y, col):
        X, Y = AX + x, AY + y
        if 0 <= X < FW and 0 <= Y < FH:
            self.im.putpixel((X, Y), C[col])

    def rect(self, x, y, w, h, col):
        for j in range(h):
            for i in range(w):
                self.px(x + i, y + j, col)

    def row(self, y, x0, x1, col):
        for x in range(x0, x1 + 1):
            self.px(x, y, col)

    def outline(self, col="void"):
        """A 1 px outline round every opaque pixel (4-neighbours)."""
        src = self.im.copy()
        w, h = src.size
        for y in range(h):
            for x in range(w):
                if src.getpixel((x, y))[3]:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and src.getpixel((nx, ny))[3]:
                        self.im.putpixel((x, y), C[col])
                        break

    def mirror(self):
        """Left-right about the feet column (x 22)."""
        out = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
        for y in range(FH):
            for x in range(FW):
                nx = 2 * AX - x
                if 0 <= nx < FW:
                    out.putpixel((nx, y), self.im.getpixel((x, y)))
        self.im = out


# ---- Pip -----------------------------------------------------------------------------------------------------

def pip(d, t, walking):
    """t = frame index. The firefly hovers ~9 px up; walking beats the wings every frame and bobs."""
    f = Frame()
    up = (t % 2 == 0) if walking else (t % 4 < 2)
    bob = (-1 if t % 3 == 0 else 0) if walking else (-1 if t % 6 < 3 else 0)
    cy = -11 + bob  # the body's middle
    wy = -3 if up else -1
    if d == "side":
        # tail (glow) behind to the left, head to the right
        f.rect(-6, cy - 1, 4, 4, "lime")
        f.rect(-5, cy, 2, 2, "cream")
        f.px(-6, cy + 2, "jade")
        f.rect(-2, cy - 1, 3, 3, "jade")  # thorax
        f.rect(1, cy - 3, 4, 4, "jade")  # head
        f.px(3, cy - 2, "void")  # eye
        f.px(4, cy - 2, "cream")  # the eye's shine
        f.px(2, cy - 4, "lime")  # antenna
        f.px(3, cy - 5, "lime")
        f.px(4, cy - 6, "gold")
        f.rect(-3, cy - 3 + wy, 4, 2, "ice")  # the near wing
        f.px(-4, cy - 3 + wy, "sky")
        f.px(-1, cy + 2, "teal")  # legs
        f.px(1, cy + 2, "teal")
    else:
        back = d == "back"
        f.rect(-2, cy + 1, 5, 4, "lime")  # tail (glow) below
        f.rect(-1, cy + 2, 3, 2, "cream")
        f.row(cy + 5, -1, 1, "lime")
        f.rect(-2, cy - 1, 5, 2, "jade")  # thorax
        f.rect(-2, cy - 5, 5, 4, "jade")  # head
        if not back:
            f.px(-1, cy - 4, "void")
            f.px(1, cy - 4, "void")
            f.px(-1, cy - 3, "teal")
            f.px(1, cy - 3, "teal")
            f.px(0, cy - 2, "lime")  # a little smile glow
        else:
            f.row(cy - 4, -1, 1, "teal")  # the back of the head
        f.px(-2, cy - 6, "lime")  # antennae
        f.px(-3, cy - 7, "gold")
        f.px(2, cy - 6, "lime")
        f.px(3, cy - 7, "gold")
        for s in (-1, 1):  # wings
            x0 = -6 if s < 0 else 3
            f.rect(x0, cy - 3 + wy, 4, 3, "ice")
            f.px(x0 + (0 if s < 0 else 3), cy - 3 + wy, "sky")
            if back:
                f.px(x0 + 1, cy - 2 + wy, "sky")
    f.outline()
    if d == "side":
        pass
    return f, ((-4, cy) if d == "side" else (0, cy + 2))


# ---- the mini Curfew Keeper ----------------------------------------------------------------------------------

def keeper(d, t, walking):
    f = Frame()
    if walking:
        bob = -1 if t in (1, 4) else 0
        step = (0, 1, 1, 0, -1, -1)[t % 6]
    else:
        bob = -1 if t % 4 >= 2 else 0
        step = 0
    blink = (not walking) and t == 5
    by = -9 + bob  # the bell's mouth row
    # legs (two stubs under the cloak), feet alternating when walking
    if d == "side":
        f.rect(-2 + step, -2, 2, 2, "night")
        f.rect(1 - step, -2, 2, 2, "dusk")
    else:
        f.rect(-3, -2 - max(step, 0), 2, 2 + max(step, 0), "night")
        f.rect(1, -2 - max(-step, 0), 2, 2 + max(-step, 0), "night")
        f.px(-3, -1, "dusk")
        f.px(1, -1, "dusk")
    # the cloak (a short cone under the bell)
    for i, y in enumerate(range(by + 1, -2)):
        half = 3 + i // 2
        f.row(y, -half, half - 1, "night")
        f.px(-half, y, "dusk")
    f.row(-3, -5, 4, "dusk")  # the hem
    # the bell head: narrow crown, widening to the mouth
    widths = [3, 5, 7, 8, 8, 9, 9, 9, 10, 10, 10, 11]
    top = by - len(widths)
    for i, hw in enumerate(widths):
        y = top + i
        f.row(y, -hw, hw - 1, "night")
        f.px(-hw, y, "dusk")
        if i > 1:
            f.px(-hw + 1, y, "dusk")
        if 2 <= i <= 8:
            f.px(-hw + 2, y, "plum")  # the moonlit side of the bronze
        if 3 <= i <= 6:
            f.px(hw - 2, y, "dusk")
    f.row(by, -11, 10, "dusk")  # the rim
    f.row(by, -9, -6, "mauve")
    f.row(by + 1, -9, 8, "void")  # the mouth's shadow
    if d != "back":
        f.rect(-2, by + 1, 4, 1, "wine")  # the ember inside him (the light he swallowed)
        f.px(-1, by + 1, "apricot")
        f.px(0, by + 1, "gold")
    f.rect(-1, top - 2, 2, 2, "dusk")  # the crown's knob
    f.px(-1, top - 2, "plum")
    f.px(-6, top + 3, "stone")  # a glint
    # the snuffer pole in his hand beside the bell, the cone at its top
    hx = -13 if d == "back" else 12
    f.rect(hx, by - 8, 1, 12, "mauve")
    f.rect(hx - 1, by - 11, 3, 3, "dusk")
    f.px(hx, by - 12, "plum")
    f.px(hx - 1, by - 9, "plum")
    f.rect(hx - (1 if hx > 0 else 0), by + 3, 2, 1, "stone")  # the little hand
    # the eye
    if d == "front":
        ex, ey = -2, by - 6
    elif d == "side":
        ex, ey = 4, by - 6
    else:
        ex = None
    if ex is not None:
        if blink:
            f.row(ey + 1, ex, ex + 3, "sky")
        else:
            f.rect(ex, ey, 4, 3, "deep")
            f.rect(ex + 1, ey, 2, 3, "ice")
            f.px(ex + 1, ey + 1, "cream")
            f.px(ex, ey + 1, "sky")
            f.px(ex + 3, ey + 1, "sky")
    else:
        f.row(by - 6, -4, 3, "dusk")  # a seam round the back
    f.outline()
    emit = (0, by + 1) if d != "back" else (0, by - 3)
    return f, emit


# ---- the Valet at half size ----------------------------------------------------------------------------------

def valet_frames(src_json):
    data = json.load(open(src_json))
    sheet = Image.open(os.path.join(os.path.dirname(src_json), data["sheet"])).convert("RGBA")
    sax, say = data["anchor"]
    pal_set = set(C.values())

    def shrink(rect):
        x0, y0, w, h = rect
        fr = sheet.crop((x0, y0, x0 + w, y0 + h))
        f = Frame()
        for oy in range(FH):
            for ox in range(FW):
                sx = (ox - AX) * 2 + sax
                sy = (oy - AY) * 2 + say
                cols = []
                for dy in (0, 1):
                    for dx in (0, 1):
                        X, Y = sx + dx, sy + dy
                        if 0 <= X < w and 0 <= Y < h:
                            p = fr.getpixel((X, Y))
                            if p[3] > 0:
                                cols.append(p[:3] + (255,))
                if len(cols) >= 2:
                    cnt = Counter(cols).most_common()
                    best = cnt[0][0]
                    if len(cnt) > 1 and cnt[0][1] == cnt[1][1] and C["void"] in (cnt[0][0], cnt[1][0]):
                        best = C["void"]  # a tie keeps the outline
                    if best not in pal_set:
                        best = min(pal_set, key=lambda c: sum((a - b) ** 2 for a, b in zip(c[:3], best[:3])))
                    f.im.putpixel((ox, oy), best)
        return f

    out = {}
    for anim, src in (("idle", "routine"), ("walk", "walk")):
        out[anim] = {}
        a = data["animations"][src]
        for d in DIRS:
            dd = a["dirs"][d]
            frames = []
            # half the frames: the walk is 12 frames of 50 ms, the routine 12 of 150 ms
            for i in range(0, len(dd["rects"]), 2):
                frames.append(shrink(dd["rects"][i]))
            ms = [float(dd["ms"][i]) * 2.0 for i in range(0, len(dd["rects"]), 2)]
            out[anim][d] = (frames, ms, bool(a.get("loop", True)))
    return out


# ---- sheets ----------------------------------------------------------------------------------------------------

def build(drawer, counts):
    """counts = {anim: (frames, ms per frame)}."""
    anims = {}
    for anim, (n, ms) in counts.items():
        anims[anim] = {}
        for d in DIRS:
            frames, emits = [], []
            for t in range(n):
                f, e = drawer(d, t, anim == "walk")
                frames.append(f)
                emits.append(list(e))
            anims[anim][d] = (frames, [ms] * n, True, emits)
    return anims


def write(cid, name, anims):
    rows = []
    for anim in anims:
        for d in DIRS:
            rows.append((anim, d))
    cols = max(len(anims[a][d][0]) for a, d in rows)
    sheet = Image.new("RGBA", (cols * FW, len(rows) * FH), (0, 0, 0, 0))
    meta = {"id": cid, "name": name, "version": 1, "palette": "lastlight20", "sheet": cid + ".png",
            "sheet_size": [cols * FW, len(rows) * FH], "frame": [FW, FH], "anchor": [AX, AY],
            "directions": DIRS, "mirror_left": "side faces right; flip horizontally on anchor x for left",
            "animations": {}, "notes": "Generated by tools/arcade/char_gen.py; do not edit by hand."}
    for r, (anim, d) in enumerate(rows):
        entry = anims[anim][d]
        frames, ms, loop = entry[0], entry[1], entry[2]
        emits = entry[3] if len(entry) > 3 else [[0, -10]] * len(frames)
        rects = []
        for i, f in enumerate(frames):
            sheet.paste(f.im, (i * FW, r * FH))
            rects.append([i * FW, r * FH, FW, FH])
        meta["animations"].setdefault(anim, {"loop": loop, "dirs": {}})
        meta["animations"][anim]["dirs"][d] = {"rects": rects, "ms": ms, "emit": emits}
    os.makedirs(OUT, exist_ok=True)
    sheet.save(os.path.join(OUT, cid + ".png"))
    with open(os.path.join(OUT, cid + ".json"), "w") as fh:
        json.dump(meta, fh, indent=1)
    return sheet


def check_palette(im, cid):
    ok = set(C.values())
    for p in im.getdata():
        if p[3] and p not in ok:
            raise SystemExit("%s: off-palette pixel %s" % (cid, p))
        if 0 < p[3] < 255:
            raise SystemExit("%s: a see-through pixel" % cid)


def main():
    sheets = {}
    sheets["pip"] = write("pip", "Pip", build(pip, {"idle": (8, 110.0), "walk": (6, 60.0)}))
    sheets["mini_keeper"] = write("mini_keeper", "The Little Keeper",
                                  build(keeper, {"idle": (8, 160.0), "walk": (6, 90.0)}))
    v = valet_frames("luxel/art/bosses/clockwork_valet.json")
    anims = {}
    for anim in v:
        anims[anim] = {}
        for d in DIRS:
            frames, ms, loop = v[anim][d]
            emits = [[7 if d != "back" else -7, -16]] * len(frames)  # the tray lamp at his hand
            anims[anim][d] = (frames, ms, loop, emits)
    sheets["valet_mini"] = write("valet_mini", "The Clockwork Valet", anims)
    for cid, im in sheets.items():
        check_palette(im, cid)
    # preview: each sheet's first column per row, 4x, on night
    os.makedirs(os.path.dirname(PREVIEW), exist_ok=True)
    k = 4
    pw = sum(min(im.width, FW * 6) for im in sheets.values()) * k // 1
    ph = max(im.height for im in sheets.values()) * k
    prev = Image.new("RGBA", (pw + 40, ph), C["night"])
    x = 0
    for im in sheets.values():
        crop = im.crop((0, 0, min(im.width, FW * 6), im.height))
        prev.alpha_composite(crop.resize((crop.width * k, crop.height * k), Image.NEAREST), (x, 0))
        x += crop.width * k + 10
    prev.save(PREVIEW)
    print("CHAR GEN OK:", ", ".join("%s %dx%d" % (c, im.width, im.height) for c, im in sheets.items()))


if __name__ == "__main__":
    main()
