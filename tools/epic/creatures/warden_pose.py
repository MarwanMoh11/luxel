#!/usr/bin/env python3
"""The Doorman (kind `warden`): the black umbrella (its shield) in every state, the arms, and `draw(pose)`.

Parts, masks and shading: warden_parts.py. The animation schedule and export: warden.py.
Umbrella states: whole (the shield), torn (cracked: a gore ripped out, a rib snapped), dent / flip / snap (the
break: it buckles, blows inside out, a rib flies), wreck (no shield: collapsed inside out and dragged by its crook).
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import warden_parts as wp  # noqa: E402
import doorman_light as dl  # noqa: E402
from warden_parts import AX, AY, COAT, FH, FW, Canvas, Pose, m_ell, m_line, m_poly  # noqa: E402

CAN = ("void", "night", "deep")     # the canopy's gores: wet black, a navy sheen where the moon finds it
RIB_TIP = "stone"
RIB = "dusk"


# ------------------------------------------------------------------------------------------------------ side view
def canopy_side(cv: Canvas, fx: Canvas, hand, ang: float, p: Pose, state: str) -> None:
    """Seen side-on the open umbrella is a 'D', convex toward the facing; `ang` turns it about the hand."""
    hx, hy = hand
    hx += p.shake
    a = math.radians(ang)
    ax_, ay_ = math.cos(a), math.sin(a)
    nx_, ny_ = -ay_, ax_
    R, D, L = 12.5, 9.0, 3.5
    if state == "dent":
        R, D = 13.0, 4.0
    inv = state in ("flip", "snap")

    def at(t, along):
        return (hx + ax_ * (L + along) + nx_ * R * t, hy + ay_ * (L + along) + ny_ * R * t)

    # the crook handle behind the fist, the shaft to the apex
    for (u, v) in ((-1.0, 0.0), (-2.0, 0.0), (-2.5, 1.0), (-2.0, 2.0)):
        cv.put(hx + ax_ * u + nx_ * v, hy + ay_ * u + ny_ * v, "mauve" if u < -1.5 else "plum")
    far = D + 0.5 if not inv else 1.0
    for (x, y) in m_line(hx, hy, *at(0, far)):
        cv.put(x, y, "dusk")
    ribs_t = (-1.0, -0.5, 0.0, 0.5, 1.0)
    dome = []
    for i in range(21):
        t = -1.0 + i / 10.0
        bul = D * math.sqrt(max(0.0, 1.0 - t * t))
        dome.append(at(t, -bul * 0.8 if inv else bul))
    rim = []
    for i in range(len(ribs_t) - 1, -1, -1):
        rim.append(at(ribs_t[i], 0.0))
        if i > 0:
            rim.append(at(0.5 * (ribs_t[i] + ribs_t[i - 1]), 1.3 if not inv else -0.8))
    mask = m_poly(dome + rim)
    if state == "torn":  # a gore torn clean out of the canopy: a bite right through its silhouette
        mask -= m_poly([at(-0.8, -1.5), at(-0.05, -1.5), at(-0.15, D * 0.5), at(-0.35, D * 1.4), at(-0.8, D * 1.4)])
    cv.shade(mask, CAN, ks=2)
    if not inv:
        for i in range(21):
            t = -1.0 + i / 10.0
            q = at(t, D * math.sqrt(max(0.0, 1.0 - t * t)) - 0.6)
            if (round(q[0]), round(q[1])) in mask:
                if wp.D9:  # D9: the sheen inside the dome only on the lit gore, deep, never a blue band round it
                    if -0.8 <= t <= -0.2:
                        cv.put(*q, "deep")
                else:
                    cv.put(*q, "blue" if t < -0.2 else "deep")
        if wp.D9:  # D9: the lit gore (between ribs 0 and 1) a navy panel with a sheen: the prop reads as a surface
            for ti in range(9):
                t = -0.92 + ti * 0.05
                for ai in range(8):
                    q = at(t, D * (0.30 + ai * 0.07) * math.sqrt(max(0.0, 1.0 - t * t)))
                    if (round(q[0]), round(q[1])) in mask and cv.get(*q) in ("void", "night"):
                        cv.put(*q, "deep")
        if wp.D9:  # D9: the lit gore's fold (a muted crease along rib 1, the light moved inward off the edge)
            for u in (0.35, 0.5, 0.65, 0.8):
                q = at(-0.62, D * u)
                if (round(q[0]), round(q[1])) in mask:
                    cv.put(*q, "dusk" if u < 0.7 else "plum")
    # ribs over the gores (two bent wrong), pale tips past the rim
    bent = {0: (-1.6, -0.12), 3: (1.4, 0.10)} if state != "dent" else {}
    for i, t in enumerate(ribs_t):
        if state == "torn" and i == 3:
            continue
        top = at(t * 0.15, (D * 0.92) if not inv else -D * 0.7)
        mid = at(t * 0.75, (D * 0.66) if not inv else -D * 0.55)
        b_al, b_ac = bent.get(i, (0.0, 0.0))
        tip = at(t + b_ac, (-1.0 + b_al) if not inv else (1.6 + b_al))
        for (x, y) in m_line(*top, *mid) + m_line(*mid, *tip):
            if (x, y) in mask:
                cv.put(x, y, "void")
        cv.put(*tip, RIB_TIP if i in (0, 4) else "dusk")
    for k, col in ((1.2, "mauve"), (2.2, RIB_TIP), (3.2, RIB_TIP)):  # the ferrule: a spike off the crown
        cv.put(*at(0, (D + k) if not inv else 0.8 + k * 0.6), col)
    if not inv and wp.D9 and wp.D9_SPECKS:  # D9 round 1-3 (off: read as flecks): the wet silk's sheen, a pale streak across the lit gore (not a saturated blue: it
        for k, col in ((-0.80, "plum"), (-0.72, "mauve"), (-0.64, "stone"), (-0.56, "mauve"), (-0.48, "plum")):
            for dd in (0.70, 0.58):          # survives the night) 2 px thick: it must survive the 0.75 draw
                q = at(k, D * math.sqrt(1 - k * k) * dd)
                if (round(q[0]), round(q[1])) in mask:
                    cv.put(*q, col if dd > 0.6 else ("plum" if col != "plum" else "dusk"))
    if not inv:
        for k in (-0.82, -0.68, -0.5):  # wet sheen where the moon catches the dome
            q = at(k, D * math.sqrt(1 - k * k) * 0.82)
            cv.put(*q, "blue" if k > -0.6 else "sky")
        st = at(0.15, 1.0)                # the closing strap dangling under the canopy, its popper
        cv.put(st[0], st[1] + 1, "dusk")
        cv.put(st[0], st[1] + 2, "dusk")
        cv.put(st[0], st[1] + 3, "mauve")
    if state == "torn":
        for (t0, a0, t1, a1, t2, a2) in ((-0.1, D * 0.5, -0.45, D * 0.8, -0.9, D * 0.55),):
            cv.line(*at(t0, a0), *at(t1, a1), "blue")        # bare wire ribs across the hole, bent wrong
            cv.line(*at(t1, a1), *at(t2, a2), "sky")
            cv.put(*at(t2, a2), RIB_TIP)
        f = at(-0.45, -0.6)                                 # a rag of fabric hanging off the tear
        for k in range(3):
            cv.put(f[0] + (k if p.flap > 0.5 else 0) * 0.3, f[1] + k, "night")
    if state == "snap":
        for (t, al) in ((-0.7, 4.0), (0.55, 5.5)):
            q = at(t, al)
            cv.line(q[0], q[1], q[0] + nx_ * t * 3 + ax_ * 2, q[1] + ny_ * t * 3 + ay_ * 2, RIB)
            cv.put(q[0] + nx_ * t * 3 + ax_ * 2, q[1] + ny_ * t * 3 + ay_ * 2, RIB_TIP)
    if p.drip >= 0.0:
        drip(fx, at(ribs_t[-1], -1.0), p.drip, AY + p.bob)


def wreck_side(cv: Canvas, hand, ang: float, ground: float, p: Pose) -> None:
    """No shield: the fabric gone, a bare frame of bent wires on the shaft and two rags, dragged by its crook.
    `ang` = the shaft's angle from the fist (90 = straight down)."""
    hx, hy = hand
    a = math.radians(ang)
    ax_, ay_ = math.cos(a), math.sin(a)
    ln = 15.0
    if 0.0 < ay_:
        ln = min(ln, max(6.0, (ground - hy) / ay_))
    tip = (hx + ax_ * ln, hy + ay_ * ln)
    nx_, ny_ = -ay_, ax_
    cv.put(hx - ax_ * 1.5, hy - ay_ * 1.5, "plum")              # the crook
    cv.put(hx - ax_ * 2.0 + nx_, hy - ay_ * 2.0 + ny_, "mauve")
    cv.line(hx, hy, *tip, "dusk")
    sw = p.flap
    hub = (hx + ax_ * ln * 0.55, hy + ay_ * ln * 0.55)
    for (dl, dc, kink) in ((4.5, -4.0 - sw, 1.5), (6.0, 3.5, -1.0), (2.5, 5.0 + sw * 0.5, 1.0)):
        mid = (hub[0] + ax_ * dl * 0.5 + nx_ * dc * 0.5, hub[1] + ay_ * dl * 0.5 + ny_ * dc * 0.5)
        end = (hub[0] + ax_ * (dl + kink) + nx_ * dc, hub[1] + ay_ * (dl + kink) + ny_ * dc)
        cv.line(*hub, *mid, RIB)
        cv.line(*mid, *end, RIB)
        cv.put(*end, RIB_TIP)
    for (u, w) in ((0.62, 1.5), (0.8, 1.0)):                    # two rags left on the frame
        c = (hx + ax_ * ln * u, hy + ay_ * ln * u)
        cv.shade(m_ell(c[0] + nx_ * 0.8, c[1] + ny_ * 0.8, w + 0.4, w), CAN, ks=1)
    cv.put(*tip, RIB_TIP)


