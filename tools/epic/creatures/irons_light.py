#!/usr/bin/env python3
"""D9 IRONS (2026-12-07): the light pass shared by the Pincushion (thornhog) and the Grate Hound (firedog).

Why (BRIEF_D9_ART, after D8 FOEREAD): with the night off the art scored 4/10 on features, "the blue edges first": the
Keeper rim from warden_parts.rim turned every lit silhouette pixel moon-blue (void -> deep, night/dusk -> blue) and that
outline was the brightest thing on the body, so the eye went to the edge instead of the faces and props. D7's steady
rim and FOEREAD already outline every foe in code, so the sheets no longer need to.

`rim_soft` replaces `rim` for these two kinds: the lit edge takes ONE muted step (void -> night, night -> dusk, the
light end unchanged), and a thin cool edge (deep) is kept only where the silhouette is a 1-2 px stroke (legs, the
poker, a pin), where a muted step would lose the shape. The light that left the edge comes back inward, by hand, as
small muted highlight clusters on the face, the eyes and one fold or prop per pose (`gleam`, `cluster`): see the
kinds' parts and pose files. Never a new colour: only the 20 (plum, mauve, stone as the brightest 1 px glint).
"""
from __future__ import annotations

SOFT = {"void": "night", "night": "dusk", "dusk": "dusk", "deep": "deep", "blue": "deep", "sky": "blue",
        "plum": "mauve", "wine": "wine", "mauve": "stone"}   # the dark mass a muted step; faces and felt one brighter
THIN_EDGE = {"void": "deep", "night": "deep", "dusk": "deep", "deep": "deep", "plum": "plum", "blue": "deep"}
# The hound lives indoors on plum brick (kitchen, study): a plum or dusk edge on its stick legs sank into the floor
# (blind round 4), so strokes keep a 1 px deep (dark navy, not the old bright blue) edge; FOEREAD mutes it in the night.
IRON_EDGE = {"void": "deep", "night": "deep", "dusk": "deep", "deep": "deep", "blue": "deep", "plum": "plum"}


def _thin(src: dict, x: int, y: int) -> bool:
    """A pixel on a 1-2 px stroke: few body pixels in its 5x5 neighbourhood, or no body two steps away on both
    sides across one axis."""
    n = sum(1 for dy in range(-2, 3) for dx in range(-2, 3) if (x + dx, y + dy) in src)
    if n <= 9:
        return True
    across_x = ((x - 2, y) not in src and (x + 2, y) not in src) or ((x - 1, y) not in src and (x + 2, y) not in src)
    across_y = ((x, y - 2) not in src and (x, y + 2) not in src) or ((x, y - 1) not in src and (x, y + 2) not in src)
    return across_x or across_y


def rim_soft(cv, keep=frozenset(), thin_edge=True):
    """The lit silhouette edge (top / left open) one muted step up; a thin edge only on strokes (`thin_edge`: True =
    the cool THIN_EDGE, a dict = that map, False = none). `keep` pixels keep their colour. Returns a new canvas of the
    same class."""
    thin_map = THIN_EDGE if thin_edge is True else (thin_edge or None)
    out = type(cv)(cv.w, cv.h)
    out.px = dict(cv.px)
    src = cv.px
    for (x, y), c in src.items():
        if (x, y) in keep:
            continue
        if (x - 1, y) not in src or (x, y - 1) not in src:
            if thin_map and _thin(src, x, y):
                out.px[(x, y)] = thin_map.get(c, c)
            else:
                out.px[(x, y)] = SOFT.get(c, c)
    return out


def cluster(put, body, pts, cols) -> None:
    """Stamp highlight pixels `pts` (absolute) with colours `cols` (one per point, or one for all), only on `body`
    pixels (a set, or None for anywhere). `put(x, y, c)` draws and keeps the pixel."""
    if isinstance(cols, str):
        cols = [cols] * len(pts)
    for (x, y), c in zip(pts, cols):
        q = (round(x), round(y))
        if body is None or q in body:
            put(q[0], q[1], c)


def gleam(put, body, cx: float, cy: float, rx: float, ry: float, inset: float = 2.2, a0: float = 200.0,
          a1: float = 250.0, core: float = 222.0, col: str = "plum", hot: str = "mauve", step: float = 7.0) -> list:
    """A sheen arc `inset` px inside an ellipse's lit (upper-left) edge, from angle a0 to a1 (degrees, 0 = east,
    90 = south): `col` pixels, the one nearest `core` in `hot`. Only on body pixels. Returns the points drawn."""
    import math
    pts, seen = [], set()
    a = a0
    while a <= a1 + 0.01:
        r = math.radians(a)
        q = (round(cx + math.cos(r) * (rx - inset)), round(cy + math.sin(r) * (ry - inset)))
        if q not in seen and (body is None or q in body):
            seen.add(q)
            pts.append((q, a))
        a += step
    if not pts:
        return []
    best = min(pts, key=lambda t: abs(t[1] - core))[0]
    for (q, _) in pts:
        put(q[0], q[1], hot if q == best else col)
    return [q for (q, _) in pts]


# Soft highlight patches (dx, dy, colour) about a centre: the core one step brighter than its ring, so the light sits
# on the form like a sheen, not a drawn line. Velvet: a plum spot with one mauve fleck. Iron: a narrow glint.
SHEEN = [(-1, -1, "dusk"), (0, -1, "plum"), (1, -1, "dusk"), (-2, 0, "dusk"), (-1, 0, "plum"), (0, 0, "mauve"),
          (1, 0, "plum"), (2, 0, "dusk"), (-1, 1, "dusk"), (0, 1, "plum"), (1, 1, "dusk")]
SHEEN_S = [(0, -1, "dusk"), (-1, 0, "dusk"), (0, 0, "plum"), (1, 0, "dusk"), (0, 1, "dusk")]


def patch(put, body, x: float, y: float, tpl) -> None:
    """Stamp a highlight template at (x, y), only on body pixels (None = anywhere)."""
    x, y = round(x), round(y)
    for (dx, dy, c) in tpl:
        q = (x + dx, y + dy)
        if body is None or q in body:
            put(q[0], q[1], c)


def form_light(cv, body, cx: float, cy: float, rx: float, ry: float, thr: float = 0.40, frm: str = "night",
               to: str = "dusk", keep=None, lx: float = -0.62, ly: float = -0.78) -> None:
    """The broad lit plane the rim's light moves into: body pixels of colour `frm` whose position on the ellipse
    faces the moon (from the upper left, (lx, ly)) more than `thr` turn `to`, so a dome reads as turned form (lit
    plane, mid, shadow) instead of a black disc with a bright outline."""
    for (x, y) in body:
        if cv.get(x, y) != frm:
            continue
        u, v = (x + 0.5 - cx) / max(rx, 1.0), (y + 0.5 - cy) / max(ry, 1.0)
        if u * lx + v * ly > thr:
            cv.put(x, y, to)
            if keep is not None:
                keep.add((x, y))
