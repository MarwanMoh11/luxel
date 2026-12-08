#!/usr/bin/env python3
"""The Doorman (kind `warden`, D4D "pale things in the dark"): masks, shading, and the toad's body parts.

A sagging, too-heavy toad standing like a doorman in a livery coat two sizes small (it can't close over the belly;
from behind the back seam is split and laced), a pillbox cap far too small for the head, eyes set so far apart they
sit on the corners of the head, a mouth that runs ear to ear and is stitched at both corners. It holds a black
umbrella with bent ribs as its shield (warden_pose.py). It swallowed a lamp: the light shows through its throat when
the sac swells (the idle tic) and from its mouth when it opens it too wide (the tell). Value bands (BRIEF_D4D): the
coat and the umbrella dark, the hide mid, the belly, jaw, throat and hands pale, the throat's light the only warm
colour. Shapes are masks (sets of pixels) cel-shaded from the west-north-west.
"""
from __future__ import annotations

import math
import sys
from pathlib import Path
from dataclasses import dataclass, field, replace

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

FW, FH = 64, 60
AX, AY = 32, 44

# Values follow the Curfew Keeper (Marwan, 2026-12-04: "too bright ... the Curfew Keeper looks fantastic"): the body
# lives in void and night, the face is the lighter mass (as the Keeper's bell), a cool rim on the lit edge, and only
# 1-2 px accents of stone (stitches, rib tips, knuckles) and one ember (the throat).
D9 = True  # D9 (2026-12-07): the light moved inward (doorman_light.py); False draws the D4D frog for A/B
D9_MODE = "plum"  # "plum": the old rim's geometry in muted plum (round 6); "planes": inset lit planes (round 5)
D9_SPECKS = False  # D9 rounds 1-3 drew 1 px brow / lid / sheen clusters: blind round 4 read them as flecks in the game
HIDE = ("void", "night", "dusk")          # the body's hide
FACE = ("night", "dusk", "plum")          # the wide head: a step above the coat, mauve only on the brow
COAT = ("void", "night", "dusk")          # livery, the darkest cloth (a plum lapel edge)
BELLY = ("void", "night", "dusk")         # the belly that won't fit in the coat: a plum crescent where it's lit
PALE = ("dusk", "plum", "mauve")          # jaw and throat (stone only as a 1 px wet glint)


@dataclass
class Pose:
    d: str = "side"            # side (faces right) | front (faces down) | back (faces up)
    bob: float = 0.0           # whole body down (+) / up (-)
    squat: float = 0.0         # 0..1 crouch: lower, wider
    stretch: float = 0.0       # 0..1 thrown long along the facing (the leap)
    lean: float = 0.0          # head and shoulders forward (+) / back (-)
    head_dy: float = 0.0
    tilt: int = 0              # head tilt: -1 back, 1 down (front/back: sideways)
    eyes: str = "half"         # half | open | wide | shut | roll | squeeze
    look: float = 0.0          # pupils -1..1
    mouth: float = 0.0         # 0 shut .. 1 gaping too far
    throat: float = 0.0        # 0..1 the sac swells
    glow: float = 0.0          # 0..1 the light in the throat
    cap: tuple[float, float] = (0.0, 0.0)
    cap_off: bool = False      # knocked crooked, hovering off the crown
    umb: str = "whole"         # whole | torn | wreck | dent | flip | snap | none
    ang: float = 0.0           # side: degrees the umbrella turns about the hand (+ = canopy down)
    hand: tuple[float, float] = (0.0, 0.0)
    disc: tuple[float, float, float] = (0.0, 0.0, 1.0)  # front/back canopy: dx, dy, scale
    squish: float = 1.0        # front/back canopy seen at a slant (x scale)
    drip: float = -1.0         # 0..1 a drop slides off the lowest rib tip and falls; -1 none
    feet: str = "stand"        # stand | crouch | air | land
    smear: float = 0.0         # 0..1 the sweep's pale wake
    flap: float = 0.0          # torn fabric / broken rib sway
    shake: float = 0.0         # px jitter of the umbrella
    extra: dict = field(default_factory=dict)


def with_(p: Pose, **kw) -> Pose:
    return replace(p, **kw)


