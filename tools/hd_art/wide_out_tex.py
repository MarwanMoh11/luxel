"""Generalized Candidate C (Stardew 2x density, D=2, ext=True) hand-texture material library.

Every material is drawn fresh at density D (art px per world px; D=2 for WIDE LOOK)
into continuous (rid, t) buffers using wide_out_pal's extended Last Light ramps.
No pixel scaler, no upscaling of today's ground.
"""
from __future__ import annotations

import math
from typing import Any

import numpy as np
from scipy import ndimage as ndi

from wide_out_pal import CLOTH, DIRT, G, GLOW, ICE, INL, LEAF, S

LIGHT = np.array([-0.6, -0.8], np.float32)

TUFT1 = [
    ["3.3", "131", ".1."],
    ["3..3", ".33.", "1111"],
    [".3.", "313", ".1."],
    ["4.", "31", "1."],
]

TUFT2 = [
    ["..3...3..", "..33.3b..", ".b.333.3.", "..1b3b1..", "...111..."],
    ["...4..", ".3.3..", ".33b.3", "..b3a.", ".1111."],
    ["..a....a.", ".33..b3..", "..3a.33.3", ".1.333b1.", "..11111.."],
    [".b.", "333", "a3a", "111"],
]

TUFT2_CALM = [
    ["..3...3..", "..23.3a..", ".a.232.3.", "..1a2a1..", "...111..."],
    ["..a....a.", ".23..a2..", "..2a.23.2", ".1.222a1.", "..11111.."],
    [".a.", "232", "a2a", "111"],
]

PEBBLE1 = [["c3", "11"], ["3"], ["c33", "211"]]
PEBBLE2 = [
    [".b3.", "b331", "3321", ".11."],
    [".b.", "b31", ".1."],
    ["..b3.", ".b331", "c3321", ".111."],
    ["b3", "31"],
]

WEED2 = [
    [".3.3", "b33.", ".11."],
    ["3.b", ".3.", "1.1"],
    ["..3", "b3.", "31."],
]


def hash2(a: np.ndarray | float, b: np.ndarray | float, s: float = 0.0) -> np.ndarray:
    v = np.sin(np.asarray(a, np.float32) * 127.1 + np.asarray(b, np.float32) * 311.7 + float(s) * 74.7) * 43758.5453
    return v - np.floor(v)


def vnoise(x: np.ndarray, y: np.ndarray, scale: float, s: float = 0.0) -> np.ndarray:
    xs = x / float(scale)
    ys = y / float(scale)
    xi = np.floor(xs)
    yi = np.floor(ys)
    xf = xs - xi
    yf = ys - yi
    u = xf * xf * (3.0 - 2.0 * xf)
    v = yf * yf * (3.0 - 2.0 * yf)
    a = hash2(xi, yi, s)
    b = hash2(xi + 1.0, yi, s)
    c = hash2(xi, yi + 1.0, s)
    d = hash2(xi + 1.0, yi + 1.0, s)
    return (a * (1.0 - u) + b * u) * (1.0 - v) + (c * (1.0 - u) + d * u) * v


def fbm(x: np.ndarray, y: np.ndarray, scale: float, s: float = 0.0, octaves: int = 2) -> np.ndarray:
    out = np.zeros_like(x, np.float32)
    amp = 0.5
    norm = 0.0
    sc = float(scale)
    for o in range(octaves):
        out += amp * vnoise(x, y, sc, s + o * 17.0)
        norm += amp
        amp *= 0.5
        sc *= 0.5
    return out / max(norm, 1e-6)


def upsample_mask_exact(m1: np.ndarray, D: int = 2) -> np.ndarray:
    """Exact tile/rect upsample by integer factor D (zero drift on axis-aligned walls/doors/pits)."""
    if D == 1:
        return m1.copy()
    return np.repeat(np.repeat(m1, D, axis=0), D, axis=1)


def upsample_mask_smooth(
    m1: np.ndarray,
    D: int = 2,
    sigma: float = 0.75,
    clamp_hard: np.ndarray | None = None,
) -> np.ndarray:
    """Smooth organic curve upsample at density D (eliminates 1x stair-steps on curved edges while staying <=0.5 world px)."""
    if D == 1:
        return m1.copy()
    H1, W1 = m1.shape
    H2, W2 = H1 * D, W1 * D
    f = ndi.gaussian_filter(m1.astype(np.float32), sigma)
    py, px = np.mgrid[0:H2, 0:W2].astype(np.float32)
    wy = (py + 0.5) / D - 0.5
    wx = (px + 0.5) / D - 0.5
    sm = ndi.map_coordinates(f, [wy, wx], order=1, mode="nearest")
    out = sm >= 0.5
    if clamp_hard is not None:
        out &= clamp_hard
    return out


def stamp_pattern(
    rid: np.ndarray,
    t: np.ndarray,
    x: int,
    y: int,
    pat: list[str],
    ramp: int,
    cond: np.ndarray | None = None,
    t_scale: float = 1.0,
    t_bias: float = 0.0,
) -> None:
    H, W = rid.shape
    tmap = {"0": 0.10, "1": 0.25, "2": 0.50, "3": 0.75, "4": 1.00, "a": 0.62, "b": 0.88, "c": 0.38}
    for dy, row in enumerate(pat):
        Y = y + dy
        if Y < 0 or Y >= H:
            continue
        for dx, ch in enumerate(row):
            if ch == ".":
                continue
            X = x + dx
            if 0 <= X < W and (cond is None or cond[Y, X]):
                rid[Y, X] = ramp
                t[Y, X] = float(np.clip(tmap[ch] * t_scale + t_bias, 0.0, 1.0))


