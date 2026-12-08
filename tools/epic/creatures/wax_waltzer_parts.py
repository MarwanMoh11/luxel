#!/usr/bin/env python3
"""The wax waltzers (kind `wax_waltzer`, D4J 2026-12-04): the Last Dancer's guests, drawn in the Doorman's style.

Two ball guests who danced too close to her candles and melted into one candle, still in a waltz hold: a gentleman in
a tailcoat and bow tie and a lady with her hair up in a bun and a corsage, facing each other at arm's length, their
joined hands raised in an arch between them, their hems run together into one puddle and a train of wax on the floor.
Their heads are two fat candle stubs far too big for their little bodies (the wrong proportion), a wick and a flame on
each (their stolen light). Their faces are melted: hollow sockets with cold pin pupils, a sagging mouth, wax run off
the jaw, a bead that runs down her cheek. The idle tic: they bow to each other and their two flames touch.

Built on a turntable so the twirl really spins: `spin` turns the pair about the middle of their hold (0 = he stands
screen-left, she screen-right, side by side), each faces the other, and `present` turns both a little toward (+) or
away from (-) the camera, so the front view shows both faces and the back view both backs.
Values follow the Curfew Keeper (BRIEF_D4E): bodies in void/night/dusk, faces one step lighter (dusk, plum, a mauve
brow), cold pupils, and ONE warm thing: the two flames. D9 (2026-12-07): no moon-blue rim; the silhouette's lit edge is
one step up its own material (d9_inward) and the light sits inside: the wax's sheen and drips on the candle heads, a
lit cheek, his shirt front and lapel, her gown's fold, the joined gloves, the puddle's wet lip. No baked shadow;
their puddle is the floor contact. Drawn at final size (about 21 px tall without the flames).
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass, field, replace
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from warden_parts import Canvas, m_ell, m_poly  # noqa: E402
from d9_inward import STEP_COOL, flame, inward_rim, outline  # noqa: E402  (D9: the lit edge moved inward; local copies)

FW, FH = 40, 40
AX, AY = 20, 36

COAT = ("void", "night", "dusk")      # his tailcoat
GOWN = ("night", "dusk", "plum")      # her gown, one step warmer than his coat
WAX = ("dusk", "plum", "plum")        # the candle heads (D9: a step up, as the Valet's mask: the faces lead; the
                                      # lit lip and sheen are mauve, drawn by _head)
PUDDLE = ("void", "night", "dusk")    # their hems run together on the floor
REACH = 5.0                           # half the hold: each stands this far from its middle


@dataclass
class Pose:
    spin: float = 0.0          # degrees the pair has turned about the middle of the hold (+ = he comes toward you)
    present: float = 0.0       # degrees both turn toward the camera (+) or away (-) while facing each other
    trail: float = 0.0         # screen direction the train runs (degrees: 180 = screen left, 270 = up, 90 = down)
    bob: float = 0.0           # whole pair down (+) / up (-)
    dip: float = 0.0           # 0..1 the tell: he leans over her, she bends back, away from him
    bow: float = 0.0           # 0..1 the tic: they bow to each other, heads meeting over the arch
    loll: float = 0.0          # 0..1 heads thrown out from each other (dizzy / staggered)
    sway: float = 0.0          # px sideways
    tilt: float = 0.0          # degrees the whole pair tips (+ = clockwise; the slide, the dizzy wobble)
    rise: float = 1.0          # 0..1 how much of them has risen out of the pool (0 = only the pool)
    melt: float = 0.0          # 0..1 slumping into the pool (death)
    flare: float = 0.0         # 0..1 the hem flung out into a disc (the twirl)
    train: float = 1.0         # how far the train of wax runs (the slide streams it)
    flames: tuple = (1.0, 1.0)  # his, hers: 0 out, <0.45 ember, 1 lit, 1.3 tall, >=1.7 flared
    kiss: float = 0.0          # 0..1 the flames lean in; 1 = they touch and burn as one over the arch
    stream: tuple = (0.0, 0.0)  # flames blown by motion: dx, dy
    eyes: str = "open"         # open | wide | shut | hot | dizzy | down
    hold: float = 1.0          # 1 = joined hands raised, 0 = let go
    smoke: float = -1.0        # >= 0: smoke from snuffed wicks (phase 0..1)
    drip: float = -1.0         # 0..1 the bead on her cheek; -1 none
    lit_face: float = 0.0      # 0..1 the flared flames light their crowns
    shake: float = 0.0         # px jitter
    crack: float = 0.0         # 0..1 War-cracked: a split down each head
    extra: dict = field(default_factory=dict)


def with_(p: Pose, **kw) -> Pose:
    return replace(p, **kw)


def _hl(cv: Canvas, keep: set, x: float, y: float, c: str, hold: bool = True) -> None:
    """D9: a highlight inside the figure only (never grows the silhouette); `hold` keeps it through the edge pass."""
    q = (round(x), round(y))
    if q in cv.px:
        cv.px[q] = c
        if hold:
            keep.add(q)


def rot_cv(cv: Canvas, keep: set, px: float, py: float, deg: float) -> tuple[Canvas, set]:
    """Rotate a canvas about (px, py) by nearest-neighbour inverse mapping (+deg = clockwise on screen)."""
    if abs(deg) < 0.5 or not cv.px:
        return cv, keep
    rad = math.radians(deg)
    ca, sa = math.cos(rad), math.sin(rad)
    out = Canvas(cv.w, cv.h)
    k2 = set()
    for y in range(cv.h):
        for x in range(cv.w):
            dx, dy = x - px, y - py
            sq = (round(px + dx * ca + dy * sa), round(py - dx * sa + dy * ca))
            c = cv.px.get(sq)
            if c is not None:
                out.px[(x, y)] = c
                if sq in keep:
                    k2.add((x, y))
    return out, k2


def rot_pt(x: float, y: float, px: float, py: float, deg: float) -> tuple[float, float]:
    """Where a point lands under rot_cv's rotation."""
    a = math.radians(deg)
    dx, dy = x - px, y - py
    return px + dx * math.cos(a) - dy * math.sin(a), py + dx * math.sin(a) + dy * math.cos(a)