# ------------------------------------------------------------------------------------------------------------ masks
def m_ell(cx: float, cy: float, rx: float, ry: float) -> set:
    out = set()
    for y in range(math.floor(cy - ry) - 1, math.ceil(cy + ry) + 2):
        for x in range(math.floor(cx - rx) - 1, math.ceil(cx + rx) + 2):
            nx = (x + 0.5 - cx) / max(rx, 0.3)
            ny = (y + 0.5 - cy) / max(ry, 0.3)
            if nx * nx + ny * ny <= 1.0:
                out.add((x, y))
    return out


def m_poly(pts) -> set:
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    x0, y0 = math.floor(min(xs)) - 1, math.floor(min(ys)) - 1
    w, h = math.ceil(max(xs)) - x0 + 3, math.ceil(max(ys)) - y0 + 3
    im = Image.new("L", (w, h), 0)
    ImageDraw.Draw(im).polygon([(round(x - x0), round(y - y0)) for x, y in pts], fill=255)
    px = im.load()
    return {(x + x0, y + y0) for y in range(h) for x in range(w) if px[x, y]}


def m_line(x0, y0, x1, y1) -> list:
    pts = []
    ix0, iy0, ix1, iy1 = round(x0), round(y0), round(x1), round(y1)
    dx, dy = abs(ix1 - ix0), -abs(iy1 - iy0)
    sx, sy = (1 if ix0 < ix1 else -1), (1 if iy0 < iy1 else -1)
    err = dx + dy
    while True:
        pts.append((ix0, iy0))
        if ix0 == ix1 and iy0 == iy1:
            return pts
        e2 = 2 * err
        if e2 >= dy:
            err += dy
            ix0 += sx
        if e2 <= dx:
            err += dx
            iy0 += sy


class Canvas:
    """A frame being built: colour per pixel plus which pixels keep their colour through the outline pass."""

    def __init__(self, w: int = FW, h: int = FH):
        self.w, self.h = w, h
        self.px: dict = {}

    def put(self, x, y, c) -> None:
        x, y = round(x), round(y)
        if 0 <= x < self.w and 0 <= y < self.h:
            if c is None:
                self.px.pop((x, y), None)
            else:
                self.px[(x, y)] = c

    def get(self, x, y):
        return self.px.get((round(x), round(y)))

    def fill(self, mask, c) -> None:
        for (x, y) in mask:
            self.put(x, y, c)

    def erase(self, mask) -> None:
        for (x, y) in mask:
            self.px.pop((x, y), None)

    def line(self, x0, y0, x1, y1, c) -> None:
        for (x, y) in m_line(x0, y0, x1, y1):
            self.put(x, y, c)

    def shade(self, mask, ramp, ks: int = 2, kl: int = 1, spec=None) -> None:
        """Cel-shade a shape from the WNW: a shadow band on the lower right, a 1 px lit edge top and left."""
        dark, mid, light = ramp[0], ramp[1], ramp[2]
        for (x, y) in mask:
            sh = False
            for k in range(1, ks + 1):
                if (x + k, y + k - 1) not in mask or (x + k - 1, y + k) not in mask:
                    sh = True
                    break
            if sh:
                c = dark
            elif kl and ((x - 1, y) not in mask or (x, y - 1) not in mask):
                c = light
            else:
                c = mid
            self.put(x, y, c)
        if spec is not None:
            sx, sy, sc = spec
            if (round(sx), round(sy)) in mask:
                self.put(sx, sy, sc)

    def image(self) -> Image.Image:
        from creature import RGBA
        im = Image.new("RGBA", (self.w, self.h), (0, 0, 0, 0))
        p = im.load()
        for (x, y), c in self.px.items():
            p[x, y] = RGBA[c]
        return im


SHADE = {"void": "void", "night": "void", "dusk": "night", "plum": "dusk", "wine": "plum", "coral": "wine",
         "apricot": "coral", "gold": "apricot", "cream": "stone", "pine": "night", "teal": "pine", "jade": "teal",
         "lime": "jade", "deep": "night", "blue": "deep", "sky": "blue", "ice": "sky", "mauve": "dusk",
         "stone": "mauve", "rose": "wine"}


COOL = {"void": "night", "night": "deep", "dusk": "deep", "plum": "mauve", "wine": "mauve", "deep": "blue",
        "blue": "sky", "mauve": "stone", "stone": "stone", "sky": "ice", "ice": "ice", "coral": "coral",
        "apricot": "apricot", "gold": "gold", "cream": "cream", "rose": "rose", "pine": "teal", "teal": "teal",
        "jade": "jade", "lime": "lime"}