# -------------------------------------------------------------------------------------- polyline frame for curved roads
def polyline_frame(
    polys: list[list[tuple[float, float]]],
    H2: int,
    W2: int,
    D: int,
    pad_world: float,
) -> tuple[np.ndarray, np.ndarray, np.ndarray, np.ndarray, np.ndarray]:
    """For each art pixel (at density D) within `pad_world` of any polyline, compute (dist_w, s_arc_w, n_signed_w, tx, ty)."""
    best_d = np.full((H2, W2), 1e4, np.float32)
    best_s = np.zeros((H2, W2), np.float32)
    best_n = np.zeros((H2, W2), np.float32)
    best_tx = np.ones((H2, W2), np.float32)
    best_ty = np.zeros((H2, W2), np.float32)

    for poly_idx, pts in enumerate(polys):
        s_acc = float(poly_idx) * 1000.0
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            vx, vy = float(x1 - x0), float(y1 - y0)
            seg_len = math.hypot(vx, vy)
            if seg_len < 1e-4:
                continue
            ux, uy = vx / seg_len, vy / seg_len
            bx0 = max(0, int((min(x0, x1) - pad_world) * D))
            bx1 = min(W2, int((max(x0, x1) + pad_world) * D) + 1)
            by0 = max(0, int((min(y0, y1) - pad_world) * D))
            by1 = min(H2, int((max(y0, y1) + pad_world) * D) + 1)
            if bx1 <= bx0 or by1 <= by0:
                s_acc += seg_len
                continue
            X = (np.arange(bx0, bx1, dtype=np.float32)[None, :] + 0.5) / D
            Y = (np.arange(by0, by1, dtype=np.float32)[:, None] + 0.5) / D
            dx = X - x0
            dy = Y - y0
            proj = np.clip(dx * ux + dy * uy, 0.0, seg_len)
            px = x0 + proj * ux
            py = y0 + proj * uy
            dd = np.hypot(X - px, Y - py)
            win = (slice(by0, by1), slice(bx0, bx1))
            better = dd < best_d[win]
            if np.any(better):
                nx, ny = -uy, ux
                ns = (X - x0) * nx + (Y - y0) * ny
                best_d[win] = np.where(better, dd, best_d[win])
                best_s[win] = np.where(better, s_acc + proj, best_s[win])
                best_n[win] = np.where(better, ns, best_n[win])
                best_tx[win] = np.where(better, ux, best_tx[win])
                best_ty[win] = np.where(better, uy, best_ty[win])
            s_acc += seg_len

    return best_d, best_s, best_n, best_tx, best_ty


# -------------------------------------------------------------------------------------- rounded stone slabs (Candidate C, D=2)
def paint_slabs(
    rid: np.ndarray,
    t: np.ndarray,
    mask: np.ndarray,
    dl: np.ndarray,
    dr: np.ndarray,
    dt_: np.ndarray,
    db: np.ndarray,
    var: np.ndarray,
    wx: np.ndarray,
    wy: np.ndarray,
    *,
    D: int = 2,
    ramp: int = S,
    base_t: float = 0.78,
    mortar_t: float = 0.58,
    corner_t: float = 0.40,
    bevel_up: float = 0.20,
    bevel_dn: float = 0.14,
    var_amp: float = 0.12,
    rc: float = 1.6,
    j: float | None = None,
    bev: float = 1.0,
    north: np.ndarray | None = None,
    radial_ang: np.ndarray | None = None,
    tangent: tuple[np.ndarray, np.ndarray] | None = None,
    cracks: bool = True,
    chips: bool = True,
    grain_amp: float = 0.09,
    calm_mask: np.ndarray | None = None,
) -> None:
    """Candidate C rounded stone slabs at density D: mortar, rounded corners, lit/dark bevels, hairline cracks, chips, 2x grain."""
    if not np.any(mask):
        return
    if j is None:
        j = 0.5 if D == 1 else 0.45
    e_l, e_r, e_t, e_b = dl, dr, dt_, db
    near = np.minimum(np.minimum(e_l, e_r), np.minimum(e_t, e_b))
    cx = np.minimum(e_l, e_r)
    cy = np.minimum(e_t, e_b)
    corner = (cx < rc) & (cy < rc) & (np.hypot(rc - cx, rc - cy) > rc - j)
    mortar = (near < j) | corner

    cf = np.where(calm_mask, 0.55, 1.0).astype(np.float32) if calm_mask is not None else 1.0

    base = (
        base_t
        + (var - 0.5) * var_amp * cf
        + np.where(var > 0.93, -0.15 * cf, 0.0)
        + np.where(var < 0.05, 0.06 * cf, 0.0)
    )
    tt = base.copy()

    if radial_ang is not None:
        nrx, nry = np.cos(radial_ang), np.sin(radial_ang)
        out_lit = -(nrx * LIGHT[0] + nry * LIGHT[1])
        lit_outer = (e_b < bev) & (out_lit < 0)
        lit_inner = (e_t < bev) & (out_lit > 0)
        dark_outer = (e_b < bev) & (out_lit >= 0)
        dark_inner = (e_t < bev) & (out_lit <= 0)
        tang_l = e_l < bev
        tang_r = e_r < bev
        tx, ty = -np.sin(radial_ang), np.cos(radial_ang)
        side = tx * LIGHT[0] + ty * LIGHT[1]
        tt = np.where(lit_outer | lit_inner, tt + bevel_up * cf, tt)
        tt = np.where(dark_outer | dark_inner, tt - bevel_dn * cf, tt)
        tt = np.where(tang_l & (side < 0), tt + (bevel_up * 0.5) * cf, np.where(tang_l, tt - (bevel_dn * 0.7) * cf, tt))
        tt = np.where(tang_r & (side > 0), tt + (bevel_up * 0.5) * cf, np.where(tang_r, tt - (bevel_dn * 0.7) * cf, tt))
    elif tangent is not None:
        tx, ty = tangent
        nx, ny = -ty, tx
        dot_u = tx * LIGHT[0] + ty * LIGHT[1]
        dot_v = nx * LIGHT[0] + ny * LIGHT[1]
        lit_u = np.where(dot_u > 0, e_r < bev, e_l < bev)
        dk_u = np.where(dot_u > 0, e_l < bev, e_r < bev)
        lit_v = np.where(dot_v > 0, e_b < bev, e_t < bev)
        dk_v = np.where(dot_v > 0, e_t < bev, e_b < bev)
        tt = np.where(lit_u | lit_v, tt + bevel_up * cf, tt)
        tt = np.where(dk_u | dk_v, tt - bevel_dn * cf, tt)
    else:
        if north is not None:
            top = np.where(north, e_l, e_t)
            left = np.where(north, e_t, e_l)
            bot = np.where(north, e_r, e_b)
            right = np.where(north, e_b, e_r)
        else:
            top, left, bot, right = e_t, e_l, e_b, e_r
        tt = np.where((top < bev) | (left < bev), tt + bevel_up * cf, tt)
        tt = np.where((bot < bev) | (right < bev), tt - bevel_dn * cf, tt)

    if cracks:
        L_ = e_l + e_r
        T_ = e_t + e_b
        cw = 0.45 if D == 1 else 0.30
        crack = (
            (var > 0.30)
            & (var < 0.40)
            & (np.abs((e_l - L_ * (0.3 + var)) - (e_t - T_ * 0.5) * 1.3 + 0.6 * np.sin(e_t * 1.7)) < cw)
        )
        tt = np.where(crack & ~((e_t < 0.8) | (e_b < 0.8)), tt - 0.20 * cf, tt)

    if chips:
        chip = (var > 0.60) & (var < 0.68) & (e_r < 2.2) & (e_b < 2.2) & (e_r + e_b < 2.8)
        chip_t = np.where(calm_mask, (base_t + mortar_t) * 0.5, mortar_t - 0.12) if calm_mask is not None else mortar_t - 0.12
        tt = np.where(chip, chip_t, tt)

    if grain_amp > 0.0:
        g = hash2(np.floor(wx * D), np.floor(wy * D), 21.0)
        tt = np.where(g > 0.94, tt - grain_amp * cf, np.where(g < 0.04, tt + grain_amp * 0.8 * cf, tt))

    if calm_mask is not None:
        m_t = np.where(calm_mask, base_t - (base_t - mortar_t) * 0.62, mortar_t)
        c_t = np.where(calm_mask, base_t - (base_t - corner_t) * 0.62, corner_t)
    else:
        m_t = mortar_t
        c_t = corner_t
    tt = np.where(mortar, np.where(corner, c_t, m_t), tt)

    rid[mask] = ramp
    t[mask] = np.clip(tt[mask], 0.0, 1.0)


