#!/usr/bin/env python3
"""The Watcher (kind `owl`): bodies and wings per pose and view, and a frame from a Pose (owl_parts.py has the head,
the dish, the pipe and the legs). Shapes are masks cel-shaded from the west-north-west, then the frog's moon-blue rim
and lit-side outline (warden_parts.rim / outline) so the whole cast shares one edge."""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from owl_parts import (AX, AY, FH, FW, LINING, PLUMAGE, Frame, Pose, carve_notch, dish, dropped_pipe,  # noqa: E402
                       daze, head_back, head_front, head_side, hood_front, leg, loose_feathers, m_ell, m_poly, pipe_front,
                       tiles)
from watchers_edge import edge, outline  # noqa: E402


def _mirror(pts, cx):
    return [(2 * cx - x, y) for (x, y) in pts]


def _comb(m: set, edge: str, every: int = 2, beyond: float = 0.0, cx: float = 0.0) -> set:
    """Feather fingers: notch every other pixel along a shape's trailing edge (only far out along the wing)."""
    out = set(m)
    for (x, y) in m:
        if abs(x - cx) < beyond:
            continue
        nb = (x, y + 1) if edge == "bottom" else ((x - 1, y) if edge == "left" else (x, y - 1))
        if nb not in m and (x + y) % every == 0:
            out.discard((x, y))
    return out


def _tear(m: set, x: int) -> set:
    """A V-shaped tear into a wing's trailing (lower) edge at column x: 2 px deep, 3 wide."""
    out = set(m)
    for dx, depth in ((-1, 1), (0, 2), (1, 1)):
        col = sorted((y for (xx, y) in m if xx == x + dx), reverse=True)
        for y in col[:depth]:
            out.discard((x + dx, y))
    return out


# ------------------------------------------------------------------------------------------------------- perched
def body_front(f: Frame, p: Pose, cx: int, base: int, back: bool = False) -> None:
    """A small puffed egg of a body, tiled with feathers like slates, the folded wings dark down both sides, their
    tips crossed under it; it stands high on its stilts (the egg ends well above the toes)."""
    egg = m_ell(cx, base - 9, 5.0, 4.0)
    f.cv.shade(egg, PLUMAGE, ks=2)
    for sgn in (-1, 1):       # the folded wings: a dark panel down each side with a lit leading edge
        wing = m_poly([(cx + sgn * 3, base - 12), (cx + sgn * 6, base - 9), (cx + sgn * 5, base - 6), (cx + sgn * 2, base - 5)])
        f.cv.fill(wing & egg, "void")
        for y in range(base - 11, base - 6):
            x = cx + sgn * (3 if y < base - 9 else 2)
            if (x, y) in egg:   # D9: the near wing's fold catches the moon (plum, a mauve shoulder); the far one dusk
                f.cv.put(x, y, ("mauve" if y == base - 11 else "plum") if sgn < 0 else "dusk")
    f.cv.put(cx - 1, base - 5, "night")       # the wing tips crossed under the body
    f.cv.put(cx + 1, base - 5, "night")
    if back:
        tiles(f, [(cx - 2, base - 10), (cx + 2, base - 10), (cx, base - 8)])
        return
    tiles(f, [(cx - 1, base - 10), (cx + 1, base - 8), (cx - 1, base - 7)])


def perch_front(f: Frame, p: Pose, back: bool = False) -> None:
    cx, base = AX, AY + p.bob
    leg(f, cx - 2, base - 6, cx - 2, base - 1, "grip", -1)
    leg(f, cx + 2, base - 6, cx + 2, base - 1, "grip", 1)
    body_front(f, p, cx, base, back)
    hy = base - 16 + p.head_dy
    if back:
        head_back(f, p, cx, hy)
    else:
        head_front(f, p, cx, hy)


