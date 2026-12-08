#!/usr/bin/env python3
"""The Lamp Staff (kind `lamp_butler`, D4E): the Manor's night staff, drawn in the Doorman's style.

Too tall, too thin, arms too long (the gloved hands hang at the knees). The head is a lamp hood: there is no face
inside it, only the dark and, at the bottom, the stolen light, which spills out from under the rim onto the collar.
Two costumes share one body (BRIEF_D4E: Marwan found the garden staff indoors "cheap"):
  garden  a storm-lantern hood (a cowl with a roof, a vent and a bail ring on top), a long tailcoat with two tails
  hall    a pleated lampshade hood with a fringe the light leaks through, a short jacket and a long waiter's apron
Values follow the Curfew Keeper (as the frog): the body in void and night, the hood the lighter mass (plum, a mauve
lit edge, like the Keeper's bell), the gloves mauve with stone knuckles, the Keeper's moon-blue rim and lit-side
outline (warden_parts.rim / outline), and ONE warm light: the lamp in the hood. No baked shadow.
D9 (2026-12-07): the Keeper's moon-blue rim is replaced by staff_light.rim_soft (a cool edge only on the head's and
shoulders' tops, a one-step warm lift on the other lit edges) and the light goes inward as clusters: the lamp's glass
streak, the wing collar and bow tie, a crease at each elbow, the lapel / back seam / tails' fold, so the lamp, the
gloves and the livery read before the edge does.
Drawn at the final size (BRIEF rule 4): about 33 px tall, 14-16 px wide, so every face-less detail is designed
for 1x. Frames 68x60, anchor 34,49 (the day sheet's frame: the brain and the toys read it).
"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass, field, replace
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from warden_parts import Canvas, m_line, m_poly, outline, rim  # noqa: E402
from lamp_butler_hoods import hood_pixels  # noqa: E402
from staff_light import put_keep, rim_soft  # noqa: E402

FW, FH = 68, 60
SOFT = True   # D9: False puts back the D4E rim pass only (the inward clusters stay), for A/B of the edge alone
AX, AY = 34, 49

COAT = ("void", "night", "dusk")
HOOD = ("dusk", "plum", "mauve")       # the lamp hood: the lighter mass, like the Keeper's bell
SHADE = ("night", "dusk", "plum")      # the hall's pleated shade, a step darker (the fringe carries it)
APRON = ("night", "dusk", "mauve")


@dataclass
class Pose:
    d: str = "side"              # side (faces right) | front (faces down) | back (faces up)
    var: str = "garden"          # garden | hall
    bob: int = 0                 # whole figure down (+) / up (-)
    stoop: float = 1.0           # side: shoulders forward of the hips (px); the servant's stoop
    bow: float = 0.0             # 0..1 a bow from the waist (front/back: the hood sinks over the chest)
    hood: tuple = (0, 0)         # hood offset from the neck (px)
    tilt: int = 0                # side: -1 tipped back, 1 dipped forward; front/back: -1 / 1 cocked to a side
    light: int = 2               # 0 shuttered, 1 low, 2 on duty, 3 bright, 4 flare
    stride: float = 0.0          # side: -1..1 legs scissored; front/back: -1..1 which knee lifts
    knees: float = 0.0           # 0..1 bent (a crouch, a buckle)
    lean_back: float = 0.0       # px the torso sways back (recoil)
    near: tuple = ("hang", 0, 0)   # the near (right) arm: glove shape, hand offset from its rest
    far: tuple = ("hang", 0, 0)    # the far (left) arm
    lag: float = 0.0             # tails / apron sway (px)
    feet: tuple = ((0, 0), (0, 0))  # side: (toe dx, knee lift) far, near; front/back: lift of each foot
    smear: float = 0.0           # 0..1 the swipe's pale wake (side)
    sputter: int = 0             # stagger: the light gutters (0/1 alternate)
    extra: dict = field(default_factory=dict)


def with_(p: Pose, **kw) -> Pose:
    return replace(p, **kw)


def _moonlit(cv: Canvas, m: set, y_top: int, y_mid: int, cols: tuple, keep: set | None = None) -> None:
    """D9: a limb's lit column (the pixel with nothing of the limb to its left) takes the moon from above: cols[0]
    from y_top to y_mid (the upper limb), cols[1] below it (None: left as drawn). The light moved inward off the
    silhouette's edge onto the limb's own lit plane."""
    for (x, y) in m:
        if (x - 1, y) in m:
            continue
        c = cols[0] if y <= y_mid else cols[1]
        if c is not None and cv.get(x, y) is not None:
            cv.put(x, y, c)
            if keep is not None:
                keep.add((x, y))


def _thick(cv: Canvas, pts: list, c: str, w: int = 2) -> set:
    """A polyline `w` px wide (the extra column to the right: the lit edge stays on the left)."""
    m = set()
    for (a, b) in zip(pts, pts[1:]):
        for (x, y) in m_line(a[0], a[1], b[0], b[1]):
            for k in range(w):
                m.add((x + k, y))
    cv.fill(m, c)
    return m


# ------------------------------------------------------------------------------------------------------------ legs
def legs(cv: Canvas, p: Pose, hip: tuple, base: int, keep: set | None = None) -> None:
    """Long thin legs in tight black trousers, on tiptoe in pointed pumps (heels up, like a waiter carrying a full
    tray through a dark house). `feet` = ((dx, lift) far, (dx, lift) near): where each toe is, how high its knee."""
    hx, hy = hip
    k = p.knees
    keep = set() if keep is None else keep
    if p.d == "side":
        for i, (col, (fdx, lift)) in enumerate(zip(("void", "night"), p.feet)):
            x0 = hx - 1 + i                                       # the far leg a pixel behind the near one
            tx = round(x0 + fdx)
            ty = base - round(lift * 0.6)
            kx = round((x0 + tx) / 2 + 1 + 2.0 * k + 1.6 * lift)
            ky = round(hy + (ty - hy) * 0.48 + 1.2 * k - 1.0 * lift)
            ax, ay = tx - 1, ty - 2                               # the raised heel / ankle
            m = _thick(cv, [(x0, hy), (kx, ky), (ax, ay)], col, 2)
            _moonlit(cv, m, hy, ky, ("plum", "dusk") if col == "night" else ("dusk", None), keep)   # D9
            if col == "night" and (kx, ky) in m:                  # D9: the near knee, lifted high, catches the light
                put_keep(cv, keep, kx, ky, "mauve")
            cv.put(ax + 1, ay + 1, "void")                        # the pump's instep
            cv.put(tx + 1, ty, "void")                            # the pointed toe
            cv.put(tx, ty, "void")
            if col == "night":
                cv.put(ax + 1, ay, "deep")                        # polish (D9: deep, was blue)
        return
    for i, sgn in enumerate((-1, 1)):
        lift = p.feet[i][1] if p.d == "front" else p.feet[1 - i][1]
        x0 = hx + (-3 if sgn < 0 else 2)       # air between the two stick legs
        top = hy
        foot = base - round(lift)
        kb = round(sgn * 1.0 * k)
        for y in range(top, foot):
            t = (y - top) / max(1, foot - top)
            dx = kb if 0.3 < t < 0.8 else 0
            cv.put(x0 + dx, y, "night")
            cv.put(x0 + dx + 1, y, "void" if p.d == "front" else "night")
            if sgn < 0 or p.d == "back":   # D9: the livery trousers' side braid catches the light (thigh plum, shin dusk)
                lit_c = ("mauve" if 0.36 <= t < 0.46 else "plum" if t < 0.42 else "dusk") if sgn < 0 else \
                    ("dusk" if t < 0.42 else None)                 # (a mauve knee on the near leg)
                if lit_c:
                    cv.put(x0 + dx, y, lit_c)
                    keep.add((x0 + dx, y))
        cv.put(x0 + (1 if sgn < 0 else 0), foot, "void")          # on the point of the toe
        if p.d == "front":
            cv.put(x0 + (0 if sgn < 0 else 1), foot - 1, "deep")  # the instep's polish (D9: deep)


# ------------------------------------------------------------------------------------------------------------ torso
def torso(cv: Canvas, p: Pose, hip: tuple, sh: tuple, base: int, keep: set | None = None) -> dict:
    """A cropped servant's jacket nipped at the waist over a dark waistcoat: the garden staff's has two long tails,
    the hall staff's is short over a long waiter's apron. A high collar round the lamp's brass stem."""
    hx, hy = hip
    sx, sy = sh
    lag = p.lag
    keep = set() if keep is None else keep
    if p.d == "side":
        coat = m_poly([(sx - 2, sy), (sx + 2, sy), (sx + 3, sy + 2), (hx + 1, hy - 2), (hx + 2, hy), (hx - 2, hy),
                       (hx - 2, hy - 2), (sx - 2, sy + 2)])
        cv.shade(coat, COAT, ks=1, kl=0)
        cv.line(sx + 2, sy + 1, hx + 1, hy - 2, "dusk")              # the waistcoat's edge
        put_keep(cv, keep, sx + 2, sy + 1, "plum")                  # D9: its upper edge catches the light
        put_keep(cv, keep, sx + 2, sy + 2, "plum")
        cv.put(sx + 2, sy + 3, "stone")                             # a button
        put_keep(cv, keep, sx + 1, sy + 1, "mauve", COAT)           # D9: the lapel's roll catches the light
        put_keep(cv, keep, sx + 1, sy + 2, "plum", COAT)
        put_keep(cv, keep, sx - 1, sy + 3, "plum", COAT)            # the back seam's crease
        put_keep(cv, keep, sx - 1, sy + 4, "dusk", COAT)
        if p.var != "hall":
            tails = m_poly([(hx - 2, hy - 2), (hx, hy - 1), (hx - 1 + lag * 0.6, hy + 6), (hx - 3 + lag, hy + 7)])
            cv.shade(tails, COAT, ks=1, kl=0)
            cv.put(round(hx - 2 + lag * 0.8), hy + 6, "void")       # the split between the two tails
            for k in range(1, 4):                                   # D9: the tails' fold, lit along the pleat
                put_keep(cv, keep, round(hx - 1 + lag * 0.15 * k), hy + k, ("mauve", "plum", "dusk")[k - 1], COAT)
        else:
            apron = m_poly([(hx, hy - 1), (hx + 2, hy - 1), (hx + 3 + lag * 0.5, base - 3), (hx, base - 3)])
            cv.shade(apron, APRON, ks=1)
            cv.line(hx - 2, hy - 1, hx + 1, hy - 1, "stone")         # the apron string
            cv.put(hx - 3, hy, "stone")                             # its loose end behind
        return {"neck": (sx + 1, sy - 1)}
    front = p.d == "front"
    coat = m_poly([(sx - 2, sy), (sx + 2, sy), (sx + 3, sy + 1), (sx + 2, sy + 3), (hx + 1, hy - 2), (hx + 3, hy),
                   (hx - 4, hy), (hx - 2, hy - 2), (sx - 3, sy + 3), (sx - 4, sy + 1)])
    cv.shade(coat, COAT, ks=1, kl=0)
    if front:
        vest = m_poly([(sx - 1, sy), (sx, sy), (hx + 1, hy), (hx - 2, hy)])
        cv.fill(vest, "dusk")
        cv.put(hx - 2, hy + 1, "dusk")                              # the waistcoat's two points below the hem
        cv.put(hx + 1, hy + 1, "dusk")
        cv.put(sx - 1, sy + 3, "stone")
        cv.put(sx - 1, sy + 5, "stone")
        cv.line(sx - 2, sy + 1, hx - 2, hy - 1, "plum")              # the lit lapel
        for y in range(sy + 1, sy + 5):                              # D9: the coat's lit chest panel beside it
            xs = [x for (x, yy) in coat if yy == y]
            if xs:
                put_keep(cv, keep, min(xs) + 1, y, ("mauve", "plum", "plum", "dusk")[y - sy - 1], COAT)
        put_keep(cv, keep, sx + 1, sy + 2, "dusk", COAT)            # D9: the far lapel's roll, in shadow
        put_keep(cv, keep, sx + 2, sy + 3, "dusk", COAT)
    else:
        cv.line(sx - 1, sy + 1, hx - 1, hy, "void")                  # the centre seam
        for (qx, qy, qc) in ((sx - 3, sy + 2, "mauve"), (sx - 2, sy + 3, "plum"), (sx + 1, sy + 2, "dusk"),
                             (sx + 2, sy + 3, "dusk")):            # D9: the shoulder blades' creases
            put_keep(cv, keep, qx, qy, qc, COAT)
    if p.var != "hall":
        lg = round(lag)
        if not front:                                                # from behind: two tails over the legs
            for sgn in (-1, 1):
                x0 = hx + (-3 if sgn < 0 else 0)
                tail = m_poly([(x0, hy), (x0 + 2, hy), (x0 + 2 + lg, hy + 6), (x0 + 1 + lg, hy + 7), (x0 + lg, hy + 6)])
                cv.shade(tail, COAT, ks=1, kl=0)
                if sgn < 0:                                          # D9: the near tail's fold
                    put_keep(cv, keep, x0 + 1, hy + 2, "plum", COAT)
                    put_keep(cv, keep, x0 + 1 + (1 if lg > 0 else 0), hy + 3, "dusk", COAT)
            cv.put(hx - 2, hy - 1, "stone")                          # two buttons at the small of the back
            cv.put(hx + 1, hy - 1, "stone")
    else:
        if front:
            apron = m_poly([(hx - 3, hy - 1), (hx + 2, hy - 1), (hx + 3 + lag * 0.3, base - 3), (hx - 4 + lag * 0.3, base - 3)])
            cv.shade(apron, APRON, ks=1)
            cv.line(hx - 2, hy + 3, hx, hy + 3, "night")             # the pocket
            cv.line(hx - 4, hy - 1, hx + 3, hy - 1, "stone")         # the string
        else:
            for sgn in (-1, 1):                                      # the apron's edges at the hips
                for y in range(hy, base - 4):
                    cv.put(hx + (-4 if sgn < 0 else 3), y, "dusk" if sgn < 0 else "night")
            cv.line(hx - 3, hy - 1, hx + 2, hy - 1, "mauve")         # the string, tied in a bow at the back
            for (bx, by) in ((hx - 2, hy - 2), (hx, hy - 2), (hx - 1, hy - 1), (hx - 2, hy), (hx, hy)):
                cv.put(bx, by, "stone")
    return {"neck": (sx, sy - 1)}


