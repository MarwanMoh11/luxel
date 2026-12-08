#!/usr/bin/env python3
"""The Grate Hound (kind `firedog`, D4E): palettes, the pose, and the hound drawn at its final size.

A gaunt cast-iron hound that walked off a hearth: its spine is an andiron's billet bar (riveted), its ribcage is a fire
grate far too deep for the stick legs under it (the wrong proportion), its feet are the andiron's scroll feet, and its
tail is the hearth's poker, hook and all (the domestic thing). Hot, the grate is full of live coals and the light comes
out between the bars, through the eye holes and the mouth: that fire is its one warm light. Cold, the grate is an empty
black cage with a little grey ash in the bottom. Values follow the Curfew Keeper and the Doorman (BRIEF_D4E): iron in
void and night, the head one step lighter (dusk, plum, a touch of mauve), the outline from warden_parts, stone only as
1 px rivets and glints. No baked shadow. Frames 52x44, anchor 24,40 (the brain's). D9 (2026-12-07, BRIEF_D9_ART): no
moon-blue rim (irons_light.rim_soft; a 1 px deep edge only on the stick legs, feet and poker, which sank into plum
brick without one); the light sits on the iron instead: the billet bar's lit top running on into the neck, the
haunch's round, the ribs' moonlit tops (the whole upper half when cold), the collar ring, joints, scroll curls, the
poker's glint, plum brows over the eye holes and a dim cold pinprick in an empty socket.
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass, field, replace
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from warden_parts import Canvas, m_ell, m_line, m_poly, outline  # noqa: E402
from irons_light import IRON_EDGE, form_light, rim_soft  # noqa: E402

FW, FH = 52, 44
AX, AY = 24, 40

IRON = ("void", "night", "dusk")      # body iron: shadow, mid, lit
FACE = ("night", "dusk", "plum")      # the head, one step lighter (as the Keeper's bell)
FIRE = ("wine", "coral", "apricot", "gold", "cream")


@dataclass
class Pose:
    d: str = "side"               # side (faces right) | front (faces down) | back (faces up)
    cold: bool = False            # the cold sheet: an empty black grate
    fire: float = 0.7             # 0..1 how hot the coals burn (hot sheet)
    core: float = 0.0             # 0..1 white-hot flare in the grate (the tell)
    seed: int = 0                 # coal flicker
    bob: float = 0.0              # whole body down (+)
    crouch: float = 0.0           # 0..1 chest dropped to the floor, rump up (the pounce)
    stretch: float = 0.0          # 0..1 thrown long (the leap)
    air: float = 0.0              # 0..1 paws off the floor, legs reaching
    land: float = 0.0             # 0..1 the slam: legs splayed, body flattened
    gait: float = 0.0             # -1..1 the trot: near fore / far hind swing (the other pair opposite)
    head: tuple[float, float] = (0.0, 0.0)
    jaw: float = 0.0              # 0..1 mouth open (fire inside when hot)
    eyes: str = "open"            # open | shut | half | wide | dim
    ears: str = "back"            # back | up | down
    tail: float = 35.0            # side: degrees the poker rises from straight back
    breath: float = 0.0           # 0..1 the grate swells
    tilt: float = 0.0             # degrees (stagger)
    loose: float = 0.0            # -1..1 a sprung rib bar swinging (stagger)
    steam: float = 0.0            # 0..1 steam out of the bars (quench, cold recover)
    smoke: float = 0.0            # 0..1 a puff of ash from the nostrils
    sparks: int = 0               # embers rising off the back
    ash: float = -1.0             # 0..1 a flake of ash falling out of the grate; -1 none
    pant: float = 0.0             # 0..1 recover pant (sparks from the mouth when hot)
    shake: float = 0.0            # px jitter (shiver)
    extra: dict = field(default_factory=dict)


def with_(p: Pose, **kw) -> Pose:
    return replace(p, **kw)


def _h(x: int, y: int, s: int) -> float:
    v = (x * 374761393 + y * 668265263 + s * 2246822519) & 0xFFFFFFFF
    v = (v ^ (v >> 13)) * 1274126177 & 0xFFFFFFFF
    return ((v ^ (v >> 16)) & 0xFFFF) / 65535.0


def fire_col(v: float) -> str:
    """0..1+ -> wine .. cream."""
    if v < 0.18:
        return "plum"
    if v > 1.02:
        return "cream"
    return FIRE[min(3, int(v * 4.2))]


def fill_grate(cv: Canvas, keep: set, cells: list, p: Pose, cxy: tuple[float, float], rad: float) -> None:
    """The grate's windows. Hot: a bed of coals at the bottom, the glow above it brightest at the core.
    Cold: empty black, grey ash in the lowest row."""
    if not cells:
        return
    ys = [y for (_, y) in cells]
    y0, y1 = min(ys), max(ys)
    ember = p.extra.get("ember") if p.cold else None
    if ember is not None:   # a last coal asleep in the bottom of the cold grate
        xs = sorted(x for (x, y) in cells if y == y1)
        ex = xs[len(xs) // 2]
    for (x, y) in cells:
        if ember is not None and (x, y) == (ex, y1):
            cv.put(x, y, "coral" if ember > 0.8 else ("wine" if ember > 0.3 else "plum"))
            keep.add((x, y))
            continue
        if ember is not None and (x, y) == (ex + 1, y1) and ember > 0.3:
            cv.put(x, y, "wine" if ember > 0.8 else "plum")
            keep.add((x, y))
            continue
        keep.add((x, y))
        if p.cold:
            if y == y1 and _h(x, y, 3) < 0.45:
                cv.put(x, y, "mauve" if _h(x, y, 4) < 0.7 else "stone")
            elif y >= y1 - 1 and _h(x, y, 5) < 0.18:
                cv.put(x, y, "dusk")
            else:
                cv.put(x, y, "void")
            continue
        d = math.hypot((x - cxy[0]) / max(rad, 1.0), (y - cxy[1]) / max(rad * 0.8, 1.0))
        bed = (y - y0) / max(1, y1 - y0)
        v = p.fire * (0.55 + 0.55 * bed - 0.30 * d) + (_h(x, y, p.seed) - 0.5) * 0.16
        v += p.core * max(0.0, 1.0 - d * 1.3) * 0.55
        if y == y1 and _h(x, y, p.seed + 9) < 0.22:
            v = min(v, 0.30)          # a black lump of coal in the bed
        cv.put(x, y, fire_col(v))


def bar_glow(cv: Canvas, keep: set, pts: list, p: Pose) -> None:
    """Iron touching the fire takes its colour on the inside edge (hot only)."""
    if p.cold or p.fire < 0.25:
        return
    for (x, y) in pts:
        if cv.get(x, y) in ("night", "void"):
            cv.put(x, y, "wine" if p.fire + p.core * 0.5 > 0.55 else "plum")
            keep.add((x, y))


def leg(cv: Canvas, keep: set, pts: list, far: bool, w2: bool = True) -> None:
    """A stick of iron along joint points. Near legs: the first segment (thigh, upper arm) is night and takes the
    moon rim; below it the iron is void with only a deep-blue lit edge, so the legs stay thin and dark. Far legs all
    void, unlit."""
    for i in range(len(pts) - 1):
        upper = i == 0
        for (x, y) in m_line(*pts[i], *pts[i + 1]):
            if far:
                cv.put(x, y, "void")
                cv.put(x + 1, y, "void") if w2 else None
                keep.add((x, y))
                keep.add((x + 1, y))
            else:
                cv.put(x, y, "night" if upper else "void")
                if w2:
                    cv.put(x + 1, y, "void")
                    keep.add((x + 1, y))
    if not far and len(pts) > 2:   # D9: the cast joint (elbow / hock) catches the moon
        jx, jy = round(pts[1][0]), round(pts[1][1])
        cv.put(jx, jy, "plum")
        keep.add((jx, jy))


def scroll_foot(cv: Canvas, keep: set, x: float, y: float, sgn: int, far: bool) -> None:
    """The andiron's scroll foot as a paw: a flat iron pad that curls up at the toe."""
    x, y = round(x), round(y)
    c = "void" if far else "night"
    for k in range(3):
        cv.put(x + k * sgn, y, c)
    cv.put(x + 2 * sgn, y - 1, "void" if far else "mauve")   # D9: the scroll's lit curl (paws read at 1x)
    if not far:
        keep.add((x + 2 * sgn, y - 1))
    keep.add((x + 2 * sgn, y))
    if not far:
        cv.put(x + 1 * sgn, y, "void")
        keep.add((x + 1 * sgn, y))


