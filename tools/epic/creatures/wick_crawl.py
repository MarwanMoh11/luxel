"""Wick crawling in the dark under the Bell (FINALE3 session CRAWL, 2026-12-18): his rows for the playable crawl.

Marwan (Dec 17): "the crawling animation looks awful tis like two ropes on the floor ... make it like a realistic crawl
where wick is moving every ounce of his body to reach the firefly". So he lies flat on his belly, his own head (cut
from his empty-handed pose, so the face, antennae and scarf stay his) raised off the floor, his body and folded wings
lying behind it, and every frame works the whole body: one arm reaches and plants, the head strains after it, the
shoulders drag the body over the hand while the legs shove behind, the wings twitch; then the other arm.

Rows (44 x 40, anchor (22, 36) = the middle of his chest on the floor; front / back / side, side faces right):
  crawl (8, loop)      the cycle: near arm reach, plant, drag, drag; far arm reach, plant, drag, drag. The body never
                       moves inside the frame: the game moves him by ADVANCE[i] px when frame i starts, and the planted
                       hand is drawn back by the same amount, so it stays put on the floor while he drags over it.
  crawl_rest (4, loop) spent: chin on the floor, both arms out, his whole back heaving
  crawl_try (7, once)  he pushes up on both arms, they shake, give, and he slams flat (the failed try to stand)
  rise (6, once)       prone -> up on his arms -> knees under him -> standing; last frame = chain_idle frame 0
`emit` per frame = the wrist the broken chain is fastened to (the game draws the chain trailing from it).
The chain itself is drawn in the game (luxel/finale/hollow/hollow_crawl_chain.gd), so it can lie and drag on the floor.

Called from wick_chain.py's anims() (which rebuilds every finale row); 20-colour Last Light palette only.
"""
from __future__ import annotations

from PIL import Image

import wick_fists as WF

FW, FH = WF.FW, WF.FH
AX, AY = 22, 36
CLEAR = WF.CLEAR
arm, crouch, shifted = WF.arm, WF.crouch, WF.shifted

# One cycle: (hand, phase). Phases: R reach (hand forward, lifted), P plant (on the floor, dust), D1 / D2 drag.
CYCLE = [("n", "R"), ("n", "P"), ("n", "D1"), ("n", "D2"), ("f", "R"), ("f", "P"), ("f", "D1"), ("f", "D2")]
ADVANCE = [0, 0, 2, 3, 0, 0, 2, 3]          # px he moves when each frame starts (10 px a cycle)
CRAWL_MS = [150.0, 110.0, 120.0, 140.0, 150.0, 110.0, 120.0, 140.0]


def rgba(n: str) -> tuple:
    return WF.PAL[n] + (255,)


def blank() -> Image.Image:
    return Image.new("RGBA", (FW, FH), CLEAR)


def crop_rows(im: Image.Image, y0: int, y1: int) -> Image.Image:
    """Only rows y0..y1-1 of `im` (the rest clear), in place."""
    out = blank()
    out.paste(im.crop((0, y0, FW, y1)), (0, y0))
    return out


def over(dst: Image.Image, src: Image.Image, dx: int = 0, dy: int = 0, behind: bool = False) -> Image.Image:
    """`src` drawn onto `dst` moved by (dx, dy); `behind` only fills empty pixels."""
    out = dst.copy()
    for y in range(FH):
        for x in range(FW):
            p = src.getpixel((x, y))
            if p[3] == 0:
                continue
            tx, ty = x + dx, y + dy
            if 0 <= tx < FW and 0 <= ty < FH and (not behind or out.getpixel((tx, ty))[3] == 0):
                out.putpixel((tx, ty), p)
    return out


def stretch_x(im: Image.Image, cx: int, k: float) -> Image.Image:
    """Nearest-pixel horizontal stretch about column cx (wings splayed wider)."""
    out = blank()
    for y in range(FH):
        for x in range(FW):
            sx = round(cx + (x - cx) / k)
            if 0 <= sx < FW:
                p = im.getpixel((sx, y))
                if p[3] > 0:
                    out.putpixel((x, y), p)
    return out


