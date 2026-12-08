#!/usr/bin/env python3
"""Island 1 Major Boss: The Chandelier (Manor r11), the demo's last boss: 84x80, anchor [42, 62].

D4E (2026-12-04, docs/fullgame/compete/work/BRIEF_D4E.md, D4E_CHANDELIER.md): the Hoarder. Not a light fitting: the
thing that took the house's light, hanging by its iron crown with the dust sheet it was bagged in over its head like
a hood, a small mean face peering down out of it, its ribs a birdcage round the wax heart it stole, six arms far too
long each clutching a candle. The body parts are in chandelier_parts.py; damage per level, hurt poses and the impact
in chandelier_damage.py; previews and the showcase in chandelier_preview.py.

Colours follow the Curfew Keeper (and the Doorman): the rim and outline are warden_parts' (no night_theme / boss_night
pass any more). No baked shadow: it hangs, and the game draws its floor shadow (brain.gd's ground ellipse) where it
hangs and will land; only the fallen sheet keeps its pool of wax. Frame size, anchor, animation names and frame
counts, the crown ring at the hook point (y 17-18), the pivot (y 22.5) and the heart (17.5 px under the pivot) are
unchanged: the brain, chandelier_motion.gd (TILTS, CORE_BELOW_CROWN), the hurt shapes and the checks read them.
New: `tic` (it counts its candles), picked by chandelier_motion.gd in its idle.
D4H (BOSSMOTION): `pend` / `pend_p2`, the pendulum frames (PEND_ANG x 3 lags, picked by chandelier_pendulum.gd), and
the sheets are wrapped into a grid (SHEET_W): the loaders read each frame's rect. Preview: chandelier_pendulum_preview.py.
"""
from __future__ import annotations

import dataclasses
import math
import sys
from pathlib import Path
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))
from creature import (  # noqa: E402
    ART_BOSSES, BOSS_ANIMS, CACHE_DIR, CreatureSpec, FrameCtx, PixelBuf,
    export_creature, rotate_buf, squash_stretch,
)
from warden_parts import Canvas, outline, rim  # noqa: E402
import chandelier_parts as P  # noqa: E402
import chandelier_damage as DMG  # noqa: E402  (battle damage, hurt poses, the hit impact)

LEVEL = [0]  # the damage level being rendered (0 = whole; see chandelier_damage.py)
W, H = 84, 80
AX, AY = 42.0, 62.0

