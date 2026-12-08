#!/usr/bin/env python3
"""The Chandelet (kind `chandelet`, D4E 2026-12-04): the Chandelier's brood, drawn in the Doorman's style.

A small iron spider that was one arm-ring of the great Chandelier. Its legs are the ring's bent arms, too long and too
thin for the little hub they carry, and its front pair still hold their candle cups at the knee, so its two side
lights ride on its knees and bob as it scuttles. Its head is a fat stub of candle whose wax has run down over its
face: two hollow sockets with cold pin-pupils (and two tiny spider eyes above them), a sagging mouth, drips that
hang off its chin. The third flame burns on its crown. Behind, the snapped chain it fell from still sticks up out of
its back; a crystal drop swings under its belly. Its three flames are the light it stole; when one gutters it
flinches and snatches that leg in (the tic).

Values follow the Curfew Keeper (BRIEF_D4E): the iron hub and legs in void and night with a moon-blue rim on the lit
edge, the wax head one step lighter (dusk, plum, a mauve brow), the cold pupils, and ONE warm thing: the candle
flames (coral, apricot, gold, a cream tip), which flare in the tell. No baked shadow; drawn at its final size
(about 16 px tall: smaller than Wick). Frames 48x48, anchor 24,42 (the brain's numbers).
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass, field, replace
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from warden_parts import Canvas, m_ell, m_line, m_poly, outline  # noqa: E402  (shared outline)
from collector_light import IRON_BAND, IRON_EDGE, catch, moon_plane  # noqa: E402  (D9: the light moved inward)

FW, FH = 48, 48
AX, AY = 24, 42

IRON = ("void", "night", "dusk")      # the hub (abdomen)
WAX = ("dusk", "plum", "plum")        # the head: a step lighter, mauve only on the brow and the drips' beads


@dataclass
class Pose:
    d: str = "front"           # front (faces down) | back (faces up) | side (faces right)
    bob: float = 0.0           # whole body down (+) / up (-)
    crouch: float = 0.0        # 0..1 knees up, body low (the coil before the leap)
    rise: float = 0.0          # 0..1 legs pushed straight, body up (the push-off)
    splay: float = 0.0         # 0..1 legs flung wide and lifted (in the air)
    reach: float = 0.0         # 0..1 legs stretched down to grab (coming down on the mark)
    tuck: float = 0.0          # 0..1 every leg pulled in (curled)
    flat: float = 0.0          # 0..1 crashed flat on the floor, legs buckled out
    lie: float = 0.0           # 0..1 lying on its back as a dead fitting, legs folded up (the brood's landing)
    lean: float = 0.0          # side: head forward (+) / back (-); front/back: sideways tilt in px
    step: float = -1.0         # 0..1 walking phase (-1 = planted)
    snatch: int = 0            # the flinch: 1 = the near (right in front) candle leg yanked in, -1 the other
    snatch_amt: float = 1.0
    flames: tuple = (1.0, 1.0, 1.0)   # near knee, head, far knee: 0 out, <0.45 ember, 1 lit, 1.3 tall, >=1.7 flared
    stream: tuple = (0.0, 0.0)        # the flames blown by motion: dx, dy (- up / + down)
    eyes: str = "open"         # open | wide | squeeze | roll | shut | hot
    look: float = 0.0          # pupils: -1 down .. 0 ahead .. 1 up
    drip: float = -1.0         # 0..1 a bead of wax slides down the face and falls; -1 none
    smoke: float = -1.0        # >= 0: smoke rising from snuffed wicks (phase 0..1)
    chain: float = 0.0         # chain stub swing (px at its tip)
    pendant: float = 0.0       # crystal drop swing (px)
    shake: float = 0.0         # px jitter
    splash: float = -1.0       # >= 0: wax splashed round it on the crash (0 burst .. 1 settled)
    melt: float = 0.0          # 0..1 the face runs (stagger): longer drips, sockets drag down
    lit_face: float = 0.0      # 0..1 the flared flames light its brow and shoulders (tell)
    pitch: float = 0.0         # side: nose down (+) as it comes down on the mark
    extra: dict = field(default_factory=dict)


def with_(p: Pose, **kw) -> Pose:
    return replace(p, **kw)


# ------------------------------------------------------------------------------------------------------------- legs
# Each leg: root and knee relative to the body centre B, the foot on the floor (relative to the anchor), which side it
# splays to (sx), whether it is on the near side (rim-lit), whether it carries a candle cup at the knee, and its
# walking group (alternate tripods).
LEGS = {
    "front": [
        # far rear legs first (drawn behind), then the candle legs in front of them
        dict(root=(-3, 2), knee=(-6, 0), foot=(-7, 0), sx=-1, near=False, candle=False, g=0, k="hl"),
        dict(root=(3, 2), knee=(6, 0), foot=(7, 0), sx=1, near=False, candle=False, g=1, k="hr"),
        dict(root=(-4, 1), knee=(-8, -3), foot=(-10, 0), sx=-1, near=True, candle=True, g=1, k="cl"),
        dict(root=(4, 1), knee=(8, -3), foot=(10, 0), sx=1, near=True, candle=True, g=0, k="cr"),
    ],
    "back": [
        dict(root=(-4, 1), knee=(-8, -3), foot=(-10, 0), sx=-1, near=False, candle=True, g=1, k="cl"),
        dict(root=(4, 1), knee=(8, -3), foot=(10, 0), sx=1, near=False, candle=True, g=0, k="cr"),
        dict(root=(-3, 2), knee=(-6, 0), foot=(-7, 0), sx=-1, near=True, candle=False, g=0, k="hl"),
        dict(root=(3, 2), knee=(6, 0), foot=(7, 0), sx=1, near=True, candle=False, g=1, k="hr"),
    ],
    "side": [
        # far side (behind the body): the far candle leg (its cup over the neck) and the far hind leg
        dict(root=(0, 1), knee=(1, -6), foot=(5, 0), sx=1, near=False, candle=True, g=1, k="cf"),
        dict(root=(-3, 1), knee=(-7, -4), foot=(-8, 0), sx=-1, near=False, candle=False, g=0, k="hf"),
        # near side: the hind leg, and the candle leg carrying its light out in front of the face
        dict(root=(-3, 2), knee=(-8, -3), foot=(-9, 0), sx=-1, near=True, candle=False, g=1, k="hn"),
        dict(root=(2, 1), knee=(8, -4), foot=(9, 0), sx=1, near=True, candle=True, g=0, k="cn"),
    ],
}
SIDE_ORDER = {"side": ("cf", "hf"), "front": ("hl", "hr"), "back": ("cl", "cr")}   # legs drawn before the body


def body_centre(p: Pose) -> tuple[float, float]:
    by = AY - 8 + p.bob + 2.0 * p.crouch - 2.0 * p.rise + 4.0 * p.flat + 3.5 * p.lie - 1.0 * p.splay
    bx = AX + (p.lean if p.d != "side" else 0.0) * 0.5
    if p.shake:
        bx += p.shake
    return bx, by


def leg_points(p: Pose, L: dict, B: tuple) -> tuple:
    """(root, knee, foot) in frame pixels for this pose."""
    bx, by = B
    sx = L["sx"]
    r = (bx + L["root"][0], by + L["root"][1])
    k = [bx + L["knee"][0], by + L["knee"][1]]
    f = [AX + L["foot"][0], AY + L["foot"][1]]
    side = p.d == "side"
    out = 1.0 if not side else 0.6
    # the coil: knees climb and splay, the feet brace wider
    k[0] += sx * 1.0 * p.crouch * out
    k[1] -= 2.0 * p.crouch
    f[0] += sx * 1.0 * p.crouch
    # the push-off: legs nearly straight
    k[0] = k[0] + (((r[0] + f[0]) * 0.5 + sx * 1.5) - k[0]) * p.rise
    k[1] = k[1] + (((r[1] + f[1]) * 0.5) - k[1]) * p.rise * 0.6
    # in the air: feet flung out and up to the body's line
    if p.splay > 0:
        f[0] += sx * 4.0 * p.splay * out
        f[1] = f[1] + ((by + 3.0) - f[1]) * p.splay
        k[0] += sx * 2.0 * p.splay * out
        k[1] -= 1.0 * p.splay
    # coming down: legs stretched down and out to grab
    if p.reach > 0:
        f[0] += sx * 2.0 * p.reach * out
        f[1] = f[1] + ((by + 9.0) - f[1]) * p.reach * 0.0 + 1.0 * p.reach
        k[0] = k[0] + ((r[0] + f[0]) * 0.5 + sx * 1.0 - k[0]) * p.reach * 0.7
        k[1] = k[1] + ((r[1] + f[1]) * 0.5 - 1.0 - k[1]) * p.reach * 0.7
    # crashed: knees buckled out and low, feet skidded wide
    if p.flat > 0:
        k[0] += sx * 3.0 * p.flat * out
        k[1] += 1.5 * p.flat
        f[0] += sx * 3.0 * p.flat * out
    # folded up as a fitting on its back: the arms curl up over the hub
    if p.lie > 0:
        wig = 0.0 if p.step < 0 else math.sin((p.step + (0.5 if L["g"] else 0.0)) * 2 * math.pi) * 1.5
        lk = (bx + sx * (3.0 + abs(L["knee"][0]) * 0.25) + wig, by - 5.0 - (1.0 if L["candle"] else 0.0))
        lf = (bx + sx * (1.5 + abs(wig)), by - 7.0 - (1.0 if L["near"] else 0.0) - wig)
        k = [k[0] + (lk[0] - k[0]) * p.lie, k[1] + (lk[1] - k[1]) * p.lie]
        f = [f[0] + (lf[0] - f[0]) * p.lie, f[1] + (lf[1] - f[1]) * p.lie]
    # the flinch: the guttering candle's knee hugged up beside the face, its foot off the floor
    if p.snatch and L["candle"] and (L["sx"] == p.snatch if not side else L["near"] == (p.snatch > 0)):
        a = p.snatch_amt
        hk = (bx + sx * 4.0, by - 7.0)
        hf = (bx + sx * 5.0, by + 1.0)
        k = [k[0] + (hk[0] - k[0]) * a, k[1] + (hk[1] - k[1]) * a]
        f = [f[0] + (hf[0] - f[0]) * a, f[1] + (hf[1] - f[1]) * a]
    # curled (falling, flinching)
    tk = p.tuck
    if tk > 0:
        tf = (bx + sx * 3.0, by + 3.0)
        tkn = (bx + sx * 3.0, by - 4.0)
        f = [f[0] + (tf[0] - f[0]) * tk, f[1] + (tf[1] - f[1]) * tk]
        k = [k[0] + (tkn[0] - k[0]) * tk * 0.7, k[1] + (tkn[1] - k[1]) * tk * 0.7]
    # walking: alternate legs lift and swing forward
    if p.step >= 0 and p.splay < 0.5 and p.lie < 0.5:
        ph = (p.step + (0.5 if L["g"] else 0.0)) % 1.0
        lift = max(0.0, math.sin(ph * 2 * math.pi))
        f[1] -= 1.6 * lift
        k[1] -= 1.0 * lift
        if side:
            f[0] += 1.0 * math.cos(ph * 2 * math.pi)
        else:
            f[0] += sx * 0.6 * lift
    return r, (k[0], k[1]), (f[0], f[1])


def draw_leg(cv: Canvas, keep: set, r, k, f, near: bool) -> None:
    """A thin iron arm: the upper segment lit, the knee a blue joint, the shin dark down to a pointed foot.
    Legs live on their own layer (thin(): one shadow pixel, no outline) so they stay spider-thin."""
    up = m_line(r[0], r[1], k[0], k[1])
    dn = m_line(k[0], k[1], f[0], f[1])
    # D9: the legs are its silhouette (BRIEF_D9_ART: "keep a thin edge only where a silhouette needs it"), so they keep
    # the cool iron sheen; blind A/Bs chose it every time ("the blue highlights make the iron knees easier to trace").
    # Tried and dropped: plum/mauve tops (FOEREAD lifts mid-tones fully: a lilac arc in the night) and deep tops.
    c_up, c_kn = ("blue", "blue") if near else ("deep", "deep")
    for (x, y) in up:                               # the upper arm is 2 px: a lit top, iron under it
        if (x, y + 1) not in cv.px:
            cv.put(x, y + 1, "night")
    for (x, y) in up:
        cv.put(x, y, c_up)
    for i, (x, y) in enumerate(dn):
        cv.put(x, y, ("deep" if (near and i < 4) else "night") if i < len(dn) - 1 else "void")
    kx, ky = round(k[0]), round(k[1])
    cv.put(kx, ky, c_kn)
    cv.put(kx, ky + 1, "night")


def thin(cv: Canvas) -> Canvas:
    """A leg layer's shading: one void pixel on the shadow side (right, below) of every stroke, nothing on the lit
    side, so a 1 px iron arm reads on a pale floor and stays thin on a dark one."""
    out = Canvas(cv.w, cv.h)
    out.px = dict(cv.px)
    for (x, y) in cv.px:
        for q in ((x + 1, y), (x, y + 1)):
            if q not in cv.px and q not in out.px:
                out.px[q] = "void"
    return out


# ------------------------------------------------------------------------------------------------------- the lights
def candle_cup(cv: Canvas, keep: set, x: float, y: float, near: bool, h: int = 2, tip: float = 0.0) -> tuple:
    """A drip-pan on the knee and a short wax stub; returns where the wick is."""
    x, y = round(x), round(y)
    for dx in (-1, 0, 1):
        cv.put(x + dx, y, "dusk")
        keep.add((x + dx, y))
    cv.put(x - 1, y, "mauve" if near else "plum")
    cv.put(x + 1, y + 1, "plum")                    # wax run over the pan's lip
    tx = x + round(tip)
    for i in range(1, h + 1):
        cx = x + round(tip * i / h)
        cv.put(cx, y - i, "plum" if i < h else "mauve")
        keep.add((cx, y - i))
    return tx, y - h


def flame(fx: Canvas, x: float, y: float, size: float, stream=(0.0, 0.0), smoke: float = -1.0, seed: int = 0) -> None:
    """A candle flame standing on the wick at (x, y). 0 = out (smoke), < 0.45 an ember, 1 lit, >= 1.7 flared."""
    x, y = round(x), round(y)
    sdx, sdy = stream
    if size <= 0.05:
        if smoke >= 0:
            for i in range(3):
                t = (smoke + i / 3.0) % 1.0
                sx_ = x + round(math.sin((t + seed * 0.37) * 6.0) * 1.2 + sdx * t * 2)
                sy_ = y - 1 - round(t * 6.0)
                fx.put(sx_, sy_, "stone" if t < 0.2 else ("mauve" if t < 0.55 else "dusk"))
        return
    if size < 0.45:
        fx.put(x, y - 1, "coral")
        if size > 0.25:
            fx.put(x, y - 2, "wine")
        return
    # stream: the upper flame trails opposite to motion (dx) and is squashed or stretched (dy)
    hgt = 2 + (1 if size >= 1.25 else 0) + (1 if size >= 1.7 else 0)
    hgt = max(1, hgt + round(-sdy))
    cols = ["apricot", "cream"] if hgt == 2 else (["apricot", "gold", "cream"] if hgt == 3 else
                                                  ["coral", "apricot", "gold", "cream"] + ["gold"] * (hgt - 4))
    if hgt == 1:
        cols = ["apricot"]
    for i in range(hgt):
        ox = round(sdx * (i / max(1, hgt - 1)))
        fx.put(x + ox, y - 1 - i, cols[min(i, len(cols) - 1)])
    if size >= 1.7:  # flared: a teardrop, wide at its root
        fx.put(x - 1, y - 1, "coral")
        fx.put(x + 1, y - 1, "coral")
        fx.put(x - 1, y - 2, "apricot")
        fx.put(x + 1, y - 2, "apricot")


# ---------------------------------------------------------------------------------------------------- body and head
def hub(cv: Canvas, p: Pose, B, d: str) -> set:
    """The iron hub: the ring's old boss, and round it the hoop of the ring it was (its legs grow out of the hoop)."""
    bx, by = B
    if d == "side":
        m = m_ell(bx - 2.5, by + 0.5 - 1.5 * p.pitch, 4.4, 3.0 - 0.6 * p.flat)
        hoop = (bx - 1.0, by + 1.5, 5.5, 0.6)
    elif d == "front":
        m = m_ell(bx, by + 1.0, 4.6, 2.8 - 0.5 * p.flat)
        hoop = (bx, by + 1.5, 6.0, 1.6)
    else:
        m = m_ell(bx, by - 0.5, 5.0, 3.6 - 0.6 * p.flat)
        hoop = (bx, by + 1.5, 6.0, 1.6)
    hx, hy, rx, ry = hoop
    ring = m_ell(hx, hy, rx, ry) - m_ell(hx, hy, rx - 1.2, max(0.4, ry - 1.0))
    back_arc = {q for q in ring if q[1] < hy}
    for q in back_arc:
        cv.put(q[0], q[1], "night")
    cv.shade(m, IRON, ks=2)
    if d == "side":                                # in profile the hoop is only the band round the hub
        ring = set()
    for q in ring - back_arc:                      # the near half of the hoop over the hub: iron, lit on top
        cv.put(q[0], q[1], "dusk" if (q[0], q[1] - 1) not in ring else "night")
    cv.put(round(hx - rx + 1), round(hy), "plum")  # where the hoop catches the light
    near_top = sorted((q for q in ring - back_arc if (q[0], q[1] - 1) not in ring), key=lambda q: q[0])
    for i, q in enumerate(near_top[:4]):           # D9: the old arm-ring's band lit along its top, a mauve catch
        cv.put(q[0], q[1], "mauve" if i == 1 else "plum")
    if d == "side":                                # D9: in profile the hub's back catches a plum crease (a seam)
        sm = sorted((q for q in m if (q[0], q[1] - 1) not in m), key=lambda q: q[0])
        for q in sm[1:3]:
            cv.put(q[0], q[1] + 1, "plum")
    if d == "back":                                # the scrollwork boss on its back (D9: lit, plum and mauve)
        cv.put(bx - 1, by - 2, "plum")
        cv.put(bx + 1, by - 2, "dusk")
        cv.put(bx, by - 3, "mauve")
    return m | ring


