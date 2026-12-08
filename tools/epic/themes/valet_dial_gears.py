"""The Valet's turning clock floor as clockwork (D4J "Gear floor", 2026-12-05; notes
docs/fullgame/compete/work/D4J_VALET_ART.md, contract docs/fullgame/compete/work/D4J_VALET.md ART_CONTRACT C).

Marwan: the spinning floor "looks too bland ... add the clock gear texture to it". The two turning rings of the dial
in 1:manor_r5 become a great spoked wheel (inner, r 28-64) and a toothed hour ring (outer, r 64-104), PRE-RENDERED
here frame by frame so the turn stays pixel-crisp at 1x (a rotated sprite would shimmer):
- every frame is drawn at its own angle with the light fixed in the WORLD (upper left, like the hub and the bezel):
  the metal turns under the light, so worn tooth tips catch it as they pass the upper left (the turn reads);
- each ring repeats every 30 degrees, so 30 degrees of frames cover any angle: outer 54 frames (1 px of travel at its
  rim per frame), inner 32 (1 px at r 64);
- where the metal is cut (the wheel's windows, tooth gaps, the seams) the frame is transparent: the ground's still
  lower works and the dark pit show through, so the windows slide over still machinery;
- the planet pinions that sit in the seam between the rings are a separate 10-frame strip; ws_dial_draw.gd orbits
  them at the rings' mean angle and spins them by the rings' difference, so counter-turning rings whirl them;
- floor colours only (night plates, dusk metal, plum lit edges, mauve on worn tips that face the light, void cuts and
  shadows): darker and lower in contrast than the wine/rose warnings drawn over it. No coral, gold, apricot or blue.

Output: luxel/art/islands/1/manor_r5_dial_gears.png + .json (frame layout, read by ws_dial_draw.gd).
Run: uv run --no-project --with pillow --with numpy python tools/epic/themes/valet_dial_gears.py
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import valet_dial as VD  # noqa: E402

ROOT = Path(__file__).resolve().parents[3]
OUT_PNG = ROOT / "luxel/art/islands/1/manor_r5_dial_gears.png"
OUT_JSON = ROOT / "luxel/art/islands/1/manor_r5_dial_gears.json"

PAL = {
    "void": (13, 11, 30), "night": (33, 26, 59), "dusk": (61, 44, 92), "plum": (106, 61, 111),
    "wine": (160, 70, 106), "coral": (226, 114, 91), "apricot": (245, 169, 106), "gold": (255, 217, 140),
    "cream": (255, 244, 220), "pine": (29, 61, 76), "teal": (43, 107, 104), "jade": (76, 158, 120),
    "lime": (163, 207, 125), "deep": (38, 56, 115), "blue": (62, 109, 176), "sky": (120, 169, 218),
    "ice": (199, 229, 239), "mauve": (138, 110, 145), "stone": (194, 167, 174), "rose": (236, 159, 168),
}
FLOOR_OK = {"void", "night", "dusk", "plum", "mauve"}   # the gear floor's colours (BOSS-9: no warm or tell colours)

TAU = math.tau
PERIOD = TAU / 12.0          # both rings repeat every 30 degrees
N_OUTER = 54                 # 0.556 deg a frame: 1.0 px at r 104
N_INNER = 32                 # 0.9375 deg a frame: 1.05 px at r 64
S_OUTER = 208                # frame sizes (the dial's centre on the pixel corner in the middle)
S_INNER = 128
PIN_S = 16                   # a pinion frame (centre on the middle pixel corner)
PIN_TEETH = 6
PIN_FRAMES = 10              # over 60 degrees (its six-fold symmetry)
PIN_R = 63.0                 # the pinions ride the seam between the rings (clear of the wells from r 70)
LIGHT = VD.LIGHT


def _wrap(a):
    return (a + math.pi) % TAU - math.pi


def _per(lt: np.ndarray, n: int, phase: float = 0.0) -> np.ndarray:
    """Signed angle (rad) from the nearest of n evenly spaced marks (marks at phase + k * TAU / n)."""
    step = TAU / n
    a = lt - phase
    return a - np.round(a / step) * step


def _shift(m: np.ndarray, ox: int, oy: int) -> np.ndarray:
    """out[y, x] = m[y - oy, x - ox] (False off the edge): the neighbour that lies (-ox, -oy) away."""
    o = np.zeros_like(m)
    H, W = m.shape
    ys = slice(max(oy, 0), H + min(oy, 0))
    yd = slice(max(-oy, 0), H + min(-oy, 0))
    xs = slice(max(ox, 0), W + min(ox, 0))
    xd = slice(max(-ox, 0), W + min(-ox, 0))
    o[ys, xs] = m[yd, xd]
    return o


def lit_edge(m: np.ndarray) -> np.ndarray:
    """Pixels of m whose upper or left neighbour is not in m: the edge that faces the light."""
    return m & (~_shift(m, 0, 1) | ~_shift(m, 1, 0))


def shade_edge(m: np.ndarray) -> np.ndarray:
    """Pixels of m whose lower or right neighbour is not in m: the edge that turns from the light."""
    return m & (~_shift(m, 0, -1) | ~_shift(m, -1, 0))


def _grid(S: int):
    ys, xs = np.mgrid[0:S, 0:S].astype(np.float64)
    return VD.polar(xs, ys, S / 2.0, S / 2.0)


def _raise(out, m, worn=None):
    """Paint a raised metal part: dusk, plum on the lit edge, void on the shaded edge, mauve where `worn`."""
    out[m] = "dusk"
    out[shade_edge(m)] = "void"
    out[lit_edge(m)] = "plum"
    if worn is not None:
        out[worn & m] = "mauve"


def _rivet(out, x: float, y: float, S: int, on: str | None = None) -> None:
    """A 2x2 rivet head at (x, y) px from the centre: lit pixel up-left, void down-right."""
    ix, iy = int(round(x + S / 2.0)), int(round(y + S / 2.0))
    if 1 <= ix < S and 1 <= iy < S:
        if on is not None and out[iy, ix] is None:
            return
        out[iy - 1, ix - 1] = "plum"
        out[iy - 1, ix] = "dusk"
        out[iy, ix - 1] = "dusk"
        out[iy, ix] = "void"


def _teeth(r, lt, n, r_root, r_tip, w_root, w_tip, phase=0.0):
    """A row of n trapezoid teeth between r_root and r_tip (either way round), half-widths in px."""
    lo, hi = min(r_root, r_tip), max(r_root, r_tip)
    band = (r >= lo) & (r < hi)
    t = np.clip((r - r_root) / (r_tip - r_root), 0.0, 1.0)
    half = w_root + (w_tip - w_root) * t
    return band & (np.abs(_per(lt, n, phase)) * r <= half)


def _radial(r, lt, rx, ry):
    """How much the outward radial direction faces the light (-1..1)."""
    return (rx / np.maximum(r, 1e-6)) * LIGHT[0] + (ry / np.maximum(r, 1e-6)) * LIGHT[1]


# ------------------------------------------------------------------------------------------------- the inner wheel
IN_GAP = 29.0           # r 28-29: the slit against the fixed hub
IN_RIM0, IN_RIM1 = 33.0, 37.5
IN_WEB1 = 54.5
IN_OUT1 = 60.0
IN_TIP = 63.6
SPOKE_HALF = 3.0
BOSS_R = 46.0           # = the dial hooks' radius: a hook rides a boss
WIN_FILLET = 2.5


def inner_frame(ang: float) -> np.ndarray:
    """The inner ring at angle `ang` (rad, + clockwise on screen) as palette names (None = cut through)."""
    S = S_INNER
    r, th, dx, dy = _grid(S)
    lt = _wrap(th - ang)
    out = np.full((S, S), None, dtype=object)
    rad = _radial(r, lt, dx, dy)
    # the ratchet on the hub side: 24 sawtooth teeth hooking inward from the rim (a pawl's teeth), cut between
    t = (lt % (TAU / 24.0)) / (TAU / 24.0)
    depth = np.where(t < 0.62, 4.2 * (t / 0.62), 0.0)
    saw = (r >= IN_GAP) & (r < IN_RIM0) & (r >= IN_RIM0 - depth)
    # the web: an inner rim, 12 spokes with a boss each, an outer rim; the windows between the spokes are cut
    s = np.abs(_per(lt, 12)) * r                                       # px from the nearest spoke's middle line
    web = (r >= IN_RIM0) & (r < IN_OUT1)
    u = s - SPOKE_HALF                                                  # px into the window from the spoke edge
    v = np.minimum(r - IN_RIM1, IN_WEB1 - r)                            # px into the window from the rims
    f = WIN_FILLET
    window = (u > 0) & (v > 0) & ((u >= f) | (v >= f) | ((f - u) ** 2 + (f - v) ** 2 <= f * f))
    metal = (web & ~window) | saw
    teeth = _teeth(r, lt, 36, IN_OUT1, IN_TIP, 3.2, 2.2, phase=TAU / 72.0)        # chunky: 5 px teeth, 5 px gaps
    metal |= teeth
    worn = (teeth & (r > IN_TIP - 1.3) & (rad > 0.45)) | (saw & (r < IN_GAP + 1.4) & (rad < -0.45))
    _raise(out, metal, worn)
    # engraved: a groove round the inner rim and the outer rim (void, the far wall lit dusk)
    for rr in (IN_RIM0 + 2.2, IN_OUT1 - 2.6):
        g = metal & (np.abs(r - rr) < 0.5)
        out[_shift(g, 1, 1) & metal & ~g] = "dusk"
        out[g] = "night"
    # the bosses on the spokes (a lantern hook rides two of them): a raised washer, a void bolt hole
    for k in range(12):
        a = ang + k * PERIOD
        bx, by = BOSS_R * math.cos(a), BOSS_R * math.sin(a)
        db = np.hypot(dx - bx, dy - by)
        boss = db < 4.6
        out[boss] = "dusk"
        out[shade_edge(boss)] = "void"
        out[lit_edge(boss)] = "plum"
        nl = ((dx - bx) * LIGHT[0] + (dy - by) * LIGHT[1]) / np.maximum(db, 1e-6)
        out[boss & (db > 3.4) & (nl > 0.82)] = "mauve"
        out[db < 1.6] = "void"
    # rivets along the outer rim, two to a window
    for k in range(24):
        a = ang + (k + 0.5) * TAU / 24.0
        _rivet(out, 57.0 * math.cos(a), 57.0 * math.sin(a), S)
    out[r < IN_GAP] = None
    out[r >= IN_TIP + 0.4] = None
    return out


# ---------------------------------------------------------------------------------------------- the outer hour ring
OUT_GAP = 65.0          # r 64-65: the seam against the wheel
OUT_RIM0, OUT_RIM1 = 68.6, 71.4
OUT_PLATE0, OUT_PLATE1 = 72.6, 96.0
OUT_BAND1 = 99.2
OUT_TIP = 104.0


def outer_frame(ang: float) -> np.ndarray:
    """The outer ring at angle `ang`: inner teeth, a rim, twelve riveted hour plates, an outer toothed rim."""
    S = S_OUTER
    r, th, dx, dy = _grid(S)
    lt = _wrap(th - ang)
    out = np.full((S, S), None, dtype=object)
    rad = _radial(r, lt, dx, dy)
    tin = _teeth(r, lt, 36, OUT_RIM0, OUT_GAP, 3.2, 2.2, phase=TAU / 72.0)    # inward teeth facing the wheel's
    tout = _teeth(r, lt, 48, OUT_BAND1, OUT_TIP, 4.0, 2.9)                   # 48 teeth against the bezel (7 px)
    rim = (r >= OUT_RIM0) & (r < OUT_RIM1)
    band = (r >= OUT_PLATE1) & (r < OUT_BAND1)
    metal = tin | tout | rim | band
    worn = (tout & (r > OUT_TIP - 1.4) & (rad > 0.45)) | (tin & (r < OUT_GAP + 1.3) & (rad < -0.45))
    # the plates: night, sunk between the rims; a void seam every 30 deg (between the hours)
    plates = (r >= OUT_RIM1) & (r < OUT_PLATE1)
    out[plates] = "night"
    seam = plates & (np.abs(_per(lt, 12, PERIOD / 2.0)) * r < 0.55)
    groove = plates & (np.abs(r - OUT_RIM1 - 0.6) < 0.55)
    p_body = plates & ~seam & ~groove
    out[lit_edge(p_body)] = "dusk"                                     # each plate's lit edge
    out[seam | groove] = "void"
    _raise(out, metal, worn)
    # the hour mark on every plate: an engraved bar from r 86 to 94 (void, its far wall lit dusk)
    hb = plates & (np.abs(_per(lt, 12)) * r < 1.0) & (r > 86.0) & (r < 94.0)
    out[_shift(hb, 1, 1) & plates & ~hb & ~seam] = "dusk"
    out[hb] = "void"
    # minute pips between: two engraved dots a plate, on the band
    for k in range(12):
        for q in (-1, 1):
            a = ang + k * PERIOD + q * PERIOD / 3.0
            px, py = 97.6 * math.cos(a), 97.6 * math.sin(a)
            ix, iy = int(round(px + S / 2.0 - 0.5)), int(round(py + S / 2.0 - 0.5))
            out[iy, ix] = "night"
    # four rivets a plate, in its corners
    for k in range(12):
        c = ang + k * PERIOD
        for rr in (75.6, 92.6):
            off = (PERIOD / 2.0) - 3.6 / rr
            for q in (-1, 1):
                a = c + q * off
                _rivet(out, rr * math.cos(a), rr * math.sin(a), S)
    out[r < OUT_GAP] = None
    out[r >= OUT_TIP] = None
    return out


# -------------------------------------------------------------------------------------------------------- pinions
def pinion_frame(i: int) -> np.ndarray:
    """A brass planet pinion seen from above, turned i/PIN_FRAMES of a tooth (60 deg): six teeth, three windows that
    show the spin at 1x, an axle; a void contour all round so it reads as its own part over the rings' teeth."""
    S = PIN_S
    ys, xs = np.mgrid[0:S, 0:S].astype(np.float64)
    dx, dy = xs + 0.5 - S / 2.0, ys + 0.5 - S / 2.0
    r = np.hypot(dx, dy)
    th = np.arctan2(dy, dx) - i * (TAU / PIN_TEETH) / PIN_FRAMES
    out = np.full((S, S), None, dtype=object)
    body = r < 5.2
    tooth = (r < 7.0) & (np.abs(_per(th, PIN_TEETH)) * np.maximum(r, 1) < np.where(r < 6.1, 2.0, 1.4))
    m = body | tooth
    contour = (_shift(m, 1, 0) | _shift(m, -1, 0) | _shift(m, 0, 1) | _shift(m, 0, -1)) & ~m
    out[contour] = "void"
    out[m] = "plum"
    out[shade_edge(m)] = "dusk"
    out[lit_edge(m)] = "mauve"
    win = np.zeros(m.shape, bool)
    for k in range(3):
        a = k * TAU / 3.0 + i * (TAU / PIN_TEETH) / PIN_FRAMES + TAU / 12.0
        win |= np.hypot(dx - 3.1 * math.cos(a), dy - 3.1 * math.sin(a)) < 1.25
    out[win & body] = "void"
    out[(r < 1.3)] = "night"                                           # the axle
    out[(r < 1.3) & (dx < 0) & (dy < 0)] = "mauve"
    return out


