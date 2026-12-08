#!/usr/bin/env python3
"""The Watcher (kind `owl`, D4E 2026-12-04): pose, palette roles and the owl's parts (head, dish, pipe, legs).

A small barn owl that keeps watch over a lawn, all face: a flat heart-shaped dish far too big for it, two dark holes
for eyes with a cold pupil in each, a hooked beak, and clenched in the beak a long clay pipe whose ember is the stolen
light: it glows on the underside of the dish, puffs a little smoke, flares white-hot when the owl locks on and trails
smoke down its dive. Under the dish: a small puffed egg of a body tiled with feathers like slates, its wings moth-eaten
at the edges, on two stilt legs far too long for an owl that dangle when it flies and reach out ahead, talons open,
when it strikes. Its tic: the head snaps a quarter turn, holds, and clicks back (from behind it spins right round).
The theme follows the Curfew Keeper (BRIEF_D4E): body in void and night, the dish a step lighter (dusk, plum, mauve on
its lit edge), the shared moon-blue rim and lit-side outline, stone only as 1 px accents (talon tips, the beak tip,
the pipe's rim), one warm light (the ember). Drawn at final size (no shrink pass).
"""
from __future__ import annotations

import sys
from dataclasses import dataclass, field, replace
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from warden_parts import Canvas, m_ell, m_line, m_poly  # noqa: E402,F401
from watchers_edge import crescent  # noqa: E402

FW, FH = 48, 48
AX, AY = 24, 40

PLUMAGE = ("void", "night", "dusk")     # the body and the wings' upper side
LINING = ("night", "dusk", "plum")      # the wings' underside, barred, shown when it spreads them at you (the tell)
DISH = ("dusk", "plum", "mauve")        # the face dish: the one lighter mass
HOOD = ("void", "night", "dusk")        # the back of the head round the dish


@dataclass
class Pose:
    d: str = "front"           # front (faces down) | back (faces up) | side (faces right)
    body: str = "perch"        # perch | fly | flare | dive | sprawl | knock
    bob: int = 0               # whole figure down (+) / up (-)
    turn: float = 0.0          # the head: -1..1 a quarter turn (front: to the viewer's left/right; side: to us)
    swivel: bool = False       # back view: the head spun right round, the dish looking back at you
    tilt: int = 0              # the dish rolls (dazed): -1 / 1
    eyes: str = "open"         # open | wide | blink
    look: tuple = (0, 0)       # the pupils' offset in their sockets
    ember: float = 0.6         # 0..1 the stolen light in the pipe's bowl
    pipe_off: bool = False     # the pipe knocked out of its beak, smouldering in the grass
    smoke: int = -1            # a puff of smoke rising from the bowl: which frame of it (-1 none)
    stroke: str = "mid"        # wings: up | mid | down | glide (fly)
    flare: float = 0.0         # 0..1 how far the wings are spread at you (tell)
    reach: float = 0.0         # 0..1 the legs thrown forward, talons open (tell, dive)
    sway: int = 0              # dangling legs' sway (px)
    head_dy: int = 0
    shake: int = 0             # 1 px tremble of the wing tips
    ruffle: int = -1           # stagger: which loose-feather frame (-1 none)
    extra: dict = field(default_factory=dict)


def with_(p: Pose, **kw) -> Pose:
    return replace(p, **kw)


class Frame:
    """A frame being built: the body canvas, an fx canvas drawn over the outline (smoke, sparks, loose feathers),
    and the pixels the rim pass must keep (the ember and its glow, the pipe, talon tips)."""

    def __init__(self) -> None:
        self.cv = Canvas(FW, FH)
        self.fx = Canvas(FW, FH)
        self.keep: set = set()

    def k(self, x, y, c) -> None:
        self.cv.put(x, y, c)
        self.keep.add((round(x), round(y)))


# ------------------------------------------------------------------------------------------------------ the pipe
EMBER = ((0.1, ("night", "night")), (0.35, ("wine", "night")), (0.6, ("coral", "wine")),
         (0.85, ("apricot", "coral")), (9.0, ("gold", "apricot")))


