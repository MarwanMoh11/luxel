#!/usr/bin/env python3
"""The Pincushion (kind `thornhog`, D4E 2026-12-04): its parts and `draw(pose)`. Schedule and export: thornhog.py.

A housekeeper's pincushion that crawled off the sewing table: a round, too-heavy dome of black velvet, a tufting
button sunk in its top, a plum felt trim round its base, stuck all over with dressmaker's pins and two pearl-headed
hatpins, on four legs far too small for it. A tiny pointed face peeks out of the front with a pewter thimble over
its snout and black buttons sewn on for eyes; a loose thread trails behind it with the needle still on it. It
swallowed a light and it is sewn up in its belly: one stitch of the trim's seam leaks an ember at rest, the seam
strains and glows when it curls (the tell), runs round the ball dimly as it rolls, and splits wide on its back.

Values follow the Curfew Keeper and the Doorman (BRIEF_D4E): velvet in void / night / dusk, the face, wax and
thimble a step lighter (dusk / plum / mauve, stone only as 1 px glints), pins as thin needles under the body (never
outlined), and ONE warm light: the belly's. D9 (2026-12-07, BRIEF_D9_ART): no moon-blue rim any more (irons_light.
rim_soft: the lit edge one muted step); its light moved inward as a lit plane and a sheen spot on the velvet, the
felt trim's pleats, a lit felt ring round the button eyes and moonlit steel on the long pins (thornhog_pose.py). The snuffed candles of the first concept were dropped (the chandelet's language).
Drawn at its final size (no scaling after): side ~25x16 px standing, a ~19 px ball.
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass, replace
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from warden_parts import Canvas, m_ell, m_line, m_poly, outline, rim  # noqa: E402

FW, FH = 48, 44
AX, AY = 24, 38

VELVET = ("void", "night", "dusk")    # the body: black velvet
FACE = ("dusk", "plum", "mauve")      # the little face: a step lighter
FELT = ("night", "dusk", "plum")      # the felt underside (seen sitting, rearing or on its back)
WAX = ("dusk", "plum", "mauve")       # the snuffed candle stubs
THIMBLE = ("plum", "mauve", "stone")  # pewter
LIGHT = ("wine", "coral", "apricot", "gold")  # the swallowed light, outside in


@dataclass
class Pose:
    d: str = "side"          # side (faces right) | front (faces down) | back (faces up)
    mode: str = "stand"      # stand | ball | back | sit | rear
    curl: float = 0.0        # stand: 0..1 curling up (the tell, the brake, the bounce)
    bob: float = 0.0         # + down / - up
    bristle: float = 0.0     # pins raised and longer 0..1
    rattle: int = 0          # pins shiver: 0 none, 1 / 2 the two jitter phases
    sniff: float = 0.0       # snout lifted (px)
    reach: float = 0.0       # snout pushed out (px)
    eyes: str = "open"       # open | shut | squeeze | wide | dizzy | x | peek
    light: float = 0.0       # 0..1 the belly light showing
    spin: float = 0.0        # ball: radians
    step: float = 0.0        # walk phase (radians); legs alternate
    kick: float = 0.0        # paddling phase (on its back)
    rock: float = 0.0        # on its back / sitting: px tilt
    wobble: float = 0.0      # the hatpins wobble (px at the pearl)
    tail: float = 0.0        # the thread swings (-1..1)
    sx: float = 1.0          # squash about the feet
    sy: float = 1.0
    splay: float = 0.0       # legs thrown out (the skid)
    paws: float = 0.0        # rear: forepaws up over the eyes 0..1
    fx: tuple = ()           # dust | skid | stars | pin_fly | pin_gone
    tilt: float = 0.0        # the drawn body turned about its feet (degrees, + = head up): the crash's lean
    t: float = 0.0           # an effect's own clock 0..1 (the flying candle)
    style: str = "pin"       # concepts only: pin (kept) | brush | wax


def with_(p: Pose, **kw) -> Pose:
    return replace(p, **kw)


class Draw:
    """One frame being built: the canvas, the pixels the rim pass must not touch, and the effects layer."""

    def __init__(self) -> None:
        self.cv = Canvas(FW, FH)
        self.fx = Canvas(FW, FH)
        self.pin = Canvas(FW, FH)   # the pins: thin needles drawn under the outlined body, never outlined themselves
        self.keep: set = set()

    def k(self, x, y, c) -> None:
        x, y = round(x), round(y)
        self.cv.put(x, y, c)
        self.keep.add((x, y))


# ---------------------------------------------------------------------------------------------------- small parts
def pins(dr: Draw, body: set, cx: float, cy: float, rx: float, ry: float, angs, ln: float, rattle: int,
         seed: int = 0) -> None:
    """Dressmaker's pins stuck in at the ellipse's surface along `angs` (degrees, 0 = east, 90 = south), each pushed
    in at its own slant (a pincushion, not a hedgehog's even spines): dark shafts, small heads (plum, a mauve, a 1 px
    stone glint where the moon finds them). Shafts never cover the body."""
    for i, a_deg in enumerate(angs):
        a = math.radians(a_deg)
        ex, ey = cx + math.cos(a) * (rx - 0.6), cy + math.sin(a) * (ry - 0.6)
        tilt = math.radians((((i * 7 + seed * 3) % 5) - 2) * 11.0)
        ux, uy = math.cos(a + tilt), math.sin(a + tilt)
        n = ln * (0.8 + 0.45 * (((i * 5 + seed) % 4) / 3.0))
        tx, ty = ex + ux * n, ey + uy * n
        if rattle:
            j = (1 if (i + rattle) % 2 == 0 else -1) * 0.9
            tx, ty = tx - uy * j, ty + ux * j
        lit = (-ux * 0.75 - uy * 0.66) > 0.15
        shaft = "deep" if lit or (i + seed) % 3 == 0 else "night"   # D9: dark steel, no moon-blue shafts
        pts = m_line(ex, ey, tx, ty)
        for (x, y) in pts[:-1]:
            if (x, y) not in body:
                dr.pin.put(x, y, shaft)
        hx, hy = pts[-1]
        if (hx, hy) in body:
            continue
        if lit:
            head = "stone" if (i + seed) % 4 == 0 else "mauve"
        else:
            head = "plum" if (i + seed) % 3 else "mauve"
        dr.pin.put(hx, hy, head)


def candle(dr: Draw, x: float, y: float, ang: float, h: int, wob: float = 0.0, drip: int = 1, glint: bool = False) -> None:
    """A snuffed candle stub pushed into the velvet at (x, y), leaning `ang` degrees from upright: 2 px of wax (a
    mauve lit side, plum in shadow), a melted rim, a drip, and a black wick bent over at the top (it ate the flame)."""
    a = math.radians(ang)
    ux, uy = math.sin(a), -math.cos(a)        # up the stub
    px_, py_ = math.cos(a), math.sin(a)       # across it (to the right)
    for s in range(h):
        bx, by = x + ux * s, y + uy * s
        dr.k(bx, by, "mauve" if s > 0 else "plum")
        dr.k(bx + px_, by + py_, "plum" if s > 0 else "dusk")
    if glint:
        dr.k(x + ux * (h - 1), y + uy * (h - 1), "stone")
    if drip and h >= 3:
        dr.k(x + ux * (h - 2) - px_, y + uy * (h - 2) - py_, "plum")
        dr.k(x + ux * (h - 3) - px_, y + uy * (h - 3) - py_, "plum")
    tx, ty = x + ux * h + 0.5 * px_, y + uy * h
    dr.k(tx + wob * 0.5, ty, "void")
    dr.k(tx + 1 + wob, ty - 1 + abs(wob) * 0.3, "void")


def bold_pins(dr: Draw, body: set, cx: float, cy: float, rx: float, ry: float, angs, ln: float, rattle: int,
              seed: int = 0) -> None:
    """The few long pins that make its silhouette at game size: drawn into the body (so the outline frames them),
    a 2 px base where they go into the velvet, a moon-blue shaft on the lit side (dusk in shadow), a pale head."""
    for i, a_deg in enumerate(angs):
        a = math.radians(a_deg)
        ex, ey = cx + math.cos(a) * (rx - 1.0), cy + math.sin(a) * (ry - 1.0)
        tilt = math.radians((((i * 3 + seed) % 3) - 1) * 9.0)
        ux, uy = math.cos(a + tilt), math.sin(a + tilt)
        n = ln * (0.9 + 0.25 * (((i * 5 + seed) % 3) / 2.0))
        tx, ty = ex + ux * n, ey + uy * n
        if rattle:
            j = (1 if (i + rattle) % 2 == 0 else -1) * 0.9
            tx, ty = tx - uy * j, ty + ux * j
        lit = (-ux * 0.75 - uy * 0.66) > 0.0
        pts = [q for q in m_line(ex, ey, tx, ty) if q not in body]
        if not pts:
            continue
        b0 = pts[0]
        dr.k(b0[0] + (1 if abs(ux) < 0.7 else 0), b0[1] + (1 if abs(ux) >= 0.7 else 0), "deep" if lit else "night")
        for j, (x, y) in enumerate(pts[:-1]):   # D9: dark steel, the moon on the last px under the head
            dr.k(x, y, ("mauve" if j == len(pts) - 2 and j > 0 else "plum") if lit else "dusk")
        hx, hy = pts[-1]
        dr.k(hx, hy, "stone" if lit and (i + seed) % 3 == 0 else "mauve")


def surface_pins(dr: Draw, body: set, cx: float, cy: float, rx: float, ry: float, spots, seed: int = 0) -> None:
    """Pins pushed into the visible face of the cushion (not only its edge): a head (plum / mauve, one stone glint)
    and a 1-2 px shaft slanting into the velvet. `spots` are (u, v) in -1..1 across the body's ellipse."""
    for i, (u, v) in enumerate(spots):
        x, y = round(cx + u * rx), round(cy + v * ry)
        if (x, y) not in body:
            continue
        lit = u + v < 0.0
        dr.k(x, y, "mauve" if lit else "plum")       # the head
        if (x, y + 1) in body:
            dr.k(x, y + 1, "void")                       # its shadow on the velvet
        if (x - 1, y) in body and lit:
            dr.k(x - 1, y, "dusk")


