#!/usr/bin/env python3
"""The Curfew Keeper's sky minions (FINALE2, session SKY2, 2026-12-17): sheets for sky_thornwing and sky_toll_jelly.
His bell calls them in the fight above Bell Isle (luxel/finale/sky/sky_flow.gd); brains in luxel/enemies/sky_*/.
Same values as his brood (DEMO_STANDARDS section 6): bodies in the dark end of the palette, detail one step lighter,
ONE warm thing each (the light it stole), a quiet cool lit edge, no baked shadow.
  thornwing  a moth-bat of his dark: long thorned wings, a wine bulb of a body, one stolen gold eye; it dives
  toll_jelly a jellyfish whose bell is a bronze handbell: a cold blue dome, a gold clapper of stolen light inside,
             tentacles trailing; it tolls rings of shock
Anim names (the brains ask for them): routine, walk, tic, notice, tell_<atk>, commit_<atk>, recover_<atk>, stagger,
death. front / back / side (side faces right; the game mirrors it).

  uv run --no-project --with pillow python tools/epic/creatures/sky_minions.py [thornwing|jelly]
  then: uv run --no-project --with pillow python tools/epic/hurt_shapes.py sky_thornwing sky_toll_jelly
"""
from __future__ import annotations

import json
import math
import sys
from dataclasses import dataclass, replace
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from creature import ART_ENEMIES, PAL, assert_palette_clean  # noqa: E402
from warden_parts import Canvas, m_ell, m_line, m_poly  # noqa: E402
from d9_inward import STEP_COOL, inward_rim, outline  # noqa: E402

DIRS = ("front", "back", "side")
COLS = 12


@dataclass
class Q:
    flap: float = 0.0      # thornwing: wingtips up (-1) .. down (+1)
    fold: float = 0.0      # thornwing: 0 spread .. 1 swept back for the dive
    bob: float = 0.0       # px up
    eye: str = "open"      # open | hot | dazed | shut | none
    glow: float = 1.0      # the stolen light
    tilt: float = 0.0      # askew (recover / stagger), -1..1
    shake: float = 0.0
    pulse: float = 0.0     # jelly: bell -1 contracted .. +1 flared
    swing: float = 0.0     # jelly: clapper swing -1..1
    wave: float = 0.0      # jelly: tentacle phase (0..1)
    limp: float = 0.0      # jelly: tentacles hang limp
    melt: float = 0.0      # death 0..1


def q_(p: Q, **kw) -> Q:
    return replace(p, **kw)


def _finish(cv: Canvas, keep: set, melt: float) -> Image.Image:
    cv = inward_rim(cv, keep=keep, step=STEP_COOL)
    cv = outline(cv)
    im = cv.image()
    if melt > 0.2:
        bayer = ((0, 8, 2, 10), (12, 4, 14, 6), (3, 11, 1, 9), (15, 7, 13, 5))
        thr = round((melt - 0.2) * 20)
        for y in range(im.height):
            for x in range(im.width):
                if (x, y) not in keep and bayer[y % 4][x % 4] < thr:
                    im.putpixel((x, y), (0, 0, 0, 0))
    return im


def _light(cv: Canvas, keep: set, x: float, y: float, g: float, size: int = 2) -> None:
    x, y = round(x), round(y)
    if g <= 0.05:
        cv.put(x, y, "wine")
        return
    cols = ["coral"] if g < 0.6 else (["apricot", "gold"] if g < 1.4 else ["gold", "cream"])
    for i in range(size):
        for j in range(size):
            c = cols[(i + j) % len(cols)]
            if i == 0 and j == 0:
                c = cols[-1]
            cv.put(x + i, y + j, c)
            keep.add((x + i, y + j))


# ============================================================================================== sky_thornwing
TW_W, TW_H = 62, 56
TW_AX, TW_AY = 31, 32  # the anchor is its point in the air: the body hangs just above it


