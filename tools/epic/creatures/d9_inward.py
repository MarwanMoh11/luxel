#!/usr/bin/env python3
"""D9 (2026-12-07): the lit edge moved inward, for the Clockwork Valet and the wax waltzers (session VALET).

Marwan after D7: foes are "too black ... their features should be made out, even in the dark". D8 FOEREAD found the
sheets cap the read: their baked moon-blue lit-side rim (warden_parts.rim) is the brightest thing on the body and pulls
the eye from the faces and props. Here the silhouette's lit edge is only one muted step up its own material (void to
night, night to dusk: no blue), the inner deep band is gone, and the light the rim used to carry is put
back INSIDE the figure by each kind's parts as small highlight clusters (faces, folds, props). D7's steady rim and
FOEREAD outline foes in code, so the sheets need no bright edge of their own.

Kept local (copies, not imports) so the other D9 sessions editing warden_parts.py / chandelet_parts.py can't change
these two kinds: `outline` (as warden_parts.outline) and `flame` (as chandelet_parts.flame, the house's candle flame).
"""
from __future__ import annotations

import math

# one muted step up the material on the silhouette's lit edge (top, left), up to dusk: a shape's own cel-shaded lit
# edge (dusk on the coats) stays as it is, so nothing is stepped twice. Lighter materials keep their own colour: their
# highlight is drawn inside the shape by the parts, not on its edge. Blues step to the violet of the same value.
STEP = {"void": "night", "night": "dusk", "deep": "dusk", "blue": "plum", "sky": "mauve"}


# D9 round 2 (two blind reads disagreed: Codex picked the quiet edge for natural features, agy picked the old blue edge
# because a cool edge parts a dark-violet body from the purple Manor floors, as FOEREAD found): the silhouette's lit edge
# is ONE muted cool step, deep navy (luma ~57, about the body's own value: the old rim was blue / sky, 100-160, the
# brightest thing on the figure), with no inner band, so it separates hue from the floor while the features stay brighter.
STEP_COOL = {"void": "deep", "night": "deep", "dusk": "deep", "blue": "deep", "sky": "deep"}


# top-facing edges only (moonlight from above): one more step, for a figure the code doesn't outline (the Valet: bosses
# take no D7 steady rim), so his shoulders, hat and tray tops part him from a dark floor without a side outline
STEP_TOP = {**STEP, "dusk": "plum"}


def inward_rim(cv, keep=frozenset(), step=STEP, top=None):
    """The lit edge, quiet: each top/left edge pixel one step up its material (never blue); no inner band. `top`:
    a stronger step for the pixels whose top neighbour is empty (the moon from above)."""
    out = type(cv)(cv.w, cv.h)
    out.px = dict(cv.px)
    if hasattr(cv, "keep"):
        out.keep = set(cv.keep)
    src = cv.px
    for (x, y), c in src.items():
        if (x, y) in keep:
            continue
        if top is not None and (x, y - 1) not in src:
            out.px[(x, y)] = top.get(c, c)
        elif (x - 1, y) not in src or (x, y - 1) not in src:
            out.px[(x, y)] = step.get(c, c)
    return out


def outline(cv):
    """Lit-side outline (as warden_parts.outline): void on the shadow side (right, bottom), night on the lit side."""
    out = type(cv)(cv.w, cv.h)
    out.px = dict(cv.px)
    if hasattr(cv, "keep"):
        out.keep = set(cv.keep)
    src = cv.px
    for y in range(cv.h):
        for x in range(cv.w):
            if (x, y) in src:
                continue
            if (x - 1, y) in src or (x, y - 1) in src:
                out.px[(x, y)] = "void"
            elif (x + 1, y) in src or (x, y + 1) in src:
                out.px[(x, y)] = "night"
    return out


def flame(fx, x: float, y: float, size: float, stream=(0.0, 0.0), smoke: float = -1.0, seed: int = 0) -> None:
    """A candle flame standing on the wick at (x, y) (as chandelet_parts.flame). 0 = out (smoke), < 0.45 an ember,
    1 lit, >= 1.7 flared."""
    x, y = round(x), round(y)
    sdx, sdy = stream
    if size <= 0.05:
        if smoke >= 0:
            for i in range(3):
                t = (smoke + i / 3.0) % 1.0
                sx_ = x + round(math.sin((t + seed * 0.37) * 6.0) * 1.2 + sdx * t * 2)
                sy_ = y - 1 - round(t * 6.0)
                fx.put(sx_, sy_, "stone" if t < 0.2 else ("mauve" if t < 0.55 else "dusk"))
        return
    if size < 0.45:
        fx.put(x, y - 1, "coral")
        if size > 0.25:
            fx.put(x, y - 2, "wine")
        return
    hgt = 2 + (1 if size >= 1.25 else 0) + (1 if size >= 1.7 else 0)
    hgt = max(1, hgt + round(-sdy))
    cols = ["apricot", "cream"] if hgt == 2 else (["apricot", "gold", "cream"] if hgt == 3 else
                                                  ["coral", "apricot", "gold", "cream"] + ["gold"] * (hgt - 4))
    if hgt == 1:
        cols = ["apricot"]
    for i in range(hgt):
        ox = round(sdx * (i / max(1, hgt - 1)))
        fx.put(x + ox, y - 1 - i, cols[min(i, len(cols) - 1)])
    if size >= 1.7:
        fx.put(x - 1, y - 1, "coral")
        fx.put(x + 1, y - 1, "coral")
        fx.put(x - 1, y - 2, "apricot")
        fx.put(x + 1, y - 2, "apricot")


def put_in(cv, mask_px, x, y, c) -> None:
    """Put a highlight only where the figure already has a pixel (never grows the silhouette)."""
    q = (round(x), round(y))
    if q in mask_px:
        cv.px[q] = c
