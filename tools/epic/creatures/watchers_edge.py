#!/usr/bin/env python3
"""The Watchers' edge (D9, 2026-12-07): the owl's and the Sermon Bird's silhouette pass, replacing warden_parts.rim.

D8 FOEREAD found the art itself reads "the blue edges first" (night off, features 4/10): the Doorman's rim turned every
lit-side edge pixel moon-blue or sky and laid a deep band inside it, so the brightest thing on a dark foe was its
outline. Here the lit edge stays the material's own colour, only a step up where the material is the body's darkest
(void -> night, night -> dusk): a muted lit plane, no blue, no inner band. The read is carried inward instead, by the
highlight clusters each kind draws on its face, eyes and one fold per pose (plum, mauve, rose). In the game the code
outlines foes anyway (D7's steady rim, FOEREAD's lift). Kept in its own file so a change to the Doorman's shared rim
can't move these two sheets.
"""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from warden_parts import Canvas  # noqa: E402

# lit-side silhouette edge: the darkest body colours lift one muted step; everything else keeps its own colour
LIFT = {"void": "night", "night": "dusk", "blue": "deep", "sky": "blue"}


def edge(cv: Canvas, keep: set = frozenset(), lift: dict = LIFT) -> Canvas:
    """The lit edge (open to the top or the left) a muted step up, never blue; `keep` pixels untouched."""
    out = Canvas(cv.w, cv.h)
    out.px = dict(cv.px)
    src = cv.px
    for (x, y), c in src.items():
        if (x, y) in keep:
            continue
        if (x - 1, y) not in src or (x, y - 1) not in src:
            out.px[(x, y)] = lift.get(c, c)
    return out


def outline(cv: Canvas) -> Canvas:
    """A 1 px dark outline outside the silhouette: void on the shadow side (right, bottom), night on the lit side."""
    out = Canvas(cv.w, cv.h)
    out.px = dict(cv.px)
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


def cluster(cv: Canvas, pts, inside: set = None, only=None) -> None:
    """A highlight cluster: (x, y, colour) points, each drawn only on the shape (`inside`) and only over the colours
    in `only` (so a cluster never paints over an eye, the gilt or the ember)."""
    for (x, y, c) in pts:
        q = (round(x), round(y))
        if inside is not None and q not in inside:
            continue
        if only is not None and cv.px.get(q) not in only:
            continue
        cv.put(q[0], q[1], c)


def crescent(cv: Canvas, mask: set, cx: float, cy: float, cols=("plum", "dusk"), only=None, deg: float = 50.0) -> None:
    """The rim moved inward: a soft lit crescent one pixel inside the upper-left edge of a round form (centre cx, cy),
    the first colour where it faces the moon (up-left) within `deg`, the second a little further round. Drawn only
    over `only` colours when given (never over an eye, the gilt or a light)."""
    import math
    edge_px = {q for q in mask if (q[0] - 1, q[1]) not in mask or (q[0], q[1] - 1) not in mask}
    ring = {q for q in mask - edge_px if (q[0] - 1, q[1]) in edge_px or (q[0], q[1] - 1) in edge_px}
    for (x, y) in ring:
        a = math.degrees(math.atan2(y + 0.5 - cy, x + 0.5 - cx))      # -135 = up-left
        off = abs(((a + 135.0) + 180.0) % 360.0 - 180.0)
        if off <= deg:
            c = cols[0]
        elif off <= deg * 1.7 and len(cols) > 1:
            c = cols[1]
        else:
            continue
        if only is not None and cv.px.get((x, y)) not in only:
            continue
        cv.put(x, y, c)
