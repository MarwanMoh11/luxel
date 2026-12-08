#!/usr/bin/env python3
"""The Collector (kind `snatcher`, D4E): the pose, palettes and the bird's parts, drawn at final size.

A thin magpie in a ragged tailcoat of feathers: the long forked tail is the coat's two tails, the folded wings its
frayed skirts, a raised ruff at the nape its collar. The beak is a long hooked mask, carved, a step lighter than the
bird (the Keeper's bell), the eye a cold glint in a dark hole of it. Its toes are fingers, far too long, with pale
nails. Round its neck, on a thread, it wears the lamp glass it has stolen: the only warm light on it. It counts it.

Values (BRIEF_D4E, the Curfew Keeper's): the body in void and night, the iridescent wings and tail night with a deep
sheen, the pied belly and the shoulder patches dusk/plum, the mask plum/mauve, stone only on the nails, the hook's tip
and two moonlit peaks (the bill's ridge, the shoulder's front feather), and the stolen glass (wine, coral, apricot,
gold) the one warm thing. No baked shadow: the void outline under the feet grounds it.
D9 (2026-12-07, docs/fullgame/compete/work/D9_COLLECTORS.md): no baked moon-blue rim any more (it stole the read from
the face); collector_light.moon_plane puts the lit plane one pixel inside the edge in the dark ramp, and catch()
clusters light the crown, a carved brow over each eye, the bill's ridge, the shoulder's top row, the wing's fold and
wrist, the tail's shaft and the pied breast.

Frames are 48x44 with the feet on the anchor (24, 34), as the brain's sheet always was.
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass, field, replace
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from warden_parts import Canvas, m_ell, m_line, m_poly  # noqa: E402
from collector_light import catch  # noqa: E402

FW, FH = 48, 44
AX, AY = 24, 34

BODY = ("void", "night", "dusk")      # the black of a magpie
# D9 A/B switch (D9_COLLECTORS.md): "plane" = the shipped look (no baked blue rim; a plum lit plane one pixel in, catches);
# "baked" = the pre-D9 baked moon edge kept, plus the same catches (in-game night blind reads preferred the old edge).
# D9 INTEGRATE (2026-12-07): "baked" ships: with the steady rim faint and muted (luxel/data/foe_rims.json) Codex blind
# picked it 4/4 in game (overall 8.5 vs 7.5; D9_INTEGRATE.md). Delete __pycache__ here after flipping (stale bytecode).
D9_LOOK = "baked"
SHEEN = ("void", "night", "dusk") if D9_LOOK == "plane" else ("void", "night", "deep")   # wings and tail: black, a sheen
PIED = ("dusk", "plum", "plum")       # the "white" of a magpie, a step lighter, never pale (mauve on its lit edge)
MASK = ("dusk", "plum", "mauve")      # the hooked beak-mask
GLASS = ("wine", "coral", "apricot", "gold")   # the stolen lamp glass, dim to bright


@dataclass
class Pose:
    d: str = "side"                 # side (faces right) | front (faces down) | back (faces up)
    bob: float = 0.0                # whole bird down (+) / up (-)
    alt: float = 0.0                # body raised off the ground (flight); the feet hang below it
    pitch: float = -38.0            # side: body axis in degrees (- = front end up)
    crouch: float = 0.0             # 0..1 sinks on its legs (tell)
    head: tuple[float, float] = (0.0, 0.0)   # head offset from its seat
    cock: int = 0                   # head cocked: side -1 up / 1 down; front/back tilted
    dip: float = 0.0                # 0..1 head bent down to the glass at its throat (counting)
    beak: float = 0.0               # 0 shut .. 1 agape
    eye: str = "open"               # open | wide | shut | roll | narrow
    wing: str = "fold"              # fold | spread | droop | swept
    wa: float = 0.0                 # spread wing angle, degrees (+ up, - down)
    tail: float = 0.0               # tail angle offset (+ up)
    fan: float = 0.0                # 0..1 the two tails spread apart
    feet: str = "stand"             # stand | lift | reach | grab | clutch | tuck | pin | splay
    finger: float = 0.0             # 0..1 the fingers spread open
    glass: float = 0.35             # 0..1 how bright the stolen glass burns
    count: int = -1                 # which bead it is tapping (-1 none)
    ruff: float = 0.0               # 0..1 feathers puffed (baffled, struck)
    loose: tuple = ()               # loose feathers: ((dx, dy, colour), ...) from the body centre
    streak: float = 0.0             # 0..1 speed streaks behind (the dive)
    gulp: float = 0.0               # 0..1 a swallowed bolt going down the throat
    extra: dict = field(default_factory=dict)


def with_(p: Pose, **kw) -> Pose:
    return replace(p, **kw)


# ------------------------------------------------------------------------------------------------------------ masks
def m_rell(cx: float, cy: float, rx: float, ry: float, deg: float) -> set:
    """A rotated ellipse (rx along the axis at `deg`)."""
    a = math.radians(deg)
    ca, sa = math.cos(a), math.sin(a)
    r = max(rx, ry) + 2
    out = set()
    for y in range(math.floor(cy - r), math.ceil(cy + r) + 1):
        for x in range(math.floor(cx - r), math.ceil(cx + r) + 1):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            u = (dx * ca + dy * sa) / max(rx, 0.3)
            v = (-dx * sa + dy * ca) / max(ry, 0.3)
            if u * u + v * v <= 1.0:
                out.add((x, y))
    return out


def polar(x: float, y: float, deg: float, r: float) -> tuple[float, float]:
    a = math.radians(deg)
    return x + math.cos(a) * r, y + math.sin(a) * r


def _ragged(cv: Canvas, mask: set, every: int = 2, side: str = "bottom") -> None:
    """Fray an edge: every other pixel on the given edge is cut away (the tailcoat's worn hem)."""
    cut = []
    for (x, y) in mask:
        if side == "bottom" and (x, y + 1) not in mask and (x + y) % every == 0:
            cut.append((x, y))
        if side == "right" and (x + 1, y) not in mask and (x + y) % every == 0:
            cut.append((x, y))
        if side == "left" and (x - 1, y) not in mask and (x + y) % every == 0:
            cut.append((x, y))
    for (x, y) in cut:
        cv.px.pop((x, y), None)


# ------------------------------------------------------------------------------------------------------------- glass
def glass_beads(cv: Canvas, pts: list, p: Pose, keep: set, prism=None) -> None:
    """The stolen lamp glass on its thread: small beads dim wine until the light finds them, the tapped one flares;
    `prism` is the biggest piece, a shard of a lamp's chimney (2x2), the warm light that names it."""
    for i, (x, y) in enumerate(pts):
        lvl = p.glass * (0.75 + 0.5 * ((i * 37) % 5) / 4.0)
        if p.count >= 0:
            lvl = 0.2 if i > p.count else (1.0 if i == p.count else 0.55)
        k = 0 if lvl < 0.3 else (1 if lvl < 0.6 else (2 if lvl < 0.85 else 3))
        cv.put(x, y, GLASS[k])
        keep.add((round(x), round(y)))
    if prism is not None:
        x, y = round(prism[0]), round(prism[1])
        hot = p.glass if p.count < 0 else (1.0 if p.count >= len(pts) else 0.4)
        if hot >= 0.9:
            cells = ("cream", "gold", "apricot", "coral")
        elif hot >= 0.3:
            cells = ("gold", "apricot", "coral", "wine")     # it always holds a little light: the core never goes out
        elif hot > 0.05:
            cells = ("apricot", "coral", "wine", "wine")
        else:
            cells = ("coral", "wine", "wine", "plum")         # baffled: its light gone, one ember left
        for (q, c) in zip(((x, y), (x + 1, y), (x, y + 1), (x + 1, y + 1)), cells):
            cv.put(q[0], q[1], c)
            keep.add(q)


# ------------------------------------------------------------------------------------------------------------- legs
def leg(lg: Canvas, x0, y0, x1, y1, c: str = "dusk") -> None:
    """Legs and fingers go on their own layer: 1 px, no rim, no full outline (it would make them 3 px posts)."""
    lg.line(x0, y0, x1, y1, c)


def leg_shade(lg: Canvas) -> None:
    """A void pixel on the shadow side of each leg pixel: thin, but it holds on pale paving and dark lawn alike."""
    src = dict(lg.px)
    for (x, y), c in src.items():
        if c in ("dusk", "night", "plum") and (x + 1, y) not in src and (x + 1, y + 1) not in src:
            lg.px[(x + 1, y)] = "void"


def fingers(lg: Canvas, keep: set, x, y, rays, nail: str = "stone", p_knuckles: bool = False) -> None:
    """Toes far too long, like fingers: each ray a line with a plum knuckle and a pale nail at its end."""
    for (ex, ey) in rays:
        lg.line(x, y, x + ex, y + ey, "dusk")
        lg.put(x + ex * 0.5, y + ey * 0.5, "plum") if abs(ex) + abs(ey) >= 3 and p_knuckles else None
        lg.put(x + ex, y + ey, nail)
        keep.add((round(x + ex), round(y + ey)))


# -------------------------------------------------------------------------------------------------------- side view
def side(cv: Canvas, fx: Canvas, lg: Canvas, p: Pose, keep: set) -> None:
    g = AY + p.bob
    bx = AX - 1.0
    by = g - 9.0 + 2.0 * p.crouch - p.alt
    pitch = p.pitch
    if p.wing == "spread":                                       # the far wing, behind it all, unlit
        sh = polar(bx, by, pitch, 2.0)
        _wing_side(cv, (sh[0] - 1.0, sh[1] - 1.0), p.wa + 8, 12.0 if p.alt > 0 else 10.0, far=True)
    elif p.wing == "droop":                                      # baffled: the far wing hangs open too
        sh = polar(bx, by, pitch, 2.0)
        _wing_side(cv, (sh[0] + 1.0, sh[1] - 0.5), -40 + p.wa, 9.0, far=True)
    _tails_side(cv, p, bx, by, pitch)
    _legs_side(lg, p, bx, by, g, keep)
    body = m_rell(bx, by, 6.0 + 0.5 * p.ruff, 3.9 + 0.8 * p.ruff, pitch)
    chest = polar(bx, by, pitch, 2.6)
    body |= m_ell(chest[0] + 0.4, chest[1] + 0.6, 3.1 + 0.4 * p.ruff, 3.3 + 0.4 * p.ruff)
    cv.shade(body, BODY, ks=1)
    bel = m_rell(bx + 2.0, by + 2.4, 4.0, 2.4, pitch + 20) & body   # the pied belly, a step lighter
    cv.shade(bel, PIED, ks=1)
    for (x, y) in bel:
        if ((x, y - 1) not in bel or (x - 1, y) not in bel) and cv.get(x, y) == "plum":
            cv.put(x, y, "mauve")
    sh = polar(bx, by, pitch, 2.4)
    if p.wing == "fold":
        _wing_folded_side(cv, sh, pitch, p)
    elif p.wing == "droop":
        _wing_side(cv, (sh[0] - 0.5, sh[1] + 0.5), -112 + p.wa, 10.5, far=False)   # flung down past its chest
    elif p.wing == "swept":
        _wing_side(cv, (sh[0], sh[1] - 0.5), 180 + pitch + 6 + p.wa, 12.0, far=False, swept=True)
    else:
        _wing_side(cv, sh, p.wa, 13.0 if p.alt > 0 else 11.0, far=False)
    _head_side(cv, fx, p, bx, by, keep)


def _tails_side(cv: Canvas, p: Pose, bx: float, by: float, pitch: float) -> None:
    """The coat's two tails: long, forked, iridescent, frayed at the ends; they nearly sweep the ground."""
    rump = polar(bx, by, pitch, -4.6)
    ta = pitch + 180 - 4 - p.tail
    for k, spread in enumerate((-(2.5 + 8 * p.fan), 3.5 + 8 * p.fan)):
        t1 = polar(rump[0], rump[1], ta + spread * 0.2, 6.0)
        t2 = polar(rump[0], rump[1], ta + spread, 13.0 - k * 2.0)
        m = m_poly([(rump[0] + 0.5, rump[1] - 1.4), (t1[0], t1[1] - 1.0), (t2[0], t2[1] - 0.4), (t2[0] + 0.6, t2[1] + 0.8),
                    (t1[0] + 0.4, t1[1] + 1.2), (rump[0] + 0.8, rump[1] + 1.6)])
        cv.shade(m, SHEEN if k == 0 else ("void", "void", "night"), ks=1)
        if k == 0:   # D9: the sheen down the near tail is a plum shaft line (was one deep pixel), mauve where it bends
            for j, f in enumerate((0.2, 0.45, 0.7)):
                q = (t1[0] + (t2[0] - t1[0]) * (f - 0.2) / 0.8, t1[1] - 0.3 + (t2[1] - t1[1]) * (f - 0.2) / 0.8)
                if (round(q[0]), round(q[1])) in m and (round(q[0]), round(q[1])) in cv.px:
                    cv.put(q[0], q[1], "mauve" if j == 0 else "plum")
            cv.put(t2[0] + 1, t2[1], None)                            # a frayed end


def _wing_folded_side(cv: Canvas, sh, pitch: float, p: Pose) -> None:
    """The folded wing over the flank: a dark skirt of feathers with the white shoulder patch (plum here) along its
    top, its primaries running back over the tails, the hem frayed."""
    x0, y0 = sh
    t = polar(x0, y0, pitch + 180 - 2, 10.0)
    elbow = polar(x0, y0, pitch + 180 - 40, 4.5)
    m = m_poly([(x0 + 1.5, y0 - 1.8), (x0 - 2.0, y0 - 2.8), (t[0], t[1] - 0.6), (t[0] - 0.3, t[1] + 0.9),
                (elbow[0], elbow[1] + 0.5), (x0 + 0.8, y0 + 1.2)])
    cv.shade(m, SHEEN, ks=1)
    _ragged(cv, {q for q in m if q[0] < x0 - 3.5}, 2, "bottom")
    stripe = m_poly([(x0 + 1.5, y0 - 1.8), (x0 - 5.0, y0 - 2.0), (x0 - 4.5, y0 + 0.2), (x0 + 0.8, y0 + 0.8)]) & m
    for (x, y) in stripe:   # the magpie's white shoulder (D9 "plane": its top row all mauve; both: the front feather stone)
        top = (x, y - 1) not in stripe
        cv.put(x, y, "mauve" if (top and (D9_LOOK == "plane" or (x + y) % 2 == 0)) else "plum")
    if stripe:
        fq = max((q for q in stripe if (q[0], q[1] - 1) not in stripe), key=lambda q: q[0])
        cv.put(fq[0], fq[1], "stone")
    # D9: the fold. The stripe runs on as a plum crease where the coverts lie over the primaries, catching the moon
    # at its knuckle; the frayed hem's feather tips catch it too (every other one, plum)
    for f in (0.0, 0.25, 0.5, 0.75):
        q = (x0 - 4.5 + (t[0] + 1.5 - (x0 - 4.5)) * f, y0 + 0.4 + (t[1] - 0.2 - (y0 + 0.4)) * f)
        if (round(q[0]), round(q[1])) in cv.px and (round(q[0]), round(q[1])) in m:
            cv.put(q[0], q[1], "mauve" if f == 0.25 else "plum")
    for (x, y) in m:
        if x < x0 - 2 and (x, y + 1) not in m and (x, y) in cv.px and x % 2 == 0:
            cv.put(x, y, "plum")


def _wing_side(cv: Canvas, sh, wa: float, L: float, far: bool, swept: bool = False) -> None:
    """A spread wing from the side: wa is the angle up from straight back (90 up, 0 back, - down); swept: wa is the
    screen angle of the tip. Broad near the body, the fingered primaries notched at the tip."""
    x0, y0 = sh
    tip = polar(x0, y0, wa if swept else 180 + wa, L)
    a = math.radians(ang_of(sh, tip))
    nx, ny = -math.sin(a), math.cos(a)            # the normal: the trailing edge side (behind the stroke)
    if (not swept) and wa > 0:
        nx, ny = -nx, -ny
    w = 2.0 if swept else 5.2
    q1 = (x0 + (tip[0] - x0) * 0.35, y0 + (tip[1] - y0) * 0.35)
    q2 = (x0 + (tip[0] - x0) * 0.75, y0 + (tip[1] - y0) * 0.75)
    pts = [(x0 + 1.5, y0 - 0.8), (q1[0] - nx * 1.2, q1[1] - ny * 1.2), (q2[0] - nx * 0.8, q2[1] - ny * 0.8), tip,
           (q2[0] + nx * w * 0.8, q2[1] + ny * w * 0.8), (q1[0] + nx * w, q1[1] + ny * w), (x0 - 1.0, y0 + 2.2)]
    m = m_poly(pts)
    cv.shade(m, ("void", "void", "night") if far else SHEEN, ks=1)
    for k in (0.55, 0.75):  # the fingered primaries: notches cut in the trailing edge near the tip
        q = (x0 + (tip[0] - x0) * k + nx * w * 0.85 * (1.1 - k), y0 + (tip[1] - y0) * k + ny * w * 0.85 * (1.1 - k))
        cv.put(q[0], q[1], None)
    if not far:  # D9: the wrist (the wing's bend on its leading edge) catches the moon
        wr = (round(q1[0] - nx * 0.6), round(q1[1] - ny * 0.6))
        if wr in m and wr in cv.px:
            cv.put(wr[0], wr[1], "mauve")
        wr2 = (round((x0 + q1[0]) * 0.5 - nx * 0.4), round((y0 + q1[1]) * 0.5 - ny * 0.4))
        if wr2 in m and wr2 in cv.px:
            cv.put(wr2[0], wr2[1], "plum")
    if not far:  # the flash of the primaries (a magpie's white, plum here) and the shoulder patch
        for q in m_ell(q2[0] + nx * w * 0.35, q2[1] + ny * w * 0.35, 1.3, 1.3) & m:
            cv.put(q[0], q[1], "dusk" if (q[0] + q[1]) % 2 else "plum")
        for q in m_ell(x0 - 0.5, y0 - 0.2, 1.6, 1.2) & m:
            cv.put(q[0], q[1], "plum")


def ang_of(a, b) -> float:
    return math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))


