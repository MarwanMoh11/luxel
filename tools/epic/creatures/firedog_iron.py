#!/usr/bin/env python3
"""The Grate Hound as hearth furniture: the andiron it lies as in the Manor Kitchen (luxel/enemies/firedog/andiron.gd)
and the six-frame `transform` between the two (played forward to wake, backward to lie down).

The andiron is plainly furniture: straight cast iron, symmetric, a ring-moulded upright post on splayed scroll feet, a
cup collar and a ball finial on top, the billet bar running back flat to a stub leg. No face, no light, no curve that
breathes. What it will become is there only for someone who looks twice: the ball finial is the skull, the post is the
neck, the bar is the spine, the scroll feet are the paws. Waking (transform 0-5): a seam glows and the iron shudders;
the post bows and the bar sags, rib bars drop from it; it is a crouched dark hound, head down; it rises, eyes still
shut; the coals catch in a burst (hot) or the grate coughs ash (cold); it stands.
"""
from __future__ import annotations

from PIL import Image

from firedog_body import draw as draw_hound
from firedog_parts import AX, AY, Canvas, Pose, finish, m_ell, m_line, with_

RAMP = ("void", "night", "dusk")


def _ball(cv: Canvas, keep: set, x: float, y: float, r: float = 3.0) -> None:
    """The ball finial: cast iron, a moonlit spot on its shoulder, a small knob on top."""
    ball = m_ell(x, y, r + 0.4, r)
    cv.shade(ball, RAMP, ks=1)
    hx, hy = int(x - 1.5), int(y - 1.2)
    for (dx, dy, c) in ((0, 0, "mauve"), (1, 0, "plum"), (0, 1, "plum"), (1, 1, "dusk"), (-1, 1, "dusk")):   # D9: a lit sheen
        if (hx + dx, hy + dy) in ball:
            cv.put(hx + dx, hy + dy, c)
            keep.add((hx + dx, hy + dy))
    cv.put(int(x) - 1, int(y - r) - 1, "night")
    cv.put(int(x), int(y - r) - 1, "night")


def _feet(cv: Canvas, keep: set, x0: int, x1: int, y: int, curl_l: bool = True, curl_r: bool = True) -> None:
    """Splayed cast legs from the post's base down to the floor, each ending in a scroll curled up."""
    mid = (x0 + x1) / 2
    for x in range(x0, x1 + 1):
        d = abs(x - mid) / max(1.0, (x1 - x0) / 2)
        cv.put(x, y - round(2 * (1 - d)), "night")
        cv.put(x, y - round(2 * (1 - d)) + 1, "void") if d < 0.9 else None
        keep.add((x, y - round(2 * (1 - d)) + 1))
    for (x, sgn, on) in ((x0, -1, curl_l), (x1, 1, curl_r)):
        if on:
            cv.put(x, y - 1, "mauve")   # D9: the scroll's lit curl (the feet read at 1x)
            keep.add((x, y - 1))
            cv.put(x - sgn, y - 2, "night")
            cv.put(x + sgn, y, "night")


def _post(cv: Canvas, keep: set, x: int, y0: int, y1: int, bow: float = 0.0, w: int = 4) -> list:
    """The upright post, two ring mouldings and the cup collar on top. Returns the top centre."""
    cols = []
    for y in range(y0, y1 + 1):
        t = (y1 - y) / max(1, y1 - y0)
        dx = round(bow * t * t)
        for k in range(w):
            c = "night" if k < w - 1 else "void"
            cv.put(x + k + dx, y, c)
            if c == "void":
                keep.add((x + k + dx, y))
        cols.append(dx)
    for my in (y1 - 3, y0 + 4):
        dx = cols[my - y0]
        for k in range(-1, w + 1):   # D9: the moulding's round catches the moon: mauve, plum, then into shade
            cv.put(x + k + dx, my, ("mauve" if k == 0 else ("plum" if k == 1 else "dusk")) if k < w - 1 else "void")
            keep.add((x + k + dx, my))
        cv.put(x - 1 + dx, my, "stone")
    dx = cols[0]
    for k in range(-1, w + 1):   # the cup collar (D9: its lip lit plum, one mauve glint)
        cv.put(x + k + dx, y0, ("mauve" if k == 0 else ("plum" if k < 2 else "dusk")) if k < w else "night")
        keep.add((x + k + dx, y0))
        cv.put(x + k + dx, y0 + 1, "night")
    for y in range(y0 + 2, y1 + 1):   # D9: the post's lit flat, one px in from its edge, dimming down the post
        if cv.get(x + 1 + cols[y - y0], y) == "night":
            cv.put(x + 1 + cols[y - y0], y, "dusk")
            keep.add((x + 1 + cols[y - y0], y))
    return [x + dx + (w - 1) / 2, y0]


