#!/usr/bin/env python3
"""The Chandelier's body parts (D4E, 2026-12-04; docs/fullgame/compete/work/BRIEF_D4E.md, D4E_CHANDELIER.md).

The Last Dancer: the Grand Ballroom's chandelier is the lady of the last ball, who would not let it end. She hangs by
her tiara over the dance floor, a tiny haughty head on a wasp waist, her iron ball gown a tiered hoop skirt whose
ribs are the cage round the wax heart she melted out of the house's candles; the ball's candles stand in her long
dancer's arms and on the sconces of her hoops; under the hem two little pointed feet dangle that never touch the
floor. Her swing is a waltz across the room, her spin a pirouette, her idle a curtsey to an empty ballroom and then
a cold stare at whoever came in.

Colours follow the Curfew Keeper (the theme only): iron in void and night, her face the step lighter (night/dusk/
plum, a mauve brow), the moon-blue rim and its deep band from warden_parts.rim, stone only as 1 px accents (the
tiara's glint, the choker's drop, a run of old wax), and her stolen light as the only warm colour: the candle flames
and the wax heart (dim plum/wine/coral behind the ribs while caged; gold only when it is really open).
Shapes are masks (warden_parts) cel-shaded from the west-north-west. Coordinates: (cx, cy) = the body's centre at rest
(the heart 3 px above it, the tiara's band 22 px above, its ring, where the chains meet, 26.5 above).
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))
from warden_parts import Canvas, m_ell, m_line, m_poly  # noqa: E402

IRON = ("void", "night", "dusk")
FACE = ("dusk", "plum", "mauve")           # her face: a step above the iron, as the Keeper's bell
RIB = ("night", "dusk", "plum")            # the gown's ribs and hoops: dark iron that catches the light
WAX = ("dusk", "plum", "mauve")            # old candle wax (never pale)
HEART_CAGED = ("plum", "wine", "coral")    # the stolen light, banked behind the ribs
HEART_OPEN = ("apricot", "gold", "cream")
BODICE = ("night", "deep", "blue")         # D9: her satin bodice, a step above the iron, cool against the plum floor
LIMB = ("void", "night", "deep")           # D9: thin iron (arms, scrolls): a muted deep top, darker than the features
PANEL_LIT = ("deep", "blue")               # D9: the gown's panel toward the light (fill, its fold)
PANEL_DARK = ("night", "deep")             # D9: the panel away from it

# Arms and sconces: (root, elbow, hand) offsets from (cx, cy), and which is which. Front order matches
# chandelier_damage._FRONT (0 left hoop sconce, 1 right hoop sconce, 2 her left arm, 3 her right arm, 4 left hem
# sconce, 5 right hem sconce); side order matches _SIDE (0 bustle sconce, 1 front sconce, 2 her near arm, 3 the far).
ARMS_FRONT = [
    ((-13.5, 2.5), (-18.0, 4.5), (-21.0, -2.0), "sconce"),
    ((13.5, 2.5), (18.0, 4.5), (21.0, -2.0), "sconce"),
    ((-5.0, -12.0), (-12.0, -9.0), (-19.0, -15.5), "arm"),
    ((5.0, -12.0), (12.0, -9.0), (19.0, -15.5), "arm"),
    ((-17.5, 9.5), (-21.5, 11.5), (-23.5, 5.0), "sconce"),
    ((17.5, 9.5), (21.5, 11.5), (23.5, 5.0), "sconce"),
]
ARMS_SIDE = [
    ((-16.5, 5.0), (-20.5, 7.0), (-22.5, 0.0), "sconce"),
    ((10.0, 4.0), (14.0, 6.0), (17.0, 0.0), "sconce"),
    ((2.0, -11.5), (9.0, -8.5), (16.0, -15.5), "arm"),
    ((-2.0, -11.5), (-9.0, -9.5), (-14.0, -16.5), "arm"),
]


D9 = [True]   # D9 (D9_DANCER.md): the highlight clusters that carry her read once the blue rim is gone; off = D4E


# ------------------------------------------------------------------------------------------------------- helpers
def _hl(cv: Canvas, x: float, y: float, c: str) -> None:
    """D9: recolour a pixel already drawn (a highlight never grows the silhouette)."""
    if D9[0] and cv.get(x, y) is not None:
        cv.put(x, y, c)


def _sheen(cv: Canvas, mask: set, c: str, k: int = 1) -> None:
    """D9: a highlight cluster where a rounded shape faces the light (its top-left edge, k diagonal steps deep)."""
    if not D9[0] or not mask:
        return
    lo = min(x + y for (x, y) in mask)
    for (x, y) in mask:
        if x + y <= lo + k and ((x - 1, y) not in mask or (x, y - 1) not in mask):
            cv.put(x, y, c)


GLOW_STEP = {"void": "night", "night": "dusk", "dusk": "plum"}
WARM_OF = {"deep": "dusk", "blue": "plum"}   # cool sheen warmed where a candle is close


def glow(cv: Canvas, pts, r: float, skip: set = frozenset()) -> None:
    """D9: her own stolen light on her: the dark iron within r of a lit point (a candle's wick, the heart's edge) one
    step warmer, so the parts near her lights read in the dark the way candlelight finds them."""
    if not D9[0] or not pts:
        return
    r2, n2 = r * r, (r * 0.55) ** 2
    hits: dict = {}
    for (px, py) in pts:
        for y in range(int(py - r) - 1, int(py + r) + 2):
            for x in range(int(px - r) - 1, int(px + r) + 2):
                d2 = (x - px) ** 2 + (y - py) ** 2
                if d2 <= r2:
                    hits[(x, y)] = max(hits.get((x, y), 0), 2 if d2 <= n2 else 1)
    for q, k in hits.items():
        if q in skip:
            continue
        c = cv.px.get(q)
        for _ in range(k):
            c = GLOW_STEP.get(c, c) if c in GLOW_STEP else WARM_OF.get(c, c)
        if c != cv.px.get(q) and q in cv.px:
            cv.px[q] = c


def qbez(p0, p1, p2, n: int | None = None) -> list:
    if n is None:
        n = max(2, int(math.dist(p0, p1) + math.dist(p1, p2)) + 1)
    out = []
    for i in range(n + 1):
        t = i / n
        out.append(((1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0],
                    (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]))
    return out


def m_stroke(pts: list, w0: float, w1: float) -> set:
    """A tapered stroke along a polyline: 1 px wide where w < 1.3, else discs of diameter w."""
    out: set = set()
    n = len(pts)
    for i, (x, y) in enumerate(pts):
        w = w0 + (w1 - w0) * i / max(1, n - 1)
        if w < 1.3:
            if i + 1 < n:
                out.update(m_line(x, y, pts[i + 1][0], pts[i + 1][1]))
            else:
                out.add((round(x), round(y)))
        else:
            out |= m_ell(x, y, w * 0.5, w * 0.5)
    return out


def m_heart(hx: float, hy: float, s: float = 1.0) -> set:
    """A wax heart: two lobes and a point."""
    lob = m_ell(hx - 1.9 * s, hy - 1.6 * s, 2.5 * s, 2.4 * s) | m_ell(hx + 1.9 * s, hy - 1.6 * s, 2.5 * s, 2.4 * s)
    return lob | m_poly([(hx - 4.3 * s, hy - 1.0 * s), (hx + 4.3 * s, hy - 1.0 * s), (hx, hy + 4.6 * s)])


# --------------------------------------------------------------------------------------------------------- tiara
def crown(cv: Canvas, cx: float, cy: float, d: str, dent: bool = False, dy: float = 0.0) -> None:
    """Her tiara: a band with four tines, the ring on top the one the chains meet at (the game's hook point). dy: the
    tiara rides down with her bowed head; the ring stays where the chains hold it, a link stretched between."""
    ring_y = round(cy - 22.0) - 4.0
    y = round(cy - 22.0 + dy)
    hw = 4 if d != "side" else 3
    cx = round(cx)
    sk = 2.5 if dent else 0.0   # knocked askew: the band slips down on the right, two tines snapped
    bh = 0.9 if D9[0] else 1.6   # D9: a slimmer band, so her hair shows under it with its sheen
    band = m_poly([(cx - hw, y - sk * 0.3), (cx + hw, y + sk), (cx + hw, y + bh + sk), (cx - hw, y + bh - sk * 0.3)])
    cv.shade(band, IRON, ks=1)
    tines = (-4, -2, 2, 4) if d != "side" else (-3, -1, 2)
    for k, tx in enumerate(tines):
        if dent and k >= len(tines) - 2:
            cv.put(cx + tx, y - 1, "night")          # snapped off at the band
            continue
        h = 1 if abs(tx) >= 3 else 2
        cv.line(cx + tx, y - 1, cx + tx, y - h, "night")
        if D9[0]:   # D9: the tines lit, brightest toward the light
            cv.line(cx + tx, y - 1, cx + tx, y - h, "deep" if tx < 0 else "night")
            cv.put(cx + tx, y - h - 1, "sky" if tx < 0 else "blue")
        else:
            cv.put(cx + tx, y - h - 1, "dusk")
    if D9[0]:   # D9: the tiara reads as a jewel: its band's top lit (mauve toward the light, plum away), a gem at its front
        for x in range(cx - hw, cx + hw + 1):
            if cv.get(x, y) is not None and (x, y) in band:
                cv.put(x, y, "blue" if x < cx - 1 else ("deep" if x < cx + hw - 1 else "night"))
        _hl(cv, cx, y, "stone" if d != "back" else "plum")
        _hl(cv, cx, y + 1, "plum" if d != "back" else "night")
    ring = m_ell(cx, ring_y, 1.7, 1.7) - m_ell(cx, ring_y, 0.6, 0.6)
    cv.shade(ring, IRON, ks=1)
    _hl(cv, cx - 1, ring_y - 1, "blue")
    for yy in range(int(ring_y) + 2, y):
        cv.put(cx, yy, "night" if (yy - ring_y) % 2 else "dusk")
    if d != "back":
        cv.put(cx - hw + 1, y, "stone")               # the one glint on the tiara


# ------------------------------------------------------------------------------------------------------ the head
def _eye(cv: Canvas, x: int, y: int, eyes: str, look: int) -> None:
    """Heavy-lidded and cold. eyes: rest (half-lidded) | wide | narrow | shut | dim."""
    if eyes == "shut":
        cv.put(x, y, "night")
        cv.put(x + 1, y, "night")
        return
    cv.put(x, y, "void")
    cv.put(x + 1, y, "void")
    px = x + (1 if look > 0 else 0)
    if eyes == "wide":
        cv.put(x, y - 1, "void")
        cv.put(x + 1, y - 1, "void")
        cv.put(px, y - 1, "cream")
        cv.put(px, y, "ice")
    elif eyes == "dim":
        cv.put(px, y, "deep")
    else:
        cv.put(px, y, "ice")
        cv.line(x, y - 1, x + 1, y - 1, "plum" if eyes == "rest" else "dusk")   # the lid, low and bored


def _locks(cv: Canvas, cx: int, t: int, loose: int, side: bool = False) -> None:
    """Her hair coming down as the fight goes on: one lock at loose 1, both at 2 (iron strands to the shoulder)."""
    sides = ((-1,) if loose == 1 else (-1, 1)) if not side else (-1,)
    for s_ in sides:
        x0 = cx + s_ * (4 if not side else 3)
        for k in range(6):
            cv.put(x0 + s_ * (k // 3), t + 2 + k, "night" if k % 2 else "dusk")
        cv.put(x0 + s_ * 2, t + 8, "night")


def head_front(cv: Canvas, cx: float, cy: float, eyes: str = "rest", look: int = 0, mouth: float = 0.0,
               dy: float = 0.0, back: bool = False, loose: int = 0) -> set:
    """A tiny head under the tiara: hair swept up in iron, a small proud face, a beauty mark, a chain choker."""
    cx = round(cx)
    t = round(cy - 20.5 + dy)
    hair = m_ell(cx, t + 2.2, 3.9, 2.4) | m_ell(cx, t - 0.2, 1.8, 1.4)   # swept up, a knot under the tiara
    cv.shade(hair, IRON, ks=1)
    cv.put(cx - 2, t + 1, "dusk")
    for (x, y, c) in ((cx - 3, t + 2, "blue"), (cx - 3, t + 1, "blue"), (cx - 2, t + 1, "sky"), (cx - 1, t + 1, "blue"),
                      (cx - 2, t, "blue"), (cx - 1, t - 1, "blue"), (cx, t - 1, "deep")):
        _hl(cv, x, y, c)                                # D9: the sheen on her swept-up hair and its knot
    if loose:
        _locks(cv, cx, t, loose)
    if back:   # the bun at the back of her head, pinned
        bun = m_ell(cx, t + 4.5, 2.6, 2.0)
        cv.shade(bun, IRON, ks=1)
        cv.put(cx - 1, t + 3, "dusk")
        _sheen(cv, bun, "blue", k=2)
        _sheen(cv, bun, "sky")
        cv.put(cx + 2, t + 4, "stone")
        _choker(cv, cx, t + 7, back=True)
        return set()
    m = m_poly([(cx - 2.8, t + 2.0), (cx + 2.8, t + 2.0), (cx + 3.2, t + 4.2), (cx + 0.8, t + 7.2), (cx - 0.8, t + 7.2),
                (cx - 3.2, t + 4.2)])
    cv.shade(m, FACE, ks=1)
    if D9[0]:   # D9: her face modelled by the light: the half toward it mauve, the other plum, the jaw dusk
        for (x, y) in m:
            if x < cx and cv.get(x, y) == "plum" and y <= t + 6:
                cv.put(x, y, "mauve")
    if D9[0]:   # D9: the forehead under the tiara lit only toward the light; the hair at her temple has a sheen
        for x in range(cx, cx + 4):
            _hl(cv, x, t + 2, "plum")
        _hl(cv, cx - 4, t + 2, "blue")
    cv.line(cx - 2, t + 3, cx - 1, t + 3, "mauve")    # the brow, lit on the left
    _eye(cv, cx - 2, t + 4, eyes, look)
    _eye(cv, cx + 1, t + 4, eyes, look)
    if mouth > 0.3:
        cv.line(cx - 1, t + 6, cx, t + 6, "void")
        cv.put(cx - 1, t + 7, "void")
        cv.put(cx, t + 7, "wine")
    else:
        cv.line(cx - 1, t + 6, cx, t + 6, "void")       # a small mouth, one corner up
        cv.put(cx + 1, t + 5, "night")
        _hl(cv, cx - 1, t + 6, "wine")                  # D9: rouged lips, pursed
        _hl(cv, cx, t + 6, "plum")
    _hl(cv, cx - 2, t + 5, "stone")                     # D9: the lit cheekbone, her face's one glint (v16)
    _hl(cv, cx - 3, t + 5, "mauve")
    cv.put(cx + 2, t + 5, "void")                       # the beauty mark
    _choker(cv, cx, t + 8)
    return m


def head_side(cv: Canvas, cx: float, cy: float, eyes: str = "rest", look: int = 0, mouth: float = 0.0,
              dy: float = 0.0, loose: int = 0) -> set:
    """In profile (facing right): chin up, a small sharp nose, the hair knotted behind."""
    cx = round(cx)
    t = round(cy - 20.5 + dy)
    hair = m_ell(cx - 0.5, t + 2.0, 3.8, 2.8) | m_ell(cx - 3.0, t + 4.0, 2.2, 1.8)
    cv.shade(hair, IRON, ks=1)
    for (x, y, c) in ((cx - 2, t + 1, "blue"), (cx - 1, t, "sky"), (cx, t, "blue"), (cx - 3, t + 1, "blue"),
                      (cx - 4, t + 3, "blue"), (cx - 5, t + 4, "blue")):
        _hl(cv, x, y, c)                                # D9: the sheen over her crown and on the knot
    if loose:
        _locks(cv, cx - 1, t + 1, loose, side=True)
    m = m_poly([(cx, t + 2.5), (cx + 3, t + 2.5), (cx + 3.5, t + 4), (cx + 5, t + 5.2), (cx + 3.5, t + 5.6),
                (cx + 3.5, t + 6.4), (cx + 2, t + 7.4), (cx, t + 7)])
    cv.shade(m, FACE, ks=1)
    cv.put(cx + 2, t + 3, "mauve")
    if eyes == "shut":
        cv.put(cx + 2, t + 4, "night")
    else:
        cv.put(cx + 2, t + 4, "void")
        cv.put(cx + 3, t + 4, "deep" if eyes == "dim" else ("cream" if eyes == "wide" else "ice"))
        if eyes in ("rest", "narrow"):
            cv.put(cx + 2, t + 3, "plum")
            cv.put(cx + 3, t + 3, "dusk")
    cv.put(cx + 3, t + 6, "void" if mouth > 0.3 else ("wine" if D9[0] else "night"))
    _hl(cv, cx + 1, t + 5, "stone")                     # D9: the lit cheekbone, her face's one glint (v16)
    _hl(cv, cx + 1, t + 4, "mauve")
    _choker(cv, cx + 1, t + 8, side=True)
    return m


def _choker(cv: Canvas, x: int, y: int, back: bool = False, side: bool = False) -> None:
    """The neck, and her choker: chain links, a drop on a pin at the front."""
    cv.put(x, y - 0.5, "night")
    w = (-1, 0, 1) if not side else (-1, 0)
    for k, dx in enumerate(w):
        cv.put(x + dx, y, "mauve" if k % 2 == 0 else "void")
    if not back:
        cv.put(x + (1 if side else 0), y + 1, "stone")


# ------------------------------------------------------------------------------------------------ bodice and gown
def bodice(cv: Canvas, cx: float, cy: float, d: str, dy: float = 0.0) -> None:
    """A laced bodice to a wasp waist, small puffed sleeves on the shoulders. D9: the bodice is satin a step above the
    iron (night, dusk, a plum lit edge) so its lacing and sleeves read; the D4E iron when D9 is off."""
    y0 = cy - 12.0 + dy
    ramp = BODICE if D9[0] else IRON
    if d == "side":
        m = m_poly([(cx - 2.5, y0), (cx + 2.5, y0), (cx + 3.2, y0 + 2.0), (cx + 1.6, y0 + 4.5), (cx - 1.6, y0 + 4.5)])
        cv.shade(m, ramp, ks=1)
        puff = m_ell(cx, y0 + 0.5, 1.8, 1.4)
        cv.shade(puff, ramp, ks=1)
        _sheen(cv, puff, "blue", k=2)                   # D9: the puffed sleeve's crown
        _sheen(cv, puff, "sky")
        _hl(cv, cx + 2, y0 + 2, "plum")                 # the bust's curve
        _hl(cv, cx + 1, y0 + 3, "void")                 # the waist pinched in under it
        return
    m = m_poly([(cx - 4.5, y0), (cx + 4.5, y0), (cx + 2.0, y0 + 4.5), (cx - 2.0, y0 + 4.5)])
    cv.shade(m, ramp, ks=1)
    for s in (-1, 1):
        puff = m_ell(cx + s * 4.6, y0 + 0.3, 1.8, 1.5)
        cv.shade(puff, ramp, ks=1)
        _sheen(cv, puff, "blue" if s < 0 else "deep", k=2)   # D9: the puffed sleeves: a lit plane, a glint
        if s < 0:
            _sheen(cv, puff, "sky")
    if d == "back":   # crossed lacing down her back
        for k in range(3):
            cv.put(cx - 1, y0 + 1 + k, "mauve" if k % 2 == 0 else "plum")
            cv.put(cx + 1, y0 + 1 + k, "plum" if k % 2 == 0 else "mauve")
    elif not D9[0]:
        for k in range(4):
            cv.put(cx, y0 + 1 + k, "mauve" if k % 2 == 0 else "void")
    else:   # D9: the satin in two clean planes (lit left, shadow right), the lacing a quiet line down the middle
        for (x, y) in m:
            if cv.get(x, y) == "deep" and x > cx:
                cv.put(x, y, "night")
            elif cv.get(x, y) == "deep" and x < cx - 1 and y < y0 + 2.5:
                cv.put(x, y, "blue")
        for k in range(4):
            cv.put(cx, y0 + 1 + k, "mauve" if k == 0 else ("plum" if k % 2 else "dusk"))


def _hoop(cv: Canvas, cx: float, y: float, rx: float, ry: float, front: bool) -> set:
    """One hoop of the skirt, seen from a little above: the near half bright iron, the far half dark."""
    out: set = set()
    n = max(24, int(rx * 4))
    for i in range(n + 1):
        a = math.pi * i / n if front else math.pi + math.pi * i / n
        x, yy = cx + math.cos(a) * rx, y + math.sin(a) * ry
        out.add((round(x), round(yy)))
    if front and D9[0]:   # D9: one glint where the hoop turns toward the light
        lo = min(out, key=lambda q: q[0] + q[1] * 0.0)
        glint = (lo[0] + 2, max(yy for (xx, yy) in out if xx == lo[0] + 2) if any(xx == lo[0] + 2 for (xx, _) in out) else lo[1])
    else:
        glint = None
    for (x, yy) in out:
        if front:
            if D9[0]:   # D9: the hoop's lit run shorter (a glint toward the light, not a contour line)
                cv.put(x, yy, "blue" if x < cx - rx * 0.45 else ("deep" if x < cx + rx * 0.2 else "night"))
            else:
                cv.put(x, yy, "plum" if x < cx - rx * 0.4 else ("dusk" if x < cx + rx * 0.5 else "night"))
            if x < cx + rx * 0.6:
                cv.put(x, yy + 1, "night")
            if glint is not None and (x, yy) == glint:
                cv.put(x, yy, "sky")
        elif cv.get(x, yy) is not None:
            cv.put(x, yy, "night")

    return out


HOOPS = [(3.5, 13.0, 2.0), (9.5, 18.0, 2.8)]   # (y, rx, ry) from the waist down


def skirt_front(cv: Canvas, cx: float, cy: float, spread: float, core_open: bool, beat: float, split: bool,
                back: bool = False, dy: float = 0.0, flare: float = 0.0) -> set:
    """Her hoop skirt: the cage. Ribs fan from the waist through three hoops; the wax heart hangs inside it, behind
    the two inner ribs (spread: 0 caged .. 1 parted wide, the heart open)."""
    wy = cy - 8.0 + dy
    hoops = [(cy + y + dy, rx + flare * (k + 1) * 0.6, ry) for k, (y, rx, ry) in enumerate(HOOPS)]
    by0, brx0, bry0 = hoops[-1]
    side_r = qbez((cx + 2.5, wy), (cx + brx0 * 0.45, cy - 1.0 + dy), (cx + brx0, by0), 10)
    hem = [(cx + math.cos(math.pi * i / 10) * brx0, by0 + math.sin(math.pi * i / 10) * bry0) for i in range(11)]
    bell = m_poly(side_r + hem + [(2 * cx - x, y) for (x, y) in reversed(side_r)])
    cv.fill(bell, "void")
    if D9[0]:   # D9: an open-fronted gown: fabric (night) round a dark cage (void) at its middle where the heart hangs;
        # the panel toward the light dusk with a fold, the far panel night with a dusk fold
        outer = [(2 * cx - x, y) for (x, y) in side_r]
        mid = qbez((cx - 1.5, wy), (cx - 8.0, cy + 1.0 + dy), (cx - 10.5, by0 + 2.0), 10)
        cv.fill(bell, "night")
        cv.fill(m_poly(mid + [(2 * cx - x, y) for (x, y) in reversed(mid)]) & bell, "void")
        _lit_panel(cv, bell, outer, mid, [(y, rx, ry) for (y, rx, ry) in hoops], cx)
        mid_r = [(2 * cx - x, y) for (x, y) in mid]
        _lit_panel(cv, bell, [(2 * cx - x, y) for (x, y) in outer], mid_r, [(y, rx, ry) for (y, rx, ry) in hoops], cx,
                   PANEL_DARK)
    for (y, rx, ry) in hoops:
        _hoop(cv, cx, y, rx, ry, front=False)
    keep: set = set()
    if back:
        cv.fill(m_heart(cx, cy - 3.0 + dy, 0.8), "plum")
    else:
        keep = heart(cv, cx, cy - 3.0 + dy, core_open, beat * 1.2)
    by = hoops[-1][0]
    brx = hoops[-1][1]
    for s in (-1, 1):
        if split and s == 1:   # a rib snapped: the heart's glow in the gap
            _rib(cv, (cx + s * 2.5, wy), (cx + s * brx * 0.85, cy - 2.0 + dy), (cx + s * brx * 0.9, cy + 1.0 + dy), 1.6)
            _rib(cv, (cx + s * brx * 0.97, cy + 5.0 + dy), (cx + s * brx, cy + 7.0 + dy), (cx + s * brx, by), 1.6)
            cv.put(cx + s * round(brx * 0.92), round(cy + 3.0 + dy), "coral")
            cv.put(cx + s * round(brx * 0.92), round(cy + 4.0 + dy), "wine")
        else:
            _rib(cv, (cx + s * 2.5, wy), (cx + s * brx * 0.45, cy - 1.0 + dy), (cx + s * brx, by), 1.6)
        _rib(cv, (cx + s * 1.5, wy), (cx + s * 8.0, cy + 1.0 + dy), (cx + s * 10.5, by + 2.0), 1.3)
        if not back:
            ix = 2.2 + (8.5 - 2.2) * spread   # caged: the two inner ribs cross the heart itself
            _rib(cv, (cx + s * 1.0, wy), (cx + s * ix, cy - 3.0 + dy), (cx + s * (3.5 + 3.0 * spread), by + 2.6), 1.0)
    if back:
        for y in range(round(wy), round(by + 2)):
            cv.put(cx, y, "dusk" if y % 3 else "plum")
    for k, (y, rx, ry) in enumerate(hoops):
        _hoop(cv, cx, y, rx, ry, front=True)
        if split and k == len(hoops) - 1:   # the hem's hoop snapped on the right: its end sags, the lace torn off
            sx_ = -1 if back else 1
            for i in range(7):
                x = cx + sx_ * (rx - 6 + i)
                yy = y + ry * 0.55 + (i * 0.45)
                for dyy in (-1, 0, 1, 2):
                    if cv.get(x, yy + dyy) in ("plum", "dusk", "night", "mauve"):
                        cv.put(x, yy + dyy, "void")
                cv.put(x, yy + 1.5, "night" if i % 2 else "dusk")
    if split:   # the snapped rib bent out past the hem
        sx_ = -1 if back else 1
        cv.line(cx + sx_ * (brx0 - 1), by0 - 2, cx + sx_ * (brx0 + 3), by0 + 1, "dusk")
        cv.put(cx + sx_ * (brx0 + 3), by0 + 1, "night")
    if split and not back:   # the heart's glow through the gap the split rib left
        gx = round(cx + brx0 * 0.62)
        for (xx, yy, c) in ((gx, by0 - 5, "wine"), (gx, by0 - 4, "coral"), (gx - 1, by0 - 4, "coral"), (gx, by0 - 3, "coral"),
                            (gx - 1, by0 - 3, "wine"), (gx + 1, by0 - 4, "wine")):
            cv.put(xx, yy, c)
    if not back:
        _swag(cv, cx, hoops[0][0] + 1.0, hoops[0][1] - 1.0, 3.5)
    return keep


def _lit_panel(cv: Canvas, bell: set, outer: list, inner: list, hoops: list, cx: float,
               cols: tuple = PANEL_LIT) -> None:
    """D9: a side panel of her open-fronted gown (fabric; the middle stays the dark cage round her heart): a fill, a
    fold down its middle lit near the waist, the fabric pulled taut over each hoop in a short dash just above it."""
    panel = m_poly(outer + list(reversed(inner))) & bell
    if not panel:
        return
    fill, fold = cols
    cv.fill(panel, fill)
    by_row: dict = {}
    for (x, y) in panel:
        by_row.setdefault(y, []).append(x)
    rows = sorted(by_row)
    for i, y in enumerate(rows[: max(2, len(rows) * 3 // 4)]):
        xr = sorted(by_row[y])
        xm = xr[len(xr) // 2]
        lit = fold == "blue"
        cv.put(xm, y, ("sky" if lit else "blue") if i < (2 if lit else 1) else fold)
        if i < len(rows) // 2 and len(xr) >= 4:
            cv.put(xm - 1, y, fold)
        if lit and len(xr) >= 3 and i < len(rows) * 2 // 3:   # the bell's flank toward the light: a soft sheen
            cv.put(xr[1], y, "blue")
        if len(xr) >= 3:   # the fabric turns away into shadow at the panel's inner edge
            cv.put(xr[-1], y, SHADE_OF.get(fill, fill))
    xs = sorted({x for (x, _y) in panel})
    for k, (y, rx, ry) in enumerate(hoops):
        cs = [x for x in xs if abs(x - cx) < rx - 0.5]
        if not cs:
            continue
        mid = cs[len(cs) // 2]
        for j, x in enumerate((mid - 1, mid, mid + 1)):
            u = max(0.0, 1.0 - ((x - cx) / rx) ** 2)
            hy = round(y + ry * math.sqrt(u)) - 1
            if (x, hy) in panel:
                cv.put(x, hy, ("sky" if (fold == "blue" and k == 0 and j == 0) else fold) if j < 2 else fill)


SHADE_OF = {"dusk": "night", "night": "void", "plum": "dusk", "deep": "night"}


def _swag(cv: Canvas, cx: float, y: float, rx: float, sag: float) -> None:
    """A garland of dark beads looped across the skirt between its hoop's sides (a chandelier's swag, her gown's
    trim): a glint on every third bead."""
    n = int(rx * 2)
    for i in range(n + 1):
        t = i / n
        x = cx - rx + 2 * rx * t
        yy = y + math.sin(t * math.pi) * sag
        if D9[0]:   # D9: crystal beads that catch the candlelight, brightest toward the light, a drop hung under each
            c = ("stone" if t < 0.3 else ("sky" if t < 0.75 else "blue")) if i % 3 == 1 else ("deep" if i % 2 else "night")
            if i % 3 == 1 and (0.05 < t < 0.32 or 0.68 < t < 0.95):   # over the side panels only (never a row of
                cv.put(x, yy + 1, "blue" if t < 0.5 else "deep")          # teeth across the cage)
        else:
            c = "mauve" if i % 3 == 1 and t < 0.6 else ("dusk" if i % 2 else "night")
        cv.put(x, yy, c)


def skirt_side(cv: Canvas, cx: float, cy: float, spread: float, core_open: bool, beat: float, split: bool,
               dy: float = 0.0, flare: float = 0.0) -> set:
    """In profile: the skirt's front falls fairly straight, its back swells into a bustle; the hoops seen edge-on."""
    wy = cy - 8.0 + dy
    by = cy + 9.0 + dy
    fr = 9.5 + flare
    bk = 15.5 + flare
    bell = m_poly([(cx - 2.0, wy), (cx + 2.0, wy), (cx + 6.0, cy - 2.0 + dy), (cx + fr, by), (cx + fr - 2.0, by + 2.0),
                   (cx - bk + 3.0, by + 2.0), (cx - bk, by), (cx - bk + 1.0, cy + 1.0 + dy), (cx - 8.0, cy - 4.0 + dy)])
    cv.fill(bell, "void")
    if D9[0]:   # D9: the gown's fabric night, the cage round the heart void, the bustle's panel facing the light
        outer = qbez((cx - 2.0, wy), (cx - 12.0, cy - 2.0 + dy), (cx - bk, by), 10)
        inner = qbez((cx - 1.0, wy), (cx - 7.0, cy + 0.0 + dy), (cx - 8.5, by + 2.0), 10)
        cv.fill(bell, "night")
        front = qbez((cx + 2.0, wy), (cx + 6.5, cy - 2.0 + dy), (cx + fr, by), 10)
        cv.fill(m_poly(inner + list(reversed(front))) & bell, "void")
        _lit_panel(cv, bell, outer, inner, [(cy + y + dy, rx + 2.0, 0.0) for (y, rx, ry) in HOOPS], cx - 6.0)
    keep = heart(cv, cx + 1.0, cy - 3.0 + dy, core_open, beat * 0.9)
    _rib(cv, (cx - 2.0, wy), (cx - 12.0, cy - 2.0 + dy), (cx - bk, by), 1.6)              # the bustle's ribs
    _rib(cv, (cx - 1.0, wy), (cx - 7.0, cy + 0.0 + dy), (cx - 8.5, by + 2.0), 1.3)
    if split:
        _rib(cv, (cx + 2.0, wy), (cx + 6.0, cy - 2.0 + dy), (cx + 7.5, cy + 1.5 + dy), 1.6)
        cv.put(cx + 8, cy + 3 + dy, "coral")
    else:
        _rib(cv, (cx + 2.0, wy), (cx + 6.5, cy - 2.0 + dy), (cx + fr, by), 1.6)
    ox = 2.4 + (8.0 - 2.4) * spread
    _rib(cv, (cx + 1.0, wy), (cx + ox, cy - 3.0 + dy), (cx + 4.0 + 2.0 * spread, by + 2.0), 1.0)
    for k, (y, rx, ry) in enumerate(HOOPS):   # the hoops edge-on: a line front to back, a bright near end
        yy = cy + y + dy
        x0 = cx - (rx + 2.0 + k * 0.5) - flare * 0.5
        x1 = cx + (rx * 0.62) + flare * 0.5
        cv.line(x0, yy, x1, yy, "night")
        cv.put(x1, yy, "dusk")
        cv.put(x0, yy, "dusk")
    # the bow at the small of her back
    bw = m_ell(cx - 4.0, wy + 1.0, 2.2, 1.5) | m_ell(cx - 7.0, wy + 0.5, 2.0, 1.6)
    cv.shade(bw, IRON, ks=1)
    _sheen(cv, m_ell(cx - 7.0, wy + 0.5, 2.0, 1.6), "blue", k=2)   # D9: the bow's loop catches the light
    _hl(cv, cx - 4, wy, "dusk")
    cv.line(cx - 5, wy + 2, cx - 8, wy + 6, "night")
    return keep


