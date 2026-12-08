#!/usr/bin/env python3
"""D9 COLLECTORS (2026-12-07): the light on the snatcher (the Collector) and the chandelet, replacing the frog's
baked blue rim (warden_parts.rim) for these two kinds only.

Why (docs/fullgame/compete/work/BRIEF_D9_ART.md): with the night off the cast scored 4/10 on features, "the blue
edges first": the bright cool rim on the lit side stole the read from the faces and props. D7's steady rim and D8
FOEREAD outline every foe in code, so the sheet no longer needs its own bright edge. What it needs is the light moved
inward: muted clusters (plum, mauve, a stone peak or two) on the face and on a garment or prop fold, so the character
reads first, and FOEREAD (which lifts mid-tones fully and the dark mass only part way) brings them up in the night
while the body stays dark. Judged blind, pairwise: docs/fullgame/compete/work/D9_COLLECTORS.md.

- moon_plane(): the outermost lit pixel of the silhouette stays dark (void lifts to night only; on `warm` pixels, the
  head, one step up the dark ramp), and the pixel one in from it, top and left, is the lit plane, one step up
  (night -> dusk, dusk -> plum, plum -> mauve). Kinds whose material is cool (the chandelet's iron) pass their own
  maps (IRON_EDGE / IRON_BAND: the old cool sheen, but one pixel in, a lit plate rather than an outline).
- catch(): a highlight cluster placed by the part code (which knows where the face and the folds are), kept out of
  moon_plane by `keep`.
Only the 20 Last Light colours.
"""
from __future__ import annotations

STEP = {"void": "night", "deep": "night", "blue": "dusk", "sky": "plum"}          # the body: its dark mass stays dark
STEP_WARM = {"void": "night", "night": "dusk", "dusk": "plum", "deep": "dusk", "blue": "plum", "sky": "mauve"}
BAND = {"void": "night", "night": "dusk", "dusk": "plum", "deep": "plum", "blue": "plum", "plum": "mauve"}
IRON_EDGE = {"void": "night", "night": "deep", "dusk": "deep"}       # cool materials (iron, a magpie's sheen): edge dark
IRON_BAND = {"void": "night", "night": "deep", "dusk": "blue"}       # ... the cool sheen one pixel in, a lit plate


def moon_plane(cv, keep: set = frozenset(), warm: set = frozenset(), edge_map: dict | None = None,
               band_map: dict | None = None):
    """The baked rim moved inward (BRIEF_D9_ART: "move the baked blue lit-side rim inward as muted clusters"): the
    silhouette's outermost lit pixel stays dark (void lifts to night only), and the pixel one in from it, on the
    top and left, is the lit plane, one step up the dark ramp (night -> dusk, dusk -> plum, plum -> mauve). On
    `warm` pixels (the head) the edge itself lifts a step too. No blue. Returns a new canvas."""
    out = type(cv)(cv.w, cv.h)
    out.px = dict(cv.px)
    src = cv.px
    edge = {q for q in src if (q[0], q[1] - 1) not in src or (q[0] - 1, q[1]) not in src}
    for (x, y), c in src.items():
        if (x, y) in keep:
            continue
        if (x, y) in edge:
            out.px[(x, y)] = (STEP_WARM if (x, y) in warm else (edge_map or STEP)).get(c, c)
        elif (x, y - 1) in edge or (x - 1, y) in edge:
            out.px[(x, y)] = (band_map or BAND).get(c, c)
    return out


def catch(cv, keep: set, pts, cols) -> None:
    """A highlight cluster: pts[i] in cols[i] (or cols if one colour), only where the body already has a pixel."""
    if isinstance(cols, str):
        cols = [cols] * len(pts)
    for (x, y), c in zip(pts, cols):
        x, y = round(x), round(y)
        if (x, y) in cv.px:
            cv.px[(x, y)] = c
            keep.add((x, y))
