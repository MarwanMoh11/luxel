#!/usr/bin/env python3
"""The Sermon Bird (kind `lectern_eagle`, D4E): masks, poses and the bird's parts, drawn at final size.

The house's reading eagle, come off its stand: a creature of paper and leather. Its feathers are cut square like the
edges of pages, a blind falconer's hood is stitched over its eyes (no eyes at all: it finds light by feel), and the
house's great book is strapped open on its hunched back, as big as the bird (the wrong proportion). The light it
steals sits on its weapon: the hook of its beak is gilded like an illuminated letter, a dull wine glint while it reads
the room, coral when it turns to a light, gold and blazing in the strike. From the front it is hood, hook and the
book's hard boards; from behind it is the open book, a lighter mass of pages: the soft side. Nothing it wears is
clothing (the frog's livery and the Keeper's coat are theirs); nothing about it is a face-disc or a long leg (the owl).

Values follow the Curfew Keeper (BRIEF_D4E): the body void and night, the hood and the pages one step lighter (dusk,
plum, a little mauve), the moon-blue rim and outline from warden_parts, stone only as 1 px accents. No baked shadow.
Side view faces right. Shapes are masks cel-shaded from the west-north-west.
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass, replace
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from warden_parts import Canvas, m_ell, m_line, m_poly, outline, rim  # noqa: E402,F401
from watchers_edge import crescent  # noqa: E402

FW, FH = 52, 56
AX, AY = 26, 50

PLUME = ("void", "night", "dusk")        # the body: black feathers (D9: the lit plane dusk, was a deep-blue edge that
                                         # read first; the indigo stays in the trousers' and legs' cold accents)
HOOD = ("dusk", "plum", "plum")          # the falconer's hood: a step above the body, below the pages
BEAK = ("void", "night", "dusk")         # the hooked beak (the part that hurts you): dark horn under the hood
WING = ("void", "night", "dusk")         # wings: black, their flight feathers cut like page edges (D9: the lit edge dusk,
                                         # was deep: it drew a blue line down the middle of the figure)
PAGES = ("plum", "mauve", "mauve")       # the open book's pages (the soft side): the lightest mass on it
COVER = ("void", "night", "dusk")        # the book's leather cover (the hard side)
# The gilded hook: (ridge, hook) colours per state. dim = it reads the room; lit = it has found a light; flare = the
# strike; fix = pecking the thrown lantern; out = knocked senseless.
GILT = {"out": ("dusk", "plum", "plum"), "dim": ("plum", "wine", "coral"), "lit": ("wine", "coral", "apricot"),
        "flare": ("apricot", "gold", "cream"), "fix": ("coral", "apricot", "gold")}


@dataclass
class Pose:
    d: str = "side"          # side (faces right) | front (faces down) | back (faces up)
    bob: float = 0.0         # whole figure down (+) / up (-)
    pitch: float = 0.0       # side: degrees the body bows toward its facing about the hips (+ forward)
    bow: float = 0.0         # front/back: 0..1 the bow toward (front) / away from (back) the viewer (the peck)
    neck: float = 0.0        # -1 coiled back .. 0 .. 1 thrust out
    hpitch: float = 0.0      # extra head pitch, degrees (+ beak down)
    tilt: float = 0.0        # head cocked: side px up(-)/down(+); front/back px sideways
    turn: float = 0.0        # side: 0 profile .. 1 the hood turned a quarter to the viewer (the tic)
    gilt: str = "dim"        # the gilded hook: out | dim | lit | flare | fix
    beak: float = 0.0        # 0 shut .. 1 gaping
    wing: float = 0.0        # -1 drooped .. 0 folded .. 1 mantled up and out (the tell)
    sweep: float = 0.0       # 0..1 wings swept back (the lunge)
    riffle: float = 0.0      # 0..1 pages lifting off the book
    page: float = -1.0       # 0..1 a page turns over (the tic); -1 none
    reach: float = 0.0       # 0..1 the head swivels back over its shoulder to the book (the tic)
    slip: float = 0.0        # the book slipped (px, signed): the reel
    askew: float = 0.0       # the hood knocked askew (signed): the reel
    legs: str = "stand"      # stand | crouch | air | trail | buckle
    step: int = 0            # walking: which foot is forward (side)
    fx: str = ""             # strike | pages | speed | dust
    fxk: float = 0.0
    variant: str = "sermon"  # concept thumbnails only: sermon | binder | stand
    leg: float = 0.0         # extra leg length (concept C, the stilt-legged stand)


def with_(p: Pose, **kw) -> Pose:
    return replace(p, **kw)


def rot(v, deg: float):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    return (v[0] * c - v[1] * s, v[0] * s + v[1] * c)


def m_rell(cx: float, cy: float, rx: float, ry: float, deg: float) -> set:
    """An ellipse turned by `deg` (screen coords, + clockwise)."""
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    r = max(rx, ry) + 1.0
    out = set()
    for y in range(math.floor(cy - r) - 1, math.ceil(cy + r) + 2):
        for x in range(math.floor(cx - r) - 1, math.ceil(cx + r) + 2):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            lx, ly = dx * c + dy * s, -dx * s + dy * c
            if (lx / max(rx, 0.3)) ** 2 + (ly / max(ry, 0.3)) ** 2 <= 1.0:
                out.add((x, y))
    return out


class Frame:
    """Body-local to screen for one side-view frame: origin at the hips, x forward, y up (negative), turned by the
    body's pitch."""

    def __init__(self, hip, pitch: float):
        self.hip, self.pitch = hip, pitch

    def __call__(self, lx: float, ly: float, extra: float = 0.0):
        v = rot((lx, ly), self.pitch + extra)
        return (self.hip[0] + v[0], self.hip[1] + v[1])

    def poly(self, pts, extra: float = 0.0, about=None):
        if about is None:
            return [self(x, y, extra) for (x, y) in pts]
        ox, oy = about
        out = []
        for (x, y) in pts:
            v = rot((x - ox, y - oy), extra)
            out.append(self(ox + v[0], oy + v[1]))
        return out