def drip(fx: Canvas, tip, ph: float, ground: float) -> None:
    """Rain off a rib tip: it gathers, falls, and ticks on the ground."""
    tx, ty = tip
    if ph < 0.4:
        fx.put(tx, ty + 1, "sky")
        if ph > 0.2:
            fx.put(tx, ty + 2, "ice")
        return
    if ph < 0.85:
        y = ty + 2 + (ground - ty - 2) * ((ph - 0.4) / 0.45) ** 1.7
        fx.put(tx, y, "ice")
        fx.put(tx, y - 1, "blue")
        return
    fx.put(tx - 1, ground, "blue")
    fx.put(tx + 1, ground, "blue")
    fx.put(tx, ground - 1, "sky")


def arm_side(cv: Canvas, shoulder, hand) -> None:
    """The near arm, too long for its sleeve: a cuff that ends halfway, a bare wrist, a fist on the crook."""
    sx, sy = shoulder
    hx, hy = hand
    dx, dy = hx - sx, hy - sy
    n = max(1.0, math.hypot(dx, dy))
    ux, uy = dx / n, dy / n
    sleeve = set()
    cuff_at = 0.62
    for i in range(int(n * cuff_at) + 1):
        c = (sx + ux * i, sy + uy * i)
        r = 2.3 - 0.6 * (i / n)
        sleeve |= m_ell(c[0], c[1], r, r)
    cv.shade(sleeve, COAT, ks=1)
    cx_, cy_ = sx + ux * n * cuff_at, sy + uy * n * cuff_at
    cv.put(cx_, cy_ - 1, "plum")                          # the cuff
    cv.put(cx_, cy_, "plum")
    cv.put(cx_, cy_ + 1, "dusk")
    wrist = m_line(cx_ + ux, cy_ + uy, hx - ux * 1.5, hy - uy * 1.5)
    for (x, y) in wrist:
        cv.put(x, y, "plum")
        cv.put(x, y + 1, "dusk")
    fist = m_ell(hx, hy, 1.8, 1.6)
    cv.shade(fist, ("dusk", "plum", "mauve"), ks=1)
    cv.put(hx, hy - 1, "stone")                           # a knuckle catching the light
    cv.put(hx + 1, hy + 1, "night")


