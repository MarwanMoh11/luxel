"""Footings: every floor-standing object stands IN its ground (D5_GROUNDED, DEMO_STANDARDS 2026-12-05).

A post-pass over any theme painter's ground buffer (wired in registry.py, so every caller of paint_buffer gets it:
repaint, editor_paint, layers, render). For each object in the room JSON that stands on the floor (sort-layer scenery
and the kinds in KINDS), keyed off its position so it survives repaints:

  * a soft contact shadow: centred under the base, short (never a long cast shadow: the frog rule), the floor's own
    colours stepped down through the palette's SHADE ramp, dithered out at its edge;
  * a footing that matches the floor under it: on lawn a soil collar with roots and tufts; on paving a worn plinth
    slab with a dark joint and a chipped edge (moss in its joints outdoors); indoors a scuff ring of dust;
  * the "lip" (returned, written to <room>_footing.json by repaint.py, drawn by luxel/world/grounding.gd): floor pixels
    over the bottom 1-2 rows of the object's art and tufts/pebbles/dust crossing its base line, so the base line is
    broken by the floor.

Only floor tiles are touched (walls, water and voids never). Opt out per object with `"ground": false` on a scenery
entry or in an interactable's props. Rooms: DEMO_ROOMS, or any room whose JSON sets `"grounding": true`.
Knobs: AO_RX_PAD, AO_RY, TUFTS_PER_16PX, LIP_BLEED, LIP_BLEED2.
"""
from __future__ import annotations

import json
from functools import lru_cache
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image

from .kit import IX, LIGHT_IX, NAMES, RGB, SHADE_IX

REPO_ROOT = Path(__file__).resolve().parents[3]
PROPS_DIR = REPO_ROOT / "luxel" / "art" / "props"

DEMO_ROOMS = {"overworld", "cliff_foundry", "manor_gardens", "manor_r1", "manor_r2", "manor_r3", "manor_r4", "manor_r5",
              "manor_r6", "manor_r7", "manor_r8", "manor_r9", "manor_r10a", "manor_r10b", "manor_r11",
              "belfry_forecourt", "bell_yard"}
INDOOR_THEMES = {"manor", "manor_banquet", "manor_pantry", "manor_kitchen", "valet_workshop", "manor_vault",
                 "manor_cellar", "manor_ballroom", "verdict_balustrade", "manor_foyer"}
FLOOR_TILES = {"ground", "path", "bridge", "carpet", "grate", "stairs"}
GREEN = {IX[n] for n in ("pine", "teal", "jade", "lime")}
SKIP_SURFACE = {IX["void"]}  # never paint into the void (sky, chasms)

AO_RX_PAD = 3          # contact shadow reaches this far past the base on each side
AO_RY = (2, 4)         # contact shadow half-height range (px), scaled by base width
AO_CORE = 0.32         # inside this (1 - d) the contact shadow is solid; outside it dithers out
CROWN_CORE = 0.55      # a tree's canopy occlusion is solid inside this d, dithered beyond
TUFTS_PER_16PX = 1.3   # lip tufts (clumps) on lawn per 16 px of base
LIP_BLEED = 0.42       # share of base columns whose bottom pixel takes the floor's colour
LIP_BLEED2 = 0.16      # ... and the pixel above it
LIP_BLEED_OUTLINE = 0.72  # ... when that bottom row is a baked dark outline (the sticker edge)
# Round 2 (overworld, bell_yard, belfry_forecourt first; the Manor rooms wait for the coordinator's go):
# a sprite's baked dark rim row is replaced whole by the floor one step shaded, with no extra crevice under it, and
# bell frames stand each post on a half-sunk plinth stone.
R2_ROOMS = set(DEMO_ROOMS)  # round 3: every demo room
LONG_BASE = 24         # bases wider than this (cottages, stalls) dissolve lightly: a long ragged edge reads as a skirt
LIP_BLEED_LONG = 0.22
TUFTS_LONG = 2.4       # clumps per 16 px along a long base (houses, stalls) so its edge isn't a ruler line
DUST = 0.14            # indoor: share of the scuff ring that holds a grey dust pixel

# Interactable kinds that stand on the floor and are drawn in code or from island<N>_props: (sheet prop or None,
# half width, art bottom relative to the foot, spans). spans None = one span -hw..hw. Kinds that move (carts, push
# screens, hopping clocks), hang on walls, sit in doors or are characters are not listed (no footing).
SHEET_KINDS = {"road_lamp": "road_lamp", "chest": "chest", "waystone": "waystone", "rest_shrine": "rest_shrine",
               "shrine": "shrine"}