def collar(cv: Canvas, p: Pose, nx: int, ny: int, keep: set | None = None) -> None:
    """The high stiff collar and, standing out of it, the lamp's brass stem with a stone ring (the lamp sits on a
    stem, not a neck: it reads as a fixture). The stem's pixel row is ny - 1, the collar's ny."""
    keep = set() if keep is None else keep
    cv.put(nx, ny - 1, "dusk")
    if p.d == "side":
        cv.put(nx - 1, ny, "dusk")
        cv.put(nx, ny, "stone")
        cv.put(nx + 1, ny, "plum")
        put_keep(cv, keep, nx + 1, ny + 1, "wine" if p.light >= 2 else "plum")   # D9: the bow tie's knot
        return
    cv.put(nx - 2, ny, "plum")
    cv.put(nx - 1, ny, "dusk")
    cv.put(nx, ny, "stone")
    cv.put(nx + 1, ny, "dusk")
    cv.put(nx + 2, ny, "night")
    if p.d == "front":   # D9: a small dark bow tie under the wing collar (the footman's read): plum wings, a dusk knot
        put_keep(cv, keep, nx - 1, ny + 1, "plum")
        put_keep(cv, keep, nx, ny + 1, "dusk")
        put_keep(cv, keep, nx + 1, ny + 1, "plum")


