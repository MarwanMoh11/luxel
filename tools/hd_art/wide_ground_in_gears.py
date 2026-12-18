#!/usr/bin/env python3
"""Native 2x-density (`D=2`) twin of `manor_r5_dial_gears.png` (1872x1648 -> 3744x3296).

Renders every frame of the Valet's turning clockwork floor (54 outer hour-ring frames at 416x416,
32 inner spoked-wheel frames at 256x256, 10 planet-pinion frames at 32x32) natively at 2x art
density in Candidate C's language using `docs/fullgame/hdlook/stardew/pal.py` extended floor
shades (`ext=True`, dark steel + muted brass-plum only, strictly zero warm/tell colours per BOSS-9).

Output:
  luxel/art_wide/islands/1/manor_r5_dial_gears.png (3744x3296 RGBA)
  docs/fullgame/hdlook/wide/ground_in/manor_r5_dial_gears_compare.png (assembled dial + close-up)
"""
from __future__ import annotations

import math
import sys
import time
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw, ImageFont

REPO_ROOT = Path(__file__).resolve().parents[2]
if str(REPO_ROOT) not in sys.path:
    sys.path.insert(0, str(REPO_ROOT))
HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))
STARDEW_DIR = REPO_ROOT / "docs" / "fullgame" / "hdlook" / "stardew"
if str(STARDEW_DIR) not in sys.path:
    sys.path.insert(0, str(STARDEW_DIR))

import pal  # noqa: E402
from tools.epic.themes import valet_dial_gears as G1  # noqa: E402

D = 2
TAU = math.tau
PERIOD = G1.PERIOD
LIGHT = G1.LIGHT

# Calm floor-only extended ramps (BOSS-9: no wine, coral, apricot, gold, cream, blue!)
# ST = stone [void..mauve -> t in 0.0..0.60], WD = dirt [void..plum -> t in 0.0..0.60]
NAMES = ["stone", "dirt"]
ST, WD = 0, 1

# Precompute LUTs for blazing fast quantization (11 shades per ramp with ext=True)
_ST_COLS = pal.ramp_colors("stone", True).astype(np.uint8)
_WD_COLS = pal.ramp_colors("dirt", True).astype(np.uint8)
# Cap index at 6 (mauve in stone, plum in dirt): guarantees strictly BOSS-9 safe floor colours!
MAX_IDX = 6


def _wrap(a: np.ndarray) -> np.ndarray:
    return (a + math.pi) % TAU - math.pi


def _per(lt: np.ndarray, n: int, phase: float = 0.0) -> np.ndarray:
    step = TAU / n
    a = lt - phase
    return a - np.round(a / step) * step


def _shift(m: np.ndarray, ox: int, oy: int) -> np.ndarray:
    o = np.zeros_like(m)
    H, W = m.shape
    ys = slice(max(oy, 0), H + min(oy, 0))
    yd = slice(max(-oy, 0), H + min(-oy, 0))
    xs = slice(max(ox, 0), W + min(ox, 0))
    xd = slice(max(-ox, 0), W + min(-ox, 0))
    o[ys, xs] = m[yd, xd]
    return o


def _lit_edge(m: np.ndarray) -> np.ndarray:
    return m & (~_shift(m, 0, 1) | ~_shift(m, 1, 0))


def _shade_edge(m: np.ndarray) -> np.ndarray:
    return m & (~_shift(m, 0, -1) | ~_shift(m, -1, 0))


def _lit_edge2(m: np.ndarray) -> np.ndarray:
    e1 = _lit_edge(m)
    inner = m & ~e1
    return inner & (~_shift(inner, 0, 1) | ~_shift(inner, 1, 0))


def _grid2x(s1: int):
    """2x art grid (s1*2 x s1*2) with world-px polar coords centered on the middle corner."""
    s2 = s1 * D
    py, px = np.mgrid[0:s2, 0:s2].astype(np.float64)
    dx = (px + 0.5) / float(D) - s1 * 0.5
    dy = (py + 0.5) / float(D) - s1 * 0.5
    r = np.hypot(dx, dy)
    th = np.arctan2(dy, dx)
    rad = (dx / np.maximum(r, 1e-6)) * LIGHT[0] + (dy / np.maximum(r, 1e-6)) * LIGHT[1]
    return r, th, dx, dy, rad


