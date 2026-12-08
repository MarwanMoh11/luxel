"""The workshop dial's two props (D4J, 2026-12-04; ART_CONTRACT C in docs/fullgame/compete/work/D4J_VALET.md):

- `dial_cog` (32x32, 8 frames, anchor centre): the cog turning in an open well, seen from above, lit from BELOW: the
  works under the floor glow (apricot, cream at the hottest), the cog is a dark iron silhouette against it (night
  body, plum where the glow catches its edges), the light showing through its spoke windows and between its teeth.
  Eight teeth, so eight frames of 5.6 degrees turn it smoothly round one tooth (a loop): it reads the same at any ring
  angle. Warm but never coral or gold (BOSS-9: those are the tells' colours).
- `dial_hatch` (24x16, 4 frames, anchor centre): the footmen's lift hatch in the bays: shut (a riveted iron trap in a
  dark-brass frame), crack (the leaves part on a dark slot), open (leaves folded back, the shaft dark), lift up (the
  lift's plate at floor level, where the footman stands).
Pixels: the 20 Last Light colours, fully opaque or clear.
"""
from __future__ import annotations

import math

from PIL import Image

from .draw_kit import PCanvas


def dial_cog(i: int) -> Image.Image:
    W = H = 32
    cx = cy = 16.0
    rot = i * (math.tau / 8.0) / 8.0                      # 8 frames per tooth (45 degrees): a seamless loop
    teeth = 8
    px: dict = {}
    for y in range(H):
        for x in range(W):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            r = math.hypot(dx, dy)
            if r >= 15.6:
                continue
            a = math.atan2(dy, dx) - rot
            bay = (x & 1) ^ (y & 1)                        # the glow's fall-off: a 2x2 checker, world-steady
            if r < 3.6:
                glow = "cream"
            elif r < 12.8:
                glow = "apricot"
            elif r < 14.4:
                glow = "apricot" if bay else "wine"
            else:
                glow = "wine" if bay else "plum"
            col = glow
            tooth = math.cos(a * teeth) > 0.05
            if r < 10.2 or (r < 13.0 and tooth):
                col = "night"
                if 3.4 < r < 6.6 and abs(math.sin(2.0 * a)) >= 0.34:
                    col = glow                             # the spoke windows: the light through the cog
                if r < 3.0:
                    col = "dusk"                           # the arbor
                if r < 1.2:
                    col = "void"
            px[(x, y)] = col
    c = PCanvas(W, H)
    for (x, y), col in px.items():
        r = math.hypot(x + 0.5 - cx, y + 0.5 - cy)
        if col == "night" and r > 9.4 and any(px.get(n) in ("apricot", "cream")
                                              for n in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))):
            col = "plum"                                   # the glow catching the teeth's edges (the rim stays black)
        c.set(x, y, col)
    return c.finalize(W, H, do_outline=False, do_rim=False, align_bottom=0)


def dial_hatch(i: int) -> Image.Image:
    """0 shut, 1 crack, 2 open, 3 lift up."""
    W, H = 24, 16
    c = PCanvas(W, H)
    # the frame (dark brass), sunk in the floor
    c.rect(1, 1, 22, 14, "night")
    c.hline(1, 22, 1, "mauve")
    c.vline(1, 1, 14, "mauve")
    c.hline(1, 22, 14, "void")
    c.vline(22, 1, 14, "void")
    for (x, y) in ((2, 2), (21, 2), (2, 13), (21, 13)):
        c.set(x, y, "stone")                                     # the frame's corner rivets
    x0, x1, y0, y1 = 3, 20, 3, 12                                 # the opening
    if i == 0 or i == 1:
        gap = 0 if i == 0 else 2
        mid = (x0 + x1) // 2
        for side, (a, b) in enumerate(((x0, mid - gap // 2), (mid + 1 + (gap + 1) // 2 - 1, x1))):
            c.rect(a, y0, b - a + 1, y1 - y0 + 1, "dusk")
            for yy in range(y0 + 1, y1, 3):
                c.hline(a, b, yy, "night")                       # tread ribs
            c.hline(a, b, y0, "plum")
            c.set(a + 1 if side == 0 else b - 1, y0 + 2, "stone")  # hinge rivets
            c.set(a + 1 if side == 0 else b - 1, y1 - 2, "stone")
        if gap:   # the slot: black, its two leaf edges lit (agy: crack must not look like shut)
            c.rect(mid - gap // 2 + 1, y0, gap, y1 - y0 + 1, "void")
            c.vline(mid - gap // 2, y0, y1, "mauve")
            c.vline(mid - gap // 2 + gap + 1, y0, y1, "plum")
        else:
            c.vline(mid, y0, y1, "void")                          # the split between the leaves
            c.vline(mid + 1, y0, y1, "night")
    else:
        c.rect(x0, y0, x1 - x0 + 1, y1 - y0 + 1, "void")          # the shaft
        c.vline(x0, y0, y1, "dusk")                               # leaves folded back against the frame
        c.vline(x1, y0, y1, "dusk")
        c.set(x0, y0, "plum")
        c.set(x1, y0, "plum")
        if i == 2:   # the shaft's far wall seen from above (lit), then the dark; the lift far down
            c.hline(x0 + 1, x1 - 1, y0, "plum")
            c.hline(x0 + 1, x1 - 1, y0 + 1, "dusk")
            c.hline(x0 + 1, x1 - 1, y0 + 2, "night")
            c.hline(x0 + 4, x1 - 4, y1 - 1, "night")
        else:
            c.rect(x0 + 1, y0 + 1, x1 - x0 - 1, y1 - y0 - 1, "dusk")   # the lift's plate at floor level
            for yy in range(y0 + 2, y1, 3):
                c.hline(x0 + 1, x1 - 1, yy, "night")
            c.hline(x0 + 1, x1 - 1, y0 + 1, "mauve")
            c.set(x0 + 2, y1 - 1, "stone")
            c.set(x1 - 2, y1 - 1, "stone")
    return c.finalize(W, H, do_outline=False, do_rim=False, align_bottom=0)