# ------------------------------------------------------------------------------------------------------------ arms
GLOVES = {   # relative pixels of a glove for facing +1 (mirrored for -1); (0, 0) is the knuckle (stone)
    "hang": [(0, 0), (1, 0), (2, 0), (0, 1), (1, 1), (2, 1), (0, 2), (2, 2), (0, 3)],
    "spread": [(0, 0), (1, 0), (0, 1), (1, 1), (2, -1), (3, -2), (2, 1), (3, 1), (1, 2), (1, 3), (-1, -1), (-1, -2)],
    "pinch": [(0, 0), (1, 0), (2, 0), (1, 1), (2, 1)],
    "tug": [(0, 0), (1, 0), (0, 1), (1, 1), (2, 1), (3, 1), (4, 1)],
    "fold": [(0, 0), (1, 0), (2, 0), (0, 1), (1, 1), (2, 1)],
    "point": [(0, 0), (1, 0), (0, 1), (1, 1), (2, 0), (3, 0), (4, 0), (5, 0)],
    "cover": [(0, 0), (1, 0), (2, 0), (0, -1), (1, -1), (2, -1), (0, -2), (2, -2), (2, -3)],
    "limp": [(0, 0), (1, 0), (0, 1), (1, 1), (1, 2), (1, 3), (2, 3)],
}


