#!/usr/bin/env python3
"""The Grate Hound drawn in its three views at final size (firedog_parts.py has the pose and the helpers).

Side (faces right): a gaunt hound, the riveted billet-bar spine, the deep grate ribcage hung under the front half, a
tucked waist, stick legs ending in scroll feet, the poker tail up behind. Front (faces down, toward the viewer) and back
(faces up, away): drawn top-down so the length of the dog runs up the screen. Front: the head low between the forelegs,
the barrel of glowing ribs behind it, the back running away to the rump and the poker. Back: the rump and hind legs
nearest, the poker over one hip, the ribs fanning off the spine, the head small and far at the top.
"""
from __future__ import annotations

import math

from PIL import Image

from firedog_parts import (AX, AY, FACE, IRON, Canvas, Pose, bar_glow, cut_round, ember_eye, face, fill_grate, finish, form_light,
                           kput, leg, lit_bars, m_ell, m_line, m_poly, poker, scroll_foot, smoke_puff, sparks, steam)


def _shape_bottom(t: float) -> float:
    """Depth of the ribcage along its length (0 = the waist end, 1 = the chest): tucked behind, deep in front."""
    if t < 0.35:
        return 0.45 + t / 0.35 * 0.5
    if t < 0.82:
        return 0.95 + (t - 0.35) * 0.1
    return 1.0 - (t - 0.82) / 0.18 * 0.38


