#!/usr/bin/env python3
"""The Lamp Staff's heads, hand-placed pixel by pixel at the final size (lamp_butler_parts.py draws the rest).

garden  a storm lantern worn as a head: a bail ring, a vent cap, a domed top, a brass band with two rivets, and a
        cage of two bars over the dark where a face should be; the light sits low inside and spills out under the lip
hall    a pleated lampshade: a finial, the pleats, a fringe whose gaps let the light out, the glow under the rim
From behind both are closed: the garden lamp has a hatch with a latch and its vent leaks light; the shade a seam.
Legend: n night, d dusk, p plum, m mauve, s stone, v void, q smoked glass (night: no face shows through it),
g the light's core, a its warm ring, w the inside of the hood lit (wine), f a fringe drop (mauve / dusk),
l a gap in the fringe (light), h vent light, k a dusk pleat line. '.' is empty.
Edges are drawn plum / dusk (the rim pass turns them mauve / blue like the Keeper's bell); mauve only inside.
D9: the rim pass is staff_light.rim_soft (plum -> mauve, dusk -> deep on the top, plum on the left), and the glass
streak (i, j) is mauve / stone, not sky.
"""
from __future__ import annotations

# (map rows, (x, y) of the neck under it: where it sits on the collar, (x, y) of the light's core)
HOODS = {
    ("garden", "front"): ([
        "....ndn....",
        "....pdd....",
        "..ppppppd..",
        ".pmmpppppd.",
        "..spppppd..",
        "..pqqqqqd..",
        "..piqqqqd..",
        "..pqjgqqd..",
        "..pqyayqd..",
        ".ppdwwwdd..",
        "....dpd....",
    ], (5, 11), (5, 7)),
    ("garden", "back"): ([
        "....ndn....",
        "....hdd....",
        "..ppppppd..",
        ".pmmpppppd.",
        "..spppppd..",
        "..pdwwwdd..",
        "..pdnnnwd..",
        "..pdnnnsd..",
        "..pdwwwwd..",
        ".ppddddddd.",
        "....dpd....",
    ], (5, 11), (5, 7)),
    ("garden", "side"): ([
        "...ndn...",
        "...pdd...",
        ".pppppd..",
        "pmmpppppd",
        ".spppppd.",
        ".pqqqqqd.",
        ".piqqqqd.",
        ".pqjqgqd.",
        ".pqqyayd.",
        "ppddwwwdd",
        "...dpd...",
    ], (4, 11), (6, 7)),
    ("hall", "front"): ([
        "......s......",
        "......d......",
        "...ppppkddd..",
        "...pmpkppdd..",
        "..ppmpkpppdd.",
        "..ppmpkpppdd.",
        ".pppmppkppddd",
        "ppppmppkpdddd",
        "flflflflflflf",
        ".....wgw.....",
    ], (6, 10), (6, 9)),
    ("hall", "back"): ([
        "......s......",
        "......d......",
        "...pppkdddd..",
        "...pmpkdddd..",
        "..ppmpkddddd.",
        "..ppmpkddddd.",
        ".pppmpkdddddd",
        "ppppmpkdddddd",
        "flflflflflflf",
        ".....www.....",
    ], (6, 10), (6, 9)),
    ("hall", "side"): ([
        ".....s.....",
        ".....d.....",
        "...ppkdd...",
        "..pmppkdd..",
        "..pmpkpddd.",
        ".ppmpkpddd.",
        ".ppmpkppddd",
        "pppmpkpdddd",
        "flflflflflf",
        ".....wgw...",
    ], (5, 10), (6, 9)),
    # concept C only (not exported): a gas-lamp globe on the stem
    ("globe", "front"): ([
        "...ddd...",
        "..pdpdd..",
        ".pmppppd.",
        "pmpvvvpdd",
        "ppvvivvdd",
        "pdvwgwvdd",
        ".ddaaadd.",
        "..dpppd..",
        "...ddd...",
    ], (4, 9), (4, 5)),
}

# what each light-carrying letter becomes at each light level (0 shuttered .. 4 flare)
LIGHT = {
    "g": ("void", "coral", "gold", "gold", "cream"),
    "a": ("void", "wine", "apricot", "apricot", "gold"),
    "w": ("dusk", "dusk", "wine", "coral", "apricot"),
    "l": ("night", "night", "coral", "apricot", "gold"),
    "h": ("dusk", "wine", "coral", "apricot", "gold"),
    "i": ("mauve", "stone", "stone", "apricot", "gold"),   # D9: the glass streak's head (was sky: no blue on the face)
    "j": ("dusk", "mauve", "mauve", "apricot", "gold"),    # D9: the streak's tail, a step down
    "y": ("night", "night", "wine", "coral", "apricot"),
}
FIXED = {"q": "night", "n": "night", "d": "dusk", "p": "plum", "m": "mauve", "s": "stone", "v": "void", "b": "dusk", "k": "dusk"}
# the smoked glass by rows above the light's core, at a bright light (3) and at the flare (4)
GLASS3 = {0: "wine"}
GLASS4 = {0: "apricot", 1: "coral", 2: "wine", 3: "wine"}


def hood_pixels(var: str, d: str, light: int, tilt: int = 0, back_light: bool = True):
    """[(dx, dy, colour, is_light)] relative to the neck, plus the light's core offset. `tilt` shears the hood:
    side +1 dips it forward (the top leans out), -1 tips it back; front/back +-1 cocks it to a side."""
    rows, (nx, ny), (gx, gy) = HOODS[(var, d)] if (var, d) in HOODS else HOODS[(var, "front")]
    out = []
    h = len(rows)
    for y, row in enumerate(rows):
        shift = 0
        if tilt:
            shift = round(tilt * (h - 1 - y) / (h - 1) * 2.0) if d == "side" else round(tilt * (h - 1 - y) / (h - 1) * 1.4)
        for x, ch in enumerate(row):
            if ch == ".":
                continue
            lit = False
            if ch in LIGHT:
                c = LIGHT[ch][light]
                lit = light > 0 and ch != "w" or (ch == "w" and light >= 2)
                if d == "back" and ch == "w" and not back_light:
                    c = "dusk"
            elif ch == "f":
                c = "mauve" if x < len(row) // 2 + (2 if d == "side" else 0) else "dusk"
            elif ch in "vq" and light >= 3 and var in ("garden", "globe"):
                # the smoked glass: at a bright light its foot warms; at the flare the whole lantern fills
                up = gy - y
                c = (GLASS3 if light == 3 else GLASS4).get(up, FIXED[ch])
                lit = c != "void"
            else:
                c = FIXED[ch]
            out.append((x - nx + shift, y - ny, c, lit))
    return out, (gx - nx, gy - ny)
