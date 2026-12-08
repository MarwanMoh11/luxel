"""Bell Isle beacon (D5_BEACON, 2026-12-05): the island's lighthouse-brazier for the lost light.

Marwan: the old beacon "looks so cheap"; make a monument where Wick sets his lantern and the beacon catches.
A stepped dark plinth, a stone pillar with a fuse groove up its face, an iron cradle hook at the foot (where the
lantern hangs), a brass-banded brazier bowl and a bell-shaped iron cage crown. Keeper colours (void, night, dusk,
plum, wine, mauve) with a cool moon rim on the left; the only warm pixels are the fire and what it lights.

Writes luxel/art/props/beacon_bell.png (one row of frames) and beacon_bell.json (frame names, size, anchor).
Run:  uv run --no-project --with pillow python tools/epic/themes/props/beacon_bell.py
"""
from __future__ import annotations

import json
import math
import os
import random
from pathlib import Path

from PIL import Image

from beacon_fire import fire

ROOT = Path(__file__).resolve().parents[4]
OUT_PNG = ROOT / "luxel/art/props/beacon_bell.png"
OUT_JSON = ROOT / "luxel/art/props/beacon_bell.json"
PREVIEW = ROOT / "docs/fullgame/compete/work/v20b_beacon"

HEX = {
    "void": "0d0b1e", "night": "211a3b", "dusk": "3d2c5c", "plum": "6a3d6f", "wine": "a0466a",
    "coral": "e2725b", "apricot": "f5a96a", "gold": "ffd98c", "cream": "fff4dc", "pine": "1d3d4c",
    "teal": "2b6b68", "jade": "4c9e78", "lime": "a3cf7d", "deep": "263873", "blue": "3e6db0",
    "sky": "78a9da", "ice": "c7e5ef", "mauve": "8a6e91", "stone": "c2a7ae", "rose": "ec9fa8",
}
PAL = {k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) + (255,) for k, v in HEX.items()}

OLD_FOOT = bool(os.environ.get("BEACON_OLD_FOOT"))  # the first cut's foot (outlined, no overlay): before images only
W, H = 56, 120
AX, AY = 28, 114         # anchor: the beacon's ground point (its pos); D10: 32 px taller for the crown burst

# Key heights (relative to the anchor, y up is negative).
PILLAR_TOP = -37
PILLAR_BOT = -13
GROOVE_TOP = -36
GROOVE_BOT = -24
NICHE_TOP = -23
NICHE_BOT = -14
BOWL_TOP = -44
CAGE_TOP = -61
CRADLE_Y = -17           # the lantern seats here, in the niche (code: CRADLE)


class Frame:
    def __init__(self) -> None:
        self.img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        self.px = self.img.load()

    def put(self, x: int, y: int, c: str) -> None:
        X, Y = AX + x, AY + y
        if 0 <= X < W and 0 <= Y < H:
            self.px[X, Y] = PAL[c]

    def get(self, x: int, y: int):
        X, Y = AX + x, AY + y
        if 0 <= X < W and 0 <= Y < H:
            return self.px[X, Y]
        return (0, 0, 0, 0)

    def rect(self, x0: int, y0: int, x1: int, y1: int, c: str) -> None:
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.put(x, y, c)

    def outline(self) -> None:
        """1 px void outline round every opaque pixel (the cast's dark edge)."""
        src = self.img.copy().load()
        for Y in range(H):
            for X in range(W):
                if src[X, Y][3] != 0 or (Y >= AY and not OLD_FOOT):
                    continue  # no outline on the floor under the bottom course: the ground's own shadow meets it
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = X + dx, Y + dy
                    if 0 <= nx < W and 0 <= ny < H and src[nx, ny][3] != 0 and src[nx, ny] != PAL["void"]:
                        self.px[X, Y] = PAL["void"]
                        break


