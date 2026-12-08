"""Bell Isle beacon footings (D5_BEACON, 2026-12-05; Marwan: "the beacons are out of place, they don't blend in
properly with the floors they are standing on").

Each beacon (kind "beacon" in the room JSON's interactables) gets a footing painted into the ground around its base,
matched to what it stands on:
- on a road or paving: an apron of older, larger, darker flagstones set into the road, worn and broken at its edge
  (missing stones show the road beneath), moss in the seams near the plinth;
- on lawn: a ring of half-sunk flags in the turf, some gone to bare soil, roots reaching out from the plinth's foot,
  moss creeping up, grass tufts over the stones' rim.
Both get a tight contact shadow hugging the plinth (the art's bottom course is 36 px wide, 4 px tall, on the beacon's
ground point). Nothing is hard-coded: positions come from the room JSON, the surface from the painted road masks.
The plinth geometry matches tools/epic/themes/props/beacon_bell.py (tier 1: x -18..17, y -4..-1).
"""
from __future__ import annotations

from typing import Any

import numpy as np

from .kit import IX, hash01_grid

F32 = np.float32
PLINTH_X0, PLINTH_X1, PLINTH_Y0 = -19, 18, -5  # tier 1's outline box, relative to the beacon's ground point


def beacons(meta: dict[str, Any]) -> list[tuple[float, float]]:
    out: list[tuple[float, float]] = []
    for it in meta.get("interactables", []) or []:
        if it.get("kind") == "beacon" and isinstance(it.get("pos"), list):
            out.append((float(it["pos"][0]), float(it["pos"][1])))
    return out


def near_beacon(meta: dict[str, Any], x: float, y: float, r: float = 8.0) -> bool:
    return any(abs(bx - x) <= r and abs(by - y) <= r for bx, by in beacons(meta))


def _voronoi(X: np.ndarray, Y: np.ndarray, sx: float, sy: float, seed: int):
    """Jittered-grid Voronoi: nearest-cell id and the gap to the second nearest (small = a seam)."""
    gx = np.floor(X / sx).astype(np.int64)
    gy = np.floor(Y / sy).astype(np.int64)
    d1 = np.full(X.shape, 1e9, F32)
    d2 = np.full(X.shape, 1e9, F32)
    ida = np.zeros(X.shape, np.int64)
    idb = np.zeros(X.shape, np.int64)
    pxs = np.zeros(X.shape, F32)
    pys = np.zeros(X.shape, F32)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            cx = gx + ox
            cy = gy + oy
            jx = (hash01_grid(cx, cy, seed) * 0.8 + 0.1) * sx
            jy = (hash01_grid(cx, cy, seed + 1) * 0.8 + 0.1) * sy
            px_ = cx * sx + jx
            py_ = cy * sy + jy
            d = np.hypot((X - px_) / sx * 8.0, (Y - py_) / sy * 8.0).astype(F32)
            closer = d < d1
            d2 = np.where(closer, d1, np.minimum(d2, d))
            ida = np.where(closer, cx, ida)
            idb = np.where(closer, cy, idb)
            pxs = np.where(closer, px_, pxs)
            pys = np.where(closer, py_, pys)
            d1 = np.where(closer, d, d1)
    return ida, idb, d2 - d1, pxs, pys


