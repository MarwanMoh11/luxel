#!/usr/bin/env python3
"""The Chandelier's battle damage, hurt poses and hit impact (D3, 2026-12-03; night look and clean-up D4C N4, 2026-12-04:
docs/fullgame/compete/work/D4C_N4.md).

Damage levels follow its real fight (luxel/bosses/chandelier/chandelier_hurt.gd picks the sheet):
  0  four guy chains (chandelier.png)
  1  three chains (one snapped, or a right verdict: the vault's chain was cut)      chandelier_d1
  2  two chains (the blackout stage)                                                 chandelier_d2
  3  one chain                                                                        chandelier_d3
  4  the king chain alone                                                             chandelier_d4
  5  fallen (the king chain shattered)                                                chandelier_d5
A few bold changes per level, each kept by the next (D4E: drawn by chandelier_parts): an arm broken off at the elbow
(a missing piece in the silhouette), a snapped chain end on the crown, a candle put out (a dimmer light), the dust
sheet torn (its left flap at 2, the hood off its head at 4: the bare iron skull under it), a rib split over the
heart (its glow in the gap) at 3, a crown tine snapped at 4, then fallen with the tail gone and its wax pooled.
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from creature import ART_BOSSES, PixelBuf, assert_palette_clean  # noqa: E402

LEVELS = 5
# Per arm, the level at which it is broken off / its candle goes out (99 = never). Front arms (back view mirrors):
# 0 low-left, 1 low-right, 2 upper-left, 3 upper-right, 4 mid-left, 5 mid-right.
_FRONT = [
    {"off": 4, "snuff": 99},
    {"off": 1, "snuff": 99},
    {"off": 2, "snuff": 99},
    {"off": 99, "snuff": 3},
    {"off": 99, "snuff": 2},
    {"off": 99, "snuff": 1},   # D4E: put out at 1, so the first step darkens her whole right side at a glance
]
_BACK_ORDER = [1, 0, 3, 2, 5, 4]
# Side arms: 0 low-back, 1 front-right, 2 upper-right, 3 low-left.
_SIDE = [
    {"off": 3, "snuff": 99},
    {"off": 1, "snuff": 99},
    {"off": 99, "snuff": 4},
    {"off": 99, "snuff": 2},
]
LIST = [0.0, 3.0, 5.0, 7.0, 9.0, 0.0] # it hangs more and more askew as the guy chains part (degrees, side view)


def arm_damage(direction: str, idx: int, level: int) -> dict | None:
    """None at level 0 (a whole arm); else {"off", "snuff"} at this level. Fallen (5): every candle is out."""
    if level <= 0:
        return None
    if direction == "side":
        spec = _SIDE[idx]
    elif direction == "back":
        spec = _FRONT[_BACK_ORDER[idx]]
    else:
        spec = _FRONT[idx]
    return {"off": level >= spec["off"], "snuff": level >= spec["snuff"] or level >= 5}


# ---- hurt poses ----------------------------------------------------------------------------------------------------
# A landed blow: it lurches on its chain (about the crown), swings back and settles; the flames lean one way then the
# other. ~0.28 s, never during a tell or commit (the brain's call). One mark: the heart flares on the blow.
HURT_MS = [75.0, 55.0, 65.0, 85.0] # f0 outlasts hit_react's white flash (0.045-0.075 s), so the blow pose is seen
HURT = {
    "tilt": [-15.0, 10.0, -5.0, 2.0], "sway": [-5.0, 4.0, -1.5, 0.5], "hover": [2.0, -1.0, 0.5, 0.0], "bob": [2.0, -1.0, 1.0, 0.0],
    "trail": [-1.0, 1.0, -0.5, 0.2], "sq": [(1.07, 0.94), (0.97, 1.03), (1.02, 0.99), (1.0, 1.0)],
    "rattle": [2.0, -1.0, 1.0, 0.0],
}


def hurt_fx(fi: int, direction: str, fx_front: PixelBuf, fx_back: PixelBuf, cx: float, cy: float, lit: bool, level: int) -> None:
    """The struck wax heart flares on the blow (frame 0 only)."""
    if fi == 0:
        fx_front.star4(cx + (2.0 if direction == "side" else 0.0), cy - 3.5, 2, "cream", "gold")


# ---- body wounds (drawn by chandelier_parts per level: the torn sheet, the split rib, the dented crown, the lost tail) --

def _links(cv, pts) -> None:
    """A short run of chain: alternating dark links with a stone glint on every other one."""
    for k, (x, y) in enumerate(pts):
        cv.put(x, y, "night" if k % 2 else "dusk")
        if k % 2 == 0:
            cv.put(x - 1, y, "void")
    if pts:
        cv.put(pts[0][0], pts[0][1], "stone")


def draw_crown_damage(cv, cx: float, cy: float, level: int, staggered: bool) -> None:
    """A snapped chain end dangling from the crown ring per level (one at 1-2, two at 3+), or the one that just
    snapped while it drops (stagger)."""
    ry = round(cy - 26.5)
    x = round(cx)
    if staggered or level >= 1:
        _links(cv, [(x + 2, ry + 1), (x + 3, ry + 2), (x + 3, ry + 3), (x + 4, ry + 4), (x + 4, ry + 5)])
    if level >= 3 and not staggered:
        _links(cv, [(x - 2, ry + 1), (x - 3, ry + 2), (x - 4, ry + 3), (x - 4, ry + 4)])


def draw_fallen_pool(cv, cx: float, base_y: float) -> None:
    """Level 5: the wax that ran out of it, pooled under the fallen frame (dull: its light went into the heart)."""
    from warden_parts import m_ell
    cv.fill(m_ell(cx, base_y, 17.0, 2.6), "plum")
    cv.fill(m_ell(cx - 3.0, base_y - 0.5, 9.0, 1.4), "wine")
    cv.fill(m_ell(cx + 8.0, base_y + 0.5, 3.0, 1.0), "dusk")


# ---- the impact at the contact point -------------------------------------------------------------------------------
IMPACT_FRAME = 40
IMPACT_MS = [35.0, 40.0, 45.0, 50.0, 60.0, 70.0]


def _impact_frame(fi: int) -> Image.Image:
    """Night look: a short warm flash, a broken gold ring, and three drops of its stolen wax-light knocked loose that
    fall and dim (gold -> apricot -> coral -> wine). Faces right (the blow came from the left); mirrored in game."""
    b = PixelBuf(IMPACT_FRAME, IMPACT_FRAME)
    c = IMPACT_FRAME / 2.0
    t = float(fi)
    if fi == 0:
        b.star4(c, c, 2, "cream", "gold")
    elif fi in (1, 2):
        r = 4.0 + 3.0 * t
        for k in range(16):
            if k % 4 == 3:
                continue
            a = k * math.tau / 16
            b.set(c + math.cos(a) * r, c + math.sin(a) * r * 0.8, "gold" if fi == 1 else "apricot", protect=True)
    fade = ("gold", "gold", "apricot", "coral", "wine", "wine")
    for k, (vx, vy) in enumerate(((2.6, -2.2), (3.4, -0.6), (1.4, -3.0))):
        if fi == 0 or (fi == 5 and k != 0):
            continue
        x = c + vx * t * 1.5
        y = c + vy * t + 0.9 * t * t
        b.set(x, y, fade[fi], protect=True)
        if fi <= 2:
            b.set(x, y - 1.0, "cream" if fi == 1 else "gold", protect=True)
    return b.to_image()


def export_impact() -> Path:
    n = len(IMPACT_MS)
    sheet = Image.new("RGBA", (IMPACT_FRAME * n, IMPACT_FRAME), (0, 0, 0, 0))
    for fi in range(n):
        sheet.alpha_composite(_impact_frame(fi), (fi * IMPACT_FRAME, 0))
    assert_palette_clean(sheet, "chandelier_impact")
    png = ART_BOSSES / "chandelier_impact.png"
    sheet.save(png)
    (ART_BOSSES / "chandelier_impact.json").write_text(json.dumps({
        "id": "chandelier_impact", "sheet": "chandelier_impact.png", "frame": [IMPACT_FRAME, IMPACT_FRAME],
        "centre": [IMPACT_FRAME // 2, IMPACT_FRAME // 2], "frames": n, "ms": IMPACT_MS,
        "faces": "right (the blow comes from the left); mirror when it comes from the right",
    }, indent=1) + "\n")
    print(f"[creature] chandelier_impact: {sheet.width}x{sheet.height}")
    return png
