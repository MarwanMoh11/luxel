#!/usr/bin/env python3
"""The Collector (kind `snatcher`): the front and back views, and a frame from a pose (rim, outline, effects).

See snatcher_parts.py for who it is and the values. Front = facing down the screen (toward us), back = facing up.
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from warden_parts import Canvas, m_ell, m_poly, outline, rim  # noqa: E402
from collector_light import catch, moon_plane  # noqa: E402
from snatcher_parts import (AX, AY, BODY, D9_LOOK, FH, FW, MASK, PIED, SHEEN, Pose, _ragged, fingers, glass_beads,  # noqa: E402
                            leg, leg_shade, polar, side)


def _legs_front(lg: Canvas, p: Pose, cx: float, by: float, g: float, keep: set, back: bool) -> None:
    ft = p.feet
    for s in (-1, 1):
        hx, hy = cx + s * 1.5, by + 4.0
        if ft in ("stand", "lift", "pin"):
            if ft == "lift" and s == 1 and p.count >= 0 and not back:   # the hand lifted to the glass at its throat
                kx, ky = cx + 3.0, by + 2.0
                leg(lg, hx, hy, kx, ky)
                fingers(lg, keep, kx, ky, ((-2, -2), (-3, -1), (-1, -3)))
                continue
            if ft == "lift" and s == 1:                          # one hand raised, the fingers flexing
                kx, ky = cx + 3.0, by + 5.5
                leg(lg, hx, hy, kx, ky)
                fingers(lg, keep, kx, ky, ((2, -2), (3, 0), (1, 2)))
                continue
            if ft == "pin" and s == 1 and not back:              # its prize held down in front of it
                kx, ky = cx + 1.0, g + 2.0
                leg(lg, hx, hy, kx, ky - 1)
                fingers(lg, keep, kx, ky - 1, ((-2, 2), (0, 3), (2, 2)))
                continue
            fx0 = cx + s * 2.0
            leg(lg, hx, hy, fx0, g - 1)
            if back:
                lg.put(fx0, g, "dusk")
                continue
            fingers(lg, keep, fx0, g, ((s * 2, 1), (0, 2), (-s * 1, 1)) if s > 0 else ((s * 2, 1), (0, 2)))
            continue
        if ft in ("reach", "grab", "splay"):
            sp = p.finger
            kx, ky = cx + s * (2.0 + 1.5 * sp), by + (8.0 if ft == "grab" else 6.0)
            leg(lg, hx, hy, kx, ky)
            fingers(lg, keep, kx, ky, ((s * (2 + sp * 1.5), 2), (0, 3 + sp), (-s * 1, 2.5)))
            continue
        if ft == "clutch":
            kx, ky = cx + s * 1.0, by + 6.5 + p.extra.get("reach", 0.0)
            leg(lg, hx, hy, kx, ky)
            fingers(lg, keep, kx, ky, ((s * 1, 1), (0, 2)))
            continue
        leg(lg, hx, hy, hx + s * 0.5, hy + 2.0, "night")         # tucked in flight


def _wing_front(cv: Canvas, s: int, shx: float, shy: float, wa: float, L: float, back: bool) -> None:
    """One wing spread to the side (s = -1 left, 1 right), wa degrees above level; seen from in front the inside
    shows a little lighter, from behind the back is the darkest thing on it."""
    tip = (shx + s * L * math.cos(math.radians(wa)), shy - L * math.sin(math.radians(wa)))
    w = 4.2
    mid = ((shx + tip[0]) * 0.5, (shy + tip[1]) * 0.5)
    down = 1 if wa < 50 else -1
    pts = [(shx, shy - 1.5), (mid[0], mid[1] - 1.2), tip, (tip[0] - s * 1.5, tip[1] + 1.5 * down),
           (mid[0] - s * 0.5, mid[1] + w * down * 0.8), (shx - s * 0.5, shy + 3.0)]
    m = m_poly(pts)
    cv.shade(m, SHEEN, ks=1)
    _ragged(cv, {q for q in m if abs(q[0] - shx) > L * 0.45}, 2, "bottom" if wa < 50 else "left")
    # the white of the primaries, plum here: a band across the outer wing (a magpie's flash)
    band = m_poly([(mid[0] + s * 1.5, mid[1] - 2), (mid[0] + s * 4.5, mid[1] - 3 if wa > 0 else mid[1] - 1.5),
                   (mid[0] + s * 4.5, mid[1] + 1.5), (mid[0] + s * 1.5, mid[1] + 2)]) & m
    for q in band:
        cv.put(q[0], q[1], "dusk" if back else ("plum" if (q[0] + q[1]) % 3 else "dusk"))
    # D9: the wrist (the wing's bend on its leading edge) catches the moon, mauve in front, plum from behind
    lead = sorted((q for q in m if q in cv.px and (q[0], q[1] - 1) not in m and abs(q[0] - shx) <= L * 0.55 and abs(q[0] - shx) >= 2),
                  key=lambda q: -abs(q[0] - shx))
    if lead:
        cv.put(lead[0][0], lead[0][1], "plum" if back else "mauve")
        if len(lead) > 2:
            cv.put(lead[2][0], lead[2][1], "dusk" if back else "plum")


def front_back(cv: Canvas, fx: Canvas, p: Pose, keep: set) -> None:
    back = p.d == "back"
    g = AY + p.bob
    cx = AX
    by = g - 8.5 + 2.0 * p.crouch - p.alt
    lean = 0.0
    if p.wing == "spread":
        for s in (-1, 1):
            _wing_front(cv, s, cx + s * 2.5, by - 2.5, p.wa, 11.5, back)
    # the two tails of the coat: from behind they run down past the feet (from in front they are hidden by it)
    if back:  # the long graduated tail, a wedge down the middle past the feet, forked and frayed at the end
        ty = by + 3.5 + (1.5 if p.alt > 0 else 0.0)
        ln = 11.0 - p.tail * 0.3
        f = p.fan * 2.5
        m = m_poly([(cx - 1.4, ty - 2), (cx + 1.6, ty - 2), (cx + 2.4 + f, ty + ln - 3), (cx + 1.2 + f, ty + ln),
                    (cx - 1.0 - f, ty + ln), (cx - 2.2 - f, ty + ln - 3)])
        cv.shade(m, SHEEN, ks=1)
        for y in range(round(ty), round(ty + ln - 2)):                    # D9: the shaft down its middle, plum
            cv.put(cx, y, ("mauve" if y == round(ty) + 2 else "plum")) if y % 2 == 0 else None
        cv.put(cx, ty + ln, None)                                         # the fork
        cv.put(cx + 2 + round(f), ty + ln - 1, None)
    else:     # from in front the long tail shows past one leg, angled out behind it
        tm = m_poly([(cx - 1.0, by + 3.5), (cx + 1.0, by + 3.5), (cx - 4.5, by + 12.0), (cx - 6.0, by + 11.5)])
        cv.shade(tm, ("void", "night", "dusk"), ks=1)
        cv.put(cx - 6, by + 11.5, None)
    lg = cv.lg
    _legs_front(lg, p, cx, by, g, keep, back)
    body = m_ell(cx, by - 1.2, 4.6 + 0.8 * p.ruff, 4.4 + 0.6 * p.ruff) | m_ell(cx, by + 2.4, 3.0 + 0.5 * p.ruff, 3.4)
    cv.shade(body, BODY, ks=1)
    if not back:
        bel = m_ell(cx + 0.3, by + 3.0, 3.0, 2.6) & body          # the pied belly below a black bib
        cv.shade(bel, PIED, ks=1)
        for (x, y) in bel:
            if (x, y - 1) not in bel and (x - 1, y) in bel and (x + y) % 2 == 0:
                cv.put(x, y, "plum")
        top = min(bel, key=lambda q: (q[1], q[0])) if bel else None   # D9: the pied breast catches the moon
        if top is not None:
            catch(cv, keep, [top, (top[0] - 1, top[1] + 1)], "mauve")
    # the folded wings at the flanks (from behind they cover the back, meeting in a seam)
    if p.wing in ("fold", "droop", "swept"):
        dr = 2.5 if p.wing == "droop" else 0.0
        for s in (-1, 1):
            if back:
                m = m_poly([(cx + s * 0.2, by - 4), (cx + s * 4.6, by - 3), (cx + s * (5.0 + dr), by + 4 + dr),
                            (cx + s * 1.5, by + 6.0 + dr)])
            else:
                m = m_poly([(cx + s * 3.0, by - 4.5), (cx + s * 5.4, by - 3.5), (cx + s * (4.6 + dr * 1.6), by + 4 + dr * 1.4),
                            (cx + s * (2.4 + dr * 0.8), by + 6 + dr)])
            cv.shade(m, SHEEN, ks=1)
            if not back and p.wing == "fold":   # the primaries' tips flare off the torso, below the belly
                cv.put(cx + s * 4, by + 6, "night")
                cv.put(cx + s * 4, by + 7, "dusk")
            _ragged(cv, {q for q in m if q[1] > by + 2}, 2, "bottom")
            # the shoulder patch, plum: from behind a V like a waistcoat
            if back:   # a magpie's white shoulders: a V down the back, plum here
                sp = m_poly([(cx + s * 4.8, by - 3.8), (cx + s * 4.8, by - 2.0), (cx + s * 1.4, by + 1.2), (cx + s * 0.8, by - 0.6)]) & m
            else:
                sp = m_poly([(cx + s * 3.4, by - 3.5), (cx + s * 4.6, by - 2.8), (cx + s * 4.6, by - 1.2), (cx + s * 3.6, by - 1.6)]) & m
            for q in sp:
                cv.put(q[0], q[1], "plum" if (q[1] <= by - 3 or (q[0] + q[1]) % 2) else "dusk")
            if sp:   # D9: the shoulder's top row catches the moon ("baked": the lit side's, every other feather), corner stone
                tops = [q for q in sp if (q[0], q[1] - 1) not in sp]
                lit = tops if D9_LOOK == "plane" else ([q for q in tops if (q[0] + q[1]) % 2 == 0] if s < 0 else [])
                catch(cv, keep, lit, "mauve")
                if s < 0 and tops:
                    catch(cv, keep, [min(tops, key=lambda q: q[0])], "stone")
            if not back and p.wing == "fold":   # D9: the fold where the wing tucks under the breast, a plum crease
                for k in range(3):
                    catch(cv, keep, [(cx + s * (3.6 - 0.3 * k), by + 0.5 + 1.5 * k)], "plum")
        if back:
            for y in range(round(by - 3), round(by + 5)):
                cv.put(cx, y, "void")
            for k in range(3):  # the primaries' tips crossed over the root of the tail
                cv.put(cx - 1 + k, by + 5 + k, "night")
                cv.put(cx + 1 - k, by + 5 + k, "dusk")
    _head_fb(cv, fx, p, cx, by, keep, back)


def _head_fb(cv: Canvas, fx: Canvas, p: Pose, cx: float, by: float, keep: set, back: bool) -> None:
    hx = round(cx + p.head[0] + (p.cock * 0.6))
    turn = 0 if back else 1                                             # the face turned a touch: the hook shows
    hy = round(by - 6.0 + p.head[1] + 2.5 * p.dip)
    skull = m_ell(hx, hy, 3.2 + 0.3 * p.ruff, 2.9 + 0.3 * p.ruff)
    cv.shade(skull, BODY, ks=1)
    cv.head = set(skull)                                                # D9: moon_edge lifts the head's edge a step
    # the collar ruff: raised feathers at both sides of the nape
    rr = round(p.ruff * 1.5)
    for s in (-1, 1):
        cv.put(hx + s * (3 + rr), hy - 1, "night")
        cv.put(hx + s * (3 + rr), hy + 1, "night")
        cv.put(hx + s * (4 + rr), hy, "night") if p.ruff > 0.4 else None
    if back:
        # the thread round the nape and the knot; one bead hangs down the back
        for x in range(hx - 2, hx + 3):
            cv.put(x, hy + 2, "mauve" if x != hx else "plum")
        cv.put(hx, hy + 3, "night")
        glass_beads(cv, [(hx, hy + 4)], p, keep)
        catch(cv, keep, [(hx - 1, hy - 2), (hx, hy - 2), (hx - 1, hy - 1)], ("mauve", "plum", "plum"))   # the crown's sheen (D9)
        bt = 1 if p.cock >= 0 else -1                                    # the bill's tip shows past one cheek
        for k in range(3):
            cv.put(hx + bt * (3 + k), hy + 1 + (1 if k == 2 else 0), ("plum", "mauve", "stone")[k])
        return
    t = p.cock
    # the mask: a carved plate between the eyes that runs down into the long hooked bill, coming at us
    lb = 4.0 + 1.0 * p.dip
    bx_ = hx + turn
    # no plate round the eyes (that read as an owl's face disc): the head stays dark, the bill alone is the mask,
    # a long carved wedge jutting down from between the eyes
    bill = m_poly([(bx_ - 1.0, hy - 1.2), (bx_ + 1.2, hy - 1.2 + t * 0.4), (bx_ + 1.0, hy + lb - 0.5),
                   (bx_, hy + lb + 1.0), (bx_ - 1.0, hy + lb - 0.5)])
    cv.shade(bill, MASK, ks=1)
    tip = (bx_ - 1, round(hy + lb + 0.6))
    cv.put(tip[0], tip[1], "stone")                                   # the hook, curled to one side
    keep.add(tip)
    if p.beak > 0.3:                                                  # agape: the dark of the mouth either side
        cv.put(hx - 2, hy + 2, "void")
        cv.put(hx + 2, hy + 2, "void")
        if p.beak > 0.7:
            cv.put(hx + 1, hy + 3, "void")
    # D9: the light moved inward: a plum sheen on the crown, the bill's carved ridge down its lit side
    catch(cv, keep, [(hx - 2, hy - 2), (hx - 1, hy - 2)], "plum")
    catch(cv, keep, [(bx_ - 1, hy - 1), (bx_ - 1, hy), (bx_ - 1, hy + 1)], ("stone", "mauve", "plum"))
    for s in (-1, 1):  # the eyes: dark holes, a cold glint
        ex, ey = hx + s * 3, hy - 1 + (round(t * 0.5) if s > 0 else 0)
        if p.eye == "shut":
            cv.put(ex, ey, "dusk")
            cv.put(ex + s, ey, "dusk")
            continue
        cv.put(ex, ey, "void")
        cv.put(ex, ey + 1, "void" if p.eye != "narrow" else "plum")
        if p.eye == "roll":
            cv.put(ex, ey + 1, "ice" if s < 0 else "void")
            cv.put(ex, ey, "void")
            continue
        g = (ex, ey)
        cv.put(g[0], g[1], "ice")
        keep.add(g)
        catch(cv, keep, [(ex - s, ey - 1)], "mauve" if s < 0 else "plum")   # D9: a carved brow over each eye
        if p.eye == "wide":
            cv.put(ex, ey + 1, "sky")
    # the glass on its thread across the chest, sagging in the middle, under the hook
    yb = hy + 3 + round(p.dip)
    cv.put(hx - 3, yb - 1, "mauve")
    cv.put(hx + 3, yb - 1, "mauve")
    beads = [(hx - 3, yb), (hx - 2, yb + 1), (hx + 2, yb + 1), (hx + 3, yb)]
    glass_beads(cv, beads, p, keep, prism=(hx - 1 + (1 if p.dip > 0.5 else 0), yb + 2 + round(p.dip)))
    if p.gulp > 0:
        gy = round(hy + 3 + p.gulp * 3)
        cv.put(hx, gy, "gold")
        keep.add((hx, gy))


# ------------------------------------------------------------------------------------------------------- a frame
def draw(p: Pose) -> Image.Image:
    cv = Canvas(FW, FH)
    fx = Canvas(FW, FH)
    lg = Canvas(FW, FH)
    cv.lg = lg
    keep: set = set()
    if p.d == "side":
        side(cv, fx, lg, p, keep)
    else:
        front_back(cv, fx, p, keep)
    leg_shade(lg)
    # D9: the light moved inward as catch() clusters (crown, brows, bill ridge, shoulder, fold, wrist, tail shaft, breast).
    # The edge: see D9_LOOK in snatcher_parts (blind reads split: Codex offline chose "plane" 8/8; Gemini in-game chose
    # the old baked edge at night every time, D7's faint code rim reading as "an outline" without it). Also tried:
    # the dark-ramp plane only, the cool sheen one pixel in (D9_COLLECTORS.md).
    if D9_LOOK == "plane":   # shipped: no baked blue rim, the lit plane one pixel in (dark ramp: night->dusk->plum->mauve)
        out = outline(moon_plane(cv, keep, getattr(cv, "head", set())))
    else:
        out = outline(rim(cv, keep))
    _effects(fx, p)
    img = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    over = p.feet in ("splay", "reach", "lift", "clutch") and p.d != "back"   # the reaching hand comes in front of it
    if not over:
        img.alpha_composite(lg.image())
    img.alpha_composite(out.image())
    if over:
        img.alpha_composite(lg.image())
    img.alpha_composite(fx.image())
    return img


def _effects(fx: Canvas, p: Pose) -> None:
    by = AY + p.bob - 9.5 - p.alt
    for (dx, dy, c) in p.loose:   # loose feathers knocked out of it
        x, y = AX + dx, by + dy
        fx.put(x, y, c)
        fx.put(x + 1, y + (1 if dx > 0 else -1) * 0, "void" if c != "void" else "night")
    if p.streak > 0 and p.d == "side":
        for k, (yy, ln) in enumerate(((-3, 6), (1, 9), (4, 5))):
            x1 = AX - 10 - k * 2
            for x in range(round(x1 - ln * p.streak), round(x1)):
                fx.put(x, by + yy, "deep" if (x + k) % 3 else "blue")