RIM2 = {"void": "deep", "night": "blue", "dusk": "blue", "deep": "blue", "plum": "mauve", "wine": "mauve",
        "mauve": "stone", "blue": "sky"}


def rim(cv: Canvas, keep: set = frozenset()) -> Canvas:
    """The Keeper's cool rim: the silhouette's lit edge (top, left) goes moon-blue, a deep band inside it."""
    out = Canvas(cv.w, cv.h)
    out.px = dict(cv.px)
    src = cv.px
    for (x, y), c in src.items():
        if (x, y) in keep:
            continue
        if (x - 1, y) not in src or (x, y - 1) not in src:
            out.px[(x, y)] = RIM2.get(c, COOL.get(c, c))
        elif ((x - 2, y) not in src or (x, y - 2) not in src) and c in ("void", "night"):
            out.px[(x, y)] = "deep" if c == "night" else "night"
    return out


def outline(cv: Canvas) -> Canvas:
    """Lit-side outline: void on the shadow side (right, bottom), night on the lit side (left, top)."""
    out = Canvas(cv.w, cv.h)
    out.px = dict(cv.px)
    src = cv.px
    for y in range(cv.h):
        for x in range(cv.w):
            if (x, y) in src:
                continue
            if (x - 1, y) in src or (x, y - 1) in src:
                out.px[(x, y)] = "void"
            elif (x + 1, y) in src or (x, y + 1) in src:
                out.px[(x, y)] = "night"
    return out


def long_shadow(cv: Canvas, base: float, height: float, left: float, right: float) -> Canvas:
    """A long shadow to the lower right (ART_STYLE), void, sheared, its far end broken like the Keeper's."""
    sh = Canvas(cv.w, cv.h)
    ln = height * 0.45
    for k in range(int(ln)):
        y = round(base + 1 + k * 0.45)
        x0 = left + 2 + k * 1.1
        x1 = right + k * 1.1 - k * 0.5
        for x in range(round(x0), round(x1)):
            if k < ln * 0.6 or (x + y) % 2 == 0:
                sh.put(x, y, "void")
    return sh


# ------------------------------------------------------------------------------------------------------------- body
def _belly(cv: Canvas, mask: set) -> None:
    """Exposed flesh (the gut that won't fit in the jacket): plum, a mauve crescent where the moon finds it."""
    cv.shade(mask, PALE, ks=2)
    for (x, y) in mask:
        if (x, y - 1) not in mask and (x - 1, y) in mask and cv.get(x, y) != "dusk":
            cv.put(x, y, "mauve")


def body_side(cv: Canvas, p: Pose, cx: float, base: float) -> dict:
    """Side (faces right): a low, wide, hunched toad: a big haunch behind, a humped back under a livery jacket cut
    far too short, the gut sagging out under it nearly to the ground, the head thrust forward."""
    sq = p.squat
    low = 3.0 * sq
    lx = cx + p.lean * 0.5
    haunch = m_ell(cx - 6.5, base - 5.0 + low * 0.3, 6.2 + sq, 5.0)
    trunk = m_ell(cx + 0.5, base - 9.0 + low * 0.6, 10.5 + sq, 7.0 - sq * 0.8) | m_ell(lx - 2.5, base - 13.0 + low, 7.0, 5.0)
    cv.shade(haunch | trunk, HIDE, ks=2)
    belly = m_ell(cx + 4.5, base - 5.0 + low * 0.4, 6.4 + sq, 4.6) & (trunk | m_ell(cx + 4.5, base - 2.5, 5.5, 3.0))
    _belly(cv, belly)
    # the jacket: over the hump and the shoulders, its hem high above the gut, two tails over the haunch
    jacket = m_poly([(lx - 9.5, base - 13 + low), (lx - 4.0, base - 19 + low), (lx + 3.0, base - 19 + low),
                     (lx + 5.0, base - 13 + low), (cx + 1.0, base - 9 + low * 0.6), (cx - 6.0, base - 9.5 + low * 0.5),
                     (cx - 11.5, base - 6.0)]) & (trunk | haunch)
    tails = m_poly([(cx - 9.5, base - 9), (cx - 6.5, base - 9), (cx - 7.5, base - 3.5), (cx - 11.5, base - 4.5)])
    cv.shade(jacket | tails, COAT, ks=1, kl=0)
    cv.put(cx - 9, base - 4, "void")                          # the tails' split
    cv.line(lx + 3.5, base - 17 + low, cx + 1.5, base - 10 + low * 0.6, "plum")  # the lapel's edge
    if D9:  # D9: the coat strains across the hump: a lit crease on the shoulder, a fold over the tails
        cv.line(lx - 6.0, base - 15 + low, lx - 1.5, base - 18 + low, "dusk")
        cv.line(lx - 5.0, base - 14 + low, lx - 1.0, base - 17 + low, "plum")
        cv.line(cx - 10.0, base - 8, cx - 8.0, base - 9, "dusk")
    cv.put(cx + 0.5, base - 12 + low * 0.6, "wine")          # one button, straining
    cv.put(cx + 0.5, base - 13 + low * 0.6, "stone")
    return {"shoulder": (lx + 3.0, base - 13 + low), "hand": (lx + 14.0, base - 11 + low)}


