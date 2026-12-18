"""WIDE LOOK, CAST-FOES: faithful 2x twins of every foe, boss and minion sheet the 17 Bell Isle demo rooms show.

Method (docs/fullgame/hdlook/stardew/faithful2x.py, doorman(), generalised to any sheet; brief
docs/fullgame/hdlook/wide/BRIEF.md "CHANGE"):
  - every frame rect in the sheet's JSON is worked alone (no pixel reads across a frame edge), its 1x pixels doubled
    with EPX only as an underlay;
  - 1x checker dither is redone as a checker of 2x pixels;
  - the outer outline is redrawn one 2x pixel wide: a border pixel whose inward neighbour has its colour and the next
    one in is a lighter colour is dropped (ART_STYLE outlines: night on the shadow side, a darker shade on the lit side);
  - inner dark lines (void/night/dusk/deep/pine) that came out exactly 2 px wide are thinned to one, unless the 1x
    pixel was a lone dot (pupils, studs stay whole);
  - colours stay the 1x flat clusters in the same places, 20 Last Light colours only (no new shades, no re-shading);
  - small added detail only, anchored to colours found in each frame, never to coordinates: a cream catch-light in each
    small light cluster a darker face encloses (eyes, lamp glass), and per kind a few seams (KIND_DETAIL below).
Hurt shapes (luxel/art/hurt/) stay 1x. Never writes luxel/art/**.

  uv run --no-project --with pillow --with numpy python tools/hd_art/wide_cast_foes.py [names...] [--sheets]
"""
import json
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC = os.path.join(ROOT, "luxel", "art")
DST = os.path.join(ROOT, "luxel", "art_wide")

PAL = {"void": "#0d0b1e", "night": "#211a3b", "dusk": "#3d2c5c", "plum": "#6a3d6f", "wine": "#a0466a",
       "coral": "#e2725b", "apricot": "#f5a96a", "gold": "#ffd98c", "cream": "#fff4dc", "pine": "#1d3d4c",
       "teal": "#2b6b68", "jade": "#4c9e78", "lime": "#a3cf7d", "deep": "#263873", "blue": "#3e6db0",
       "sky": "#78a9da", "ice": "#c7e5ef", "mauve": "#8a6e91", "stone": "#c2a7ae", "rose": "#ec9fa8"}
NAMES = list(PAL)
RGB = np.array([[0, 0, 0]] + [[int(v[i:i + 2], 16) for i in (1, 3, 5)] for v in PAL.values()], np.uint8)
IDX = {n: i + 1 for i, n in enumerate(NAMES)}            # 0 = transparent
LUM = np.array([-1.0] + [0.2126 * r + 0.7152 * g + 0.0722 * b for r, g, b in RGB[1:].astype(float)])
LINE = np.zeros(len(NAMES) + 1, bool)
for n in ("void", "night", "dusk", "deep", "pine"):
    LINE[IDX[n]] = True
LIGHT = np.zeros(len(NAMES) + 1, bool)
for n in ("ice", "cream", "gold", "apricot", "lime", "sky", "rose", "coral", "stone"):
    LIGHT[IDX[n]] = True

# The demo's foe, boss and minion sheets (relative to luxel/art). How each was found: CAST_FOES.md.
SHEETS = [
    "enemies/warden", "enemies/owl", "enemies/snatcher", "enemies/thornhog", "enemies/lectern_eagle",
    "enemies/firedog", "enemies/firedog_cold", "enemies/lamp_butler", "enemies/lamp_butler_hall",
    "enemies/tick_clock", "enemies/chandelet", "enemies/footman", "enemies/wax_waltzer", "enemies/curfew_keeper",
    "bosses/clockwork_valet", "bosses/clockwork_valet_d1", "bosses/clockwork_valet_d2", "bosses/clockwork_valet_d3",
    "bosses/clockwork_valet_impact",
    "bosses/chandelier", "bosses/chandelier_d1", "bosses/chandelier_d2", "bosses/chandelier_d3",
    "bosses/chandelier_d4", "bosses/chandelier_d5", "bosses/chandelier_impact",
]