# ------------------------------------------------------------------------------------------------------- the atlas
CALM = True  # D10 CALMFLOOR: the gears' contrast squeezed (calm_floor.squeeze_names); False rebuilds the D4J sheet


def to_rgba(names: np.ndarray) -> np.ndarray:
    if CALM:
        sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
        from themes.calm_floor import squeeze_names  # noqa: E402
        names = squeeze_names(names)
    H, W = names.shape
    a = np.zeros((H, W, 4), np.uint8)
    for nm in set(n for n in names.ravel() if n is not None):
        assert nm in FLOOR_OK, f"colour {nm} is not a floor colour"
        a[names == nm] = (*PAL[nm], 255)
    return a


def build() -> dict:
    from PIL import Image
    cols_o, cols_i = 9, 14
    rows_o = math.ceil(N_OUTER / cols_o)
    rows_i = math.ceil(N_INNER / cols_i)
    W = max(cols_o * S_OUTER, cols_i * S_INNER)
    y_in = rows_o * S_OUTER
    y_pin = y_in + rows_i * S_INNER
    H = y_pin + PIN_S
    atlas = np.zeros((H, W, 4), np.uint8)
    for i in range(N_OUTER):
        x, y = (i % cols_o) * S_OUTER, (i // cols_o) * S_OUTER
        atlas[y:y + S_OUTER, x:x + S_OUTER] = to_rgba(outer_frame(i * PERIOD / N_OUTER))
    for i in range(N_INNER):
        x, y = (i % cols_i) * S_INNER, y_in + (i // cols_i) * S_INNER
        atlas[y:y + S_INNER, x:x + S_INNER] = to_rgba(inner_frame(i * PERIOD / N_INNER))
    for i in range(PIN_FRAMES):
        atlas[y_pin:y_pin + PIN_S, i * PIN_S:(i + 1) * PIN_S] = to_rgba(pinion_frame(i))
    Image.fromarray(atlas, "RGBA").save(OUT_PNG, optimize=True)
    meta = {
        "note": "D4J gear floor (tools/epic/themes/valet_dial_gears.py): frame i of a ring = the ring turned "
                "i * period / frames radians clockwise; draw centred on the dial (the frame's middle pixel corner).",
        "period_deg": 30.0,
        "outer": {"x": 0, "y": 0, "size": S_OUTER, "cols": cols_o, "frames": N_OUTER},
        "inner": {"x": 0, "y": y_in, "size": S_INNER, "cols": cols_i, "frames": N_INNER},
        "pinion": {"x": 0, "y": y_pin, "size": PIN_S, "frames": PIN_FRAMES, "teeth": PIN_TEETH, "r": PIN_R,
                   "count": 4, "pitch_r": 6.3},
    }
    OUT_JSON.write_text(json.dumps(meta, indent=1) + "\n")
    return meta


if __name__ == "__main__":
    m = build()
    print("wrote", OUT_PNG.relative_to(ROOT), Path(OUT_PNG).stat().st_size, "bytes", json.dumps(m["outer"]))