def body_front(cv: Canvas, p: Pose, cx: float, base: float) -> dict:
    """Front: wider than tall; haunches out at both sides, the jacket over the shoulders, the gut hanging out."""
    sq = p.squat
    low = 3.0 * sq
    trunk = m_ell(cx, base - 8.5 + low * 0.5, 11.5 + 1.5 * sq, 7.5 - sq * 0.8)
    haunch = m_ell(cx - 10.0 - sq, base - 4.0, 4.6, 4.0) | m_ell(cx + 10.0 + sq, base - 4.0, 4.6, 4.0)
    cv.shade(trunk | haunch, HIDE, ks=2)
    belly = m_ell(cx, base - 6.0 + low * 0.4, 6.6 + sq, 5.4)
    _belly(cv, belly & (trunk | m_ell(cx, base - 3, 6, 3)))
    for s_ in (-1, 1):
        panel = m_poly([(cx + s_ * 3.0, base - 16 + low), (cx + s_ * 10.5, base - 14 + low), (cx + s_ * 12.0, base - 8),
                        (cx + s_ * 8.0, base - 7.5), (cx + s_ * 5.5, base - 10 + low * 0.5)]) & trunk
        cv.shade(panel, COAT, ks=1, kl=0)
        cv.put(cx + s_ * 6, base - 12 + low, "wine")          # buttons that will never meet their holes
        cv.put(cx + s_ * 6, base - 13 + low, "stone")
        cv.line(cx + s_ * 4, base - 15 + low, cx + s_ * 6, base - 10 + low * 0.5, "plum")
    if D9:  # D9: the lit shoulder's crease (screen left), where the coat pulls over the hump
        cv.line(cx - 10.0, base - 13 + low, cx - 7.0, base - 15 + low, "plum")
        cv.line(cx - 9.0, base - 12 + low, cx - 6.5, base - 14 + low, "dusk")
        cv.line(cx + 7.0, base - 15 + low, cx + 9.0, base - 14 + low, "dusk")
    return {"shoulder": (cx, base - 14 + low), "hand": (cx, base - 9 + low)}


def body_back(cv: Canvas, p: Pose, cx: float, base: float) -> dict:
    """Back: the humped back filling the jacket, the seam split and stitched up again, tails, haunches."""
    sq = p.squat
    low = 3.0 * sq
    trunk = m_ell(cx, base - 9.0 + low * 0.5, 11.5 + 1.5 * sq, 8.0 - sq * 0.8)
    haunch = m_ell(cx - 10.0 - sq, base - 4.0, 4.6, 4.0) | m_ell(cx + 10.0 + sq, base - 4.0, 4.6, 4.0)
    cv.shade(trunk | haunch, HIDE, ks=2)
    jacket = m_poly([(cx - 10.5, base - 13 + low), (cx - 6, base - 17.5 + low), (cx + 6, base - 17.5 + low),
                     (cx + 10.5, base - 13 + low), (cx + 9.0, base - 5.0), (cx - 9.0, base - 5.0)]) & trunk
    tails = m_poly([(cx - 4.5, base - 6), (cx + 4.5, base - 6), (cx + 3.5, base - 1.5), (cx - 3.5, base - 1.5)])
    cv.shade(jacket | tails, COAT, ks=1, kl=0)
    for yy in range(round(base - 16 + low), round(base - 1)):
        cv.put(cx, yy, "void")                                 # the seam split down the middle
    for yy in range(round(base - 15 + low), round(base - 6), 3):
        cv.put(cx - 1, yy, "dusk")                            # stitched up again
        cv.put(cx + 1, yy + 1, "dusk")
    if D9:  # D9: the jacket strains over the hump: two lit creases on the left shoulder blade
        cv.line(cx - 9.0, base - 13 + low, cx - 4.0, base - 16 + low, "plum")
        cv.line(cx - 8.0, base - 12 + low, cx - 4.0, base - 14.5 + low, "dusk")
        cv.line(cx + 4.0, base - 15 + low, cx + 8.0, base - 13 + low, "dusk")
    return {"shoulder": (cx, base - 14 + low), "hand": (cx, base - 10 + low)}