def paint_footings(C: Any, meta: dict[str, Any]) -> np.ndarray:
    """Paints every beacon's footing into C.buf. Returns the mask of stone pixels laid (kept out of lawn tufts)."""
    laid = np.zeros((C.H, C.W), bool)
    road_all = C.main_road | C.side_road | C.px("court_paving")
    ok_all = C.land & ~C.wall & ~C.water_t & ~C.bridge
    for k, (bx, by) in enumerate(beacons(meta)):
        cx, cy = int(round(bx)), int(round(by))
        x0, x1 = max(0, cx - 44), min(C.W, cx + 45)
        y0, y1 = max(0, cy - 32), min(C.H, cy + 30)
        if x1 <= x0 or y1 <= y0:
            continue
        X = (np.arange(x0, x1, dtype=F32)[None, :] - cx) + 0.5
        Y = (np.arange(y0, y1, dtype=F32)[:, None] - cy) + 0.5
        X = np.broadcast_to(X, (y1 - y0, x1 - x0))
        Y = np.broadcast_to(Y, (y1 - y0, x1 - x0))
        sub = C.buf[y0:y1, x0:x1]
        bg = C.bg[y0:y1, x0:x1]
        ok = ok_all[y0:y1, x0:x1]
        road = road_all[y0:y1, x0:x1]
        seed = 7100 + 31 * k
        road_d = _dilate(road, 2)
        laid_p, in_p, st_p = _lay(sub, X, Y, bg, ok & road_d, True, k, seed) if np.any(road_d) else (road_d & False,) * 3
        laid_l, in_l, st_l = _lay(sub, X, Y, bg, ok & ~road_d, False, k, seed + 17)
        inside = in_p | in_l
        laid[y0:y1, x0:x1] |= laid_p | laid_l
        _contact_shadow(sub, X, Y, bg, ok, road_d)
        _roots(sub, X, Y, ok & ~inside & ~road_d, seed)
        _rim_tufts(sub, X, Y, in_l, st_l, ok & ~road_d, bg, seed, False)
    return laid


def _dilate(m: np.ndarray, r: int) -> np.ndarray:
    out = m.copy()
    for _ in range(r):
        o = out.copy()
        o[1:, :] |= out[:-1, :]
        o[:-1, :] |= out[1:, :]
        o[:, 1:] |= out[:, :-1]
        o[:, :-1] |= out[:, 1:]
        out = o
    return out