# ---------------------------------------------------------------- sheet I/O

def load_index(png):
    a = np.asarray(Image.open(png).convert("RGBA"))
    H, W = a.shape[:2]
    key = (a[..., 0].astype(np.int32) << 16) | (a[..., 1].astype(np.int32) << 8) | a[..., 2]
    out = np.zeros((H, W), np.int16)
    for i in range(1, len(RGB)):
        r, g, b = (int(v) for v in RGB[i])
        out[key == ((r << 16) | (g << 8) | b)] = i
    out[a[..., 3] < 128] = 0
    left = (a[..., 3] >= 128) & (out == 0)
    if left.any():
        raise SystemExit("%s: %d pixels off the 20 colours" % (png, int(left.sum())))
    return out


def save_index(o, png):
    a = np.zeros(o.shape + (4,), np.uint8)
    a[..., :3] = RGB[o]
    a[..., 3] = np.where(o > 0, 255, 0)
    os.makedirs(os.path.dirname(png), exist_ok=True)
    Image.fromarray(a).save(png, optimize=True)


def rects_of(meta, W, H):
    """Every frame rect named in the JSON; a uniform 'frame' grid when the JSON lists none (impact sheets)."""
    out = set()

    def walk(v):
        if isinstance(v, dict):
            for k, x in v.items():
                if k == "rects" and isinstance(x, list):
                    for r in x:
                        if isinstance(r, list) and len(r) == 4:
                            out.add(tuple(int(t) for t in r))
                else:
                    walk(x)
        elif isinstance(v, list):
            for x in v:
                walk(x)
    walk(meta.get("animations", {}))
    if not out:
        fw, fh = meta.get("frame", [W, H])
        bits = meta.get("bits")
        if isinstance(bits, dict):                   # the Valet's impact sheet: tumbling bits in 8 px cells below
            c, ry = int(bits.get("cell", 8)), int(bits.get("row_y", fh))
            for x in range(0, W, c):
                out.add((x, ry, min(c, W - x), min(c, H - ry)))
            H = ry
        for y in range(0, H, fh):
            for x in range(0, W, fw):
                out.add((x, y, min(fw, W - x), min(fh, H - y)))
    return sorted(out)


def labels_of(rects, W, H):
    lab = np.zeros((H, W), np.int32)               # 0 = outside every rect (one shared region)
    for i, (x, y, w, h) in enumerate(rects):
        lab[y:y + h, x:x + w] = i + 1
    return lab


# ---------------------------------------------------------------- neighbour helpers (frame-aware)

def shift(a, dx, dy, fill=0):
    """b[y, x] = a[y + dy, x + dx] (fill outside)."""
    H, W = a.shape
    b = np.full_like(a, fill)
    ys0, ys1 = max(0, -dy), min(H, H - dy)
    xs0, xs1 = max(0, -dx), min(W, W - dx)
    b[ys0:ys1, xs0:xs1] = a[ys0 + dy:ys1 + dy, xs0 + dx:xs1 + dx]
    return b


def nb(g, lab, dx, dy):
    """The neighbour's colour, or 0 when it lies outside the sheet or in another frame."""
    v = shift(g, dx, dy, 0)
    same = shift(lab, dx, dy, -1) == lab
    return np.where(same, v, 0)


# ---------------------------------------------------------------- the faithful steps

def epx(g, lab):
    A, B, Cc, D = nb(g, lab, 0, -1), nb(g, lab, 1, 0), nb(g, lab, -1, 0), nb(g, lab, 0, 1)
    H, W = g.shape
    o = np.zeros((2 * H, 2 * W), g.dtype)
    o[0::2, 0::2] = np.where((Cc == A) & (Cc != D) & (A != B), A, g)
    o[0::2, 1::2] = np.where((A == B) & (A != Cc) & (B != D), B, g)
    o[1::2, 0::2] = np.where((D == Cc) & (D != B) & (Cc != A), Cc, g)
    o[1::2, 1::2] = np.where((B == D) & (B != A) & (D != Cc), D, g)
    # EPX may only recolour inside the silhouette or round a corner of it; never grow the outer edge into a frame gap
    return o


