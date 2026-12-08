"""Bell Isle overworld ground painter (theme id `bell_isle`, used by 1:overworld).

Data-driven: every shape comes from the room's tiles and its `ground_plan` block (road polylines and
widths, features, and per-class tile runs written by docs/fullgame/level_qa/overworld/overhaul/build.py).
No position is hard-coded. The look ports the hand-painted overworld of env_island1.paint_overworld
(sky, cliff skirt, calm lawns, sundial stonework, glasshouse light, river and waterfall) and adds woods,
ledges, hedge, the sundial plaza (paving flush in the lawn), the crack, dressed main roads and packed-earth side roads. No arrows or decals.
The sky, the cliff skirt, the waterfall and the Belfry vista live in bell_isle_sky.py.
"""
from __future__ import annotations

import math
from typing import Any

import numpy as np

from . import bell_isle_beacons as beacon_feet
from . import bell_isle_sky as sky
from .base import ThemePainter, ThemeSpec
from .kit import COOL_IX, IX, LIGHT_IX, SHADE_IX, bayer_grid, fbm_grid, hash01_grid, vnoise_grid

TAU = math.tau
TYPE_CODE = {"void": 0, "pit": 1, "water": 2, "bridge": 3, "wall": 4, "ground": 5, "path": 6,
             "bramble": 5, "cracked": 5, "tide": 2, "phantom": 1}
F32 = np.float32


def _lut(names: list[str]) -> np.ndarray:
    return np.array([IX[n] for n in names], dtype=np.uint8)


def up(m: np.ndarray, ts: int) -> np.ndarray:
    return np.repeat(np.repeat(m, ts, axis=0), ts, axis=1)


def box_blur(a: np.ndarray, r: int) -> np.ndarray:
    if r <= 0:
        return a.astype(F32)
    k = 2 * r + 1
    a = a.astype(F32)
    p = np.pad(a, ((r, r), (0, 0)), mode="edge")
    c = np.vstack([np.zeros((1, a.shape[1]), F32), np.cumsum(p, axis=0, dtype=F32)])
    a = (c[k:] - c[:-k]) / k
    p = np.pad(a, ((0, 0), (r, r)), mode="edge")
    c = np.hstack([np.zeros((a.shape[0], 1), F32), np.cumsum(p, axis=1, dtype=F32)])
    return (c[:, k:] - c[:, :-k]) / k


def dist_lim(mask: np.ndarray, R: int) -> np.ndarray:
    """Approximate distance from each True pixel to the nearest False pixel, capped at R."""
    d = np.where(mask, F32(R), F32(0))
    s2 = F32(1.4142)
    for _ in range(R):
        n = d.copy()
        np.minimum(n[1:], d[:-1] + 1, out=n[1:])
        np.minimum(n[:-1], d[1:] + 1, out=n[:-1])
        np.minimum(n[:, 1:], d[:, :-1] + 1, out=n[:, 1:])
        np.minimum(n[:, :-1], d[:, 1:] + 1, out=n[:, :-1])
        np.minimum(n[1:, 1:], d[:-1, :-1] + s2, out=n[1:, 1:])
        np.minimum(n[1:, :-1], d[:-1, 1:] + s2, out=n[1:, :-1])
        np.minimum(n[:-1, 1:], d[1:, :-1] + s2, out=n[:-1, 1:])
        np.minimum(n[:-1, :-1], d[1:, 1:] + s2, out=n[:-1, :-1])
        d = n
    return d


def run_down(m: np.ndarray) -> np.ndarray:
    """For True pixels: 1 on the bottom edge of a vertical run, counting up."""
    out = np.zeros(m.shape, np.int32)
    cur = np.zeros(m.shape[1], np.int32)
    for y in range(m.shape[0] - 1, -1, -1):
        cur = np.where(m[y], cur + 1, 0)
        out[y] = cur
    return out


def run_up(m: np.ndarray) -> np.ndarray:
    out = np.zeros(m.shape, np.int32)
    cur = np.zeros(m.shape[1], np.int32)
    for y in range(m.shape[0]):
        cur = np.where(m[y], cur + 1, 0)
        out[y] = cur
    return out


def run_right(m: np.ndarray) -> np.ndarray:
    return run_down(m.T).T


def run_left(m: np.ndarray) -> np.ndarray:
    return run_up(m.T).T


def shift(m: np.ndarray, dy: int, dx: int) -> np.ndarray:
    """out[y, x] = m[y - dy, x - dx] (False outside)."""
    H, W = m.shape
    out = np.zeros_like(m)
    ys0, ys1 = max(0, dy), min(H, H + dy)
    xs0, xs1 = max(0, dx), min(W, W + dx)
    out[ys0:ys1, xs0:xs1] = m[ys0 - dy:ys1 - dy, xs0 - dx:xs1 - dx]
    return out


def chaikin(pts: list[list[float]], n: int = 2) -> list[tuple[float, float]]:
    p = [(float(a), float(b)) for a, b in pts]
    for _ in range(n):
        if len(p) < 3:
            break
        q = [p[0]]
        for (x0, y0), (x1, y1) in zip(p, p[1:]):
            q.append((0.75 * x0 + 0.25 * x1, 0.75 * y0 + 0.25 * y1))
            q.append((0.25 * x0 + 0.75 * x1, 0.25 * y0 + 0.75 * y1))
        q.append(p[-1])
        p = q
    return p


def poly_dist(polys: list[list[tuple[float, float]]], H: int, W: int, pad: float) -> np.ndarray:
    d = np.full((H, W), 1e4, F32)
    for pts in polys:
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            bx0, bx1 = max(0, int(min(x0, x1) - pad)), min(W, int(max(x0, x1) + pad) + 1)
            by0, by1 = max(0, int(min(y0, y1) - pad)), min(H, int(max(y0, y1) + pad) + 1)
            if bx1 <= bx0 or by1 <= by0:
                continue
            X = np.arange(bx0, bx1, dtype=F32)[None, :] + 0.5
            Y = np.arange(by0, by1, dtype=F32)[:, None] + 0.5
            vx, vy = x1 - x0, y1 - y0
            L2 = max(1e-6, vx * vx + vy * vy)
            t = np.clip(((X - x0) * vx + (Y - y0) * vy) / L2, 0.0, 1.0)
            dd = np.hypot(X - x0 - t * vx, Y - y0 - t * vy)
            np.minimum(d[by0:by1, bx0:bx1], dd, out=d[by0:by1, bx0:bx1])
    return d


class _Ctx:
    pass


# ------------------------------------------------------------------------------------------------ setup
def _setup(grid: list[list[str]], ts: int, meta: dict[str, Any]) -> _Ctx:
    C = _Ctx()
    plan = meta.get("ground_plan") or {}
    feats = plan.get("features", {})
    h_t, w_t = len(grid), len(grid[0])
    H, W = h_t * ts, w_t * ts
    C.H, C.W, C.ts, C.plan, C.feats = H, W, ts, plan, feats
    C.meta = meta
    C.bg = bayer_grid(H, W)
    C.ix = np.arange(W, dtype=np.int64)[None, :]
    C.iy = np.arange(H, dtype=np.int64)[:, None]
    C.fx = np.arange(W, dtype=F32)[None, :]
    C.fy = np.arange(H, dtype=F32)[:, None]
    C.warm = np.clip(1.0 - C.fx / W, 0.0, 1.0)
    C.moon = tuple(feats.get("moon", [W - 44, 76]))
    TT = np.array([[TYPE_CODE.get(ch, 5) for ch in row] for row in grid], dtype=np.uint8)
    C.TT = TT
    cls_t: dict[str, np.ndarray] = {}
    for name, runs in plan.get("tiles", {}).items():
        m = np.zeros((h_t, w_t), bool)
        for r, c0, c1 in runs:
            if 0 <= r < h_t:
                m[r, max(0, c0):min(w_t, c1 + 1)] = True
        cls_t[name] = m
    C.cls_t = cls_t
    C._px: dict[str, np.ndarray] = {}

    def px(name: str) -> np.ndarray:
        if name not in C._px:
            m = cls_t.get(name)
            C._px[name] = up(m, ts) if m is not None else np.zeros((H, W), bool)
        return C._px[name]

    C.px = px
    C.walk_t = (TT == 5) | (TT == 6)
    C.walk = up(C.walk_t, ts)
    C.wall = up(TT == 4, ts)
    C.water_t = up(TT == 2, ts)
    C.bridge = up(TT == 3, ts)
    open_raw = up((TT == 0) | (TT == 1), ts)
    C.pit_raw = up(TT == 1, ts)
    s = box_blur(box_blur(open_raw, 5), 5)
    n = vnoise_grid(H, W, 9.0, seed=7)
    n2 = vnoise_grid(H, W, 3.0, seed=8)
    thr = 0.5 + (n - 0.5) * 0.35 + (n2 - 0.5) * 0.12
    # The coast is mostly wall tiles (never walkable), so its outline can follow a broad curve.
    sb = box_blur(box_blur(open_raw, 9), 9)
    thr_b = 0.5 + (n - 0.5) * 0.3 + (n2 - 0.5) * 0.14
    near_walk = box_blur(up(C.walk_t, ts), 5) > 0.001
    keep_open = open_raw & ~(s < 0.34) & ~((sb < thr_b) & ~near_walk)
    gain_open = (~open_raw) & C.wall & ((s > thr) | (sb > thr_b))
    # walkable corners round off a little too (a few px at most), so tile steps don't read as steps
    gain_walk = (~open_raw) & C.walk & (s > np.maximum(thr, 0.58))
    if "ledge_rock" in cls_t:  # the little chest rock: a rounded boulder top, not a square
        gain_walk |= up(cls_t["ledge_rock"], ts) & (s > np.maximum(thr, 0.42))
    C.open = (keep_open | gain_open | gain_walk) & ~C.water_t & ~C.bridge
    # The crack follows its drawn outline (jagged rock), never more than 6 px off its tiles.
    cr = feats.get("crack") or {}
    if cr.get("outline_px") and "crack" in cls_t:
        ct = up(cls_t["crack"], ts)
        x0, y0, x1, y1 = _bbox(box_blur(ct, 8) > 0.001)
        pm = np.zeros((H, W), bool)
        pm[y0:y1, x0:x1] = poly_mask(cr["outline_px"], x0, y0, x1, y1)
        zone = box_blur(ct, 8) > 0.001
        cm = clamp_shape(pm, ct, 6)
        near_c = box_blur(ct, 6) > 0.001
        void_px = up(TT == 0, ts)
        C.open = ((C.open & (~near_c | void_px)) | (cm & ~(C.walk & ~near_c))) & ~C.bridge & ~C.water_t
    C.land = ~C.open
    kind = np.full((H, W), sky.K_LAND, np.uint8)
    kind[C.water_t] = sky.K_WATER
    kind[C.bridge] = sky.K_BRIDGE
    C.land_kind = kind
    land_f = C.land.astype(F32)
    C.sky_far = box_blur(land_f, 12) < 0.002
    C.sky_far2 = box_blur(land_f, 1) < 0.002
    C.buf = np.zeros((H, W), np.uint8)
    C.wallvis = np.zeros((H, W), bool)  # pixels drawn as raised walls (for shadows)
    C.vis: dict[str, np.ndarray] = {}
    return C