def bow_back(cv: Canvas, cx: float, cy: float, dy: float = 0.0) -> None:
    """From behind: the big iron bow at her waist, its tails down the skirt."""
    wy = round(cy - 8.0 + dy)
    for s in (-1, 1):
        loop = m_ell(cx + s * 3.6, wy, 3.0, 1.9)
        cv.shade(loop, IRON, ks=1)
        _sheen(cv, loop, "blue" if s < 0 else "deep", k=2)   # D9: satin loops, the lit one blue
        cv.put(cx + s * 3, wy, "void")
        cv.line(cx + s * 1, wy + 1, cx + s * 3, wy + 7, "night")
        cv.put(cx + s * 3, wy + 7, "dusk")
    cv.shade(m_ell(cx, wy, 1.4, 1.4), IRON, ks=1)


HEART_BLAZE = [False]   # D4J `drink`: the heart at its brightest, full of every light in the room (gold and cream)


def heart(cv: Canvas, hx: float, hy: float, open_: bool, beat: float = 1.0) -> set:
    m = m_heart(hx, hy, beat)
    if D9[0]:   # D9: the banked heart lights the cage round it a little (the ribs and the dark inside), more when open
        edge = [q for q in m if any(n not in m for n in ((q[0] + 1, q[1]), (q[0] - 1, q[1]), (q[0], q[1] + 1), (q[0], q[1] - 1)))]
        glow(cv, edge, 3.2 if open_ or HEART_BLAZE[0] else 2.2, skip=m)
    cv.shade(m, ("gold", "cream", "cream") if HEART_BLAZE[0] else (HEART_OPEN if open_ else HEART_CAGED), ks=1)
    if not open_:   # banked, but alive: a coral core behind the bars
        for (x, y) in ((hx - 1, hy - 1), (hx, hy - 1), (hx - 1, hy), (hx, hy + 1)):
            cv.put(x, y, "coral")
    cv.put(hx - 2, hy - 2, "cream" if open_ else "coral")
    if open_:
        cv.put(hx - 1, hy - 2, "cream")
    return m