def perch_side(f: Frame, p: Pose) -> None:
    """Profile, facing right: the egg tipped forward, the folded wing along its side to crossed tips, the stilt
    legs under it with the toes forward, the head turned to the lawn, the pipe held out ahead."""
    cx, base = AX - 2, AY + p.bob
    leg(f, cx - 1, base - 6, cx - 1, base - 1, "grip_side")
    leg(f, cx + 1, base - 6, cx + 2, base - 1, "grip_side")
    body = m_ell(cx, base - 9, 4.5, 4.0) | m_poly([(cx - 3, base - 10), (cx - 7, base - 6), (cx - 6, base - 5), (cx - 1, base - 6)])
    f.cv.shade(body, PLUMAGE, ks=2)
    wing = m_poly([(cx + 2, base - 12), (cx - 3, base - 11), (cx - 7, base - 6), (cx - 2, base - 6), (cx + 2, base - 8)])
    f.cv.fill(wing & body, "void")
    for i, (x, y) in enumerate(((cx + 2, base - 11), (cx + 1, base - 10), (cx - 1, base - 9), (cx - 3, base - 8), (cx - 5, base - 7))):
        f.cv.put(x, y, "mauve" if i == 0 else "plum" if i < 3 else "dusk")   # the folded wing's fold (D9: plum, mauve shoulder)
    tiles(f, [(cx + 2, base - 7), (cx - 1, base - 7)])
    head_side(f, p, cx + 1, base - 15 + p.head_dy)


# ----------------------------------------------------------------------------------------------------------- wings
WING_FRONT = {   # the right wing (viewer's right) from the front, shoulder first, clockwise; mirrored for the left
    "up": [(3, -15), (5, -21), (9, -25), (13, -26), (14, -22), (12, -16), (8, -12), (4, -11)],
    "mid": [(3, -15), (8, -17), (13, -17), (14, -15), (11, -13), (6, -11), (3, -11)],
    "down": [(3, -14), (7, -13), (11, -9), (12, -6), (10, -6), (6, -9), (3, -10)],
    "glide": [(3, -15), (8, -16), (13, -15), (13, -13), (10, -12), (5, -11), (3, -11)],
    "flare": [(3, -14), (6, -20), (10, -24), (13, -24), (13, -19), (11, -14), (8, -11), (4, -10)],
    "swept": [(2, -12), (6, -16), (10, -21), (12, -22), (12, -18), (7, -11)],
    "splay": [(3, -5), (8, -5), (13, -3), (14, -1), (11, 0), (5, -1), (3, -2)],
    "tuck": [(3, -15), (6, -19), (8, -25), (9, -24), (9, -15), (7, -6), (5, -5), (4, -9)],
    "fold": [(3, -6), (6, -8), (9, -10), (9, -8), (6, -4), (3, -3)],
    "fling": [(3, -8), (6, -14), (9, -19), (11, -18), (9, -12), (5, -6)],
}


def wings_front(f: Frame, cx: int, base: int, left: str, right: str, inner: bool, shake: int = 0) -> None:
    """Both wings from the front. `inner`: we see the cloak's lining (the threat display) with a dark outer edge."""
    for sgn, key in ((-1, left), (1, right)):
        pts = [(cx + sgn * x, base + y + (shake if abs(x) > 9 else 0)) for (x, y) in WING_FRONT[key]]
        m = m_poly(pts)
        m = _comb(m, "bottom", 2, 10.5, cx)     # three or four fingers at the tip, the rest a broad owl wing
        if sgn < 0 and key in ("mid", "glide", "down", "up", "flare"):
            m = _tear(m, cx - 7)                 # an old tear in the left wing's trailing edge (it reads in flight)
        if inner:
            f.cv.shade(m, LINING, ks=1)
            for (x, y) in m:      # the outer flight feathers stay dark: the lining shows only near the body
                if abs(x - cx) >= 10 or (x, y - 1) not in m:
                    f.cv.put(x, y, "night")
            for k in (5, 8):      # feather bars on the lining
                for (x, y) in m:
                    if abs(x - cx) == k and (x, y - 1) in m and (x, y + 1) in m:
                        f.cv.put(x, y, "dusk")
        else:
            f.cv.shade(m, PLUMAGE, ks=1)
            for k in (6, 10):
                for (x, y) in m:
                    if abs(x - cx) == k and (x, y - 1) in m and (x, y + 1) in m and (x + y) % 2 == 0:
                        f.cv.put(x, y, "dusk")
            _coverts(f, m, cx, sgn)


