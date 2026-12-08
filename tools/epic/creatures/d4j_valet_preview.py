#!/usr/bin/env python3
"""D4J VALET-ART previews (2026-12-04): the dial floor, the tin footman and the Valet's new poses, lit by Wick's lantern
and at night with the game's indoor darkness maths (valet_preview.darken_in = N3 new_path, indoor branch).

The turning rings, the wells' plates and the great hand are drawn by the GAME (ART_CONTRACT C); here they are a
mock-up (tools/epic/themes/valet_dial.py paint_inner / paint_outer) so the art can be judged in place.

  uv run --no-project --with pillow --with numpy python tools/epic/creatures/d4j_valet_preview.py
Writes docs/fullgame/compete/work/d4j/valet/: showcase_dial.png, showcase_footman.png, showcase_valet.png,
dial_motion.gif, footman_motion.gif.
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "themes"))
from creature import RGBA  # noqa: E402
from valet_preview import darken_in  # noqa: E402
from warden_preview import _arr, _img, frame_of, label, up  # noqa: E402
import valet_dial as VD  # noqa: E402

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "docs/fullgame/compete/work/d4j/valet"
GROUND = ROOT / "luxel/art/islands/1/manor_r5_ground.png"
PROPS = ROOT / "luxel/art/props/manor_workshop.png"
PROPS_J = ROOT / "luxel/art/props/manor_workshop.json"
LIGHTS = ROOT / "docs/fullgame/compete/work/d4c_n3/lights.json"
VALET = ROOT / "luxel/art/bosses/clockwork_valet.png"
VALET3 = ROOT / "luxel/art/bosses/clockwork_valet_d3.png"
FOOT = ROOT / "luxel/art/enemies/footman.png"
CLOCK = ROOT / "luxel/art/enemies/tick_clock.png"
FROG = ROOT / "luxel/art/enemies/warden.png"
WICK = ROOT / "luxel/art/wick/wick.png"
BG = (24, 20, 44)
CX, CY = VD.DIAL_C


def prop_frame(key: str, i: int) -> Image.Image:
    j = json.load(open(PROPS_J))["props"][key]
    x, y, w, h = j["rects"][i % j["frames"]]
    return Image.open(PROPS).convert("RGBA").crop((x, y, x + w, y + h))


def lantern_px() -> Image.Image:
    """A stand-in for the lantern the game draws on the footman's salver (brass cage, a warm flame)."""
    im = Image.new("RGBA", (7, 9), (0, 0, 0, 0))
    p = im.load()
    for (x, y, c) in ((3, 0, "plum"), (2, 1, "plum"), (4, 1, "plum"), (1, 2, "apricot"), (2, 2, "apricot"),
                      (3, 2, "apricot"), (4, 2, "apricot"), (5, 2, "apricot")):
        p[x, y] = RGBA[c]
    for y in range(3, 7):
        p[1, y] = RGBA["apricot"]
        p[5, y] = RGBA["apricot"]
        for x in range(2, 5):
            p[x, y] = RGBA["gold" if y in (4, 5) and x == 3 else "cream" if y == 4 else "apricot"]
    for x in range(1, 6):
        p[x, 7] = RGBA["plum"]
    return im


