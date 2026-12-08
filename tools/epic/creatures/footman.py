#!/usr/bin/env python3
"""Kind `footman` (D4J, 2026-12-04): the Clockwork Valet's tin footmen (design docs/fullgame/compete/work/D4J_VALET.md,
ART_CONTRACT B; art notes D4J_VALET_ART.md).

A cheap wind-up toy of a footman, the lowest of his staff: a dented tin can of a body with a livery coat painted on,
legs far too short, a round tin head in a dark powdered wig with a painted face (two cold enamel eyes, rosy painted
cheeks, a painted smile that never changes), and a winding key far too big for it turning behind its back (the toy's
whole worth is in its spring). It carries a tiny salver with one stolen coal on it, held up at its shoulder like a
footman serving: its one warm light. Its tic: the coal is served, the head bobs on its spring neck, it checks the coal.
It never attacks: it tidies the light away. Spotting a loose lantern its key whirrs and it leans at it; then it
marches, and carries the lantern over its head on the salver to its master; struck, it bursts into tin parts.

The Keeper's colours with detail (D9: doorman_light.rim_plum + warden_parts.outline), small, no baked shadow.
Frame 32x36, anchor (16, 31), front / back / side (faces right; mirrored for left). Animations (ART_CONTRACT B):
routine, walk, tell, march, carry, hurt, break, rise. JSON `points.carry` = where the code hangs the carried lantern.

  uv run --no-project --with pillow python tools/epic/creatures/footman.py
"""
from __future__ import annotations

import json
import math
import sys
from dataclasses import dataclass, field, replace
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from creature import ART_ENEMIES, PAL, assert_palette_clean  # noqa: E402
from warden_parts import m_ell, m_poly, outline  # noqa: E402
from valet_parts import VCanvas, rotated  # noqa: E402
import doorman_light as dl  # noqa: E402

# D9: plum lit edge only (D9 INTEGRATE cut the rejected "clusters" / D4J modes; old sheet in work/d9/footman/before/)

FW, FH = 32, 36
AX, AY = 16, 31
DIRS = ("front", "back", "side")
COLS = 12
CARRY_PT = (16, 3)            # the raised salver's top centre: the carried lantern stands here (its foot)

COAT = ("void", "night", "deep")      # the painted livery
TIN = ("night", "dusk", "plum")       # bare tin (head, key plate)
FACE = ("dusk", "plum", "mauve")      # the painted face plate: a step lighter, never pale
WIG = ("void", "night", "dusk")       # the powdered wig, in the dark (frames the face)
GLOVE = ("dusk", "mauve", "stone")    # the gloves: the hands lead the eye to the salver
KEY = ("plum", "mauve", "stone")      # its big key: cold metal (the warm light is the coal), plum so it holds at night


@dataclass
class Pose:
    d: str = "front"
    bob: float = 0.0           # whole figure down (+)
    rock: float = 0.0          # degrees the toy tips about its feet
    lean: float = 0.0          # degrees the upper body tips (side: + = forward)
    legs: tuple = (0.0, 0.0)   # lift of (far/left, near/right) foot
    step: tuple = (0.0, 0.0)   # forward offset (side) / spread (front) of each foot
    arm: str = "serve"         # serve | carry | swing | throw | none (the salver hand)
    swing: float = 0.0         # -1..1 the free arm's swing
    head_dy: float = 0.0
    head_tilt: float = 0.0
    key: float = 0.0           # the key's spin (deg)
    whirr: bool = False        # the key spinning fast (motion arcs)
    eyes: str = "cold"         # cold | wide | shut | x
    coal: int = 1              # -1 out, 0 dim, 1 glowing, 2 flaring
    dent: int = 0              # a dent in the can (hurt)
    clip: float = 99.0         # rise: rows below this y are under the floor (not drawn)
    extra: dict = field(default_factory=dict)


def with_(p: Pose, **kw) -> Pose:
    return replace(p, **kw)