def stud(cv: Canvas, keep: set, x, y, c: str = "stone") -> None:
    x, y = round(x), round(y)
    cv.put(x, y, c)
    keep.add((x, y))


# --------------------------------------------------------------------------------------------------------- legs
def legs_side(cv: Canvas, p: Pose, cx: float, base: float) -> None:
    """Short, heavy legs in shaggy leaf-cut trousers, big gripping talons: it plants itself like a stand."""
    if p.legs == "air":
        for (dx, c) in ((-1, "void"), (1, "night")):
            cv.line(cx + dx, base - 6, cx + dx + 2, base - 3, c)
            cv.line(cx + dx + 2, base - 3, cx + dx + 4, base - 3, c)
        return
    if p.legs == "trail":
        cv.line(cx - 1, base - 5, cx - 6, base - 1, "void")
        cv.line(cx + 1, base - 5, cx - 4, base, "night")
        cv.line(cx - 4, base, cx - 2, base, "night")
        cv.put(cx - 7, base - 1, "night")
        return
    feet = ((-1.5, "void"), (1.5, "night")) if p.step == 0 else ((2.0, "void"), (-1.0, "night"))
    for (fx, c) in feet:
        bend = 1 if p.legs in ("crouch", "buckle") else 0
        if p.legs == "buckle" and c == "night":
            bend = 3
        cv.line(cx + fx * 0.5, base - 5 - p.leg, cx + fx + bend, base - 2, c)
        cv.line(cx + fx + bend, base - 2, cx + fx, base - 1, c)
        cv.line(cx + fx - 1, base, cx + fx + 3, base, c)          # three talons gripping forward
        cv.put(cx + fx - 2, base, c)                               # the hind talon
        if c == "night":
            cv.put(cx + fx + 3, base, "mauve")


def legs_front(cv: Canvas, p: Pose, cx: float, base: float, keep: set) -> None:
    sp = 3.2 if p.legs in ("crouch", "buckle") else 2.8
    for s in (-1, 1):
        fx = cx + s * sp
        c = "night" if s < 0 else "void"
        if p.legs == "air":
            cv.line(fx, base - 6, fx + s, base - 3, c)
            continue
        cv.line(fx, base - 4 - p.leg, fx, base - 1, c)
        for t in (-1.5, 0.0, 1.5):                                  # talons splayed
            cv.put(fx + t, base, c)
        cv.put(fx + s * 2.0, base, "void")
    if p.d == "front" and p.legs != "air":
        cv.put(cx - sp, base, "mauve")                             # one talon catches the light