def feet(cv: Canvas, p: Pose, cx: float, base: float) -> None:
    """Webbed feet, long toes splayed."""
    if p.feet == "air":
        if p.d == "side":
            cv.shade(m_poly([(cx - 10, base - 6), (cx - 4, base - 6), (cx - 6, base - 3), (cx - 13, base - 2)]), HIDE, ks=1)
            cv.line(cx - 13, base - 2, cx - 18, base - 1, "dusk")
            cv.line(cx - 12, base - 3, cx - 17, base - 3, "dusk")
        else:
            for s in (-1, 1):
                cv.shade(m_ell(cx + s * 7, base - 3, 3, 1.6), HIDE, ks=1)
        return
    spread = 2.0 if p.feet in ("crouch", "land") else 0.0
    if p.d == "side":
        for (x0, x1) in ((cx - 11 - spread, cx - 4 - spread), (cx + 3 + spread, cx + 9 + spread)):
            cv.fill(m_poly([(x0, base - 1), (x1, base - 1), (x1 + 1, base + 0.5), (x0, base + 0.5)]), "night")
            for t in (x1 + 1, x1 - 1, x1 - 3):
                cv.put(t, base, "dusk")                       # long toes, the webbing between
    else:
        for s in (-1, 1):
            fx = cx + s * (9.5 + spread)
            cv.fill(m_poly([(fx - 3, base - 1.5), (fx + 3, base - 1.5), (fx + 3.5, base + 0.5), (fx - 3.5, base + 0.5)]), "night")
            for t in (-3, 0, 3):
                cv.put(fx + t, base, "dusk")


# ------------------------------------------------------------------------------------------------------------- head
def _eye(cv: Canvas, x: float, y: float, p: Pose, far: bool = False) -> None:
    """A bulging toad eye on the corner of the head: a globe of hide, a wet black ball with one cold glint, and a
    heavy lid that sits half down (patient, or bored) until something is worth looking at."""
    x, y = round(x), round(y)
    # D9: the globe a step lighter than the face (plum, a mauve roll): the black ball and its glint sit in a light
    # socket and read in the dark (blind r1: "the eyes get lost")
    cv.shade(m_ell(x + 0.5, y + 0.8, 3.4, 2.7), ("dusk", "plum", "mauve") if D9 else FACE, ks=1)
    if p.eyes in ("shut", "squeeze"):
        cv.line(x - 2, y + (1 if p.eyes == "shut" else 0), x + 2, y + 1, "void")
        cv.line(x - 1, y + 2, x + 1, y + 2, "night")
        return
    lk = 1 if p.look > 0.3 else (-1 if p.look < -0.3 else 0)
    ball = m_ell(x + 0.5, y + 1.0, 2.4, 1.9 if p.eyes != "wide" else 2.3)
    cv.fill(ball, "void")
    if p.eyes == "roll":
        cv.put(x + (1 if far else -1), y + 2, "ice")
    elif p.eyes == "wide":
        cv.put(x - 1 + lk, y, "ice")
        cv.put(x + lk, y + 1, "cream")
    else:
        cv.put(x - 1 + lk, y + 1, "ice")
        if D9:
            cv.put(x + lk, y + 1, "stone")   # D9: a 2 px glint (wet), so it survives the 0.75 draw
    if p.eyes in ("half", "open"):  # the heavy lid, flat across the top of the ball
        cv.line(x - 2, y, x + 2, y, "plum" if p.eyes == "half" else "dusk")
        cv.line(x - 2, y - 1, x + 2, y - 1, "dusk")
        cv.put(x - 2, y, "mauve")
        if D9 and D9_SPECKS:  # the moon on the lid's roll: a muted cluster where the old blue rim sat (D9)
            cv.put(x - 1, y - 1, "plum")
            cv.put(x - 2, y - 1, "mauve")
            cv.put(x - 1, y - 2, "plum")
        if p.eyes == "half":
            cv.line(x - 2, y + 1, x + 2, y + 1, "night")
            if D9:  # D9: under the heavy lid the wet lower half of the ball still catches the moon (the glint the lid
                cv.put(x - 1 + lk, y + 2, "ice")   # hid: the resting frog had no eye in the dark)
                cv.put(x + lk, y + 2, "stone")


