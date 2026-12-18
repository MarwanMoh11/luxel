"""Hand-textured 2x-density (`D=2`) indoor material primitives in Stardew C's look for Luxel Manor rooms.

Every primitive draws natively at 2x art density (2 art px per 1 world px; 32 art px per 16-world-px tile)
into continuous `(rid, t)` arrays using `docs/fullgame/hdlook/stardew/pal.py` extended ramps (`ext=True`).
All geometry is evaluated in continuous world coordinates `(wx, wy)` so every tile, wall, door, stair,
rug, dial, hearthstone and footing aligns pixel-for-pixel with today's 1x ground doubled, while seams,
bevels, rounded corners, hairline cracks, wood grain, velvet weave, balusters and trim are drawn crisp at 2x.
"""
from __future__ import annotations

import math
import sys
from pathlib import Path
from typing import Any

import numpy as np
from scipy import ndimage as ndi

REPO_ROOT = Path(__file__).resolve().parents[2]
STARDEW_DIR = REPO_ROOT / "docs" / "fullgame" / "hdlook" / "stardew"
if str(STARDEW_DIR) not in sys.path:
    sys.path.insert(0, str(STARDEW_DIR))

import pal  # noqa: E402

D = 2  # art pixels per world pixel (Candidate C density)

# Ramp indices matching pal.RAMPS (read-only from stardew/pal.py)
NAMES = ["stone", "dirt", "cloth", "glow", "inlay", "grass", "ice"]
ST, WD, CL, GL, IN, GR, IC = 0, 1, 2, 3, 4, 5, 6

# Light direction: WNW (-0.6, -0.8) per docs/ART_STYLE.md & stardew/ground.py
LIGHT = (-0.6, -0.8)


def hash2(a: np.ndarray | float, b: np.ndarray | float, s: float = 0.0) -> np.ndarray:
    v = np.sin(np.asarray(a, np.float64) * 127.1 + np.asarray(b, np.float64) * 311.7 + s * 74.7) * 43758.5453
    return (v - np.floor(v)).astype(np.float32)


def vnoise(x: np.ndarray, y: np.ndarray, scale: float, s: float = 0.0) -> np.ndarray:
    x = np.asarray(x, np.float32) / scale
    y = np.asarray(y, np.float32) / scale
    xi, yi = np.floor(x), np.floor(y)
    xf, yf = x - xi, y - yi
    u = xf * xf * (3.0 - 2.0 * xf)
    v = yf * yf * (3.0 - 2.0 * yf)
    a = hash2(xi, yi, s)
    b = hash2(xi + 1.0, yi, s)
    c = hash2(xi, yi + 1.0, s)
    d = hash2(xi + 1.0, yi + 1.0, s)
    return ((a * (1.0 - u) + b * u) * (1.0 - v) + (c * (1.0 - u) + d * u) * v).astype(np.float32)


def fbm(x: np.ndarray, y: np.ndarray, scale: float, s: float = 0.0, octaves: int = 2) -> np.ndarray:
    out = np.zeros_like(x, dtype=np.float32)
    amp = 1.0
    norm = 0.0
    sc = scale
    for i in range(octaves):
        out += vnoise(x, y, sc, s + i * 19.3) * amp
        norm += amp
        amp *= 0.5
        sc *= 0.5
    return out / norm


def rect_mask(wx: np.ndarray, wy: np.ndarray, r: tuple[float, float, float, float]) -> np.ndarray:
    return (wx >= r[0]) & (wx < r[2]) & (wy >= r[1]) & (wy < r[3])


def assign(rid: np.ndarray, t: np.ndarray, mask: np.ndarray, r_val: Any, t_val: Any) -> None:
    if not np.any(mask):
        return
    if np.ndim(r_val) == 0:
        rid[mask] = int(r_val)
    else:
        rid[mask] = r_val[mask]
    if np.ndim(t_val) == 0:
        t[mask] = float(t_val)
    else:
        t[mask] = t_val[mask]


def quantize_rt(rid: np.ndarray, t: np.ndarray, ext: bool = True, band: float = 0.0) -> np.ndarray:
    return pal.quantize(rid, t, NAMES, ext=ext, band=band)


# =============================================================================
# 1. STONE, FLAGSTONE, BRICK, QUARRY, MARBLE PRIMITIVES (Stardew C D=2 craft)
# =============================================================================

def paint_slabs(
    rid: np.ndarray,
    t: np.ndarray,
    mask: np.ndarray,
    wx: np.ndarray,
    wy: np.ndarray,
    bw: float,
    bh: float,
    seed: int,
    stagger: float = 0.0,
    base_t: float = 0.44,
    var_amp: float = 0.10,
    plum_share: float = 0.22,
    plum_t: float = 0.54,
    lit_bev: float = 0.12,
    dark_bev: float = 0.075,
    mortar_t: float = 0.21,
    rc: float = 1.5,
    cracks: bool = True,
    chips: bool = True,
    grain_amp: float = 0.035,
    ramp: int = ST,
) -> None:
    """Rounded-corner dressed flagstones / ashlar slabs / bricks at 2x art density (Stardew C)."""
    if not np.any(mask):
        return
    row = np.floor(wy / bh)
    sx = wx + np.where((row.astype(np.int32) & 1) == 1, stagger, 0.0)
    col = np.floor(sx / bw)
    fx = sx - col * bw
    fy = wy - row * bh

    dl, dr = fx, bw - fx
    dt_, db = fy, bh - fy
    near = np.minimum(np.minimum(dl, dr), np.minimum(dt_, db))
    cx = np.minimum(dl, dr)
    cy = np.minimum(dt_, db)

    j = 0.45  # ~1.8 art px crisp mortar joint (matches stardew/ground.py D=2)
    corner = (cx < rc) & (cy < rc) & (np.hypot(rc - cx, rc - cy) > rc - j)
    mortar = (near < j) | corner

    var = hash2(col, row, seed + 1.0)
    var2 = hash2(col, row, seed + 13.0)
    broad = (fbm(wx, wy, 52.0, seed + 29.0) - 0.5) * 0.025

    use_plum = (ramp == ST) & (var2 < plum_share)
    rr = np.where(use_plum, WD, ramp).astype(np.int16)

    # Clean flat-per-slab Stardew C value (no cloudy camo noise inside individual stones!)
    tt = np.where(use_plum, plum_t, base_t) + (var - 0.5) * var_amp + broad
    tt = np.where(var > 0.92, tt - 0.06, np.where(var < 0.07, tt + 0.055, tt))

    # Two-tier sculpted bevel at 2x (outer crisp lip + inner soft shoulder, WNW light)
    outer_bev = 0.95   # ~1 art px past mortar
    inner_bev = 1.45   # ~2 art px past mortar
    top_o = (dt_ < outer_bev) & (dl > j) & (dr > j)
    top_i = (dt_ < inner_bev) & ~top_o & (dl > j) & (dr > j)
    left_o = (dl < outer_bev) & (dt_ > j) & (db > j)
    left_i = (dl < inner_bev) & ~left_o & (dt_ > j) & (db > j)
    bot_o = (db < outer_bev) & (dl > j) & (dr > j)
    right_o = (dr < outer_bev) & (dt_ > j) & (db > j)

    tt = np.where(top_o, tt + lit_bev, tt)
    tt = np.where(top_i, tt + lit_bev * 0.42, tt)
    tt = np.where(left_o & ~top_o, tt + lit_bev * 0.72, tt)
    tt = np.where(left_i & ~top_o & ~top_i, tt + lit_bev * 0.30, tt)
    tt = np.where(top_o & left_o, tt + lit_bev * 0.30, tt)
    tt = np.where(bot_o & ~top_o, tt - dark_bev, tt)
    tt = np.where(right_o & ~left_o, tt - dark_bev * 0.85, tt)

    # Fine 2x stone grain specks (single art pixels)
    g = hash2(np.floor(wx * D), np.floor(wy * D), seed + 41.0)
    tt = np.where(g > 0.945, tt - grain_amp, np.where(g < 0.04, tt + grain_amp * 0.8, tt))

    # Razor-fine 1-art-px hairline cracks on a share of larger slabs
    if cracks and bw >= 12 and bh >= 8:
        crack = (
            (var > 0.28) & (var < 0.39)
            & (np.abs((dl - bw * (0.28 + var * 0.6)) - (dt_ - bh * 0.5) * 1.2 + 0.55 * np.sin(dt_ * 1.5)) < 0.28)
            & (dt_ > 1.0) & (db > 1.0) & (dl > 1.0) & (dr > 1.0)
        )
        tt = np.where(crack, tt - 0.13, tt)

    # Chipped lower-right corner on a few slabs (smooth 2x bevel inside chip)
    if chips and bw >= 10 and bh >= 6:
        chip = (var > 0.62) & (var < 0.71) & (dr < 2.2) & (db < 2.0) & (dr + db < 2.8)
        tt = np.where(chip, mortar_t + 0.06, tt)

    # Recessed mortar joint (darker at rounded corner pockets)
    rr = np.where(mortar, ST, rr)
    tt = np.where(mortar, np.where(corner, mortar_t - 0.06, mortar_t), tt)

    assign(rid, t, mask, rr, tt)