# --------------------------------------------------------------------------------------------------------- parts
def key(cv: VCanvas, kx: float, ky: float, view: str, spin: float, whirr: bool) -> None:
    """The big key. Front: behind the body, the bow a figure-8 turning in the picture plane (it peeks past the can).
    Back: its stem at us on an escutcheon, the bow turning over its back. Side: the stem out of its back, the bow
    edge-on, its loops growing and shrinking as it turns."""
    dk, md, hi = KEY
    if view == "side":
        cv.fill(m_poly([(kx - 5, ky - 0.5), (kx + 0.5, ky - 0.5), (kx + 0.5, ky + 0.6), (kx - 5, ky + 0.6)]), md)
        cs = abs(math.cos(math.radians(spin)))
        for sgn in (-1, 1):
            lx, ly = kx - 7.0, ky + sgn * (1.8 + 2.2 * cs)
            loop = m_ell(lx, ly, 1.8, 0.9 + 1.5 * cs)
            cv.fill(loop, md)
            for (x, y) in loop:
                if (x, y + 1) not in loop or (x + 1, y) not in loop:
                    cv.put(x, y, dk)
            cv.put(lx - 1, ly - 1, hi)
        cv.fill(m_ell(kx - 6.5, ky, 1.0, 1.2), md)
        if whirr:
            for k in range(3):
                cv.put(kx - 10, ky - 3 + 3 * k, "mauve")
        return
    t = VCanvas(cv.w, cv.h)
    big = view == "front"                      # from behind it sits on the coat: smaller, so it never reads as a face
    for sgn in (-1, 1):
        lx = kx + sgn * (6.0 if big else 4.5)
        loop = m_ell(lx, ky, 3.0 if big else 2.2, 3.0 if big else 2.2)
        t.fill(loop, md)
        t.fill(m_ell(lx + 0.3, ky + 0.3, 0.8, 0.9), "void")
        for (x, y) in loop:
            if (x, y + 1) not in loop or (x + 1, y) not in loop:
                t.put(x, y, dk)
        t.put(lx - 1.5, ky - 1.5, hi)
    t.fill(m_ell(kx, ky, 1.4, 1.6), md)
    r = rotated(t, kx, ky, spin)
    if view == "back":   # the escutcheon on its back and the stem coming at us
        cv.shade(m_ell(kx, ky + 3, 2.5, 2.5), TIN, ks=1)
        cv.put(kx, ky + 2, "stone")
        cv.put(kx, ky + 3, md)
        cv.put(kx, ky + 4, dk)
    cv.over(r)
    if whirr:   # two motion arcs round the spinning bow
        for a in (30, 60, 210, 240):
            rad = math.radians(a + spin)
            cv.put(kx + 7.5 * math.cos(rad), ky + 7.5 * math.sin(rad), "mauve")


def salver(cv: VCanvas, x: float, y: float, coal: int, side: bool = False) -> None:
    """A tiny salver (pewter, a lit ice rim) with one stolen coal on it."""
    w = 3.0 if not side else 2.5
    body = m_ell(x, y, w, 1.0)
    cv.fill(body, "dusk")
    for (bx, by_) in body:
        if (bx, by_ + 1) not in body:
            cv.put(bx, by_, "night")
    cv.put(x - w + 0.5, y - 0.5, "ice")
    cv.put(x - w + 1.5, y - 1, "ice")
    if coal >= 0:   # a 3x2 coal with a hot core: the one warm point that reads at 1x in the dark (agy)
        cols = (("wine", "coral", "apricot"), ("coral", "apricot", "gold"), ("apricot", "gold", "cream"))[coal]
        for dx in (-1, 0, 1):
            cv.lit(x + dx, y - 1, cols[0])
        cv.lit(x - 1, y - 2, cols[1])
        cv.lit(x, y - 2, cols[2])
        cv.lit(x + 1, y - 2, cols[1])
        if coal == 2:
            cv.lit(x, y - 3, "cream")
    else:
        cv.put(x, y - 1, "void")
        cv.put(x + 1, y - 1, "night")


def glove(cv: VCanvas, x: float, y: float) -> None:
    cv.shade(m_ell(x, y, 1.3, 1.2), GLOVE, ks=1)