def chain_stub(cv: Canvas, keep: set, x: float, y: float, swing: float, n: int = 3) -> None:
    """The snapped chain it fell from, still sticking up out of its back: links, the last one torn open."""
    for i in range(n):
        t = (i + 1) / n
        cx, cy = x + swing * t * t, y - 1.6 * (i + 1)
        c = "night" if i % 2 == 0 else "mauve"
        cv.put(cx, cy, c)
        keep.add((round(cx), round(cy)))
    tx, ty = x + swing, y - 1.6 * n
    cv.put(tx + 1, ty - 1, "dusk")
    keep.add((round(tx + 1), round(ty - 1)))


def pendant(cv: Canvas, keep: set, x: float, y: float, swing: float) -> None:
    """A crystal drop still hooked under its belly: deep glass, one blue glint."""
    x2 = x + swing
    cv.put(x, y, "night")
    cv.put(x2, y + 1, "deep")
    cv.put(x2, y + 2, "blue")
    for q in ((x, y), (x2, y + 1), (x2, y + 2)):
        keep.add((round(q[0]), round(q[1])))


def _eye(cv: Canvas, keep: set, x: int, y: int, p: Pose, big: bool = True) -> None:
    """A hollow socket in the wax with a cold pin-pupil; the wax droops over its top."""
    if not big:
        c = "blue" if p.eyes not in ("squeeze", "shut") else "dusk"
        cv.put(x, y, c)
        keep.add((x, y))
        return
    if p.eyes in ("squeeze", "shut"):
        cv.put(x, y + 1, "void")
        cv.put(x + 1, y + 1, "void")
        cv.put(x - 1 if p.eyes == "squeeze" else x, y, "dusk")
        return
    drag = 1 if p.melt > 0.5 else 0
    sock = [(x, y), (x + 1, y), (x, y + 1), (x + 1, y + 1)] + ([(x, y + 2)] if drag else [])
    if p.eyes in ("wide", "hot"):
        sock += [(x, y - 1), (x + 1, y - 1)]
    for q in sock:
        cv.put(q[0], q[1], "void")
        keep.add(q)
    if p.eyes == "roll":
        cv.put(x + 1, y + 1 + drag, "dusk")
        return
    ly = y + (1 if p.look < -0.3 else 0) - (1 if (p.look > 0.3 and p.eyes in ("wide", "hot")) else 0)
    cv.put(x, ly, "ice")
    if p.eyes == "hot":
        cv.put(x + 1, ly, "sky")


