"""Bell Isle overworld painter, part 2: the sky, the cliff skirt, the waterfall and things seen in the sky.

Everything here is driven by the open mask (void + pit pixels), the land kinds above it and the room's
`ground_plan` (moon, islets_px, belfry_vista). No position is hard-coded.
"""
from __future__ import annotations

import math
from typing import Any

import numpy as np

from .kit import IX, hash01_grid, vnoise_grid

# Land kinds stored per pixel for the skirt scan
K_NONE, K_LAND, K_WATER, K_BRIDGE = 0, 1, 2, 3

SKY_BANDS = ["void", "night", "deep"]

def _lut(names: list[str]) -> np.ndarray:
    return np.array([IX[n] for n in names], dtype=np.uint8)


def _h1(v: np.ndarray | int, seed: int) -> np.ndarray:
    v = np.asarray(v, dtype=np.int64)
    return hash01_grid(v, np.zeros_like(v), seed)


def _n1(w: int, scale: float, seed: int) -> np.ndarray:
    return vnoise_grid(1, w, scale, seed=seed)[0]


# ---------------------------------------------------------------------------------------------- sky
def paint_sky(C: Any) -> np.ndarray:
    """Dithered nebula in the permanent night, with the band map used by stars and clouds."""
    H, W, bg = C.H, C.W, C.bg
    nebula = vnoise_grid(H, W, 158.0, seed=13)
    detail = vnoise_grid(H, W, 49.0, seed=81)
    density = nebula * 0.76 + detail * 0.24
    haze = np.clip((density - 0.38) / 0.24, 0.0, 1.0)
    blue = np.clip((density - 0.63) / 0.26, 0.0, 1.0)
    band = np.where(blue > bg, 2, np.where(haze > bg, 1, 0)).astype(np.uint8)
    C.buf[:] = _lut(SKY_BANDS)[band]

    r_moon = np.hypot(C.fx + 0.5 - C.moon[0], C.fy + 0.5 - C.moon[1])
    moon_halo = np.clip(1.0 - r_moon / 95.0, 0.0, 1.0)
    C.buf[(band == 0) & (moon_halo * 0.55 > bg)] = IX["deep"]
    C.band = band
    return band


def paint_moon(C: Any) -> None:
    buf, op = C.buf, C.open
    mx, my = C.moon
    x0, x1 = max(0, int(mx - 14)), min(C.W, int(mx + 15))
    y0, y1 = max(0, int(my - 14)), min(C.H, int(my + 15))
    if x1 > x0 and y1 > y0:
        X = np.arange(x0, x1, dtype=np.float32)[None, :] + 0.5
        Y = np.arange(y0, y1, dtype=np.float32)[:, None] + 0.5
        r = np.hypot(X - mx, Y - my)
        crater = vnoise_grid(y1 - y0, x1 - x0, 5.0, seed=91, ox=x0, oy=y0)
        col = np.where((X < mx + 2) & (crater > 0.42), IX["cream"], np.where(crater > 0.34, IX["ice"], IX["sky"]))
        col = np.where(r > 10.6, IX["sky"], col).astype(np.uint8)
        m = (r <= 12.0) & op[y0:y1, x0:x1]
        buf[y0:y1, x0:x1][m] = col[m]


CLOUD_COL = (
    ("night", "deep", "dusk"),
    ("night", "dusk", "deep"),
    ("night", "dusk", "blue"),
)