def head(cv: VCanvas, p: Pose, hx: float, hy: float) -> None:
    """A round tin head in a dark powdered wig, the painted face on the front (a toy's fixed smile)."""
    side = p.d == "side"
    t = VCanvas(cv.w, cv.h)
    skull = m_ell(hx, hy, 4.2, 3.9)
    t.shade(skull, WIG, ks=1)
    if p.d == "front":
        face = m_ell(hx, hy + 1.0, 3.2, 2.8)
        t.shade(face, FACE, ks=1, kl=1)
        for s in (-1, 1):                                    # the wig's side curls
            t.shade(m_ell(hx + s * 4.2, hy + 1.5, 1.3, 1.6), WIG, ks=1)
        _eyes(t, p, [(hx - 1.5, hy + 0.5), (hx + 1.5, hy + 0.5)])
        t.put(hx - 2.5, hy + 2, "plum")                     # painted cheeks (a toy's)
        t.put(hx + 2.5, hy + 2, "plum")
        t.put(hx - 0.5, hy + 3, "night")                    # the painted smile
        t.put(hx + 0.5, hy + 3, "night")
        t.put(hx - 1.5, hy + 2.5, "night")
        t.put(hx + 1.5, hy + 2.5, "night")
    elif p.d == "side":
        face = m_ell(hx + 1.8, hy + 1.0, 2.5, 2.7) & skull
        t.shade(face, FACE, ks=1, kl=1)
        t.shade(m_ell(hx - 1.5, hy + 1.5, 1.4, 1.7), WIG, ks=1)          # the curl over its ear
        _eyes(t, p, [(hx + 2.0, hy + 0.5)])
        if p.eyes in ("cold", "wide"):   # D9: side-on the enamel eye is two pixels wide (blind r2: lost side-on)
            t.lit(round(hx + 2.0) - 1, round(hy + 0.5), "sky")
        t.put(hx + 3.0, hy + 2, "plum")
        t.put(hx + 3.0, hy + 3, "night")
        t.put(hx + 4.0, hy + 2, "night")                    # the smile's corner
        t.put(hx - 4.2, hy + 1, "void")                     # the queue's ribbon bow at the nape
        t.put(hx - 4.6, hy + 2, "void")
        t.put(hx - 4.2, hy + 3, "plum")
    else:
        for s in (-1, 1):
            t.shade(m_ell(hx + s * 4.2, hy + 1.5, 1.3, 1.6), WIG, ks=1)
        for (x, y) in ((hx - 1, hy + 2), (hx + 1, hy + 2), (hx, hy + 3)):  # the queue's black ribbon bow
            t.put(x, y, "void")
        t.put(hx, hy + 4, "plum")
        t.put(hx, hy + 5, "plum")
    t.put(hx - 2, hy - 3, "mauve")                         # the wig's lit roll
    t.put(hx - 1, hy - 3.5, "mauve")
    t.put(hx - 3, hy - 2, "plum")   # D9: the powdered roll catches the moon as a cluster (was the blue wig rim)
    t.put(hx - 2, hy - 2, "plum")
    t.put(hx, hy - 3, "plum")
    cv.over(rotated(t, hx, hy + 3, p.head_tilt))


def _eyes(t: VCanvas, p: Pose, pts) -> None:
    for (x, y) in pts:
        x, y = round(x), round(y)   # D9 fix: round first (round(12.5) == round(11.5) == 12 put the lid ON the eye)
        if p.eyes == "shut":
            t.put(x, y, "night")
        elif p.eyes == "x":
            t.put(x, y, "void")
        else:
            t.lit(x, y, "ice")   # D9: a black painted lid over the enamel and a dark socket under it
            t.put(x, y - 1, "sky" if p.eyes == "wide" else "void")
            t.put(x, y + 1, "dusk")