HEADS = {
    # the wax head as a pixel map (BRIEF: design the face for its final size). c/k the candle stub (C its wick-lit
    # top), r/R the melted rim pooled round it, B the lit brow, b wax, E a hollow socket, m the mouth, d a drip.
    "front": ["....cC...",
              "...kkkk..",
              "..rRRRr..",
              ".BBBBBBb.",
              "bbEEbEEbb",
              "bbEEbEEbb",
              ".bbmmmbb.",
              "..d.d.d..",
              "..d...d.."],
    "side": ["...cC...",
             "...kk...",
             "..rRRr..",
             ".BBBBBb.",
             "bbbbEEbb",
             "bbbbEEbb",
             ".bbbbbmm",
             "..d..dd.",
             "..d...d."],
    "back": ["...cCc...",
             "...kkk...",
             "..rRRRr..",
             ".bbbbbbb.",
             ".bbbbbbb."],
}
HEAD_CX = {"front": 4, "side": 3, "back": 4}


def _wax(ch: str, xr: int, row: int) -> str:
    """A head pixel's colour: lit from the upper left, the wax mauve on top, plum, dusk to the lower right."""
    if ch == "C":
        return "wine" if xr <= 0 else "plum"
    if ch == "c":
        return "mauve" if xr < 0 else ("plum" if xr == 0 else "dusk")
    if ch == "k":
        return "plum" if xr <= 0 else "dusk"
    if ch == "R":
        return "mauve" if xr <= 0 else "plum"
    if ch == "r":
        return "plum" if xr < 0 else "dusk"
    if ch == "B":
        return "mauve" if xr < 1 else "plum"
    if ch == "b":
        if xr >= 3 or (row >= 6 and xr >= 1):
            return "dusk"
        return "plum" if xr <= 1 else ("dusk" if row >= 5 else "plum")
    if ch in ("E", "m"):
        return "void"
    if ch == "d":
        return "plum"
    return "plum"