def paint_brick_grid(
    rid: np.ndarray,
    t: np.ndarray,
    mask: np.ndarray,
    wx: np.ndarray,
    wy: np.ndarray,
    bw: float = 11.0,
    bh: float = 5.5,
    north: np.ndarray | None = None,
    seed: float = 5.0,
    stagger: float = 0.5,
    row_jitter: float = 3.0,
    D: int = 2,
    **kwargs: Any,
) -> None:
    """Running-bond rounded bricks/flagstones along E-W or N-S axes at density D."""
    if not np.any(mask):
        return
    if north is not None:
        u = np.where(north, wy, wx)
        v = np.where(north, wx, wy)
    else:
        u, v = wx, wy
    row = np.floor(v / bh)
    off = (row % 2) * bw * stagger + (hash2(row, seed) * row_jitter if row_jitter > 0 else 0.0)
    col = np.floor((u + off) / bw)
    fu = (u + off) / bw - col
    fv = v / bh - row
    paint_slabs(
        rid,
        t,
        mask,
        fu * bw,
        (1.0 - fu) * bw,
        fv * bh,
        (1.0 - fv) * bh,
        hash2(col, row, seed + 2.0),
        wx,
        wy,
        D=D,
        north=north,
        **kwargs,
    )


def paint_moss_in_joints(
    rid: np.ndarray,
    t: np.ndarray,
    stone_mask: np.ndarray,
    wx: np.ndarray,
    wy: np.ndarray,
    *,
    D: int = 2,
    mortar_t: float = 0.58,
    corner_t: float = 0.40,
    threshold: float = 0.62,
    chance: float = 0.55,
    seed: float = 17.0,
) -> None:
    """Stardew moss creeping into mortar joints at density D."""
    joint = stone_mask & ((np.abs(t - mortar_t) < 0.03) | (np.abs(t - corner_t) < 0.03))
    mm = joint & (vnoise(wx, wy, 14.0, seed) > threshold) & (hash2(np.floor(wx * D), np.floor(wy * D), seed + 24.0) > (1.0 - chance))
    rid[mm] = G
    t[mm] = np.where(hash2(np.floor(wx * D), np.floor(wy * D), seed + 26.0)[mm] > 0.70, 0.75, 0.50)