def _coverts(f: Frame, m: set, cx: int, sgn: int, lo: int = 3, hi: int = 10) -> None:
    """D9: the wing's coverts, one row in from its leading (top) edge: plum scallops every other pixel, the wrist
    (the outermost) mauve: the wing reads as a feathered fold, not a black flag with a blue edge."""
    tops = {}
    for (x, y) in m:
        if lo <= abs(x - cx) <= hi and (x not in tops or y < tops[x]):
            tops[x] = y
    if not tops:
        return
    wrist = max(tops, key=lambda x: abs(x - cx))
    for x, y in tops.items():
        q = (x, y + 1)
        if q in m and (x, y + 2) in m:
            if x == wrist:
                f.cv.put(x, y + 1, "mauve")
            elif (x + cx) % 2 == 0:
                f.cv.put(x, y + 1, "plum" if sgn < 0 else "dusk")


WING_SIDE = {   # the near wing in profile (faces right), relative to the shoulder; the far one peeks above
    "up": [(1, 0), (-3, -7), (-6, -12), (-8, -11), (-8, -6), (-4, 2)],
    "mid": [(1, 0), (-5, -2), (-12, -2), (-13, 0), (-9, 2), (-2, 3)],
    "down": [(1, 0), (-2, 4), (-6, 9), (-8, 8), (-7, 4), (-3, 1)],
    "glide": [(1, 0), (-5, -1), (-12, 0), (-12, 2), (-7, 3), (-1, 3)],
    "flare": [(1, 1), (-1, -6), (-4, -11), (-6, -11), (-8, -7), (-6, -1), (-3, 2)],
    "swept": [(2, 0), (-4, -3), (-11, -5), (-12, -4), (-6, -1), (-1, 2)],
    "splay": [(1, 0), (-4, -3), (-9, -5), (-11, -4), (-8, 0), (-2, 2)],
}


def wing_side(f: Frame, sx: int, sy: int, key: str, inner: bool, far: bool = False, shake: int = 0) -> None:
    pts = [(sx + x - (2 if far else 0), sy + y - (2 if far else 0) + (shake if x < -7 else 0)) for (x, y) in WING_SIDE[key]]
    m = _comb(m_poly(pts), "bottom", 2, 0.0, sx + 99)
    m = {q for q in m if not (abs(q[0] - sx) < 6)} | {q for q in m_poly(pts) if abs(q[0] - sx) < 6}
    if far:
        f.cv.fill(m, "void")
        return
    if inner:
        f.cv.shade(m, LINING, ks=1)
        for (x, y) in m:
            if x <= sx - 8 or (x, y - 1) not in m:
                f.cv.put(x, y, "night")
    else:
        f.cv.shade(m, PLUMAGE, ks=1)
        for (x, y) in m:
            if (x - sx) in (-5, -9) and (x, y - 1) in m and (x, y + 1) in m:
                f.cv.put(x, y, "dusk")
        _coverts(f, m, sx + 1, -1, 1, 9)


# ---------------------------------------------------------------------------------------------------------- flight
def fly_front(f: Frame, p: Pose, back: bool = False) -> None:
    """Flying at us (or away): the cloak thrown open into wings, the long legs dangling under it, toes curled."""
    cx, base = AX, AY + p.bob
    sw = p.sway
    leg(f, cx - 1, base - 9, cx - 2 + sw, base - 2, "curl", -1)
    leg(f, cx + 2, base - 9, cx + 2 + sw, base - 2, "curl", 1)
    wings_front(f, cx, base, p.stroke, p.stroke, inner=False, shake=p.shake)
    torso = m_ell(cx, base - 13, 4.0, 4.5)
    f.cv.shade(torso, PLUMAGE, ks=2)
    if back:
        tiles(f, [(cx - 2, base - 12), (cx + 2, base - 11)])
        tail = m_poly([(cx - 2, base - 9), (cx + 2, base - 9), (cx + 3, base - 6), (cx - 3, base - 6)])
        f.cv.shade(tail, PLUMAGE, ks=1)
        f.cv.put(cx, base - 6, None)
        head_back(f, p, cx, base - 19 + p.head_dy)
    else:
        f.cv.put(cx, base - 10, "plum")
        head_front(f, p, cx, base - 19 + p.head_dy)