def andiron(d: str, shake: int = 0, cracks: int = 0, sag: float = 0.0, cold: bool = False) -> Image.Image:
    """The hearth andiron. Side: a dead-straight riveted billet bar on a stub leg at the back, the post at the front on
    its splayed scroll feet. Front and back: the decorated post toward the room, the feet splayed either side, the
    bar running back behind it into the fire. `sag` 0..1: the iron giving way into the hound (the post bows, rib bars
    drop from the bar, the ball swells into a skull); `cracks` seams glow; `shake` jolts it."""
    cv, fx, keep = Canvas(52, 44), Canvas(52, 44), set()
    base = AY
    x = AX + shake
    drop = round(3 * sag)
    if d == "side":
        px = x + 5
        by = base - 6 + drop // 2
        for bx in range(x - 12, px + 1):            # the billet bar (D9: its top lit plum, it vanished at night)
            cv.put(bx, by, "plum" if bx < px - 1 else "night")
            keep.add((bx, by))
            cv.put(bx, by + 1, "void")
            keep.add((bx, by + 1))
        cv.put(x - 13, by, "night")
        for (ux, uy) in m_line(x - 13, by, x - 13 - round(sag), by - 1 - round(2 * sag)):   # the bar's end curling up
            cv.put(ux, uy, "dusk" if uy < by else "night")
        for rx in (x - 8, x - 2):
            cv.put(rx, by, "mauve")
            keep.add((rx, by))
        for rx in (x - 7, x - 1):   # D9: each rivet's shadow side, so the heads stand off the lit bar
            cv.put(rx, by, "dusk")
            keep.add((rx, by))
        for ly in range(by + 2, base + 1):          # the stub leg at the back
            cv.put(x - 11, ly, "night")
            cv.put(x - 10, ly, "void")
            keep.add((x - 10, ly))
        cv.put(x - 12, base, "night")
        if sag > 0.0:
            for k in range(3):
                for dy in range(round(1 + 3 * sag)):
                    cv.put(x - 6 + 2 * k, by + 2 + dy, "night")
        _feet(cv, keep, px - 4, px + 6, base - 1)
        top = _post(cv, keep, px, base - 13 + drop, base - 2, 2.5 * sag)
        _ball(cv, keep, top[0] + 0.5 + sag * 1.5, top[1] - 3 + sag, 3.0 + 0.5 * sag)
        seams = [(px + 1, base - 6), (px + 1, base - 10 + drop), (x - 5, by), (x - 1, by)]
    else:
        px = x - 1
        for by in range(base - 9, base - 4):         # the bar's top, running back behind the post into the fire
            cv.put(px + 1, by - 4, "plum" if by < base - 6 else "dusk")   # D9: lit (it vanished at night)
            keep.add((px + 1, by - 4))
            cv.put(px + 2, by - 4, "void")
            keep.add((px + 2, by - 4))
        _feet(cv, keep, px - 6, px + 9, base - 1)
        top = _post(cv, keep, px, base - 13 + drop, base - 2, 0.0)
        _ball(cv, keep, top[0] + 0.5, top[1] - 3 + sag, 3.0 + 0.6 * sag)
        if sag > 0.0:
            for k in range(3):
                cv.put(px - 2 - round(2 * sag), base - 11 + drop + 2 * k, "night")
                cv.put(px + 5 + round(2 * sag), base - 11 + drop + 2 * k, "void")
        seams = [(px + 1, base - 6), (px + 2, base - 10 + drop), (px + 1, base - 3), (px + 2, base - 8)]
    warm = ("wine", "coral", "apricot", "coral") if not cold else ("dusk", "mauve", "sky", "mauve")
    for i in range(min(cracks, len(seams))):
        cv.put(seams[i][0], seams[i][1], warm[i])
        keep.add(seams[i])
    if cracks:
        fx.put(x - 8 - shake, base, "stone")              # grit shaken off the feet
        fx.put(x + 9 - shake, base - 1, "mauve")
    return finish(cv, fx, keep, Pose(d=d))


def transform(d: str, fi: int, cold: bool, stand: Pose) -> Image.Image:
    """Frame `fi` (0..5) of the wake; frame 5 is the standing hound `stand`."""
    if fi == 0:
        return andiron(d, 1, 1, 0.0, cold)
    if fi == 1:
        return andiron(d, -1, 4, 1.0, cold)
    dim = with_(stand, cold=cold, fire=0.0 if cold else 0.12, core=0.0, sparks=0, steam=0.0, smoke=0.0, ash=-1.0,
                extra={})
    if fi == 2:
        return draw_hound(with_(dim, land=1.0, crouch=0.4, eyes="shut", ears="down", head=(1, 2), tail=5.0))
    if fi == 3:
        return draw_hound(with_(dim, crouch=0.3, eyes="shut", ears="back", head=(0, 1), tail=20.0,
                                fire=0.0 if cold else 0.3))
    if fi == 4:
        hot = with_(stand, eyes="wide", ears="up", core=0.0 if cold else 1.0, fire=0.0 if cold else 1.0,
                    sparks=0 if cold else 6, smoke=0.8 if cold else 0.0, ash=0.3 if cold else -1.0, bob=-1.0)
        return draw_hound(hot)
    return draw_hound(stand)