# Motion poses (2026-12-01 motion pass; mirrored in luxel/bosses/chandelier/chandelier_motion.gd TILTS: keep in step).
# Side view faces right; a positive tilt swings the bottom back (left).
MOTION: dict[str, dict] = {
    "recover": {"tilt": [-7.0, -12.0, -8.0, 1.0, 6.0, 4.0, 0.0, -2.0], "trail": [0.6, 0.9, 0.4, -0.5, -0.8, -0.3, 0.2, 0.3],
                "hover": [1.0, 1.5, 1.0, 0.0, -0.5, -0.5, 0.0, 0.5], "bob": [2.0, 2.5, 1.0, -1.0, -1.5, -0.5, 0.5, 0.5]},
    "swing": {"tilt": [10.0, 20.0, 25.0, 24.0, 16.0, 7.0], "trail": [-0.6, -1.0, -1.0, -1.0, -0.8, -0.4], "hot": True,
              "bob": [-1.0, -2.0, -3.0, -3.0, -2.0, -1.0], "sq": [(1.0, 1.0), (1.04, 0.97), (1.06, 0.95), (1.06, 0.95), (1.03, 0.98), (1.0, 1.0)],
              "streaks": True},
    "wax": {"tilt": [-6.0, -14.0, -18.0, -16.0, -11.0, -6.0], "roll": 0.5, "hot": True, "trail": [0.3, 0.6, 0.8, 0.8, 0.6, 0.3],
            "bob": [1.0, 2.0, 3.0, 3.0, 2.0, 1.0], "drops": True},
    "spin": {"tilt": [-16.0, 14.0, -14.0, 16.0, -12.0, 10.0], "roll": 1.0, "hot": True, "open": True,
             "trail": [1.0, -1.0, 1.0, -1.0, 1.0, -1.0], "ring": True},
    # D4J (docs/fullgame/compete/work/D4J_CHANDELIER.md, ART_CONTRACT A). strain: she hauls against a chain the Dusk
    # brake holds: leaning back on it, arms hauled up, teeth set, trembling, her flames streaming.
    "strain": {"tilt": [-15.0, -19.0, -16.0, -20.0], "roll": 0.6, "hot": True, "trail": [1.0, 1.4, 1.0, 1.4],
               "hover": [-3.0, -4.0, -3.0, -4.0], "bob": [-2.0, -3.0, -2.0, -3.0], "sway": [1.5, -1.5, 1.5, -1.5],
               "eyes": ["narrow", "wide", "narrow", "wide"], "mouth": [1.0] * 4, "raise": [1.0] * 4, "flare": [0.9] * 4,
               "sq": [(0.95, 1.05), (0.94, 1.06), (0.95, 1.05), (0.94, 1.06)]},
    # torn: her own move tears the braked chain: a violent jerk, twisted ~25 degrees, a candle flung off, mouth open,
    # dropping into the stagger (the heart opens as she falls).
    "torn": {"tilt": [26.0, 25.0, 20.0, 15.0, 17.0, 18.0], "roll": 0.6, "trail": [-1.0, -1.0, -0.6, 0.4, 0.2, 0.0],
             "drop": [2.0, 5.0, 8.0, 10.0, 11.0, 11.0], "bob": [-2.0, 0.0, 2.0, 4.0, 5.0, 5.0],
             "eyes": ["wide", "wide", "shut", "shut", "shut", "shut"], "mouth": [1.0] * 6,
             "raise": [1.0, 0.6, 0.2, 0.0, 0.0, 0.0], "droop": [0.0, 0.2, 0.6, 1.0, 1.0, 1.0],
             "core": [False, False, True, True, True, True], "hot": False, "fling": True,
             "sq": [(1.06, 0.95), (1.04, 0.97), (1.0, 1.0), (1.0, 1.0), (1.0, 1.0), (1.0, 1.0)]},
    # promenade (and the figure of eight): leaning ~18 degrees into her travel, the hoops and flames trailing.
    "promenade": {"tilt": [16.0, 18.0, 20.0, 18.0, 16.0, 18.0], "roll": 0.35, "hot": True,
                  "trail": [-0.8, -1.0, -1.0, -0.8, -1.0, -1.0], "bob": [0.0, -1.0, -1.5, -1.0, 0.0, -0.5],
                  "streaks": True, "eyes": ["narrow"] * 6, "raise": [0.5, 0.6, 0.7, 0.6, 0.5, 0.6],
                  "flare": [0.5, 0.6, 0.7, 0.6, 0.5, 0.6]},
    # pirouette (phase 3): one full turn a loop, the skirt flared wide, a ring of flame round her hem.
    "pirouette": {"tilt": [0.0] * 8, "roll": 1.0, "hot": True, "trail": [1.0, 1.0, -1.0, -1.0, 1.0, 1.0, -1.0, -1.0],
                  "ring": True, "turn": True, "eyes": ["narrow"] * 8, "raise": [0.9] * 8, "flare": [1.0] * 8,
                  "bob": [-1.0] * 8},
    # drink (the Last Dance's opening): she rears, arms up, and every flame stretches into her heart; her own candles
    # go out into it; the last frames the heart at its brightest.
    "drink": {"tilt": [-4.0, -8.0, -10.0, -10.0, -9.0, -9.0, -8.0, -6.0, -6.0, -6.0], "roll": 0.4,
              "hover": [-1.0, -3.0, -4.0, -4.0, -4.0, -4.0, -4.0, -3.0, -3.0, -3.0],
              "bob": [-1.0, -3.0, -4.0, -4.0, -4.0, -4.0, -4.0, -3.0, -3.0, -3.0],
              "eyes": ["narrow", "wide", "shut", "shut", "shut", "shut", "shut", "wide", "wide", "wide"],
              "mouth": [0.0, 0.5, 1.0, 1.0, 1.0, 1.0, 1.0, 0.6, 0.6, 0.6],
              "raise": [0.4, 0.9, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0], "flare": [0.2, 0.6, 1.0] + [1.0] * 7,
              "core": [False, False, True, True, True, True, True, True, True, True], "hot": True, "drink": True,
              "beat": [1.0, 1.0, 1.0, 1.05, 1.1, 1.15, 1.2, 1.25, 1.25, 1.25]},
}
DRINK_PULL = [0.0, 0.2, 0.45, 0.7, 0.9, 1.0, 1.0, 1.0, 1.0, 1.0]   # how hard her flames are pulled into the heart
DRINK_OUT = 7          # from this frame her candles are out and the heart blazes
PIROUETTE_TURN = ["front", "side", "side", "back", "back", "left", "left", "front"]

# The pendulum (D4H BOSSMOTION; the review: "the Chandelier only bobs"). She hangs by her tiara, so her whole body
# swings from it, the hoop-skirt cage lagging behind the bodice (it swings again about her waist) and the candle flames
# trailing. The game runs the pendulum (luxel/bosses/chandelier/chandelier_pendulum.gd, driven by how the chains' hook
# moves) and picks the frame by angle: `pend` (and `pend_p2`, her phase-2 glare) hold one frame per (angle, lag):
# frame = angle index * 3 + lag index. Angle: PEND_ANG degrees about the tiara (+ = the hem to screen left, as every
# tilt here); lag: -1 / 0 / +1 = the skirt PEND_LAG degrees further (+ = she is swinging to screen right, so the skirt
# and the flames trail left). Keep PEND_ANG, PEND_LAG in step with chandelier_pendulum.gd.
PEND_ANG = [-15.0, -12.0, -9.0, -6.0, -3.0, 0.0, 3.0, 6.0, 9.0, 12.0, 15.0]
PEND_LAG = 14.0   # agy round 1: 8 degrees (1-2 px at the hem) didn't read in motion
PEND_MS = [100.0] * (len(PEND_ANG) * 3)