def side(p: Pose) -> Image.Image:
    cv, fx, keep = Canvas(52, 44), Canvas(52, 44), set()
    base = AY + p.bob + 2.0 * p.land
    c, s, a, l = p.crouch, p.stretch, p.air, p.land
    lie = p.extra.get("lie", 0.0)
    sx = (31.0 + 2.0 * s + 1.0 * c + 1.0 * l, 26.0 + 4.0 * c + p.bob + 2.0 * l - 1.0 * a + 7.0 * lie)   # shoulder
    hx = (17.0 - 2.0 * s - 1.0 * l, 27.0 - 1.0 * c + p.bob + 2.0 * l + 6.0 * lie)                        # hip
    shake = round(p.shake)
    sx = (sx[0] + shake, sx[1])
    hx = (hx[0] + shake, hx[1])

    def top(x: float) -> float:
        t = (x - hx[0]) / max(1.0, sx[0] - hx[0])
        return hx[1] + (sx[1] - hx[1]) * t + (0.6 * math.sin(t * math.pi) if t > 0 else 0.0) * -0.0

    st = p.extra.get("step", 0.0)
    ph = p.gait
    sw_a, sw_b = st * math.sin(ph), st * math.sin(ph + math.pi)
    lift_a = 1 if (st and math.cos(ph) > 0.35) else 0
    lift_b = 1 if (st and math.cos(ph + math.pi) > 0.35) else 0
    # Paw targets (near fore, far fore, near hind, far hind).
    if lie > 0.0:
        nf, ff = (sx[0] + 5, base), (sx[0] + 4, base - 1)
        nh, fh = (hx[0] + 4, base), (hx[0] + 5, base - 1)
    elif a > 0.0 or s > 0.0:
        nf = (sx[0] + 3 + 3 * s, base - 4 * a)
        ff = (sx[0] + 1 + 2 * s, base - 3 * a - 1)
        nh = (hx[0] - 4 - 3 * s, base - 2 * a)
        fh = (hx[0] - 2 - 2 * s, base - 2 * a - 1)
    elif l > 0.0:
        nf, ff = (sx[0] + 3, base), (sx[0] + 1, base)
        nh, fh = (hx[0] - 3, base), (hx[0] - 1, base)
    elif c > 0.0:
        nf, ff = (sx[0] + 2 + 1 * c, base), (sx[0] + 0.5 + 1 * c, base)
        nh, fh = (hx[0] + 1 + 2 * c, base), (hx[0] + 2.5 + 2 * c, base)
    else:
        nf = (sx[0] - 1 + sw_a, base - lift_a)
        ff = (sx[0] + 1 + sw_b, base - lift_b)
        nh = (hx[0] - 1 + sw_b, base - lift_b)
        fh = (hx[0] + 1 + sw_a, base - lift_a)

    # Far legs first (void, behind everything).
    fore_top = (sx[0] - 1, sx[1] + 7 - 2 * c)
    leg(cv, keep, [(fore_top[0] + 1, fore_top[1]), ((fore_top[0] + ff[0]) / 2 + 1.5 * c, base - 4 + 1 * c - 2 * a), ff], True)
    scroll_foot(cv, keep, ff[0], ff[1], 1, True)
    hip_far = (hx[0] + 1, hx[1] + 3)
    leg(cv, keep, [hip_far, (hip_far[0] + 1.5 - 2 * s, base - 6 - 2 * a), (fh[0] - 1, base - 3 - 2 * a), fh], True)
    scroll_foot(cv, keep, fh[0], fh[1], 1, True)

    # The poker tail.
    poker(cv, keep, hx[0] - 1, top(hx[0]) + 0.5, 180.0 - p.tail, 7.0, 1, not p.cold and p.fire > 0.3)

    # Waist and haunch.
    xb0, xb1 = round(hx[0] + 4), round(sx[0] + 1)
    for x in range(round(hx[0]) - 1, xb0 + 1):
        t = (x - hx[0]) / max(1.0, xb0 - hx[0])
        th = 4.0 - 1.5 * t
        for y in range(round(top(x)), round(top(x) + th)):
            cv.put(x, y, "night")
    haunch = m_ell(hx[0] + 0.5, hx[1] + 2.5, 2.6, 3.0)
    cv.shade(haunch, IRON, ks=1)        # the haunch over the hind leg
    form_light(cv, haunch, hx[0] + 0.5, hx[1] + 2.5, 2.6, 3.0, thr=0.10, keep=keep)   # D9: its moonlit round

    # The grate ribcage.
    depth = 9.0 + 1.0 * p.breath - 1.0 * l + 0.5 * s - 3.0 * lie
    cells, bars, frame = [], [], []
    for x in range(xb0, xb1 + 1):
        t = (x - xb0) / max(1, xb1 - xb0)
        y0 = round(top(x))
        y1 = round(top(x) + depth * _shape_bottom(t))
        k = (x - xb0)
        for y in range(y0, y1 + 1):
            lower = y > (y0 + y1) / 2
            is_bar = ((k - (1 if lower else 0)) % 3 == 0)
            if y <= y0 + 1 or y == y1 or x in (xb0, xb1) or is_bar:
                cv.put(x, y, "night" if y != y1 else "void")
                if is_bar and y > y0 + 1 and y < y1:
                    bars.append((x, y))
                else:
                    frame.append((x, y))
            else:
                cells.append((x, y))
    gc = ((xb0 + xb1) / 2 + 1, top((xb0 + xb1) / 2) + depth * 0.6)
    fill_grate(cv, keep, cells, p, gc, (xb1 - xb0) / 2)
    bar_glow(cv, keep, [b for b in bars if b[1] > gc[1] - 1], p)
    lit_bars(cv, keep, bars, p, lambda x: round(top(x)) + 1)   # D9: the ribs' tops catch the moon
    # Spine: the riveted billet bar along the top.
    for x in range(round(hx[0]) - 1, xb1 + 1):   # D9: its top face lit plum, the andiron's bar (the line back to neck)
        cv.put(x, round(top(x)), "night")
        cv.put(x, round(top(x)) - 1, "plum" if round(hx[0]) <= x <= xb1 - 1 else "dusk")
        keep.add((x, round(top(x)) - 1))
    for rx in (round(hx[0] + 3), xb0 + 4, xb1 - 2):
        cv.put(rx, round(top(rx)), "stone" if rx == xb0 + 4 else "mauve")
        keep.add((rx, round(top(rx))))
    kp = kput(cv, keep)   # D9: the bar's moonlit top where it rounds over the shoulder, and the haunch's sheen
    for k, col in ((-4, "plum"), (-3, "mauve"), (-2, "plum"), (-1, "plum")):
        if (xb1 + k) != xb1 - 2:
            kp(xb1 + k, round(top(xb1 + k)) - 1, col)
    kp(round(hx[0]) + 1, round(top(hx[0] + 1)) - 1, "plum")
    kp(round(hx[0] - 0.5), round(hx[1] + 1.0), "plum")
    if p.loose:   # a rib sprung from the cage, swinging
        bx = xb0 + 3
        y0 = round(top(bx)) + 2
        for k in range(5):
            cv.put(bx + round(p.loose * k * 0.6), y0 + k, "dusk")

    # Neck and head.
    hd = (sx[0] + 4 + p.head[0] + 2 * c + 2 * s + 2 * lie, sx[1] - 5 + p.head[1] + 3 * c - 1 * s + 4 * lie)
    neck = set()
    for (x, y) in m_line(sx[0] - 1, sx[1] + 1, hd[0] - 1, hd[1] + 1):
        neck |= m_ell(x + 0.5, y + 0.5, 1.7, 1.7)
    cv.fill(neck, "night")
    for (x, y) in neck:   # D9: the neck's top catches the moon (was the blue rim): the line runs on from the spine
        if (x, y - 1) not in neck and (x + 1, y) in neck:
            cv.put(x, y, "plum" if (x, y + 1) in neck else "dusk")
            keep.add((x, y))
        elif (x, y - 1) in neck and (x, y - 2) not in neck and (x + 1, y) in neck:
            cv.put(x, y, "dusk")
            keep.add((x, y))
    # The collar: the andiron's moulding ring, round the base of the neck.
    nx, ny = sx[0] - 1 + (hd[0] - sx[0]) * 0.35, sx[1] + 1 + (hd[1] - sx[1]) * 0.35
    for k, col in ((-2, "stone"), (-1, "mauve"), (0, "plum"), (1, "night")):   # D9: the ring catches the moon
        cv.put(nx + 1 + k * 0.4, ny + k, col)
        keep.add((round(nx + 1 + k * 0.4), round(ny + k)))
    _head_side(cv, keep, fx, hd, p)

    # Near legs over the body.
    leg(cv, keep, [fore_top, ((fore_top[0] + nf[0]) / 2 + 1.5 * c, base - 4 + 1 * c - 2 * a), nf], False)
    scroll_foot(cv, keep, nf[0] - 1, nf[1], 1, False)
    hip = (hx[0], hx[1] + 3)
    leg(cv, keep, [hip, (hip[0] + 1.5 - 2 * s, base - 6 - 2 * a), (nh[0] - 1, base - 3 - 2 * a), nh], False)
    scroll_foot(cv, keep, nh[0] - 1, nh[1], 1, False)

    # Fx: embers off the back (hot), steam out of the bars, ash falling through the grate.
    if p.sparks and not p.cold:
        sparks(fx, (xb0 + xb1) / 2, top((xb0 + xb1) / 2) - 2, p.sparks, p.seed)
    if p.steam > 0.0:
        steam(fx, (xb0 + xb1) / 2, top((xb0 + xb1) / 2) - 1, p.steam, p.seed, w=12.0)
    if p.ash >= 0.0:
        fx.put(xb0 + 4, top(xb0 + 4) + depth + 1 + p.ash * (base - top(xb0 + 4) - depth - 1), "mauve" if p.cold else "coral")
    return finish(cv, fx, keep, p)