def paint_quarry(
    rid: np.ndarray,
    t: np.ndarray,
    mask: np.ndarray,
    wx: np.ndarray,
    wy: np.ndarray,
    bw: float,
    bh: float,
    seed: int,
    stagger: float = 0.0,
    worn_mask: np.ndarray | None = None,
    calm: bool = False,
) -> None:
    """Warm kiln-fired ceramic quarry tiles at 2x density (beveled edges, glaze glint, worn sheen)."""
    if not np.any(mask):
        return
    row = np.floor(wy / bh)
    sx = wx + np.where((row.astype(np.int32) & 1) == 1, stagger, 0.0)
    col = np.floor(sx / bw)
    fx = sx - col * bw
    fy = wy - row * bh

    dl, dr, dt_, db = fx, bw - fx, fy, bh - fy
    near = np.minimum(np.minimum(dl, dr), np.minimum(dt_, db))
    cx, cy = np.minimum(dl, dr), np.minimum(dt_, db)
    rc = 1.15
    j = 0.42
    corner = (cx < rc) & (cy < rc) & (np.hypot(rc - cx, rc - cy) > rc - j)
    mortar = (near < j) | corner

    h = hash2(col, row, seed + 5.0)
    h2 = hash2(col, row, seed + 19.0)

    base = 0.57 + (h - 0.5) * (0.065 if calm else 0.115)
    base = np.where(h2 < (0.14 if calm else 0.22), base + 0.10, base)
    base = np.where(h2 > 0.85, base - 0.065, base)
    if worn_mask is not None:
        base = np.where(worn_mask, base + 0.055, base - 0.03)

    lit = 0.075 if calm else 0.105
    shd = 0.055 if calm else 0.075
    tt = base.copy()
    tt = np.where((dt_ < 0.95) & ~mortar, tt + lit, tt)
    tt = np.where((dl < 0.95) & ~(dt_ < 0.95) & ~mortar, tt + lit * 0.60, tt)
    tt = np.where((db < 0.95) & ~mortar, tt - shd, tt)
    tt = np.where((dr < 0.95) & ~(db < 0.95) & ~mortar, tt - shd * 0.75, tt)

    # Crisp 2x ceramic glaze highlight on top-left corner of worn tiles
    if worn_mask is not None:
        glint = worn_mask & (dt_ < 1.25) & (dl < 1.25) & (h > 0.55) & ~mortar
        tt = np.where(glint, tt + 0.09, tt)

    # Fine clay texture at 2x
    g = hash2(np.floor(wx * D), np.floor(wy * D), seed + 47.0)
    tt = np.where(g > 0.95, tt - 0.03, np.where(g < 0.04, tt + 0.03, tt))

    rr = np.full(wx.shape, WD, dtype=np.int16)
    rr = np.where(mortar, ST, rr)
    tt = np.where(mortar, np.where(corner, 0.21, 0.28 if calm else 0.24), tt)
    assign(rid, t, mask, rr, tt)


def paint_marble_lozenge(
    rid: np.ndarray,
    t: np.ndarray,
    mask: np.ndarray,
    wx: np.ndarray,
    wy: np.ndarray,
    size: float,
    seed: int,
) -> None:
    """Diagonal honed marble lozenges at 2x density (smooth diagonal veins, crisp 2x bevels)."""
    if not np.any(mask):
        return
    u_raw = wx + wy
    v_raw = wx - wy + 4096.0
    u, v = np.floor(u_raw / size), np.floor(v_raw / size)
    du = u_raw - u * size
    dv = v_raw - v * size

    h = hash2(u, v, seed + 7.0)
    alt = ((u.astype(np.int32) + v.astype(np.int32)) & 1) == 0
    use_plum = h < 0.55
    rr = np.where(use_plum, WD, ST).astype(np.int16)
    base = np.where(use_plum, np.where(alt, 0.56, 0.49), np.where(alt, 0.47, 0.41))
    base = base + (h - 0.5) * 0.06

    # Whisper-soft straight hairline mineral vein on ~22% of honed marble slabs (calm, never busy swirls!)
    w_n = vnoise(wx, wy, 18.0, seed + 23.0)
    vein = np.sin((wx * 0.14 + wy * 0.10) + w_n * 1.4)
    has_vein = (h > 0.76) & (np.abs(vein) > 0.982)
    base = np.where(has_vein, base + 0.055, base)
    # Sparse 1-art-px honed stone micro-grain
    sp = hash2(np.floor(wx * D), np.floor(wy * D), seed + 29.0)
    base = np.where(sp > 0.975, base + 0.04, np.where(sp < 0.025, base - 0.04, base))

    # Crisp 2x diagonal mortar & beveled upper-left edges
    j = 0.55
    joint = (du < j) | (dv < j) | (du > size - j) | (dv > size - j)
    lit = ((du >= j) & (du < j + 1.0)) | ((dv >= j) & (dv < j + 1.0))
    shd = ((du <= size - j) & (du > size - j - 1.0)) | ((dv <= size - j) & (dv > size - j - 1.0))
    tt = base.copy()
    tt = np.where(lit & ~joint, tt + 0.10, tt)
    tt = np.where(shd & ~joint & ~lit, tt - 0.065, tt)

    rr = np.where(joint, ST, rr)
    tt = np.where(joint, 0.20, tt)
    assign(rid, t, mask, rr, tt)