def glove(cv: Canvas, keep: set, x: int, y: int, shape: str, facing: int = 1) -> None:
    """A white-gloved hand far too big, drawn mauve (no pale bodies) with a stone knuckle and a dusk seam."""
    for (gx, gy) in GLOVES[shape]:
        px, py = x + gx * facing, y + gy
        cv.put(px, py, "mauve")
        keep.add((px, py))
    cv.put(x, y, "stone")
    if (x + facing, y) in keep:                                       # D9: the knuckles' lit row, 2 px of stone
        cv.put(x + facing, y, "stone")
    if shape in ("hang", "fold", "spread", "tug") and (x, y + 1) in keep:   # and the back of the hand's lit edge
        cv.put(x, y + 1, "stone")
    if shape in ("hang", "fold"):
        cv.put(x + facing, y + 1, "dusk")                            # the seam between the fingers


def arm(cv: Canvas, keep: set, shoulder: tuple, hand: tuple, shape: str, col: str = "night", facing: int = 1,
        elbow_out: float = 1.0) -> set:
    """A sleeve far too long: shoulder, the elbow, the hand; a 1 px stone cuff, then the glove. Returns the sleeve."""
    sx, sy = shoulder
    hx, hy = hand
    ex = (sx + hx) / 2 + elbow_out * facing
    ey = (sy + hy) / 2 - 0.5
    m = _thick(cv, [(sx, sy), (round(ex), round(ey)), (hx, hy - 1)], col, 2 if col == "night" else 1)
    # D9: the sleeve's lit plane (upper arm plum, forearm dusk; the far, void sleeve a step down) and the crease at
    # the elbow catching the light (a garment fold, inward of the edge)
    _moonlit(cv, m, sy, round(ey), ("plum", "dusk") if col == "night" else ("dusk", "night"), keep)
    crease = "mauve" if col == "night" else "plum"
    for (qx, qy) in ((round(ex), round(ey)), (round(ex), round(ey) + 1)):
        if (qx, qy) in m and (qx, qy) != (hx, hy - 1):
            put_keep(cv, keep, qx, qy, crease)
    cv.put(hx, hy - 1, "stone")                                      # the shirt cuff
    if (hx - facing, hy - 1) in m:                                   # D9: the cuff 2 px wide (it read lost)
        put_keep(cv, keep, hx - facing, hy - 1, "stone")
    keep.add((hx, hy - 1))
    glove(cv, keep, hx, hy, shape, facing)
    return m