def outline(im: Image.Image) -> Image.Image:
    """A void edge round everything drawn, where air (so pasted parts read as one body)."""
    out = im.copy()
    for y in range(FH):
        for x in range(FW):
            if im.getpixel((x, y))[3] == 0:
                continue
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if 0 <= nx < FW and 0 <= ny < FH and im.getpixel((nx, ny))[3] == 0:
                    out.putpixel((nx, ny), rgba("void"))
    return out


def px(im: Image.Image, pts: list, col: str, only_air: bool = True) -> Image.Image:
    out = im.copy()
    for (x, y) in pts:
        if 0 < x < FW - 1 and 0 < y < FH - 1 and (not only_air or out.getpixel((x, y))[3] == 0):
            out.putpixel((x, y), rgba(col))
    return out


def leg(im: Image.Image, hip: tuple, toe: tuple) -> Image.Image:
    """A small moth leg under / behind the body (2 px, plum over dusk), its foot dark on the floor."""
    add: dict = {}
    for (x, y) in WF._line(hip[0], hip[1], toe[0], toe[1]):
        add[(x, y)] = "wine"
        add.setdefault((x, y + 1), "plum")
    add[toe] = "night"
    add[(toe[0] + (1 if toe[0] >= hip[0] else -1), toe[1])] = "night"
    out = im.copy()
    for (x, y), c in add.items():
        if 0 < x < FW - 1 and 0 < y < FH - 1 and out.getpixel((x, y))[3] == 0:
            out.putpixel((x, y), rgba(c))
    return out


def dust(im: Image.Image, at: tuple, n: int, away: int = -1) -> Image.Image:
    """A few specks kicked up off the floor at `at` (stone, one mauve), spreading `away`."""
    pts = [(at[0] + away * 1, at[1] - 1), (at[0] + away * 2, at[1] - 2), (at[0] + away * 3, at[1]),
           (at[0], at[1] - 3), (at[0] + away * 4, at[1] - 2)][:n]
    out = px(im, pts[:-1] if n > 1 else pts, "stone")
    return px(out, pts[-1:], "mauve") if n > 1 else out


# -------------------------------------------------------------------------------------------- his painted body
def paint(mask: set, spots: list, tips: set = frozenset(), base: Image.Image | None = None) -> Image.Image:
    """His body / wings from a pixel mask, shaded as his standing sprite is: a rose lit top edge (apricot at the wing
    tips), wine flesh, plum below the fold, a dusk underside, a coral eye spot with a dark pupil and a cream glint on
    each wing, then a void outline. Drawn under `base` (only into air)."""
    im = blank() if base is None else base.copy()
    ys = [y for (_, y) in mask]
    if not ys:
        return im
    lo, hi = min(ys), max(ys)
    for (x, y) in mask:
        if not (0 < x < FW - 1 and 0 < y < FH - 1) or im.getpixel((x, y))[3] > 0:
            continue
        up, down = (x, y - 1) in mask, (x, y + 1) in mask
        k = (y - lo) / max(1, hi - lo)
        c = "wine"
        if not up:
            c = "apricot" if x in tips else "rose"
        elif not down:
            c = "dusk"
        elif k > 0.72:
            c = "plum"
        elif not (x - 1, y) in mask or not (x + 1, y) in mask:
            c = "coral" if x in tips else "plum"
        im.putpixel((x, y), rgba(c))
    for (cx, cy) in spots:
        ring = [(cx - 1, cy - 1), (cx, cy - 1), (cx + 1, cy - 1), (cx - 1, cy), (cx + 1, cy), (cx - 1, cy + 1),
                (cx, cy + 1), (cx + 1, cy + 1)]
        for q in ring:
            if q in mask:
                im.putpixel(q, rgba("coral"))
        if (cx, cy) in mask:
            im.putpixel((cx, cy), rgba("void"))
        if (cx - 1, cy - 1) in mask:
            im.putpixel((cx - 1, cy - 1), rgba("cream"))
        if (cx, cy + 1) in mask:
            im.putpixel((cx, cy + 1), rgba("apricot"))
    return outline(im)


def ellipse(cx: float, cy: float, rx: float, ry: float) -> set:
    out = set()
    for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
        for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
            if ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1.0:
                out.add((x, y))
    return out


