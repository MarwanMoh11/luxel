"""Keyed fire for the Bell Isle beacon (V20B BEACONFIX, 2026-12-08).

Marwan on trailer v20b: "the fire roaring can be done with a more true animation". The D10 fire was a cone of random
noise re-rolled every frame (each frame its own seed), so it fizzed instead of moving. This draws fire the way an
animator keys it, every part a function of one loop phase p (0..1) so consecutive frames follow on and the loop closes:

- a body: a teardrop whose sway travels up it (a wave from the base to the tip) and whose height breathes;
- tongues: each one rises out of the body, stretches, pinches at its neck and lets its tip go as a wisp that rises,
  narrows and cools to a fleck while the stump drops back; the tongues are staggered so one is always letting go;
- embers: single pixels thrown off the top that rise, drift and cool (cream, gold, apricot, coral, wine), twinkling;
- heat bands, not noise: cream at the white-hot root, then gold, apricot, coral, and a wine rim at the edges and tips.

`fire()` returns {(x, y): colour key}; beacon_bell.py masks it (cage ribs, the cap) and pastes it into frames.
"""
from __future__ import annotations

import math

TAU = math.tau


def _frac(x: float) -> float:
    return x - math.floor(x)


def _ease_out(u: float) -> float:
    u = min(1.0, max(0.0, u))
    return 1.0 - (1.0 - u) ** 2


def heat_key(h: float) -> str | None:
    if h <= 0.0:
        return None
    if h > 0.71:
        return "cream"
    if h > 0.47:
        return "gold"
    if h > 0.30:
        return "apricot"
    if h > 0.15:
        return "coral"
    return "wine"


class Heat:
    """A heat field on the pixel grid; shapes stamp into it with max()."""

    def __init__(self) -> None:
        self.h: dict[tuple[int, int], float] = {}

    def add(self, x: int, y: int, v: float) -> None:
        if v > self.h.get((x, y), 0.0):
            self.h[(x, y)] = v

    def column(self, y_bot: float, y_top: float, centre, width, heat_bot: float, heat_top: float,
               round_bot: bool = False) -> None:
        """A vertical flame shape from y_bot up to y_top (y_top < y_bot). centre(t) and width(t), t 0 (base)..1 (tip)."""
        span = max(0.5, y_bot - y_top)
        for y in range(int(math.floor(y_top)), int(math.ceil(y_bot)) + 1):
            t = (y_bot - (y + 0.5)) / span
            if t < -0.05 or t > 1.0:
                continue
            t = max(0.0, t)
            w = width(t)
            if round_bot and t < 0.2:
                w *= math.sqrt(max(0.0, t / 0.2)) * 0.6 + 0.4
            if w < 0.35:
                continue
            c = centre(t)
            hv = heat_bot + (heat_top - heat_bot) * t
            for x in range(int(math.floor(c - w)) - 1, int(math.ceil(c + w)) + 1):
                d = abs(x + 0.5 - c) / w
                if d <= 1.0:
                    self.add(x, y, hv * (1.0 - d) ** 0.7)

    def blob(self, cx: float, cy: float, rx: float, ry: float, heat: float) -> None:
        """A detached wisp: a drop, pointed upward (its top half is narrower)."""
        if rx < 0.45 or ry < 0.45:
            return
        for y in range(int(math.floor(cy - ry * 1.3)) - 1, int(math.ceil(cy + ry)) + 1):
            for x in range(int(math.floor(cx - rx)) - 1, int(math.ceil(cx + rx)) + 1):
                dy = (y + 0.5 - cy)
                ry_eff = ry * (1.3 if dy < 0.0 else 1.0)
                sx = (x + 0.5 - cx) / (rx * (1.0 - max(0.0, -dy / (ry * 1.3)) * 0.55))
                d = math.sqrt(sx * sx + (dy / ry_eff) ** 2)
                if d <= 1.0:
                    self.add(x, y, heat * (1.0 - d) ** 0.6)