def trousers(cv: Canvas, p: Pose, cx: float, base: float, view: str) -> set:
    """The shaggy feathered thighs, their ragged hem cut like torn leaves."""
    if view == "side":
        m = m_ell(cx + 0.3, base - 6.4, 3.4, 2.8) | m_poly([(cx - 3, base - 6), (cx + 3.4, base - 6), (cx + 2.6, base - 3.2),
                                                          (cx + 0.5, base - 2.6), (cx - 2.4, base - 3.4)])
    else:
        m = set()
        for s in (-1, 1):
            m |= m_ell(cx + s * 2.8, base - 6.0, 2.6, 2.6) | m_poly([(cx + s * 0.6, base - 6), (cx + s * 5.2, base - 6),
                                                                   (cx + s * 4.6, base - 3.0), (cx + s * 1.0, base - 3.2)])
    return m


# ---------------------------------------------------------------------------------------------------- the hood
def hood(cv: Canvas, keep: set, p: Pose, hc, hang: float, view: str) -> None:
    """The blind falconer's hood: a stitched leather dome with no eyes at all, a skirt over the nape, a braided
    top-knot, the brace strap at the back. It finds light without seeing: the head jerks to it like a needle."""
    hx, hy = hc
    ask = p.askew * 9.0
    if view == "side":
        a = hang + ask
        dome = m_rell(hx - 0.6, hy - 0.4, 3.5, 3.9, a)
        skirt = m_poly([(hx + v[0], hy + v[1]) for v in (rot(q, a) for q in ((-3.6, 0.4), (-4.2, 3.0), (-1.4, 3.6), (0.5, 2.0)))])
        cv.shade(dome | skirt, HOOD, ks=1)
        crescent(cv, dome, hx - 0.6, hy - 0.4, ("mauve", "plum"), only=("dusk", "plum"), deg=35.0)   # D9: lit leather
        for t in (-0.5, 0.5):                                    # the centre seam over the crown, stitched
            q = rot((math.sin(t) * 3.0 - 0.2, -math.cos(t) * 2.7 + 0.5), a)
            if (round(hx + q[0]), round(hy + q[1])) in dome:
                cv.put(hx + q[0], hy + q[1], "mauve")
        st = rot((-2.4, 1.6), a)
        cv.put(hx + st[0], hy + st[1], "night")                    # the brace strap
        cv.put(hx + st[0] - 1, hy + st[1] + 1, "night")
        kn = rot((-0.6, -3.8), a)
        k1, k2 = rot((-2.4, -5.6), a), rot((-0.2, -5.8), a)     # the braided top-knot, swept back
        cv.line(hx + kn[0], hy + kn[1], hx + k1[0], hy + k1[1], "plum")
        cv.line(hx + kn[0], hy + kn[1], hx + k2[0], hy + k2[1], "dusk")
        stud(cv, keep, hx + k2[0], hy + k2[1], "mauve")
        return
    hx = hx + p.tilt + p.askew * 2.0
    dome = m_ell(hx, hy, 4.5, 4.1)
    skirt = m_poly([(hx - 4.4, hy + 0.8), (hx + 4.4, hy + 0.8), (hx + 4.8, hy + 3.6), (hx - 4.8, hy + 3.6)])
    cv.shade(dome | skirt, HOOD, ks=1)
    crescent(cv, dome, hx, hy, ("mauve", "plum"), only=("dusk", "plum"), deg=35.0)   # D9: the leather catches the moon
    top = hy - 4.0
    if view == "front":
        # D9: the stitched seams where eyes would be read as its blind "eyes": a dark slit with stitches over it
        for s_ in (-1, 1):
            for dx in (1.5, 2.5, 3.5):
                cv.put(hx + s_ * dx, hy + 1.2, "night")
            cv.put(hx + s_ * 1.5, hy + 0.4, "mauve" if s_ < 0 else "plum")
            cv.put(hx + s_ * 3.5, hy + 0.4, "mauve" if s_ < 0 else "plum")
            cv.put(hx + s_ * 2.5, hy + 2.0, "plum" if s_ < 0 else "dusk")
    else:
        for k in range(3):                                         # the laces up the back of the hood
            cv.put(hx - 1, hy + k * 1.2 - 0.6, "mauve")
            cv.put(hx + 1, hy + k * 1.2, "mauve")
        cv.line(hx, top + 1, hx, hy + 3, "night")
        cv.line(hx - 4, hy + 2, hx + 4, hy + 2, "night")           # the brace strap
    cv.line(hx, top, hx - 1.0, top - 2.6, "plum")                  # the top-knot: one braided tuft
    cv.put(hx + 1, top - 1, "dusk")
    stud(cv, keep, hx - 1.0, top - 2.6, "mauve")


