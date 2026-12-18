"""Wick for the finale, round 2: new frames appended to luxel/art/wick/wick.png (FINALE2 session WICK, 2026-12-17).

The Keeper swallows the lantern but Wick holds on to its chain; the link snaps and he falls into the Hollow with the
broken chain in his hand. These rows pose him through the whole finale. Built from his own frames (the empty-handed
last `throw` frame, his idle with the lantern, the Shutter Hood rows), so every pose keeps his silhouette, colours and
face. 44 x 40 frames, anchor (22, 36), front / back / side (side faces right):
  brace (4)        leaning back hard, both hands on the taut chain, heels digging in        (beat 1, beat 8)
  hang (6)         hanging from the chain by both hands, legs kicking                         (beat 2)
  tumble (4)       falling, turning over, the broken chain flailing                           (beat 2)
  crawl (6)        hurt, dragging himself along the floor, the broken chain trailing           (beat 3)
  rise (6)         pushing up from the floor to standing, chain in hand                       (beat 3)
  dragged (4)      hauled up by the chain, legs dangling (back: away from the camera)         (beat 8)
  fly (6)          moth wings beating, the lantern hand out (the lantern is drawn by the game)  (beat 9)
  glide (4)        wings spread flat, a slow ripple                                           (beat 9)
  catch_pip (4)    hands cupped at anchor + (9, -7) (Pip and the lantern are drawn by the game) (beat 10)
  chain_idle, chain_walk, lash_a/b/c, wrap, yank, parry, parry_snap: wick_lash.py supplies the poses and grips.
                   luxel/finale/fists draws the links from each frame's emit even at rest.
  reunite (8)      kneels, threads the link through the lantern's handle, pulls it tight, rises with the light
  descend (4)      drifting down, wings half open, hands cupped (Pip drawn by the game)        (beat 12)
  kcloak_on (6), kcloak_idle (4), kcloak_walk (4), kcloak_dash (4): the Keeper's cloak, the Shutter Hood's shapes in
                   his colours (void/night cloth, plum fold, coral hem, a snuffer-cone point)  (beat 12, roaming)
Rows 0-56 (the original 18, the Hood's 9, the fists' 30) are copied untouched, so every old frame stays byte-identical.
Run order: wick_hood.py, then wick_fists.py, then this. 20-colour Last Light palette only.

Run from the repo root:  uv run --no-project --with pillow python tools/epic/creatures/wick_chain.py
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import wick_fists as WF  # noqa: E402  (helpers: arm, shifted, lean, crouch, hop, no_stub, lantern_sprite)

ROOT = WF.ROOT
PNG, JSON = WF.PNG, WF.JSON
FW, FH = WF.FW, WF.FH
KEEP_ROWS = 57
DIRS = WF.DIRS
PAL = dict(WF.PAL)
PAL.update({"deep": (38, 56, 115), "blue": (62, 109, 176)})
CLEAR = WF.CLEAR
AX, AY = 22, 36
HOOD_ROWS = {"hood_on": 18, "hood_idle": 21, "hood_walk": 24}
DIR_IX = {"front": 0, "back": 1, "side": 2}
arm, shifted, lean, crouch, hop, no_stub = WF.arm, WF.shifted, WF.lean, WF.crouch, WF.hop, WF.no_stub
SIDE_SH, SIDE_SH_FAR, FRONT_SH, BACK_SH = WF.SIDE_SH, WF.SIDE_SH_FAR, WF.FRONT_SH, WF.BACK_SH


def rgba(n: str) -> tuple:
    return PAL[n] + (255,)


def empty(im: Image.Image, x: int, y: int) -> bool:
    return 0 <= x < FW and 0 <= y < FH and im.getpixel((x, y))[3] == 0


def put(out: Image.Image, add: dict, behind: bool, outline: bool = True) -> Image.Image:
    """Paste {(x, y): colour}; `behind` only fills air. Then a void outline round the new pixels where air."""
    out = out.copy()
    ref = out.copy()
    for (x, y), c in add.items():
        if 0 <= x < FW and 0 <= y < FH and (not behind or ref.getpixel((x, y))[3] == 0):
            out.putpixel((x, y), rgba(c))
    if outline:
        for (x, y) in add:
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if (nx, ny) not in add and empty(out, nx, ny):
                    out.putpixel((nx, ny), rgba("void"))
    return out


def path_of(pts: list) -> list:
    path: list = []
    for a, b in zip(pts, pts[1:]):
        for p in WF._line(round(a[0]), round(a[1]), round(b[0]), round(b[1])):
            if not path or path[-1] != p:
                path.append(p)
    return path


def chain(im: Image.Image, pts: list, behind: bool = False, broken: bool = False, glint: int = 1) -> Image.Image:
    """The lantern's chain on the pixel grid: 2 px thick, 2 px links alternating stone / mauve, a gold glint on every
    third link (shifted by `glint` so it travels), a void outline; `broken` ends it in an open link."""
    path = path_of(pts)
    add: dict = {}
    for k, (x, y) in enumerate(path):
        a = path[max(0, k - 1)]
        b = path[min(len(path) - 1, k + 1)]
        vertical = abs(b[1] - a[1]) > abs(b[0] - a[0])
        two = (x + 1, y) if vertical else (x, y + 1)
        link = (k // 2) % 2
        add[(x, y)] = "stone" if link == 0 else "mauve"
        add.setdefault(two, "mauve" if link == 0 else "plum")
        if (k + glint) % 6 == 0:
            add[(x, y)] = "gold"
    if broken and len(path) >= 2:
        ex, ey = path[-1]
        px, py = path[-2]
        dx, dy = ex - px, ey - py
        cx, cy = ex + 2 * dx, ey + 2 * dy
        ring = [(cx - 1, cy - 1), (cx, cy - 1), (cx + 1, cy - 1), (cx - 1, cy), (cx + 1, cy), (cx - 1, cy + 1),
                (cx, cy + 1), (cx + 1, cy + 1)]
        gap = (cx + dx, cy + dy)  # the snapped side of the last link stays open
        for i, p in enumerate(ring):
            if p != gap and p != (cx + dx, cy) and p != (cx, cy + dy):
                add[p] = "gold" if i < 3 else "stone"
    return put(im, add, behind)


def limb(im: Image.Image, a: tuple, b: tuple, behind: bool = True, cols: tuple = ("wine", "plum"), foot: str = "dusk") -> Image.Image:
    """A little moth leg (2 px, wine over plum) ending in a dark foot: only under / beside the body."""
    add: dict = {}
    for (x, y) in WF._line(a[0], a[1], b[0], b[1]):
        add[(x, y)] = cols[0]
        add.setdefault((x + 1, y), cols[1])
    add[(b[0], b[1])] = foot
    add[(b[0] + 1, b[1])] = foot
    return put(im, add, behind)


def specks(im: Image.Image, pts: list, col: str = "stone") -> Image.Image:
    out = im.copy()
    for (x, y) in pts:
        if empty(out, x, y):
            out.putpixel((x, y), rgba(col))
    return out


def clip(im: Image.Image) -> Image.Image:
    out = im.copy()
    for x in range(FW):
        out.putpixel((x, 0), CLEAR)
        out.putpixel((x, FH - 1), CLEAR)
    for y in range(FH):
        out.putpixel((0, y), CLEAR)
        out.putpixel((FW - 1, y), CLEAR)
    return out


def tilt(im: Image.Image, deg: float, c: tuple = (22, 26)) -> Image.Image:
    return im.rotate(deg, resample=Image.NEAREST, center=c)


def bend(im: Image.Image, dx: int, dn: int = 0) -> Image.Image:
    """A forward (dx > 0) or backward lean, the shear spread over the upper body so the back curves, plus a crouch."""
    out = crouch(im, dn) if dn else im.copy()
    if dx == 0:
        return out
    res = Image.new("RGBA", (FW, FH), CLEAR)
    for y in range(FH):
        k = 0 if y >= 33 else round(dx * min(1.0, (33 - y) / 13.0))
        for x in range(FW):
            p = out.getpixel((x, y))
            if p[3] > 0 and 0 <= x + k < FW:
                res.putpixel((x + k, y), p)
    return res


# ------------------------------------------------------------------------------------------------ the hand points
def wings(im: Image.Image, beat: float, spread: float, side: int, over: bool = False, origin: tuple = (22, 26)) -> Image.Image:
    """Small moth wings in Wick's own plum family, always BEHIND him (they only fill air, never his body or face):
    a mauve forewing with a rose leading edge and one rose spot, a plum hind lobe with a wine edge. From the side the
    far wing (toward his face) is half size. beat -1 (wings up) .. 1 (down). `over` is ignored (Wick is always in
    front: DEMO_STANDARDS section 7, "Wick is always Wick")."""
    add: dict = {}
    ox, oy = origin
    down = beat * 0.76 + 0.2
    for dd in (-1, 1):
        far = 0.5 if (side and dd > 0) else 1.0
        reach = (10.5 - abs(beat) * 2.5) * far * spread
        tip = (-4.0 + down * 9.0) * spread * far
        for j in (1, 0):  # hind lobe first, the forewing over it
            w = reach * (0.72 if j else 1.0)
            h = tip * 0.7 + 3.0 if j else tip
            n = max(1, int(w))
            for i in range(1, n + 1):
                f = i / w
                xx = ox + dd * (2 + i)
                yy = oy + h * f + (2 if j else -2) - math.sin(f * math.pi) * 2.0
                th = (2.4 if j else 3.4) * math.pow(max(0.0, math.sin(f * math.pi)), 0.55) * (0.93 + 0.15 * beat)
                y0, y1 = round(yy - th), round(yy + th)
                for y in range(y0, y1 + 1):
                    up = y < round(yy)
                    if j:
                        c = "plum" if up else "dusk"
                        if y == y0:
                            c = "wine"
                    else:
                        c = "mauve" if (up or y < y1 - 1) else "plum"
                        if y == y0:
                            c = "rose"
                        elif y == y1:
                            c = "dusk"
                    add[(xx, y)] = c
                if not j and abs(f - 0.6) < 0.55 / w and th > 2.0 and far == 1.0:  # one rose spot
                    add[(xx, round(yy - 0.5))] = "rose"
            if not j:  # the wing's root joins the back: a plum strut
                for k in range(2):
                    add[(ox + dd * (1 + k), oy - 1)] = "plum"
    return put(im, add, behind=True)


# ------------------------------------------------------------------------------------------------- the animations
def base_of(sheet: Image.Image, d: str) -> Image.Image:
    r0 = WF.THROW_ROW[d] * FH
    return no_stub(sheet.crop((WF.THROW_COL * FW, r0, WF.THROW_COL * FW + FW, r0 + FH)), d)


def cell(sheet: Image.Image, row: int, col: int) -> Image.Image:
    return sheet.crop((col * FW, row * FH, col * FW + FW, row * FH + FH))


def hands_up(im: Image.Image, d: str, grip: tuple, dn: int = 0) -> Image.Image:
    """Both arms reaching up to one grip point (hanging / dragged)."""
    if d == "side":
        im = arm(im, (SIDE_SH_FAR[0], SIDE_SH_FAR[1] + dn), (grip[0] - 1, grip[1] + 1), behind=True, fist=3, near=False)
        return arm(im, (SIDE_SH[0], SIDE_SH[1] + dn), grip, fist=3)
    sh = FRONT_SH if d == "front" else BACK_SH
    for h, off in (("a", -1), ("b", 1)):
        im = arm(im, (sh[h][0] - off, sh[h][1] - 4 + dn), (grip[0] + off, grip[1]), fist=3)
    return im


def brace_frames(b: Image.Image, d: str) -> list:
    out = []
    for i, (k, dust) in enumerate(((-3, 0), (-4, 1), (-3, 2), (-4, 1))):
        if d == "side":
            im = bend(b, k, 1)
            far_sh, near_sh = (SIDE_SH_FAR[0] + k + 1, SIDE_SH_FAR[1] + 1), (SIDE_SH[0] + k + 1, SIDE_SH[1] + 1)
            g1, g2 = (29 + (i % 2), 27), (33 + (i % 2), 26)
            im = chain(im, [(g1[0] - 3, g1[1] + 1), g1, g2, (41, 23)], glint=i)
            im = arm(im, far_sh, g2, behind=True, fist=3, near=False)
            im = arm(im, near_sh, g1, fist=3)
            im = specks(im, [(11 - dust, 36), (12 - dust, 35), (10 - dust * 2, 34)][:1 + dust])
        elif d == "front":
            im = shifted(b, 0, -1 - (i % 2), WF.HEAD_CUT)
            im = chain(im, [(22, 31), (22, 38)], glint=i)
            for h, off in (("a", -2), ("b", 2)):
                im = arm(im, FRONT_SH[h], (22 + off, 31 + (i % 2)), fist=3, hide_arm=False)
            im = specks(im, [(12, 37), (32, 37)][: 1 + (i % 2)])
        else:
            im = shifted(b, 0, 1 + (i % 2), WF.HEAD_CUT)
            im = chain(im, [(22, 1), (22, 17)], glint=i)
            for h, off in (("a", -2), ("b", 2)):
                im = arm(im, (BACK_SH[h][0], BACK_SH[h][1] + 1), (22 + off, 17 - (i % 2)), fist=3)
        out.append(im)
    return out


def hang_frames(b: Image.Image, d: str, drag: bool = False) -> list:
    out = []
    n = 4 if drag else 6
    for i in range(n):
        ph = i / n * 2.0 * math.pi
        sway = round(math.sin(ph)) if not drag else (i % 2)
        im = shifted(b, sway, -5 if not drag else -6)
        grip = (29 if d == "side" else 22, 7)
        top = (grip[0] + (2 if d == "side" else 0), 1)
        im = chain(im, [grip, top], glint=i)
        im = hands_up(im, d, grip, -5)
        if drag:
            hips = ((18 + sway, 31), (24 + sway, 31))
            for j, hp in enumerate(hips):
                im = limb(im, (hp[0], 30), (hp[0] + (j * 2 - 1), 34 - (i + j) % 2))
        else:
            for j, hp in enumerate(((17 + sway, 31), (24 + sway, 31))):
                kick = round(3 * math.sin(ph + j * math.pi))
                im = limb(im, (hp[0], 32), (hp[0] + kick, 34 - abs(kick) // 2))
        out.append(clip(im))
    return out


def tumble_frames(b: Image.Image, d: str) -> list:
    out = []
    for i in range(4):
        im = b.copy()
        if d == "side":
            im = arm(im, SIDE_SH_FAR, (17, 20), behind=True, fist=3, near=False)
            im = arm(im, SIDE_SH, (34, 21), fist=3)
            im = chain(im, [(35, 20), (38, 16), (40, 17)], broken=False, glint=i)
        else:
            sh = FRONT_SH if d == "front" else BACK_SH
            im = arm(im, sh["a"], (8, 22), fist=3)
            im = arm(im, sh["b"], (36, 22), fist=3)
            im = chain(im, [(37, 21), (39, 17)], glint=i)
        for j, hp in enumerate(((18, 34), (25, 34))):
            im = limb(im, hp, (hp[0] + (j * 2 - 1) * 2, 37))
        out.append(clip(tilt(im, -90.0 * i if d != "back" else 90.0 * i)))
    return out


def crawl_frames(b: Image.Image, d: str) -> list:
    out = []
    plan = [("n", 0, 0), ("n", 1, 0), ("n", 1, 1), ("f", 0, 1), ("f", 1, 1), ("f", 1, 2)]
    for i, (hand, plant, step) in enumerate(plan):
        if d == "side":
            im = bend(b, 4, 4)
            im = shifted(im, step - 1, 0)
            im = chain(im, [(15 + step, 34), (9, 36), (3, 37)], behind=True, broken=True, glint=i)
            near_tip = (36 - 2 * plant + step, 36) if hand == "n" else (31 + step, 35)
            far_tip = (34 - 2 * plant + step, 37) if hand == "f" else (29 + step, 36)
            im = arm(im, (SIDE_SH_FAR[0] + 3 + step, SIDE_SH_FAR[1] + 4), far_tip, behind=True, fist=3, near=False)
            im = arm(im, (SIDE_SH[0] + 3 + step, SIDE_SH[1] + 4), near_tip, fist=3)
        elif d == "front":
            im = crouch(b, 4)
            im = shifted(im, 0, step - 1, WF.HEAD_CUT)
            la = (9, 34 + plant) if hand == "n" else (12, 36)
            rb = (35, 34 + plant) if hand == "f" else (32, 36)
            im = arm(im, (FRONT_SH["a"][0], FRONT_SH["a"][1] + 2), la, fist=3)
            im = arm(im, (FRONT_SH["b"][0], FRONT_SH["b"][1] + 2), rb, fist=3)
            im = chain(im, [(28, 33), (36, 30), (40, 31)], behind=True, broken=True, glint=i)
        else:
            im = shifted(crouch(b, 3), 0, -step + 1, WF.HEAD_CUT)
            la = (9, 26 - plant * 2) if hand == "n" else (11, 29)
            rb = (35, 26 - plant * 2) if hand == "f" else (33, 29)
            im = arm(im, BACK_SH["a"], la, fist=3)
            im = arm(im, BACK_SH["b"], rb, fist=3)
            im = chain(im, [(21, 36), (19, 38)], broken=False, glint=i)
        out.append(clip(im))
    return out


def chain_hold(im: Image.Image, d: str, sway: int, lift: int = 0, drag: int = 0) -> tuple:
    """The broken chain hanging from his near hand to the floor, its snapped end lying in front."""
    if d == "side":
        h = (29, 28 - lift)
        im = chain(im, [h, (31 + sway, 32), (31 + sway + drag, 36), (36 + sway + drag, 37)], broken=True)
        im = arm(im, SIDE_SH, h, fist=3)
    elif d == "front":
        h = (12, 31 - lift)
        im = chain(im, [h, (11 + sway, 34), (9 + sway + drag, 37), (5 + drag, 37)], broken=True)
        im = arm(im, FRONT_SH["a"], h, fist=3, hide_arm=True)
    else:
        h = (31, 29 - lift)
        im = chain(im, [h, (32 + sway, 33), (34 + sway + drag, 37), (38 + drag, 37)], behind=True, broken=True)
        im = arm(im, BACK_SH["b"], h, fist=3, behind=True)
    return im, [float(h[0] - AX), float(h[1] - AY)]


def rise_frames(b: Image.Image, d: str, idle0: Image.Image) -> list:
    out = []
    for (bx, dn, hand) in ((4, 4, 36), (3, 3, 33), (2, 3, 30), (1, 2, 29), (0, 1, 29)):
        if d == "side":
            im = bend(b, bx, dn)
            im = chain(im, [(16, 34), (8, 36), (4, 37)], behind=True, broken=True)
            im = arm(im, (SIDE_SH[0] + bx, SIDE_SH[1] + dn), (hand, 36 if hand > 30 else 34 - (4 - dn)), fist=3)
        else:
            im = crouch(b, dn)
            sh = FRONT_SH if d == "front" else BACK_SH
            y = 36 if dn >= 3 else 33
            im = arm(im, (sh["a"][0], sh["a"][1] + dn // 2), (10 + (4 - dn), y), fist=3)
            im = arm(im, (sh["b"][0], sh["b"][1] + dn // 2), (34 - (4 - dn), y), fist=3)
        out.append(clip(im))
    out.append(idle0)
    return out


def reunite_frames(b: Image.Image, d: str, lan: Image.Image, idle0: Image.Image) -> tuple:
    frames, emits = [], []
    lx, ly = {"side": (30, 24), "front": (16, 25), "back": (30, 24)}[d]
    handle = (lx + 6, ly + 2)

    def lantern_on(im: Image.Image, dy: int = 0, front: bool = True) -> Image.Image:
        out = im.copy()
        if front:
            out.alpha_composite(lan, (lx, ly + dy))
            return out
        under = Image.new("RGBA", (FW, FH), CLEAR)
        under.alpha_composite(lan, (lx, ly + dy))
        under.alpha_composite(out)
        return under

    steps = [  # (lean, crouch, hand, link-glint, chain taut?)
        (2, 3, (handle[0] - 3, handle[1] + 1), False, False),
        (2, 3, (handle[0] - 1, handle[1]), True, False),
        (2, 3, (handle[0] + 1, handle[1] - 1), True, False),
        (-2, 2, (handle[0] - 6, handle[1] + 2), False, True),
        (-3, 2, (handle[0] - 7, handle[1] + 2), False, True),
    ]
    for k, dn, hand, glint, taut in steps:
        im = bend(b, k, dn) if d == "side" else crouch(b, dn)
        im = lantern_on(im, 0, front=d != "back")
        sh = (SIDE_SH[0] + k, SIDE_SH[1] + dn) if d == "side" else ((FRONT_SH if d == "front" else BACK_SH)["b"])
        if d != "side":
            hand = (handle[0] - (3 if taut else 0), handle[1] + (3 if taut else 0))
        if taut:
            im = chain(im, [hand, (handle[0], handle[1] - 1)], glint=0)
        im = arm(im, sh, hand, fist=3)
        if glint:
            im = specks(im, [(handle[0], handle[1] - 2), (handle[0] + 1, handle[1] - 3)], "gold")
            im.putpixel((handle[0], handle[1] - 1), rgba("cream"))
        frames.append(clip(im))
        emits.append([float(hand[0] - AX), float(hand[1] - AY)])
    sh = SIDE_SH if d == "side" else (FRONT_SH if d == "front" else BACK_SH)["b"]
    high = WF.with_lantern(arm(hop(b, 1), sh, (32, 15), fist=3), lan, 28, 13)
    lit = WF.with_lantern(arm(b, sh, (31, 22), fist=3), lan, 28, 20)
    frames += [clip(high), clip(lit), idle0]
    emits += [[10.0, -21.0], [9.0, -14.0], [6.5, -4.5]]
    return frames, emits


def cup(im: Image.Image, d: str, dn: int = 0) -> Image.Image:
    """Both hands cupped together at anchor + (9, -7): Pip rests there (drawn by the game)."""
    c = (31, 29 + dn)
    if d == "side":
        im = arm(im, (SIDE_SH_FAR[0], SIDE_SH_FAR[1] + dn), (c[0] + 2, c[1]), behind=True, fist=3, near=False)
        im = arm(im, (SIDE_SH[0], SIDE_SH[1] + dn), (c[0] - 1, c[1]), fist=3)
    else:
        sh = FRONT_SH if d == "front" else BACK_SH
        im = arm(im, (sh["a"][0], sh["a"][1] + dn), (c[0] - 3, c[1] + 1), fist=3, behind=d == "back")
        im = arm(im, (sh["b"][0], sh["b"][1] + dn), (c[0] + 1, c[1]), fist=3)
    add = {(c[0] - 2 + k, c[1] + 2): ("rose" if 0 < k < 5 else "wine") for k in range(6)}  # his palms, not orange
    return put(im, add, behind=False)


def lantern_hand(im: Image.Image, d: str) -> Image.Image:
    """The lantern hand held out at anchor + (7, -6), where the game draws the (super) lantern in flight."""
    if d == "side":
        return arm(im, SIDE_SH, (29, 30), fist=3)
    sh = FRONT_SH["b"] if d == "front" else BACK_SH["b"]
    return arm(im, sh, (29, 30), fist=3, behind=d == "back")


def fly_frames(b: Image.Image, d: str, n: int, glide: bool, cupped: bool = False) -> list:
    out = []
    side = 1 if d == "side" else 0
    for i in range(n):
        ph = i / n * 2.0 * math.pi
        if glide:
            beat, spread, bob = 0.1 * math.sin(ph) - 0.25, 1.0, 0
        elif cupped:
            beat, spread, bob = 0.35 * math.sin(ph) - 0.1, 0.72, round(math.sin(ph))
        else:
            beat, spread, bob = math.sin(ph), 1.0, round(-math.sin(ph))
        body = hop(b, bob) if bob > 0 else (shifted(b, 0, -bob) if bob < 0 else b.copy())
        body = cup(body, d) if cupped else lantern_hand(body, d)
        for j, hp in enumerate(((18, 35), (24, 35))):
            body = limb(body, (hp[0], hp[1] - bob), (hp[0] - 1 + j, 37 - (i + j) % 2 - bob))
        if d == "back":
            im = wings(body, beat, spread, side, over=True, origin=(22, 25 - bob))
        else:
            im = wings(body, beat, spread, side, over=False, origin=(22 if d == "front" else 19, 25 - bob))
        out.append(clip(im))
    return out


def catch_frames(b: Image.Image, d: str) -> list:
    out = []
    for i, dn in enumerate((0, 1, 1, 0)):
        im = crouch(b, dn) if dn else b.copy()
        if d == "side":
            im = shifted(im, 1, 0, WF.HEAD_CUT)  # the head bowed over the cupped hands
        out.append(clip(cup(im, d, dn)))
    return out


# --------------------------------------------------------------------------------------------- the Keeper's cloak
HEAD_TOP, COLLAR = 18, 26  # wick_hood.py: the head dome's first row, the cowl seam
# the cloth lifted one step from the Hood's night (EPIFIX ask 7): dusk cloth, night creases, a plum moonlit side, a
# mauve west rim and face rim; the hem coral / wine
KMAP = {PAL["night"]: "dusk", PAL["dusk"]: "night", PAL["deep"]: "plum", PAL["sky"]: "mauve", PAL["blue"]: "mauve"}


def wick_parts(base: Image.Image, d: str) -> tuple:
    """From the throw base the Hood was cut from: his antennae (every pixel above the head dome) and his face plate
    (stone/rose, the night eye between them; stone lifted to cream so it reads lit inside the cowl)."""
    ant = {(x, y): base.getpixel((x, y)) for y in range(HEAD_TOP) for x in range(FW) if base.getpixel((x, y))[3]}
    face: dict = {}
    if d != "back":
        for y in range(HEAD_TOP + 2, COLLAR):
            xs = [x for x in range(FW) if base.getpixel((x, y))[3] and base.getpixel((x, y))[:3] in (PAL["stone"], PAL["rose"])]
            if not xs:
                continue
            for x in range(min(xs), max(xs) + 1):
                p = base.getpixel((x, y))
                if p[:3] == PAL["stone"]:
                    face[(x, y)] = rgba("cream")
                elif p[:3] in (PAL["rose"], PAL["night"]):
                    face[(x, y)] = p
    return ant, face


def keeper_cloak(im: Image.Image, base: Image.Image, parts: tuple, through: bool = True) -> Image.Image:
    """The Shutter Hood as the Keeper's cloak, worn by Wick: only the cloth (pixels that differ from his own base)
    is recoloured, so Wick under it keeps his colours; once seated (`through`) his antennae poke out of the cowl and
    his cream face shows in its opening."""
    out = im.copy()
    cloth = {PAL["night"], PAL["blue"], PAL["sky"], PAL["deep"], PAL["dusk"]}
    is_cloth = lambda x, y: im.getpixel((x, y))[3] > 0 and im.getpixel((x, y)) != base.getpixel((x, y))
    for y in range(FH):
        for x in range(FW):
            p = im.getpixel((x, y))
            if is_cloth(x, y) and p[:3] in KMAP:
                out.putpixel((x, y), rgba(KMAP[p[:3]]))
    # the hem: in each column the cloth pixel above the bottom outline turns coral, the one above wine
    for x in range(FW):
        col = [y for y in range(FH) if im.getpixel((x, y))[3] > 0]
        if not col or col[-1] < 32:
            continue
        ys = [y for y in col if y >= col[-1] - 3 and im.getpixel((x, y))[:3] in cloth and is_cloth(x, y)]
        if len(ys) >= 1:
            out.putpixel((x, ys[-1]), rgba("coral" if x % 3 else "rose"))
        if len(ys) >= 2:
            out.putpixel((x, ys[-2]), rgba("wine"))
    if through:
        ant, face = parts
        for (x, y), c in ant.items():
            out.putpixel((x, y), c)
        for (x, y), c in face.items():
            if im.getpixel((x, y))[3] and im.getpixel((x, y))[:3] in (PAL["void"], PAL["ice"], PAL["cream"]):
                out.putpixel((x, y), c)
    return clip(out)


def kcloak(sheet: Image.Image, d: str) -> dict:
    ix = DIR_IX[d]
    r0 = WF.THROW_ROW[d] * FH
    base = sheet.crop((WF.THROW_COL * FW, r0, WF.THROW_COL * FW + FW, r0 + FH))
    parts = wick_parts(base, d)
    kc = lambda im, through=True: keeper_cloak(im, base, parts, through)
    on = [kc(cell(sheet, HOOD_ROWS["hood_on"] + ix, c), c >= 3) for c in range(6)]
    idle = [kc(cell(sheet, HOOD_ROWS["hood_idle"] + ix, c)) for c in range(4)]
    if d != "back":  # the blink: his eye closes for one frame (the Hood's blink darkened its glints)
        ey = [p for p, c in parts[1].items() if c[:3] == PAL["night"]]
        for (x, y) in ey:
            if idle[3].getpixel((x, y))[:3] == PAL["night"]:
                idle[3].putpixel((x, y), rgba("rose"))
    walk = [kc(cell(sheet, HOOD_ROWS["hood_walk"] + ix, c)) for c in range(4)]
    dash = []
    src = kc(cell(sheet, HOOD_ROWS["hood_idle"] + ix, 0))
    for i, k in enumerate((1, 2, 2, 1)):
        if d == "side":
            im = bend(src, k * 2)
            trail = [(8 - i, 26), (6 - i, 30), (9 - i, 33)]
        else:
            im = shifted(src, 0, k if d == "front" else -k, WF.HEAD_CUT)
            trail = [(12, 37 - i), (31, 37 - i)]
        im = hop(im, (0, 1, 2, 1)[i])
        dash.append(clip(specks(im, trail, "mauve")))
    return {"kcloak_on": (on, [60.0] * 6, False), "kcloak_idle": (idle, [220.0] * 4, True),
            "kcloak_walk": (walk, [90.0] * 4, True), "kcloak_dash": (dash, [40.0, 45.0, 45.0, 45.0], False)}


def anims(sheet: Image.Image) -> dict:
    lan = WF.lantern_sprite(sheet)
    out: dict = {}
    for d in DIRS:
        b = base_of(sheet, d)
        idle0 = cell(sheet, WF.IDLE_ROW[d], 0)
        a: dict = {}
        a["brace"] = (brace_frames(b, d), [110.0] * 4, True)
        a["hang"] = (hang_frames(b, d), [100.0] * 6, True)
        a["tumble"] = (tumble_frames(b, d), [80.0] * 4, True)
        idle_c, _ = chain_hold(b, d, 0)
        import wick_crawl  # FINALE3 CRAWL: the playable crawl's rows (crawl, rise; crawl_rest, crawl_try at the end)
        crawl_rows = wick_crawl.rows(b, base_of(sheet, "back"), d, idle_c)
        a["crawl"] = crawl_rows["crawl"]
        a["rise"] = crawl_rows["rise"]
        a["dragged"] = (hang_frames(b, d, drag=True), [80.0] * 4, True)
        import wick_wings  # the air rows' beating wings (2026-12-18); fly_frames above is the older version
        air = wick_wings.rows(b, d)
        a["fly"] = air["fly"]
        a["glide"] = air["glide"]
        a["catch_pip"] = (catch_frames(b, d), [180.0, 220.0, 220.0, 180.0], True)
        import wick_lash
        combat = wick_lash.rows(b, d)
        a.update({k: v for k, v in combat.items() if not k.startswith("parry")})
        fr, em = reunite_frames(b, d, lan, idle0)
        a["reunite"] = (fr, [260.0, 220.0, 220.0, 200.0, 240.0, 160.0, 220.0, 120.0], False, em)
        a["descend"] = air["descend"]
        a.update(kcloak(sheet, d))
        a.update({k: v for k, v in combat.items() if k.startswith("parry")})
        a["crawl_rest"] = crawl_rows["crawl_rest"]
        a["crawl_try"] = crawl_rows["crawl_try"]
        out[d] = a
    return out


def main() -> None:
    sheet = Image.open(PNG).convert("RGBA")
    old = sheet.crop((0, 0, sheet.width, KEEP_ROWS * FH))
    per = anims(old)
    names = list(per["side"].keys())
    rows_needed = KEEP_ROWS + len(names) * len(DIRS)
    new = Image.new("RGBA", (old.width, rows_needed * FH), CLEAR)
    new.paste(old, (0, 0))
    meta = json.loads(JSON.read_text())
    for k in list(meta["animations"].keys()):
        if k in names:
            del meta["animations"][k]
    row = KEEP_ROWS
    for name in names:
        dirs: dict = {}
        loop = per["side"][name][2]
        for d in DIRS:
            entry = per[d][name]
            frames, ms = entry[0], entry[1]
            emit = entry[3] if len(entry) > 3 else [[6.5, -4.5]] * len(frames)
            assert len(frames) <= old.width // FW, (name, len(frames))
            assert len(ms) == len(frames) == len(emit), (name, d)
            rects = []
            for i, fr in enumerate(frames):
                fr = clip(fr)
                bb = fr.getbbox()
                assert bb and bb[0] > 0 and bb[1] > 0 and bb[2] < FW and bb[3] < FH, (name, d, i, bb)
                new.paste(fr, (i * FW, row * FH))
                rects.append([i * FW, row * FH, FW, FH])
            dirs[d] = {"row": row, "frames": len(frames), "ms": ms, "rects": rects, "emit": emit}
            row += 1
        meta["animations"][name] = {"loop": loop, "frame": [FW, FH], "anchor": [AX, AY], "dirs": dirs}
    meta["sheet_size"] = [new.width, new.height]
    meta["notes"] = ("Includes idle, walk (hop), shoot, dash, throw, zip in front/back/side; hood_on / hood_idle / "
                     "hood_walk (tools/epic/creatures/wick_hood.py); the bare-handed rows, float and pickup_lantern "
                     "(wick_fists.py); the finale round 2 rows (wick_chain.py: chain kit, brace, hang, tumble, crawl, "
                     "rise, dragged, fly, glide, catch_pip, reunite, descend, kcloak_*) appended below them")
    allowed = {tuple(bytes.fromhex(v[1:])) for v in meta["palette"].values()}
    for y in range(KEEP_ROWS * FH, new.height):
        for x in range(new.width):
            p = new.getpixel((x, y))
            if p[3] > 0:
                assert p[:3] in allowed and p[3] == 255, (x, y, p)
    assert new.crop((0, 0, old.width, old.height)).tobytes() == old.tobytes()
    new.save(PNG)
    JSON.write_text(json.dumps(meta, indent=1) + "\n")
    print(f"wick_chain: sheet {new.width}x{new.height}, rows {KEEP_ROWS}-{row - 1} added ({len(names)} anims), old rows identical")


if __name__ == "__main__":
    main()
