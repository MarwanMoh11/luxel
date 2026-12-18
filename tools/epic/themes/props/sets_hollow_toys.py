"""Handcrafted Last Light pixel-art sprites for the Hollow's interactive props & gates (FINALE3 ROOMS).

Packed into luxel/art/props/hollow.png/.json by sets_hollow.py. Every sprite uses the 20-colour Last Light palette
strictly (alpha 0 or 255), sits on the 1x game pixel grid, and is drawn via LxSpriteSheet.draw_prop() so LxInteractCue
traces its exact silhouette instead of a fallback ellipse.
"""
from __future__ import annotations

import math
from PIL import Image
from .draw_kit import PCanvas, anim_prop, static_prop


def _ellipse_ring(c: PCanvas, cx: float, cy: float, rx: float, ry: float, col: str,
                  thick: float = 1.2) -> None:
    for y in range(max(0, int(cy - ry - 2)), min(c.h, int(cy + ry + 3))):
        for x in range(max(0, int(cx - rx - 2)), min(c.w, int(cx + rx + 3))):
            d = math.sqrt(((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2)
            if 1.0 - thick / max(rx, ry) <= d <= 1.05:
                c.set(x, y, col)


# ---- 1. Hanging light jars & spilled light pool ---------------------------------------------------------------

def light_jar(f: int, big: bool = False) -> Image.Image:
    w, h = (19, 22) if big else (15, 18)
    c = PCanvas(w, h)
    cx = w // 2
    # Iron hanging loop at top
    c.box(cx - 2, 0, 5, 3, "night")
    c.set(cx - 1, 0, "mauve")
    c.set(cx, 0, "stone")
    c.set(cx, 1, None)
    # Waxed cork & brass collar
    cw = 7 if big else 5
    c.rect(cx - cw // 2, 2, cw, 3, "plum")
    c.hline(cx - cw // 2, cx + cw // 2 - 1, 2, "wine")
    c.set(cx - cw // 2 + 1, 2, "rose")
    c.hline(cx - cw // 2 - 1, cx + cw // 2, 5, "night")
    c.hline(cx - cw // 2, cx + cw // 2 - 1, 5, "mauve")
    # Rounded glass vessel
    gx0, gx1 = (2, w - 3) if big else (2, w - 3)
    gy0, gy1 = 6, h - 2
    # Outer night silhouette (rounded shoulders & bottom)
    c.rect(gx0 - 1, gy0 + 2, (gx1 - gx0) + 3, (gy1 - gy0) - 3, "night")
    c.rect(gx0, gy0, (gx1 - gx0) + 1, (gy1 - gy0) + 1, "night")
    c.hline(gx0 + 1, gx1 - 1, gy1 + 1, "night")
    # Glass interior (deep blue-indigo)
    c.rect(gx0, gy0 + 1, (gx1 - gx0) + 1, (gy1 - gy0) - 1, "deep")
    c.rect(gx0 + 1, gy0 + 2, (gx1 - gx0) - 1, (gy1 - gy0) - 3, "night")
    # Curved glass rim shading
    c.hline(gx0 + 1, gx1 - 1, gy0 + 1, "blue")
    c.hline(gx0 + 1, gx1 - 1, gy1 - 1, "dusk")
    c.vline(gx0, gy0 + 2, gy1 - 2, "blue")
    c.vline(gx1, gy0 + 2, gy1 - 2, "dusk")
    # Stolen flame pulsing inside
    pulse = [0, 1, 2, 1][f % 4]
    fy = (gy0 + gy1) // 2 + 1
    fr = (3 if big else 2) + (1 if pulse == 2 else 0)
    c.ellipse(cx, fy, fr + 1, fr, "coral")
    c.ellipse(cx, fy, fr, max(1, fr - 1), "apricot")
    c.ellipse(cx, fy - (1 if pulse >= 1 else 0), max(1, fr - 1), max(1, fr - 1), "gold")
    if pulse >= 1:
        c.set(cx, fy - 1, "cream")
        if big and pulse == 2:
            c.set(cx - 1, fy - 1, "cream")
            c.set(cx, fy - 2, "gold")
    # Tiny rising spark inside jar
    sy = fy - fr - (f % 2)
    if sy > gy0 + 1:
        c.set(cx + (1 if f % 2 else -1), sy, "gold")
    # Crisp curved glass specular glints
    c.vline(gx0 + 1, gy0 + 2, gy0 + (5 if big else 4), "sky")
    c.set(gx0 + 1, gy0 + 2, "ice")
    c.set(gx0 + 2, gy0 + 2, "ice")
    c.vline(gx1 - 1, gy1 - 4, gy1 - 2, "sky")
    return c.im


def light_spill(f: int) -> Image.Image:
    """Organic shattered-glass pool of freed light on the floor (replaces flat orange pill)."""
    c = PCanvas(26, 14)
    cx, cy = 13, 7
    beat = [0, 1, 2, 1][f % 4]
    # Dark wet scorch/shadow ring grounding the spill
    c.ellipse(cx, cy + 1, 11, 5, "night")
    # Irregular ember pool lobes
    c.ellipse(cx, cy, 8 + (1 if beat == 2 else 0), 3, "coral")
    c.ellipse(cx - 4, cy + 1, 4, 2, "coral")
    c.ellipse(cx + 5, cy, 4, 2, "coral")
    c.ellipse(cx, cy, 6, 2, "apricot")
    c.ellipse(cx - 2, cy, 3, 2, "gold")
    c.ellipse(cx + 2, cy, 3, 1, "gold")
    if beat >= 1:
        c.hline(cx - 2, cx + 1, cy, "cream")
    else:
        c.set(cx, cy, "cream")
    # Scattered broken curved glass shards around the rim
    shards = [
        (3, 8, "sky", "ice"), (6, 4, "blue", "sky"), (19, 3, "sky", "ice"),
        (21, 9, "blue", "sky"), (10, 11, "sky", "ice"), (16, 11, "blue", "sky"),
    ]
    for sx, sy, c1, c2 in shards:
        c.set(sx, sy + 1, "void")
        c.set(sx, sy, c1)
        c.set(sx + 1, sy, c1)
        c.set(sx, sy - 1 if sy > 0 else sy, c2)
    # Tiny dancing sparkle pixel
    sp = [(9, 5), (16, 5), (12, 4), (15, 8)][f % 4]
    c.set(sp[0], sp[1], "cream")
    return c.im


# ---- 2. Room 1 Tar-Root Barrier (4 damage stages + open torn stubs) -------------------------------------------

def _draw_vine(c: PCanvas, x0: float, y0: float, x1: float, y1: float, bend: float,
               thick: int, hi: str = "plum", mid: str = "dusk", lo: str = "night") -> None:
    steps = max(12, int(math.hypot(x1 - x0, y1 - y0) * 1.6))
    for i in range(steps + 1):
        u = i / steps
        px = x0 + (x1 - x0) * u + math.sin(u * math.pi) * bend
        py = y0 + (y1 - y0) * u + math.sin(u * math.pi * 2.0) * 1.4
        ix, iy = round(px), round(py)
        for dy in range(-1, thick):
            for dx in range(-1, thick):
                c.set(ix + dx, iy + dy, "void")
        for dy in range(thick - 1):
            for dx in range(thick - 1):
                c.set(ix + dx, iy + dy, lo if dy > 0 else mid)
        c.set(ix, iy, hi if (i % 4 < 2) else mid)


def roots_barrier(stage: int) -> Image.Image:
    """stage 0=intact, 1=hit 1, 2=hit 2, 3=last strands — jagged organic twisted roots (no pillar silhouette)."""
    c = PCanvas(26, 54)
    # Irregular jagged root-claws anchored into north & south cave rock (no smooth symmetrical caps)
    for ay, dy in [(1, 1), (52, -1)]:
        for rx, ln in [(6, 5), (10, 7), (15, 6), (19, 4)]:
            c.vline(rx, ay, ay + dy * ln, "void")
            c.vline(rx, ay, ay + dy * max(1, ln - 1), "night")
            c.set(rx, ay + dy, "plum")
    vines = [
        (7, 2, 12, 51, -5.0, 2, "plum"),
        (18, 2, 13, 51, 5.0, 2, "mauve"),
        (13, 1, 11, 52, 3.0, 2, "plum"),
        (5, 9, 20, 42, -3.5, 2, "dusk"),
        (20, 11, 6, 44, 3.5, 2, "plum"),
        (8, 17, 18, 23, -2.0, 2, "mauve"),
        (18, 31, 8, 37, 2.0, 2, "plum"),
    ]
    keep = [7, 5, 3, 2][min(stage, 3)]
    for i in range(keep):
        x0, y0, x1, y1, bend, th, hi = vines[i]
        _draw_vine(c, x0, y0, x1, y1, bend, th, hi=hi)
    # Jagged thorn spurs sticking out sideways so silhouette reads unmistakably as wild briar roots
    for tx, ty, side in [(5, 15, -1), (20, 20, 1), (6, 29, -1), (19, 36, 1), (7, 43, -1)][:max(2, 5 - stage)]:
        c.hline(tx, tx + side * 3, ty, "void")
        c.hline(tx, tx + side * 2, ty, "plum")
        c.set(tx + side * 2, ty - 1, "mauve")
    # Glowing wine/rose sap knots (signal breakable organic barrier)
    for tx, ty in [(10, 14), (16, 24), (11, 34), (15, 42)][:max(1, 4 - stage)]:
        c.rect(tx - 1, ty - 1, 3, 3, "void")
        c.set(tx, ty, "wine")
        c.set(tx - 1, ty, "rose" if stage >= 2 else "plum")
    # Frayed snapped ends on damaged stages
    if stage >= 1:
        for sx, sy in [(6, 16), (19, 26), (7, 38)][:stage]:
            c.hline(sx - 2, sx + 1, sy, "night")
            c.set(sx, sy, "rose")
    return c.im


def roots_open() -> Image.Image:
    """Torn root stubs left clinging to the north & south cave walls once snapped open."""
    c = PCanvas(26, 54)
    for ay, dy in [(2, 1), (51, -1)]:
        c.ellipse(13, ay, 9, 2, "void")
        for rx, ln in [(7, 6), (12, 8), (17, 5), (10, 4)]:
            for k in range(ln):
                x = rx + round(math.sin(k * 0.7) * 1.2)
                y = ay + dy * k
                c.rect(x - 1, y, 3, 1, "void")
                c.set(x, y, "plum" if k == ln - 1 else "night")
    return c.im


# ---- 3. Room 2 Gullet Maw-Arch (fixes Screenshot 1: proper pixel-art archway + retracting jaws) ---------------

def gullet_arch(f: int, lit: bool = False) -> Image.Image:
    """Sculpted stone-and-tar cave archway spanning the 48px north passage (floor interior 100% transparent!)."""
    c = PCanvas(64, 48)
    # Left & right carved pillars (x = 0..11 and x = 52..63; interior x = 12..51 stays CLEAR for floor/jaws)
    for side in (0, 1):
        px = 1 if side == 0 else 53
        # Pillar base grounded in floor
        c.rect(px - 1, 38, 12, 7, "void")
        c.bevel(px, 37, 10, 6, "dusk", "mauve", "night")
        # Pillar shaft with carved bell-metal ribs
        c.rect(px, 10, 10, 28, "void")
        c.bevel(px + 1, 10, 8, 28, "night", "plum", "void")
        for ry in (15, 22, 29):
            c.hline(px + 1, px + 8, ry, "mauve" if not lit else "apricot")
            c.hline(px + 2, px + 7, ry - 1, "stone" if not lit else "gold")
            c.hline(px + 1, px + 8, ry + 1, "void")
        # Inner pillar edge lip (jaws tuck into this slot)
        inner_x = px + 9 if side == 0 else px
        c.vline(inner_x, 12, 39, "void")
        c.vline(inner_x + (-1 if side == 0 else 1), 13, 38, "dusk" if not lit else "coral")
    # Sculpted arched lintel crowning the passage (y = 0..13)
    for x in range(1, 63):
        arch = round(5.5 * (1.0 - ((x - 31.5) / 31.0) ** 2))
        top_y = max(0, 6 - arch)
        bot_y = 14 - arch // 2
        c.vline(x, top_y, bot_y + 1, "void")
        c.vline(x, top_y + 1, bot_y, "night")
        if top_y + 2 <= bot_y:
            c.set(x, top_y + 1, "dusk")
            c.set(x, top_y + 2, "plum")
        # Keystone & carved bone-white bell-metal arch ribs
        if x in (14, 22, 31, 32, 41, 49):
            c.vline(x, top_y + 1, bot_y, "mauve" if not lit else "apricot")
            c.set(x, top_y + 1, "stone" if not lit else "gold")
    # Center keystone crest (empty light-cradle when unlit, glowing flame-eye when lit!)
    c.ellipse(32, 6, 5, 4, "void")
    c.ellipse(32, 6, 4, 3, "dusk" if not lit else "coral")
    if lit:
        beat = [0, 1, 2, 1][f % 4]
        c.ellipse(32, 6, 3, 2, "apricot")
        c.rect(31, 5, 2, 2, "gold" if beat < 2 else "cream")
    else:
        c.ellipse(32, 6, 2, 2, "void")
        c.set(31, 5, "mauve")
    # Carved stone-rimmed rectangular light-trough embedded in the arch threshold (distinct from spilled light pool!)
    c.rect(20, 41, 24, 6, "void")
    c.bevel(21, 42, 22, 4, "dusk", "mauve", "night")
    c.rect(23, 43, 18, 2, "void")
    if lit:
        beat = [0, 1, 2, 1][f % 4]
        c.rect(23, 43, 18, 2, "coral")
        c.hline(24, 39, 43, "apricot")
        c.hline(27, 36, 43, "gold" if beat < 2 else "cream")
        # Warm light creeping up inner arch sides
        for sy in (34, 28, 22):
            if (sy + f * 3) % 2 == 0:
                c.set(11, sy, "gold")
                c.set(52, sy, "gold")
    else:
        # Unlit empty stone trough with pale carved corner pips (clearly waiting to be filled with light)
        c.set(22, 42, "stone")
        c.set(41, 42, "stone")
    return c.im


def gullet_jaw(f: int, right: bool = False) -> Image.Image:
    """Organic tar-and-fang Maw Valve half (interlocks across the archway when closed, retracts into pillar)."""
    c = PCanvas(28, 30)
    breathe = 1 if (f in (1, 2)) else 0
    # Draw left jaw (hinged at x=0, fangs reaching x=23..26); mirror for right jaw
    for y in range(2, 28):
        # Curved outer edge toward center seam
        curve = round(math.sin((y - 2) / 25.0 * math.pi) * 2.5)
        edge_x = 22 + curve - breathe
        c.hline(0, edge_x + 1, y, "void")
        c.hline(1, edge_x, y, "night")
        # Organic layered tar-muscle folds
        if y % 6 in (1, 2):
            c.hline(3, edge_x - 3, y, "dusk")
            c.hline(5, edge_x - 5, y, "plum")
        # Thick fleshy lip along center seam
        c.vline(edge_x - 1, max(3, y), min(26, y), "plum")
        c.set(edge_x, y, "dusk")
    # Curved bone-white bell-metal fangs jutting from the lip (4 interlocking teeth)
    fang_ys = (5, 11, 17, 23) if not right else (8, 14, 20, 25)
    for fy in fang_ys:
        fx = 21 + round(math.sin((fy - 2) / 25.0 * math.pi) * 2.5) - breathe
        c.rect(fx - 1, fy - 1, 5, 3, "void")
        c.hline(fx, fx + 3, fy, "stone")
        c.hline(fx, fx + 2, fy - 1, "cream")
        c.hline(fx, fx + 2, fy + 1, "mauve")
        c.set(fx + 4, fy, "stone")
    # Recessed dark ember-vein grooves (glow gold during feeding!)
    for vy in (8, 15, 22):
        c.hline(4, 15, vy, "void")
        c.set(16, vy, "wine")
    if right:
        c.im = c.im.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    return c.im


# ---- 4. Room 3 Keeper's Wall-Rift Eye (fixes Screenshot 2: real organic eye peeking from wall crack) ----------

def eye_socket(f: int) -> Image.Image:
    """Sculpted organic tar-lidded eye peeking out of the north cave fissure (NO flat box!)."""
    c = PCanvas(38, 20)
    cx, cy = 19, 10
    pulse = [0, 1, 1, 0][f % 4]
    # Tapered organic almond eyelid silhouette (wider in middle, tapering smoothly into the wall crack at ends)
    for x in range(2, 36):
        u = (x - cx) / 17.0
        if abs(u) >= 1.0:
            continue
        hh = max(1, round((1.0 - u * u) * (7.5 + pulse * 0.5)))
        c.vline(x, cy - hh - 1, cy + hh + 1, "void")
        c.vline(x, cy - hh, cy + hh, "night")
        # Wet tar upper eyelid ridge
        if hh >= 3:
            c.set(x, cy - hh + 1, "dusk")
            if abs(u) < 0.7:
                c.set(x, cy - hh + 1, "plum")
            c.set(x, cy + hh - 1, "dusk")
        # Inner shadowed eye-hollow
        ih = max(0, hh - 3)
        if ih >= 1:
            c.vline(x, cy - ih, cy + ih, "void")
    # Dangling wet tar drips at upper lid corners
    for dx, dl in [(7, 2), (14, 1), (25, 2), (30, 1)]:
        c.vline(dx, cy - 6, cy - 6 + dl, "plum")
    return c.im


def eye_iris(f: int) -> Image.Image:
    """Glowing Keeper iris drawn above the night: frames 0-1 calm cold watch, frames 2-3 locking on (wine/rose)."""
    c = PCanvas(28, 14)
    cx, cy = 14, 7
    locking = f >= 2
    pulse = f % 2
    # Almond sclera glow inside the dark socket
    for x in range(3, 25):
        u = (x - cx) / 11.0
        if abs(u) >= 1.0:
            continue
        hh = max(1, round((1.0 - u * u) * (4.0 if not locking else 5.0)))
        c.vline(x, cy - hh, cy + hh, "void")
        if hh >= 2:
            rim = "wine" if locking else "deep"
            c.set(x, cy - hh, rim)
            c.set(x, cy + hh, rim)
    # Luminous iris (cold blue/sky/ice when watching, flared rose/cream rim when locking!)
    ir_x = 5 if not locking else 6
    ir_y = 4
    c.ellipse(cx, cy, ir_x, ir_y, "wine" if locking else "blue")
    c.ellipse(cx, cy, ir_x - 1, ir_y - 1, "rose" if locking else "sky")
    c.ellipse(cx, cy, max(2, ir_x - 2), max(2, ir_y - 2), "cream" if (locking and pulse) else "ice")
    # Sharp vertical predatory slit pupil looking down toward Wick
    pw = 1 if locking else 2
    c.rect(cx - pw // 2, cy - 3, pw, 7, "void")
    if not locking:
        c.set(cx, cy + 2, "deep")
    # Cold specular glint pixel
    c.set(cx - 2, cy - 2, "cream")
    return c.im


# ---- 5. Room 4 Belfry Toll-Bell, Sleeping Brood Pods & Resonant Gate (fixes Screenshot 3) ---------------------

def belfry_bell(f: int) -> Image.Image:
    """Real upright Hanging Belfry Bell on a ruined stone-and-iron yoke (5 swing frames: -2,-1,0,+1,+2)."""
    c = PCanvas(38, 40)
    cx = 19
    swing = [-4, -2, 0, 2, 4][f % 5]
    ringing = f != 2
    # Ground contact shadow & cracked stone plinth footing
    c.ellipse(cx, 35, 16, 4, "void")
    c.ellipse(cx, 34, 14, 3, "night")
    # Left & right ruined stone belfry pillars + iron crossbeam yoke
    for px in (4, 29):
        c.rect(px - 1, 7, 7, 29, "void")
        c.bevel(px, 8, 5, 27, "dusk", "mauve", "night")
        c.hline(px - 1, px + 5, 34, "night")
        c.hline(px, px + 4, 33, "stone")
        c.hline(px - 1, px + 5, 7, "mauve")
        c.hline(px, px + 4, 6, "stone")
    # Peaked belfry roof gable + iron headstock (unmistakable mini belfry silhouette!)
    for step in range(4):
        c.hline(4 + step * 3, 33 - step * 3, 5 - step, "void")
        if step < 3:
            c.hline(5 + step * 3, 32 - step * 3, 5 - step, "dusk" if step > 0 else "night")
            c.set(5 + step * 3, 5 - step, "mauve")
    c.bevel(5, 6, 28, 3, "night", "plum", "void")
    c.bevel(cx - 4, 2, 8, 4, "dusk", "stone", "night")
    c.hline(cx - 2, cx + 1, 1, "stone")
    # Pivot chain/strap holding the bell
    c.rect(cx - 1, 6, 3, 4, "void")
    c.vline(cx, 6, 9, "stone")
    # Sculpted hanging Bell body (flares gracefully toward mouth, swings with `swing`)
    for row in range(18):
        u = row / 17.0
        # Classic bell profile: narrow crown -> gentle waist -> flared lip
        hw = round(3.0 + 2.5 * u + 4.5 * (u ** 3))
        bx = cx + round(swing * (0.25 + 0.75 * u))
        by = 9 + row
        c.hline(bx - hw - 1, bx + hw + 1, by, "void")
        c.hline(bx - hw, bx + hw, by, "mauve")
        # 3D cylindrical shading: lit left-top flank (stone/cream), dark right shadow (plum/night)
        c.hline(bx - hw, bx - hw + max(1, hw // 2), by, "stone")
        if row in (3, 4, 13, 14):
            # Ornate cast waist bands
            c.hline(bx - hw, bx + hw, by, "dusk")
            c.hline(bx - hw + 1, bx - 1, by, "cream" if ringing else "stone")
        elif row <= 15:
            c.set(bx - hw + 1, by, "cream")
        c.hline(bx + max(1, hw // 3), bx + hw, by, "plum")
        c.set(bx + hw, by, "night")
        # Signature dark tar hairline crack up the right flank
        if 4 <= row <= 13:
            cx_k = bx + 2 + (row // 4)
            c.set(cx_k, by, "void")
    # Dark interior bell mouth + hanging iron clapper
    mouth_x = cx + swing
    c.ellipse(mouth_x, 27, 9, 3, "void")
    c.hline(mouth_x - 8, mouth_x + 8, 26, "stone" if not ringing else "cream")
    c.hline(mouth_x - 7, mouth_x + 7, 29, "night")
    # Iron clapper ball peeking out of mouth (strikes side on swing!)
    clap_x = mouth_x + (3 if swing > 0 else (-3 if swing < 0 else 0))
    c.ellipse(clap_x, 29, 2, 2, "void")
    c.set(clap_x, 29, "gold" if ringing else "stone")
    c.set(clap_x - 1, 28, "cream" if ringing else "mauve")
    if ringing:
        # Resonant glint spark at bell rim
        sx = mouth_x + (9 if swing > 0 else -9)
        c.set(sx, 26, "cream")
        c.set(sx + (1 if swing > 0 else -1), 25, "gold")
    return c.im


def brood_pod(f: int, mode: str = "idle") -> Image.Image:
    """Sleeping Tar Brood Cocoon sitting visibly on Room 4's floor (idle -> shake -> burst)."""
    w, h = (24, 20) if mode == "burst" else (22, 22)
    c = PCanvas(w, h)
    cx, cy = w // 2, h - 6
    if mode == "burst":
        # Frame 0: splitting open; Frame 1: flying shells; Frame 2: empty torn tar husk on floor
        c.ellipse(cx, cy + 1, 9, 3, "void")
        c.ellipse(cx, cy, 8, 2, "night")
        if f == 0:
            for side in (-1, 1):
                c.ellipse(cx + side * 5, cy - 4, 4, 5, "void")
                c.ellipse(cx + side * 5, cy - 4, 3, 4, "night")
                c.set(cx + side * 4, cy - 5, "plum")
            c.rect(cx - 2, cy - 8, 4, 7, "rose")
            c.rect(cx - 1, cy - 7, 2, 5, "cream")
        elif f == 1:
            for side in (-1, 1):
                c.ellipse(cx + side * 7, cy - 2, 3, 3, "void")
                c.ellipse(cx + side * 7, cy - 2, 2, 2, "dusk")
                c.set(cx + side * 6, cy - 3, "wine")
        else:
            # Torn empty tar husk left on floor
            for side in (-1, 1):
                c.ellipse(cx + side * 5, cy, 4, 2, "void")
                c.hline(cx + side * 2, cx + side * 7, cy - 1, "dusk")
                c.set(cx + side * 4, cy - 1, "plum")
            c.ellipse(cx, cy, 3, 1, "void")
        return c.im

    # Idle or shaking pulsing tar cocoon
    shake_x = [-1, 1, -2, 2][f % 4] if mode == "shake" else 0
    breathe = 1 if (mode == "idle" and f in (1, 2)) else 0
    ox = cx + shake_x
    # Floor tendrils & grounding shadow
    c.ellipse(cx, cy + 2, 9, 3, "void")
    for tx in (-7, -3, 4, 7):
        c.hline(cx + tx - 1, cx + tx + 1, cy + 2, "night")
        c.set(cx + tx, cy + 1, "dusk")
    # Bulbous organic tar cocoon body
    rx, ry = 7 + breathe, 7 - (1 if breathe else 0)
    c.ellipse(ox, cy - 4, rx + 1, ry + 1, "void")
    c.ellipse(ox, cy - 4, rx, ry, "night")
    # Sculpted curved tar ribs wrapping the pod (subtle mauve upper sheen so pods read clearly in the dark)
    c.ellipse(ox - 1, cy - 5, rx - 1, ry - 2, "dusk")
    c.ellipse(ox, cy - 4, rx - 3, ry - 2, "night")
    c.hline(ox - 4, ox + 3, cy - 10, "plum")
    c.hline(ox - 3, ox + 1, cy - 9, "mauve")
    c.set(ox - 2, cy - 9, "stone" if mode == "shake" else "mauve")
    # Peeking dormant brood eyes inside the cocoon (unmistakably a sleeping creature!)
    eye_col = "rose" if mode == "shake" else ("wine" if f % 2 == 0 else "rose")
    c.set(ox - 2, cy - 4, eye_col)
    c.set(ox + 2, cy - 4, eye_col)
    if mode == "shake":
        # Glowing crack splits down the pod as the bell shockwave shatters it!
        c.set(ox - 2, cy - 4, "cream")
        c.set(ox + 2, cy - 4, "cream")
        for ky in range(-8, 1):
            kx = ox + (ky % 2)
            c.set(kx, cy + ky, "rose" if (ky + f) % 2 == 0 else "cream")
        c.hline(ox - 6, ox + 6, cy + 2, "wine")
        c.hline(ox - 4, ox + 4, cy + 1, "rose")
    return c.im


def bell_gate(stage: int) -> Image.Image:
    """Room 4 East Resonant Bell-Sealed Gate: stage 0=intact, 1=cracked (1/2 rings), 2=open."""
    c = PCanvas(26, 56)
    cx = 13
    # Carved stone-and-bell-metal doorjambs top & bottom (always present, framing the doorway)
    for jy in (0, 48):
        c.rect(4, jy, 18, 8, "void")
        c.bevel(5, jy + 1, 16, 6, "dusk", "mauve", "night")
        c.hline(7, 18, jy + 2, "stone")
        c.rect(11, jy + 3, 4, 2, "void")
    if stage >= 2:
        # Shattered open: jagged remnants clinging to jambs, doorway completely clear
        for ry in (8, 9, 46, 47):
            c.hline(7, 10, ry, "night")
            c.hline(16, 19, ry, "night")
            c.set(8, ry, "plum")
            c.set(17, ry, "plum")
        return c.im
    # Faceted dark tar-crystal acoustic barrier spanning y = 7..48
    c.rect(6, 7, 14, 42, "void")
    c.rect(7, 8, 12, 40, "night")
    c.rect(8, 9, 10, 38, "dusk")
    # Faceted crystalline resonance ribs
    for y in range(10, 46, 6):
        c.hline(8, 17, y, "plum")
        c.hline(9, 15, y + 1, "mauve")
        c.hline(8, 17, y + 3, "night")
    # Carved Bell-Crest Resonance Seal in center (visually links directly to the Belfry Bell!)
    c.ellipse(cx, 28, 6, 8, "void")
    c.ellipse(cx, 28, 5, 7, "night")
    # Mini bell silhouette embossed right on the gate seal!
    for row in range(9):
        u = row / 8.0
        hw = round(1.0 + 2.5 * (u ** 2))
        by = 23 + row
        col = "stone" if stage == 0 else "apricot"
        c.hline(cx - hw, cx + hw, by, col)
        c.set(cx - hw, by, "cream" if stage == 0 else "gold")
    c.set(cx, 33, "cream" if stage == 0 else "gold")  # clapper dot
    # Two resonance notch pips above & below the bell crest (2 rings -> 2 pips!)
    for idx, py in enumerate((15, 41)):
        lit_pip = (stage == 1 and idx == 0)
        c.rect(cx - 2, py - 1, 5, 3, "void")
        c.rect(cx - 1, py, 3, 1, "gold" if lit_pip else "stone")
        if lit_pip:
            c.set(cx, py, "cream")
    if stage == 1:
        # Dramatic glowing jagged crack split from top to bottom!
        for y in range(9, 47):
            kx = cx + round(math.sin(y * 0.45) * 2.5)
            c.rect(kx - 1, y, 3, 1, "void")
            c.set(kx, y, "gold" if y % 3 != 0 else "cream")
            if y % 4 == 0:
                c.set(kx + 1, y, "coral")
    return c.im


# ---- 6. Room 5 Fallen Lantern in the Hoard --------------------------------------------------------------------

def fallen_lantern(f: int) -> Image.Image:
    """Wick's brass-and-glass lantern tipped on its side in the hoard, with cracked glass & coiled broken chain."""
    c = PCanvas(26, 16)
    beat = [0, 1, 2, 1][f % 4]
    # Ground shadow under lantern & chain
    c.ellipse(11, 12, 9, 3, "void")
    # Coiled broken chain links trailing east from handle
    for lx, ly, col in [(17, 9, "apricot"), (19, 10, "gold"), (21, 11, "apricot"),
                        (23, 10, "mauve"), (24, 12, "apricot")]:
        c.rect(lx - 1, ly - 1, 3, 3, "void")
        c.set(lx, ly, col)
    # Tipped lantern body (base west, brass cap & handle east)
    # Dark outer silhouette
    c.rect(2, 3, 14, 10, "void")
    c.rect(1, 5, 2, 6, "void")
    c.rect(15, 5, 3, 6, "void")
    # Brass base plate (west)
    c.vline(2, 5, 10, "apricot")
    c.vline(3, 4, 11, "gold")
    c.set(3, 4, "cream")
    # Brass frame rails top & bottom
    c.hline(4, 13, 4, "gold")
    c.hline(4, 13, 11, "apricot")
    # Glass chamber
    c.rect(4, 5, 9, 6, "deep")
    c.rect(5, 6, 7, 4, "night")
    # Beating ember coal inside
    c.ellipse(8, 8, 3 if beat >= 1 else 2, 2, "coral")
    c.ellipse(8, 8, 2, 1, "apricot")
    if beat >= 1:
        c.hline(7, 9, 8, "gold")
    if beat == 2:
        c.set(8, 8, "cream")
    # Glass glint & diagonal crack
    c.hline(5, 6, 5, "ice")
    c.set(10, 6, "void")
    c.set(11, 7, "void")
    c.set(11, 8, "void")
    # Brass hood cap & bail handle (east)
    c.vline(14, 4, 11, "gold")
    c.vline(15, 5, 10, "apricot")
    c.set(16, 7, "gold")
    c.set(16, 8, "apricot")
    return c.im


def hollow_toy_props() -> list:
    return [
        anim_prop("light_jar", lambda f: light_jar(f, False), 4, 220, anchor=(7, 16)),
        anim_prop("light_jar_big", lambda f: light_jar(f, True), 4, 220, anchor=(9, 20)),
        anim_prop("light_spill", light_spill, 4, 240, anchor=(13, 8)),
        anim_prop("roots_barrier", roots_barrier, 4, 1000, anchor=(13, 27)),
        static_prop("roots_open", roots_open(), anchor=(13, 27)),
        static_prop("gullet_arch", gullet_arch(0, False), anchor=(32, 30)),
        anim_prop("gullet_arch_lit", lambda f: gullet_arch(f, True), 4, 220, anchor=(32, 30)),
        anim_prop("gullet_jaw_l", lambda f: gullet_jaw(f, False), 4, 300, anchor=(24, 15)),
        anim_prop("gullet_jaw_r", lambda f: gullet_jaw(f, True), 4, 300, anchor=(4, 15)),
        anim_prop("eye_socket", eye_socket, 4, 260, anchor=(19, 10)),
        anim_prop("eye_iris", eye_iris, 4, 240, anchor=(14, 7)),
        anim_prop("belfry_bell", belfry_bell, 5, 1000, anchor=(19, 34)),
        anim_prop("brood_pod", lambda f: brood_pod(f, "idle"), 4, 320, anchor=(11, 17)),
        anim_prop("brood_pod_shake", lambda f: brood_pod(f, "shake"), 4, 90, anchor=(11, 17)),
        anim_prop("brood_pod_burst", lambda f: brood_pod(f, "burst"), 3, 120, anchor=(12, 16)),
        anim_prop("bell_gate", bell_gate, 3, 1000, anchor=(13, 28)),
        anim_prop("fallen_lantern", fallen_lantern, 4, 240, anchor=(12, 11)),
    ]
