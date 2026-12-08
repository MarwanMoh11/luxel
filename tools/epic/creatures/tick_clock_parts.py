#!/usr/bin/env python3
"""Kind `tick_clock` (D4E, 2026-12-04): the Mantel Valet, one of the Clockwork Valet's spare clocks. Parts and a frame.

A black tambour mantel clock (the camel-back hump, a ledge either side, a plinth) walking on two spindly legs far too
long for it, with brass ball-and-claw feet. Its dial is its face: the two winding holes are its eyes (cold glints,
flooded warm when it is wound), the hands are its expression and its weapon (it throws them), the glass bezel is a
door that swings open. The Valet's winding key, far too big for it, turns in its back: its one warm light (dim
coral at rest, gold when wound). Values follow the Curfew Keeper (BRIEF_D4E): the case in void and night, the dial a
step lighter (dusk, plum, a mauve tick), the moon-blue rim and outline from warden_parts, stone only as 1 px glints.
D9 (2026-12-07): the moon-blue rim is replaced by staff_light.rim_soft with the case kept dark (only a cool `deep`
crown on the drum's top, no blue down its sides or legs) and the light moved inward: a lacquer gleam on the drum's
shoulder, the plinth's lit step, the legs a dim dusk / deep, so the dial, the eyes and the key read first.

Drawn at its final size (no scaling pass): the drum is 13 px wide, the whole clock 15 x 21 px standing (outline
and key tab aside), smaller than Wick (22 x 25). Frame 48 x 48, anchor (24, 43) as before.
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass, replace
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from warden_parts import Canvas, m_ell, m_line, outline, rim  # noqa: E402
from staff_light import put_keep, rim_soft  # noqa: E402

FW, FH = 48, 48
SOFT = True   # D9: False puts back the D4E rim pass (warden_parts.rim) for A/B of the edge alone
CLOCK_STEP = {"void": "night"}            # the lacquer case keeps its own lit edge (CASE's dusk): no lift, no blue
CLOCK_TOP = {"void": "deep", "night": "deep", "dusk": "deep"}
AX, AY = 24, 43

CASE = ("void", "night", "dusk")      # ebonised case
SIDE = ("void", "void", "night")      # the case's side panel (3/4 view), a step darker
DIAL = ("plum", "plum", "mauve")      # the face: one step lighter than the case (a mauve crescent where lit)
DIAL_D9 = ("plum", "mauve", "mauve")  # D9: the light the case's blue edge had goes to the face: a mauve dial, so
                                      # the void hands (its expression) and the eyes read first
KEY = ("wine", "coral", "apricot")    # the key at rest: warm but low
KEY_HOT = ("coral", "apricot", "gold")
KEY_DEAD = ("night", "dusk", "wine")  # run down: the light has gone out of it


@dataclass
class Pose:
    d: str = "front"           # front (faces down) | back (faces up) | side (faces right)
    bob: float = 0.0           # the case down (+) / up (-), px
    sit: float = 0.0           # 0 standing .. 1 seated on its own feet (on the bench: just a clock)
    bend: float = 0.0          # 0..1 knees bent: the case sinks 2 px, the legs bow out
    step: float = 0.0          # -1..1 which foot is lifted (front: -1 left, 1 right; side: -1 back, 1 front)
    lean: float = 0.0          # px the case top shears (side: + toward facing; front/back: + to screen right)
    jx: int = 0                # whole-case jolt, px
    jy: int = 0
    key: float = 0.0           # key turn, degrees
    kheat: float = 0.0         # 0..1 the key's light (< 0: run down, the light gone out of it)
    eyes: str = "cold"         # cold | wide | hot | dim | dark | roll | squint
    heat: float = 0.0          # 0..1 warm light flooding the winding holes (with eyes "hot")
    roll: int = 0              # eye roll step (stagger)
    hands: tuple | None = (232.0, 128.0)  # (minute, hour) degrees clockwise from 12; None: both thrown
    keep_h: str = "both"       # both | hour (the minute hand thrown) | none
    hglow: float = 0.0         # 0..1 the hands charged gold
    hlen: float = 1.0          # 1 on the dial; >1 drawn out past the bezel
    bezel: float = 0.0         # 0 shut .. 1 the glass door swung open
    crack: bool = False
    spring: float = 0.0        # 0..1 a spring sprung out of the top seam
    streak: int = 0            # a hand just thrown: 1 the minute, 2 the hour
    dust: float = 0.0
    fly: float = 0.0           # 0..1 airborne (legs dangling, feet together)
    squash: float = 0.0        # landing: the case 1 px lower and the legs splayed
    style: str = "drum"        # concept shapes: tambour | drum | lancet (the kept one is the default)
    tag: float = 0.0           # -1..1 the repair tag on its string swings


def with_(p: Pose, **kw) -> Pose:
    return replace(p, **kw)


# ------------------------------------------------------------------------------------------------------- geometry
# Each style: the case's front mask, the dial (centre dy from the case bottom, radius), the 3/4 side masks.
HALF = 7          # body half-width (15 px)
PLINTH = 8        # plinth half-width (17 px)
TAMBOUR = {0: 10, 1: 10, 2: 10, 3: 9, 4: 8, 5: 6, 6: 4, 7: 4}   # the camel-back hump over low wings


def case_bottom(p: Pose) -> float:
    stand = AY - 8 + 2.0 * p.bend + p.bob + (1.0 if p.squash > 0.0 else 0.0)
    seat = AY - 2 + p.bob
    return round(stand + (seat - stand) * p.sit) + p.jy


def dial_spec(style: str) -> tuple:
    """(centre rows above the case bottom, radius) of the dial."""
    return {"tambour": (5, 4.5), "drum": (8, 5.0), "lancet": (9, 4.0)}[style]


def _shear(cv: Canvas, pivot_y: float, lean: float, height: float) -> Canvas:
    """Lean: each row above the pivot shifts by lean * (rise / height), rounded (pixel shear, no rotation blur)."""
    if abs(lean) < 0.01:
        return cv
    out = Canvas(cv.w, cv.h)
    for (x, y), c in cv.px.items():
        k = (pivot_y - y) / max(1.0, height)
        out.put(x + round(lean * max(0.0, k)), y, c)
    return out


def case_mask_front(cx: int, cb: int, style: str = "drum") -> set:
    m = set()
    if style == "tambour":
        for dx in range(-HALF, HALF + 1):
            for y in range(cb - TAMBOUR[abs(dx)], cb + 1):
                m.add((cx + dx, y))
        for dx in (-PLINTH, PLINTH):
            m |= {(cx + dx, cb), (cx + dx, cb - 1)}
    elif style == "drum":
        dy, r = dial_spec("drum")
        m |= m_ell(cx + 0.5, cb - dy + 0.5, r + 1.0, r + 1.0)          # the drum: the dial in a 1 px case ring
        for dx in range(-6, 7):                                          # the stepped plinth it sits in
            m |= {(cx + dx, cb - 2), (cx + dx, cb - 3)} if abs(dx) <= 5 else set()
            m |= {(cx + dx, cb - 1), (cx + dx, cb)}
        m |= {(cx - 7, cb), (cx + 7, cb)}
    else:  # lancet: a tall narrow arch-topped case with a finial
        for dx in range(-5, 6):
            for y in range(cb - 12, cb + 1):
                m.add((cx + dx, y))
        m |= m_ell(cx + 0.5, cb - 12 + 0.5, 5.5, 4.0)
        m |= {(cx, cb - 17), (cx, cb - 16)}
        for dx in (-6, 6):
            m |= {(cx + dx, cb), (cx + dx, cb - 1)}
    return m


def side_masks(cx: int, cb: int, style: str) -> tuple:
    """(panel, face) for the 3/4 view: the side panel at the back (left) and the front face."""
    if style == "tambour":
        top = {-6: 8, -5: 9, -4: 10, -3: 10, -2: 10, -1: 10, 0: 10, 1: 10, 2: 9, 3: 9, 4: 7, 5: 5}
        panel = {(cx + dx, y) for dx in range(-6, -2) for y in range(cb - top[dx], cb + 1)}
        face = {(cx + dx, y) for dx in range(-2, 6) for y in range(cb - top[dx], cb + 1)}
        return panel | {(cx - 7, cb), (cx - 7, cb - 1)}, face | {(cx + 6, cb), (cx + 6, cb - 1)}
    if style == "drum":
        dy, r = dial_spec("drum")
        drum = m_ell(cx - 1.5, cb - dy + 0.5, 4.2, r + 1.0)
        face = m_ell(cx + 1.5, cb - dy + 0.5, 4.0, r + 1.0)
        base = {(cx + dx, y) for dx in range(-6, 6) for y in (cb - 1, cb)} | {(cx + dx, y) for dx in range(-5, 5) for y in (cb - 3, cb - 2)}
        return (drum - face) | base, face
    top = 12
    panel = {(cx + dx, y) for dx in range(-5, -1) for y in range(cb - top, cb + 1)} | m_ell(cx - 2.5, cb - 12 + 0.5, 3.5, 4.0)
    face = {(cx + dx, y) for dx in range(-1, 5) for y in range(cb - top, cb + 1)} | m_ell(cx + 2.0, cb - 12 + 0.5, 3.5, 4.0)
    face |= {(cx, cb - 17), (cx, cb - 16)}
    return panel - face, face


# ------------------------------------------------------------------------------------------------------------ parts
def hand_end(cx: float, cy: float, ang: float, ln: float) -> tuple:
    a = math.radians(ang)
    return cx + math.sin(a) * ln, cy - math.cos(a) * ln


def hands(cv: Canvas, keep: set, cx: int, cy: int, p: Pose, sx: float = 1.0) -> None:
    """The two hands from the centre pin; void on the dial, gold when charged; the minute hand ends in a spade."""
    if p.hands is None or p.keep_h == "none":
        if p.bezel >= 0.5:   # the face is open: its bare movement shows, a toothed mauve wheel round the arbor
            for k in range(8):
                a = k * math.pi / 4.0
                q = (round(cx + math.cos(a) * 2.0 * sx), round(cy + math.sin(a) * 2.0))
                cv.put(q[0], q[1], "mauve" if (k % 2 == 0 and q[1] <= cy) else ("plum" if k % 2 == 0 else "dusk"))
                keep.add(q)
            for q in ((cx, cy - 1), (cx - 1, cy), (cx + 1, cy), (cx, cy + 1)):
                cv.put(q[0], q[1], "night")
                keep.add(q)
        cv.put(cx, cy, "stone" if p.eyes != "dark" or p.bezel >= 0.5 else "mauve")
        keep.add((cx, cy))
        return
    mn, hr = p.hands
    col = "gold" if p.hglow > 0.66 else ("apricot" if p.hglow > 0.33 else "void")
    todo = [(hr, 2.0)] if p.keep_h == "hour" else [(hr, 2.0), (mn, 3.0)]
    for ang, ln in todo:
        ln = ln * p.hlen
        ex, ey = hand_end(cx, cy, ang, ln)
        ex = cx + (ex - cx) * sx
        for (x, y) in m_line(cx, cy, ex, ey):
            cv.put(x, y, col)
            keep.add((x, y))
        if ln >= 3.0 and p.hglow > 0.33:
            cv.put(round(ex), round(ey), "cream" if p.hglow > 0.9 else "gold")
    cv.put(cx, cy, "stone")
    keep.add((cx, cy))


def eyes(cv: Canvas, keep: set, pts: list, p: Pose) -> None:
    """The winding holes (2x2, `pts` their top-left): dark holes with a cold glint; flooded coral -> gold by the key's
    light when it is wound; black when it runs down; the glint wanders round the hole when it is knocked silly."""
    hot = "gold" if p.heat > 0.7 else ("apricot" if p.heat > 0.35 else "coral")
    for i, (x, y) in enumerate(pts):
        hole = [(x, y), (x + 1, y), (x, y + 1), (x + 1, y + 1)]
        for q in hole:
            cv.put(q[0], q[1], "void")
            keep.add(q)
        if p.eyes == "dark":
            continue
        if p.eyes == "hot":
            for q in hole:
                cv.put(q[0], q[1], "coral" if q[1] == y + 1 else hot)
            cv.put(x, y, "cream" if p.heat > 0.9 else hot)
        elif p.eyes == "wide":
            cv.put(x, y, "ice")
            cv.put(x + 1, y, "sky")
        elif p.eyes == "dim":
            cv.put(x, y, "deep")
        elif p.eyes == "squint":
            cv.put(x, y + 1, "deep")
        elif p.eyes == "roll":
            q = hole[(p.roll + i) % 4] if True else hole[0]
            q = [hole[0], hole[1], hole[3], hole[2]][(p.roll + i * 2) % 4]
            cv.put(q[0], q[1], "sky")
        else:
            cv.put(x, y, "ice")


def dial(cv: Canvas, keep: set, cx: int, cy: int, rx: float, ry: float, p: Pose, eye_pts: list, sx: float = 1.0) -> None:
    """The face: a bezel ring (mauve, its glass glinting stone at the top-left) round a dusk/plum dial with a 12 mark."""
    outer = m_ell(cx + 0.5, cy + 0.5, rx, ry)
    inner = m_ell(cx + 0.5, cy + 0.5, rx - 1.0, ry - 1.0)
    ring = outer - inner
    cv.shade(inner, DIAL_D9 if SOFT else DIAL, ks=1)
    if p.bezel < 0.5:
        for (x, y) in ring:
            cv.put(x, y, "mauve" if (x - cx) + (y - cy) < 2 else "plum")
        g = (round(cx - rx * 0.55), round(cy - ry * 0.55))
        cv.put(g[0], g[1], "stone")
        keep.add(g)
    else:
        for (x, y) in ring:  # the glass door is open: its seat is a dark groove
            cv.put(x, y, "night")
    for (tx, ty) in ((cx, round(cy - ry + 1)), (cx + round(rx - 1), cy), (cx, round(cy + ry - 1)), (cx - round(rx - 1), cy)):
        cv.put(tx, ty, "mauve" if ty <= cy else "dusk")   # the four cardinal marks
        keep.add((tx, ty))
    if p.crack:
        for (x, y) in m_line(cx - 2, cy - 3, cx + 1, cy + 3):
            if (x, y) in inner:
                cv.put(x, y, "stone")
                keep.add((x, y))
    eyes(cv, keep, eye_pts, p)
    hands(cv, keep, cx, cy, p, sx)


def key(cv: Canvas, keep: set, ax: float, ay: float, p: Pose, mode: str) -> None:
    """The Valet's key, too big for it. `inplane`: its axis points at us (front: behind the case; back: over it), the
    bow turning like a propeller. `side`: the axis runs out of its back to the left, the bow turning about it (two
    round lobes face-on, a flat bar edge-on)."""
    ramp = KEY_DEAD if p.kheat < 0.0 else (KEY_HOT if p.kheat > 0.5 else KEY)
    a = math.radians(p.key)
    lobes = set()
    holes = []
    if mode == "side":
        shaft = m_line(ax, ay, ax - 3, ay)
        bx = ax - 5
        c = math.cos(a)
        ext = 4.8 * abs(c)
        lobes |= {(x, y) for (x, y) in shaft}
        lobes |= {(round(bx), ay), (round(bx) - 1, ay), (round(bx) + 1, ay)}
        if ext > 0.8:
            for sgn in (-1, 1):
                ly = ay + sgn * ext
                lobes |= m_ell(bx + 0.5, ly + 0.5, 2.3, max(0.6, 2.4 * abs(c)))
                if abs(c) > 0.6:
                    holes.append((round(bx), round(ly)))
            for y in range(round(ay - ext), round(ay + ext) + 1):
                lobes.add((round(bx), y))
        else:
            lobes |= {(round(bx) + k, ay + s) for k in (-2, -1, 0, 1, 2) for s in (0,)}
            lobes |= {(round(bx) - 1, ay - 1), (round(bx), ay - 1), (round(bx) - 1, ay + 1), (round(bx), ay + 1)}
    else:
        dist = 7.0
        for sgn in (-1, 1):
            lx = ax + sgn * math.sin(a) * dist
            ly = ay - sgn * math.cos(a) * dist
            lobes |= m_ell(lx + 0.5, ly + 0.5, 2.5, 2.5)
            holes.append((round(lx), round(ly)))
            for (x, y) in m_line(ax, ay, ax + sgn * math.sin(a) * (dist - 2), ay - sgn * math.cos(a) * (dist - 2)):
                lobes.add((x, y))
                lobes.add((x + (1 if abs(math.cos(a)) > 0.7 else 0), y + (1 if abs(math.sin(a)) > 0.7 else 0)))
    cv.shade(lobes, ramp, ks=1)
    for h in holes:
        if h in lobes:
            cv.put(h[0], h[1], "void")
    if p.kheat > 0.85:  # wound hard: the key itself glows at its lit edge
        for (x, y) in lobes:
            if (x - 1, y) not in lobes and (x, y - 1) not in lobes and (x, y) not in holes:
                cv.put(x, y, "cream")
    keep |= lobes


def legs(cv: Canvas, keep: set, cx: int, hip_y: int, base: float, p: Pose, xs: tuple) -> None:
    """Two spindly legs, a stone knee glint, brass ball-and-claw feet. Lifted foot rises 2 px; airborne they dangle."""
    if p.sit > 0.6:
        for x in xs:   # seated: only the ball feet show under the plinth
            cv.put(x, base, "dusk")
            cv.put(x + 1, base, "night")
            cv.put(x, base - 1, "night")
        return
    for i, x in enumerate(xs):
        sgn = -1 if i == 0 else 1
        lift = 0
        fx = x
        if p.d == "side":
            fx = x + round(p.step * 2.0 * (1 if i == 1 else -1))
            lift = 2 if (p.step > 0.3 and i == 1) or (p.step < -0.3 and i == 0) else 0
        else:
            lift = 2 if (p.step < -0.3 and i == 0) or (p.step > 0.3 and i == 1) else 0
            fx = x + (sgn if (p.bend > 0.4 or p.squash > 0.0) else 0)
        if p.fly > 0.0:
            fx = x - sgn * (1 if p.d != "side" else 0)
            lift = -1
        foot_y = round(base - 1 - lift)
        knee_y = (hip_y + foot_y) // 2
        kx = fx + (sgn if p.bend > 0.4 and p.d != "side" else 0)
        pts = m_line(x, hip_y, kx, knee_y) + m_line(kx, knee_y, fx, foot_y - 1)
        for (px, py) in pts:
            if SOFT:   # D9: the lit leg's thigh mauve, its shin plum; the far leg a step down (was all blue / deep)
                c = ("mauve" if py < knee_y else "plum") if i == 0 else ("plum" if py < knee_y else "dusk")
                cv.put(px, py, c if px <= kx else "night")
            else:
                cv.put(px, py, ("blue" if i == 0 else "deep") if px <= kx else "night")
            keep.add((px, py))
        cv.put(kx, knee_y, "stone" if (SOFT and i == 0) else "mauve")   # D9: the lit knee a stone glint
        keep.add((kx, knee_y))
        # the ball-and-claw foot: a dusk ball, a stone claw glint on its lit side
        cv.put(fx, foot_y, "dusk")
        cv.put(fx + 1, foot_y, "night")
        cv.put(fx, foot_y + 1, "night")
        cv.put(fx + 1, foot_y + 1, "void")
        cv.put(fx - 1, foot_y + 1, "night")
        cv.put(fx, foot_y, "mauve")
        keep.add((fx, foot_y))
        if SOFT:   # D9: the ball's lit flank and the claw's toe catch the light too (they sank into the floor)
            for (qx, qy, qc) in ((fx, foot_y + 1, "plum"), (fx - 1, foot_y + 1, "dusk")):
                cv.put(qx, qy, qc)
                keep.add((qx, qy))


# ------------------------------------------------------------------------------------------------------- the views
def _incise(cv: Canvas, keep: set, x0: int, x1: int, y: int) -> None:
    """A tarnished incised line on the plinth (mauve, every pixel kept from the rim)."""
    for x in range(x0, x1 + 1):
        if cv.get(x, y) is not None:
            cv.put(x, y, "dusk")


def _tag(top: Canvas, tk: set, x: int, y: int, p: Pose) -> None:
    """The workshop's repair tag, tied to the bezel's latch on a short string and hanging against the case: it is
    spare stock (a mauve card, its lower half in shadow, a dark eyelet). It swings with `tag`."""
    sw = 1 if p.tag > 0.5 else 0
    top.put(x, y + 1, "mauve")
    card = [(x + sw + k, y + 2 + j) for k in (0, 1) for j in (0, 1)]
    for q in card:
        top.put(q[0], q[1], "mauve" if q[1] == y + 2 else "dusk")
    top.put(x + sw, y + 2, "void")
    tk |= set(card) | {(x, y + 1)}


def _finish(cv: Canvas, keep: set, top: Canvas, tk: set, p: Pose, cb: int, cx: int, xs: tuple) -> None:
    top = _shear(top, cb, p.lean, 11.0)
    tk = _shear_set(tk, cb, p.lean, 11.0)
    if p.jx:
        top = _shift(top, p.jx, 0)
        tk = {(x + p.jx, y) for (x, y) in tk}
    legs(cv, keep, cx, cb + 1, AY + (0 if p.fly == 0 else -1), p, xs)
    cv.px.update(top.px)
    keep |= tk


def _lacquer(top: Canvas, tk: set, m: set, cx: int, cb: int, cy: int, r: float, side: bool = False) -> None:
    """D9: the light moved inward. The plinth's upper step catches it on its lit (left) shoulder (plum, a dusk
    pixel after), and the drum's lacquer shows one small gleam at its upper-left shoulder, a pixel inside the edge
    where the case is wide enough (only on the case's own dark pixels, never over the dial or the key)."""
    if not SOFT:
        return
    for (x, y, c) in ((cx - 5, cb - 3, "plum"), (cx - 4, cb - 3, "plum"), (cx - 3, cb - 3, "dusk"),
                      (cx - 6, cb - 1, "dusk"), (cx - 7, cb, "dusk")):
        if (x, y) in m:
            put_keep(top, tk, x, y, c, CASE + SIDE)
    # the drum's bevel: the case pixels round the dial from about nine to eleven o'clock (two plum, a mauve between)
    ring = [(x, y) for (x, y) in m if y < cb - 3 and (x, y) not in tk and top.get(x, y) in ("void", "night", "dusk")]
    if side:
        ring = [(x, y) for (x, y) in ring if x < cx]
    bevel = sorted(ring, key=lambda q: abs(math.atan2(q[1] - cy, q[0] - cx) - math.radians(-150.0)))[:3]
    for k, (x, y) in enumerate(sorted(bevel, key=lambda q: q[1])):
        put_keep(top, tk, x, y, "mauve" if k == 1 else "plum")


def _crown(top: Canvas, m: set) -> None:
    """A dusk lip just under the case's top edge on its lit half: lacquer catching the moon."""
    for (x, y) in m:
        if (x, y - 1) not in m and (x, y + 1) in m and top.get(x, y + 1) == "night" and (x - 1, y) in m:
            top.put(x, y + 1, "dusk")


def front(cv: Canvas, keep: set, fx: Canvas, p: Pose) -> None:
    cx = AX
    cb = case_bottom(p)
    ddy, r = dial_spec(p.style)
    cy = cb - ddy
    top = Canvas(FW, FH)
    tk: set = set()
    kt = Canvas(FW, FH)
    kk: set = set()
    key(kt, kk, cx, cy - 1, p, "inplane")          # behind the case: its bow shows past the shoulders
    for (x, y), c in kt.px.items():
        if y <= cb - 3:
            top.put(x, y, c)
            tk.add((x, y))
    m = case_mask_front(cx, cb, p.style)
    top.shade(m, CASE, ks=2)
    _crown(top, m)
    _incise(top, tk, cx - 6, cx + 6, cb - 2)
    _lacquer(top, tk, m, cx, cb, cy, r)
    eye_pts = [(cx - 3, cy - 2), (cx + 2, cy - 2)]
    dial(top, tk, cx, cy, r, r, p, eye_pts)
    if p.bezel < 0.5:   # the bezel's latch knob, the repair tag tied to it
        top.put(cx + round(r), cy, "stone")
        tk.add((cx + round(r), cy))
    _tag(top, tk, cx + round(r), cy, p)
    if p.bezel >= 0.5:   # the open glass door seen edge-on at its hinge (left), standing out of the case
        for y in range(round(cy - r + 1), round(cy + r)):
            top.put(cx - round(r) - 1, y, "stone" if y == round(cy - r + 2) else "dusk")
            tk.add((cx - round(r) - 1, y))
    if p.spring > 0.0:
        _spring(fx, cx + 2, cb - 13, p.spring)
    _finish(cv, keep, top, tk, p, cb, cx, (cx - 3, cx + 3))


def back(cv: Canvas, keep: set, fx: Canvas, p: Pose) -> None:
    cx = AX
    cb = case_bottom(p)
    ddy, r = dial_spec(p.style)
    cy = cb - ddy
    top = Canvas(FW, FH)
    tk: set = set()
    m = case_mask_front(cx, cb, p.style)
    top.shade(m, CASE, ks=2)
    _crown(top, m)
    _incise(top, tk, cx - 6, cx + 6, cb - 2)
    _lacquer(top, tk, m, cx, cb, cy, r)
    door = m_ell(cx + 0.5, cy + 0.5, r - 0.5, r - 0.5) - m_ell(cx + 0.5, cy + 0.5, r - 1.5, r - 1.5)
    for (x, y) in door:
        top.put(x, y, "dusk" if y < cy else "night")
    top.put(cx - round(r - 0.5), cy, "mauve")      # the back door's hinge
    tk.add((cx - round(r - 0.5), cy))
    # the movement glows through a slot in the back door (the key's light inside)
    glow = "gold" if p.kheat > 0.85 else ("apricot" if p.kheat > 0.4 else ("coral" if p.eyes != "dark" else "wine"))
    for (x, y) in ((cx + 2, cy + 2), (cx + 3, cy + 2), (cx + 2, cy + 3)):
        top.put(x, y, glow)
        tk.add((x, y))
    key(top, tk, cx, cy - 1, p, "inplane")
    top.put(cx, cy - 1, "stone")
    if p.spring > 0.0:
        _spring(fx, cx - 2, cb - 13, p.spring)
    _finish(cv, keep, top, tk, p, cb, cx, (cx - 3, cx + 3))


def side(cv: Canvas, keep: set, fx: Canvas, p: Pose) -> None:
    """3/4 from the right: a dark side panel at the back (left), the face compressed on the front, the key out the
    back to the left, the bezel bulging a pixel at the front."""
    cx = AX + 1
    cb = case_bottom(p)
    ddy, r = dial_spec(p.style)
    cy = cb - ddy
    top = Canvas(FW, FH)
    tk: set = set()
    panel, face = side_masks(cx, cb, p.style)
    back_x = min(x for (x, y) in panel | face)
    key(top, tk, back_x, cy - 1, p, "side")
    top.shade(panel, SIDE, ks=1)
    top.shade(face, CASE, ks=2)
    _crown(top, face)
    _incise(top, tk, cx - 6, cx + 5, cb - 2)
    _lacquer(top, tk, panel | face, cx, cb, cy, r, side=True)
    dcx = cx + 2 if p.style != "lancet" else cx + 2
    eye_pts = [(dcx - 2, cy - 2), (dcx + 1, cy - 2)]
    rx = r * 0.8
    dial(top, tk, dcx, cy, rx, r, p, eye_pts, sx=0.8)
    edge = dcx + round(rx)
    for y in range(round(cy - 2), round(cy + 3)):  # the bezel's bulge on the front edge
        if p.bezel < 0.5:
            top.put(edge + 1, y, "dusk" if y > cy else "mauve")
            tk.add((edge + 1, y))
    _tag(top, tk, edge, cy + 1, p)
    if p.bezel >= 0.5:  # the glass door swung open to the front, hanging on its hinge
        door = m_ell(edge + 3.5, cy + 0.5, 1.6, r - 0.2) - m_ell(edge + 3.5, cy + 0.5, 0.6, r - 1.2)
        for (x, y) in door:
            top.put(x, y, "dusk" if y < cy else "night")
            tk.add((x, y))
        top.put(edge + 3, round(cy - r + 2), "stone")
        tk.add((edge + 3, round(cy - r + 2)))
    if p.spring > 0.0:
        _spring(fx, cx - 2, cb - 13, p.spring)
    _finish(cv, keep, top, tk, p, cb, cx, (cx - 3, cx + 1))


def _shift(cv: Canvas, dx: int, dy: int) -> Canvas:
    out = Canvas(cv.w, cv.h)
    for (x, y), c in cv.px.items():
        out.put(x + dx, y + dy, c)
    return out


def _shear_set(s: set, pivot_y: float, lean: float, height: float) -> set:
    if abs(lean) < 0.01:
        return s
    return {(x + round(lean * max(0.0, (pivot_y - y) / height)), y) for (x, y) in s}


def _spring(fx: Canvas, x: int, y: int, amt: float) -> None:
    """A mainspring sprung out of the top seam: a little stone/mauve coil boinging up."""
    h = round(2 + 3 * amt)
    for k in range(h):
        fx.put(x + (k % 2), y - k, "stone" if k == h - 1 else "mauve")
    fx.put(x + (h % 2), y - h, "stone")


def fx_layer(fx: Canvas, p: Pose) -> None:
    """Effects drawn over the outline: the just-thrown hand's streak, dust at the feet."""
    cb = case_bottom(p)
    cy = cb - dial_spec(p.style)[0]
    if p.streak:
        if p.d == "side":
            x0 = AX + 1 + 2 + 5
            y = cy + (-1 if p.streak == 1 else 1)
            for k in range(6):
                fx.put(x0 + k, y, "gold" if k > 1 else "apricot")
            fx.put(x0 + 6, y, "cream")
        elif p.d == "front":
            x = AX + (-1 if p.streak == 1 else 1)
            for k in range(4):
                fx.put(x, cy + 5 + k, "gold" if k > 0 else "apricot")
            fx.put(x, cy + 9, "cream")
        else:
            x = AX + (-1 if p.streak == 1 else 1)
            for k in range(3):
                fx.put(x, cb - 13 - k, "gold")
    if p.dust > 0.0:
        for sgn in (-1, 1):
            for k in range(round(1 + 2 * p.dust)):
                fx.put(AX + sgn * (6 + k * 2), AY - k, "mauve" if k else "stone")


def draw(p: Pose) -> Image.Image:
    cv = Canvas(FW, FH)
    fx = Canvas(FW, FH)
    keep: set = set()
    {"front": front, "back": back, "side": side}[p.d](cv, keep, fx, p)
    fx_layer(fx, p)
    if SOFT:
        cy = case_bottom(p) - dial_spec(p.style)[0]
        out = outline(rim_soft(cv, keep, top_until=round(cy - 4), step=CLOCK_STEP, top=CLOCK_TOP))
    else:
        out = outline(rim(cv, keep))
    img = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    img.alpha_composite(out.image())
    img.alpha_composite(fx.image())
    return img