def bowl(f: Frame, x: int, y: int, level: float, glow_up=(), smoke: int = -1) -> None:
    """The pipe's bowl, 3 wide and 3 tall, its top-left at (x, y), rising from the end of the stem: a stone lip,
    the ember in its mouth (night when out .. gold when it locks), a round clay belly, its glow on whatever hangs
    over it (`glow_up`), smoke rising (fx). Drawn hard (the lock) the ember swells over the lip with a coral halo."""
    hot, warm = next(c for (t, c) in EMBER if level < t)
    f.k(x, y, "stone")
    f.k(x + 1, y, hot)
    f.k(x + 2, y, warm)
    f.k(x, y + 1, "mauve")
    f.k(x + 1, y + 1, "plum")
    f.k(x + 2, y + 1, "dusk")
    f.k(x + 1, y + 2, "dusk")
    f.k(x, y + 2, "dusk")
    if level >= 0.6:
        for (gx, gy) in glow_up:      # the dish lit from below by its own pipe
            if (gx, gy) in f.cv.px:
                f.k(gx, gy, "wine" if level < 0.85 else "coral")
    if level >= 0.85:                 # sparks thrown up when it draws hard (the lock)
        f.fx.put(x + 2, y - 3, "apricot")
        f.fx.put(x, y - 4, "coral")
    if level >= 0.98:                 # white-hot: the coal heaps over the lip, a halo round it
        f.k(x, y, "apricot")
        f.k(x + 1, y - 1, "gold")
        f.k(x + 2, y - 1, "apricot")
        f.k(x + 1, y, "gold")
        f.k(x + 2, y, "gold")
        for (hx, hy) in ((x - 1, y - 1), (x + 3, y - 1), (x + 1, y - 2), (x - 1, y + 1), (x + 3, y + 1)):
            f.fx.put(hx, hy, "coral")
        f.fx.put(x + 3, y - 4, "apricot")
        f.fx.put(x - 1, y - 3, "coral")
    if smoke >= 0:
        puff(f, x + 1, y - 2, smoke)


def puff(f: Frame, x: int, y: int, k: int) -> None:
    """A small ring of smoke rising and opening (fx, never body): mauve, then dusk as it thins."""
    c = "mauve" if k < 2 else "dusk"
    yy = y - 2 * k
    if k == 0:
        f.fx.put(x, yy, c)
        f.fx.put(x + 1, yy - 1, c)
    else:
        r = 1 if k < 2 else 2
        for (dx, dy) in ((-r, 0), (r, 0), (0, -1), (0, 1)) if k < 3 else ((-r, 0), (r, -1)):
            f.fx.put(x + dx, yy + dy, c)


def stem(f: Frame, pts, col: str = "mauve") -> None:
    """The long clay stem, 1 px, along the points (a stone dot where the light catches its top)."""
    for a, b in zip(pts, pts[1:]):
        for (x, y) in m_line(a[0], a[1], b[0], b[1]):
            f.k(x, y, col)


def dropped_pipe(f: Frame, x: int, y: int, ember: float, smoke: int = -1, flip: bool = False) -> None:
    """Knocked out of its beak: the pipe lies in the grass, still smouldering."""
    s = -1 if flip else 1
    stem(f, [(x, y), (x + 4 * s, y)])
    bowl(f, x + 5 * s if not flip else x - 7, y - 2, ember, (), smoke)