def _throat(cv: Canvas, mask: set, glow: float, cx: float, cy: float) -> None:
    """The sac: a soft fold at rest with one ember asleep in it; swollen, the skin goes thin and the swallowed
    light shows through (the Keeper's ember, kept in a throat)."""
    cv.shade(mask, PALE, ks=1)
    for (x, y) in mask:
        if (x, y + 1) not in mask and (x - 1, y) in mask and (x + 1, y) in mask:
            cv.put(x, y, "dusk")
    cv.put(cx, cy, "wine")
    if glow > 0.05:
        r = 0.8 + 2.4 * glow
        core = m_ell(cx, cy, r, r * 0.8) & mask
        cv.fill(core, "wine")
        cv.fill(m_ell(cx, cy, r * 0.7, r * 0.55) & mask, "coral")
        if glow > 0.5:
            cv.fill(m_ell(cx, cy, r * 0.4, r * 0.35) & mask, "apricot")
        if glow > 0.85:
            cv.put(cx, cy, "gold")
            cv.put(cx + 1, cy, "gold")
            for (x, y) in mask:                              # it lights the skin round it
                if (x, y - 1) not in mask and abs(x - cx) < 4:
                    cv.put(x, y, "coral")


def _stitch(cv: Canvas, x: float, y: float, side: int = 1) -> None:
    """Two stitches across the corner of the mouth: pale thread one pixel above and below the lip line."""
    x, y = round(x), round(y)
    for dx in (0, 2 * side):
        cv.put(x + dx, y - 1, "mauve")
        cv.put(x + dx, y + 1, "mauve")
        cv.put(x + dx, y, "void")


def _warts(cv: Canvas, mask: set, pts) -> None:
    for (x, y) in pts:
        x, y = round(x), round(y)
        if (x, y) in mask and cv.get(x, y) not in ("void",):
            cv.put(x, y, "dusk")
            cv.put(x - 1, y - 1, "mauve")


