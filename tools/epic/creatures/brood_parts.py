#!/usr/bin/env python3
"""The Curfew Keeper's shadow brood (FINALE, session FISTS, 2026-12-17): drawing for brood_wisp, brood_husk and
brood_maw. brood.py lays out the sheets. Values follow the Keeper (DEMO_STANDARDS section 6, BRIEF_D4E): bodies in
the dark end of the palette (void, night, dusk, plum), detail in one step lighter, cold pin eyes (ice), and ONE warm
thing each, the light it stole: the wisp's spark in its belly, the husk's flame burning inside its bell, the maw's
belly jar of lights. Bell metal (the Keeper's own) is mauve and stone at most. A muted cool lit edge (D9 STEP_COOL),
no baked shadow, no blue rim. Each has its own silhouette idea, prop and tic:
  wisp  a drop of tar wearing a candle-snuffer cone for a hat; sniffs for light
  husk  a hunched tar thing carrying a cracked handbell mouth-forward as its shield, its tongue the clapper
  maw   a glutton whose swollen belly is a jar of stolen lights; a jaw of bell-bronze teeth
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass, field, replace
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from warden_parts import Canvas, m_ell, m_line, m_poly  # noqa: E402
from d9_inward import STEP_COOL, inward_rim, outline  # noqa: E402

TAR = ("void", "night", "dusk")
TAR_LIT = ("night", "dusk", "plum")
BRONZE = ("dusk", "plum", "mauve")


@dataclass
class P:
    """One pose. Fields a creature doesn't use are ignored."""
    bob: float = 0.0          # px up (+) the whole body
    sq: float = 0.0           # squash (+ wider and lower, - taller and thinner)
    lean: float = 0.0         # px the top leans forward (side) / down (front)
    eye: str = "open"         # open | wide | shut | hot | dazed | none
    glow: float = 1.0         # the stolen light: 0 dim .. 1 lit .. 2 flared
    hat: float = 0.0          # wisp: the cone lifted (+) or snapped down (-)
    hat_tilt: float = 0.0     # wisp: the cone knocked askew (deg)
    bell: float = 0.0         # husk: 0 held in front .. 1 raised overhead .. -1 planted in the floor
    bell_off: float = 0.0     # husk: 0 held .. 1 knocked aside (guard broken)
    tongue: float = 0.0       # husk: the tongue swing (-1..1)
    jaw: float = 0.0          # maw: 0 shut .. 1 wide
    rear: float = 0.0         # maw: up on its haunches
    splat: float = 0.0        # 0 .. 1 flattened into a puddle
    reach: float = 0.0        # px thrown forward (lunges)
    shake: float = 0.0
    melt: float = 0.0         # death: 0 .. 1
    extra: dict = field(default_factory=dict)


def w_(p: P, **kw) -> P:
    return replace(p, **kw)


def finish(cv: Canvas, keep: set, melt: float) -> Image.Image:
    """The silhouette's outline and quiet cool lit edge (glints and lights kept as drawn)."""
    cv = inward_rim(cv, keep=keep, step=STEP_COOL)
    cv = outline(cv)
    im = cv.image()
    # The body breaks into ordered flecks as the stolen light escapes.
    if melt > 0.35:
        bayer = ((0, 8, 2, 10), (12, 4, 14, 6), (3, 11, 1, 9), (15, 7, 13, 5))
        threshold = round((melt - 0.35) * 22)
        for y in range(im.height):
            for x in range(im.width):
                if (x, y) not in keep and bayer[y % 4][x % 4] < threshold:
                    im.putpixel((x, y), (0, 0, 0, 0))
    return im


def _eye(cv: Canvas, keep: set, x: float, y: float, state: str, big: bool = False) -> None:
    x, y = round(x), round(y)
    if state == "none":
        return
    cv.put(x, y, "void")
    cv.put(x + 1, y, "void")
    if state == "shut":
        cv.put(x, y, "dusk")
        cv.put(x + 1, y, "dusk")
        return
    if state == "dazed":
        cv.put(x, y, "mauve")
        keep.add((x, y))
        return
    col = "cream" if state in ("wide", "hot") else "ice"
    cv.put(x, y, col)
    keep.add((x, y))
    if big or state == "wide":
        cv.put(x, y - 1, "void")
        cv.put(x + 1, y - 1, "void")
    if state == "hot":
        cv.put(x + 1, y, "rose")
        keep.add((x + 1, y))