# The idle tic (Marwan: "one tic in its idle; holds and snaps"): a curtsey to the empty ballroom. Chin up, lids
# down; she sinks, arms sweeping down and out, head bowed, and holds it; then snaps upright with her eyes wide on
# whoever came in, and holds the stare. Per frame: eyes, look, dip (0..1), chin (-1 up).
TIC_MS = [260.0, 300.0, 140.0, 380.0, 100.0, 320.0, 200.0]
TIC = [("rest", 0, 0.0, 0), ("narrow", 0, 0.0, -1), ("shut", 0, 0.6, 0), ("shut", 0, 1.0, 1), ("wide", 0, 0.0, 0),
       ("wide", 0, 0.0, 0), ("rest", 0, 0.0, 0)]


def _motion_fx(ctx: FrameCtx, m: dict, fx_front: PixelBuf, fx_back: PixelBuf, cx: float, cy: float, tilt: float) -> None:
    d = ctx.direction
    if m.get("streaks"):
        # two dull speed lines where it has been: behind it (side), above it (front: coming at you), below (back)
        for k, (oy, ln) in enumerate(((-10.0, 12.0), (2.0, 9.0))):
            if (ctx.fi + k) % 2 == 1:
                continue
            if d == "side":
                fx_back.line(cx - 22.0 - ln, cy + oy, cx - 22.0, cy + oy, "mauve", protect=True)
            else:
                xo = (k * 2 - 1) * 10.0
                y0 = cy - 30.0 if d == "front" else cy + 18.0
                y1 = y0 - ln * 0.6 if d == "front" else y0 + ln * 0.6
                fx_back.line(cx + xo, y0, cx + xo, y1, "mauve", protect=True)
    if m.get("drops"):
        # wax drops falling from the tipped arms (lower each frame): its stolen light, poured
        fall = 3.0 + ctx.fi * 3.0
        xs = (-24.0, 24.0) if d != "side" else (-20.0, 22.0)
        for k, xo in enumerate(xs):
            yy = cy - 6.0 + fall + (k % 2) * 3.0
            if yy < 78.0:
                fx_front.rect(cx + xo, yy, 1, 2, "apricot", protect=True)
    if m.get("fling"):
        # torn: one of her candles flung off as the chain gives, tumbling out to the side with its flame streaming
        k = ctx.fi
        sgn = 1.0 if d != "back" else -1.0
        fx0, fy0 = cx + sgn * (16.0 + k * 5.0), cy - 14.0 - 6.0 * k + 1.6 * k * k
        if fy0 < 78.0 and 0.0 < fx0 < 83.0:
            ang = k * 70.0
            for t in range(3):
                px_ = fx0 + math.cos(math.radians(ang)) * (t - 1)
                py_ = fy0 + math.sin(math.radians(ang)) * (t - 1)
                fx_front.set(px_, py_, "mauve" if t else "stone", protect=True)
            fx_front.set(fx0 - sgn * 2.0, fy0 + 1.0, "apricot", protect=True)
            fx_front.set(fx0 - sgn * 3.0, fy0 + 2.0, "coral", protect=True)
    if m.get("drink"):
        # every light in the room pulled into her heart: short streaks running in from the frame's edges
        pull = DRINK_PULL[ctx.fi]
        if 0.1 < pull and ctx.fi < DRINK_OUT + 1:
            hy = cy + 15.0
            for k, deg in enumerate((180.0, 210.0, 245.0, 295.0, 330.0, 0.0)):   # from the sides and above only
                a = math.radians(deg)
                r0 = 36.0 - 20.0 * pull + (k % 2) * 3.0
                for t in range(4):    # one contiguous tapered streak, bright at its head
                    r = r0 + t
                    fx_back.set(cx + math.cos(a) * r, hy - 14.0 + math.sin(a) * r * 0.6,
                                ("cream", "gold", "apricot", "coral")[t], protect=True)
    if m.get("ring") and m.get("turn"):
        # the pirouette: one clean 2 px ribbon of flame sweeping round her hem, bright at its head, no dither (agy)
        start = ctx.fi * 45.0
        n = 90
        for k in range(n):
            a = math.radians(start + k * 2.0)
            x, y = cx + math.cos(a) * 30.0, cy + 2.0 + math.sin(a) * 11.0
            buf = fx_front if math.sin(a) > -0.2 else fx_back     # the far side of the turn passes behind her
            col = "wine" if k < 27 else ("coral" if k < 58 else ("apricot" if k < 80 else "gold"))
            buf.set(x, y, col, protect=True)
            if k >= 18:
                buf.set(x, y + 1, col if k < 80 else "apricot", protect=True)
    elif m.get("ring"):
        # the whirl: a thin flame ring round its rim, brightest on the leading side
        fx_front.slash_arc(cx, cy + 2.0, 30, 12, 20 + ctx.fi * 55, 200 + ctx.fi * 55, 2.4, ("wine", "coral", "apricot"))