# ------------------------------------------------------------------------------------------------------------ hood
def hood(cv: Canvas, keep: set, p: Pose, nx: int, ny: int) -> tuple:
    """The head: a hand-placed lamp (lamp_butler_hoods.py) sat on the collar at (nx, ny). Returns the light's core."""
    pix, (gx, gy) = hood_pixels(p.var, p.d, p.light, p.tilt)
    for (dx, dy, c, lit) in pix:
        cv.put(nx + dx, ny + dy, c)
        if lit or c in ("mauve", "stone"):
            keep.add((nx + dx, ny + dy))
    return (nx + gx, ny + gy)


def spill(cv: Canvas, keep: set, p: Pose, core: tuple, neck: tuple) -> None:
    """The light falling out under the lamp: it catches the two points of the stiff collar beside the stem (front),
    the collar's front point (side). Never a bar across (that read as a mouth)."""
    if p.light <= 1 or p.d == "back":
        return
    nx, ny = neck
    c = {2: "wine", 3: "coral", 4: "apricot"}[p.light]
    pts = [(nx - 1, ny), (nx + 1, ny)] if p.d == "front" else [(nx + 1, ny)]
    if p.light >= 4:
        pts += [(nx - 2, ny), (nx, ny + 1)] if p.d == "front" else [(nx + 1, ny + 1)]
    for (x, y) in pts:
        if cv.get(x, y) is not None:
            cv.put(x, y, c)
            keep.add((x, y))


def rim_thin(cv: Canvas, keep: set, thin: set) -> Canvas:
    """warden_parts.rim (the Keeper's moon edge), but a thin limb keeps only its one lit column: on a 2 px leg the
    rim's inner band would turn the whole limb blue."""
    out = rim(cv, keep)
    src = cv.px
    for (x, y) in thin:
        if (x, y) in src and (x - 1, y) in src and (x, y - 1) in src:
            out.px[(x, y)] = src[(x, y)]
        elif out.px.get((x, y)) == "blue" and (x, y - 1) in src:
            out.px[(x, y)] = "deep"      # a limb's side edge: the moon only grazes it (the bright edge stays on top)
    return out