def fly_side(f: Frame, p: Pose) -> None:
    cx, base = AX - 1, AY + p.bob
    sw = p.sway
    leg(f, cx - 1, base - 11, cx - 3 + sw, base - 3, "curl", 1)
    leg(f, cx + 1, base - 11, cx - 1 + sw, base - 2, "curl", 1)
    if p.stroke in ("up", "flare"):
        wing_side(f, cx, base - 16, p.stroke, False, far=True)
    body = m_ell(cx, base - 14, 5.5, 3.6) | m_poly([(cx - 4, base - 15), (cx - 9, base - 13), (cx - 8, base - 11), (cx - 3, base - 12)])
    f.cv.shade(body, PLUMAGE, ks=2)
    head_side(f, p, cx + 4, base - 18 + p.head_dy)
    wing_side(f, cx, base - 16, p.stroke, False, shake=p.shake)


# --------------------------------------------------------------------------------------------------- the tell (lock)
def flare_front(f: Frame, p: Pose, back: bool = False) -> None:
    """The lock: it hangs in the air with its cloak thrown wide open (the lining shows), head thrust at its mark,
    the pipe drawn white-hot, and the long legs swung up toward us with the talons spread."""
    cx, base = AX, AY + p.bob
    key = "flare" if p.flare >= 0.5 else "up"
    r = p.reach
    if not back:
        ly = base - 9 + round(2 * r)
        leg(f, cx - 2, base - 10, cx - 2 - round(2 * r), ly, "open" if r > 0.3 else "curl", -1)
        leg(f, cx + 2, base - 10, cx + 2 + round(2 * r), ly, "open" if r > 0.3 else "curl", 1)
    else:
        leg(f, cx - 1, base - 9, cx - 1, base - 3, "curl", -1)
        leg(f, cx + 1, base - 9, cx + 1, base - 3, "curl", 1)
    wings_front(f, cx, base, key, key, inner=not back and p.flare >= 0.5, shake=p.shake)
    torso = m_ell(cx, base - 13, 4.0, 4.5)
    f.cv.shade(torso, PLUMAGE, ks=2)
    if back:
        tiles(f, [(cx - 2, base - 12), (cx + 2, base - 11)])
        head_back(f, p, cx, base - 19)
    else:
        f.cv.put(cx, base - 10, "plum")
        head_front(f, p, cx, base - 18 + p.head_dy)


def flare_side(f: Frame, p: Pose) -> None:
    """Side lock: reared back in the air, wings raised behind with the lining showing, legs thrust forward at its
    mark with the talons open, the pipe drawn white-hot and spitting sparks."""
    cx, base = AX - 2, AY + p.bob
    r = p.reach
    key = "flare" if p.flare >= 0.5 else "up"
    wing_side(f, cx, base - 16, key, False, far=True)
    tx, ty = cx + 2 + round(5 * r), base - 8 + round(1 * r)
    leg(f, cx, base - 10, tx, ty, "open" if r > 0.3 else "curl", 1)
    leg(f, cx - 1, base - 10, tx - 2, ty + 1, "open" if r > 0.6 else "curl", 1)
    body = m_ell(cx - 1, base - 13, 4.0, 5.0) | m_poly([(cx - 3, base - 10), (cx - 6, base - 5), (cx - 4, base - 5), (cx - 1, base - 9)])
    f.cv.shade(body, PLUMAGE, ks=2)
    head_side(f, p, cx + 1, base - 19 + p.head_dy)
    wing_side(f, cx - 1, base - 16, key, p.flare >= 0.5, shake=p.shake)