def paint_marble_chequer(
    rid: np.ndarray,
    t: np.ndarray,
    mask: np.ndarray,
    wx: np.ndarray,
    wy: np.ndarray,
    size: float,
    seed: int,
) -> None:
    """Ballroom gallery marble chequer at 2x density with crisp veining & polished bevels."""
    if not np.any(mask):
        return
    cx, cy = np.floor(wx / size), np.floor(wy / size)
    fx, fy = wx - cx * size, wy - cy * size
    light_sq = ((cx.astype(np.int32) + cy.astype(np.int32)) & 1) == 0
    h = hash2(cx, cy, seed + 13.0)

    dl, dr, dt_, db = fx, size - fx, fy, size - fy
    near = np.minimum(np.minimum(dl, dr), np.minimum(dt_, db))
    j = 0.42
    joint = near < j

    # Whisper-soft straight hairline mineral vein on ~25% of marble chequer tiles (calm, never busy!)
    vein = np.sin((wx * 0.14 - wy * 0.11) + vnoise(wx, wy, 18.0, seed + 17.0) * 1.3)
    base = np.where(light_sq, 0.60 + (h - 0.5) * 0.05, 0.39 + (h - 0.5) * 0.04)
    has_vein = (h > 0.72) & (np.abs(vein) > 0.982)
    base = np.where(has_vein, base + np.where(light_sq, 0.06, 0.045), base)
    sp = hash2(np.floor(wx * D), np.floor(wy * D), seed + 23.0)
    base = np.where(sp > 0.975, base + 0.035, np.where(sp < 0.025, base - 0.035, base))

    tt = base.copy()
    tt = np.where((dt_ < 1.0) & ~joint, tt + 0.10, tt)
    tt = np.where((dl < 1.0) & ~(dt_ < 1.0) & ~joint, tt + 0.06, tt)
    tt = np.where(((db < 1.0) | (dr < 1.0)) & ~joint & ~(dt_ < 1.0), tt - 0.065, tt)
    tt = np.where(joint, 0.19, tt)
    assign(rid, t, mask, ST, tt)


# =============================================================================
# 2. WOOD FLOOR PRIMITIVES AT 2x DENSITY (Fine grain, crisp 1-art-px seams, pegs)
# =============================================================================

def paint_wood_planks(
    rid: np.ndarray,
    t: np.ndarray,
    mask: np.ndarray,
    wx: np.ndarray,
    wy: np.ndarray,
    seed: int,
    horiz: bool = True,
    width: float = 5.0,
    min_len: int = 20,
    len_span: int = 22,
    base_t: float = 0.56,
    var_amp: float = 0.11,
    seam_t: float = 0.34,
    joint_t: float = 0.21,
    lit_bev: float = 0.09,
    grain_amp: float = 0.055,
    sheen_mask: np.ndarray | None = None,
    ramp: int = WD,
    lifted: bool = False,
) -> None:
    """Hand-laid oak boards at 2x density: crisp 1-art-px seams, stretched wood-grain fibers, dowel pegs."""
    if not np.any(mask):
        return
    u = wx if horiz else wy
    v = wy if horiz else wx

    row = np.floor(v / width)
    lv = v - row * width
    rl = min_len + np.floor(hash2(row, row * 3.0, seed + 11.0) * len_span)
    off = np.floor(hash2(row, row * 1.0, seed + 17.0) * 37.0)
    u_sh = u + off
    seg = np.floor(u_sh / rl)
    lu = u_sh - seg * rl

    tone = hash2(seg, row, seed + 23.0)

    # Stay squarely in warm dark manor oak (dusk..plum..soft plum-wine, never red wine blotches!)
    tt = base_t + (tone - 0.5) * var_amp
    tt = np.where(tone < 0.18, tt - 0.06, tt)
    tt = np.where(tone > 0.88, tt + 0.04, tt)

    # Crisp 2x per-plank wood grain fibers (strictly along plank length, zero cross-plank blobs!)
    if horiz:
        gn1 = vnoise(wx * 0.18, (wy + row * 13.0) * 3.0, 2.2, seed + 53.0) - 0.5
        gn2 = hash2(np.floor(wx * 0.5), np.floor(wy * D), seed + 59.0) - 0.5
    else:
        gn1 = vnoise((wx + row * 13.0) * 3.0, wy * 0.18, 2.2, seed + 53.0) - 0.5
        gn2 = hash2(np.floor(wx * D), np.floor(wy * 0.5), seed + 59.0) - 0.5
    # Fine grain streaks (sparse crisp 1-art-px fibers rather than noisy clouds)
    streak = np.where(gn1 > 0.24, grain_amp, np.where(gn1 < -0.24, -grain_amp * 0.9, 0.0))
    streak += np.where(gn2 > 0.44, grain_amp * 0.5, np.where(gn2 < -0.44, -grain_amp * 0.5, 0.0))
    tt = np.clip(tt + streak, 0.18, 0.69 if ramp == WD else 0.92)

    # Crisp 2x bevels: 1-art-px (0.5 world px) seam, 1-art-px lit top/left lip, 1-art-px shaded bottom
    seam = (lv < 0.55)
    end_j = (lu < 0.55) & ~seam
    lit_edge = (lv >= 0.55) & (lv < 1.15) & ~end_j
    shd_edge = (lv > width - 0.65) & ~seam & ~end_j

    tt = np.where(lit_edge, tt + lit_bev * (0.65 + 0.55 * tone), tt)
    tt = np.where(shd_edge, tt - 0.05, tt)
    # Subtle bevel right after a butt end joint
    tt = np.where((lu >= 0.55) & (lu < 1.1) & ~seam, tt + 0.045, tt)

    if sheen_mask is not None:
        tt = np.where(sheen_mask, tt + 0.05, tt)

    # Twin 1-art-px dark oak dowel pegs near butt ends of planks
    peg_u = (lu >= 1.5) & (lu < 2.05)
    peg_v = ((lv >= 1.45) & (lv < 2.0)) | ((lv >= width - 1.8) & (lv < width - 1.25))
    peg = peg_u & peg_v & (tone > 0.45) & (width >= 4.5)
    tt = np.where(peg, tt - 0.14, tt)

    tt = np.where(seam, seam_t + (tone - 0.5) * 0.04, tt)
    tt = np.where(end_j, joint_t, tt)

    rr = np.full(wx.shape, ramp, dtype=np.int16)
    if lifted:
        hi_lit = lit_edge & (tone > 0.55)
        rr = np.where(hi_lit, ST, rr)
        tt = np.where(hi_lit, 0.62 + (tone - 0.55) * 0.18, tt)

    assign(rid, t, mask, rr, tt)


def paint_basketweave(
    rid: np.ndarray,
    t: np.ndarray,
    mask: np.ndarray,
    wx: np.ndarray,
    wy: np.ndarray,
    seed: int,
) -> None:
    """16x16 oak basketweave parquet at 2x density (4px slatted squares with fine directional grain)."""
    if not np.any(mask):
        return
    bx, by = np.floor(wx / 16.0), np.floor(wy / 16.0)
    lx, ly = wx - bx * 16.0, wy - by * 16.0
    horiz = ((bx.astype(np.int32) + by.astype(np.int32)) & 1) == 0
    lane = np.where(horiz, np.floor(ly / 4.0), np.floor(lx / 4.0))
    in_lane = np.where(horiz, ly - lane * 4.0, lx - lane * 4.0)
    along = np.where(horiz, lx, ly)

    h = hash2(bx * 5.0 + lane, by * 7.0 + lane, seed + 41.0)
    block_h = hash2(bx, by, seed + 43.0)
    angle_lift = np.where(horiz, 0.045, -0.035)
    tt = 0.54 + (h - 0.5) * 0.10 + (block_h - 0.5) * 0.04 + angle_lift

    # Fine 2x grain running along each individual slat
    g_h = vnoise(wx * 0.25, wy * 2.2, 2.0, seed + 47.0) - 0.5
    g_v = vnoise(wx * 2.2, wy * 0.25, 2.0, seed + 51.0) - 0.5
    tt += np.where(horiz, g_h, g_v) * 0.085

    seam = in_lane < 0.55
    b_seam = (lx < 0.55) | (ly < 0.55)
    tt = np.where((in_lane >= 0.55) & (in_lane < 1.15) & ~b_seam, tt + 0.085, tt)
    tt = np.where((in_lane > 3.4) & ~b_seam, tt - 0.05, tt)
    tt = np.where((along >= 0.55) & (along < 1.1) & ~seam & ~b_seam, tt + 0.05, tt)
    tt = np.where(seam, 0.33, tt)
    tt = np.where(b_seam, 0.21, tt)
    assign(rid, t, mask, WD, tt)