def _to_buf(cv: Canvas, keep: set) -> PixelBuf:
    b = PixelBuf(cv.w, cv.h)
    for (x, y), c in cv.px.items():
        b.set(x, y, c, protect=(x, y) in keep)
    return b


def _to_cv(b: PixelBuf) -> tuple[Canvas, set]:
    cv = Canvas(b.w, b.h)
    for y in range(b.h):
        row = b.grid[y]
        for x in range(b.w):
            if row[x] is not None:
                cv.px[(x, y)] = row[x]
    return cv, set(b.protect)


def _thin_rim(cv: Canvas, src: Canvas) -> None:
    """The Keeper's rim, quieter on thin iron (an arm, a rib, a tine): deep, not blue, so the lattice stays dark."""
    sp = src.px
    for (x, y), c in list(cv.px.items()):
        if c != "blue" or sp.get((x, y)) not in ("night", "dusk", "void"):
            continue
        horiz = sum(1 for k in range(-2, 3) if (x + k, y) in sp)
        vert = sum(1 for k in range(-2, 3) if (x, y + k) in sp)
        if min(horiz, vert) <= 1 and y < 52:   # 1 px iron only (an arm's tip, a tine); the feet keep their blue toe
            cv.px[(x, y)] = "deep"


# D9 (2026-12-07, docs/fullgame/compete/work/BRIEF_D9_ART.md, D9_DANCER.md): the baked moon-blue lit-side rim moves
# inward. Marwan: foes "too black ... their features should be made out, even in the dark"; D8 FOEREAD found the art
# itself scores 4/10 on features with the night off, "the blue edges first". Now the silhouette's lit edge is one warm
# step on her big masses (gown, bodice, hair) and nothing on thin iron (arms, scrolls, ribs, tines: the code's steady
# rim already outlines her); the read moves to muted plum/mauve clusters on her face, hair, gloves, sleeves, bow, swag
# and gown folds (chandelier_parts.py). RIM_MODE "d4e" renders the old Keeper rim for A/B.
RIM_MODE = ["d9"]
EDGE_BIG = {"void": "deep", "night": "deep"}   # a thin muted-cool (deep, never the old blue) edge where a dark mass
# meets the floor; lit shading keeps its own colour. Blind pairwise round 3 (D9_DANCER.md): this beat the old blue rim
# both art-only and in the lit ballroom, where a warm-only edge and no edge lost the art-only read to it


def _run_in(src: dict, x: int, y: int, dx: int, dy: int, n: int = 4) -> int:
    k = 0
    while k < n and (x + dx * k, y + dy * k) in src:
        k += 1
    return k


def _outside(src: dict, w: int, h: int) -> set:
    """The empty pixels reachable from the frame's border (or off it)."""
    seen: set = set()
    stack = [(x, y) for x in range(-1, w + 1) for y in (-1, h)] + [(x, y) for y in range(h) for x in (-1, w)]
    while stack:
        p = stack.pop()
        if p in seen or p in src:
            continue
        x, y = p
        if x < -1 or y < -1 or x > w or y > h:
            continue
        seen.add(p)
        stack.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))
    return seen


def _soft_rim(cv: Canvas, keep: set) -> Canvas:
    """D9: the lit edge (top, left) of a dark mass at least 3 px deep takes a thin deep edge (never the old moon blue)
    and no inner band; a lit-shaded edge keeps its colour; a thinner piece (an arm, a scroll, a rib, a tine) keeps its
    own shading (the limbs' is LIMB: a deep top), only a void top lifted to night."""
    out = Canvas(cv.w, cv.h)
    out.px = dict(cv.px)
    src = cv.px
    outside = _outside(src, cv.w, cv.h)   # an edge only against the room, never round a small hole inside her
    cand: dict = {}
    for (x, y), c in src.items():
        if (x, y) in keep:
            continue
        el, et = (x - 1, y) in outside, (x, y - 1) in outside
        if not (el or et):
            continue
        depth = min(_run_in(src, x, y, 1, 0) if el else 9, _run_in(src, x, y, 0, 1) if et else 9)
        if depth <= 2:
            if c == "void":
                out.px[(x, y)] = "night"
        elif c in EDGE_BIG:
            cand[(x, y)] = EDGE_BIG[c]
    for (x, y), c in cand.items():   # no lone edge pixels (blind: "speckled"): an edge runs at least two pixels
        if any((x + dx, y + dy) in cand for dx in (-1, 0, 1) for dy in (-1, 0, 1) if dx or dy):
            out.px[(x, y)] = c
    return out