def paint_clouds(C: Any) -> None:
    """Soft wisps, placed by hash on a coarse grid wherever the sky is wide open (never over land)."""
    buf, bg, op, band = C.buf, C.bg, C.open, C.band
    H, W = C.H, C.W
    far = C.sky_far  # open pixels well away from land
    cell = 150
    for gy in range(0, H, 96):
        for gx in range(0, W, cell):
            hx = float(_h1(gx * 7 + gy * 131, 701))
            cx = int(gx + 20 + hx * (cell - 40))
            cy = int(gy + 14 + float(_h1(gx * 3 + gy * 17, 702)) * 70)
            if not (0 <= cy < H and 0 <= cx < W) or not far[cy, cx]:
                continue
            if float(_h1(gx * 11 + gy * 5, 703)) > 0.62:
                continue
            ln = 64 + float(_h1(gx + gy * 3, 704)) * 50
            th = 3.5 + float(_h1(gx * 5 + gy, 705)) * 3.0
            n_b = 3 + int(ln // 16)
            x0, x1 = max(0, int(cx - ln * 0.65)), min(W, int(cx + ln * 0.65))
            y0, y1 = max(0, int(cy - th * 1.8)), min(H, int(cy + 3))
            if x1 <= x0 or y1 <= y0:
                continue
            X = np.arange(x0, x1, dtype=np.float32)[None, :] + 0.5
            Y = np.arange(y0, y1, dtype=np.float32)[:, None] + 0.5
            v = np.zeros((y1 - y0, x1 - x0), np.float32)
            for k in range(n_b):
                t = (k + 0.5) / n_b - 0.5
                r = th * math.sqrt(max(0.0, 1.0 - (1.85 * t) ** 2)) * (0.65 + 0.45 * float(_h1(k + gx, 706))) + 1.0
                bx, by, rx, ry = cx + t * ln * 0.85, cy - r * 0.3, r * 1.65, r
                v = np.maximum(v, 1.0 - ((X - bx) / rx) ** 2 - ((Y - by) / ry) ** 2)
            b = bg[y0:y1, x0:x1]
            m = ((v > 0.34) | ((v > 0) & (v / 0.34 > b))) & op[y0:y1, x0:x1] & (Y <= cy + 0.5)
            bm = band[y0:y1, x0:x1]
            top = _lut([CLOUD_COL[i][0] for i in range(len(CLOUD_COL))])[bm]
            mid = _lut([CLOUD_COL[i][1] for i in range(len(CLOUD_COL))])[bm]
            bot = _lut([CLOUD_COL[i][2] for i in range(len(CLOUD_COL))])[bm]
            col = np.where(Y >= cy - 1, bot, np.where(v < 0.48, top, mid))
            buf[y0:y1, x0:x1][m] = col[m]


def paint_stars(C: Any) -> None:
    buf, op, band = C.buf, C.open, C.band
    H, W = C.H, C.W
    cell = 18
    gx = np.arange(0, W, cell)
    gy = np.arange(0, H, cell)
    GX, GY = np.meshgrid(gx, gy)
    h0 = hash01_grid(GX, GY, 301)
    sx = GX + (hash01_grid(GX, GY, 302) * (cell - 3)).astype(np.int64) + 1
    sy = GY + (hash01_grid(GX, GY, 303) * (cell - 3)).astype(np.int64) + 1
    ok = (sx >= 2) & (sx < W - 2) & (sy >= 2) & (sy < H - 2)
    sx, sy, h0, GX, GY = sx[ok], sy[ok], h0[ok], GX[ok], GY[ok]
    keep = op[sy, sx] & C.sky_far2[sy, sx]
    bm = band[sy, sx].astype(np.int32)
    rate = np.where(bm == 0, 0.65, np.where(bm == 1, 0.38, 0.14))
    keep &= (bm < 3) & (h0 <= rate)
    sx, sy, bm, GX, GY = sx[keep], sy[keep], bm[keep], GX[keep], GY[keep]
    hk = hash01_grid(GX, GY, 304)
    pool0 = _lut(["ice", "sky", "blue", "cream"])
    pool1 = _lut(["stone", "ice", "sky", "rose"])
    pi = (hk * 100).astype(np.int64) % 4
    buf[sy, sx] = np.where(bm == 0, pool0[pi], pool1[pi])
    big = (hk < 0.10) & (bm <= 1)
    for x, y, h, b in zip(sx[big], sy[big], hk[big], bm[big]):
        buf[y, x] = IX["cream"] if h < 0.05 else IX["ice"]
        arm = IX["sky"] if b == 0 else IX["stone"]
        for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            if op[y + oy, x + ox]:
                buf[y + oy, x + ox] = arm


def paint_islets(C: Any) -> None:
    buf, op = C.buf, C.open
    H, W = C.H, C.W
    for item in C.plan.get("features", {}).get("islets_px", []):
        ix_c, iy_c, rx = int(item[0]), int(item[1]), int(item[2])
        ry = max(3, rx // 2)
        depth = int(rx * 1.6)
        is_w = (1.0 - ix_c / W) > 0.5
        for dy in range(-ry, depth + 1):
            y = iy_c + dy
            if not (0 <= y < H):
                continue
            t = max(0.0, dy / float(depth))
            jag = (float(vnoise_grid(1, 1, 4.5, seed=911, ox=ix_c + dy * 1.7, oy=y)[0, 0]) - 0.5) * 3.5
            if dy < 0:
                hw = int(round(rx * math.sqrt(max(0.0, 1.0 - (dy / float(ry + 0.5)) ** 2))))
            else:
                hw = max(0, int(round(rx * (1.0 - t ** 1.15) + jag * (1.0 - t))))
            for dx in range(-hw, hw + 1):
                x = ix_c + dx
                if not (0 <= x < W) or not op[y, x]:
                    continue
                if dy <= 0:
                    col = ("lime" if dx < -2 else ("jade" if dx < 4 else "teal")) if is_w else (
                        "jade" if dx < 0 else ("teal" if dx < 5 else "pine"))
                elif dy == 1:
                    col = "teal" if (is_w and dx < 2) else "pine"
                elif dx <= -hw + 1:
                    col = "coral" if is_w else "mauve"
                elif dx >= hw - 1:
                    col = "night"
                elif (dx + dy * 2) % 5 == 0 and dy < depth * 0.7:
                    col = "dusk" if is_w else "night"
                else:
                    col = "plum" if (dy < depth * 0.45 and is_w) else ("dusk" if dy < depth * 0.7 else "night")
                buf[y, x] = IX[col]
        if rx >= 8:
            ty = iy_c - ry
            for k in range(4):
                if 0 <= ty - k < H and op[ty - k, ix_c]:
                    buf[ty - k, ix_c] = IX["wine" if is_w else "mauve"]
            for dyc in range(-7, -2):
                for dxc in range(-4, 5):
                    if dxc * dxc / 16.0 + (dyc + 5.0) ** 2 / 7.0 <= 1.0:
                        x, y = ix_c + dxc, ty + dyc
                        if 0 <= y < H and 0 <= x < W and op[y, x]:
                            if is_w:
                                col = "lime" if (dxc < 0 and dyc < -5) else ("jade" if dxc <= 1 else "teal")
                            else:
                                col = "ice" if (dxc < 0 and dyc < -5) else ("sky" if dxc <= 1 else "teal")
                            buf[y, x] = IX[col]


# --------------------------------------------------------------------------------------- belfry vista
def paint_belfry_vista(C: Any) -> None:
    """The Belfry far off in the sky: a small floating rock with a bell tower, one warm window."""
    feat = C.plan.get("features", {}).get("belfry_vista")
    if not feat:
        return
    buf, op, bg = C.buf, C.open, C.bg
    H, W = C.H, C.W
    px, py = int(feat["pos"][0]), int(feat["pos"][1])
    wx, wy = (int(v) for v in feat.get("window", [px, py - 30]))
    spec: dict[tuple[int, int], str] = {}

    def put(x: int, y: int, c: str) -> None:
        if 0 <= x < W and 0 <= y < H:
            spec[(x, y)] = c

    # Floating rock: flat grassy top at py, tapering craggy underside.
    top_hw = 24
    depth = 26
    for dy in range(-2, depth + 1):
        t = max(0.0, dy / depth)
        jag = (float(_h1(dy * 7 + px, 731)) - 0.5) * 3.0
        hw = int(round(top_hw * (1.0 - t ** 1.3) + jag * (1.0 - t))) if dy >= 0 else top_hw - (2 if dy == -2 else 0)
        for dx in range(-hw, hw + 1):
            x, y = px + dx, py + dy
            if dy < 0:
                c = "teal" if dx < 6 else "pine"
            elif dy == 0:
                c = "pine"
            elif dx <= -hw + 1:
                c = "mauve" if dy < depth * 0.5 else "dusk"
            elif dx >= hw - 1:
                c = "void"
            elif (dx * 3 + dy * 5) % 11 == 0 and dy < depth * 0.6:
                c = "night"
            else:
                c = "dusk" if dy < depth * 0.45 else ("night" if dy < depth * 0.8 else "void")
            put(x, y, c)
    # Small roofs of the town on the rock (silhouettes).
    for hx, hh, hw2 in ((-18, 6, 5), (-10, 8, 4), (12, 7, 5), (19, 5, 4)):
        for dy in range(hh):
            for dx in range(-hw2, hw2 + 1):
                y = py - 2 - dy
                roof = dy >= hh - 3
                if roof and abs(dx) > (hh - 1 - dy) * 2 + 1:
                    continue
                c = "plum" if roof else ("mauve" if dx == -hw2 else "dusk")
                put(px + hx + dx, y, c)
    # The tower: square shaft, belfry stage with an arched opening and a bell, spire roof.
    sh_w = 7
    base_y = py - 2
    shaft_top = wy - 12
    for y in range(shaft_top, base_y + 1):
        for dx in range(-sh_w, sh_w + 1):
            c = "dusk"
            if dx == -sh_w:
                c = "mauve"
            elif dx == -sh_w + 1:
                c = "plum"
            elif dx >= sh_w - 1:
                c = "night"
            elif (y - shaft_top) % 9 == 0:
                c = "night" if dx > 0 else "plum"
            put(px + dx, y, c)
    # Buttress steps at the foot
    for dy in range(6):
        for dx in (-sh_w - 2, -sh_w - 1, sh_w + 1, sh_w + 2):
            if abs(dx) - sh_w <= 2 - dy // 3:
                put(px + dx, base_y - dy, "mauve" if dx < 0 else "night")
    # Belfry stage
    st_top = shaft_top - 14
    for y in range(st_top, shaft_top):
        for dx in range(-sh_w - 1, sh_w + 2):
            c = "dusk"
            if dx == -sh_w - 1:
                c = "mauve"
            elif dx >= sh_w:
                c = "night"
            put(px + dx, y, c)
    for dx in range(-sh_w - 2, sh_w + 3):  # cornices
        put(px + dx, shaft_top, "mauve" if dx < 0 else "plum")
        put(px + dx, st_top, "stone" if dx < -2 else "mauve")
    # Arched opening with the bell inside
    ox0, ox1 = -4, 4
    oy0, oy1 = st_top + 3, shaft_top - 2
    for y in range(oy0, oy1 + 1):
        for dx in range(ox0, ox1 + 1):
            if y < oy0 + 2 and abs(dx) > 2 + (y - oy0) * 2:
                continue
            put(px + dx, y, "void")
    bell_cy = oy0 + 4
    for y in range(bell_cy - 2, oy1 + 1):
        hwb = 1 if y < bell_cy else min(3, 1 + (y - bell_cy + 2) // 2)
        for dx in range(-hwb, hwb + 1):
            put(px + dx, y, "apricot" if dx < 0 else "wine")
    # Spire
    sp_h = 18
    for k in range(sp_h):
        y = st_top - 1 - k
        hw3 = int(round((sh_w + 2) * (1.0 - k / sp_h)))
        for dx in range(-hw3, hw3 + 1):
            c = "plum" if dx < 0 else "dusk"
            if dx == -hw3:
                c = "wine"
            elif dx == hw3:
                c = "night"
            put(px + dx, y, c)
    put(px, st_top - 1 - sp_h, "mauve")
    put(px, st_top - 2 - sp_h, "mauve")
    # The one warm window and its glow
    for y in range(wy - 2, wy + 3):
        for x in range(wx - 1, wx + 1):
            put(x, y, "gold" if y > wy - 2 else "apricot")
    put(wx - 1, wy - 3, "apricot")
    for x, y in ((wx - 2, wy), (wx + 1, wy), (wx - 1, wy + 3), (wx, wy + 3)):
        if spec.get((x, y)) in ("dusk", "plum", "night"):
            spec[(x, y)] = "wine"
    scale = float(feat.get("scale", 1.0))
    if not spec or scale <= 0:
        return
    # Scale around the rock's top so the whole landmark fits the camera at the overlook.
    xs, ys = zip(*spec)
    left = max(0, math.floor(px + (min(xs) - px) * scale))
    right = min(W - 1, math.ceil(px + (max(xs) - px) * scale))
    top = max(0, math.floor(py + (min(ys) - py) * scale))
    bottom = min(H - 1, math.ceil(py + (max(ys) - py) * scale))
    for y in range(top, bottom + 1):
        sy = py + round((y - py) / scale)
        for x in range(left, right + 1):
            color = spec.get((px + round((x - px) / scale), sy))
            if color is not None and op[y, x]:
                buf[y, x] = IX[color]


# ------------------------------------------------------------------------------------------ cliff skirt
VIOLET = _lut(["void", "night", "dusk", "plum", "mauve"])
MID = _lut(["night", "dusk", "mauve", "mauve", "stone"])
COLD = _lut(["void", "night", "deep", "dusk", "mauve"])


def _facets(W: int) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    n = W + 64
    fid = np.zeros(n, np.int64)
    fpos = np.zeros(n, np.int64)
    fw = np.ones(n, np.int64)
    x, k = 0, 0
    while x < n:
        w = 10 + int(float(_h1(k, 81)) * 14)
        fid[x:x + w] = k
        fpos[x:x + w] = np.arange(min(w, n - x))
        fw[x:x + w] = w
        x += w
        k += 1
    return fid, fpos, fw


def paint_skirt(C: Any) -> None:
    """One continuous cliff skirt below every south-facing edge of land (void and pit both)."""
    buf, bg, op = C.buf, C.bg, C.open
    H, W = C.H, C.W
    kind = C.land_kind  # per-pixel land kind (K_*) for land pixels
    d = np.zeros((H, W), np.int32)
    rk = np.zeros((H, W), np.uint8)
    cur = np.full(W, 100000, np.int32)
    ck = np.zeros(W, np.uint8)
    for y in range(H):
        o = op[y]
        cur = np.where(o, cur + 1, 0)
        ck = np.where(o, ck, kind[y])
        d[y] = cur
        rk[y] = ck
    rb = np.zeros((H, W), np.int32)
    cur = np.full(W, 100000, np.int32)
    for y in range(H - 1, -1, -1):
        cur = np.where(op[y], cur + 1, 0)
        rb[y] = cur
    opening = d + rb - 1
    C.skirt_d, C.skirt_kind = d, rk

    xs1 = np.arange(W)
    base_h = (28 + 14 * _n1(W, 48.0, 21)).astype(np.float32)
    under_h = (12 + 16 * _n1(W, 18.0, 55) + 6 * _n1(W, 6.0, 56)).astype(np.float32)
    nat = base_h + under_h
    # Openings closed by land below (the crack, gaps): keep most of the sky showing.
    bounded = opening < 5000
    cap = np.where(bounded, np.maximum(6.0, opening * 0.42), 1e6).astype(np.float32)
    T = np.minimum(nat[None, :], cap)
    scale = T / nat[None, :]
    bh = base_h[None, :] * scale
    S = op & (rk == K_LAND) & (d >= 1) & (d <= T)
    # Taper the ends of each skirt run (rocky underside): horizontal distance to open sky in the row.
    sky = op & ~S
    hl = np.zeros((H, W), np.int32)
    cur = np.full(H, 1000, np.int32)
    for x in range(W):
        cur = np.where(sky[:, x], 0, cur + 1)
        hl[:, x] = cur
    cur = np.full(H, 1000, np.int32)
    for x in range(W - 1, -1, -1):
        cur = np.where(sky[:, x], 0, cur + 1)
        hl[:, x] = np.minimum(hl[:, x], cur)
    nz = vnoise_grid(H, W, 6.0, seed=58)
    need = np.maximum(0.0, d - bh * 0.55) * 0.75 + (nz - 0.5) * 3.0
    S &= (d <= 3) | (hl >= need)
    C.skirt = S

    w_val = C.warm
    X = C.ix
    Y = C.iy
    dd = d - 1
    v41 = _n1(W, 8.0, 41)
    drip = (2 + np.where(v41 > 0.52, ((v41 - 0.5) * 8).astype(np.int32), 0))[None, :] + np.zeros_like(d)
    soil_end = drip + 3 + (_n1(W, 11.0, 45) * 3).astype(np.int32)[None, :]
    h46 = hash01_grid(X, Y, 46)
    col = np.zeros((H, W), np.uint8)
    # turf lip
    lip0 = np.where((w_val > 0.42) | (bg < 0.35), IX["jade"], IX["teal"])
    lipm = np.where((dd == 1) & (bg < 0.5 * w_val), IX["teal"], IX["pine"])
    lipm = np.where((dd == drip - 1) & (drip > 2), IX["pine"], lipm)
    turf = np.where(dd == 0, lip0, lipm)
    soil = np.where(dd == drip, IX["night"], np.where((w_val > 0.38) & (h46 > 0.25), IX["plum"], IX["dusk"]))
    # strata
    rd = (dd - soil_end).astype(np.float32)
    rh = np.maximum(8.0, bh - soil_end)
    t = rd / rh
    fid, fpos, fw = _facets(W)
    lean = (_h1(fid, 82) - 0.5)
    xl = np.clip(X + (rd * lean[np.clip(X, 0, W + 63)] * 0.4).astype(np.int32), 0, W + 63)
    f_id, f_p, f_w = fid[xl], fpos[xl], fw[xl]
    ts_split = 0.34 + 0.32 * _h1(f_id, 87)
    lvl = np.where(t < ts_split - 0.06, 2, np.where(t > ts_split + 0.06, 1,
                   np.where((t - ts_split + 0.06) / 0.12 > bg, 1, 2))).astype(np.int32)
    lvl = np.where(rd <= 1, 1, lvl)
    c0 = 1 + (_h1(f_id, 83) * rh * 0.4).astype(np.int32)
    c1 = c0 + (rh * (0.4 + 0.55 * _h1(f_id, 84))).astype(np.int32)
    inb = (rd >= c0) & (rd <= c1)
    lvl = np.where(inb & (f_p == 0), 0, lvl)
    lvl = np.where(inb & (f_p == 1), lvl + np.where((t < 0.65) & (w_val > 0.35), 2, 1), lvl)
    lvl = np.where(inb & (f_p == 2) & (_h1(f_id * 3 + 2, 88) < 0.55), lvl + 1, lvl)
    lvl = np.where(inb & (f_p >= f_w - 2) & (f_p > 2), lvl - 1, lvl)
    ld = 6 + (_h1(f_id, 86) * np.maximum(4.0, rh - 10)).astype(np.int32)
    mid_f = (f_p > 0) & (f_p < f_w - 1)
    lvl = np.where(mid_f & (rd == ld), lvl + 1, np.where(mid_f & (rd == ld + 1), lvl - 1, lvl))
    lvl = np.where(dd >= bh - 2, lvl - 1, lvl)
    lvl = np.clip(lvl, 0, 4)
    r_violet = (w_val > 0.50) | ((w_val > 0.38) & ((w_val - 0.38) / 0.12 > bg))
    r_mid = (w_val > 0.28) | ((w_val > 0.18) & ((w_val - 0.18) / 0.10 > bg))
    strata = np.where(r_violet, VIOLET[lvl], np.where(r_mid, MID[lvl], COLD[lvl]))
    moss = vnoise_grid(H, W, 9.0, seed=181) + 0.25 * vnoise_grid(H, W, 4.0, seed=182) - 0.20 * t
    moss_c = np.where((f_p <= 2) & (w_val > 0.35), IX["jade"], np.where(bg < 0.55, IX["teal"], IX["pine"]))
    strata = np.where(moss > 0.90, moss_c, strata)
    # underside
    uh = np.maximum(1.0, T - bh)
    ut = (dd - bh) / uh
    under = np.where(ut < 0.35, np.where((w_val > 0.65) & (bg < 0.4), IX["plum"], IX["dusk"]),
                     np.where(ut < 0.72, np.where((ut - 0.35) / 0.37 > bg, IX["night"], IX["dusk"]),
                              np.where((ut - 0.72) / 0.28 > bg, IX["void"], IX["night"])))
    under_keep = ~((ut > 0.65) & ~(1.0 - (ut - 0.65) / 0.35 > bg))
    col = np.where(dd < drip, turf, np.where(dd < soil_end, soil, np.where(dd < bh, strata, under)))
    S2 = S & ((dd < bh) | under_keep)
    buf[S2] = col[S2].astype(np.uint8)
    _vines(C, S2)
    # bridges: a thin shadow under the deck
    sh = op & (rk == K_BRIDGE) & (d >= 1) & (d <= 2)
    buf[sh & ~S2] = IX["night"]


def _vines(C: Any, S: np.ndarray) -> None:
    buf, W, H = C.buf, C.W, C.H
    tops = S & (C.skirt_d == 1)
    for vx in range(8, W - 8, 37):
        x = vx + int((float(_h1(vx, 401)) - 0.5) * 20)
        if not (2 <= x < W - 2) or float(_h1(vx, 402)) > 0.55:
            continue
        rows = np.nonzero(tops[:, x])[0]
        for ry in rows:
            vlen = 14 + int(float(_h1(vx * 7 + int(ry), 403)) * 24)
            w_v = 1.0 - x / W
            for k in range(vlen):
                vy = ry + k
                px = x + int(round(math.sin(k * 0.28 + vx) * 1.4))
                if not (0 <= vy < H and 0 <= px < W) or not S[vy, px]:
                    break
                buf[vy, px] = IX["jade"] if (k % 3 == 0 and w_v > 0.35) else (IX["teal"] if k < vlen * 0.75 else IX["pine"])
                if k % 4 == 1 and px + 1 < W and S[vy, px + 1]:
                    buf[vy, px + 1] = IX["pine" if k > 6 else "teal"]
                if k % 5 == 2 and px - 1 >= 0 and S[vy, px - 1]:
                    buf[vy, px - 1] = IX["lime" if w_v > 0.55 else "jade"]


# ---------------------------------------------------------------------------------------------- waterfall
def paint_waterfall(C: Any) -> None:
    """Water that reaches an open edge pours off the cliff as a ribbon of light, widening into mist."""
    buf, bg, op = C.buf, C.bg, C.open
    H, W = C.H, C.W
    d, rk = C.skirt_d, C.skirt_kind
    fall = op & (rk == K_WATER) & (d >= 1)
    cols = np.nonzero(fall.any(axis=0))[0]
    if cols.size == 0:
        return
    xa, xb = int(cols.min()), int(cols.max()) + 1
    rim = np.full(W, -1, np.int32)
    for x in range(xa, xb):
        ys = np.nonzero(fall[:, x] & (d[:, x] == 1))[0]
        if ys.size:
            rim[x] = int(ys[0])
    have = np.nonzero(rim >= 0)[0]
    for x in range(xa, xb):
        if rim[x] < 0:
            lft = have[have < x]
            rgt = have[have > x]
            cand = [int(rim[lft[-1]])] if lft.size else []
            cand += [int(rim[rgt[0]])] if rgt.size else []
            rim[x] = max(cand)
    # One brink: the tile steps lifted to the highest edge nearby, averaged, bowed a little in the middle
    # and rounded at both corners (it may only climb over water tiles, which are impassable either way).
    n = xb - xa
    if n >= 4:
        raw = rim[xa:xb].astype(np.float32)
        lo = np.array([raw[max(0, i - 28):i + 29].min() for i in range(n)], np.float32)
        k = 3
        pad = np.pad(lo, k, mode="edge")
        sm = np.convolve(pad, np.ones(2 * k + 1, np.float32) / (2 * k + 1), mode="valid")
        u = (np.arange(n, dtype=np.float32) + 0.5) / n
        bow = 2.0 * np.sin(np.pi * u)
        ends = np.maximum(0.0, 3.0 - np.minimum(np.arange(n), n - 1 - np.arange(n)))
        rim[xa:xb] = np.round(sm + bow + ends).astype(np.int32)
    wet = op | ~getattr(C, "walk", np.zeros_like(op))  # never over walkable ground
    top = int(rim[rim >= 0].min())
    from .kit import fbm_grid
    RIB = fbm_grid(H, W, 3.0, seed=701, octaves=1, sx=1.35, sy=0.11)
    FOAM = fbm_grid(H, W, 2.0, seed=702, octaves=1, sx=1.8, sy=0.20)
    for y in range(top, H):
        f_t = (y - top) / max(1.0, H - top)
        spread = int(f_t * 9)
        for x in range(xa - spread, xb + spread):
            if not (0 <= x < W):
                continue
            core = xa <= x < xb and rim[x] >= 0 and y >= rim[x]
            if not (op[y, x] or (core and wet[y, x])):
                continue
            b = float(bg[y, x])
            if not core:
                e = min(abs(x - xa), abs(x - (xb - 1)))
                if f_t > 0.4 and b < (f_t - 0.4) * 1.5 * (1.0 - e / max(1, spread + 1)):
                    buf[y, x] = IX["ice" if e <= 2 else "sky"]
                continue
            yy = y - rim[x]
            if yy <= 2:
                col = "cream" if b < 0.72 else "ice"
            elif yy <= 6:
                col = "ice" if b < 0.75 else "sky"
            elif y >= H - 22:
                mt = (y - (H - 22)) / 22.0
                col = ("cream" if (mt > 0.55 and b < 0.52) else "ice") if b < 0.5 + 0.48 * mt else "sky"
            else:
                rib = float(RIB[y, x])
                foam = float(FOAM[y, x])
                edge = min(x - xa, xb - 1 - x)
                if edge <= 1:
                    col = "ice" if foam > 0.45 else "sky"
                elif foam > 0.70 or (rib > 0.72 and b < 0.6):
                    col = "cream" if foam > 0.80 else "ice"
                elif rib > 0.44:
                    col = "ice" if b < (rib - 0.44) * 2.2 else "sky"
                elif rib > 0.24:
                    col = "sky" if b < 0.65 else "blue"
                else:
                    col = "blue"
            buf[y, x] = IX[col]
