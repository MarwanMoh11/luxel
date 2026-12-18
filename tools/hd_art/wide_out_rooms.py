"""Native 2x (D=2) WIDE LOOK (Candidate C, ext=True) painters for Bell Isle's 4 outdoor sub-rooms:
  - cliff_foundry (1216x832) + midnight_foundry
  - manor_gardens (1536x1024) + evening_shed_gate + midnight_gardens
  - belfry_forecourt (1152x608) + midnight_forecourt
  - bell_yard (1536x1024) + evening_pond + midnight_town

Every tile edge, wall, door, water basin, pit, rail, stair and state-layer alpha mask lines up
pixel-for-pixel with today's 1x ground doubled.
"""
from __future__ import annotations

import math
from typing import Any

import numpy as np
from scipy import ndimage as ndi

from tools.epic.themes.kit import expand_neighbor_mask, expand_tile_mask

from wide_out_pal import CLOTH, DIRT, G, GLOW, ICE, INL, LEAF, S
from wide_out_tex import (
    apply_grass_lip,
    apply_object_footings,
    apply_wall_ao,
    fbm,
    hash2,
    paint_brick_grid,
    paint_dirt,
    paint_exits_b,
    paint_grass,
    paint_gravel,
    paint_moss_in_joints,
    paint_slabs,
    paint_starry_void,
    paint_tile_masonry_walls,
    paint_water,
    upsample_mask_exact,
    vnoise,
)

D = 2
F32 = np.float32
TAU = math.tau


def _room_grid_ctx(grid: list[list[str]], ts: int) -> dict[str, Any]:
    """Build exact 2x tile masks and continuous world coordinates (wx, wy)."""
    norm = [["ground" if ch in ("bramble", "cracked") else ch for ch in row] for row in grid]
    h_t, w_t = len(norm), len(norm[0]) if norm else 0
    H1, W1 = h_t * ts, w_t * ts
    H2, W2 = H1 * D, W1 * D
    py, px = np.mgrid[0:H2, 0:W2].astype(F32)
    wx = (px + 0.5) / D
    wy = (py + 0.5) / D
    lx_w = wx % float(ts)
    ly_w = wy % float(ts)
    tx = np.floor(wx / ts).astype(np.int32)
    ty = np.floor(wy / ts).astype(np.int32)

    def m2(types: set[str]) -> np.ndarray:
        return upsample_mask_exact(expand_tile_mask(norm, types, ts), D)

    def n2(dr: int, dc: int, types: set[str]) -> np.ndarray:
        return upsample_mask_exact(expand_neighbor_mask(norm, dr, dc, types, ts), D)

    m_ground = m2({"ground"})
    m_path = m2({"path"})
    m_wall = m2({"wall"})
    m_water = m2({"water", "tide"})
    m_pit = m2({"pit"})
    m_void = m2({"void"})
    m_bridge = m2({"bridge"})
    m_walk = m_ground | m_path | m_bridge

    return {
        "grid": norm,
        "h_t": h_t, "w_t": w_t, "ts": ts,
        "H1": H1, "W1": W1, "H2": H2, "W2": W2,
        "wx": wx, "wy": wy, "lx_w": lx_w, "ly_w": ly_w, "tx": tx, "ty": ty,
        "m_ground": m_ground, "m_path": m_path, "m_wall": m_wall,
        "m_water": m_water, "m_pit": m_pit, "m_void": m_void,
        "m_bridge": m_bridge, "m_walk": m_walk,
        "n_up_wall": n2(-1, 0, {"wall"}), "n_dn_wall": n2(1, 0, {"wall"}),
        "n_lt_wall": n2(0, -1, {"wall"}), "n_rt_wall": n2(0, 1, {"wall"}),
        "n_up_abyss": n2(-1, 0, {"void", "pit"}), "n_dn_abyss": n2(1, 0, {"void", "pit"}),
        "n_lt_abyss": n2(0, -1, {"void", "pit"}), "n_rt_abyss": n2(0, 1, {"void", "pit"}),
        "n_up_bridge": n2(-1, 0, {"bridge"}), "n_dn_bridge": n2(1, 0, {"bridge"}),
        "n_lt_bridge": n2(0, -1, {"bridge"}), "n_rt_bridge": n2(0, 1, {"bridge"}),
        "n_up_land": n2(-1, 0, {"ground", "path", "wall"}), "n_dn_land": n2(1, 0, {"ground", "path", "wall"}),
        "n_lt_land": n2(0, -1, {"ground", "path", "wall"}), "n_rt_land": n2(0, 1, {"ground", "path", "wall"}),
    }


def _paint_abyss_rims_2x(rid: np.ndarray, t: np.ndarray, ctx: dict[str, Any]) -> None:
    walk = ctx["m_ground"] | ctx["m_path"]
    lx_w, ly_w, ts = ctx["lx_w"], ctx["ly_w"], float(ctx["ts"])
    wx, wy = ctx["wx"], ctx["wy"]
    on_s = walk & ctx["n_dn_abyss"] & (ly_w >= ts - 1.0)
    on_w = walk & ctx["n_lt_abyss"] & (lx_w < 1.0)
    on_n = walk & ctx["n_up_abyss"] & (ly_w < 1.0)
    on_e = walk & ctx["n_rt_abyss"] & (lx_w >= ts - 1.0)
    for m, coord, period in ((on_s, wx, 8.0), (on_w, wy, 8.0), (on_n, wx + 2.0, 4.0), (on_e, wy + 2.0, 4.0)):
        if np.any(m):
            rid[m] = S
            t[m] = np.where((coord[m] % period) < 1.0, 0.56, 0.78)


def _items(meta: dict[str, Any], kind: str) -> list[dict[str, Any]]:
    return [i for i in meta.get("interactables", []) if str(i.get("kind", "")) == kind]


