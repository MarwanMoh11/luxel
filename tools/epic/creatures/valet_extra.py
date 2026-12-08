#!/usr/bin/env python3
"""The Clockwork Valet's D4J poses (2026-12-04; ART_CONTRACT A in docs/fullgame/compete/work/D4J_VALET.md, art notes
D4J_VALET_ART.md): the parts the old body never needed.

- the winding arm (`self_wind`): his hand goes over his own shoulder to the key in his back and gives it a turn;
- the kneel (`kneel_fix`): down on one knee at a jammed well, a tray leaned against his knee, both hands in the
  floor prying the lantern loose;
- the far tray carried back (`strike_tell`: one tray forward like a lance, the other drawn back).
Pose switches live in Pose.extra so the D4E pose fields stay as they were: extra["wind"] (0..1, the hand's reach),
extra["kneel"] (1), extra["pry"] (0..1, how hard the arms heave), extra["tray_back"] (1), extra["hop"] (px the
whole toy leaves the floor).
"""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from warden_parts import m_ell, m_poly  # noqa: E402
from valet_parts import AY, COAT, GLOVE, SPAT, Pose, VCanvas, tray  # noqa: E402,F401

SHOE = ("void", "night", "dusk")


def winding_hand(p: Pose) -> int:
    """Which tray hand winds the key (the s of trays()): the key sits on his left shoulder blade."""
    return 1 if p.d == "front" else -1


def wind_arm(cv: VCanvas, p: Pose, cx: float, sh: float) -> None:
    """His hand over his own shoulder on the key's bow. extra["wind"] 0..1 = how far it has reached."""
    k = float(p.extra.get("wind", 0.0))
    if k <= 0.0:
        return
    if p.d == "side":   # the near arm: up over the shoulder, elbow high, the hand back on the key's bow behind him
        ex, ey = cx - 5.0 - 1.5 * k, sh - 7.0 * k
        hx, hy = cx - 7.5 - 7.0 * k, sh + 2.0 + 6.0 * k                   # on the key's hub (kx - 10.5 = cx - 15)
        arm = m_poly([(cx - 1, sh + 2), (cx + 2.5, sh + 1), (ex + 1.5, ey), (hx + 1, hy - 1.5), (hx - 0.5, hy + 0.5),
                       (ex - 1.0, ey + 1.5)])
        cv.shade(arm, COAT, ks=1)
        cv.put(ex, ey + 1, "dusk")                                        # the elbow's crease
        g = m_ell(hx, hy, 2.2, 2.0)                                        # the glove gripping the bow
        cv.shade(g, GLOVE, ks=1)
        cv.put(hx - 1, hy - 1, "mauve")
        cv.put(ex - 1, ey, "mauve")                                        # the elbow's lit fold (D9: was moon blue)
        return
    if p.d == "front":   # screen right: over his left shoulder to the bow sticking up behind it
        sx, sy = cx + 8.0, sh + 1.0
        ex, ey = cx + 12.5, sh - 1.0 - 2.0 * k
        hx, hy = cx + 9.5, sh - 6.0 * k - 1.0
    else:                # back: his left (screen left) hand reaches behind to the key on his spine
        sx, sy = cx - 8.0, sh + 1.0
        ex, ey = cx - 12.0, sh + 4.0 - 3.0 * k
        hx, hy = cx - 4.5 - 1.0 * (1 - k), sh + 7.5 - 2.0 * k
    arm = m_poly([(sx - 1.5, sy), (sx + 1.5, sy), (ex + 1.4, ey), (hx + 1.2, hy), (hx - 1.2, hy + 1), (ex - 1.4, ey + 1)])
    cv.shade(arm, COAT, ks=1)
    g = m_ell(hx, hy, 1.7, 1.7)
    cv.shade(g, GLOVE, ks=1)
    cv.put(hx - 1, hy - 1, "mauve")