# ---------------------------------------------------------------------------------------------- front / back view
def _gores(cv: Canvas, mask, cx, cy, n: int, lit_bias: float, inside: bool) -> None:
    """Alternate gore shading round the canopy; the upper left catches the moon."""
    for (x, y) in mask:
        ang = math.atan2(y + 0.5 - cy, x + 0.5 - cx)
        k = int(((ang + math.pi / 2) % math.tau) / math.tau * n)
        r = math.hypot((x + 0.5 - cx), (y + 0.5 - cy))
        lit = (-(x - cx) - (y - cy)) * 0.12 + lit_bias
        if inside:
            c = "void" if (k % 2 == 0 or r < 2.5) else "night"
        else:
            c = "night" if k % 2 == 0 else "void"
            if lit > 1.2 and k % 2 == 0:
                c = "deep"
        cv.put(x, y, c)


def canopy_disc(cv: Canvas, fx: Canvas, cx, cy, rx, ry, p: Pose, state: str, inside: bool) -> list:
    """The open umbrella seen from the front (its outside) or from behind (its inside, ribs and stretchers)."""
    n = 8
    mask = m_ell(cx, cy, rx, ry)
    tips = []
    for i in range(n):
        a = (i + 0.5) / n * math.tau - math.pi / 2
        sa = a + math.pi / n
        mask -= m_ell(cx + math.cos(sa) * (rx + 0.4), cy + math.sin(sa) * (ry + 0.4), 1.2, 1.0)  # scallops
        bend = {1: 0.22, 5: -0.18}.get(i, 0.0)
        tips.append((cx + math.cos(a + bend) * (rx + 0.7), cy + math.sin(a + bend) * (ry + 0.7), a, i))
    if state == "torn":  # a bite out of the top right of the canopy
        tear = m_poly([(cx + 1, cy - ry - 2), (cx + rx + 2, cy - ry - 2), (cx + rx + 2, cy - 1), (cx + rx * 0.55, cy - ry * 0.2),
                       (cx + 2, cy - ry * 0.55)])
        mask -= tear
    _gores(cv, mask, cx, cy, n, 0.0, inside)
    for (tx, ty, a, i) in tips:
        if state == "torn" and i in (0, 1):
            continue
        mx, my = cx + math.cos(a) * rx * 0.5, cy + math.sin(a) * ry * 0.5
        lit_rib = wp.D9 and wp.D9_SPECKS and not inside and math.cos(a) < -0.3 and math.sin(a) < -0.3   # D9 r1-3
        for (x, y) in m_line(cx, cy, mx, my) + m_line(mx, my, tx, ty):
            if (x, y) in mask:
                cv.put(x, y, "void" if not inside else "dusk")
                if lit_rib and (x + 1, y) in mask and math.hypot(x - cx, y - cy) > 2.5:
                    cv.put(x + 1, y, "dusk")     # the fold beside the rib catches the moon
        cv.put(tx, ty, RIB_TIP if (math.sin(a) > 0.3 and math.cos(a) < 0.4) else "dusk")
        if inside:  # the stretchers, a ring of short struts near the shaft
            cv.put(cx + math.cos(a) * rx * 0.3, cy + math.sin(a) * ry * 0.3, "stone")
    cv.put(cx, cy, RIB_TIP)
    if not inside and wp.D9 and wp.D9_SPECKS:  # D9 round 1-3 (off): a pale streak across the upper-left gores
        for (u, v, col) in ((-0.74, -0.18, "plum"), (-0.68, -0.34, "mauve"), (-0.58, -0.48, "stone"),
                            (-0.46, -0.58, "mauve"), (-0.32, -0.66, "plum")):
            for (ox, oy) in ((0, 0), (1, 0), (0, 1)):   # 2 px thick: it must survive the 0.75 draw
                q = (round(cx + rx * u) + ox, round(cy + ry * v) + oy)
                if q in mask:
                    cv.put(*q, col if (ox, oy) == (0, 0) else ("plum" if col != "plum" else "dusk"))
    if not inside:  # the ferrule pointing at you
        cv.put(cx - 1, cy, "mauve")
        cv.put(cx, cy - 1, "stone")
        cv.put(cx - rx * 0.5, cy - ry * 0.55, "sky")
        cv.put(cx - rx * 0.36, cy - ry * 0.68, "blue")
        cv.put(cx - rx * 0.62, cy - ry * 0.38, "blue")
    if state == "torn":
        cv.line(cx + 2, cy - 1, cx + rx * 1.05, cy - ry * 1.25, "blue")
        cv.put(cx + rx * 1.05, cy - ry * 1.25, RIB_TIP)
    if state == "dent":
        for k in range(-2, 3):
            cv.put(cx + k, cy - ry * 0.35 + abs(k) * 0.4, "void")
    if p.drip >= 0.0:
        lo = max(tips, key=lambda t: t[1])
        drip(fx, (lo[0], lo[1]), p.drip, AY + p.bob)
    return tips