def body(cv: VCanvas, p: Pose, cx: float, top: float, bot: float) -> None:
    """The tin can with the livery painted on: a dark coat, a waistcoat strip and two buttons, the tin seam."""
    side = p.d == "side"
    hw = 5.0 if not side else 4.0
    can = m_poly([(cx - hw + 1, top), (cx + hw - 1, top), (cx + hw, top + 1.5), (cx + hw, bot), (cx - hw, bot),
                  (cx - hw, top + 1.5)])
    cv.shade(can, COAT, ks=2, kl=0)
    if p.d != "side":  # D9: the tin can's own shine, a vertical band a pixel in from its lit side (was the rim)
        bx = round(cx - hw + 1)
        for y in range(round(top + 1), round(bot)):
            if (bx, y) in can:
                cv.put(bx, y, "dusk")
        for y in (round(top + 1), round(top + 2)):
            if (bx, y) in can:
                cv.put(bx, y, "plum")
        if (bx + 1, round(top + 1)) in can:
            cv.put(bx + 1, round(top + 1), "dusk")
    else:  # side: the shine down the can's front-left, under the key
        bx = round(cx - hw + 2)
        for y in range(round(top + 1), round(bot)):
            if (bx, y) in can:
                cv.put(bx, y, "dusk")
        cv.put(bx, round(top + 1), "plum")
    seam = round((top + bot) / 2) + 1
    for x in range(round(cx - hw), round(cx + hw) + 1):
        if (x, seam) in cv.px:
            cv.put(x, seam, "dusk")
    if p.d == "front":
        cv.fill(m_poly([(cx - 1, top + 1), (cx + 1, top + 1), (cx + 1, bot - 1), (cx - 1, bot - 1)]), "dusk")
        cv.put(cx, top + 3, "stone")                                     # buttons
        cv.put(cx, seam + 2, "stone")
        cv.put(cx - 2, top + 1, "plum")                                  # lapels
        cv.put(cx + 2, top + 1, "night")
        cv.put(cx - 2, top + 2, "plum")
        for s in (-1, 1):                                                # the shoulder knots (a footman's)
            cv.put(cx + s * 4, top + 1, "plum")
        cv.put(cx - hw + 1, seam, "stone")                               # the seam's folded tabs
        cv.put(cx + hw - 1, seam, "stone")
    elif side:
        cv.fill(m_poly([(cx + 2, top + 1), (cx + hw, top + 2), (cx + hw, bot - 2), (cx + 2, bot - 1)]), "dusk")
        cv.put(cx + 3, top + 3, "stone")
        cv.put(cx + 3, seam + 2, "stone")
        tails = m_poly([(cx - hw, seam), (cx - hw + 1, bot), (cx - hw - 1.5, bot + 1.5), (cx - hw - 1.5, seam + 2)])
        cv.shade(tails, COAT, ks=1, kl=0)
    else:
        for y in range(round(seam + 1), round(bot) + 1):
            cv.put(cx, y, "void")                                         # the tails' split
        cv.put(cx - 2, seam + 1, "dusk")                                 # two back buttons
        cv.put(cx + 2, seam + 1, "dusk")
    if p.dent:
        cv.put(cx + (2 if not side else 0), top + 2, "void")
        cv.put(cx + (3 if not side else 1), top + 3, "night")


def legs(cv: VCanvas, p: Pose, cx: float, hip: float) -> None:
    base = AY
    if p.d == "side":
        for k, s in enumerate((-1, 1)):
            fx = cx + p.step[k]
            lift = p.legs[k]
            ramp = ("void", "void", "night") if s < 0 else COAT
            cv.shade(m_poly([(cx - 1 + s * 0.5, hip), (cx + 1 + s * 0.5, hip), (fx + 1, base - 2 - lift),
                             (fx - 1, base - 2 - lift)]), ramp, ks=1)
            cv.shade(m_poly([(fx - 1.5, base - 2 - lift), (fx + 2.5, base - 2 - lift), (fx + 2.5, base - lift),
                             (fx - 1.5, base - lift)]), ("void", "night", "dusk"), ks=1)
        return
    for k, s in enumerate((-1, 1)):
        fx = cx + s * (2.5 + p.step[k])
        lift = p.legs[k]
        cv.shade(m_poly([(fx - 1, hip), (fx + 1, hip), (fx + 1, base - 2 - lift), (fx - 1, base - 2 - lift)]), COAT, ks=1)
        cv.shade(m_ell(fx + s * 0.5, base - 1 - lift, 2.0, 1.2), ("void", "night", "dusk"), ks=1)