def _teeth(r: np.ndarray, lt: np.ndarray, n: int, r_root: float, r_tip: float, w_root: float, w_tip: float, phase: float = 0.0) -> np.ndarray:
    lo, hi = min(r_root, r_tip), max(r_root, r_tip)
    band = (r >= lo) & (r < hi)
    u = np.clip((r - r_root) / (r_tip - r_root), 0.0, 1.0)
    half = w_root + (w_tip - w_root) * u
    return band & (np.abs(_per(lt, n, phase)) * r <= half)


def _quantize_rgba(rid: np.ndarray, t: np.ndarray) -> np.ndarray:
    """Fast vectorized quantization into RGBA using pal.py ext=True (capped to BOSS-9 floor shades)."""
    H, W = rid.shape
    out = np.zeros((H, W, 4), np.uint8)
    m_st = rid == ST
    if np.any(m_st):
        idx = np.clip(np.rint(np.clip(t[m_st], 0.0, 0.60) * 10.0).astype(np.int32), 0, MAX_IDX)
        out[m_st, :3] = _ST_COLS[idx]
        out[m_st, 3] = 255
    m_wd = rid == WD
    if np.any(m_wd):
        idx = np.clip(np.rint(np.clip(t[m_wd], 0.0, 0.60) * 10.0).astype(np.int32), 0, MAX_IDX)
        out[m_wd, :3] = _WD_COLS[idx]
        out[m_wd, 3] = 255
    return out


def _paint_rivet2x(rid: np.ndarray, t: np.ndarray, x: float, y: float, s1: int) -> None:
    """Sculpted 3x3 art-px circular brass-steel rivet at world offset (x, y)."""
    s2 = s1 * D
    cx = int(round((x + s1 * 0.5) * D))
    cy = int(round((y + s1 * 0.5) * D))
    if not (2 <= cx < s2 - 2 and 2 <= cy < s2 - 2):
        return
    # Only draw over existing metal
    if rid[cy, cx] < 0:
        return
    # 3x3 sculpted dome rivet: top-left lit plum/mauve, mid dusk, bottom-right deep void
    pat_r = ((WD, WD, ST), (WD, ST, ST), (ST, ST, ST))
    pat_t = ((0.58, 0.48, 0.28), (0.48, 0.36, 0.14), (0.28, 0.14, 0.04))
    for dy_ in (-1, 0, 1):
        for dx_ in (-1, 0, 1):
            rid[cy + dy_, cx + dx_] = pat_r[dy_ + 1][dx_ + 1]
            t[cy + dy_, cx + dx_] = pat_t[dy_ + 1][dx_ + 1]


def _raise_metal(rid: np.ndarray, t: np.ndarray, m: np.ndarray, worn: np.ndarray | None = None, base_t: float = 0.36) -> None:
    """Raised machined clockwork metal at 2x: calm dusk body, crisp 1-art-px plum bevel, deep void shadow."""
    rid[m] = ST
    t[m] = base_t
    # Subtle 2nd-pixel inner shoulder on lit side (gives real 2x machined chamfer!)
    e2 = _lit_edge2(m)
    rid[e2] = WD
    t[e2] = 0.44
    # Crisp 1-art-px underside shadow
    sh = _shade_edge(m)
    rid[sh] = ST
    t[sh] = 0.06
    # Crisp 1-art-px lit upper-left bevel
    lt = _lit_edge(m)
    rid[lt] = WD
    t[lt] = 0.52
    # Worn tooth tips facing the upper-left light catch a muted mauve glint (calm, never white!)
    if worn is not None:
        wm = worn & m
        rid[wm] = ST
        t[wm] = np.where(lt[wm], 0.58, 0.48)