# -------------------------------------------------------------------------------------- grass (Candidate C, D=2)
def paint_grass(
    rid: np.ndarray,
    t: np.ndarray,
    mask: np.ndarray,
    wx: np.ndarray,
    wy: np.ndarray,
    *,
    D: int = 2,
    base_t: float = 0.50,
    warm: np.ndarray | None = None,
    stripes: bool = False,
    tuft_density: float = 1.0,
    flower_density: float = 1.0,
    allow_rose_flowers: bool = True,
    calm_mask: np.ndarray | None = None,
    edge_boost_mask: np.ndarray | None = None,
    seed: int = 1,
) -> None:
    """Candidate C tufted grass at density D: organic patches, 2x multi-blade tufts, and 2x tiny wildflowers."""
    if not np.any(mask):
        return
    n1 = vnoise(wx, wy, 23.0, seed) * 0.6 + vnoise(wx, wy, 9.0, seed + 1) * 0.4
    n2 = vnoise(wx, wy, 6.0, seed + 4) + (vnoise(wx, wy, 1.6, seed + 5) - 0.5) * 0.35
    gt = (
        base_t
        + np.where((n1 > 0.64) & (n2 > 0.62), 0.14, 0.0)
        - np.where((n1 < 0.30) & (n2 < 0.36), 0.15, 0.0)
    )
    if warm is not None:
        gt = gt + (warm - 0.5) * 0.06
    if stripes:
        st = ((np.floor(wy) // 12).astype(np.int32) & 1) == 0
        gt = gt + np.where(st, -0.045, 0.045)

    rid[mask] = G
    t[mask] = np.clip(gt[mask], 0.18, 0.88)

    if tuft_density <= 0.0 and flower_density <= 0.0:
        return

    H, W = mask.shape
    rng = np.random.default_rng(seed * 97 + 13 + D)
    if tuft_density > 0.0:
        # Exact ground.py D=2 tuft density: mask.sum() / 26
        div = 13.0 if D == 1 else 26.0
        n_tries = int(mask.sum() / div * tuft_density)
        ys = rng.integers(0, H, size=max(1, n_tries))
        xs = rng.integers(0, W, size=max(1, n_tries))
        t_scale = base_t / 0.50
        pats_hi = TUFT1 if D == 1 else TUFT2
        pats_calm = TUFT1 if D == 1 else TUFT2_CALM
        for x, y in zip(xs, ys):
            if not mask[y, x]:
                continue
            in_calm = calm_mask is not None and bool(calm_mask[y, x])
            near_edge = edge_boost_mask is not None and bool(edge_boost_mask[y, x])
            if in_calm and not near_edge and rng.random() > 0.32:
                continue
            pats = pats_calm if (in_calm and not near_edge) else pats_hi
            p = pats[int(rng.integers(len(pats)))]
            stamp_pattern(
                rid,
                t,
                int(x) - len(p[0]) // 2,
                int(y) - len(p) + 1,
                p,
                G,
                cond=mask,
                t_scale=min(1.0, t_scale),
                t_bias=max(-0.08, base_t - 0.50),
            )

    if flower_density > 0.0:
        div_f = 900.0 if D == 1 else 700.0
        nf = int(mask.sum() / div_f * flower_density)
        choices = (
            [(DIRT, 1.0), (ICE, 0.62), (GLOW, 1.0), (INL, 0.60)]
            if allow_rose_flowers
            else [(ICE, 0.62), (ICE, 0.80), (S, 0.96)]
        )
        for _ in range(nf):
            x = int(rng.integers(0, W))
            y = int(rng.integers(0, H))
            if not mask[y, x]:
                continue
            if calm_mask is not None and calm_mask[y, x] and (edge_boost_mask is None or not edge_boost_mask[y, x]):
                continue
            pr, pt = choices[int(rng.integers(len(choices)))]
            if D == 1:
                rid[y, x] = pr
                t[y, x] = pt
                if y + 1 < H and mask[y + 1, x]:
                    rid[y + 1, x] = G
                    t[y + 1, x] = max(0.18, base_t - 0.25)
            else:
                # Candidate C 2x tiny cross flower with glowing heart & dark stem leaves below
                for dx, dy in ((0, -1), (-1, 0), (1, 0), (0, 1)):
                    X, Y = x + dx, y + dy
                    if 0 <= X < W and 0 <= Y < H and mask[Y, X]:
                        rid[Y, X] = pr
                        t[Y, X] = pt
                rid[y, x] = GLOW if allow_rose_flowers else ICE
                t[y, x] = 0.80 if allow_rose_flowers else 0.92
                for dx, dy in ((0, 2), (1, 1), (-1, 1)):
                    X, Y = x + dx, y + dy
                    if 0 <= X < W and 0 <= Y < H and mask[Y, X] and rid[Y, X] == G:
                        t[Y, X] = max(0.16, base_t - 0.25)


def apply_grass_lip(
    rid: np.ndarray,
    t: np.ndarray,
    grass_mask: np.ndarray,
    cast_onto_mask: np.ndarray,
    wx: np.ndarray,
    *,
    D: int = 2,
    lip_t: float = 0.72,
    shadow_drop: float = 0.18,
) -> None:
    """Candidate C grass overhang lip (1 world px = D art px) + soft shadow onto adjacent non-grass floor."""
    lipd = max(1, D)
    below = np.zeros_like(grass_mask)
    below[lipd:, :] = grass_mask[:-lipd, :]
    shad = below & cast_onto_mask & ~grass_mask
    t[shad] = np.clip(t[shad] - shadow_drop, 0.0, 1.0)

    south = np.zeros_like(grass_mask)
    south[:-lipd, :] = cast_onto_mask[lipd:, :] & ~grass_mask[lipd:, :]
    edge = grass_mask & south & (hash2(np.floor(wx * D / 2.0), 1.0, 4.0) > 0.35)
    t[edge] = np.maximum(t[edge], lip_t)


# -------------------------------------------------------------------------------------- dirt & gravel (Candidate C, D=2)
def paint_dirt(
    rid: np.ndarray,
    t: np.ndarray,
    mask: np.ndarray,
    wx: np.ndarray,
    wy: np.ndarray,
    *,
    D: int = 2,
    base_t: float = 0.60,
    ramp: int = DIRT,
    pebble_density: float = 1.0,
    calm_mask: np.ndarray | None = None,
    seed: int = 3,
) -> None:
    """Candidate C dirt path at density D with organic patches, 2x rounded stone pebbles, and crisp dark specks."""
    if not np.any(mask):
        return
    dn = vnoise(wx, wy, 11.0, seed) + (vnoise(wx, wy, 1.8, seed + 7) - 0.5) * 0.30
    fine = hash2(np.floor(wx * D / 2.0), np.floor(wy * D / 2.0), seed + 9)
    dt = (
        base_t
        - np.where(dn < 0.25, 0.07, 0.0)
        + np.where(fine > 0.90, 0.035, 0.0)
        - np.where(fine < 0.10, 0.05, 0.0)
    )
    rid[mask] = ramp
    t[mask] = np.clip(dt[mask], 0.0, 1.0)

    H, W = mask.shape
    if pebble_density > 0.0:
        rng = np.random.default_rng(seed * 131 + 7 + D)
        pats = PEBBLE1 if D == 1 else PEBBLE2
        div = 22.0 if D == 1 else 34.0
        n = int(mask.sum() / div * pebble_density)
        pmap = {"1": 0.36, "2": 0.55, "3": 0.70, "b": 0.86, "c": 0.62}
        for _ in range(n):
            x = int(rng.integers(0, W))
            y = int(rng.integers(0, H))
            if not mask[y, x]:
                continue
            if calm_mask is not None and calm_mask[y, x] and rng.random() > 0.40:
                continue
            p = pats[int(rng.integers(len(pats)))]
            for dy, row in enumerate(p):
                Y = y + dy
                if Y >= H:
                    continue
                for dx, ch in enumerate(row):
                    X = x + dx
                    if ch == "." or X >= W or not mask[Y, X]:
                        continue
                    rid[Y, X] = S
                    t[Y, X] = pmap[ch]

    sp = (hash2(np.floor(wx * D), np.floor(wy * D), seed + 28) > 0.975) & mask
    t[sp] = np.clip(t[sp] - 0.16, 0.0, 1.0)


def paint_gravel(
    rid: np.ndarray,
    t: np.ndarray,
    mask: np.ndarray,
    wx: np.ndarray,
    wy: np.ndarray,
    *,
    D: int = 2,
    base_t: float = 0.45,
    seed: int = 41,
) -> None:
    """Calm 2x Stardew garden gravel (replaces noisy 3x2 pixel static in Manor Gardens)."""
    if not np.any(mask):
        return
    n_lo = vnoise(wx, wy, 14.0, seed)
    n_hi = vnoise(wx, wy, 3.0, seed + 5)
    is_earth = (n_lo < 0.46) & (n_hi < 0.58)
    gt = base_t + (n_lo - 0.5) * 0.12 + (n_hi - 0.5) * 0.08
    rid[mask] = np.where(is_earth[mask], DIRT, S)
    t[mask] = np.clip(np.where(is_earth[mask], gt[mask] + 0.06, gt[mask]), 0.22, 0.68)

    H, W = mask.shape
    rng = np.random.default_rng(seed * 73 + 5 + D)
    pats = PEBBLE1 if D == 1 else PEBBLE2
    n = int(mask.sum() / (34.0 if D == 1 else 58.0))
    pmap = {"1": 0.28, "2": 0.44, "3": 0.58, "b": 0.72, "c": 0.50}
    for _ in range(n):
        x = int(rng.integers(0, W))
        y = int(rng.integers(0, H))
        if not mask[y, x]:
            continue
        p = pats[int(rng.integers(len(pats)))]
        for dy, row in enumerate(p):
            Y = y + dy
            if Y >= H:
                continue
            for dx, ch in enumerate(row):
                X = x + dx
                if ch == "." or X >= W or not mask[Y, X]:
                    continue
                rid[Y, X] = S
                t[Y, X] = pmap[ch]

    sp = (hash2(np.floor(wx * D), np.floor(wy * D), seed + 19) > 0.972) & mask
    t[sp] = np.clip(t[sp] - 0.12, 0.18, 1.0)


# -------------------------------------------------------------------------------------- calm water (extended ice ramp, 2x)
def paint_water(
    rid: np.ndarray,
    t: np.ndarray,
    mask: np.ndarray,
    wx: np.ndarray,
    wy: np.ndarray,
    *,
    D: int = 2,
    mode: str = "pond",
    shimmer_center: tuple[float, float] | None = None,
    lily_pads: bool = False,
    depth_mask: np.ndarray | None = None,
    seed: int = 51,
) -> None:
    """Calm, readable water at density D in extended ice ramp (animated foam is drawn in code)."""
    if not np.any(mask):
        return
    # Distance to shore in world px (depth_mask allows treating bridges as spanning OVER continuous deep water!)
    dm = depth_mask if depth_mask is not None else mask
    depth = ndi.distance_transform_edt(dm).astype(np.float32) / float(D)
    if mode == "river":
        rip = fbm(wx * 1.1, wy * 0.26, 6.0, seed, octaves=2)
    else:
        rip = fbm(wx * 0.7, wy * 1.1, 10.0, seed, octaves=2)

    d_norm = np.clip(depth / (8.5 if mode != "river" else 7.0), 0.0, 1.0)
    wt = 0.56 - 0.34 * (d_norm ** 0.75) + (rip - 0.5) * 0.09

    if mode == "river":
        streaks = (rip > 0.68) & (depth > 2.0)
        wt = np.where(streaks, wt + 0.10, wt)
        glint = ((np.floor(wy * D).astype(np.int32) % (9 * D)) == (2 * D)) & (hash2(np.floor(wx * 0.5), np.floor(wy * D), seed + 7) < 0.10) & (depth > 2.5)
        wt = np.where(glint, wt + 0.18, wt)
        # Moonlit east shore & shaded west/north shore (1.5 world px = 3 art px)
        s_px = max(1, D)
        east_sh = mask & np.pad(~mask[:, s_px:], ((0, 0), (0, s_px)), constant_values=False)
        west_sh = mask & np.pad(~mask[:, :-s_px], ((0, 0), (s_px, 0)), constant_values=False)
        north_sh = mask & np.pad(~mask[:-s_px, :], ((s_px, 0), (0, 0)), constant_values=False)
        wt = np.where(east_sh, np.maximum(wt, 0.66), wt)
        wt = np.where(west_sh, np.minimum(wt, 0.22), wt)
        wt = np.where(north_sh, np.minimum(wt, 0.24), wt)
    else:
        s_px = max(1, D)
        north_sh = dm & np.pad(~dm[:-s_px, :], ((s_px, 0), (0, 0)), constant_values=False)
        west_sh = dm & np.pad(~dm[:, :-s_px], ((0, 0), (s_px, 0)), constant_values=False)
        wt = np.where(north_sh | west_sh, np.minimum(wt, 0.26), wt)
        if shimmer_center is not None:
            cx, cy = shimmer_center
            rm = np.hypot((wx - cx) * 0.7, (wy - cy) * 1.3)
            shim = (rm < 20.0) & ((np.floor(wy * D).astype(np.int32) % (2 * D)) < D) & (hash2(np.floor(wx * 0.5), np.floor(wy), seed + 11) < (1.0 - rm / 20.0) * 0.70)
            wt = np.where(shim, np.where(rm < 9.0, 0.78, 0.62), wt)
        else:
            band = ((np.floor(wy * D).astype(np.int32) % (11 * D)) < 2) & (rip > 0.58) & (depth > 3.5)
            wt = np.where(band, wt + 0.11, wt)

    rid[mask] = ICE
    t[mask] = np.clip(wt[mask], 0.14, 0.86)

    if lily_pads:
        # Smooth 2x rounded lily pads with V-notch and sunlit NW edge
        cw, ch = 8.0, 7.0
        gx = np.floor(wx / cw)
        gy = np.floor(wy / ch)
        h = hash2(gx, gy, seed + 33)
        pcx = (gx + 0.5) * cw + (hash2(gx, gy, seed + 34) - 0.5) * 2.0
        pcy = (gy + 0.5) * ch + (hash2(gx, gy, seed + 35) - 0.5) * 1.5
        dx = wx - pcx
        dy = wy - pcy
        rad = np.hypot(dx, dy * 1.2)
        notch = (dx > 0.0) & (np.abs(dy) < dx * 0.45)
        pad = mask & (depth > 2.2) & (depth < 8.5) & (h < 0.075) & (rad < 2.2) & ~notch
        rid[pad] = G
        t[pad] = np.where((dx[pad] + dy[pad]) < -0.8, 0.84, np.where(dy[pad] > 0.7, 0.34, 0.62))


# -------------------------------------------------------------------------------------- rounded rocks (Candidate C, D=2)
def stamp_rock(
    rid: np.ndarray,
    t: np.ndarray,
    cx_w: float,
    cy_w: float,
    bw_w: float,
    bh_w: float,
    seed: int,
    *,
    D: int = 2,
    allow_mask: np.ndarray | None = None,
    base: float = 0.50,
) -> None:
    """Stamp Candidate C rounded mossy stone cluster (exact props.rock at D=2) + soft contact shadow."""
    H, W = rid.shape
    rng = np.random.default_rng(seed)
    n = 1 if bw_w < 8 else (2 if bw_w < 14 else 3)
    rw = int((bw_w + 4) * D)
    rh = int((bh_w + 5) * D)
    rr = np.full((rh, rw), -1, np.int16)
    rt = np.zeros((rh, rw), np.float32)

    for i in range(n):
        rx = (bw_w / (n + 0.6) + 1.5) * D / 2.0 + rng.uniform(0.0, 1.0) * D
        ry = rx * 0.72
        scx = rw / 2.0 + (i - (n - 1) / 2.0) * rx * 1.3 + rng.uniform(-1.0, 1.0) * D
        scy = rh - ry - 1.5 * D - (i % 2) * D
        for y in range(rh):
            for x in range(rw):
                nx = (x + 0.5 - scx) / max(rx, 0.8)
                ny = (y + 0.5 - scy) / max(ry, 0.8)
                d = nx * nx + ny * ny
                if d > 1.0:
                    continue
                nz = math.sqrt(max(0.0, 1.0 - d))
                lam = (-nx * LIGHT[0] - ny * LIGHT[1]) * 0.7 + nz * 0.4
                v = base + 0.38 * (lam - 0.35)
                if ny > 0.55:
                    v -= 0.10
                rr[y, x] = S
                rt[y, x] = float(np.clip(v, 0.15, 0.92))

    if rng.uniform() < 0.72:
        mx0 = int(rw / 2.0 + rng.uniform(-2.0, 2.0) * D)
        my0 = int(rh * 0.35)
        for dx, dy, mv in ((0, 0, 0.60), (1, -1, 0.78), (-1, 0, 0.42), (1, 0, 0.60)):
            for k in range(D):
                X, Y = mx0 + dx * D + k, my0 + dy * D
                if 0 <= X < rw and 0 <= Y < rh and rr[Y, X] >= 0:
                    rr[Y, X] = LEAF
                    rt[Y, X] = mv

    # Crisp 1-art-px lit-side outline
    m = rr >= 0
    ring = ndi.binary_dilation(m) & ~m
    yy, xx = np.nonzero(ring)
    for y, x in zip(yy, xx):
        lit = (x + 1 < rw and m[y, x + 1]) or (y + 1 < rh and m[y + 1, x])
        dark = (x > 0 and m[y, x - 1]) or (y > 0 and m[y - 1, x])
        if lit and not dark:
            Y, X = (y, x + 1) if (x + 1 < rw and m[y, x + 1]) else (y + 1, x)
            rr[y, x] = rr[Y, X]
            rt[y, x] = max(0.08, rt[Y, X] - 0.36)
        else:
            rr[y, x] = S
            rt[y, x] = 0.18

    # Soft contact shadow under the cluster (in 2x pixels)
    sx0 = (cx_w + 1.0) * D
    sy0 = (cy_w + bh_w / 2.0 + 0.5) * D
    sh_rx = max(2.5, bw_w * 0.52) * D
    sh_ry = 2.4 * D
    for y in range(max(0, int(sy0 - sh_ry - 1)), min(H, int(sy0 + sh_ry + 2))):
        for x in range(max(0, int(sx0 - sh_rx - 1)), min(W, int(sx0 + sh_rx + 2))):
            if allow_mask is not None and not allow_mask[y, x]:
                continue
            d = ((x + 0.5 - sx0) / sh_rx) ** 2 + ((y + 0.5 - sy0) / sh_ry) ** 2
            if d < 1.0:
                if rid[y, x] == G:
                    t[y, x] = min(t[y, x], 0.30)
                else:
                    t[y, x] = max(0.05, t[y, x] - 0.16)

    # Composite rock onto (rid, t)
    ox = int(round(cx_w * D - rw / 2.0))
    oy = int(round((cy_w + bh_w / 2.0) * D - (rh - 1.5 * D)))
    for y in range(rh):
        Y = oy + y
        if Y < 0 or Y >= H:
            continue
        for x in range(rw):
            if rr[y, x] < 0:
                continue
            X = ox + x
            if 0 <= X < W and (allow_mask is None or allow_mask[Y, X]):
                rid[Y, X] = rr[y, x]
                t[Y, X] = rt[y, x]


# -------------------------------------------------------------------------------------- starry sky / void (2x)
def paint_starry_void(
    rid: np.ndarray,
    t: np.ndarray,
    mask: np.ndarray,
    wx: np.ndarray,
    wy: np.ndarray,
    *,
    D: int = 2,
    seed: int = 13,
) -> None:
    """Smooth night cosmos for room voids at density D (extended void..night..deep nebula + crisp 2x stars)."""
    if not np.any(mask):
        return
    neb = vnoise(wx, wy, 120.0, seed) * 0.72 + vnoise(wx, wy, 42.0, seed + 17) * 0.28
    # Subtle 4x4 ordered Bayer dithering on sky nebula so deep space melts smoothly without contour rings
    H, W = mask.shape
    yy, xx = np.mgrid[0:H, 0:W]
    b4 = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], np.float32) + 0.5) / 16.0 - 0.5
    neb_d = neb + b4[yy & 3, xx & 3] * 0.08
    is_deep = neb_d > 0.68
    is_night = (neb_d > 0.44) & ~is_deep
    rid[mask] = np.where(is_deep[mask], ICE, S)
    t_sky = np.where(is_deep, 0.14 + (neb_d - 0.68) * 0.35, np.where(is_night, 0.08 + (neb_d - 0.44) * 0.42, 0.02))
    t[mask] = np.clip(t_sky[mask], 0.0, 0.28)

    # Crisp 1-art-px stars (spaced naturally in world space)
    far = ndi.binary_erosion(mask, iterations=2 * D)
    H, W = mask.shape
    cell = 16 * D
    gy_ = np.arange(0, H, cell)
    gx_ = np.arange(0, W, cell)
    GX, GY = np.meshgrid(gx_, gy_)
    h0 = hash2(GX, GY, seed + 91)
    sx = GX + (hash2(GX, GY, seed + 92) * (cell - 4)).astype(np.int64) + 2
    sy = GY + (hash2(GX, GY, seed + 93) * (cell - 4)).astype(np.int64) + 2
    ok = (sx >= 2) & (sx < W - 2) & (sy >= 2) & (sy < H - 2)
    sx, sy, h0 = sx[ok], sy[ok], h0[ok]
    keep = far[sy, sx] & (h0 < 0.72)
    sx, sy, h0 = sx[keep], sy[keep], h0[keep]
    rid[sy, sx] = ICE
    t[sy, sx] = np.where(h0 < 0.16, 0.94, np.where(h0 < 0.42, 0.74, 0.54))
    # Tiny 1-art-px cross glint on the brightest stars
    big = h0 < 0.12
    for x, y in zip(sx[big], sy[big]):
        for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            if far[y + oy, x + ox]:
                rid[y + oy, x + ox] = ICE
                t[y + oy, x + ox] = 0.56