def poly_mask(pts: list[list[float]], x0: int, y0: int, x1: int, y1: int) -> np.ndarray:
    """Even-odd point-in-polygon for the pixel centres of a window."""
    X = np.arange(x0, x1, dtype=F32)[None, :] + 0.5
    Y = np.arange(y0, y1, dtype=F32)[:, None] + 0.5
    inside = np.zeros((y1 - y0, x1 - x0), bool)
    n = len(pts)
    for i in range(n):
        ax, ay = pts[i]
        bx, by = pts[(i + 1) % n]
        if ay == by:
            continue
        cond = (Y >= min(ay, by)) & (Y < max(ay, by))
        xc = ax + (Y - ay) * (bx - ax) / (by - ay)
        inside ^= cond & (X < xc)
    return inside


def clamp_shape(shape: np.ndarray, tiles: np.ndarray, r: int) -> np.ndarray:
    """A drawn shape, kept within r px of its tile mask's edge (in both directions)."""
    grow = box_blur(tiles, r) > 0.001
    core = box_blur(tiles, r) > 0.999
    return (shape & grow) | core


def _rect_px(C: _Ctx, a: list[int], b: list[int]) -> tuple[int, int, int, int]:
    ts = C.ts
    return a[0] * ts, a[1] * ts, (b[0] + 1) * ts, (b[1] + 1) * ts


# ------------------------------------------------------------------------------------------------ lawn
def paint_lawn(C: _Ctx) -> None:
    H, W, bg, buf, wx = C.H, C.W, C.bg, C.buf, C.warm
    p1 = fbm_grid(H, W, 96.0, seed=101, octaves=3)
    p2 = vnoise_grid(H, W, 44.0, seed=102)
    p3 = vnoise_grid(H, W, 24.0, seed=103)
    g = p1 * 0.55 + p2 * 0.25 + p3 * 0.20
    jade_t = np.clip((g - (0.55 - 0.06 * wx)) / 0.22, 0.0, 1.0)
    jade_t = jade_t * (0.45 + 0.55 * jade_t)
    pine_t = np.clip(((0.40 - 0.03 * wx) - g) / 0.20, 0.0, 1.0)
    pine_t = pine_t * (0.45 + 0.55 * pine_t)
    out = np.full((H, W), IX["teal"], np.uint8)
    out = np.where(jade_t > bg, IX["jade"], out)
    out = np.where(pine_t > bg, IX["pine"], out)
    lime_t = np.clip((g - 0.72) / 0.16, 0.0, 1.0) * np.clip((wx - 0.55) / 0.45, 0.0, 1.0)
    out = np.where((out == IX["jade"]) & (lime_t * 0.55 > bg), IX["lime"], out)
    m = C.land
    buf[m] = out[m]
    C.lawn_g = g


def lawn_details(C: _Ctx) -> None:
    """Sparse tufts and tiny wildflowers on open lawn near its edges (centres stay calm)."""
    H, W, buf = C.H, C.W, C.buf
    lawn = C.lawn_mask
    near = box_blur((~lawn).astype(F32), 10) > 0.02
    shapes = [
        [(0, -1, 0), (1, -2, 0), (1, -1, 1), (2, -1, 2)],
        [(0, -2, 0), (0, -1, 0), (1, -1, 1), (2, -2, 2), (2, -1, 2)],
        [(0, -1, 0), (1, -2, 0), (1, -1, 1), (2, -2, 2), (3, -1, 2)],
    ]
    cell = 20
    jade, pine = IX["jade"], IX["pine"]
    for cy in range(8, H - 8, cell):
        for cx in range(8, W - 8, cell):
            x = cx + int(float(hash01_grid(np.array(cx), np.array(cy), 122)) * (cell - 4))
            y = cy + int(float(hash01_grid(np.array(cx), np.array(cy), 123)) * (cell - 4))
            if not (4 <= x < W - 4 and 4 <= y < H - 4) or not lawn[y, x] or not lawn[y - 2, x]:
                continue
            h = float(hash01_grid(np.array(cx), np.array(cy), 121))
            w_val = 1.0 - x / W
            if h < (0.42 if near[y, x] else 0.10):
                shape = shapes[int(float(hash01_grid(np.array(cx), np.array(cy), 124)) * 3) % 3]
                base = int(buf[y, x])
                lit = IX["lime"] if (base == jade and w_val > 0.45) else (jade if base != pine else IX["teal"])
                mid = jade if base == jade else IX["teal"]
                sh = IX["teal"] if base == jade else pine
                for dx, dy, role in shape:
                    if lawn[y + dy, x + dx]:
                        buf[y + dy, x + dx] = (lit, mid, sh)[role]
            elif near[y, x] and h > 0.90:
                pick = int(float(hash01_grid(np.array(cx), np.array(cy), 125)) * 3) % 3
                fl = IX[("rose", "gold", "cream")[pick]] if w_val > 0.52 else IX[("ice", "sky", "rose")[pick]]
                buf[y, x] = fl
                if lawn[y + 1, x]:
                    buf[y + 1, x] = pine
                if lawn[y + 1, x + 2] and lawn[y + 2, x + 2]:
                    buf[y + 1, x + 2] = fl
                    buf[y + 2, x + 2] = pine