def flip_disc(cv: Canvas, cx, cy, rx, ry, snap: bool) -> None:
    """Blown inside out: a crumpled cup, the ribs splayed out past it like broken fingers."""
    cup = m_ell(cx, cy, rx * 0.72, ry * 0.55) | m_ell(cx, cy + ry * 0.3, rx * 0.45, ry * 0.4)
    cv.shade(cup, CAN, ks=1)
    for i in range(8):
        a = (i + 0.5) / 8 * math.tau - math.pi / 2
        ln = 1.2 + (0.3 if i % 3 == 0 else 0.0)
        tx, ty = cx + math.cos(a) * rx * ln, cy + math.sin(a) * ry * ln - 2.5
        cv.line(cx + math.cos(a) * rx * 0.45, cy + math.sin(a) * ry * 0.45, tx, ty, RIB)
        cv.put(tx, ty, RIB_TIP)
    if snap:
        for (dx, dy) in ((-rx - 3, -ry - 1), (rx + 3, -ry - 3)):
            cv.put(cx + dx, cy + dy, RIB)
            cv.put(cx + dx + 1, cy + dy + 1, RIB_TIP)


def wreck_hang(cv: Canvas, hand, ground, p: Pose, side: int) -> None:
    """Front/back: the dead umbrella hangs by its crook at the doorman's side: a bare bent frame, two rags."""
    hx, hy = hand
    tip = (hx + side * 1.5, ground)
    cv.put(hx, hy - 1, "mauve")
    cv.put(hx - side, hy - 2, "plum")
    cv.line(hx, hy, *tip, "dusk")
    hub = (hx + side * 0.8, hy + (tip[1] - hy) * 0.5)
    for (dx, dy, kx) in ((-4.0, -3.0 - p.flap, -1), (4.0, -3.5 + p.flap, 1), (-3.0, 2.0, 1)):
        mid = (hub[0] + dx * 0.5, hub[1] + dy * 0.5 - 0.5)
        end = (hub[0] + dx + kx, hub[1] + dy)
        cv.line(*hub, *mid, RIB)
        cv.line(*mid, *end, RIB)
        cv.put(*end, RIB_TIP)
    for (u, w) in ((0.62, 1.4), (0.78, 1.0)):
        y = hy + (tip[1] - hy) * u
        cv.shade(m_ell(hx + side * (u * 1.5 + 0.8), y, w + 0.3, w), CAN, ks=1)
    cv.put(*tip, RIB_TIP)


