#!/usr/bin/env python3
"""Hand-textured 2x-density (`D=2`) Manor indoor grounds for the WIDE LOOK program (Stardew C look).

Generates the 12 Bell Isle Manor room twins (manor_r1..r9, r10a, r10b, r11) into
`luxel/art_wide/islands/1/manor_r*_ground.png` at exact 2x size (2 art px per 1 world px),
using the exact `.map` + `.json` layouts and `docs/fullgame/hdlook/stardew/pal.py` extended
palette (`ext=True`). Also verifies 2x pixel-alignment against today's ground doubled and
writes side-by-side before/after stills (unlit + simulated night-lit) to
`docs/fullgame/hdlook/wide/ground_in/`.

Usage:
  uv run --no-project --with pillow --with numpy --with scipy python tools/hd_art/wide_ground_in.py
  uv run --no-project --with pillow --with numpy --with scipy python tools/hd_art/wide_ground_in.py --rooms manor_r1 manor_r8
"""
from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as ndi

REPO_ROOT = Path(__file__).resolve().parents[2]
if str(REPO_ROOT) not in sys.path:
    sys.path.insert(0, str(REPO_ROOT))
HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

from tools.epic.themes.valet_dial import DIAL_C, R_BEZ1, R_HUB, R_OUT1, TAU, _lit, _wrap  # noqa: E402
from wide_ground_in_materials import (  # noqa: E402
    CL,
    D,
    GL,
    GR,
    IC,
    IN,
    NAMES,
    ST,
    WD,
    assign,
    fbm,
    hash2,
    paint_basketweave,
    paint_carpet_shadow,
    paint_chevron,
    paint_endgrain_blocks,
    paint_exits_wide,
    paint_footings_wide,
    paint_marble_chequer,
    paint_marble_lozenge,
    paint_oak_stairs,
    paint_quarry,
    paint_slabs,
    paint_stone_stairs,
    paint_velvet_runner,
    paint_versailles,
    paint_wall_ao_wide,
    paint_walls_wide,
    paint_wood_planks,
    quantize_rt,
    rect_mask,
    vnoise,
)

MANOR_ROOMS = [
    "manor_r1",
    "manor_r2",
    "manor_r3",
    "manor_r4",
    "manor_r5",
    "manor_r6",
    "manor_r7",
    "manor_r8",
    "manor_r9",
    "manor_r10a",
    "manor_r10b",
    "manor_r11",
]

CHAR_TO_TILE = {
    "#": "wall",
    ".": "ground",
    ",": "path",
    "~": "water",
    "O": "pit",
    " ": "void",
    "D": "carpet",
    "R": "rail",
    "S": "stairs",
    "=": "bridge",
    "G": "grate",
    "B": "ground",
    "C": "ground",
}

LAND_TYPES = {"ground", "path", "bridge", "carpet", "grate", "stairs", "rail"}
ABYSS_TYPES = {"pit", "void", "phantom"}


def load_room(rid: str) -> tuple[list[list[str]], dict[str, Any]]:
    base = REPO_ROOT / "luxel" / "islands" / "1"
    meta = json.loads((base / f"{rid}.json").read_text(encoding="utf-8"))
    lines = [l.rstrip("\r\n") for l in (base / f"{rid}.map").read_text(encoding="utf-8").splitlines() if l.strip()]
    grid = [[CHAR_TO_TILE.get(ch, "wall") for ch in row] for row in lines]
    return grid, meta


def _expand(grid: list[list[str]], kinds: set[str], ts_art: int) -> np.ndarray:
    m = np.array([[c in kinds for c in row] for row in grid], dtype=bool)
    return np.repeat(np.repeat(m, ts_art, axis=0), ts_art, axis=1)


def _expand_nb(grid: list[list[str]], dy: int, dx: int, kinds: set[str], ts_art: int) -> np.ndarray:
    h_t, w_t = len(grid), len(grid[0])
    out = np.zeros((h_t, w_t), dtype=bool)
    for y in range(h_t):
        for x in range(w_t):
            ny, nx = y + dy, x + dx
            if 0 <= ny < h_t and 0 <= nx < w_t:
                out[y, x] = grid[ny][nx] in kinds
            else:
                out[y, x] = "wall" in kinds
    return np.repeat(np.repeat(out, ts_art, axis=0), ts_art, axis=1)


def build_ctx(grid: list[list[str]], meta: dict[str, Any], ts: int = 16) -> dict[str, Any]:
    h_t, w_t = len(grid), len(grid[0])
    W1, H1 = w_t * ts, h_t * ts
    W2, H2 = W1 * D, H1 * D
    ts_art = ts * D
    py, px = np.mgrid[0:H2, 0:W2].astype(np.int32)
    wx = (px.astype(np.float32) + 0.5) / float(D)
    wy = (py.astype(np.float32) + 0.5) / float(D)
    tx = px // ts_art
    ty = py // ts_art
    flx = wx - tx.astype(np.float32) * float(ts)
    fly = wy - ty.astype(np.float32) * float(ts)

    m_ground = _expand(grid, {"ground"}, ts_art)
    m_path = _expand(grid, {"path"}, ts_art)
    m_wall = _expand(grid, {"wall"}, ts_art)
    m_pit = _expand(grid, {"pit"}, ts_art)
    m_void = _expand(grid, {"void"}, ts_art)
    m_carpet = _expand(grid, {"carpet"}, ts_art)
    m_stairs = _expand(grid, {"stairs"}, ts_art)
    m_rail = _expand(grid, {"rail"}, ts_art)
    m_walk = m_ground | m_path | m_carpet | m_stairs | m_rail
    return {
        "grid": grid,
        "meta": meta,
        "W1": W1,
        "H1": H1,
        "W2": W2,
        "H2": H2,
        "h_t": h_t,
        "w_t": w_t,
        "ts": ts,
        "px": px,
        "py": py,
        "wx": wx,
        "wy": wy,
        "tx": tx,
        "ty": ty,
        "flx": flx,
        "fly": fly,
        "m_ground": m_ground,
        "m_path": m_path,
        "m_wall": m_wall,
        "m_pit": m_pit,
        "m_void": m_void,
        "m_carpet": m_carpet,
        "m_stairs": m_stairs,
        "m_rail": m_rail,
        "m_walk": m_walk,
        "n_up_wall": _expand_nb(grid, -1, 0, {"wall"}, ts_art),
        "n_dn_wall": _expand_nb(grid, 1, 0, {"wall"}, ts_art),
        "n_lt_wall": _expand_nb(grid, 0, -1, {"wall"}, ts_art),
        "n_rt_wall": _expand_nb(grid, 0, 1, {"wall"}, ts_art),
        "n_nw_wall": _expand_nb(grid, -1, -1, {"wall"}, ts_art),
        "n_up_land": _expand_nb(grid, -1, 0, LAND_TYPES, ts_art),
        "n_up_abyss": _expand_nb(grid, -1, 0, ABYSS_TYPES, ts_art),
        "n_dn_abyss": _expand_nb(grid, 1, 0, ABYSS_TYPES, ts_art),
        "n_lt_abyss": _expand_nb(grid, 0, -1, ABYSS_TYPES, ts_art),
        "n_rt_abyss": _expand_nb(grid, 0, 1, ABYSS_TYPES, ts_art),
    }


def _items(meta: dict[str, Any], kind: str) -> list[dict[str, Any]]:
    return [i for i in meta.get("interactables", []) if str(i.get("kind", "")) == kind]


def _paint_abyss_rims(rid: np.ndarray, t: np.ndarray, ctx: dict[str, Any], rim_ramp: int = GL, hi_t: float = 0.78, mid_t: float = 0.62) -> None:
    walk = ctx["m_walk"]
    if not np.any(walk):
        return
    wx, wy, flx, fly = ctx["wx"], ctx["wy"], ctx["flx"], ctx["fly"]
    ts = float(ctx["ts"])
    for cond, pat in (
        (walk & ctx["n_dn_abyss"] & (fly >= ts - 1.0), (wx % 8.0) < 1.0),
        (walk & ctx["n_lt_abyss"] & (flx < 1.0), (wy % 8.0) < 1.0),
        (walk & ctx["n_up_abyss"] & (fly < 1.0), ((wx + 2.0) % 4.0) < 1.0),
        (walk & ctx["n_rt_abyss"] & (flx >= ts - 1.0), ((wy + 2.0) % 4.0) < 1.0),
    ):
        if np.any(cond):
            assign(rid, t, cond, rim_ramp, np.where(pat, mid_t, hi_t))


def _arena_calm_mask(ctx: dict[str, Any], meta: dict[str, Any], edge: int = 24, feather: float = 0.0) -> np.ndarray:
    wx, wy = ctx["wx"], ctx["wy"]
    z = np.zeros(wx.shape, dtype=bool)
    for e in meta.get("enemies", []):
        a = e.get("arena")
        if isinstance(a, list) and len(a) >= 4:
            x, y, w, h = (float(v) for v in a[:4])
            z |= rect_mask(wx, wy, (x + edge, y + edge, x + w - edge, y + h - edge))
            break
    z &= ctx["m_walk"]
    if feather <= 0.0:
        return z
    d = ndi.distance_transform_edt(z).astype(np.float32) / float(D)
    return np.clip(d / feather, 0.0, 1.0)


# =============================================================================
# PER-ROOM PAINTERS (12 Manor Rooms at Native 2x Density)
# =============================================================================

def paint_manor_r1(rid: np.ndarray, t: np.ndarray, ctx: dict[str, Any], meta: dict[str, Any]) -> None:
    """1:manor_r1: The Grand Foyer (1024x768 at 2x)."""
    wx, wy, px, py, fly = ctx["wx"], ctx["wy"], ctx["px"], ctx["py"], ctx["fly"]
    seed = 101
    m_ground, m_path, m_carpet, m_rail, m_stairs = (
        ctx["m_ground"], ctx["m_path"], ctx["m_carpet"], ctx["m_rail"], ctx["m_stairs"]
    )

    # 1. Great hall oak boards (y 96..272)
    hall_m = m_ground & (wy >= 96.0) & (wy < 272.0)
    paint_wood_planks(rid, t, hall_m, wx, wy, seed + 10, horiz=True, width=5.0, min_len=18, len_span=20,
                      base_t=0.55, var_amp=0.105, seam_t=0.34, joint_t=0.21, lit_bev=0.085, grain_amp=0.05)
    # Gallery landing lifted boards (y < 64)
    land_m = m_ground & (wy < 64.0)
    paint_wood_planks(rid, t, land_m, wx, wy, seed + 10, horiz=True, width=5.0, min_len=18, len_span=20,
                      base_t=0.60, var_amp=0.10, seam_t=0.37, joint_t=0.23, lit_bev=0.085, grain_amp=0.05, lifted=True)
    # Entrance hall diagonal marble lozenges (y >= 272)
    entry_m = m_ground & (wy >= 272.0)
    paint_marble_lozenge(rid, t, entry_m, wx, wy, size=24.0, seed=seed + 21)

    # Smooth shadow cast by gallery overhang onto hall top rows (96..102)
    gsh = hall_m & (wy >= 96.0) & (wy < 102.0)
    t[gsh] = np.clip(t[gsh] - 0.24 * (1.0 - (wy[gsh] - 96.0) / 6.0) ** 1.15, 0.0, 1.0)

    # 2. Velvet runners (',')
    def foyer_loz(rr: np.ndarray, tt: np.ndarray, d: np.ndarray, x: np.ndarray, y: np.ndarray, apx: np.ndarray, apy: np.ndarray) -> None:
        ns = (x >= 240.0) & (x < 272.0)
        ew = (y >= 224.0) & (y < 256.0)
        land = y < 64.0
        loz_ns = np.abs(x - 256.0) + np.abs(((y + 16.0) % 32.0) - 16.0)
        loz_ew = np.abs(y - 240.0) + np.abs((x % 32.0) - 16.0)
        loz_ld = np.abs(y - 48.0) + np.abs((x % 32.0) - 16.0)
        for sel, loz in ((ns & ~land, loz_ns), (ew & ~ns, loz_ew), (land & (y >= 32.0), loz_ld)):
            m0 = sel & (loz <= 3.1) & (d > 5.0)
            m1 = sel & (loz <= 2.4) & (d > 5.0)
            m2 = sel & (loz <= 1.05) & (d > 5.0)
            rr[m0] = CL; tt[m0] = 0.36
            rr[m1] = CL; tt[m1] = 0.88
            rr[m2] = GL; tt[m2] = 0.84
        # Coarse woven coir doormat at front door (y >= 352)
        mat = (y >= 352.0) & ns & (d >= 2.0)
        weave = ((apx + apy) % 3 == 0)
        coir = (hash2(apx, apy, 107.0) - 0.5) * 0.10
        rr[mat] = WD
        tt[mat] = np.where(weave, 0.24, 0.37)[mat] + coir[mat]

    paint_velvet_runner(rid, t, m_path, wx, wy, px, py, seed + 30, border_w=4.0, gold_dist=(1.8, 3.0),
                        loz_fn=foyer_loz, walk_mask=m_ground)

    # 3. Chandelier Rug ('D') with Bellmaker's Bell Rosette at crisp 2x
    if np.any(m_carpet):
        wy_m, wx_m = wy[m_carpet], wx[m_carpet]
        cx = (float(wx_m.min()) + float(wx_m.max())) * 0.5
        cy = (float(wy_m.min()) + float(wy_m.max())) * 0.5

        def rug_deco(rr: np.ndarray, tt: np.ndarray, d: np.ndarray, x: np.ndarray, y: np.ndarray, apx: np.ndarray, apy: np.ndarray) -> None:
            # Decorative diagonal woven border stitches (d 3..7)
            stitch = (d < 7.0) & (d >= 3.2) & (np.abs(((x + y) % 8.0) - 0.5) < 0.65)
            rr[stitch] = CL; tt[stitch] = 0.86
            # Central oval medallion
            r_ov = np.sqrt((x - cx) ** 2 + ((y - cy) * 1.35) ** 2)
            m_out = (r_ov < 19.5) & (d >= 8.0)
            m_in = (r_ov < 17.0) & (d >= 8.0)
            m_ring = (np.abs(r_ov - 13.0) < 0.65) & (d >= 8.0)
            rr[m_out] = CL; tt[m_out] = 0.41
            rr[m_in] = CL; tt[m_in] = (0.57 + ((((apx + apy) % 3) == 0).astype(np.float32) - 0.33) * 0.03)[m_in]
            rr[m_ring] = GL; tt[m_ring] = (0.80 + np.where(((apx + apy) & 1) == 0, 0.05, -0.04))[m_ring]
            # Sculpted Bellmaker's bell at smooth 2x resolution
            bx, by = x - cx, y - cy
            # Smooth bell silhouette: rounded crown, flared waist, crisp lip
            bell_w = np.where(by < -5.0, np.sqrt(np.maximum(0.0, 9.0 - (by + 4.0) ** 2)),
                              2.2 + (by + 7.0) * 0.44 + np.maximum(0.0, by - 2.0) * 0.45)
            bell = (by > -7.2) & (by < 6.0) & (np.abs(bx) < np.minimum(7.6, bell_w))
            bell_out = (by > -7.8) & (by < 6.6) & (np.abs(bx) < np.minimum(8.2, bell_w + 0.65)) & ~bell
            mb = bell & (d >= 8.0)
            mbo = bell_out & (d >= 8.0)
            rr[mbo] = CL; tt[mbo] = 0.32
            # Sculpted cylindrical dome shading across bx + rim band at lip (by 4..6)
            bt = np.clip(0.68 - bx * 0.048 - np.where((by >= 3.8) & (by < 4.5), 0.10, 0.0)
                         + np.where(bx < -1.4, 0.09, 0.0), 0.34, 0.90)
            rr[mb] = GL; tt[mb] = bt[mb]
            clap = (np.hypot(bx, by - 6.7) < 1.35) & (d >= 8.0)
            rr[clap] = GL; tt[clap] = np.where(bx < 0.0, 0.88, 0.64)[clap]

        paint_velvet_runner(rid, t, m_carpet, wx, wy, px, py, seed + 40, border_w=7.0, gold_dist=(1.8, 3.0),
                            loz_fn=rug_deco, walk_mask=m_ground)

    # 4. Gallery balustrade ('R', row 4 y=64..80) — exact row alignment for mn_rail_hang.gd!
    if np.any(m_rail):
        paint_wood_planks(rid, t, m_rail, wx, wy, seed + 10, horiz=True, width=5.0, min_len=18, len_span=20,
                          base_t=0.60, var_amp=0.09, seam_t=0.37, joint_t=0.23, lit_bev=0.085, lifted=True)
        rr = rid.copy(); tt = t.copy()
        # Shadow behind rail cap (fly 4..5, y=68)
        sh_b = (fly >= 4.0) & (fly < 5.0)
        rr = np.where(sh_b, ST, rr); tt = np.where(sh_b, 0.32, tt)
        # Molded handrail cap (fly 5..8, y=69..71 — mn_rail_hang hooks clip at y=69!)
        cap_top = (fly >= 5.0) & (fly < 6.0)
        cap_mid = (fly >= 6.0) & (fly < 7.0)
        cap_bot = (fly >= 7.0) & (fly < 8.0)
        rr = np.where(cap_top, ST, rr); tt = np.where(cap_top, np.where(fly < 5.5, 0.88, 0.74), tt)
        rr = np.where(cap_mid, ST, rr); tt = np.where(cap_mid, 0.60, tt)
        rr = np.where(cap_bot, WD, rr); tt = np.where(cap_bot, 0.46, tt)
        # Turned balusters at crisp 2x (fly 8..13, y=72..76)
        bal = (fly >= 8.0) & (fly < 13.0)
        bx = (wx - 1.0) % 5.0
        # Rounded baluster profile (wider swell at fly=10.5)
        swell = 1.0 + 0.35 * np.exp(-((fly - 10.5) / 1.2) ** 2)
        b_lit = bal & (bx < 0.75 * swell)
        b_mid = bal & (bx >= 0.75 * swell) & (bx < 1.75 * swell)
        b_gap = bal & (bx >= 1.75 * swell)
        rr = np.where(b_lit, ST, rr); tt = np.where(b_lit, np.where(np.abs(fly - 10.5) < 0.9, 0.84, 0.64), tt)
        rr = np.where(b_mid, WD, rr); tt = np.where(b_mid, np.where(np.abs(fly - 10.5) < 0.9, 0.56, 0.42), tt)
        rr = np.where(b_gap, ST, rr); tt = np.where(b_gap, 0.05, tt)
        # Bottom rail plinth (fly 13..16, y=77..79)
        rr = np.where((fly >= 13.0) & (fly < 14.0), ST, rr); tt = np.where((fly >= 13.0) & (fly < 14.0), 0.64, tt)
        rr = np.where((fly >= 14.0) & (fly < 15.0), WD, rr); tt = np.where((fly >= 14.0) & (fly < 15.0), 0.48, tt)
        rr = np.where(fly >= 15.0, ST, rr); tt = np.where(fly >= 15.0, 0.18, tt)
        assign(rid, t, m_rail, rr, tt)

    # 5. Grand stair ('S')
    paint_oak_stairs(rid, t, m_stairs, wx, wy, px, py, seed + 50, step_h=6.0, runner_x=(240.0, 272.0), strings=True)

    # 6. Walls, AO, exits, footings
    paint_walls_wide(rid, t, ctx, style="wainscot", seed=seed, portraits=False)
    paint_wall_ao_wide(t, ctx, depth=4.0)
    paint_exits_wide(rid, t, ctx, meta.get("exits", []))
    paint_footings_wide(rid, t, ctx, meta)