def beak_side(cv: Canvas, keep: set, p: Pose, hc, hang: float) -> None:
    """The hooked beak out from under the hood: dark horn, and its hook gilded like an illuminated letter: the light
    it stole, on the very thing that strikes. It gapes in the tell."""
    hx, hy = hc
    a = hang + p.askew * 9.0
    sc = 1.0 - 0.45 * p.turn
    P = lambda x, y: (hx + rot((x * sc + 0.6 * (1 - sc), y), a)[0], hy + rot((x * sc + 0.6 * (1 - sc), y), a)[1])
    g = 3.4 * p.beak
    up_ = [P(1.8, -1.6), P(4.4, -1.2), P(6.4, 0.2), P(7.2, 2.6), P(6.2, 5.4), P(5.0, 3.6), P(2.0, 2.8)]
    lo = [P(2.4, 2.6 + 0.2 * g), P(4.6, 3.0 + 0.6 * g), P(4.0, 4.0 + g), P(2.4, 3.8 + 0.5 * g)]
    if p.beak > 0.15:
        cv.fill(m_poly([P(2.2, 2.4), P(5.0, 3.0), P(4.0, 4.0 + g), P(2.2, 3.6 + 0.4 * g)]), "void")
    cv.shade(m_poly(lo), BEAK, ks=1)
    cv.shade(m_poly(up_), BEAK, ks=1)
    ridge, curve, tip = GILT[p.gilt]
    r0, r1 = P(3.0, -1.0), P(5.4, -0.2)
    for (x, y) in m_line(r0[0], r0[1], r1[0], r1[1]):          # the gilt runs along the ridge, round the hook
        stud(cv, keep, x, y, ridge)
    for (x, y) in (P(6.3, 1.0), P(6.6, 2.4), P(6.3, 3.6)):
        stud(cv, keep, x, y, curve)
    t = P(5.7, 4.8)
    stud(cv, keep, t[0], t[1], tip)
    if p.beak > 0.4:                                               # the lower bill gilded too: the gape blazes
        lt = P(4.6, 3.6 + g)
        stud(cv, keep, lt[0], lt[1], curve)
    if p.gilt == "flare":                                          # it blazes: the light spills off the hook
        for (x, y) in (P(8.4, 1.4), P(7.8, 5.2)):
            stud(cv, keep, x, y, "apricot")


def beak_front(cv: Canvas, keep: set, p: Pose, hx: float, hy: float) -> None:
    hx = hx + p.tilt + p.askew * 2.0
    g = 1.6 * p.beak
    y0 = hy + 1.4
    m = m_poly([(hx - 2.8, y0), (hx + 2.8, y0), (hx + 2.4, y0 + 3.0 + g), (hx + 0.8, y0 + 5.6 + g), (hx, y0 + 6.4 + g),
                (hx - 0.8, y0 + 5.6 + g), (hx - 2.4, y0 + 3.0 + g)])
    cv.shade(m, ("night", "dusk", "plum"), ks=1)
    if p.beak > 0.15:
        cv.line(hx, y0 + 1, hx, y0 + 2.8 + g, "void")
        cv.put(hx + 1, y0 + 2 + g, "void")
    ridge, curve, tip = GILT[p.gilt]
    stud(cv, keep, hx, y0 + 0.6, ridge)
    stud(cv, keep, hx, y0 + 1.6, ridge)
    stud(cv, keep, hx, y0 + 2.8 + g * 0.5, curve)
    stud(cv, keep, hx, y0 + 4.0 + g, curve)
    stud(cv, keep, hx, y0 + 5.2 + g, curve)
    stud(cv, keep, hx, y0 + 6.2 + g, tip)
    if p.gilt == "flare":
        stud(cv, keep, hx - 2, y0 + 6.4 + g, "apricot")
        stud(cv, keep, hx + 2, y0 + 6.4 + g, "apricot")


