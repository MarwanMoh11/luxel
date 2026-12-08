#!/usr/bin/env python3
"""The Pincushion (kind `thornhog`): a frame from a pose, in every body mode (standing / curling, the ball, on its
back, sat up dizzy, reared up dazzled). Parts and colours: thornhog_parts.py; schedule and export: thornhog.py.
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import thornhog_parts as tp  # noqa: E402
from thornhog_parts import AX, AY, FELT, FH, FACE, FW, VELVET, Draw, Pose, m_ell, m_line, with_  # noqa: E402
from warden_parts import outline  # noqa: E402
from irons_light import SHEEN, SHEEN_S, form_light, gleam, rim_soft  # noqa: E402
from irons_light import patch as hl_patch  # noqa: E402


def _lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def _surface(cx, cy, rx, ry, deg, inset=1.5):
    a = math.radians(deg)
    return cx + math.cos(a) * (rx - inset), cy + math.sin(a) * (ry - inset)


def _bottom_row(mask: set, x0: int, x1: int) -> list:
    out = []
    for x in range(x0, x1 + 1):
        ys = [y for (xx, y) in mask if xx == x]
        if ys:
            out.append((x, max(ys)))
    return out


# --------------------------------------------------------------------------------------------- standing / curling
def stand(dr: Draw, p: Pose) -> None:
    c = p.curl
    base = AY + p.bob
    side = p.d == "side"
    cx = AX - 1 if side else AX
    rx = _lerp(9.9 if side else 10.3, 6.6, c)
    ry = _lerp(6.7, 6.6, c)
    cy = _lerp(base - 7.3, base - 7.6, c)
    cut = _lerp(base - 2.0, base - 1.0, c)
    body = m_ell(cx, cy, rx, ry)
    if side and c < 0.7:  # a hedgehog's slope: the back humped high, the front run down to the face
        k = 1.0 - c / 0.7
        body = (body - {q for q in body if q[0] > cx + 2 and q[1] < cy - 2 + (q[0] - cx - 2) * 0.55 * k}) \
            | m_ell(cx - 2.0, cy - 0.8 * k, rx - 1.5, ry + 0.6 * k)
    body = {q for q in body if q[1] <= cut}
    if c < 0.55:
        if side:
            tp.legs(dr, [cx - 7, cx - 4, cx + 3, cx + 6], base, p.step, far=(1, 3), splay=p.splay)
        elif p.d == "front":
            tp.legs(dr, [cx - 8, cx - 5, cx + 4, cx + 7], base, p.step, far=(0, 3), splay=p.splay)
        else:
            tp.legs(dr, [cx - 7, cx + 6], base, p.step, splay=p.splay)
    dr.cv.shade(body, VELVET, ks=2)
    form_light(dr.cv, body, cx - (2.0 if side else 0.0), cy, rx, ry, thr=0.38)   # D9: the lit plane, inward
    top = (cx - (1 if side else 0), round(cy - ry + 2))
    if p.d == "back":  # from behind the tufting shows: creases pulled in to the button
        tp.quilting(dr, body, top, [(cx - rx * 0.78, cut - 1), (cx - rx * 0.28, cut), (cx + rx * 0.28, cut),
                                    (cx + rx * 0.78, cut - 1)], reach=0.45)
    else:  # side and front: only the button sunk in its dimple, and the lobes' soft lit lips
        tp.quilting(dr, body, top, [], reach=0.0)
        for (lx, ly) in ([(cx - rx * 0.45, cy - 1), (cx + 1.5, cy - 3)] if side else [(cx - 5, cy - 2), (cx + 3, cy - 3)]):
            for (x, y) in m_line(lx, ly, lx + 1, ly - 2):
                if (x, y) in body and dr.cv.get(x, y) == "night":
                    dr.cv.put(x, y, "dusk")
    for x in range(top[0] - 1, top[0] + 2):              # the dimple the tuft button pulls into the top
        ys = [y for (xx, y) in body if xx == x]
        if ys and c < 0.6:
            dr.cv.put(x, min(ys), None)
    # the felt band round its base (pincushion trim): the belly seam and the light live in it
    band = {q for q in body if q[1] >= cut - 2.0 - 1.5 * c}
    dr.cv.shade(band, FELT, ks=1, kl=0)
    for (x, y) in band:
        if (x, y - 1) not in band and (x, y - 1) in body:
            dr.cv.put(x, y, "plum" if x < cx + 2 else "dusk")
    if p.d != "back" or p.light > 0.25:  # the seam runs round the base: from behind it shows only when it strains
        seam = [(x, y - 1) for (x, y) in _bottom_row(body, round(cx - rx + 3), round(cx + rx - 3))]
        tp.seam_light(dr, seam, p.light, step=2, phase=1)
        if p.light > 0.5:  # it strains: the glow spills a pixel above the stitches
            for (x, y) in seam[2:-2:3]:
                if (x, y - 1) in body:
                    dr.k(x, y - 1, "wine")
    _velvet_sheen(dr, body, cx, cy, rx, ry, side, p.d, c)
    _felt_pleats(dr, band, body, cx, rx, p.d, c)
    ln = 3.4 + 1.5 * p.bristle
    if side:
        angs = [164 + i * 15.0 for i in range(13)] + ([140, 28] if c > 0.3 else [])
        angs = [a for a in angs if not (228 < a < 244 or 284 < a < 298) and a < 324]  # the face keeps clear air
    else:
        angs = [176 + i * 15.0 for i in range(13)] + ([148, 34] if c > 0.3 else [])
        angs = [a for a in angs if not (240 < a < 254 or 288 < a < 302)]
    if p.style == "brush":    # concept B, a boot brush: a flat back of stiff bristles, nothing stuck in it
        angs = []
        xs = sorted({x for (x, _) in body})
        for x in xs[2:-2]:
            ty = min(y for (xx, y) in body if xx == x)
            for k in range(1, 4):
                dr.k(x, ty - k, "deep" if x < cx else "night")
            dr.k(x, ty - 4, "dusk" if x % 2 else "plum")
    elif p.style == "wax":    # concept C, a candle-back: snuffed candles all over, a few pins
        angs = angs[::3]
    if p.style == "pin":   # the long pins that carry the silhouette, the rest fine needles between them
        bold = angs[1::2]
        tp.bold_pins(dr, body, cx, cy, rx, ry, bold, ln + 0.6, p.rattle, seed=1 if side else 3)
        angs = angs[0::2]
    tp.pins(dr, body, cx, cy, rx, ry, angs, ln - 0.6, p.rattle, seed=1 if side else 3)
    if p.style == "wax":
        for deg, h, lean in ((208, 4, -40), (232, 5, -22), (258, 6, -6), (284, 4, 12), (312, 5, 30)):
            q = _surface(cx, cy, rx, ry, deg if side else deg + 8, 1.2)
            tp.candle(dr, q[0], q[1], lean, h, p.wobble, glint=h > 5)
    if p.style == "pin":   # pins stuck all over its face, heads dotted across the velvet
        spots = ([(-0.55, -0.35), (-0.15, -0.55), (0.22, -0.30), (-0.62, 0.15)] if side else
                 [(-0.62, -0.30), (0.55, -0.45), (-0.80, 0.15), (0.80, 0.10)] if p.d == "front" else
                 [(-0.55, -0.35), (0.45, -0.50), (-0.20, 0.05), (0.60, 0.15)])
        if c < 0.7:
            tp.surface_pins(dr, body, cx, cy, rx, ry, spots, seed=1 if side else 2)
    # the two hatpins standing above the rest (pearl heads)
    ca = _surface(cx, cy, rx, ry, 236 if side else 247, 1.6)
    cb = _surface(cx, cy, rx, ry, 292 if side else 296, 1.4)
    if p.style == "pin":
        tp.hatpin(dr, ca[0], ca[1], -30 if side else -22, 5, p.wobble)
        tp.hatpin(dr, cb[0], cb[1], 34 if side else 30, 4, -p.wobble, glint=False)
    if side:
        _face_side(dr, p, cx + rx - 2.2, cy + 2.4, c)
        if c < 0.5:
            tp.thread_tail(dr, cx - rx + 1.5, cy + 2.5, p.tail)
    elif p.d == "front":
        _face_front(dr, p, cx, cut - 3.0, c)
    elif c < 0.3:  # the thread tucks in with the curl
        tp.thread_tail(dr, cx - 0.5, cut + 0.5, p.tail, down=True)


def _velvet_sheen(dr: Draw, body: set, cx, cy, rx, ry, side: bool, d: str, c: float) -> None:
    """D9: the light the moon-blue rim used to carry, moved inward: the velvet's nap catches the moon in a soft spot
    on the dome's upper left (plum, one mauve fleck) and a smaller one on the far lobe."""
    if side:
        hl_patch(dr.k, body, cx - rx * 0.42 - 1.0, cy - ry * 0.42, SHEEN)
        hl_patch(dr.k, body, cx + 1.0, cy - ry * 0.40, SHEEN_S)
    elif d == "front":
        hl_patch(dr.k, body, cx - rx * 0.50, cy - ry * 0.45, SHEEN)
        hl_patch(dr.k, body, cx + rx * 0.52, cy - ry * 0.30, SHEEN_S)
    else:
        hl_patch(dr.k, body, cx - rx * 0.48, cy - ry * 0.40, SHEEN)
        hl_patch(dr.k, body, cx + rx * 0.40, cy - ry * 0.45, SHEEN_S)