def paint_chevron(
    rid: np.ndarray,
    t: np.ndarray,
    mask: np.ndarray,
    wx: np.ndarray,
    wy: np.ndarray,
    seed: int,
) -> None:
    """Chevron oak parquet at 2x density (8px columns of 4px slanted slats with fine diagonal grain)."""
    if not np.any(mask):
        return
    col = np.floor(wx / 8.0)
    lx = wx - col * 8.0
    even = (col.astype(np.int32) & 1) == 0
    diag = np.where(even, wy + lx, wy + 8.0 - lx)
    idx = np.floor(diag / 4.0)
    ld = diag - idx * 4.0

    tone = hash2(col, idx, seed + 81.0)
    broad = (fbm(wx, wy, 34.0, seed + 83.0) - 0.5) * 0.05
    # Alternating chevron grain sheen under candlelight
    col_sheen = np.where(even, 0.05, -0.04)
    # Fine grain parallel to slant
    g_e = vnoise((wx - wy) * 0.3, (wx + wy) * 1.8, 2.0, seed + 87.0) - 0.5
    g_o = vnoise((wx + wy) * 0.3, (wx - wy) * 1.8, 2.0, seed + 89.0) - 0.5
    grain = np.where(even, g_e, g_o) * 0.075

    tt = 0.54 + (tone - 0.5) * 0.095 + col_sheen + broad + grain
    seam = ld < 0.55
    miter = (lx < 0.55) & ~seam
    tt = np.where((ld >= 0.55) & (ld < 1.15) & ~miter, tt + 0.08 + np.where(tone > 0.78, 0.05, 0.0), tt)
    tt = np.where((ld > 3.4) & ~miter, tt - 0.045, tt)
    tt = np.where(seam, 0.34, tt)
    tt = np.where(miter, 0.23, tt)
    assign(rid, t, mask, WD, tt)


def paint_endgrain_blocks(
    rid: np.ndarray,
    t: np.ndarray,
    mask: np.ndarray,
    wx: np.ndarray,
    wy: np.ndarray,
    seed: int,
    calm_mask: np.ndarray | None = None,
) -> None:
    """12x12 staggered industrial end-grain wood blocks at 2x density with concentric growth rings."""
    if not np.any(mask):
        return
    bw = 12.0
    row = np.floor(wy / bw)
    sx = wx + np.where((row.astype(np.int32) & 1) == 1, 6.0, 0.0)
    bx = np.floor(sx / bw)
    fx, fy = sx - bx * bw, wy - row * bw

    h = hash2(bx, row, seed + 11.0)
    broad = (fbm(wx, wy, 36.0, seed + 19.0) - 0.5) * 0.05

    dl, dr, dt_, db = fx, bw - fx, fy, bw - fy
    near = np.minimum(np.minimum(dl, dr), np.minimum(dt_, db))
    cx, cy = np.minimum(dl, dr), np.minimum(dt_, db)
    j = 0.45
    corner = (cx < 1.25) & (cy < 1.25) & (np.hypot(1.25 - cx, 1.25 - cy) > 0.80)
    seam = (near < j) | corner

    if calm_mask is not None:
        c = calm_mask.astype(np.float32)
    else:
        c = np.zeros(wx.shape, dtype=np.float32)
    v_amp = 0.115 * (1.0 - 0.45 * c)
    bev_l = 0.10 * (1.0 - 0.42 * c)
    bev_d = 0.07 * (1.0 - 0.40 * c)
    s_t = 0.29 + 0.07 * c

    tt = 0.52 + (h - 0.5) * v_amp + broad * 0.4
    # Subtle end-grain growth ring on ~25% of blocks (not targets!)
    ox = (hash2(bx, row, seed + 25.0) - 0.5) * 3.0
    oy = (hash2(bx, row, seed + 27.0) - 0.5) * 3.0
    r_c = np.hypot((fx - 6.0 - ox) * 1.15, fy - 6.0 - oy)
    rings = (np.abs(r_c - 3.0) < 0.28) & (h > 0.72) & ~seam
    tt = np.where(rings, tt - (0.06 - 0.025 * c), tt)

    tt = np.where((dt_ < 1.0) & ~seam, tt + bev_l, tt)
    tt = np.where((dl < 1.0) & ~(dt_ < 1.0) & ~seam, tt + bev_l * 0.60, tt)
    tt = np.where(((db < 1.0) | (dr < 1.0)) & ~seam & ~(dt_ < 1.0), tt - bev_d, tt)
    tt = np.where(seam, np.where(corner, s_t - 0.07, s_t), tt)
    assign(rid, t, mask, WD, tt)


def paint_versailles(
    rid: np.ndarray,
    t: np.ndarray,
    mask: np.ndarray,
    wx: np.ndarray,
    wy: np.ndarray,
    rx: float,
    ry: float,
    seed: int,
    calm_mask: np.ndarray | None = None,
) -> None:
    """32x32 Versailles parquet panels at 2x density, calmed inside the Chandelier boss arena."""
    if not np.any(mask):
        return
    x0, y0 = rx - 16.0, ry - 16.0
    tx = np.floor((wx - x0) / 32.0)
    ty = np.floor((wy - y0) / 32.0)
    px = (wx - x0) - tx * 32.0
    py = (wy - y0) - ty * 32.0

    h = hash2(tx, ty, seed + 3.0)
    broad = (fbm(wx, wy, 48.0, seed + 7.0) - 0.5) * 0.05
    moon = np.clip((140.0 - wy) / 140.0, 0.0, 1.0) * 0.045

    # Smooth float calm weight (0 outside arena -> 1 inside arena, feathered over 16px, never a hard box!)
    if calm_mask is not None:
        c = calm_mask.astype(np.float32)
    else:
        c = np.zeros(wx.shape, dtype=np.float32)
    panel_var = 0.105 * (1.0 - 0.42 * c)
    seam_drop = 0.145 * (1.0 - 0.25 * c)
    lit_boost = 0.085 * (1.0 - 0.35 * c)

    frame = (px < 3.0) | (py < 3.0)
    base = 0.49 + (h - 0.5) * panel_var + broad * 0.5 + moon

    # Diagonal lattice slats inside each panel (2x crisp 0.5-world-px seams!)
    du = (px + py) % 8.0
    dv = (px - py + 64.0) % 8.0
    diag_seam = (du < 0.55) | (dv < 0.55)
    diag_lit = (((du >= 0.55) & (du < 1.15)) | ((dv >= 0.55) & (dv < 1.15))) & ~diag_seam
    weave_alt = ((np.floor((px + py) / 8.0).astype(np.int32) + np.floor((px - py + 64.0) / 8.0).astype(np.int32)) & 1) == 0

    inner_t = base + np.where(weave_alt, 0.032, -0.028)
    inner_t = np.where(diag_lit, inner_t + lit_boost, inner_t)
    inner_t = np.where(diag_seam, base - seam_drop, inner_t)

    # Frame boards running along panel perimeter
    frame_t = base - 0.045
    frame_t = np.where(((px >= 0.55) & (px < 1.15) & (py >= 0.55)) | ((py >= 0.55) & (py < 1.15) & (px >= 0.55)),
                       frame_t + lit_boost * 0.95, frame_t)
    f_joint = ((px < 3.0) & ((wy % 8.0) < 0.55)) | ((py < 3.0) & ((wx % 8.0) < 0.55))
    frame_t = np.where(f_joint, base - seam_drop * 1.15, frame_t)

    tt = np.where(frame, frame_t, inner_t)
    tt = np.where((px < 0.55) | (py < 0.55), base - seam_drop * 1.35, tt)

    rr = np.full(wx.shape, WD, dtype=np.int16)
    glint = ~frame & (c < 0.5) & (du >= 0.55) & (du < 1.1) & (hash2(np.floor(wx / 4.0), np.floor(wy / 4.0), seed + 5.0) > 0.84)
    rr = np.where(glint, ST, rr)
    tt = np.where(glint, 0.58, tt)

    assign(rid, t, mask, rr, tt)