def tier(f: Frame, x0: int, x1: int, y0: int, y1: int, warm: bool) -> None:
    """A stepped plinth course: lit top lip, body, a shadowed right end, mortar joints."""
    f.rect(x0, y0, x1, y1, "dusk")
    for x in range(x0, x1 + 1):
        f.put(x, y0, "mauve" if x < (x0 + x1) // 2 + 2 else "plum")
        f.put(x, y1, "night")
    for y in range(y0 + 1, y1 + 1):
        f.put(x1, y, "night")
        f.put(x1 - 1, y, "night" if y > y0 + 1 else "dusk")
        f.put(x0, y, "blue" if y < y1 else "deep")          # cool moon rim, left
    span = x1 - x0
    for k, jx in enumerate(range(x0 + 6, x1 - 2, 8)):
        f.put(jx + (k % 2) * 2, y0 + 2 if y1 - y0 >= 3 else y0 + 1, "night")
    if warm:                                                     # firelight from above on the top lip
        for x in range(x0 + 2, x0 + span // 2 + 2):
            if (x + y0) % 3 != 0:
                f.put(x, y0, "rose")


def pillar(f: Frame, warm: bool) -> None:
    x0, x1 = -6, 5
    f.rect(x0, PILLAR_TOP, x1, PILLAR_BOT, "dusk")
    for y in range(PILLAR_TOP, PILLAR_BOT + 1):
        f.put(x0, y, "blue")
        f.put(x0 + 1, y, "mauve")
        f.put(x1, y, "night")
        f.put(x1 - 1, y, "night")
        f.put(x1 - 2, y, "plum" if (y // 2) % 3 == 0 else "dusk")
    # stone courses: a mortar line every 8 px, staggered joints
    for i, y in enumerate(range(PILLAR_BOT - 7, PILLAR_TOP, -8)):
        for x in range(x0 + 1, x1):
            f.put(x, y, "night")
        jx = -4 if i % 2 == 0 else 3
        f.put(jx, y - 4, "night")
        f.put(jx, y - 3, "night")
    # brass bands (dark brass: wine, plum shadow; warm when lit)
    for by in (PILLAR_TOP + 1, -26):
        for x in range(x0 - 1, x1 + 2):
            f.put(x, by, "wine" if x < 2 else "plum")
            f.put(x, by + 1, "plum" if x < 2 else "night")
        if warm:
            for x in range(x0, 1):
                f.put(x, by, "coral")
            f.put(x0, by, "apricot")
    # the fuse groove up the face: the channel the flame climbs (code lights it)
    for y in range(GROOVE_TOP, GROOVE_BOT + 1):
        f.put(-1, y, "void")
        f.put(0, y, "night")
    for y in range(GROOVE_TOP, GROOVE_BOT + 1, 5):            # little iron staples holding the wick cord
        f.put(-2, y, "mauve")
        f.put(1, y, "plum")
    if warm:
        for y in range(GROOVE_TOP, GROOVE_BOT + 1):
            f.put(-1, y, "wine")
            f.put(0, y, "coral" if y % 4 else "apricot")



def bowl_and_cage(f: Frame, warm: bool) -> None:
    # brazier bowl: wide lip tapering into the pillar head
    rows = [(-11, 10), (-11, 10), (-10, 9), (-9, 8), (-8, 7), (-7, 6)]
    for i, (a, b) in enumerate(rows):
        y = BOWL_TOP + i
        for x in range(a, b + 1):
            c = "dusk"
            if i == 0:
                c = "mauve" if x < 2 else "plum"
            elif i == 1:
                c = "wine" if x < 3 else "plum"
            elif x >= b - 2:
                c = "night"
            elif x <= a + 1:
                c = "blue" if i < 4 else "deep"
            f.put(x, y, c)
    if warm:
        for x in range(-9, 9):
            f.put(x, BOWL_TOP, "apricot" if -6 <= x <= 5 else "coral")
            if -8 <= x <= 7 and x % 2 == 0:
                f.put(x, BOWL_TOP + 1, "coral")
    # cage ribs: two back ribs (dimmer, behind the fire) and two front ribs; they bow out and meet at the cap
    for rib in RIBS:
        for (x, y) in rib["pts"]:
            f.put(x, y, "night" if rib["back"] else "void")
    for rib in RIBS:
        if rib["back"]:
            continue
        for (x, y) in rib["pts"]:
            f.put(x, y, "plum")
            if warm:
                f.put(x + (1 if x < 0 else -1), y, "coral" if y > -55 else "wine")
    # bell cap over the cage, finial ring
    cap = [(-61, -2, 1), (-62, -3, 2), (-63, -3, 2), (-64, -2, 1), (-65, -1, 0)]
    for (y, a, b) in cap:
        for x in range(a, b + 1):
            f.put(x, y, "mauve" if x < 0 else ("plum" if x < 2 else "night"))
    f.put(-3, -61, "blue")
    for (x, y) in ((-1, -67), (0, -67), (-2, -66), (1, -66), (-1, -68), (0, -68)):
        f.put(x, y, "mauve" if x < 0 else "plum")
    f.put(-1, -66, "void")
    f.put(0, -66, "void")
    if warm:
        f.put(-2, -60, "coral")
        f.put(1, -60, "wine")


def _rib(x_base: int, x_bulge: float, back: bool) -> dict:
    pts = []
    n = BOWL_TOP - 1 - CAGE_TOP
    for i in range(n + 1):
        t = i / n
        y = BOWL_TOP - 1 - i
        x = round((1 - t) * x_base + t * (0 if x_base < 0 else -1) + math.sin(t * math.pi) * x_bulge)
        pts.append((x, y))
    return {"pts": pts, "back": back}


RIBS = [
    _rib(-9, -2.5, False), _rib(8, 2.5, False),
    _rib(-4, -1.0, True), _rib(3, 1.0, True),
]
FRONT_RIB_PX = {p for r in RIBS if not r["back"] for p in r["pts"]}


def cradle(f: Frame, warm: bool) -> None:
    """The cradle: an arched niche cut into the pillar's foot with an iron hook hanging in it. The lantern seats
    here; once the beacon burns, a pilot flame stays in the niche (code draws it)."""
    top, bot = NICHE_TOP, NICHE_BOT
    for y in range(top, bot + 1):
        a, b = -4, 3
        if y == top:
            a, b = -2, 1
        elif y == top + 1:
            a, b = -3, 2
        for x in range(a, b + 1):
            f.put(x, y, "void")
        f.put(a - 1, y, "mauve" if y > top else "plum")     # cut stone edge, lit side
        f.put(b + 1, y, "night")
    for x in range(-5, 5):                                    # the sill
        f.put(x, bot + 1, "stone" if x < -1 else ("mauve" if x < 2 else "plum"))
        f.put(x, bot + 2, "night")
    # the hook: a short rod from the arch's crown and a curl that opens forward
    f.put(-1, top + 1, "mauve")
    f.put(-1, top + 2, "mauve")
    f.put(-1, top + 3, "plum")
    f.put(-2, top + 4, "mauve")
    f.put(-1, top + 5, "plum")
    f.put(0, top + 4, "plum")
    if warm:                                                  # the niche keeps the fire's first light
        for y in range(top + 2, bot + 1):
            for x in range(-3, 3):
                if f.get(x, y) == PAL["void"]:
                    f.put(x, y, "wine" if y > bot - 3 else ("plum" if (x + y) % 2 else "dusk"))
        f.put(-1, top + 1, "apricot")
        f.put(-1, top + 2, "coral")
        for x in range(-5, -1):
            f.put(x, bot + 1, "rose")


def ragged_foot(f: Frame) -> None:
    """The bottom course's last row is not a ruler line: chipped corners, a few worn pixels, uneven dark."""
    rnd = random.Random(5)
    for x in range(-18, 18):
        r = rnd.random()
        if x in (-18, 17) or (r < 0.12 and -16 < x < 15):
            f.px[AX + x, AY - 1] = (0, 0, 0, 0)          # chipped: the ground shows
        elif r < 0.45:
            f.put(x, -1, "dusk")
    for x in (-18, 17):
        f.put(x, -2, "night")


def foot_overlay(kind: str) -> Frame:
    """Ground pixels drawn over the plinth's front foot: turf blades on lawn, pebbles and moss on paving."""
    f = Frame()
    rnd = random.Random(11 if kind == "turf" else 23)
    xs = [-17, -14, -11, -8, -4, -1, 2, 6, 9, 12, 15] if kind == "turf" else [-17, -13, -9, -4, 1, 6, 11, 15]
    for x in xs:
        x += rnd.randint(-1, 1)
        if kind == "turf":
            hgt = rnd.choice((1, 2, 2, 3))
            for k in range(hgt):
                f.put(x, -k, ("teal", "jade", "lime")[min(k, 2)] if rnd.random() > 0.2 else "pine")
            if rnd.random() < 0.5:
                f.put(x + 1, 0, "teal")
                f.put(x + 1, -1, "jade")
        else:
            if rnd.random() < 0.6:
                f.put(x, 0, "mauve")
                f.put(x + 1, 0, "dusk")
                if rnd.random() < 0.4:
                    f.put(x, -1, "stone")
            else:
                f.put(x, 0, "teal")
                f.put(x, -1, "pine")
                f.put(x + 1, 0, "pine")
    return f


def body(warm: bool) -> Frame:
    f = Frame()
    tier(f, -18, 17, -4, -1, warm)
    tier(f, -14, 13, -8, -5, warm)
    tier(f, -10, 9, -12, -9, warm)
    pillar(f, warm)
    bowl_and_cage(f, warm)
    cradle(f, warm)
    f.outline()
    if not OLD_FOOT:
        ragged_foot(f)   # after the outline, so a chip shows the ground instead of a dark dot
    return f


def ember(k: int) -> Frame:
    """Unlit: a last cold ember in the bowl, breathing slowly (4 frames)."""
    f = Frame()
    y = BOWL_TOP - 1
    glow = [("wine", "plum", "plum"), ("coral", "wine", "plum"), ("wine", "wine", "plum"), ("plum", "wine", "dusk")][k]
    f.put(-1, y, glow[0])
    f.put(0, y, glow[1])
    f.put(-2, y, glow[2])
    f.put(1, y, "dusk")
    return f


# --- D10 BEACON (2026-12-07): the staged lighting. Marwan: "the beacon light up is very cheap just three drawn lines
# do an expensive cutscene or animation". Drawn frames for each stage: the flame catching in the cradle, the stone
# warming course by course as it climbs, the climbing flame's head, the crown bursting out of the cage, and the third
# beacon's great flame. The old frames are unchanged (only the canvas grew 32 px upward for the burst).

CLIMB_ROWS = (-23, -27, -37, -46)   # body_climb_k: rows at and below these take the lit body (the warmth climbs)


def climb_body(lit: Frame, unlit: Frame, row: int) -> Frame:
    f = Frame()
    f.img = unlit.img.copy()
    f.px = f.img.load()
    for Y in range(H):
        if Y - AY >= row:
            for X in range(W):
                f.px[X, Y] = lit.px[X, Y]
    return f


def _paste(f: Frame, pts: dict, skip=None) -> Frame:
    for (x, y), c in pts.items():
        if skip is None or not skip(x, y):
            f.put(x, y, c)
    return f


def _in_niche(x: int, y: int) -> bool:
    if y < NICHE_TOP or y > NICHE_BOT:
        return False
    a, b = (-2, 1) if y == NICHE_TOP else ((-3, 2) if y == NICHE_TOP + 1 else (-4, 3))
    return a <= x <= b


# V20B BEACONFIX (2026-12-08): every flame frame is keyed fire from beacon_fire.py (tongues that rise, pinch and let
# go, a breathing core, embers rising off it), one loop phase per frame, so the frames follow on. Masks: the front
# cage ribs stay in front of the fire (but not in the burst's first frames) and the cap over the cage stays in front.
FIRE_N = 12        # the steady burn's loop (12 fps in game: one second)
GREAT_N = 12       # the third beacon's great flame loop
KINDLE_N = 6
PILOT_N = 6
CAP_PX: set = set()


BODY_PX: set = set()
MOUTH = 7.5        # the bowl's mouth: the fire's base never runs wider than this (R2)
LIP = 10.5         # the lip's ends, where small licks wrap over it
FIRE_BASE = BOWL_TOP + 1   # the fire stands IN the bowl: its base is under the lip, which is drawn over it


def _behind_cage(x: int, y: int) -> bool:
    """Front ribs and the cap stay in front of the fire; so does the bowl itself (lip and below), so the fire reads
    as burning inside it, with no straight cut of its own."""
    return (x, y) in FRONT_RIB_PX or (x, y) in CAP_PX or (y >= BOWL_TOP and (x, y) in BODY_PX)


def _in_bowl_only(x: int, y: int) -> bool:
    return y >= BOWL_TOP and (x, y) in BODY_PX


def _crown(k: float, *, height: float, half_w: float, mask, **kw) -> Frame:
    """A crown flame: based inside the bowl, narrowed to its mouth, licks over the lip, the lip lit by it."""
    pts = fire(k, base_y=FIRE_BASE, height=height, half_w=half_w, mouth=MOUTH, lip=LIP if half_w >= 6.0 else 0.0,
               lip_y=BOWL_TOP - 1, **kw)
    f = _paste(Frame(), pts, mask)
    for x in range(-9, 9):             # the rim catches the firelight right under the flame
        c = pts.get((x, BOWL_TOP - 1))
        if c in ("cream", "gold"):
            f.put(x, BOWL_TOP, "gold" if (x + int(k * 12)) % 3 else "cream")
        elif c == "apricot":
            f.put(x, BOWL_TOP, "apricot")
    return f


def steady_fire(k: int) -> Frame:
    return _crown(k / FIRE_N, height=20.0, half_w=7.0, tongues=4, embers=5, seed=1, mask=_behind_cage)


def great_fire(k: int) -> Frame:
    return _crown(k / GREAT_N, height=37.0, half_w=10.5, tongues=7, embers=10, sway=1.6, seed=4, mask=_behind_cage)


def kindle(k: int) -> Frame:
    return _crown(k / KINDLE_N, height=8.0, half_w=3.6, tongues=2, embers=2, seed=2, hot=0.92, mask=_behind_cage)


def cradle_fire(k: int) -> Frame:
    """The flame catching in the cradle niche (4 frames, growing round the seated lantern)."""
    pts = fire(k / 4.0, base_y=NICHE_BOT, height=3.0 + k * 1.8, half_w=1.6 + k * 0.6, tongues=2, embers=0, seed=6,
               mouth=0.9)
    f = _paste(Frame(), pts, lambda x, y: not _in_niche(x, y))
    if k >= 2:                         # the hook's iron glows in it
        f.put(-1, NICHE_TOP + 1, "apricot")
        f.put(-1, NICHE_TOP + 2, "coral")
    return f


def pilot(k: int) -> Frame:
    """The pilot flame left in the niche once the beacon burns (loop)."""
    pts = fire(k / PILOT_N, base_y=NICHE_BOT, height=6.0, half_w=2.2, tongues=2, embers=0, sway=0.7, seed=8, hot=0.9,
               mouth=0.9)
    return _paste(Frame(), pts, lambda x, y: not _in_niche(x, y))


def climb_head(k: int) -> Frame:
    """The single flame front climbing the groove (drawn at the front by code; base at y 0): a tight tongue, no
    embers (Marwan: nothing lit ahead of the front, no spread-out fire on the way up)."""
    return _paste(Frame(), fire(k / 4.0, base_y=0, height=8.0, half_w=2.4, tongues=2, embers=0, sway=0.6, seed=3, mouth=1.0))


BURST = [(10.0, 9.0), (26.0, 12.0), (35.0, 11.5), (31.0, 10.0), (25.0, 8.5), (20.0, 7.5)]
BURST_BIG = [(14.0, 11.0), (40.0, 16.0), (60.0, 17.0), (66.0, 16.0), (60.0, 14.5), (52.0, 13.0), (44.0, 11.5),
             (37.0, 10.5)]


def burst(k: int, big: bool) -> Frame:
    """The crown bursting: the fire roars up out of the cage, over its bars in the first frames, then settles."""
    seq = BURST_BIG if big else BURST
    h, w = seq[k]
    over = k <= (3 if big else 2)
    f = _crown(k / len(seq), height=h, half_w=w, tongues=7 if big else 5, embers=10 if big else 6, sway=1.4,
               seed=11 if big else 9, hot=1.08 if k <= 2 else 1.0, mask=_in_bowl_only if over else _behind_cage)
    if k <= 1:                         # the cage bars glow white-hot where the fire licks them
        for (x, y) in FRONT_RIB_PX:
            if f.get(x, y)[3]:
                f.put(x, y, "cream" if k == 0 else "gold")
    return f


def main() -> None:
    lit, unlit = body(True), body(False)
    CAP_PX.update((X - AX, Y - AY) for Y in range(H) for X in range(W)
                  if Y - AY <= CAGE_TOP and lit.px[X, Y][3] != 0)
    BODY_PX.update((X - AX, Y - AY) for Y in range(H) for X in range(W) if lit.px[X, Y][3] != 0)
    frames: list[tuple[str, Frame]] = [("body_unlit", unlit), ("body_lit", lit)]
    for k in range(4):
        frames.append((f"ember_{k}", ember(k)))
    for k in range(FIRE_N):
        frames.append((f"fire_{k}", steady_fire(k)))
    for k in range(KINDLE_N):
        frames.append((f"kindle_{k}", kindle(k)))
    if not OLD_FOOT:
        frames.append(("foot_turf", foot_overlay("turf")))
        frames.append(("foot_stone", foot_overlay("stone")))
    for k, row in enumerate(CLIMB_ROWS):
        frames.append((f"body_climb_{k}", climb_body(lit, unlit, row)))
    for k in range(4):
        frames.append((f"cradle_{k}", cradle_fire(k)))
    for k in range(4):
        frames.append((f"head_{k}", climb_head(k)))
    for k in range(len(BURST)):
        frames.append((f"burst_{k}", burst(k, False)))
    for k in range(len(BURST_BIG)):
        frames.append((f"burst_big_{k}", burst(k, True)))
    for k in range(GREAT_N):
        frames.append((f"great_{k}", great_fire(k)))
    for k in range(PILOT_N):
        frames.append((f"pilot_{k}", pilot(k)))
    sheet = Image.new("RGBA", (W * len(frames), H), (0, 0, 0, 0))
    names: dict[str, int] = {}
    for i, (n, fr) in enumerate(frames):
        sheet.paste(fr.img, (i * W, 0))
        names[n] = i
    OUT_PNG.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(OUT_PNG)
    meta = {"w": W, "h": H, "anchor": [AX, AY], "frames": names,
            "groove": [GROOVE_BOT, GROOVE_TOP], "cradle_y": CRADLE_Y, "niche": [NICHE_TOP, NICHE_BOT], "bowl_top": BOWL_TOP, "cage_top": CAGE_TOP}
    OUT_JSON.write_text(json.dumps(meta, indent=1) + "\n")
    previews(frames, names)
    allowed = set(PAL.values())
    bad = sum(1 for p in sheet.get_flattened_data() if p[3] != 0 and p not in allowed)
    print(f"beacon_bell: {len(frames)} frames, {sheet.width}x{sheet.height}, off-palette px = {bad}")


def previews(frames: list, names: dict) -> None:
    """Loops at 3x (one row per loop) and the stage strip, on the night colour."""
    PREVIEW.mkdir(parents=True, exist_ok=True)
    bg = PAL["night"]

    def comp(b: str, ov: list) -> Image.Image:
        c = Image.new("RGBA", (W, H), bg)
        c.alpha_composite(frames[names[b]][1].img)
        for o in ov:
            c.alpha_composite(frames[names[o[0]]][1].img, (0, o[1]) if len(o) > 1 else (0, 0))
        return c

    rows = [[comp("body_lit", [(f"fire_{k}",)]) for k in range(FIRE_N)],
            [comp("body_lit", [(f"great_{k}",)]) for k in range(GREAT_N)],
            [comp("body_lit", [(f"burst_{k}",)]) for k in range(len(BURST))] +
            [comp("body_lit", [(f"burst_big_{k}",)]) for k in range(len(BURST_BIG))],
            [comp("body_climb_2", [(f"head_{k}", -30)]) for k in range(4)],
            [comp("body_lit", [(f"pilot_{k}",)]) for k in range(PILOT_N)] +
            [comp("body_climb_3", [(f"kindle_{k}",)]) for k in range(KINDLE_N)]]
    sheet = Image.new("RGBA", (W * max(len(r) for r in rows), H * len(rows)), bg)
    for j, r in enumerate(rows):
        for i, c in enumerate(r):
            sheet.paste(c, (i * W, j * H))
    sheet.resize((sheet.width * 3, sheet.height * 3), Image.NEAREST).save(PREVIEW / "fire_loops_3x.png")


if __name__ == "__main__":
    main()