def poker(cv: Canvas, keep: set, x0: float, y0: float, ang: float, ln: float, hook: int, hot: bool = False) -> tuple[int, int]:
    """The hearth poker as a tail: a straight forged rod off the rump (a ring where it joins) and at its end the
    poker's head: a point and a spur bent back (the hook), the tip dull red while the coals burn."""
    a = math.radians(ang)
    x1, y1 = x0 + math.cos(a) * ln, y0 - math.sin(a) * ln
    rod = m_line(x0, y0, x1, y1)
    for (x, y) in rod:
        cv.put(x, y, "dusk")
    if len(rod) > 4:   # D9: the forged rod catches the moon in one place, a ring where it joins the rump
        g = rod[len(rod) // 3]
        cv.put(g[0], g[1], "mauve")
        keep.add((g[0], g[1]))
    cv.put(x0, y0, "plum")
    keep.add((round(x0), round(y0)))
    tx, ty = round(x1), round(y1)
    ux, uy = math.cos(a), -math.sin(a)                   # along the rod
    px, py = -uy * hook, ux * hook                        # across it, toward the hook's side
    cv.put(tx + round(ux), ty + round(uy), "wine" if hot else "dusk")     # the point
    keep.add((tx + round(ux), ty + round(uy)))
    cv.put(tx + round(px), ty + round(py), "plum")        # the spur, bent back along the rod (D9: lit)
    keep.add((tx + round(px), ty + round(py)))
    cv.put(tx + round(px - ux), ty + round(py - uy), "night")
    return tx, ty


def ember_eye(cv: Canvas, keep: set, x: float, y: float, p: Pose) -> None:
    x, y = round(x), round(y)
    if p.eyes == "shut":
        cv.put(x, y, "void")
        cv.put(x - 1, y, "night")
        keep.update({(x, y), (x - 1, y)})
        return
    if p.cold:   # D9: an empty socket with a dim cold pinprick (it was lost in the muzzle at 1x)
        cv.put(x, y, "deep" if p.eyes in ("open", "half", "dim") else "void")
        if p.eyes == "wide":
            cv.put(x, y - 1 if p.d != "side" else y, "blue")
        keep.add((x, y))
        return
    c = "gold" if (p.eyes == "wide" or p.core > 0.4) else ("coral" if p.eyes in ("half", "dim") else "apricot")
    cv.put(x, y, c)
    keep.add((x, y))


def cut_round(cv: Canvas, keep: set, mask: set, skip: set = frozenset()) -> None:
    """A 1 px void gap where a shape meets what is behind it (the head against the body), so it reads apart."""
    for (x, y) in mask:
        for (nx, ny) in ((x + 1, y), (x - 1, y), (x, y + 1), (x + 1, y + 1), (x - 1, y + 1)):
            if (nx, ny) not in mask and (nx, ny) not in skip and cv.get(nx, ny) is not None:
                cv.put(nx, ny, "void")
                keep.add((nx, ny))


def face(cv: Canvas, keep: set, mask: set) -> None:
    """The head, one step lighter than the iron (as the Keeper's bell): dusk, a plum brow, a mauve moonlit top edge,
    night underneath. It keeps these colours through the rim pass."""
    for (x, y) in mask:
        if (x, y - 1) not in mask:
            c = "mauve" if (x - 1, y) in mask and (x + 1, y) in mask else "plum"
        elif (x, y + 1) not in mask or (x + 1, y + 1) not in mask:
            c = "night"
        elif (x - 1, y) not in mask or (x, y - 2) not in mask:
            c = "plum"
        else:
            c = "dusk"
        cv.put(x, y, c)
        keep.add((x, y))


def finish(cv: Canvas, fx: Canvas, keep: set, p: Pose) -> Image.Image:
    if abs(p.tilt) > 0.5:   # rocked on its feet: nothing may sink below the floor line
        cv, keep = _rotate(cv, keep, AX, AY, p.tilt)
        for (x, y) in [q for q in cv.px if q[1] > AY]:
            cv.px.pop((x, y), None)
    out = outline(rim_soft(cv, keep, IRON_EDGE))   # D9: no moon-blue band; a muted iron edge on the sticks
    img = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    img.alpha_composite(out.image())
    img.alpha_composite(fx.image())
    return img


def _rotate(cv: Canvas, keep: set, px: float, py: float, deg: float):
    a = math.radians(deg)
    ca, sa = math.cos(a), math.sin(a)
    out, ok = Canvas(cv.w, cv.h), set()
    for y in range(cv.h):
        for x in range(cv.w):
            dx, dy = x + 0.5 - px, y + 0.5 - py
            sx, sy = ca * dx + sa * dy + px, -sa * dx + ca * dy + py
            c = cv.px.get((math.floor(sx), math.floor(sy)))
            if c is not None:
                out.px[(x, y)] = c
                if (math.floor(sx), math.floor(sy)) in keep:
                    ok.add((x, y))
    return out, ok


def kput(cv: Canvas, keep: set):
    """A put that also keeps the pixel through the rim pass (for the D9 highlights)."""
    def _p(x, y, c):
        cv.put(x, y, c)
        keep.add((round(x), round(y)))
    return _p


def lit_bars(cv: Canvas, keep: set, bars: list, p: Pose, top_y, rows: int = 2) -> None:
    """D9: rib bars catch the moon where they leave the spine (their top `rows` px dusk, the very top plum); cold, the
    whole empty cage's bars read as dusk iron against the black inside (they were night on void)."""
    for (x, y) in bars:
        if cv.get(x, y) not in ("night", "void"):
            continue
        ty = top_y(x) if callable(top_y) else top_y
        cold = p.cold or p.fire < 0.25
        if y - ty <= rows:
            cv.put(x, y, "plum" if y - ty <= 1 and cold else "dusk")
            keep.add((x, y))
        elif cold:   # the empty cage: the bars' upper half moonlit plum, the lower dusk (they merged into a slab)
            cv.put(x, y, "plum" if y - ty <= rows + 2 else "dusk")
            keep.add((x, y))


# ------------------------------------------------------------------------------------------------------------- fx
def sparks(fx: Canvas, x: float, y: float, n: int, seed: int) -> None:
    for k in range(n):
        t = _h(k, seed, 7)
        sx = x + (_h(k, seed, 8) - 0.5) * 10
        sy = y - t * 8
        fx.put(sx, sy, "gold" if t < 0.45 else ("apricot" if t < 0.8 else "coral"))


def steam(fx: Canvas, x: float, y: float, amt: float, seed: int, w: float = 10.0) -> None:
    n = int(2 + amt * 7)
    for k in range(n):
        t = _h(k, seed, 11)
        sx = x + (_h(k, seed, 12) - 0.5) * w + math.sin(t * 6 + k) * 1.2
        sy = y - t * (4 + amt * 8)
        c = "ice" if t < 0.35 else ("sky" if t < 0.75 else "stone")
        fx.put(sx, sy, c)
        if amt > 0.6 and t < 0.5:
            fx.put(sx + 1, sy, "sky")


def smoke_puff(fx: Canvas, x: float, y: float, amt: float, sgn: int) -> None:
    if amt <= 0.0:
        return
    pts = [(1, 0), (2, -1), (2, 0), (3, -1), (3, -2), (4, -2), (4, -1), (5, -3)]
    for k, (dx, dy) in enumerate(pts[:int(2 + amt * 6)]):   # a little cloud of ash, not a line
        fx.put(x + sgn * dx, y + dy, "stone" if k < 2 else ("mauve" if k < 5 else "dusk"))