def tucked_tray(cv: VCanvas, p: Pose, cx: float, by: float) -> None:
    """The winding hand's tray, clamped under that arm against his side while he winds."""
    s = winding_hand(p)
    if p.d == "side":
        tray(cv, cx + 3.0, by - 20.0, 8.0, 0.55, 0, face=False)
        return
    tray(cv, cx + s * 10.0, by - 22.0, -s * 84.0, 0.6 if p.d == "front" else 0.5, 0, face=p.d == "front")


def kneel_legs(cv: VCanvas, p: Pose, cx: float, hip: float) -> None:
    """Down on one knee: the near (right) knee on the floor, its shin laid back; the other foot planted in front."""
    base = AY
    if p.d == "side":   # faces right: the far knee on the floor behind, the near thigh forward and shin upright
        kx, ky = cx - 3.0, base - 1.5                                       # the kneeling knee
        fx = cx - 9.5                                                       # its foot, toe down behind
        shin = m_poly([(kx - 1.5, ky - 1.5), (kx + 1.5, ky - 1.5), (fx + 1.0, base - 0.5), (fx - 1.0, base - 1.5)])
        cv.shade(shin, ("void", "void", "night"), ks=1)
        thigh = m_poly([(cx - 2.5, hip), (cx + 0.5, hip), (kx + 1.5, ky - 1), (kx - 1.5, ky - 1)])
        cv.shade(thigh, ("void", "void", "night"), ks=1)
        cv.shade(m_poly([(fx - 2.0, base - 2.5), (fx + 1.5, base - 2.5), (fx + 1.5, base), (fx - 2.5, base)]), SHOE, ks=1)
        nkx, nky = cx + 7.0, hip + 1.0                                      # the near knee, raised
        thigh2 = m_poly([(cx - 1.0, hip - 1), (cx + 2.0, hip - 2), (nkx + 1.5, nky - 1), (nkx + 1.0, nky + 2),
                         (cx + 0.5, hip + 2)])
        cv.shade(thigh2, COAT, ks=1)
        shin2 = m_poly([(nkx - 1.0, nky), (nkx + 2.0, nky), (nkx + 2.2, base - 4), (nkx - 0.8, base - 4)])
        cv.shade(shin2, COAT, ks=1)
        cv.shade(m_poly([(nkx - 1.2, base - 5), (nkx + 2.4, base - 5), (nkx + 2.6, base - 2), (nkx - 1.2, base - 2)]), SPAT, ks=1)
        cv.shade(m_poly([(nkx - 1.5, base - 2.5), (nkx + 3.0, base - 2.5), (nkx + 5.5, base - 0.6), (nkx - 1.5, base)]), SHOE, ks=1)
        cv.put(nkx + 4, base - 2, "stone")
        return
    # front / back: the planted leg up (its knee out to the side), the kneeling leg's knee on the floor
    up_s = -1 if p.d == "front" else 1           # which side the raised knee is on (screen)
    dn_s = -up_s
    kx, ky = cx + up_s * 7.0, hip + 2.0
    thigh = m_poly([(cx + up_s * 2.0, hip - 1), (cx + up_s * 5.0, hip - 1), (kx + 1.5, ky), (kx - 1.5, ky + 1.5)])
    cv.shade(thigh, COAT, ks=1)
    shin = m_poly([(kx - 1.5, ky), (kx + 1.5, ky), (kx + 1.4, AY - 4), (kx - 1.4, AY - 4)])
    cv.shade(shin, COAT, ks=1)
    cv.shade(m_poly([(kx - 1.8, AY - 5), (kx + 1.8, AY - 5), (kx + 1.9, AY - 2), (kx - 1.9, AY - 2)]), SPAT, ks=1)
    cv.shade(m_ell(kx, AY - 1.4, 2.8, 1.5), SHOE, ks=1)
    dkx, dky = cx + dn_s * 3.5, AY - 2.0                                   # the knee on the floor
    thigh2 = m_poly([(cx + dn_s * 1.0, hip), (cx + dn_s * 4.5, hip), (dkx + 2.0, dky), (dkx - 2.0, dky)])
    cv.shade(thigh2, COAT, ks=1)
    cv.shade(m_ell(dkx, dky, 2.4, 1.6), ("void", "night", "dusk"), ks=1)   # the knee cap (the tin joint)
    cv.put(dkx - 1, dky - 1, "stone")
    if p.d == "back":   # the kneeling shin laid on the floor toward us, the sole of its shoe turned up
        shin = m_poly([(dkx - 1.6, dky), (dkx + 1.6, dky), (dkx + 1.4, AY + 2.0), (dkx - 1.4, AY + 2.0)])
        cv.shade(shin, COAT, ks=1)
        cv.shade(m_poly([(dkx - 2.0, AY + 1.5), (dkx + 2.0, AY + 1.5), (dkx + 2.0, AY + 3.5), (dkx - 2.0, AY + 3.5)]),
                 ("void", "night", "dusk"), ks=1)