# ----------------------------------------------------------------------------------------------------------- dive
def dive_side(f: Frame, p: Pose) -> None:
    """The stoop, flat along its line: wings swept back into a dart, the mask leading, the legs thrown forward
    under it with the talons open, the pipe's smoke streaming back under it along the line of the dive."""
    cx, base = AX - 1, AY + p.bob
    wing_side(f, cx + 1, base - 10, "swept", False, far=True)
    leg(f, cx + 1, base - 7, cx + 6, base - 4, "open", 1)
    leg(f, cx - 1, base - 7, cx + 4, base - 3, "open", 1)
    body = m_ell(cx - 1, base - 9, 6.0, 3.0) | m_poly([(cx - 5, base - 10), (cx - 11, base - 10), (cx - 10, base - 8), (cx - 5, base - 8)])
    f.cv.shade(body, PLUMAGE, ks=2)
    for x in (cx - 10, cx - 8):     # tail feathers splayed
        f.cv.put(x, base - 9, "dusk")
    head_side(f, p, cx + 4, base - 11)
    wing_side(f, cx + 1, base - 11, "swept", False, shake=p.shake)
    smoke_trail(f, cx + 12, base - 5, -1, p.shake)


def dive_front(f: Frame, p: Pose, back: bool = False) -> None:
    """Diving at us: a dropped stone, the wings tucked tight round it, the dish leading, the talons thrust out
    under it. From behind: the tucked wings and the tail fanned, going away."""
    cx, base = AX, AY + p.bob
    wings_front(f, cx, base, "tuck", "tuck", inner=False, shake=p.shake)
    if back:
        tail = m_poly([(cx - 2, base - 8), (cx + 2, base - 8), (cx + 4, base - 3), (cx - 4, base - 3)])
        f.cv.shade(_comb(tail, "bottom", 2, 0, cx + 99), PLUMAGE, ks=1)
        torso = m_ell(cx, base - 11, 3.5, 4.0)
        f.cv.shade(torso, PLUMAGE, ks=2)
        head_back(f, p, cx, base - 16)
        for k in range(3):          # going away: its smoke comes back toward us
            f.fx.put(cx + 3 + (k % 2), base - 6 + 2 * k, "mauve" if k < 2 else "dusk")
        return
    leg(f, cx - 2, base - 7, cx - 3, base - 4, "open", -1)
    leg(f, cx + 2, base - 7, cx + 3, base - 4, "open", 1)
    torso = m_ell(cx, base - 10, 3.5, 3.5)
    f.cv.shade(torso, PLUMAGE, ks=2)
    head_front(f, p, cx, base - 13)
    for k in range(2):              # diving at us: its smoke streams up behind the head
        f.fx.put(cx + 4 - (k % 2), base - 21 - 2 * k, "mauve" if k < 1 else "dusk")


def smoke_trail(f: Frame, x: int, y: int, dirx: int, ph: int) -> None:
    """The pipe's smoke laid out behind a dive: a broken line, mauve thinning to dusk (fx)."""
    for k in range(0, 9):
        px, py = x + dirx * k, y - (1 if k > 4 else 0)
        if (k + ph) % 3 == 2 or (px, py) in f.cv.px:
            continue
        f.fx.put(px, py, "mauve" if k < 5 else "dusk")