def head(cv: Canvas, p: Pose, hx: float, hy: float) -> None:
    th, m = p.throat, p.mouth
    if p.d == "side":
        hx, hy = round(hx), round(hy)
        skull = m_ell(hx - 1.5, hy - 0.5, 7.5, 4.8) | m_ell(hx + 5.0, hy + 0.8, 4.6, 3.4)
        cv.shade(skull, FACE)
        _warts(cv, skull, ((hx - 5, hy - 2), (hx + 3, hy - 2), (hx - 2, hy + 0)))
        for x in range(hx + 4, hx + 8):                       # the top of the snout catches the light
            top = min((yy for (xx, yy) in skull if xx == x), default=None)
            if top is not None:
                cv.put(x, top + 1, "plum" if x < hx + 4 else "mauve")
        if D9 and D9_SPECKS:  # the moon on the cranium's upper left and the brow ridge over the eye (D9: was the blue rim)
            for (x, y, c) in ((hx - 6, hy - 3, "plum"), (hx - 5, hy - 3, "plum"), (hx - 4, hy - 4, "plum"),
                              (hx - 5, hy - 4, "mauve"), (hx - 3, hy - 4, "plum"), (hx - 4, hy - 3, "dusk"),
                              (hx + 1, hy - 2, "plum"), (hx + 2, hy - 2, "mauve"), (hx + 3, hy - 2, "plum")):
                if (round(x), round(y)) in skull:
                    cv.put(x, y, c)
        cv.line(hx - 1, hy - 1, hx + 4, hy - 1, "night")      # the crease under the brow
        cv.put(hx + 8, hy - 1, "void")                             # the nostril
        drop = 4.5 * m
        jaw = m_poly([(hx - 7.5, hy + 2.0), (hx + 9.4, hy + 1.6), (hx + 8.6, hy + 3.6 + drop),
                      (hx - 1.0, hy + 4.8 + drop * 0.6), (hx - 7.0, hy + 3.8)])
        cv.shade(jaw, PALE, ks=1)
        if m > 0.05:  # inside the mouth: dark, and deep in it the light it swallowed
            gape = m_poly([(hx - 6.5, hy + 2.0), (hx + 7.8, hy + 1.2), (hx + 7.4, hy + 1.6 + drop), (hx - 6.0, hy + 3.0)])
            cv.fill(gape, "void")
            cv.fill(m_ell(hx + 1.0, hy + 2.0 + drop * 0.45, 1.5 + 2.0 * m, 0.6 + 1.3 * m) & gape, "wine")
            cv.fill(m_ell(hx + 1.0, hy + 2.0 + drop * 0.45, 0.8 + 1.1 * m, 0.4 + 0.8 * m) & gape, "coral" if m < 0.7 else "apricot")
        for x in range(round(hx - 7), round(hx + 10)):             # the mouth, ear to ear, turned down at the back
            t = (x - (hx - 7)) / 17.0
            cv.put(x, hy + 2 + (1 if t < 0.25 else 0) + (1 if t < 0.1 else 0) - (1 if t > 0.92 else 0), "void")
        _stitch(cv, hx - 5, hy + 3, 1)
        tcx, tcy = hx + 2.0, hy + 5.4 + drop * 0.7 + th * 1.3   # the sac sags out under the jaw: a double chin
        _throat(cv, m_ell(tcx, tcy, 4.4 + 2.4 * th, 2.4 + 2.2 * th), p.glow, tcx + 0.5, tcy + 0.3)
        for x in range(round(tcx - 3), round(tcx + 2)):       # the moon on the top of the chin
            if cv.get(x, round(tcy - 2 - th)) in ("plum", "dusk"):
                cv.put(x, round(tcy - 2 - th), "mauve")
        cap(cv, p, hx - 6.5, hy - 4.0)
        _eye(cv, hx + 2, hy - 6, p)
        return
    hx, hy = round(hx), round(hy)
    sk = 1 if p.tilt > 0 else (-1 if p.tilt < 0 else 0)
    skull = m_ell(hx, hy + 0.5, 10.4, 4.6) | m_ell(hx, hy - 1.5, 7.5, 4.0)
    cv.shade(skull, FACE)
    if p.d == "front":
        _warts(cv, skull, ((hx - 5, hy - 2), (hx + 4, hy - 3), (hx + 7, hy), (hx - 7, hy + 1)))
        for x in range(hx - 6, hx - 1):                       # a little moonlight on the brow's upper left
            cv.put(x, hy - 4 + (1 if x > hx - 3 else 0), "plum")
        if D9 and D9_SPECKS:  # D9: a brow cluster (mauve on plum) and the lit cheek under the far eye
            for (x, y, c) in ((hx - 5, hy - 3, "plum"), (hx - 4, hy - 3, "mauve"), (hx - 5, hy - 4, "mauve"),
                              (hx - 8, hy + 0, "plum"), (hx - 7, hy + 0, "plum"), (hx - 8, hy - 1, "mauve"),
                              (hx + 3, hy - 4, "plum"), (hx + 4, hy - 4, "plum")):
                if (round(x), round(y)) in skull:
                    cv.put(x, y, c)
        cv.put(hx - 2, hy - 1, "void")                             # nostrils
        cv.put(hx + 2, hy - 1, "void")
        drop = 4.0 * m
        jaw = m_ell(hx, hy + 3.6 + drop * 0.5, 9.0, 2.6 + 0.6 * m)
        cv.shade(jaw, PALE, ks=1)
        for x in range(hx - 4, hx + 2):                       # the moon on the chin
            cv.put(x, hy + 4 + round(drop * 0.5), "mauve")
        if m > 0.05:
            gape = m_ell(hx, hy + 2.2 + drop * 0.4, 8.5, 0.7 + 2.1 * m)
            cv.fill(gape, "void")
            cv.fill(m_ell(hx, hy + 2.4 + drop * 0.45, 1.6 + 1.8 * m, 0.5 + 1.2 * m) & gape, "wine")
            cv.fill(m_ell(hx, hy + 2.4 + drop * 0.45, 0.8 + 1.0 * m, 0.4 + 0.7 * m) & gape, "coral" if m < 0.7 else "apricot")
        for x in range(hx - 9, hx + 10):                           # the frown, ear to ear, the corners drooping
            t = abs(x - hx) / 9.0
            cv.put(x, hy + 1 + (1 if t > 0.5 else 0) + (1 if t > 0.8 else 0) + (1 if t > 0.95 else 0)
                   + round(sk * (x - hx) / 9.0), "void")
        for s in (-1, 1):
            _stitch(cv, hx + s * 7, hy + 3 + round(sk * s), s)
        tcy = hy + 6.0 + drop * 0.6 + th * 1.0
        _throat(cv, m_ell(hx, tcy, 3.8 + 3.4 * th, 1.6 + 2.2 * th), p.glow, hx, tcy + 0.3)
        _eye(cv, hx - 9, hy - 4 + sk, p, far=True)
        _eye(cv, hx + 9, hy - 4 - sk, p)
        cap(cv, p, hx, hy - 5)
        return
    _warts(cv, skull, ((hx - 4, hy - 2), (hx + 5, hy - 3), (hx, hy + 2), (hx - 7, hy + 1)))
    for s in (-1, 1):  # the eyes from behind: globes on the corners
        cv.shade(m_ell(hx + s * 9 + 0.5, hy - 3.5, 3.4, 3.0), ("dusk", "plum", "mauve") if D9 else FACE, ks=1)
    cv.line(hx - 6, hy + 4, hx + 6, hy + 4, "dusk")                # the fold where the head sits in the collar
    if D9 and D9_SPECKS:  # D9: the moon on the back of the skull (upper left) and on the left eye globe
        for (x, y, c) in ((hx - 5, hy - 1, "plum"), (hx - 4, hy - 1, "plum"), (hx - 4, hy - 2, "mauve"),
                          (hx - 3, hy - 2, "plum"), (hx - 10, hy - 5, "plum"), (hx - 9, hy - 5, "mauve")):
            cv.put(x, y, c)
    if th > 0.2:  # from behind, the sac swells out past both cheeks, the light just showing
        for s in (-1, 1):
            m_ = m_ell(hx + s * (8.5 + 1.6 * th), hy + 3.5, 1.4 + 1.6 * th, 1.0 + 1.2 * th)
            _throat(cv, m_, p.glow * 0.6, hx + s * (9.0 + 1.6 * th), hy + 3.6)
    cap(cv, p, hx, hy - 5)