def front_wings(spread: int, dy: int) -> Image.Image:
    m, sp, tp = wing_lobes(22, 24 + dy, spread, 5.0)
    im = paint(m, sp, tp)
    for side in (-1, 1):  # where each wing folds under the hump: a plum crease
        x = 22 + side * (6 + spread)
        for y in range(22 + dy, 29 + dy):
            if (x, y) in m and im.getpixel((x, y))[:3] == WF.PAL["wine"]:
                im.putpixel((x, y), rgba("plum"))
    return im


def back_wings(spread: int, dy: int) -> Image.Image:
    m, sp, tp = wing_lobes(22, 31 + dy, spread, 5.0, 6.0, 7)
    im = paint(m, [], tp)
    for (cx, cy) in sp:  # his big eye spots, as on his standing back: a coral ring, a dark pupil, a gold glint
        for (x, y) in ellipse(cx + 0.5, cy + 0.5, 2.6, 2.1):
            if (x, y) in m:
                im.putpixel((x, y), rgba("coral"))
        for q, c in (((cx, cy), "void"), ((cx + 1, cy), "void"), ((cx, cy + 1), "apricot"), ((cx + 1, cy + 1), "apricot"),
                     ((cx, cy - 1), "cream")):
            im.putpixel(q, rgba(c))
    return im