def _legs_side(lg: Canvas, p: Pose, bx: float, by: float, g: float, keep: set) -> None:
    """Thin legs, and toes far too long, like fingers, the nails pale."""
    hip = (bx + 0.5, by + 3.4)
    ft = p.feet
    if ft in ("stand", "lift", "pin"):
        for k, dx in enumerate((-0.5, 1.5)):
            fx0 = bx + dx
            if ft == "lift" and k == 1 and p.count >= 0:       # the hand lifted to its throat: it picks at the glass
                kx, ky = bx + 7.0, by + 5.5
                leg(lg, hip[0] + 0.5, hip[1], kx, ky)
                fingers(lg, keep, kx, ky, ((1, -3), (3, -2), (3, 0)))
                continue
            if ft == "lift" and k == 1:                       # one hand raised, the fingers flexing
                kx, ky = bx + 3.0, by + 5.5
                leg(lg, hip[0] + 0.5, hip[1], kx, ky)
                if p.extra.get("hold"):
                    for (dx, dy, c) in ((3, -3, "gold"), (4, -3, "apricot"), (3, -2, "coral"), (4, -2, "wine")):
                        lg.put(kx + dx, ky + dy, c)
                        keep.add((round(kx + dx), round(ky + dy)))
                fingers(lg, keep, kx, ky, ((3, -2), (3, 0) if p.finger > 0.5 else (2, 1), (1, 2)))
                continue
            if ft == "pin" and k == 1:                        # its prize held down in front of it
                kx, ky = bx + 3.0, g + 2.0
                leg(lg, hip[0] + 0.5, hip[1], bx + 3.0, g - 1.5)
                leg(lg, bx + 3.0, g - 1.5, kx, ky)
                fingers(lg, keep, kx, ky, ((3, 0), (3, 2), (1, 3)))
                continue
            leg(lg, hip[0] + (0 if k else -0.5), hip[1], fx0, g - 1)
            fingers(lg, keep, fx0, g, ((4, 0), (3, 1)) if k == 1 else ((3, 0),))
            lg.put(fx0 - 1, g, "dusk")                        # the hind toe
        return
    if ft in ("reach", "grab", "splay"):                      # thrust out, the fingers spread wide
        sp = p.finger
        if ft == "grab":
            kx, ky = bx + 1.5, by + 7.0
            rays = ((2, 3), (0, 4), (-2, 3), (3, 1 + sp))
        elif ft == "splay":   # the hand that will take it: raised forward, every long finger fanned open
            kx, ky = bx + 8.5 + sp, by + 3.5 - sp
            rays = ((3 + sp, -3 - sp), (5 + sp, 0), (3 + sp, 3 + sp), (-1, 3))
        else:
            kx, ky = bx + 6.5, by + 4.0
            rays = ((3 + sp, -1 - 2 * sp), (4 + sp, 0.5), (3, 2 + 2 * sp), (-1, 2))
        leg(lg, hip[0], hip[1], kx, ky, "plum" if ft == "splay" else "dusk")
        leg(lg, hip[0] - 1, hip[1] + 0.5, (kx - 1.5) if ft != "splay" else bx, (ky + 0.5) if ft != "splay" else AY + p.bob, "night")
        fingers(lg, keep, kx, ky, rays)
        return
    if ft == "clutch":                                        # closed round something hanging below it
        kx, ky = bx + 1.0, by + 6.5 + p.extra.get("reach", 0.0)
        leg(lg, hip[0], hip[1], kx, ky)
        leg(lg, hip[0] - 1, hip[1], kx - 1, ky, "night")
        fingers(lg, keep, kx, ky, ((-2, 1), (-2, 3), (2, 1), (2, 3)))   # wrapped round the bail / round Pip
        return
    leg(lg, hip[0], hip[1], hip[0] - 2.5, hip[1] + 1.5, "night")   # tucked up in flight, fingers trailing
    fingers(lg, keep, hip[0] - 2.5, hip[1] + 1.5, ((-3, 0.5),))