# =============================================================================
# 3. RUGS, VELVET RUNNERS, MATS & SOFT DROP SHADOWS (2x weave & fringe)
# =============================================================================

def paint_carpet_shadow(t: np.ndarray, carpet_mask: np.ndarray, walk_mask: np.ndarray) -> None:
    """Soft 2-art-px contact drop shadow cast by a rug/runner onto the adjacent floor (south & east)."""
    if not np.any(carpet_mask):
        return
    s1 = np.zeros_like(carpet_mask)
    s1[1:, :] |= carpet_mask[:-1, :]
    s1[:, 1:] |= carpet_mask[:, :-1]
    s2 = np.zeros_like(carpet_mask)
    s2[2:, :] |= carpet_mask[:-2, :]
    s2[:, 2:] |= carpet_mask[:, :-2]
    sh1 = s1 & ~carpet_mask & walk_mask
    sh2 = s2 & ~s1 & ~carpet_mask & walk_mask
    t[sh1] = np.clip(t[sh1] - 0.14, 0.0, 1.0)
    t[sh2] = np.clip(t[sh2] - 0.06, 0.0, 1.0)


def paint_velvet_runner(
    rid: np.ndarray,
    t: np.ndarray,
    mask: np.ndarray,
    wx: np.ndarray,
    wy: np.ndarray,
    px: np.ndarray,
    py: np.ndarray,
    seed: int,
    border_w: float = 4.0,
    gold_dist: tuple[float, float] = (1.8, 3.0),
    loz_fn=None,
    walk_mask: np.ndarray | None = None,
) -> None:
    """Plush woven velvet runner/rug at 2x density: fine 2x twill weave, braided gilt trim, soft drop shadow."""
    if not np.any(mask):
        return
    if walk_mask is not None:
        paint_carpet_shadow(t, mask, walk_mask)

    # Distance inward in world pixels (divide art-pixel EDT by D)
    d = ndi.distance_transform_edt(mask).astype(np.float32) / float(D)

    # Fine 2x velvet pile weave (subtle diagonal twill + brushed nap)
    twill = ((((px + py) % 3) == 0).astype(np.float32) - 0.33) * 0.036
    nap = (fbm(wx, wy, 16.0, seed + 11.0) - 0.5) * 0.065
    rr = np.full(wx.shape, CL, dtype=np.int16)
    tt = 0.58 + twill + nap

    # Subtle inner border band
    in_border = d <= border_w
    tt = np.where(in_border, 0.43 + twill * 0.7, tt)

    # Braided gilt cord trim (highlights twist every 2 art px along length!)
    g0, g1 = gold_dist
    is_gold = (d > g0) & (d <= g1)
    braid = np.where(((px + py) & 1) == 0, 0.06, -0.04)
    rr = np.where(is_gold, GL, rr)
    tt = np.where(is_gold, 0.76 + braid, tt)

    # Crisp dark bound outer edge (1.0 world px = 2 art px; outermost 1 art px deepest)
    is_edge = d <= 1.0
    is_outer = d <= 0.55
    rr = np.where(is_edge, CL, rr)
    tt = np.where(is_edge, np.where(is_outer, 0.16, 0.27), tt)

    if loz_fn is not None:
        loz_fn(rr, tt, d, wx, wy, px, py)

    assign(rid, t, mask, rr, tt)


# =============================================================================
# 4. STAIRS (2x beveled treads, wood grain, brass rods, velvet runner)
# =============================================================================

def paint_oak_stairs(
    rid: np.ndarray,
    t: np.ndarray,
    mask: np.ndarray,
    wx: np.ndarray,
    wy: np.ndarray,
    px: np.ndarray,
    py: np.ndarray,
    seed: int,
    step_h: float = 6.0,
    runner_x: tuple[float, float] | None = None,
    brass_rods_every: int = 0,
    strings: bool = False,
) -> None:
    """Oak stair treads at 2x density: rounded lit nosing, grain, crisp riser shadow, runner & brass rods."""
    if not np.any(mask):
        return
    step_id = np.floor(wy / step_h)
    st = wy - step_id * step_h  # 0..6 world px (12 art px per tread!)
    sv = hash2(step_id, step_id * 3.0, seed + 5.0)
    grain = (vnoise(wx * 0.25, wy * 2.2, 2.0, seed + 13.0) - 0.5) * 0.065

    rr = np.full(wx.shape, WD, dtype=np.int16)
    tt = np.where(
        st < 0.85, 0.74,
        np.where(st < 1.5, 0.64,
        np.where(st < 3.4, 0.55,
        np.where(st < 4.4, 0.44,
        np.where(st < 5.3, 0.30, 0.18))))
    ) + (sv - 0.5) * 0.05 + grain

    # Bright polished nosing edge
    nosing = st < 0.75
    rr = np.where(nosing, ST, rr)
    tt = np.where(nosing, 0.66 + (sv - 0.5) * 0.05, tt)

    if runner_x is not None:
        rx0, rx1 = runner_x
        run = (wx >= rx0) & (wx < rx1)
        twill = ((((px + py) % 3) == 0).astype(np.float32) - 0.33) * 0.035
        rt = np.where(
            st < 0.85, 0.80,
            np.where(st < 1.5, 0.66,
            np.where(st < 3.8, 0.57,
            np.where(st < 4.9, 0.42, 0.28)))
        ) + twill
        rr = np.where(run, CL, rr)
        tt = np.where(run, rt, tt)
        # Gilt runner edge (1 world px wide with braided shimmer)
        trim = run & ((wx < rx0 + 1.0) | (wx >= rx1 - 1.0))
        rr = np.where(trim, GL, rr)
        tt = np.where(trim, np.where(st < 0.9, 0.88, np.where(st >= 4.2, 0.56, 0.78)), tt)
        # Subtle runner side drop shadow onto oak tread
        rsh = ((wx >= rx0 - 0.75) & (wx < rx0)) | ((wx >= rx1) & (wx < rx1 + 0.75))
        tt = np.where(rsh & (st < step_h - 0.8), tt - 0.12, tt)
        if brass_rods_every > 0:
            rod = run & (st >= 0.85) & (st < 1.65) & ((step_id.astype(np.int32) % brass_rods_every) == 0)
            rr = np.where(rod, GL, rr)
            tt = np.where(rod, np.where(st < 1.25, 0.88, 0.64), tt)

    if strings:
        xm = wx[mask]
        x0, x1 = float(xm.min()), float(xm.max())
        s_out = (wx <= x0 + 1.6) | (wx >= x1 - 1.6)
        s_in = ((wx > x0 + 1.6) & (wx <= x0 + 2.6)) | ((wx >= x1 - 2.6) & (wx < x1 - 1.6))
        rr = np.where(s_out | s_in, ST, rr)
        tt = np.where(s_out, 0.20, np.where(s_in, 0.62, tt))

    assign(rid, t, mask, rr, tt)