def arms(cv: VCanvas, back: VCanvas, p: Pose, cx: float, top: float) -> None:
    """The salver hand (its right: screen left from the front) and the free hand."""
    side = p.d == "side"
    if side:
        sx, sy = cx + 1, top + 2
        if p.arm == "carry":   # both arms (too long, a toy's) straight up, the salver flat high over its head
            hy = CARRY_PT[1] + 3
            back.shade(m_poly([(sx - 1, sy), (sx + 1, sy), (cx + 2.5, hy), (cx + 0.5, hy)]), COAT, ks=1)
            if "prop" not in _skip(p):
                glove(back, cx + 1.5, hy)
                salver(back, CARRY_PT[0] + 0.5, CARRY_PT[1] + 1, -1, side=True)
            return
        if p.arm == "none":
            return
        hx, hy = (cx + 6, top + 1) if p.arm == "serve" else (cx + 3 + 3 * p.swing, top + 7)
        cv.shade(m_poly([(sx - 1, sy), (sx + 1, sy), (hx + 1, hy + 1), (hx - 1, hy + 1)]), COAT, ks=1)
        if "prop" not in _skip(p):
            glove(cv, hx, hy + 1)
            if p.arm == "serve":
                salver(cv, hx + 1, hy - 0.5, p.coal, side=True)
        return
    fs = -1 if p.d == "front" else 1          # the salver hand's screen side
    for s in (-1, 1):
        shx, shy = cx + s * 5.0, top + 1.5
        if s == fs and p.arm == "serve":
            hx, hy = cx + s * 7.5, top - 1.0
            cv.shade(m_poly([(shx - 1, shy), (shx + 1, shy + 1), (hx + 1, hy + 1), (hx - 1, hy + 1)]), COAT, ks=1)
            if "prop" not in _skip(p):
                glove(cv, hx, hy + 1)
                salver(cv, hx, hy - 0.5, p.coal)
        elif p.arm == "carry":   # both arms up behind its head, the salver high over it
            hx, hy = cx + s * 4.5, CARRY_PT[1] + 2.0
            back.shade(m_poly([(shx - 1, shy), (shx + 1, shy), (hx + 1, hy + 1), (hx - 1, hy + 1)]), COAT, ks=1)
            if "prop" not in _skip(p):
                glove(back, hx, hy + 1)
                if s == fs:
                    salver(back, CARRY_PT[0], CARRY_PT[1] + 1, -1)
        elif p.arm == "none":
            continue
        else:   # the free hand stiff at its side, swinging a little like a toy's
            hx, hy = cx + s * (6.0 + 0.5 * abs(p.swing)), top + 7.0 - 2.0 * (p.swing * s if p.d == "front" else -p.swing * s)
            cv.shade(m_poly([(shx - 1, shy), (shx + 1, shy), (hx + 1, hy), (hx - 1, hy)]), COAT, ks=1)
            if "prop" not in _skip(p):
                glove(cv, hx, hy + 0.5)


# --------------------------------------------------------------------------------------------------------- a frame
def _skip(p: Pose) -> tuple:
    return p.extra.get("skip", ())


def frame(p: Pose) -> Image.Image:
    """A frame: the figure composed, then the D9 lit edge in plum (doorman_light.rim_plum; the props found by composing
    the frame again without them keep a thin cool top) and the lit-side outline."""
    whole = _compose(p)
    fin = outline(dl.rim_plum(whole, whole.keep, _regions(p, whole)[1]))
    if p.clip < 90:   # the outline must not draw a line along the floor cut
        for k in [k for k in fin.px if k[1] > p.clip]:
            del fin.px[k]
    return fin.image()


def _regions(p: Pose, whole: VCanvas) -> tuple:
    """(face, prop) pixel sets: where the frame differs from itself composed without the head / the key, salver and
    gloves (every transform included, so the sets follow the lean and the rock)."""
    nohead = _compose(with_(p, extra={**p.extra, "skip": ("head",)}))
    noprop = _compose(with_(p, extra={**p.extra, "skip": ("prop",)}))
    face = {q for q, c in whole.px.items() if nohead.px.get(q) != c}
    prop = {q for q, c in whole.px.items() if noprop.px.get(q) != c} - face
    return face, prop


def regions_of(anim: str, d: str, i: int) -> tuple:
    """The (face, prop) sets of one sheet frame (for docs/fullgame/compete/work/d9/warden/compare.py)."""
    if anim == "break":
        return set(), set()
    fn = {n: f for (n, _, f) in SCHED}[anim]
    p = fn(d)[1][i]
    return _regions(p, _compose(p))