def hatpin(dr: Draw, x: float, y: float, ang: float, h: int, wob: float = 0.0, glint: bool = True) -> None:
    """A long hatpin pushed into the velvet at (x, y), leaning `ang` degrees from upright: a fine shaft standing well
    above the dressmaker's pins, and a round pearl head (2x2: mauve, a stone glint, a plum underside) set off by a
    dark ring so it catches the eye even at night."""
    a = math.radians(ang)
    ux, uy = math.sin(a), -math.cos(a)
    for s in range(h):
        dr.pin.put(x + ux * s + (wob * s / h), y + uy * s, "deep")   # D9: no moon-blue shaft
    hx, hy = round(x + ux * h + wob), round(y + uy * h)
    head = ((0, -1, "stone" if glint else "mauve"), (1, -1, "mauve"), (0, 0, "plum"), (1, 0, "dusk"))
    for (dx, dy, c) in head:
        dr.pin.put(hx + dx, hy + dy, c)


def thimble_side(dr: Draw, x: float, y: float) -> None:
    """The pewter thimble over the snout, seen side-on: a 3x3 cap, a stone glint, a dimple, its rolled rim."""
    x, y = round(x), round(y)
    for (dx, dy, c) in ((0, -1, "mauve"), (1, -1, "mauve"), (0, 0, "mauve"), (1, 0, "dusk"), (2, 0, "plum"),
                        (0, 1, "plum"), (1, 1, "plum"), (2, -1, "plum"), (-1, 0, "plum"), (-1, -1, "mauve"),
                        (-1, 1, "dusk")):
        dr.k(x + dx, y + dy, c)
    dr.k(x, y - 1, "stone")