def paint_stone_stairs(
    rid: np.ndarray,
    t: np.ndarray,
    mask: np.ndarray,
    wx: np.ndarray,
    wy: np.ndarray,
    seed: int,
    step_h: float = 6.0,
    warm_north: bool = False,
) -> None:
    """Chiseled stone stair treads at 2x density with beveled nosings & deep risers."""
    if not np.any(mask):
        return
    step_id = np.floor(wy / step_h)
    st = wy - step_id * step_h
    sv = hash2(step_id, np.floor(wx / 16.0), seed + 7.0)
    grain = (hash2(np.floor(wx * D), np.floor(wy * D), seed + 17.0) - 0.5) * 0.045

    rr = np.full(wx.shape, ST, dtype=np.int16)
    tt = np.where(
        st < 0.75, 0.82,
        np.where(st < 1.6, 0.64,
        np.where(st < 3.4, 0.54,
        np.where(st < 4.9, 0.38, 0.19)))
    ) + (sv - 0.5) * 0.06 + grain
    # Chiseled block seam on treads
    joint = ((wx % 16.0) < 0.55) & (st < 4.9)
    tt = np.where(joint, tt - 0.15, tt)
    edge = ((wx % 32.0) < 0.75) | ((wx % 32.0) > 31.25)
    tt = np.where(edge, 0.19, tt)

    if warm_north:
        w1 = (st >= 0.6) & (st < 1.6) & (wy < 14.0)
        w2 = (st >= 0.6) & (st < 1.6) & (wy < 6.0)
        rr = np.where(w1, GL, rr)
        tt = np.where(w1, 0.66, tt)
        tt = np.where(w2, 0.84, tt)

    assign(rid, t, mask, rr, tt)


# =============================================================================
# 5. WALLS (WAINSCOT & MASONRY), WALL AO, EXITS, FOOTINGS AT 2x DENSITY
# =============================================================================

def paint_walls_wide(
    rid: np.ndarray,
    t: np.ndarray,
    ctx: dict[str, Any],
    style: str = "wainscot",
    seed: int = 100,
    lip_ramp: int = GL,
    lip_t: float = 0.68,
    portraits: bool = False,
    portrait_exclude: np.ndarray | None = None,
) -> None:
    """Hand-crafted 2x Stardew-C indoor walls: calm dark cap, beveled cornice lip, carved wainscot or ashlar face."""
    m_wall = ctx["m_wall"]
    if not np.any(m_wall):
        return
    wx, wy = ctx["wx"], ctx["wy"]
    flx, fly = ctx["flx"], ctx["fly"]
    ts = float(ctx["ts"])
    up_open = ~ctx["n_up_wall"]
    dn_open = ~ctx["n_dn_wall"]
    lt_open = ~ctx["n_lt_wall"]
    rt_open = ~ctx["n_rt_wall"]

    # Distance inward into wall mass (in world px)
    wdist = ndi.distance_transform_edt(m_wall).astype(np.float32) / float(D)
    rr = np.full(wx.shape, ST, dtype=np.int16)

    if style == "masonry":
        # Ballroom dark dressed ashlar stone wall cap (calm uniform dark masonry, no contour halo!)
        bw, bh = 12.0, 8.0
        row = np.floor(wy / bh)
        sx = wx + np.where((row.astype(np.int32) & 1) == 1, 6.0, 0.0)
        col = np.floor(sx / bw)
        fx, fy = sx - col * bw, wy - row * bh
        h = hash2(col, row, seed + 13.0)
        tt = 0.16 + (h - 0.5) * 0.05
        # Slight crisp architectural coping highlight right next to open room (<= 4 world px)
        tt = np.where(wdist < 4.5, tt + 0.06, tt)
        tt = np.where((fy >= 0.5) & (fy < 1.2) & (fx > 0.5) & (fx < bw - 0.5) & (wdist < 20.0), tt + 0.04, tt)
        tt = np.where((fx < 0.5) | (fy < 0.5), 0.07, tt)

        # Crisp 6-world-px (12 art px) dressed stone south face
        south = dn_open & (fly >= ts - 6.0)
        course = np.where(fly >= ts - 3.0, 4.0, 0.0)
        bx = np.floor((wx + course) / 8.0)
        blx = (wx + course) - bx * 8.0
        bh_n = hash2(bx, np.floor(wy / 3.0), seed + 29.0)
        face_t = 0.29 + (bh_n - 0.5) * 0.08 + (hash2(np.floor(wx * D), np.floor(wy * D), seed + 31.0) - 0.5) * 0.03
        face_t = np.where(((fly >= ts - 5.2) & (fly < ts - 4.4)) & (blx > 0.6) & (blx < 7.4), face_t + 0.11, face_t)
        face_t = np.where(((fly >= ts - 2.6) & (fly < ts - 1.9)) & (blx > 0.6) & (blx < 7.4), face_t + 0.08, face_t)
        face_t = np.where((blx < 0.55) | ((fly >= ts - 3.3) & (fly < ts - 2.75)), 0.11, face_t)
        face_t = np.where(fly >= ts - 0.9, 0.05, face_t)
        tt = np.where(south, face_t, tt)

        lip_s = south & (fly < ts - 5.1)
        rr = np.where(lip_s, lip_ramp, rr)
        tt = np.where(lip_s, np.where(fly < ts - 5.5, lip_t + 0.08, lip_t - 0.08), tt)
    else:
        # Wainscot Manor wall: calm dark speckled mass like today (no vertical stripes, no floating halo!)
        # Round 2 (ROOMS): today's mass is night with broad dusk clouds dithered in a checker and void pits; round 1's
        # quiet void/night grain read flat and near-black in the window. Same three features on the 2x grid (no stripes).
        sp = hash2(np.floor(wx * D), np.floor(wy * D), seed + 19.0)
        H2m, W2m = wx.shape
        pym, pxm = np.mgrid[0:H2m, 0:W2m]
        chk = ((pxm + pym) & 1) == 0
        cloud = fbm(wx, wy, 26.0, seed + 17.0, octaves=3)
        tt = np.full(wx.shape, 0.20, np.float32)
        tt = np.where((cloud > 0.53) & chk, 0.40, tt)
        tt = np.where(cloud < 0.30, 0.13, tt)
        pit = (hash2(np.floor(wx), np.floor(wy), seed + 21.0) < 0.020) | (sp < 0.006)
        tt = np.where(pit, 0.0, tt)
        # Today's panel seams: a void line every 8 world px through the mass, drawn one art px wide
        tt = np.where((wx % 8.0) < 0.5, 0.0, tt)
        # Subtle architectural thickness edge right behind the room wall lip (<= 2.5 world px)
        tt = np.where((wdist < 2.6) & (sp > 0.25), np.maximum(tt, 0.17), tt)

        # 7-world-px (14 art px) molded oak wainscot south face (fly = 9.0..16.0)
        south = dn_open & (fly >= ts - 7.0)
        pan_id = np.floor(wx / 12.0)
        pan_x = wx - pan_id * 12.0
        ph = hash2(pan_id, np.floor(wy / 16.0), seed + 23.0)
        w_grain = (vnoise(wx * 2.0, wy * 0.4, 2.0, seed + 27.0) - 0.5) * 0.05
        w_t = 0.37 + (ph - 0.5) * 0.055 + w_grain
        # Recessed carved wainscot panel every 12 world px (fly = 10.8..14.4, pan_x = 1.8..10.2)
        pan_in = (fly >= ts - 5.2) & (fly <= ts - 1.6) & (pan_x >= 1.8) & (pan_x <= 10.2)
        w_t = np.where(pan_in, 0.46 + (ph - 0.5) * 0.05 + w_grain * 0.7, w_t)
        # Crisp 1-art-px upper-left panel highlight & lower-right panel shadow
        p_lit = pan_in & ((fly < ts - 4.6) | (pan_x < 2.4))
        p_shd = pan_in & ((fly > ts - 2.2) | (pan_x > 9.6))
        w_t = np.where(p_lit, 0.61, w_t)
        w_t = np.where(p_shd & ~p_lit, 0.21, w_t)
        # Vertical stile seam & dark skirting baseboard
        w_t = np.where(~pan_in & (pan_x < 0.55), 0.23, w_t)
        w_t = np.where(fly >= ts - 1.0, np.where(fly >= ts - 0.55, 0.05, 0.16), w_t)

        rr = np.where(south, WD, rr)
        tt = np.where(south, w_t, tt)

        # Warm molded cornice rail at fly = 9.0..10.0 (2 art px: bright top bevel + amber underside)
        lip_s = south & (fly < ts - 6.0)
        rr = np.where(lip_s, lip_ramp, rr)
        tt = np.where(lip_s, np.where(fly < ts - 6.5, lip_t + 0.09, lip_t - 0.10), tt)

    # Crisp north wall-top edge highlight (1 world px = 2 art px beveled)
    north_lip = up_open & (fly < 1.0)
    rr = np.where(north_lip, lip_ramp, rr)
    tt = np.where(north_lip, np.where(fly < 0.55, lip_t + 0.04, lip_t - 0.12), tt)

    # Lit west rim (WNW sun) & shaded east rim
    west_rim = lt_open & (flx < 0.9) & ~(dn_open & (fly >= ts - 5.0))
    tt = np.where(west_rim, np.maximum(tt, np.where(flx < 0.5, 0.38, 0.28)), tt)
    east_rim = rt_open & (flx >= ts - 0.9) & ~(dn_open & (fly >= ts - 5.0))
    tt = np.where(east_rim, 0.07, tt)

    # Hanging miniature gilt portraits (every 48 world px on south walls) at crisp 2x detail!
    if portraits:
        px_i = wx % 48.0
        frame = m_wall & dn_open & (px_i >= 20.0) & (px_i < 28.0) & (fly >= ts - 6.0) & (fly < ts - 1.0)
        if portrait_exclude is not None:
            frame &= ~portrait_exclude
        if np.any(frame):
            border = frame & ((px_i < 20.85) | (px_i >= 27.15) | (fly < ts - 5.15) | (fly >= ts - 1.85))
            inner = frame & ~border
            b_lit = border & ((fly < ts - 5.15) | (px_i < 20.85))
            rr = np.where(border, GL, rr)
            tt = np.where(border, np.where(b_lit, 0.86, 0.60), tt)
            # Dark moody canvas background
            rr = np.where(inner, IC, rr)
            tt = np.where(inner, 0.17, tt)
            # Miniature painted head & dark cloak shoulders inside frame
            head = inner & (np.hypot((px_i - 24.0) * 1.1, (fly - (ts - 3.9)) * 1.3) < 1.15)
            rr = np.where(head, GL, rr); tt = np.where(head, 0.64, tt)
            bust = inner & (fly >= ts - 3.0) & (np.abs(px_i - 24.0) < 2.2)
            rr = np.where(bust, WD, rr); tt = np.where(bust, 0.34, tt)

    assign(rid, t, m_wall, rr, tt)