# ------------------------------------------------------------------------------------------------------ side view
def side_body(b: Image.Image, lift: int, stretch: int, wing: int) -> Image.Image:
    """His body lying along the floor behind the raised head, a teardrop from the tail (x 6) to the shoulders under
    the head; the folded wing on top of it with its eye spot. `lift` raises the shoulders (a breath, a push),
    `stretch` pulls the tail 1 px longer as he drags, `wing` lifts the wing's trailing edge (a twitch)."""
    mask = set()
    tail = 6 - stretch
    for x in range(tail, 30):
        u = (x - tail) / (24 - tail)                       # 0 at the tail, 1 at the shoulders
        top = round(34 - 6.5 * min(1.0, u) ** 0.6) - (lift if x > 16 else 0)
        if x > 24:
            top = 27 - lift + (x - 24) // 2
        for y in range(top, 36):
            mask.add((x, y))
    if wing:
        for x in range(tail + 3, tail + 8):
            mask.add((x, 31 - (x - tail - 3) // 2))
    tips = {x for x in range(tail, tail + 4)}
    im = paint(mask, [(15, 31 - (1 if lift else 0))], tips)
    # the wing's fold: a plum line from the tail up into the shoulder, the wing above it
    for x in range(tail + 3, 22):
        y = 34 - (x - tail - 3) // 5
        if (x, y) in mask and im.getpixel((x, y))[:3] == WF.PAL["wine"]:
            im.putpixel((x, y), rgba("plum"))
    return im


def wing_lobes(cx: int, cy: int, spread: int, ry: float, rx: float = 7.5, off: int = 9) -> tuple:
    """Two wing lobes either side of his back and the hump between them (front / back views)."""
    left = ellipse(cx - off - spread, cy, rx, ry)
    right = ellipse(cx + off + spread, cy, rx, ry)
    hump = ellipse(cx, cy - 1, 7.5, ry + 1.0)
    mask = left | right | hump
    xs = [x for (x, _) in mask]
    tips = {x for x in xs if x <= min(xs) + 2 or x >= max(xs) - 2}
    spots = [(cx - off - 1 - spread, cy), (cx + off + 1 + spread, cy)]
    return mask, spots, tips


def side_head(b: Image.Image, dx: int, dy: int) -> Image.Image:
    return over(blank(), crop_rows(b, 13, 29), dx, dy)


def side_frame(b: Image.Image, hand: str, phase: str, adv_done: int) -> tuple:
    """One crawl frame, side view. `adv_done` = px the body has moved since the reaching hand was planted."""
    # The whole body works: on the reach the head strains up and forward and the body bunches up behind it (the tail
    # drawn in 2); on the drag the shoulders heave up over the planted hand, the body is hauled out long (the tail
    # left behind 2) and the head drops, chin over the floor; the legs shove; the wing twitches with the effort.
    head_up = {"R": 3, "P": 2, "D1": 0, "D2": -1}[phase]
    head_fw = {"R": 2, "P": 2, "D1": 1, "D2": 0}[phase]
    legs_out = phase in ("D1", "D2")
    lift = {"R": 0, "P": 1, "D1": 2, "D2": 1}[phase]
    stretch = {"R": -2, "P": -1, "D1": 1, "D2": 2}[phase]
    im = side_body(b, lift, stretch, 1 if phase in ("R", "D1") else 0)
    # far leg, then near leg: tucked under the hips while he reaches, shoving out behind while he drags
    if legs_out:
        im = leg(im, (6 - stretch, 33), (1 if phase == "D2" else 3, 35))
        im = leg(im, (8 - stretch, 34), (2 if phase == "D2" else 5, 36))
    else:
        im = leg(im, (8 - stretch, 33), (9, 35))
        im = leg(im, (10 - stretch, 34), (11, 36))
    im = over(im, side_head(b, 8 + head_fw, 7 - head_up))
    # the arms. Planted spot (frame x when planted): 40; the hand slides back by the body's advance since.
    sh_near, sh_far = (31 + head_fw, 33 - head_up // 2), (29 + head_fw, 32 - head_up // 2)
    reach_x = 41
    if hand == "n":
        near = (reach_x + 1, 30) if phase == "R" else (reach_x - adv_done, 35)
        far = (33 - 0, 35)                                     # the other hand under the chest, braced
    else:
        far = (reach_x, 29) if phase == "R" else (reach_x - 1 - adv_done, 34)
        near = (34, 36)
    im = arm(im, sh_far, far, behind=True, fist=3, near=False)
    im = arm(im, sh_near, near, fist=3)
    if phase == "P":
        im = dust(im, ((near if hand == "n" else far)[0] + 2, 36), 3, 1)
    if phase == "D2":
        im = dust(im, (2, 36), 3, -1)
    return im, [float(near[0] - AX), float(near[1] - AY)]


# ----------------------------------------------------------------------------------------------- front / back views
def front_frame(b: Image.Image, back_b: Image.Image, hand: str, phase: str, adv_done: int) -> tuple:
    """Toward the camera: his face low over the floor, his back and splayed wings (eye spots) rising behind it,
    arms reaching down on either side. Planting a hand at y 37; the body drags down over it."""
    head_up = {"R": 2, "P": 1, "D1": 0, "D2": -1}[phase]
    im = front_wings(1 if phase in ("D1", "D2") else 0, -(1 if phase == "D2" else 0))  # his back, seen past his head
    im = over(im, crop_rows(b, 13, 29), 0, 8 - head_up)
    sa, sb = (12, 33 - head_up), (31, 33 - head_up)
    plant_y = 37
    if hand == "n":  # screen-left hand reaches
        la = (8, plant_y - 2) if phase == "R" else (8, plant_y - adv_done)
        rb = (33, 35)
    else:
        rb = (36, plant_y - 2) if phase == "R" else (36, plant_y - adv_done)
        la = (11, 35)
    if phase in ("D1", "D2"):  # the dragging hand is pulled back up under the body as he slides over it
        if hand == "n":
            la = (9, 37 - adv_done)
        else:
            rb = (35, 37 - adv_done)
    im = arm(im, sa, la, fist=3)
    im = arm(im, sb, rb, fist=3)
    if phase == "P":
        im = dust(im, ((la if hand == "n" else rb)[0], 38), 2, -1 if hand == "n" else 1)
    return im, [float(la[0] - AX), float(la[1] - AY)]


def back_frame(b: Image.Image, hand: str, phase: str, adv_done: int) -> tuple:
    """Away from the camera: his wings and their eye spots nearest us, his head low beyond them, arms reaching up past
    it on either side, little legs shoving behind."""
    head_up = {"R": 1, "P": 0, "D1": 0, "D2": -1}[phase]
    head = crop_rows(b, 13, 24)
    im = over(blank(), head, 0, 2 - head_up)
    im = over(im, back_wings(1 if phase in ("D1", "D2") else 0, 1 if phase == "D2" else 0), 0, 0)
    legs_out = phase in ("D1", "D2")
    for hip, toe in (((18, 35), (16 if legs_out else 18, 38 if legs_out else 37)),
                     ((26, 35), (28 if legs_out else 26, 38 if legs_out else 37))):
        im = leg(im, hip, toe)
    sa, sb = (13, 27), (31, 27)
    top = 14
    if hand == "n":
        la = (10, top - 1) if phase == "R" else (10, top + adv_done)
        rb = (33, 26)
    else:
        rb = (34, top - 1) if phase == "R" else (34, top + adv_done)
        la = (11, 26)
    im = arm(im, sa, la, fist=3)
    im = arm(im, sb, rb, fist=3)
    if phase == "P":
        im = dust(im, ((la if hand == "n" else rb)[0], top + 1), 2, -1 if hand == "n" else 1)
    return im, [float(rb[0] - AX), float(rb[1] - AY)]


def crawl(b: Image.Image, back_b: Image.Image, d: str) -> tuple:
    frames, emit = [], []
    since = 0
    for i, (hand, phase) in enumerate(CYCLE):
        since = 0 if phase in ("R", "P") else since + ADVANCE[i]
        if d == "side":
            f, e = side_frame(b, hand, phase, since)
        elif d == "front":
            f, e = front_frame(b, back_b, hand, phase, since)
        else:
            f, e = back_frame(b, hand, phase, since)
        frames.append(f)
        emit.append(e)
    return frames, list(CRAWL_MS), True, emit


def rest(b: Image.Image, back_b: Image.Image, d: str) -> tuple:
    """Spent: chin down, both hands flat out in front, the back heaving (up 1 on the in-breath)."""
    frames, emit = [], []
    for i, breath in enumerate((0, 1, 1, 0)):
        if d == "side":
            im = side_body(b, breath, 0, 0)
            im = leg(im, (7, 33), (4, 35))
            im = leg(im, (9, 34), (6, 36))
            im = over(im, side_head(b, 9, 8 + (1 if i == 0 else 0)))
            im = arm(im, (30, 34), (36, 36), behind=True, fist=3, near=False)
            im = arm(im, (32, 34), (39, 36), fist=3)
            e = (39, 36)
        elif d == "front":
            im = front_wings(0, 1 - breath)
            im = over(im, crop_rows(b, 13, 29), 0, 9)
            im = arm(im, (12, 34), (7, 37), fist=3)
            im = arm(im, (31, 34), (37, 37), fist=3)
            e = (7, 37)
        else:
            im = over(blank(), crop_rows(b, 13, 24), 0, 3)
            im = over(im, back_wings(0, -breath), 0, 0)
            im = leg(im, (18, 35), (17, 37))
            im = leg(im, (26, 35), (27, 37))
            im = arm(im, (13, 28), (9, 19), fist=3)
            im = arm(im, (31, 28), (35, 19), fist=3)
            e = (35, 19)
        frames.append(im)
        emit.append([float(e[0] - AX), float(e[1] - AY)])
    return frames, [420.0, 300.0, 380.0, 340.0], True, emit


def lift_front(im: Image.Image, n: int, cut: int) -> Image.Image:
    """Pixels right of column `cut` (his chest and head) raised n rows: pushing up on his arms (side view)."""
    out = blank()
    for y in range(FH):
        for x in range(FW):
            p = im.getpixel((x, y))
            if p[3] == 0:
                continue
            k = 0 if x < cut else round(n * min(1.0, (x - cut + 1) / 6.0))
            if 0 <= y - k < FH:
                out.putpixel((x, y - k), p)
    return out


def try_frames(b: Image.Image, back_b: Image.Image, d: str, rest0: Image.Image) -> tuple:
    """Push up (0, 2, 4, 5 px), shake at the top (the arms trembling), give, slam flat with dust."""
    frames, emit = [], []
    plan = [(2, 0), (4, 0), (5, 1), (5, -1), (3, 0), (0, 0), (-1, 0)]
    for (up, jit) in plan:
        if d == "side":
            im = side_body(b, 0, 0, 0)
            im = leg(im, (7, 33), (8, 35))
            im = leg(im, (9, 34), (10, 36))
            im = over(im, side_head(b, 8, 7))
            im = lift_front(im, max(0, up), 14)
            sh = (31, 33 - max(0, up))
            im = arm(im, (sh[0] - 2, sh[1] - 1), (33 + jit, 36), behind=True, fist=3, near=False)
            im = arm(im, sh, (35 + jit, 36), fist=3)
            if up < 0:
                im = dust(im, (40, 36), 4, 1)
                im = dust(im, (3, 36), 3, -1)
            e = (35 + jit, 36)
        elif d == "front":
            im = front_wings(0, -max(0, up) // 2)
            im = over(im, crop_rows(b, 13, 29), jit, 8 - max(0, up))
            im = arm(im, (12, 33 - max(0, up)), (9 - jit, 37), fist=3)
            im = arm(im, (31, 33 - max(0, up)), (35 + jit, 37), fist=3)
            if up < 0:
                im = dust(im, (6, 38), 3, -1)
                im = dust(im, (38, 38), 3, 1)
            e = (9 - jit, 37)
        else:
            im = over(blank(), crop_rows(b, 13, 24), jit, 2 - max(0, up))
            im = over(im, back_wings(0, -max(0, up) // 2), 0, 0)
            im = leg(im, (18, 35), (17, 37))
            im = leg(im, (26, 35), (27, 37))
            im = arm(im, (13, 27 - max(0, up) // 2), (10 - jit, 31), fist=3)
            im = arm(im, (31, 27 - max(0, up) // 2), (34 + jit, 31), fist=3)
            e = (34 + jit, 31)
        frames.append(im)
        emit.append([float(e[0] - AX), float(e[1] - AY)])
    frames[-1] = rest0
    return frames, [140.0, 140.0, 120.0, 90.0, 90.0, 70.0, 260.0], False, emit


def rise(b: Image.Image, back_b: Image.Image, d: str, idle_c: Image.Image, rest0: Image.Image) -> tuple:
    """From the floor: up on his arms, a knee under him, kneeling (the chain hand on the floor), crouched, standing."""
    frames, emit = [rest0], []
    emit.append([0.0, 0.0])
    if d == "side":
        im = side_body(b, 0, 0, 0)
        im = over(im, side_head(b, 8, 7))
        im = lift_front(im, 5, 14)
        im = leg(im, (8, 33), (12, 36))
        im = arm(im, (31, 28), (35, 36), fist=3)
        frames.append(im)
        emit.append([13.0, 0.0])
    else:
        frames.append(rest0)
        emit.append([0.0, 0.0])
    for (dn, lean) in ((5, 4), (3, 2), (1, 1)):
        im = crouch(b, dn)
        if d == "side":
            im = WF.lean(im, lean)
            im = arm(im, (WF.SIDE_SH[0] + lean, WF.SIDE_SH[1] + dn), (31 + lean, 36 - (2 - min(2, dn // 2))), fist=3)
            e = (31 + lean, 35)
        elif d == "front":
            im = arm(im, (WF.FRONT_SH["a"][0], WF.FRONT_SH["a"][1] + dn // 2), (11, 36 - (5 - dn)), fist=3)
            im = arm(im, (WF.FRONT_SH["b"][0], WF.FRONT_SH["b"][1] + dn // 2), (33, 36 - (5 - dn)), fist=3)
            e = (11, 36 - (5 - dn))
        else:
            im = arm(im, (WF.BACK_SH["a"][0], WF.BACK_SH["a"][1] + dn // 2), (11, 33), fist=3)
            im = arm(im, (WF.BACK_SH["b"][0], WF.BACK_SH["b"][1] + dn // 2), (33, 33), fist=3)
            e = (33, 33)
        frames.append(im)
        emit.append([float(e[0] - AX), float(e[1] - AY)])
    frames.append(idle_c)
    emit.append([6.5, -4.5])
    emit[0] = emit[1] if d != "side" else [17.0, 0.0]
    return frames, [200.0, 180.0, 170.0, 160.0, 160.0, 240.0], False, emit


def rows(b: Image.Image, back_b: Image.Image, d: str, idle_c: Image.Image) -> dict:
    """name -> (frames, ms, loop, emit) for direction d. `b` = his empty-handed pose in this direction, `back_b` the
    back view's (the front view shows his back past his head), `idle_c` = chain_idle frame 0 (rise ends on it)."""
    r = rest(b, back_b, d)
    out = {"crawl": crawl(b, back_b, d), "crawl_rest": r}
    out["crawl_try"] = try_frames(b, back_b, d, r[0][0])
    out["rise"] = rise(b, back_b, d, idle_c, r[0][0])
    return out