def _lay(sub: np.ndarray, X: np.ndarray, Y: np.ndarray, bg: np.ndarray, ok: np.ndarray, paved: bool, k: int,
         seed: int):
    """Lays one footing pattern inside `ok`: old paving (paved) or sunk flags in turf. Returns (laid, inside, stone)."""
    # Apron: an uneven oval round the plinth (its top half hides behind the plinth), edge jittered per angle.
    rx, ry = (31.0, 18.0) if paved else (26.0, 14.0)
    ang = np.arctan2(Y + 5.0, X)
    wob = (np.sin(ang * 3.0 + k * 1.7) * 0.10 + np.sin(ang * 7.0 + k) * 0.06
           + (hash01_grid(np.floor((ang + 4.0) * 5.0).astype(np.int64), np.int64(k), seed + 9) - 0.5) * 0.16)
    e = (X / rx) ** 2 + ((Y + 5.0) / ry) ** 2
    inside = (e < 1.0 + wob) & ok
    # Flagstones laid in courses (running bond), big old stones on a road (12 x 7), smaller sunk ones in turf
    # (9 x 6, with turf between them instead of mortar).
    sx, rh = (12, 7) if paved else (9, 6)
    Xi = (X + 200.0).astype(np.int64)
    Yi = (Y + 200.0).astype(np.int64)
    row = Yi // rh
    off = (row % 2) * (sx // 2) + (hash01_grid(row, np.int64(seed), seed + 2) * 3).astype(np.int64)
    col_i = (Xi + off) // sx
    lx = (Xi + off) % sx
    ly = Yi % rh
    h = hash01_grid(col_i, row, seed + 3)
    h2 = hash01_grid(col_i, row, seed + 5)
    scx = (col_i * sx - off + sx / 2.0) - 200.0
    scy = (row * rh + rh / 2.0) - 200.0
    ce = (scx / rx) ** 2 + ((scy + 5.0) / ry) ** 2  # the stone's own centre, for wear by ring
    gapw = 1 if paved else 2
    seam = (lx < gapw) | (ly < gapw)
    corner = ((lx == gapw) | (lx == sx - 1)) & ((ly == gapw) | (ly == rh - 1)) & (h2 > 0.35)  # worn corners
    seam = seam | corner
    # stones missing toward the rim: the road (or turf) shows; in turf some are bare soil
    missing = ((ce > (0.55 if paved else 0.35)) & (h < (0.30 if paved else 0.45))) | ((ce > 0.72) & (not paved))  # no lone outer slabs in turf
    soil = (missing & (h2 < 0.5)) if not paved else np.zeros_like(missing)
    stone = inside & ~missing & ~seam
    seam_px = inside & ~missing & seam & (paved | (hash01_grid(Xi, Yi, seed + 21) < 0.25))
    # tones: older and darker than the road's cream bond, darker still toward the rim
    worn = ce + (h2 - 0.5) * 0.5
    tone = np.where(worn < 0.45, np.where(h < 0.5, IX["stone"], IX["mauve"]),
                    np.where(worn < 0.85, np.where(h < 0.75, IX["mauve"], IX["dusk"]), IX["dusk"]))
    if not paved:
        tone = np.where(tone == IX["stone"], IX["mauve"], tone)
    # bevel: lit top course edge, shaded bottom edge (moonlight from above-left)
    col = tone.copy()
    top = stone & (ly == gapw)
    bot = stone & (ly == rh - 1)
    col = np.where(top & (tone == IX["mauve"]) & (bg < 0.7), IX["stone"], col)
    col = np.where(top & (tone == IX["dusk"]) & (bg < 0.7), IX["mauve"], col)
    col = np.where(bot & (tone == IX["stone"]), IX["mauve"], col)
    col = np.where(bot & (tone == IX["mauve"]), IX["dusk"], col)
    col = np.where(bot & (tone == IX["dusk"]), IX["night"], col)
    pcx, pcy = scx + 200.0, scy + 200.0
    # cracks: a hairline across a few stones
    crack = stone & (h2 > 0.84) & (np.abs((X - (pcx - 200.0)) * 0.5 - (Y - (pcy - 200.0))) < 0.5)
    col = np.where(crack, IX["night"], col)
    sub[stone] = col[stone]
    # seams: dark, with moss near the plinth and on the turf side
    mossy = (seam_px & (hash01_grid(Xi, Yi, seed + 7) < 0.40)) if not paved else np.zeros_like(seam_px)  # no green over road
    sub[seam_px] = IX["night"]
    sub[mossy] = np.where(bg[mossy] < 0.5, IX["teal"], IX["pine"])
    # moss patches creeping onto stones at the rim
    patch = (stone & (worn > 0.8) & (hash01_grid(Xi // 3, Yi // 3, seed + 11) < 0.22)) if not paved else np.zeros_like(stone)
    sub[patch] = np.where(bg[patch] < 0.45, IX["teal"], IX["pine"])
    # bare soil where a sunk stone is gone (turf only)
    so = inside & soil
    sub[so] = np.where(bg[so] < 0.3, IX["night"], IX["dusk"])
    return stone | seam_px | so, inside, stone


def _contact_shadow(sub: np.ndarray, X: np.ndarray, Y: np.ndarray, bg: np.ndarray, ok: np.ndarray,
                    flush: np.ndarray) -> None:
    """A ragged soft shadow where the bottom course meets the floor: along the front 1-3 px deep, varying column by
    column (no clean line), up the sides 1-2 px, the corners rounded; void at the contact, then night, then a dither."""
    xi = np.floor(X).astype(np.int64)
    yi = np.floor(Y).astype(np.int64)
    depth = 1 + (hash01_grid(xi, np.int64(3), 9301) < 0.55) + (hash01_grid(xi, np.int64(5), 9303) < 0.25)
    depth = np.where((xi <= PLINTH_X0 + 1) | (xi >= PLINTH_X1 - 1), depth - 1, depth)
    depth = np.where(flush, np.minimum(depth, 1), depth)  # on flush paving a 1 px seam (a deep band reads as raised)
    fy = Y - 0.5          # rows below the plinth's last row (y = 0 is its outline row)
    front = (xi > PLINTH_X0) & (xi < PLINTH_X1) & (fy > 0.0) & (fy <= depth.astype(F32)) & ok
    sw = 1 + (hash01_grid(yi, np.int64(7), 9305) < 0.4)
    side_d = np.where(xi <= PLINTH_X0, PLINTH_X0 - xi + 1, np.where(xi >= PLINTH_X1, xi - PLINTH_X1 + 1, 0))
    side = (side_d > 0) & (side_d <= sw) & (yi >= -3) & (yi <= 0) & ok
    first = ((front & (fy <= 1.0)) | (side & (side_d == 1))) & ~(flush & (bg > 0.5))
    rest = (front | side) & ~first
    sub[first] = IX["void"]
    sub[rest & (bg < 0.66)] = IX["night"]
    tail = (xi > PLINTH_X0 + 1) & (xi < PLINTH_X1 - 1) & (np.abs(fy - (depth + 1)) < 0.5) & ok & (bg < 0.3) & ~flush
    sub[tail] = IX["night"]


def _roots(sub: np.ndarray, X: np.ndarray, Y: np.ndarray, turf: np.ndarray, seed: int) -> None:
    """Three or four roots out of the plinth's foot into the turf (the stone has stood here a long time)."""
    h, w = sub.shape
    ox = int(-X[0, 0] + 0.5)
    oy = int(-Y[0, 0] + 0.5)
    starts = [(-19, -2, -1.0, 0.25), (18, -1, 1.0, 0.3), (-12, 0, -0.45, 1.0), (10, 0, 0.5, 1.0)]
    for i, (sx, sy, dx, dy) in enumerate(starts):
        if float(hash01_grid(np.int64(i), np.int64(seed), seed + 13)) < 0.2:
            continue
        x, y = float(sx), float(sy)
        n = 7 + int(float(hash01_grid(np.int64(i), np.int64(seed), seed + 15)) * 7)
        for s in range(n):
            wob = (float(hash01_grid(np.int64(s), np.int64(i + seed), seed + 17)) - 0.5) * 0.9
            x += dx + wob * dy
            y += dy * 0.7 + wob * abs(dx) * 0.6
            px_, py_ = int(round(x)) + ox, int(round(y)) + oy
            if 0 <= px_ < w and 0 <= py_ < h and turf[py_, px_]:
                sub[py_, px_] = IX["plum"] if s < n - 2 else IX["dusk"]
                if s < 3 and 0 <= py_ + 1 < h and turf[py_ + 1, px_]:
                    sub[py_ + 1, px_] = IX["dusk"]


def _rim_tufts(sub: np.ndarray, X: np.ndarray, Y: np.ndarray, inside: np.ndarray, stone: np.ndarray, ok: np.ndarray,
               bg: np.ndarray, seed: int, paved: bool) -> None:
    """Grass blades over the stones' outer edge where the footing meets turf (none on the road side)."""
    h, w = sub.shape
    edge = stone.copy()
    edge[1:-1, 1:-1] &= ~(inside[:-2, 1:-1] & inside[2:, 1:-1] & inside[1:-1, :-2] & inside[1:-1, 2:])
    turfish = np.isin(sub, [IX["jade"], IX["teal"], IX["pine"], IX["lime"]])
    near_turf = np.zeros_like(turfish)
    near_turf[1:-1, 1:-1] = turfish[:-2, 1:-1] | turfish[2:, 1:-1] | turfish[1:-1, :-2] | turfish[1:-1, 2:]
    cand = np.argwhere(edge & near_turf & ok)
    for (yy, xx) in cand:
        if float(hash01_grid(np.int64(xx), np.int64(yy), seed + 19)) > (0.35 if paved else 0.55):
            continue
        for dy, c in ((0, IX["teal"]), (-1, IX["jade"]), (-2, IX["lime"] if bg[yy, xx] < 0.4 else IX["jade"])):
            y2 = yy + dy
            if 0 <= y2 < h and ok[y2, xx]:
                sub[y2, xx] = c