KINDS: dict[str, tuple[int, int, list[tuple[int, int]] | None]] = {
    "bell": (9, 5, [(-9, -6), (5, 8)]),
    "lore_stone": (7, 4, None),
    "brazier": (6, 5, None),
    "state_lever": (9, 5, None),        # _draw_lever: bevel box (-9, -3, 18, 9)
    "arcade_booth": (19, 0, [(-19, 19), (27, 33), (40, 46)]),  # counter + the wheel trestle feet (sets_arcade_booth.py)
    "ow_carillon_trial": (9, 5, None),  # bevel box (-9, -8, 18, 13) + medal row to y 5
    "bf_vow_lamp": (5, 2, None),
    "mb_pillar": (9, 2, None),
    "cf_mould": (8, 7, None),
    "mn_hood_altar": (8, 2, None),
    "mv_evidence": (9, 2, None),
    "lantern_hook": (2, 0, None),
}
BELL_LOOKS_OFF = {"bracket", "jamb", "hang", "wall", "fork"}  # hung from walls/jambs; the fork box has its own base
# Objects the game removes at load (Bell Isle drops the dash shrine; the demo drops the arch bell with its gate):
# a footing there would be a ghost.
SKIP_IDS = {"shrine_dash", "bell_arch_dawn"}


def enabled_for(meta: dict[str, Any]) -> bool:
    if "grounding" in meta:
        return bool(meta["grounding"])
    return int(meta.get("island_id", 0) or 0) == 1 and str(meta.get("id", "")) in DEMO_ROOMS


@lru_cache(maxsize=64)
def _sheet(sheet: str) -> tuple[dict, np.ndarray] | None:  # (sheet json, RGBA pixels)
    name = sheet if sheet.endswith(".json") else sheet + ".json"
    jp = PROPS_DIR / name
    if not jp.exists():
        return None
    data = json.loads(jp.read_text(encoding="utf-8"))
    png = PROPS_DIR / str(data.get("sheet", jp.with_suffix(".png").name))
    if not png.exists():
        return None
    rgba = np.asarray(Image.open(png).convert("RGBA"))
    return data, rgba