# ------------------------------------------------------------------------------------------------ roads
def paint_roads(C: _Ctx) -> None:
    H, W, bg, buf = C.H, C.W, C.bg, C.buf
    widths = C.plan.get("road_widths_px", {"main": 36, "side": 28})
    floor_ok = C.land & ~C.wall & ~C.water_t & ~C.bridge
    side = [chaikin(p) for p in C.plan.get("side_roads", {}).values()]
    main = [chaikin(p) for p in C.plan.get("main_roads", {}).values()]
    ws, wm = float(widths.get("side", 28)) / 2.0, float(widths.get("main", 36)) / 2.0
    X, Y = C.ix, C.iy
    # ---- side roads: packed earth with loose setts, edges that fray into the grass
    ds = poly_dist(side, H, W, ws + 6)
    wob = (vnoise_grid(H, W, 7.0, seed=211) - 0.5) * 4.0
    sm = (ds <= ws - 1.0 + wob) & floor_ok
    pf = fbm_grid(H, W, 18.0, seed=212, octaves=2)
    earth = np.where(pf > 0.56, np.where(bg < 0.55, IX["mauve"], IX["plum"]), IX["plum"])
    earth = np.where((pf < 0.40) & (bg < 0.45), IX["dusk"], earth)
    edge = ds > ws - 3.5 + wob
    earth = np.where(edge & (bg < 0.5), IX["dusk"], earth)
    # loose setts: small rounded stones scattered more densely in the middle
    cx_ = (X // 7) * 7 + 2 + (hash01_grid(X // 7, Y // 6, 214) * 3).astype(np.int64)
    cy_ = (Y // 6) * 6 + 2 + (hash01_grid(X // 7, Y // 6, 215) * 2).astype(np.int64)
    hs = hash01_grid(X // 7, Y // 6, 216)
    on_sett = (np.abs(X - cx_) <= 1) & (np.abs(Y - cy_) <= 0) | ((X == cx_) & (Y == cy_ + 1))
    sett_p = np.where(ds < ws * 0.55, 0.42, 0.16)
    sett = on_sett & (hs < sett_p) & (ds < ws - 3)
    top = (Y == cy_) & (X <= cx_)
    sett_c = np.where(top, np.where(C.warm > 0.45, IX["stone"], IX["mauve"]), np.where(Y == cy_ + 1, IX["dusk"], IX["mauve"]))
    earth = np.where(sett, sett_c, earth)
    buf[sm] = earth[sm]
    C.side_road = sm
    # ---- main roads: pale dressed paving with a kerb
    dm = poly_dist(main, H, W, wm + 4)
    mm = (dm <= wm) & floor_ok
    row = Y // 7
    off = (row * 5) % 11
    sx = (X + off) % 11
    sy = Y % 7
    slab = hash01_grid((X + off) // 11, row, 217)
    pav = np.where(slab < 0.12, IX["cream"], IX["stone"])
    pav = np.where(slab > 0.82, IX["mauve"], pav)
    seam = (sx == 0) | (sy == 0)
    pav = np.where(seam, IX["mauve"], pav)
    pav = np.where((sy == 1) & ~seam & (slab < 0.5) & (C.warm > 0.35), np.where(bg < 0.5, IX["cream"], pav), pav)
    wear = fbm_grid(H, W, 30.0, seed=218, octaves=2)
    pav = np.where(~seam & (wear < 0.32) & (bg < 0.35), IX["mauve"], pav)
    kerb = dm > wm - 3.0
    kj = ((X + Y) // 1) % 9 == 0
    kerb_c = np.where(dm > wm - 1.0, IX["dusk"], np.where(kj, IX["dusk"], IX["mauve"]))
    kerb_c = np.where((dm > wm - 3.0) & (dm <= wm - 2.0), IX["stone"], kerb_c)
    pav = np.where(kerb, kerb_c, pav)
    buf[mm] = pav[mm]
    C.main_road = mm
    C.main_d = dm
    # piers: the road meets the river with heavy coping
    near_w = box_blur(C.water_t.astype(F32), 3) > 0.01
    pier = mm & near_w
    buf[pier] = np.where(box_blur(C.water_t.astype(F32), 1)[pier] > 0.01, IX["dusk"], IX["stone"])


# ------------------------------------------------------------------------------------------------ discs
def _disc(C: _Ctx, cx: float, cy: float, r: float, mask_ok: np.ndarray, rim: bool = True) -> None:
    buf, bg = C.buf, C.bg
    x0, x1 = max(0, int(cx - r - 2)), min(C.W, int(cx + r + 3))
    y0, y1 = max(0, int(cy - r - 2)), min(C.H, int(cy + r + 3))
    X = np.arange(x0, x1, dtype=F32)[None, :] + 0.5 - cx
    Y = np.arange(y0, y1, dtype=F32)[:, None] + 0.5 - cy
    d = np.hypot(X, Y)
    th = np.arctan2(Y, X) % TAU
    ring_i = np.floor(d / 6.0)
    n = np.maximum(6.0, np.round(TAU * (ring_i * 6.0 + 3.0) / 10.0))
    step = TAU / n
    th_s = (th + ring_i * 0.5) % TAU
    si = np.floor(th_s / step)
    seam = ((d % 6.0) < 1.0) | ((th_s % step) * d < 0.8)
    hs = hash01_grid(si.astype(np.int64), ring_i.astype(np.int64), 331)
    col = np.where(hs < 0.25, IX["cream"], IX["stone"])
    col = np.where(seam, IX["mauve"], col)
    if rim:
        rr = d - (r - 3.0)
        lit = (X + Y) < 0
        col = np.where(rr >= 0, np.where(rr < 1.0, np.where(lit, IX["cream"], IX["stone"]),
                                         np.where(rr < 2.2, np.where(lit, IX["mauve"], IX["dusk"]), IX["dusk"])), col)
        col = np.where((d > r - 0.6) & ~lit, IX["night"], col)
    m = (d <= r) & mask_ok[y0:y1, x0:x1]
    buf[y0:y1, x0:x1][m] = col[m]


def paint_discs(C: _Ctx) -> None:
    F = C.feats
    ok = C.land & ~C.wall & ~C.water_t & ~C.bridge
    for _, pos in (F.get("beacon_terraces") or {}).items():
        if beacon_feet.near_beacon(C.meta, pos[0], pos[1]):
            continue  # a beacon stands here: its footing is painted to its ground (bell_isle_beacons, D5)
        _disc(C, pos[0], pos[1], 18.0, ok)
    ap = F.get("telescope_apron")
    if ap:
        _disc(C, ap["centre"][0], ap["centre"][1], float(ap.get("radius", 20)), ok)
    lp = F.get("launch_pad")
    if lp:
        pad = C.px("launch_pad")
        buf, bg = C.buf, C.bg
        x0, y0, x1, y1 = _bbox(pad)
        if x1 > x0:
            sub = buf[y0:y1, x0:x1]
            X = C.ix[:, x0:x1]
            Y = C.iy[y0:y1]
            seam = ((X % 12) == 0) | ((Y % 8) == 0)
            col = np.where(seam, IX["mauve"], np.where(hash01_grid(X // 12, Y // 8, 341) < 0.3, IX["cream"], IX["stone"]))
            m = pad[y0:y1, x0:x1]
            sub[m] = col[m]
        cx, cy = lp["compass"]
        _compass(C, cx, cy, 20.0)


def _bbox(m: np.ndarray) -> tuple[int, int, int, int]:
    ys = np.nonzero(m.any(axis=1))[0]
    xs = np.nonzero(m.any(axis=0))[0]
    if ys.size == 0:
        return 0, 0, 0, 0
    return int(xs[0]), int(ys[0]), int(xs[-1]) + 1, int(ys[-1]) + 1


def _compass(C: _Ctx, cx: float, cy: float, r: float) -> None:
    buf = C.buf
    x0, x1, y0, y1 = int(cx - r - 1), int(cx + r + 2), int(cy - r - 1), int(cy + r + 2)
    X = np.arange(x0, x1, dtype=F32)[None, :] + 0.5 - cx
    Y = np.arange(y0, y1, dtype=F32)[:, None] + 0.5 - cy
    d = np.hypot(X, Y)
    sub = buf[y0:y1, x0:x1]
    col = sub.copy()
    col = np.where(np.abs(d - (r - 2)) <= 1.0, np.where(X < 0, IX["gold"], IX["apricot"]), col)
    ax, ay = np.abs(X), np.abs(Y)
    card = ((ax <= 2.6 * (1 - ay / 15.0)) & (ay < 15)) | ((ay <= 2.6 * (1 - ax / 15.0)) & (ax < 15))
    col = np.where(card, np.where((X < 0) | (Y < 0), IX["gold"], IX["apricot"]), col)
    col = np.where(d < 2.0, IX["cream"], col)
    m = d <= r
    sub[m] = col[m]


# ------------------------------------------------------------------------------------------------ bowl
def paint_bowl(C: _Ctx) -> None:
    """The sundial plaza: a round paved floor set flush in open lawn (Marwan's demo play-test, 2026-11-30: no walls,
    rim, stairs or outlines round it; the lawn painter fills everything outside the disc)."""
    f = C.feats.get("bowl")
    if not f:
        return
    buf, bg = C.buf, C.bg
    cx, cy = float(f["centre"][0]), float(f["centre"][1])
    R1 = float(f.get("paving_r", 100))
    sd = C.feats.get("sundial", {})
    x0, x1 = max(0, int(cx - R1 - 30)), min(C.W, int(cx + R1 + 30))
    y0, y1 = max(0, int(cy - R1 - 30)), min(C.H, int(cy + R1 + 30))
    X = np.arange(x0, x1, dtype=F32)[None, :] + 0.5 - cx
    Y = np.arange(y0, y1, dtype=F32)[:, None] + 0.5 - cy
    rr = np.hypot(X, Y)
    th = np.arctan2(Y, X)
    win = (slice(y0, y1), slice(x0, x1))
    pav = C.px("bowl_paving")[win]
    Rin = R1 + 3.0  # a true circle: the paving tiles' stepped edge never shows
    walk = C.walk[win]
    land = C.land[win]
    floor = (rr < Rin) & (pav | walk) & land
    sub = buf[win]
    bgw = bg[win]
    # ---- floor: radial stone slabs, the sundial's brass hour ring and its sunburst mosaic
    mr = 24.0
    brass_r = float(sd.get("radius", R1 - 10))
    d, dx, dy = rr, X, Y
    th2 = th % TAU
    ring_i = np.floor((d - mr) / 10.0)
    n_sl = np.maximum(12.0, np.round(TAU * (mr + ring_i * 10.0 + 5.0) / 16.0))
    step = TAU / n_sl
    ang_off = (ring_i * 0.43) % step
    th_s = (th2 + ang_off) % TAU
    si = np.floor(th_s / step)
    ri, sii = ring_i.astype(np.int64), si.astype(np.int64)
    radial_seam = ((d - mr) % 10.0) < 1.0
    ang_seam = (th_s % step) * d < 0.75
    base = np.where((dy > 6) & (hash01_grid(sii, ri, 41) < 0.16), IX["mauve"], IX["stone"])
    col = np.where(radial_seam | ang_seam, SHADE_IX[base], base)
    lipl = (dx < 12) & (((d - mr) % 10.0) < 2.0) & (hash01_grid(sii, ri, 87) < 0.45) & ~(radial_seam | ang_seam)
    col = np.where(lipl, np.where(base == IX["stone"], IX["cream"], IX["stone"]), col)
    # hour ring: a worn groove cut in the slabs, not a brass band (Marwan's play-test, 2026-11-30: the gold and
    # coral bands read as rings drawn over the whole plaza). Four cardinal studs keep a little brass; the hour
    # ticks are pale stone. No accent ring.
    groove = np.abs(d - brass_r) <= 1.0
    col = np.where(groove, np.where(d < brass_r, SHADE_IX[base], IX["mauve"]), col)
    k24 = np.round(th2 / (TAU / 24.0)) % 24
    ang24 = k24 * TAU / 24.0
    s_h = d - brass_r
    t_h = d * ((th2 - ang24 + math.pi) % TAU - math.pi)
    qm = np.abs(s_h) / 3.6 + np.abs(t_h) / 2.4
    big = (k24 % 6 == 0) & (qm <= 1.0)
    col = np.where(big, np.where(qm < 0.45, IX["gold"], np.where(dx <= 0, IX["cream"], IX["stone"])), col)
    small = (k24 % 6 != 0) & (k24 % 2 == 0) & (np.abs(s_h) <= 2.2) & (np.abs(t_h) <= 0.6)
    col = np.where(small, np.where(dx < 0, IX["cream"], IX["stone"]), col)
    # sunburst mosaic
    mos = np.where(d < 2.2, IX["cream"], np.where(d < 4.2, IX["gold"], np.where(d < 5.4, IX["coral"],
                   np.where(hash01_grid(C.ix[:, x0:x1], C.iy[y0:y1], 31) < 0.72, IX["stone"], IX["rose"]))))
    for k in range(4):
        a = k * math.pi / 2.0 - math.pi / 2.0
        s_r = dx * math.cos(a) + dy * math.sin(a)
        t_r = -dx * math.sin(a) + dy * math.cos(a)
        half = 4.2 * (1.0 - s_r / 18.0)
        inr = (s_r > 3.0) & (np.abs(t_r) < half) & (d >= 5.4)
        rc = np.where(np.abs(t_r) > half - 0.85, IX["coral"], np.where(t_r < 0, np.where((np.abs(t_r) < 0.85) & (s_r < 14), IX["cream"], IX["gold"]), IX["apricot"]))
        mos = np.where(inr, rc, mos)
    for k in range(4):
        a = math.pi / 4.0 + k * math.pi / 2.0
        s_r = dx * math.cos(a) + dy * math.sin(a)
        t_r = -dx * math.sin(a) + dy * math.cos(a)
        half = 3.0 * (1.0 - s_r / 13.5)
        inr = (s_r > 3.0) & (np.abs(t_r) < half) & (d >= 5.4)
        mos = np.where(inr, np.where(np.abs(t_r) > half - 0.8, IX["wine"], np.where(t_r < 0, IX["rose"], IX["coral"])), mos)
    # the lantern's bed: a dark socket at the heart of the sunburst so the fallen gold lantern stands out on it
    # (Gemini review 2026-12-01, batch_A: the gold lantern sat on the same gold sunburst)
    mos = np.where(d < 8.5, np.where(d < 7.0, IX["night"], IX["dusk"]), mos)
    kk = ((th2 / TAU) * 72).astype(np.int64)
    band = np.where(d >= mr - 1.2, IX["mauve"], np.where(kk % 6 == 0, IX["gold"],
                    np.where((kk + (d > mr - 2.3)) % 2 == 1, IX["cream"], IX["rose"])))
    mos = np.where(d >= mr - 3.4, band, np.where(d >= mr - 4.4, IX["coral"], mos))
    col = np.where(d < mr, mos, col)
    sub[floor] = col[floor]
    # gnomon shadow falling east-south-east onto the floor
    g = sd.get("gnomon")
    if g:
        gx, gy = float(g[0]) - x0, float(g[1]) - y0
        Xl = X + cx - x0
        Yl = Y + cy - y0
        ux, uy = 0.92, 0.39
        s = (Xl - gx) * ux + (Yl - gy) * uy
        t = -(Xl - gx) * uy + (Yl - gy) * ux
        sh = (s > 2) & (s < 44) & (np.abs(t) < 3.2 * (1 - s / 48.0)) & floor
        sh &= bgw < np.clip(1.15 - s / 44.0, 0.2, 1.0)
        sub[sh] = SHADE_IX[sub[sh]]
    C.bowl_floor = np.zeros((C.H, C.W), bool)
    C.bowl_floor[win] = floor


# ------------------------------------------------------------------------------------------------ floors
def _flag_paving(C: _Ctx, m: np.ndarray, sw: int = 16, sh: int = 12, seed: int = 351) -> None:
    if not np.any(m):
        return
    buf, bg = C.buf, C.bg
    X, Y = C.ix, C.iy
    row = Y // sh
    off = (row % 2) * (sw // 2)
    sx = (X + off) % sw
    sy = Y % sh
    h = hash01_grid((X + off) // sw, row, seed)
    col = np.where(h < 0.10, IX["cream"], np.where(h > 0.78, IX["mauve"], IX["stone"]))
    col = np.where((sx == 0) | (sy == 0), IX["mauve"], col)
    col = np.where((sy == 1) & (sx > 1) & (h < 0.45) & (C.warm > 0.4), IX["cream"], col)
    buf[m] = col[m]


def paint_floors(C: _Ctx) -> None:
    buf, bg = C.buf, C.bg
    X, Y = C.ix, C.iy
    land = C.land
    court = (C.px("court_paving") | C.px("tower_arch")) & land
    _flag_paving(C, court)
    # glasshouse floor: calm dark flagstones so the stained-glass light shines
    gf = C.px("glass_floor") & land
    if np.any(gf):
        gx0, gy0, _, _ = _bbox(gf)
        cx_ = (X - gx0) // 12
        cy_ = (Y - gy0) // 12
        rx, ry = (X - gx0) % 12, (Y - gy0) % 12
        hg = hash01_grid(cx_, cy_, 502)
        col = np.where((rx == 0) | (ry == 0), IX["night"], np.where(hg < 0.72, IX["plum"], IX["dusk"]))
        col = np.where(((rx == 1) | (ry == 1)) & (rx > 0) & (ry > 0) & (hg < 0.4), IX["mauve"], col)
        moss = (fbm_grid(C.H, C.W, 11.0, seed=505, octaves=2) > 0.68) & (ry > 0) & (rx > 0)
        col = np.where(moss, np.where(bg < 0.55, IX["teal"], IX["pine"]), col)
        buf[gf] = col[gf]
        _glass_shafts(C, gf)
    # shed floor: boards
    sf = (C.px("shed_floor") | C.px("shed_door")) & land
    col = np.where((Y % 4) == 0, IX["night"], np.where(hash01_grid(X // 9, Y // 4, 611) < 0.4, IX["wine"], IX["plum"]))
    buf[sf] = col[sf]
    # the Foundry stair: treads going down off the island
    fs = C.px("foundry_stair") & land
    if np.any(fs):
        _, sy0, _, sy1 = _bbox(fs)
        k = (Y - sy0) // 5
        r5 = (Y - sy0) % 5
        lvl = np.clip(3 - k // 3, 1, 3)
        tread = _lut(["night", "dusk", "mauve", "stone"])[lvl]
        col = np.where(r5 >= 3, np.where(r5 == 4, IX["night"], IX["dusk"]), tread)
        col = np.where((r5 == 0) & (lvl >= 2), IX["cream"], col)
        col = np.broadcast_to(col, (C.H, C.W))
        buf[fs] = col[fs]
    paint_discs(C)
    paint_trial_ring(C)


def _glass_shafts(C: _Ctx, gf: np.ndarray) -> None:
    buf, bg = C.buf, C.bg
    g = C.feats.get("glasshouse", {})
    rx0, ry0, rw, rh = g.get("rect_px", list(_bbox(gf)))
    panes = [("coral", "apricot"), ("apricot", "gold"), ("rose", "cream"), ("gold", "cream"),
             ("sky", "ice"), ("jade", "lime"), ("coral", "gold")]
    n = max(3, int((rw - 24) // 24))
    for i in range(n):
        px0 = rx0 + 14 + i * ((rw - 28) / max(1, n - 1)) - 8
        pw = 14 + (i % 3 == 1) * 4
        ph = 34 + (i * 7) % 9
        oc, ic = panes[i % len(panes)]
        x0, x1 = int(px0), int(px0 + pw + ph * 1.25 + 2)
        y0, y1 = int(ry0 + 10), int(ry0 + 10 + ph)
        X = np.arange(x0, x1, dtype=F32)[None, :]
        Y = np.arange(y0, y1, dtype=F32)[:, None]
        dyy = Y - y0
        dxx = X - px0 - np.round(dyy * 1.25)
        u = (dxx + 0.5) / pw - 0.5
        v = (dyy + 0.5) / ph - 0.5
        dc = np.hypot(u * 2.0, v * 2.0)
        b = bg[y0:y1, x0:x1]
        m = gf[y0:y1, x0:x1]
        inner = (dc < 0.56) & (b < 0.82) & m
        outer = (dc >= 0.56) & (dc < 0.96) & (b < 0.58 * (1.0 - (dc - 0.56) / 0.44)) & m
        sub = buf[y0:y1, x0:x1]
        sub[outer] = IX[oc]
        sub[inner] = IX[ic]


def paint_trial_ring(C: _Ctx) -> None:
    f = C.feats.get("trial_ring")
    if not f:
        return
    buf, bg = C.buf, C.bg
    cx, cy = float(f["centre"][0]), float(f["centre"][1])
    R = float(f.get("radius", 44))
    x0, x1 = max(0, int(cx - R - 3)), min(C.W, int(cx + R + 4))
    y0, y1 = max(0, int(cy - R - 3)), min(C.H, int(cy + R + 4))
    X = np.arange(x0, x1, dtype=F32)[None, :] + 0.5 - cx
    Y = np.arange(y0, y1, dtype=F32)[:, None] + 0.5 - cy
    d = np.hypot(X, Y)
    th = np.arctan2(Y, X) % TAU
    ok = (C.land & ~C.wall & ~C.water_t)[y0:y1, x0:x1]
    sub = buf[y0:y1, x0:x1]
    sand_n = fbm_grid(y1 - y0, x1 - x0, 22.0, seed=771, octaves=2)
    b = bg[y0:y1, x0:x1]
    floor_c = np.where(sand_n > 0.62, np.where(b < 0.35, IX["stone"], IX["mauve"]), np.where((sand_n < 0.36) & (b < 0.3), IX["plum"], IX["mauve"]))
    r_in = R - 8.0
    nblk = 22
    k = np.floor(th / (TAU / nblk))
    a_in = (th % (TAU / nblk)) * d
    gap = a_in < 1.6
    rel = d - r_in
    blk = np.where(gap, IX["night"], np.where(rel < 2.0, np.where((X + Y) < 0, IX["cream"], IX["stone"]),
                   np.where(rel < 6.0, np.where(hash01_grid(k.astype(np.int64), np.zeros_like(k, dtype=np.int64), 772) < 0.35, IX["stone"], IX["mauve"]), IX["dusk"])))
    blk = np.where(rel > 7.0, IX["night"], blk)
    col = np.where(d < r_in, floor_c, blk)
    col = np.where((d < r_in) & (d > r_in - 2.5) & (Y < 0), IX["plum"], col)
    m = (d <= R) & ok
    sub[m] = col[m]


# ------------------------------------------------------------------------------------------------ water
def paint_water(C: _Ctx) -> None:
    buf, bg = C.buf, C.bg
    H, W = C.H, C.W
    raw = C.water_t
    X, Y = C.ix, C.iy
    piers = C.feats.get("piers") or {}
    band = np.zeros((H, W), bool)
    if piers:
        a, b = piers.get("near", [[0, 0], [0, 0]])
        _, y0, _, y1 = _rect_px(C, a, b)
        band[y0:y1] = True
    # The river as one smooth band: its tile edges, averaged row by row.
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
        wob = (vnoise_grid(yb - ya, 1, 9.0, seed=812)[:, 0] - 0.5) * 2.0
        river[ya:yb] = (C.fx >= (ls + wob)[:, None]) & (C.fx < (rs + wob)[:, None])
    pond_t = C.px("pond") & raw
    pf0 = C.feats.get("pond")
    if pf0:
        (pcx0, pcy0), (prx, pry) = pf0["centre"], pf0.get("radius", [40, 24])
        wob = (vnoise_grid(H, W, 6.0, seed=813) - 0.5) * 0.25
        ell = ((C.fx - pcx0) / prx) ** 2 + ((C.fy - pcy0) / pry) ** 2 < 1.0 + wob
        pond = clamp_shape(ell, pond_t, 6)
    else:
        pond = box_blur(box_blur(pond_t, 7), 7) > 0.42
    near_w = box_blur(raw, 6) > 0.01
    near_w = box_blur(raw, 7) > 0.01
    allow = (~C.walk | (near_w & ~band)) & ~C.bridge & C.land
    allow &= ~(box_blur(C.px("glass_floor") | C.px("main_road") | C.px("side_road"), 1) > 0.01) | raw
    wat = (river | pond | (raw & ~C.px("river") & ~C.px("pond"))) & allow
    C.water = wat
    C.land_kind[raw & ~wat] = sky.K_LAND
    C.land_kind[wat] = sky.K_WATER
    pond = pond & wat
    depth = dist_lim(wat, 10)
    dl = run_left(wat)
    dr = run_right(wat)
    du = run_up(wat)
    t_deep = np.where(pond, 9.0, 7.0)
    t_mid = np.where(pond, 4.5, 3.4)
    col = np.where(depth >= t_deep, IX["deep"], np.where(depth >= t_mid,
                   np.where(bg < (t_deep - depth) / (t_deep - t_mid), IX["blue"], IX["deep"]),
                   np.where(depth >= 1.6, IX["blue"], IX["sky"])))
    col = np.where(band & ~pond, np.where(depth >= 4.5, IX["deep"], np.where(bg < (4.5 - depth) / 5.0, IX["blue"], IX["deep"])), col)
    st = fbm_grid(H, W, 5.0, seed=51, octaves=1, sx=1.1, sy=0.25)
    river = ~pond & ~band
    col = np.where(river & (st > 0.72) & (bg < 0.55) & (col == IX["deep"]), IX["blue"], col)
    col = np.where(river & (st > 0.72) & (bg < 0.55) & (col == IX["blue"]), IX["sky"], col)
    glint = river & ((Y % 9) == 2) & (hash01_grid(X // 4, Y, 58) < 0.14) & (depth > 2.5)
    col = np.where(glint, np.where(col == IX["blue"], IX["sky"], IX["ice"]), col)
    pf = C.feats.get("pond")
    if pf:
        pcx, pcy = pf["centre"]
        rm = np.hypot((C.fx - pcx) * 0.7, (C.fy - pcy) * 1.3)
        shim = pond & (rm < 20.0) & ((Y % 2) == 0) & (bg < (1.0 - rm / 20.0) * 0.8)
        col = np.where(shim, np.where(rm < 9.0, IX["ice"], IX["sky"]), col)
        pads = pond & (hash01_grid(X // 6, Y // 5, 821) < 0.05) & (depth > 1.5) & (depth < 7) & ((X % 6) < 3) & ((Y % 5) < 2)
        col = np.where(pads, np.where((X % 6) == 0, IX["lime"], IX["jade"]), col)
    # banks: moonlit east shallows, shaded west bank, a little earth face on the north bank
    col = np.where(~band & (dr <= 1) & (dl > dr), np.where(hash01_grid(X, Y, 52) < 0.28, IX["ice"], IX["sky"]), col)
    col = np.where(~band & (dr == 2) & (dl > dr) & (bg < 0.55), IX["sky"], col)
    col = np.where((dl <= 2) & (dl < dr), np.where((dl == 1) | (col == IX["deep"]) | (col == IX["blue"]), IX["deep"], IX["blue"]), col)
    col = np.where(du == 1, np.where(dl > 2, IX["mauve"], IX["dusk"]), col)
    col = np.where((du == 2) & (bg < 0.65), IX["dusk"], np.where(du == 2, IX["deep"], col))
    buf[wat] = col[wat]


def paint_spring(C: _Ctx) -> None:
    """The river comes out of a grotto in the rocks at its head."""
    f = C.feats.get("river_spring")
    if not f:
        return
    buf, bg, W, H = C.buf, C.bg, C.W, C.H
    px, py = float(f["pos"][0]), float(f["pos"][1])
    wat = C.water & ~(box_blur(C.px("pond").astype(F32), 4) > 0)
    x0, x1 = max(0, int(px - 48)), min(W, int(px + 48))
    y0, y1 = max(0, int(py - 64)), min(H, int(py + 48))
    sub = wat[y0:y1, x0:x1]
    ys = np.nonzero(sub.any(axis=1))[0]
    if ys.size == 0:
        return
    top = y0 + int(ys[0])
    xs = np.nonzero(wat[top + 2, x0:x1])[0] + x0
    if xs.size == 0:
        return
    xm = (xs.min() + xs.max() + 1) / 2.0
    hw = (xs.max() - xs.min() + 1) / 2.0 + 5.0
    ah = 18.0
    gx0, gx1 = max(0, int(xm - hw - 12)), min(W, int(xm + hw + 13))
    gy0, gy1 = max(0, int(top - ah - 12)), top + 4
    X = np.arange(gx0, gx1, dtype=F32)[None, :] + 0.5 - xm
    Y = np.arange(gy0, gy1, dtype=F32)[:, None] + 0.5 - (top + 2)
    reg = buf[gy0:gy1, gx0:gx1]
    wv = wat[gy0:gy1, gx0:gx1]
    b = bg[gy0:gy1, gx0:gx1]
    # a rock mound with the cave mouth cut into it
    mrx, mry = hw + 9.0, ah + 5.0
    em = (X / mrx) ** 2 + ((Y + 2.0) / mry) ** 2
    mound = (em < 1.0) & (Y < 3) & ~wv
    lit = (-X * 0.5 - (Y + mry * 0.4) * 0.8) / mrx
    v = 0.5 + 0.45 * lit - 0.2 * em + (hash01_grid(C.ix[:, gx0:gx1] // 2, C.iy[gy0:gy1] // 2, 852) - 0.5) * 0.2
    f = np.clip(v, 0, 0.999) * 3
    lo = np.floor(f).astype(np.int64)
    idx = np.where(f - lo > b, np.minimum(lo + 1, 3), lo)
    mc = _lut(["night", "dusk", "mauve", "stone"])[idx]
    mossy = (Y < -mry * 0.55) & (vnoise_grid(gy1 - gy0, gx1 - gx0, 4.0, seed=853) > 0.45)
    mc = np.where(mossy, np.where(X < 0, IX["jade"], IX["teal"]), mc)
    mc = np.where(em > 0.86, np.where(X < -mrx * 0.3, IX["mauve"], IX["night"]), mc)
    reg[mound] = mc[mound]
    e = (X / hw) ** 2 + (np.minimum(Y, 0) / (ah * 0.85)) ** 2
    inner = (e < 1.0) & (Y < 0) & ~wv
    depth = np.clip(-Y / ah, 0, 1)
    ic = np.where(depth > 0.3, IX["void"], np.where(b < 0.5, IX["night"], IX["void"]))
    ic = np.where((Y > -4) & (b < 0.45), IX["deep"], ic)
    ic = np.where((Y > -6) & (Y <= -3) & ((C.ix[:, gx0:gx1] % 5) == 0), IX["blue"], ic)
    rim = (e >= 1.0) & (e < 1.3) & (Y < 1) & ~wv
    reg[rim] = IX["night"]
    reg[inner] = ic[inner]
    foam = wv & (Y >= -1) & (Y < 3) & (np.abs(X) < hw) & (b < 0.55)
    reg[foam] = np.where(b[foam] < 0.25, IX["cream"], IX["ice"])


# ------------------------------------------------------------------------------------------------ walls
def _soft(C: _Ctx, m: np.ndarray, r: int, seed: int, amp: float = 0.25) -> np.ndarray:
    s = box_blur(box_blur(m, r), r)
    n = vnoise_grid(C.H, C.W, 7.0, seed=seed)
    return s > 0.5 + (n - 0.5) * amp


def _blobs(C: _Ctx, area: np.ndarray, spacing: int, rmin: float, rmax: float, ramp: list[str], seed: int,
           lift: int = 0, cool_top: bool = True, bottom_clear: int = 0) -> np.ndarray:
    """Overlapping lit spheres (canopy or boulders) drawn back to front inside `area`. Returns coverage."""
    buf, bg, W, H = C.buf, C.bg, C.W, C.H
    x0, y0, x1, y1 = _bbox(area)
    if x1 <= x0:
        return np.zeros_like(area)
    gx = np.arange(x0 - spacing, x1 + spacing, spacing)
    gy = np.arange(y0 - spacing, y1 + spacing, spacing)
    GX, GY = np.meshgrid(gx, gy)
    cx = (GX + hash01_grid(GX, GY, seed) * spacing).astype(np.int64)
    cy = (GY + hash01_grid(GX, GY, seed + 1) * spacing).astype(np.int64)
    rr = rmin + (rmax - rmin) * hash01_grid(GX, GY, seed + 2)
    ok = (cx >= 0) & (cx < W) & (cy >= 0) & (cy < H)
    cx, cy, rr = cx[ok], cy[ok], rr[ok]
    inside = area[cy, cx]
    if bottom_clear:
        rd = C._rd_cache.get(id(area))
        if rd is None:
            rd = run_down(area)
            C._rd_cache[id(area)] = rd
        inside &= rd[cy, cx] > bottom_clear
    cx, cy, rr = cx[inside], cy[inside] - lift, rr[inside]
    order = np.argsort(cy, kind="stable")
    lut = _lut(ramp)
    cover = np.zeros((H, W), bool)
    clip = box_blur(area, 2) > 0.01
    for i in order:
        x, y, r = int(cx[i]), int(cy[i]), float(rr[i])
        ri = int(r) + 1
        bx0, bx1 = max(0, x - ri), min(W, x + ri + 1)
        by0, by1 = max(0, y - ri), min(H, y + ri + 1)
        X = np.arange(bx0, bx1, dtype=F32)[None, :] - x
        Y = np.arange(by0, by1, dtype=F32)[:, None] - y
        q = (X * X + Y * Y) / (r * r)
        m = (q <= 1.0) & clip[by0:by1, bx0:bx1] & C.land[by0:by1, bx0:bx1]
        if not np.any(m):
            continue
        lit = (-X * 0.55 - Y * 0.85) / r
        v = 0.48 + 0.42 * lit - 0.18 * q
        hv = hash01_grid(C.ix[:, bx0:bx1] // 2, C.iy[by0:by1] // 2, seed + 7) - 0.5
        v = v + hv * 0.18
        b = bg[by0:by1, bx0:bx1]
        f = np.clip(v, 0.0, 0.999) * (len(ramp) - 1)
        lo = np.floor(f).astype(np.int64)
        idx = np.where(f - lo > b, np.minimum(lo + 1, len(ramp) - 1), lo)
        col = lut[idx]
        edge = (q > 0.78) & ((X + Y) > 0)
        col = np.where(edge, lut[0], col)
        if cool_top:
            wv = C.warm[:, bx0:bx1]
            col = np.where((wv < 0.3) & (idx >= len(ramp) - 2) & (b < 0.5), COOL_IX[col], col)
        sub = buf[by0:by1, bx0:bx1]
        sub[m] = col[m]
        cover[by0:by1, bx0:bx1] |= m
    return cover


def _rocks(C: _Ctx, area: np.ndarray, spacing: int, rmin: float, rmax: float, seed: int) -> None:
    """Low flat-topped boulders: a lit top, a dark south face, an outline and a short cast shadow."""
    buf, bg, W, H = C.buf, C.bg, C.W, C.H
    x0, y0, x1, y1 = _bbox(area)
    if x1 <= x0:
        return
    gx = np.arange(x0 - spacing, x1 + spacing, spacing)
    gy = np.arange(y0 - spacing, y1 + spacing, spacing)
    GX, GY = np.meshgrid(gx, gy)
    cx = (GX + hash01_grid(GX, GY, seed) * spacing).astype(np.int64)
    cy = (GY + hash01_grid(GX, GY, seed + 1) * spacing).astype(np.int64)
    rr = rmin + (rmax - rmin) * hash01_grid(GX, GY, seed + 2)
    ok = (cx >= 2) & (cx < W - 2) & (cy >= 2) & (cy < H - 2)
    cx, cy, rr = cx[ok], cy[ok], rr[ok]
    ins = area[cy, cx]
    cx, cy, rr = cx[ins], cy[ins], rr[ins]
    order = np.argsort(cy, kind="stable")
    for i in order:
        x, y, r = int(cx[i]), int(cy[i]), float(rr[i])
        rx, ry = r * 1.35, r * 0.95
        bx0, bx1 = max(0, x - int(rx) - 3), min(W, x + int(rx) + 4)
        by0, by1 = max(0, y - int(ry) - 2), min(H, y + int(ry) + 4)
        X = np.arange(bx0, bx1, dtype=F32)[None, :] + 0.5 - x
        Y = np.arange(by0, by1, dtype=F32)[:, None] + 0.5 - y
        jag = (hash01_grid(C.ix[:, bx0:bx1] // 2, C.iy[by0:by1] // 2, seed + 5) - 0.5) * 0.25
        q = (X / rx) ** 2 + (Y / ry) ** 2 + jag
        qs = ((X - 2.5) / rx) ** 2 + ((Y - 2.0) / ry) ** 2
        landw = C.land[by0:by1, bx0:bx1] & ~C.open[by0:by1, bx0:bx1]
        sub = buf[by0:by1, bx0:bx1]
        b = bg[by0:by1, bx0:bx1]
        shm = (qs <= 1.0) & (q > 1.0) & landw & (b < 0.75)
        sub[shm] = SHADE_IX[sub[shm]]
        m = (q <= 1.0) & landw
        face = Y > ry * 0.18 + X * 0.12
        warm = C.warm[:, bx0:bx1]
        top = np.where((X + Y * 1.4) < -r * 0.55, IX["stone"], IX["mauve"])
        top = np.where((warm < 0.3) & (top == IX["stone"]), IX["ice"], top)
        top = np.where((X + Y * 1.4 > r * 0.3) & (b < 0.5), IX["dusk"], top)
        fc = np.where((warm > 0.55) & (X < -r * 0.4), IX["plum"], IX["dusk"])
        col = np.where(face, fc, top)
        col = np.where((q > 0.72) & ((X + Y) > -r * 0.2) | ((q > 0.72) & face), IX["night"], col)
        sub[m] = col[m]


def paint_woods(C: _Ctx) -> None:
    buf, bg = C.buf, C.bg
    raw = C.px("woods") & C.land & ~C.water
    soft = _soft(C, raw, 4, 911)
    wd = ((raw & soft) | (soft & C.wall & ~C.walk)) & C.land & ~C.water
    if not np.any(wd):
        return
    C._rd_cache = {}
    X, Y = C.ix, C.iy
    under = np.where(bg < 0.6, IX["night"], IX["pine"])
    trunk = ((X % 6) == 2) & (hash01_grid(X // 6, Y // 64, 921) < 0.6)
    rdw = run_down(wd)
    under = np.where(trunk & (rdw <= 6) & (rdw >= 2), np.where(C.warm > 0.5, IX["wine"], IX["plum"]), under)
    buf[wd] = under[wd]
    ramp = ["night", "pine", "teal", "jade", "lime"]
    cover = _blobs(C, wd, 8, 6.0, 10.5, ramp, 931, lift=2, bottom_clear=3)
    cover |= _blobs(C, wd & (rdw > 10), 11, 5.0, 8.0, ramp, 941, lift=4)
    bot = wd & (rdw == 1)
    buf[bot] = IX["night"]
    C.wallvis |= wd
    C.woods_vis = wd


def paint_coast(C: _Ctx) -> None:
    buf, bg = C.buf, C.bg
    m = C.px("coast") & C.land & ~C.water
    if not np.any(m):
        return
    C._rd_cache = getattr(C, "_rd_cache", {})
    X, Y = C.ix, C.iy
    # the turf darkens softly towards the island's edge (never in tile-shaped patches)
    edge_t = box_blur(C.open.astype(F32), 6)
    shade = m & (edge_t * 2.2 > bg + 0.15)
    buf[shade] = SHADE_IX[buf[shade]]
    keep = m & (vnoise_grid(C.H, C.W, 14.0, seed=962) > 0.5)
    _rocks(C, keep, 13, 3.5, 6.5, 961)
    C.wallvis |= m


def _masonry(C: _Ctx, m: np.ndarray, F: int, cap: str = "stone", face: str = "mauve", glass: bool = False) -> None:
    if not np.any(m):
        return
    buf, bg = C.buf, C.bg
    X, Y = C.ix, C.iy
    rd = run_down(m)
    ru = run_up(m)
    rl = run_left(m)
    rr = run_right(m)
    below_open = shift(C.open, -1, 0)
    face_m = m & (rd <= F)
    # cap: dressed blocks with a lit edge
    crow = Y // 6
    coff = (crow % 2) * 4
    cap_seam = (((X + coff) % 8) == 0) | ((Y % 6) == 0)
    capc = np.where(cap_seam, IX["dusk"], np.where(hash01_grid((X + coff) // 8, crow, 971) < 0.35, IX[cap], IX["mauve"]))
    capc = np.where(C.warm < 0.35, np.where(capc == IX["cream"], IX["ice"], capc), capc)
    if glass:
        capc = np.where(((X % 6) == 0) | ((Y % 6) == 0), IX["mauve"], np.where(((X // 6 + Y // 6) % 3) == 0, IX["sky"], IX["deep"]))
    capc = np.where(ru == 1, IX["cream"] if not glass else IX["stone"], capc)
    capc = np.where(rl == 1, np.where(C.warm > 0.5, IX["apricot"], IX["stone"]), capc)
    capc = np.where(rr == 1, IX["dusk"], capc)
    capc = np.where(rd == F + 1, IX["mauve"], capc)
    capc = np.where(rd == F + 2, IX["stone"], capc)
    # face: ashlar courses, lit west, dark at the foot
    fy = rd
    course = (F - fy) // 4
    seam = ((F - fy) % 4 == 0) | (((X + course * 5) % 9) == 0)
    fc = np.where(seam, IX["dusk"], np.where(hash01_grid((X + course * 5) // 9, course, 973) < 0.2, IX["stone"], IX[face]))
    fc = np.where(C.warm < 0.4, np.where(fc == IX["stone"], IX["mauve"], np.where(fc == IX[face], IX["plum"] if face == "mauve" else fc, fc)), fc)
    if glass:
        mull = (X % 7) == 0
        fc = np.where(mull, IX["mauve"], np.where(fy > F - 2, IX["ice"], np.where(bg < 0.5, IX["blue"], IX["deep"])))
        fc = np.where(~mull & ((X + fy) % 11 == 0), IX["cream"], fc)
    fc = np.where(rl == 1, IX["stone"], fc)
    fc = np.where(rr == 1, IX["night"], fc)
    fc = np.where(fy == 1, IX["night"], fc)
    col = np.where(face_m, fc, capc)
    buf[m] = col[m]
    C.wallvis |= m


def paint_hedge(C: _Ctx) -> None:
    buf, bg = C.buf, C.bg
    raw = C.px("hedge") & C.land
    if not np.any(raw):
        return
    near = box_blur(raw, 3) > 0.01
    m = _soft(C, raw, 6, 981, 0.08) & near & C.land & ~C.water & ~C.main_road & ~C.side_road
    X, Y = C.ix, C.iy
    rd = run_down(m)
    ru = run_up(m)
    rr = run_right(m)
    F = 6
    leaf = hash01_grid(X // 2, Y // 2, 983)
    hn = vnoise_grid(C.H, C.W, 5.0, seed=984)
    top = np.where(hn > 0.62, np.where(leaf < 0.5, IX["lime"], IX["jade"]), np.where(hn > 0.3, IX["jade"], np.where(leaf < 0.5, IX["teal"], IX["jade"])))
    top = np.where(C.warm < 0.4, np.where(top == IX["lime"], IX["jade"], top), top)
    top = np.where(ru <= 1, IX["lime"], top)
    face = np.where(((X % 3) == 0) & (bg < 0.6), IX["pine"], np.where(leaf < 0.4, IX["teal"], IX["pine"]))
    face = np.where(rd == F, IX["jade"], face)
    col = np.where(rd <= F, face, top)
    col = np.where(rd == 1, IX["night"], col)
    col = np.where(rr == 1, np.where(rd <= F, IX["night"], IX["pine"]), col)
    buf[m] = col[m]
    C.wallvis |= m
    C.vis["hedge"] = m


def paint_ledges(C: _Ctx) -> None:
    """Low earth and rock ledges: grass lip on top, a strata face, a dark foot line."""
    buf, bg = C.buf, C.bg
    X, Y = C.ix, C.iy
    for name in ("hill_ledge", "bluff_ledge"):
        raw = C.px(name) & C.land
        if not np.any(raw):
            continue
        near = box_blur(raw, 4) > 0.01
        m = _soft(C, raw, 7, 991 + len(name), 0.12) & near & ~C.open
        m &= C.land & ~C.water & ~C.main_road
        rd = run_down(m)
        ru = run_up(m)
        rl = run_left(m)
        rr = run_right(m)
        w = C.warm
        strata = ((Y + (hash01_grid(X // 7, 0 * Y, 993) * 3).astype(np.int64)) % 4)
        fc = np.where(strata == 0, IX["dusk"], np.where(strata < 3, IX["mauve"], IX["plum"]))
        fc = np.where((w > 0.6) & (strata == 1) & (bg < 0.5), IX["coral"], fc)
        fc = np.where((w < 0.45) & (fc == IX["mauve"]) & (bg < 0.5), IX["plum"], fc)
        stones = hash01_grid(X // 4, Y // 3, 995) < 0.15
        fc = np.where(stones & (strata > 0), np.where(w > 0.5, IX["stone"], IX["mauve"]), fc)
        F = 7
        face = (rd <= F) | (rr <= 4)
        body = buf.copy()
        body = np.where(bg < 0.22, LIGHT_IX[body], body)
        body = np.where(hash01_grid(X // 5, Y // 4, 997) < 0.07, IX["mauve"], body)
        col = np.where(face, fc, body)
        col = np.where(face & ((rd == F) | (rr == 4)) & ~((rd < F) & (rr < 4)), IX["jade"], col)
        col = np.where(~face & ((ru == 1) | (rl == 1)), np.where(w > 0.5, IX["lime"], IX["jade"]), col)
        col = np.where(rr == 1, IX["night"], col)
        col = np.where(rd == 1, IX["night"], col)
        buf[m] = col[m]
        C.wallvis |= m
        C.vis[name] = m


def paint_ward_posts(C: _Ctx) -> None:
    buf = C.buf
    runs = C.plan.get("tiles", {}).get("ward_post", [])
    ts = C.ts
    for r, c0, c1 in runs:
        for c in range(c0, c1 + 1):
            x0, y0 = c * ts, r * ts
            for y in range(y0 - 10, y0 + ts):
                for x in range(x0, x0 + ts):
                    lx, ly = x - x0, y - y0
                    col = None
                    if ly >= 12 and 1 <= lx <= 14:
                        col = "night" if ly == 15 else ("stone" if lx <= 3 else ("mauve" if lx <= 11 else "dusk"))
                        if ly == 12:
                            col = "cream" if lx <= 8 else "stone"
                    elif 0 <= ly < 12 and 4 <= lx <= 11:
                        col = "stone" if lx <= 5 else ("mauve" if lx <= 9 else "dusk")
                        if (ly % 4) == 0:
                            col = "dusk" if lx > 5 else "mauve"
                    elif -10 <= ly < 0 and 2 <= lx <= 13:
                        if ly in (-10, -9):
                            col = "plum" if lx <= 9 else "dusk"
                            if ly == -10 and (lx < 4 or lx > 11):
                                col = None
                        elif ly == -1:
                            col = "mauve" if lx <= 9 else "dusk"
                        elif lx in (2, 13):
                            col = "dusk"
                        else:
                            col = "cream" if 5 <= lx <= 8 and -6 <= ly <= -4 else ("gold" if lx <= 9 else "apricot")
                    if col and 0 <= x < C.W and 0 <= y < C.H:
                        buf[y, x] = IX[col]
            C.wallvis[y0:y0 + ts, x0:x0 + ts] = True


def paint_walls(C: _Ctx) -> None:
    paint_coast(C)
    paint_woods(C)
    paint_hedge(C)
    paint_ledges(C)
    no_w = C.land & ~C.water
    _masonry(C, C.px("court_cliff") & no_w, 9)
    _masonry(C, C.px("tower") & no_w, 12)
    _masonry(C, C.px("shed_wall") & no_w, 6, cap="rose", face="mauve")
    _masonry(C, C.px("stair_wall") & no_w, 5)
    _masonry(C, C.px("glass_wall") & no_w, 7, glass=True)
    # any wall tile no class claimed: plain coast rock
    left = C.wall & ~C.wallvis & no_w
    for name in ("bowl_ledge", "ward_post"):
        left &= ~C.px(name)
    if np.any(left):
        _rocks(C, left, 11, 3.0, 6.0, 999)
        C.wallvis |= left
    paint_ward_posts(C)


# ------------------------------------------------------------------------------------------------ bridges
def paint_bridges(C: _Ctx) -> None:
    buf, bg, sky_buf = C.buf, C.bg, C.sky_buf
    X, Y = C.ix, C.iy
    # The same running bond as the road, carried across the crack on stone abutments.
    cb = C.px("crack_bridge")
    if np.any(cb):
        x0, y0, x1, y1 = _bbox(cb)
        lx = X - x0
        w = x1 - x0
        distance = np.minimum(np.abs(Y - y0), np.abs(Y - y1))
        apron = (distance <= 8) & (lx >= -2) & (lx < w + 2) & C.main_road & ~C.open
        end_stone = (distance <= 4) & (lx >= -2) & (lx < w + 2)
        row = Y // 7
        bond = X + (row * 5) % 11
        sample = hash01_grid(bond // 11, row, 217)
        deck = np.where(sample < 0.12, IX["cream"], np.where(sample > 0.82, IX["mauve"], IX["stone"]))
        deck = np.where((Y % 7 == 0) | (bond % 11 == 0), IX["mauve"], deck)
        deck = np.where(end_stone & (Y % 7 != 0), IX["stone"], deck)
        buf[cb | apron] = deck[cb | apron]
        curb = np.minimum(lx, w - 1 - lx)
        parapet = cb & (curb < 4)
        stone = np.where(lx < 4, IX["stone"], IX["mauve"])
        stone = np.where(curb == 0, IX["night"], np.where(curb == 3, IX["dusk"], stone))
        stone = np.where((curb == 1) & (lx < 4), IX["cream"], stone)
        stone = np.where((curb == 2) & ((Y - y0) % 9 == 0), IX["dusk"], stone)
        buf[parapet] = stone[parapet]
        cap = (cb | apron) & end_stone & ((lx < 4) | (lx >= w - 4))
        cap_top = (Y == y0 - 4) | (Y == y1 - 4)
        cap_colour = np.where(cap_top, IX["stone"], np.where(lx < 4, IX["mauve"], IX["dusk"]))
        buf[cap] = cap_colour[cap]
        C.wallvis |= parapet | cap
    # the rope bridge: planks between rope rails
    rb = C.px("rope_bridge")
    if np.any(rb):
        x0, y0, x1, y1 = _bbox(rb)
        ly = Y - y0
        h = y1 - y0
        inset_t, inset_b = 5, 4
        deck = (ly >= inset_t) & (ly < h - inset_b)
        plank = np.where((X % 5) == 0, IX["night"], np.where(hash01_grid(X // 5, 0 * Y, 1021) < 0.4, IX["mauve"], IX["plum"]))
        plank = np.where(ly == inset_t, IX["stone"], plank)
        plank = np.where(ly == h - inset_b - 1, IX["night"], plank)
        rope = ((ly == inset_t - 2) | (ly == h - inset_b + 1)) & (((X + ly) % 4) != 0)
        post = ((X - x0) % 16 < 2) & ((ly >= inset_t - 3) & (ly < inset_t) | (ly >= h - inset_b) & (ly < h - inset_b + 3))
        col = np.where(deck, plank, sky_buf)
        col = np.where(rope, IX["wine"], col)
        col = np.where(post, IX["night"], col)
        under = (ly >= h - inset_b) & (ly < h - inset_b + 2) & ~rope & ~post
        col = np.where(under, IX["night"], col)
        buf[rb] = col[rb]
        # The timber posts and collars tie the threshold to the rope rails.
        for px in (x0 + 1, x0 + (x1 - x0) // 2):
            for py in (y0 + inset_t - 1, y1 - inset_b):
                post_foot = rb & (abs(X - px) <= 2) & (abs(Y - py) <= 3)
                buf[post_foot] = IX["night"]
                post_lit = post_foot & (X <= px) & (Y < py + 2)
                buf[post_lit] = IX["mauve"]
                collar = post_foot & (Y == py - 2) & (X <= px + 1)
                buf[collar] = IX["stone"]
    # the launch bridge (bridge of light) as before: a stone causeway with a gold seam
    lb = C.px("launch_bridge")
    if np.any(lb):
        x0, y0, x1, y1 = _bbox(lb)
        ly = Y - y0
        h = y1 - y0
        inset = 3
        deck = (ly >= inset) & (ly < h - 4)
        third = (ly == inset + (h - inset - 4) // 3) | (ly == inset + 2 * (h - inset - 4) // 3)
        panel = (((X - x0) // 16 + ((ly - inset) // max(1, (h - inset - 4) // 3))) % 2 == 0)
        col = np.where(panel & (((X + Y) % 2) == 0), IX["stone"], IX["mauve"])
        col = np.where(((X - x0) % 16) == 15, IX["plum"], col)
        col = np.where(third, IX["plum"], col)
        mid = (h - 4 + inset) // 2
        col = np.where(ly == mid, IX["gold"], np.where((ly == mid - 1), IX["cream"], np.where(ly == mid + 1, IX["apricot"], col)))
        col = np.where(ly == inset, IX["stone"], col)
        col = np.where(ly >= h - 4, np.where(ly < h - 2, IX["dusk"], sky_buf), col)
        col = np.where(ly < inset, sky_buf, col)
        buf[lb] = col[lb]


# ------------------------------------------------------------------------------------------------ edges and shadows
def paint_edges(C: _Ctx) -> None:
    """Rock lips where land meets open sky on its north, west and east sides."""
    buf, bg = C.buf, C.bg
    land, op = C.land & ~C.bridge, C.open
    up1 = shift(op, 1, 0)      # pixel above is open
    lt1 = shift(op, 0, 1)
    rt1 = shift(op, 0, -1)
    up2 = shift(op, 2, 0) & ~up1
    w = np.broadcast_to(C.warm, (C.H, C.W))
    north = land & up1
    buf[north] = np.where(w > 0.55, IX["mauve"], IX["dusk"])[north]
    n2 = land & up2 & ~C.wallvis & (bg < 0.6)
    buf[n2] = np.where(w > 0.5, IX["stone"], IX["mauve"])[n2]
    west = land & lt1 & ~up1
    buf[west] = np.where(w > 0.6, IX["coral"], np.where(w > 0.35, IX["plum"], IX["dusk"]))[west]
    east = land & rt1 & ~up1
    buf[east] = IX["night"]


def paint_shadows(C: _Ctx) -> None:
    buf, bg = C.buf, C.bg
    recv = C.land & ~C.wallvis & ~C.water & ~C.bridge
    total = np.zeros((C.H, C.W), bool)
    casters = [("woods", 7), ("tower", 14), ("court_cliff", 6), ("glass_wall", 5), ("hedge", 4),
               ("shed_wall", 5), ("stair_wall", 3), ("ward_post", 6), ("hill_ledge", 3), ("bluff_ledge", 3)]
    for name, L in casters:
        m = C.vis.get(name, C.px(name) & C.wallvis)
        if name == "woods":
            m = getattr(C, "woods_vis", m)
        if not np.any(m):
            continue
        for k in range(1, L + 1):
            s = shift(m, k, int(round(k * 0.75))) & ~m
            tail = k > L * 0.6
            if tail:
                s &= bg < 1.0 - (k - L * 0.6) / (L * 0.4 + 0.5)
            total |= s
    sh = total & recv
    buf[sh] = SHADE_IX[buf[sh]]


def paint_narrows(C: _Ctx) -> None:
    """Worn bare earth at the lips of the crack where people jump it."""
    cr = C.feats.get("crack") or {}
    cols = cr.get("narrows_cols") or []
    if not cols:
        return
    buf, bg = C.buf, C.bg
    ts = C.ts
    x0, x1 = (min(cols) - 1) * ts, (max(cols) + 2) * ts
    near = box_blur(C.pit_raw.astype(F32), 7) > 0.02
    zone = np.zeros_like(near)
    zone[:, x0:x1] = True
    m = zone & near & C.walk & C.land & ~C.main_road & ~C.side_road
    X, Y = C.ix, C.iy
    n = fbm_grid(C.H, C.W, 6.0, seed=1101, octaves=2)
    edge_t = np.clip(1.0 - np.abs((X - (x0 + x1) / 2.0) / ((x1 - x0) / 2.0)), 0, 1)
    m &= n * 0.6 + edge_t * 0.7 > 0.55
    col = np.where(n > 0.55, np.where(bg < 0.5, IX["mauve"], IX["plum"]), IX["plum"])
    col = np.where((hash01_grid(X // 3, Y // 2, 1103) < 0.12), IX["stone"], col)
    buf[m] = col[m]


# ------------------------------------------------------------------------------------------------ painter
class BellIslePainter(ThemePainter):
    """Bell Isle overworld: one island in the sunset sky, painted from tiles + ground_plan."""

    def paint_buffer(self, grid, ts=16, meta=None, organic_override=None):  # type: ignore[override]
        C = _setup(grid, ts, meta or {})
        sky.paint_sky(C)
        sky.paint_clouds(C)
        sky.paint_stars(C)
        sky.paint_moon(C)
        sky.paint_islets(C)
        sky.paint_belfry_vista(C)
        C.sky_buf = C.buf.copy()
        paint_lawn(C)
        paint_roads(C)
        paint_floors(C)
        paint_bowl(C)
        paint_water(C)
        paint_walls(C)
        feet = beacon_feet.paint_footings(C, C.meta)
        C.lawn_mask = C.land & ~C.wallvis & ~C.water & ~C.bridge & ~C.main_road & ~C.side_road & ~C.bowl_floor \
            & ~C.px("court_paving") & ~C.px("glass_floor") & ~C.px("launch_pad") & ~C.px("foundry_stair") & ~feet
        lawn_details(C)
        paint_narrows(C)
        paint_shadows(C)
        paint_bridges(C)
        paint_edges(C)
        sky.paint_skirt(C)
        sky.paint_waterfall(C)
        paint_spring(C)
        return C.buf, {}


SPEC = ThemeSpec(
    id="bell_isle", name="Bell Isle overworld", island=1,
    floor_style="lawn", floor_ramp=("pine", "teal", "jade", "lime"), floor_seam="pine", floor_bevel="lime",
    floor_accent_a="rose", floor_accent_b="gold",
    path_style="dressed", path_main="stone", path_hi="cream", path_edge="mauve", path_trim="dusk",
    wall_style="masonry", wall_cap=("mauve", "stone", "cream"), wall_lip="cream", wall_face="mauve",
    wall_face_hi="stone", wall_base="night",
    water_style="river", water_deep="deep", water_mid="blue", water_hi="sky", water_foam="ice",
    pit_style="sky", void_style="sky", rim_hi="stone", rim_mid="mauve",
    bridge_style="stone", bridge_main="stone", bridge_hi="cream", bridge_rail="mauve", bridge_dark="dusk",
    seed=1101, notes="Data-driven: reads meta['ground_plan'] (see module docstring).",
)
SPECS_BELL_ISLE: list[tuple[ThemeSpec, type[ThemePainter]]] = [(SPEC, BellIslePainter)]