# ---------------------------------------------------------------------------------------------------- the book
def book_side(cv: Canvas, keep: set, p: Pose, F) -> None:
    """The great book strapped open on its back, as big as the bird. D9 (the side read as a slab: the book stood up
    behind the head like a door): it lies open on the hunched back like a lectern's desk, sloping down to the tail,
    the camera looking down on it, so it shows the same open-book icon as the back view: two pages either side of a
    gutter running across the back, close text on each, the board's dark edge under them, brass corners, the ribbon
    hanging from the gutter, the strap round the bird. The hooded head is the highest point."""
    sl = p.slip
    tilt = -8.0 * p.riffle + 12.0 * sl
    q = lambda pts: F.poly([(x - 0.8 * sl, y + 1.4 * abs(sl)) for (x, y) in pts], tilt, about=(-7.0, -10.0))
    tf, tb = (-2.6, -16.2), (-12.6, -10.6)         # the book's far (top) edge: shoulders -> tail
    bf, bb = (-2.2, -11.0), (-12.2, -5.4)          # its near (bottom) edge, toward the camera
    gm = 0.48                                      # where the gutter crosses (front page a little smaller: it slopes up)
    L = lambda a, b, t: (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
    board = m_poly(q([(tf[0] + 0.6, tf[1] - 0.4), (bf[0] + 0.6, bf[1] + 1.4), (bb[0] - 0.6, bb[1] + 1.4),
                      (tb[0] - 0.6, tb[1] - 0.4)]))
    cv.shade(board, COVER, ks=1)
    gt, gb = L(tf, tb, gm), L(bf, bb, gm)
    front = m_poly(q([tf, bf, gb, gt]))
    back = m_poly(q([gt, gb, bb, tb]))
    cv.shade(front, ("plum", "mauve", "mauve"), ks=1)   # the front page tips up toward the moon: the lighter one
    cv.shade(back, PAGES, ks=1)
    a, b = q([gt, gb])
    cv.line(a[0], a[1], b[0], b[1], "void")                          # the gutter, across the back
    for (u0, u1, pg, col) in ((0.18, 0.40, front, "dusk"), (0.58, 0.84, back, "dusk")):   # close text on each page
        for v in (0.30, 0.62):
            e0 = q([L(L(tf, bf, v), L(tb, bb, v), u0)])[0]
            e1 = q([L(L(tf, bf, v), L(tb, bb, v), u1)])[0]
            for (x, y) in m_line(e0[0], e0[1], e1[0], e1[1]):
                if (x, y) in pg:
                    cv.put(x, y, "night" if v < 0.5 else "dusk")     # D9: dark text so the pages read as a book
    for c in q([(tf[0] + 0.2, tf[1] - 0.2), (tb[0] - 0.2, tb[1] - 0.2)]):
        stud(cv, keep, c[0], c[1], "stone")                          # brass corners on the board
    sa, sb = q([(bb[0] + 2.6, bb[1] - 0.6), (bb[0] + 3.4, bb[1] + 3.6)])
    cv.line(sa[0], sa[1], sb[0], sb[1], "void")                      # the strap that holds it on
    rb = q([(gb[0], gb[1] + 1.2), (gb[0] + 0.4, gb[1] + 4.4)])
    cv.line(rb[0][0], rb[0][1], rb[1][0], rb[1][1], "wine")          # the ribbon marker hanging from the gutter
    if p.riffle > 0.05:                                              # pages lifting off the front of the book
        for j in range(1 + round(p.riffle * 2)):
            a0 = q([L(tf, bf, 0.3 + 0.3 * j)])[0]
            a1 = q([(tf[0] + 1.2 + 0.8 * j, tf[1] - 2.0 - 2.4 * p.riffle + 2.0 * j)])[0]
            cv.line(a0[0], a0[1], a1[0], a1[1], "mauve" if j == 0 else "plum")
    if p.page >= 0.0:                                                # the tic: a page turns over, back to front
        k = p.page
        tip = L(gt, tf, 0.0) if k <= 0 else None
        xe = gt[0] - (tb[0] - gt[0]) * math.cos(k * math.pi) * 0.9
        ye = gt[1] - 4.0 * math.sin(k * math.pi)
        lf = m_poly(q([gt, (xe, ye), (xe + 0.4, ye + 3.6), (gb[0], gb[1] - 1.0)]))
        cv.shade(lf, ("plum", "mauve", "mauve"), ks=1)
        e0, e1 = q([gt, (xe, ye)])
        cv.line(e0[0], e0[1], e1[0], e1[1], "mauve")


def book_cover_front(cv: Canvas, keep: set, p: Pose, cx: float, top: float) -> None:
    """From the front the book is hidden behind the mantled wings; in the tell its pages riffle up over its
    shoulders, either side of the hood."""
    c = cx + p.slip
    for s in (-1, 1):
        for k in range(1 + round(p.riffle)):
            x = c + s * (4.0 + k * 2.4)
            cv.line(x, top + 1.0, x - s * 0.6, top - 1.0 - p.riffle * 2.4, "mauve" if k == 0 else "plum")


def book_open_back(cv: Canvas, keep: set, p: Pose, cx: float, top: float, h: float, half: float = 10.5) -> None:
    """From behind: the book lying open on its back, two pages of close text, the gutter, the ribbon, the strap:
    the soft side, a lighter mass than anything on its front."""
    sl = p.slip
    cx = cx + sl
    lift = 2.2 * p.riffle
    tilt = 0.6 * sl
    cover = m_poly([(cx - half, top + 1.0 - tilt), (cx, top - 0.5), (cx + half, top + 1.0 + tilt),
                    (cx + half - 0.4, top + h + 1.0 + tilt), (cx, top + h), (cx - half + 0.4, top + h + 1.0 - tilt)])
    cv.shade(cover, COVER, ks=1)
    for s in (-1, 1):
        lf = lift if s > 0 else lift * 0.5
        pg = m_poly([(cx + s * 0.5, top + 0.4 - lf), (cx + s * (half - 1.0), top + 1.4 - lf + s * tilt),
                     (cx + s * (half - 1.3), top + h + s * tilt), (cx + s * 0.5, top + h - 0.6)])
        cv.shade(pg, PAGES, ks=1)
        for ln in range(max(1, round((h - 3.0) / 2.0))):            # the close text, in night
            ly = top + 2.6 + ln * 2.0 - lf * 0.5 + (s * tilt * 0.5)
            ln_len = (half - 4.6) if ln % 2 == 0 else (half - 6.0)
            x0 = cx + s * 2.0
            cv.line(x0, ly, x0 + s * ln_len, ly, "dusk" if ln == 2 else "night")
    cv.line(cx, top - 0.5, cx, top + h - 0.5, "void")              # the gutter
    stud(cv, keep, cx + half - 1.6, top + 1.8 - lift + tilt, "stone")  # a corner of the right-hand page catches the moon
    cv.line(cx, top + h, cx + 0.4, top + h + 2.6, "wine")           # the ribbon marker
    cv.put(cx - 0.4, top + h + 3.0, "wine")
    if p.page >= 0.0:                                                # the tic: a page turns over, right to left
        k = p.page
        xe = cx + (half - 1.5) * math.cos(k * math.pi)
        ye = top - 3.6 * math.sin(k * math.pi)
        lf = m_poly([(cx + 0.4, top + 0.2), (xe, ye), (xe, ye + h * 0.55), (cx + 0.4, top + h * 0.6)])
        cv.shade(lf, PAGES, ks=1)
        cv.line(cx, top, xe, ye, "mauve")