def _light(cv: Canvas, keep: set, x: float, y: float, g: float, size: int = 2) -> None:
    """A stolen light: coral at an ember, apricot lit, gold/cream flared."""
    x, y = round(x), round(y)
    if g <= 0.05:
        cv.put(x, y, "wine")
        return
    cols = ["coral"] if g < 0.6 else (["apricot", "gold"] if g < 1.4 else ["gold", "cream"])
    for i in range(size):
        for j in range(size):
            c = cols[min(len(cols) - 1, (i + j) % len(cols))]
            if size >= 2 and i == 0 and j == 0 and len(cols) > 1:
                c = cols[-1]
            cv.put(x + i, y + j, c)
            keep.add((x + i, y + j))


# ================================================================================================== brood_wisp
WISP_W, WISP_H = 30, 38
WISP_AX, WISP_AY = 15, 29


def wisp(view: str, p: P) -> Image.Image:
    cv = Canvas(WISP_W, WISP_H)
    keep: set = set()
    fwd = 1 if view == "side" else 0
    sh = round(p.shake)
    base = WISP_AY - 1
    rx = 5.4 * (1.0 + p.sq * 0.25 + p.splat * 0.7) * (1.0 - p.melt * 0.2)
    ry = 5.0 * (1.0 - p.sq * 0.22 - p.splat * 0.6) * (1.0 - p.melt * 0.5)
    cx = WISP_AX + sh + fwd * p.reach * 0.5
    cy = base - ry + 0.5 - p.bob
    body = m_ell(cx, cy, rx, ry)
    if view == "side":  # a drop leaning into its way: a point at the back-top
        body |= m_poly([(cx - rx + 1, cy - 1), (cx - rx - 1 - p.lean, cy - ry - 1), (cx, cy - ry + 1)])
    # two tar nubs for feet, and a drip
    if p.splat < 0.5:
        for fx in ((-2, 2) if view != "side" else (-2, 1)):
            foot_y = round(base - max(0, p.bob - 1))
            body |= {(round(cx + fx), foot_y), (round(cx + fx), foot_y - 1)}
    cv.shade(body, TAR, ks=2)
    # tar sheen: one dusk/plum streak on the lit upper left
    for (x, y) in body:
        if (x - 1, y) not in body and (x, y - 1) in body and y < cy:
            cv.put(x + 1, y, "plum")
    # the stolen spark in its belly, seen through the tar
    if view != "back":
        _light(cv, keep, cx - 1 + fwd, cy + 1, p.glow, 2 if p.glow >= 0.6 else 1)
    # the snuffer cone hat: a dull bronze cone, its brim over the eye
    if p.melt < 0.85:
        hx = cx + fwd * 1.0 + p.extra.get("hat_dx", 0.0)
        brim_y = cy - ry + 1.5 - p.hat - (p.splat * -2.0)
        tilt = math.radians(p.hat_tilt + (-14.0 * fwd if p.reach > 0 else 0.0))
        apex = (hx - 3 * fwd + math.sin(tilt) * 5.5, brim_y - 5.5 * math.cos(tilt) - max(0.0, p.hat) * 0.3)
        cone = m_poly([(hx - 3.5, brim_y), (hx + 3.5, brim_y), apex])
        cv.shade(cone, BRONZE, ks=1)
        for x in range(round(hx - 4), round(hx + 5)):  # the brim, a lip of stone on its lit side
            cv.put(x, round(brim_y) + 1, "plum" if x > hx else "mauve")
        cv.put(round(apex[0]), round(apex[1]) - 1, "dusk")  # the cone's knob
        # the eye under the brim
        if view != "back":
            ey = round(brim_y) + 3 + (0 if p.hat >= 0 else 1)
            ex = cx + (2.0 if view == "side" else -0.5)
            if p.hat < -0.5:
                cv.put(round(ex), ey - 1, "night")  # snapped down: only a glint under the brim
                _eye(cv, keep, ex, ey, "hot" if p.eye == "hot" else p.eye)
            else:
                _eye(cv, keep, ex, ey, p.eye, big=True)
            if p.eye not in ("none", "shut") and p.splat < 0.5:  # a little crooked mouth of a seam below it
                cv.put(round(ex) - 1, ey + 3, "void")
                cv.put(round(ex), ey + 3, "night")
    if p.melt > 0:
        # bursting: tar droplets thrown out
        for k in range(6):
            a = k * math.tau / 6 + 0.3
            d = 3 + p.melt * 7
            cv.put(round(cx + math.cos(a) * d), round(cy + math.sin(a) * d * 0.6), "night" if k % 2 else "dusk")
        if p.melt > 0.3:
            _light(cv, keep, cx, cy - 4 - p.melt * 9, 1.8 if p.melt < 0.7 else 0.5, 1)
    return finish(cv, keep, p.melt)