# ------------------------------------------------------------------------------------------------------ the face
def socket(f: Frame, x0: int, y0: int, p: Pose, w: int = 3) -> None:
    """An eye: a dark hole with one moon-cold pupil (a lid line when it blinks; anywhere in the hole when dazed)."""
    for yy in range(3):
        for xx in range(w):
            corner = (yy != 1) and (xx == 0 or xx == w - 1) and w == 3
            f.k(x0 + xx, y0 + yy, "night" if corner else "void")
    if p.eyes == "blink":
        for xx in range(w):
            f.k(x0 + xx, y0 + 1, "dusk")
        return
    lx, ly = p.look
    px = x0 + min(w - 1, max(0, (w // 2) + lx))
    if p.eyes == "wide":                # the lock: the pinprick goes white-cold and swells
        py = y0 + max(0, min(1, 1 + ly))
        f.k(px, py, "ice")
        f.k(px, py + 1, "sky")
        return
    py = y0 + max(0, min(2, 2 + ly))    # on watch: a cold pinprick low in the hole, glaring from under the brow
    f.k(px, py, "sky")


def dish(f: Frame, p: Pose, mx: float, hy: float, narrow: int = 0) -> tuple:
    """The flat heart-shaped dish, centred at (mx, hy): two lobes meeting in a ridge with a notch at the top, a dark
    rim of stiff feathers round its lower edge, two eye holes, the hooked beak. `narrow` squeezes the far (right)
    lobe when the head turns away. Returns the beak's tip (where the pipe is clenched)."""
    lt = p.tilt
    lobe_l = m_ell(mx - 2.8, hy - 0.3, 3.9, 4.0)
    lobe_r = m_ell(mx + 2.8 - narrow * 0.6, hy - 0.3 + lt, 3.9 - narrow, 4.0)
    v = m_poly([(mx - 5.5, hy + 1.5), (mx + 5.5 - narrow, hy + 1.5 + lt), (mx, hy + 6.0)])
    disc = lobe_l | lobe_r | v
    f.cv.shade(disc, DISH, ks=1)
    ix, iy = round(mx), round(hy)
    for y in range(iy - 3, iy - 1):     # the ridge where the two lobes meet
        f.cv.put(ix, y, "dusk")
    col = [y for (x, y) in disc if x == ix]
    if col:                             # the heart's notch at the top
        f.cv.put(ix, min(col), "night")
    rw = 3 if narrow < 2 else 2
    rx0 = ix + 1 - narrow // 2
    # D9: the read moves inward: the disc round each eye is the face's lightest plane (mauve, the near eye's outer
    # cheek catching the moon in rose), the dish's own rim stays dusk/plum, so two dark eyes sit in a pale ring
    ring = [(ix - 4, iy, "mauve"), (ix - 4, iy + 1, "mauve"), (ix - 3, iy + 2, "mauve"), (ix - 2, iy + 2, "mauve"),
            (ix - 1, iy + 2, "plum"), (ix - 4, iy - 1, "rose"), (ix - 5, iy, "plum"),
            (rx0 + rw, iy + lt, "plum"), (rx0 + rw, iy + 1 + lt, "plum"), (rx0, iy + 2 + lt, "mauve"),
            (rx0 + 1, iy + 2 + lt, "mauve"), (rx0 + rw - 1, iy + 2 + lt, "plum")]
    for (x, y, c) in ring:
        if (x, y) in disc:
            f.cv.put(x, y, c)
    socket(f, ix - 3, iy - 1, p)
    for (bx_, by_) in ((ix - 1, iy - 2), (ix - 2, iy - 2), (ix + 1, iy - 2 + lt)):   # the brows meet low: a frown
        if (bx_, by_) in disc and p.eyes != "wide":
            f.cv.put(bx_, by_, "night")
    socket(f, rx0, iy - 1 + lt, p, rw)
    f.k(ix, iy + 2, "mauve")            # the beak, hooked down, its tip the face's one stone point
    f.k(ix, iy + 3, "stone")
    return ix, iy + 3


def pipe_front(f: Frame, p: Pose, bx: int, by: int, side: int = 1) -> None:
    """Clenched in the corner of the beak, the long stem runs out and down past the dish, and the bowl rises from its
    end beside the face (a J), so the ember lights the dish from the side and below."""
    if p.pipe_off:
        return
    s = side
    stem(f, [(bx + s, by), (bx + 4 * s, by + 2), (bx + 6 * s, by + 2)])
    gx = bx + 6 * s if s > 0 else bx + 6 * s - 2
    glow = [(bx + 1 * s, by - 1), (bx + 2 * s, by - 1), (bx + 3 * s, by - 1), (bx + 4 * s, by - 2), (bx + 5 * s, by - 2)]
    bowl(f, gx, by - 1, p.ember, glow, p.smoke)     # (under the eye, never on it)


def hood_front(f: Frame, cx: float, hy: float, notch: bool = True) -> set:
    """The head round the dish: two soft lobes with a notch between them (the barn owl's heart, no tufts), so the
    silhouette alone says owl; dark, it frames the dish like a hood."""
    h = m_ell(cx - 3.0, hy - 0.8, 3.8, 4.0) | m_ell(cx + 3.0, hy - 0.8, 3.8, 4.0) | m_ell(cx, hy + 0.6, 6.3, 4.1)
    ix = round(cx)
    top = min(y for (x, y) in h if x == ix)
    f.notch = {(ix, top)} if notch else set()     # a shallow dip only: the heart is the face, not the skull
    h -= f.notch
    f.cv.shade(h, HOOD, ks=1)
    # D9: the crown catches the moon as a soft crescent one pixel inside the edge of the near lobe (the rim moved inward)
    crescent(f.cv, h, cx - 3.0, hy - 0.4, ("plum", "dusk"), only=("void", "night", "dusk"), deg=40.0)
    return h


def carve_notch(f: Frame) -> None:
    """Keep the notch between the head's two lobes open whatever was drawn over it (the dish's top)."""
    for q in getattr(f, "notch", ()):
        f.cv.px.pop(q, None)


def head_front(f: Frame, p: Pose, cx: float, hy: float) -> None:
    hood_front(f, cx, hy)
    t = p.turn
    if abs(t) < 0.3:
        bx, by = dish(f, p, cx, hy)
        pipe_front(f, p, bx, by, 1)
    elif t > 0:     # snapped a quarter to the viewer's right: the dish slides over, its far lobe squeezed
        bx, by = dish(f, p, cx + 2, hy, narrow=2)
        pipe_front(f, p, bx, by, 1)
    else:           # the click back overshoots a pixel (or the head is knocked round the other way)
        bx, by = dish(f, p, cx - (1 if t > -0.6 else 2), hy)
        pipe_front(f, p, bx, by, -1 if t <= -0.6 else 1)
    carve_notch(f)


def head_side(f: Frame, p: Pose, cx: float, hy: float) -> None:
    """Profile (faces right): the round head, the dish a flat plate on its front with one eye hole, the beak, the
    pipe held out in front, its bowl dropping below the line of the beak."""
    ix, iy = round(cx), round(hy)
    h = m_ell(cx, hy, 5.0, 5.0)
    f.cv.shade(h, HOOD, ks=1)
    crescent(f.cv, h, cx, hy, ("plum", "dusk"), only=("void", "night", "dusk"), deg=40.0)   # D9: the crown catches the moon
    if p.turn >= 0.5:     # the tic: it turns its face full on to us over its shoulder
        bx, by = dish(f, p, cx + 0.5, hy)
        pipe_front(f, p, bx, by, 1)
        return
    plate = m_ell(cx + 2.8, hy + 0.5, 3.1, 4.6)    # D9: the plate a pixel wider (it is the profile's face: it reads first)
    f.cv.shade(plate, DISH, ks=1)
    for y in range(iy - 2, iy + 4):     # the dish's rim of stiff feathers where it meets the head
        if (ix, y) in plate:
            f.cv.put(ix, y, "dusk")
    for (x, y, c) in ((ix + 2, iy + 1 + p.tilt, "mauve"), (ix + 3, iy + 1 + p.tilt, "mauve"),
                      (ix + 5, iy - 1 + p.tilt, "plum"), (ix + 5, iy + p.tilt, "mauve"), (ix + 4, iy - 3 + p.tilt, "rose")):
        if (x, y) in plate:            # D9: the eye's pale ring on the plate, the brow over it catching the moon
            f.cv.put(x, y, c)
    socket(f, ix + 2, iy - 2 + p.tilt, p)
    f.k(ix + 5, iy + 1, "mauve")
    f.k(ix + 6, iy + 1, "mauve")
    f.k(ix + 6, iy + 2, "stone")
    if p.turn < -0.2:     # the click back overshoots: the plate pressed flat, a pixel further round
        f.k(ix + 6, iy, "plum")
    if not p.pipe_off:      # a J held out ahead: the stem forward and down from the beak, the bowl rising at its end
        stem(f, [(ix + 6, iy + 3), (ix + 9, iy + 5), (ix + 10, iy + 5)])
        bowl(f, ix + 10, iy + 2, p.ember, [(ix + 5, iy + 3), (ix + 4, iy + 3), (ix + 4, iy + 4)], p.smoke)


def head_back(f: Frame, p: Pose, cx: float, hy: float) -> None:
    """From behind: the round dark head, the dish's rim showing at both sides, the pipe's smoke rising past it; or
    spun right round (the tic) to look back at you."""
    h = hood_front(f, cx, hy, notch=p.swivel)
    ix, iy = round(cx), round(hy)
    if p.swivel:
        bx, by = dish(f, p, cx, hy + 0.5)
        pipe_front(f, p, bx, by, 1)
        carve_notch(f)
        return
    for y in (iy, iy + 1):
        f.cv.put(ix - 7, y, "plum")
        f.cv.put(ix + 7, y, "dusk")
    for i, (x, y) in enumerate(((ix - 2, iy), (ix + 2, iy + 1))):
        if (x, y) in h:                # two feather tiles on the nape (D9: plum scallops, the near one capped mauve)
            f.cv.put(x, y, "mauve" if i == 0 else "plum")
            for (dx, dy, c) in ((-1, 1, "plum" if i == 0 else "dusk"), (1, 1, "dusk"), (0, 1, "night")):
                if (x + dx, y + dy) in h:
                    f.cv.put(x + dx, y + dy, c)
    if p.ember >= 0.6 and not p.pipe_off:     # the ember's light round the head from the far side
        f.k(ix + 5, iy + 3, "wine" if p.ember < 0.85 else "coral")
        f.fx.put(ix + 7, iy + 3, "coral" if p.ember < 0.85 else "apricot")
        if p.ember >= 0.98:                   # white-hot: its glow spills round both sides of the head
            for (gx, gy, c) in ((ix + 7, iy + 2, "gold"), (ix + 8, iy + 3, "coral"), (ix + 7, iy + 4, "coral"),
                                (ix + 6, iy + 4, "apricot"), (ix + 8, iy + 1, "coral")):
                f.fx.put(gx, gy, c)
    if p.smoke >= 0:
        puff(f, ix + 5, iy - 3, p.smoke)


# -------------------------------------------------------------------------------------------------------- legs
def leg(f: Frame, x0, y0, x1, y1, toes: str = "grip", side: int = 1) -> None:
    """A stilt leg (1 px, rimmed deep), a feathered knee band, and toes: grip (perched), curl (dangling), open
    (strike), limp."""
    for (x, y) in m_line(x0, y0, x1, y1):
        f.cv.put(x, y, "night")
    f.cv.put(round(x0 + (x1 - x0) * 0.25), round(y0 + (y1 - y0) * 0.25), "plum")
    x1, y1 = round(x1), round(y1)
    if toes == "grip":
        f.cv.put(x1 - 1, y1, "night")
        f.cv.put(x1 + 1, y1, "night")
        f.k(x1 - 1 if side < 0 else x1 + 1, y1 + 1, "stone")
    elif toes == "grip_side":
        f.cv.put(x1 + 1, y1, "night")
        f.cv.put(x1 + 2, y1, "night")
        f.cv.put(x1 - 1, y1, "night")
        f.k(x1 + 3, y1 + 1, "stone")
    elif toes == "curl":
        f.cv.put(x1 + side, y1, "night")
        f.k(x1 + side, y1 + 1, "stone")
    elif toes == "open":      # talons spread toward what it strikes: three stone hooks
        dx, dy = (x1 - x0), (y1 - y0)
        n = max(1.0, (dx * dx + dy * dy) ** 0.5)
        ux, uy = dx / n, dy / n
        px, py = -uy, ux
        for s in (-1.4, 0.0, 1.4):
            f.cv.put(x1 + px * s * 0.6, y1 + py * s * 0.6, "night")
            f.k(x1 + ux * 1.6 + px * s, y1 + uy * 1.6 + py * s, "stone")
    elif toes == "limp":
        f.cv.put(x1 + side, y1, "night")


def tiles(f: Frame, pts, col: str = "plum") -> None:
    """Feathers laid like slates: a 1 px scallop (lit cap, dark under) at each point, only on dark plumage. D9: plum
    scallops, the first (nearest the moon) capped mauve, so the breast reads as feathers in the night."""
    for i, (x, y) in enumerate(pts):
        cap = "mauve" if i == 0 else col
        for (dx, dy, c) in ((-1, 0, col), (0, -1, cap), (1, 0, "dusk"), (0, 0, "void")):
            q = (round(x + dx), round(y + dy))
            if q in f.cv.px and f.cv.px[q] in ("void", "night", "dusk"):
                f.cv.put(q[0], q[1], c)


def daze(f: Frame, cx: int, top: int, k: int) -> None:
    """Dazed: two cold motes circling over its head (fx), a quarter turn on each frame."""
    for j, ph in enumerate((k, k + 2)):
        a = (ph % 4)
        dx, dy = ((-4, 0), (0, -2), (4, 0), (0, 1))[a]
        f.fx.put(cx + dx, top + dy, "ice" if j == 0 else "sky")
        f.fx.put(cx + dx + 1, top + dy, "sky")


def loose_feathers(f: Frame, cx: int, top: int, k: int) -> None:
    """Stagger: three feathers knocked loose, drifting a little further each frame (fx, never body)."""
    for i, (dx, dy, c) in enumerate(((-7, -2, "mauve"), (6, -4, "plum"), (-3, -7, "mauve"))):
        x = cx + dx + (k if dx > 0 else -k) * (1 if i != 2 else 0)
        y = top + dy - k + (k // 2) * (i == 2)
        f.fx.put(x, y, c)
        f.fx.put(x + (1 if k % 2 == 0 else 0), y + 1, "night")