def _felt_pleats(dr: Draw, band: set, body: set, cx, rx, d: str, c: float) -> None:
    """D9, the garment fold: the felt trim gathered in pleats: a lit mauve lip every third px along its top on the
    lit half (plum under it), the pleat's shadow crease beside it."""
    tops = sorted((x, y) for (x, y) in band if (x, y - 1) not in band and (x, y - 1) in body)
    lim = cx + (rx * 0.55 if d != "back" else rx * 0.7)
    seam = {(x, y - 1) for (x, y) in _bottom_row(body, round(cx - rx + 3), round(cx + rx - 3))}
    for (x, y) in tops:
        if x > lim or (x - round(cx)) % 3 != 0 or (x, y) in seam:   # never over the seam: its stitch is the light
            continue
        dr.k(x, y, "mauve")
        if (x, y + 1) in band and (x, y + 1) not in seam:
            dr.k(x, y + 1, "plum")
        if (x + 1, y) in band and (x + 1, y) not in seam:
            dr.k(x + 1, y, "night")


def _face_side(dr: Draw, p: Pose, fx: float, fy: float, c: float) -> None:
    """The tiny face peeking out of the velvet, a pointed snout, the thimble over its tip, a bead eye."""
    if c > 0.72:  # tucked away: only the thimble shows at the seam
        tp.thimble_side(dr, fx + 0.5, fy + 2.5)
        if p.eyes == "peek":
            tp.eye(dr, fx - 2, fy + 0.5, "peek")
        return
    k = 1.0 - c * 0.9
    fy -= p.sniff * 0.4
    patch = m_ell(fx, fy, 3.0 * k + 0.6, 2.5 * k + 0.4)
    dr.cv.shade(patch, FACE, ks=1)
    tip_x = fx + (4.5 + p.reach) * k + 1.0
    tip_y = fy + 0.6 - p.sniff
    snout = tp.m_poly([(fx + 0.5, fy - 1.6 * k), (tip_x, tip_y - 0.6), (tip_x, tip_y + 0.6), (fx + 0.5, fy + 1.8 * k)])
    dr.cv.shade(snout, FACE, ks=1)
    for x in range(round(fx + 1), round(tip_x)):       # the moon on the top of the snout
        ys = [y for (xx, y) in snout if xx == x]
        if ys:
            dr.k(x, min(ys), "mauve")
    if p.style == "pin":
        tp.thimble_side(dr, tip_x, tip_y)
    else:
        dr.k(tip_x, tip_y, "void"); dr.k(tip_x, tip_y - 1, "void")
    tp.eye(dr, fx - 1.0, fy - 2.2 * k, p.eyes)
    dr.k(fx - 2.5, fy - 2.8 * k - 0.6, "plum")          # the ear, a fold of felt
    dr.k(fx + 0.5, fy + 2.2 * k, "night")               # the mouth line under the snout
    dr.k(fx + 1.5, fy + 2.0 * k, "night")