def _pose(ctx: FrameCtx) -> dict:
    """Where the body hangs this frame and what its face, arms and light do."""
    d, u, ph = ctx.direction, ctx.u, ctx.phase
    level = LEVEL[0]
    q = {"hover": math.sin(ph) * 2.5, "sway_x": math.sin(ph) * 4.5, "tilt": math.sin(ph) * 6.5,
         "flame_lag": math.sin(ctx.lag_phase) * 2.4, "drop_y": 0.0, "sx": 1.0, "sy": 1.0, "crown_pivot": False,
         "trail": 0.0, "core": None, "hot": None, "rattle": 0.0, "eyes": "rest", "look": 0, "mouth": 0.0,
         "dip": 0.0, "chin": 0, "flare": 0.0, "kick": 0.0, "raise": 0.0, "droop": 0.0, "beat": 1.0}
    m = MOTION.get(ctx.anim)
    hurt = ctx.anim in ("hurt", "hurt_stagger")
    staggered = ctx.is_stagger or ctx.anim == "hurt_stagger"
    q["staggered"], q["hurt"], q["m"] = staggered, hurt, m
    if hurt:
        hp_ = DMG.HURT
        q.update(crown_pivot=True, tilt=hp_["tilt"][ctx.fi], hover=hp_["hover"][ctx.fi], trail=hp_["trail"][ctx.fi],
                 sway_x=hp_["sway"][ctx.fi], rattle=hp_["rattle"][ctx.fi], core=True)
        q["sx"], q["sy"] = hp_["sq"][ctx.fi]
        q["eyes"] = ("shut", "wide", "wide", "rest")[ctx.fi]
        q["mouth"] = (1.0, 0.8, 0.0, 0.0)[ctx.fi]
        if d != "side":
            q["tilt"] *= 0.9
            q["hover"] += hp_["bob"][ctx.fi]
        if staggered:
            q.update(crown_pivot=False, drop_y=11.0, tilt=q["tilt"] + 18.0, droop=1.0)
    elif m is not None:
        q.update(crown_pivot=True, tilt=m["tilt"][ctx.fi], hover=m.get("hover", [0.0] * 12)[ctx.fi],
                 trail=m.get("trail", [0.0] * 12)[ctx.fi], sway_x=0.0, core=m.get("open", False), hot=m.get("hot", False))
        q["sx"], q["sy"] = m.get("sq", [(1.0, 1.0)] * 12)[ctx.fi]
        if d != "side":
            q["tilt"] *= m.get("roll", 0.4)  # seen end-on the pendulum mostly bobs: a small roll, the rest as hover
            q["hover"] += m.get("bob", [0.0] * 12)[ctx.fi]
        if ctx.anim == "recover":
            q["eyes"], q["look"] = "rest", (0, -1, -1, 0, 1, 1, 0, 0)[ctx.fi]
        else:
            q["eyes"], q["mouth"], q["raise"] = "narrow", 0.8, 0.6
        for key, qk in (("eyes", "eyes"), ("mouth", "mouth"), ("raise", "raise"), ("flare", "flare"),
                        ("droop", "droop"), ("beat", "beat"), ("drop", "drop_y")):
            if key in m:
                q[qk] = m[key][ctx.fi]
        if "sway" in m:
            q["sway_x"] = m["sway"][ctx.fi]
        if "core" in m:
            q["core"] = m["core"][ctx.fi]
        if m.get("drink"):
            q["pull"] = DRINK_PULL[ctx.fi]
            q["drunk"] = ctx.fi >= DRINK_OUT
    elif ctx.anim in ("pend", "pend_p2"):
        ai, li = divmod(ctx.fi, 3)
        q.update(crown_pivot=True, tilt=PEND_ANG[ai], hover=0.0, sway_x=0.0, flame_lag=0.0, trail=-(li - 1) * 1.0,
                 lag=float(li - 1))
        if ctx.anim == "pend_p2":   # phase 2's glare (as `phase2`): narrowed eyes, arms higher, the heart beating
            q.update(eyes="narrow", beat=1.05)
            q["raise"] = 0.35
    elif ctx.anim == "tic":
        eyes, look, dip, chin = TIC[ctx.fi]
        q.update(hover=0.0, sway_x=0.0, tilt=0.0, flame_lag=0.0, look=look, eyes=eyes, dip=dip, chin=chin,
                 flare=dip * 1.5, crown_pivot=True)
        if d == "side":
            q["tilt"] = dip * 7.0       # she bows toward the room
        if ctx.fi in (4, 5):
            q["raise"] = 0.4 if ctx.fi == 4 else 0.2   # snapped upright, candles up, staring
    elif ctx.is_tell:
        # she hoists and rears back, chin up, eyes wide, her skirt's hoops flare out, both arms fling their candles high
        # and every flame flares tall: the light she will swing and pour is the part that hurts
        q.update(hover=-4.5 * u, tilt=-11.0 * u, sway_x=-3.0 * u, sx=0.94, sy=1.07, flare=1.0 if u > 0.3 else 0.0,
                 eyes="wide" if u > 0.25 else "narrow", mouth=1.0 if u > 0.5 else 0.0, raise_=0.0, chin=-1)
        q["raise"] = min(1.0, u * 1.4)
        q["hot"] = u > 0.3
    elif ctx.is_commit:
        sm = math.sin(min(1.0, u * 1.5) * math.pi)
        q.update(drop_y=11.0 * sm, tilt=15.0 * sm, sway_x=6.0 * sm, sx=1.12, sy=0.90, eyes="narrow", mouth=1.0, raise_=0.0,
                 flare=1.0, kick=1.0)
        q["raise"] = 1.0
    elif ctx.is_recover:
        q.update(drop_y=12.0, tilt=4.0, sway_x=0.0)
    elif ctx.is_stagger:
        q.update(drop_y=11.0 if d == "side" else 8.0, tilt=18.0 + math.sin(ph * 2.0) * 6.0, sway_x=math.sin(ph * 2.0) * 2.0,
                 eyes="shut", mouth=1.0, droop=1.0, kick=(1.0, -1.0, 1.0, 0.0, -1.0, 0.0)[ctx.fi])
    elif ctx.is_phase2:
        # the chains are going: she glares down her nose, arms held higher, her heart beating harder
        q.update(eyes="narrow", look=(0, 0, 1, 1, 0, -1)[ctx.fi], raise_=0.0, beat=(1.0, 1.1, 1.0, 1.0, 1.1, 1.0)[ctx.fi])
        q["raise"] = 0.35
    else:
        q["look"] = (0, 0, 0, -1, 0, 0)[ctx.fi] if d != "back" else 0
    q.pop("raise_", None)
    if q["chin"] < 0 and q["eyes"] == "rest":
        q["eyes"] = "narrow"
    if level >= 5 and q["eyes"] in ("rest", "narrow"):
        q["eyes"] = "dim"
    return q