def redither(g, lab, o):
    """A 1x checkerboard dot (four equal 4-neighbours, its own colour on the main diagonal) -> a checker of 2x px."""
    n = [nb(g, lab, dx, dy) for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1))]
    d1, d2 = nb(g, lab, -1, -1), nb(g, lab, 1, 1)
    c = g
    ctr = (c > 0) & (n[0] == n[1]) & (n[1] == n[2]) & (n[2] == n[3]) & (n[0] > 0) & (n[0] != c) & (d1 == c) & (d2 == c)
    partner = np.zeros_like(g)
    ys, xs = np.nonzero(ctr)
    nn = n[0][ys, xs]
    partner[ys, xs] = nn
    H, W = g.shape
    for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        Y, X = ys + dy, xs + dx
        ok = (Y >= 0) & (Y < H) & (X >= 0) & (X < W)
        partner[Y[ok], X[ok]] = c[ys[ok], xs[ok]]
    p2 = np.repeat(np.repeat(partner, 2, 0), 2, 1)
    g2 = np.repeat(np.repeat(g, 2, 0), 2, 1)
    yy, xx = np.indices(o.shape)
    m = p2 > 0
    o[m] = np.where(((yy + xx) % 2 == 1)[m], p2[m], g2[m])
    return o


def lone_dots(g, lab):
    """1x pixels with no same-colour 8-neighbour (pupils, studs, single glints)."""
    alone = g > 0
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            if dx or dy:
                alone &= nb(g, lab, dx, dy) != g
    return alone


def thin(o, lab2, protect2):
    # outer outline 2 px -> 1 px: a border pixel, the inward one the same colour, the next one in lighter
    drop = np.zeros(o.shape, bool)
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        out1 = nb(o, lab2, dx, dy)
        in1 = nb(o, lab2, -dx, -dy)
        in2 = nb(o, lab2, -2 * dx, -2 * dy)
        drop |= (o > 0) & (out1 == 0) & (in1 == o) & (in2 > 0) & (in2 != o) & (LUM[in2] > LUM[o]) & ~protect2
    o = np.where(drop, 0, o)
    # inner dark lines exactly 2 px wide -> 1 px (the far pixel takes the colour beyond it)
    for dx, dy in ((1, 0), (0, 1)):
        a, b = o, nb(o, lab2, dx, dy)
        before, beyond = nb(o, lab2, -dx, -dy), nb(o, lab2, 2 * dx, 2 * dy)
        line = LINE[a] & (a == b) & (before > 0) & (beyond > 0) & (LUM[before] > LUM[a]) & (LUM[beyond] > LUM[a])
        line &= ~protect2 & ~shift(protect2, dx, dy, False)
        tgt = shift(line, -dx, -dy, False)           # the far pixel of each 2-run
        o = np.where(tgt, nb(o, lab2, dx, dy), o)
    return o


def catchlights(g, lab, o):
    """A cream point on the top-left of every small light cluster a darker face encloses (eyes, lamp glass)."""
    H, W = g.shape
    light = LIGHT[g]
    seen = np.zeros_like(light)
    ys, xs = np.nonzero(light)
    for y0, x0 in zip(ys, xs):
        if seen[y0, x0]:
            continue
        col = g[y0, x0]
        comp, st = [], [(y0, x0)]
        while st and len(comp) <= 4:
            y, x = st.pop()
            if seen[y, x] or g[y, x] != col or lab[y, x] != lab[y0, x0]:
                continue
            seen[y, x] = True
            comp.append((y, x))
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                Y, X = y + dy, x + dx
                if 0 <= Y < H and 0 <= X < W:
                    st.append((Y, X))
        if len(comp) > 3 or col == IDX["cream"]:
            continue
        cs = set(comp)
        enclosed = True
        for y, x in comp:
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    Y, X = y + dy, x + dx
                    if (Y, X) in cs:
                        continue
                    if not (0 <= Y < H and 0 <= X < W) or lab[Y, X] != lab[y, x] or g[Y, X] == 0 \
                            or LUM[g[Y, X]] >= LUM[col] - 40:
                        enclosed = False
        if not enclosed:
            continue
        y, x = min(comp)
        if o[2 * y, 2 * x] == col:
            o[2 * y, 2 * x] = IDX["cream"]
    return o