def _face_front(dr: Draw, p: Pose, fx: float, fy: float, c: float) -> None:
    if c > 0.72:
        tp.thimble_front(dr, fx, fy + 1.5)
        if p.eyes == "peek":
            tp.eye(dr, fx - 4, fy - 1, "peek", 1)
            tp.eye(dr, fx + 2, fy - 1, "peek")
        return
    k = 1.0 - c * 0.85
    fy -= p.sniff * 0.5
    patch = m_ell(fx, fy - 1.0, 3.6 * k + 0.4, 2.2 * k + 0.4)
    dr.cv.shade(patch, FACE, ks=1)
    muzzle = tp.m_poly([(fx - 2.0 * k, fy - 0.5), (fx + 2.0 * k, fy - 0.5), (fx + 0.6, fy + 2.5 * k), (fx - 0.6, fy + 2.5 * k)])
    dr.cv.shade(muzzle, FACE, ks=1)
    for x in range(round(fx - 3 * k), round(fx)):
        dr.k(x, round(fy - 3.0 * k - 0.2), "mauve")      # the moon on the brow
    tp.eye(dr, fx - 4.0, fy - 2.6 * k, p.eyes, 0)
    tp.eye(dr, fx + 2.0, fy - 2.6 * k, p.eyes, 0)
    if p.style == "pin":
        tp.thimble_front(dr, fx, fy + 2.6 * k - p.sniff * 0.5)
    else:
        dr.k(fx, fy + 2, "void"); dr.k(fx - 1, fy + 2, "void")