def view_of(face: float) -> tuple[str, int]:
    """(view, look) for a figure facing `face` degrees (0 = the camera, 90 = screen right, 180 = away).
    front and back views are 3/4: `look` (-1 / 0 / 1) says which way the face turns."""
    a = face % 360.0
    if a <= 62.0 or a >= 298.0:
        return "front", (1 if 12.0 < a <= 62.0 else (-1 if 298.0 <= a < 348.0 else 0))
    if 118.0 <= a <= 242.0:
        return "back", (1 if a < 168.0 else (-1 if a > 192.0 else 0))
    return ("right", 1) if a < 180.0 else ("left", -1)


# ---------------------------------------------------------------------------------------------------------- figures
def _torso(cv: Canvas, keep: set, who: str, view: str, x: float, w: float) -> None:
    """His tailcoat or her gown, from the shoulders to the hem line w (where it runs into the shared puddle)."""
    ramp = COAT if who == "gent" else GOWN
    if who == "gent":
        top, sh, wa, hem = w - 8, 2.8, 1.8, 2.6
    else:
        top, sh, wa, hem = w - 6, 2.1, 1.3, 3.8
    if view in ("front", "back"):
        m = m_poly([(x - sh, top), (x + sh, top), (x + wa, w - 3), (x + hem, w), (x - hem, w), (x - wa, w - 3)])
    else:
        s = 1 if view == "right" else -1
        m = m_poly([(x - 1.8 * s, top), (x + 1.6 * s, top), (x + 1.1 * s, w - 3), (x + 2.4 * s, w),
                    (x - 2.8 * s, w), (x - 1.6 * s, w - 3)])
    cv.shade(m, ramp)
    xi, ti, wi = round(x), round(top), round(w)
    if who == "gent":
        if view == "front":
            # dark lapels round a dusk shirt front, the bow tie at the throat (wine wings, a void knot), one button
            cv.line(xi, ti + 1, xi, ti + 3, "dusk")
            for q, c in (((xi - 1, ti), "wine"), ((xi + 1, ti), "wine"), ((xi, ti), "void"), ((xi, wi - 3), "stone")):
                cv.put(q[0], q[1], c)
                keep.add(q)
            _hl(cv, keep, xi, ti + 1, "mauve")      # D9: the shirt front catches the flames' light,
            _hl(cv, keep, xi, ti + 2, "plum")
            _hl(cv, keep, xi - 1, ti + 2, "plum")   # and the lit lapel's roll
        elif view == "back":
            cv.line(xi, ti + 3, xi, wi, "void")        # the tails split at the back seam
            cv.put(xi - 2, wi, "night")
            cv.put(xi + 2, wi, "night")
            _hl(cv, keep, xi - 1, ti + 1, "plum")   # D9: the lit shoulder blade under the coat
        else:
            s = 1 if view == "right" else -1
            q = (round(x + 1.6 * s), ti)
            cv.put(q[0], q[1], "wine")                  # the bow tie's wing
            keep.add(q)
            cv.line(x - 1.8 * s, w - 4, x - 3.8 * s, w, "night")   # a tail kicks out behind
            cv.put(x - 3.8 * s, w, "void")
            _hl(cv, keep, x + 0.6 * s, ti + 1, "mauve")              # D9: the shirt front, lit
            _hl(cv, keep, x + 0.6 * s, ti + 2, "plum")
    else:
        if view == "front":
            for q, c in (((xi - 1, ti + 1), "wine"), ((xi, ti + 1), "rose")):   # a corsage at her bodice
                cv.put(q[0], q[1], c)
                keep.add(q)
            cv.line(xi - 2, wi - 1, xi + 2, wi - 1, "plum")          # the gown's lit fold
            _hl(cv, keep, xi - 1, ti + 3, "plum")                     # D9: the bodice's lit side and a fold of the
            _hl(cv, keep, xi - 2, wi - 2, "mauve")                    # skirt catching the flames
        elif view == "back":
            cv.line(xi - 1, ti + 1, xi + 1, ti + 3, "night")   # her lacing
            cv.line(xi + 1, ti + 1, xi - 1, ti + 3, "night")
            _hl(cv, keep, xi - 2, wi - 1, "plum")              # D9: the skirt's lit fold behind
        else:
            s = 1 if view == "right" else -1
            q = (round(x + 1.0 * s), ti + 1)
            cv.put(q[0], q[1], "wine")           # the corsage, seen from the side
            keep.add(q)
            cv.put(x - 2.6 * s, w - 2, "plum")   # the bustle behind
            cv.put(x - 3.0 * s, w - 1, "dusk")
            _hl(cv, keep, x - 0.5 * s, w - 1, "mauve")   # D9: the skirt's fold in front