def thimble_front(dr: Draw, x: float, y: float) -> None:
    """From the front: the snout runs down to a small pewter cap on its tip."""
    x, y = round(x), round(y)
    for (dx, dy, c) in ((0, -1, "plum"), (-1, 0, "mauve"), (0, 0, "mauve"), (1, 0, "plum"), (-1, 1, "plum"),
                        (0, 1, "dusk"), (1, 1, "dusk")):
        dr.k(x + dx, y + dy, c)
    dr.k(x - 1, y, "stone")


def eye(dr: Draw, x: float, y: float, kind: str, glint_dx: int = 0) -> None:
    """A black button sewn on for an eye (3x3: a dark rim, two thread holes, one cold glint), or its states."""
    x, y = round(x), round(y)
    if kind in ("shut", "squeeze"):  # the button turned edge-on: a dark slit, a pucker of thread
        dr.k(x, y + 1, "void"); dr.k(x + 1, y + 1, "void"); dr.k(x + 2, y + (1 if kind == "shut" else 0), "void")
        return
    if kind == "x":  # the thread crossed over the button
        for (dx, dy) in ((0, 0), (2, 0), (1, 1), (0, 2), (2, 2)):
            dr.k(x + dx, y + dy, "void")
        dr.k(x + 1, y, "night"); dr.k(x, y + 1, "night"); dr.k(x + 2, y + 1, "night"); dr.k(x + 1, y + 2, "night")
        return
    if kind == "peek":  # just the top of the button over the curl
        dr.k(x, y + 1, "night"); dr.k(x + 1, y + 1, "void"); dr.k(x + 2, y + 1, "night"); dr.k(x + glint_dx, y + 1, "ice")
        return
    for (dx, dy) in [(-1, -1), (0, -1), (1, -1), (2, -1), (-1, 0), (-1, 1)]:   # D9: the felt round the button lit, so
        if dr.cv.get(x + dx, y + dy) is not None:                                # the eye never sinks into the dome
            dr.k(x + dx, y + dy, "plum" if dy == -1 and 0 <= dx <= 1 else "dusk")
    for dy in range(3):
        for dx in range(3):
            dr.k(x + dx, y + dy, "void")
    if kind == "dizzy":  # the button spun round on its thread: the thread knot slid to the edge
        dr.k(x + 2, y + 2, "mauve"); dr.k(x, y, "deep")
        return
    dr.k(x + 1, y + 1, "stone")      # the thread through the button's holes: a pale knot for a pupil (D9: brighter)
    dr.k(x + glint_dx * 2, y, "ice")
    if kind == "wide":
        dr.k(x + 1, y + 1, "stone")