# ================================================================================================== brood_husk
HUSK_W, HUSK_H = 46, 48
HUSK_AX, HUSK_AY = 23, 40


def _bell_side(cv: Canvas, keep: set, x0: float, y0: float, ang: float, size: float, p: P, crack: bool = True) -> None:
    """A handbell seen side-on, its crown at (x0, y0), its mouth `size` px away along `ang` (radians)."""
    d = (math.cos(ang), math.sin(ang))
    n = (-d[1], d[0])
    crown = (x0, y0)
    mouth = (x0 + d[0] * size, y0 + d[1] * size)
    hw0, hw1 = 2.0, size * 0.62
    pts = [(crown[0] + n[0] * hw0, crown[1] + n[1] * hw0), (mouth[0] + n[0] * hw1, mouth[1] + n[1] * hw1),
           (mouth[0] - n[0] * hw1, mouth[1] - n[1] * hw1), (crown[0] - n[0] * hw0, crown[1] - n[1] * hw0)]
    m = m_poly(pts) | m_ell(crown[0] + d[0] * 3.0, crown[1] + d[1] * 3.0, 3.4, 3.4)
    flare = m_poly([(mouth[0] + n[0] * (hw1 + 1.5), mouth[1] + n[1] * (hw1 + 1.5)), (mouth[0] - d[0] * 2 + n[0] * hw1, mouth[1] - d[1] * 2 + n[1] * hw1),
                    (mouth[0] - d[0] * 2 - n[0] * hw1, mouth[1] - d[1] * 2 - n[1] * hw1), (mouth[0] - n[0] * (hw1 + 1.5), mouth[1] - n[1] * (hw1 + 1.5))])
    m |= flare
    cv.shade(m, BRONZE, ks=1)
    # the lip: a stone rim at the mouth
    for t in range(-round(hw1), round(hw1) + 1):
        q = (mouth[0] + n[0] * t, mouth[1] + n[1] * t)
        cv.put(q[0], q[1], "stone" if t < 0 else "mauve")
    # the crack, with a thread of its flame showing through
    if crack:
        c0 = (x0 + d[0] * size * 0.35 + n[0] * 1, y0 + d[1] * size * 0.35 + n[1] * 1)
        for i in range(4):
            q = (c0[0] + d[0] * i + n[0] * (i % 2), c0[1] + d[1] * i + n[1] * (i % 2))
            cv.put(q[0], q[1], "void")
        if p.glow > 0.3:
            cv.put(c0[0] + d[0] * 2, c0[1] + d[1] * 2, "coral")
            keep.add((round(c0[0] + d[0] * 2), round(c0[1] + d[1] * 2)))
    # the handle at the crown
    cv.put(crown[0] - d[0], crown[1] - d[1], "dusk")
    cv.put(crown[0] - d[0] * 2, crown[1] - d[1] * 2, "plum")


