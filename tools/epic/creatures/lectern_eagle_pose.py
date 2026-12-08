#!/usr/bin/env python3
"""The Sermon Bird (kind `lectern_eagle`): body, wings, tail, and one frame from a Pose (front / back / side).

Drawn at final size (no scaling afterwards, so the hood and the gilded hook are designed for the pixels they get). The
rim and outline passes are the Doorman's (warden_parts), so the house's foes share one edge. No baked shadow.
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import lectern_eagle_parts as ep  # noqa: E402
from lectern_eagle_parts import (AX, AY, FH, FW, PLUME, WING, Frame, Pose, m_ell, m_poly, m_rell, rot,  # noqa: E402
                                 stud, with_)
from warden_parts import Canvas  # noqa: E402
from watchers_edge import crescent, edge, outline  # noqa: E402


# ---------------------------------------------------------------------------------------------------- side view
def wing_side(cv: Canvas, keep: set, p: Pose, F: Frame) -> None:
    """The near wing folded down its side, its flight feathers cut square like page edges; mantled up in the tell,
    swept back in the lunge, hanging in the recovery."""
    up = 34.0 * max(0.0, p.wing) - 14.0 * max(0.0, -p.wing) + 26.0 * p.sweep
    pts = [(-2.4, -10.4), (-0.6, -13.6), (2.4, -12.4), (3.2, -7.0), (1.0, 0.2), (-2.2, 4.0), (-3.4, 3.4),
           (-4.4, 5.2), (-5.6, 4.6), (-6.8, 5.8), (-5.4, 1.0)]
    if p.wing > 0.0:   # mantling: the wing opens out, its tips longer
        pts = [(x - 1.6 * p.wing * (1 if y > -3 else 0), y + (1.6 * p.wing if y > 0 else 0)) for (x, y) in pts]
    w = F.poly(pts, -up, about=(0.4, -10.0))
    m = m_poly(w)
    if p.variant == "binder":   # concept B: the wing is one board of the open book, its page block showing
        cv.shade(m, ep.COVER, ks=1)
        for k in range(3):
            a = F.poly([(-0.4 - k * 1.2, -8.0), (-4.2 - k * 1.0, 3.6)], -up, about=(0.4, -10.0))
            cv.line(a[0][0], a[0][1], a[1][0], a[1][1], "mauve" if k == 0 else "plum")
        return
    cv.shade(m, WING, ks=1)
    for k in range(3):                                                # the page-cut primaries
        a = F.poly([(-1.6 - k * 1.5, 0.0 - k * 0.6), (-3.4 - k * 1.3, 4.6 - k * 0.2)], -up, about=(0.4, -10.0))
        cv.line(a[0][0], a[0][1], a[1][0], a[1][1], "dusk" if k != 1 else "plum")
    a = F.poly([(-0.8, -9.6), (2.2, -9.2)], -up, about=(0.4, -10.0))
    cv.line(a[0][0], a[0][1], a[1][0], a[1][1], "plum")               # the wing's shoulder: D9 a plum fold ...
    cv.put(a[1][0], a[1][1], "mauve")                                 # ... catching the moon at its front


def tail_side(cv: Canvas, p: Pose, F: Frame) -> None:
    lift = 18.0 * p.sweep
    t = m_poly(F.poly([(-2.8, -1.4), (-0.8, 0.0), (-4.6, 5.6), (-6.2, 7.0), (-7.4, 6.0), (-8.6, 6.6), (-7.6, 3.8)], -lift, about=(-2.0, -1.0)))
    cv.shade(t, WING, ks=1)
    a = F.poly([(-2.6, 0.4), (-5.0, 6.0)], -lift, about=(-2.0, -1.0))
    cv.line(a[0][0], a[0][1], a[1][0], a[1][1], "dusk")


def _head_profile(cv: Canvas, keep: set, p: Pose, hpos, hang: float, mirror: bool) -> None:
    """The hooded head in profile, facing right, or mirrored to look back over its shoulder (the tic)."""
    if not mirror:
        ep.hood(cv, keep, p, hpos, hang, "side")
        ep.beak_side(cv, keep, p, hpos, hang)
        return
    tmp, tk = Canvas(FW, FH), set()
    hx = round(hpos[0])
    ep.hood(tmp, tk, p, (hx, hpos[1]), hang, "side")
    ep.beak_side(tmp, tk, p, (hx, hpos[1]), hang)
    for (x, y), c in tmp.px.items():
        cv.put(2 * hx - x, y, c)
    for (x, y) in tk:
        keep.add((2 * hx - x, y))


def side(cv: Canvas, fx: Canvas, keep: set, p: Pose) -> dict:
    base = AY + p.bob
    cx = AX - 2.0
    crouch = 1.5 if p.legs in ("crouch", "buckle") else (1.0 if p.legs == "air" else 0.0)
    hip = (cx, base - 7.0 - p.leg + crouch)
    F = Frame(hip, p.pitch)
    ep.legs_side(cv, p, cx, base)
    tail_side(cv, p, F)
    body = m_rell(*F(0.4, -6.0), 5.0, 6.6, p.pitch)
    cv.shade(body | ep.trousers(cv, p, cx, base - p.leg + crouch, "side"), PLUME, ks=2)
    crescent(cv, body, *F(0.4, -6.0), ("dusk",), only=("void", "night"), deg=55.0)   # D9: a muted lit plane inside
    for i, (bx, by) in enumerate(((3.6, -9.0), (4.2, -6.4), (4.0, -3.6))):   # the breast: leaf-cut feathers, layered
        q0, q1 = F(bx - 1.6, by + 0.6), F(bx, by)
        if (round(q1[0]), round(q1[1])) in body:
            cv.line(q0[0], q0[1], q1[0], q1[1], "plum" if i < 2 else "dusk")   # D9: plum (was dusk, lost in the night)
            if i == 0:
                cv.put(q1[0], q1[1], "mauve")
    for x in range(round(cx - 2), round(cx + 3), 2):                   # the trousers' ragged hem
        cv.put(x, base - 3 - p.leg + crouch, "night")
    wing_side(cv, keep, p, F)
    if p.variant != "binder":                                          # the book rides on top of the folded wings
        ep.book_side(cv, keep, p, F)
    # the neck and the head: thrust out, coiled back over the shoulders (the tell), or turned back to the book
    nb = (2.4, -11.0)
    n, r = p.neck, p.reach
    hoff = (2.0 + 3.6 * n, -3.2 + 2.0 * n) if n >= 0 else (2.0 + 4.6 * n, -3.2 - 1.8 * n)
    hoff = (hoff[0] * (1 - r) + (-5.4) * r, hoff[1] * (1 - r) + (-2.6) * r)
    hpos = F(nb[0] + hoff[0], nb[1] + hoff[1])
    hpos = (hpos[0], hpos[1] + p.tilt)
    hang = p.pitch * 0.75 + p.hpitch + 30.0 * r
    nk = F(*nb)
    cv.shade(m_ell((nk[0] + hpos[0]) / 2.0, (nk[1] + hpos[1]) / 2.0 + 1.0, 2.8, 2.6), PLUME, ks=1)
    _head_profile(cv, keep, p, hpos, hang, r > 0.5)
    tv = rot((5.5, 4.6), hang)
    tip = (hpos[0] + tv[0], hpos[1] + tv[1])
    return {"head": hpos, "tip": tip, "hip": hip}


# ------------------------------------------------------------------------------------------------- front / back
def wings_fb(cv: Canvas, p: Pose, cx: float, base: float, back: bool) -> None:
    """Front/back: the wings mantled, the wrists hunched up beside the hood like an eagle's on a perch, the flight
    feathers hanging in a stepped fan cut square like page edges; flung up and out in the tell, swept back (narrow)
    in the lunge, hanging in the recovery."""
    sp, sw = max(0.0, p.wing), p.sweep
    dr = max(0.0, -p.wing)
    for s in (-1, 1):
        o = s * (3.4 * sp - 2.6 * sw)
        lift = 4.2 * sp - 1.0 * sw - 2.0 * dr
        wr = (cx + s * 8.4 + o * 0.6, base - 22.6 - lift)              # the wrist, hunched high
        d6 = 1.6 * dr
        pts = [(cx + s * 3.4, base - 17.0 - sp), (cx + s * 6.0 + o * 0.3, base - 21.8 - lift), wr,
               (cx + s * 10.2 + o, base - 17.0 - lift * 0.8), (cx + s * 9.4 + o, base - 10.0 - lift * 0.3 + d6),
               (cx + s * 7.6 + o * 0.8, base - 5.6 + d6), (cx + s * 6.6 + o * 0.7, base - 7.2 + d6),
               (cx + s * 5.4 + o * 0.5, base - 4.6 + d6), (cx + s * 4.6 + o * 0.4, base - 6.4 + d6),
               (cx + s * 3.0 + o * 0.3, base - 3.6 + d6), (cx + s * 3.0, base - 10.0)]
        m = m_poly(pts)
        if p.variant == "binder":   # concept B: the wings ARE the book: hard boards in front, pages behind
            cv.shade(m, ep.PAGES if back else ep.COVER, ks=1)
            cv.put(pts[3][0] - s, pts[3][1], "stone")
            for k in range(3):
                cv.line(cx + s * 6, base - 18 + k * 3, cx + s * 9, base - 17 + k * 3, "night" if back else "dusk")
            continue
        cv.shade(m, ep.WING, ks=1)
        for k in range(3):                                            # the page-cut flight feathers, tapering in
            x = cx + s * (8.0 - k * 1.4) + o * (0.7 - 0.1 * k)
            cv.line(x, base - 15.0 - lift * 0.5 + k, x - s * 1.4, base - 7.0 - lift * 0.2 + d6 + k * 0.6, ("plum", "night", "plum")[k])
        cv.line(wr[0] - s * 0.6, wr[1] + 1.0, cx + s * 5.0, base - 19.0 - sp, "plum" if s < 0 else "dusk")   # the wrist's covert
        cv.put(wr[0] - s * 0.6, wr[1] + 1.0, "mauve" if s < 0 else "plum")   # D9: the near wrist catches the moon


def front(cv: Canvas, fx: Canvas, keep: set, p: Pose) -> dict:
    base = AY + p.bob
    cx = AX
    cr = 1.5 if p.legs in ("crouch", "buckle") else 0.0
    b = p.bow
    hy = base - 22.0 + cr + 19.0 * b - p.leg - 2.0 * max(0.0, -p.neck)
    by = base - 13.0 + cr + 2.0 * b - p.leg
    if p.variant != "binder" and b < 0.3 and p.riffle > 0.05:          # the hidden book's pages fly up behind it
        ep.book_cover_front(cv, keep, p, cx, base - 24.0 + cr + 3.0 * b - p.leg)
    if p.reach > 0.5:   # the tic: it looks back over its shoulder, down at its book
        _head_profile(cv, keep, with_(p, turn=0.0), (cx - 3.0, base - 23.0 + cr), 20.0, True)
    ep.legs_front(cv, p, cx, base, keep)
    wings_fb(cv, p, cx, base + 2.0 + cr * 0.5 + 2.0 * b - p.leg, False)
    if p.variant != "binder" and b >= 0.3:                            # the book tips up as it bows: its pages show
        ep.book_open_back(cv, keep, p, cx, base - 23.0 + cr + 4.0 * b, 6.0 + 2.0 * (1.0 - b))
    body = m_ell(cx, by, 5.4, 6.4 - 1.6 * b)
    cv.shade(body | ep.trousers(cv, p, cx, base - p.leg + cr, "front"), PLUME, ks=2)
    if b < 0.5:
        crescent(cv, body, cx, by, ("dusk",), only=("void", "night"), deg=55.0)     # D9: a muted lit plane inside
        for i, (dx, dy) in enumerate(((-2, -2), (1, -1), (-1, 1), (2, 2), (0, 4))):  # the breast: leaf-cut feathers
            cv.line(cx + dx - 1, by + dy, cx + dx, by + dy + 1, "plum" if i < 3 else "dusk")
            if i == 0:
                cv.put(cx + dx - 1, by + dy, "mauve")
    for x in range(round(cx - 5), round(cx + 6), 2):                   # the trousers' ragged hem
        cv.put(x, base - 3 + cr - p.leg, "night")
    if b > 0.05:
        cv.shade(m_ell(cx, (by - 4.0 + hy) / 2.0, 2.8, 2.6 + 3.0 * b), PLUME, ks=1)  # the neck stretched down
    if p.reach <= 0.5:
        ep.hood(cv, keep, p, (cx, hy), 0.0, "front")
        if b < 0.5:
            ep.beak_front(cv, keep, p, cx, hy)
        else:                                                         # bowed right over: the crown, the gilt hook below
            stud(cv, keep, cx + p.tilt, hy + 4.6, ep.GILT[p.gilt][1])
            cv.put(cx + p.tilt, hy + 3.8, "plum")
    else:
        cv.shade(m_ell(cx - 1.0, base - 20.0 + cr, 3.0, 2.0), PLUME, ks=1)   # the neck twisted round
    return {"head": (cx, hy), "tip": (cx, hy + 6.0 + 1.6 * p.beak), "hip": (cx, base - 7)}


def back(cv: Canvas, fx: Canvas, keep: set, p: Pose) -> dict:
    base = AY + p.bob
    cx = AX
    cr = 1.5 if p.legs in ("crouch", "buckle") else 0.0
    b = p.bow
    ep.legs_front(cv, p, cx, base, keep)
    lift = 4.0 * b + 3.0 * p.sweep
    t = m_poly([(cx - 2.6, base - 9.0 + cr), (cx + 2.6, base - 9.0 + cr), (cx + 3.6, base - 2.0 + cr - lift), (cx - 3.6, base - 2.0 + cr - lift)])
    cv.shade(t, ep.WING, ks=1)
    cv.line(cx, base - 8 + cr, cx, base - 3 + cr - lift, "dusk")
    wings_fb(cv, p, cx, base + 2.0 + cr * 0.5, True)
    hy = base - 24.0 + cr + 9.0 * b
    if p.reach > 0.5:   # the tic: the head comes round over the book's edge to turn its page
        _head_profile(cv, keep, with_(p, turn=0.0), (cx - 5.0, base - 22.0 + cr), 34.0, True)
    elif b < 0.6:
        ep.hood(cv, keep, p, (cx, hy), 0.0, "back")
    body = m_ell(cx, base - 13.0 + cr + 1.5 * b, 5.5, 6.4 - 1.2 * b)
    cv.shade(body | ep.trousers(cv, p, cx, base + cr, "back"), PLUME, ks=2)
    if p.variant != "binder":
        ep.book_open_back(cv, keep, p, cx, base - 23.0 + cr + 2.0 * b, 9.0 + 1.0 * b)
    return {"head": (cx, hy), "tip": (cx, hy - 2), "hip": (cx, base - 7)}


# ------------------------------------------------------------------------------------------------------ effects
def effects(fx: Canvas, keep: set, p: Pose, k: dict) -> None:
    if p.fx == "strike" and p.d != "back":                            # the beak lands: a chip off the floor
        x, y = k["tip"]
        for (dx, dy, c) in ((0, 0, "gold"), (-1, -1, "apricot"), (2, -1, "apricot"), (1, -2, "stone")):
            fx.put(x + dx, y + dy, c)
    elif p.fx == "speed":                                             # the lunge: cold air torn behind it
        hx, hy = k["hip"]
        for (dy, ln, c) in ((-14, 7, "blue"), (-8, 9, "deep"), (-2, 6, "blue")):
            fx.line(hx - 9 - ln, hy + dy, hx - 9, hy + dy, c)
    elif p.fx == "pages":                                             # the reel: two loose leaves off the book
        hx, hy = k["hip"]
        for i in range(2):
            t = (p.fxk + i * 0.45) % 1.0
            x, y = hx - 6 + i * 11 + 3.0 * t * (1 if i else -1), hy - 18 - 7.0 * t
            for (dx, dy, c) in ((0, 0, "mauve"), (1, 0, "mauve"), (0, 1, "plum"), (1, 1, "plum"), (0, 2, "plum")):
                fx.put(x + dx, y + dy, c)
    elif p.fx == "dust":
        x, y = k["tip"]
        fx.put(x - 2, y, "dusk")
        fx.put(x + 2, y - 1, "dusk")


def draw(p: Pose) -> Image.Image:
    cv = Canvas(FW, FH)
    fx = Canvas(FW, FH)
    keep: set = set()
    k = {"side": side, "front": front, "back": back}[p.d](cv, fx, keep, p)
    out = outline(edge(cv, keep))   # D9: a muted edge (no blue rim), the read carried by the clusters inside
    effects(fx, keep, p, k)
    img = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    img.alpha_composite(out.image())
    img.alpha_composite(fx.image())
    return img


def tip_of(p: Pose) -> tuple:
    """Where the beak's hook is for a pose (frame pixels): the peck must land at the floor ahead of its feet."""
    cv, fx, keep = Canvas(FW, FH), Canvas(FW, FH), set()
    k = {"side": side, "front": front, "back": back}[p.d](cv, fx, keep, p)
    return k["tip"]