def head(cv: Canvas, fx: Canvas, keep: set, p: Pose, hx: float, hy: float, d: str) -> tuple:
    """The wax head: a fat candle stub melted down over a face, placed pixel by pixel. Returns the head-wick (x, y).
    Kept out of the rim pass: wax has its own lit edge (the mauve brow), never the iron's blue."""
    hx, hy = round(hx), round(hy)
    rows = HEADS[d]
    cx = HEAD_CX[d]
    top = hy - 5
    m = set()
    drips = {}
    melt = round(2 * p.melt)
    for ry, line in enumerate(rows):
        for rx, ch in enumerate(line):
            if ch == ".":
                continue
            x, y = hx + rx - cx, top + ry
            if ch == "d":
                drips.setdefault(x, []).append(y)
                continue
            col = _wax(ch, rx - cx, ry)
            if ch == "E" and p.eyes in ("squeeze", "shut") and ry == 4:
                col = "plum"
            cv.put(x, y, col)
            m.add((x, y))
    for x, ys in drips.items():                    # wax hanging off the chin; it runs longer as the face melts
        y1 = max(ys) + (melt if x != hx else max(0, melt - 1))
        for y in range(min(ys), y1 + 1):
            cv.put(x, y, "plum" if y < y1 else "mauve")
            m.add((x, y))
    # D9: the wax catches the moon on the lit cheek, plum (a stone peak on the pooled rim and a mauve cheek were
    # tried: blind A/Bs read them as "white flecks on the wax face")
    if d != "back":
        socks0 = [(hx + rx - cx, top + ry) for ry, line in enumerate(rows) for rx, ch in enumerate(line) if ch == "E"]
        if socks0:
            lx, ly = min(socks0)
            for q in ((lx - 1, ly + 2), (lx, ly + 2)):
                if q in m and cv.get(*q) == "dusk":
                    cv.put(q[0], q[1], "plum")
    keep.update(m)
    head.mask = m
    wick = next((hx + rx - cx, top + ry - 1) for ry, line in enumerate(rows) for rx, ch in enumerate(line) if ch == "C")
    if d == "back":
        return wick
    # eyes: sockets (rows 4-5), pin-pupils of cold light, two tiny spider eyes over the brow
    socks = [(rx, ry) for ry, line in enumerate(rows) for rx, ch in enumerate(line) if ch == "E"]
    lefts = sorted({rx for (rx, ry) in socks})
    pairs = [lefts[i:i + 2] for i in range(0, len(lefts), 2)]
    inner = 1 if d == "front" else 0
    for k, pr in enumerate(pairs):
        x0 = hx + pr[0] - cx
        if p.eyes in ("squeeze", "shut"):
            for dx in (0, 1):
                cv.put(x0 + dx, top + 5, "void")
            cv.put(x0 + (0 if k == 0 else 1), top + 4, "dusk" if p.eyes == "squeeze" else "plum")
            continue
        if p.eyes in ("wide", "hot"):
            for dx in (0, 1):
                cv.put(x0 + dx, top + 3, "void")
        if p.melt > 0.5:
            cv.put(x0 + (1 if k == 0 else 0), top + 6, "void")
        if p.eyes == "roll":
            cv.put(x0 + (0 if k == 0 else 1), top + 5, "dusk")
            continue
        px_ = x0 + ((0 if k == 0 else 1) if inner else 1)   # pins at the sockets' outer corners: two eyes, not one
        py_ = top + 4 + (1 if p.look < -0.3 else 0) - (1 if p.look > 0.3 and p.eyes in ("wide", "hot") else 0)
        cv.put(px_, py_, "ice")
        if p.eyes == "hot":
            cv.put(px_, py_ + 1, "sky")
    tiny = [(-3, 3), (3, 3)] if d == "front" else [(2, 3)]
    for (tx, ty) in tiny:
        cv.put(hx + tx, top + ty, "blue" if p.eyes not in ("squeeze", "shut") else "plum")
    if p.drip >= 0:                                # the tic's bead: slides down the cheek, hangs off the chin, falls
        x = hx + (-2 if d == "front" else 2)
        chin = top + len(rows) - 1
        if p.drip < 0.6:
            cv.put(x, top + 3 + round(p.drip / 0.6 * 3), "mauve")
        elif p.drip < 0.8:
            cv.put(x, chin + 1, "mauve")
        else:
            fx.put(x, chin + 2 + round((p.drip - 0.8) * 25), "mauve")
    return wick