# ----------------------------------------------------------------------------------------------- recover / stagger
def sprawl_front(f: Frame, p: Pose, back: bool = False) -> None:
    """Crashed on the ground after a dive: one wing splayed, one folded under, a leg stuck out, the dish rolled
    askew with the pupils wandering; the pipe knocked out of its beak, smouldering in the grass beside it."""
    cx, base = AX, AY + p.bob
    leg(f, cx + 4, base - 4, cx + 7, base - 7 - (p.extra.get("kick", 0)), "limp", 1)
    left, right = p.extra.get("wings", ("splay", "fold"))
    wings_front(f, cx, base, left, right, inner=False, shake=p.shake)
    torso = m_ell(cx, base - 4, 5.0, 3.2)
    f.cv.shade(torso, PLUMAGE, ks=2)
    tiles(f, [(cx - 3, base - 4), (cx + 2, base - 3)])
    hy = base - 9 + p.head_dy
    if back:
        head_back(f, p, cx - 1, hy)
        if "daze" in p.extra:
            daze(f, cx - 1, hy - 8, int(p.extra["daze"]))
        if p.pipe_off:
            dropped_pipe(f, cx + 5, base - 1, p.ember, p.smoke)
        return
    hood_front(f, cx - 1, hy)
    bx, by = dish(f, p, cx - 1 + (1 if p.turn > 0.3 else -1 if p.turn < -0.3 else 0), hy)
    carve_notch(f)
    if "daze" in p.extra:
        daze(f, cx - 1, hy - 8, int(p.extra["daze"]))
    if p.pipe_off:
        dropped_pipe(f, cx + 5, base - 1, p.ember, p.smoke)
    else:
        pipe_front(f, p, bx, by, 1)


def sprawl_side(f: Frame, p: Pose) -> None:
    """Face down in the grass, wings half open behind, a leg kicked back, the pipe smouldering by its face."""
    cx, base = AX - 2, AY + p.bob
    wing_side(f, cx, base - 5, p.extra.get("wing", "splay"), False, far=True)
    leg(f, cx - 4, base - 3, cx - 8, base - 6 - p.extra.get("kick", 0), "limp", -1)
    body = m_ell(cx - 1, base - 4, 6.0, 3.2) | m_poly([(cx - 5, base - 5), (cx - 10, base - 6), (cx - 9, base - 3), (cx - 5, base - 2)])
    f.cv.shade(body, PLUMAGE, ks=2)
    head_side(f, p, cx + 5, base - 6 + p.head_dy)
    wing_side(f, cx, base - 5, p.extra.get("wing", "splay"), False, shake=p.shake)
    if "daze" in p.extra:
        daze(f, cx + 5, base - 14, int(p.extra["daze"]))
    if p.pipe_off:
        dropped_pipe(f, cx + 8, base - 1, p.ember, p.smoke)


def knock(f: Frame, p: Pose) -> None:
    """Stagger: hit hard and thrown down: the wings flung up anyhow, the head knocked round, feathers in the air,
    the ember guttering in the pipe still clenched in its beak."""
    d = p.d
    if d == "side":
        sprawl_side(f, p)
    else:
        sprawl_front(f, p, back=d == "back")
    if p.ruffle >= 0:
        loose_feathers(f, AX, AY - 12, p.ruffle)


# ---------------------------------------------------------------------------------------------------------- frame
BUILD = {
    ("perch", "front"): lambda f, p: perch_front(f, p),
    ("perch", "back"): lambda f, p: perch_front(f, p, back=True),
    ("perch", "side"): perch_side,
    ("fly", "front"): lambda f, p: fly_front(f, p),
    ("fly", "back"): lambda f, p: fly_front(f, p, back=True),
    ("fly", "side"): fly_side,
    ("flare", "front"): lambda f, p: flare_front(f, p),
    ("flare", "back"): lambda f, p: flare_front(f, p, back=True),
    ("flare", "side"): flare_side,
    ("dive", "front"): lambda f, p: dive_front(f, p),
    ("dive", "back"): lambda f, p: dive_front(f, p, back=True),
    ("dive", "side"): dive_side,
    ("sprawl", "front"): lambda f, p: sprawl_front(f, p),
    ("sprawl", "back"): lambda f, p: sprawl_front(f, p, back=True),
    ("sprawl", "side"): sprawl_side,
    ("knock", "front"): knock, ("knock", "back"): knock, ("knock", "side"): knock,
}


def draw(p: Pose) -> Image.Image:
    """D9: the Watchers' muted edge (watchers_edge.edge, no blue rim, no moonlit corners) over the highlight clusters
    the parts draw on the face, the eyes and one fold per pose."""
    f = Frame()
    BUILD[(p.body, p.d)](f, p)
    out = outline(edge(f.cv, f.keep))
    img = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    img.alpha_composite(out.image())
    img.alpha_composite(f.fx.image())
    return img