def fire(p: float, *, base_y: float, height: float, half_w: float, tongues: int = 3, embers: int = 3,
         cx: float = -0.5, sway: float = 1.0, ember_rise: float = 1.0, lean: float = 0.0, seed: int = 0,
         hot: float = 1.0, mouth: float = 0.0, lip: float = 0.0, lip_y: float = 0.0) -> dict[tuple[int, int], str]:
    """One frame of a looping fire at phase p. Every motion uses whole cycles of p, so p = 0 and p = 1 match."""
    hf = Heat()
    # the body: breathes in height, its sway travels up it
    hb = height * 0.56 * (1.0 + 0.08 * math.sin(TAU * 2 * p + seed) + 0.05 * math.sin(TAU * 3 * p + 1.0 + seed))
    wb = half_w * (1.0 + 0.05 * math.sin(TAU * 3 * p + 2.0))

    def wave(t: float, ph: float = 0.0) -> float:
        return cx + lean * t + sway * (0.35 + 1.4 * t) * t * math.sin(TAU * p + ph - t * 2.6)

    # R2 (Marwan: "this straight line cut off from the bottom"): the base never runs flat at full width. It narrows
    # to `mouth` (the bowl's mouth, the wick, the groove), billows out above it and tapers to the tip.
    m = 1.0 if mouth <= 0.0 else min(1.0, mouth / max(0.5, wb))

    def body_w(t: float) -> float:
        if t < 0.3:
            u = t / 0.3
            return wb * (m + (1.0 - m) * math.sin(u * math.pi * 0.5))
        return wb * ((1.0 - t) / 0.7) ** 0.95

    hf.column(base_y + 0.5, base_y + 0.5 - hb, lambda t: wave(t), body_w, 1.0 * hot, 0.26 * hot)
    # licks wrapping the bowl's lip at both ends: short, leaning out and up, each on its own beat
    if lip > 0.0:
        for side in (-1.0, 1.0):
            u = _frac(p * 2 + (0.0 if side < 0 else 0.47) + seed * 0.11)
            ln = _ease_out(u / 0.5) if u < 0.5 else 1.0 - (u - 0.5) / 0.5
            lh = 1.5 + ln * min(7.0, height * 0.22)
            x0 = cx + side * lip
            hf.column(lip_y + 0.5, lip_y + 0.5 - lh, lambda t, x0=x0, side=side: x0 + side * 1.4 * t * t,
                      lambda t: 1.6 * (1.0 - t) ** 0.8, 0.5 * hot, 0.12 * hot)
    # tongues: rise, stretch, pinch, let go of a wisp, drop back
    for i in range(tongues):
        side = 0.0 if tongues == 1 else (i / (tongues - 1)) * 2.0 - 1.0
        rx = side * wb * 0.58
        o = _frac(i * 0.618 + seed * 0.13)
        f = 2 if (tongues >= 5 and i % 2 == 1) else 1
        u = _frac(p * f + o)
        lmax = height * (0.62 + 0.38 * _frac(i * 0.37 + 0.2 + seed * 0.07)) * (1.0 - 0.35 * abs(side))
        root = hb * 0.30
        ln = _ease_out(u / 0.6) if u < 0.6 else 1.0 - (u - 0.6) / 0.4 * 0.85
        top = root + lmax * ln
        wr = wb * (0.46 - 0.12 * abs(side))
        ph = i * 1.9 + seed

        def cen(t: float, rx=rx, ph=ph, lo=root, hi=top) -> float:
            th = (lo + (hi - lo) * t) / max(1.0, height)      # height on the whole flame, for the shared wave
            return wave(min(1.0, th), ph * 0.2) + rx * (1.0 + 0.5 * th)

        if top > root + 1.0:
            # the neck pinches just before the tip lets go
            pinch = 1.0 - 0.45 * max(0.0, min(1.0, (u - 0.42) / 0.18)) if u < 0.6 else 0.7
            hf.column(base_y + 0.5 - root, base_y + 0.5 - top, cen,
                      lambda t, wr=wr, pinch=pinch: wr * (1.0 - t) ** 0.8 * (pinch if 0.45 < t < 0.8 else 1.0),
                      0.62 * hot, 0.16 * hot)
        if u >= 0.55:
            v = (u - 0.55) / 0.45
            full = root + lmax * 0.94
            wy = base_y - full - v * height * 0.42
            wx = cen(1.0, hi=full) + math.sin(TAU * v + ph) * 0.9
            hf.blob(wx, wy, wr * 0.7 * (1.0 - v) + 0.25, wr * 1.25 * (1.0 - v) + 0.3, (0.48 - 0.32 * v) * hot)
    out: dict[tuple[int, int], str] = {}
    for (x, y), v in hf.h.items():
        k = heat_key(v)
        if k is not None:
            out[(x, y)] = k
    # embers: thrown off the top, rising and drifting, cooling as they go; they twinkle
    for k in range(embers):
        g = 1 if k % 3 else 2
        o = _frac(k * 0.381 + seed * 0.21)
        v = _frac(p * g + o)
        y0 = base_y - height * 0.7
        y = y0 - v * (height * 0.9 + 8.0) * ember_rise
        x = cx + (_frac(k * 0.731 + 0.1) - 0.5) * half_w * 1.5 + math.sin(TAU * (v + o)) * (1.0 + v * 2.0)
        if _frac(v * 5.0 + k * 0.3) > 0.82:
            continue
        key = "cream" if v < 0.12 else ("gold" if v < 0.38 else ("apricot" if v < 0.64 else ("coral" if v < 0.86 else "wine")))
        pt = (int(math.floor(x + 0.5)), int(math.floor(y)))
        if pt not in out:
            out[pt] = key
    return out
