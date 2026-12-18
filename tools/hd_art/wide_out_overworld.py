"""Full 2560x1440 (2x density, D=2) WIDE LOOK (Candidate C, ext=True) painter for 1:overworld.

Every pixel is drawn natively at 2x art density (2560x1440) from the room's .map, ground_plan
and features. Exact pixel-for-pixel alignment with luxel/art/islands/1/overworld_ground.png
doubled (organic curves smoothed <=0.5 world px; walls, doors, bridges and colliders exact).
"""
from __future__ import annotations

import math
from typing import Any

import numpy as np
from scipy import ndimage as ndi

from tools.epic.themes import bell_isle as bi
from tools.epic.themes import bell_isle_beacons as bib
from tools.epic.themes import bell_isle_sky as bsky

from wide_out_pal import CLOTH, DIRT, G, GLOW, ICE, INL, LEAF, S
from wide_out_tex import (
    WEED2,
    apply_grass_lip,
    apply_object_footings,
    fbm,
    hash2,
    paint_brick_grid,
    paint_dirt,
    paint_grass,
    paint_moss_in_joints,
    paint_slabs,
    paint_water,
    polyline_frame,
    stamp_pattern,
    stamp_rock,
    upsample_mask_exact,
    upsample_mask_smooth,
    vnoise,
)

TAU = math.tau
F32 = np.float32
D = 2