def husk(view: str, p: P) -> Image.Image:
    cv = Canvas(HUSK_W, HUSK_H)
    keep: set = set()
    sh = round(p.shake)
    base = HUSK_AY - 1
    cx = HUSK_AX + sh
    rx = 7.0 * (1.0 + p.sq * 0.2) * (1.0 - p.melt * 0.15)
    ry = 6.0 * (1.0 - p.sq * 0.2) * (1.0 - p.melt * 0.55) + p.extra.get("stretch", 0.0)
    cy = base - ry - 1 - p.bob
    hump = m_ell(cx - (1 if view == "side" else 0), cy, rx, ry)
    if view == "side":
        hump |= m_ell(cx + 3 + p.lean, cy - ry * 0.4, 3.5, 3.0)  # the head, low and forward
    else:
        hump |= m_ell(cx, cy - ry * 0.55, 3.8, 3.2)
    for fx in ((-4, 3) if view == "side" else (-4, 4)):  # stumpy legs
        hump |= m_poly([(cx + fx - 1.5, cy + ry - 1), (cx + fx + 1.5, cy + ry - 1), (cx + fx + 1, base), (cx + fx - 2, base)])
    cv.shade(hump, TAR, ks=2)
    for k in range(3):  # spine nubs on its back
        cv.put(round(cx - 4 + k * 2 - (1 if view == "side" else 0)), round(cy - ry), "night")
        cv.put(round(cx - 4 + k * 2 - (1 if view == "side" else 0)), round(cy - ry) - 1, "dusk")
    hx, hy = (cx + 3 + p.lean, cy - ry * 0.4) if view == "side" else (cx, cy - ry * 0.55)
    if view == "side":
        _eye(cv, keep, hx + 1, hy - 1, p.eye)
        # the bell held mouth-forward (or raised overhead, planted, or knocked aside)
        if p.bell_off > 0.5:
            _bell_side(cv, keep, cx - 6, base - 2, math.radians(200), 9, p)
        elif p.bell >= 0:
            ang = math.radians(-8 - p.bell * 100)
            bx = cx + 4 + p.lean - p.bell * 5
            by = cy + 1 - p.bell * 11
            _bell_side(cv, keep, bx, by, ang, 10, p)
            if p.bell < 0.5:
                tip = (bx + 8 + p.tongue * 1.5, by + 3 + abs(p.tongue))  # the tar tongue hanging out as a clapper
                for q in m_line(bx + 5, by + 1, tip[0], tip[1]):
                    cv.put(q[0], q[1], "plum")
                cv.put(tip[0], tip[1], "wine")
                if p.glow > 0.2:
                    _light(cv, keep, bx + 6, by - 1, p.glow, 1)
        else:
            _bell_side(cv, keep, cx + 10, base - 9, math.radians(80), 9, p)  # planted mouth-down in the floor
    elif view == "front":
        peek = p.bell_off > 0.5 or p.bell < 0 or p.bell > 0.5
        if peek:
            _eye(cv, keep, hx - 3, hy - 1, p.eye)
            _eye(cv, keep, hx + 2, hy - 1, p.eye)
        if p.bell_off > 0.5:
            bc = (cx - 8, base - 4)
            ring = m_ell(bc[0], bc[1], 4, 3)
            cv.shade(ring, BRONZE, ks=1)
        elif p.bell >= 0:
            by = cy + 2 - p.bell * 13
            r = 6.5
            mouth = m_ell(cx, by, r, r * 0.9)
            cv.shade(mouth, BRONZE, ks=1)
            inner = m_ell(cx, by + 0.5, r - 2, r * 0.9 - 2)
            cv.fill(inner, "void")
            for (x, y) in mouth - m_ell(cx, by, r - 1, r * 0.9 - 1):
                if y <= by:
                    cv.put(x, y, "stone" if x < cx else "mauve")
            if p.glow > 0.2:
                _light(cv, keep, cx - 1, by - 2, p.glow, 2 if p.glow > 0.8 else 1)
            if p.bell < 0.5:
                for q in m_line(cx + p.tongue, by - 1, cx + p.tongue * 2, by + 3):
                    cv.put(q[0], q[1], "plum")
                cv.put(cx + p.tongue * 2, by + 4, "wine")
            # the crack across the rim
            for i in range(3):
                cv.put(cx + 3 + i, by - 4 + i, "void")
            if not peek:  # its eyes over the rim, the bell held up to them
                for (ex, ey) in ((cx - 3, by - r), (cx + 2, by - r)):
                    cv.put(ex - 1, ey, "night")
                    cv.put(ex + 2, ey, "night")
                    _eye(cv, keep, ex, ey, p.eye)
        else:
            planted = m_ell(cx, base - 2, 7, 3)
            cv.shade(planted, BRONZE, ks=1)
    else:  # back: the bell's rim shows either side of its hump
        if p.bell_off <= 0.5 and p.bell >= 0:
            by = cy + 1 - p.bell * 13 - abs(p.tongue) * 1.5
            for sgn in (-1, 1):
                rim = m_ell(cx + sgn * 7, by + sgn * p.tongue * 2, 2, 4)
                cv.shade(rim, BRONZE, ks=1)
        if p.bell >= 0.6:
            top = m_ell(cx, cy - ry - 5 - (p.bell - 0.6) * 6, 6, 3)
            cv.shade(top, BRONZE, ks=1)
    if p.melt > 0:
        for k in range(5):
            cv.put(round(cx - 6 + k * 3), base - round(p.melt * 2) + (k % 2), "night")
    return finish(cv, keep, p.melt)