def hand_hang(cv: Canvas, x, y, side: int = 1) -> None:
    """A free hand hanging out of a short sleeve: a cuff, a bare wrist, three long fingers."""
    cv.put(x, y - 2, "plum")
    cv.put(x + side, y - 2, "plum")
    cv.shade(m_ell(x + 0.5 * side, y, 1.6, 1.3), ("dusk", "plum", "mauve"), ks=1)
    for k in (-1, 0, 1):
        cv.put(x + 0.5 * side + k, y + 1.5 + (1 if k == 0 else 0), "plum")
    cv.put(x, y - 0.5, "stone")


def fingers_over(cv: Canvas, cx, top) -> None:
    """Long fingers hooked over the top of the canopy, like someone peering over a wall."""
    for fxp in (cx - 3, cx - 1, cx + 2, cx + 4):
        cv.put(fxp, top - 1, "plum")
        cv.put(fxp, top, "mauve")
        cv.put(fxp, top + 1, "dusk")
    cv.put(cx - 3, top - 1, "stone")
    cv.put(cx + 2, top - 1, "stone")


# ------------------------------------------------------------------------------------------------------- assemble
def draw(p: Pose) -> Image.Image:
    cv = Canvas()
    fx = Canvas()
    keep: set = set()
    base = AY + p.bob
    umb = p.umb
    if p.d == "side":
        cx = AX - 4
        wp.feet(cv, p, cx, base)
        k = wp.body_side(cv, p, cx, base)
        hx = cx + 6 + p.lean + 2.5 * p.stretch
        hy = base - 17 + 2.0 * p.squat + p.head_dy
        s0 = dict(cv.px)
        wp.head(cv, p, hx, hy)
        face = _wrote(s0, cv.px)
        hand = (k["hand"][0] + p.hand[0], k["hand"][1] + p.hand[1])
        s0 = dict(cv.px)
        if umb in ("whole", "torn", "dent", "flip", "snap"):
            canopy_side(cv, fx, hand, p.ang, p, umb)
        elif umb == "wreck":
            wreck_side(cv, hand, p.ang, base, p)
        prop = _wrote(s0, cv.px)
        arm_side(cv, k["shoulder"], hand)
        if p.smear > 0.0:
            smear_side(fx, hand, p.ang, p.smear)
        left, right, top = cx - 12, hand[0] + 8, hy - 9
    else:
        cx = AX
        front = p.d == "front"
        dx, dy, s = p.disc
        behind = front and dy < -8          # raised over its head: the canopy goes behind the face
        s0 = dict(cv.px)
        if not front and umb in ("whole", "torn", "dent"):
            canopy_disc(cv, fx, cx + 8 + dx, base - 21 + dy, 11.5 * s * p.squish, 7.5 * s, p, umb, True)
            cv.line(cx + 8 + dx, base - 21 + dy, cx + 6, base - 12, "dusk")
        if not front and umb in ("flip", "snap"):
            flip_disc(cv, cx + 8 + dx, base - 21 + dy, 10.5 * s, 7.0 * s, umb == "snap")
        if behind and umb in ("whole", "torn", "dent"):   # hauled up over its right shoulder
            canopy_disc(cv, fx, cx + 5 + dx, base - 27 + (dy + 15) * 0.6, 11.0 * s * p.squish, 7.5 * s, p, umb, True)
        prop = _wrote(s0, cv.px)
        wp.feet(cv, p, cx, base)
        wp.body_front(cv, p, cx, base) if front else wp.body_back(cv, p, cx, base)
        hy = base - 18 + 2.0 * p.squat + p.head_dy
        s0 = dict(cv.px)
        wp.head(cv, p, cx + p.lean * 0.3, hy)
        face = _wrote(s0, cv.px)
        s0 = dict(cv.px)
        if front:
            ux, uy = cx - 1 + dx, base - 5 + dy
            if umb in ("whole", "torn", "dent") and not behind:
                canopy_disc(cv, fx, ux, uy, 12.5 * s * p.squish, 8.5 * s, p, umb, False)
                fingers_over(cv, ux, uy - 8.5 * s)
            elif umb in ("flip", "snap"):
                flip_disc(cv, ux, uy - 2, 11.0 * s, 8.0 * s, umb == "snap")
            elif umb == "wreck":
                wreck_hang(cv, (cx - 14 + p.hand[0], base - 10 + p.hand[1]), base, p, 1)
                hand_hang(cv, cx - 14 + p.hand[0], base - 11 + p.hand[1], -1)
            if umb == "wreck" or umb in ("flip", "snap") or behind:
                hand_hang(cv, cx + 14, base - 10 + 2 * p.squat, 1)
        else:
            if umb == "wreck":
                wreck_hang(cv, (cx + 13 + p.hand[0], base - 13 + p.hand[1]), base, p, -1)
            for sgn in (-1, 1):  # elbows out at the sides, the hands round the shaft in front
                cv.shade(m_ell(cx + sgn * 10.0, base - 16 + 3 * p.squat, 1.6, 2.2), COAT, ks=1)
                cv.put(cx + sgn * 10.0, base - 14 + 3 * p.squat, "plum")
        prop.update(_wrote(s0, cv.px))
        left, right, top = cx - 13, cx + 14, hy - 9
    # Size and shadow (Marwan after seeing the pilot in the game, 2026-12-04: "the enemy is too big. Make it smaller",
    # "remove the shadow ... it just looks unrealistic"): the whole figure is drawn at SIZE about its feet before the
    # rim and outline passes (so those stay 1 px), and no long shadow is baked (the outline grounds him).
    sx, sy = SIZE, SIZE
    if p.stretch > 0.01:
        sx *= 1.0 + 0.24 * p.stretch
        sy *= 1.0 - 0.12 * p.stretch
    full = cv
    cv = _stretch(full, sx, sy)
    keep = _stretch_set(keep, full, sx, sy)
    fx = _stretch(fx, SIZE, SIZE)
    # D9: the light moved inward (doorman_light); only pixels the head / the umbrella still show count as theirs
    face = _stretch_set({q for q, c in face.items() if full.px.get(q) == c}, full, sx, sy)
    prop = _stretch_set({q for q, c in prop.items() if full.px.get(q) == c}, full, sx, sy)
    LAST_REGIONS["face"], LAST_REGIONS["prop"] = face, prop   # for the D9 measurements (docs/.../d9/warden)
    if not wp.D9:
        lit = wp.rim(cv, keep)
    elif wp.D9_MODE == "planes":
        lit = dl.planes_d9(cv, keep, face, prop)
    else:
        lit = dl.rim_plum(cv, keep, prop)
    out = wp.outline(lit)
    img = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    img.alpha_composite(out.image())
    img.alpha_composite(fx.image())
    return img


