"""D10 CALMFLOOR (2026-12-07, docs/fullgame/compete/work/D10_CALMFLOOR.md): calmer floors inside fight zones.

GAP_TO_MINA #3 and #12: a fight floor's pattern competes with the actors on it (blind round 6: "the purple enemies merge
with the purple gearwork"), and walls must read apart from walkable ground. This post-pass lowers the CONTRAST of the
floor pattern inside a fight zone, never its colours (every colour stays on its own palette ladder) or its texture
idea (every edge of the pattern survives, one palette step at least):

- on each palette ladder (purple void..stone, green pine..lime, blue deep..ice) a pattern pixel two or more steps
  from its local middle step (the box mean of its ladder neighbours) moves half way (K) toward it, staying at least one
  step off: a lattice line or a mortar joint gets fainter, never vanishes; flat areas and whole materials keep their
  value (no muddying);
- a lone 1 px speck one step off its surroundings (dither, grit) is dropped with chance THIN: low-frequency mid tones
  under the actors;
- accents (wine, coral, apricot, gold, cream, rose, ...) are not on a ladder and are never touched (fillets, tells);
- a pixel whose neighbourhood is mostly another ladder (an outline or a kerb between grass and stone) is left as it is:
  borders between materials keep their contrast;
- walls, void and water are outside the zone (walkable tiles only), and an EDGE band inside the zone keeps the full
  detail at the arena's edge.

Zones: a boss's `arena`, the Keeper's Foundry yard (its territory in luxel/islands/1/tutorial_flow.gd KEEPER_POSTS), and
the town hunt's whole room (in the demo's hunt the whole room is the Keeper's yard). It works on top of LITFLOOR
(luxel/world/fight_floor.gd), which lifts the same floors while their foes are awake. Off: `"calm_floor": false` in a
room's JSON, CALM_ROOMS below, or LX_CALM=0 in the environment (A/B: repaint --check then lists only the calmed rooms).
"""
from __future__ import annotations

import os
from typing import Any

import numpy as np

from .kit import IX, hash01_grid

K: float = 0.5  # how far toward the zone's middle step (0 = unchanged, 1 = flat)
EDGE: int = 24  # px of full detail kept inside a boss arena's edge
EDGE_ROOM: int = 8  # px kept along the walls in a whole-room zone (kerbs, sills)
R: int = 4  # the box radius (px) for a pixel's own-ladder share
R_C: int = 8  # the local mean's box radius (px): the pattern's middle step round a pixel
THIN: float = 0.5  # the chance a lone 1 px speck one step off its surroundings is dropped (dither and grit calm down)
OWN_SHARE: float = 0.5  # a pixel is only calmed where at least this share of its box is its own ladder

LADDERS: list[list[str]] = [
    ["void", "night", "dusk", "plum", "mauve", "stone"],
    ["pine", "teal", "jade", "lime"],
    ["deep", "blue", "sky", "ice"],
]
WALK = {"ground", "path", "bridge", "carpet", "grate", "stairs", "rail", "dais", "hearth", "sand", "grass", "stone", "floor"}

# room id -> zone: "arena" (the boss's arena rect), "room" (every walkable tile), or [x, y, w, h]
CALM_ROOMS: dict[str, Any] = {
    "manor_r11": "arena",  # the Chandelier's ballroom floor
    "manor_r5": "arena",  # the Valet's workshop (the dial's gears: valet_dial_gears.py calls squeeze_names)
    "cliff_foundry": [48, 104, 512, 96],  # the Curfew Keeper's Foundry yard (KEEPER_POSTS territory)
    "bell_yard": "room",  # Chime Town: the hunt's yard is the whole town
}


def _zone(buf: np.ndarray, grid: list[list[str]], ts: int, meta: dict[str, Any]) -> np.ndarray | None:
    if os.environ.get("LX_CALM", "1") == "0" or int(meta.get("island_id", 1) or 1) != 1 or meta.get("calm_floor") is False:
        return None
    spec = CALM_ROOMS.get(str(meta.get("id", "")))
    if spec is None:
        return None
    H, W = buf.shape
    walk = np.zeros((H, W), dtype=bool)
    for ty, row in enumerate(grid):
        for tx, t in enumerate(row):
            if t in WALK:
                walk[ty * ts:(ty + 1) * ts, tx * ts:(tx + 1) * ts] = True
    if spec == "room":
        return walk & _erode(walk, EDGE_ROOM)
    rect = spec
    if spec == "arena":
        rect = None
        for e in meta.get("enemies", []):
            a = e.get("arena")
            if isinstance(a, list) and len(a) >= 4:
                rect = a
                break
        if rect is None:
            return None
    x, y, w, h = (int(v) for v in rect[:4])
    z = np.zeros((H, W), dtype=bool)
    z[max(0, y + EDGE):max(0, y + h - EDGE), max(0, x + EDGE):max(0, x + w - EDGE)] = True
    return z & walk