def _head(cv: Canvas, keep: set, who: str, view: str, look: int, x: float, hy: float, p: Pose) -> tuple[int, int]:
    """A candle stub for a head, its crown melted into a lip, wax run off the jaw. Returns the wick's tip."""
    big = who == "gent"
    hw, hh = (3.5, 4.5) if big else (3.0, 4.0)        # a candle: a stub taller than it is wide
    if view in ("left", "right"):
        hw -= 0.3
    x0, x1 = round(x - hw), round(x + hw) - 1
    y0, y1 = round(hy - hh), round(hy + hh) - 1
    m = {(xx, yy) for xx in range(x0, x1 + 1) for yy in range(y0, y1 + 1)}
    m -= {(x0, y1), (x1, y1), (x1, y0)}                # round the jaw's corners and the far crown
    m |= {(x0 + 1, y1 + 1), (x1 - 1, y1 + 1)} if big else set()
    cv.shade(m, WAX)
    top = min(q[1] for q in m)
    bot = max(q[1] for q in m)
    cx_, cy_ = round(x - 0.5), round(hy)
    for q in m:   # the melted lip catches the light on the lit side
        if q[1] == top and q[0] <= cx_:
            cv.put(q[0], q[1], "mauve")
    # D9: the wax's sheen down the candle's lit shoulder (where the moon rim was), a stone glint on the lip
    lx0 = min(q[0] for q in m if q[1] == top + 1)
    for k in range(1, 3):
        q = (lx0, top + k)
        if q in m:
            cv.put(q[0], q[1], "mauve")
            keep.add(q)
    # old wax run down from the crown (the candle's drips), lit on the near side
    for (dx, ln) in (((-2, 3), (1, 2)) if big else ((-1, 2),)):
        for k in range(ln):
            q = (cx_ + dx, top + 1 + k)
            if q in m and cv.get(*q) not in ("mauve",):
                cv.put(q[0], q[1], "mauve" if dx < 0 else "dusk")
    # wax run off the jaw onto the collar
    drips = ((-2, 2), (2, 1)) if big else ((-1, 1), (2, 2))
    if view == "back":
        drips = ((-1, 1), (2, 2)) if big else ((1, 1),)
    for (dx, ln) in drips:
        for k in range(ln):
            q = (cx_ + dx, bot + 1 + k)
            cv.put(q[0], q[1], "plum" if k == 0 else "dusk")
            keep.add(q)
    if p.crack > 0.0:   # War cracks the wax: one clean jagged split down the head, a pale chip where it starts
        path = ((1, 1), (2, 2), (1, 3), (2, 4), (2, 5))
        for k, (dx, dy) in enumerate(path[:int(2 + 3 * p.crack)]):
            q = (cx_ + dx, top + dy)
            if q in m:
                cv.put(q[0], q[1], "void")
                keep.add(q)
                e = (q[0] - 1, q[1])   # the split's lit edge: one mauve line beside the dark one
                if e in m:
                    cv.put(e[0], e[1], "mauve")
                    keep.add(e)
        cv.put(cx_ + 1, top, "stone")
        keep.add((cx_ + 1, top))
    ey = cy_
    if view == "front":
        lx = cx_ + look
        cv.line(lx - 2, ey - 2, lx + 1, ey - 2, "stone" if p.lit_face > 0.4 else "mauve")
        for sx in ((-2, 1) if big else (-2, 1)):
            _socket(cv, keep, lx + sx, ey, p, big, look)
        _mouth(cv, keep, lx, ey + 2 + (1 if big else 0), p, big, 0)
        _hl(cv, keep, lx - 3, ey + 1, "mauve")      # D9: the lit cheek beside the socket
        if big:   # his melted moustache: two curls of dark wax over the mouth
            for q in ((lx - 2, ey + 2), (lx - 1, ey + 2), (lx + 1, ey + 2), (lx + 2, ey + 2), (lx - 3, ey + 1), (lx + 3, ey + 1)):
                cv.put(q[0], q[1], "night")
                keep.add(q)
        else:     # her lashes
            for q in ((lx - 3, ey - 1), (lx + 2, ey - 1)):
                cv.put(q[0], q[1], "night")
                keep.add(q)
        if not big and p.drip >= 0.0:
            q = (lx + 2, round(ey + 1 + p.drip * 5.0))
            cv.put(q[0], q[1], "mauve")
            keep.add(q)
        if not big:   # her bun peeks out on the far side of her head
            cv.shade(m_ell(x - look * 3.0, hy - 2.2, 1.5, 1.4), ("night", "dusk", "plum"))
    elif view in ("left", "right"):
        s = 1 if view == "right" else -1
        cv.put(cx_ - 2 * s, ey - 2, "mauve")
        _hl(cv, keep, cx_ - s, ey - 2, "stone")       # D9: the brow's glint and the lit cheek under the socket
        _hl(cv, keep, cx_ + s, ey + 2, "mauve")
        _socket(cv, keep, cx_ + s, ey, p, big, s, side=True)
        nose = (cx_ + (4 if big else 3) * s, ey + 1)   # the nose: a run of wax hanging off the face
        for q, c in ((nose, "plum"), ((nose[0], nose[1] + 1), "dusk")):
            cv.put(q[0], q[1], c)
            keep.add(q)
        _mouth(cv, keep, cx_ + 2 * s, ey + 2, p, big, s)
        if big:   # the moustache's near curl
            for q in ((cx_ + 2 * s, ey + 2), (cx_ + 3 * s, ey + 2), (cx_ + 4 * s, ey + 1)):
                cv.put(q[0], q[1], "night")
                keep.add(q)
        if not big:
            if p.drip >= 0.0:
                q = (cx_ + 2 * s, round(ey + 1 + p.drip * 5.0))
                cv.put(q[0], q[1], "mauve")
                keep.add(q)
            cv.shade(m_ell(x - 3.0 * s, hy - 1.6, 1.6, 1.5), ("night", "dusk", "plum"))   # her bun behind
    else:
        if not big:   # her bun, a melted knot with a comb's 1 px glint
            cv.shade(m_ell(x, hy - 0.8, 1.9, 1.7), ("night", "dusk", "plum"))
            q = (cx_ + 1, round(hy) - 2)
            cv.put(q[0], q[1], "stone")
            keep.add(q)
    wick = (cx_, top - 1)
    cv.put(wick[0], wick[1], "void")
    keep.add(wick)
    return wick