def cap(cv: Canvas, p: Pose, x: float, y: float) -> None:
    """A doorman's pillbox cap, far too small for the head, perched on the crown: a band, a tin badge, a visor."""
    x, y = round(x + p.cap[0]), round(y + p.cap[1])
    if p.cap_off:  # knocked crooked, lifted off the crown
        pts = [(x - 2, y - 6), (x + 3, y - 5), (x + 3, y - 1), (x - 2, y - 2)]
    else:
        tl = 1 if p.d != "side" else 0
        tb = 1 if p.d == "side" else 0
        pts = [(x - 1.5, y - 3 - tb), (x + 2.5, y - 3 + tl), (x + 2.5, y + tl), (x - 1.5, y)]
    m = m_poly(pts)
    cv.shade(m, ("void", "night", "plum"), ks=1)
    top = min(yy for (_, yy) in m)
    lo = max(yy for (_, yy) in m)
    for (xx, yy) in m:
        if yy == lo - 1:
            cv.put(xx, yy, "mauve")   # the band
        elif yy == top and (xx - 1, yy) in m:
            cv.put(xx, yy, "plum")
    if p.d != "back":
        cv.put(x + (1 if p.d == "front" else 2), lo - 2, "stone")  # the tin badge
    if p.d == "side":
        cv.line(x + 3, lo + 1, x + 4, lo + 1, "void")         # the visor
    elif p.d == "front":
        cv.line(x - 1, lo + 1, x + 2, lo + 1, "void")