# ====================================================================================== 1. CLIFF FOUNDRY (1216x832)
def paint_cliff_foundry(
    grid: list[list[str]],
    ts: int,
    meta: dict[str, Any],
    *,
    is_layer: bool = False,
) -> tuple[np.ndarray, np.ndarray, dict[str, np.ndarray]]:
    ctx = _room_grid_ctx(grid, ts)
    H2, W2 = ctx["H2"], ctx["W2"]
    wx, wy = ctx["wx"], ctx["wy"]
    rid = np.zeros((H2, W2), np.int16)
    t = np.zeros((H2, W2), F32)

    # 1. Void sky
    paint_starry_void(rid, t, ctx["m_void"] | ctx["m_pit"], wx, wy, D=D, seed=1717)

    # Calm zone: Curfew Keeper's Foundry yard [48, 104, 512, 96] eroded 24 world px (matches calm_floor.py)
    walk = ctx["m_ground"] | ctx["m_path"]
    calm = walk & (wx >= 72.0) & (wx < 536.0) & (wy >= 128.0) & (wy < 176.0)

    # 2. Yard & Landing flagstones (dark calm rounded slabs in S ramp, subtle plum stones)
    yard = walk & (wy < 208.0) & (wy >= 48.0)
    landing = yard & (wy < 128.0) & (wx >= 192.0) & (wx < 432.0)
    paint_brick_grid(
        rid, t, yard & ~landing, wx, wy, bw=24.0, bh=16.0, seed=1720.0, row_jitter=0.0, D=D,
        ramp=S, base_t=0.40, mortar_t=0.18, corner_t=0.12, bevel_up=0.12, bevel_dn=0.08,
        var_amp=0.10, rc=1.6, j=0.45, calm_mask=calm,
    )
    paint_brick_grid(
        rid, t, landing, wx, wy, bw=16.0, bh=16.0, seed=1722.0, row_jitter=0.0, D=D,
        ramp=S, base_t=0.43, mortar_t=0.20, corner_t=0.13, bevel_up=0.13, bevel_dn=0.08,
        var_amp=0.10, rc=1.5, j=0.45, calm_mask=calm,
    )
    # Subtle plum stone tint on a few yard/landing flags (signature foundry warmth)
    flag_h = hash2(np.floor(wx / 24.0), np.floor(wy / 16.0), 1725.0)
    plum_flag = yard & (flag_h < 0.14) & (t > 0.26)
    rid[plum_flag] = DIRT; t[plum_flag] = np.clip(t[plum_flag] + 0.10, 0.34, 0.62)

    # 3. Stair from Glasshouse cliff (wy < 48)
    stair = walk & (wy < 48.0)
    if np.any(stair):
        sy = wy % 6.0
        st = np.where(sy < 0.85, 0.82, np.where(sy < 2.9, 0.60, np.where(sy < 4.8, 0.38, 0.18)))
        st = np.where(((wx % 32.0) < 0.9) | ((wx % 32.0) > 31.1), 0.18, st)
        rid[stair] = S; t[stair] = st[stair]

    # 4. Cart road along cliff (208 <= wy < 240): granite setts + kerb + gutter
    road = walk & (wy >= 208.0) & (wy < 240.0)
    paint_brick_grid(
        rid, t, road, wx, wy, bw=8.0, bh=6.0, seed=1728.0, row_jitter=0.0, D=D,
        ramp=DIRT, base_t=0.52, mortar_t=0.20, corner_t=0.14, bevel_up=0.14, bevel_dn=0.09,
        var_amp=0.12, rc=1.0, j=0.40, bev=0.75, cracks=False, chips=False,
    )
    # Cool stone setts mixed with warm granite setts
    sett_c = road & (hash2(np.floor(wx / 8.0), np.floor((wy - 208.0) / 6.0), 1729.0) < 0.38) & (t > 0.28)
    rid[sett_c] = S; t[sett_c] = np.clip(t[sett_c] - 0.04, 0.24, 0.72)
    # Kerb on yard side & drain gutter on parapet side
    rid[road & (wy < 209.2)] = S; t[road & (wy < 209.2)] = 0.64
    rid[road & (wy >= 209.2) & (wy < 210.2)] = S; t[road & (wy >= 209.2) & (wy < 210.2)] = 0.38
    rid[road & (wy >= 210.2) & (wy < 211.0)] = S; t[road & (wy >= 210.2) & (wy < 211.0)] = 0.18
    gutter = road & (wy >= 237.0)
    rid[gutter] = S; t[gutter] = np.where((wy[gutter] < 238.2) & ((wx[gutter] % 12.0) < 2.0), 0.38, 0.16)

    # 5. Firebrick threshold passage (384..432, 240..272)
    passage = walk & (wx >= 384.0) & (wx < 432.0) & (wy >= 240.0) & (wy < 272.0)
    paint_brick_grid(
        rid, t, passage, wx, wy, bw=8.0, bh=4.0, seed=1730.0, row_jitter=0.0, D=D,
        ramp=DIRT, base_t=0.72, mortar_t=0.20, corner_t=0.14, bevel_up=0.10, bevel_dn=0.08,
        var_amp=0.12, rc=0.8, j=0.38, bev=0.65, cracks=False, chips=False,
    )

    # 6. Casting hall (wy >= 272): calm packed moulding sand inside an 8 world px firebrick border
    hall = walk & (wy >= 272.0)
    hx0, hx1, hy0, hy1 = 128.0, 480.0, 272.0, 384.0
    border = hall & ((wx < hx0 + 8.0) | (wx >= hx1 - 8.0) | (wy >= hy1 - 8.0))
    sand_m = hall & ~border
    # Round 2 (ROOMS): today's casting sand is calm flat plum with sparse one-world-px dark specks; round 1's dirt
    # patches and pebbles read blotchy and grainy on this fight floor.
    rid[sand_m] = DIRT
    t[sand_m] = 0.56
    sp_w = sand_m & (hash2(np.floor(wx), np.floor(wy), 1734.0) < 0.030)
    t[sp_w] = 0.40
    H2s, W2s = t.shape
    pys, pxs = np.mgrid[0:H2s, 0:W2s]
    sp_f = sand_m & ~sp_w & (hash2(pxs.astype(F32), pys.astype(F32), 1735.0) < 0.012)
    t[sp_f] = np.where(hash2(pxs[sp_f].astype(F32), pys[sp_f].astype(F32), 1736.0) < 0.5, 0.44, 0.62)
    paint_brick_grid(
        rid, t, border, wx, wy, bw=8.0, bh=4.0, seed=1736.0, row_jitter=0.0, D=D,
        ramp=DIRT, base_t=0.72, mortar_t=0.20, corner_t=0.14, bevel_up=0.10, bevel_dn=0.08,
        var_amp=0.12, rc=0.8, j=0.38, bev=0.65, cracks=False, chips=False,
    )
    inner_edge = sand_m & ((wx < hx0 + 9.0) | (wx >= hx1 - 9.0) | (wy >= hy1 - 9.0))
    rid[inner_edge] = S; t[inner_edge] = 0.36

    # Soot fan under furnace firebox
    for f in _items(meta, "cf_furnace"):
        fx, fy = float(f["pos"][0]), float(f["pos"][1])
        base_y = fy + 12.0
        d = np.abs(wx - fx) * 0.6 + np.abs(wy - base_y) * 1.4
        ash = hall & (wy >= base_y) & (d < 20.0)
        sn = vnoise(wx, wy, 3.0, 1740.0)
        rid[ash & (sn < 0.65 - d * 0.02)] = S
        t[ash & (sn < 0.65 - d * 0.02)] = np.clip(0.36 - np.clip(1.0 - d[ash & (sn < 0.65 - d * 0.02)] / 12.0, 0.0, 1.0) * 0.18, 0.14, 0.38)

    # 7. Casting pit (cope) natively at 2x
    for c in _items(meta, "cf_clay"):
        if str(c.get("props", {}).get("look", "")) != "cope":
            continue
        cx, cy = float(c["pos"][0]), float(c["pos"][1])
        r = np.hypot(wx - cx, wy - cy)
        ok_p = walk & (wy >= 272.0)
        rim = ok_p & (r >= 18.0) & (r < 22.0)
        lit = (wx - cx) + (wy - cy) < -6.0
        rid[rim] = S
        rt = np.where(r >= 21.0, 0.18, np.where((r < 19.0) & ~lit, 0.36, np.where(lit, 0.80, 0.58)))
        t[rim] = rt[rim]
        pit = ok_p & (r < 18.0)
        rid[pit] = S
        t[pit] = np.where((r[pit] >= 15.0) & ((wy[pit] - cy) < 0.0), 0.34, 0.14)
        # Bronze splashes from old pours
        for i in range(9):
            a = float(hash2(float(i), 1.0, 1748.0)) * TAU
            rr = 19.5 + float(hash2(float(i), 2.0, 1754.0)) * 6.0
            px_s, py_s = cx + math.cos(a) * rr, cy + math.sin(a) * rr
            if py_s < 274.0:
                continue
            sp_m = ok_p & (np.hypot((wx - px_s) * 0.7, wy - py_s) < 1.1)
            rid[sp_m] = GLOW; t[sp_m] = 0.82 if i % 3 == 0 else 0.62
        # Iron cradle saddle across pit centre
        sad = ok_p & (wx >= cx - 9.0) & (wx < cx + 9.0) & (wy >= cy + 3.0) & (wy < cy + 8.0)
        rid[sad] = S
        t[sad] = np.where(wy[sad] < cy + 4.0, 0.62, np.where(wy[sad] >= cy + 7.0, 0.06, 0.38))
        for sx in (cx - 6.0, cx + 5.0):
            slot = ok_p & (wx >= sx) & (wx < sx + 2.0) & (wy >= cy + 4.0) & (wy < cy + 7.0)
            rid[slot] = S; t[slot] = 0.16

    # 8. Cart rails, sleepers, turntables & buffer stops natively at 2x
    for cart in _items(meta, "cf_bell_cart"):
        pts = [(float(p[0]), float(p[1])) for p in cart.get("props", {}).get("rail", [])]
        if len(pts) < 2:
            continue
        rail_t = np.where(wy >= 272.0, 0.62, 0.80)
        for a, b in zip(pts[:-1], pts[1:]):
            if abs(a[1] - b[1]) < 0.5:
                x0, x1 = min(a[0], b[0]) - 7.0, max(a[0], b[0]) + 8.0
                y = a[1]
                seg = walk & (wx >= x0) & (wx < x1)
                sl = seg & (((wx - x0) % 6.0) < 2.0) & (wy >= y + 1.0) & (wy <= y + 7.5)
                rid[sl] = S; t[sl] = 0.16
                for oy in (y + 2.0, y + 6.0):
                    r_top = seg & (wy >= oy) & (wy < oy + 1.0)
                    r_sh = seg & (wy >= oy + 1.0) & (wy < oy + 1.8)
                    rid[r_top] = S; t[r_top] = rail_t[r_top]
                    rid[r_sh] = S; t[r_sh] = 0.05
            else:
                y0, y1 = min(a[1], b[1]) - 7.0, max(a[1], b[1]) + 8.0
                x = a[0]
                seg = walk & (wy >= y0) & (wy < y1)
                sl = seg & (((wy - y0) % 6.0) < 2.0) & (wx >= x - 6.0) & (wx <= x + 5.5)
                rid[sl] = S; t[sl] = 0.16
                for ox in (x - 4.0, x + 3.0):
                    r_top = seg & (wx >= ox) & (wx < ox + 1.0)
                    r_sh = seg & (wx >= ox + 1.0) & (wx < ox + 1.8)
                    rid[r_top] = S; t[r_top] = rail_t[r_top]
                    rid[r_sh] = S; t[r_sh] = 0.05
        # Turntables at turns
        for a, p, b in zip(pts[:-2], pts[1:-1], pts[2:]):
            if (abs(a[0] - p[0]) < 0.5) == (abs(p[0] - b[0]) < 0.5):
                continue
            r = np.hypot(wx - p[0], wy - (p[1] + 4.0))
            tt_m = walk & (r < 11.5)
            rid[tt_m] = S
            t[tt_m] = np.where(r[tt_m] >= 10.5, 0.18, np.where(r[tt_m] >= 9.4, 0.62, np.where(r[tt_m] < 2.0, 0.18, 0.38)))
            cross = walk & (r < 9.4) & (
                (np.abs(wy - (p[1] + 2.5)) < 0.55) | (np.abs(wy - (p[1] + 6.5)) < 0.55)
                | (np.abs(wx - (p[0] - 3.5)) < 0.55) | (np.abs(wx - (p[0] + 3.5)) < 0.55)
            )
            rid[cross] = S; t[cross] = 0.80
        # Buffer stops
        home = cart.get("props", {}).get("home")
        for e, nxt in ((pts[0], pts[1]), (pts[-1], pts[-2])):
            if home is not None and abs(float(home[0]) - e[0]) < 0.5 and abs(float(home[1]) - e[1]) < 0.5:
                continue
            dx = float(np.sign(e[0] - nxt[0]))
            dy = float(np.sign(e[1] - nxt[1]))
            bx, by = e[0] + dx * 10.0, e[1] + 4.0 + dy * 10.0
            hw_b, hh_b = (1.5, 6.5) if dx != 0 else (6.5, 1.5)
            blk = walk & (np.abs(wx - bx) <= hw_b) & (np.abs(wy - by) <= hh_b)
            hi = blk & ((wx < bx - hw_b + 1.0) | (wy < by - hh_b + 1.0))
            rid[blk] = GLOW; t[blk] = np.where(hi[blk], 0.44, 0.24)

    # 9. Abyss rims, masonry walls, AO, exits & object footings
    _paint_abyss_rims_2x(rid, t, ctx)
    paint_tile_masonry_walls(
        rid, t, ctx["m_wall"],
        ctx["n_up_wall"], ctx["n_dn_wall"], ctx["n_lt_wall"], ctx["n_rt_wall"],
        wx, wy, ctx["lx_w"], ctx["ly_w"], ts, D=D,
        cap_base=0.20, face_base=0.28, lip_ramp=DIRT, lip_t=0.72, seed=1717,
    )
    _foundry_wall_relief(rid, t, ctx)
    apply_wall_ao(rid, t, walk, ctx["m_wall"], D=D, depth_world=4.0, strength=0.20)
    paint_exits_b(rid, t, ctx["grid"], ts, meta.get("exits", []), D=D, lip_t=0.58, mid_t=0.34, dk_t=0.14)
    if not is_layer:
        apply_object_footings(rid, t, ctx["grid"], ts, meta, D=D, floor_ok=walk)

    masks = {"open": ctx["m_void"] | ctx["m_pit"], "wall": ctx["m_wall"], "walk": walk, "water": ctx["m_water"]}
    return rid, t, masks