def draw_chandelier(ctx: FrameCtx) -> Image.Image:
    P.D9[0] = RIM_MODE[0] != "d4e"
    if ctx.anim == "pirouette":
        # one full turn a loop: draw each frame from the side she shows, the turn starting from this direction
        start = {"front": 0, "side": 1, "back": 3}[ctx.direction]
        face = PIROUETTE_TURN[(start + ctx.fi) % len(PIROUETTE_TURN)]
        sub = dataclasses.replace(ctx, direction="side" if face == "left" else face)
        im = _draw(sub)
        if face == "left":   # the far side: the side view mirrored on the anchor
            from PIL import ImageOps
            mir = ImageOps.mirror(im)
            im = Image.new("RGBA", mir.size, (0, 0, 0, 0))
            im.alpha_composite(mir.crop((0, 0, W - 1, H)), (1, 0))
        return im
    P.HEART_BLAZE[0] = ctx.anim == "drink" and ctx.fi >= DRINK_OUT
    try:
        return _draw(ctx)
    finally:
        P.HEART_BLAZE[0] = False


def _draw(ctx: FrameCtx) -> Image.Image:
    d = ctx.direction
    level = LEVEL[0]
    q = _pose(ctx)
    m, hurt, staggered = q["m"], q["hurt"], q["staggered"]
    tilt = q["tilt"]
    crown_pivot = q["crown_pivot"]
    if level >= 5 and m is None and not ctx.is_tell and not ctx.is_commit:
        tilt += 9.0 if d == "side" else 5.0  # fallen: it lies canted on its broken side
    elif 1 <= level <= 4 and m is None and not staggered:
        # it hangs askew as the chains part, swinging about its crown (where the chains meet)
        tilt += DMG.LIST[level] * (1.0 if d == "side" else 0.6)
        if ctx.anim in ("routine", "phase2", "hurt", "tic"):
            crown_pivot = True
    if level >= 5:
        q["drop_y"] = min(q["drop_y"], 5.0)  # fallen already: a stagger only jolts it, the hem stays in the frame
    cx = AX + q["sway_x"] * (0.65 if d == "side" else 0.5)
    cy = AY - 18.5 + q["hover"] + q["drop_y"]

    rig = Canvas(W, H)
    flames = Canvas(W, H)
    keep: set = set()
    lag = q.get("lag", 0.0)
    low = Canvas(W, H) if lag else rig        # the pendulum's lag: the skirt, feet and hoop sconces swing again
    lowf = Canvas(W, H) if lag else flames    # about her waist, behind the bodice
    keep_low: set = set()

    def cv_for(kind: str) -> Canvas:
        return low if kind == "sconce" else rig
    core_open = ctx.is_stagger or level >= 5
    if q["core"] is not None:
        core_open = q["core"]
    lit = not staggered and not (hurt and ctx.fi == 0)  # the blow crushes the flames for a beat
    hot = ctx.is_tell or ctx.is_commit or (hurt and ctx.fi == 2)
    if q["hot"] is not None:
        hot = q["hot"]
    flame_lag = q["trail"] * 2.0 if q["trail"] != 0.0 else q["flame_lag"] * 0.6
    spread = 1.0 if core_open else max(0.0, q["rattle"] * 0.25)
    mir = -1.0 if d == "back" else 1.0

    # the arms and sconces: (index, root, elbow, hand, kind), moved by the pose (raised in a tell, drooping when she
    # drops, her arms sweeping down and out in the curtsey)
    specs = P.ARMS_SIDE if d == "side" else P.ARMS_FRONT
    dip = q["dip"]
    body_dy = dip * 4.0
    arms = []
    for i, (sh, el, hd, kind) in enumerate(specs):
        s = 1.0 if hd[0] > 0 else -1.0
        r, dr = q["raise"], q["droop"]
        if kind == "arm":
            r = r * 1.5
            sh2 = (sh[0], sh[1] + body_dy)
            el2 = (el[0] + s * (r * 1.0 + dip * 3.0), el[1] - r * 1.0 + dr * 3.0 + body_dy + dip * 4.0)
            hd2 = (hd[0] + s * (r * 2.0 + dip * 6.0), hd[1] - r * 3.0 + dr * 5.0 + body_dy + dip * 12.0)
        else:
            fl = q["flare"] * (1.0 if i in (0, 1) else 1.6)
            sh2 = (sh[0] + s * fl, sh[1] + body_dy)
            el2 = (el[0] + s * fl, el[1] + dr * 2.0 + body_dy)
            hd2 = (hd[0] + s * (fl + r), hd[1] - r * 2.0 + dr * 3.0 + body_dy)
        arms.append((i, (cx + sh2[0], cy + sh2[1]), (cx + el2[0], cy + el2[1]), (cx + hd2[0], cy + hd2[1]), kind))
    behind = {0, 3} if d == "side" else ({2, 3} if d == "back" else set())
    dmg = [DMG.arm_damage(d, a[0], level) for a in arms]
    for (i, sh, el, hd, kind) in arms:
        if i in behind:
            P.arm(cv_for(kind), sh, el, hd, stub=bool(dmg[i] and dmg[i]["off"]), kind=kind)

    # the body: her skirt (the cage, the heart inside), the bodice, the head and tiara, the feet
    chin = q["chin"] + (1 if dip >= 0.9 else 0)
    if d == "side":
        keep_low |= P.skirt_side(low, cx, cy, spread, core_open, q["beat"], split=level >= 3, dy=body_dy, flare=q["flare"])
    else:
        keep_low |= P.skirt_front(low, cx, cy, spread, core_open, q["beat"], split=level >= 3, back=d == "back",
                                  dy=body_dy, flare=q["flare"])
    P.feet(low, cx, cy, d, dy=body_dy, kick=q["kick"], gone=level >= 5)
    P.bodice(rig, cx, cy, d, dy=body_dy)
    if d == "back":
        P.bow_back(rig, cx, cy, dy=body_dy)
    for (i, sh, el, hd, kind) in arms:
        if i not in behind:
            P.arm(cv_for(kind), sh, el, hd, stub=bool(dmg[i] and dmg[i]["off"]), kind=kind)
    head_dy = body_dy * 0.75 + (dip * 1.5) - (1.0 if chin < 0 else 0.0)
    loose = 2 if level >= 4 else (1 if level >= 2 else 0)
    hx = cx + (1.0 if level >= 4 and d == "front" else 0.0)   # damage 4: her head lolls under the askew tiara
    if d == "front":
        fm = P.head_front(rig, hx, cy, q["eyes"], q["look"], q["mouth"], dy=head_dy + (1.0 if chin > 0 else 0.0), loose=loose)
    elif d == "side":
        fm = P.head_side(rig, cx, cy, q["eyes"], q["look"], q["mouth"], dy=head_dy + (1.0 if chin > 0 else 0.0), loose=loose)
    else:
        fm = P.head_front(rig, cx, cy, back=True, dy=head_dy, loose=loose)
    keep |= {p for p in fm if rig.get(*p) in ("ice", "cream", "deep")}
    P.crown(rig, cx, cy, d, dent=level >= 4, dy=max(0.0, round(head_dy)))
    DMG.draw_crown_damage(rig, cx, cy, level, staggered)

    # the hands, cups and their candles last (in front of everything at the tips)
    tips: list = []
    for (i, sh, el, hd, kind) in arms:
        dm = dmg[i]
        if dm and dm["off"]:
            continue
        tip = P.hand_candle(cv_for(kind), hd[0], hd[1], 4 if kind == "sconce" else 3,
                            lit and not (dm and dm["snuff"]) and not q.get("drunk"), wax_drip=(i % 2 == 0), kind=kind)
        if tip is not None:
            lean = flame_lag
            if q.get("pull"):   # drink: each flame bends toward her heart, stretching as it is pulled in
                lean = max(-4.0, min(4.0, (cx - tip[0]) * 0.25 * q["pull"]))
            P.flame(lowf if kind == "sconce" else flames, tip[0], tip[1], hot, lean)
            tips.append((kind, tip))
    for kind, tip in tips:   # D9: each lit candle warms the iron round it (her hands, the scrolls, the hoops near)
        P.glow(cv_for(kind), [(tip[0] + 0.5, tip[1] + 2.0)], 4.6 if hot else 3.6)

    if lag:   # the cage lags: the skirt layer turns again about the waist, then the bodice and head go over it
        wy = cy - 8.0 + body_dy
        lb = rotate_buf(_to_buf(low, keep_low), cx, wy, lag * PEND_LAG)
        lcv, lkeep = _to_cv(lb)
        lcv.px.update(rig.px)
        rig, keep = lcv, lkeep | keep
        lf, _ = _to_cv(rotate_buf(_to_buf(lowf, set(lowf.px)), cx, wy, lag * PEND_LAG))
        lf.px.update(flames.px)
        flames = lf
    else:
        keep |= keep_low

    piv_y = cy - 21.0 if crown_pivot else cy - 4.0
    body = rotate_buf(_to_buf(rig, keep), cx, piv_y, tilt)
    fxb = rotate_buf(_to_buf(flames, set(flames.px)), cx, piv_y, tilt)
    if abs(q["sx"] - 1.0) > 0.01 or abs(q["sy"] - 1.0) > 0.01:
        body = squash_stretch(body, q["sx"], q["sy"], AX, AY)
        fxb = squash_stretch(fxb, q["sx"], q["sy"], AX, AY)
    work, keep2 = _to_cv(body)
    if RIM_MODE[0] == "d4e":
        lit_cv = rim(work, keep2)
        _thin_rim(lit_cv, work)
    else:
        lit_cv = _soft_rim(work, keep2)
    final_cv = outline(lit_cv)

    fx_front = PixelBuf(W, H)
    fx_back = PixelBuf(W, H)
    if m is not None:
        _motion_fx(ctx, m, fx_front, fx_back, cx, cy, tilt)
    if hurt:
        DMG.hurt_fx(ctx.fi, d, fx_front, fx_back, cx, cy, lit, level)
    if ctx.is_commit and ctx.fi in (1, 2, 3):
        fx_front.slash_arc(cx, cy + 4.0, 28, 13, 5, 175, 2.4, ("wine", "coral", "apricot"))

    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    if level >= 5:
        pool = Canvas(W, H)
        DMG.draw_fallen_pool(pool, AX, AY + 1.0)
        out.alpha_composite(pool.image())
    out.alpha_composite(fx_back.to_image())
    out.alpha_composite(final_cv.image())
    out.alpha_composite(fxb.to_image())
    out.alpha_composite(fx_front.to_image())
    return out