# -------------------------------------------------------------------------------------- masonry walls (2x tile rooms)
def paint_tile_masonry_walls(
    rid: np.ndarray,
    t: np.ndarray,
    wall_mask: np.ndarray,
    n_up_wall: np.ndarray,
    n_dn_wall: np.ndarray,
    n_lt_wall: np.ndarray,
    n_rt_wall: np.ndarray,
    wx: np.ndarray,
    wy: np.ndarray,
    lx_w: np.ndarray,
    ly_w: np.ndarray,
    ts: int = 16,
    *,
    D: int = 2,
    cap_base: float = 0.22,
    face_base: float = 0.30,
    lip_ramp: int = S,
    lip_t: float = 0.56,
    seed: int = 201,
) -> None:
    """Rich 2x extended-palette 3/4 masonry walls (bevelled cap blocks + coursed ashlar south face)."""
    if not np.any(wall_mask):
        return
    up_open = ~n_up_wall
    dn_open = ~n_dn_wall
    lt_open = ~n_lt_wall
    rt_open = ~n_rt_wall

    # Cap: dressed dark blocks in running bond (8x8 world px)
    cap_mask = wall_mask & ~(dn_open & (ly_w >= ts - 6.0))
    paint_brick_grid(
        rid,
        t,
        cap_mask,
        wx,
        wy,
        bw=8.0,
        bh=8.0,
        seed=seed,
        row_jitter=0.0,
        D=D,
        ramp=S,
        base_t=cap_base,
        mortar_t=max(0.02, cap_base - 0.14),
        corner_t=0.02,
        bevel_up=0.09,
        bevel_dn=0.06,
        var_amp=0.08,
        rc=1.0,
        j=0.40,
        bev=0.75,
        cracks=False,
        chips=False,
        grain_amp=0.05,
    )

    # South face (bottom 6 world px of south-exposed wall tiles)
    south = wall_mask & dn_open & (ly_w >= ts - 6.0)
    face_body = south & (ly_w >= ts - 5.0) & (ly_w < ts - 0.8)
    if np.any(face_body):
        fy = ly_w - (ts - 5.0)
        course = (fy >= 2.2).astype(np.int32)
        bx = wx + course * 4.0
        col = np.floor(bx / 8.0)
        fx = bx - col * 8.0
        bh_var = hash2(col, np.floor(wy / ts) * 2.0 + course, seed + 13)
        ft = face_base + (bh_var - 0.5) * 0.14
        # Crisp 1-art-px mortar joints & bevelled ashlar upper-left highlights
        joint = (fx < 0.55) | (np.abs(fy - 2.2) < 0.40)
        hi = (fx >= 0.55) & (fx < 1.6) & ~joint & (bh_var > 0.30)
        ft = np.where(hi, ft + 0.15, ft)
        ft = np.where(joint, max(0.04, face_base - 0.22), ft)
        g = hash2(np.floor(wx * D), np.floor(wy * D), seed + 29)
        ft = np.where(g > 0.93, ft - 0.06, np.where(g < 0.05, ft + 0.05, ft))
        rid[face_body] = S
        t[face_body] = np.clip(ft[face_body], 0.04, 0.66)

    # Cornice lip (1 world px = 2 art px: top art px brightest, bottom art px mid)
    lip_s = south & (ly_w >= ts - 6.0) & (ly_w < ts - 5.0)
    lip_n = wall_mask & up_open & (ly_w < 1.0)
    lip_m = lip_s | lip_n
    rid[lip_m] = lip_ramp
    t[lip_m] = np.where((ly_w[lip_m] < 0.55) | ((ly_w[lip_m] >= ts - 6.0) & (ly_w[lip_m] < ts - 5.45)), min(0.95, lip_t + 0.08), lip_t)

    # Lit west rim, shaded east rim & dark foot line
    west_rim = wall_mask & lt_open & (lx_w < 0.75) & ~(south & (ly_w >= ts - 5.0))
    t[west_rim] = np.clip(t[west_rim] + 0.16, 0.0, 0.72)
    east_rim = wall_mask & rt_open & (lx_w >= ts - 0.75)
    rid[east_rim] = S
    t[east_rim] = 0.04
    foot = south & (ly_w >= ts - 0.8)
    rid[foot] = S
    t[foot] = 0.03