def paint_wall_ao_wide(t: np.ndarray, ctx: dict[str, Any], depth: float = 4.0) -> None:
    """Smooth 2x ambient occlusion shadows cast south and east from walls onto walkable floors."""
    walk = ctx["m_walk"]
    if not np.any(walk):
        return
    flx, fly = ctx["flx"], ctx["fly"]

    sh = np.zeros_like(t, dtype=np.float32)
    n_up = walk & ctx["n_up_wall"] & (fly < depth)
    sh = np.maximum(sh, np.where(n_up, 0.18 * np.maximum(0.0, 1.0 - fly / (depth + 0.25)) ** 1.15, 0.0))

    n_lt = walk & ctx["n_lt_wall"] & (flx < depth)
    sh = np.maximum(sh, np.where(n_lt, 0.15 * np.maximum(0.0, 1.0 - flx / (depth + 0.25)) ** 1.15, 0.0))

    n_nw = walk & (~ctx["n_up_wall"]) & (~ctx["n_lt_wall"]) & ctx["n_nw_wall"] & (flx < 3.0) & (fly < 3.0)
    d_nw = np.hypot(flx, fly)
    sh = np.maximum(sh, np.where(n_nw, np.clip(0.12 * (1.0 - d_nw / 3.2), 0.0, 0.12), 0.0))

    t[:] = np.clip(t - sh, 0.0, 1.0)


