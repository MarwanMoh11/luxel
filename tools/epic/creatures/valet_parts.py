#!/usr/bin/env python3
"""The Clockwork Valet's parts (D4E, 2026-12-04): a pose, the canvas and every piece of him, drawn small and clean.

A house servant who is slightly wrong: a wasp-waisted livery tailcoat with the chest held stiffly out, shoulders too
broad, and a head too small for them on a neck that is a stack of brass collars, so it can tick round like a clock
hand. His face is a black-brass mask a step lighter than the coat (as the Curfew Keeper's bell): a painted servant's
moustache, a closed painted eye, and one cold monocle. He carries two pewter trays as shields, a napkin over his left
wrist, and the light he stole is the winding key in his back: banked (wine and coral) while he serves, burning (gold and
cream) when it really turns. The colours are the Keeper's (tools/epic/creatures/curfew_keeper.py): body in void and
night, a moon-blue rim on the lit edge (warden_parts.rim), stone only as 1 px accents, one warm light.
Frame 80x82, anchor (40, 68) (unchanged). Front, back, side (faces right).
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass, field, replace
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from warden_parts import Canvas, m_ell, m_poly  # noqa: E402
from d9_inward import STEP_COOL, inward_rim, outline  # noqa: E402  (D9: the lit edge moved inward)

FW, FH = 80, 82
HEAD_K = 1.0                              # head size (concept B only; the sheet is always 1.0)
AX, AY = 40, 68

COAT = ("void", "night", "dusk")          # the livery: the darkest cloth; D9: a dusk lit edge (was deep blue)
VEST = ("dusk", "plum", "mauve")          # the waistcoat between the lapels (D9: a step up: the butler's front leads)
FACE = ("dusk", "plum", "mauve")          # the black-brass mask: the lighter mass (as the Keeper's bell)
NECK = ("void", "dusk", "plum")           # the brass collars of the neck
GLOVE = ("plum", "mauve", "mauve")        # a servant's gloves (D9: a step up): the hands lead the eye to the trays
TRAY = ("night", "dusk", "mauve")         # dark pewter; its lit edge one ice line (the thing that turns hits)
HAT = ("void", "night", "dusk")            # D9: the silk catches the light inside the crown, not on its edge
SPAT = ("night", "dusk", "plum")
KEY_DIM = ("wine", "coral", "apricot")    # the stolen light, banked
KEY_WARM = ("coral", "apricot", "gold")   # turning toward a light
KEY_HOT = ("apricot", "gold", "cream")    # unwinding: it burns
KEY_SPENT = ("night", "plum", "mauve")    # D11 DEATHWAIT: gone out, the body's own metal (stumble, kneel_fix: his death)


@dataclass
class Pose:
    d: str = "front"           # front | back | side (faces right)
    dmg: int = 0               # 0..3 damage state
    bob: float = 0.0           # whole figure down (+)
    lean: float = 0.0          # side: upper body forward (+) px
    bow: float = 0.0           # 0..1 the upper body bends toward the facing (a servant's bow)
    pitch: float = 0.0         # degrees the upper body turns about the hips (side: + = forward), legs stay
    head_turn: int = 0         # -1, 0, 1: the head ticked round (front: the face slides; side: tilted)
    head_tilt: float = 0.0     # degrees
    head_dy: float = 0.0
    eye: str = "cold"          # cold | flare | wince | shut
    trays: str = "guard"       # guard | up | out | swept | high | low | down | flung (his right hand: the throwing one)
    trays_l: str = ""          # his left hand's tray when it differs ("" = the same)
    key_flare: bool = False    # the tell: he winds himself and the banked key flares (a gold glint, a cream spark)
    tray_ang: float = 0.0      # extra tray rotation (deg)
    tray_dx: float = 0.0       # trays pushed along the facing (px)
    tray_dy: float = 0.0
    key_spin: float = 0.0      # degrees
    key_heat: int = 0          # 0 banked, 1 warm (turning to a light), 2 hot (unwinding), 3 spent (gone out)
    hat_lift: float = 0.0
    hat_tilt: float = 0.0
    stride: float = 0.0        # -1..1 legs
    reach: float = 0.0         # px legs thrown apart (the lunge's stride)
    knees: float = 0.0         # 0..1 knees give (wound down)
    rock: float = 0.0          # degrees the whole toy tips about its feet (the wind-up walk: never a knee bend)
    feet: tuple = ()           # D4H walk: ((dx, dy, lift) far/left foot, (dx, dy, lift) near/right foot); () = stride
    tails: float = 0.0         # coat tails swing (px, + = back)
    duster: float = -999.0     # the feather duster's angle (deg); -999 = not out
    smear: str = ""            # "" | lunge | serve | salute | commit (the move's own mark)
    smear_k: float = 0.0
    glint: int = 0             # 0..2 the tell's glint on the monocle
    extra: dict = field(default_factory=dict)


def with_(p: Pose, **kw) -> Pose:
    return replace(p, **kw)


class VCanvas(Canvas):
    """A Canvas that remembers its lit pixels (eye, key, the hole's glow): never rimmed or recoloured."""

    def __init__(self, w: int = FW, h: int = FH):
        super().__init__(w, h)
        self.keep: set = set()

    def lit(self, x, y, c) -> None:
        x, y = round(x), round(y)
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[(x, y)] = c
            self.keep.add((x, y))

    def lit_fill(self, mask, c) -> None:
        for (x, y) in mask:
            self.lit(x, y, c)

    def over(self, other: "VCanvas") -> None:
        for k, c in other.px.items():
            self.px[k] = c
            if k in other.keep:
                self.keep.add(k)
            else:
                self.keep.discard(k)


def rotated(src: VCanvas, px: float, py: float, deg: float) -> VCanvas:
    """Nearest-neighbour rotation about (px, py) (screen degrees, + = clockwise)."""
    if abs(deg) < 0.01:
        return src
    out = VCanvas(src.w, src.h)
    if not src.px:
        return out
    a = math.radians(deg)
    ca, sa = math.cos(a), math.sin(a)
    xs = [x for (x, _) in src.px]
    ys = [y for (_, y) in src.px]
    r = math.hypot(max(abs(min(xs) - px), abs(max(xs) - px)) + 2, max(abs(min(ys) - py), abs(max(ys) - py)) + 2)
    for y in range(max(0, int(py - r)), min(src.h, int(py + r) + 1)):
        for x in range(max(0, int(px - r)), min(src.w, int(px + r) + 1)):
            dx, dy = x + 0.5 - px, y + 0.5 - py
            sx = ca * dx + sa * dy + px
            sy = -sa * dx + ca * dy + py
            k = (math.floor(sx), math.floor(sy))
            c = src.px.get(k)
            if c is not None:
                out.px[(x, y)] = c
                if k in src.keep:
                    out.keep.add((x, y))
    return out


def hl(cv: "VCanvas", x: float, y: float, c: str) -> None:
    """D9: a highlight inside the figure only (never grows the silhouette)."""
    q = (round(x), round(y))
    if q in cv.px:
        cv.px[q] = c


def ring(cx: float, cy: float, r0: float, r1: float, rx: float = 1.0) -> set:
    return m_ell(cx, cy, r1 * rx, r1) - m_ell(cx, cy, r0 * rx, r0)


# ------------------------------------------------------------------------------------------------------------- key
def key(cv: VCanvas, kx: float, ky: float, view: str, spin: float, heat: int, dmg: int, flare: bool = False) -> None:
    """The winding key, his one warm light. Side: the stem out of his back, the bow turning about it (seen edge-on, its
    two loops grow and shrink). Back: on the spine, an escutcheon plate, the bow across his back. Front: only the bow's
    two loops show, over his shoulders behind the neck (a toy wound from behind)."""
    ramp = (KEY_DIM, KEY_WARM, KEY_HOT, KEY_SPENT)[heat]
    dk, md, hi = ramp
    if flare and heat == 0:
        hi = "gold"
    snapped = dmg >= 3
    if view == "side":
        cv.lit_fill(m_poly([(kx - 9, ky - 0.6), (kx + 0.5, ky - 0.6), (kx + 0.5, ky + 0.8), (kx - 9, ky + 0.8)]), md)
        for x in range(round(kx - 9), round(kx) + 1):
            cv.lit(x, ky + 1, dk)
        cs = abs(math.cos(math.radians(spin)))
        h = 2.6 + 2.0 * cs
        bend = 1.5 if snapped else 0.0
        for sgn in (-1, 1):
            if snapped and sgn > 0:
                cv.lit(kx - 11, ky + 2, dk)          # the stub of the snapped loop
                continue
            lx, ly = kx - 11.5 - bend, ky + sgn * h - (bend if sgn < 0 else 0)
            loop = m_ell(lx, ly, 2.4, 1.2 + 1.4 * cs)
            cv.lit_fill(loop, md)
            cv.lit_fill(m_ell(lx, ly, 1.0, 0.4 + 0.6 * cs) & loop, dk)
            cv.lit(lx - 1.5, ly - (1 if sgn < 0 else 0), hi)
        cv.lit_fill(m_ell(kx - 10.5 - bend, ky + 0.2, 1.3, 1.6), md)   # the bow's hub
        if flare and heat == 0:
            cv.lit(kx - 13.5, ky - h - 1.5, "cream")
        if heat == 2:
            cv.lit(kx - 13.5, ky - h - 1.5, "cream")
        return
    # back and front: the bow is a figure-8 turning about the stem (which points at the camera from behind, away
    # from it in front: there only the bow shows, sticking up over his left shoulder like a toy's)
    tmp = VCanvas(cv.w, cv.h)
    for sgn in (-1, 1):
        if snapped and sgn > 0:
            tmp.lit(kx + 3.5, ky + 1, dk)
            continue
        lx = kx + sgn * 5.5
        loop = m_ell(lx, ky, 3.1, 3.3)
        tmp.lit_fill(loop, md)
        tmp.lit_fill(m_ell(lx + 0.3, ky + 0.3, 1.0, 1.2), "void")      # the bow's finger hole: keeps it a key when hot
        for (x, y) in loop:
            if (x, y + 1) not in loop or (x + 1, y) not in loop:
                tmp.lit(x, y, dk)
        tmp.lit(lx - 2, ky - 2, hi)
        if heat == 2:
            tmp.lit(lx - 1, ky - 3, "cream")
    hub = m_ell(kx, ky, 1.8, 2.2)
    tmp.lit_fill(hub, md)
    tmp.lit(kx - 1, ky - 1, hi)
    if flare and heat == 0:
        tmp.lit(kx + 7.5, ky - 3.5, "cream")
    if view == "back":   # the escutcheon on his shoulder blade, the stem coming at us, the bow turning on it
        plate = m_poly([(kx, ky - 4.5), (kx + 4, ky), (kx, ky + 4.5), (kx - 4, ky)])
        cv.shade(plate, ("night", "dusk", "plum"), ks=1)
        cv.put(kx, ky - 3, "stone")
        cv.put(kx - 3, ky, "stone")
        for yy in range(round(ky), round(ky + 4)):
            cv.lit(kx, yy, md)
            cv.lit(kx + 1, yy, dk)
        sh_ = VCanvas(cv.w, cv.h)
        sh_.over(rotated(tmp, kx, ky, (35.0 + spin) if not snapped else 18.0))   # at rest it leans: a key, not goggles
        for (x, y), c in sh_.px.items():
            cv.lit(x, y + 4, c)
        return
    wob = (((spin + 180.0) % 360.0) - 180.0) * 0.25
    cv.over(rotated(tmp, kx, ky, -50.0 + max(-15.0, min(15.0, wob)) + (12.0 if snapped else 0.0)))


# ------------------------------------------------------------------------------------------------------------ trays
def tray(cv: VCanvas, tx: float, ty: float, ang: float, sx: float = 1.0, dent: int = 0, face: bool = True) -> None:
    """A dark pewter tray held up as a shield: a raised rim, an engraved ring, a boss in the middle; its lit edge one
    unbroken ice line. dent 1: a bite out of the rim; dent 2: also its bottom bent flat."""
    t = VCanvas(cv.w, cv.h)
    rx, ry = max(2.0, 6.0 * sx), 9.0
    body = m_ell(tx, ty, rx, ry)
    if dent >= 1:
        body -= m_ell(tx + rx * 0.9, ty - ry * 0.2, 3.3, 3.3)
    if dent >= 2:
        body = {(x, y) for (x, y) in body if y <= ty + ry * 0.62}
    t.shade(body, TRAY, ks=1, kl=0)
    if face and rx >= 3.5:
        inner = m_ell(tx + 0.3, ty + 0.3, rx - 1.8, ry - 2.0) & body
        t.fill(inner, "plum")                          # D9: the pewter face in the moon, a step above the coat
        for (x, y) in inner:
            if (x - 1, y) not in inner or (x, y - 1) not in inner:
                t.put(x, y, "dusk")                    # the engraved ring inside the rim
        t.put(tx + 0.5, ty + 0.5, "plum")              # the boss
        t.put(tx - 0.5, ty - 0.5, "mauve")
    rimpx = []
    for (x, y) in body:                                # D9: the lit rim is pewter (mauve), no longer an ice line
        if ((x - 1, y) not in body or (x, y - 1) not in body) and x <= tx + 0.5 and y <= ty + ry * 0.35:
            t.lit(x, y, "mauve")
            rimpx.append((x, y))
    if rimpx:                                          # the hot spot: a stone glint where the rim faces the light
        rimpx.sort(key=lambda q: (q[0] - (tx - rx * 0.55)) ** 2 + (q[1] - (ty - ry * 0.55)) ** 2)
        for q in rimpx[:2]:
            t.lit(q[0], q[1], "stone")
    if rx >= 3.0:                                      # the pewter face: a glare across its lit half (edge-on too)
        from warden_parts import m_line
        for k, (x, y) in enumerate(m_line(tx - rx * 0.5, ty - ry * 0.05, tx - rx * 0.1, ty - ry * 0.5)):
            if (x, y) in body and (x, y) not in t.keep:
                t.put(x, y, "mauve" if k % 3 != 2 else "plum")
        q = (round(tx + rx * 0.35), round(ty + ry * 0.45))   # and the far rim's faint return light
        if q in body and q not in t.keep:
            t.put(q[0], q[1], "plum")
    if dent >= 1:
        t.put(tx + rx * 0.9 - 2.2, ty - ry * 0.2 + 1, "stone")   # the torn edge of the bite
    if dent >= 2:
        t.line(tx - rx + 1, ty + ry * 0.62, tx + rx - 1, ty + ry * 0.62, "night")
    cv.over(rotated(t, tx, ty, ang))


def napkin(cv: VCanvas, x: float, y: float, flip: int = 1) -> None:
    """The napkin folded over his left wrist: a mauve fold with a stone crease."""
    m = m_poly([(x - 2 * flip, y), (x + 2 * flip, y), (x + 2.5 * flip, y + 6), (x - 0.5 * flip, y + 4.5)])
    cv.shade(m, ("dusk", "mauve", "mauve"), ks=1, kl=0)
    cv.line(x, y + 1, x + 1.5 * flip, y + 4.5, "stone")


def duster(cv: VCanvas, x: float, y: float, ang: float) -> None:
    """The feather duster he flicks at himself while he unwinds (plum feathers, never bright)."""
    t = VCanvas(cv.w, cv.h)
    t.line(x, y, x + 6, y - 6, "dusk")
    t.line(x + 1, y, x + 7, y - 6, "night")
    t.shade(m_ell(x + 8.5, y - 8.5, 3.2, 2.6), ("dusk", "plum", "mauve"), ks=1)
    for k in range(3):
        t.put(x + 6.5 + k * 2, y - 11 + (k % 2), "plum")
    cv.over(rotated(t, x, y, ang))


# ------------------------------------------------------------------------------------------------------------- head
def hat(cv: VCanvas, hx: float, top: float, view: str, tilt: float = 0.0) -> None:
    """A tall stovepipe hat, a hair too tall: a crisp brim, a plum band, one stone pin of light on the crown's edge."""
    t = VCanvas(cv.w, cv.h)
    brim = m_ell(hx, top + 10.5, 7.0 if view != "side" else 6.6, 1.6)
    crown = m_poly([(hx - 4.5, top + 10), (hx + 4.5, top + 10), (hx + 5, top), (hx - 5, top)])
    t.shade(crown, HAT, ks=2)
    t.shade(brim, HAT, ks=1)
    for x in range(round(hx - 4), round(hx + 5)):
        t.put(x, top + 8, "plum")                      # the band
    t.put(hx - 4, top + 8, "mauve")
    t.put(hx - 4, top + 1, "stone") if view != "back" else None
    for y in range(round(top) + 2, round(top) + 8):   # D9: the silk's sheen, a fold of light down the crown's lit side
        hl(t, hx - 2.5, y, "plum")
        if top + 3 <= y <= top + 6:
            hl(t, hx - 1.5, y, "dusk")                     # the sheen's soft inner side
    hl(t, hx - 2.5, top + 3, "mauve")
    hl(t, hx - 2.5, top + 4, "mauve")
    hl(t, hx - 1.5, top + 1, "plum")                     # the crown's lit top
    hl(t, hx - 3, top + 10.5, "plum")                    # the brim's lit lip
    cv.over(rotated(t, hx, top + 10.5, tilt))


def head(cv: VCanvas, p: Pose, hx: float, hy: float) -> None:
    """The small black-brass head. Front: the mask (a painted moustache, a closed painted eye, the monocle on its chain).
    Side: a straight nose, the monocle forward, a winding stud at the temple. Back: a plain dome with a seam."""
    hx, hy = round(hx), round(hy)
    t = VCanvas(cv.w, cv.h)
    v = p.d
    tick = p.head_turn
    if v == "side":
        skull = m_ell(hx, hy, 5.0 * HEAD_K, 5.8 * HEAD_K) | m_poly([(hx + 3.5, hy - 2), (hx + 5.6, hy + 0.5), (hx + 4, hy + 1.5)])
        t.shade(skull, FACE, ks=2)
        t.line(hx - 2, hy - 4, hx + 1, hy - 5, "mauve")             # the brow catches the moon
        t.put(hx + 5, hy, "mauve")                                 # the short tin nose catches the light
        t.line(hx + 4, hy - 4, hx + 4, hy + 5, "night")            # the hinge where the face plate meets the skull
        sk = ring(hx - 1.5, hy + 0.5, 0.6, 1.7)                   # the winding stud at the temple
        t.fill(sk, "night")
        t.put(hx - 1.5, hy + 0.5, "stone")
        t.line(hx + 2, hy + 4, hx + 6, hy + 3, "void")             # the moustache, waxed, curled up at the tip
        t.line(hx + 3, hy + 3, hx + 5, hy + 3, "void")
        t.put(hx + 7, hy + 2, "void")
        t.put(hx + 7, hy + 1, "void")
        t.put(hx + 3, hy + 5, "night")
        hl(t, hx - 1, hy - 4, "stone")                             # D9: the brow's highlight, the tin cheek under the
        hl(t, hx + 1, hy + 1, "mauve")                             # monocle, so the face reads before the edge
        hl(t, hx, hy + 2, "mauve")
        hl(t, hx + 1, hy + 2, "mauve")
        hl(t, hx + 3, hy + 2, "plum")                              # the moustache's waxed sheen
        _monocle(t, hx + 3.5, hy - 1.5, p, side=True)
    elif v == "front":
        skull = m_ell(hx, hy, 5.6 * HEAD_K, 6.0 * HEAD_K)
        t.shade(skull, FACE, ks=2)
        fx = hx + tick                                             # the face slides a tick round
        t.line(fx - 3, hy - 4, fx, hy - 5, "mauve")                # moon on the brow
        t.line(fx - 4, hy - 1, fx - 1, hy - 1, "void")             # the painted eye, shut, a lash at its corner
        t.put(fx - 4, hy - 2, "void")
        t.line(fx - 4, hy - 3, fx - 2, hy - 3, "dusk")             # its painted brow
        t.put(fx, hy + 1, "mauve")                                 # the nose's ridge
        t.put(fx, hy + 2, "dusk")
        for (x, y) in ((fx - 3, hy + 3), (fx - 2, hy + 3), (fx - 1, hy + 3), (fx + 1, hy + 3), (fx + 2, hy + 3),
                       (fx + 3, hy + 3), (fx - 2, hy + 4), (fx + 2, hy + 4), (fx - 4, hy + 2), (fx + 4, hy + 2),
                       (fx - 5, hy + 1), (fx + 5, hy + 1)):
            t.put(x, y, "void")                                    # the moustache, waxed into two curls
        t.put(fx, hy + 3, "night")
        t.line(fx - 1, hy + 5, fx + 1, hy + 5, "night")            # a mouth slot under it
        hl(t, fx - 3, hy - 4, "stone")                             # D9: the light moves onto the face: the brow,
        hl(t, fx - 2, hy - 4, "mauve")
        hl(t, fx - 3, hy - 2, "mauve")                             # a lit lid over the painted eye,
        hl(t, fx - 2, hy - 2, "mauve")
        hl(t, fx - 4, hy, "mauve")                                 # the tin cheek,
        hl(t, fx - 3, hy, "mauve")
        hl(t, fx - 3, hy + 1, "mauve")
        hl(t, fx, hy + 1, "mauve")                                 # the nose's ridge,
        hl(t, fx - 2, hy + 3, "plum")                              # and the waxed moustache's sheen
        _monocle(t, fx + 2.5, hy - 1.0, p, side=False)
        if p.eye != "wince":                                       # the monocle's chain, down to the lapel
            for k in range(3):
                t.put(fx + 4 + (k > 0), hy + 1 + k * 2, "stone" if k != 1 else "mauve")
    else:
        skull = m_ell(hx, hy, 5.6 * HEAD_K, 6.0 * HEAD_K)
        t.shade(skull, ("night", "dusk", "plum"), ks=2)
        t.line(hx - 3, hy - 4, hx - 1, hy - 5, "mauve")
        for y in range(hy - 3, hy + 5):
            t.put(hx + 1, y, "night")                              # the seam where the two halves are riveted
        t.put(hx + 1, hy - 1, "stone")
        t.put(hx + 1, hy + 3, "mauve")
        hl(t, hx - 2, hy - 4, "mauve")                             # D9: the dome's sheen
        hl(t, hx - 3, hy - 3, "mauve")
        hl(t, hx - 2, hy - 3, "mauve")
        hl(t, hx - 3, hy - 2, "plum")
    cv.over(rotated(t, hx, hy + 6, p.head_tilt))


def _monocle(t: VCanvas, ex: float, ey: float, p: Pose, side: bool) -> None:
    ex, ey = round(ex), round(ey)
    t.fill(ring(ex, ey, 1.4, 2.6), "night")
    t.put(ex - 2, ey - 1, "stone")                                 # its brass rim glints once
    if p.eye == "wince":
        t.lit(ex - 1, ey, "ice")
        t.lit(ex, ey, "ice")
        t.lit(ex + 1, ey, "ice")
        return
    cracked = p.dmg >= 3
    lens, pin = ("deep", "sky") if cracked else ("ice", "cream" if p.eye == "flare" else "sky")
    t.lit_fill(m_ell(ex, ey, 1.6, 1.6), lens)
    t.lit(ex - 1, ey - 1, pin)
    if p.eye == "flare" and not cracked:
        t.lit(ex, ey, "cream")
    if cracked:
        t.lit(ex - 1, ey + 1, "ice")
        t.lit(ex + 1, ey - 1, "ice")
        t.lit(ex, ey, "ice")


def neck(cv: VCanvas, nx: float, top: float, bot: float, w: float = 2.0) -> None:
    """A stack of brass collars: dark rings with a plum lit edge, one gear tooth showing."""
    m = m_poly([(nx - w, top), (nx + w, top), (nx + w, bot), (nx - w, bot)])
    cv.shade(m, NECK, ks=1)
    for y in range(round(top) + 1, round(bot), 2):
        cv.line(nx - w + 1, y, nx + w - 1, y, "night")
    cv.put(nx + w + 1, round((top + bot) / 2), "dusk")              # a gear tooth
    for y in range(round(top) + 1, round(bot), 2):                 # D9: each collar's lit face
        hl(cv, nx - w + 1, y - 1, "mauve" if y == round(top) + 1 else "plum")


def assemble(body: VCanvas, keep_rim: bool = True) -> VCanvas:
    """D9: the lit edge one muted step up its material (d9_inward: no moon blue), then the lit-side outline."""
    r = inward_rim(body, keep=body.keep, step=STEP_COOL) if keep_rim else body   # a thin muted cool edge, no band
    o = outline(r)
    out = VCanvas(body.w, body.h)
    out.px = o.px
    out.keep = set(body.keep)
    return out