def _head_side(cv: Canvas, keep: set, fx: Canvas, hd, p: Pose) -> None:
    hx, hy = hd
    j = round(2 * p.jaw)
    skull = m_ell(hx + 0.5, hy - 0.5, 2.8, 2.3)
    snout = m_poly([(hx + 1, hy - 2), (hx + 6, hy - 1), (hx + 6, hy + 1), (hx + 1, hy + 1)])
    face(cv, keep, skull | snout)
    jaw = {(x, round(hy + 1 + j)) for x in range(round(hx) + 1, round(hx) + 6)}
    if j > 0:
        for x in range(round(hx) + 2, round(hx) + 6):
            for y in range(round(hy) + 1, round(hy) + 1 + j):
                cv.put(x, y, ("gold" if p.jaw > 0.7 else "apricot") if not p.cold else "void")
                keep.add((x, y))
    for (x, y) in jaw:
        cv.put(x, y, "night")
    cv.put(hx + 6, hy - 1, "void")                       # the nose
    cv.put(hx + 3, hy - 2, "mauve")                      # moon on the muzzle ridge
    keep.add((round(hx + 3), round(hy - 2)))
    ember_eye(cv, keep, hx + 2, hy - 1, p)
    cv.put(hx + 2, hy - 2, "plum")                       # heavy brow
    ears = {"back": [(hx - 1, hy - 3), (hx - 2, hy - 3), (hx - 3, hy - 4), (hx - 2, hy - 4)],
            "up": [(hx - 1, hy - 3), (hx - 2, hy - 3), (hx - 1, hy - 4), (hx - 1, hy - 5)],
            "down": [(hx - 2, hy - 2), (hx - 3, hy - 2), (hx - 4, hy - 1)]}[p.ears]
    for i, (x, y) in enumerate(ears):
        cv.put(x, y, "plum" if i == 0 else "dusk")   # D9: the ear's root lit
        keep.add((round(x), round(y))) if i == 0 else None
    if p.smoke > 0.0:
        smoke_puff(fx, hx + 7, hy - 1, p.smoke, 1)
    if p.pant > 0.0 and not p.cold:
        fx.put(hx + 7, hy + 1 - p.pant, "apricot")


