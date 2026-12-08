"""The great clock dial on the Valet's workshop floor (D4J, 2026-12-04; design docs/fullgame/compete/work/D4J_VALET.md,
art notes docs/fullgame/compete/work/D4J_VALET_ART.md).

The floor of manor_r5's arena is the dial of a great clock the Clockwork Valet winds. Parts, outward from the centre
(DIAL_C = (240, 160) in room pixels):
- hub (r 0-28): a fixed plate of dark brass with a guilloche sunburst, a dark-brass rim and the winding arbor (his
  post, the great hand's pivot). Never moves: painted into the ground.
- inner ring (r 28-64) and outer ring (r 64-104): turn. The GAME draws them (ART_CONTRACT C: code-drawn plates, studs,
  wells; the cog under an open well is the `dial_cog` prop). The ground under them is a plain dark pit. paint_inner /
  paint_outer here are a MOCK-UP of that look for the showcase only (the code's own drawing is what ships).
- bezel (r 104-110): the fixed chapter ring the turning reads against: a dark-brass band, minute dots, a faint bar at
  every hour and one bold XII at the north (stone and cream). Painted into the ground.
The wells' cog light is the only warm floor light (BOSS-9 keeps coral and gold off the floor).

Everything is drawn per pixel in WORLD coordinates for a given ring angle (lit edges stay lit from the upper left
whatever the angle), so the same code paints the ground (static parts) and the turning parts' frame strips
(valet_dial_sheet.py). Palette names only: callers turn them into pixels.
"""
from __future__ import annotations

import math

import numpy as np

TAU = math.tau
DIAL_C = (240, 160)
CALM_PIT = True  # D10 CALMFLOOR (calm_floor.py): the pit under the rings in night, not void; False = D4J

R_HUB = 28.0          # the hub plate's edge (ART_CONTRACT C)
R_IN0, R_IN1 = 28.0, 64.0      # inner ring (code-drawn)
R_OUT0, R_OUT1 = 64.0, 104.0   # outer ring (code-drawn)
R_BEZ1 = 110.0        # the bezel's outer edge
HOOK_R = 46.0         # mock-up: the dial hooks' radius on the inner ring (local angles 0 and pi)
WELL_R = 85.0         # mock-up: a well's centre radius; wells at local angles 0, pi/2, pi, 3pi/2 on the outer ring
WELL_HALF = 14.0      # half the well's length along the ring (px of arc)
LIGHT = (-0.70, -0.71)   # the light comes from the upper left (unit vector pointing TO the light)


def _lit(nx: np.ndarray, ny: np.ndarray) -> np.ndarray:
    """How much a surface normal (nx, ny in screen space) faces the light: -1..1."""
    return nx * LIGHT[0] + ny * LIGHT[1]


def _wrap(a: np.ndarray) -> np.ndarray:
    return (a + math.pi) % TAU - math.pi


def polar(xs: np.ndarray, ys: np.ndarray, cx: float, cy: float):
    dx = xs + 0.5 - cx
    dy = ys + 0.5 - cy
    return np.hypot(dx, dy), np.arctan2(dy, dx), dx, dy