# --------------------------------------------------------------------------------------------------------- the ball
_SHEEN_BALL = [(0, -1, "plum"), (-1, 0, "plum"), (0, 0, "mauve"), (1, 0, "plum"), (0, 1, "dusk"), (1, -1, "dusk"),
                (-1, 1, "dusk")]

def ball(dr: Draw, p: Pose) -> None:
    base = AY + p.bob
    r = 6.5
    cx, cy = AX, base - r - 1.0
    body = m_ell(cx, cy, r, r)
    dr.cv.shade(body, VELVET, ks=2)
    form_light(dr.cv, body, cx, cy, r, r, thr=0.36)
    hl_patch(dr.k, body, cx - r * 0.42, cy - r * 0.42, SHEEN_S if p.light > 0.5 else _SHEEN_BALL)  # D9: the moon stays put as it rolls
    sd = math.degrees(p.spin)
    if p.d == "side":
        u = (math.cos(p.spin), math.sin(p.spin))
        seam = [q for q in m_line(cx - u[0] * r, cy - u[1] * r, cx + u[0] * r, cy + u[1] * r) if q in body]
        strip = {(x + ox, y + oy) for (x, y) in seam for (ox, oy) in ((0, 0), (round(-u[1]), round(u[0])), (round(u[1]), round(-u[0])))} & body
        dr.cv.shade(strip, FELT, ks=1, kl=0)
        tp.seam_light(dr, seam, p.light, step=2, phase=int(sd) % 2)
        bx, by = cx - u[1] * r * 0.5, cy + u[0] * r * 0.5   # the tuft button rides round
        if (round(bx), round(by)) in body:
            dr.k(bx, by, "plum")
            dr.cv.put(bx + u[0], by + u[1], "void"); dr.cv.put(bx - u[0], by - u[1], "void")
        cands = [(sd + 205, -1), (sd + 250, 1)]
    else:
        off = r * 0.7 * math.sin(p.spin)
        y = round(cy + off)
        seam = sorted([q for q in body if q[1] == y])
        strip = {q for q in body if abs(q[1] - y) <= 1}
        dr.cv.shade(strip, FELT, ks=1, kl=0)
        tp.seam_light(dr, seam, p.light, step=2, phase=int(sd) % 2)
        if math.cos(p.spin) > 0.2:
            dr.k(cx, cy - r * 0.6 * math.cos(p.spin) - 1, "plum")
        cands = [(250 + 10 * math.sin(p.spin), -1), (292 - 10 * math.sin(p.spin), 1)] if math.cos(p.spin) > -0.2 else []
    sp = [(0.5 * math.cos(p.spin + k * 2.1), 0.5 * math.sin(p.spin + k * 2.1)) for k in range(3)]
    tp.surface_pins(dr, body, cx, cy, r, r, sp, seed=int(sd / 30) % 5)
    angs = [i * (360.0 / 15) + sd * (1.0 if p.d == "side" else 0.25) for i in range(15)]
    ln = 2.6 + 1.5 * p.bristle
    angs = [a for a in angs if math.sin(math.radians(a)) * (r + ln) + cy < base + 0.5]
    tp.bold_pins(dr, body, cx, cy, r, r, angs[0::2], ln + 0.4, p.rattle, seed=int(sd / 24) % 5)
    tp.pins(dr, body, cx, cy, r, r, angs[1::2], ln - 0.4, p.rattle, seed=int(sd / 24) % 5)
    for (deg, s) in cands:
        sx, sy = _surface(cx, cy, r, r, deg, 1.0)
        lean = ((deg - 270 + 180) % 360) - 180
        if sy - 4 < base - 1:
            tp.hatpin(dr, sx, sy, lean * 0.9, 4 if s < 0 else 3, 0.0, glint=s < 0)
    if p.d == "front" and p.eyes == "peek":
        tp.thimble_front(dr, cx, cy + r - 2)