def inner_frame_2x(ang: float, grid_cache=None) -> np.ndarray:
    """Inner spoked wheel (256x256 at 2x) with 24 ratchet teeth, 12 spoked windows, 36 outer teeth, bosses & rivets."""
    r, th, dx, dy, rad = grid_cache if grid_cache is not None else _grid2x(G1.S_INNER)
    lt = _wrap(th - ang)
    H, W = r.shape
    rid = np.full((H, W), -1, dtype=np.int16)
    t = np.zeros((H, W), dtype=np.float32)

    # 24 inward ratchet teeth
    u_saw = (lt % (TAU / 24.0)) / (TAU / 24.0)
    depth = np.where(u_saw < 0.62, 4.2 * (u_saw / 0.62), 0.0)
    saw = (r >= G1.IN_GAP) & (r < G1.IN_RIM0) & (r >= G1.IN_RIM0 - depth)

    # 12-spoke web with smooth filleted windows
    s = np.abs(_per(lt, 12)) * r
    web = (r >= G1.IN_RIM0) & (r < G1.IN_OUT1)
    u = s - G1.SPOKE_HALF
    v = np.minimum(r - G1.IN_RIM1, G1.IN_WEB1 - r)
    f = G1.WIN_FILLET
    window = (u > 0.0) & (v > 0.0) & ((u >= f) | (v >= f) | ((f - u) ** 2 + (f - v) ** 2 <= f * f))
    metal = (web & ~window) | saw

    # 36 chunky outer teeth
    teeth = _teeth(r, lt, 36, G1.IN_OUT1, G1.IN_TIP, 3.2, 2.2, phase=TAU / 72.0)
    metal |= teeth

    # Subtle radial brushed sheen along spokes (kept very calm!)
    worn = (teeth & (r > G1.IN_TIP - 1.35) & (rad > 0.45)) | (saw & (r < G1.IN_GAP + 1.45) & (rad < -0.45))
    _raise_metal(rid, t, metal, worn, base_t=0.35)

    # Engraved circular grooves on inner & outer rims (crisp 1-art-px dark trench + 1-art-px lit far edge!)
    for rr_g in (G1.IN_RIM0 + 2.2, G1.IN_OUT1 - 2.6):
        g = metal & (np.abs(r - rr_g) < 0.35)
        far_wall = _shift(g, 1, 1) & metal & ~g
        rid[far_wall] = WD; t[far_wall] = 0.46
        rid[g] = ST; t[g] = 0.16

    # 12 sculpted circular spoke bosses (lantern hooks ride two of them)
    for k in range(12):
        a = ang + k * PERIOD
        bx, by = G1.BOSS_R * math.cos(a), G1.BOSS_R * math.sin(a)
        db = np.hypot(dx - bx, dy - by)
        boss = db < 4.6
        if not np.any(boss):
            continue
        rid[boss] = ST; t[boss] = 0.36
        b_sh = _shade_edge(boss)
        b_lt = _lit_edge(boss)
        rid[b_sh] = ST; t[b_sh] = 0.06
        rid[b_lt] = WD; t[b_lt] = 0.54
        nl = ((dx - bx) * LIGHT[0] + (dy - by) * LIGHT[1]) / np.maximum(db, 1e-6)
        glint = boss & (db > 3.2) & (nl > 0.78)
        rid[glint] = ST; t[glint] = 0.56
        # Recessed inner washer step & void bolt hole
        step_r = boss & (db >= 1.6) & (db < 2.2)
        rid[step_r] = ST; t[step_r] = np.where(nl < -0.2, 0.44, 0.20)[step_r]
        bore = db < 1.6
        rid[bore] = ST; t[bore] = 0.04

    # 24 sculpted rivets along outer rim
    for k in range(24):
        a = ang + (k + 0.5) * TAU / 24.0
        _paint_rivet2x(rid, t, 57.0 * math.cos(a), 57.0 * math.sin(a), G1.S_INNER)

    rid[r < G1.IN_GAP] = -1
    rid[r >= G1.IN_TIP + 0.4] = -1
    return _quantize_rgba(rid, t)