def _ribcage_top(cv: Canvas, keep: set, p: Pose, cx: int, cy: float, rx: float, ry: float, down: int) -> None:
    """The ribcage seen from above: the riveted spine down the middle, ribs leaving it and sweeping out and back
    (a fishbone), the fire between them. `down` = which way the ribs sweep on screen (+1 toward the rump below)."""
    barrel = m_ell(cx + 0.5, cy + 0.5, rx, ry)
    cv.fill(barrel, "night")
    cells, bars = [], []
    for (x, y) in barrel:
        dx = abs(x + 0.5 - (cx + 0.5))
        edge = (x - 1, y) not in barrel or (x + 1, y) not in barrel or (x, y - 1) not in barrel or (x, y + 1) not in barrel
        spine = dx < 1.0
        rib = (round(y - down * dx * 0.55 - cy) % 2 == 0)
        if spine or rib or edge:
            cv.put(x, y, "void" if (edge and (x > cx + 1 or y > cy + 1)) else "night")
            if rib and not edge and not spine:
                bars.append((x, y))
        else:
            cells.append((x, y))
    fill_grate(cv, keep, cells, p, (cx + 0.5, cy + 0.5 * down), rx * 0.8)
    bar_glow(cv, keep, [b for b in bars if abs(b[0] - cx) < rx * 0.6], p)
    form_light(cv, barrel, cx + 0.5, cy + 0.5, rx, ry, thr=0.42, keep=keep)   # D9: the cage's moonlit flank
    if p.cold or p.fire < 0.25:
        lit_bars(cv, keep, bars, p, cy - ry - 5, rows=0)
    ys = sorted({y for (_, y) in barrel})
    for y in ys[1:-1]:
        cv.put(cx, y, "night")
        cv.put(cx + 1, y, "void")
        keep.add((cx + 1, y))
    cv.put(cx, ys[1] + 1, "stone")
    cv.put(cx, ys[-1] - 2, "mauve")
    keep.update({(cx, ys[1] + 1), (cx, ys[-1] - 2)})
    if p.loose:
        for k in range(4):
            cv.put(cx - round(rx) + 1 - round(p.loose * k * 0.5), cy + k, "dusk")


def _keel(cv: Canvas, keep: set, p: Pose, cx: int, y0: float, y1: float, w0: float) -> None:
    """The deep chest seen end-on: the grate narrowing to a keel (a V), upright bars, the coals inside."""
    cells, bars = [], []
    y0, y1 = round(y0), round(y1)
    for y in range(y0, y1 + 1):
        t = (y - y0) / max(1, y1 - y0)
        hw = max(1.0, w0 * (1.0 - t) + 1.2 * t)
        x0, x1 = round(cx + 0.5 - hw), round(cx + 0.5 + hw)
        for x in range(x0, x1):
            edge = x in (x0, x1 - 1) or y == y1
            bar = (x - cx) % 2 == 0
            if edge or bar or y == y0:
                cv.put(x, y, "void" if (edge and x > cx) or y == y1 else "night")
                if bar and not edge and y > y0:
                    bars.append((x, y))
            else:
                cells.append((x, y))
    fill_grate(cv, keep, cells, p, (cx + 0.5, y1 - 2), w0)
    bar_glow(cv, keep, bars, p)