# ------------------------------------------------------------------------------------------------------------ frame
def draw(p: Pose) -> Image.Image:
    cv = Canvas(FW, FH)
    fx = Canvas(FW, FH)
    keep: set = set()
    base = AY + p.bob
    kn = round(2.0 * p.knees)
    side = p.d == "side"
    hip = (AX - (round(p.lean_back * 0.5) if side else 0), base - 11 + kn)
    bow_dy = round(3.0 * p.bow)
    lean = p.stoop - p.lean_back + 2.0 * p.bow
    sh = (round(AX + (lean if side else 0)), base - 18 + kn + bow_dy)
    if side:
        # far arm behind everything (a shade darker), then legs, the coat, the lamp, the near arm in front
        fs = (sh[0] - 1, sh[1] + 1)
        fh = (fs[0] - 1 + p.far[1], base - 6 + kn + p.far[2])
        arm(cv, keep, fs, fh, p.far[0], "void", 1, -0.5)
        legs(cv, p, hip, base, keep)
        thin = set(cv.px)
        k = torso(cv, p, hip, sh, base, keep)
        nx, ny = k["neck"]
        nx, ny = nx + p.hood[0], ny + p.hood[1]
        collar(cv, p, nx, ny, keep)
        la = hood(cv, keep, p, nx, ny - 1)
        spill(cv, keep, p, la, (nx, ny))
        ns = (sh[0] + 1, sh[1] + 1)
        nh = (ns[0] + p.near[1], base - 6 + kn + p.near[2])
        before = set(cv.px.items())
        arm(cv, keep, ns, nh, p.near[0], "night", 1, 1.0)
        thin |= {k_ for (k_, _) in set(cv.px.items()) - before}
    else:
        legs(cv, p, hip, base, keep)
        thin = set(cv.px)
        k = torso(cv, p, hip, sh, base, keep)
        nx, ny = k["neck"]
        nx, ny = nx + p.hood[0], ny + p.hood[1]
        front = p.d == "front"
        # front: the near (his right) arm is on our left; back: on our right
        for (spec, sgn) in ((p.near, -1 if front else 1), (p.far, 1 if front else -1)):
            s_ = (sh[0] + sgn * 4 + (-1 if sgn < 0 else 0), sh[1] + 1)
            h_ = (s_[0] + sgn * 2 - sgn * spec[1], base - 6 + kn + spec[2])   # dx: toward the middle +
            before = set(cv.px.items())
            arm(cv, keep, s_, h_, spec[0], "night", sgn, 1.4)
            thin |= {k_ for (k_, _) in set(cv.px.items()) - before}
        collar(cv, p, nx, ny, keep)
        la = hood(cv, keep, p, nx, ny - 1)
        spill(cv, keep, p, la, (nx, ny))
    if p.smear > 0.0 and side:
        _smear(fx, (sh[0] + 3, sh[1] + 4), p.smear)
    if SOFT:   # D9: the cool edge only on the lamp; the shoulders take a short warm cluster at their points instead
        for (qx, qy, qc) in _shoulder_points(p, sh):
            put_keep(cv, keep, qx, qy, qc, COAT + ("plum", "dusk"))
    out = outline(rim_soft(cv, keep, top_until=sh[1] - 2) if SOFT else rim_thin(cv, keep, thin))
    img = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    img.alpha_composite(out.image())
    img.alpha_composite(fx.image())
    return img


def _shoulder_points(p: Pose, sh: tuple) -> list:
    """D9: where each shoulder catches the light (the points of the jacket over the long sleeves): the lit one mauve
    over plum, the other plum. Placed after the arms, only over the coat / sleeve's own colours."""
    sx, sy = sh
    if p.d == "side":
        return [(sx - 1, sy, "mauve"), (sx, sy, "plum"), (sx + 2, sy, "plum")]
    return [(sx - 5, sy + 1, "mauve"), (sx - 4, sy + 1, "plum"), (sx + 4, sy + 1, "plum")]


def _smear(fx: Canvas, c: tuple, amt: float) -> None:
    """The glove's swipe: two thin pale arcs where the long hand just passed."""
    for (r, col) in ((13.0, "stone"), (11.0, "mauve")):
        for k in range(9):
            a = math.radians(-70 + k * 14.0 * amt)
            fx.put(c[0] + math.cos(a) * r, c[1] + math.sin(a) * r * 0.8, col)
