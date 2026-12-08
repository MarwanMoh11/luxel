#!/usr/bin/env python3
"""D4J CHANDELIER-ART showcase: the ballroom fight's new art, offline (no game window).

- room: the Grand Ballroom at game size (a 320x180 view, then 3x), lit (sconces burning) and in the Dusk brake's
  dark (sconces out, only Wick's lantern; the through seams, the bead and the flames drawn above the dark as the
  code does), with the Chandelier straining, the four guy chains in four states (seams through + clamped, brittle
  with cracks and a wax bead, slack, torn), the three bells (Dusk new at the south edge, drawn as logic_bell draws a
  dusk bell), wax pools in each state, two waltzers, a chandelet, rolling candles, a crystal drop and Wick.
- poses: the waltzer's animations and the Chandelier's five new ones at 4x, lit and at night.
- props: the fight props at 6x.
- gifs: waltzer.gif and chandelier_d4j.gif.

  uv run --no-project --with pillow --with numpy python tools/epic/creatures/chandelier_d4j_showcase.py [out_dir]
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))
import chandelier_preview as V  # noqa: E402
import wax_waltzer_preview as WP  # noqa: E402
from creature import RGBA  # noqa: E402

ROOT = V.ROOT
OUT = ROOT / "docs/fullgame/compete/work/d4j/chandelier"
BOSS = ROOT / "luxel/art/bosses"
PROPS = ROOT / "luxel/art/props/manor_ballroom"
WALTZ = ROOT / "luxel/art/enemies/wax_waltzer.png"
CHANDELET = ROOT / "luxel/art/enemies/chandelet.png"
WICK = ROOT / "luxel/art/wick/wick.png"
ROSE = (272, 168)
PILLARS = {"nw": (128, 104), "ne": (416, 104), "sw": (128, 256), "se": (416, 256)}
BELLS = {"war": (200, 72), "dawn": (344, 72), "dusk": (272, 292)}
TRIP = {"war": ("wine", "coral", "apricot"), "dawn": ("apricot", "gold", "cream"), "dusk": ("blue", "sky", "ice")}
VIEW = (112, 114, 320, 180)   # the camera crop (x, y, w, h): the dance floor down to the Dusk bell


def prop(key: str, i: int = 0):
    j = json.load(open(PROPS.with_suffix(".json")))["props"][key]
    r = j["rects"][i]
    return Image.open(PROPS.with_suffix(".png")).convert("RGBA").crop((r[0], r[1], r[0] + r[2], r[1] + r[3])), tuple(j["anchor"])


def put(base: Image.Image, im_anc, at) -> None:
    im, anc = im_anc
    base.alpha_composite(im, (int(round(at[0] - anc[0])), int(round(at[1] - anc[1]))))


def px(dr: ImageDraw.ImageDraw, x, y, c) -> None:
    dr.point((int(round(x)), int(round(y))), fill=RGBA[c])


def rect(dr, x, y, w, h, c) -> None:
    dr.rectangle((int(x), int(y), int(x + w - 1), int(y + h - 1)), fill=RGBA[c])


def bell(dr, at, tone: str) -> None:
    """The bell as luxel/world/toys/logic_bell.gd _draw() draws it (frame, bell, clapper; the crest simplified)."""
    x, y = at
    v, n, d_, m = "void", "night", "dusk", "mauve"
    for (bx, by, bw, bh) in ((-9, -14, 4, 20), (5, -14, 4, 20), (-10, -16, 20, 4)):
        rect(dr, x + bx, y + by, bw, bh, d_)
        rect(dr, x + bx, y + by, bw, 1, m)
        rect(dr, x + bx + bw - 1, y + by, 1, bh, n)
    t = TRIP[tone]
    for (bx, by, bw, bh, c) in ((-1, -12, 2, 2, v), (-3, -11, 6, 3, v), (-4, -9, 8, 6, v), (-5, -4, 10, 4, v),
                                (-2, -10, 4, 2, t[1]), (-3, -8, 6, 5, t[0]), (-4, -3, 8, 2, t[1]), (-2, -9, 2, 6, t[1]),
                                (-2, -9, 1, 5, t[2]), (-3, -1, 6, 1, n), (-1, -1, 2, 2, t[2])):
        rect(dr, x + bx, y + by, bw, bh, c)
    rect(dr, x - 2, y - 20, 5, 5, v)
    rect(dr, x - 1, y - 19, 3, 3, t[1])


def chain(dr, a, b, sag: float = 0.0) -> list:
    """A guy chain as draw.gd draws it (a 1 px night line with stone links every 4 px, a void drop); sag bows it."""
    pts = []
    n = max(2, int(math.dist(a, b) / 2))
    for i in range(n + 1):
        u = i / n
        x = a[0] + (b[0] - a[0]) * u
        y = a[1] + (b[1] - a[1]) * u + sag * 4 * u * (1 - u)
        pts.append((x, y))
    for (x, y) in pts:
        px(dr, x, y + 1, "void")
    for k, (x, y) in enumerate(pts):
        px(dr, x, y, "night")
        if k % 2 == 0:
            rect(dr, round(x) - 1, round(y) - 1, 2, 2, "stone")
    return pts


def at_u(a, b, u, sag=0.0):
    return (a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u + sag * 4 * u * (1 - u))


def streak(dr, a, b, c: str = "stone") -> None:
    """A lean's mark: a solid skid streak on the parquet behind something sliding downhill (code could draw it)."""
    n = max(1, int(math.dist(a, b)))
    for k in range(n):
        x, y = a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n
        px(dr, x, y, c if k > n // 3 else "mauve")
        px(dr, x, y + 1, "night")


def room(dark: bool, lean: float = 0.0) -> tuple[Image.Image, list]:
    """The full room at 1x before the night pass, and the things the code draws above the dark. lean > 0: the floor
    tips toward screen right for a beat (the mock of the lean: things slide, streaks behind them)."""
    g = Image.open(ROOT / "luxel/art/islands/1/manor_r11_ground.png").convert("RGBA")
    base = g.copy()
    dr = ImageDraw.Draw(base)
    above = []          # (image, anchor, at): drawn over the night (seams, bead, flames)
    crown = (ROSE[0], ROSE[1] - 44)
    sl = 10.0 * lean    # how far loose things have slid downhill
    # pools, candles, crystal on the floor (ground layer first)
    for i, at in ((0, (204, 226)), (1, (352, 214)), (2, (338, 296)), (3, (176, 292))):
        if lean and i in (0, 3):   # hot wax runs downhill: a smear behind the pool
            streak(dr, (at[0] - 10, at[1] + 1), (at[0] + sl - 8, at[1] + 1), "plum")
            at = (at[0] + sl * 0.5, at[1])
        put(base, prop("wax_pool", i), at)
    for i, at in ((0, (300, 244)), (2, (318, 248)), (1, (246, 252))):
        if lean:
            streak(dr, (at[0] - 4, at[1] + 2), (at[0] + sl * 2 - 4, at[1] + 2))
            at = (at[0] + sl * 2, at[1])
        put(base, prop("floor_candle", (i + int(lean * 2)) % 4), at)
    put(base, prop("crystal_drop", 1), (292, 212))
    put(base, prop("crystal_drop", 2), (238, 214))
    # pillars and their sconce flames
    pil = prop("ballroom_pillar")
    for k, p in PILLARS.items():
        put(base, pil, p)
        if not dark:
            for sx in (-4, 2):
                px(dr, p[0] + sx, p[1] - 23, "apricot")
                px(dr, p[0] + sx, p[1] - 24, "gold")
    # bells (Dusk new on the south edge)
    for tone, at in BELLS.items():
        bell(dr, at, tone)
    # the boss: straining against the braked chain (damage 1: one chain gone)
    fr = V.frame_of(BOSS / "chandelier_d1.png", "pend" if lean else "strain", "front", 2 * 3 if lean else 1)
    put(base, fr, (ROSE[0] + sl * 0.3, ROSE[1]))
    # the four guy chains: NW through and braked, NE brittle with cracks and a bead, SW slack, SE torn
    states = {"sw": ([4, 4, 4], 0.0), "se": ([2, 3, 2], 0.0), "nw": ([4, 4, 4], 14.0), "ne": None}
    for k, p in PILLARS.items():
        cap = (p[0], p[1] - 40)
        put(base, prop("pulley_clamp", 2 if dark else (2 if k == "sw" else 0)), cap)
        st = states[k]
        if st is None:      # torn: a broken link and a short whipped end hanging from the pulley
            end = [(cap[0] + (crown[0] - cap[0]) * 0.12 - 2 * s, cap[1] + 4 * s) for s in range(6)]
            for (x, y) in end:
                px(dr, x, y, "night")
            put(base, prop("chain_link", 6), end[-1])
            continue
        frames, sag = st
        chain(dr, crown, cap, sag)
        for u, f in zip((0.30, 0.55, 0.80), frames):
            spot = at_u(crown, cap, u, sag)
            put(base, prop("chain_link", f), spot)
            if f == 4:   # only seams that are through glow above the dark (a brittle link can't be cracked there)
                above.append((prop("chain_link", f), spot))
        if k == "se":
            spot = at_u(crown, cap, 0.18)
            put(base, prop("wax_bead", 1), spot)
            above.append((prop("wax_bead", 1), spot))
    # minions and Wick
    if lean:
        for at in ((196, 266), (330, 262)):
            streak(dr, (at[0] - 14, at[1]), (at[0] + sl - 6, at[1]))
            put(base, V.frame_of(WALTZ, "slide", "side", 1), (at[0] + sl, at[1]))
        streak(dr, (156, 214), (170 + sl - 8, 214))
        put(base, V.frame_of(CHANDELET, "routine", "side", 0), (170 + sl, 214))
    else:
        put(base, V.frame_of(WALTZ, "routine", "front", 0), (196, 266))
        put(base, V.frame_of(WALTZ, "tell", "side", 3), (360, 262))
        put(base, V.frame_of(CHANDELET, "routine", "side", 0), (170, 214))
    wk = V.frame_of(WICK, "idle", "back", 0)
    put(base, wk, (246, 292))
    return base, above


def view(dark: bool, lean: float = 0.0) -> Image.Image:
    base, above = room(dark, lean)
    x0, y0, w, h = VIEW
    lights = [(246 - x0, 292 - 8 - y0, 132.0 * 0.86, 1.42, True)]
    if not dark:
        for p in json.load(open(V.LIGHTS))["manor_r11"]["pools"]:
            lights.append((p[0] - x0, p[1] - y0, p[2], p[3], False))
    crop = base.crop((x0, y0, x0 + w, y0 + h))
    out = V._img(V.darken(V._arr(crop), lights)).convert("RGBA")
    if lean:   # the low side of the room sinks into shadow for the beat (a code-drawn gradient, suggested)
        a = np.asarray(out).astype(np.float64)
        ramp = np.clip((np.arange(w) - w * 0.55) / (w * 0.45), 0, 1)[None, :, None] * 0.38
        a[..., :3] = a[..., :3] * (1 - ramp) + np.array([13, 11, 30]) * ramp
        out = Image.fromarray(a.astype(np.uint8))
    if dark:
        for (im_anc, at) in above:
            put(out, im_anc, (at[0] - x0, at[1] - y0))
    return out


def poses() -> Image.Image:
    rows = []
    cells = []
    for a, d, i, txt in (("routine", "front", 0, "WALTZ: FRONT"), ("routine", "side", 0, "WALTZ: SIDE"),
                         ("routine", "back", 0, "WALTZ: BACK"), ("tic", "side", 2, "TIC: THEY BOW, FLAMES KISS"),
                         ("tell", "side", 3, "TELL: THE DIP"), ("commit", "side", 1, "TWIRL"),
                         ("recover", "front", 1, "DIZZY (OPEN)"), ("stagger", "side", 0, "WAR-CRACKED"),
                         ("slide", "side", 1, "SLIDE (FLOOR LEANS)"), ("rise", "front", 1, "RISE: THE POOL BULGES"),
                         ("rise", "front", 5, "RISE: FLAMES CATCH"), ("melt", "side", 3, "MELT (DEATH)")):
        fr = WP.frames_of(a, d)[1][i]
        for mode in ("lit", "night"):
            sc = V.scene([(fr, (20, 32), (20, 36))], mode, w=40, h=36, at=WP.SPOT, wick_at=(20, 44) if mode == "lit" else (-200, 0))
            cells.append(V.label(V.up(sc, 4), txt if mode == "lit" else "night", (3, 2)))
    for k in range(0, len(cells), 8):
        rows.append(V.row(cells[k:k + 8], gap=4))
    cells = []
    for a, d, i, lv, txt in (("strain", "side", 1, 1, "STRAIN (BRAKE HOLDS)"), ("strain", "front", 3, 1, "STRAIN FRONT"),
                             ("torn", "side", 0, 1, "TORN: THE JERK"), ("torn", "side", 2, 1, "TORN: CANDLE FLUNG"),
                             ("torn", "side", 5, 2, "TORN -> STAGGER"), ("promenade", "side", 2, 2, "PROMENADE"),
                             ("pirouette", "front", 1, 3, "PIROUETTE"), ("pirouette", "front", 4, 3, "PIROUETTE (BACK)"),
                             ("drink", "front", 3, 4, "DRINK: FLAMES PULLED IN"), ("drink", "front", 8, 4, "DRINK: HEART BLAZING")):
        sheet = BOSS / ("chandelier.png" if lv == 0 else f"chandelier_d{lv}.png")
        fr = V.frame_of(sheet, a, d, i)
        for mode in ("lit", "night"):
            sc = V.scene([(fr[0], (40, 66), fr[1])], mode, w=80, h=74, wick_at=(40, 90) if mode == "lit" else (-200, 0))
            cells.append(V.label(V.up(sc, 3), (txt + f" (d{lv})") if mode == "lit" else "night", (3, 2)))
    for k in range(0, len(cells), 8):
        rows.append(V.row(cells[k:k + 8], gap=4))
    return V.col(rows, gap=6)


def props_strip() -> Image.Image:
    cells = []
    for key, names in (("chain_link", ["cold", "brittle", "crack1", "crack2", "through", "sealed", "broken"]),
                       ("pulley_clamp", ["open", "clamping", "clamped"]), ("wax_bead", ["a", "b", "c"]),
                       ("wax_pool", ["hot", "cooling", "hard", "bulge"]), ("floor_candle", ["0", "1", "2", "3"]),
                       ("crystal_drop", ["falling", "landed", "shattered"])):
        sp = []
        x = 6
        for i, _ in enumerate(names):
            im, anc = prop(key, i)
            sp.append((im, (x + anc[0], 18 + anc[1] - im.height // 2), anc))
            x += im.width + 6
        sc = V.scene(sp, "lit", w=x, h=30, at=WP.SPOT, wick_at=(x // 2, 26))
        cells.append(V.label(V.up(sc, 6), key + ": " + " / ".join(names), (3, 2)))
    return V.col(cells, gap=4)


def chandelier_gif(out: Path) -> None:
    j = json.load(open((BOSS / "chandelier_d1.png").with_suffix(".json")))
    seq = [("strain", "side", 2), ("torn", "side", 1), ("stagger", "side", 1), ("promenade", "side", 2),
           ("pirouette", "front", 2), ("drink", "front", 1)]
    ims, durs = [], []
    for a, d, reps in seq:
        dd = j["animations"][a]["dirs"][d]
        for _ in range(reps):
            for i, ms in enumerate(dd["ms"]):
                fr = V.frame_of(BOSS / "chandelier_d1.png", a, d, i)
                sc = V.scene([(fr[0], (44, 70), fr[1])], "lit", w=88, h=78)
                ims.append(V.up(sc, 4).convert("RGB").convert("P", palette=Image.ADAPTIVE, colors=255))
                durs.append(int(ms))
    ims[0].save(out / "chandelier_d4j.gif", save_all=True, append_images=ims[1:], duration=durs, loop=0, disposal=2)
    print("->", out / "chandelier_d4j.gif", len(ims))


def text_row(txt: str, w: int, h: int = 20) -> Image.Image:
    return V.label(Image.new("RGBA", (w, h), V.BG + (255,)), txt, (6, 4))


def main(out: Path) -> None:
    out.mkdir(parents=True, exist_ok=True)
    lit, dark, lean = view(False), view(True), view(False, 1.0)
    game = V.col([V.row([lit, V.up(lit, 3)], gap=8), V.row([dark, V.up(dark, 3)], gap=8),
                  V.row([lean, V.up(lean, 3)], gap=8)], gap=8)
    game.convert("RGB").save(out / "room_game_size.png")
    P = poses()
    W = max(game.width, P.width)
    sheet = V.col([
        text_row("D4J THE LAST DANCER'S BALLROOM (art). Game size 1x then 3x. Top: lit (sconces burning). Bottom: the Dusk "
                 "brake's dark (sconces out, only Wick's lantern; seams, bead and flames drawn above the dark). Third: a mock of the "
                 "floor leaning right (candles roll, pools smear, waltzers slide, dotted streaks behind them).", W),
        text_row("Chains: SW seams through + clamped, SE brittle (crack1/crack2/crack1) with a wax bead, NW slack, NE torn. "
                 "Bells: War NW, Dawn NE, Dusk (new) south. Pools: hot, cooling, hard (doused), bulge.", W),
        game,
        text_row("KEY POSES. Rows 1-3: the wax waltzers at 4x (lit, then night). Rows 4-5: the Chandelier's new animations at 3x.", W),
        P,
        text_row("PROPS at 6x (sheet manor_ballroom): chain_link, pulley_clamp, wax_bead, wax_pool, floor_candle, crystal_drop.", W),
        props_strip(),
    ], gap=6)
    sheet.convert("RGB").save(out / "showcase.png")
    print("->", out / "showcase.png", sheet.size)
    WP.gif(out)
    WP.lineup(out)
    chandelier_gif(out)


if __name__ == "__main__":
    main(Path(sys.argv[1]) if len(sys.argv) > 1 else OUT)