def _flank(cv: Canvas, keep: set, p: Pose, cx: int, cy: float, rx: float, ry: float) -> None:
    """The ribcage end-on, as wide flanks either side of whatever stands in front of it: curved rib bars and the
    fire between them (the head covers the middle)."""
    barrel = m_ell(cx + 0.5, cy + 0.5, rx, ry)
    cv.fill(barrel, "night")
    cells, bars = [], []
    for (x, y) in barrel:
        dx = x + 0.5 - (cx + 0.5)
        edge = (x - 1, y) not in barrel or (x + 1, y) not in barrel or (x, y - 1) not in barrel or (x, y + 1) not in barrel
        rib = round(abs(dx) * 0.7 + (y - cy) * 0.0) % 2 == 0
        if edge or rib or abs(dx) < 1.0:
            cv.put(x, y, "void" if (edge and (dx > 1 or y > cy + 1)) else "night")
            if rib and not edge:
                bars.append((x, y))
        else:
            cells.append((x, y))
    fill_grate(cv, keep, cells, p, (cx + 0.5, cy + 1.0), rx * 0.9)
    bar_glow(cv, keep, [b for b in bars if b[1] > cy], p)


def _long_back(cv: Canvas, keep: set, p: Pose, cx: int, cy: float, rx: float, ry: float, toward: int) -> None:
    """The dog seen from above along its length: a long narrow back with the riveted spine down the middle and the
    ribs sweeping off it toward the tail (`toward` -1 = up the screen, +1 = down), the coals between the ribs."""
    _ribcage_top(cv, keep, p, cx, cy, rx, ry, toward)