def outer_frame_2x(ang: float, grid_cache=None) -> np.ndarray:
    """Outer toothed hour ring (416x416 at 2x): 36 inward teeth, 12 riveted hour plates, 48 outer teeth."""
    r, th, dx, dy, rad = grid_cache if grid_cache is not None else _grid2x(G1.S_OUTER)
    lt = _wrap(th - ang)
    H, W = r.shape
    rid = np.full((H, W), -1, dtype=np.int16)
    t = np.zeros((H, W), dtype=np.float32)

    tin = _teeth(r, lt, 36, G1.OUT_RIM0, G1.OUT_GAP, 3.2, 2.2, phase=TAU / 72.0)
    tout = _teeth(r, lt, 48, G1.OUT_BAND1, G1.OUT_TIP, 4.0, 2.9)
    rim = (r >= G1.OUT_RIM0) & (r < G1.OUT_RIM1)
    band = (r >= G1.OUT_PLATE1) & (r < G1.OUT_BAND1)
    metal = tin | tout | rim | band
    worn = (tout & (r > G1.OUT_TIP - 1.45) & (rad > 0.45)) | (tin & (r < G1.OUT_GAP + 1.35) & (rad < -0.45))

    # 12 recessed dark hour plates (night body, crisp 1-art-px void seams & dusk bevels)
    plates = (r >= G1.OUT_RIM1) & (r < G1.OUT_PLATE1)
    rid[plates] = ST; t[plates] = 0.21
    seam = plates & (np.abs(_per(lt, 12, PERIOD * 0.5)) * r < 0.45)
    groove = plates & (np.abs(r - G1.OUT_RIM1 - 0.55) < 0.45)
    p_body = plates & ~seam & ~groove
    p_lit = _lit_edge(p_body)
    rid[p_lit] = ST; t[p_lit] = 0.34
    rid[seam | groove] = ST; t[seam | groove] = 0.06

    # Subtle concentric machined lathe line across hour plates (very faint!)
    lathe = p_body & (np.abs(r - 84.0) < 0.30)
    rid[lathe] = ST; t[lathe] = 0.16

    # Raised toothed rims & outer band
    _raise_metal(rid, t, metal, worn, base_t=0.35)

    # Engraved hour bar on every plate (r = 86..94)
    hb = plates & (np.abs(_per(lt, 12)) * r < 0.90) & (r > 86.0) & (r < 94.0)
    hb_hi = _shift(hb, 1, 1) & plates & ~hb & ~seam
    rid[hb_hi] = ST; t[hb_hi] = 0.36
    rid[hb] = ST; t[hb] = 0.05

    # Engraved minute pips on outer band (2 per plate)
    s2 = G1.S_OUTER * D
    for k in range(12):
        for q in (-1, 1):
            a = ang + k * PERIOD + q * PERIOD / 3.0
            px_ = int(round((97.6 * math.cos(a) + G1.S_OUTER * 0.5) * D))
            py_ = int(round((97.6 * math.sin(a) + G1.S_OUTER * 0.5) * D))
            if 1 <= px_ < s2 - 1 and 1 <= py_ < s2 - 1:
                rid[py_ - 1:py_ + 1, px_ - 1:px_ + 1] = ST
                t[py_ - 1:py_ + 1, px_ - 1:px_ + 1] = 0.16

    # Four sculpted 2x rivets per hour plate (48 total)
    for k in range(12):
        c = ang + k * PERIOD
        for rr_v in (75.6, 92.6):
            off = (PERIOD * 0.5) - 3.6 / rr_v
            for q in (-1, 1):
                a = c + q * off
                _paint_rivet2x(rid, t, rr_v * math.cos(a), rr_v * math.sin(a), G1.S_OUTER)

    rid[r < G1.OUT_GAP] = -1
    rid[r >= G1.OUT_TIP] = -1
    return _quantize_rgba(rid, t)


