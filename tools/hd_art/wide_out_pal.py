"""Extended Last Light palette engine for WIDE LOOK outdoor grounds (Candidate B, ext=True).

Exact colour ramps and in-between shades from docs/fullgame/hdlook/stardew/pal.py,
plus a smooth (rid, t) midnight shift for Bell Isle's midnight state layers.
Every quantized pixel is guaranteed to lie strictly in pal.all_colors(ext=True).
"""
from __future__ import annotations

import numpy as np

PAL: dict[str, str] = {
    "void": "#0d0b1e",
    "night": "#211a3b",
    "dusk": "#3d2c5c",
    "plum": "#6a3d6f",
    "wine": "#a0466a",
    "coral": "#e2725b",
    "apricot": "#f5a96a",
    "gold": "#ffd98c",
    "cream": "#fff4dc",
    "pine": "#1d3d4c",
    "teal": "#2b6b68",
    "jade": "#4c9e78",
    "lime": "#a3cf7d",
    "deep": "#263873",
    "blue": "#3e6db0",
    "sky": "#78a9da",
    "ice": "#c7e5ef",
    "mauve": "#8a6e91",
    "stone": "#c2a7ae",
    "rose": "#ec9fa8",
}

RGB: dict[str, np.ndarray] = {
    k: np.array([int(v[1:3], 16), int(v[3:5], 16), int(v[5:7], 16)], np.float32)
    for k, v in PAL.items()
}

RAMPS: dict[str, list[str]] = {
    "grass": ["void", "pine", "teal", "jade", "lime"],
    "stone": ["void", "night", "dusk", "mauve", "stone", "cream"],
    "dirt": ["void", "night", "dusk", "plum", "wine", "rose"],
    "glow": ["plum", "wine", "coral", "apricot", "gold", "cream"],
    "cloth": ["void", "night", "plum", "wine", "coral", "rose"],
    "ice": ["night", "deep", "blue", "sky", "ice", "cream"],
    "toad": ["void", "night", "dusk", "plum", "mauve", "stone"],
    "leaf": ["void", "pine", "teal", "jade", "lime", "gold"],
    "skin": ["night", "dusk", "mauve", "stone", "cream"],
    "inlay": ["plum", "wine", "coral", "rose", "gold", "cream"],
}

NAMES: list[str] = ["grass", "stone", "dirt", "glow", "inlay", "ice", "cloth", "leaf"]
G, S, DIRT, GLOW, INL, ICE, CLOTH, LEAF = 0, 1, 2, 3, 4, 5, 6, 7

# Mapping of the 20 base Last Light palette names to (ramp_id, t) for exact lookup
BASE_RT: dict[str, tuple[int, float]] = {
    "void": (S, 0.0),
    "night": (S, 0.2),
    "dusk": (S, 0.4),
    "mauve": (S, 0.6),
    "stone": (S, 0.8),
    "cream": (S, 1.0),
    "plum": (DIRT, 0.6),
    "wine": (DIRT, 0.8),
    "rose": (DIRT, 1.0),
    "coral": (GLOW, 0.4),
    "apricot": (GLOW, 0.6),
    "gold": (GLOW, 0.8),
    "pine": (G, 0.25),
    "teal": (G, 0.50),
    "jade": (G, 0.75),
    "lime": (G, 1.0),
    "deep": (ICE, 0.2),
    "blue": (ICE, 0.4),
    "sky": (ICE, 0.6),
    "ice": (ICE, 0.8),
}

B4: np.ndarray = (
    np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], np.float32) + 0.5
) / 16.0


def _mid(a: np.ndarray, b: np.ndarray, lean: int) -> np.ndarray:
    m = (a + b) / 2.0
    if lean < 0:   # darker mid leans violet
        m = m + np.array([3.0, -4.0, 6.0], np.float32)
    else:          # lighter mid leans gold
        m = m + np.array([5.0, 3.0, -6.0], np.float32)
    return np.clip(m, 0.0, 255.0)


def ramp_colors(name: str, ext: bool = True) -> np.ndarray:
    steps = [RGB[n] for n in RAMPS[name]]
    if not ext:
        return np.array(steps, np.float32)
    out = [steps[0]]
    for i in range(1, len(steps)):
        lean = -1 if i <= len(steps) // 2 else 1
        out.append(_mid(steps[i - 1], steps[i], lean))
        out.append(steps[i])
    return np.array(out, np.float32)


def all_colors(ext: bool = True) -> set[tuple[int, int, int]]:
    s: set[tuple[int, int, int]] = set()
    for n in RAMPS:
        for c in ramp_colors(n, ext):
            # pal.py quantize casts cols[idx].astype(np.uint8)
            s.add((int(c[0]), int(c[1]), int(c[2])))
    return s