def apply_wall_ao(
    rid: np.ndarray,
    t: np.ndarray,
    recv_mask: np.ndarray,
    wall_mask: np.ndarray,
    *,
    D: int = 2,
    depth_world: float = 4.0,
    strength: float = 0.22,
) -> None:
    """Smooth directional wall AO shadow cast south & east onto adjacent walkable floors at density D."""
    if not np.any(wall_mask) or not np.any(recv_mask):
        return
    H, W = wall_mask.shape
    depth = max(2, int(round(depth_world * D)))
    sh = np.zeros((H, W), np.float32)
    for k in range(1, depth + 1):
        w = strength * (1.0 - (k - 1) / float(depth + 0.5))
        s_n = np.zeros((H, W), bool)
        s_n[k:, :] = wall_mask[:-k, :]
        sh = np.maximum(sh, np.where(s_n, w, 0.0))
        s_w = np.zeros((H, W), bool)
        s_w[:, k:] = wall_mask[:, :-k]
        sh = np.maximum(sh, np.where(s_w, w * 0.8, 0.0))
        if k <= int(3 * D):
            s_nw = np.zeros((H, W), bool)
            s_nw[k:, k:] = wall_mask[:-k, :-k]
            sh = np.maximum(sh, np.where(s_nw, w * 0.65, 0.0))
    m = recv_mask & (sh > 0.0)
    t[m] = np.clip(t[m] - sh[m], 0.04, 1.0)