def _paint_sky_2x(
    rid: np.ndarray,
    t: np.ndarray,
    C: Any,
    open2: np.ndarray,
    wx: np.ndarray,
    wy: np.ndarray,
) -> None:
    """Native 2x night sky: smooth nebula, wisps, crisp 1-art-px stars, moon, islets & Belfry vista."""
    H2, W2 = open2.shape
    H1, W1 = C.H, C.W

    neb = vnoise(wx, wy, 158.0, 13.0) * 0.76 + vnoise(wx, wy, 49.0, 81.0) * 0.24
    yy_s, xx_s = np.mgrid[0:H2, 0:W2]
    b4 = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], F32) + 0.5) / 16.0 - 0.5
    neb_d = neb + b4[yy_s & 3, xx_s & 3] * 0.08
    is_deep = neb_d > 0.62
    rid[:] = np.where(is_deep, ICE, S)
    t[:] = np.where(
        is_deep,
        np.clip(0.10 + (neb_d - 0.62) * 0.52, 0.06, 0.25),
        np.clip(np.maximum(0.0, (neb_d - 0.36) / 0.28) * 0.22, 0.01, 0.22),
    )

    # Moon halo
    mx, my = float(C.moon[0]), float(C.moon[1])
    rm = np.hypot(wx - mx, wy - my)
    halo = np.clip(1.0 - rm / 98.0, 0.0, 1.0) + b4[yy_s & 3, xx_s & 3] * 0.06
    hm = (halo > 0.14) & open2
    rid[hm] = ICE
    t[hm] = np.maximum(t[hm], 0.05 + np.clip(halo[hm], 0.0, 1.0) * 0.22)

    # Soft twilight cloud wisps natively at 2x (placed only where sky is wide open)
    far1 = C.sky_far
    cell = 150
    for gy in range(0, H1, 96):
        for gx in range(0, W1, cell):
            hx = float(bsky._h1(gx * 7 + gy * 131, 701))
            cx = float(gx + 20 + hx * (cell - 40))
            cy = float(gy + 14 + float(bsky._h1(gx * 3 + gy * 17, 702)) * 70)
            if not (0 <= int(cy) < H1 and 0 <= int(cx) < W1) or not far1[int(cy), int(cx)]:
                continue
            if float(bsky._h1(gx * 11 + gy * 5, 703)) > 0.62:
                continue
            ln = 64.0 + float(bsky._h1(gx + gy * 3, 704)) * 50.0
            th = 3.5 + float(bsky._h1(gx * 5 + gy, 705)) * 3.0
            n_b = 3 + int(ln // 16)
            x0, x1 = max(0, int((cx - ln * 0.65) * D)), min(W2, int((cx + ln * 0.65) * D))
            y0, y1 = max(0, int((cy - th * 1.8) * D)), min(H2, int((cy + 3.0) * D))
            if x1 <= x0 or y1 <= y0:
                continue
            X = wx[y0:y1, x0:x1]
            Y = wy[y0:y1, x0:x1]
            v = np.zeros((y1 - y0, x1 - x0), F32)
            for k in range(n_b):
                u = (k + 0.5) / n_b - 0.5
                r = th * math.sqrt(max(0.0, 1.0 - (1.85 * u) ** 2)) * (0.65 + 0.45 * float(bsky._h1(k + gx, 706))) + 1.0
                bx, by, rx, ry = cx + u * ln * 0.85, cy - r * 0.3, r * 1.65, r
                v = np.maximum(v, 1.0 - ((X - bx) / rx) ** 2 - ((Y - by) / ry) ** 2)
            m = (v > 0.20) & open2[y0:y1, x0:x1] & (Y <= cy + 0.5)
            ct = np.where(Y >= cy - 1.0, 0.32, np.where(v < 0.48, 0.18, 0.26))
            rid[y0:y1, x0:x1][m] = S
            t[y0:y1, x0:x1][m] = np.maximum(t[y0:y1, x0:x1][m], ct[m])

    # Crisp 1-art-px stars + tiny cross stars natively at 2x
    far2 = ndi.binary_erosion(open2, iterations=2 * D)
    scell = 18 * D
    gx = np.arange(0, W2, scell)
    gy = np.arange(0, H2, scell)
    GX, GY = np.meshgrid(gx, gy)
    h0 = hash2(GX, GY, 301.0)
    sx = GX + (hash2(GX, GY, 302.0) * (scell - 4)).astype(np.int64) + 2
    sy = GY + (hash2(GX, GY, 303.0) * (scell - 4)).astype(np.int64) + 2
    ok = (sx >= 2) & (sx < W2 - 2) & (sy >= 2) & (sy < H2 - 2)
    sx, sy, h0, GX, GY = sx[ok], sy[ok], h0[ok], GX[ok], GY[ok]
    keep = far2[sy, sx] & (h0 < 0.62)
    sx, sy, h0 = sx[keep], sy[keep], h0[keep]
    rid[sy, sx] = ICE
    t[sy, sx] = np.where(h0 < 0.14, 0.96, np.where(h0 < 0.36, 0.78, 0.56))
    big = h0 < 0.10
    for x, y in zip(sx[big], sy[big]):
        for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            if far2[y + oy, x + ox]:
                rid[y + oy, x + ox] = ICE
                t[y + oy, x + ox] = 0.56

    # Smooth 2x cratered moon
    x0, x1 = max(0, int((mx - 14) * D)), min(W2, int((mx + 15) * D))
    y0, y1 = max(0, int((my - 14) * D)), min(H2, int((my + 15) * D))
    if x1 > x0 and y1 > y0:
        X = wx[y0:y1, x0:x1]
        Y = wy[y0:y1, x0:x1]
        r = np.hypot(X - mx, Y - my)
        crater = vnoise(X, Y, 4.5, 91.0)
        m = (r <= 12.0) & open2[y0:y1, x0:x1]
        mt = 0.88 - 0.18 * np.clip(r / 12.0, 0.0, 1.0) ** 1.4 - np.where(crater < 0.38, 0.16, 0.0)
        mt = np.where((X < mx + 2.0) & (crater > 0.48), mt + 0.10, mt)
        rid[y0:y1, x0:x1][m] = ICE
        t[y0:y1, x0:x1][m] = np.clip(mt[m], 0.52, 0.98)

    # Native 2x floating islets
    for item in C.plan.get("features", {}).get("islets_px", []):
        ix_c, iy_c, rx = float(item[0]), float(item[1]), float(item[2])
        ry = max(3.0, rx * 0.5)
        depth = rx * 1.6
        is_w = (1.0 - ix_c / W1) > 0.5
        bx0, bx1 = max(0, int((ix_c - rx - 4) * D)), min(W2, int((ix_c + rx + 5) * D))
        by0, by1 = max(0, int((iy_c - ry - 10) * D)), min(H2, int((iy_c + depth + 3) * D))
        if bx1 <= bx0 or by1 <= by0:
            continue
        X = wx[by0:by1, bx0:bx1] - ix_c
        Y = wy[by0:by1, bx0:bx1] - iy_c
        op_s = open2[by0:by1, bx0:bx1]
        jag = (vnoise(wx[by0:by1, bx0:bx1], wy[by0:by1, bx0:bx1], 4.0, 911.0) - 0.5) * 3.0
        t_d = np.clip(Y / max(depth, 1.0), 0.0, 1.0)
        hw_top = rx * np.sqrt(np.clip(1.0 - (Y / (ry + 0.5)) ** 2, 0.0, 1.0))
        hw_bot = np.maximum(0.0, rx * (1.0 - t_d ** 1.15) + jag * (1.0 - t_d))
        hw = np.where(Y < 0.0, hw_top, hw_bot)
        rock = (Y >= -ry) & (Y <= depth) & (np.abs(X) <= hw) & op_s
        top = rock & (Y <= 0.5)
        body = rock & ~top
        sub_r = rid[by0:by1, bx0:bx1]
        sub_t = t[by0:by1, bx0:bx1]
        # Grass cap
        sub_r[top] = G
        sub_t[top] = np.clip((0.72 if is_w else 0.58) - (X[top] / max(rx, 1.0)) * 0.22, 0.24, 0.94)
        # Craggy underside
        sub_r[body] = np.where((t_d[body] < 0.45) & is_w, DIRT, S)
        bt = np.clip(0.50 - 0.36 * t_d - (X / max(rx, 1.0)) * 0.16, 0.08, 0.72)
        bt = np.where(X <= -hw + 1.2, bt + 0.16, np.where(X >= hw - 1.2, 0.12, bt))
        sub_t[body] = bt[body]
        # Tiny tree on bigger islets
        if rx >= 8.0:
            ty_w = iy_c - ry
            tr_m = (np.abs(wx[by0:by1, bx0:bx1] - ix_c) <= 0.6) & (wy[by0:by1, bx0:bx1] >= ty_w - 4.0) & (wy[by0:by1, bx0:bx1] <= ty_w) & op_s
            sub_r[tr_m] = DIRT; sub_t[tr_m] = 0.68
            cn_d = ((wx[by0:by1, bx0:bx1] - ix_c) / 4.2) ** 2 + ((wy[by0:by1, bx0:bx1] - (ty_w - 5.0)) / 2.8) ** 2
            cn_m = (cn_d <= 1.0) & op_s
            sub_r[cn_m] = G if is_w else ICE
            sub_t[cn_m] = np.clip(0.76 - (wx[by0:by1, bx0:bx1][cn_m] - ix_c) * 0.06, 0.36, 0.92)

    # Native 2x Belfry vista (distant floating rock + bell tower + warm window)
    feat = C.plan.get("features", {}).get("belfry_vista")
    if feat:
        px_v, py_v = float(feat["pos"][0]), float(feat["pos"][1])
        wx_v, wy_v = float(feat.get("window", [px_v, py_v - 30])[0]), float(feat.get("window", [px_v, py_v - 30])[1])
        sc = float(feat.get("scale", 0.6))
        if sc > 0:
            bx0, bx1 = max(0, int((px_v - 30 * sc) * D)), min(W2, int((px_v + 30 * sc) * D))
            by0, by1 = max(0, int((py_v - 85 * sc) * D)), min(H2, int((py_v + 30 * sc) * D))
            if bx1 > bx0 and by1 > by0:
                X = (wx[by0:by1, bx0:bx1] - px_v) / sc
                Y = (wy[by0:by1, bx0:bx1] - py_v) / sc
                op_s = open2[by0:by1, bx0:bx1]
                sub_r = rid[by0:by1, bx0:bx1]
                sub_t = t[by0:by1, bx0:bx1]
                # Floating crag
                td = np.clip(Y / 26.0, 0.0, 1.0)
                hw = np.where(Y < 0.0, 24.0 - np.where(Y < -1.2, 2.0, 0.0), np.maximum(0.0, 24.0 * (1.0 - td ** 1.3)))
                crag = (Y >= -2.5) & (Y <= 26.0) & (np.abs(X) <= hw) & op_s
                sub_r[crag & (Y < 0.0)] = G; sub_t[crag & (Y < 0.0)] = np.where(X[crag & (Y < 0.0)] < 6.0, 0.46, 0.28)
                cb = crag & (Y >= 0.0)
                sub_r[cb] = S
                sub_t[cb] = np.clip(0.42 - 0.34 * td[cb] + np.where(X[cb] < -hw[cb] + 2.0, 0.18, 0.0), 0.04, 0.64)
                # Tower shaft & belfry stage & spire
                w_dy = wy_v - py_v
                shaft_top = w_dy - 12.0
                st_top = shaft_top - 14.0
                shaft = (np.abs(X) <= 7.2) & (Y >= shaft_top) & (Y <= -2.0) & op_s
                stage = (np.abs(X) <= 8.2) & (Y >= st_top) & (Y < shaft_top) & op_s
                spire_k = st_top - Y
                spire = (spire_k >= 0.0) & (spire_k <= 18.0) & (np.abs(X) <= 9.0 * (1.0 - spire_k / 18.0)) & op_s
                for part, base_v in ((shaft, 0.38), (stage, 0.42), (spire, 0.36)):
                    sub_r[part] = S
                    sub_t[part] = np.clip(base_v - (X[part] / 9.0) * 0.16, 0.16, 0.64)
                # Cornices
                corn = (np.abs(X) <= 9.2) & ((np.abs(Y - shaft_top) < 1.0) | (np.abs(Y - st_top) < 1.0)) & op_s
                sub_r[corn] = S; sub_t[corn] = np.where(X[corn] < 0, 0.72, 0.52)
                # Belfry arch & hanging bell
                arch = (np.abs(X) <= 4.0) & (Y >= st_top + 3.0) & (Y <= shaft_top - 2.0) & op_s
                sub_r[arch] = S; sub_t[arch] = 0.03
                bell = (np.abs(X) <= 2.4) & (Y >= st_top + 5.0) & (Y <= shaft_top - 2.0) & op_s
                sub_r[bell] = GLOW; sub_t[bell] = np.where(X[bell] < 0, 0.62, 0.32)
                # Warm lit window
                wx_l = (wx_v - px_v) / sc
                win = (X >= wx_l - 1.5) & (X <= wx_l + 1.2) & (Y >= w_dy - 2.5) & (Y <= w_dy + 2.5) & op_s
                sub_r[win] = GLOW; sub_t[win] = np.where(Y[win] > w_dy - 1.2, 0.84, 0.64)


def _paint_main_roads_2x(
    rid: np.ndarray,
    t: np.ndarray,
    C: Any,
    floor_ok2: np.ndarray,
    water_t2: np.ndarray,
    wx: np.ndarray,
    wy: np.ndarray,
) -> tuple[np.ndarray, np.ndarray]:
    """Curved & directional Candidate C 2x brick main roads + stone kerbs + river piers."""
    H2, W2 = floor_ok2.shape
    widths = C.plan.get("road_widths_px", {"main": 36, "side": 28})
    wm = float(widths.get("main", 36)) / 2.0
    main_polys = [bi.chaikin(p) for p in C.plan.get("main_roads", {}).values()]

    dm, s_arc, n_lat, tx, ty = polyline_frame(main_polys, H2, W2, D, wm + 4.0)
    mm = (dm <= wm) & floor_ok2

    # Running-bond rounded bricks flowing smoothly along road tangent at 2x
    bw, bh = 11.0, 5.5
    row = np.floor((n_lat + 200.0) / bh)
    off = (row % 2) * bw * 0.5 + hash2(row, 3.0) * 3.0
    col = np.floor((s_arc + off) / bw)
    fu = (s_arc + off) / bw - col
    fv = (n_lat + 200.0) / bh - row
    paint_slabs(
        rid, t, mm,
        fu * bw, (1.0 - fu) * bw, fv * bh, (1.0 - fv) * bh,
        hash2(col, row, 5.0), wx, wy,
        D=D, ramp=S, base_t=0.78, mortar_t=0.58, corner_t=0.40,
        bevel_up=0.20, bevel_dn=0.14, tangent=(tx, ty),
    )

    # Subtle stone kerb along road outer edges (2.2 world px)
    kerb = mm & (dm > wm - 2.2)
    kj = (s_arc % 9.0) < 0.9
    t[kerb] = np.where(dm[kerb] > wm - 0.85, 0.42, np.where(kj[kerb], 0.46, np.clip(t[kerb] - 0.08, 0.46, 0.85)))

    paint_moss_in_joints(rid, t, mm & (dm > wm - 6.0), wx, wy, D=D, mortar_t=0.58, corner_t=0.40, threshold=0.60, chance=0.50)

    # Heavy coping where road meets river
    near_w3 = ndi.binary_dilation(water_t2, iterations=3 * D)
    near_w1 = ndi.binary_dilation(water_t2, iterations=1 * D)
    pier = mm & near_w3
    rid[pier] = S
    t[pier] = np.where(near_w1[pier], 0.38, 0.78)
    return mm, dm


def _paint_side_roads_2x(
    rid: np.ndarray,
    t: np.ndarray,
    C: Any,
    floor_ok2: np.ndarray,
    wx: np.ndarray,
    wy: np.ndarray,
) -> np.ndarray:
    """Candidate C 2x packed dirt side roads with smooth curved edges and 2x pebbles."""
    H2, W2 = floor_ok2.shape
    widths = C.plan.get("road_widths_px", {"main": 36, "side": 28})
    ws = float(widths.get("side", 28)) / 2.0
    side_polys = [bi.chaikin(p) for p in C.plan.get("side_roads", {}).values()]
    ds, _, _, _, _ = polyline_frame(side_polys, H2, W2, D, ws + 6.0)
    wob = (vnoise(wx, wy, 7.0, 211.0) - 0.5) * 4.0
    sm = (ds <= ws - 1.0 + wob) & floor_ok2
    paint_dirt(rid, t, sm, wx, wy, D=D, base_t=0.58, pebble_density=1.0, seed=3)
    edge = sm & (ds > ws - 3.2 + wob)
    t[edge] = np.clip(t[edge] - 0.10, 0.25, 1.0)
    return sm


def _paint_bowl_2x(
    rid: np.ndarray,
    t: np.ndarray,
    C: Any,
    land2: np.ndarray,
    walk2: np.ndarray,
    wx: np.ndarray,
    wy: np.ndarray,
) -> np.ndarray:
    """Sundial Plaza: exact Candidate C (D=2) concentric rounded slabs, sun medallion, socket, weeds & petals."""
    f = C.feats.get("bowl")
    if not f:
        return np.zeros(land2.shape, bool)
    cx, cy = float(f["centre"][0]), float(f["centre"][1])
    R1 = float(f.get("paving_r", 102))
    Rin = R1 + 3.0
    sd = C.feats.get("sundial", {})

    dist = np.hypot(wx - cx, wy - cy)
    ang = np.arctan2(wy - cy, wx - cx)
    edge_wob = 0.35 * np.sin(ang * 23.0) + 0.25 * np.sin(ang * 41.0 + 1.0)
    pav2 = upsample_mask_exact(C.px("bowl_paving"), D)
    plaza = (dist < Rin + edge_wob) & (pav2 | walk2) & land2

    radii = [0.0, 7.5, 23.5] + [23.5 + 10.3 * k for k in range(1, 9)]
    ring = np.zeros_like(dist, dtype=np.int32)
    for k, r in enumerate(radii):
        ring[dist >= r] = k
    r_in = np.take(np.array(radii + [999.0], F32), ring)
    r_out = np.take(np.array(radii[1:] + [Rin, 999.0], F32), ring)
    r_out = np.minimum(r_out, Rin)
    nst = np.maximum(6.0, np.round(TAU * (r_in + r_out) / 2.0 / 15.5))
    a01 = (ang / TAU + 0.5 + hash2(ring.astype(F32), 1.0)) % 1.0
    sidx = np.floor(a01 * nst)
    fa = a01 * nst - sidx
    arc = TAU * (r_in + r_out) / 2.0 / nst

    pm = plaza & (ring >= 2)
    paint_slabs(
        rid, t, pm,
        fa * arc, (1.0 - fa) * arc, dist - r_in, r_out - dist,
        hash2(sidx, ring.astype(F32), 8.0), wx, wy,
        D=D, ramp=S, base_t=0.81, mortar_t=0.60, corner_t=0.42,  # round 2: matches today's plaza luma
        bevel_up=0.20, bevel_dn=0.14, radial_ang=ang,
    )

    kerb = plaza & (dist > Rin - 4.2)
    t[kerb] = np.clip(t[kerb] - 0.08, 0.15, 1.0)

    # Sun dial face (ring 1). Round 2 (ROOMS): today's face is pale stone with coral rays, a coral rim with gold studs
    # and warm ray roots by the socket; round 1 filled the whole face rose-coral (a loud disc at night).
    inl = plaza & (ring == 1)
    rays = np.abs(((ang / TAU * 8.0) + 0.5) % 1.0 - 0.5) * 2.0
    ray_m = (rays < 0.12 + 0.12 * (dist < 13.0)) & (dist > 9.5) & (dist < 21.0)
    rim_m = np.abs(dist - 21.6) < 0.7
    stud_m = rim_m & (rays < 0.10)
    wear = hash2(np.floor(wx * D), np.floor(wy * D), 14.0)
    face_t = 0.75 + np.where(wear > 0.95, -0.08, 0.0) + np.where(wear < 0.03, 0.06, 0.0)
    face_t = face_t - np.where(vnoise(wx, wy, 5.0, 15.0) > 0.72, 0.05, 0.0)
    ticks = np.abs(((ang / TAU * 24.0) + 0.5) % 1.0 - 0.5) * 2.0
    face_t = face_t - np.where((ticks < 0.14) & (np.abs(dist - 19.2) < 1.1) & (rays > 0.30), 0.16, 0.0)
    rid[inl] = S
    t[inl] = np.clip(face_t[inl], 0.0, 1.0)
    rr = inl & ray_m & (dist >= 13.0)
    rid[rr] = INL; t[rr] = 0.40
    rw = inl & ray_m & (dist < 13.0)
    rid[rw] = GLOW; t[rw] = 0.62
    rm = inl & rim_m & ~stud_m
    rid[rm] = INL; t[rm] = np.where((np.floor(wx * D) + np.floor(wy * D))[rm] % 2 == 0, 0.40, 0.58)
    rs = inl & stud_m
    rid[rs] = INL; t[rs] = 0.84

    # Dark central socket (ring 0)
    sock = plaza & (ring == 0)
    rid[sock] = S
    t[sock] = np.clip(
        0.14 + np.clip((dist[sock] - 4.5) / 2.0, 0.0, 1.0) * 0.20 + np.where(wx[sock] + wy[sock] < cx + cy - 3.0, 0.12, 0.0),
        0.05, 0.65,
    )

    # Brass rim bands
    rim = plaza & ((np.abs(dist - 23.2) < 0.8) | (np.abs(dist - 7.9) < 0.6))
    rid[rim] = INL; t[rim] = 0.45

    # Gnomon cast shadow ESE
    g = sd.get("gnomon")
    if g:
        gx, gy = float(g[0]), float(g[1])
        ux, uy = 0.92, 0.39
        s_g = (wx - gx) * ux + (wy - gy) * uy
        t_g = -(wx - gx) * uy + (wy - gy) * ux
        sh = (s_g > 2.0) & (s_g < 44.0) & (np.abs(t_g) < 3.2 * (1.0 - s_g / 48.0)) & plaza
        fade = np.clip(1.0 - s_g / 46.0, 0.15, 1.0)
        t[sh] = np.clip(t[sh] - 0.18 * fade[sh], 0.10, 1.0)

    # Moss, 2x weeds in outer joints, and 2x petals (exact ground.py D=2)
    paint_moss_in_joints(rid, t, pm, wx, wy, D=D, mortar_t=0.60, corner_t=0.42, threshold=0.62, chance=0.55)
    H2, W2 = land2.shape
    rng = np.random.default_rng(2)
    jm = plaza & (rid == S) & (np.abs(t - 0.60) < 0.015) & (dist > Rin - 30.0)
    for _ in range(int(jm.sum() / 60)):
        y = int(rng.integers(0, H2))
        x = int(rng.integers(0, W2))
        if jm[y, x]:
            p = WEED2[int(rng.integers(len(WEED2)))]
            stamp_pattern(rid, t, x - 1, y - len(p) + 1, p, G, cond=plaza)
    pm2 = plaza & (rid == S) & (t > 0.60)
    for _ in range(int(pm2.sum() / 900)):
        y = int(rng.integers(0, H2))
        x = int(rng.integers(0, W2))
        if pm2[y, x]:
            rr, tv = [(INL, 0.62), (GLOW, 0.60), (INL, 0.45)][int(rng.integers(3))]
            rid[y, x] = rr; t[y, x] = tv
            if x + 1 < W2 and plaza[y, x + 1]:
                rid[y, x + 1] = rr; t[y, x + 1] = tv - 0.12

    return plaza


def _paint_disc_2x(
    rid: np.ndarray,
    t: np.ndarray,
    cx: float,
    cy: float,
    r: float,
    mask_ok: np.ndarray,
    wx: np.ndarray,
    wy: np.ndarray,
) -> None:
    dist = np.hypot(wx - cx, wy - cy)
    ang = np.arctan2(wy - cy, wx - cx)
    m = (dist <= r) & mask_ok
    if not np.any(m):
        return
    ring = np.floor(dist / 6.5).astype(np.int32)
    r_in = ring * 6.5
    r_out = np.minimum((ring + 1) * 6.5, r)
    nst = np.maximum(6.0, np.round(TAU * (r_in + r_out) / 2.0 / 10.5))
    a01 = (ang / TAU + 0.5 + hash2(ring.astype(F32), 2.0)) % 1.0
    sidx = np.floor(a01 * nst)
    fa = a01 * nst - sidx
    arc = TAU * (r_in + r_out) / 2.0 / nst
    paint_slabs(
        rid, t, m,
        fa * arc, (1.0 - fa) * arc, dist - r_in, r_out - dist,
        hash2(sidx, ring.astype(F32), 33.0), wx, wy,
        D=D, ramp=S, base_t=0.76, mortar_t=0.56, corner_t=0.40,
        bevel_up=0.18, bevel_dn=0.12, radial_ang=ang,
    )
    rim_m = m & (dist >= r - 2.6)
    lit = (wx - cx) + (wy - cy) < 0.0
    t[rim_m] = np.where(
        dist[rim_m] > r - 0.9,
        np.where(lit[rim_m], 0.58, 0.24),
        np.where(lit[rim_m], 0.92, 0.62),
    )


def _paint_floors_2x(
    rid: np.ndarray,
    t: np.ndarray,
    C: Any,
    land2: np.ndarray,
    floor_ok2: np.ndarray,
    wx: np.ndarray,
    wy: np.ndarray,
) -> np.ndarray:
    H2, W2 = land2.shape
    special = np.zeros((H2, W2), bool)

    court = upsample_mask_exact(C.px("court_paving") | C.px("tower_arch"), D) & land2
    paint_brick_grid(
        rid, t, court, wx, wy, bw=15.0, bh=10.0, seed=351.0, D=D,
        ramp=S, base_t=0.76, mortar_t=0.56, corner_t=0.40, bevel_up=0.18, bevel_dn=0.12,
    )
    paint_moss_in_joints(rid, t, court, wx, wy, D=D, mortar_t=0.56, corner_t=0.40, threshold=0.66, chance=0.40)
    special |= court

    # Glasshouse dark flagstones + moss + smooth 2x stained-glass light shafts
    gf = upsample_mask_exact(C.px("glass_floor"), D) & land2
    if np.any(gf):
        paint_brick_grid(
            rid, t, gf, wx, wy, bw=12.0, bh=12.0, seed=502.0, stagger=0.0, row_jitter=0.0, D=D,
            ramp=DIRT, base_t=0.48, mortar_t=0.22, corner_t=0.16, bevel_up=0.14, bevel_dn=0.10,
            cracks=True, chips=False,
        )
        moss = gf & (fbm(wx, wy, 11.0, 505.0, 2) > 0.67) & (t > 0.28)
        rid[moss] = G
        t[moss] = np.where(vnoise(wx, wy, 4.0, 507.0)[moss] > 0.5, 0.48, 0.30)

        g = C.feats.get("glasshouse", {})
        rx0, ry0, rw, rh = g.get("rect_px", list(bi._bbox(C.px("glass_floor"))))
        panes = [(GLOW, 0.55, 0.72), (GLOW, 0.68, 0.85), (INL, 0.65, 0.94), (GLOW, 0.82, 0.96),
                 (ICE, 0.62, 0.82), (G, 0.76, 0.94), (GLOW, 0.55, 0.84)]
        n = max(3, int((rw - 24) // 24))
        bay2 = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], F32) + 0.5) / 16.0
        for i in range(n):
            px0 = rx0 + 14 + i * ((rw - 28) / max(1, n - 1)) - 8
            pw = 14 + (i % 3 == 1) * 4
            ph = 34 + (i * 7) % 9
            pramp, ot, it_ = panes[i % len(panes)]
            x0, x1 = max(0, int(px0 * D)), min(W2, int((px0 + pw + ph * 1.25 + 2) * D))
            y0, y1 = max(0, int((ry0 + 10) * D)), min(H2, int((ry0 + 10 + ph) * D))
            if x1 <= x0 or y1 <= y0:
                continue
            X = wx[y0:y1, x0:x1]
            Y = wy[y0:y1, x0:x1]
            dyy = Y - (ry0 + 10.0)
            dxx = X - px0 - dyy * 1.25
            u = dxx / pw - 0.5
            v = dyy / ph - 0.5
            dc = np.hypot(u * 2.0, v * 2.0)
            yy_b, xx_b = np.mgrid[y0:y1, x0:x1]
            b = bay2[yy_b & 3, xx_b & 3]
            m = gf[y0:y1, x0:x1]
            inner = (dc < 0.56) & (b < 0.84) & m
            outer = (dc >= 0.56) & (dc < 0.96) & (b < 0.58 * (1.0 - (dc - 0.56) / 0.44)) & m
            rid[y0:y1, x0:x1][outer] = pramp; t[y0:y1, x0:x1][outer] = ot
            rid[y0:y1, x0:x1][inner] = pramp; t[y0:y1, x0:x1][inner] = it_
        special |= gf

    # Shed warm timber planks at 2x
    sf = upsample_mask_exact(C.px("shed_floor") | C.px("shed_door"), D) & land2
    if np.any(sf):
        h = hash2(np.floor(wx / 10.0), np.floor(wy / 4.0), 611.0)
        fy = wy % 4.0
        pt = 0.58 + (h - 0.5) * 0.22 + (vnoise(wx * 0.5, wy * 2.0, 2.5, 613.0) - 0.5) * 0.08
        pt = np.where(fy < 0.55, 0.20, np.where(fy < 1.2, pt + 0.09, pt))
        rid[sf] = DIRT; t[sf] = np.clip(pt[sf], 0.16, 0.88)
        special |= sf

    # Foundry stair treads at 2x
    fs = upsample_mask_exact(C.px("foundry_stair"), D) & land2
    if np.any(fs):
        _, sy0, _, _ = bi._bbox(C.px("foundry_stair"))
        dy_s = wy - float(sy0)
        k = np.floor(dy_s / 5.0)
        r5 = dy_s % 5.0
        lvl = np.clip(0.80 - np.floor(k / 3.0) * 0.14, 0.36, 0.80)
        st = np.where(r5 < 0.8, lvl + 0.16, np.where(r5 < 2.8, lvl, np.where(r5 < 4.2, lvl - 0.24, 0.18)))
        rid[fs] = S; t[fs] = np.clip(st[fs], 0.14, 0.96)
        special |= fs

    # Beacon terraces & telescope apron
    F = C.feats
    for _, pos in (F.get("beacon_terraces") or {}).items():
        if bib.near_beacon(C.meta, pos[0], pos[1]):
            continue
        _paint_disc_2x(rid, t, float(pos[0]), float(pos[1]), 18.0, floor_ok2, wx, wy)
        special |= (np.hypot(wx - pos[0], wy - pos[1]) <= 18.0) & floor_ok2
    ap = F.get("telescope_apron")
    if ap:
        r_ap = float(ap.get("radius", 20))
        _paint_disc_2x(rid, t, float(ap["centre"][0]), float(ap["centre"][1]), r_ap, floor_ok2, wx, wy)
        special |= (np.hypot(wx - ap["centre"][0], wy - ap["centre"][1]) <= r_ap) & floor_ok2

    # Launch pad + crisp 2x compass rose
    lp = F.get("launch_pad")
    if lp:
        pad = upsample_mask_exact(C.px("launch_pad"), D) & land2
        paint_brick_grid(
            rid, t, pad, wx, wy, bw=12.0, bh=8.0, seed=341.0, stagger=0.0, row_jitter=0.0, D=D,
            ramp=S, base_t=0.78, mortar_t=0.58, corner_t=0.42, bevel_up=0.16, bevel_dn=0.10,
        )
        cx, cy = float(lp["compass"][0]), float(lp["compass"][1])
        r_c = 20.0
        dx, dy = wx - cx, wy - cy
        d = np.hypot(dx, dy)
        in_c = (d <= r_c) & pad
        ring_c = in_c & (np.abs(d - (r_c - 2.0)) <= 1.0)
        ax, ay = np.abs(dx), np.abs(dy)
        card = in_c & (((ax <= 2.6 * (1.0 - ay / 15.0)) & (ay < 15.0)) | ((ay <= 2.6 * (1.0 - ax / 15.0)) & (ax < 15.0)))
        rid[ring_c] = GLOW; t[ring_c] = np.where(dx[ring_c] < 0, 0.80, 0.62)
        rid[card] = GLOW; t[card] = np.where((dx[card] < 0) | (dy[card] < 0), 0.82, 0.64)
        ctr = in_c & (d < 2.2)
        rid[ctr] = GLOW; t[ctr] = 0.98
        special |= pad

    # Trial ring at 2x
    tr = F.get("trial_ring")
    if tr:
        cx, cy = float(tr["centre"][0]), float(tr["centre"][1])
        R = float(tr.get("radius", 44))
        dx, dy = wx - cx, wy - cy
        d = np.hypot(dx, dy)
        th = np.arctan2(dy, dx) % TAU
        tm = (d <= R) & floor_ok2
        r_in = R - 8.0
        inner = tm & (d < r_in)
        sn = fbm(wx, wy, 20.0, 771.0, 2)
        rid[inner] = S
        t[inner] = np.clip(0.56 + (sn[inner] - 0.5) * 0.16 - np.where((d[inner] > r_in - 2.5) & (dy[inner] < 0), 0.14, 0.0), 0.34, 0.72)
        curb = tm & (d >= r_in)
        nblk = 22.0
        k = np.floor(th / (TAU / nblk))
        a_in = (th % (TAU / nblk)) * d
        rel = d - r_in
        gap = a_in < 1.3
        hk = hash2(k, 1.0, 772.0)
        bt = 0.66 + (hk - 0.5) * 0.18
        lit = (dx + dy) < 0.0
        bt = np.where(rel < 1.6, np.where(lit, 0.92, 0.76), np.where(rel > 6.6, 0.20, np.where(rel > 5.2, 0.42, bt)))
        bt = np.where(gap, 0.20, bt)
        rid[curb] = S; t[curb] = np.clip(bt[curb], 0.16, 0.96)
        special |= tm

    return special


