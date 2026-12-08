#!/usr/bin/env python3
"""The Clockwork Valet's body and one frame from a Pose (D4E). Parts: valet_parts.py. Schedules: clockwork_valet.py.

Stiff as a post: the back never bends, the chest is held out, the legs are two thin black-and-dusk striped poles in
spats. Every move is a hold and a snap: the poses come from the schedule in steps, nothing breathes smoothly.
Damage (kept by the next state): 1 the hat knocked askew and a bite out of the front tray; 2 a hole torn in his chest
with the stolen light in it, one shoulder knot gone, a tray bent flat; 3 the hat gone, the monocle cracked and dim,
the key bent with a loop snapped off.
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from warden_parts import m_ell, m_line, m_poly  # noqa: E402
from valet_parts import (  # noqa: E402
    AX, AY, COAT, FH, FW, GLOVE, SPAT, VEST, Pose, VCanvas, assemble, duster, hat, head, hl, key, napkin, neck, rotated,
    tray,
)

SHOE = ("void", "night", "dusk")
import valet_extra as VX  # noqa: E402  (D4J poses: wind, kneel, tray back, hop)
NECK = 5.0                                # the clock neck's length (concept B only: 0)
HEAD_K = 1.0


def _fold(cv: VCanvas, x0: float, y0: float, x1: float, y1: float, c: str) -> None:
    """D9: a cloth fold drawn only inside the figure (never grows the silhouette)."""
    for (x, y) in m_line(x0, y0, x1, y1):
        hl(cv, x, y, c)


# ------------------------------------------------------------------------------------------------------------- legs
def legs(cv: VCanvas, p: Pose, cx: float, hip: float) -> None:
    base = AY
    kn = p.knees
    if p.d == "side":
        feet = ((cx - 2 - p.stride * 2.5 - p.reach, -1), (cx + 2 + p.stride * 2.5 + p.reach, 1))
        if p.feet:   # D4H: a real step, each straight leg swung from the hip (a tin soldier's walk)
            feet = ((cx + p.feet[0][0], -1), (cx + p.feet[1][0], 1))
        for k, (fx, s) in enumerate(feet):
            hx_ = cx + s * 1.0
            lift = 1.5 if (s * p.stride > 0.5 and p.reach == 0) else 0.0
            if p.feet:
                lift = p.feet[k][2] - p.feet[k][1]
            kx = (hx_ + fx) / 2 + kn * 2.5
            leg = m_poly([(hx_ - 1.5, hip), (hx_ + 1.5, hip), (kx + 1.4, (hip + base) / 2), (fx + 1.2, base - 4 - lift),
                          (fx - 1.2, base - 4 - lift), (kx - 1.4, (hip + base) / 2)])
            far = p.feet and s < 0   # D4H walk: the far leg a step darker, so the passing legs never merge into one post
            cv.shade(leg, ("void", "void", "night") if far else COAT, ks=1)
            cv.line(hx_ + 0.5, hip + 2, kx + 0.5, (hip + base) / 2, "night" if far else "dusk") if s < 0 else None
            if s > 0 and not far:                                       # D9: the near trouser's pressed crease
                for k in range(0, 6):
                    t_ = k / 5.0
                    yy = hip + 3 + t_ * (base - 9 - lift - hip - 3)
                    xx = (hx_ - 0.5) + ((kx - 0.4) - (hx_ - 0.5)) * min(1.0, t_ * 2) + ((fx - 0.2) - (kx - 0.4)) * max(0.0, t_ * 2 - 1)
                    hl(cv, xx, yy, "plum" if k % 2 == 0 else "dusk")
            spat = m_poly([(fx - 1.6, base - 5 - lift), (fx + 1.6, base - 5 - lift), (fx + 1.8, base - 2 - lift), (fx - 1.8, base - 2 - lift)])
            cv.shade(spat, SPAT, ks=1)
            shoe = m_poly([(fx - 2.5, base - 2.5 - lift), (fx + 2, base - 2.5 - lift), (fx + 4.5, base - 0.6 - lift), (fx - 2.5, base - lift)])
            cv.shade(shoe, SHOE, ks=1)
            cv.put(fx + 3, base - 2 - lift, "stone")                  # polished: one glint on the toe cap
        return
    for k, s in enumerate((-1, 1)):
        lift = 1.5 if s * p.stride > 0.5 else 0.0
        hx_ = cx + s * 3.5
        fx = cx + s * (4.0 + kn * 1.5 + p.reach * 0.3)
        if p.feet:   # D4H: the foot's own place (out to the side, nearer or further, lifted)
            fx += p.feet[k][0]
            lift = p.feet[k][2] - p.feet[k][1]
        kx = (hx_ + fx) / 2 + s * kn * 2.0
        leg = m_poly([(hx_ - 1.5, hip), (hx_ + 1.5, hip), (kx + 1.4, (hip + base) / 2), (fx + 1.2, base - 4 - lift),
                      (fx - 1.2, base - 4 - lift), (kx - 1.4, (hip + base) / 2)])
        cv.shade(leg, COAT, ks=1)
        for y in range(round(hip + 2), round(base - 5 - lift)):         # the striped trouser seam (a butler's)
            if y % 2 == 0:
                cv.put(hx_ + s * 1.0 + (kx - hx_) * (y - hip) / max(1, base - hip), y, "dusk")
        if s < 0:                                                       # D9: the lit leg's pressed crease catches light
            hl(cv, kx - 0.5, (hip + base) / 2 - 1, "plum")
            hl(cv, kx - 0.5, (hip + base) / 2, "plum")
            hl(cv, (hx_ + kx) / 2 - 0.5, (hip + (hip + base) / 2) / 2, "dusk")
            hl(cv, (kx + fx) / 2 - 0.5, ((hip + base) / 2 + base - 5) / 2, "dusk")
        spat = m_poly([(fx - 1.7, base - 5 - lift), (fx + 1.7, base - 5 - lift), (fx + 1.9, base - 2 - lift), (fx - 1.9, base - 2 - lift)])
        cv.shade(spat, SPAT, ks=1)
        shoe = m_ell(fx + s * 0.5, base - 1.4 - lift, 2.8, 1.5)
        cv.shade(shoe, SHOE, ks=1)
        if p.d == "front":
            cv.put(fx + s * 0.5 - 1, base - 2 - lift, "stone")


def tails(cv: VCanvas, p: Pose, cx: float, waist: float) -> None:
    base = AY
    sw = p.tails
    if p.d == "side":   # one long swallowtail behind him, its tip lifting when he moves
        t = m_poly([(cx - 4, waist - 3), (cx - 1, waist), (cx - 2.5, base - 13), (cx - 9 - sw, base - 8 - sw * 0.4),
                    (cx - 6.5 - sw * 0.5, waist + 4)])
        cv.shade(t, COAT, ks=1, kl=0)
        cv.put(cx - 3, waist, "stone")                                  # a back button at the waist seam (D9: lit)
        _fold(cv, cx - 3.5, waist + 3, cx - 6.5 - sw * 0.6, base - 10 - sw * 0.3, "dusk")   # D9: the tail's fold
        hl(cv, cx - 3.5, waist + 3, "plum")
        return
    for s in (-1, 1):
        t = m_poly([(cx + s * 4, waist), (cx + s * 7.5, waist + 3), (cx + s * (8.5 + sw * 0.3), base - 7),
                    (cx + s * 5.5, base - 9), (cx + s * 2, waist + 4)])
        cv.shade(t, COAT, ks=1, kl=0)
        if s < 0:                                                       # D9: the lit tail's fold
            hl(cv, cx + s * 5.5, waist + 4, "plum")
            hl(cv, cx + s * 6.5, waist + 7, "dusk")
        if p.d == "back":
            cv.put(cx + s * 3, waist + 1, "mauve" if s < 0 else "dusk")  # the two back buttons (D9: the lit one shines)
    if p.d == "back":
        for y in range(round(waist + 2), round(base - 8)):
            cv.put(cx, y, "void")


# ------------------------------------------------------------------------------------------------------------ torso
def torso(cv: VCanvas, p: Pose, cx: float, sh: float, waist: float, hip: float) -> None:
    if p.d == "side":
        t = m_poly([(cx - 4, sh), (cx + 2.5, sh), (cx + 6.5, sh + 6), (cx + 5.5, sh + 12), (cx + 2.5, waist),
                    (cx + 3.5, hip + 1), (cx - 4, hip + 1), (cx - 4.5, sh + 12)])
        cv.shade(t, COAT, ks=2)
        vest = m_poly([(cx + 2.5, sh + 1), (cx + 5.5, sh + 6), (cx + 4.5, sh + 12), (cx + 2.5, waist - 1), (cx + 1.5, sh + 3)]) & t
        cv.shade(vest, VEST, ks=1)
        cv.line(cx + 1.5, sh + 2, cx + 2, waist - 1, "dusk")            # the lapel's edge (D9: dusk against the lit vest)
        for y in (sh + 6, sh + 9, sh + 12):
            cv.put(cx + 5 - (1 if y > sh + 10 else 0), y, "stone")      # waistcoat buttons down the chest
        cv.put(cx + 3, sh - 1, "mauve")                                 # the wing collar's point
        cv.put(cx + 4, sh, "plum")                                      # the bow tie
        cv.put(cx + 4, sh + 1, "plum")
        cv.line(cx - 4, waist + 1, cx + 3, waist + 1, "dusk")           # the tin seam where his halves are joined
        cv.put(cx - 1, waist + 1, "stone")                              # its folded tab
        cv.put(cx - 1, waist + 2, "night")
        ep = m_ell(cx - 1, sh + 1, 2.4, 1.3)                            # the near shoulder knot
        cv.shade(ep, ("night", "dusk", "plum"), ks=1)
        cv.put(cx - 2, sh + 3, "stone")
        hl(cv, cx - 2, sh, "mauve")                                     # D9: the knot's braid catches the light
        hl(cv, cx + 4, sh + 4, "mauve")                                 # the chest held out: its waistcoat front lit
        hl(cv, cx + 4, sh + 5, "plum")
        hl(cv, cx + 3, sh + 4, "plum")
        _fold(cv, cx - 2.5, sh + 5, cx - 2, waist - 1, "plum")            # the coat's fold down his back
        _fold(cv, cx - 1.5, sh + 7, cx - 1, waist - 2, "dusk")            # its shadow side
        hl(cv, cx - 3, sh + 3, "plum")                                  # the shoulder's lit roll
        return
    w = 9.5
    t = m_poly([(cx - w, sh), (cx + w, sh), (cx + w, sh + 5), (cx + 5.5, waist), (cx + 6.5, hip + 1),
                (cx - 6.5, hip + 1), (cx - 5.5, waist), (cx - w, sh + 5)])
    cv.shade(t, COAT, ks=2)
    for s in (-1, 1):
        if p.dmg >= 2 and s > 0:
            continue                                                    # state 2: a shoulder knot torn away
        ep = m_ell(cx + s * 8.5, sh + 1, 2.6, 1.4)
        cv.shade(ep, ("night", "dusk", "plum"), ks=1)
        cv.put(cx + s * 8.5 - 1, sh + 3, "stone")                       # its fringe
        cv.put(cx + s * 8.5 + 1, sh + 3, "dusk")
        hl(cv, cx + s * 8.5 - 1, sh, "mauve" if s < 0 else "plum")      # D9: the braid's lit top
    if p.d == "back":
        tin_seam(cv, cx, waist + 1, 6.0)
        cv.line(cx - 6, sh + 2, cx - 4, sh + 5, "plum")                 # shoulder seams (D9: plum, was deep blue)
        for (dx, dy, c) in ((-5, 7, "plum"), (-4, 8, "plum"), (-5, 8, "dusk"), (-3, 10, "dusk")):
            hl(cv, cx + dx, sh + dy, c)                                 # the lit shoulder blade under the cloth
        cv.line(cx + 6, sh + 2, cx + 4, sh + 5, "night")
        for y in range(round(sh + 2), round(sh + 9)):
            cv.put(cx, y, "night")                                     # the back seam (the key sits on it)
        for y in range(round(sh + 2), round(sh + 12)):                 # D9: the seam's lit side, the cloth's fold
            hl(cv, cx - 1, y, "plum" if y <= sh + 6 else "dusk")
        for y in range(round(sh + 4), round(sh + 10)):                 # the far panel's fold, in shadow
            hl(cv, cx + 4, y, "dusk")
        for (dx, c) in ((-2, "mauve"), (-1, "plum"), (1, "dusk")):     # the wing collar from behind
            hl(cv, cx + dx, sh, c)
        return
    tin_seam(cv, cx, waist + 1, 6.0)
    vest = m_poly([(cx - 3, sh + 1), (cx + 3, sh + 1), (cx + 4, waist - 3), (cx, waist), (cx - 4, waist - 3)])
    cv.shade(vest, VEST, ks=1)
    cv.line(cx - 4, sh + 1, cx - 5, waist - 4, "dusk")                  # lapels, lit and shadowed (D9: the lit one dusk,
    cv.line(cx + 4, sh + 1, cx + 5, waist - 4, "night")                 # so the lighter waistcoat parts from the coat)
    hl(cv, cx - 4, sh + 1, "mauve")                                     # D9: the lapel's roll catches the light,
    hl(cv, cx - 4, sh + 2, "mauve")
    _fold(cv, cx - 7.5, sh + 4, cx - 7, sh + 10, "dusk")                  # a fold down the lit breast,
    hl(cv, cx - 7.5, sh + 4, "plum")
    hl(cv, cx - 7.5, sh + 5, "plum")
    for (dx, dy) in ((-1, 10), (-2, 11), (-3, 11)):                     # and the watch chain across the waistcoat
        hl(cv, cx + dx, sh + dy, "plum")
    for y in (sh + 6, sh + 9, sh + 12):
        cv.put(cx, y, "stone")                                          # three buttons, done up to the throat
    cv.put(cx - 2, sh, "mauve")                                         # the wing collar's points
    cv.put(cx + 2, sh, "mauve")
    for x in (cx - 2, cx - 1, cx + 1, cx + 2):
        cv.put(x, sh + 1, "plum")                                       # the bow tie
    cv.put(cx, sh + 1, "dusk")


def tin_seam(cv: VCanvas, cx: float, y: float, w: float) -> None:
    """He is a tin toy: his two halves are joined at the waist by a seam and two folded tabs."""
    for x in range(round(cx - w), round(cx + w) + 1):
        if (x, round(y)) in cv.px:
            cv.put(x, y, "dusk")
    for s in (-1, 1):
        cv.put(cx + s * (w - 1.5), y, "stone")
        cv.put(cx + s * (w - 1.5), y + 1, "night")


def chest_hole(cv: VCanvas, p: Pose, cx: float, sh: float) -> None:
    """State 2+: a hole torn in the coat where the stolen light shows (the only wound that glows)."""
    if p.d == "side":
        hx, hy = cx + 2.5, sh + 8
    elif p.d == "back":
        hx, hy = cx + 4, sh + 14
    else:
        hx, hy = cx - 5, sh + 8
    gash = m_poly([(hx - 1, hy - 5), (hx + 2.5, hy - 2.5), (hx + 2, hy + 1), (hx + 3, hy + 4.5), (hx, hy + 3),
                   (hx - 2.5, hy + 4), (hx - 2, hy), (hx - 3, hy - 3)])
    cv.lit_fill(gash, "void")
    cv.lit_fill(m_ell(hx + 0.2, hy + 0.2, 1.6, 2.8) & gash, "coral")
    cv.lit_fill(m_ell(hx + 0.2, hy - 0.3, 0.8, 1.5) & gash, "apricot")
    cv.lit(hx, hy, "gold")
    cv.lit(hx - 1, hy + 1, "night")                                     # the works inside: a cog's tooth on the glow
    cv.lit(hx - 1, hy + 2, "night")
    cv.put(hx - 2, hy - 3, "stone")                                     # a torn tin lip
    cv.put(hx + 2, hy + 3, "dusk")


# ------------------------------------------------------------------------------------------------------- the trays
TRAY_FRONT = {  # (dx, dy, angle) of the screen-left tray; the right mirrors it
    "guard": (11.5, -25, -10), "up": (13.5, -33, -34), "high": (12.5, -40, -60), "out": (8.5, -24, 28),
    "swept": (12.5, -21, 40), "low": (11.0, -17, -4), "down": (9.5, -14, 12), "flung": (15.5, -19, 70),
}
TRAY_SIDE = {  # near tray (dx, dy, angle, x scale); the far tray rides behind it
    "guard": (11.0, -24, 0, 0.62), "up": (13.0, -54, 90, 0.62), "high": (11.0, -59, 78, 0.62), "out": (15.0, -25, 30, 0.62),
    "swept": (14.0, -20, 60, 0.70), "low": (10.0, -16, 10, 0.60), "down": (8.0, -13, 30, 0.58),
    "flung": (4.0, -40, -70, 0.66),
}


def trays(cv: VCanvas, back: VCanvas, p: Pose, cx: float, by: float, hand_y: float) -> None:
    """The two trays and the gloved hands that hold them (and the napkin over his left wrist)."""
    if p.d == "side":
        dx, dy, a, sx = TRAY_SIDE[p.trays]
        tx, ty = cx + dx + p.tray_dx, by + dy + p.tray_dy
        if p.extra.get("tray_back"):   # D4J strike_tell: the far tray drawn back behind him, the near one a lance
            tray(back, cx - 16.0, by - 22.0, -30.0, sx * 0.85, 0, face=False)
        else:
            tray(back, tx - 4.5, ty - 2.5, a + p.tray_ang - 14, sx * 0.85, 0, face=False)
        if p.extra.get("wind"):        # D4J self_wind: the near hand is on the key; its tray clamped under the arm
            VX.tucked_tray(cv, p, cx, by)
            return
        arm = m_poly([(cx - 1, by - 34), (cx + 2, by - 34), (tx - 1, ty + 1.5), (tx - 3, ty + 2.5)])
        cv.shade(arm, COAT, ks=1)
        hl(cv, (cx + tx) / 2 - 1.5, (by - 34 + ty) / 2 + 1, "plum")    # D9: the sleeve's elbow fold
        napkin(cv, tx - 3.5, ty + 3, 1)
        tray(cv, tx, ty, a + p.tray_ang, sx, p.dmg, face=False)
        g = m_ell(tx - 2, ty + 1.5, 1.6, 1.8)
        cv.shade(g, GLOVE, ks=1)
        hl(cv, tx - 2.5, ty + 0.5, "mauve")                            # D9: a knuckle's glint
        hl(cv, tx - 3.5, ty + 2.5, "mauve")                            # and the shirt cuff at the wrist
        return
    for s in (-1, 1):
        if p.extra.get("wind") and s == VX.winding_hand(p):
            VX.tucked_tray(cv, p, cx, by)
            continue
        left = (s > 0) if p.d == "front" else (s < 0)     # his left hand: screen right from the front
        dx, dy, a = TRAY_FRONT[(p.trays_l or p.trays) if left else p.trays]
        tx, ty = cx + s * (dx + p.tray_dx * 0.3), by + dy + p.tray_dy
        ang = -s * (a + p.tray_ang)
        if p.d == "front":
            dent = p.dmg if s < 0 else 0
        else:
            dent = p.dmg if s > 0 else 0
        sx = 0.85 if p.d == "front" else 0.65
        sleeve = m_poly([(cx + s * 8, hand_y - 10), (cx + s * 10.5, hand_y - 9), (tx - s * 3, ty + 1), (tx - s * 5, ty)])
        cv.shade(sleeve, COAT, ks=1)
        mx_, my_ = (cx + s * 9 + tx - s * 4) / 2, (hand_y - 9.5 + ty + 0.5) / 2
        hl(cv, mx_, my_, "plum")                                    # D9: the sleeve's elbow fold
        hl(cv, mx_ + 1, my_ + 1, "dusk")
        if p.d == "front" and s > 0:
            napkin(cv, tx - 2, ty + 6, 1)                           # over his left wrist, under the tray
        if p.d == "back" and s < 0:
            napkin(cv, tx + 2, ty + 6, -1)
        tray(cv, tx, ty, ang, sx, dent, face=True)
        if p.d == "front":                                           # the gloved fingers hooked over the rim
            gx = tx - s * (5.0 * sx * 1.05)
            g = m_ell(gx, ty + 0.5, 1.5, 2.0)
            cv.shade(g, GLOVE, ks=1)
            cv.put(gx - s * 0.5, ty - 1, "mauve")
            hl(cv, gx - 0.5, ty - 1, "mauve")                       # D9: a knuckle's glint
            hl(cv, gx - s * 2.0, ty + 1.5, "mauve")                 # and the shirt cuff at the wrist


# ------------------------------------------------------------------------------------------------------- the frame
def frame(p: Pose) -> Image.Image:
    side = p.d == "side"
    cx = AX + (p.lean if side else 0.0)
    by = AY + p.bob                       # where the upper body hangs from (the feet stay on the ground)
    hip = by - 15
    waist = by - 18
    bow_drop = 0.0 if side else p.bow * 3.0
    sh = by - 36 + bow_drop
    pivot = (cx, hip)
    pitch = p.pitch + (28.0 * p.bow if side else 0.0)

    lower = VCanvas()
    kneel = bool(p.extra.get("kneel"))
    if kneel:
        VX.kneel_legs(lower, p, cx, hip)
        VX.floor_trays(lower, p, cx)
    else:
        legs(lower, p, cx, hip)
    back = VCanvas()                      # behind the body: the far tray, the front-view key
    up = VCanvas()
    if not (kneel and not side):          # kneeling, his tails lie on the floor behind him (hidden from front/back)
        tails(up if not side else back, p, cx, waist)
    if p.d == "front":   # mounted on his left shoulder blade: from the front its bow sticks up over that shoulder
        key(back, cx + 9, sh - 7 + p.bow * 2.0, "front", p.key_spin, p.key_heat, p.dmg, p.key_flare)
    torso(up, p, cx, sh, waist, hip)
    if side:
        key(up, cx - 4.5, sh + 8, "side", p.key_spin, p.key_heat, p.dmg, p.key_flare)
    if p.dmg >= 2:
        chest_hole(up, p, cx, sh)
    nx = cx - 0.5 if side else cx
    head_drop = (p.bow * 5.0 if not side else 0.0) + (2.0 if p.dmg >= 3 else 0.0)
    import valet_parts as VP
    VP.HEAD_K = HEAD_K
    if NECK > 0:
        neck(up, nx, sh - NECK + head_drop * 0.4, sh + 0.5)
    hx = cx + (1.0 if side else 0.0)
    hy = sh - 5.5 - NECK + head_drop + p.head_dy - (HEAD_K - 1.0) * 6.0
    hp = p
    if p.dmg >= 3 and abs(p.head_tilt) < 1:
        hp = Pose(**{**p.__dict__, "head_tilt": 9.0 if not side else 6.0})
    head(up, hp, hx, hy)
    if p.dmg < 3:
        tilt = p.hat_tilt + ((-20.0 if p.d != "back" else 20.0) if p.dmg >= 1 else 0.0) + hp.head_tilt
        hat(up, hx + ((2.0 if p.d != "back" else -2.0) if p.dmg >= 1 else 0.0), hy - 16.0 - p.hat_lift - (HEAD_K - 1.0) * 6.0, p.d, tilt)
    else:
        up.put(hx - 2, hy - 5, "stone")                              # the bare dome: two rivets
        up.put(hx + 2, hy - 5, "mauve")
    if p.duster > -900:
        duster(up, cx + (7 if side else 8), by - 24, p.duster)
    if kneel:
        VX.kneel_arms(up, p, cx, sh)
    else:
        trays(up, back, p, cx, by, sh + 9)
    VX.wind_arm(up, p, cx, sh)
    if p.d == "back":    # the key points at us from his back: over everything, the trays included
        key(up, cx - 4.5, sh + 8, "back", p.key_spin, p.key_heat, p.dmg, p.key_flare)

    body = VCanvas()
    if abs(pitch) > 0.01:
        back = rotated(back, pivot[0], pivot[1], pitch)
        up = rotated(up, pivot[0], pivot[1], pitch)
    body.over(back)
    body.over(lower)
    body.over(up)
    if abs(p.rock) > 0.01:
        body = rotated(body, cx, AY, p.rock)
    fin = assemble(body)
    im = fin.image()
    hop = int(round(float(p.extra.get("hop", 0.0))))
    if hop:                               # D4J strike: both feet off the floor
        shifted = Image.new("RGBA", im.size, (0, 0, 0, 0))
        shifted.alpha_composite(im.crop((0, hop, im.width, im.height)), (0, 0))
        im = shifted
    fx = fx_layer(p, cx, by)
    if fx is not None:
        im.alpha_composite(fx.image())
    return im


def fx_layer(p: Pose, cx: float, by: float) -> VCanvas | None:
    """One mark per beat: the tell's glint on the monocle, the swept tray's thin wake, two lunge speed lines."""
    if not p.smear and not p.glint:
        return None
    f = VCanvas()
    side = p.d == "side"
    if p.glint:
        gx = cx + (5 if side else 3) + (0 if side else p.head_turn)
        gy = by - 36 - 10.5 - 1.5 + p.head_dy
        f.put(gx, gy, "cream")
        if p.glint >= 2:
            for dx, dy in ((-2, 0), (2, 0), (0, -2), (0, 2)):
                f.put(gx + dx, gy + dy, "ice")
    k = p.smear_k
    if p.smear == "lunge" and k > 0:
        for (ly, ln) in ((by - 26, 12), (by - 14, 8)):
            f.line(cx - 15 - ln, ly, cx - 15, ly, "mauve")
    elif p.smear in ("commit", "serve", "salute") and k > 0:
        col = ("wine", "coral") if p.smear == "serve" else ("sky", "ice")
        if side:
            a0, a1, ccx, ccy, r = ((-60, 60, cx + 8, by - 22, 17) if p.smear == "commit" else
                                   ((-110, 30, cx + 10, by - 27, 19) if p.smear == "serve" else (-170, -60, cx + 8, by - 32, 16)))
        else:
            a0, a1, ccx, ccy, r = (10, 170, cx, by - 20, 21) if p.smear == "commit" else (190, 350, cx, by - 26, 21)
        n = 18
        for i in range(n + 1):
            a = math.radians(a0 + (a1 - a0) * i / n)
            if i / n > k:
                break
            x, y = ccx + math.cos(a) * r, ccy + math.sin(a) * r * (0.75 if not side else 0.9)
            f.put(x, y, col[1] if i > n * 0.3 else col[0])
    return f