def pinion_frame_2x(i: int, grid_cache=None) -> np.ndarray:
    """Planet pinion (32x32 at 2x): 6 beveled brass-plum teeth, 3 round windows, beveled axle, crisp void contour."""
    r, th, dx, dy, rad = grid_cache if grid_cache is not None else _grid2x(G1.PIN_S)
    ang = i * (TAU / G1.PIN_TEETH) / G1.PIN_FRAMES
    lt = th - ang
    H, W = r.shape
    rid = np.full((H, W), -1, dtype=np.int16)
    t = np.zeros((H, W), dtype=np.float32)

    body = r < 5.2
    tooth = (r < 7.0) & (np.abs(_per(lt, G1.PIN_TEETH)) * np.maximum(r, 1.0) < np.where(r < 6.1, 2.0, 1.4))
    m = body | tooth
    contour = (_shift(m, 1, 0) | _shift(m, -1, 0) | _shift(m, 0, 1) | _shift(m, 0, -1)) & ~m

    rid[contour] = ST; t[contour] = 0.04
    rid[m] = WD; t[m] = 0.52
    sh = _shade_edge(m)
    lt_e = _lit_edge(m)
    rid[sh] = ST; t[sh] = 0.34
    rid[lt_e] = ST; t[lt_e] = 0.58

    # Three crisp circular lightening windows
    win = np.zeros(m.shape, bool)
    for k in range(3):
        a = k * TAU / 3.0 + ang + TAU / 12.0
        win |= np.hypot(dx - 3.1 * math.cos(a), dy - 3.1 * math.sin(a)) < 1.25
    rid[win & body] = ST; t[win & body] = 0.04

    # Sculpted steel axle
    axle = r < 1.35
    rid[axle] = ST; t[axle] = np.where((dx < 0.0) & (dy < 0.0), 0.58, 0.18)[axle]
    return _quantize_rgba(rid, t)