def dial_ground(inner: float, outer: float, wells=(0, 0, 0, 0), cog_i: int = 0, hand: float | None = None) -> Image.Image:
    """The room's ground with the mock-up rings, cogs in the open wells and (Midnight) the great hand."""
    g = Image.open(GROUND).convert("RGBA")
    W, H = g.size
    names = VD.render(W, H, CX, CY, inner, outer, wells, parts=("inner", "outer"))
    a = np.array(g)
    for nm in set(n for n in names.ravel() if n is not None):
        a[names == nm] = RGBA[nm]
    g = Image.fromarray(a, "RGBA")
    ys, xs = np.mgrid[0:H, 0:W]
    r, th, _, _ = VD.polar(xs.astype(float), ys.astype(float), CX, CY)
    for w in range(4):
        if wells[w] <= 0:
            continue
        m = VD.well_open_mask(r, th, outer, w, wells[w])
        wx = CX + VD.WELL_R * math.cos(outer + w * math.pi / 2)
        wy = CY + VD.WELL_R * math.sin(outer + w * math.pi / 2)
        cog = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        cog.alpha_composite(prop_frame("dial_cog", cog_i), (int(round(wx)) - 16, int(round(wy)) - 16))
        ca = np.array(cog)
        ga = np.array(g)
        sel = m & (ca[..., 3] > 0)
        ga[sel] = ca[sel]
        ga[m & (ca[..., 3] == 0)] = RGBA["void"]
        g = Image.fromarray(ga, "RGBA")
    if hand is not None:   # mock-up of the code-drawn great hand: a brass blade from the arbor to r 100
        h = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        hp = h.load()
        ux, uy = math.cos(hand), math.sin(hand)
        for s in range(4, 100):
            wd = 3.0 if s < 80 else 3.0 * (100 - s) / 20.0
            for k in np.arange(-wd, wd + 0.01, 0.5):
                x, y = int(round(CX + ux * s - uy * k)), int(round(CY + uy * s + ux * k))
                edge = abs(k) > wd - 1.0
                hp[x, y] = RGBA["night" if edge else ("cream" if k < 0 and s % 9 else "stone")]
        g.alpha_composite(h)
    return g


_FLOOR = {}


def floor() -> Image.Image:
    """The workshop with the dial mock-up turned a little (cached): the floor the actors are judged on."""
    if "g" not in _FLOOR:
        _FLOOR["g"] = dial_ground(0.3, -0.2)
    return _FLOOR["g"]


def scene(ground: Image.Image, sprites: list, mode: str, cx: int, cy: int, w: int, h: int, wick_at=None) -> Image.Image:
    """sprites: [(RGBA frame, (room x, room y) of its anchor, anchor)]; wick_at in room px (the lantern's pool)."""
    pad = 160
    big = Image.new("RGBA", (ground.width + 2 * pad, ground.height + 2 * pad), (13, 11, 30, 255))
    big.alpha_composite(ground, (pad, pad))
    for (fr, (sx, sy), anc) in sorted(sprites, key=lambda s: s[1][1]):
        big.alpha_composite(fr, (int(sx - anc[0] + pad), int(sy - anc[1] + pad)))
    x0, y0 = cx - w // 2, cy - h // 2
    crop = big.crop((x0 + pad - pad, y0 + pad - pad, x0 + w + 2 * pad, y0 + h + 2 * pad))   # padded window
    if mode == "night":   # "lit" = the room with its lights up (no darkness); "night" = the dark, Wick's pool only
        pools = json.load(open(LIGHTS))["manor_r5"]["pools"]
        L = [(p[0] - x0 + pad, p[1] - y0 + pad, p[2], p[3], False) for p in pools]
        if wick_at is not None:
            L.append((wick_at[0] - x0 + pad, wick_at[1] - y0 + pad - 2, 132.0 * 0.86, 1.42, True))
        crop = _img(darken_in(_arr(crop), L)).convert("RGBA")
    return crop.crop((pad, pad, pad + w, pad + h))


def wick_fr(anim="idle", d="front", i=0):
    return frame_of(WICK, anim, d, i)


def caption(txt: str, w: int, h: int = 22) -> Image.Image:
    return label(Image.new("RGBA", (w, h), BG + (255,)), txt, (4, 5))