def _wing(cv: Canvas, keep: set, sx: float, sy: float, side: int, span: float, lift: float, fold: float) -> None:
    """One thorned wing from the shoulder (sx, sy): a leading edge, a jagged trailing edge of three thorns."""
    tip = (sx + side * span * (1.0 - 0.55 * fold), sy + lift - 7.0 * fold)
    root_back = (sx + side * 1.0, sy + 6.0 - 2.0 * fold)
    pts = [(sx, sy - 1.0), tip]
    for k in range(3, 0, -1):  # the trailing edge: thorn points hanging between scallops
        a = k / 4.0
        bx = sx + side * span * a * (1.0 - 0.55 * fold)
        by = sy + lift * a + 7.0 * (1.0 - fold) * (0.6 + 0.4 * a) - 7.0 * fold * a
        pts.append((bx + side * 1.5, by + 4.0 - 2.0 * fold))
        pts.append((bx - side * 1.5, by + 1.0))
    pts.append(root_back)
    mask = m_poly(pts)
    cv.shade(mask, ("night", "dusk", "plum"), ks=2, kl=1)
    # veins: two dark ribs out from the shoulder
    for a in (0.45, 0.8):
        ex = sx + side * span * a * (1.0 - 0.55 * fold)
        ey = sy + lift * a + 2.0
        for (x, y) in m_line(sx + side, sy + 1, ex, ey):
            if (x, y) in mask:
                cv.put(x, y, "void")
    # thorn tips in rose: the danger at the wing's edge
    for k in range(3, 0, -1):
        a = k / 4.0
        bx = sx + side * span * a * (1.0 - 0.55 * fold)
        by = sy + lift * a + 7.0 * (1.0 - fold) * (0.6 + 0.4 * a) - 7.0 * fold * a
        cv.put(bx + side * 1.5, by + 4.0 - 2.0 * fold, "rose")
        keep.add((round(bx + side * 1.5), round(by + 4.0 - 2.0 * fold)))
    cv.put(tip[0], tip[1], "rose")
    keep.add((round(tip[0]), round(tip[1])))


def thornwing(view: str, p: Q) -> Image.Image:
    cv = Canvas(TW_W, TW_H)
    keep: set = set()
    cx = TW_AX + round(p.shake)
    cy = TW_AY - 8 - round(p.bob)
    lift = 8.0 * p.flap
    tilt = p.tilt * 3.0
    if view == "side":
        # edge-on: the far wing behind, the body long, the near wing over it
        _wing(cv, keep, cx - 1, cy - 3, -1, 14.0, lift * 0.8 - 3.0, p.fold)
        body = m_ell(cx + 1, cy + tilt * 0.3, 7.5, 5.0) | m_ell(cx - 6, cy + 1, 3.5, 2.5)
        cv.shade(body, ("void", "night", "wine"), ks=2, kl=1)
        # the legs, dangling (folded up in the dive)
        for lx in (-1, 2):
            ln = 5 - round(4 * p.fold)
            cv.line(cx + lx, cy + 4, cx + lx - 1, cy + 4 + ln, "mauve")
        _wing(cv, keep, cx + 1, cy - 3, 1, 15.0, lift - 3.0, p.fold)
        if p.eye != "none":
            if p.eye == "shut":
                cv.put(cx + 6, cy - 1, "dusk")
            elif p.eye == "dazed":
                cv.put(cx + 6, cy - 1, "mauve")
                keep.add((cx + 6, cy - 1))
            else:
                _light(cv, keep, cx + 5, cy - 2, p.glow * (1.6 if p.eye == "hot" else 1.0))
        cv.put(cx + 8, cy + 1, "stone")  # a short bone beak
        keep.add((cx + 8, cy + 1))
        return _finish(cv, keep, p.melt)
    for side in (-1, 1):
        _wing(cv, keep, cx + side * 3, cy - 2 + (tilt * side), side, 23.0, lift + tilt * side, p.fold)
    body = m_ell(cx, cy, 5.5, 6.5) | m_ell(cx, cy + 6, 2.5, 2.5)
    cv.shade(body, ("void", "night", "wine"), ks=2, kl=1)
    for lx in (-2, 2):
        ln = 6 - round(5 * p.fold)
        cv.line(cx + lx, cy + 6, cx + lx + (1 if lx > 0 else -1), cy + 6 + ln, "mauve")
    # two short horns like his crown
    cv.put(cx - 3, cy - 7, "plum")
    cv.put(cx + 3, cy - 7, "plum")
    cv.put(cx - 4, cy - 8, "mauve")
    cv.put(cx + 4, cy - 8, "mauve")
    if view == "front" and p.eye != "none":
        m = m_ell(cx, cy - 1, 3.2, 2.6)
        cv.fill(m, "night")
        if p.eye == "shut":
            cv.line(cx - 2, cy - 1, cx + 2, cy - 1, "dusk")
        elif p.eye == "dazed":
            cv.put(cx, cy - 1, "mauve")
            keep.add((cx, cy - 1))
        else:
            _light(cv, keep, cx - 1, cy - 2, p.glow * (1.6 if p.eye == "hot" else 1.0))
    return _finish(cv, keep, p.melt)