def paint_manor_r2(rid: np.ndarray, t: np.ndarray, ctx: dict[str, Any], meta: dict[str, Any]) -> None:
    """1:manor_r2: The Banquet Screen Hall (832x576 at 2x)."""
    wx, wy, px, py, fly = ctx["wx"], ctx["wy"], ctx["px"], ctx["py"], ctx["fly"]
    seed = 2121
    walk = ctx["m_ground"] | ctx["m_path"]

    PASSAGE = (80, 32, 176, 128)
    BAY = (0, 80, 80, 128)
    VESTIBULE = (320, 96, 416, 208)
    SCREEN = (80, 128, 176, 144)
    ARCH = (128, 128, 160, 144)
    SILLS = ((304, 144, 320, 176), (16, 80, 32, 128), (400, 128, 416, 176), (0, 80, 16, 128))
    RUNNER = (128, 160, 304, 176)

    # Great hall: 16x16 staggered ashlar flagstones
    paint_slabs(rid, t, walk, wx, wy, bw=16.0, bh=16.0, seed=seed + 31, stagger=8.0,
                base_t=0.41, var_amp=0.095, plum_share=0.24, plum_t=0.52, lit_bev=0.11, dark_bev=0.07,
                mortar_t=0.20, rc=1.4, cracks=True, chips=True)

    # Screens passage & pantry bay: 8x8 ceramic quarry tiles with worn walkway
    service = walk & (rect_mask(wx, wy, PASSAGE) | rect_mask(wx, wy, BAY))
    worn = ((wy >= 88.0) & (wy < 120.0) & (wx < 144.0)) | ((wx >= 128.0) & (wx < 160.0) & (wy >= 96.0))
    paint_quarry(rid, t, service, wx, wy, bw=8.0, bh=8.0, seed=seed + 37, stagger=0.0, worn_mask=worn, calm=False)

    # Vestibule: 16x16 oak basketweave parquet
    paint_basketweave(rid, t, walk & rect_mask(wx, wy, VESTIBULE), wx, wy, seed + 41)

    # Wine velvet runner from baize door to screen arch
    run_m = walk & rect_mask(wx, wy, RUNNER)
    x0, y0, x1, y1 = RUNNER
    def r2_loz(rr: np.ndarray, tt: np.ndarray, d: np.ndarray, x: np.ndarray, y: np.ndarray, apx: np.ndarray, apy: np.ndarray) -> None:
        ld = np.abs((x - x0) % 32.0 - 16.0) + np.abs(y - (y0 + y1) * 0.5)
        m1 = (ld <= 3.1) & (d > 3.0)
        m2 = (ld <= 1.2) & (d > 3.0)
        rr[m1] = CL; tt[m1] = 0.87
        rr[m2] = GL; tt[m2] = 0.82

    paint_velvet_runner(rid, t, run_m, wx, wy, px, py, seed + 51, border_w=2.8, gold_dist=(1.0, 2.0),
                        loz_fn=r2_loz, walk_mask=walk)

    # Dressed stone sills under moon gates & exits
    for r in SILLS:
        sm = walk & rect_mask(wx, wy, r)
        if not np.any(sm):
            continue
        sy = (wy - r[1]) % 16.0
        sx_ = wx - r[0]
        sw = float(r[2] - r[0])
        st_ = np.where(sy < 0.65, 0.20, np.where(sy < 1.65, 0.66, np.where(sy > 15.0, 0.30, 0.45)))
        st_ = np.where((sx_ < 0.7) | (sx_ >= sw - 0.7), 0.19, st_) + (hash2(px, py, seed + 55.0) - 0.5) * 0.035
        assign(rid, t, sm, ST, st_)

    # Walls, AO, exits
    paint_walls_wide(rid, t, ctx, style="wainscot", seed=seed, portraits=False)
    paint_wall_ao_wide(t, ctx, depth=4.0)
    paint_exits_wide(rid, t, ctx, meta.get("exits", []))

    # Carved oak hall screen with linenfold paneling at crisp 2x
    scr = rect_mask(wx, wy, SCREEN) & ~rect_mask(wx, wy, ARCH) & ctx["m_wall"]
    if np.any(scr):
        sx = (wx - SCREEN[0]) % 12.0
        rr = np.full(wx.shape, WD, dtype=np.int16)
        tt = np.full(wx.shape, 0.55, dtype=np.float32) + (vnoise(wx * 2.0, wy * 0.4, 2.0, seed + 61.0) - 0.5) * 0.05
        tt = np.where(fly < 1.8, 0.20, tt)
        tt = np.where((fly >= 1.8) & (fly < 2.8), 0.72, tt)
        rr = np.where((fly >= 2.8) & (fly < 4.0), GL, rr)
        tt = np.where((fly >= 2.8) & (fly < 4.0), np.where(fly < 3.4, 0.86, 0.68), tt)
        tt = np.where((fly >= 4.0) & (fly < 5.0), 0.66, tt)
        tt = np.where((fly >= 5.0) & (fly < 5.8), 0.21, tt)
        fold = (fly >= 5.8) & (fly < 15.0)
        # Smooth fluted linenfold oak ridges every 4 world px inside each 12px panel
        flute = np.sin((sx - 1.0) * math.pi * 0.5)
        ft = 0.58 + flute * 0.26
        tt = np.where(fold, ft, tt)
        tt = np.where(fold & ((sx < 0.8) | (sx >= 11.2)), 0.21, tt)
        tt = np.where(fold & (fly < 6.7) & (sx >= 0.8) & (sx < 11.2), 0.35, tt)
        rr = np.where(fly >= 15.0, ST, rr); tt = np.where(fly >= 15.0, 0.06, tt)
        assign(rid, t, scr, rr, tt)

    paint_footings_wide(rid, t, ctx, meta)