LAST_REGIONS: dict = {}


def _wrote(before: dict, after: dict) -> dict:
    """{pixel: colour} a part wrote between two snapshots."""
    return {q: c for q, c in after.items() if before.get(q) != c}


SIZE = 0.75  # the Doorman's size against his first drawing (1.0 = 37x34 px front, as tall as 1.4 Wicks)


def _stretch_set(keep: set, cv: Canvas, sx: float, sy: float) -> set:
    """Where the pixels of `keep` land after _stretch (the rim pass must still skip them)."""
    out = set()
    for y in range(cv.h):
        for x in range(cv.w):
            src = (math.floor(AX + (x + 0.5 - AX) / sx), math.floor(AY + (y + 0.5 - AY) / sy))
            if src in keep:
                out.add((x, y))
    return out


def _stretch(cv: Canvas, sx: float, sy: float) -> Canvas:
    out = Canvas(cv.w, cv.h)
    for y in range(cv.h):
        for x in range(cv.w):
            srcx = AX + (x + 0.5 - AX) / sx
            srcy = AY + (y + 0.5 - AY) / sy
            c = cv.px.get((math.floor(srcx), math.floor(srcy)))
            if c is not None:
                out.px[(x, y)] = c
    return out


def smear_side(fx: Canvas, hand, ang: float, amt: float) -> None:
    """The sweep's wake: thin arcs where the canopy's rim just passed (cold, wet)."""
    hx, hy = hand
    for (r, col) in ((13.0, "sky"), (10.5, "deep")):
        for k in range(10):
            a = math.radians(ang - 70 * amt + k * 7.0 * amt)
            fx.put(hx + math.cos(a) * r, hy + math.sin(a) * r, col)