def _socket(cv: Canvas, keep: set, x: int, y: int, p: Pose, big: bool, look: int, side: bool = False) -> None:
    """A hollow socket with a cold pin pupil (ice) set toward where they look."""
    e = p.eyes
    if e == "shut":
        for q in ((x, y + 1), (x + 1, y + 1)) if big and not side else ((x, y + 1),):
            cv.put(q[0], q[1], "night")
            keep.add(q)
        return
    cells = [(x, y), (x, y + 1)] + ([(x + 1, y), (x + 1, y + 1)] if big and not side else [])
    if e == "wide":
        cells.append((x, y - 1))
    for q in cells:
        cv.put(q[0], q[1], "void")
        keep.add(q)
    px_ = x + (1 if (big and not side and look > 0) else 0)
    pup = (px_, y + 1) if e in ("hot", "down") else (px_, y)
    if e == "dizzy":
        pup = (x, y + 1) if look > 0 else (x + (1 if big and not side else 0), y)
    cv.put(pup[0], pup[1], "sky" if e == "hot" else "ice")


def _mouth(cv: Canvas, keep: set, x: int, y: int, p: Pose, big: bool, side: int) -> None:
    """A sagging mouth that droops at one corner (open in the dip and the stagger)."""
    pts = [(x - 1, y), (x, y), (x + 1, y + 1)] if side == 0 else [(x, y), (x - side, y + 1)]
    for q in pts:
        cv.put(q[0], q[1], "night")
        keep.add(q)
    if p.eyes in ("wide", "hot", "shut"):
        q = (x, y + 1) if side == 0 else (x, y + 1)
        cv.put(q[0], q[1], "void")
        keep.add(q)


