#!/usr/bin/env python3
"""D9 (2026-12-07): the Doorman's and the tin footman's light moved inward.

Marwan after D7: foes are "too black ... their features should be made out, even in the dark"; D8 FOEREAD found the
sheets themselves score 4/10 on features with the night off, "the blue edges first": the Keeper rim
(warden_parts.rim) put the brightest pixels of each frame (blue, sky) on the silhouette's lit edge, where they pulled
the eye off the faces and props. This pass replaces that rim for the two kinds this session owns (warden, footman);
warden_parts.rim itself is untouched (two dozen other generators use it).

- The lit edge is only the moon on the TOPS of shapes, one muted step (void -> night, night -> dusk) on the body; the
  face's top edge takes the plum ramp (the brow catching the moon); a prop's top edge keeps a thin dim cool line
  (night -> deep), never blue or sky. Left-facing edges keep their colour: the code's steady rim and FOEREAD already
  outline foes in the game.
- The light that was on the edge goes inward as clusters on the face (a plum/mauve run one pixel under the brow's edge)
  and on whatever the parts mark as folds (garment creases, the umbrella's lit gore): see the part functions.
- `keep` pixels (eyes, the ember, the coal) are never touched.
"""
from __future__ import annotations

from warden_parts import Canvas

# One muted step for the moon on the top of a shape. Mid and light values stay: the face and props carry the read.
TOP_BODY = {"void": "night", "night": "dusk", "dusk": "plum", "deep": "dusk", "blue": "dusk", "sky": "plum"}
# The pixel under a lit top edge on the body: the top plane is two pixels deep (a lit plane, not a 1 px outline).
UNDER_BODY = {"void": "night", "night": "dusk"}
TOP_FACE = {"void": "night", "night": "dusk", "dusk": "plum", "plum": "mauve", "deep": "dusk", "blue": "plum",
            "sky": "mauve"}
TOP_PROP = {"void": "deep", "night": "deep", "deep": "blue", "sky": "blue"}   # the prop keeps a thin cool top: its silhouette needs it
# The prop's edge where it lies over the body (not the outer silhouette): one cool step.
PROP_OVER = {"void": "night", "night": "deep"}
# A soft top (wig, hair): only the darkest step.
SOFT_TOP = {"void": "night", "night": "dusk"}
# The cluster one pixel under a lit top edge, inside the face: the brow's roll.
UNDER_FACE = {"night": "dusk", "dusk": "plum", "plum": "mauve"}


def rim_d9(cv: Canvas, keep: set = frozenset(), face: set = frozenset(), prop: set = frozenset(),
           brow_w: int = 3, soft: set = frozenset()) -> Canvas:
    """The D9 lit edge (see the module doc). `face`/`prop`/`soft` are pixel sets in this canvas's space. `brow_w` =
    the longest run of face pixels under a lit top edge that also takes the under-edge cluster (short runs only: a
    cluster, never a band). `soft` pixels (a wig, hair) take only the darkest step on a top edge (no lit plane: blind
    r2 read a lit wig top as a traced edge)."""
    out = Canvas(cv.w, cv.h)
    out.px = dict(cv.px)
    src = cv.px
    tops = []
    for (x, y), c in src.items():
        if (x, y) in keep:
            continue
        if (x, y) in prop and (((x, y - 1) in src and (x, y - 1) not in prop) or
                               ((x - 1, y) in src and (x - 1, y) not in prop)):
            # the prop's top / left edge where it lies over the body: a dim cool line parts the prop from the body
            # (blind r1/r2: "the carried prop blends into the body")
            out.px[(x, y)] = PROP_OVER.get(c, c)
            continue
        if (x, y - 1) in src:
            continue
        if (x, y) in soft:
            out.px[(x, y)] = SOFT_TOP.get(c, c)
        elif (x, y) in face:
            out.px[(x, y)] = TOP_FACE.get(c, c)
            tops.append((x, y))
        elif (x, y) in prop:
            out.px[(x, y)] = TOP_PROP.get(c, c)
        else:
            out.px[(x, y)] = TOP_BODY.get(c, c)
            q = (x, y + 1)
            if q in src and q not in keep and q not in face and q not in prop and (x, y + 2) in src \
                    and ((x - 1, y) in src or (x + 1, y) in src):
                out.px[q] = UNDER_BODY.get(src[q], src[q])
    # under-edge clusters on the face: only on the left (lit) part of each top run, at most brow_w long
    runs: dict = {}
    for (x, y) in sorted(tops, key=lambda p: (p[1], p[0])):
        runs.setdefault(y, []).append(x)
    for y, xs in runs.items():
        start = None
        prev = None
        for x in xs + [None]:
            if x is not None and prev is not None and x == prev + 1:
                prev = x
                continue
            if start is not None:
                for xx in range(start, min(prev, start + brow_w - 1) + 1):
                    q = (xx, y + 1)
                    if q in src and q in face and q not in keep:
                        out.px[q] = UNDER_FACE.get(src[q], src[q])
            start = prev = x
    return out