def build_gears_2x() -> dict[str, Any]:
    t0 = time.time()
    cols_o, cols_i = 9, 14
    rows_o = math.ceil(G1.N_OUTER / cols_o)
    rows_i = math.ceil(G1.N_INNER / cols_i)
    so2, si2, sp2 = G1.S_OUTER * D, G1.S_INNER * D, G1.PIN_S * D
    W2 = max(cols_o * so2, cols_i * si2)
    y_in2 = rows_o * so2
    y_pin2 = y_in2 + rows_i * si2
    H2 = y_pin2 + sp2

    atlas = np.zeros((H2, W2, 4), np.uint8)
    g_out = _grid2x(G1.S_OUTER)
    g_in = _grid2x(G1.S_INNER)
    g_pin = _grid2x(G1.PIN_S)

    for i in range(G1.N_OUTER):
        x, y = (i % cols_o) * so2, (i // cols_o) * so2
        atlas[y:y + so2, x:x + so2] = outer_frame_2x(i * PERIOD / G1.N_OUTER, g_out)
    for i in range(G1.N_INNER):
        x, y = (i % cols_i) * si2, y_in2 + (i // cols_i) * si2
        atlas[y:y + si2, x:x + si2] = inner_frame_2x(i * PERIOD / G1.N_INNER, g_in)
    for i in range(G1.PIN_FRAMES):
        atlas[y_pin2:y_pin2 + sp2, i * sp2:(i + 1) * sp2] = pinion_frame_2x(i, g_pin)

    out_path = REPO_ROOT / "luxel/art_wide/islands/1/manor_r5_dial_gears.png"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(atlas, "RGBA").save(out_path, optimize=True)

    # Alignment & quality verification against original 1x atlas
    orig = np.asarray(Image.open(REPO_ROOT / "luxel/art/islands/1/manor_r5_dial_gears.png").convert("RGBA"))
    assert atlas.shape == (orig.shape[0] * D, orig.shape[1] * D, 4), f"Shape mismatch {atlas.shape} vs {orig.shape}"

    # Verify zero leaked pixels in unused atlas slots (outside valid frame rects)
    valid = np.zeros((H2, W2), dtype=bool)
    for i in range(G1.N_OUTER):
        x, y = (i % cols_o) * so2, (i // cols_o) * so2
        valid[y:y + so2, x:x + so2] = True
    for i in range(G1.N_INNER):
        x, y = (i % cols_i) * si2, y_in2 + (i // cols_i) * si2
        valid[y:y + si2, x:x + si2] = True
    for i in range(G1.PIN_FRAMES):
        valid[y_pin2:y_pin2 + sp2, i * sp2:(i + 1) * sp2] = True
    unused_leak = int(np.count_nonzero((atlas[..., 3] > 0) & ~valid))

    # Verify 1x footprint alignment: compare opaque alpha of orig vs 2x block-pooled twin
    orig_op = orig[..., 3] > 0
    twin_op_2x = atlas[..., 3] > 0
    twin_any = twin_op_2x.reshape(orig.shape[0], D, orig.shape[1], D).any(axis=(1, 3))
    twin_all = twin_op_2x.reshape(orig.shape[0], D, orig.shape[1], D).all(axis=(1, 3))
    # Every 1x opaque pixel outside curved sub-pixel boundary should match
    orig_2x = np.repeat(np.repeat(orig_op, D, axis=0), D, axis=1)
    # Count pixels that are >1 art px away from any orig opaque boundary
    from scipy import ndimage as ndi
    orig_dil = ndi.binary_dilation(orig_2x, iterations=2)
    orig_ero = ndi.binary_erosion(orig_2x, iterations=2)
    far_leak = int(np.count_nonzero(twin_op_2x & ~orig_dil))
    far_miss = int(np.count_nonzero(~twin_op_2x & orig_ero))
    exact_match_pct = round(100.0 * float(np.count_nonzero(twin_op_2x == orig_2x)) / float(orig_2x.size), 2)

    # Unique opaque colours used
    op_rgb = atlas[twin_op_2x][:, :3]
    cols_used = len({tuple(p) for p in op_rgb})
    luma_tw = float((op_rgb[:, 0] * 0.299 + op_rgb[:, 1] * 0.587 + op_rgb[:, 2] * 0.114).mean())
    orig_rgb = orig[orig_op][:, :3]
    luma_td = float((orig_rgb[:, 0] * 0.299 + orig_rgb[:, 1] * 0.587 + orig_rgb[:, 2] * 0.114).mean())

    # Build a crisp before/after still showing the assembled dial (ground + outer + inner + 4 pinions)
    _save_gears_compare(orig, atlas)

    elapsed = round(time.time() - t0, 2)
    report = {
        "file": "manor_r5_dial_gears.png",
        "orig_size": [int(orig.shape[1]), int(orig.shape[0])],
        "twin_size": [int(W2), int(H2)],
        "unused_atlas_leak_px": unused_leak,
        "alpha_far_leak_px": far_leak,
        "alpha_far_miss_px": far_miss,
        "alpha_subpixel_match_pct": exact_match_pct,
        "colors_used": cols_used,
        "opaque_luma_today": round(luma_td, 1),
        "opaque_luma_twin": round(luma_tw, 1),
        "secs": elapsed,
    }
    return report


def _save_gears_compare(orig: np.ndarray, atlas: np.ndarray) -> None:
    """Composite frame 0 (outer + inner + 4 pinions) onto manor_r5 ground: today 1x doubled vs native 2x twin."""
    out_dir = REPO_ROOT / "docs/fullgame/hdlook/wide/ground_in"
    out_dir.mkdir(parents=True, exist_ok=True)

    # Load static manor_r5 ground (today & twin) and crop around DIAL_C (240, 160), radius 120
    td_g = Image.open(REPO_ROOT / "luxel/art/islands/1/manor_r5_ground.png").convert("RGBA")
    tw_g = Image.open(REPO_ROOT / "luxel/art_wide/islands/1/manor_r5_ground.png").convert("RGBA")
    cx, cy, rad = 240, 160, 122
    td_crop = td_g.crop((cx - rad, cy - rad, cx + rad, cy + rad)).resize((rad * 4, rad * 4), Image.NEAREST)
    tw_crop = tw_g.crop(((cx - rad) * 2, (cy - rad) * 2, (cx + rad) * 2, (cy + rad) * 2))

    # Composite frame 0 of outer, inner, and 4 pinions at r=63, angles 45/135/225/315 deg
    def comp(base: Image.Image, sheet: np.ndarray, scale: int) -> Image.Image:
        res = base.copy()
        s_o = G1.S_OUTER * scale
        s_i = G1.S_INNER * scale
        s_p = G1.PIN_S * scale
        y_in = 6 * s_o
        y_pin = y_in + 3 * s_i
        f_o = Image.fromarray(sheet[0:s_o, 0:s_o], "RGBA")
        f_i = Image.fromarray(sheet[y_in:y_in + s_i, 0:s_i], "RGBA")
        f_p = Image.fromarray(sheet[y_pin:y_pin + s_p, 0:s_p], "RGBA")
        if scale == 1:
            f_o = f_o.resize((s_o * 2, s_o * 2), Image.NEAREST)
            f_i = f_i.resize((s_i * 2, s_i * 2), Image.NEAREST)
            f_p = f_p.resize((s_p * 2, s_p * 2), Image.NEAREST)
        mid = rad * 2
        res.alpha_composite(f_o, (mid - G1.S_OUTER, mid - G1.S_OUTER))
        res.alpha_composite(f_i, (mid - G1.S_INNER, mid - G1.S_INNER))
        for k in range(4):
            a = math.pi * 0.25 + k * TAU / 4.0
            px_ = int(round(mid + math.cos(a) * G1.PIN_R * 2 - G1.PIN_S))
            py_ = int(round(mid + math.sin(a) * G1.PIN_R * 2 - G1.PIN_S))
            res.alpha_composite(f_p, (px_, py_))
        return res

    td_dial = comp(td_crop, orig, 1).convert("RGB")
    tw_dial = comp(tw_crop, atlas, 2).convert("RGB")

    # Side-by-side 2x full dial + 4x zoomed quadrant showing teeth, pinion, hub, rivets!
    W = td_dial.width
    pad = 12
    hdr = 34
    zm_box = (W // 2 - 120, W // 2 - 120, W // 2 + 120, W // 2 + 120)
    td_zm = td_dial.crop(zm_box).resize((W, W), Image.NEAREST)
    tw_zm = tw_dial.crop(zm_box).resize((W, W), Image.NEAREST)

    page = Image.new("RGB", (W * 2 + pad * 3, W * 2 + hdr * 2 + pad * 3), (13, 11, 30))
    draw = ImageDraw.Draw(page)
    try:
        f = ImageFont.truetype("/System/Library/Fonts/Menlo.ttc", 12)
    except OSError:
        f = ImageFont.load_default()
    draw.text((pad, 10), "manor_r5_dial_gears — TODAY (1x doubled, assembled)", fill=(255, 217, 140), font=f)
    draw.text((W + pad * 2, 10), "manor_r5_dial_gears — WIDE TWIN (2x 3744x3296)", fill=(255, 244, 220), font=f)
    page.paste(td_dial, (pad, hdr))
    page.paste(tw_dial, (W + pad * 2, hdr))

    y2 = hdr + W + pad
    draw.text((pad, y2 + 10), "2x ZOOM — TODAY (teeth, spoke bosses, pinion)", fill=(255, 217, 140), font=f)
    draw.text((W + pad * 2, y2 + 10), "2x ZOOM — WIDE TWIN (crisp 2x bevels & clockwork)", fill=(255, 244, 220), font=f)
    page.paste(td_zm, (pad, y2 + hdr))
    page.paste(tw_zm, (W + pad * 2, y2 + hdr))
    page.save(out_dir / "manor_r5_dial_gears_compare.png")


if __name__ == "__main__":
    import json
    rep = build_gears_2x()
    print(json.dumps(rep, indent=2))