def splash(fx: Canvas, B, t: float) -> None:
    """Wax thrown out by the crash: beads fly then lie as flat spots."""
    bx, by = B
    for (dx, dy) in ((-7, -2), (-4, -4), (5, -3), (8, -1), (-9, 1), (10, 1)):
        if t < 0.5:
            k = 0.5 + t
            fx.put(bx + dx * k, by + 3 + dy * k * (1.0 - t), "stone" if (dx + dy) % 2 else "mauve")
        else:
            fx.put(bx + dx * 1.0, AY + (1 if dx % 2 else 0), "plum")


# --------------------------------------------------------------------------------------------------------- assemble
def draw(p: Pose) -> tuple[Image.Image, list]:
    """One frame. Returns the image and the flames [(x, y, size)] in frame pixels (for the brood's dark overlay).
    Layers: the far legs (thin), the body (hub, head, chain, crystal: moon_plane + outline), the near legs and the
    candle cups (thin), then the flames, smoke and wax (no outline). D9 (2026-12-07): the hub's cool sheen sits one
    pixel inside its edge (a lit plate, not an outline), the hoop's band and the back's scrollwork catch plum/mauve,
    the wax cheek a plum catch; the legs keep their cool iron (blind A/Bs chose it, D9_COLLECTORS.md)."""
    cv, fx = Canvas(FW, FH), Canvas(FW, FH)
    far, near = Canvas(FW, FH), Canvas(FW, FH)
    keep: set = set()
    d = p.d
    B = body_centre(p)
    bx, by = B
    legs = LEGS[d]
    pts = {L["k"]: leg_points(p, L, B) for L in legs}
    var = p.extra.get("variant", "A")              # concepts only: B the Candelabra, C the Crown Crawler
    if var == "B":
        for L in legs:
            if L["candle"]:
                sx = L["sx"] if d != "side" else (1 if L["near"] else -1)
                r = pts[L["k"]][0]
                pts[L["k"]] = (r, (bx + sx * 7, by - 2), (bx + sx * 5, by - 9))
    for L in legs:
        draw_leg(near if L["near"] else far, keep, *pts[L["k"]], L["near"])
    wicks = {}
    if d == "back":                                # the hub in front, the head behind it (its candle shows)
        wicks["head"] = head(cv, fx, keep, p, bx, by - 4.5, d)
        hub(cv, p, B, d)
        chain_stub(cv, keep, bx + 2, by - 3.5, p.chain)
    elif d == "side":
        hub(cv, p, B, d)
        chain_stub(cv, keep, bx - 4, by - 2, p.chain - 1.0)
        pendant(cv, keep, bx - 2, by + 4 - 0.6 * p.flat, p.pendant)
        wicks["head"] = head(cv, fx, keep, p, bx + 4 + p.lean + p.pitch, by - 2.5 + 0.8 * p.flat + 2.5 * p.pitch, d)
    else:
        hub(cv, p, B, d)
        wicks["head"] = head(cv, fx, keep, p, bx + p.lean * 0.6, by - 2.0 + 0.8 * p.flat + abs(p.lean) * 0.4, d)
    hm = head.mask
    for L in legs:                                 # candle cups on the candle legs' knees
        if L["candle"] and var != "C":
            r, k, f = pts[L["k"]]
            tip = L["sx"] * 1.0 if p.lie > 0.5 else 0.0
            at = f if var == "B" else k
            wicks[L["k"]] = candle_cup(near if L["near"] else far, set(), at[0], at[1] - 1, L["near"], tip=tip)
        elif L["candle"] and var == "C":
            q = {"cl": (-3, -3), "cr": (3, -3), "cf": (-5, -3), "cn": (-1, -4)}[L["k"]]
            wicks[L["k"]] = candle_cup(cv, keep, bx + q[0], by + q[1], True, h=3)
    if p.lit_face > 0:                             # flared flames light the brow and the cups
        lit = "wine" if p.lit_face < 0.7 else "coral"
        for (x, y) in hm:
            if (x, y - 1) not in hm:
                cv.put(x, y, lit)
        for lay in (near, far):
            for (x, y), c in list(lay.px.items()):
                if c in ("mauve", "plum") and (x, y - 1) not in lay.px:
                    lay.put(x, y, lit)
    body = outline(moon_plane(cv, keep, edge_map=IRON_EDGE, band_map=IRON_BAND))            # D9: no baked blue rim; a value step on the top edge only
    order = {"front": ("cr", "head", "cl"), "back": ("cl", "head", "cr"), "side": ("cn", "head", "cf")}[d]
    flames_out = []
    for i, key in enumerate(order):
        if key not in wicks:
            continue
        wx, wy = wicks[key]
        size = p.flames[i]
        if d == "side" and key == "cf" and (wx, wy - 1) in hm:
            size = min(size, 0.4)                  # the far knee's flame mostly hidden behind the head
        flame(fx, wx, wy, size, p.stream, p.smoke, seed=i)
        flames_out.append((wx, wy - 1, round(size, 2)))
    if p.splash >= 0:
        splash(fx, B, p.splash)
    img = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    for lay in (thin(far), body, thin(near), fx):
        img.alpha_composite(lay.image())
    return img, flames_out