def _erode(m: np.ndarray, n: int) -> np.ndarray:
    out = m.copy()
    for _ in range(n):
        nxt = out.copy()
        nxt[1:, :] &= out[:-1, :]
        nxt[:-1, :] &= out[1:, :]
        nxt[:, 1:] &= out[:, :-1]
        nxt[:, :-1] &= out[:, 1:]
        out = nxt
    return out


def _box(a: np.ndarray, r: int) -> np.ndarray:
    """Sum over a (2r+1)^2 box, edges clamped (cumulative sums)."""
    p = np.pad(a, r, mode="edge").astype(np.float64)
    c = p.cumsum(0).cumsum(1)
    c = np.pad(c, ((1, 0), (1, 0)))
    n = 2 * r + 1
    return c[n:, n:] - c[:-n, n:] - c[n:, :-n] + c[:-n, :-n]


def squeeze(idx: np.ndarray, zone: np.ndarray, k: float = K) -> np.ndarray:
    """The contrast squeeze on palette indices `idx` inside `zone` (bool); returns a new index array.

    Per ladder: c = the local mean step (box radius R_C over the ladder's own pixels), base = its nearest step. A pixel
    two or more steps from base moves toward c by k (at least one step from base kept: the pattern survives); a lone
    1 px speck one step from base (its 8 neighbours hold at most one of its colour) is dropped to base with chance THIN.
    Flat areas and whole materials keep their value: only the pattern's contrast and its speckle go down."""
    out = idx.copy()
    H, W = idx.shape
    total = _box(np.ones(idx.shape), R)
    ys, xs = np.mgrid[0:H, 0:W]
    rnd = hash01_grid(xs, ys, 917)
    for lad in LADDERS:
        ids = np.array([IX[n] for n in lad], dtype=idx.dtype)
        lut = np.full(256, -1, dtype=np.int16)
        lut[ids] = np.arange(len(ids), dtype=np.int16)
        li = lut[idx.astype(np.int64)]
        own = li >= 0
        sel = own & zone
        if np.count_nonzero(sel) < 64:
            continue
        cnt = _box(own.astype(np.float64), R_C)
        c = _box(np.where(own, li, 0).astype(np.float64), R_C) / np.maximum(cnt, 1.0)
        base = np.rint(c)
        sel &= _box(own.astype(np.float64), R) >= OWN_SHARE * total
        dev = li - base
        new = li.astype(np.float64)
        far = np.abs(dev) >= 2
        squeezed = np.rint(c + (li - c) * k)
        squeezed = np.where(np.abs(squeezed - base) < 1, base + np.sign(dev), squeezed)
        new = np.where(far, squeezed, new)
        nb = np.zeros(idx.shape, dtype=np.int16)
        pad = np.pad(idx, 1, mode="edge")
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if dx or dy:
                    nb += (pad[1 + dy:1 + dy + H, 1 + dx:1 + dx + W] == idx).astype(np.int16)
        speck = (np.abs(dev) == 1) & (nb <= 1) & (rnd < THIN)
        new = np.where(speck, base, new)
        new = np.clip(new, 0, len(ids) - 1).astype(np.int64)
        out[sel] = ids[new[sel]]
    return out


def squeeze_names(names: np.ndarray, k: float = K) -> np.ndarray:
    """The same on an array of colour names (None = transparent), the whole frame as the zone (the Valet's gears)."""
    names_l = [IX.get(n, 255) if n is not None else 255 for n in names.ravel()]
    idx = np.array(names_l, dtype=np.int64).reshape(names.shape)
    zone = idx != 255
    out = squeeze(np.where(zone, idx, 0), zone, k)
    inv = {v: n for n, v in IX.items()}
    res = np.empty(names.shape, dtype=object)
    flat_o, flat_z = out.ravel(), zone.ravel()
    res_f = res.ravel()
    for i in range(flat_o.size):
        res_f[i] = inv[int(flat_o[i])] if flat_z[i] else None
    return res_f.reshape(names.shape)


def apply(buf: np.ndarray, grid: list[list[str]], ts: int, meta: dict[str, Any]) -> np.ndarray:
    zone = _zone(buf, grid, ts, meta)
    if zone is None or not np.any(zone):
        return buf
    return squeeze(buf, zone).astype(buf.dtype)


def wrap_painter(painter: Any) -> None:
    """Calm the floor in a painted buffer before the footings are added (registry: wrapped before footings)."""
    if getattr(painter, "_lx_calm", False):
        return
    orig = painter.paint_buffer

    def paint_buffer(grid, ts=16, meta=None, organic_override=None):  # type: ignore[no-untyped-def]
        buf, ctx = orig(grid, ts=ts, meta=meta, organic_override=organic_override)
        if meta and not meta.get("_layer_paint"):
            buf = apply(buf, grid, ts, meta)
        return buf, ctx

    painter.paint_buffer = paint_buffer
    painter._lx_calm = True