def paint_exits_wide(
    rid: np.ndarray,
    t: np.ndarray,
    ctx: dict[str, Any],
    exits: list[dict[str, Any]],
    lip_ramp: int = GL,
    lip_t: float = 0.66,
) -> None:
    """Exact exit threshold sills & beveled jambs at 2x density (pixel-aligned with base.py paint_exits)."""
    W1, H1 = ctx["W1"], ctx["H1"]
    wx, wy = ctx["wx"], ctx["wy"]
    grid = ctx["grid"]
    ts = ctx["ts"]
    WALKABLE = {"ground", "path", "bridge", "carpet", "grate", "stairs", "rail"}
    OPEN = {"water", "tide", "pit", "void", "phantom"}
    JAMB = WALKABLE | {"wall"}

    m_walkable = ctx["m_walk"]
    m_jamb = m_walkable | ctx["m_wall"]

    for ex in exits:
        if not isinstance(ex, dict):
            continue
        rect = ex.get("rect")
        if not (isinstance(rect, list) and len(rect) >= 4):
            continue
        rx, ry, rw, rh = int(rect[0]), int(rect[1]), int(rect[2]), int(rect[3])
        if rw <= 0 or rh <= 0:
            continue
        cx, cy = rx + rw // 2, ry + rh // 2
        if not (0 <= cx < W1 and 0 <= cy < H1):
            continue
        if grid[cy // ts][cx // ts] in OPEN:
            continue

        if rw >= rh:
            top_exit = cy < (H1 // 2)
            sill_y = (ry + rh - 3) if top_exit else (ry + 1)
            # Threshold sill (2 world px tall = 4 art px)
            s_top = m_walkable & rect_mask(wx, wy, (rx, sill_y, rx + rw, sill_y + 1))
            s_bot = m_walkable & rect_mask(wx, wy, (rx, sill_y + 1, rx + rw, sill_y + 2))
            assign(rid, t, s_top, ST, 0.16)
            assign(rid, t, s_bot, ST, np.where((wx % 6.0) < 0.7, 0.22, np.where((wy - sill_y) < 1.5, 0.50, 0.38)))
            sh_y = sill_y + (2 if top_exit else -1)
            sh_m = m_walkable & rect_mask(wx, wy, (rx, sh_y, rx + rw, sh_y + 1))
            t[sh_m] = np.clip(t[sh_m] - 0.12, 0.0, 1.0)
            # Flanking beveled jambs
            jamb_h = min(rh, 12)
            jy0 = (ry + rh - jamb_h) if top_exit else ry
            for jx0 in (rx - 4, rx + rw):
                jm = m_jamb & rect_mask(wx, wy, (jx0, jy0, jx0 + 4, jy0 + jamb_h))
                if not np.any(jm):
                    continue
                dx = wx - jx0
                dy = wy - jy0
                rr = np.full(wx.shape, ST, dtype=np.int16)
                tt = np.where(dx < 1.5, 0.36, 0.26)
                tt = np.where((dy >= jamb_h - 2.0) | (dx >= 3.0), 0.12, tt)
                rr = np.where(dy < 1.0, lip_ramp, rr)
                tt = np.where(dy < 1.0, np.where(dy < 0.55, lip_t + 0.06, lip_t - 0.08), tt)
                tt = np.where(((dx < 1.0) | (dx >= 3.0)) & (dy >= jamb_h - 1.0), 0.05, tt)
                assign(rid, t, jm, rr, tt)
        else:
            left_exit = cx < (W1 // 2)
            sill_x = (rx + rw - 3) if left_exit else (rx + 1)
            s_l = m_walkable & rect_mask(wx, wy, (sill_x, ry, sill_x + 1, ry + rh))
            s_r = m_walkable & rect_mask(wx, wy, (sill_x + 1, ry, sill_x + 2, ry + rh))
            assign(rid, t, s_l, ST, 0.16)
            assign(rid, t, s_r, ST, np.where((wy % 6.0) < 0.7, 0.22, np.where((wx - sill_x) < 1.5, 0.50, 0.38)))
            sh_x = sill_x + (2 if left_exit else -1)
            sh_m = m_walkable & rect_mask(wx, wy, (sh_x, ry, sh_x + 1, ry + rh))
            t[sh_m] = np.clip(t[sh_m] - 0.12, 0.0, 1.0)
            jamb_w = min(rw, 12)
            jx0 = (rx + rw - jamb_w) if left_exit else rx
            for jy0 in (ry - 4, ry + rh):
                jm = m_jamb & rect_mask(wx, wy, (jx0, jy0, jx0 + jamb_w, jy0 + 4))
                if not np.any(jm):
                    continue
                dy = wy - jy0
                rr = np.full(wx.shape, ST, dtype=np.int16)
                tt = np.where(dy < 2.0, 0.36, 0.26)
                tt = np.where(dy >= 3.0, 0.12, tt)
                rr = np.where(dy < 1.0, lip_ramp, rr)
                tt = np.where(dy < 1.0, np.where(dy < 0.55, lip_t + 0.06, lip_t - 0.08), tt)
                assign(rid, t, jm, rr, tt)


def paint_footings_wide(
    rid: np.ndarray,
    t: np.ndarray,
    ctx: dict[str, Any],
    meta: dict[str, Any],
) -> None:
    """Smooth 2x Stardew-C contact shadows & subtle dust at the exact footprints of every room object."""
    if str(REPO_ROOT) not in sys.path:
        sys.path.insert(0, str(REPO_ROOT))
    from tools.epic.themes import footings  # noqa: E402

    if not footings.enabled_for(meta):
        return
    W1, H1 = ctx["W1"], ctx["H1"]
    W2, H2 = ctx["W2"], ctx["H2"]
    ts = ctx["ts"]
    grid = ctx["grid"]

    floor_ok = np.zeros((H2, W2), dtype=bool)
    for ty, row in enumerate(grid):
        for tx, ch in enumerate(row):
            if ch in footings.FLOOR_TILES:
                floor_ok[ty * ts * D:(ty + 1) * ts * D, tx * ts * D:(tx + 1) * ts * D] = True
    floor_ok &= ~((rid == ST) & (t < 0.08))

    objs = footings._objects(meta)
    for o in objs:
        x, y, cols = o["x"], o["y"], o["cols"]
        if not cols:
            continue
        cxs = [c[0] for c in cols]
        x0, x1 = min(cxs), max(cxs)
        by = y + int(o["bottom"])
        cx = x + (x0 + x1) // 2
        if not (0 <= cx < W1):
            continue
        has_floor = any(0 <= (by + dy) * D < H2 and floor_ok[(by + dy) * D, cx * D] for dy in (1, 2))
        if not has_floor:
            continue

        runs = footings._runs(cols)
        seed = (x * 31 + y * 17) & 0xFFFF
        for run in runs:
            rxs = [c[0] for c in run]
            r0, r1 = min(rxs), max(rxs)
            rby = y + max(c[1] for c in run) + 0.5
            rcx = x + (r0 + r1 + 1) * 0.5
            rhw = max(1.0, (r1 - r0 + 1) * 0.5)

            pad = footings.AO_RX_PAD if (r1 - r0 >= 6) else 2
            rx_s = rhw + pad
            ry_s = float(np.clip(round(rhw * 0.35), footings.AO_RY[0], footings.AO_RY[1]))

            py0 = max(0, int(math.floor((rby - ry_s - 0.5) * D)))
            py1 = min(H2, int(math.ceil((rby + ry_s + 0.5) * D)))
            px0 = max(0, int(math.floor((rcx - rx_s - 0.5) * D)))
            px1 = min(W2, int(math.ceil((rcx + rx_s + 0.5) * D)))
            if py0 >= py1 or px0 >= px1:
                continue
            ay, ax = np.mgrid[py0:py1, px0:px1].astype(np.float32)
            wwx, wwy = (ax + 0.5) / D, (ay + 0.5) / D
            d = ((wwx - rcx) / max(1.0, rx_s)) ** 2 + ((wwy - rby) / max(1.0, ry_s)) ** 2
            m = (d <= 1.0) & floor_ok[py0:py1, px0:px1]
            strength = np.clip((1.0 - d) * 0.22, 0.0, 0.19)
            t[py0:py1, px0:px1] = np.where(m, np.clip(t[py0:py1, px0:px1] - strength, 0.0, 1.0), t[py0:py1, px0:px1])

            # Subtle occlusion crevice right under feet
            if not o.get("outline"):
                for c_x, c_b in run:
                    wpx, wpy = x + c_x, y + c_b + 1
                    for dy_ in (0, 1):
                        for dx_ in (0, 1):
                            ay_, ax_ = wpy * D + dy_, wpx * D + dx_
                            if 0 <= ax_ < W2 and 0 <= ay_ < H2 and floor_ok[ay_, ax_]:
                                t[ay_, ax_] = max(0.0, t[ay_, ax_] - (0.09 if dy_ == 0 else 0.04))

            # Very fine 2x dust motes around base (never on red rugs)
            drx, dry = rhw + 4.0, 3.0
            dy0 = max(0, int(math.floor(rby * D)))
            dy1 = min(H2, int(math.ceil((rby + dry + 1.5) * D)))
            dx0 = max(0, int(math.floor((rcx - drx - 1.0) * D)))
            dx1 = min(W2, int(math.ceil((rcx + drx + 1.0) * D)))
            if dy0 < dy1 and dx0 < dx1:
                ay2, ax2 = np.mgrid[dy0:dy1, dx0:dx1].astype(np.float32)
                wwx2, wwy2 = (ax2 + 0.5) / D, (ay2 + 0.5) / D
                d2 = ((wwx2 - rcx) / drx) ** 2 + ((wwy2 - rby) / dry) ** 2
                dm = (d2 >= 0.85) & (d2 <= 1.30) & floor_ok[dy0:dy1, dx0:dx1]
                dm &= (rid[dy0:dy1, dx0:dx1] != CL) & (rid[dy0:dy1, dx0:dx1] != GL)
                dm &= (hash2(ax2, ay2, seed + 9.0) < 0.055)
                rid[dy0:dy1, dx0:dx1] = np.where(dm, ST, rid[dy0:dy1, dx0:dx1])
                t[dy0:dy1, dx0:dx1] = np.where(dm, np.minimum(0.56, t[dy0:dy1, dx0:dx1] + 0.07), t[dy0:dy1, dx0:dx1])