def _foundry_wall_relief(rid: np.ndarray, t: np.ndarray, ctx: dict[str, Any]) -> None:
    """Round 2 (ROOMS): give the Foundry's dark wall caps today's relief at 2x density.

    Today's 1x cap (themes/base.py masonry, cap void/night/dusk) has void seams, void pits in the blocks and broad
    dusk clouds dithered over several blocks; round 1's twin cap was even night blocks (read flatter). Same shapes
    here, drawn on the 2x grid: seams to void, broad clouds lifted one in-between shade with a checker-dithered edge
    of 2x pixels, a few darker hollows, and 1-art-px pits (some a full world px). Only cap block bodies change: the
    lips, rims, south face and foot line keep round 1's values, so every edge stays where it was.
    """
    ts = float(ctx["ts"])
    wx, wy, ly_w = ctx["wx"], ctx["wy"], ctx["ly_w"]
    wall = ctx["m_wall"]
    face = wall & ~ctx["n_dn_wall"] & (ly_w >= ts - 6.0)
    top_lip = wall & ~ctx["n_up_wall"] & (ly_w < 1.0)
    cap = wall & ~face & ~top_lip & (rid == S)
    if not np.any(cap):
        return
    seam = cap & (t <= 0.07)
    body = cap & (t > 0.07) & (t <= 0.34)
    t[seam] = 0.0
    H2, W2 = t.shape
    py, px = np.mgrid[0:H2, 0:W2]
    checker = ((px + py) & 1) == 0
    # Block bodies flat night, as today (round 1's per-block lift read as grain, not relief); a rare block a half
    # shade deeper.
    t[body] = 0.20
    blk = hash2(np.floor(wx / 8.0), np.floor(wy / 8.0), 1793.0)
    t[body & (blk < 0.08)] = 0.12
    # Broad dusk clouds: today's checker of dusk over night, drawn as a checker of single art px with a crisp edge.
    n = fbm(wx, wy, 26.0, 1791.0, octaves=3)
    cloud = body & (n > 0.56)
    t[cloud & checker] = 0.40
    # Chunky void pits, one world px (2x2 art px) or a world px pair, a few per block; a sparse 1-art-px chip.
    cx, cy = np.floor(wx), np.floor(wy)
    pit_world = body & (hash2(cx, cy, 1799.0) < 0.022)
    pit_pair = body & (hash2(cx - 1.0, cy, 1799.0) < 0.022) & (hash2(cx, cy, 1801.0) < 0.45)
    pit_fine = body & (hash2(px.astype(F32), py.astype(F32), 1797.0) < 0.006)
    t[pit_world | pit_pair | pit_fine] = 0.0