def _compose(p: Pose) -> VCanvas:
    side = p.d == "side"
    cx = AX + (0.5 if side else 0.0)
    by = AY + p.bob
    hip = by - 4
    top = by - 13                       # agy: smaller than Wick (a 14x22 figure with its key)
    lower = VCanvas(FW, FH)
    legs(lower, p, cx, hip)
    back = VCanvas(FW, FH)
    up = VCanvas(FW, FH)
    sk = _skip(p)
    if p.d == "front" and "prop" not in sk:
        key(back, cx, top + 1, "front", p.key, p.whirr)
    body(up, p, cx, top, hip + 1)
    if side and "prop" not in sk:
        key(up, cx - 4, top + 5, "side", p.key, p.whirr)
    # the neck: a coiled spring (the head bobs on it)
    for i, y in enumerate(range(round(top - 2 + p.head_dy * 0.5), round(top) + 1)):
        up.put(cx - 1, y, "dusk" if i % 2 == 0 else "night")
        up.put(cx, y, "night" if i % 2 == 0 else "dusk")
        up.put(cx + 1, y, "dusk" if i % 2 == 0 else "night")
    if "head" not in sk:
        head(up, p, cx + (0.5 if side else 0.0), top - 6.0 + p.head_dy)
    arms(up, back, p, cx, top)
    if p.d == "back" and "prop" not in sk:
        key(up, cx, top + 6, "back", p.key, p.whirr)
    whole = VCanvas(FW, FH)
    if abs(p.lean) > 0.01:
        back = rotated(back, cx, hip, p.lean)
        up = rotated(up, cx, hip, p.lean)
    whole.over(back)
    whole.over(lower)
    whole.over(up)
    if abs(p.rock) > 0.01:
        whole = rotated(whole, cx, AY, p.rock)
    if p.clip < 90:
        for k in [k for k in whole.px if k[1] > p.clip]:
            del whole.px[k]
            whole.keep.discard(k)
    return whole


# ------------------------------------------------------------------------------------------------------ break parts
def break_frame(d: str, i: int) -> Image.Image:
    """It bursts: the key flies off, the head springs up, the can splits at its seam and the parts scatter; the coal
    on the salver goes out. i 0..5; the last frame is the heap the game holds 0.4 s."""
    cv = VCanvas(FW, FH)
    cx = AX
    u = i / 5.0
    side = d == "side"
    # the key, spinning off up and back
    kx, ky = cx - 4 - 9 * u, AY - 18 - 10 * math.sin(math.pi * min(1.0, u * 1.3)) + (14 * u * u if i >= 4 else 0)
    if i == 5:
        kx, ky = cx - 12, AY - 1
    key(cv, kx, ky, "front" if not side else "side", 70.0 * i, False)
    # the two halves of the can, parting
    sp = 1.5 + 4.0 * u
    tops = (AY - 14 + 7 * u, AY - 8 + 4 * u)
    for k, s in enumerate((-1, 1)):
        hx = cx + s * sp
        ty = tops[0] if k == 0 else tops[1]
        if i == 5:
            ty = AY - 4
        half = m_poly([(hx - 3, ty), (hx + 3, ty), (hx + 3.5, ty + 4), (hx - 3.5, ty + 4)])
        hp = rotated(_tmp_fill(half, COAT), hx, ty + 2, s * (25.0 * u + (40 if i == 5 else 0)))
        cv.over(hp)
        cv.put(hx, ty + 1, "stone")
    # the head, sprung off on its spring and dropping
    hx = cx + 5 + 5 * u
    hy = AY - 23 + (-4 * math.sin(math.pi * min(1.0, u * 1.6))) + (16 * u if i >= 3 else 0)
    if i == 5:
        hx, hy = cx + 11, AY - 4
    p = Pose(d="front" if not side else "side", eyes="x", head_tilt=40.0 * i)
    head(cv, p, hx, hy)
    for y in range(3):
        cv.put(hx - 1 + (y % 2), hy + 4 + y, "dusk")      # the sprung coil hanging off it
    # the salver and its dead coal, rolling away
    sx = cx - 9 - 2 * u
    sy = AY - 10 + 9 * u
    if i == 5:
        sx, sy = cx - 5, AY - 1
    salver(cv, sx, sy, 0 if i < 2 else -1)
    # tin bits
    for k, (dx, dy) in enumerate(((-6, -2), (4, -6), (8, 1), (-2, 2))):
        if i >= 1:
            cv.put(cx + dx * (0.4 + u), AY - 8 + dy + 8 * u, ("stone", "mauve", "dusk", "stone")[k])
    return outline(dl.rim_plum(cv, cv.keep)).image()