# ------------------------------------------------------------------------------------------------------- static parts
def paint_static(out: np.ndarray, r: np.ndarray, th: np.ndarray, dx: np.ndarray, dy: np.ndarray) -> np.ndarray:
    """The hub, the dark pit under the turning rings and the bezel into `out` (an object array of palette names,
    None = untouched). Returns the mask of pixels painted."""
    m = r < R_BEZ1
    nx, ny = dx / np.maximum(r, 1e-6), dy / np.maximum(r, 1e-6)
    L = _lit(nx, ny)
    wa = _wrap(th + math.pi / 2)                                      # 0 at the north (XII), + clockwise
    # --- the bezel (chapter ring) r 104-110: dark brass, its inner lip lit on the far side, a void lip outside
    bez = (r >= R_OUT1) & (r < R_BEZ1)
    out[bez] = "plum"
    out[bez & (r < R_OUT1 + 1.0) & (L < -0.25)] = "mauve"
    out[bez & (r < R_OUT1 + 1.0) & (L >= -0.25)] = "night"
    out[bez & (r >= R_BEZ1 - 1.2)] = "night"
    out[bez & (r >= R_BEZ1 - 1.2) & (L > 0.3)] = "dusk"
    k = np.round(wa / (TAU / 60.0))
    d_min = np.abs(_wrap(wa - k * TAU / 60.0)) * r
    out[bez & (d_min < 0.55) & (np.abs(r - 107.0) < 0.6)] = "dusk"      # minute dots
    kh = np.round(wa / (TAU / 12.0))
    d_hr = np.abs(_wrap(wa - kh * TAU / 12.0)) * r
    out[bez & (d_hr < 0.7) & (r > 105.0) & (r < 108.8)] = "night"       # hour bars, engraved
    sxii = wa * r                                                       # px along the bezel from XII
    xii = bez & (np.abs(np.abs(sxii) - 2.0) < 1.05) & (r > 104.2) & (r < 109.6)
    out[bez & (np.abs(sxii) < 4.2) & (r > 103.6) & (r < 110.0)] = "night"   # the XII's dark cartouche
    out[xii] = "cream"                                                  # XII: two bold 2 px bars (agy: it vanished)
    out[xii & (r > 108.4)] = "stone"
    out[xii & (sxii < 0) & (np.abs(np.abs(sxii) - 2.0) > 0.4)] = "stone"
    # --- the pit the rings turn over (the game draws them on top every frame): dark, with the still lower works
    #     that show through the turning wheel's windows (Gear floor, 2026-12-05: valet_dial_gears.py)
    pit = (r >= R_HUB) & (r < R_OUT1)
    out[pit] = "night" if CALM_PIT else "void"  # D10 CALMFLOOR: one step up (was void): the gaps between the turning
    # rings stop being near-black holes the Valet's and the footmen's dark bodies sink into (open wells keep their void)
    paint_lower_works(out, r, th, dx, dy)
    # --- the hub r 0-28: dark brass (never blue: the foes' moon rim must read on it), a sunburst engraving, a rim
    #     of riveted brass, the winding arbor
    hub = r < R_HUB
    out[hub] = "dusk"
    burst = (np.abs(_wrap(th * 12)) < 0.30 * np.maximum(r, 1) / R_HUB + 0.06)  # 12 rays, thin at the centre
    out[hub & burst & (r > 9) & (r < 23)] = "night"
    out[hub & (np.abs(r - 16.0) < 0.55)] = "night"                    # an engraved circle
    rim_ = hub & (r >= R_HUB - 3.0)
    out[rim_] = "plum"                                                  # the dark-brass rim
    out[rim_ & (r >= R_HUB - 1.0)] = "night"
    out[rim_ & (r < R_HUB - 1.0) & (L > 0.25)] = "mauve"
    out[rim_ & (r < R_HUB - 1.0) & (L < -0.35)] = "dusk"
    out[hub & (r < R_HUB - 3.0) & (r >= R_HUB - 4.0)] = "night"
    for kk in range(12):                                               # rivets in the rim at the hours
        a = kk * TAU / 12.0
        rx, ry = (R_HUB - 1.8) * math.cos(a), (R_HUB - 1.8) * math.sin(a)
        out[hub & (np.hypot(dx - rx, dy - ry) < 0.75)] = "stone"
    boss = r < 7.5
    out[boss] = "plum"
    out[boss & (r > 5.8) & (L > 0.1)] = "mauve"
    out[boss & (r > 5.8) & (L <= 0.1)] = "night"
    arb = (np.abs(dx) < 2.0) & (np.abs(dy) < 2.0)                   # the square arbor (the great hand's pivot)
    out[arb] = "void"
    out[arb & (dx < -0.9) & (dy < -0.9)] = "night"
    return m


def _nb(m: np.ndarray, ox: int, oy: int) -> np.ndarray:
    """out[y, x] = m[y - oy, x - ox], False off the edge."""
    o = np.zeros_like(m)
    H, W = m.shape
    o[max(oy, 0):H + min(oy, 0), max(ox, 0):W + min(ox, 0)] = m[max(-oy, 0):H + min(-oy, 0), max(-ox, 0):W + min(-ox, 0)]
    return o


def paint_lower_works(out: np.ndarray, r: np.ndarray, th: np.ndarray, dx: np.ndarray, dy: np.ndarray) -> None:
    """The still drive plate under the turning wheel (seen only through its windows, r 37-55): a night disc with five
    big lightening holes and an engraved ring, lit dusk on the upper left. Calm and dim on purpose: machinery below
    the floor, never a hole, never busier or brighter than the turning metal above it (five holes against the
    wheel's twelve windows, so what shows through changes as the wheel turns)."""
    body = (r >= 34.0) & (r < 58.0)
    holes = np.zeros(r.shape, bool)
    for kk in range(5):
        a = (kk + 0.25) * TAU / 5.0
        holes |= np.hypot(dx - 46.0 * math.cos(a), dy - 46.0 * math.sin(a)) < 5.5
    m = body & ~holes
    out[m] = "night"
    out[m & (~_nb(m, 0, -1) | ~_nb(m, -1, 0))] = "void"
    out[m & (~_nb(m, 0, 1) | ~_nb(m, 1, 0))] = "dusk"
    ring = m & (np.abs(r - 46.0) < 0.5) & ~_nb(holes, 0, 0)
    out[ring] = "void"                                                   # an engraved ring through the holes
    out[_nb(ring, 1, 1) & m & ~ring] = "dusk"