def paint_manor_gardens(
    grid: list[list[str]],
    ts: int,
    meta: dict[str, Any],
    *,
    is_layer: bool = False,
) -> tuple[np.ndarray, np.ndarray, dict[str, np.ndarray]]:
    ctx = _room_grid_ctx(grid, ts)
    H2, W2 = ctx["H2"], ctx["W2"]
    wx, wy, lx_w, ly_w, tx, ty = ctx["wx"], ctx["wy"], ctx["lx_w"], ctx["ly_w"], ctx["tx"], ctx["ty"]
    rid = np.zeros((H2, W2), np.int16)
    t = np.zeros((H2, W2), F32)

    FACADE_Y = 96.0
    FOUNTAIN = (384.0, 272.0)

    # 1. Void sky
    paint_starry_void(rid, t, ctx["m_void"] | ctx["m_pit"], wx, wy, D=D, seed=2311)

    walk = ctx["m_ground"] | ctx["m_path"]
    plaza = walk & (tx >= 18) & (tx <= 29) & (ty >= 12) & (ty <= 19)
    court_m = walk & (ty >= 5) & (ty <= 10) & (tx >= 18) & (tx <= 29)
    rose = walk & (tx >= 27) & (tx <= 42) & (ty >= 21) & (ty <= 27)
    rose_in = rose & (tx >= 28) & (tx <= 41) & (ty >= 22) & (ty <= 26)
    parterre = walk & (tx >= 3) & (tx <= 15) & (ty >= 7) & (ty <= 10)
    yew_lawn = walk & (tx >= 3) & (tx <= 20) & (ty >= 19) & (ty <= 27) & ~plaza
    lawn_in = (parterre & (tx >= 4) & (tx <= 14) & (ty >= 8) & (ty <= 9)) | (
        yew_lawn & (tx >= 4) & (tx <= 19) & (ty >= 20) & (ty <= 26)
    ) | rose_in
    verge = walk & (~plaza) & (~court_m) & (~rose) & (~lawn_in) & (
        (ctx["n_up_wall"] & (ly_w < 3.0))
        | (ctx["n_dn_wall"] & (ly_w > 12.5))
        | (ctx["n_lt_wall"] & (lx_w < 3.0))
        | (ctx["n_rt_wall"] & (lx_w > 12.5))
    )
    all_lawn = lawn_in | verge

    # 2. Calm 2x gravel walks across all walk tiles first
    paint_gravel(rid, t, walk, wx, wy, D=D, base_t=0.44, seed=2314)

    # 3. Mown night lawns (parterre, yew lawn, rose garden, hedge verges)
    near_lawn_edge = ndi.binary_dilation(~all_lawn, iterations=5 * D) & all_lawn
    paint_grass(
        rid, t, all_lawn, wx, wy, D=D,
        base_t=0.40, stripes=True, tuft_density=0.75, flower_density=0.30,
        allow_rose_flowers=False, edge_boost_mask=near_lawn_edge, seed=2318,
    )

    # 4. Concentric rounded stone flags round the fountain (plaza)
    fx, fy = FOUNTAIN
    dist = np.hypot(wx - fx, wy - fy)
    ang = np.arctan2(wy - fy, wx - fx)
    ring = np.floor(dist / 14.0).astype(np.int32)
    r_in = ring * 14.0
    r_out = (ring + 1) * 14.0
    nst = np.maximum(8.0, 8.0 + ring * 6.0)
    a01 = (ang / TAU + 0.5) % 1.0
    sidx = np.floor(a01 * nst)
    fa = a01 * nst - sidx
    arc = TAU * (r_in + r_out) * 0.5 / nst
    paint_slabs(
        rid, t, plaza,
        fa * arc, (1.0 - fa) * arc, dist - r_in, r_out - dist,
        hash2(sidx, ring.astype(F32), 2322.0), wx, wy, D=D,
        ramp=S, base_t=0.48, mortar_t=0.22, corner_t=0.14,
        bevel_up=0.14, bevel_dn=0.09, radial_ang=ang,
    )
    # Subtle plum stones in plaza
    p_plum = plaza & (hash2(sidx, ring.astype(F32), 2322.0) < 0.28) & (t > 0.28)
    rid[p_plum] = DIRT; t[p_plum] = np.clip(t[p_plum] + 0.08, 0.32, 0.64)
    paint_moss_in_joints(rid, t, plaza & (dist > 44.0), wx, wy, D=D, mortar_t=0.22, corner_t=0.14, threshold=0.66, chance=0.35)

    # 5. Manor front court (large 24x16 bevelled flagstones)
    paint_brick_grid(
        rid, t, court_m, wx, wy, bw=24.0, bh=16.0, seed=2324.0, row_jitter=0.0, D=D,
        ramp=DIRT, base_t=0.52, mortar_t=0.20, corner_t=0.13, bevel_up=0.13, bevel_dn=0.08,
        var_amp=0.12, rc=1.6,
    )

    # 6. Gate stone thresholds (m_path except servants' path & forecourt lane)
    serv_p = (wx >= 560.0) & (wx < 592.0) & (wy >= 96.0) & (wy < 208.0)
    fore_l = (wx >= 688.0) & (wx < 720.0) & (wy >= 0.0) & (wy < 240.0)
    gate_m = ctx["m_path"] & ~serv_p & ~fore_l
    paint_brick_grid(
        rid, t, gate_m, wx, wy, bw=8.0, bh=8.0, seed=2326.0, stagger=0.0, row_jitter=0.0, D=D,
        ramp=S, base_t=0.64, mortar_t=0.36, corner_t=0.26, bevel_up=0.14, bevel_dn=0.10,
        rc=1.0, cracks=False, chips=False,
    )

    # 7. Porch steps (352..416, 80..96) & cellar area steps (560..592, 48..112)
    porch = walk & (wx >= 352.0) & (wx < 416.0) & (wy >= 80.0) & (wy < 96.0)
    if np.any(porch):
        py_s = wy % 5.0
        rid[porch] = S
        t[porch] = np.where(py_s[porch] < 0.85, 0.82, np.where(py_s[porch] < 2.8, 0.60, 0.36))
    area = walk & (wx >= 560.0) & (wx < 592.0) & (wy >= 48.0) & (wy < 112.0)
    if np.any(area):
        ay_s = wy % 6.0
        rid[area] = S
        t[area] = np.where(wy[area] < 64.0, 0.18, np.where(ay_s[area] < 0.85, 0.58, np.where(ay_s[area] < 2.8, 0.38, 0.18)))

    # Grass lip shadow onto adjacent gravel/plaza
    apply_grass_lip(rid, t, all_lawn, walk & ~all_lawn, wx, D=D, lip_t=0.62, shadow_drop=0.14)

    # 8. Fountain basin (m_water + central plinth water painted as ONE continuous basin!)
    m_wat = ctx["m_water"]
    m_wall = ctx["m_wall"]
    plinth_m = m_wall & (np.abs(wx - fx) < 32.0) & (np.abs(wy - fy) < 32.0)
    if np.any(m_wat):
        dx = np.abs(wx - fx); dy = np.abs(wy - fy)
        octo = np.maximum(np.maximum(dx, dy), (dx + dy) * 0.72)
        wat_all = (m_wat | plinth_m) & (octo < 27.0)
        rim_m = m_wat & (octo >= 27.0)
        paint_water(rid, t, wat_all, wx, wy, D=D, mode="pond", shimmer_center=FOUNTAIN, seed=2332)
        lit = (wx - fx) + (wy - fy) < 0.0
        st = np.where(octo >= 31.0, np.where(octo < 31.8, 0.18, 0.42), np.where(octo >= 30.0, 0.38, np.where(lit, 0.82, 0.58)))
        st = np.where((octo >= 27.0) & (octo < 27.9) & ~lit, 0.18, st)
        rid[rim_m] = S; t[rim_m] = st[rim_m]

    # 9. Walls: Manor facade, brick garden wall, clipped yew hedges, fountain plinth, rose beds
    m_wall = ctx["m_wall"]
    if np.any(m_wall):
        norm = ctx["grid"]
        h_t, w_t = ctx["h_t"], ctx["w_t"]
        walk_t = {"ground", "path", "water"}
        edge_t = np.zeros((h_t, w_t), bool)
        face_t = np.zeros((h_t, w_t), bool)
        walk_up_t = np.zeros((h_t, w_t), bool)
        walk_lt_t = np.zeros((h_t, w_t), bool)
        bed_t = np.zeros((h_t, w_t), bool)
        for r in range(h_t):
            for c in range(w_t):
                if norm[r][c] != "wall":
                    continue
                for dr, dc in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    rr, cc = r + dr, c + dc
                    nb = norm[rr][cc] if (0 <= rr < h_t and 0 <= cc < w_t) else "void"
                    if nb == "void":
                        edge_t[r, c] = True
                if r + 1 < h_t and norm[r + 1][c] in walk_t:
                    face_t[r, c] = True
                if r > 0 and norm[r - 1][c] in walk_t:
                    walk_up_t[r, c] = True
                if c > 0 and norm[r][c - 1] in walk_t:
                    walk_lt_t[r, c] = True
                if 22 <= r < 27 and 28 <= c < 42:
                    bed_t[r, c] = True

        E = edge_t[ty, tx]
        F = face_t[ty, tx]
        WU = walk_up_t[ty, tx]
        WL = walk_lt_t[ty, tx]
        B = bed_t[ty, tx]
        facade_m = m_wall & (wy < FACADE_Y) & (wx < 688.0)
        gw_m = m_wall & ~facade_m & E
        plinth_m = m_wall & (np.abs(wx - fx) < 32.0) & (np.abs(wy - fy) < 32.0)
        bed_m = m_wall & B
        yew_m = m_wall & ~facade_m & ~gw_m & ~plinth_m & ~bed_m

        # 9a. Clipped yew hedges at 2x (lush leafy tuft clusters, lit N/W rim, deep pine vertical face)
        if np.any(yew_m):
            is_face = yew_m & F & (ly_w >= 5.0)
            is_top = yew_m & ~is_face
            # Top: organic 2x leafy cluster texture
            ln1 = vnoise(wx, wy, 4.5, 2341.0)
            ln2 = vnoise(wx, wy, 1.8, 2342.0)
            yt = 0.54 + (ln1 - 0.5) * 0.28 + (ln2 - 0.5) * 0.20
            seam = ((wx % 48.0) < 0.9) | ((wy % 48.0) < 0.9)
            yt = np.where(seam, 0.28, yt)
            rim = (WU & (ly_w < 1.8)) | (WL & (lx_w < 1.8))
            yt = np.where(rim, np.where((ly_w < 0.9) | (lx_w < 0.9), 0.90, 0.74), yt)
            rid[is_top] = G; t[is_top] = np.clip(yt[is_top], 0.22, 0.94)
            # South face: rich vertical pine foliage ribbing + crisp lit overhang + dark foot
            ft = 0.28 + (vnoise(wx, wy, 2.0, 2343.0) - 0.5) * 0.14 - np.where((wx % 5.0) < 0.8, 0.10, 0.0)
            ft = np.where(ly_w < 6.0, 0.84, np.where(ly_w >= 15.0, 0.12, ft))
            rid[is_face] = G; t[is_face] = np.clip(ft[is_face], 0.10, 0.90)
            rid[is_face & (ly_w >= 15.0)] = S; t[is_face & (ly_w >= 15.0)] = 0.16

        # 9b. Brick garden wall under bevelled stone coping
        if np.any(gw_m):
            coping = gw_m & (ly_w < 3.0)
            brick_m = gw_m & ~coping
            paint_brick_grid(
                rid, t, brick_m, wx, wy, bw=8.0, bh=4.0, seed=2345.0, row_jitter=0.0, D=D,
                ramp=DIRT, base_t=0.72, mortar_t=0.20, corner_t=0.14, bevel_up=0.10, bevel_dn=0.08,
                var_amp=0.14, rc=0.8, j=0.38, bev=0.65, cracks=False, chips=False,
            )
            rid[coping] = S
            t[coping] = np.where(ly_w[coping] < 1.0, 0.80, np.where(ly_w[coping] < 2.2, 0.60, 0.40))

        # 9c. Manor facade: 2x bevelled ashlar, cornice, tall windows, plinth, cellar rail
        if np.any(facade_m):
            paint_brick_grid(
                rid, t, facade_m, wx, wy, bw=16.0, bh=8.0, seed=2347.0, row_jitter=0.0, D=D,
                ramp=S, base_t=0.40, mortar_t=0.18, corner_t=0.12, bevel_up=0.10, bevel_dn=0.08,
                var_amp=0.10, rc=1.0, j=0.40, bev=0.75, cracks=False, chips=False,
            )
            # Cornice (32..38)
            corn = facade_m & (wy >= 32.0) & (wy < 38.0)
            rid[corn] = S; t[corn] = np.where(wy[corn] < 33.2, 0.82, np.where(wy[corn] < 35.5, 0.58, 0.18))
            # Tall dark windows every 32 world px (skip door recess & cellar area)
            w_mod = (wx - 8.0) % 32.0
            near_da = ((wx >= 336.0) & (wx < 432.0)) | ((wx >= 544.0) & (wx < 608.0))
            win = facade_m & ~near_da & (wy >= 44.0) & (wy < 80.0) & (w_mod >= 10.0) & (w_mod < 22.0)
            wframe = win & ((w_mod < 11.0) | (w_mod >= 21.0) | (wy < 45.0) | (wy >= 79.0))
            mull = win & ~wframe & ((np.abs(w_mod - 15.5) < 0.6) | (np.abs(wy - 61.5) < 0.6))
            glass_w = win & ~wframe & ~mull
            warm_pane = hash2(np.floor(wx / 32.0), np.floor(wy / 18.0), 2349.0) > 0.82
            rid[glass_w] = np.where(warm_pane[glass_w], DIRT, S)
            t[glass_w] = np.where(warm_pane[glass_w], 0.68, 0.16)
            rid[mull] = S; t[mull] = 0.36
            rid[wframe] = S; t[wframe] = 0.60
            sill = facade_m & ~near_da & (wy >= 80.0) & (wy < 82.0) & (w_mod >= 9.0) & (w_mod < 23.0)
            rid[sill] = S; t[sill] = 0.80
            # Stone plinth (88..96)
            pl = facade_m & (wy >= 88.0) & (wy < 96.0)
            rid[pl] = S; t[pl] = np.where(wy[pl] < 89.2, 0.80, np.where(wy[pl] >= 94.0, 0.16, 0.58))
            # Iron rail beside area steps
            rail = facade_m & (((np.abs(wx - 552.5) < 0.7) | (np.abs(wx - 599.5) < 0.7)) & (wy >= 40.0) & (wy < 96.0))
            rid[rail] = S; t[rail] = 0.12

        # 9d. Fountain central plinth stone foot (water already painted continuously in step 8!)
        if np.any(plinth_m):
            foot = plinth_m & (np.abs(wx - fx) < 10.0) & (wy >= fy + 8.0) & (wy < fy + 16.0)
            rid[foot] = S; t[foot] = np.where(wy[foot] < fy + 9.2, 0.80, 0.38)

        # 9e. Rose beds: lush 2x box foliage + rose/coral blooms inside crisp bevelled stone kerb
        if np.any(bed_m):
            def nb_b(dr: int, dc: int) -> np.ndarray:
                sh = np.zeros_like(bed_t)
                r0, r1 = max(0, -dr), h_t - max(0, dr)
                c0, c1 = max(0, -dc), w_t - max(0, dc)
                sh[r0:r1, c0:c1] = bed_t[r0 + dr:r1 + dr, c0 + dc:c1 + dc]
                return sh
            up_b, dn_b, lt_b, rt_b = nb_b(-1, 0)[ty, tx], nb_b(1, 0)[ty, tx], nb_b(0, -1)[ty, tx], nb_b(0, 1)[ty, tx]
            rk = vnoise(wx, wy, 2.5, 2351.0)
            rid[bed_m] = G; t[bed_m] = np.clip(0.36 + (rk[bed_m] - 0.5) * 0.26, 0.20, 0.72)
            # 2x rose blooms
            bl = hash2(np.floor(wx / 2.2), np.floor(wy / 2.2), 2355.0)
            rose_hi = bed_m & (bl > 0.82) & (ly_w < 10.0)
            rose_lo = bed_m & (bl > 0.72) & (bl <= 0.82) & (ly_w < 10.0)
            rid[rose_hi] = DIRT; t[rose_hi] = np.where(bl[rose_hi] > 0.94, 0.98, 0.86)
            rid[rose_lo] = DIRT; t[rose_lo] = 0.72
            # South face of bed & bevelled stone kerb
            bface = bed_m & (~dn_b) & (ly_w >= 10.0)
            rid[bface] = G; t[bface] = np.where(ly_w[bface] >= 14.2, 0.14, 0.26)
            kerb = bed_m & (((~up_b) & (ly_w < 1.2)) | ((~lt_b) & (lx_w < 1.2)) | ((~rt_b) & (lx_w >= 14.8)) | ((~dn_b) & (ly_w >= 14.8)))
            rid[kerb] = S
            t[kerb] = np.where((((~up_b) & (ly_w < 1.2)) | ((~lt_b) & (lx_w < 1.2)))[kerb], 0.80, 0.56)

    # 10. Hedge & wall AO shadow + object footings
    apply_wall_ao(rid, t, (walk | m_wat) & (wy >= FACADE_Y), m_wall, D=D, depth_world=3.2, strength=0.20)
    if not is_layer:
        apply_object_footings(rid, t, ctx["grid"], ts, meta, D=D, floor_ok=walk)

    masks = {"open": ctx["m_void"] | ctx["m_pit"], "wall": m_wall, "walk": walk, "water": m_wat}
    return rid, t, masks