def _rib(cv: Canvas, p0, p1, p2, w: float) -> set:
    m = m_stroke(qbez(p0, p1, p2), w, max(1.0, w - 0.4))
    cv.shade(m, RIB if w >= 1.3 else IRON, ks=1)
    return m


def feet(cv: Canvas, cx: float, cy: float, d: str, dy: float = 0.0, kick: float = 0.0, gone: bool = False) -> None:
    """Two little pointed shoes dangling under the hem, never on the floor (en pointe)."""
    y = cy + 11.0 + dy
    if gone:
        cv.put(cx - 1, y, "night")
        return
    xs = (-2.0, 2.0) if d != "side" else (-1.0, 1.5)
    for k, x in enumerate(xs):
        kk = kick if k == 0 else -kick
        fx = cx + x + kk
        cv.line(fx, y, fx, y + 2, "night")
        cv.put(fx, y + 3, "dusk" if k == 0 else "night")
        cv.put(fx, y, "dusk")


# ---------------------------------------------------------------------------------------- arms, sconces, candles
def arm(cv: Canvas, sh, el, hd, stub: bool = False, kind: str = "arm") -> None:
    """kind arm: a dancer's long thin arm, a sagging elbow, a long glove to the hand. kind sconce: an iron scroll
    off a hoop of her skirt, curled at its root. stub: broken off half way."""
    w0, w1 = (1.6, 1.3) if kind == "arm" else (1.8, 1.4)
    limb = LIMB if D9[0] else IRON   # D9: the thin iron's lit line muted to deep (the blue read as an outline)
    upper = m_stroke(qbez(sh, ((sh[0] + el[0]) * 0.5, max(sh[1], el[1]) + 1.0), el), w0, w1)
    cv.shade(upper, limb, ks=1)
    if stub:
        jag = (el[0] + (hd[0] - el[0]) * 0.2, el[1] + (hd[1] - el[1]) * 0.2)
        cv.fill(m_stroke([el, jag], 1.4, 1.2), "night")
        cv.put(jag[0], jag[1], "dusk")
        return
    fore = m_stroke(qbez(el, ((el[0] + hd[0]) * 0.5 + (1.0 if hd[0] > el[0] else -1.0), (el[1] + hd[1]) * 0.5), hd), 1.4, 1.2)
    cv.shade(fore, limb, ks=1)
    if D9[0] and kind == "arm":   # D9: her long evening gloves: a plum cuff below the elbow, a sheen down the forearm
        pts = qbez(el, ((el[0] + hd[0]) * 0.5 + (1.0 if hd[0] > el[0] else -1.0), (el[1] + hd[1]) * 0.5), hd)
        for i, (x, y) in enumerate(pts):
            u = i / max(1, len(pts) - 1)
            if 0.1 <= u <= 0.24:
                _hl(cv, x, y - 1, "blue")
                _hl(cv, x, y, "deep")
            elif 0.5 <= u <= 0.62:
                _hl(cv, x, y - 1, "dusk")
    if kind == "sconce":   # the scroll's curl at its root
        s = 1 if hd[0] > sh[0] else -1
        cv.put(sh[0] + s, sh[1] + 2, "night")
        cv.put(sh[0], sh[1] + 2, "dusk")
        _hl(cv, el[0], el[1], "dusk")                   # D9: the scroll's elbow catches the light
    else:
        cv.put(el[0], el[1], "blue" if D9[0] else "dusk")   # the elbow catches the light