def _head_side(cv: Canvas, fx: Canvas, p: Pose, bx: float, by: float, keep: set) -> None:
    """The head on its neck, the collar ruff at the nape, the beak-mask and the eye, the glass at the throat."""
    nk = polar(bx, by, p.pitch, 5.0)
    hx = round(nk[0] + 1.0 + p.head[0] + 2.0 * p.dip)
    hy = round(nk[1] - 1.8 + p.head[1] + 3.0 * p.dip)
    cv.shade(m_poly([(nk[0] - 2.2, nk[1] - 0.5), (hx - 2.0, hy), (hx + 1.8, hy + 1.0), (nk[0] + 2.2, nk[1] + 1.8)]), BODY, ks=1)
    skull = m_ell(hx + 0.3, hy - 0.2, 3.0 + 0.3 * p.ruff, 2.7 + 0.4 * p.ruff)
    cv.shade(skull, BODY, ks=1)
    cv.head = set(skull)                                      # D9: moon_edge lifts the head's edge a step
    rr = round(p.ruff * 1.5)                                  # the collar: feathers raised at the nape
    for (dx, dy) in ((-3 - rr, -1), (-3 - rr, 1), (-2, -3 - rr)):
        cv.put(hx + dx, hy + dy, "night")
    cv.put(hx - 2, hy - 2, "night")
    # the beak-mask: a long hooked bill in carved plum, the mask running back round the eye
    tilt = 1.4 * p.dip + 0.6 * p.cock
    gape = 2.2 * p.beak
    x0, y0 = hx + 1.5, hy - 0.5
    bill = m_poly([(x0 - 2.0, y0 - 1.5), (x0 + 1.0, y0 - 1.4), (x0 + 5.5, y0 - 0.2 + tilt), (x0 + 6.4, y0 + 1.3 + tilt),
                   (x0 + 5.5, y0 + 1.5 + tilt), (x0 + 1.5, y0 + 0.7), (x0 - 1.5, y0 + 1.0)])
    cv.shade(bill, MASK, ks=1)
    cv.shade(m_poly([(x0 + 0.8, y0 + 1.2), (x0 + 4.6, y0 + 1.3 + tilt + gape), (x0 + 4.4, y0 + 2.1 + tilt + gape),
                     (x0 + 0.8, y0 + 2.0 + gape * 0.4)]), ("void", "dusk", "plum"), ks=1)
    if gape > 0.5:
        for x in range(round(x0 + 1), round(x0 + 4.5)):
            cv.put(x, round(y0 + 1.4 + tilt * (x - x0) / 5.5 + gape * 0.5), "void")
    tip = (round(x0 + 6), round(y0 + 1.6 + tilt))
    cv.put(tip[0], tip[1], "stone")                           # the hook's worn tip
    keep.add(tip)
    cv.put(x0 + 2, y0 - 1, "mauve")                           # the carved ridge catches the moon
    cv.put(x0 + 3, y0 - 1 + round(tilt * 0.4), "mauve")
    # D9 runs the ridge along the bill's top row (the two pixels above included), its peak stone like the frog's cap
    ix = math.floor(x0)
    ridge = bill | {(round(x0 + 2), round(y0 - 1)), (round(x0 + 3), round(y0 - 1 + round(tilt * 0.4)))}
    for k, c in enumerate(("mauve", "stone", "mauve", "mauve", "plum")):
        col = [q[1] for q in ridge if q[0] == ix + 1 + k]
        col = [y for y in col if (ix + 1 + k, y) in cv.px]
        if col:
            cv.put(ix + 1 + k, min(col), c)
            keep.add((ix + 1 + k, min(col)))
    # D9: the light moved inward from the rim: a plum sheen on the crown, a carved brow over the eye (mauve, its
    # back end plum), the nape's raised feathers lit at the tip
    catch(cv, keep, [(hx - 1, hy - 2), (hx - 2, hy - 1), (hx - 1, hy - 3)], ("plum", "plum", "mauve"))
    _eye_side(cv, p, hx, hy - 1, keep)
    if p.eye != "shut":
        catch(cv, keep, [(hx, hy - 2), (hx + 1, hy - 2), (hx + 2, hy - 2)], ("plum", "mauve", "mauve"))
    else:
        catch(cv, keep, [(hx + 1, hy - 2)], "plum")
    if p.extra.get("loupe"):                                  # concept B: a stolen lens screwed in one eye
        for (dx, dy, c) in ((0, -2, "apricot"), (2, -1, "coral"), (2, 0, "wine"), (0, 1, "wine"), (1, -2, "gold"),
                            (1, 0, "gold")):
            cv.put(hx + dx, hy - 1 + dy, c)
            keep.add((hx + dx, hy - 1 + dy))
        return
    if p.extra.get("hold"):                                   # concept C: the glass held up in its fingers
        return
    beads = [(hx - 1 + round(p.dip), hy + 3), (hx + round(p.dip), hy + 4), (hx + 1 + round(p.dip), hy + 4),
             (hx + 2 + round(p.dip), hy + 3)]
    cv.put(hx - 2 + round(p.dip), hy + 2, "mauve")            # the thread
    glass_beads(cv, beads[:3], p, keep, prism=(hx + 1 + round(p.dip), hy + 4))
    if p.gulp > 0:                                            # a swallowed bolt going down: the throat glows
        gy = round(hy + 2 + p.gulp * 4)
        cv.put(hx, gy, "gold")
        cv.put(hx + 1, gy, "apricot")
        keep.update({(hx, gy), (hx + 1, gy)})


def _eye_side(cv: Canvas, p: Pose, ex: int, ey: int, keep: set) -> None:
    """A dark hole in the mask, one cold glint (the frog's eye language)."""
    ex += 1
    if p.eye == "shut":
        cv.put(ex - 1, ey, "plum")
        cv.put(ex, ey, "void")
        return
    cv.put(ex - 1, ey, "void")
    cv.put(ex, ey, "void")
    cv.put(ex, ey + 1, "void")
    if p.eye == "roll":
        cv.put(ex - 1, ey + 1, "ice")
        keep.add((ex - 1, ey + 1))
        return
    cv.put(ex, ey, "ice")
    keep.add((ex, ey))
    if p.eye == "wide":
        cv.put(ex - 1, ey + 1, "sky")
        cv.put(ex + 1, ey, "void")
    elif p.eye == "narrow":
        cv.put(ex - 1, ey, "plum")
        cv.put(ex, ey - 1, "plum")