@lru_cache(maxsize=512)
def _profile(sheet: str, key: str, flip: bool) -> tuple[tuple[tuple[int, int], ...], int, int, int, bool] | None:
    """Bottom profile of a prop's first frame, relative to its anchor: ((x, bottom_y) per opaque column), min bottom."""
    sh = _sheet(sheet)
    if sh is None:
        return None
    data, rgba = sh
    alpha = rgba[:, :, 3] > 0
    p = data.get("props", {}).get(key)
    if not isinstance(p, dict) or not p.get("rects"):
        return None
    x0, y0, w, h = (int(v) for v in p["rects"][0])
    anc = p.get("anchor", data.get("anchor", [w // 2, h]))
    ax, ay = int(anc[0]), int(anc[1])
    a = alpha[y0:y0 + h, x0:x0 + w]
    lum = rgba[y0:y0 + h, x0:x0 + w, :3].astype(np.int32).sum(axis=2)
    cols: list[tuple[int, int]] = []
    dark = 0
    for cx in range(w):
        ys = np.nonzero(a[:, cx])[0]
        if ys.size:
            dx = cx - ax
            cols.append((-dx - 1 if flip else dx, int(ys[-1]) - ay))
            dark += int(lum[int(ys[-1]), cx] < 150)
    if not cols:
        return None
    low = max(b for _, b in cols)
    # the base: columns whose bottom is within 3 px of the lowest row (legs, plinth), not overhangs
    base = tuple(sorted((x, b) for x, b in cols if b >= low - 3))
    tops = [int(np.nonzero(a[:, cx])[0][0]) for cx in range(w) if a[:, cx].any()]
    tall = (low + ay) - min(tops) + 1  # tops are frame rows, low is anchor-relative
    crown = (max(x for x, _ in cols) - min(x for x, _ in cols) + 1) if tall >= 30 else 0
    outline = dark >= 0.6 * len(cols)  # a baked dark bottom outline: the "sticker edge" to dissolve
    return base, low, crown, tall, outline


def _dust(ix: int) -> int:
    """Indoor dust: a grey step up, never a saturated one (LIGHT of plum/wine is wine/coral: reads as red noise)."""
    n = NAMES[ix]
    if n in ("void", "night"):
        return IX["dusk"]
    if n in ("dusk", "plum", "wine", "coral", "deep", "pine"):
        return IX["mauve"]
    return LIGHT_IX[ix]


def _dust_ok(ix: int) -> bool:
    """Dust on wood/stone floors only; on a red or rose rug any grey reads as blue specks."""
    return NAMES[ix] not in ("wine", "coral", "rose", "apricot", "gold")


def _runs(cols: tuple[tuple[int, int], ...]) -> list[list[tuple[int, int]]]:
    """Split a base profile into runs of touching columns: an arch's two piers, a stand's feet, a bell frame's legs."""
    out: list[list[tuple[int, int]]] = []
    for c in sorted(cols):
        if out and c[0] - out[-1][-1][0] <= 1:
            out[-1].append(c)
        else:
            out.append([c])
    return out


def _h(x: int, y: int, s: int) -> float:
    v = (x * 374761393 + y * 668265263 + s * 2246822519) & 0xFFFFFFFF
    v = ((v ^ (v >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((v ^ (v >> 16)) & 0xFFFF) / 65535.0


def _objects(meta: dict[str, Any]) -> list[dict[str, Any]]:
    out: list[dict[str, Any]] = []
    for s in meta.get("scenery", []) or []:
        if not isinstance(s, dict) or str(s.get("layer", "sort")).lower() != "sort" or s.get("ground") is False:
            continue
        pos = s.get("pos", [0, 0])
        x, y = int(round(float(pos[0]))), int(round(float(pos[1])))
        prof = _profile(str(s.get("sheet", "")), str(s.get("prop", "")), bool(s.get("flip_x", False)))
        if prof is None:
            continue
        base, low, crown, _tall, outline = prof
        out.append({"key": f"s:{s.get('prop')}@{x},{y}", "x": x, "y": y, "cols": base, "bottom": low, "crown": crown,
                    "outline": outline})
    for it in meta.get("interactables", []) or []:
        if not isinstance(it, dict):
            continue
        kind = str(it.get("kind", ""))
        props = it.get("props", {}) if isinstance(it.get("props"), dict) else {}
        if props.get("ground") is False or it.get("layer") or str(it.get("id", "")) in SKIP_IDS:
            continue
        pos = it.get("pos", [0, 0])
        x, y = int(round(float(pos[0]))), int(round(float(pos[1])))
        if kind in SHEET_KINDS:
            prof = _profile("island1_props", SHEET_KINDS[kind], False)
            if prof is None:
                continue
            base, low, crown, _tall, outline = prof
            out.append({"key": f"i:{it.get('id')}", "x": x, "y": y, "cols": base, "bottom": low, "crown": 0,
                        "outline": outline})
        elif kind in KINDS:
            if kind == "bell" and str(props.get("look", "")) in BELL_LOOKS_OFF:
                continue
            hw, bottom, spans = KINDS[kind]
            if kind == "bell" and props.get("look"):
                spans = None
                hw, bottom = (10, 0) if str(props.get("look")) == "fork" else (6, bottom)
            sp = spans or [(-hw, hw)]
            cols = tuple((cx, bottom) for a, b in sp for cx in range(a, b + 1))
            out.append({"key": f"i:{it.get('id')}", "x": x, "y": y, "cols": cols, "bottom": bottom, "coded": True,
                        "plinth": kind == "bell" and spans is not None})
    return out


def apply(buf: np.ndarray, grid: list[list[str]], ts: int, meta: dict[str, Any]) -> tuple[np.ndarray, dict[str, Any]]:
    """Paint footings into `buf` (in place) and return the lip data for <room>_footing.json."""
    if not enabled_for(meta):
        return buf, {}
    H, W = buf.shape
    th, tw = len(grid), (len(grid[0]) if grid else 0)
    indoor = str(meta.get("theme", "")).strip().lower() in INDOOR_THEMES
    r2 = str(meta.get("id", "")) in R2_ROOMS or bool(meta.get("grounding_r2", False))
    floor_ok = np.zeros((H, W), dtype=bool)
    for ty in range(th):
        row = grid[ty]
        for tx in range(tw):
            if row[tx] in FLOOR_TILES:
                floor_ok[ty * ts:(ty + 1) * ts, tx * ts:(tx + 1) * ts] = True
    floor_ok &= ~np.isin(buf, list(SKIP_SURFACE))
    objs = _objects(meta)
    lips: dict[str, Any] = {}
    colors: list[str] = []
    cindex: dict[int, int] = {}

    def col(ix: int) -> int:
        if ix not in cindex:
            cindex[ix] = len(colors)
            r, g, b = RGB[NAMES[ix]]
            colors.append("#%02x%02x%02x" % (r, g, b))
        return cindex[ix]

    def ok(px: int, py: int) -> bool:
        return 0 <= px < W and 0 <= py < H and bool(floor_ok[py, px])

    orig = buf.copy()
    for o in objs:
        x, y, cols = o["x"], o["y"], o["cols"]
        if not cols:
            continue
        xs = [c[0] for c in cols]
        x0, x1 = min(xs), max(xs)
        by = y + int(o["bottom"])          # the base's lowest art row, world y
        cx = x + (x0 + x1) // 2
        hw = max(2, (x1 - x0 + 1) // 2)
        if not ok(cx, by + 1) and not ok(cx, by + 2):
            continue  # stands on a wall/void (wall-mounted art, a ledge): nothing to ground into
        # floor material: the most common colour in a band just in front of and beside the base
        sample = [int(orig[py, px]) for py in range(by + 1, by + 5) for px in range(cx - hw - 4, cx + hw + 5) if ok(px, py)]
        if not sample:
            continue
        vals, counts = np.unique(np.array(sample), return_counts=True)
        floor_ix = int(vals[np.argmax(counts)])
        green_share = sum(1 for v in sample if v in GREEN) / len(sample)
        mat = "lawn" if green_share >= 0.45 else ("indoor" if indoor else "paving")
        seed = (x * 31 + y * 17) & 0xFFFF

        runs = _runs(cols)
        green_pix = lambda px, py: int(orig[py, px]) in GREEN  # noqa: E731
        for run in runs:
            rxs = [c[0] for c in run]
            r0, r1 = min(rxs), max(rxs)
            rby = y + max(c[1] for c in run)
            rcx = x + (r0 + r1) // 2
            rhw = max(1, (r1 - r0 + 1) // 2)
            # 1. footing under/around this run of the base (painted first, so the shadow darkens it too)
            if mat == "paving" and r1 - r0 >= 4:
                px0, px1 = x + r0 - 2, x + r1 + 2
                for py in range(rby, rby + 3):
                    for px in range(px0, px1 + 1):
                        if not ok(px, py) or green_pix(px, py):
                            continue
                        edge = px in (px0, px1) and py <= rby + 1  # side seams only: a front joint reads as a pad
                        if not edge:
                            continue
                        if (px in (px0, px1)) and py == rby + 2 and _h(px, py, seed) < 0.7:
                            continue  # chipped corners: no clean rectangle
                        if py == rby + 2 and _h(px, py, seed + 5) < 0.12:
                            continue  # a worn gap in the joint
                        buf[py, px] = SHADE_IX[orig[py, px]]
                        if not indoor and py == rby + 2 and _h(px, py, seed + 3) < 0.06:
                            buf[py, px] = IX["pine"]  # moss in the joint, rarely
                for k, sx in enumerate((px0, px1)):  # a hairline crack out of a corner
                    if _h(sx, rby, seed + 7 + k) < 0.45:
                        for j in range(1, 3):
                            qx, qy = sx + (-j if k == 0 else j), rby + 2 + j // 2
                            if ok(qx, qy) and not green_pix(qx, qy):
                                buf[qy, qx] = SHADE_IX[orig[qy, qx]]
            elif mat == "lawn":
                for c_x, c_b in run:
                    for dx_, dy_ in ((-1, 0), (1, 0), (0, 1)):
                        px, py = x + c_x + dx_, y + c_b + dy_
                        if ok(px, py) and green_pix(px, py) and _h(px, py, seed + 2) < 0.7:
                            buf[py, px] = IX["dusk"] if _h(px, py, seed + 4) < 0.5 else IX["plum"]  # bare soil collar
                if r1 - r0 >= 3:
                    for k, (rx_, dirx) in enumerate(((x + r0, -1), (x + r1, 1))):  # roots out of the run's ends
                        if _h(k, seed + r0, 6) < 0.35:
                            continue
                        for j in range(1, 3 + int(_h(k, seed + r0, 8) * 2)):
                            qx, qy = rx_ + dirx * j, rby + (j // 2)
                            if ok(qx, qy) and green_pix(qx, qy):
                                buf[qy, qx] = SHADE_IX[orig[qy, qx]]
            elif _dust_ok(floor_ix):  # indoor: a scuffed ring of dust where brooms never reach
                drx, dry = rhw + 4, 3
                for py in range(rby, rby + dry + 2):
                    for px in range(rcx - drx - 1, rcx + drx + 2):
                        if not ok(px, py):
                            continue
                        d = ((px - rcx) / drx) ** 2 + ((py - rby) / dry) ** 2
                        if 0.85 <= d <= 1.3 and _h(px, py, seed + 9) < DUST:
                            buf[py, px] = _dust(int(orig[py, px]))
            # 2. contact shadow: centred, short, dithered out; thin legs get a small one each
            pad = AO_RX_PAD if r1 - r0 >= 6 else 2
            rx = rhw + pad
            ry = int(np.clip(round(rhw * 0.35), AO_RY[0], AO_RY[1]))
            for py in range(rby - ry, rby + ry + 1):
                for px in range(rcx - rx, rcx + rx + 1):
                    if not ok(px, py):
                        continue
                    d = ((px - rcx) / rx) ** 2 + ((py - rby) / max(1, ry)) ** 2
                    if d > 1.0:
                        continue
                    t = 1.0 - d
                    if t > AO_CORE or _h(px, py, seed + 11) < t * 1.8:
                        buf[py, px] = SHADE_IX[buf[py, px]]
            for c_x, c_b in run:  # occlusion crevice: right under each foot one step deeper
                if r2 and o.get("outline"):
                    break  # its rim row becomes the contact (lip); a crevice under it would be a second dark bar
                px, py = x + c_x, y + c_b + 1
                if ok(px, py) and buf[py, px] != SHADE_IX[SHADE_IX[orig[py, px]]]:
                    buf[py, px] = SHADE_IX[buf[py, px]]
                if r1 - r0 >= 4 and ok(px, py + 1) and (px + py) % 2 == 0 and buf[py + 1, px] != SHADE_IX[SHADE_IX[orig[py + 1, px]]]:
                    buf[py + 1, px] = SHADE_IX[buf[py + 1, px]]
        crown = int(o.get("crown", 0))
        if crown > (x1 - x0 + 1) * 2:  # a tree or tall crown: the sky it hides leaves a wider, sparser occlusion
            crx, cry = int(crown * 0.42), int(np.clip(crown * 0.14, 3, 7))
            for py in range(by - cry, by + cry + 1):
                for px in range(cx - crx, cx + crx + 1):
                    if not ok(px, py):
                        continue
                    d = ((px - cx) / crx) ** 2 + ((py - by) / cry) ** 2
                    if d <= 1.0 and (d < CROWN_CORE or _h(px, py, seed + 12) < (1.0 - d) * 1.4) \
                            and buf[py, px] != SHADE_IX[SHADE_IX[orig[py, px]]]:
                        buf[py, px] = SHADE_IX[buf[py, px]]

        plinth_lip: list[list[int]] = []
        if r2 and o.get("plinth"):
            for run in runs:  # a half-sunk plinth stone under each post: lit top, dark foot, chipped corner
                rxs = [c[0] for c in run]
                sx0, sx1 = x + min(rxs) - 1, x + max(rxs) + 1
                rby = y + max(c[1] for c in run)
                for py in range(rby - 1, rby + 2):
                    for px in range(sx0, sx1 + 1):
                        if not ok(px, py):
                            continue
                        if py == rby + 1 and px in (sx0, sx1) and _h(px, py, seed + 51) < 0.6:
                            continue
                        n = "stone" if py == rby - 1 else ("dusk" if (py == rby + 1 or px == sx1) else "mauve")
                        buf[py, px] = IX[n]
                for px in range(sx0 - 1, sx1 + 2):  # its own tight contact one row under it
                    if ok(px, rby + 2):
                        buf[rby + 2, px] = SHADE_IX[orig[rby + 2, px]]
                for c_x, c_b in run:  # the post goes INTO the stone: its top two rows drawn over the post's foot
                    plinth_lip.append([c_x, c_b - 1, col(IX["stone"])])
                    plinth_lip.append([c_x, c_b, col(IX["mauve"] if x + c_x < sx1 else IX["dusk"])])

        # 3. the lip, drawn over the art at run time (relative to the object's foot)
        lip: list[list[int]] = list(plinth_lip)
        bleed = (LIP_BLEED_OUTLINE if (x1 - x0) <= LONG_BASE else LIP_BLEED_LONG) if o.get("outline") else LIP_BLEED
        rim = r2 and bool(o.get("outline")) and (x1 - x0) <= LONG_BASE
        for c_x, c_b in cols:
            if plinth_lip:
                break  # the stone is the footing; floor bleed over it would undo it
            wx, wy = x + c_x, y + c_b
            if rim:  # the whole baked rim row becomes the floor, one step shaded: the body sits in its shadow
                if ok(wx, wy):
                    lip.append([c_x, c_b, col(int(SHADE_IX[orig[wy, wx]]))])
                continue
            if ok(wx, wy + 1) and _h(wx, wy, seed + 13) < bleed:
                # the shadowed floor right there: the hard bottom line dissolves into its own contact shadow
                lip.append([c_x, c_b, col(int(buf[wy, wx] if (o.get("outline") and ok(wx, wy)) else buf[min(wy + 1, H - 1), wx]))])
                if _h(wx, wy, seed + 14) < LIP_BLEED2 / max(LIP_BLEED, 0.01):
                    lip.append([c_x, c_b - 1, col(int(buf[min(wy + 1, H - 1), wx]))])
        for run in runs:
            rxs = [c[0] for c in run]
            r0, r1 = min(rxs), max(rxs)
            width = r1 - r0 + 1
            if plinth_lip and mat != "lawn":
                continue
            if plinth_lip:  # on a lawn the stone gets one tuft at its outer side
                r0, r1, width = r0 - 2, r1 + 2, 1
            if mat == "lawn":
                # clumps, not a fringe: a few tufts at irregular places, mostly at the run's ends
                n = max(1, int(width * (TUFTS_LONG if width > LONG_BASE else TUFTS_PER_16PX) / 16.0 + 0.999))
                tuft_hi = LIGHT_IX[floor_ix] if floor_ix in GREEN else IX["jade"]
                spots = [r0 - 1, r1 + 1] + [r0 + int(_h(k, seed + r0, 21) * width) for k in range(max(0, n - 2))]
                for k, tx_ in enumerate(spots[:max(n, 2) if width >= 4 else 1]):
                    if _h(k, seed + tx_, 20) < 0.25:
                        continue
                    bot = max((b for cx_, b in run if abs(cx_ - tx_) <= 1), default=o["bottom"])
                    if not ok(x + tx_, y + bot + 2):
                        continue
                    hgt = 1 + int(_h(k, seed + tx_, 22) * 3)
                    lip.append([tx_, bot + 2 - hgt, col(tuft_hi if _h(k, seed, 24) < 0.6 else floor_ix), 1, hgt])
                    if hgt >= 2 and _h(k, seed + tx_, 23) < 0.5:
                        lean = 1 if _h(k, seed + tx_, 25) < 0.5 else -1
                        lip.append([tx_ + lean, bot + 3 - hgt, col(floor_ix), 1, hgt - 1])
            elif mat == "paving":
                for k in range(max(1, width // 14)):
                    tx_ = r0 + int(_h(k, seed + r0, 31) * width)
                    bot = max((b for cx_, b in run if abs(cx_ - tx_) <= 1), default=o["bottom"])
                    if ok(x + tx_, y + bot + 1):
                        lip.append([tx_, bot + 1, col(LIGHT_IX[floor_ix])])
            elif _dust_ok(floor_ix):
                for k in range(max(1, width // 12)):
                    tx_ = r0 + int(_h(k, seed + r0, 41) * width)
                    bot = max((b for cx_, b in run if abs(cx_ - tx_) <= 1), default=o["bottom"])
                    lip.append([tx_, bot, col(_dust(floor_ix))])
        lips[o["key"]] = {"pos": [x, y], "mat": mat, "lip": lip}
    if not lips:
        return buf, {}
    return buf, {"v": 1, "colors": colors, "objects": lips}


def wrap_painter(painter: Any) -> None:
    """Make every paint_buffer call on this painter add the footings (and put the lip data in ctx['footing'])."""
    if getattr(painter, "_lx_footings", False):
        return
    orig = painter.paint_buffer

    def paint_buffer(grid, ts=16, meta=None, organic_override=None):  # type: ignore[no-untyped-def]
        buf, ctx = orig(grid, ts=ts, meta=meta, organic_override=organic_override)
        if meta and enabled_for(meta) and not meta.get("_layer_paint"):
            buf, data = apply(buf, grid, ts, meta)
            if isinstance(ctx, dict):
                ctx["footing"] = data
        return buf, ctx

    painter.paint_buffer = paint_buffer
    painter._lx_footings = True


def sidecar_text(data: dict[str, Any]) -> str:
    return json.dumps(data, separators=(",", ":"), sort_keys=True) + "\n" if data else ""