def quantize(
    rid: np.ndarray,
    t: np.ndarray,
    names: list[str] = NAMES,
    ext: bool = True,
    band: float = 0.0,
    alpha_mask: np.ndarray | None = None,
) -> np.ndarray:
    """Quantize continuous (rid, t) into RGBA uint8 using Candidate B's extended palette."""
    H, W = t.shape
    out = np.zeros((H, W, 4), np.uint8)
    yy, xx = np.mgrid[0:H, 0:W]
    bay = B4[yy & 3, xx & 3]
    for i, n in enumerate(names):
        m = rid == i
        if alpha_mask is not None:
            m = m & alpha_mask
        if not np.any(m):
            continue
        cols = ramp_colors(n, ext)
        k = len(cols) - 1
        v = np.clip(t[m], 0.0, 1.0) * k
        lo = np.floor(v)
        f = v - lo
        if band > 0.0:
            up = (np.abs(f - 0.5) < band) & (f > bay[m])
            up |= f >= 0.5 + band
        else:
            up = f >= 0.5
        idx = np.clip(lo + up, 0, k).astype(np.int32)
        out[m, :3] = cols[idx].astype(np.uint8)
        out[m, 3] = 255
    return out


def midnight_shift(rid: np.ndarray, t: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """Shift a ground's continuous (rid, t) into hushed moonlit midnight tones (strictly in ext palette).

    Mirrors tools/epic/themes/layers.py MIDNIGHT_LUT smoothly without harsh cyan checkerboard pops:
    - grass/leaf darken one ramp step (lime->jade/teal, jade->teal, teal->pine, pine->night/void)
    - stone darkens toward dusk/night, while top sunlit bevels cool gently into deep/blue/sky moonlight
    - dirt/cloth darken smoothly (wine->plum, plum->dusk, dusk->night)
    - glow/inlay shift warm highlights into cool moonlight (ice) and mids into muted wine/plum
    - water/ice shifts one step deeper into night moonlight
    """
    r_out = rid.copy()
    t_out = t.copy()

    # Grass & leaf
    mg = rid == G
    t_out[mg] = np.clip(t[mg] * 0.72 - 0.04, 0.0, 0.72)

    ml = rid == LEAF
    t_out[ml] = np.clip(t[ml] * 0.70 - 0.04, 0.0, 0.68)

    # Stone: darken body; cool only the brightest highlights into moonlit ice ramp
    ms = rid == S
    hi_s = ms & (t > 0.78)
    lo_s = ms & ~hi_s
    t_out[lo_s] = np.clip(t[lo_s] * 0.74 - 0.06, 0.0, 0.56)
    # Round 2 (ROOMS): the dark end takes today's one-step drop (MIDNIGHT_LUT night->void, dusk->night), so dark
    # wall caps and seams sink as far as today's midnight layers (round 1 left them a half step brighter).
    dark_s = lo_s & (t < 0.54)
    t_out[dark_s] = np.minimum(t_out[dark_s], np.clip(t[dark_s] - 0.20, 0.0, 1.0))
    # Moonlit highlights: blue..sky range on ice ramp (0.36..0.62)
    r_out[hi_s] = ICE
    t_out[hi_s] = np.clip(0.38 + (t[hi_s] - 0.78) * 1.15, 0.36, 0.64)

    # Dirt & cloth
    md = (rid == DIRT) | (rid == CLOTH)
    t_out[md] = np.clip(t[md] * 0.76 - 0.07, 0.0, 0.68)

    # Glow & inlay
    mgl = (rid == GLOW) | (rid == INL)
    hi_g = mgl & (t > 0.72)
    lo_g = mgl & ~hi_g
    r_out[hi_g] = ICE
    t_out[hi_g] = np.clip(0.56 + (t[hi_g] - 0.72) * 0.9, 0.56, 0.82)
    r_out[lo_g] = DIRT
    t_out[lo_g] = np.clip(0.32 + t[lo_g] * 0.56, 0.20, 0.72)

    # Water / ice
    mi = rid == ICE
    t_out[mi] = np.clip(t[mi] * 0.80 - 0.06, 0.0, 0.78)
    # Round 2 (ROOMS): water takes today's one-step drop too (blue -> deep, deep -> night), as MIDNIGHT_LUT does.
    t_out[mi] = np.minimum(t_out[mi], np.clip(t[mi] - 0.20, 0.0, 1.0))

    return r_out, t_out


def verify_extended_palette(rgba: np.ndarray, label: str = "") -> int:
    """Assert every opaque pixel is in pal.all_colors(ext=True). Returns count of unique colours used."""
    allowed = all_colors(ext=True)
    m = rgba[..., 3] > 0
    if not np.any(m):
        return 0
    rgb = rgba[m, :3]
    # Pack to uint32 for fast unique check
    packed = (rgb[:, 0].astype(np.uint32) << 16) | (rgb[:, 1].astype(np.uint32) << 8) | rgb[:, 2].astype(np.uint32)
    uniq = np.unique(packed)
    allowed_packed = {(r << 16) | (g << 8) | b for r, g, b in allowed}
    bad = [int(u) for u in uniq if int(u) not in allowed_packed]
    if bad:
        sample = [f"#{b:06x}" for b in bad[:8]]
        raise ValueError(f"{label}: {len(bad)} colours outside pal.py ext=True palette: {sample}")
    return len(uniq)
