#!/usr/bin/env python3
"""D9 STAFF (2026-12-07): the Lamp Staff's and the Mantel Valet's light pass, in place of warden_parts.rim.

Why: warden_parts.rim (the Keeper's moon edge) turns every lit-side edge of a silhouette moon-blue and lays a deep
band inside it. On these thin, tall figures that bright cool contour was the brightest thing on the body, so it took
the read from the lamp, the gloves, the dial and the key (D8 FOEREAD: "the blue edges first", features 4/10 with the
night off). Here the light moves inward:
- the silhouette keeps a thin edge only where it needs one against a dark floor: the upward-facing edges of the
  head and shoulders take a muted cool `deep` (the Keeper's shoulder band, one step down); every other lit edge is
  lifted one value step in its own warm-dark ramp (void -> night, night -> dusk, dusk -> plum, plum -> mauve), never
  blue, and no inner band;
- the highlight goes into clusters drawn by the parts themselves (the lamp's glass, the collar and tie, a sleeve
  crease, the coat's back seam, the case's lacquer gleam, the plinth's step): those are `keep` pixels this pass skips.
Kept from warden_parts (read only): Canvas, the masks and `outline` (the lit-side void / night outline).
"""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from warden_parts import Canvas  # noqa: E402

STEP = {"void": "night", "night": "dusk", "dusk": "plum", "plum": "mauve", "deep": "dusk", "blue": "deep",
        "mauve": "mauve", "stone": "stone", "wine": "wine", "coral": "coral", "apricot": "apricot", "gold": "gold"}
TOP = {"void": "deep", "night": "deep", "dusk": "deep", "deep": "deep", "blue": "deep", "plum": "mauve",
       "mauve": "mauve", "stone": "stone"}


def rim_soft(cv: Canvas, keep: set = frozenset(), top_until: int = -1, quiet: set = frozenset(),
             step: dict | None = None, top: dict | None = None) -> Canvas:
    """The lit edge, moved inward. `top_until`: the last row (inclusive) where an upward-facing edge may take the cool
    `deep` silhouette edge (the head and shoulders); below it every lit edge only steps up its own ramp.
    `quiet`: pixels (thin limbs) whose side edges stay as drawn: on a 2 px leg any edge lift reads as a stripe.
    `step` / `top`: the kind's own maps (the clock keeps its lacquer case dark so the dial reads first)."""
    step = STEP if step is None else step
    top = TOP if top is None else top
    out = Canvas(cv.w, cv.h)
    out.px = dict(cv.px)
    src = cv.px
    for (x, y), c in src.items():
        if (x, y) in keep:
            continue
        up_open = (x, y - 1) not in src
        left_open = (x - 1, y) not in src
        if not (up_open or left_open):
            continue
        if up_open and y <= top_until:
            out.px[(x, y)] = top.get(c, c)
        elif (x, y) in quiet:
            if up_open:   # the top of a limb (a shoulder, a knee bend) still catches a little
                out.px[(x, y)] = step.get(c, c) if c == "void" else c
        else:
            out.px[(x, y)] = step.get(c, c)
    return out


def put_keep(cv: Canvas, keep: set, x, y, c: str, only_on: tuple | None = None) -> None:
    """Put a highlight pixel and protect it from the rim pass; `only_on`: draw it only over these colours (so a
    cluster never paints outside the shape it belongs to)."""
    x, y = round(x), round(y)
    cur = cv.get(x, y)
    if cur is None:
        return
    if only_on is not None and cur not in only_on:
        return
    cv.put(x, y, c)
    keep.add((x, y))