def front(p: Pose) -> Image.Image:
    """Facing the viewer, seen from above: the low back behind (the ribs sweeping toward the rump, the coals between
    them), the head held out in front and below it with pointed ears and the muzzle hanging free, the forelegs
    straight down under the jowls, the hind feet small and set back at the flanks, the poker slanting off one hip."""
    cv, fx, keep = Canvas(52, 44), Canvas(52, 44), set()
    cx = AX + round(p.shake)
    base = AY + p.bob + 2.0 * p.land
    c, l, a = p.crouch, p.land, p.air
    lie = p.extra.get("lie", 0.0)
    st = p.extra.get("step", 0.0)
    swa, swb = st * math.sin(p.gait), st * math.sin(p.gait + math.pi)
    hot = not p.cold and p.fire > 0.3
    rx = 7.2 + 0.5 * p.breath + 1.0 * l
    ry = 4.6 + 0.4 * p.breath - 0.5 * l
    cy = 27.5 - 1.0 * c + p.bob + 2.0 * l - 1.0 * a + 4.0 * lie   # the back; rump up in the crouch
    poker(cv, keep, cx + 3, cy - ry + 1, 50.0 + (p.tail - 35.0) * 0.6, 5.0, -1, hot)
    for sgn in (-1, 1):                                        # hind feet, set back at the flanks
        o = 1 if sgn > 0 else 0
        hy = cy + ry - 0.5 + (swa if sgn > 0 else swb) * 0.3 - 1.5 * a + 1.0 * lie
        leg(cv, keep, [(cx + sgn * 6 + o, cy), (cx + sgn * 7 + o, hy)], True, False)
        cv.put(cx + sgn * 8 + o, hy, "void")
    _ribcage_top(cv, keep, p, cx, cy, rx, ry, -1)
    hx = cx + 0.5 + p.head[0] * 0.5
    hy = cy + ry - 0.5 + p.head[1] * 0.8 + 3.0 * c + 1.0 * lie
    for sgn in (-1, 1):                                        # forelegs straight down under the jowls
        o = 1 if sgn > 0 else 0
        sw = (swa if sgn < 0 else swb)
        lift = 1 if (st and math.cos(p.gait + (0 if sgn < 0 else math.pi)) > 0.35) else 0
        px_ = cx + sgn * (3 + 1.5 * l + 1.5 * c) + o
        py_ = base - lift - 2 * a + sw * 0.3
        if lie:
            leg(cv, keep, [(px_, base - 2), (px_, py_)], False)
        else:
            leg(cv, keep, [(cx + sgn * 3 + o, cy + ry - 2), (cx + sgn * 3 + o, hy + 2), (px_, py_)], False)
        scroll_foot(cv, keep, px_ - o, py_, sgn, False)
    # The grate's front under the chest, glowing between the forelegs.
    gy0, gy1 = round(hy + 2), round(min(base - 1, hy + 6 + 0.5 * p.breath - 1.0 * c))
    cells, bars = [], []
    for y in range(gy0, gy1 + 1):
        for x in range(cx - 1, cx + 3):
            edge = x in (cx - 1, cx + 2) or y == gy1
            if edge or (x - cx) % 2 == 1 and y % 2 == 0:
                cv.put(x, y, "void" if (x == cx + 2 or y == gy1) else "night")
            else:
                cells.append((x, y))
    fill_grate(cv, keep, cells, p, (cx + 0.5, gy1 - 1), 2.0)
    j = round(2 * p.jaw)
    ears = {"back": [(-3, -2), (-4, -2), (-5, -1), (-4, -1)], "up": [(-3, -2), (-4, -3), (-4, -4), (-3, -3)],
            "down": [(-4, -1), (-5, 0), (-5, 1), (-4, 0)]}[p.ears]
    for (ex, ey) in ears:
        cv.put(round(hx - 0.5) + ex, round(hy) + ey, "dusk")
        cv.put(round(hx - 0.5) - ex + 1, round(hy) + ey, "night")
    head = m_ell(hx, hy, 3.3, 2.5)
    muz = m_ell(hx, hy + 2.8, 2.0, 1.8 + 0.4 * p.jaw)
    face(cv, keep, head | muz)
    cut_round(cv, keep, head | muz)
    if j > 0:
        for x in range(round(hx) - 2, round(hx) + 1):
            for y in range(round(hy + 3.5), round(hy + 3.5) + j):
                cv.put(x, y, ("gold" if p.jaw > 0.7 else "apricot") if not p.cold else "void")
                keep.add((x, y))
    cv.put(round(hx) - 1, round(hy + 3), "void")       # nose
    cv.put(round(hx), round(hy + 3), "void")
    for ex in (-2, 1):
        ember_eye(cv, keep, round(hx) + ex, round(hy), p)
        cv.put(round(hx) + ex, round(hy) - 1, "plum")   # heavy brow over each eye hole (D9: its ridge lit, was night)
        keep.add((round(hx) + ex, round(hy) - 1))
    cv.put(round(hx) - 1, round(hy) + 2, "mauve")       # D9: the moon on the muzzle's bridge
    keep.add((round(hx) - 1, round(hy) + 2))
    for k in (-3, 3):                                  # the collar ring at the neck's sides
        kx = round(hx) + k - (1 if k > 0 else 0)
        cv.put(kx, round(hy + 1), "stone" if k < 0 else "plum")
        keep.add((kx, round(hy + 1)))
    if p.smoke > 0.0:
        smoke_puff(fx, hx - 2, hy + 4, p.smoke, -1)
        smoke_puff(fx, hx + 1, hy + 4, p.smoke, 1)
    if p.pant > 0.0 and not p.cold:
        fx.put(hx, hy + 6 - p.pant, "apricot")
    if p.sparks and not p.cold:
        sparks(fx, cx, cy - ry, p.sparks, p.seed)
    if p.steam > 0.0:
        steam(fx, cx, cy - 2, p.steam, p.seed, w=14.0)
    if p.ash >= 0.0:
        fx.put(cx, gy1 + 1 + p.ash * max(0.0, base - gy1 - 1), "mauve" if p.cold else "coral")
    return finish(cv, fx, keep, p)