# ------------------------------------------------------------------- MOCK-UP of the code-drawn rings (showcase only)
def _plates(out, ring, r, lt, r0, r1, base: str, seam: str) -> None:
    """ART_CONTRACT C's rings: plates in night/dusk, a 1 px radial seam every 15 degrees, 1 px mauve rims."""
    out[ring] = base
    k = np.round(lt / (TAU / 24.0))
    d = np.abs(_wrap(lt - k * TAU / 24.0)) * r
    out[ring & (d < 0.55)] = seam
    out[ring & ((r < r0 + 1.0) | (r >= r1 - 1.0))] = "mauve"


def paint_inner(out: np.ndarray, r: np.ndarray, th: np.ndarray, dx: np.ndarray, dy: np.ndarray, ang: float) -> np.ndarray:
    """Mock-up: the inner ring at angle `ang` (radians, + = clockwise on screen), its two hook bosses."""
    ring = (r >= R_IN0 + 1.0) & (r < R_IN1)
    lt = _wrap(th - ang)
    _plates(out, ring, r, lt, R_IN0 + 1.0, R_IN1, "night", "dusk")
    for a0 in (0.0, math.pi):
        bx, by = HOOK_R * math.cos(ang + a0), HOOK_R * math.sin(ang + a0)
        db = np.hypot(dx - bx, dy - by)
        out[ring & (db < 3.5)] = "dusk"
        out[ring & (db < 3.5) & (db > 2.4)] = "mauve"
        out[ring & (db < 1.2)] = "void"
    return ring


def well_open_mask(r: np.ndarray, th: np.ndarray, ang: float, w: int, k: float) -> np.ndarray:
    """Where well `w` (0..3) shows its pit when its plates are open by k (0..1)."""
    if k <= 0.0:
        return np.zeros(r.shape, bool)
    s = _wrap(th - ang - w * math.pi / 2) * WELL_R
    return (np.abs(s) < WELL_HALF * k) & (r >= 70.0) & (r < 100.0)


def paint_outer(out: np.ndarray, r: np.ndarray, th: np.ndarray, dx: np.ndarray, dy: np.ndarray, ang: float,
                wells=(0.0, 0.0, 0.0, 0.0), cog: float = 0.0) -> np.ndarray:
    """Mock-up: the outer ring at angle `ang`, twelve cream studs at r 98, four wells (r 70-100, +-14 px of arc at r 85)
    whose plates slide apart by wells[i]. The pit of an open well is left None: the caller lays `dial_cog` in it."""
    ring = (r >= R_OUT0 + 1.0) & (r < R_OUT1)
    lt = _wrap(th - ang)
    _plates(out, ring, r, lt, R_OUT0 + 1.0, R_OUT1, "night", "dusk")
    for k in range(12):
        a = ang + k * TAU / 12.0 + TAU / 24.0
        sx, sy = 98.0 * math.cos(a), 98.0 * math.sin(a)
        st = ring & (np.abs(dx - sx) < 1.0) & (np.abs(dy - sy) < 1.0)
        out[st] = "cream"
        out[ring & (np.abs(dx - sx - 0.5) < 1.0) & (np.abs(dy - sy - 0.5) < 1.0) & ~st] = "stone"
    for w in range(4):
        sw = _wrap(th - ang - w * math.pi / 2) * WELL_R
        well = (np.abs(sw) < WELL_HALF) & (r >= 70.0) & (r < 100.0)
        kk = float(wells[w])
        out[ring & (np.abs(np.abs(sw) - WELL_HALF) < 0.7) & (r >= 69.5) & (r < 100.5)] = "void"
        out[ring & (np.abs(sw) < WELL_HALF + 0.6) & ((np.abs(r - 69.8) < 0.6) | (np.abs(r - 100.2) < 0.6))] = "void"
        shift = WELL_HALF * kk
        for sgn in (-1.0, 1.0):
            s0 = sw - sgn * shift
            leaf = well & (sgn * s0 > 0.0) & (sgn * s0 < WELL_HALF)
            out[leaf] = "dusk"
            out[leaf & ((np.floor(r) % 4) == 1)] = "night"
            out[leaf & (np.abs(s0) < 0.8)] = "void"
        out[well & (np.abs(sw) < shift)] = None
    return ring


def render(w: int, h: int, cx: float, cy: float, inner: float = 0.0, outer: float = 0.0,
           wells=(0.0, 0.0, 0.0, 0.0), cog: float = 0.0, parts=("static", "inner", "outer")) -> np.ndarray:
    """An object array (h, w) of palette names (None where nothing of the dial is)."""
    ys, xs = np.mgrid[0:h, 0:w]
    r, th, dx, dy = polar(xs.astype(np.float64), ys.astype(np.float64), cx, cy)
    out = np.full((h, w), None, dtype=object)
    if "static" in parts:
        paint_static(out, r, th, dx, dy)
        if "inner" not in parts:
            out[(r >= R_IN0) & (r < R_IN1)] = None
        if "outer" not in parts:
            out[(r >= R_OUT0) & (r < R_OUT1)] = None
    if "inner" in parts:
        paint_inner(out, r, th, dx, dy, inner)
    if "outer" in parts:
        paint_outer(out, r, th, dx, dy, outer, wells, cog)
    return out