SPEC = CreatureSpec(
    id="chandelier", name="The Chandelier", out_dir=ART_BOSSES,
    frame=(84, 80), anchor=(42, 62),
    body_radius=12.5, hit_radius=16.5, body_centre=(42, 38),
    anims=[a if a[0] != "recover" else ("recover", True, [170.0] * 8) for a in BOSS_ANIMS] + [
        ("swing", False, [40.0] * 6), ("wax", False, [35.0] * 6), ("spin", False, [75.0] * 6),
        ("hurt", False, list(DMG.HURT_MS)), ("hurt_stagger", False, list(DMG.HURT_MS)),
        ("tic", False, list(TIC_MS)), ("pend", True, list(PEND_MS)), ("pend_p2", True, list(PEND_MS)),
        ("strain", True, [120.0] * 4), ("torn", False, [100.0] * 6), ("promenade", True, [120.0] * 6),
        ("pirouette", True, [80.0] * 8), ("drink", False, [160.0] * 10)],
    cool_rim=False, biome_bg="wine",
    draw_frame=draw_chandelier,
)


SHEET_W = 84 * 16   # D4H: frames wrapped into a grid (the pendulum frames made the one-row-per-anim sheet too wide)


def export_all() -> None:
    """The whole sheet (level 0, with the hurt poses and the tic), one sheet per damage level, and the impact."""
    LEVEL[0] = 0
    export_creature(SPEC, preview_dir=CACHE_DIR / "creatures_preview", max_sheet_w=SHEET_W)
    for lv in range(1, DMG.LEVELS + 1):
        LEVEL[0] = lv
        sp = dataclasses.replace(SPEC, id=f"chandelier_d{lv}", name=f"The Chandelier (damage {lv})")
        if lv >= DMG.LEVELS:   # fallen: she no longer hangs, so no pendulum frames
            sp = dataclasses.replace(sp, anims=[a for a in SPEC.anims if not a[0].startswith("pend")])
        export_creature(sp, preview_dir=None, max_sheet_w=SHEET_W)
    LEVEL[0] = 0
    DMG.export_impact()


if __name__ == "__main__":
    export_all()