def back(p: Pose) -> Image.Image:
    """Walking away, seen from above: the haunches nearest with the poker hanging off the rump to one side, the long
    back running away up the screen (ribs sweeping back toward the tail, coals between them), the forefeet beside the
    shoulders far up, and the head beyond with its pointed ears."""
    cv, fx, keep = Canvas(52, 44), Canvas(52, 44), set()
    cx = AX + round(p.shake)
    base = AY + p.bob + 2.0 * p.land
    c, l, a = p.crouch, p.land, p.air
    lie = p.extra.get("lie", 0.0)
    st = p.extra.get("step", 0.0)
    swa, swb = st * math.sin(p.gait), st * math.sin(p.gait + math.pi)
    hot = not p.cold and p.fire > 0.3
    rx = 6.2 + 0.5 * p.breath + 1.0 * l
    ry = 4.8 - 0.5 * l - 0.5 * c
    cy = 27.0 + 1.0 * c + p.bob + 2.0 * l - 1.0 * a + 4.0 * lie   # shoulders at the top, rump below
    hx, hy = cx + 0.5 + p.head[0] * 0.5, cy - ry - 0.5 + 3.0 * c + p.head[1] * 0.5 + 1.0 * lie
    for (ex, ey) in {"back": [(-3, -1), (-4, -1), (-4, 0)], "up": [(-2, -2), (-3, -2), (-3, -3)],
                     "down": [(-3, 0), (-4, 0), (-4, 1)]}[p.ears]:
        cv.put(round(hx - 0.5) + ex, round(hy) + ey, "dusk")
        cv.put(round(hx - 0.5) - ex + 1, round(hy) + ey, "night")
    face(cv, keep, m_ell(hx, hy, 2.9, 2.2))
    for sgn in (-1, 1):                                        # forefeet, far up beside the shoulders
        o = 1 if sgn > 0 else 0
        fy = cy - 1 + (swb if sgn < 0 else swa) * 0.3 - 1.5 * a + 3.0 * lie
        if lie:
            continue
        leg(cv, keep, [(cx + sgn * 4 + o, cy - ry + 3), (cx + sgn * 6 + o, fy)], True, False)
        cv.put(cx + sgn * 7 + o, fy, "void")
        cv.put(cx + sgn * 6 + o, fy + 1, "void")
    _long_back(cv, keep, p, cx, cy, rx, ry, 1)
    for k in (-1, 0, 1):                               # the collar ring at the nape
        cv.put(round(hx) + k, round(cy - ry + 0.5), ("mauve" if k < 0 else "plum") if k else "stone")
        keep.add((round(hx) + k, round(cy - ry + 0.5)))
    for sgn in (-1, 1):                                        # haunches, hocks, scroll feet
        o = 1 if sgn > 0 else 0
        sw = (swa if sgn < 0 else swb)
        lift = 1 if (st and math.cos(p.gait + (0 if sgn < 0 else math.pi)) > 0.35) else 0
        px_ = cx + sgn * (4 + 1.0 * l) + o
        py_ = base - lift - 2 * a - sw * 0.3
        hk = (cx + sgn * (5 + 1.0 * c + 2.0 * lie) + o, base - 3 - 1 * c - 2 * a + 2.0 * lie)
        if lie:
            px_ = cx + sgn * 7 + o
        leg(cv, keep, [(cx + sgn * 3 + o, cy + ry - 1 - 2 * lie), hk, (px_, py_)], False)
        scroll_foot(cv, keep, px_ - o, py_, sgn, False)
    haunch = m_ell(cx - 2.0, cy + ry - 1.0, 2.6, 2.6) | m_ell(cx + 3.0, cy + ry - 1.0, 2.6, 2.6)
    cv.shade(haunch, IRON, ks=1)
    kp = kput(cv, keep)   # D9: each haunch's moonlit shoulder
    kp(round(cx - 3.0), round(cy + ry - 2.5), "plum")
    kp(round(cx + 2.0), round(cy + ry - 2.5), "plum")
    kp(round(cx - 2.0), round(cy + ry - 2.5), "dusk")
    for y in range(round(cy + ry - 2), round(cy + ry + 2)):    # the cleft between them
        cv.put(cx + 0.5, y, "void")
    poker(cv, keep, cx + 1, cy + ry - 2, -35.0 - (p.tail - 35.0) * 0.4, 6.0, 1, hot)
    if p.sparks and not p.cold:
        sparks(fx, cx, cy - ry, p.sparks, p.seed)
    if p.steam > 0.0:
        steam(fx, cx, cy - 2, p.steam, p.seed, w=14.0)
    if p.ash >= 0.0:
        fx.put(cx - 2, cy + ry + 2 + p.ash * 3, "mauve" if p.cold else "coral")
    if p.smoke > 0.0:
        smoke_puff(fx, hx - 3, hy - 1, p.smoke, -1)
    return finish(cv, fx, keep, p)


def draw(p: Pose) -> Image.Image:
    return {"side": side, "front": front, "back": back}[p.d](p)