def grid(tiles, cols, gap=10) -> Image.Image:
    tw = max(t.width for t in tiles)
    th = max(t.height for t in tiles)
    rows = (len(tiles) + cols - 1) // cols
    o = Image.new("RGBA", (cols * tw + (cols - 1) * gap, rows * th + (rows - 1) * gap), BG + (255,))
    for i, t in enumerate(tiles):
        o.alpha_composite(t, ((i % cols) * (tw + gap), (i // cols) * (th + gap)))
    return o


def stack(parts, gap=14) -> Image.Image:
    w = max(p.width for p in parts)
    o = Image.new("RGBA", (w + 20, sum(p.height for p in parts) + gap * (len(parts) + 1)), BG + (255,))
    y = gap
    for p in parts:
        o.alpha_composite(p, (10, y))
        y += p.height + gap
    return o


# ---------------------------------------------------------------------------------------------------------- dial
def showcase_dial() -> None:
    g1 = dial_ground(0.35, -0.2, (0, 0.0, 0, 0))
    g2 = dial_ground(1.1, 0.9, (1.0, 0, 0.6, 0), cog_i=3)
    wick = wick_fr()
    vf = frame_of(VALET, "routine", "front")
    parts = [caption("THE GREAT CLOCK DIAL (D4J). Ground: hub, bezel and its XII are painted (ships). The turning rings, wells and "
                     "great hand are the GAME's to draw (ART_CONTRACT C): here a mock-up.", 900)]
    tiles = []
    for g, tag, wpos in ((g1, "PHASE I: THE INNER RING TURNS", (240, 238)), (g2, "PHASE II: TWO WELLS OPEN OVER THE COGS", (300, 230))):
        for mode in ("lit", "night"):
            sp = [(wick[0], wpos, wick[1]), (vf[0], (240, 150), vf[1])]
            t = up(scene(g, sp, mode, CX, CY, 240, 236, wick_at=wpos), 2)
            tiles.append(label(t, f"{tag} - {'LIGHTS UP' if mode == 'lit' else 'AT NIGHT, WICK S LANTERN'}", (6, 4)))
    parts.append(grid(tiles, 2))
    # true size: the 320x180 view
    row = []
    for g, wpos in ((g1, (240, 238)), (g2, (300, 230))):
        for mode in ("lit", "night"):
            sp = [(wick[0], wpos, wick[1]), (vf[0], (240, 150), vf[1])]
            row.append(scene(g, sp, mode, CX, CY + 10, 320, 180, wick_at=wpos))
    parts.append(caption("TRUE GAME SIZE (1x): phase I lit, at night; phase II lit, at night", 900))
    parts.append(grid(row, 4, 8))
    # close-ups at 4x: an open well, the cog frames, the hatch frames, Midnight's hand, the jam
    g3 = dial_ground(0.0, 0.0, (1.0, 0, 0, 0), cog_i=1)
    wx, wy = CX + int(VD.WELL_R), CY
    close = [label(up(scene(g3, [], "lit", wx, wy, 60, 50, wick_at=(wx - 30, wy + 20)), 4), "OPEN WELL, 4x", (6, 4))]
    cogs = Image.new("RGBA", (8 * 34, 34), BG + (255,))
    for i in range(8):
        cogs.alpha_composite(prop_frame("dial_cog", i), (i * 34 + 1, 1))
    close.append(label(up(cogs, 4), "dial_cog 8 FRAMES (a loop)", (6, 4)))
    parts.append(grid(close, 2))
    hat = Image.new("RGBA", (4 * 28 + 24, 24), (61, 44, 92, 255))
    for i in range(4):
        hat.alpha_composite(prop_frame("dial_hatch", i), (4 + i * 30, 4))
    g4 = dial_ground(2.0, -1.0, (0, 0, 0, 0), hand=math.atan2(238 - CY, 270 - CX))
    st = frame_of(VALET, "strike_tell", "side", 3)
    mid = scene(g4, [(st[0], (244, 158), st[1]), (wick[0], (270, 238), wick[1])], "night", CX, CY + 20, 200, 160, wick_at=(270, 238))
    kn = frame_of(VALET, "kneel_fix", "back", 2)
    g5 = dial_ground(0.0, 0.0, (0.7, 0, 0, 0), cog_i=5)
    jam = scene(g5, [(kn[0], (CX + 70, CY + 2), kn[1]), (lantern_px(), (CX + 84, CY + 3), (3, 8)), (wick[0], (CX + 40, CY + 60), wick[1])],
                "night", CX + 70, CY + 10, 120, 100, wick_at=(CX + 40, CY + 60))
    parts.append(grid([label(up(hat, 4), "dial_hatch: SHUT / CRACK / OPEN / LIFT UP (4x)", (6, 4)),
                       label(up(mid, 2), "MIDNIGHT (MOCK-UP HAND): HE CROUCHES TO STRIKE DOWN IT (2x, NIGHT)", (6, 4)),
                       label(up(jam, 3), "THE JAM: KNEELING AT A WELL, BACK TO THE ROOM (3x, NIGHT)", (6, 4))], 3))
    stack(parts).save(OUT / "showcase_dial.png")
    frames = []
    for i in range(24):
        k = min(1.0, max(0.0, (i - 8) / 6.0))
        g = dial_ground(0.5 * i / 12.0, -0.30 * i / 12.0, (k, 0, k, 0), cog_i=i % 8)
        sp = [(wick[0], (240, 238), wick[1]), (vf[0], (240, 150), vf[1])]
        frames.append(up(scene(g, sp, "lit", CX, CY, 240, 236, wick_at=(240, 238)), 2).convert("P", palette=Image.ADAPTIVE))
    frames[0].save(OUT / "dial_motion.gif", save_all=True, append_images=frames[1:], duration=83, loop=0)


# ------------------------------------------------------------------------------------------------------- footman
def showcase_footman() -> None:
    parts = [caption("THE TIN FOOTMAN (D4J): a cheap wind-up footman, a dark powdered wig, a painted smile, a key too big for it, "
                     "one stolen coal served on its salver. It never attacks: it tidies the lantern away.", 1100)]
    poses = [("routine", "front", 0, "IDLE"), ("routine", "front", 2, "THE TIC: CHECKS ITS COAL"), ("routine", "side", 1, "SIDE"),
             ("routine", "back", 1, "BACK: THE KEY"), ("walk", "front", 1, "TODDLE"), ("tell", "side", 3, "TELL: SEES THE LANTERN"),
             ("march", "side", 2, "MARCH"), ("carry", "front", 2, "CARRY (LANTERN: THE GAME)"), ("carry", "side", 2, "CARRY SIDE"),
             ("hurt", "front", 0, "HURT"), ("break", "front", 2, "BREAK"), ("break", "front", 5, "BROKEN (HELD 0.4 S)"),
             ("rise", "front", 2, "RISE FROM THE HATCH")]
    lj = json.load(open(str(FOOT).replace(".png", ".json")))
    cp = lj["points"]["carry"]
    tiles = []
    for mode in ("lit", "night"):
        for (a, d, i, t) in poses:
            fr, anc = frame_of(FOOT, a, d, i)
            sp = [(fr, (240, 176), anc)]
            if a == "carry":
                lp = lantern_px()
                sp.append((lp, (240 - anc[0] + cp[0], 176 - anc[1] + cp[1] + 0.01), (3, 8)))
            tl = scene(floor(), sp, mode, 240, 162, 40, 46,
                       wick_at=(228, 190) if mode == "lit" else (90, 280))
            tiles.append(label(up(tl, 6), t if mode == "lit" else t + " - NIGHT", (4, 3)))
    parts.append(caption("KEY POSES at 6x: lights up (top two rows), at night beside Wick's pool (bottom two rows)", 1100))
    parts.append(grid(tiles, 7, 6))
    wick = wick_fr()
    strip = []
    for mode in ("lit", "night"):
        sp = [(wick[0], (176, 200), wick[1])]
        x = 196
        for (a, d, i) in (("routine", "front", 0), ("routine", "side", 1), ("routine", "back", 0), ("march", "side", 2),
                          ("carry", "front", 2)):
            fr, anc = frame_of(FOOT, a, d, i)
            sp.append((fr, (x, 200), anc))
            if a == "carry":
                sp.append((lantern_px(), (x - anc[0] + cp[0], 200 - anc[1] + cp[1]), (3, 8)))
            x += 18
        for (sh, a, d, dx) in ((CLOCK, "routine", "front", 22), (FROG, "routine", "front", 30), (VALET, "routine", "front", 36)):
            fr, anc = frame_of(sh, a, d)
            x += dx // 2
            sp.append((fr, (x, 200), anc))
            x += dx // 2 + 4
        strip.append(scene(floor(), sp, mode, 250, 186, 200, 60, wick_at=(176, 200) if mode == "lit" else (60, 260)))
    parts.append(caption("TRUE GAME SIZE (1x, then 3x): Wick, the footman (front, side, back, march, carry), a tick clock, the frog, "
                         "the Valet. Lit, then at night.", 1100))
    parts.append(grid(strip, 2, 8))
    parts.append(grid([up(s, 3) for s in strip], 2, 8))
    stack(parts).save(OUT / "showcase_footman.png")
    frames = []
    seq = ([("routine", i) for i in range(4)] * 2 + [("tell", i) for i in range(4)] + [("march", i) for i in range(6)] * 2
           + [("carry", i) for i in range(6)] + [("break", i) for i in range(6)] + [("break", 5)] * 4)
    for (a, i) in seq:
        fr, anc = frame_of(FOOT, a, "side", i)
        sp = [(fr, (240, 176), anc)]
        if a == "carry":
            sp.append((lantern_px(), (240 - anc[0] + cp[0], 176 - anc[1] + cp[1]), (3, 8)))
        tl = scene(floor(), sp, "lit", 240, 162, 48, 46, wick_at=(222, 186))
        frames.append(up(tl, 6).convert("P", palette=Image.ADAPTIVE))
    frames[0].save(OUT / "footman_motion.gif", save_all=True, append_images=frames[1:], duration=90, loop=0)


# --------------------------------------------------------------------------------------------------------- Valet
def showcase_valet() -> None:
    parts = [caption("THE CLOCKWORK VALET: D4J's new poses (ART_CONTRACT A), in all four damage sheets. 4x, lights up; "
                     "the last row is damage 3. Bottom: 1x at night beside Wick.", 1200)]
    poses = [("self_wind", "front", 3, "SELF WIND (FRONT)"), ("self_wind", "side", 3, "SELF WIND (SIDE)"),
             ("self_wind", "back", 3, "SELF WIND (BACK)"), ("kneel_fix", "back", 2, "KNEEL FIX: BACK TO THE ROOM"),
             ("kneel_fix", "side", 2, "KNEEL FIX (SIDE)"), ("kneel_fix", "front", 2, "KNEEL FIX (FRONT)"),
             ("stumble", "side", 2, "STUMBLE (SIDE)"), ("stumble", "front", 5, "STUMBLE (HELD)"),
             ("strike_tell", "side", 3, "STRIKE TELL: TRAY A LANCE"), ("strike_tell", "front", 3, "STRIKE TELL (FRONT)"),
             ("strike", "side", 2, "HOUR STRIKE: OFF THE FLOOR"), ("strike", "side", 3, "HOUR STRIKE")]
    tiles = []
    for (a, d, i, t) in poses:
        fr, anc = frame_of(VALET, a, d, i)
        tl = scene(floor(), [(fr, (330, 200), anc)], "lit", 330, 172, 80, 82, wick_at=(300, 214))
        tiles.append(label(up(tl, 4), t, (4, 3)))
    for (a, d, i, t) in (("kneel_fix", "back", 2, "D3: KNEEL"), ("stumble", "side", 2, "D3: STUMBLE"),
                         ("self_wind", "side", 3, "D3: SELF WIND"), ("strike", "side", 3, "D3: STRIKE")):
        fr, anc = frame_of(VALET3, a, d, i)
        tl = scene(floor(), [(fr, (330, 200), anc)], "lit", 330, 172, 80, 82, wick_at=(300, 214))
        tiles.append(label(up(tl, 4), t, (4, 3)))
    parts.append(grid(tiles, 6, 6))
    wick = wick_fr()
    sp = [(wick[0], (150, 220), wick[1])]
    x = 180
    for (a, d, i) in (("self_wind", "front", 3), ("kneel_fix", "back", 2), ("stumble", "side", 2), ("strike_tell", "side", 3),
                      ("strike", "side", 3)):
        fr, anc = frame_of(VALET, a, d, i)
        sp.append((fr, (x, 220), anc))
        x += 40
    strips = [scene(floor(), sp, m, 260, 196, 260, 70, wick_at=(150, 220) if m == "lit" else (40, 280))
              for m in ("lit", "night")]
    parts.append(grid(strips + [up(s, 2) for s in strips], 2, 8))
    stack(parts).save(OUT / "showcase_valet.png")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    showcase_dial()
    showcase_footman()
    showcase_valet()
    print("[d4j valet preview] wrote", OUT)