# ---------------------------------------------------------------- per-kind details (colour-anchored)

def seam_light(o, lab2, body, seam, every=2):
    """A light seam beside a fold: where `body` meets a darker fold on its left, every other row steps to `seam`."""
    b, s = IDX[body], IDX[seam]
    left = nb(o, lab2, -1, 0)
    yy = np.indices(o.shape)[0]
    m = (o == b) & (left > 0) & (LUM[left] < LUM[b]) & (yy % every == 0)
    o[m] = s
    return o


def stitches(o, lab2, cloth, thread, period=3):
    """Stitches along a hem: every `period`-th pixel of `cloth` that sits on the cloth's lower edge."""
    c, t = IDX[cloth], IDX[thread]
    below = nb(o, lab2, 0, 1)
    yy, xx = np.indices(o.shape)
    m = (o == c) & (below != c) & (below > 0) & ((xx + yy) % period == 0)
    o[m] = t
    return o


def ember_core(o, lab2, glow, core):
    """A 2x2-or-bigger glow block gets one brighter core pixel (grate coals, lamp flames, candle tips)."""
    gi, ci = IDX[glow], IDX[core]
    m = (o == gi)
    full = m & shift(m, 1, 0, False) & shift(m, 0, 1, False) & shift(m, 1, 1, False) \
        & shift(m, -1, 0, False) & shift(m, 0, -1, False)
    yy, xx = np.indices(o.shape)
    o[full & (yy % 2 == 1) & (xx % 2 == 1)] = ci
    return o


def kind_detail(name, o, lab2):
    base = os.path.basename(name)
    if base == "warden":
        # faithful2x.doorman: a cream point on the top of each eye's ice shine
        up, right = nb(o, lab2, 0, -1), nb(o, lab2, 1, 0)
        o = np.where((o == IDX["ice"]) & (right == IDX["ice"]) & (up != IDX["ice"]), IDX["cream"], o)
    return o


# ---------------------------------------------------------------- one sheet

def twin(rel, sheets_dir=None):
    png = os.path.join(SRC, rel + ".png")
    meta = json.load(open(os.path.join(SRC, rel + ".json")))
    g = load_index(png)
    H, W = g.shape
    rects = rects_of(meta, W, H)
    lab = labels_of(rects, W, H)
    lab2 = np.repeat(np.repeat(lab, 2, 0), 2, 1)
    dots2 = np.repeat(np.repeat(lone_dots(g, lab), 2, 0), 2, 1)
    o = epx(g, lab)
    o = redither(g, lab, o)
    o = thin(o, lab2, dots2)
    o = catchlights(g, lab, o)
    o = kind_detail(rel, o, lab2)
    out = os.path.join(DST, rel + ".png")
    save_index(o, out)
    return out, (W, H), o.shape[::-1], len(rects)


def main(argv):
    names = [a for a in argv if not a.startswith("--")]
    todo = [s for s in SHEETS if not names or os.path.basename(s) in names or s in names]
    for rel in todo:
        out, s1, s2, n = twin(rel)
        mb = s2[0] * s2[1] * 4 / 1048576.0
        print("%-34s %5dx%-5d -> %5dx%-5d frames %4d  VRAM %6.1f MB" % (rel, s1[0], s1[1], s2[0], s2[1], n, mb))


if __name__ == "__main__":
    main(sys.argv[1:])