def hand_candle(cv: Canvas, hx: float, hy: float, h: int, lit: bool, wax_drip: bool = True,
                kind: str = "sconce") -> tuple[float, float] | None:
    """A stub of old wax in a sconce's drip pan, or pinched in her fingers. Returns the wick's tip if lit."""
    hx, hy = round(hx), round(hy)
    if kind == "arm":   # her hand: thin fingers pinched round the candle's foot
        cv.put(hx - 2, hy, "dusk")
        cv.put(hx + 1, hy, "night")
        cv.put(hx - 1, hy + 1, "night")
        cv.put(hx, hy + 1, "night")
    else:
        cup = m_poly([(hx - 2.5, hy), (hx + 2.5, hy), (hx + 1.5, hy + 1.6), (hx - 1.5, hy + 1.6)])
        cv.shade(cup, IRON, ks=1)
    for x in range(hx - 1, hx + 1):
        for y in range(hy - h, hy):
            cv.put(x, y, "plum" if x == hx - 1 else "dusk")
    cv.put(hx - 1, hy - h, "mauve")
    if wax_drip:
        cv.put(hx - 2, hy - h + 1, "stone")             # a run of old wax down its side
        cv.put(hx - 2, hy - h + 2, "plum")
    if kind != "arm":   # the drip pan's lip
        cv.put(hx - 3, hy, "dusk")
        cv.put(hx + 2, hy - 1, "night")
    if lit:
        return (hx - 0.5, hy - h - 1)
    cv.put(hx - 1, hy - h - 1, "night")                 # out: a black wick
    return None


def flame(fx: Canvas, x: float, y: float, hot: bool, lean: float) -> None:
    """Its stolen light on a wick: small and steady; on a tell it flares tall and hot."""
    rows = ([("coral", "apricot", "coral"), ("apricot", "gold", "apricot"), ("gold", "cream", "gold"), ("gold", "cream"),
             ("apricot", "gold"), ("gold",), ("cream",)]
            if hot else [("wine", "coral"), ("coral", "apricot"), ("apricot",), ("gold",)])
    for k, row in enumerate(rows):
        off = round(lean * k / 3.0)
        x0 = round(x) - (len(row) // 2) + off
        for i, c in enumerate(row):
            fx.put(x0 + i, round(y) - k, c)