# =================================================================================================== brood_maw
MAW_W, MAW_H = 58, 56
MAW_AX, MAW_AY = 29, 50
LIGHTS = [("gold", -2, 0), ("lime", 2, -2), ("ice", 3, 2), ("coral", -3, 3), ("apricot", 0, 4)]


def _jar(cv: Canvas, keep: set, cx: float, cy: float, rx: float, ry: float, p: P, t: float) -> None:
    """The belly: a jar of glass under thin tar skin, the stolen lights inside beating in a warm haze."""
    jar = m_ell(cx, cy, rx, ry)
    haze = "plum" if p.glow >= 0.9 else "dusk"
    cv.shade(jar, ("dusk", haze, haze), ks=2)
    inner = m_ell(cx, cy + 0.5, rx - 2, ry - 2)
    if p.glow >= 1.4:
        for (x, y) in inner:
            if (x + y) % 2 == 0:
                cv.put(x, y, "wine")
    for (x, y) in jar:
        if (x - 1, y) not in jar or (x, y - 1) not in jar:
            cv.put(x, y, "deep")  # the glass edge, cold
        elif (x + 1, y) not in jar or (x, y + 1) not in jar:
            cv.put(x, y, "night")
    # a cold glint on the glass, upper left
    for k in range(3):
        q = (round(cx - rx * 0.55 + k * 0.5), round(cy - ry * 0.55 + k))
        cv.put(q[0], q[1], "ice" if k == 0 else "sky")
        keep.add(q)
    for i, (col, ox, oy) in enumerate(LIGHTS):
        if p.melt > 0.4:
            continue
        drift = math.sin(t * 1.7 + i * 1.3)
        x = round(cx + ox * rx / 6.5 + drift)
        y = round(cy + oy * ry / 7.0 + math.cos(t * 1.3 + i))
        c = col if p.glow < 1.4 else ("cream" if i % 2 == 0 else "gold")
        if p.glow < 0.5:
            c = {"gold": "apricot", "lime": "jade", "ice": "sky", "coral": "wine", "apricot": "coral"}[col]
        for (dx, dy) in ((0, 0), (1, 0), (0, 1), (1, 1)):
            cv.put(x + dx, y + dy, c if (dx, dy) != (1, 1) else ("apricot" if c in ("gold", "cream") else c))
            keep.add((x + dx, y + dy))
    # a strap of the Keeper's bronze round the jar's neck, a rivet of stone
    for x in range(round(cx - rx + 2), round(cx + rx - 1)):
        cv.put(x, round(cy - ry + 1), "plum" if x != round(cx) else "stone")