# ------------------------------------------------------------------------------------------------------------ couple
def _puddle(cv: Canvas, bx: float, by: float, half: float, p: Pose) -> None:
    """Their hems run together into one puddle, a train of wax trailing behind (no baked shadow)."""
    rx = max(5.5, half + 4.5) + 3.5 * p.flare + 3.5 * p.melt
    ry = 2.0 + 0.9 * p.flare + 0.8 * p.melt
    m = m_ell(bx, by - 0.5, rx, ry)
    if p.flare < 0.3 and p.train > 0:
        a = math.radians(p.trail)
        tx, ty = math.cos(a), math.sin(a)
        for k in range(1, 5):
            r = k * 2.2 * p.train
            m |= m_ell(bx + tx * (rx - 2 + r * 0.6), by - 0.5 + ty * (ry + r * 0.5), max(1.0, 2.8 - k * 0.45), 1.3)
    cv.shade(m, PUDDLE, ks=1, kl=1)
    if p.flare > 0.3:   # the flung hem: scalloped folds round the rim
        for k in range(12):
            a = k / 12.0 * math.tau + math.radians(p.spin)
            cv.put(bx + math.cos(a) * (rx - 0.5), by - 0.5 + math.sin(a) * (ry - 0.4), "plum" if k % 2 else "dusk")
    cv.put(bx - rx + 2, by - 1.5, "plum")   # wet wax on the lit lip
    for q, c in (((bx - rx + 3, by - 1.5), "mauve"), ((bx - rx + 4, by - 2.0), "plum")):   # D9: its sheen
        if (round(q[0]), round(q[1])) in cv.px:
            cv.put(q[0], q[1], c)