def thornwing_anims() -> list:
    b = Q()
    flap = [q_(b, flap=-1.0, bob=2), q_(b, flap=-0.3, bob=1), q_(b, flap=0.8), q_(b, flap=0.2, bob=1)]
    return [
        ("routine", True, [110.0] * 4, flap),
        ("walk", True, [80.0] * 4, flap),
        ("tic", False, [90.0] * 5, [q_(b, flap=-1.0, bob=2), q_(b, flap=-1.0, bob=3, shake=1), q_(b, flap=-1.0, bob=3, shake=-1),
                                    q_(b, flap=-1.0, bob=3, shake=1, glow=1.3), q_(b, flap=0.2, bob=1)]),
        ("notice", False, [90.0, 160.0], [q_(b, flap=-1.0, bob=3, eye="hot"), q_(b, flap=0.4, bob=1, eye="hot", glow=1.4)]),
        ("tell_dive", False, [110.0] * 4, [q_(b, flap=-1.0, bob=3, eye="hot", glow=1.3), q_(b, flap=-1.0, bob=4, eye="hot", glow=1.6, fold=0.2),
                                          q_(b, flap=-0.8, bob=5, eye="hot", glow=1.9, fold=0.4, shake=1),
                                          q_(b, flap=-0.8, bob=5, eye="hot", glow=2.0, fold=0.5, shake=-1)]),
        ("commit_dive", True, [60.0] * 2, [q_(b, fold=1.0, eye="hot", glow=1.8, flap=-0.3), q_(b, fold=1.0, eye="hot", glow=1.6, flap=-0.1)]),
        ("recover_dive", False, [130.0, 200.0, 200.0, 170.0], [q_(b, flap=1.0, tilt=1.0, eye="dazed", glow=0.4),
                                                             q_(b, flap=0.8, tilt=0.7, eye="dazed", glow=0.3, bob=-1),
                                                             q_(b, flap=0.4, tilt=-0.4, eye="dazed", glow=0.5),
                                                             q_(b, flap=-0.4, tilt=0.0, eye="open", glow=0.8, bob=1)]),
        ("stagger", True, [110.0] * 3, [q_(b, flap=1.0, tilt=-1.0, eye="shut", glow=0.4, shake=1),
                                         q_(b, flap=0.8, tilt=-0.6, eye="shut", glow=0.5, shake=-1), q_(b, flap=0.5, tilt=-0.3, eye="dazed")]),
        ("death", False, [70.0, 80.0, 90.0, 100.0, 110.0, 120.0], [q_(b, flap=1.0, eye="hot", glow=2.0, tilt=1.0),
                                                                   q_(b, flap=1.0, fold=0.3, eye="shut", tilt=1.0, melt=0.3, bob=-2),
                                                                   q_(b, flap=1.0, fold=0.5, eye="none", tilt=0.6, melt=0.5, bob=-4),
                                                                   q_(b, flap=1.0, fold=0.6, eye="none", melt=0.7, bob=-6),
                                                                   q_(b, flap=1.0, fold=0.7, eye="none", melt=0.85, bob=-7),
                                                                   q_(b, flap=1.0, fold=0.8, eye="none", melt=1.0, bob=-8)]),
    ]


# ============================================================================================= sky_toll_jelly
TJ_W, TJ_H = 44, 62
TJ_AX, TJ_AY = 22, 42  # the anchor sits under its rim: the rings spread from there