# ------------------------------------------------------------------------------------------------- on its back
def on_back(dr: Draw, p: Pose) -> None:
    base = AY + p.bob
    cx = AX + p.rock
    rx, ry = 10.0, 5.4
    cy = base - 5.4
    body = {q for q in m_ell(cx, cy, rx, ry) if q[1] <= base}
    tp.pins(dr, body, cx, cy, rx, ry, [8, 26, 44, 136, 154, 172, 188, 352], 2.6 + 0.8 * p.bristle, p.rattle, seed=2)
    dr.cv.shade(body, VELVET, ks=2)
    form_light(dr.cv, body, cx, cy, rx, ry, thr=0.30, lx=-0.95, ly=0.30)
    hl_patch(dr.k, body, cx - rx * 0.55, cy + ry * 0.15, SHEEN_S)   # D9: the velvet's sheen on its upturned flank
    belly = m_ell(cx - 0.5, cy - 1.1, 7.8, 3.4) & body
    belly = {q for q in belly if q[1] <= cy + 0.5}
    dr.cv.shade(belly, FELT, ks=1)
    for (x, y) in _bottom_row(belly, round(cx - 7), round(cx + 7)):   # the belly's rim, quilted under
        if (x + round(cx)) % 3 == 0:
            dr.k(x, y + 1, "void")
    for (x, y) in sorted(q for q in belly if (q[0], q[1] - 1) not in belly):   # D9: the felt's pleated lip catches the moon
        if (x - round(cx)) % 3 == 1 and x < cx + 4:
            dr.k(x, y, "mauve")
    tp.glow_patch(dr, cx - 0.5, cy - 2.0, 4.6, 1.7, p.light)
    for s in (-1, 1):  # the split's torn ends: two stitches hanging
        ex = cx - 0.5 + s * (4.6 * (0.6 + 0.4 * p.light) + 1)
        dr.k(ex, cy - 2, "dusk")
        dr.k(ex + s, cy - 3, "plum")
    for i, lx in enumerate((-5, -3, 2, 4)):  # the four little legs up and splayed in pairs, paddling at nothing
        kk = math.sin(p.kick + i * 1.9)
        bx = round(cx + lx)
        ys = [y for (xx, y) in body if xx in (bx, bx + 1)]
        root = min(ys) if ys else round(cy - ry)
        out_ = -1 if lx < 0 else 1
        ln = 3 if abs(kk) > 0.5 else 2
        for j in range(1, ln + 1):
            x0 = bx + out_ * (j // 2) + (round(0.6 * kk) if p.kick != 0 and j == ln else 0)
            dr.k(x0, root - j, "dusk" if j < ln else "plum")
            dr.k(x0 + 1, root - j, "night" if j < ln else "dusk")
    # the stubs knocked crooked at the ends
    tp.hatpin(dr, cx - rx + 1.5, cy + 0.5, -104, 5, 0.0)
    if not any(f.startswith("pin_") for f in p.fx):
        tp.hatpin(dr, cx + rx - 2.0, cy + 1.5, 112, 4, 0.0, glint=False)
    if p.d == "side":
        hx, hy = cx + rx - 1.0, cy - 1.0
        patch = m_ell(hx, hy, 3.0, 2.4)
        dr.cv.shade(patch, FACE, ks=1)
        tp.thimble_side(dr, hx + 3.0, hy - 2.0)
        tp.eye(dr, hx - 0.5, hy - 0.5, p.eyes)
    elif p.d == "front":
        hx, hy = cx, cy + 3.0
        dr.cv.shade(m_ell(hx, hy, 3.6, 2.2), FACE, ks=1)
        tp.eye(dr, hx - 4.0, hy - 1.5, p.eyes)
        tp.eye(dr, hx + 2.0, hy - 1.5, p.eyes)
        tp.thimble_front(dr, hx, hy + 1.6)
    else:
        tp.thimble_front(dr, cx + 0.5, cy - ry + 0.2)


# ----------------------------------------------------------------------------------------------- sat up, reared up
def _rotate(dr: Draw, deg: float, pivot) -> None:
    """Turn the drawn body about `pivot` (before the rim and outline passes, so those stay clean and 1 px)."""
    a = math.radians(deg)
    ca, sa = math.cos(a), math.sin(a)
    px_, keep, pn = {}, set(), {}
    for y in range(FH):
        for x in range(FW):
            dx, dy = x + 0.5 - pivot[0], y + 0.5 - pivot[1]
            sx_, sy_ = pivot[0] + dx * ca - dy * sa, pivot[1] + dx * sa + dy * ca
            src = (math.floor(sx_), math.floor(sy_))
            c = dr.cv.px.get(src)
            if c is not None:
                px_[(x, y)] = c
                if src in dr.keep:
                    keep.add((x, y))
            if src in dr.pin.px:
                pn[(x, y)] = dr.pin.px[src]
    dr.cv.px, dr.keep, dr.pin.px = px_, keep, pn


def _turn(pt, deg, pivot):
    a = math.radians(deg)
    dx, dy = pt[0] - pivot[0], pt[1] - pivot[1]
    return (pivot[0] + dx * math.cos(a) + dy * math.sin(a), pivot[1] - dx * math.sin(a) + dy * math.cos(a))


def upright(dr: Draw, p: Pose, rear: bool) -> None:
    """Tipped back on its rump, dizzy (recover), or reared right up in a lamp's glare with its paws over its eyes
    (dazzle): the same pincushion turned so its felt base faces out, the seam gaping, the light showing (open)."""
    base = AY + p.bob
    if p.d == "side":
        deg = (52.0 if rear else 38.0) + 4.0 * p.rock
        pivot = (AX - 10.0, base)
        stand(dr, with_(p, mode="stand", curl=0.0, light=0.0, eyes="squeeze" if rear else p.eyes, splay=1.0))
        bel = (AX + 1.0, base - 2.5)
        _rotate(dr, deg, pivot)
        # sat on its rump over its own feet: the turned body is moved back over the anchor
        xs = [x for (x, _) in dr.cv.px]
        ys = [y for (_, y) in dr.cv.px]
        mx, my = round(AX - (min(xs) + max(xs)) / 2.0 + 1), round(base - max(ys))
        dr.cv.px = {(x + mx, y + my): c for (x, y), c in dr.cv.px.items()}
        dr.pin.px = {(x + mx, y + my): c for (x, y), c in dr.pin.px.items()}
        dr.keep = {(x + mx, y + my) for (x, y) in dr.keep}
        pivot = (pivot[0] + mx, pivot[1] + my)
        bel = (bel[0] + mx, bel[1] + my)
        g = _turn(bel, deg, pivot)
        tp.glow_patch(dr, g[0] + 1.0, g[1] - 0.5, 2.8, 3.8, p.light)
        if rear and p.paws > 0:  # the forepaws thrown up over the eyes
            f = _turn((AX + 7.0, base - 8.0), deg, pivot)
            top = f[1] + (1 - p.paws) * 3
            for (x0, y0) in m_line(g[0] + 2.5, g[1] - 1.5, f[0] + 0.5, top):
                dr.k(x0, y0, "night"); dr.k(x0 + 1, y0, "night")
            dr.k(f[0] + 0.5, top - 1, "mauve"); dr.k(f[0] + 1.5, top - 1, "plum")
        return
    sy = 1.1 if rear else 0.88
    q = with_(p, mode="stand", curl=0.0, light=0.0, splay=1.5, eyes="squeeze" if (rear and p.paws > 0) else p.eyes,
              sx=(0.94 if rear else 1.06) * p.sx, sy=sy * p.sy, bristle=p.bristle, sniff=2.0 if rear else -1.0)
    stand(dr, q)
    if p.d == "front":
        tp.glow_patch(dr, AX + 0.5, base - 3.0, 3.6, 1.4, p.light)
        if rear and p.paws > 0:
            fy = base - 9.5 + (1 - p.paws) * 4
            for s_ in (-1, 1):
                for (ox, oy) in ((0, 0), (1, 0), (0, 1), (1, 1)):
                    dr.k(AX + s_ * 2.5 - 0.5 + ox, fy + oy, "night")
                dr.k(AX + s_ * 2.5 + (0 if s_ < 0 else 0.5), fy, "mauve")
    elif rear:
        for s_ in (-1, 1):
            dr.k(AX + s_ * 9.5, base - 11 + (1 - p.paws) * 3, "night")
            dr.k(AX + s_ * 9.5, base - 12 + (1 - p.paws) * 3, "dusk")


# ---------------------------------------------------------------------------------------------------------- frame
def draw(p: Pose) -> Image.Image:
    dr = Draw()
    if p.mode == "ball":
        ball(dr, p)
    elif p.mode == "back":
        on_back(dr, p)
    elif p.mode in ("sit", "rear"):
        upright(dr, p, p.mode == "rear")
    else:
        stand(dr, p)
    if abs(p.tilt) > 0.5:
        _rotate(dr, p.tilt, (AX, AY + p.bob))
    effects(dr, p)
    cv, keep = dr.cv, dr.keep
    sx, sy = p.sx, p.sy
    if p.mode in ("sit", "rear") and p.d != "side":  # sat back: squat and wide; reared: drawn up tall
        sx, sy = sx * (0.94 if p.mode == "rear" else 1.06), sy * (1.1 if p.mode == "rear" else 0.88)
    pin = dr.pin
    if abs(sx - 1.0) > 0.01 or abs(sy - 1.0) > 0.01:
        cv, keep = _stretch(cv, keep, sx, sy)
        pin, _ = _stretch(pin, set(), sx, sy)
    out = outline(rim_soft(cv, keep, thin_edge=False))   # D9: the lit edge a muted step, no moon-blue band (irons_light)
    img = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    img.alpha_composite(pin.image())     # the pins go in under the velvet: the outline is where they pierce it
    img.alpha_composite(out.image())
    img.alpha_composite(dr.fx.image())
    return img


def effects(dr: Draw, p: Pose) -> None:
    base = AY + p.bob
    for f in p.fx:
        if f == "dust":
            tp.dust(dr, AX - 8, base, 3 if p.d == "side" else 2, back=-1)
            if p.d != "side":
                tp.dust(dr, AX + 8, base, 2, back=1)
        elif f == "skid":
            tp.dust(dr, AX - 9, base, 4, back=-1, seed=1)
            dr.fx.put(AX + 9, base - 1, "mauve")
        elif f == "stars":  # over the head, in clear air above the body
            top = min((y for (_, y) in dr.cv.px), default=AY - 16)
            hx = AX + (5 if p.d == "side" and p.mode == "sit" else (2 if p.d == "side" else 0))
            tp.stars(dr, hx, top - 4, p.kick or p.spin)
        elif f == "pin_fly":  # a hatpin knocked out, spinning away
            t = p.t
            x, y = AX + 9 + 5 * t, AY - 9 - 7 * math.sin(t * math.pi)
            a = t * 9.0
            for s_ in range(4):
                dr.fx.put(x + math.cos(a) * s_, y + math.sin(a) * s_, "deep")
            dr.fx.put(x + math.cos(a) * 4, y + math.sin(a) * 4, "mauve")
            dr.fx.put(x + math.cos(a) * 4 + 1, y + math.sin(a) * 4, "stone")


def _stretch(cv, keep: set, sx: float, sy: float):
    out = tp.Canvas(cv.w, cv.h)
    k2 = set()
    for y in range(cv.h):
        for x in range(cv.w):
            src = (math.floor(AX + (x + 0.5 - AX) / sx), math.floor(AY + (y + 0.5 - AY) / sy))
            c = cv.px.get(src)
            if c is not None:
                out.px[(x, y)] = c
                if src in keep:
                    k2.add((x, y))
    return out, k2