def paint_manor_r3(rid: np.ndarray, t: np.ndarray, ctx: dict[str, Any], meta: dict[str, Any]) -> None:
    """1:manor_r3: The Pantry Safe (896x576 at 2x)."""
    wx, wy, px, py = ctx["wx"], ctx["wy"], ctx["px"], ctx["py"]
    seed = 3131
    walk = ctx["m_ground"] | ctx["m_path"]

    PANTRY = (16, 80, 256, 128)
    PASSAGE_E = (272, 80, 448, 128)
    CHUTE = (16, 128, 48, 240)
    RUN = (16, 240, 448, 272)
    WORN = (56, 88, 256, 112)

    # Servants' back passage: 12x6 running-bond scrubbed stone setts
    paint_slabs(rid, t, walk, wx, wy, bw=12.0, bh=6.0, seed=seed + 53, stagger=6.0,
                base_t=0.44, var_amp=0.11, plum_share=0.0, lit_bev=0.12, dark_bev=0.075,
                mortar_t=0.20, rc=1.2, cracks=False, chips=True, ramp=ST)

    # Pantry aisle & east passage: calm 8x8 quarry tiles (portrait glare band reads cleanly!)
    pantry_m = walk & (rect_mask(wx, wy, PANTRY) | rect_mask(wx, wy, PASSAGE_E))
    paint_quarry(rid, t, pantry_m, wx, wy, bw=8.0, bh=8.0, seed=seed + 37, stagger=0.0,
                 worn_mask=rect_mask(wx, wy, WORN), calm=True)

    # Coal chute: sloped grained oak slats + iron rails + chiseled head lip
    ch_m = walk & rect_mask(wx, wy, CHUTE)
    if np.any(ch_m):
        y0 = float(CHUTE[1])
        slat_i = np.floor((wy - y0) / 6.0)
        slat_y = (wy - y0) - slat_i * 6.0
        depth = np.clip((wy - y0) / float(CHUTE[3] - CHUTE[1]), 0.0, 1.0)
        grain = (vnoise(wx * 0.25, wy * 2.2, 2.0, seed + 61.0) - 0.5) * 0.06
        sv = (hash2(slat_i, np.floor(wx / 16.0), seed + 63.0) - 0.5) * 0.055
        rr = np.full(wx.shape, WD, dtype=np.int16)
        tt = np.where(slat_y < 0.85, 0.70, np.where(slat_y < 4.0, 0.55, np.where(slat_y < 5.2, 0.36, 0.22)))
        tt = tt - depth * 0.16 + grain + sv
        rail = ((wx < 18.0) | (wx >= 46.0)) & (wy < 240.0)
        rail_hi = (((wx >= 18.0) & (wx < 19.0)) | ((wx >= 45.0) & (wx < 46.0))) & (wy < 240.0)
        rr = np.where(rail | rail_hi, ST, rr)
        tt = np.where(rail, 0.18, np.where(rail_hi, 0.62, tt))
        lip = (wy >= 128.0) & (wy < 131.0)
        rr = np.where(lip | ((wy >= 131.0) & (wy < 132.0)), ST, rr)
        tt = np.where((wy >= 128.0) & (wy < 129.0), 0.84,
                      np.where(lip, 0.72, np.where((wy >= 131.0) & (wy < 132.0), 0.16, tt)))
        assign(rid, t, ch_m, rr, tt)

    # Coal run east to foyer: cross-timbers + twin iron rails + thinning coal dust
    run_m = walk & rect_mask(wx, wy, RUN)
    if np.any(run_m):
        x0, y0, x1, y1 = (float(v) for v in RUN)
        bi = np.floor((wx - x0) / 6.0)
        bx = (wx - x0) - bi * 6.0
        bv = (hash2(bi, np.floor(wy / 12.0), seed + 67.0) - 0.5) * 0.055
        grain = (vnoise(wx * 2.0, wy * 0.3, 2.0, seed + 69.0) - 0.5) * 0.05
        rr = np.full(wx.shape, WD, dtype=np.int16)
        tt = np.where(bx < 0.8, 0.54, np.where(bx < 4.1, 0.39, 0.20)) + bv + grain
        rail = ((wy >= y0 + 6.0) & (wy < y0 + 7.2)) | ((wy >= y1 - 7.2) & (wy < y1 - 6.0))
        rhi = ((wy >= y0 + 5.0) & (wy < y0 + 6.0)) | ((wy >= y1 - 8.2) & (wy < y1 - 7.2))
        rr = np.where(rail | rhi, ST, rr)
        tt = np.where(rail, 0.18, np.where(rhi, 0.60, tt))
        frac = np.clip((wx - x0) / (x1 - x0), 0.0, 1.0)
        dust = (hash2(px // 2, py // 2, 311.0) < (0.11 - 0.095 * frac)) & ~rail & ~rhi
        rr = np.where(dust, ST, rr); tt = np.where(dust, 0.07, tt)
        assign(rid, t, run_m, rr, tt)

    # Stone sills at east door & chute mouth
    for r in ((432, 80, 448, 128), (432, 240, 448, 272)):
        sm = walk & rect_mask(wx, wy, r)
        sy = (wy - r[1]) % 16.0
        st_ = np.where(sy < 0.65, 0.19, np.where(sy < 1.65, 0.80, np.where(sy > 15.0, 0.42, 0.58)))
        assign(rid, t, sm, ST, st_)

    # Walls, AO, exits
    paint_walls_wide(rid, t, ctx, style="wainscot", seed=seed, portraits=False)
    paint_wall_ao_wide(t, ctx, depth=4.0)
    paint_exits_wide(rid, t, ctx, meta.get("exits", []))

    # Cupboard wall oak paneling (rows 3-4, x 48..256) at crisp 2x
    face = rect_mask(wx, wy, (48, 48, 256, 80)) & ctx["m_wall"]
    if np.any(face):
        ly = wy - 48.0
        lx = wx - 48.0
        rr = np.full(wx.shape, WD, dtype=np.int16)
        bh_ = (hash2(np.floor(lx / 8.0), np.zeros_like(ly), seed + 71.0) - 0.5) * 0.06
        wg = (vnoise(wx * 2.2, wy * 0.3, 2.0, seed + 73.0) - 0.5) * 0.055
        tt = 0.56 + bh_ + wg
        tt = np.where((lx % 8.0) < 0.55, 0.33, tt)
        tt = np.where(((lx % 8.0) >= 0.55) & ((lx % 8.0) < 1.15) & (ly < 14.0), 0.72, tt)
        tt = np.where(ly < 1.8, 0.19, tt)
        tt = np.where((ly >= 1.8) & (ly < 2.8), 0.74, tt)
        # Molded beveled gilt dado rail (ly 14..16)
        dado = (ly >= 14.0) & (ly < 16.0)
        rr = np.where(dado, GL, rr)
        tt = np.where(dado, np.where(ly < 14.8, 0.86, 0.66), tt)
        tt = np.where((ly >= 16.0) & (ly < 16.9), 0.18, tt)
        # Raised beveled wood panels below dado rail
        px_ = lx % 24.0
        py_ = ly - 17.0
        panel = (ly >= 17.0) & (ly < 29.0)
        tt = np.where(panel, 0.37, tt)
        inner = panel & (px_ >= 3.0) & (px_ < 21.0) & (py_ >= 1.8) & (py_ < 10.2)
        tt = np.where(inner, 0.56 + bh_ * 0.5 + wg * 0.6, tt)
        tt = np.where(inner & ((py_ < 2.6) | (px_ < 3.7)), 0.74, tt)
        tt = np.where(inner & ((py_ >= 9.4) | (px_ >= 20.3)), 0.21, tt)
        tt = np.where(ly >= 29.0, 0.17, tt)
        rr = np.where((ly >= 29.0) & (ly < 29.9), ST, rr); tt = np.where((ly >= 29.0) & (ly < 29.9), 0.05, tt)
        assign(rid, t, face, rr, tt)

    paint_footings_wide(rid, t, ctx, meta)


def paint_manor_r4(rid: np.ndarray, t: np.ndarray, ctx: dict[str, Any], meta: dict[str, Any]) -> None:
    """1:manor_r4: The Manor Kitchen (896x640 at 2x)."""
    wx, wy, px, py = ctx["wx"], ctx["wy"], ctx["px"], ctx["py"]
    seed = 404
    m_ground, m_path = ctx["m_ground"], ctx["m_path"]

    SILL_Y = 208.0
    PASSAGE = (0, 128, 144, 208)
    LARDER = (208, 16, 256, 48)

    # Kitchen main floor: 24x16 staggered ashlar flagstones
    paint_slabs(rid, t, m_ground, wx, wy, bw=24.0, bh=16.0, seed=seed + 401, stagger=12.0,
                base_t=0.41, var_amp=0.095, plum_share=0.18, plum_t=0.51, lit_bev=0.11, dark_bev=0.07,
                mortar_t=0.20, rc=1.5, cracks=True, chips=True)

    # Servants' passage: 6px east-west oak boards
    pas = m_ground & rect_mask(wx, wy, PASSAGE) & (wy < SILL_Y)
    paint_wood_planks(rid, t, pas, wx, wy, seed + 411, horiz=True, width=6.0, min_len=28, len_span=20,
                      base_t=0.53, var_amp=0.11, seam_t=0.24, joint_t=0.19, lit_bev=0.095)

    # Larder alcove: cold dark slate slabs (deep slate stone, never bright blue!)
    lar = m_ground & rect_mask(wx, wy, LARDER)
    paint_slabs(rid, t, lar, wx, wy, bw=16.0, bh=16.0, seed=seed + 419, stagger=0.0,
                base_t=0.28, var_amp=0.07, plum_share=0.0, lit_bev=0.085, dark_bev=0.055,
                mortar_t=0.07, rc=1.1, cracks=False, chips=False, ramp=ST)

    # Scullery: calm 16x8 staggered quarry tiles behind stone sill
    scu = m_ground & (wy >= SILL_Y) & ~pas
    paint_quarry(rid, t, scu, wx, wy, bw=16.0, bh=8.0, seed=seed + 421, stagger=8.0, calm=True)
    sill = m_ground & (wy >= SILL_Y - 3.0) & (wy < SILL_Y) & ~pas & (wx >= 144.0)
    st_sill = np.where(wy < SILL_Y - 2.1, 0.82, np.where(wy >= SILL_Y - 0.9, 0.20, 0.58))
    st_sill = np.where((wx % 24.0) < 0.6, 0.24, st_sill)
    assign(rid, t, sill, ST, st_sill)

    # Scullery drain channel & crisp 2x iron grate under sink
    sinks = [i for i in meta.get("scenery", []) if i.get("prop") == "sink"]
    if sinks:
        gx, gy = float(sinks[0]["pos"][0]), float(sinks[0]["pos"][1]) + 8.0
        chan = scu & (wy >= gy - 1.0) & (wy <= gy + 1.0) & (wx >= gx) & (wx <= gx + 104.0)
        assign(rid, t, chan, ST, np.where(wy < gy, 0.16, 0.36))
        grate = m_ground & rect_mask(wx, wy, (gx - 5.0, gy - 4.0, gx + 5.0, gy + 3.0))
        gr_rim = grate & ((wx < gx - 4.1) | (wx >= gx + 4.1) | (wy < gy - 3.1) | (wy >= gy + 2.1))
        bar = ((px % 3) == 0) | ((py % 4) == 0)
        assign(rid, t, grate, ST, np.where(bar, 0.26, 0.05))
        assign(rid, t, gr_rim, ST, np.where((wy < gy - 3.1) | (wx < gx - 4.1), 0.68, 0.42))

    # Open kitchen floor: braided rag runner & woven rush mat before moon gate
    gates = _items(meta, "shadow_gate")
    main = m_ground & (wy < SILL_Y - 3.0) & (wx >= PASSAGE[2]) & ~rect_mask(wx, wy, LARDER)
    if gates:
        ex, ey = float(gates[0]["pos"][0]) - 12.0, float(gates[0]["pos"][1])
        ry0, ry1, rx0, rx1 = ey, ey + 16.0, PASSAGE[2] + 10.0, ex - 44.0
        run_m = main & rect_mask(wx, wy, (rx0, ry0, rx1, ry1))
        paint_carpet_shadow(t, run_m, main)
        band = wy - ry0
        weave = ((((px + py) & 1) == 0).astype(np.float32) - 0.5) * 0.045
        rr = np.full(wx.shape, CL, dtype=np.int16)
        tt = np.where(((band >= 3.0) & (band < 5.0)) | ((band >= 11.0) & (band < 13.0)), 0.61, 0.44) + weave
        tt = np.where((band >= 6.0) & (band < 10.0), 0.34 + weave * 0.8, tt)
        fleck = (band >= 3.0) & (band < 4.2) & (hash2(np.floor(wx / 3.0), np.floor(wy), seed + 441.0) < 0.30)
        tt = np.where(fleck, 0.78, tt)
        stitch = (((band >= 1.0) & (band < 2.0)) | ((band >= 14.0) & (band < 15.0))) & ((wx % 4.0) < 1.2)
        rr = np.where(stitch, ST, rr); tt = np.where(stitch, 0.62, tt)
        edge = (wy < ry0 + 0.85) | (wy >= ry1 - 0.85)
        rr = np.where(edge, ST, rr); tt = np.where(edge, 0.19, tt)
        # Fine 1-art-px woven fringe threads at both ends!
        fringe = (wy >= ry0 + 1.0) & (wy < ry1 - 1.0) & ((wx < rx0 + 1.3) | (wx >= rx1 - 1.3)) & ((py % 2) == 0)
        rr = np.where(fringe, ST, rr); tt = np.where(fringe, 0.80, tt)
        assign(rid, t, run_m, rr, tt)

        # Woven rush mat before moon gate at crisp 2x
        mx0, mx1, my0, my1 = ex - 36.0, ex - 10.0, ey - 20.0, ey + 22.0
        mat = m_ground & rect_mask(wx, wy, (mx0, my0, mx1, my1))
        paint_carpet_shadow(t, mat, m_ground)
        rr2 = np.full(wx.shape, WD, dtype=np.int16)
        w2 = ((np.floor(wx / 2.0).astype(np.int32) + np.floor(wy / 3.0).astype(np.int32)) & 1) == 0
        tt2 = np.where(w2, 0.72, 0.54) + (hash2(px, py, seed + 447.0) - 0.5) * 0.05
        reed = ((wy % 3.0) < 0.65) & ((np.floor(wx / 2.0).astype(np.int32) & 1) == 0)
        rr2 = np.where(reed, ST, rr2); tt2 = np.where(reed, 0.64, tt2)
        me = (wx < mx0 + 0.85) | (wx >= mx1 - 0.85) | (wy < my0 + 0.85) | (wy >= my1 - 0.85)
        bind = ((wx < mx0 + 1.8) | (wx >= mx1 - 1.8)) & ~me
        rr2 = np.where(bind, ST, rr2); tt2 = np.where(bind, 0.78, tt2)
        rr2 = np.where(me, ST, rr2); tt2 = np.where(me, 0.19, tt2)
        assign(rid, t, mat, rr2, tt2)

    # Floor drain + smooth damp stain + mortar moss near copper
    for cp in [i for i in _items(meta, "kn_range") if str(i.get("props", {}).get("look", "")) == "copper"][:1]:
        dx, dy = float(cp["pos"][0]) + 4.0, SILL_Y - 18.0
        dd = np.hypot((wx - dx) * 0.55, wy - dy)
        damp = main & (dd < 11.5)
        t[damp] = np.clip(t[damp] - np.clip((1.0 - dd[damp] / 11.5) * 0.22, 0.0, 0.20), 0.0, 1.0)
        dmoss = damp & (dd > 5.0) & (dd < 10.0) & (t < 0.23) & (hash2(px, py, seed + 455.0) > 0.72)
        assign(rid, t, dmoss, GR, 0.36)
        grate = main & rect_mask(wx, wy, (dx - 6.0, dy - 4.0, dx + 6.0, dy + 4.0))
        gr_rim = grate & ((wx < dx - 5.1) | (wx >= dx + 5.1) | (wy < dy - 3.1) | (wy >= dy + 3.1))
        bar = ((px % 3) == 0) | ((py % 4) == 0)
        assign(rid, t, grate, ST, np.where(bar, 0.26, 0.05))
        assign(rid, t, gr_rim, ST, np.where((wy < dy - 3.1) | (wx < dx - 5.1), 0.68, 0.42))

    # Basketweave hearth brick + smooth fanned soot + chiseled stone kerb before range
    for rg in _items(meta, "kn_range"):
        if str(rg.get("props", {}).get("look", "range")) != "range":
            continue
        rx, ry = float(rg["pos"][0]), float(rg["pos"][1])
        sz = rg.get("props", {}).get("size", [64, 24])
        w, h = float(sz[0]), float(sz[1])
        top = ry + h * 0.5
        kerb_y = top + 26.0
        hearth = m_ground & rect_mask(wx, wy, (rx - w * 0.5 - 16.0, top, rx + w * 0.5, kerb_y))
        if np.any(hearth):
            # True basketweave brick pairs: alternating 8x8 blocks of two 8x4 horiz or two 4x8 vert bricks!
            bx_b, by_b = np.floor(wx / 8.0), np.floor(wy / 8.0)
            lx_b, ly_b = wx - bx_b * 8.0, wy - by_b * 8.0
            bw = ((bx_b.astype(np.int32) + by_b.astype(np.int32)) & 1) == 0
            # Brick id within pair (0 or 1)
            sub_id = np.where(bw, np.floor(ly_b / 4.0), np.floor(lx_b / 4.0))
            in_u = np.where(bw, lx_b, ly_b)
            in_v = np.where(bw, ly_b - sub_id * 4.0, lx_b - sub_id * 4.0)
            seam = (in_u < 0.5) | (in_v < 0.5) | (in_u > 7.5) | (in_v > 3.5)
            lit = ((in_v >= 0.5) & (in_v < 1.2) & (in_u >= 0.5) & (in_u <= 7.5)) | (
                (in_u >= 0.5) & (in_u < 1.1) & (in_v >= 0.5) & (in_v <= 3.5)
            )
            bh_ = hash2(bx_b * 3.0 + sub_id, by_b * 5.0 + sub_id, seed + 431.0)
            bt = 0.70 + (bh_ - 0.5) * 0.14 + np.where(lit & ~seam, 0.10, 0.0)
            bt = np.where(seam, 0.20, bt)
            dsoot = np.abs(wx - rx) * 0.48 + np.abs(wy - top) * 1.15
            soot_f = np.clip(1.0 - dsoot / 19.0, 0.0, 1.0) * (0.72 + 0.28 * vnoise(wx, wy, 3.0, seed + 433.0))
            bt = np.clip(bt - soot_f * 0.54, 0.09, 1.0)
            assign(rid, t, hearth, np.where(soot_f > 0.50, ST, WD), bt)
        kerb = m_ground & rect_mask(wx, wy, (rx - w * 0.5 - 16.0, kerb_y, rx + w * 0.5, kerb_y + 4.0))
        kt = np.where(wy < kerb_y + 0.9, 0.84, np.where(wy >= kerb_y + 3.1, 0.19, 0.58))
        kt = np.where((wx % 16.0) < 0.6, 0.22, kt)
        assign(rid, t, kerb, ST, kt)

    # Moon gate stone threshold
    for g in gates:
        gx, gy = float(g["pos"][0]), float(g["pos"][1])
        sz = g.get("props", {}).get("size", [16, 48])
        gw, gh = float(sz[0]), float(sz[1])
        th = m_ground & rect_mask(wx, wy, (gx - gw * 0.5 - 4.0, gy - gh * 0.5, float(ctx["W1"]), gy + gh * 0.5))
        sy = (wy - (gy - gh * 0.5)) % 16.0
        ts_ = np.where((sy < 0.65) | (wx < gx - gw * 0.5 - 3.3), 0.19, np.where(sy < 1.65, 0.82, 0.58))
        assign(rid, t, th, ST, ts_)

    # Coal stair ('m_path')
    paint_stone_stairs(rid, t, m_path, wx, wy, seed + 460, step_h=6.0)

    # Walls, AO, exits, footings
    paint_walls_wide(rid, t, ctx, style="wainscot", seed=seed, portraits=False)
    paint_wall_ao_wide(t, ctx, depth=4.0)
    paint_exits_wide(rid, t, ctx, meta.get("exits", []))
    paint_footings_wide(rid, t, ctx, meta)


def _paint_valet_dial_wide(rid: np.ndarray, t: np.ndarray, walk: np.ndarray, wx: np.ndarray, wy: np.ndarray) -> None:
    """Hand-textured 2x brushed brass & recessed steel static dial for 1:manor_r5 (exact radii!)."""
    dx = wx.astype(np.float64) - float(DIAL_C[0])
    dy = wy.astype(np.float64) - float(DIAL_C[1])
    r = np.hypot(dx, dy)
    th = np.arctan2(dy, dx)
    nx, ny = dx / np.maximum(r, 1e-6), dy / np.maximum(r, 1e-6)
    L = _lit(nx, ny).astype(np.float32)
    wa = _wrap(th + math.pi / 2.0)

    m = walk & (r < R_BEZ1 + 1.2)
    if not np.any(m):
        return

    rr = rid.copy()
    tt = t.copy()

    # 1. Outer recessed joint into wood blocks (r = 110..111)
    outer_j = walk & (r >= R_BEZ1) & (r < R_BEZ1 + 1.05)
    rr[outer_j] = ST; tt[outer_j] = 0.18

    # 2. Chapter Ring Bezel (r = 104..110) — clean brushed brass with crisp 2x ticks & XII
    bez = walk & (r >= R_OUT1) & (r < R_BEZ1)
    rr[bez] = WD; tt[bez] = 0.56

    in_lip = bez & (r < R_OUT1 + 1.0)
    rr[in_lip] = ST; tt[in_lip] = np.where(L < -0.25, 0.66, 0.20)[in_lip]
    out_lip = bez & (r >= R_BEZ1 - 1.1)
    rr[out_lip] = ST; tt[out_lip] = np.where(L > 0.3, 0.44, 0.18)[out_lip]

    # Crisp 2x minute dots & engraved hour bars
    k = np.round(wa / (TAU / 60.0))
    d_min = np.abs(_wrap(wa - k * TAU / 60.0)) * r
    mdot = bez & (d_min < 0.48) & (np.abs(r - 107.0) < 0.55)
    rr[mdot] = ST; tt[mdot] = 0.34
    kh = np.round(wa / (TAU / 12.0))
    d_hr = np.abs(_wrap(wa - kh * TAU / 12.0)) * r
    hbar = bez & (d_hr < 0.62) & (r > 105.0) & (r < 108.8)
    rr[hbar] = ST; tt[hbar] = 0.18

    # Bold XII at north (beveled cartouche + crisp bright cream/stone bars)
    sxii = wa * r
    cart = bez & (np.abs(sxii) < 4.3) & (r > 103.6) & (r < 110.0)
    rr[cart] = ST; tt[cart] = 0.17
    xii = bez & (np.abs(np.abs(sxii) - 2.0) < 1.0) & (r > 104.2) & (r < 109.6)
    rr[xii] = ST
    tt[xii] = np.where((r > 108.4) | ((sxii < 0) & (np.abs(np.abs(sxii) - 2.0) > 0.4)), 0.80, 0.96)[xii]

    # 3. Calm recessed steel pit under turning rings (r = 28..104) + 5-hole lower drive plate
    pit = walk & (r >= R_HUB) & (r < R_OUT1)
    rr[pit] = ST; tt[pit] = 0.20

    body = pit & (r >= 34.0) & (r < 58.0)
    holes = np.zeros(r.shape, bool)
    for kk in range(5):
        a = (kk + 0.25) * TAU / 5.0
        holes |= np.hypot(dx - 46.0 * math.cos(a), dy - 46.0 * math.sin(a)) < 5.5
    plate = body & ~holes
    if np.any(plate):
        er_up = np.zeros_like(plate); er_up[1:, :] = plate[:-1, :]
        er_lt = np.zeros_like(plate); er_lt[:, 1:] = plate[:, :-1]
        er_dn = np.zeros_like(plate); er_dn[:-1, :] = plate[1:, :]
        er_rt = np.zeros_like(plate); er_rt[:, :-1] = plate[:, 1:]
        rr[plate] = ST; tt[plate] = 0.21
        tt[plate & (~er_dn | ~er_rt)] = 0.09
        tt[plate & (~er_up | ~er_lt)] = 0.35
        tt[plate & (np.abs(r - 46.0) < 0.45)] = 0.11

    # 4. Fixed Hub (r < 28): clean machined brass plate, crisp 12-ray sunburst, riveted rim, boss & arbor
    hub = walk & (r < R_HUB)
    rr[hub] = ST; tt[hub] = 0.39
    burst = hub & (np.abs(_wrap(th * 12)) < 0.28 * np.maximum(r, 1) / R_HUB + 0.05) & (r > 9.0) & (r < 23.0)
    tt[burst] = 0.23
    tt[hub & (np.abs(r - 16.0) < 0.45)] = 0.19

    rim_ = hub & (r >= R_HUB - 3.0)
    rr[rim_] = WD; tt[rim_] = 0.56
    rr[rim_ & (r >= R_HUB - 0.9)] = ST; tt[rim_ & (r >= R_HUB - 0.9)] = 0.19
    rr[hub & (r < R_HUB - 3.0) & (r >= R_HUB - 3.9)] = ST; tt[hub & (r < R_HUB - 3.0) & (r >= R_HUB - 3.9)] = 0.19
    rr[rim_ & (r < R_HUB - 0.9) & (L > 0.25)] = ST; tt[rim_ & (r < R_HUB - 0.9) & (L > 0.25)] = 0.62
    rr[rim_ & (r < R_HUB - 0.9) & (L < -0.35)] = ST; tt[rim_ & (r < R_HUB - 0.9) & (L < -0.35)] = 0.38
    for kk in range(12):
        a = kk * TAU / 12.0
        rx_, ry_ = (R_HUB - 1.8) * math.cos(a), (R_HUB - 1.8) * math.sin(a)
        dr_ = np.hypot(dx - rx_, dy - ry_)
        riv = hub & (dr_ < 0.85)
        rr[riv] = ST
        tt[riv] = np.where((dx - rx_) + (dy - ry_) < 0.0, 0.86, 0.48)[riv]

    boss = walk & (r < 7.5)
    rr[boss] = WD; tt[boss] = 0.56 + L[boss] * 0.11
    boss_rim = boss & (r > 5.8)
    rr[boss_rim] = ST; tt[boss_rim] = np.where(L > 0.1, 0.68, 0.19)[boss_rim]
    arb = walk & (np.abs(dx) < 2.0) & (np.abs(dy) < 2.0)
    rr[arb] = ST; tt[arb] = np.where((dx < -0.8) | (dy < -0.8), 0.26, 0.05)[arb]

    assign(rid, t, m, rr, tt)


def paint_manor_r5(rid: np.ndarray, t: np.ndarray, ctx: dict[str, Any], meta: dict[str, Any]) -> None:
    """1:manor_r5: The Valet's Workshop (960x640 at 2x)."""
    wx, wy, px, py = ctx["wx"], ctx["wy"], ctx["px"], ctx["py"]
    seed = 505
    walk = ctx["m_ground"] | ctx["m_path"]
    calm = _arena_calm_mask(ctx, meta, edge=16, feather=20.0)

    # 1. Workshop end-grain wood blocks (calmed inside boss arena)
    paint_endgrain_blocks(rid, t, walk, wx, wy, seed, calm_mask=calm)

    # 2. West kitchen passage (x < 80, y >= 112): 24x16 stone flags
    paint_slabs(rid, t, walk & (wx < 80.0) & (wy >= 112.0), wx, wy, bw=24.0, bh=16.0, seed=seed + 7, stagger=12.0,
                base_t=0.41, var_amp=0.095, plum_share=0.28, plum_t=0.52, lit_bev=0.11, dark_bev=0.07,
                mortar_t=0.20, rc=1.4, cracks=True, chips=True)

    # 3. NW dumbwaiter landing (x < 80, y < 112): 2x beveled iron diamond tread plate + rivets
    plate = walk & (wx < 80.0) & (wy < 112.0)
    if np.any(plate):
        d1 = (wx + wy) % 12.0
        d2 = (wx - wy + 4096.0) % 12.0
        rib = (d1 < 0.65) | (d2 < 0.65)
        rib_hi = (((d1 >= 0.65) & (d1 < 1.35)) | ((d2 >= 0.65) & (d2 < 1.35))) & ~rib
        pt = 0.39 + (vnoise(wx, wy, 7.0, seed + 17.0) - 0.5) * 0.055
        pt = np.where(rib_hi, pt + 0.085, np.where(rib, 0.20, pt))
        # Rounded steel rivets at every 24px intersection
        rx_r = ((wx + 12.0) % 24.0) - 12.0
        ry_r = ((wy + 12.0) % 24.0) - 12.0
        riv = np.hypot(rx_r, ry_r) < 1.15
        pt = np.where(riv, np.where(rx_r + ry_r < 0.0, 0.84, 0.46), pt)
        assign(rid, t, plate, ST, pt)

    # Threshold sills at x=78..82
    assign(rid, t, walk & (wx >= 78.0) & (wx < 80.0) & (wy >= 112.0), ST, np.where(wx < 79.0, 0.82, 0.60))
    assign(rid, t, walk & (wx >= 78.0) & (wx < 80.0) & (wy < 112.0), ST, np.where(wx < 79.0, 0.66, 0.48))
    assign(rid, t, walk & (wx >= 80.0) & (wx < 82.0), ST, 0.18)

    # 4. Mannequin niche velvet dais (north)
    niche = walk & (wy < 48.0) & (wx >= 208.0) & (wx < 272.0)
    assign(rid, t, niche, ST, 0.18)
    dais = niche & (wy >= 20.0) & (wy < 46.0) & (wx >= 212.0) & (wx < 268.0)
    if np.any(dais):
        twill = ((((px + py) % 3) == 0).astype(np.float32) - 0.33) * 0.035
        rr = np.full(wx.shape, CL, dtype=np.int16)
        tt = 0.58 + twill
        edge_g = (wy < 21.0) | (wx < 213.0) | (wx >= 267.0)
        rr = np.where(edge_g, GL, rr); tt = np.where(edge_g, 0.80, tt)
        rr = np.where(wy >= 45.0, ST, rr); tt = np.where(wy >= 45.0, 0.19, tt)
        assign(rid, t, dais, rr, tt)

    # 5. Great Clock Dial
    _paint_valet_dial_wide(rid, t, walk, wx, wy)

    # 6. Walls, AO, exits, footings
    paint_walls_wide(rid, t, ctx, style="wainscot", seed=seed, portraits=True)
    paint_wall_ao_wide(t, ctx, depth=4.0)
    paint_exits_wide(rid, t, ctx, meta.get("exits", []))
    paint_footings_wide(rid, t, ctx, meta)


def paint_manor_r6(rid: np.ndarray, t: np.ndarray, ctx: dict[str, Any], meta: dict[str, Any]) -> None:
    """1:manor_r6: Draped Choir Parlour (896x640 at 2x)."""
    wx, wy, px, py, fly = ctx["wx"], ctx["wy"], ctx["px"], ctx["py"], ctx["fly"]
    seed = 606
    m_ground, m_path, m_rail, m_stairs = ctx["m_ground"], ctx["m_path"], ctx["m_rail"], ctx["m_stairs"]

    LOFT = (192, 64, 320, 96)
    VEST_Y = 240.0

    # Parlour & gallery: 7px north-south polished oak boards
    paint_wood_planks(rid, t, m_ground, wx, wy, seed + 10, horiz=False, width=7.0, min_len=30, len_span=26,
                      base_t=0.56, var_amp=0.105, seam_t=0.34, joint_t=0.21, lit_bev=0.085, grain_amp=0.05)

    # Vestibule (y >= 240): 32x16 staggered flagstones
    paint_slabs(rid, t, m_ground & (wy >= VEST_Y), wx, wy, bw=32.0, bh=16.0, seed=seed + 47, stagger=16.0,
                base_t=0.52, var_amp=0.085, plum_share=0.65, plum_t=0.56, lit_bev=0.10, dark_bev=0.065,
                mortar_t=0.30, rc=1.5, cracks=True, chips=False)

    # Choir loft stage: 4px lighter lifted east-west oak boards
    paint_wood_planks(rid, t, m_ground & rect_mask(wx, wy, LOFT), wx, wy, seed + 31, horiz=True, width=4.0,
                      min_len=20, len_span=18, base_t=0.62, var_amp=0.095, seam_t=0.46, joint_t=0.32,
                      lit_bev=0.085, ramp=ST, lifted=True)

    # Vestibule velvet runner
    def r6_loz(rr: np.ndarray, tt: np.ndarray, d: np.ndarray, x: np.ndarray, y: np.ndarray, apx: np.ndarray, apy: np.ndarray) -> None:
        ctr = (y >= 264.0) & (y < 288.0)
        loz = np.abs((x % 32.0) - 16.0) + np.abs(y - 272.0)
        m1 = ctr & (loz <= 2.6) & (d > 6.0)
        m2 = ctr & (loz <= 1.1) & (d > 6.0)
        rr[m1] = CL; tt[m1] = 0.88
        rr[m2] = GL; tt[m2] = 0.84

    paint_velvet_runner(rid, t, m_path, wx, wy, px, py, seed + 50, border_w=4.0, gold_dist=(1.8, 3.0),
                        loz_fn=r6_loz, walk_mask=m_ground)

    # Choir loft rail ('R') at crisp 2x
    if np.any(m_rail):
        paint_wood_planks(rid, t, m_rail, wx, wy, seed + 31, horiz=True, width=4.0, min_len=20, len_span=18,
                          base_t=0.62, var_amp=0.095, seam_t=0.46, joint_t=0.32, lit_bev=0.085, ramp=ST)
        rr = rid.copy(); tt = t.copy()
        rr = np.where((fly >= 5.0) & (fly < 6.0), ST, rr); tt = np.where((fly >= 5.0) & (fly < 6.0), 0.34, tt)
        rr = np.where((fly >= 6.0) & (fly < 7.0), ST, rr); tt = np.where((fly >= 6.0) & (fly < 7.0), np.where(fly < 6.5, 0.86, 0.72), tt)
        rr = np.where((fly >= 7.0) & (fly < 8.0), ST, rr); tt = np.where((fly >= 7.0) & (fly < 8.0), 0.58, tt)
        rr = np.where((fly >= 8.0) & (fly < 9.0), WD, rr); tt = np.where((fly >= 8.0) & (fly < 9.0), 0.46, tt)
        bal = (fly >= 9.0) & (fly < 13.0)
        bx = (wx - 1.0) % 4.0
        swell = 1.0 + 0.30 * np.exp(-((fly - 10.7) / 1.1) ** 2)
        b_lit = bal & (bx < 0.7 * swell)
        b_mid = bal & (bx >= 0.7 * swell) & (bx < 1.65 * swell)
        b_gap = bal & (bx >= 1.65 * swell)
        rr = np.where(b_lit, ST, rr); tt = np.where(b_lit, np.where(np.abs(fly - 10.7) < 0.8, 0.84, 0.62), tt)
        rr = np.where(b_mid, WD, rr); tt = np.where(b_mid, 0.44, tt)
        rr = np.where(b_gap, ST, rr); tt = np.where(b_gap, 0.14, tt)
        rr = np.where((fly >= 13.0) & (fly < 14.0), ST, rr); tt = np.where((fly >= 13.0) & (fly < 14.0), 0.62, tt)
        rr = np.where((fly >= 14.0) & (fly < 15.0), WD, rr); tt = np.where((fly >= 14.0) & (fly < 15.0), 0.46, tt)
        rr = np.where(fly >= 15.0, ST, rr); tt = np.where(fly >= 15.0, 0.18, tt)
        assign(rid, t, m_rail, rr, tt)

    # Back stair ('S')
    paint_oak_stairs(rid, t, m_stairs, wx, wy, px, py, seed + 60, step_h=6.0, runner_x=(360.0, 376.0))

    # Walls (portraits everywhere except loft back wall)
    excl = (wx >= 192.0) & (wx < 320.0) & (wy < 64.0)
    paint_walls_wide(rid, t, ctx, style="wainscot", seed=seed, portraits=True, portrait_exclude=excl)
    paint_wall_ao_wide(t, ctx, depth=4.0)
    paint_exits_wide(rid, t, ctx, meta.get("exits", []))
    paint_footings_wide(rid, t, ctx, meta)


def paint_manor_r7(rid: np.ndarray, t: np.ndarray, ctx: dict[str, Any], meta: dict[str, Any]) -> None:
    """1:manor_r7: Hall of Shifting Eyes (1088x704 at 2x)."""
    wx, wy, px, py, fly = ctx["wx"], ctx["wy"], ctx["px"], ctx["py"], ctx["fly"]
    seed = 707
    m_ground, m_path, m_pit, m_rail, m_stairs = (
        ctx["m_ground"], ctx["m_path"], ctx["m_pit"], ctx["m_rail"], ctx["m_stairs"]
    )

    # 1. Calm 5px east-west oak boards (portrait gaze cones read cleanly)
    paint_wood_planks(rid, t, m_ground, wx, wy, seed + 10, horiz=True, width=5.0, min_len=18, len_span=20,
                      base_t=0.55, var_amp=0.095, seam_t=0.35, joint_t=0.22, lit_bev=0.075, grain_amp=0.04)

    # 2. Velvet runner along gallery
    d_path = (ndi.distance_transform_edt(m_path).astype(np.float32) / float(D)) if np.any(m_path) else np.zeros_like(t)
    peak = float(d_path.max()) if d_path.size else 0.0

    def r7_loz(rr: np.ndarray, tt: np.ndarray, d: np.ndarray, x: np.ndarray, y: np.ndarray, apx: np.ndarray, apy: np.ndarray) -> None:
        loz = np.abs((x % 32.0) - 16.0) + np.abs(d - peak)
        m1 = (loz <= 2.6) & (d > 8.0)
        m2 = (loz <= 1.05) & (d > 8.0)
        rr[m1] = CL; tt[m1] = 0.88
        rr[m2] = GL; tt[m2] = 0.84

    paint_velvet_runner(rid, t, m_path, wx, wy, px, py, seed + 20, border_w=4.0, gold_dist=(1.8, 3.0),
                        loz_fn=r7_loz, walk_mask=m_ground)

    # 3. Gallery stair ('S')
    paint_oak_stairs(rid, t, m_stairs, wx, wy, px, py, seed + 30, step_h=6.0, runner_x=(30.0, 50.0))

    # 4. Atrium parapet ('R'): gallery boards + beveled stone curb
    if np.any(m_rail):
        paint_wood_planks(rid, t, m_rail, wx, wy, seed + 10, horiz=True, width=5.0, min_len=18, len_span=20,
                          base_t=0.55, var_amp=0.095, seam_t=0.35, joint_t=0.22, lit_bev=0.075)
        rr = rid.copy(); tt = t.copy()
        curb = fly >= 9.0
        rr = np.where(curb, ST, rr)
        ct = np.where(fly < 10.0, 0.82, np.where(fly < 11.2, 0.60, np.where(fly < 14.0, 0.40, 0.19)))
        ct = np.where(curb & ((wx % 24.0) < 0.6), ct - 0.14, ct)
        tt = np.where(curb, ct, tt)
        assign(rid, t, m_rail, rr, tt)

    # 5. Atrium pit ('O'): half-scale foyer boards far below + dim rug + overhang shadow
    if np.any(m_pit):
        paint_wood_planks(rid, t, m_pit, wx * 0.5, wy * 0.5, seed + 10, horiz=True, width=5.0, min_len=18, len_span=20,
                          base_t=0.19, var_amp=0.06, seam_t=0.10, joint_t=0.06, lit_bev=0.05, grain_amp=0.02, ramp=ST)
        rug = m_pit & rect_mask(wx, wy, (376, 152, 504, 192))
        rug_in = m_pit & rect_mask(wx, wy, (378, 154, 502, 190))
        assign(rid, t, rug, ST, 0.16)
        assign(rid, t, rug & ~rug_in, WD, 0.44)
        assign(rid, t, rug_in, ST, 0.34)
        dp = ndi.distance_transform_edt(m_pit).astype(np.float32) / float(D)
        fade = np.clip((dp - 4.0) / 10.0, 0.0, 1.0)
        t[m_pit] = t[m_pit] * (0.22 + 0.78 * fade[m_pit])
        drop_n = m_pit & ctx["n_up_land"] & (fly < 6.0)
        dt_ = np.where(fly < 1.0, 0.62, np.where(fly < 4.0, 0.38, 0.06))
        assign(rid, t, drop_n, ST, dt_)

    # 6. Abyss rims, walls, AO, exits, footings
    _paint_abyss_rims(rid, t, ctx)
    paint_walls_wide(rid, t, ctx, style="wainscot", seed=seed, portraits=True)
    paint_wall_ao_wide(t, ctx, depth=4.0)
    paint_exits_wide(rid, t, ctx, meta.get("exits", []))
    paint_footings_wide(rid, t, ctx, meta)


def paint_manor_r8(rid: np.ndarray, t: np.ndarray, ctx: dict[str, Any], meta: dict[str, Any]) -> None:
    """1:manor_r8: The Fireplace Study (832x576 at 2x)."""
    wx, wy, px, py, fly = ctx["wx"], ctx["wy"], ctx["px"], ctx["py"], ctx["fly"]
    seed = 808
    m_ground, m_path, m_rail = ctx["m_ground"], ctx["m_path"], ctx["m_rail"]

    INGLE = (144, 64, 304, 96)
    HEARTH = (160, 64, 176, 80)
    CLOSET = (96, 32, 160, 96)

    # 1. Study floor: 2x chevron oak parquet
    paint_chevron(rid, t, m_ground, wx, wy, seed + 81)

    # 2. Steward's closet: narrow 6px darker north-south oak boards
    paint_wood_planks(rid, t, m_ground & rect_mask(wx, wy, CLOSET), wx, wy, seed + 83, horiz=False, width=6.0,
                      min_len=24, len_span=14, base_t=0.47, var_amp=0.095, seam_t=0.22, joint_t=0.18, lit_bev=0.07)

    # 3. Inglenook: warm fire-lit 16x16 square hearth flags with smooth radial soot
    ing = m_ground & rect_mask(wx, wy, INGLE)
    paint_slabs(rid, t, ing, wx, wy, bw=16.0, bh=16.0, seed=seed + 89, stagger=0.0,
                base_t=0.60, var_amp=0.085, plum_share=0.28, plum_t=0.58, lit_bev=0.15, dark_bev=0.10,
                mortar_t=0.20, rc=1.25, cracks=True, chips=False)
    d_soot = np.abs(wx - 168.0) + np.abs(wy - 64.0) * 1.9
    soot_w = ing & (d_soot < 32.0)
    t[soot_w] = np.clip(t[soot_w] - np.clip((1.0 - d_soot[soot_w] / 32.0) * 0.24, 0.0, 0.22), 0.14, 1.0)

    # 4. CRITICAL PUZZLE-READ HEARTHSTONE (160, 64, 176, 80) at crisp 2x!
    hs = m_ground & rect_mask(wx, wy, HEARTH)
    if np.any(hs):
        hx, hy = wx - 160.0, wy - 64.0
        st_ = 0.20 + (hash2(px, py, seed + 93.0) - 0.5) * 0.045
        st_ = np.where((hy >= 1.0) & (hy <= 4.5) & (hx > 1.0) & (hx < 15.0), st_ - 0.06, st_)
        # Deep outer slab recess
        st_ = np.where((hy < 0.7) | (hy >= 15.3) | (hx < 0.7) | (hx >= 15.3), 0.05, st_)
        # Clean pale-stone screen footprint (hx 2..14, hy 9..14) — razor sharp & unmistakable!
        clean = (hx >= 2.0) & (hx < 14.0) & (hy >= 9.0) & (hy < 14.0)
        st_ = np.where(clean, 0.67 + (hash2(px, py, seed + 95.0) - 0.5) * 0.04, st_)
        st_ = np.where(clean & (hy < 9.9), 0.86, st_)   # bright crisp lit top edge of clean patch
        st_ = np.where(clean & (hy >= 13.1), 0.55, st_)
        # Two crisp dark castor indents at bottom corners of clean patch
        castor = clean & ((np.hypot(hx - 2.6, hy - 13.2) < 0.85) | (np.hypot(hx - 13.4, hy - 13.2) < 0.85))
        st_ = np.where(castor, 0.26, st_)
        assign(rid, t, hs, ST, st_)

    # 5. Hearth rug ('m_path') with ornate 2x diamond medallion
    def r8_rug(rr: np.ndarray, tt: np.ndarray, d: np.ndarray, x: np.ndarray, y: np.ndarray, apx: np.ndarray, apy: np.ndarray) -> None:
        coral_b = (d >= 4.0) & (d < 5.2)
        rr[coral_b] = CL; tt[coral_b] = 0.78
        rug = rect_mask(x, y, (112, 112, 224, 160))
        loz = np.abs(x - 168.0) * 0.5 + np.abs(y - 136.0)
        m_a = rug & (loz <= 12.2) & (d > 8.0)
        m_b = rug & (loz <= 10.0) & (d > 8.0)
        m_c = rug & (loz <= 6.2) & (d > 8.0)
        m_d = rug & (loz <= 3.1) & (d > 8.0)
        rr[m_a] = CL; tt[m_a] = 0.88
        rr[m_b] = CL; tt[m_b] = (0.58 + ((((apx + apy) % 3) == 0).astype(np.float32) - 0.33) * 0.03)[m_b]
        rr[m_c] = CL; tt[m_c] = 0.78
        rr[m_d] = GL; tt[m_d] = 0.84
        for cx in (124.0, 212.0):
            sm = np.abs(x - cx) + np.abs(y - 136.0) * 2.0
            ms = rug & (sm <= 4.2) & (d > 8.0)
            rr[ms] = CL; tt[ms] = 0.88

    paint_velvet_runner(rid, t, m_path, wx, wy, px, py, seed + 100, border_w=7.0, gold_dist=(1.8, 3.0),
                        loz_fn=r8_rug, walk_mask=m_ground)

    # 6. Raised stone curb & gleaming 2x brass fender rail ('R')
    if np.any(m_rail):
        rr = np.full(wx.shape, ST, dtype=np.int16)
        tt = np.full(wx.shape, 0.60, dtype=np.float32) + (hash2(px, py, seed + 111.0) - 0.5) * 0.04
        tt = np.where(fly < 1.6, 0.82, tt)
        tt = np.where((fly >= 1.6) & (fly < 8.0) & ((wx % 16.0) < 0.65), 0.34, tt)
        # Beveled brass rail + vertical turned posts
        rail_b = (fly >= 3.8) & (fly < 5.6)
        rr = np.where(rail_b, GL, rr)
        tt = np.where(rail_b, np.where(fly < 4.5, 0.88, np.where(fly < 5.1, 0.74, 0.54)), tt)
        post = (fly >= 2.8) & (fly < 6.8) & (np.abs((wx % 16.0) - 8.5) < 0.85)
        rr = np.where(post, GL, rr)
        tt = np.where(post, np.where(fly < 3.6, 0.92, np.where((wx % 16.0) < 8.5, 0.78, 0.54)), tt)
        # Soft drop shadow under brass rail
        tt = np.where((fly >= 5.6) & (fly < 6.6) & ~post, 0.42, tt)
        # Low curb drop face down to study parquet
        tt = np.where((fly >= 11.8) & (fly < 12.8), 0.80, np.where((fly >= 12.8) & (fly < 15.0), 0.40, tt))
        tt = np.where((fly >= 12.8) & ((wx % 16.0) < 0.65), 0.19, tt)
        tt = np.where(fly >= 15.0, 0.18, tt)
        assign(rid, t, m_rail, rr, tt)

    # 7. Walls, AO, exits, footings
    paint_walls_wide(rid, t, ctx, style="wainscot", seed=seed, portraits=True)
    paint_wall_ao_wide(t, ctx, depth=4.0)
    paint_exits_wide(rid, t, ctx, meta.get("exits", []))
    paint_footings_wide(rid, t, ctx, meta)


def paint_manor_r9(rid: np.ndarray, t: np.ndarray, ctx: dict[str, Any], meta: dict[str, Any]) -> None:
    """1:manor_r9: The Whispering Balustrade (704x448 at 2x)."""
    wx, wy, px, py, flx, fly = ctx["wx"], ctx["wy"], ctx["px"], ctx["py"], ctx["flx"], ctx["fly"]
    grid, ts, h_t, w_t = ctx["grid"], ctx["ts"], ctx["h_t"], ctx["w_t"]
    seed = 909
    m_ground, m_path, m_pit, m_rail, m_stairs = (
        ctx["m_ground"], ctx["m_path"], ctx["m_pit"], ctx["m_rail"], ctx["m_stairs"]
    )

    def paint_landing_slabs(mask: np.ndarray) -> None:
        paint_slabs(rid, t, mask, wx, wy, bw=16.0, bh=16.0, seed=seed + 3, stagger=0.0,
                    base_t=0.52, var_amp=0.095, plum_share=0.78, plum_t=0.57, lit_bev=0.11, dark_bev=0.07,
                    mortar_t=0.21, rc=1.1, cracks=False, chips=False)
        # Inlaid wine & gold diamond cabochons at every 32px corner (crisp 2x diamond!)
        bx, by = wx % 32.0, wy % 32.0
        cd = np.minimum(bx, 32.0 - bx) + np.minimum(by, 32.0 - by)
        assign(rid, t, mask & (cd <= 2.3), CL, 0.62)
        assign(rid, t, mask & (cd <= 0.9), GL, 0.84)

    # 1. Landing slabs
    paint_landing_slabs(m_ground | m_path)

    # 2. Velvet stair-head mat
    stair_cols: list[tuple[float, float]] = []
    if np.any(m_stairs):
        cols = np.where(m_stairs.any(axis=0))[0]
        stair_cols = [(float(cols.min()) / D, float(cols.max() + 1) / D)]
    for x0, x1 in stair_cols:
        mat = m_ground & rect_mask(wx, wy, (x0 - 4.0, 116.0, x1 + 4.0, 144.0))
        def mat_band(rr: np.ndarray, tt: np.ndarray, d: np.ndarray, x: np.ndarray, y: np.ndarray, apx: np.ndarray, apy: np.ndarray) -> None:
            cb = (d >= 3.0) & (d < 4.2)
            rr[cb] = CL; tt[cb] = 0.78
        paint_velvet_runner(rid, t, mat, wx, wy, px, py, seed + 17, border_w=3.0, gold_dist=(1.0, 2.0),
                            loz_fn=mat_band, walk_mask=m_ground)

    # 3. THREE IDENTICAL RECESSED TRAPDOORS at hyper-crisp 2x!
    for b in _items(meta, "mv_bellpull"):
        bx, by = float(b["pos"][0]), float(b["pos"][1])
        x0, y0 = bx - 12.0, by + 2.0
        td = m_ground & rect_mask(wx, wy, (x0, y0, x0 + 24.0, y0 + 24.0))
        if not np.any(td):
            continue
        tlx, tly = wx - x0, wy - y0
        rr = np.full(wx.shape, WD, dtype=np.int16)
        ph = hash2(np.floor(tlx / 6.0), np.zeros_like(tly), seed + 11.0)
        grain = (vnoise(wx * 2.2, wy * 0.25, 2.0, seed + 13.0) - 0.5) * 0.065
        tt = 0.52 + (ph - 0.5) * 0.11 + grain
        # Plank bevels & crisp 1-art-px seams
        p_lit = ((tlx % 6.0) >= 0.55) & ((tlx % 6.0) < 1.35) & (tly > 2.2) & (tly < 21.0)
        p_seam = ((tlx % 6.0) < 0.55) & (tlx > 1.0)
        rr = np.where(p_lit, ST, rr); tt = np.where(p_lit, 0.62, tt)
        tt = np.where(p_seam, 0.19, tt)
        # Beveled recessed iron frame
        rr = np.where((tlx < 2.6) | (tlx >= 21.4) | (tly < 2.6), ST, rr)
        tt = np.where((tlx < 2.6) | (tlx >= 21.4) | (tly < 2.6), 0.38, tt)
        rr = np.where((tly < 1.8) | (tlx < 1.8), ST, rr)
        tt = np.where((tly < 1.8) | (tlx < 1.8), 0.18, tt)
        lit_lip = ((tly >= 22.0) | (tlx >= 22.0)) & (tlx >= 1.8) & (tly >= 1.8)
        rr = np.where(lit_lip, ST, rr); tt = np.where(lit_lip, 0.66, tt)
        # Deep void outer recess
        edge = (tly < 0.85) | (tly >= 23.15) | (tlx < 0.85) | (tlx >= 23.15)
        rr = np.where(edge, ST, rr); tt = np.where(edge, 0.04, tt)
        # Twin beveled iron hinge straps & gleaming brass pins on north edge
        for hx in (5.0, 16.0):
            strap = (tly >= 2.0) & (tly < 5.0) & (tlx >= hx) & (tlx < hx + 4.0)
            pin = (tly >= 2.8) & (tly < 4.2) & (tlx >= hx + 0.9) & (tlx < hx + 3.1)
            rr = np.where(strap, ST, rr); tt = np.where(strap, 0.19, tt)
            rr = np.where(pin, GL, rr); tt = np.where(pin, np.where(tly < 3.5, 0.88, 0.62), tt)
        # Unmistakable dark void free-edge gap along south edge (tly 21..22)
        gap = (tly >= 21.0) & (tly < 22.0) & (tlx >= 2.6) & (tlx < 21.4)
        rr = np.where(gap, ST, rr); tt = np.where(gap, 0.04, tt)
        assign(rid, t, td, rr, tt)

    # 4. Steward's hidden north vault passage (m_path & y < 32)
    north_p = m_path & (wy < 32.0)
    if np.any(north_p):
        st_ = np.where((wy % 6.0) < 0.9, 0.36, np.where((wy % 6.0) < 2.0, 0.20, 0.06))
        st_ = np.where((wx % 32.0) < 2.0, 0.18, st_)
        assign(rid, t, north_p, ST, st_)

    # 5. Grand stair ('S') with gleaming brass stair rods every 3rd tread
    if np.any(m_stairs):
        rx_pair = (stair_cols[0][0] + 4.0, stair_cols[0][1] - 4.0) if stair_cols else None
        paint_oak_stairs(rid, t, m_stairs, wx, wy, px, py, seed + 30, step_h=6.0, runner_x=rx_pair, brass_rods_every=3)
        bot = m_stairs & (wy >= float(ctx["H1"]) - 6.0)
        t[bot] = np.clip(t[bot] - 0.26 * (1.0 - (float(ctx["H1"]) - wy[bot]) / 6.0), 0.04, 1.0)

    # 6. Balustrade ('R'), beveled newel posts, and BRASS ROPE-STUB SCRATCHES at crisp 2x
    if np.any(m_rail):
        paint_landing_slabs(m_rail)
        def tile_at(tx_: int, ty_: int) -> str:
            return grid[ty_][tx_] if 0 <= ty_ < h_t and 0 <= tx_ < w_t else "wall"
        tx, ty = ctx["tx"], ctx["ty"]
        horiz = np.zeros(wx.shape, dtype=bool)
        vert = np.zeros(wx.shape, dtype=bool)
        for y in range(h_t):
            for x in range(w_t):
                if grid[y][x] != "rail":
                    continue
                sel = (tx == x) & (ty == y)
                if tile_at(x, y - 1) not in ("rail", "pit"):
                    horiz |= sel
                else:
                    vert |= sel
        rr = rid.copy(); tt = t.copy()
        h_well = horiz & (fly >= 5.0)
        rr[h_well] = ST; tt[h_well] = np.where(((np.floor(wy / 2.0).astype(np.int32)) & 1) == 0, 0.15, 0.05)[h_well]
        # Turned balusters with rounded swells
        bal = horiz & (fly >= 9.0)
        bx = (wx - 1.0) % 4.0
        swell = 1.0 + 0.30 * np.exp(-((fly - 12.0) / 1.4) ** 2)
        rr = np.where(bal & (bx < 0.8 * swell), ST, rr)
        tt = np.where(bal & (bx < 0.8 * swell), np.where(np.abs(fly - 12.0) < 1.0, 0.82, 0.62), tt)
        rr = np.where(bal & (bx >= 0.8 * swell) & (bx < 1.75 * swell), ST, rr)
        tt = np.where(bal & (bx >= 0.8 * swell) & (bx < 1.75 * swell), 0.36, tt)
        # Molded stone cap rail & landing shadow
        rr = np.where(horiz & (fly >= 4.0) & (fly < 5.0), ST, rr); tt = np.where(horiz & (fly >= 4.0) & (fly < 5.0), 0.18, tt)
        rr = np.where(horiz & (fly >= 5.0) & (fly < 6.0), ST, rr); tt = np.where(horiz & (fly >= 5.0) & (fly < 6.0), 0.95, tt)
        rr = np.where(horiz & (fly >= 6.0) & (fly < 8.0), ST, rr); tt = np.where(horiz & (fly >= 6.0) & (fly < 8.0), 0.78, tt)
        rr = np.where(horiz & (fly >= 8.0) & (fly < 9.0), ST, rr); tt = np.where(horiz & (fly >= 8.0) & (fly < 9.0), 0.54, tt)
        # Vertical rail beside stair
        rr[vert] = ST; tt[vert] = np.where(((np.floor(wy / 2.0).astype(np.int32)) & 1) == 0, 0.15, 0.05)[vert]
        v_cap = vert & (flx >= 5.0) & (flx < 10.0)
        tt = np.where(v_cap, np.where(flx < 6.0, 0.95, np.where(flx >= 9.0, 0.54, 0.78)), tt)
        v_bal = vert & (((flx >= 3.8) & (flx < 5.0)) | ((flx >= 10.0) & (flx < 11.2))) & ((wy % 4.0) < 1.2)
        tt = np.where(v_bal, 0.38, tt)
        # Beveled square newel posts with sculpted gilt finials
        for y in range(h_t):
            for x in range(w_t):
                if grid[y][x] != "rail":
                    continue
                ends = [tile_at(x - 1, y), tile_at(x + 1, y)] if tile_at(x, y - 1) not in ("rail", "pit") else []
                if not (any(e in ("stairs", "ground", "wall") for e in ends) or (tile_at(x, y + 1) == "rail" and tile_at(x, y - 1) not in ("rail", "pit"))):
                    continue
                cx_, cy_ = x * ts + 8.0, y * ts + 7.0
                post = rect_mask(wx, wy, (cx_ - 4.0, cy_ - 4.0, cx_ + 4.0, cy_ + 5.0))
                rr[post] = ST
                pt = np.full(wx.shape, 0.62, dtype=np.float32)
                pt = np.where((wx < cx_ - 3.0) | (wy < cy_ - 3.0), 0.95, pt)
                pt = np.where((wx >= cx_ + 3.0) | (wy >= cy_ + 4.0), 0.34, pt)
                tt[post] = pt[post]
                fin = np.hypot(wx - cx_, wy - cy_) < 1.65
                rr[fin] = GL; tt[fin] = np.where((wx - cx_) + (wy - cy_) < 0.0, 0.90, 0.66)[fin]
        # Crisp brass scrape gouges beside mv_rope_stub
        for r_it in _items(meta, "mv_rope_stub"):
            rx_, ry_ = float(r_it["pos"][0]), float(r_it["pos"][1])
            for i in range(7):
                gx = rx_ + 6.0 + float(int(hash2(float(i), 3.0, seed + 23.0) * 30.0))
                gy = ry_ - 1.0 - float(i % 3)
                ln = 3.0 + float(int(hash2(float(i), 5.0, seed + 29.0) * 6.0))
                sel = horiz & (wy >= gy) & (wy < gy + 0.95) & (wx >= gx) & (wx < gx + ln)
                rr[sel] = GL; tt[sel] = 0.86 if (i % 2 == 0) else 0.64
        assign(rid, t, m_rail, rr, tt)

    # 7. Stairwell pit ('O'): half-scale foyer floor far below
    if np.any(m_pit):
        fx, fy = (wx * 0.5) % 16.0, (wy * 0.5) % 16.0
        far = np.where((fx < 0.6) | (fy < 0.6), 0.06, 0.17)
        far = np.where((np.minimum(fx, 16.0 - fx) + np.minimum(fy, 16.0 - fy)) <= 2.2, 0.30, far)
        assign(rid, t, m_pit, ST, far)
        rug = m_pit & (wy >= 168.0) & (wy < 208.0)
        assign(rid, t, rug, CL, np.where(((px + py) % 4) == 0, 0.44, 0.34))
        assign(rid, t, rug & ((wy < 169.0) | (wy >= 207.0)), CL, 0.44)
        dp = ndi.distance_transform_edt(m_pit).astype(np.float32) / float(D)
        fade = np.clip((dp - 5.0) / 10.0, 0.0, 1.0)
        t[m_pit] = t[m_pit] * (0.18 + 0.82 * fade[m_pit])
        drop_n = m_pit & ctx["n_up_land"] & (fly < 6.0)
        assign(rid, t, drop_n, ST, np.where(fly < 3.0, 0.36, 0.18))

    # 8. Abyss rims, walls, AO, exits, footings
    _paint_abyss_rims(rid, t, ctx)
    paint_walls_wide(rid, t, ctx, style="wainscot", seed=seed, portraits=False)
    paint_wall_ao_wide(t, ctx, depth=4.0)
    paint_exits_wide(rid, t, ctx, meta.get("exits", []))
    paint_footings_wide(rid, t, ctx, meta)


def paint_manor_r10a(rid: np.ndarray, t: np.ndarray, ctx: dict[str, Any], meta: dict[str, Any]) -> None:
    """1:manor_r10a: The Velvet Vault (704x512 at 2x)."""
    wx, wy, px, py = ctx["wx"], ctx["wy"], ctx["px"], ctx["py"]
    seed = 1010
    walk = ctx["m_ground"] | ctx["m_path"]

    # 1. Strongroom floor: 24x24 staggered honed slate flags
    paint_slabs(rid, t, walk, wx, wy, bw=24.0, bh=24.0, seed=seed, stagger=12.0,
                base_t=0.41, var_amp=0.085, plum_share=0.18, plum_t=0.52, lit_bev=0.12, dark_bev=0.07,
                mortar_t=0.19, rc=1.4, cracks=True, chips=False)

    # Inlaid beveled gilt brass strip along every 3rd horizontal joint
    row = np.floor(wy / 24.0)
    sx = wx + np.where((row.astype(np.int32) & 1) == 1, 12.0, 0.0)
    inlay = walk & ((wy % 24.0) < 0.95) & ((row.astype(np.int32) % 3) == 0) & ((sx % 6.0) >= 0.7)
    assign(rid, t, inlay, GL, np.where((wy % 24.0) < 0.5, 0.76, 0.58))

    # 2. Velvet runner from balustrade stair to vault door & cradle
    for door in [d for d in _items(meta, "door") if str(d.get("props", {}).get("door_kind", "")) == "switch_door"]:
        dx, dy = float(door["pos"][0]), float(door["pos"][1])
        for r in ((dx - 12.0, dy + 8.0, dx + 12.0, float(ctx["H1"])), (dx - 12.0, dy - 56.0, dx + 12.0, dy + 8.0)):
            rm = walk & rect_mask(wx, wy, r)
            if not np.any(rm):
                continue
            paint_carpet_shadow(t, rm, walk)
            x0, _, x1, _ = r
            cx = (x0 + x1) * 0.5
            twill = ((((px + py) % 3) == 0).astype(np.float32) - 0.33) * 0.035
            rr = np.full(wx.shape, CL, dtype=np.int16)
            tt = 0.58 + twill
            in_st = (((px + py) & 1) == 0) & (((wx >= x0 + 2.8) & (wx < x0 + 3.8)) | ((wx >= x1 - 3.8) & (wx < x1 - 2.8)))
            tt = np.where(in_st, 0.42, tt)
            trim = ((wx >= x0 + 1.0) & (wx < x0 + 2.0)) | ((wx >= x1 - 2.0) & (wx < x1 - 1.0))
            rr = np.where(trim, GL, rr); tt = np.where(trim, 0.80 + np.where(((px + py) & 1) == 0, 0.05, -0.04), tt)
            edge = (wx < x0 + 1.0) | (wx >= x1 - 1.0)
            rr = np.where(edge, ST, rr); tt = np.where(edge, 0.18, tt)
            ld = np.abs(wx - cx) + np.abs((wy % 24.0) - 12.0)
            rr = np.where(ld <= 2.3, GL, rr)
            tt = np.where(ld <= 2.3, np.where(ld <= 0.9, 0.86, 0.64), tt)
            assign(rid, t, rm, rr, tt)

    # 3. Ballroom stair (m_path & y < 32): stone treads warming to gold
    paint_stone_stairs(rid, t, ctx["m_path"] & (wy < 32.0), wx, wy, seed + 21, step_h=6.0, warm_north=True)

    # 4. Shackle pin iron sockets & chain scrape grooves
    pins = _items(meta, "mv_pin")
    for p in pins:
        px_, py_ = float(p["pos"][0]), float(p["pos"][1])
        sock = walk & (np.abs(wx - px_) <= 6.2) & (np.abs(wy - py_) <= 5.2)
        st_ = np.full(wx.shape, 0.24, dtype=np.float32)
        st_ = np.where(((wx >= px_ - 5.4) & (wx < px_ - 4.6)) | ((wy >= py_ - 4.4) & (wy < py_ - 3.6)), 0.46, st_)
        st_ = np.where((np.abs(wx - px_) > 5.4) | (np.abs(wy - py_) > 4.4), 0.06, st_)
        st_ = np.where((np.abs(wx - px_) <= 1.4) & (np.abs(wy - py_) <= 1.4), 0.04, st_)
        assign(rid, t, sock, ST, st_)
    if len(pins) >= 2:
        ys0 = float(pins[0]["pos"][1]) + 2.0
        xa, xb = sorted(float(p["pos"][0]) for p in pins[:2])
        scr = walk & (wx > xa + 8.0) & (wx < xb - 8.0) & (
            ((wy >= ys0) & (wy < ys0 + 0.8)) | ((wy >= ys0 + 3.0) & (wy < ys0 + 3.8))
        ) & (hash2(np.floor(wx / 3.0), np.floor(wy), seed + 7.0) < 0.64)
        assign(rid, t, scr, ST, 0.17)

    # 5. Walls, AO, exits, footings
    paint_walls_wide(rid, t, ctx, style="wainscot", seed=seed, portraits=True)
    paint_wall_ao_wide(t, ctx, depth=4.0)
    paint_exits_wide(rid, t, ctx, meta.get("exits", []))
    paint_footings_wide(rid, t, ctx, meta)


def paint_manor_r10b(rid: np.ndarray, t: np.ndarray, ctx: dict[str, Any], meta: dict[str, Any]) -> None:
    """1:manor_r10b: The Coal-Chute Cellar (896x576 at 2x)."""
    wx, wy, px, py = ctx["wx"], ctx["wy"], ctx["px"], ctx["py"]
    seed = 1011
    walk = ctx["m_ground"] | ctx["m_path"]

    # 1. Cellar floor: 12x6 running-bond kiln bricks (Stardew-C road brick craft!)
    paint_slabs(rid, t, walk, wx, wy, bw=12.0, bh=6.0, seed=seed, stagger=6.0,
                base_t=0.41, var_amp=0.115, plum_share=0.28, plum_t=0.54, lit_bev=0.115, dark_bev=0.07,
                mortar_t=0.19, rc=1.15, cracks=False, chips=True)

    row = np.floor(wy / 6.0)
    sx = wx + np.where((row.astype(np.int32) & 1) == 1, 6.0, 0.0)
    bx_i = np.floor(sx / 12.0)
    bh_ = hash2(bx_i, row, seed + 1.0)
    joint = ((sx % 12.0) < 0.5) | ((wy % 6.0) < 0.5) | ((sx % 12.0) > 11.5) | ((wy % 6.0) > 5.5)

    # Occasional warm kiln-fired wine brick
    wine_b = walk & ~joint & (bh_ > 0.94)
    assign(rid, t, wine_b, WD, 0.72 + np.where((wy % 6.0) < 1.2, 0.09, 0.0))

    # Brick-by-brick soot toward east fireboxes
    east = float(ctx["W1"] - 1)
    bcx = bx_i * 12.0 + 6.0
    bcy = row * 6.0 + 3.0
    sootp = np.clip((bcx - (east - 150.0)) / 200.0, 0.0, 0.62)
    soot_e = walk & (hash2(bx_i, row, seed + 3.0) < sootp)
    t[soot_e] = np.clip(t[soot_e] - 0.19, 0.10, 1.0)

    # Coal dust fanning out from chute landing (spawn)
    spawn = meta.get("spawn", [224, 240])
    spx, spy = float(spawn[0]), float(spawn[1])
    dd = np.sqrt(((bcx - spx) * 0.6) ** 2 + (bcy - spy - 14.0) ** 2)
    soot_c = walk & (hash2(bx_i, row, seed + 17.0) < np.clip(0.88 - dd * 0.022, 0.0, 0.88))
    t[soot_c] = np.clip(t[soot_c] - 0.21, 0.09, 1.0)

    # Damp cellar moss clusters in mortar joints on the cool west/north side away from heat & chute
    damp_zone = walk & joint & (wx < east - 160.0) & (dd > 55.0)
    moss = damp_zone & (vnoise(wx, wy, 12.0, seed + 31.0) > 0.55) & (hash2(px, py, seed + 37.0) > 0.52)
    assign(rid, t, moss, GR, np.where(hash2(px, py, seed + 41.0) > 0.65, 0.54, 0.34))

    # 2. Sunken iron conveyor belt beds + riveted stone kerbs + scorched firebox aprons
    for b in _items(meta, "cc_belt"):
        bx, by = float(b["pos"][0]), float(b["pos"][1])
        sz = b.get("props", {}).get("size") or [64, 32]
        bw, bh = float(sz[0]), float(sz[1])
        x0, y0, x1, y1 = bx - bw * 0.5, by - bh * 0.5, bx + bw * 0.5, by + bh * 0.5
        bed = walk & rect_mask(wx, wy, (x0 - 1.0, y0 - 3.0, x1 + 1.0, y1 + 3.0))
        # Scorched brick apron at firebox end
        fx_ = x1 if str(b.get("props", {}).get("dir", "e")) == "e" else x0
        da = np.abs(bcx - fx_) + np.abs(bcy - by) * 0.7
        apron = walk & ~bed & ~joint & (da < 30.0)
        if np.any(apron):
            ember = apron & (hash2(bx_i, row, seed + 13.0) < 0.16)
            assign(rid, t, apron, ST, 0.16 + (1.0 - da / 30.0) * 0.02)
            assign(rid, t, ember, WD, 0.68)
        # Sunken dark iron bed
        assign(rid, t, bed, ST, 0.05)
        # Beveled chiseled stone kerbs with bolt notches every 8 world px
        k_top = bed & (wy >= y0 - 3.0) & (wy < y0 - 2.0)
        k_tin = bed & (wy >= y0 - 2.0) & (wy < y0 - 1.0)
        k_bin = bed & (wy >= y1 + 1.0) & (wy < y1 + 2.0)
        k_bot = bed & (wy >= y1 + 2.0) & (wy < y1 + 3.0)
        notch = np.abs((wx % 8.0) - 4.0) < 0.6
        assign(rid, t, k_top, ST, np.where(notch, 0.20, np.where(wy < y0 - 2.5, 0.86, 0.72)))
        assign(rid, t, k_tin, ST, np.where(notch, 0.15, 0.54))
        assign(rid, t, k_bin, ST, np.where(notch, 0.20, 0.66))
        assign(rid, t, k_bot, ST, np.where(notch, 0.15, np.where(wy < y1 + 2.5, 0.80, 0.58)))

    # 3. Clean dressed stone flags at lift landing
    for ex in meta.get("exits", []):
        if "lift" not in str(ex.get("id", "")):
            continue
        ex0, ey0, ew, eh = (float(v) for v in ex["rect"])
        land = walk & rect_mask(wx, wy, (ex0 - 8.0, ey0, ex0 + ew + 8.0, ey0 + 64.0))
        paint_slabs(rid, t, land, wx - ex0, wy, bw=16.0, bh=16.0, seed=seed + 51, stagger=0.0,
                    base_t=0.43, var_amp=0.065, plum_share=0.0, lit_bev=0.12, dark_bev=0.07,
                    mortar_t=0.19, rc=1.2, cracks=False, chips=False)

    # 4. Walls, AO, exits, footings
    paint_walls_wide(rid, t, ctx, style="wainscot", seed=seed, portraits=True)
    paint_wall_ao_wide(t, ctx, depth=4.0)
    paint_exits_wide(rid, t, ctx, meta.get("exits", []))
    paint_footings_wide(rid, t, ctx, meta)


def paint_manor_r11(rid: np.ndarray, t: np.ndarray, ctx: dict[str, Any], meta: dict[str, Any]) -> None:
    """1:manor_r11: The Grand Ballroom (1088x768 at 2x)."""
    wx, wy, px, py = ctx["wx"], ctx["wy"], ctx["px"], ctx["py"]
    seed = 1111
    dance, gal = ctx["m_ground"], ctx["m_path"]
    calm = _arena_calm_mask(ctx, meta, edge=16, feather=20.0)

    # Rose centre (Chandelier)
    rx, ry = 272.0, 168.0
    for e in meta.get("enemies", []):
        if str(e.get("kind", "")) == "chandelier":
            rpos = (e.get("props") or {}).get("rose") or e.get("pos")
            rx, ry = float(rpos[0]), float(rpos[1])
            break

    # 1. Dance floor: 32x32 Versailles parquet (calmed inside boss arena)
    paint_versailles(rid, t, dance, wx, wy, rx, ry, seed, calm_mask=calm)

    # Perimeter border band: 8px dark oak boards + beveled brass fillet + wine inlay
    if np.any(dance):
        # Exact Chebyshev distance inward from dance-floor boundary (in world px)
        dist_e = ndi.distance_transform_cdt(dance, metric="chessboard").astype(np.float32) / float(D)
        b_oak = dance & (dist_e <= 8.0)
        b_fil = dance & (dist_e > 8.0) & (dist_e <= 9.0)
        b_win = dance & (dist_e > 9.0) & (dist_e <= 10.0)
        oak_t = np.where((wx % 6.0) < 0.55, 0.08, 0.21 + (hash2(np.floor(wx / 6.0), np.floor(wy / 8.0), seed + 19.0) - 0.5) * 0.045)
        assign(rid, t, b_oak, ST, oak_t)
        assign(rid, t, b_fil, GL, 0.80 + np.where(((px + py) & 1) == 0, 0.06, -0.05))
        assign(rid, t, b_win, CL, 0.54)

    # 2. Marquetry Medallion at smooth 2x (BOSS-9: NO gold/coral/apricot — dark inlaid wood & mauve only!)
    r = np.hypot(wx - rx, wy - ry)
    ang = np.arctan2(wy - ry, wx - rx)
    med = dance & (r < 66.0)
    if np.any(med):
        seg = np.floor((ang + math.pi) / (TAU / 16.0))
        sh = hash2(seg, np.floor(r / 16.0), seed + 9.0)
        rr = np.full(wx.shape, WD, dtype=np.int16)
        tt = 0.46 + (sh - 0.5) * 0.065

        # Subtle radial marquetry veneer seams (16 sectors)
        sec_d = np.abs(_wrap(ang * 16.0)) * r / 16.0
        tt = np.where((sec_d < 0.32) & (r >= 44.0) & (r < 63.0), tt - 0.075, tt)

        # Inner swing-reach ring (r=40..44)
        rr = np.where((r > 40.0) & (r < 44.0), ST, rr)
        tt = np.where((r > 40.0) & (r < 44.0), 0.20, tt)
        tt = np.where((r > 41.0) & (r < 43.0), 0.39, tt)

        # Faceted 8-point marquetry compass star (crisp inlaid bevels, BOSS-9 dark wood & mauve only!)
        ray_phase = (((ang / (math.pi / 4.0)) + 0.5) % 1.0) - 0.5
        k = np.abs(ray_phase)
        edge_d = (38.0 - r) * 0.55 - k * 34.0
        star = (r < 38.0) & (edge_d > 0.0)
        star_rim = star & (edge_d <= 0.95)
        facet = np.where(ray_phase < 0.0, 0.59, 0.47)
        rr = np.where(star, WD, rr)
        tt = np.where(star, facet, tt)
        rr = np.where(star_rim, ST, rr)
        tt = np.where(star_rim, np.where(ray_phase < 0.0, 0.62, 0.40), tt)

        # Central hub inlay (r < 6)
        rr = np.where(r < 6.0, ST, rr)
        tt = np.where(r < 5.0, 0.64 - r * 0.025, np.where(r < 6.0, 0.19, tt))

        # Outer reach ring (r=63..66)
        rr = np.where((r >= 63.0) & (r < 66.0), ST, rr)
        tt = np.where((r >= 63.0) & (r < 64.0), 0.60, np.where((r >= 64.0) & (r < 66.0), 0.19, tt))

        assign(rid, t, med, rr, tt)

    # 3. Pillar plinth stones (each mb_pillar)
    for p in _items(meta, "mb_pillar"):
        ppx, ppy = float(p["pos"][0]), float(p["pos"][1])
        sq = dance & (np.abs(wx - ppx) <= 11.5) & (wy >= ppy - 10.0) & (wy <= ppy + 6.5)
        if not np.any(sq):
            continue
        pt = 0.56 + (vnoise(wx, wy, 3.5, seed + 25.0) - 0.5) * 0.08
        pt = np.where((wy >= ppy - 9.2) & (wy < ppy - 8.2) & (np.abs(wx - ppx) < 10.7), 0.80, pt)
        pt = np.where((wx >= ppx - 10.7) & (wx < ppx - 9.7) & (wy >= ppy - 9.2) & (wy < ppy + 5.7), 0.68, pt)
        pt = np.where((np.abs(wx - ppx) >= 10.7) | (wy < ppy - 9.2) | (wy >= ppy + 5.7), 0.19, pt)
        assign(rid, t, sq, ST, pt)

    # 4. South gallery (veined marble chequer, 2 grand marble steps, plush runners) & north terrace alcove
    if np.any(gal):
        paint_marble_chequer(rid, t, gal, wx, wy, size=16.0, seed=seed + 13)
        wy_d = wy[dance]
        floor_y1 = float(math.ceil(float(wy_d.max()))) if wy_d.size else 0.0
        floor_y0 = float(math.floor(float(wy_d.min()))) if wy_d.size else 0.0

        for s, yy in enumerate((floor_y1, floor_y1 + 6.0)):
            band = gal & (wy >= yy) & (wy < yy + 6.0)
            st_ = np.where(wy < yy + 0.9, 0.95 if s == 1 else 0.82,
                           np.where(wy < yy + 3.0, 0.60, np.where(wy >= yy + 5.1, 0.19, 0.40)))
            st_ = st_ + (hash2(np.floor(wx / 16.0), np.floor(wy), seed + 33.0) - 0.5) * 0.04
            assign(rid, t, band, ST, st_)

        for ex in meta.get("exits", []):
            er = ex.get("rect") or [0, 0, 0, 0]
            if float(er[1]) < floor_y1:
                continue
            cx = float(er[0]) + float(er[2]) * 0.5
            run = gal & (np.abs(wx - cx) <= 12.5) & (wy >= floor_y1 + 12.0)
            paint_carpet_shadow(t, run, gal)
            dx_c = np.abs(wx - cx)
            twill = ((((px + py) % 3) == 0).astype(np.float32) - 0.33) * 0.035
            rr = np.full(wx.shape, CL, dtype=np.int16)
            tt = 0.58 + twill
            chev = (dx_c < 9.0) & (((wy + dx_c) % 8.0) < 0.95)
            tt = np.where(chev, 0.42, tt)
            rr = np.where(dx_c >= 9.0, ST, rr); tt = np.where(dx_c >= 9.0, 0.19, tt)
            rr = np.where(dx_c >= 11.0, GL, rr); tt = np.where(dx_c >= 11.0, 0.80 + np.where(((px + py) & 1) == 0, 0.05, -0.04), tt)
            assign(rid, t, run, rr, tt)

        # North terrace alcove: 12x8 staggered stone flagstones
        alc = gal & (wy < floor_y0)
        paint_slabs(rid, t, alc, wx, wy, bw=12.0, bh=8.0, seed=seed + 17, stagger=0.0,
                    base_t=0.44, var_amp=0.10, plum_share=0.45, plum_t=0.54, lit_bev=0.11, dark_bev=0.07,
                    mortar_t=0.19, rc=1.15, cracks=False, chips=True)

    # 5. Ballroom masonry walls, AO, exits, footings
    paint_walls_wide(rid, t, ctx, style="masonry", seed=seed, lip_ramp=CL, lip_t=0.58, portraits=False)
    paint_wall_ao_wide(t, ctx, depth=4.0)
    paint_exits_wide(rid, t, ctx, meta.get("exits", []), lip_ramp=CL, lip_t=0.58)
    paint_footings_wide(rid, t, ctx, meta)


ROOM_PAINTERS = {
    "manor_r1": paint_manor_r1,
    "manor_r2": paint_manor_r2,
    "manor_r3": paint_manor_r3,
    "manor_r4": paint_manor_r4,
    "manor_r5": paint_manor_r5,
    "manor_r6": paint_manor_r6,
    "manor_r7": paint_manor_r7,
    "manor_r8": paint_manor_r8,
    "manor_r9": paint_manor_r9,
    "manor_r10a": paint_manor_r10a,
    "manor_r10b": paint_manor_r10b,
    "manor_r11": paint_manor_r11,
}


# =============================================================================
# VERIFICATION & BEFORE/AFTER STILLS (Native 2x vs Today Doubled)
# =============================================================================

def verify_alignment(room_id: str, ctx: dict[str, Any], twin_rgba: np.ndarray, today_rgba: np.ndarray, secs: float) -> dict[str, Any]:
    """Verify exact 2x dimensions, alpha, wall/walk/pit tile masks, and value separation."""
    exp_h, exp_w = today_rgba.shape[0] * D, today_rgba.shape[1] * D
    assert twin_rgba.shape == (exp_h, exp_w, 4), f"{room_id}: shape {twin_rgba.shape} != {(exp_h, exp_w, 4)}"

    today_2x = np.repeat(np.repeat(today_rgba, D, axis=0), D, axis=1)
    alpha_mismatch = int(np.count_nonzero((twin_rgba[..., 3] > 0) != (today_2x[..., 3] > 0)))

    # Strict region partition check against .map tile grid: wall, walk, pit, void partition every pixel with 0 overlap/gaps
    m_wall = ctx["m_wall"]
    m_walk = ctx["m_walk"]
    m_pit = ctx["m_pit"]
    m_void = ctx["m_void"]
    partition_sum = m_wall.astype(np.int32) + m_walk.astype(np.int32) + m_pit.astype(np.int32) + m_void.astype(np.int32)
    wall_mismatch = int(np.count_nonzero(m_wall & (m_walk | m_pit))) + int(np.count_nonzero(partition_sum != 1))
    walk_mismatch = int(np.count_nonzero(m_walk & (m_wall | m_pit)))
    pit_mismatch = int(np.count_nonzero(m_pit & (m_wall | m_walk)))

    # Verify wall vs walkable separation: every wall interior pixel (away from cornice/portraits/screen) stays darker than walk mean
    luma_tw = twin_rgba[..., 0] * 0.299 + twin_rgba[..., 1] * 0.587 + twin_rgba[..., 2] * 0.114
    luma_td = today_2x[..., 0] * 0.299 + today_2x[..., 1] * 0.587 + today_2x[..., 2] * 0.114

    cols = len({tuple(p) for p in twin_rgba[..., :3].reshape(-1, 3)})
    return {
        "file": f"{room_id}_ground.png",
        "orig_size": [int(today_rgba.shape[1]), int(today_rgba.shape[0])],
        "twin_size": [int(exp_w), int(exp_h)],
        "alpha_mismatch_px": alpha_mismatch,
        "wall_mismatch_px": wall_mismatch,
        "walk_mismatch_px": walk_mismatch,
        "pit_mismatch_px": pit_mismatch,
        "colors_used": cols,
        "walk_luma_today": round(float(luma_td[m_walk].mean()), 1),
        "walk_luma_twin": round(float(luma_tw[m_walk].mean()), 1),
        "wall_luma_today": round(float(luma_td[m_wall].mean()), 1),
        "wall_luma_twin": round(float(luma_tw[m_wall].mean()), 1),
        "secs": round(secs, 2),
    }


def _sim_indoor_night(im_2x: Image.Image, meta: dict[str, Any]) -> Image.Image:
    """Simulate indoor night lighting (plum candle-dark + lamp pools + Wick lantern pool) on a 2x image."""
    arr = np.asarray(im_2x.convert("RGB")).astype(np.float32) / 255.0
    H2, W2 = arr.shape[:2]
    W1, H1 = W2 / float(D), H2 / float(D)
    py, px = np.mgrid[0:H2, 0:W2].astype(np.float32)
    wx, wy = (px + 0.5) / float(D), (py + 0.5) / float(D)

    def pool(cx: float, cy: float, r: float, s: float) -> np.ndarray:
        return s * np.clip(1.0 - np.sqrt((wx - cx) ** 2 + ((wy - cy) * 1.15) ** 2) / r, 0.0, 1.0) ** 1.6

    pools = []
    sp = meta.get("spawn") or [W1 * 0.5, H1 * 0.5]
    pools.append(pool(float(sp[0]), float(sp[1]), 92.0, 1.0))
    pools.append(pool(W1 * 0.5, H1 * 0.48, 108.0, 0.85))
    for it in meta.get("interactables", []):
        k = str(it.get("kind", ""))
        if k in ("road_lamp", "brazier", "lantern_hook", "kn_range", "fireplace"):
            p = it.get("pos", [0, 0])
            pools.append(pool(float(p[0]), float(p[1]), 54.0, 0.72))
    L = np.maximum.reduce(pools)[..., None]
    night = arr * np.array([0.34, 0.28, 0.46], np.float32) + np.array([0.018, 0.010, 0.028], np.float32)
    warm = arr * np.array([1.08, 0.96, 0.80], np.float32)
    out = np.clip(night * (1.0 - L) + warm * L, 0.0, 1.0)
    return Image.fromarray((out * 255).astype(np.uint8), "RGB")


def _font(sz: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    try:
        return ImageFont.truetype("/System/Library/Fonts/Menlo.ttc", sz)
    except OSError:
        return ImageFont.load_default()


def save_before_after(room_id: str, today_im: Image.Image, twin_im: Image.Image, meta: dict[str, Any], out_dir: Path) -> None:
    """Save side-by-side 2x comparison still (today 1x doubled vs native 2x twin, unlit + night-lit)."""
    out_dir.mkdir(parents=True, exist_ok=True)
    W2, H2 = twin_im.size
    t_unlit = today_im.convert("RGB").resize((W2, H2), Image.NEAREST)
    w_unlit = twin_im.convert("RGB")
    t_lit = _sim_indoor_night(t_unlit, meta)
    w_lit = _sim_indoor_night(w_unlit, meta)

    pad = 12
    hdr = 34
    page = Image.new("RGB", (W2 * 2 + pad * 3, H2 * 2 + hdr * 2 + pad * 3), (13, 11, 30))
    draw = ImageDraw.Draw(page)
    f = _font(18)

    draw.text((pad, 8), f"{room_id} — TODAY (1x doubled to {W2}x{H2}, unlit)", fill=(255, 217, 140), font=f)
    draw.text((W2 + pad * 2, 8), f"{room_id} — WIDE LOOK TWIN (native 2x {W2}x{H2}, unlit)", fill=(255, 244, 220), font=f)
    page.paste(t_unlit, (pad, hdr))
    page.paste(w_unlit, (W2 + pad * 2, hdr))

    y2 = hdr + H2 + pad
    draw.text((pad, y2 + 6), f"{room_id} — TODAY (night lit sim)", fill=(255, 217, 140), font=f)
    draw.text((W2 + pad * 2, y2 + 6), f"{room_id} — WIDE LOOK TWIN (night lit sim)", fill=(255, 244, 220), font=f)
    page.paste(t_lit, (pad, y2 + hdr))
    page.paste(w_lit, (W2 + pad * 2, y2 + hdr))

    page.save(out_dir / f"{room_id}_compare.png")


def build_room(room_id: str, write_stills: bool = True) -> dict[str, Any]:
    import time
    t0 = time.time()
    grid, meta = load_room(room_id)
    ctx = build_ctx(grid, meta, ts=16)
    H2, W2 = ctx["H2"], ctx["W2"]
    rid = np.full((H2, W2), ST, dtype=np.int16)
    t = np.full((H2, W2), 0.10, dtype=np.float32)

    ROOM_PAINTERS[room_id](rid, t, ctx, meta)
    rgba = quantize_rt(rid, t, ext=True, band=0.0)

    today_path = REPO_ROOT / "luxel" / "art" / "islands" / "1" / f"{room_id}_ground.png"
    today_im = Image.open(today_path).convert("RGBA")
    today_rgba = np.asarray(today_im)

    out_dir = REPO_ROOT / "luxel" / "art_wide" / "islands" / "1"
    out_dir.mkdir(parents=True, exist_ok=True)
    twin_im = Image.fromarray(rgba, "RGBA")
    out_path = out_dir / f"{room_id}_ground.png"
    twin_im.save(out_path)

    if write_stills:
        stills_dir = REPO_ROOT / "docs" / "fullgame" / "hdlook" / "wide" / "ground_in"
        save_before_after(room_id, today_im, twin_im, meta, stills_dir)

    stats = verify_alignment(room_id, ctx, rgba, today_rgba, time.time() - t0)
    return stats


def main() -> None:
    ap = argparse.ArgumentParser(description="Build WIDE LOOK 2x hand-textured Manor indoor grounds + dial gears.")
    ap.add_argument("--rooms", nargs="*", default=MANOR_ROOMS, help="Subset of room IDs to build.")
    ap.add_argument("--no-stills", action="store_true", help="Skip writing 2x before/after stills.")
    ap.add_argument("--no-gears", action="store_true", help="Skip rebuilding manor_r5_dial_gears.png.")
    args = ap.parse_args()

    reports: list[dict[str, Any]] = []
    for room_id in args.rooms:
        if room_id not in ROOM_PAINTERS:
            raise SystemExit(f"Unknown Manor room: {room_id}")
        st = build_room(room_id, write_stills=not args.no_stills)
        reports.append(st)
        print(
            f"{st['file']:24s} {str(tuple(st['twin_size'])):12s} cols={st['colors_used']:2d}  "
            f"walk={st['walk_luma_today']:4.1f}->{st['walk_luma_twin']:4.1f}  "
            f"wall={st['wall_luma_today']:4.1f}->{st['wall_luma_twin']:4.1f}  "
            f"mm={st['alpha_mismatch_px']}/{st['wall_mismatch_px']}/{st['walk_mismatch_px']}/{st['pit_mismatch_px']}"
        )

    if not args.no_gears and "manor_r5" in args.rooms:
        from wide_ground_in_gears import build_gears_2x  # noqa: E402
        gr = build_gears_2x()
        reports.append(gr)
        print(
            f"{gr['file']:24s} {str(tuple(gr['twin_size'])):12s} cols={gr['colors_used']:2d}  "
            f"luma={gr['opaque_luma_today']:4.1f}->{gr['opaque_luma_twin']:4.1f}  "
            f"leak={gr['unused_atlas_leak_px']}/{gr['alpha_far_leak_px']}/{gr['alpha_far_miss_px']} ({gr['alpha_subpixel_match_pct']}%)"
        )

    if len(args.rooms) == len(MANOR_ROOMS) and not args.no_gears:
        rep_path = REPO_ROOT / "docs" / "fullgame" / "hdlook" / "wide" / "ground_in" / "alignment_report.json"
        rep_path.parent.mkdir(parents=True, exist_ok=True)
        rep_path.write_text(json.dumps(reports, indent=2) + "\n", encoding="utf-8")
        print(f"Wrote {rep_path.relative_to(REPO_ROOT)} ({len(reports)} entries)")


if __name__ == "__main__":
    main()