# Plane mode (the frog, blind round 4): the silhouette pixel keeps its own cel shade (a bright cool edge is dulled), and
# the light sits one pixel in as a broad plane: 2 px deep under a top edge, 1 px inside a left edge. In the game
# FOEREAD lifts these mid-tones as lit planes ("clearer shoulder planes"); scattered 1 px clusters read as flecks.
EDGE_DULL = {"blue": "dusk", "sky": "plum", "deep": "dusk"}
PLANE = {"void": "night", "night": "dusk", "dusk": "plum", "deep": "plum", "blue": "plum", "sky": "mauve"}
PLANE_FACE = {"void": "night", "night": "dusk", "dusk": "plum", "plum": "mauve", "deep": "plum", "blue": "plum",
              "sky": "mauve"}


def planes_d9(cv: Canvas, keep: set = frozenset(), face: set = frozenset(), prop: set = frozenset()) -> Canvas:
    """The lit edge as inset planes (see above); the prop keeps its thin cool top and its line over the body."""
    out = Canvas(cv.w, cv.h)
    out.px = dict(cv.px)
    src = cv.px

    def edge(q) -> bool:
        return q in src and ((q[0], q[1] - 1) not in src or (q[0] - 1, q[1]) not in src)

    for (x, y), c in src.items():
        if (x, y) in keep:
            continue
        if (x, y) in prop:
            if (x, y - 1) not in src:
                out.px[(x, y)] = TOP_PROP.get(c, c)
            elif ((x, y - 1) not in prop) or ((x - 1, y) in src and (x - 1, y) not in prop):
                out.px[(x, y)] = PROP_OVER.get(c, c)
            continue
        if edge((x, y)):
            out.px[(x, y)] = EDGE_DULL.get(c, c)
            continue
        top2 = (x, y - 1) in src and (x, y - 2) not in src
        top3 = (x, y - 1) in src and (x, y - 2) in src and (x, y - 3) not in src
        left2 = (x - 1, y) in src and (x - 2, y) not in src
        if top2 or top3 or left2:
            m = PLANE_FACE if (x, y) in face else PLANE
            # the plane only over dark mass: mid and light pixels (face, belly, trims) keep their own drawing
            if c in ("void", "night", "deep", "blue", "sky") or ((x, y) in face and c == "dusk"):
                out.px[(x, y)] = m.get(c, c)
    return out


# Plum rim mode (the frog, round 6): the Keeper rim's own geometry (the lit edge, a band inside it on the dark mass) in
# the muted plum FOEREAD turns it into outdoors at night (rim_to ~#784a80), never blue: in the lantern's light the art
# shows the same lit planes the night shows, not a blue outline.
RIM_PLUM = {"void": "dusk", "night": "dusk", "dusk": "plum", "deep": "plum", "blue": "plum", "sky": "mauve",
            "plum": "mauve", "wine": "mauve", "mauve": "stone"}
BAND_PLUM = {"night": "dusk", "void": "night"}


def rim_plum(cv: Canvas, keep: set = frozenset(), prop: set = frozenset()) -> Canvas:
    """warden_parts.rim's geometry, plum instead of blue; the prop's top keeps its thin cool line (TOP_PROP)."""
    out = Canvas(cv.w, cv.h)
    out.px = dict(cv.px)
    src = cv.px
    for (x, y), c in src.items():
        if (x, y) in keep:
            continue
        if (x, y) in prop and (x, y - 1) not in src:
            out.px[(x, y)] = TOP_PROP.get(c, c)
        elif (x - 1, y) not in src or (x, y - 1) not in src:
            out.px[(x, y)] = RIM_PLUM.get(c, c)
        elif ((x - 2, y) not in src or (x, y - 2) not in src) and c in ("void", "night"):
            out.px[(x, y)] = BAND_PLUM[c]
    return out


def region(before: dict, after: dict) -> set:
    """The pixels a part wrote (changed or new) between two snapshots of a canvas."""
    return {k for k, v in after.items() if before.get(k) != v}