def draw(p: Pose) -> tuple[Image.Image, list]:
    """One frame: the image and its flames [[x, y, size], ...] (for an overlay that draws them above the dark)."""
    cv = Canvas(FW, FH)
    fx = Canvas(FW, FH)
    keep: set = set()
    bx = AX + p.sway + p.shake
    by = AY
    reach = REACH
    sa = math.radians(p.spin)
    half = abs(math.cos(sa)) * reach
    if p.rise <= 0.02:
        _puddle(cv, bx, by, half * p.melt, p)
        bu = float(p.extra.get("bulge", 0.0))
        if bu > 0:   # the pool about to rise: a dome swelling in its middle, a wick breaking the skin
            cv.shade(m_ell(bx, by - 1.5 - bu, 3.0 + bu, 1.2 + 1.6 * bu), ("night", "dusk", "plum"))
            if bu >= 0.9:
                cv.put(bx - 1, by - 4 - round(2 * bu), "void")
        out = outline(inward_rim(cv, keep, step=STEP_COOL))
        if p.smoke >= 0:
            flame(fx, bx - 2, by - 3, 0.0, smoke=p.smoke)
            flame(fx, bx + 3, by - 3, 0.0, smoke=p.smoke, seed=1)
        im = out.image()
        im.alpha_composite(fx.image())
        return im, []
    _puddle(cv, bx, by, half, p)
    sink = (1.0 - p.rise) * 18.0
    w = by - 1.5 + p.bob + sink
    figs = []
    for who, sgn in (("gent", -1.0), ("lady", 1.0)):
        sx = sgn * reach * math.cos(sa)
        dz = -sgn * reach * math.sin(sa)          # + = toward the camera
        face = math.degrees(math.atan2(-sgn * math.cos(sa), sgn * math.sin(sa))) % 360.0   # toward the partner
        # turn toward (present > 0) or away from the camera, the short way round
        target = 0.0 if p.present >= 0 else 180.0
        diff = ((target - face + 540.0) % 360.0) - 180.0
        face = face + max(-abs(p.present), min(abs(p.present), diff))
        figs.append((dz, who, sx, face))
    figs.sort()
    body = Canvas(FW, FH)
    wicks: dict = {}
    shoulders: dict = {}
    heads: dict = {}
    for (dz, who, sx, face) in figs:
        view, look = view_of(face)
        fig = Canvas(FW, FH)
        fk: set = set()
        x = bx + sx * (1.0 - 0.3 * p.melt)
        wy = w + dz * 0.45
        _torso(fig, fk, who, view, x, wy)
        toward = 1.0 if sx < -0.01 else (-1.0 if sx > 0.01 else (1.0 if who == "gent" else -1.0))   # to the partner
        hx = x - toward * 2.0 * p.loll
        hy = wy - (12.5 if who == "gent" else 10.0)
        wk = _head(fig, fk, who, view, look, hx, hy, p)
        sh = (x + toward * (1.5 if who == "gent" else 1.2), wy - (7.0 if who == "gent" else 5.0))
        # the dip (the tell): he leans over her toward her side, she bends back away from him;
        # the bow (the tic): each bows toward the other from the waist
        ang = 0.0
        if p.dip > 0:
            away = 1.0 if (figs[0][2] < figs[1][2]) else -1.0   # screen direction from him to her
            ang = (16.0 if who == "gent" else 34.0) * p.dip * away
        if p.bow > 0 and abs(math.cos(sa)) > 0.3:
            ang += 8.0 * p.bow * toward
        if abs(ang) > 0.5:
            pv = (x, wy - 1.5)
            fig, fk = rot_cv(fig, fk, pv[0], pv[1], ang)
            wk = rot_pt(wk[0], wk[1], pv[0], pv[1], ang)
            sh = rot_pt(sh[0], sh[1], pv[0], pv[1], ang)
        body.px.update(fig.px)
        keep = (keep - set(fig.px)) | fk
        wicks[who], shoulders[who], heads[who] = wk, sh, (hx, hy)
    # the hold: his hand and hers joined, raised in an arch between them (dropped when they let go)
    if p.hold > 0.15 and p.rise > 0.6 and abs(math.cos(sa)) > 0.3:
        g, l = shoulders["gent"], shoulders["lady"]
        mx = (g[0] + l[0]) / 2.0
        my = min(g[1], l[1]) - 4.0 * p.hold + 1.0 * p.bow
        for (sx_, sy_) in (g, l):
            body.line(sx_, sy_, mx, my, "night")
        body.put(mx, my, "mauve")                     # D9: the joined gloves catch the light (were dusk)
        body.put(mx - 1, my + 1, "plum") if (round(mx - 1), round(my + 1)) in body.px else None
        keep.add((round(mx), round(my)))
    if abs(p.tilt) > 0.5:
        body, keep = rot_cv(body, keep, bx, by - 2, p.tilt)
        wicks = {k: rot_pt(v[0], v[1], bx, by - 2, p.tilt) for k, v in wicks.items()}
    if p.melt > 0:
        body, keep = _slump(body, keep, by, p.melt)
        wicks = {k: (bx + (v[0] - bx) * (1 + p.melt * 0.3), v[1] + (by - v[1]) * p.melt * 0.62) for k, v in wicks.items()}
    if sink > 0.5:   # rising: cut what is still under the floor
        body.px = {q: c for q, c in body.px.items() if q[1] <= by - 2}
        keep = {q for q in keep if q[1] <= by - 2}
        wicks = {k: v for k, v in wicks.items() if v[1] <= by - 2}
    cv.px.update(body.px)
    lit = inward_rim(cv, keep, step=STEP_COOL)
    out = outline(lit)
    flames_out = []
    fl = {"gent": p.flames[0], "lady": p.flames[1]}
    if len(wicks) == 2 and p.kiss > 0 and min(fl.values()) > 0.45:
        a, b = wicks["gent"], wicks["lady"]
        mx = (a[0] + b[0]) / 2.0
        for who, wk in wicks.items():   # both flames lean in toward the gap; at 1 they burn as one
            flame(fx, wk[0], wk[1], fl[who], stream=((mx - wk[0]) * 0.7 * p.kiss, p.stream[1]))
            flames_out.append([round(wk[0]), round(wk[1]), fl[who]])
        if p.kiss >= 1.0:
            flame(fx, mx, min(a[1], b[1]) - 2, 1.7)
    else:
        for who, wk in wicks.items():
            flame(fx, wk[0], wk[1], fl[who], stream=p.stream, smoke=p.smoke, seed=1 if who == "lady" else 0)
            if fl[who] > 0.05:
                flames_out.append([round(wk[0]), round(wk[1]), fl[who]])
    if p.lit_face > 0.4:   # the flared flames light their crowns
        for wk in wicks.values():
            for dx in (-1, 0, 1):
                q = (round(wk[0]) + dx, round(wk[1]) + 1)
                if out.px.get(q) in ("plum", "mauve", "dusk"):
                    out.px[q] = "rose" if p.lit_face > 0.8 else "mauve"
    im = out.image()
    im.alpha_composite(fx.image())
    return im, flames_out


def _slump(cv: Canvas, keep: set, floor: float, melt: float) -> tuple[Canvas, set]:
    """Doused: everything sags into the pool, widening as it sinks (inverse-mapped, so nothing tears)."""
    if not cv.px:
        return cv, keep
    out = Canvas(cv.w, cv.h)
    k2 = set()
    cx = sum(q[0] for q in cv.px) / len(cv.px)
    k = 1.0 - 0.62 * melt
    for y in range(cv.h):
        h = floor - y
        if h < -1:
            continue
        sy = round(floor - h / k)
        sc = 1.0 + melt * 0.6 * max(0.0, 1.0 - (h / k) / 22.0)
        for x in range(cv.w):
            q = (round(cx + (x - cx) / sc), sy)
            c = cv.px.get(q)
            if c is not None:
                out.px[(x, y)] = c
                if q in keep:
                    k2.add((x, y))
    return out, k2