def floor_trays(cv: VCanvas, p: Pose, cx: float) -> None:
    """His trays set aside while he works: stood on edge, leaned against his raised knee (side: against his back
    shin). Never flat on the floor (agy: two flat ovals read as puddles; and they stayed out of his hurt shapes)."""
    if p.d == "side":
        tray(cv, cx - 10.0, AY - 5.0, -18.0, 0.55, p.dmg, face=False)
        return
    up_s = -1 if p.d == "front" else 1
    tray(cv, cx + up_s * 11.0, AY - 6.0, up_s * 16.0, 0.62, p.dmg if p.d == "front" else 0, face=p.d == "front")


def kneel_arms(cv: VCanvas, p: Pose, cx: float, sh: float) -> None:
    """Both hands down in the floor in front of him, heaving (extra["pry"] 0..1 lifts the hands a little)."""
    k = float(p.extra.get("pry", 0.0))
    if p.d == "side":
        hx, hy = cx + 12.0, AY - 3.0 - 2.0 * k
        for dx, ramp in ((-1.5, ("void", "void", "night")), (0.0, COAT)):
            arm = m_poly([(cx - 1 + dx, sh + 2), (cx + 2 + dx, sh + 1), (hx + 1 + dx, hy - 1), (hx - 1 + dx, hy + 1)])
            cv.shade(arm, ramp, ks=1)
        cv.shade(m_ell(hx + 0.5, hy, 1.8, 1.6), GLOVE, ks=1)
        cv.put(hx, hy - 1, "mauve")
        return
    if p.d == "back":   # hidden in front of him: only the elbows show, out to the sides, heaving
        for s in (-1, 1):
            ex, ey = cx + s * 11.0, sh + 9.0 - 1.5 * k
            arm = m_poly([(cx + s * 8.0, sh), (cx + s * 10.5, sh + 1), (ex + s * 1.0, ey), (ex - s * 2.0, ey + 2)])
            cv.shade(arm, COAT, ks=1)
        return
    up_s = -1                            # front: the raised knee is screen left (kneel_legs)
    for s in (-1, 1):   # one hand braced on the raised knee, the other down in the works in front of him, heaving
        if s == up_s:
            hx, hy = cx + s * 7.0, AY - 13.0 + 1.0 * k
        else:
            hx, hy = cx + s * 1.0, AY + 1.0 - 3.0 * k
        arm = m_poly([(cx + s * 8.0, sh), (cx + s * 10.5, sh + 1), (hx + s * 1.5, hy - 1), (hx - s * 1.5, hy)])
        cv.shade(arm, COAT, ks=1)
        cv.shade(m_ell(hx, hy + 0.5, 1.7, 1.6), GLOVE, ks=1)
        cv.put(hx - 1, hy - 0.5, "mauve")