def _compute_water_masks_1x(C: Any) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Compute exact 1x river, pond, band masks matching bell_isle.paint_water."""
    H, W = C.H, C.W
    raw = C.water_t
    piers = C.feats.get("piers") or {}
    band = np.zeros((H, W), bool)
    if piers:
        a, b = piers.get("near", [[0, 0], [0, 0]])
        _, y0, _, y1 = bi._rect_px(C, a, b)
        band[y0:y1] = True

    rv = C.px("river") & raw
    has = rv.any(axis=1)
    lft = np.argmax(rv, axis=1).astype(F32)
    rgt = (W - np.argmax(rv[:, ::-1], axis=1)).astype(F32)
    rows = np.nonzero(has)[0]
    river = np.zeros((H, W), bool)
    if rows.size:
        ya, yb = int(rows[0]), int(rows[-1]) + 1
        k = 41
        def sm(v: np.ndarray) -> np.ndarray:
            p = np.pad(v[ya:yb], (k // 2, k // 2), mode="edge")
            return np.convolve(p, np.ones(k, F32) / k, mode="valid")
        ls, rs = sm(lft), sm(rgt)
        wob = (bi.vnoise_grid(yb - ya, 1, 9.0, seed=812)[:, 0] - 0.5) * 2.0
        river[ya:yb] = (C.fx >= (ls + wob)[:, None]) & (C.fx < (rs + wob)[:, None])

    pond_t = C.px("pond") & raw
    pf0 = C.feats.get("pond")
    if pf0:
        (pcx0, pcy0), (prx, pry) = pf0["centre"], pf0.get("radius", [40, 24])
        wob = (bi.vnoise_grid(H, W, 6.0, seed=813) - 0.5) * 0.25
        ell = ((C.fx - pcx0) / prx) ** 2 + ((C.fy - pcy0) / pry) ** 2 < 1.0 + wob
        pond = bi.clamp_shape(ell, pond_t, 6)
    else:
        pond = bi.box_blur(bi.box_blur(pond_t, 7), 7) > 0.42

    near_w = bi.box_blur(raw, 7) > 0.01
    allow = (~C.walk | (near_w & ~band)) & ~C.bridge & C.land
    allow &= ~(bi.box_blur(C.px("glass_floor") | C.px("main_road") | C.px("side_road"), 1) > 0.01) | raw
    wat = (river | pond | (raw & ~C.px("river") & ~C.px("pond"))) & allow
    C.water = wat
    C.land_kind[raw & ~wat] = bsky.K_LAND
    C.land_kind[wat] = bsky.K_WATER
    return wat, pond & wat, band


def _paint_woods_2x(rid: np.ndarray, t: np.ndarray, C: Any, land2: np.ndarray, wat2: np.ndarray, wx: np.ndarray, wy: np.ndarray) -> np.ndarray:
    """Lush native 2x overlapping rounded foliage canopies with 1-art-px leaf shadows & warm trunks."""
    H2, W2 = land2.shape
    raw1 = C.px("woods") & C.land & ~C.water
    soft1 = bi._soft(C, raw1, 4, 911)
    wd1 = ((raw1 & soft1) | (soft1 & C.wall & ~C.walk)) & C.land & ~C.water
    if not np.any(wd1):
        return np.zeros((H2, W2), bool)
    wd2 = upsample_mask_smooth(wd1, D, sigma=0.7) & land2 & ~wat2
    rdw2 = bi.run_down(wd2)

    rid[wd2] = G; t[wd2] = 0.16
    trunk = wd2 & ((wx % 6.0) >= 1.5) & ((wx % 6.0) < 3.0) & (hash2(np.floor(wx / 6.0), np.floor(wy / 64.0), 921.0) < 0.60) & (rdw2 <= 6 * D) & (rdw2 >= 2 * D)
    rid[trunk] = DIRT
    t[trunk] = np.where((1.0 - wx[trunk] / C.W) > 0.5, 0.72, 0.56)

    x0, y0, x1, y1 = bi._bbox(wd1)
    clip2 = ndi.binary_dilation(wd2, iterations=2 * D) & land2
    for spacing, rmin, rmax, seed, lift, bclear in ((8, 6.0, 10.5, 931, 2.0, 3), (11, 5.0, 8.0, 941, 4.0, 0)):
        area1 = wd1 if bclear else (wd1 & (bi.run_down(wd1) > 10))
        gx = np.arange(x0 - spacing, x1 + spacing, spacing)
        gy = np.arange(y0 - spacing, y1 + spacing, spacing)
        GX, GY = np.meshgrid(gx, gy)
        cx = (GX + hash2(GX, GY, seed) * spacing).astype(np.int64)
        cy = (GY + hash2(GX, GY, seed + 1) * spacing).astype(np.int64)
        rr = rmin + (rmax - rmin) * hash2(GX, GY, seed + 2)
        ok = (cx >= 0) & (cx < C.W) & (cy >= 0) & (cy < C.H)
        cx, cy, rr = cx[ok], cy[ok], rr[ok]
        inside = area1[cy, cx]
        if bclear:
            inside &= bi.run_down(wd1)[cy, cx] > bclear
        cx, cy, rr = cx[inside].astype(F32), cy[inside].astype(F32) - lift, rr[inside].astype(F32)
        order = np.argsort(cy, kind="stable")
        for i in order:
            x, y, r = float(cx[i]), float(cy[i]), float(rr[i])
            bx0, bx1 = max(0, int((x - r - 1) * D)), min(W2, int((x + r + 1.5) * D))
            by0, by1 = max(0, int((y - r - 1) * D)), min(H2, int((y + r + 1.5) * D))
            if bx1 <= bx0 or by1 <= by0:
                continue
            X = wx[by0:by1, bx0:bx1] - x
            Y = wy[by0:by1, bx0:bx1] - y
            q = (X * X + Y * Y) / (r * r)
            m = (q <= 1.0) & clip2[by0:by1, bx0:bx1]
            if not np.any(m):
                continue
            lit = (-X * 0.55 - Y * 0.85) / r
            hv = vnoise(wx[by0:by1, bx0:bx1], wy[by0:by1, bx0:bx1], 2.2, seed + 7) - 0.5
            g2 = hash2(np.floor(wx[by0:by1, bx0:bx1] * D), np.floor(wy[by0:by1, bx0:bx1] * D), seed + 11) - 0.5
            v = 0.48 + 0.38 * lit - 0.18 * q + hv * 0.16 + g2 * 0.06
            edge = (q > 0.82) & ((X + Y) > 0)
            v = np.where(edge, 0.14, v)
            rid[by0:by1, bx0:bx1][m] = G
            t[by0:by1, bx0:bx1][m] = np.clip(v[m], 0.12, 0.96)

    bot = wd2 & (rdw2 <= D)
    rid[bot] = S; t[bot] = 0.18
    return wd2


def _paint_masonry_overworld_2x(
    rid: np.ndarray,
    t: np.ndarray,
    m2: np.ndarray,
    F_w: float,
    wx: np.ndarray,
    wy: np.ndarray,
    *,
    cap_ramp: int = S,
    cap_t: float = 0.72,
    face_t: float = 0.56,
    glass: bool = False,
) -> None:
    if not np.any(m2):
        return
    rd = bi.run_down(m2).astype(F32) / D
    ru = bi.run_up(m2).astype(F32) / D
    rl = bi.run_left(m2).astype(F32) / D
    rr = bi.run_right(m2).astype(F32) / D
    face_m = m2 & (rd <= F_w)
    cap_m = m2 & ~face_m

    if glass:
        mull_c = ((wx % 6.0) < 0.85) | ((wy % 6.0) < 0.85)
        pane = ((np.floor(wx / 6.0).astype(np.int32) + np.floor(wy / 6.0).astype(np.int32)) % 3) == 0
        rid[cap_m] = np.where(mull_c[cap_m], S, ICE)
        t[cap_m] = np.where(mull_c[cap_m], 0.58, np.where(pane[cap_m], 0.60, 0.24))

        mull_f = (wx % 7.0) < 0.85
        sheen = ~mull_f & (((wx + rd) % 11.0) < 1.1)
        rid[face_m] = np.where(mull_f[face_m], S, ICE)
        ft = np.where(mull_f, 0.58, np.where(rd > F_w - 1.8, 0.80, np.where(sheen, 0.94, 0.36 + (vnoise(wx, wy, 4.0, 71.0) - 0.5) * 0.16)))
        t[face_m] = np.clip(ft[face_m], 0.18, 0.98)
    else:
        paint_brick_grid(
            rid, t, cap_m, wx, wy, bw=8.0, bh=6.0, seed=971.0, row_jitter=0.0, D=D,
            ramp=cap_ramp, base_t=cap_t, mortar_t=cap_t - 0.26, corner_t=cap_t - 0.34,
            bevel_up=0.14, bevel_dn=0.10, rc=1.1, j=0.40, bev=0.75, cracks=False, chips=False,
        )
        fy = F_w - rd
        course = np.floor(fy / 4.0)
        bx = wx + course * 5.0
        col = np.floor(bx / 9.0)
        fx = bx - col * 9.0
        seam = ((fy % 4.0) < 0.55) | (fx < 0.55)
        h = hash2(col, course, 973.0)
        ft = face_t + (h - 0.5) * 0.16
        ft = np.where((fx >= 0.55) & (fx < 1.7) & ~seam, ft + 0.13, ft)
        ft = np.where(seam, face_t - 0.22, ft)
        g2 = hash2(np.floor(wx * D), np.floor(wy * D), 975.0)
        ft = np.where(g2 > 0.93, ft - 0.06, np.where(g2 < 0.05, ft + 0.05, ft))
        rid[face_m] = S; t[face_m] = np.clip(ft[face_m], 0.16, 0.90)

    top_e = m2 & (ru <= 0.75)
    rid[top_e] = S; t[top_e] = 0.80 if glass else 0.94
    west_e = m2 & (rl <= 0.75) & ~face_m
    rid[west_e] = S; t[west_e] = 0.84
    east_e = m2 & (rr <= 0.75)
    rid[east_e] = S; t[east_e] = np.where(face_m[east_e], 0.18, 0.36)
    lip = m2 & (rd > F_w) & (rd <= F_w + 1.0)
    rid[lip] = S; t[lip] = 0.62
    if not glass:
        lip2 = m2 & (rd > F_w + 1.0) & (rd <= F_w + 2.0)
        rid[lip2] = S; t[lip2] = 0.80
    foot = m2 & (rd <= 0.75)
    rid[foot] = S; t[foot] = 0.16


def _paint_skirt_and_waterfall_2x(
    rid: np.ndarray,
    t: np.ndarray,
    C: Any,
    open2: np.ndarray,
    land2: np.ndarray,
    wat2: np.ndarray,
    bridge2: np.ndarray,
    walk2: np.ndarray,
    wx: np.ndarray,
    wy: np.ndarray,
) -> None:
    """Native 2x cliff skirt (turf lip, soil, faceted stratified rock, moss, vines), waterfall & river spring."""
    H2, W2 = open2.shape
    warm_2d = np.clip(1.0 - wx / float(C.W), 0.0, 1.0)

    # Land kind at 2x
    kind2 = np.full((H2, W2), bsky.K_LAND, np.uint8)
    kind2[wat2] = bsky.K_WATER
    kind2[bridge2] = bsky.K_BRIDGE

    # Scan vertical distance down into open sky at 2x
    d = np.zeros((H2, W2), np.int32)
    rk = np.zeros((H2, W2), np.uint8)
    cur = np.full(W2, 100000, np.int32)
    ck = np.zeros(W2, np.uint8)
    for y in range(H2):
        o = open2[y]
        cur = np.where(o, cur + 1, 0)
        ck = np.where(o, ck, kind2[y])
        d[y] = cur
        rk[y] = ck

    rb = np.zeros((H2, W2), np.int32)
    cur = np.full(W2, 100000, np.int32)
    for y in range(H2 - 1, -1, -1):
        cur = np.where(open2[y], cur + 1, 0)
        rb[y] = cur
    opening_w = (d + rb - 1).astype(F32) / D
    d_w = d.astype(F32) / D

    x1 = wx[0, :]
    base_h = (28.0 + 14.0 * vnoise(x1[None, :], np.zeros((1, W2), F32), 48.0, 21.0)[0]).astype(F32)
    under_h = (12.0 + 16.0 * vnoise(x1[None, :], np.zeros((1, W2), F32), 18.0, 55.0)[0]
               + 6.0 * vnoise(x1[None, :], np.zeros((1, W2), F32), 6.0, 56.0)[0]).astype(F32)
    nat = base_h + under_h
    bounded = opening_w < 5000.0
    cap = np.where(bounded, np.maximum(6.0, opening_w * 0.42), 1e6).astype(F32)
    T = np.minimum(nat[None, :], cap)
    bh = base_h[None, :] * (T / nat[None, :])
    S_m = open2 & (rk == bsky.K_LAND) & (d >= 1) & (d_w <= T)

    # Taper ends horizontally
    sky_m = open2 & ~S_m
    hl = np.zeros((H2, W2), np.int32)
    cur_h = np.full(H2, 1000 * D, np.int32)
    for x in range(W2):
        cur_h = np.where(sky_m[:, x], 0, cur_h + 1)
        hl[:, x] = cur_h
    cur_h = np.full(H2, 1000 * D, np.int32)
    for x in range(W2 - 1, -1, -1):
        cur_h = np.where(sky_m[:, x], 0, cur_h + 1)
        hl[:, x] = np.minimum(hl[:, x], cur_h)
    nz = vnoise(wx, wy, 6.0, 58.0)
    need = np.maximum(0.0, d_w - bh * 0.55) * 0.75 + (nz - 0.5) * 3.0
    S_m &= (d_w <= 3.0) | ((hl.astype(F32) / D) >= need)

    # Turf overhang, soil band, faceted stratified rock, moss & dark underside at 2x
    v41 = vnoise(x1[None, :], np.zeros((1, W2), F32), 8.0, 41.0)[0]
    drip = (2.0 + np.where(v41 > 0.52, (v41 - 0.5) * 8.0, 0.0))[None, :]
    soil_end = drip + 3.0 + (vnoise(x1[None, :], np.zeros((1, W2), F32), 11.0, 45.0)[0] * 3.0)[None, :]
    dd = d_w - 0.5 / D

    turf_m = S_m & (dd < drip)
    soil_m = S_m & (dd >= drip) & (dd < soil_end)
    rock_m = S_m & (dd >= soil_end) & (dd < bh)
    under_m = S_m & (dd >= bh)

    # Turf overhang with crisp 2x blade shading
    rid[turf_m] = G
    t[turf_m] = np.clip(0.76 - (dd[turf_m] / np.maximum(drip, 1.0)[0, np.broadcast_to(np.arange(W2), (H2, W2))[turf_m]]) * 0.44 + (warm_2d[turf_m] - 0.5) * 0.10, 0.22, 0.90)

    # Soil band
    rid[soil_m] = DIRT
    t[soil_m] = np.where((dd[soil_m] - drip[0, np.broadcast_to(np.arange(W2), (H2, W2))[soil_m]]) < 0.9, 0.20, 0.48 + (warm_2d[soil_m] - 0.5) * 0.14)

    # Faceted rock columns at 2x
    rd_r = np.maximum(0.0, dd - soil_end)
    rh = np.maximum(8.0, bh - soil_end)
    tr = rd_r / rh
    # Facet columns ~14 world px wide with leaning seams
    col_x = wx + rd_r * (vnoise(wx, np.zeros_like(wy), 16.0, 82.0) - 0.5) * 0.45
    fid = np.floor(col_x / 14.0)
    fpos = col_x - fid * 14.0
    fh = hash2(fid, 1.0, 87.0)
    val = 0.52 - 0.24 * tr + (fh - 0.5) * 0.16
    val = np.where(fpos < 0.9, 0.16, np.where(fpos < 2.6, val + 0.18, np.where(fpos > 12.2, val - 0.14, val)))
    # Horizontal ledge highlight inside each facet
    ld = 6.0 + hash2(fid, 2.0, 86.0) * np.maximum(4.0, rh - 10.0)
    val = np.where((fpos > 1.0) & (fpos < 12.5) & (np.abs(rd_r - ld) < 0.7), val + 0.14, val)
    val = np.where((fpos > 1.0) & (fpos < 12.5) & (np.abs(rd_r - (ld + 1.2)) < 0.7), val - 0.14, val)
    g2 = (vnoise(wx, wy, 4.0, 188.0) - 0.5) * 0.10
    rid[rock_m] = np.where(warm_2d[rock_m] > 0.48, DIRT, S)
    t[rock_m] = np.clip(val[rock_m] + g2[rock_m], 0.10, 0.84)

    # Moss patches on rock face
    moss = rock_m & ((vnoise(wx, wy, 9.0, 181.0) + 0.25 * vnoise(wx, wy, 4.0, 182.0) - 0.20 * tr) > 0.90)
    rid[moss] = G; t[moss] = np.where(warm_2d[moss] > 0.35, 0.66, 0.44)

    # Underside fade into void
    uh = np.maximum(1.0, T - bh)
    ut = np.clip((dd - bh) / uh, 0.0, 1.0)
    keep_u = under_m & (ut < 0.85)
    rid[keep_u] = S
    t[keep_u] = np.clip(0.38 * (1.0 - ut[keep_u]), 0.04, 0.38)

    # Hanging 2x vines
    tops = S_m & (d == 1)
    for vx_w in range(8, C.W - 8, 37):
        x_w = vx_w + int((float(bsky._h1(vx_w, 401)) - 0.5) * 20)
        if not (2 <= x_w < C.W - 2) or float(bsky._h1(vx_w, 402)) > 0.55:
            continue
        x2 = x_w * D
        rows = np.nonzero(tops[:, x2])[0]
        for ry2 in rows:
            vlen = int((14 + float(bsky._h1(vx_w * 7 + int(ry2 // D), 403)) * 24) * D)
            for k in range(vlen):
                vy2 = int(ry2) + k
                px2 = x2 + int(round(math.sin((k / D) * 0.28 + vx_w) * 1.4 * D))
                if not (0 <= vy2 < H2 and 0 <= px2 < W2) or not S_m[vy2, px2]:
                    break
                rid[vy2, px2] = G
                t[vy2, px2] = 0.74 if (k % 5 == 0) else (0.52 if k < vlen * 0.75 else 0.30)
                if k % 4 == 1 and px2 + 1 < W2 and S_m[vy2, px2 + 1]:
                    rid[vy2, px2 + 1] = G; t[vy2, px2 + 1] = 0.32
                if k % 5 == 2 and px2 - 1 >= 0 and S_m[vy2, px2 - 1]:
                    rid[vy2, px2 - 1] = G; t[vy2, px2 - 1] = 0.82

    # Thin shadow under bridges
    bsh = open2 & (rk == bsky.K_BRIDGE) & (d >= 1) & (d <= 2 * D) & ~S_m
    rid[bsh] = S; t[bsh] = 0.16

    # Native 2x Waterfall
    fall = open2 & (rk == bsky.K_WATER) & (d >= 1)
    cols = np.nonzero(fall.any(axis=0))[0]
    if cols.size > 0:
        xa, xb = int(cols.min()), int(cols.max()) + 1
        rim = np.full(W2, -1, np.int32)
        for x in range(xa, xb):
            ys = np.nonzero(fall[:, x] & (d[:, x] == 1))[0]
            if ys.size:
                rim[x] = int(ys[0])
        have = np.nonzero(rim >= 0)[0]
        if have.size:
            for x in range(xa, xb):
                if rim[x] < 0:
                    lft = have[have < x]; rgt = have[have > x]
                    cand = ([int(rim[lft[-1]])] if lft.size else []) + ([int(rim[rgt[0]])] if rgt.size else [])
                    rim[x] = max(cand)
            n = xb - xa
            raw_r = rim[xa:xb].astype(F32)
            lo = np.array([raw_r[max(0, i - 28 * D):i + 29 * D].min() for i in range(n)], F32)
            k = 3 * D
            sm_r = np.convolve(np.pad(lo, k, mode="edge"), np.ones(2 * k + 1, F32) / (2 * k + 1), mode="valid")
            u = (np.arange(n, dtype=F32) + 0.5) / n
            bow = 2.0 * D * np.sin(np.pi * u)
            ends = np.maximum(0.0, 3.0 * D - np.minimum(np.arange(n), n - 1 - np.arange(n)))
            rim[xa:xb] = np.round(sm_r + bow + ends).astype(np.int32)

            top2 = int(rim[rim >= 0].min())
            RIB = fbm(wx * 1.35, wy * 0.11, 3.0, 701.0, 2)
            FOAM = fbm(wx * 1.8, wy * 0.20, 2.0, 702.0, 2)
            wet2 = open2 | ~walk2
            for y in range(top2, H2):
                f_t = (y - top2) / max(1.0, float(H2 - top2))
                spread = int(f_t * 9 * D)
                for x in range(max(0, xa - spread), min(W2, xb + spread)):
                    core = xa <= x < xb and rim[x] >= 0 and y >= rim[x]
                    if not (open2[y, x] or (core and wet2[y, x])):
                        continue
                    if not core:
                        e = min(abs(x - xa), abs(x - (xb - 1)))
                        if f_t > 0.4 and hash2(x, y, 715.0) < (f_t - 0.4) * 1.3 * (1.0 - e / max(1, spread + 1)):
                            rid[y, x] = ICE; t[y, x] = 0.80 if e <= 2 * D else 0.62
                        continue
                    yy_w = (y - rim[x]) / float(D)
                    if yy_w <= 2.2:
                        tv = 0.94 if FOAM[y, x] > 0.35 else 0.82
                    elif yy_w <= 6.0:
                        tv = 0.82 if RIB[y, x] > 0.45 else 0.64
                    elif y >= H2 - 22 * D:
                        mt = (y - (H2 - 22 * D)) / float(22 * D)
                        rib = float(RIB[y, x]); foam = float(FOAM[y, x])
                        b_v = float(bsky._h1(x * 31 + y * 17, 719))
                        tv = (0.64 + 0.30 * mt) + (rib - 0.5) * 0.16 * (1.0 - 0.5 * mt) + (foam - 0.5) * 0.12 + (b_v - 0.5) * 0.10
                    else:
                        rib = float(RIB[y, x]); foam = float(FOAM[y, x])
                        edge = min(x - xa, xb - 1 - x)
                        if edge <= D:
                            tv = 0.80 if foam > 0.45 else 0.62
                        elif foam > 0.72 or rib > 0.66:
                            tv = 0.92 if foam > 0.82 else 0.80
                        elif rib > 0.44:
                            tv = 0.64 + (rib - 0.44) * 0.7
                        else:
                            tv = 0.40 + rib * 0.4
                    rid[y, x] = ICE; t[y, x] = float(np.clip(tv, 0.36, 0.98))

    # Native 2x River Spring grotto
    f_sp = C.feats.get("river_spring")
    if f_sp:
        px_s, py_s = float(f_sp["pos"][0]), float(f_sp["pos"][1])
        pond_dil = ndi.binary_dilation(upsample_mask_exact(C.px("pond"), D), iterations=4 * D)
        rv2 = wat2 & ~pond_dil
        x0, x1 = max(0, int((px_s - 48) * D)), min(W2, int((px_s + 48) * D))
        y0, y1 = max(0, int((py_s - 64) * D)), min(H2, int((py_s + 48) * D))
        ys = np.nonzero(rv2[y0:y1, x0:x1].any(axis=1))[0]
        if ys.size:
            top_w = (y0 + int(ys[0])) / float(D)
            xs = np.nonzero(rv2[min(H2 - 1, y0 + int(ys[0]) + 2 * D), x0:x1])[0] + x0
            if xs.size:
                xm = ((xs.min() + xs.max() + 1) / 2.0) / float(D)
                hw = ((xs.max() - xs.min() + 1) / 2.0) / float(D) + 5.0
                ah = 18.0
                gx0, gx1 = max(0, int((xm - hw - 12) * D)), min(W2, int((xm + hw + 13) * D))
                gy0, gy1 = max(0, int((top_w - ah - 12) * D)), min(H2, int((top_w + 4) * D))
                X = wx[gy0:gy1, gx0:gx1] - xm
                Y = wy[gy0:gy1, gx0:gx1] - (top_w + 2.0)
                wv = wat2[gy0:gy1, gx0:gx1]
                mrx, mry = hw + 9.0, ah + 5.0
                em = (X / mrx) ** 2 + ((Y + 2.0) / mry) ** 2
                mound = (em < 1.0) & (Y < 3.0) & ~wv
                lit = (-X * 0.5 - (Y + mry * 0.4) * 0.8) / mrx
                mv = 0.52 + 0.42 * lit - 0.20 * em + (vnoise(wx[gy0:gy1, gx0:gx1], wy[gy0:gy1, gx0:gx1], 3.0, 852.0) - 0.5) * 0.16
                sub_r = rid[gy0:gy1, gx0:gx1]; sub_t = t[gy0:gy1, gx0:gx1]
                sub_r[mound] = S; sub_t[mound] = np.clip(mv[mound], 0.16, 0.84)
                mossy = mound & (Y < -mry * 0.55) & (vnoise(wx[gy0:gy1, gx0:gx1], wy[gy0:gy1, gx0:gx1], 4.0, 853.0) > 0.46)
                sub_r[mossy] = G; sub_t[mossy] = np.where(X[mossy] < 0, 0.72, 0.48)
                e = (X / hw) ** 2 + (np.minimum(Y, 0.0) / (ah * 0.85)) ** 2
                inner = (e < 1.0) & (Y < 0.0) & ~wv
                rim_g = (e >= 1.0) & (e < 1.25) & (Y < 1.0) & ~wv
                sub_r[rim_g] = S; sub_t[rim_g] = 0.16
                sub_r[inner] = np.where(Y[inner] > -4.0, ICE, S)
                sub_t[inner] = np.where(Y[inner] > -4.0, 0.22, np.clip(0.18 * (1.0 - np.clip(-Y[inner] / ah, 0, 1)), 0.02, 0.18))
                foam = wv & (Y >= -1.0) & (Y < 3.0) & (np.abs(X) < hw) & (vnoise(wx[gy0:gy1, gx0:gx1], wy[gy0:gy1, gx0:gx1], 2.0, 855.0) > 0.45)
                sub_r[foam] = ICE; sub_t[foam] = 0.86


def paint_overworld(grid: list[list[str]], ts: int, meta: dict[str, Any]) -> tuple[np.ndarray, np.ndarray, dict[str, np.ndarray]]:
    """Paint 1:overworld natively at 2x (2560x1440) in Candidate C style. Returns (rid, t, 1x_masks)."""
    C = bi._setup(grid, ts, meta)
    H1, W1 = C.H, C.W
    H2, W2 = H1 * D, W1 * D
    py, px = np.mgrid[0:H2, 0:W2].astype(F32)
    wx = (px + 0.5) / D
    wy = (py + 0.5) / D
    warm_2d = np.clip(1.0 - wx / float(W1), 0.0, 1.0)

    # Smooth organic island outline at 2x, clamped so walkable tiles never open
    walk2 = upsample_mask_exact(C.walk, D)
    wall2 = upsample_mask_exact(C.wall, D)
    water_t2 = upsample_mask_exact(C.water_t, D)
    bridge2 = upsample_mask_exact(C.bridge, D)
    open2 = upsample_mask_smooth(C.open, D, sigma=0.75) & ~water_t2 & ~bridge2 & ~upsample_mask_exact(C.walk & ~C.open, D)
    land2 = ~open2
    floor_ok2 = land2 & ~wall2 & ~water_t2 & ~bridge2

    rid = np.zeros((H2, W2), np.int16)
    t = np.zeros((H2, W2), F32)

    # 1. Sky
    _paint_sky_2x(rid, t, C, open2, wx, wy)
    sky_rid, sky_t = rid.copy(), t.copy()

    # 2. Base grass across land
    paint_grass(rid, t, land2, wx, wy, D=D, base_t=0.50, warm=warm_2d, tuft_density=0.0, flower_density=0.0, seed=1)

    # 3. Side roads (dirt) & main roads (curved 2x bricks)
    sm2 = _paint_side_roads_2x(rid, t, C, floor_ok2, wx, wy)
    mm2, _ = _paint_main_roads_2x(rid, t, C, floor_ok2, water_t2, wx, wy)

    # 4. Special floors
    special2 = _paint_floors_2x(rid, t, C, land2, floor_ok2, wx, wy)

    # 5. Sundial Plaza (exact Candidate C D=2)
    plaza2 = _paint_bowl_2x(rid, t, C, land2, walk2, wx, wy)

    # 6. River & Pond (smooth 2x banks)
    wat1, pond1, band1 = _compute_water_masks_1x(C)
    wat2 = upsample_mask_smooth(wat1, D, sigma=0.7) & land2 & ~bridge2
    pond2 = upsample_mask_smooth(pond1, D, sigma=0.7) & wat2
    river2 = wat2 & ~pond2
    band2 = upsample_mask_exact(band1, D)

    paint_water(rid, t, river2, wx, wy, D=D, mode="river", seed=51)
    # Soft feathered shadow under bridge piers (no harsh horizontal cut across river)
    band_soft = ndi.gaussian_filter(band2.astype(F32), 3.0 * D)
    t[river2] = np.clip(t[river2] - 0.06 * band_soft[river2], 0.14, 0.85)
    du2 = bi.run_up(wat2)
    n_bank = river2 & (du2 <= D)
    rid[n_bank] = S; t[n_bank] = 0.48
    pf0 = C.feats.get("pond")
    paint_water(rid, t, pond2, wx, wy, D=D, mode="pond", shimmer_center=tuple(pf0["centre"]) if pf0 else None, lily_pads=True, seed=55)

    # 7. Walls, coast rocks, woods, hedges, ledges, ward posts
    wallvis2 = np.zeros((H2, W2), bool)

    # Coast edge darkening + 2x Candidate C rounded mossy boulders
    coast1 = C.px("coast") & C.land & ~wat1
    coast2 = upsample_mask_exact(coast1, D) & land2 & ~wat2
    if np.any(coast2):
        edge_d = ndi.gaussian_filter(open2.astype(F32), 6.0 * D * 0.5)
        t[coast2] = np.clip(t[coast2] - edge_d[coast2] * 0.24, 0.16, 1.0)
        keep1 = coast1 & (bi.vnoise_grid(H1, W1, 14.0, seed=962) > 0.5)
        x0, y0, x1, y1 = bi._bbox(keep1)
        if x1 > x0:
            spacing = 13
            gx = np.arange(x0 - spacing, x1 + spacing, spacing)
            gy = np.arange(y0 - spacing, y1 + spacing, spacing)
            GX, GY = np.meshgrid(gx, gy)
            cx = (GX + hash2(GX, GY, 961) * spacing).astype(np.int64)
            cy = (GY + hash2(GX, GY, 962) * spacing).astype(np.int64)
            rr = 3.5 + 3.0 * hash2(GX, GY, 963)
            ok = (cx >= 2) & (cx < W1 - 2) & (cy >= 2) & (cy < H1 - 2)
            cx, cy, rr = cx[ok], cy[ok], rr[ok]
            ins = keep1[cy, cx]
            cx, cy, rr = cx[ins], cy[ins], rr[ins]
            allow_r = land2 & ~open2 & ~wat2 & ~walk2
            for i in np.argsort(cy, kind="stable"):
                r = float(rr[i])
                stamp_rock(rid, t, float(cx[i]), float(cy[i]), r * 2.2, r * 1.5, 9610 + int(i), D=D, allow_mask=allow_r, base=0.60)
        wallvis2 |= coast2

    # Woods (native 2x domes)
    wd2 = _paint_woods_2x(rid, t, C, land2, wat2, wx, wy)
    wallvis2 |= wd2

    # Clipped hedge (native 2x)
    raw_h1 = C.px("hedge") & C.land
    hedge2 = np.zeros((H2, W2), bool)
    if np.any(raw_h1):
        h1 = bi._soft(C, raw_h1, 6, 981, 0.08) & (bi.box_blur(raw_h1, 3) > 0.01) & C.land & ~wat1
        hedge2 = upsample_mask_smooth(h1, D, sigma=0.65) & land2 & ~wat2 & ~mm2 & ~sm2
        rd = bi.run_down(hedge2).astype(F32) / D
        ru = bi.run_up(hedge2).astype(F32) / D
        rr = bi.run_right(hedge2).astype(F32) / D
        hn = vnoise(wx, wy, 4.0, 984.0)
        leaf = vnoise(wx, wy, 1.8, 983.0)
        top_t = 0.66 + (hn - 0.5) * 0.28 + (leaf - 0.5) * 0.14
        top_t = np.where(ru <= 0.9, 0.92, top_t)
        face_t = 0.32 + (leaf - 0.5) * 0.12 - np.where((wx % 3.0) < 0.7, 0.08, 0.0)
        face_t = np.where((rd > 5.2) & (rd <= 6.2), 0.74, face_t)
        ht = np.where(rd <= 6.0, face_t, top_t)
        ht = np.where(rr <= 0.75, np.where(rd <= 6.0, 0.14, 0.28), ht)
        rid[hedge2] = G; t[hedge2] = np.clip(ht[hedge2], 0.14, 0.96)
        rid[hedge2 & (rd <= 0.75)] = S; t[hedge2 & (rd <= 0.75)] = 0.18
        wallvis2 |= hedge2

    # Earth/rock ledges (native 2x)
    ledge_vis2: dict[str, np.ndarray] = {}
    for name in ("hill_ledge", "bluff_ledge"):
        raw1 = C.px(name) & C.land
        if not np.any(raw1):
            continue
        m1 = bi._soft(C, raw1, 7, 991 + len(name), 0.12) & (bi.box_blur(raw1, 4) > 0.01) & ~C.open & C.land & ~wat1
        m2 = upsample_mask_smooth(m1, D, sigma=0.65) & land2 & ~wat2 & ~mm2
        rd = bi.run_down(m2).astype(F32) / D
        ru = bi.run_up(m2).astype(F32) / D
        rl = bi.run_left(m2).astype(F32) / D
        rr = bi.run_right(m2).astype(F32) / D
        face = m2 & ((rd <= 7.0) | (rr <= 4.0))
        top = m2 & ~face
        paint_grass(rid, t, top, wx, wy, D=D, base_t=0.56, warm=warm_2d, tuft_density=0.65, flower_density=0.35, seed=995 + len(name))
        rim = top & ((ru <= 0.9) | (rl <= 0.9))
        t[rim] = np.where(warm_2d[rim] > 0.5, 0.90, 0.76)
        strata = np.floor(wy + hash2(np.floor(wx / 7.0), 0.0, 993.0) * 3.0).astype(np.int32) % 4
        ft = np.where(strata == 0, 0.36, np.where(strata < 3, 0.58, 0.48)) + (vnoise(wx, wy, 2.5, 995.0) - 0.5) * 0.08
        rid[face] = np.where((strata[face] >= 3) | ((warm_2d[face] > 0.6) & (strata[face] == 1)), DIRT, S)
        t[face] = np.clip(ft[face], 0.16, 0.84)
        lip = face & (((rd > 6.2) & (rd <= 7.0)) | ((rr > 3.2) & (rr <= 4.0))) & ~((rd < 6.2) & (rr < 3.2))
        rid[lip] = G; t[lip] = 0.74
        dark = m2 & ((rd <= 0.75) | (rr <= 0.75))
        rid[dark] = S; t[dark] = 0.18
        wallvis2 |= m2
        ledge_vis2[name] = m2

    # Masonry walls (exact tile edges, native 2x stone courses)
    no_w2 = land2 & ~wat2
    for key, fh, kw in (
        ("court_cliff", 9.0, {}),
        ("tower", 12.0, {}),
        ("shed_wall", 6.0, dict(cap_ramp=S, cap_t=0.70, face_t=0.58)),  # round 2: stone piers, as today
        ("stair_wall", 5.0, {}),
        ("glass_wall", 7.0, dict(glass=True)),
    ):
        wm2 = upsample_mask_exact(C.px(key), D) & no_w2
        _paint_masonry_overworld_2x(rid, t, wm2, fh, wx, wy, **kw)
        wallvis2 |= wm2

    # Unclaimed wall tiles -> rounded mossy rocks
    left_w1 = C.wall & ~C.px("coast") & ~C.px("woods") & ~C.px("hedge") & ~C.px("hill_ledge") & ~C.px("bluff_ledge") \
        & ~C.px("court_cliff") & ~C.px("tower") & ~C.px("shed_wall") & ~C.px("stair_wall") & ~C.px("glass_wall") \
        & ~C.px("bowl_ledge") & ~C.px("ward_post") & C.land & ~wat1
    if np.any(left_w1):
        x0, y0, x1, y1 = bi._bbox(left_w1)
        spacing = 11
        gx = np.arange(x0 - spacing, x1 + spacing, spacing)
        gy = np.arange(y0 - spacing, y1 + spacing, spacing)
        GX, GY = np.meshgrid(gx, gy)
        cx = (GX + hash2(GX, GY, 999) * spacing).astype(np.int64)
        cy = (GY + hash2(GX, GY, 1000) * spacing).astype(np.int64)
        rr = 3.0 + 3.0 * hash2(GX, GY, 1001)
        ok = (cx >= 2) & (cx < W1 - 2) & (cy >= 2) & (cy < H1 - 2)
        cx, cy, rr = cx[ok], cy[ok], rr[ok]
        ins = left_w1[cy, cx]
        for i, (rx_, ry_, rad) in enumerate(zip(cx[ins], cy[ins], rr[ins])):
            stamp_rock(rid, t, float(rx_), float(ry_), float(rad) * 2.0, float(rad) * 1.4, 9990 + i, D=D, allow_mask=no_w2 & ~walk2, base=0.60)
        wallvis2 |= upsample_mask_exact(left_w1, D) & no_w2

    # Ward posts natively at 2x
    wp_mask2 = np.zeros((H2, W2), bool)
    for r, c0, c1 in C.plan.get("tiles", {}).get("ward_post", []):
        for c in range(c0, c1 + 1):
            x0w, y0w = float(c * ts), float(r * ts)
            bx0, bx1 = max(0, int(x0w * D)), min(W2, int((x0w + ts) * D))
            by0, by1 = max(0, int((y0w - 10) * D)), min(H2, int((y0w + ts) * D))
            lx = wx[by0:by1, bx0:bx1] - x0w
            ly = wy[by0:by1, bx0:bx1] - y0w
            sr = rid[by0:by1, bx0:bx1]; st = t[by0:by1, bx0:bx1]
            # Base plinth (ly 12..16, lx 1..15)
            pl = (ly >= 12.0) & (ly < 16.0) & (lx >= 1.0) & (lx < 15.0)
            sr[pl] = S
            st[pl] = np.where(ly[pl] >= 15.0, 0.18, np.where(ly[pl] < 13.0, np.where(lx[pl] <= 8.5, 0.94, 0.78),
                              np.where(lx[pl] <= 4.0, 0.78, np.where(lx[pl] <= 11.5, 0.58, 0.38))))
            # Column shaft (ly 0..12, lx 4..12)
            sh = (ly >= 0.0) & (ly < 12.0) & (lx >= 4.0) & (lx < 12.0)
            sr[sh] = S
            sh_t = np.where(lx <= 6.0, 0.78, np.where(lx <= 9.5, 0.58, 0.38))
            sh_t = np.where((ly % 4.0) < 0.6, sh_t - 0.18, sh_t)
            st[sh] = sh_t[sh]
            # Lantern head (ly -10..0, lx 2..14)
            cap = (ly >= -10.0) & (ly < -8.0) & (lx >= 2.0) & (lx < 14.0) & ~((ly < -9.0) & ((lx < 4.0) | (lx >= 12.0)))
            sr[cap] = DIRT; st[cap] = np.where(lx[cap] <= 9.5, 0.56, 0.36)
            glass_l = (ly >= -8.0) & (ly < -1.0) & (lx >= 3.0) & (lx < 13.0)
            sr[glass_l] = GLOW
            st[glass_l] = np.where((lx[glass_l] >= 5.0) & (lx[glass_l] <= 9.0) & (ly[glass_l] >= -6.5) & (ly[glass_l] <= -3.5), 0.96,
                                   np.where(lx[glass_l] <= 9.5, 0.80, 0.62))
            frame_l = (ly >= -8.0) & (ly < 0.0) & ((lx >= 2.0) & (lx < 3.0) | (lx >= 13.0) & (lx < 14.0) | ((ly >= -1.0) & (lx >= 2.0) & (lx < 14.0)))
            sr[frame_l] = S; st[frame_l] = np.where(ly[frame_l] >= -1.0, 0.56, 0.36)
            wp_mask2[int(y0w * D):int((y0w + ts) * D), bx0:bx1] = True
    wallvis2 |= wp_mask2

    # 8. Beacon footings natively at 2x
    feet2 = np.zeros((H2, W2), bool)
    road_all2 = mm2 | sm2 | (upsample_mask_exact(C.px("court_paving"), D) & land2)
    for k, (bx, by) in enumerate(bib.beacons(C.meta)):
        x0, x1 = max(0, int((bx - 44) * D)), min(W2, int((bx + 45) * D))
        y0, y1 = max(0, int((by - 32) * D)), min(H2, int((by + 30) * D))
        if x1 <= x0 or y1 <= y0:
            continue
        X = wx[y0:y1, x0:x1] - bx
        Y = wy[y0:y1, x0:x1] - by
        ok = floor_ok2[y0:y1, x0:x1]
        road_d = ndi.binary_dilation(road_all2[y0:y1, x0:x1], iterations=2 * D)
        seed = 7100 + 31 * k
        win_r = rid[y0:y1, x0:x1]; win_t = t[y0:y1, x0:x1]
        win_wx = wx[y0:y1, x0:x1]; win_wy = wy[y0:y1, x0:x1]
        for paved, mask_ok, s_off in ((True, ok & road_d, 0), (False, ok & ~road_d, 17)):
            if not np.any(mask_ok):
                continue
            rx, ry = (31.0, 18.0) if paved else (26.0, 14.0)
            ang = np.arctan2(Y + 5.0, X)
            wob = np.sin(ang * 3.0 + k * 1.7) * 0.10 + np.sin(ang * 7.0 + k) * 0.06
            e = (X / rx) ** 2 + ((Y + 5.0) / ry) ** 2
            inside = (e < 1.0 + wob) & mask_ok
            sx, rh = (12.0, 7.0) if paved else (9.0, 6.0)
            row = np.floor((Y + 200.0) / rh)
            off = (row % 2) * (sx * 0.5) + hash2(row, float(seed + s_off)) * 3.0
            col_i = np.floor((X + 200.0 + off) / sx)
            h = hash2(col_i, row, float(seed + s_off + 3))
            h2 = hash2(col_i, row, float(seed + s_off + 5))
            scx = (col_i * sx - off + sx * 0.5) - 200.0
            scy = (row * rh + rh * 0.5) - 200.0
            ce = (scx / rx) ** 2 + ((scy + 5.0) / ry) ** 2
            missing = ((ce > (0.55 if paved else 0.35)) & (h < (0.30 if paved else 0.45))) | ((ce > 0.72) & (not paved))
            apron = inside & ~missing
            paint_slabs(
                win_r, win_t, apron,
                (X + 200.0 + off) - col_i * sx, (col_i + 1) * sx - (X + 200.0 + off),
                (Y + 200.0) - row * rh, (row + 1) * rh - (Y + 200.0),
                h, win_wx, win_wy, D=D,
                ramp=S, base_t=0.60 if paved else 0.52, mortar_t=0.26, corner_t=0.18,
                bevel_up=0.16, bevel_dn=0.12, rc=1.4,
            )
            if not paved:
                paint_moss_in_joints(win_r, win_t, apron, win_wx, win_wy, D=D, mortar_t=0.26, corner_t=0.18, threshold=0.45, chance=0.55)
                soil = inside & missing & (h2 < 0.45)
                win_r[soil] = DIRT; win_t[soil] = 0.34
            feet2[y0:y1, x0:x1] |= apron
        pl_m = (X >= -20.0) & (X <= 19.0) & (Y >= -4.0) & (Y <= 3.0) & ok
        dy_f = np.maximum(0.0, Y)
        drop = np.where(dy_f <= 1.0, 0.30, np.where(dy_f <= 2.0, 0.18, 0.08))
        win_t[pl_m] = np.clip(win_t[pl_m] - drop[pl_m], 0.04, 1.0)

    # 9. Exposed lawn -> Candidate C 2x grass tufts, 2x cross wildflowers & grass lip shadows!
    lawn2 = land2 & ~wallvis2 & ~wat2 & ~bridge2 & ~mm2 & ~sm2 & ~plaza2 & ~special2 & ~feet2
    near_feat2 = ndi.binary_dilation(~lawn2, iterations=7 * D) & lawn2
    paint_grass(
        rid, t, lawn2, wx, wy, D=D,
        base_t=0.50, warm=warm_2d, tuft_density=1.0, flower_density=0.9,
        allow_rose_flowers=True, edge_boost_mask=near_feat2, seed=1,
    )
    cast_onto2 = (mm2 | sm2 | plaza2 | special2 | feet2) & land2 & ~wallvis2 & ~wat2
    apply_grass_lip(rid, t, lawn2, cast_onto2, wx, D=D, lip_t=0.72, shadow_drop=0.18)

    # 10. Soft directional shadows at 2x
    recv2 = land2 & ~wallvis2 & ~wat2 & ~bridge2
    sh_amt = np.zeros((H2, W2), F32)
    casters2: list[tuple[np.ndarray, int]] = [
        (wd2, 7), (upsample_mask_exact(C.px("tower"), D) & no_w2, 14),
        (upsample_mask_exact(C.px("court_cliff"), D) & no_w2, 6),
        (upsample_mask_exact(C.px("glass_wall"), D) & no_w2, 5),
        (hedge2, 4), (upsample_mask_exact(C.px("shed_wall"), D) & no_w2, 5),
        (upsample_mask_exact(C.px("stair_wall"), D) & no_w2, 3),
        (wp_mask2, 6),
    ]
    for lm in ledge_vis2.values():
        casters2.append((lm, 3))
    for cm, L_w in casters2:
        if not np.any(cm):
            continue
        L2 = L_w * D
        for k in range(1, L2 + 1):
            s_m = bi.shift(cm, k, int(round(k * 0.75))) & ~cm
            strength = 0.20 if k <= L2 * 0.6 else 0.20 * max(0.15, 1.0 - (k - L2 * 0.6) / (L2 * 0.4 + 0.5))
            sh_amt = np.maximum(sh_amt, np.where(s_m, strength, 0.0))
    sh_sel = recv2 & (sh_amt > 0.0)
    t[sh_sel] = np.clip(t[sh_sel] - sh_amt[sh_sel], 0.08, 1.0)

    # 11. Grounded object contact shadows & footings at 2x
    apply_object_footings(rid, t, grid, ts, meta, D=D, floor_ok=floor_ok2)

    # 12. Bridges natively at 2x
    # Crack bridge
    cb2 = upsample_mask_exact(C.px("crack_bridge"), D)
    if np.any(cb2):
        x0, y0, x1, y1 = bi._bbox(C.px("crack_bridge"))
        lx = wx - float(x0)
        w = float(x1 - x0)
        paint_brick_grid(
            rid, t, cb2, wx, wy, bw=10.0, bh=5.5, north=np.ones_like(cb2), seed=217.0, D=D,
            ramp=S, base_t=0.78, mortar_t=0.58, corner_t=0.40, bevel_up=0.18, bevel_dn=0.12,
        )
        curb = np.minimum(lx, w - 1.0 - lx)
        parapet = cb2 & (curb < 4.0)
        pt = np.where(curb < 0.85, 0.18, np.where(curb >= 3.1, 0.40, np.where(lx < 4.0, 0.84, 0.62)))
        pt = np.where((curb >= 1.4) & (curb < 2.9) & (((wy - y0) % 9.0) < 0.8), 0.36, pt)
        rid[parapet] = S; t[parapet] = pt[parapet]
        # Bevelled stone abutment end caps tying the curved road into the bridge parapets
        dist_end = np.minimum(np.abs(wy - float(y0)), np.abs(wy - float(y1)))
        cap_m = (dist_end <= 4.0) & (lx >= -1.0) & (lx < w + 1.0) & ((lx < 4.5) | (lx >= w - 4.5)) & (cb2 | mm2)
        cap_top = (np.abs(wy - (y0 - 3.5)) < 1.0) | (np.abs(wy - (y1 - 3.5)) < 1.0)
        rid[cap_m] = S
        t[cap_m] = np.where(cap_top[cap_m], 0.82, np.where(lx[cap_m] < 4.5, 0.64, 0.42))

    # Rope bridge
    rb2 = upsample_mask_exact(C.px("rope_bridge"), D)
    if np.any(rb2):
        x0, y0, x1, y1 = bi._bbox(C.px("rope_bridge"))
        ly = wy - float(y0); h = float(y1 - y0)
        inset_t, inset_b = 5.0, 4.0
        deck = rb2 & (ly >= inset_t) & (ly < h - inset_b)
        rid[rb2 & ~deck] = sky_rid[rb2 & ~deck]; t[rb2 & ~deck] = sky_t[rb2 & ~deck]
        ph = hash2(np.floor(wx / 5.0), 1.0, 1021.0)
        pt = 0.62 + (ph - 0.5) * 0.18 + (vnoise(wx, wy * 0.5, 2.5, 1023.0) - 0.5) * 0.08
        pt = np.where((wx % 5.0) < 0.55, 0.20, pt)
        pt = np.where(ly < inset_t + 1.0, pt + 0.16, pt)
        pt = np.where(ly >= h - inset_b - 1.0, 0.20, pt)
        rid[deck] = DIRT; t[deck] = np.clip(pt[deck], 0.16, 0.88)
        under = rb2 & (ly >= h - inset_b) & (ly < h - inset_b + 2.0)
        rid[under] = S; t[under] = 0.18
        rope = rb2 & (((ly >= inset_t - 2.3) & (ly < inset_t - 1.2)) | ((ly >= h - inset_b + 0.8) & (ly < h - inset_b + 1.9))) & (((np.floor(wx) + np.floor(wy)) % 4) != 0)
        rid[rope] = DIRT; t[rope] = 0.78
        post = rb2 & (((wx - x0) % 16.0) < 2.0) & (((ly >= inset_t - 3.0) & (ly < inset_t)) | ((ly >= h - inset_b) & (ly < h - inset_b + 3.0)))
        rid[post] = S; t[post] = 0.22
        for px_p in (x0 + 1, x0 + (x1 - x0) // 2):
            for py_p in (y0 + int(inset_t) - 1, y1 - int(inset_b)):
                pf = rb2 & (np.abs(wx - px_p) <= 2.2) & (np.abs(wy - py_p) <= 3.2)
                rid[pf] = S; t[pf] = np.where((wx[pf] <= px_p) & (wy[pf] < py_p + 2.0), 0.64, 0.20)

    # Launch bridge
    lb2 = upsample_mask_exact(C.px("launch_bridge"), D)
    if np.any(lb2):
        x0, y0, x1, y1 = bi._bbox(C.px("launch_bridge"))
        ly = wy - float(y0); h = float(y1 - y0)
        inset = 3.0
        deck = lb2 & (ly >= inset) & (ly < h - 4.0)
        rid[lb2 & ~deck] = sky_rid[lb2 & ~deck]; t[lb2 & ~deck] = sky_t[lb2 & ~deck]
        paint_brick_grid(
            rid, t, deck, wx, wy, bw=16.0, bh=10.0, seed=1031.0, stagger=0.0, row_jitter=0.0, D=D,
            ramp=S, base_t=0.72, mortar_t=0.46, corner_t=0.34, bevel_up=0.16, bevel_dn=0.10,
        )
        mid = (h - 4.0 + inset) * 0.5
        rid[deck & (np.abs(ly - mid) < 0.7)] = GLOW; t[deck & (np.abs(ly - mid) < 0.7)] = 0.80
        rid[deck & (np.abs(ly - (mid - 1.0)) < 0.7)] = GLOW; t[deck & (np.abs(ly - (mid - 1.0)) < 0.7)] = 0.96
        rid[deck & (np.abs(ly - (mid + 1.0)) < 0.7)] = GLOW; t[deck & (np.abs(ly - (mid + 1.0)) < 0.7)] = 0.62
        drop = lb2 & (ly >= h - 4.0) & (ly < h - 2.0)
        rid[drop] = S; t[drop] = 0.34

    # 13. Cliff rim lips around open sky (1 world px = 2 art px)
    land_nb = land2 & ~bridge2
    up1 = bi.shift(open2, D, 0) | bi.shift(open2, 1, 0)
    lt1 = bi.shift(open2, 0, D) | bi.shift(open2, 0, 1)
    rt1 = bi.shift(open2, 0, -D) | bi.shift(open2, 0, -1)
    north_lip = land_nb & up1
    rid[north_lip] = S; t[north_lip] = np.where(warm_2d[north_lip] > 0.55, 0.60, 0.42)
    west_lip = land_nb & lt1 & ~up1
    rid[west_lip] = np.where(warm_2d[west_lip] > 0.6, GLOW, DIRT)
    t[west_lip] = np.where(warm_2d[west_lip] > 0.6, 0.44, np.where(warm_2d[west_lip] > 0.35, 0.54, 0.38))
    east_lip = land_nb & rt1 & ~up1
    rid[east_lip] = S; t[east_lip] = 0.18

    # 14. Native 2x cliff skirt, vines, waterfall & river spring
    _paint_skirt_and_waterfall_2x(rid, t, C, open2, land2, wat2, bridge2, walk2, wx, wy)

    masks = {
        "open": open2,
        "land": land2,
        "water": wat2,
        "wall": wall2,
        "bridge": bridge2,
        "main_road": mm2,
        "side_road": sm2,
        "plaza": plaza2,
        "lawn": lawn2,
    }
    return rid, t, masks