def toll_jelly(view: str, p: Q) -> Image.Image:
    cv = Canvas(TJ_W, TJ_H)
    keep: set = set()
    cx = TJ_AX + round(p.shake)
    top = TJ_AY - 30 - round(p.bob)
    flare = p.pulse
    rx = 12.0 + 2.5 * flare - (1.0 if view == "side" else 0.0)
    ry = 10.0 - 1.5 * flare
    cy = top + ry
    # tentacles first (behind the bell): five wavy strands of 2 px beads
    for i in range(-2, 3):
        x0 = cx + i * (4.5 + flare)
        last = None
        n = 15 if i % 2 == 0 else 12
        for j in range(n):
            sway = math.sin(p.wave * math.tau + i * 1.3 + j * 0.42) * j * 0.22 * (1.0 - 0.7 * p.limp)
            pt = (round(x0 + sway), round(cy + 8 + j + p.limp * j * 0.35))
            col = "deep" if j > n - 4 else ("sky" if j % 5 == 2 else "blue")
            if last is not None:
                cv.line(last[0], last[1], pt[0], pt[1], col)
            last = pt
    # the clapper of stolen light, hanging inside the bell
    sw = round(p.swing * 3.0)
    for k in range(5):
        cv.put(cx + round(sw * k / 5.0), cy + 1 + k, "mauve")
    # the dome: cold glass over a dark body
    dome = m_ell(cx, cy, rx, ry)
    dome = {(x, y) for (x, y) in dome if y <= cy + 4}
    cv.shade(dome, ("deep", "blue", "sky"), ks=2, kl=1)
    inner = m_ell(cx, cy + 2, rx - 4, ry - 4)
    inner = {(x, y) for (x, y) in inner if y <= cy + 4}
    cv.fill(inner, "night")
    cv.fill({(x, y) for (x, y) in m_ell(cx - 3, cy - 4, 3.0, 2.0)}, "ice")  # glass shine
    # the bronze rim: his handbell's lip, riveted
    rim_y = cy + 4
    for x in range(round(cx - rx - 1), round(cx + rx + 2)):
        cv.put(x, rim_y, "plum")
        cv.put(x, rim_y + 1, "dusk")
        cv.put(x, rim_y + 2, "night")
    for x in range(round(cx - rx + 1), round(cx + rx), 4):
        cv.put(x, rim_y, "mauve")
    # the clapper's light, under the rim where it hits
    _light(cv, keep, cx + sw - 1, cy + 6, p.glow)
    # two feelers like his crown
    if view != "back":
        for d in (-1, 1):
            cv.line(cx + d * 6, cy - ry + 3, cx + d * 9, cy - ry - 4, "dusk")
            cv.put(cx + d * 9, cy - ry - 5, "ice" if p.eye not in ("shut", "none") else "mauve")
            if p.eye not in ("shut", "none"):
                keep.add((cx + d * 9, round(cy - ry - 5)))
    # its eyes: two cold pins in the dome (front only)
    if view == "front" and p.eye != "none":
        for d in (-1, 1):
            ex, ey = cx + d * 4, cy - 1
            if p.eye == "shut":
                cv.put(ex, ey, "deep")
            elif p.eye == "dazed":
                cv.put(ex, ey, "mauve")
                keep.add((ex, ey))
            else:
                cv.put(ex, ey, "cream" if p.eye == "hot" else "ice")
                keep.add((ex, ey))
    return _finish(cv, keep, p.melt)


def jelly_anims() -> list:
    b = Q()
    idle = [q_(b, pulse=-0.6, wave=0.0, bob=1), q_(b, pulse=0.0, wave=0.25, bob=2), q_(b, pulse=0.6, wave=0.5, bob=1), q_(b, pulse=0.0, wave=0.75)]
    return [
        ("routine", True, [170.0] * 4, idle),
        ("walk", True, [120.0] * 4, idle),
        ("tic", False, [110.0] * 4, [q_(b, swing=-1.0, glow=1.2), q_(b, swing=1.0, glow=1.4, shake=1), q_(b, swing=-0.6, glow=1.2), q_(b, swing=0.0)]),
        ("notice", False, [90.0, 160.0], [q_(b, pulse=-0.8, eye="hot", bob=2), q_(b, pulse=0.4, eye="hot", glow=1.3)]),
        ("tell_toll", False, [140.0] * 5, [q_(b, pulse=-0.6, swing=-0.6, glow=1.2, eye="hot", bob=2), q_(b, pulse=-0.9, swing=-1.0, glow=1.5, eye="hot", bob=3),
                                          q_(b, pulse=-1.0, swing=-1.0, glow=1.8, eye="hot", bob=3, shake=1),
                                          q_(b, pulse=-1.0, swing=-1.0, glow=2.0, eye="hot", bob=3, shake=-1),
                                          q_(b, pulse=-1.0, swing=-1.0, glow=2.0, eye="hot", bob=3, shake=1)]),
        ("commit_toll", False, [80.0, 120.0], [q_(b, pulse=1.0, swing=1.0, glow=2.0, eye="hot", bob=0), q_(b, pulse=0.8, swing=0.6, glow=1.6, eye="hot")]),
        ("recover_toll", False, [180.0] * 4, [q_(b, pulse=0.6, swing=0.3, glow=0.3, eye="dazed", limp=1.0, bob=-1),
                                             q_(b, pulse=0.4, swing=0.0, glow=0.2, eye="dazed", limp=1.0, bob=-2),
                                             q_(b, pulse=0.2, glow=0.4, eye="dazed", limp=0.7, bob=-1), q_(b, pulse=0.0, glow=0.8, limp=0.2)]),
        ("stagger", True, [110.0] * 3, [q_(b, pulse=0.8, swing=1.0, eye="shut", glow=0.4, shake=1, limp=0.8),
                                         q_(b, pulse=0.6, swing=-1.0, eye="shut", glow=0.5, shake=-1, limp=0.8), q_(b, pulse=0.4, eye="dazed", limp=0.5)]),
        ("death", False, [70.0, 80.0, 90.0, 100.0, 110.0, 120.0], [q_(b, pulse=1.0, eye="hot", glow=2.0), q_(b, pulse=0.8, eye="shut", melt=0.3, limp=1.0, bob=-2),
                                                                   q_(b, pulse=0.6, eye="none", melt=0.5, limp=1.0, bob=-4),
                                                                   q_(b, pulse=0.4, eye="none", melt=0.7, limp=1.0, bob=-6),
                                                                   q_(b, pulse=0.3, eye="none", melt=0.85, limp=1.0, bob=-7),
                                                                   q_(b, pulse=0.2, eye="none", melt=1.0, limp=1.0, bob=-8)]),
    ]