# -------------------------------------------------------------------------------------- grounded object footings (2x)
def apply_object_footings(
    rid: np.ndarray,
    t: np.ndarray,
    grid: list[list[str]],
    ts: int,
    meta: dict[str, Any],
    *,
    D: int = 2,
    floor_ok: np.ndarray | None = None,
) -> None:
    """Apply Stardew-style soft 2x contact shadows & footings for every floor-standing object in the room JSON."""
    from tools.epic.themes import footings as ep_foot

    if not ep_foot.enabled_for(meta):
        return
    H, W = rid.shape
    if floor_ok is None:
        th, tw = len(grid), len(grid[0]) if grid else 0
        f1 = np.zeros((th * ts, tw * ts), bool)
        for ty in range(th):
            for tx in range(tw):
                if grid[ty][tx] in ep_foot.FLOOR_TILES:
                    f1[ty * ts:(ty + 1) * ts, tx * ts:(tx + 1) * ts] = True
        floor_ok = upsample_mask_exact(f1, D)

    objs = ep_foot._objects(meta)
    for o in objs:
        x, y, cols = o["x"], o["y"], o["cols"]
        if not cols:
            continue
        xs_c = [c[0] for c in cols]
        x0, x1 = min(xs_c), max(xs_c)
        by = y + int(o["bottom"])
        cx = x + (x0 + x1) // 2
        hw = max(2, (x1 - x0 + 1) // 2)
        cxd, byd = cx * D, (by + 1) * D
        if not (0 <= cxd < W and 0 <= byd < H and floor_ok[min(H - 1, byd), cxd]):
            continue

        sy0, sy1 = max(0, (by + 1) * D), min(H, (by + 5) * D)
        sx0, sx1 = max(0, (cx - hw - 4) * D), min(W, (cx + hw + 5) * D)
        sub_ok = floor_ok[sy0:sy1, sx0:sx1]
        if not np.any(sub_ok):
            continue
        is_lawn = float((rid[sy0:sy1, sx0:sx1][sub_ok] == G).mean()) >= 0.45
        runs = ep_foot._runs(cols)
        seed = (x * 31 + y * 17) & 0xFFFF

        for run in runs:
            rxs = [c[0] for c in run]
            r0, r1 = min(rxs), max(rxs)
            rby = y + max(c[1] for c in run)
            rcx = x + (r0 + r1) / 2.0
            rhw = max(1.0, (r1 - r0 + 1) / 2.0)

            # Soft contact shadow ellipse at 2x resolution
            pad = 3.0 if (r1 - r0) >= 6 else 2.0
            rx = (rhw + pad) * D
            ry = float(np.clip(round(rhw * 0.35), 2, 4)) * D
            rcx_d, rby_d = (rcx + 0.5) * D, (rby + 0.5) * D
            py0, py1 = max(0, int(rby_d - ry)), min(H, int(rby_d + ry + 1))
            px0, px1 = max(0, int(rcx_d - rx)), min(W, int(rcx_d + rx + 1))
            if py1 > py0 and px1 > px0:
                Y = np.arange(py0, py1, dtype=np.float32)[:, None] + 0.5
                X = np.arange(px0, px1, dtype=np.float32)[None, :] + 0.5
                d = ((X - rcx_d) / max(rx, 1.0)) ** 2 + ((Y - rby_d) / max(ry, 1.0)) ** 2
                m = (d <= 1.0) & floor_ok[py0:py1, px0:px1]
                if np.any(m):
                    fall = np.clip(1.0 - d, 0.0, 1.0)
                    drop = 0.08 + 0.17 * fall
                    sub_t = t[py0:py1, px0:px1]
                    sub_t[m] = np.clip(sub_t[m] - drop[m], 0.06, 1.0)

            # Soil collar on lawn
            if is_lawn:
                for c_x, c_b in run:
                    for dx_, dy_ in ((-1, 0), (1, 0), (0, 1)):
                        wx_, wy_ = x + c_x + dx_, y + c_b + dy_
                        if ep_foot._h(wx_, wy_, seed + 2) >= 0.55:
                            continue
                        for sy_ in range(D):
                            for sx_ in range(D):
                                px_, py_ = wx_ * D + sx_, wy_ * D + sy_
                                if 0 <= px_ < W and 0 <= py_ < H and floor_ok[py_, px_] and rid[py_, px_] == G:
                                    rid[py_, px_] = DIRT
                                    t[py_, px_] = 0.38 if ep_foot._h(px_, py_, seed + 4) < 0.5 else 0.48

            # Half-sunk plinth stones under bell frame posts
            if o.get("plinth"):
                sx0p, sx1p = (x + r0 - 1) * D, (x + r1 + 2) * D
                sy0p, sy1p = (rby - 1) * D, (rby + 2) * D
                for py_ in range(max(0, sy0p), min(H, sy1p)):
                    for px_ in range(max(0, sx0p), min(W, sx1p)):
                        if not floor_ok[py_, px_]:
                            continue
                        if py_ == sy1p - 1 and (px_ == sx0p or px_ == sx1p - 1):
                            continue
                        rid[py_, px_] = S
                        t[py_, px_] = 0.80 if py_ < sy0p + D else (0.36 if (py_ >= sy1p - 1 or px_ >= sx1p - 1) else 0.58)

        # Tall tree crown soft occlusion shadow
        crown = int(o.get("crown", 0))
        if crown > (x1 - x0 + 1) * 2:
            crx = float(max(4, int(crown * 0.42))) * D
            cry = float(np.clip(int(crown * 0.14), 3, 7)) * D
            cx_d, by_d = (cx + 0.5) * D, (by + 0.5) * D
            py0, py1 = max(0, int(by_d - cry)), min(H, int(by_d + cry + 1))
            px0, px1 = max(0, int(cx_d - crx)), min(W, int(cx_d + crx + 1))
            if py1 > py0 and px1 > px0:
                Y = np.arange(py0, py1, dtype=np.float32)[:, None] + 0.5
                X = np.arange(px0, px1, dtype=np.float32)[None, :] + 0.5
                d = ((X - cx_d) / crx) ** 2 + ((Y - by_d) / cry) ** 2
                m = (d <= 1.0) & floor_ok[py0:py1, px0:px1]
                if np.any(m):
                    fall = np.clip(1.0 - d, 0.0, 1.0)
                    sub_t = t[py0:py1, px0:px1]
                    sub_t[m] = np.clip(sub_t[m] - 0.14 * fall[m], 0.08, 1.0)


# -------------------------------------------------------------------------------------- exit framing (2x)
def paint_exits_b(
    rid: np.ndarray,
    t: np.ndarray,
    grid: list[list[str]],
    ts: int,
    exits: list[dict[str, Any]],
    *,
    D: int = 2,
    lip_t: float = 0.62,
    mid_t: float = 0.36,
    dk_t: float = 0.14,
) -> None:
    """Crisp bevelled 2x exit sills & stone jambs matching base.py paint_exits."""
    from tools.epic.themes.kit import OPEN_TYPES, WALKABLE_TYPES

    H, W = rid.shape
    H1, W1 = H // D, W // D
    jamb_t = WALKABLE_TYPES | {"wall"}

    def set_world(wx_: int, wy_: int, tv: float, allowed: set[str]) -> None:
        if 0 <= wx_ < W1 and 0 <= wy_ < H1 and grid[wy_ // ts][wx_ // ts] in allowed:
            y0, x0 = wy_ * D, wx_ * D
            rid[y0:y0 + D, x0:x0 + D] = S
            t[y0:y0 + D, x0:x0 + D] = tv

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
        if grid[cy // ts][cx // ts] in OPEN_TYPES:
            continue
        if rw >= rh:
            top_exit = cy < (H1 // 2)
            sill_y = (ry + rh - 3) if top_exit else (ry + 1)
            for sx in range(rx, rx + rw):
                set_world(sx, sill_y, dk_t, WALKABLE_TYPES)
                set_world(sx, sill_y + 1, mid_t if (sx % 6 != 0) else dk_t, WALKABLE_TYPES)
                sh_y = sill_y + (2 if top_exit else -1)
                if 0 <= sx < W1 and 0 <= sh_y < H1 and grid[sh_y // ts][sx // ts] in WALKABLE_TYPES:
                    t[sh_y * D:(sh_y + 1) * D, sx * D:(sx + 1) * D] = np.clip(
                        t[sh_y * D:(sh_y + 1) * D, sx * D:(sx + 1) * D] - 0.14, 0.06, 1.0
                    )
            jamb_h = min(rh, 12)
            jy0 = (ry + rh - jamb_h) if top_exit else ry
            for jx0 in (rx - 4, rx + rw):
                for dy in range(jamb_h):
                    for dx in range(4):
                        tv = 0.04 if (dx in (0, 3) and dy == jamb_h - 1) else (
                            lip_t if dy == 0 else (dk_t if (dy >= jamb_h - 2 or dx == 3) else mid_t)
                        )
                        set_world(jx0 + dx, jy0 + dy, tv, jamb_t)
        else:
            left_exit = cx < (W1 // 2)
            sill_x = (rx + rw - 3) if left_exit else (rx + 1)
            for sy in range(ry, ry + rh):
                set_world(sill_x, sy, dk_t, WALKABLE_TYPES)
                set_world(sill_x + 1, sy, mid_t if (sy % 6 != 0) else dk_t, WALKABLE_TYPES)
                sh_x = sill_x + (2 if left_exit else -1)
                if 0 <= sh_x < W1 and 0 <= sy < H1 and grid[sy // ts][sh_x // ts] in WALKABLE_TYPES:
                    t[sy * D:(sy + 1) * D, sh_x * D:(sh_x + 1) * D] = np.clip(
                        t[sy * D:(sy + 1) * D, sh_x * D:(sh_x + 1) * D] - 0.14, 0.06, 1.0
                    )
            jamb_w = min(rw, 12)
            jx0 = (rx + rw - jamb_w) if left_exit else rx
            for jy0 in (ry - 4, ry + rh):
                for dy in range(4):
                    for dx in range(jamb_w):
                        tv = lip_t if dy == 0 else (dk_t if dy == 3 else mid_t)
                        set_world(jx0 + dx, jy0 + dy, tv, jamb_t)