# ====================================================================================== 3. BELFRY FORECOURT (1152x608)
def paint_belfry_forecourt(
    grid: list[list[str]],
    ts: int,
    meta: dict[str, Any],
    *,
    is_layer: bool = False,
) -> tuple[np.ndarray, np.ndarray, dict[str, np.ndarray]]:
    ctx = _room_grid_ctx(grid, ts)
    H2, W2 = ctx["H2"], ctx["W2"]
    wx, wy = ctx["wx"], ctx["wy"]
    rid = np.zeros((H2, W2), np.int16)
    t = np.zeros((H2, W2), F32)

    # Door & road row extents
    dx_w, dy_w = float(ctx["W1"] // 2), 48.0
    for it in meta.get("interactables", []):
        if str(it.get("kind", "")) in ("bf_belfry_door", "ow_twin_clapper_seal"):
            dx_w = float(it["pos"][0])
            break
    m_path = ctx["m_path"]
    full_rows = np.where(m_path.mean(axis=1) > 0.9)[0]
    r0_w = float(full_rows.min()) / D if full_rows.size else float(ctx["H1"])
    r1_w = float(full_rows.max() + 1) / D if full_rows.size else float(ctx["H1"])

    # 1. Void sky
    paint_starry_void(rid, t, ctx["m_void"] | ctx["m_pit"], wx, wy, D=D, seed=1919)

    # 2. Kept lawn beds & verges (m_ground) + clipped box hedge border round north beds
    m_ground = ctx["m_ground"]
    near_g = ndi.binary_dilation(~m_ground, iterations=6 * D) & m_ground
    paint_grass(
        rid, t, m_ground, wx, wy, D=D,
        base_t=0.50, tuft_density=0.80, flower_density=0.45,
        allow_rose_flowers=False, edge_boost_mask=near_g, seed=1921,
    )
    # Clipped box hedge round the square's twin lawn beds
    d_p = ndi.distance_transform_edt(~m_path).astype(F32) / D
    bed = m_ground & (wy < r0_w - 16.0)
    hedge = bed & (d_p < 4.5)
    if np.any(hedge):
        hn = vnoise(wx, wy, 2.2, 1926.0)
        ht = np.where(d_p < 1.5, 0.24, np.where(d_p < 3.0, 0.48 + (hn - 0.5) * 0.20, 0.72 + (hn - 0.5) * 0.16))
        rid[hedge] = G; t[hedge] = np.clip(ht[hedge], 0.18, 0.88)

    # 3. Paving (m_path): road, Belfry square, processional, north stair
    if np.any(m_path):
        dist_in = ndi.distance_transform_edt(m_path).astype(F32) / D
        wob = (fbm(wx, wy, 20.0, 2270.0, 2) - 0.5) * 5.0
        ed = dist_in + wob
        near_lawn = (ndi.distance_transform_edt(~m_ground).astype(F32) / D) < 4.0

        # 3a. Chime Town flagged road (12x8 half-bond rounded slabs, matching bell_yard!)
        paint_brick_grid(
            rid, t, m_path, wx, wy, bw=12.0, bh=8.0, seed=2272.0, row_jitter=0.0, D=D,
            ramp=S, base_t=0.64, mortar_t=0.40, corner_t=0.28, bevel_up=0.16, bevel_dn=0.11,
            var_amp=0.12, rc=1.4,
        )
        # Stone kerb where road meets lawn
        k_m = m_path & near_lawn
        rid[k_m & (ed < 3.2)] = S; t[k_m & (ed < 3.2)] = 0.60
        rid[k_m & (ed < 2.2)] = S; t[k_m & (ed < 2.2)] = 0.80
        rid[k_m & (ed < 1.2)] = S; t[k_m & (ed < 1.2)] = 0.18
        grass_enc = k_m & (ed < 0.4)
        if np.any(grass_enc):
            paint_grass(rid, t, grass_enc, wx, wy, D=D, base_t=0.50, tuft_density=0.0, flower_density=0.0, seed=1921)

        # 3b. Belfry square: dark dressed 16x16 bevelled flags
        sq = m_path & (wy < r0_w) & (wy >= dy_w)
        paint_brick_grid(
            rid, t, sq, wx, wy, bw=16.0, bh=16.0, seed=2280.0, stagger=0.0, row_jitter=0.0, D=D,
            ramp=S, base_t=0.38, mortar_t=0.12, corner_t=0.06, bevel_up=0.18, bevel_dn=0.12,
            var_amp=0.09, rc=1.4, cracks=True, chips=False,
        )
        # Hedge shadow line along square beds
        rid[sq & near_lawn & (dist_in < 1.2)] = S; t[sq & near_lawn & (dist_in < 1.2)] = 0.06

        # 3c. Processional: pale 16x12 half-bond slabs between two bronze lines
        pr = m_path & (np.abs(wx - dx_w) < 16.0) & (wy >= dy_w) & (wy < r0_w)
        paint_brick_grid(
            rid, t, pr, wx, wy, bw=16.0, bh=12.0, seed=2286.0, row_jitter=0.0, D=D,
            ramp=S, base_t=0.68, mortar_t=0.44, corner_t=0.32, bevel_up=0.16, bevel_dn=0.10,
            var_amp=0.14, rc=1.3,
        )
        bronze = pr & (np.abs(wx - dx_w) >= 14.0) & (np.abs(wx - dx_w) < 15.1)
        groove = pr & (np.abs(wx - dx_w) >= 15.1)
        rid[bronze] = GLOW; t[bronze] = 0.62
        rid[groove] = S; t[groove] = 0.16

        # 3d. Stair beyond the great door (wy < dy_w)
        st_m = m_path & (wy < dy_w)
        if np.any(st_m):
            ty_s = wy % 6.0
            depth_s = np.clip(wy / max(1.0, dy_w), 0.0, 1.0)
            tr_lit = np.where(depth_s > 0.5, 0.60, 0.40)
            tr = np.where(ty_s < 0.85, np.where(depth_s > 0.5, 0.80, 0.60), np.where(ty_s < 2.8, tr_lit, np.where(ty_s < 4.8, 0.36, 0.16)))
            tr = np.where(np.abs(wx - dx_w) > 15.0, 0.16, tr)
            rid[st_m] = S; t[st_m] = tr[st_m]

        paint_moss_in_joints(rid, t, m_path & ~pr & (wy >= r0_w), wx, wy, D=D, mortar_t=0.40, corner_t=0.28, threshold=0.66, chance=0.38)

    # Grass lip shadow onto paving
    apply_grass_lip(rid, t, m_ground & ~hedge, m_path, wx, D=D, lip_t=0.72, shadow_drop=0.15)

    # 4. Walls, gothic lancet windows, south balustrade, AO, exits & footings
    _paint_abyss_rims_2x(rid, t, ctx)
    m_wall = ctx["m_wall"]
    paint_tile_masonry_walls(
        rid, t, m_wall,
        ctx["n_up_wall"], ctx["n_dn_wall"], ctx["n_lt_wall"], ctx["n_rt_wall"],
        wx, wy, ctx["lx_w"], ctx["ly_w"], ts, D=D,
        cap_base=0.20, face_base=0.26, lip_t=0.58, seed=1919,
    )
    # 4 gothic lancet windows in tower base
    for ox in (-88.0, -56.0, 56.0, 88.0):
        lx_v = dx_w + ox
        y0, y1 = 10.0, 40.0
        win = m_wall & (np.abs(wx - lx_v) <= 3.5) & (wy >= y0) & (wy < y1)
        if not np.any(win):
            continue
        frame = win & ((np.abs(wx - lx_v) > 2.2) | (wy < y0 + 1.0) | ((wy < y0 + 2.2) & (np.abs(wx - lx_v) > 1.2)))
        glass = win & ~frame
        rid[frame] = S; t[frame] = 0.60
        rid[glass] = S; t[glass] = 0.04
        rid[win & (wy >= y1 - 1.2)] = S; t[win & (wy >= y1 - 1.2)] = 0.80
        glint = glass & (wy >= y0 + 2.5) & (wy < y0 + 4.0) & (wx >= lx_v - 1.5) & (wx < lx_v - 0.3)
        rid[glint] = S; t[glint] = 0.38
        mull = glass & (np.abs(wx - lx_v) < 0.5) & (wy > y0 + 4.0)
        rid[mull] = S; t[mull] = 0.18

    # South balustrade over the drop
    south = m_wall & (wy >= r1_w + 8.0)
    if np.any(south):
        top_w = float(wy[south].min())
        rail = south & (wy >= top_w) & (wy < top_w + 3.0)
        rid[rail] = S; t[rail] = np.where(wy[rail] < top_w + 1.1, 0.82, 0.60)
        bz = south & (wy >= top_w + 3.0) & (wy < top_w + 12.0)
        bal = bz & ((wx % 8.0) >= 2.0) & ((wx % 8.0) <= 4.8)
        rid[bz] = S; t[bz] = 0.16
        rid[bal] = S; t[bal] = np.where((wx[bal] % 8.0) < 3.0, 0.80, 0.58)
        rid[south & (wy >= top_w + 12.0) & (wy < top_w + 13.0)] = S; t[south & (wy >= top_w + 12.0) & (wy < top_w + 13.0)] = 0.60
        rid[south & (wy >= top_w + 13.0) & (wy < top_w + 14.0)] = S; t[south & (wy >= top_w + 13.0) & (wy < top_w + 14.0)] = 0.38

    walk = m_ground | m_path
    apply_wall_ao(rid, t, walk, m_wall, D=D, depth_world=4.0, strength=0.20)
    paint_exits_b(rid, t, ctx["grid"], ts, meta.get("exits", []), D=D, lip_t=0.60, mid_t=0.36, dk_t=0.14)
    if not is_layer:
        apply_object_footings(rid, t, ctx["grid"], ts, meta, D=D, floor_ok=walk)

    masks = {"open": ctx["m_void"] | ctx["m_pit"], "wall": m_wall, "walk": walk, "water": ctx["m_water"]}
    return rid, t, masks


# ====================================================================================== 4. BELL YARD / CHIME TOWN (1536x1024)
def _paint_town_pond(rid: np.ndarray, t: np.ndarray, m_water: np.ndarray, basin: np.ndarray,
                     wx: np.ndarray, wy: np.ndarray) -> None:
    """Round 2 (ROOMS): Chime Town's pond as today draws it, at 2x density.

    Today (bell_isle painter): bright blue water with crisp deep patches, sky/ice foam dithered in a checker, small
    ripple rings and a dotted light line inside the rim; no lily pads. Round 1's shared pond (paint_water) went deep
    navy with smooth depth bands and lost that read. Same features here on the 2x grid: one-art-px checker foam,
    one-art-px rings, crisp patch edges. Depth runs over the whole basin (bridges included), so the evening layer
    that lifts the bridges shows one seamless pond.
    """
    H2, W2 = t.shape
    py, px = np.mgrid[0:H2, 0:W2]
    checker = ((px + py) & 1) == 0
    depth = ndi.distance_transform_edt(basin).astype(F32) / D
    deep = fbm(wx * 0.7, wy * 1.5, 10.0, 1113.0, octaves=2) < 0.37
    foam = (fbm(wx * 0.8, wy * 1.4, 11.0, 1117.0, octaves=2) > 0.63) & ~deep
    wt = np.full(t.shape, 0.40, F32)
    wt[deep] = 0.20
    wt[foam & checker] = np.where(hash2(px[foam & checker].astype(F32), py[foam & checker].astype(F32), 1119.0) < 0.35, 0.80, 0.60)
    # Ripple rings: a few per pond, 2-3 world px radius, one art px wide
    cell_x, cell_y = 22.0, 16.0
    gx, gy = np.floor(wx / cell_x), np.floor(wy / cell_y)
    pick = hash2(gx, gy, 1121.0) < 0.40
    rcx = (gx + 0.2 + 0.6 * hash2(gx, gy, 1123.0)) * cell_x
    rcy = (gy + 0.2 + 0.6 * hash2(gx, gy, 1125.0)) * cell_y
    rr = 2.0 + 1.2 * hash2(gx, gy, 1127.0)
    dist = np.hypot((wx - rcx) * 0.8, (wy - rcy) * 1.1)
    ring = pick & (np.abs(dist - rr) < 0.30) & (depth > 2.5)
    wt[ring] = 0.80
    # Dotted light line inside the rim (one world px in), as today
    shore = (depth <= 1.0) & checker
    wt[shore] = 0.80
    wt[(depth > 1.0) & (depth <= 1.5)] = np.minimum(wt[(depth > 1.0) & (depth <= 1.5)], 0.40)
    rid[m_water] = ICE
    t[m_water] = wt[m_water]


def paint_bell_yard(
    grid: list[list[str]],
    ts: int,
    meta: dict[str, Any],
    *,
    is_layer: bool = False,
) -> tuple[np.ndarray, np.ndarray, dict[str, np.ndarray]]:
    ctx = _room_grid_ctx(grid, ts)
    H2, W2 = ctx["H2"], ctx["W2"]
    wx, wy, lx_w, ly_w = ctx["wx"], ctx["wy"], ctx["lx_w"], ctx["ly_w"]
    rid = np.zeros((H2, W2), np.int16)
    t = np.zeros((H2, W2), F32)

    m_ground = ctx["m_ground"]
    m_path = ctx["m_path"]
    m_wall = ctx["m_wall"]
    m_water = ctx["m_water"]
    m_bridge = ctx["m_bridge"]
    walk = m_ground | m_path | m_bridge

    # Calm zone: whole town interior eroded 8 world px from borders (matches calm_floor.py)
    calm = ndi.binary_erosion(walk, iterations=8 * D)

    # 1. Void sky
    paint_starry_void(rid, t, ctx["m_void"] | ctx["m_pit"], wx, wy, D=D, seed=1103)

    # 2. Kept town lawn (Candidate C 2x grass tufts, calmer in combat centers, lush along walls & kerbs)
    near_edge = ndi.binary_dilation(~m_ground, iterations=8 * D) & m_ground
    paint_grass(
        rid, t, m_ground, wx, wy, D=D,
        base_t=0.50, tuft_density=0.90, flower_density=0.45,
        allow_rose_flowers=False, calm_mask=calm, edge_boost_mask=near_edge, seed=1105,
    )

    # 3. Chime Town streets & plazas (m_path) — directional brick orientation!
    if np.any(m_path):
        dist_in = ndi.distance_transform_edt(m_path).astype(F32) / D
        wob = (fbm(wx, wy, 20.0, 1454.0, 2) - 0.5) * 5.0
        ed = dist_in + wob

        # Detect pure N-S narrow lanes vs E-W streets & wide plazas:
        # In bell_yard, narrow N-S lanes are ~32 world px wide (cols 14..15 west lane, cols 34..35 east spur)
        # Measure local horizontal run width of m_path:
        h_run = np.zeros((H2, W2), np.int32)
        c = np.zeros(H2, np.int32)
        for x in range(W2):
            c = np.where(m_path[:, x], c + 1, 0)
            h_run[:, x] = c
        c = np.zeros(H2, np.int32)
        for x in range(W2 - 1, -1, -1):
            c = np.where(m_path[:, x], np.maximum(c, h_run[:, x]), 0)
            h_run[:, x] = c
        north_lane = m_path & (h_run <= 38 * D) & (wy < 224.0)

        paint_brick_grid(
            rid, t, m_path, wx, wy, bw=12.0, bh=8.0, north=north_lane, seed=1456.0, row_jitter=0.0, D=D,
            ramp=S, base_t=0.64, mortar_t=0.42, corner_t=0.30, bevel_up=0.16, bevel_dn=0.11,
            var_amp=0.12, rc=1.4, calm_mask=calm,
        )
        # Crisp bevelled stone kerb along grass borders
        near_g = (ndi.distance_transform_edt(~m_ground).astype(F32) / D) < 4.5
        kerb = m_path & near_g
        rid[kerb & (ed < 3.2)] = S; t[kerb & (ed < 3.2)] = 0.60
        rid[kerb & (ed < 2.2)] = S; t[kerb & (ed < 2.2)] = 0.80
        rid[kerb & (ed < 1.2)] = S; t[kerb & (ed < 1.2)] = 0.18
        enc = kerb & (ed < 0.4)
        if np.any(enc):
            paint_grass(rid, t, enc, wx, wy, D=D, base_t=0.50, tuft_density=0.0, flower_density=0.0, seed=1105)
        paint_moss_in_joints(rid, t, m_path & near_g & (ed >= 3.2) & (ed < 10.0), wx, wy, D=D, mortar_t=0.42, corner_t=0.30, threshold=0.64, chance=0.42)

    # Grass lip shadow onto streets
    apply_grass_lip(rid, t, m_ground, m_path, wx, D=D, lip_t=0.72, shadow_drop=0.15)

    # 4. Town Pond Basin (calm deep water + dressed 2x bevelled stone rim)
    # Depth transform runs over (m_water | m_bridge) so the pond is ONE continuous basin under the bridges
    # -> ZERO seam when evening_pond removes the bridges!
    if np.any(m_water):
        basin = m_water | m_bridge
        _paint_town_pond(rid, t, m_water, basin, wx, wy)
        d_w = ndi.distance_transform_edt(~m_water).astype(F32) / D
        rim_m = (m_ground | m_path) & (d_w <= 4.6)
        if np.any(rim_m):
            j_seg = ((wx + wy) % 9.0) < 0.85
            rt = np.where(d_w < 1.5, 0.82, np.where(d_w < 3.6, np.where(j_seg, 0.42, 0.60), 0.36))
            rid[rim_m] = S; t[rim_m] = rt[rim_m]

    # 5. Timber Pond Bridges (hand-textured 2x wood planks + side rails)
    if np.any(m_bridge):
        plank_h = hash2(np.floor(wx / 4.0), np.floor(wy / 16.0), 1121.0)
        fx = wx % 4.0
        pt = 0.60 + (plank_h - 0.5) * 0.18 + (vnoise(wx * 2.0, wy * 0.5, 2.0, 1123.0) - 0.5) * 0.08
        pt = np.where(fx < 0.55, 0.18, np.where(fx < 1.25, pt + 0.10, pt))
        rid[m_bridge] = DIRT; t[m_bridge] = np.clip(pt[m_bridge], 0.14, 0.86)
        # Side rails along water edges
        rail_w = m_bridge & (lx_w < 1.2) & ~ctx["n_lt_bridge"] & ~ctx["n_lt_land"]
        rail_e = m_bridge & (lx_w >= ts - 1.2) & ~ctx["n_rt_bridge"] & ~ctx["n_rt_land"]
        rail_n = m_bridge & (ly_w < 1.2) & ~ctx["n_up_bridge"] & ~ctx["n_up_land"]
        rail_s = m_bridge & (ly_w >= ts - 1.2) & ~ctx["n_dn_bridge"] & ~ctx["n_dn_land"]
        rails = rail_w | rail_e | rail_n | rail_s
        post = rails & (((wx + wy) % 4.0) < 1.0)
        rid[rails] = S; t[rails] = np.where(post[rails], 0.18, 0.62)

    # 6. Abyss rims, perimeter walls, AO, exits & object footings
    _paint_abyss_rims_2x(rid, t, ctx)
    paint_tile_masonry_walls(
        rid, t, m_wall,
        ctx["n_up_wall"], ctx["n_dn_wall"], ctx["n_lt_wall"], ctx["n_rt_wall"],
        wx, wy, lx_w, ly_w, ts, D=D,
        cap_base=0.22, face_base=0.28, lip_t=0.56, seed=1103,
    )
    apply_wall_ao(rid, t, m_ground | m_path, m_wall, D=D, depth_world=4.0, strength=0.20)
    paint_exits_b(rid, t, ctx["grid"], ts, meta.get("exits", []), D=D, lip_t=0.58, mid_t=0.36, dk_t=0.14)
    if not is_layer:
        apply_object_footings(rid, t, ctx["grid"], ts, meta, D=D, floor_ok=walk)

    masks = {"open": ctx["m_void"] | ctx["m_pit"], "wall": m_wall, "walk": walk, "water": m_water}
    return rid, t, masks