def seam_light(dr: Draw, pts, light: float, step: int = 2, phase: int = 0) -> None:
    """The belly seam: stitches along `pts`; with light the gaps between them glow. At rest (light < 0.2) only one
    stitch leaks: an ember asleep in the middle of the seam."""
    if 0.05 < light < 0.2:
        for i, (x, y) in enumerate(pts):
            if (i + phase) % step == 0:
                dr.k(x, y, "night")
        if pts:
            dr.k(*pts[len(pts) // 2], "wine")
        return
    for i, (x, y) in enumerate(pts):
        st = (i + phase) % step == 0
        if light <= 0.05:
            if st:
                dr.k(x, y, "dusk")
            continue
        if st:
            dr.k(x, y, "night")
        else:
            lv = light * (0.75 + 0.25 * math.sin(i * 1.7 + phase))
            dr.k(x, y, "gold" if lv > 0.85 else ("apricot" if lv > 0.6 else ("coral" if lv > 0.3 else "wine")))


def glow_patch(dr: Draw, cx: float, cy: float, rx: float, ry: float, light: float) -> None:
    """The split seam showing the stolen light: wine at the lips, then coral, apricot, a gold core."""
    if light <= 0.05:
        return
    for (k, col) in ((1.0, "wine"), (0.72, "coral"), (0.45, "apricot"), (0.22, "gold")):
        if k < 0.3 and light < 0.6:
            continue
        for (x, y) in m_ell(cx, cy, max(0.6, rx * k * (0.6 + 0.4 * light)), max(0.5, ry * k * (0.7 + 0.3 * light))):
            dr.k(x, y, col)


def quilting(dr: Draw, body: set, top: tuple, ends, lit_side: bool = True, reach: float = 0.55) -> None:
    """The tufting: seams pulled in from the top button to the base (void), bowing out like a pumpkin's; the next
    lobe's lit lip just right of each seam (dusk), and the button sunk in a dimple at the top."""
    tx, ty = top
    for (ex, ey) in ends:
        mx, my = (tx + ex) / 2 + (ex - tx) * 0.55, (ty + ey) / 2 - 1.0
        prev = None
        for i in range(round(11 * reach)):
            t = i / 10.0
            x = (1 - t) ** 2 * tx + 2 * (1 - t) * t * mx + t * t * ex
            y = (1 - t) ** 2 * ty + 2 * (1 - t) * t * my + t * t * ey
            p = (round(x), round(y))
            if p == prev or p not in body:
                continue
            prev = p
            dr.cv.put(*p, "void")
            if lit_side and (p[0] + 1, p[1]) in body and dr.cv.get(p[0] + 1, p[1]) not in ("void",):
                dr.cv.put(p[0] + 1, p[1], "dusk")
    for (x, y) in ((tx, ty - 1), (tx - 1, ty - 1), (tx + 1, ty - 1)):
        if (x, y - 1) not in body:
            dr.cv.put(x, y, None)                     # the dimple the button pulls in
    dr.k(tx, ty, "plum")
    dr.k(tx - 1, ty, "mauve")


def thread_tail(dr: Draw, x: float, y: float, swing: float, down: bool = False) -> None:
    """The loose thread behind it, the needle still on the end: a plum thread, a 3 px needle with a stone eye."""
    if down:
        pts = [(x, y), (x + swing * 0.5, y + 1), (x + swing, y + 2), (x + swing * 1.2, y + 3)]
        nx, ny = x + swing * 1.2, y + 3
        for (a, b) in pts:
            dr.k(a, b, "plum")
        dr.k(nx, ny + 1, "mauve"); dr.k(nx, ny + 2, "dusk"); dr.k(nx, ny + 1, "stone")
        return
    pts = [(x, y), (x - 1, y + 1 + 0.4 * swing), (x - 2, y + 2 + swing * 0.4)]
    for (a, b) in pts:
        dr.k(a, b, "plum")
    nx, ny = x - 3, y + 2 + swing * 0.4
    dr.k(nx, ny, "stone"); dr.k(nx - 1, ny + 0.5, "mauve"); dr.k(nx - 2, ny + 1, "dusk")


def legs(dr: Draw, xs, base: float, step: float, far=(), splay: float = 0.0) -> None:
    """Tiny stub legs (2 px wide, 2 tall), the far ones darker; a hop lifts alternate pairs."""
    for i, x in enumerate(xs):
        lift = max(0.0, math.sin(step + (0 if i % 2 == 0 else math.pi))) * 1.4
        xx = x + (splay * (1 if x > AX else -1))
        col = "void" if i in far else "night"
        for yy in (base - 1 - lift, base - lift):
            dr.cv.put(xx, yy, col)
            dr.cv.put(xx + 1, yy, col)
        dr.cv.put(xx + 1, base - lift, "dusk" if i not in far else "night")


def dust(dr: Draw, x: float, y: float, n: int, back: int = -1, seed: int = 0) -> None:
    for i in range(n):
        dr.fx.put(x + back * (2 + i * 3) + ((i + seed) % 2), y - (i % 2), "mauve" if i == 0 else "dusk")


def stars(dr: Draw, x: float, y: float, ph: float, n: int = 2) -> None:
    """Dizzy: small cold sparks circling over its head (a sky cross with an ice heart; never the warm light)."""
    for i in range(n):
        a = ph + i * (math.tau / n)
        sx, sy = round(x + math.cos(a) * 5.5), round(y + math.sin(a) * 1.8)
        front = math.sin(a) > -0.3
        for (dx, dy) in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            dr.fx.put(sx + dx, sy + dy, "sky" if front else "deep")
        dr.fx.put(sx, sy, "ice" if front else "blue")