KINDS = {
    "thornwing": ("sky_thornwing", "The Thornwing (sky_thornwing)", thornwing, thornwing_anims, TW_W, TW_H, (TW_AX, TW_AY), 8.0, 6.0, [TW_AX, TW_AY - 8]),
    "jelly": ("sky_toll_jelly", "The Toll Jelly (sky_toll_jelly)", toll_jelly, jelly_anims, TJ_W, TJ_H, (TJ_AX, TJ_AY), 11.0, 9.0, [TJ_AX, TJ_AY - 22]),
}


def export(key: str, out_dir: Path = ART_ENEMIES) -> dict:
    kid, name, fn, anims, fw, fh, anchor, hit_r, body_r, centre = KINDS[key]
    cells: list = []
    anims_json: dict = {}
    for aname, loop, ms, poses in anims():
        dirs_json = {}
        for d in DIRS:
            rects = []
            for p in poses:
                im = fn(d, p)
                bb = im.getbbox()
                assert bb is None or (bb[0] > 0 and bb[1] > 0 and bb[2] < fw and bb[3] < fh), (kid, aname, d, bb)
                idx = len(cells)
                cells.append(im)
                rects.append([(idx % COLS) * fw, (idx // COLS) * fh, fw, fh])
            dirs_json[d] = {"row": rects[0][1] // fh, "frames": len(poses), "ms": ms, "rects": rects}
        anims_json[aname] = {"loop": loop, "frame": [fw, fh], "anchor": list(anchor), "dirs": dirs_json}
    rows = (len(cells) + COLS - 1) // COLS
    sheet = Image.new("RGBA", (COLS * fw, rows * fh), (0, 0, 0, 0))
    for i, im in enumerate(cells):
        sheet.alpha_composite(im, ((i % COLS) * fw, (i // COLS) * fh))
    assert_palette_clean(sheet, kid)
    out_dir.mkdir(parents=True, exist_ok=True)
    sheet.save(out_dir / f"{kid}.png")
    manifest = {"id": kid, "name": name, "version": 1, "palette": PAL, "sheet": f"{kid}.png",
                "sheet_size": [sheet.width, sheet.height], "frame": [fw, fh], "anchor": list(anchor),
                "directions": list(DIRS), "mirror_left": "side faces right; flip horizontally on anchor x for left",
                "animations": anims_json, "hit_radius": hit_r, "body_radius": body_r, "body_centre": centre}
    (out_dir / f"{kid}.json").write_text(json.dumps(manifest, indent=1) + "\n")
    print(f"{kid}: {sheet.width}x{sheet.height}, {len(cells)} frames")
    return manifest


def preview(path: Path) -> None:
    """Every anim's frames, front / back / side, 4x, on a night ground (for looking at it)."""
    rows = []
    for key in KINDS:
        kid, _n, fn, anims, fw, fh = KINDS[key][:6]
        for aname, _l, _ms, poses in anims():
            for d in DIRS:
                rows.append([fn(d, p) for p in poses])
    fw = max(r[0].width for r in rows)
    fh = max(r[0].height for r in rows)
    cols = max(len(r) for r in rows)
    out = Image.new("RGBA", (cols * fw, len(rows) * fh), PAL_RGBA("dusk"))
    for j, r in enumerate(rows):
        for i, im in enumerate(r):
            out.alpha_composite(im, (i * fw, j * fh))
    out = out.resize((out.width * 3, out.height * 3), Image.NEAREST)
    path.parent.mkdir(parents=True, exist_ok=True)
    out.save(path)


def PAL_RGBA(key: str) -> tuple:
    h = PAL[key].lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


if __name__ == "__main__":
    args = sys.argv[1:]
    if args and args[0] == "preview":
        preview(Path(args[1]))
    else:
        for k in (args or list(KINDS.keys())):
            export(k)