def _tmp_fill(mask, ramp) -> VCanvas:
    t = VCanvas(FW, FH)
    t.shade(mask, ramp, ks=1)
    return t


# --------------------------------------------------------------------------------------------------------- schedule
def rest(d: str) -> Pose:
    return Pose(d=d)


def routine(d: str):
    """Standing on duty, the key ticking round a notch a beat; on the fourth beat its head bobs on the spring and it
    glances down at its coal (the tic)."""
    b = rest(d)
    return [150.0] * 4, [with_(b, key=0.0), with_(b, key=45.0), with_(b, key=90.0, head_dy=1.0, coal=2),
                         with_(b, key=135.0, head_dy=-1.0, head_tilt=-8.0 if d != "back" else 8.0)]


def walk(d: str):
    """The toy toddle: stiff short legs, the whole can tipping onto each foot, the free arm swinging, the key turning."""
    b = rest(d)
    out = []
    for i in range(6):
        ph = math.sin(math.tau * i / 6.0)
        lift = (max(0.0, -ph) * 2.0, max(0.0, ph) * 2.0)
        if d == "side":
            step = (-2.0 * ph, 2.0 * ph)
            out.append(with_(b, legs=lift, step=step, bob=-0.5 * abs(ph), key=60.0 * i, swing=ph, lean=3.0))
        else:
            out.append(with_(b, legs=lift, rock=5.0 * ph, key=60.0 * i, swing=ph, bob=-0.5 * abs(ph)))
    return [90.0] * 6, out


def tell(d: str):
    """It has seen a loose lantern: it starts (eyes wide, head up on its spring), then its key whirrs and it leans
    toward the light, the coal flaring; holds."""
    b = with_(rest(d), eyes="wide")
    sd = d == "side"
    # agy: the tell must not look like the march: it STARTS back first (up on its toes, head sprung up), then crouches
    return [110.0] * 4, [with_(b, head_dy=-3.0, bob=-2.0, key=0.0, coal=2, lean=-10.0 if sd else 0.0,
                               rock=0.0 if sd else -6.0),
                         with_(b, head_dy=-2.0, bob=-1.0, key=120.0, whirr=True, coal=2, lean=-6.0 if sd else 0.0,
                               rock=0.0 if sd else 5.0),
                         with_(b, key=240.0, whirr=True, coal=2, lean=8.0 if sd else 0.0, bob=2.0, legs=(0.0, 1.0)),
                         with_(b, key=0.0, whirr=True, coal=2, lean=8.0 if sd else 0.0, bob=2.0, legs=(0.0, 1.0))]


def march(d: str):
    """Racing to the lantern: bent forward, the short legs pumping, the free arm pumping, the key spinning hard."""
    b = with_(rest(d), eyes="wide")
    out = []
    for i in range(6):
        ph = math.sin(math.tau * i / 6.0)
        lift = (max(0.0, -ph) * 3.0, max(0.0, ph) * 3.0)
        if d == "side":
            out.append(with_(b, legs=lift, step=(-3.0 * ph, 3.0 * ph), lean=12.0, bob=-1.0 * abs(ph), key=90.0 * i,
                             whirr=i % 2 == 0, swing=-ph))
        else:
            out.append(with_(b, legs=lift, rock=7.0 * ph, bob=-1.0 * abs(ph), key=90.0 * i, whirr=i % 2 == 0,
                             swing=-ph, head_dy=1.0 if i % 3 == 0 else 0.0))
    return [60.0] * 6, out