def maw(view: str, p: P, t: float = 0.0) -> Image.Image:
    cv = Canvas(MAW_W, MAW_H)
    keep: set = set()
    sh = round(p.shake)
    base = MAW_AY - 1
    side = view == "side"
    cx = MAW_AX + sh + (p.reach * 0.6 if side else 0)
    rx = 12.5 * (1.0 + p.sq * 0.15 + p.splat * 0.25) * (1.0 - p.melt * 0.1)
    ry = 11.0 * (1.0 - p.sq * 0.15 - p.splat * 0.35) * (1.0 - p.melt * 0.4) + p.rear * 3
    cy = base - ry - 2 - p.bob
    body = m_ell(cx, cy, rx, ry)
    # haunches and stubby legs
    for fx in ((-7, 4) if side else (-7, 7)):
        body |= m_ell(cx + fx, base - 3, 3.5, 3.0)
    # the head: low, wide, forward (side) / on top (front)
    if side:
        hx, hy = cx + rx - 2 + p.lean, cy - ry * 0.35 - p.rear * 2
        head = m_ell(hx, hy, 6.5, 5.0)
    else:
        hx, hy = cx, cy - ry + 1 - p.rear * 2
        head = m_ell(hx, hy, 7.5, 5.0)
    body |= head
    cv.shade(body, TAR, ks=2)
    for (x, y) in body:  # a wet plum sheen along its back
        if (x, y - 1) not in body and (x - 2, y) in body and (x + 2, y) in body and (x + y) % 3 == 0:
            cv.put(x, y + 1, "plum")
    # stubby arms with claws
    for sgn in ((1,) if side else (-1, 1)):
        ax = cx + (rx * 0.2 if side else sgn * (rx - 1))
        ay = cy + 1
        arm_m = m_ell(ax, ay, 2.2, 3.5)
        cv.shade(arm_m, TAR_LIT, ks=1)
        for k in range(3):
            cv.put(ax - 1 + k, ay + 4, "mauve" if k == 1 else "dusk")
    # the belly jar (front and side), the hump (back)
    if view != "back":
        jx = cx + (2 if side else 0)
        _jar(cv, keep, jx, cy + 1.5, rx * 0.68, ry * 0.68, p, t)
    else:
        for k in range(4):
            y0 = round(cy - ry + 3 + k * 3)
            cv.put(cx, y0, "night")
            cv.put(cx - 1, y0 + 1, "dusk")
        # the jar's glow leaking round its sides
        if p.glow > 0.4:
            for sgn in (-1, 1):
                cv.put(cx + sgn * (rx - 1), cy + 2, "coral")
                keep.add((round(cx + sgn * (rx - 1)), round(cy + 2)))
    # the jaw: bronze teeth, open by p.jaw
    if view != "back":
        open_px = round(p.jaw * 5)
        if side:
            jy = hy + 1.5
            mouth = m_poly([(hx - 1, jy), (hx + 7, jy - 1 - open_px * 0.5), (hx + 7, jy + 1 + open_px)])
            if open_px > 0:
                cv.fill(mouth, "void")
                if p.glow >= 1.2:
                    cv.put(hx + 2, jy + 1, "coral")
                    keep.add((round(hx + 2), round(jy + 1)))
            for k in range(4):  # top teeth, and bottom when open
                cv.put(hx + 1 + k * 1.6, jy - 1 - open_px * 0.3 * k / 3, "stone" if k % 2 == 0 else "mauve")
                if open_px > 1:
                    cv.put(hx + 1 + k * 1.6, jy + open_px * (0.4 + k / 6), "mauve")
            _eye(cv, keep, hx + 1, hy - 2.5, p.eye, big=True)
        else:
            jy = hy + 2
            if open_px > 0:
                mouth = m_ell(hx, jy + open_px * 0.5, 5.5, 1.0 + open_px * 0.6)
                cv.fill(mouth, "void")
            for k in range(7):
                cv.put(hx - 5 + k * 1.7, jy, "stone" if k % 2 == 0 else "mauve")
                if open_px > 1:
                    cv.put(hx - 5 + k * 1.7, jy + open_px, "mauve")
            _eye(cv, keep, hx - 4, hy - 2, p.eye, big=True)
            _eye(cv, keep, hx - 3, hy - 3, p.eye if p.eye in ("wide", "hot") else "none")
            _eye(cv, keep, hx + 3, hy - 2, p.eye)
    if p.melt > 0:
        for k in range(8):
            a = k * math.tau / 8
            d = 6 + p.melt * 10
            col = LIGHTS[k % len(LIGHTS)][0]
            x, y = round(cx + math.cos(a) * d), round(cy - p.melt * 6 + math.sin(a) * d * 0.7)
            cv.put(x, y, col)
            keep.add((x, y))
    return finish(cv, keep, p.melt)