def carry(d: str):
    """The lantern held over its head on the salver (the code draws the lantern at points.carry), proudly walking it
    to the master: both arms up, a high stiff toddle, the head tipped back."""
    b = with_(rest(d), arm="carry", eyes="cold")
    out = []
    for i in range(6):
        ph = math.sin(math.tau * i / 6.0)
        lift = (max(0.0, -ph) * 2.0, max(0.0, ph) * 2.0)
        if d == "side":
            out.append(with_(b, legs=lift, step=(-2.0 * ph, 2.0 * ph), key=60.0 * i, bob=-0.5 * abs(ph), lean=-3.0))
        else:
            out.append(with_(b, legs=lift, rock=3.0 * ph, key=60.0 * i, bob=-0.5 * abs(ph)))
    return [90.0] * 6, out


def hurt(d: str):
    """A bolt that doesn't break it: jolted back, a dent in the can, the head jumping on its spring."""
    b = with_(rest(d), dent=1, eyes="shut")
    tip = -10.0 if d == "side" else 0.0
    return [60.0] * 3, [with_(b, head_dy=-3.0, lean=tip, rock=0.0 if d == "side" else 6.0),
                        with_(b, head_dy=-1.0, lean=tip * 0.5, rock=0.0 if d == "side" else -3.0, eyes="wide"),
                        with_(b, eyes="wide")]


def rise(d: str):
    """Up out of a floor hatch on the lift: the wig, the face, the can, the feet; it arrives and presents its coal."""
    b = rest(d)
    out = []
    for i, k in enumerate((0.15, 0.35, 0.6, 0.85, 1.0, 1.0)):
        out.append(with_(b, bob=(1.0 - k) * 26.0, clip=AY + 0.4, coal=2 if i == 5 else 1,
                         head_dy=-1.0 if i == 4 else 0.0, eyes="wide" if i >= 4 else "cold"))
    return [80.0] * 6, out


SCHED = [("routine", True, routine), ("walk", True, walk), ("tell", False, tell), ("march", True, march),
         ("carry", True, carry), ("hurt", False, hurt), ("break", False, None), ("rise", False, rise)]
BREAK_MS = [70.0] * 6


def export(out_dir: Path = ART_ENEMIES) -> None:
    plan = []
    for (name, loop, fn) in SCHED:
        per = {}
        for d in DIRS:
            if name == "break":
                per[d] = (BREAK_MS, [break_frame(d, i) for i in range(6)])
            else:
                ms, poses = fn(d)
                per[d] = (ms, [frame(p) for p in poses])
        plan.append((name, loop, per))
    total = sum(len(per["front"][1]) for (_, _, per) in plan) * len(DIRS)
    rows = (total + COLS - 1) // COLS
    sheet = Image.new("RGBA", (COLS * FW, rows * FH), (0, 0, 0, 0))
    slot = 0
    aj = {}
    for (name, loop, per) in plan:
        dj = {}
        for d in DIRS:
            ms, ims = per[d]
            rects = []
            for im in ims:
                x0, y0 = (slot % COLS) * FW, (slot // COLS) * FH
                slot += 1
                sheet.alpha_composite(im, (x0, y0))
                rects.append([x0, y0, FW, FH])
            dj[d] = {"row": rects[0][1] // FH, "frames": len(rects), "ms": ms, "rects": rects}
        aj[name] = {"loop": loop, "frame": [FW, FH], "anchor": [AX, AY], "dirs": dj}
    assert_palette_clean(sheet, "footman")
    out_dir.mkdir(parents=True, exist_ok=True)
    sheet.save(out_dir / "footman.png")
    manifest = {
        "id": "footman", "name": "Tin Footman", "version": 1, "palette": PAL, "sheet": "footman.png",
        "sheet_size": [sheet.width, sheet.height], "frame": [FW, FH], "anchor": [AX, AY], "directions": list(DIRS),
        "mirror_left": "side faces right; flip horizontally on anchor x for left", "animations": aj,
        "hit_radius": 7.0, "body_radius": 5.5, "body_centre": [16, 20], "points": {"carry": list(CARRY_PT)},
    }
    (out_dir / "footman.json").write_text(json.dumps(manifest, indent=1) + "\n")
    print(f"[footman] {sheet.width}x{sheet.height} frames={slot} anims={len(aj)}")


if __name__ == "__main__":
    export()
