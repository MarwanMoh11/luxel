#!/usr/bin/env python3
"""The night look for every non-boss foe (D4C N1, 2026-12-04; docs/fullgame/compete/work/BRIEF_DEC4C.md).

A foe is a piece of the night that steals light: a dark body (void, night, deep, dusk, plum, wine, mauve), one thin
cool rim on its lit side, one cold eye, and the small stolen glow it carries. Nothing else is bright.

This is the library: every generator in tools/epic/creatures/ for a non-boss foe ends with
`night_theme.wrap_spec(SPEC, **night_theme.cfg_for(id))`, so its frames go through `night_frame`: a value-ordered
LUT into the dark end, the eye (sky/ice markers or a creature.eye() socket) and the stolen glow kept bright, no
single-pixel speckle, one cool rim on the lit side. Hand-tuned kinds live in KINDS, the rest share one rule
(AUTO_LUT + shared_cfg, SPECIAL for kinds whose light is their identity).
Sheets with no generator left, previews and before/afters: tools/epic/night_preview.py (the CLI).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

REPO = Path(__file__).resolve().parents[2]
ENEMIES = REPO / "luxel" / "art" / "enemies"
ISLAND1 = REPO / "luxel" / "art" / "islands" / "1"
WORK = REPO / "docs" / "fullgame" / "compete" / "work" / "d4c_n1"
DAY = WORK / "day"   # the day sheets of kinds with no generator, kept so `sheet` is repeatable

PAL = {
    "void": "#0d0b1e", "night": "#211a3b", "dusk": "#3d2c5c", "plum": "#6a3d6f",
    "wine": "#a0466a", "coral": "#e2725b", "apricot": "#f5a96a", "gold": "#ffd98c", "cream": "#fff4dc",
    "pine": "#1d3d4c", "teal": "#2b6b68", "jade": "#4c9e78", "lime": "#a3cf7d",
    "deep": "#263873", "blue": "#3e6db0", "sky": "#78a9da", "ice": "#c7e5ef",
    "mauve": "#8a6e91", "stone": "#c2a7ae", "rose": "#ec9fa8",
}
RGB = {k: (int(v[1:3], 16), int(v[3:5], 16), int(v[5:7], 16)) for k, v in PAL.items()}
NAME = {v: k for k, v in RGB.items()}


def luma(c: tuple[int, int, int]) -> float:
    return (0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]) / 255.0



# --------------------------------------------------------------------------------------------------------------
# The remap: day colour -> night colour by role
# --------------------------------------------------------------------------------------------------------------
# Value is kept in order, compressed into the dark end: the brightest body tone is mauve, most of a body lands on
# night / dusk / deep. Cool sources (greens, blues) go to the deep-blue side, warm ones to the dusk-plum-wine side.
LUT_SOFT = {   # sprites that are already dark (a robe, a pew): bright tones fall, the darks stay
    "void": "void", "night": "night", "dusk": "dusk", "deep": "deep", "pine": "night", "plum": "plum",
    "teal": "deep", "wine": "wine", "blue": "deep", "mauve": "mauve", "jade": "dusk", "coral": "wine",
    "sky": "deep", "stone": "mauve", "rose": "plum", "apricot": "wine", "lime": "plum", "gold": "mauve",
    "ice": "mauve", "cream": "mauve",
}
LUT_MID = {    # one step down, kept in value order
    "void": "void", "night": "night", "pine": "night", "dusk": "dusk", "deep": "deep", "plum": "dusk",
    "teal": "deep", "wine": "plum", "blue": "deep", "mauve": "plum", "jade": "deep", "coral": "wine",
    "sky": "deep", "stone": "plum", "rose": "plum", "apricot": "wine", "lime": "plum", "gold": "mauve",
    "ice": "mauve", "cream": "mauve",
}
LUT_STRONG = {  # bright storybook sprites: the whole value range drops into the night, order kept
    "void": "void", "night": "night", "pine": "night", "dusk": "night", "deep": "night", "plum": "night",
    "teal": "night", "wine": "dusk", "blue": "deep", "mauve": "dusk", "jade": "deep", "coral": "plum",
    "sky": "deep", "stone": "plum", "rose": "plum", "apricot": "plum", "lime": "deep", "gold": "mauve",
    "ice": "mauve", "cream": "mauve",
}
LUTS = {"soft": LUT_SOFT, "mid": LUT_MID, "strong": LUT_STRONG, "none": {}}
# the cold eye markers every generator draws its eyes with (sky iris, ice glint): kept bright, up to 6 px a cluster
EYE = {"sky": "sky", "ice": "ice"}
EYE_MAX = {"sky": 6, "ice": 6}
BODY = {"void", "night", "dusk", "deep", "plum", "wine", "mauve"}
RIM = {"void": "deep", "night": "blue", "dusk": "blue", "deep": "blue", "plum": "blue", "wine": "blue",
       "mauve": "blue", "pine": "deep"}


def _components(names: list[list[str | None]], keep: set[str]) -> dict[tuple[int, int], int]:
    """Size of the 8-connected cluster of keep-coloured pixels each keep pixel belongs to."""
    h, w = len(names), len(names[0])
    size: dict[tuple[int, int], int] = {}
    seen: set[tuple[int, int]] = set()
    for y in range(h):
        for x in range(w):
            if names[y][x] not in keep or (x, y) in seen:
                continue
            stack, comp = [(x, y)], []
            seen.add((x, y))
            while stack:
                cx, cy = stack.pop()
                comp.append((cx, cy))
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        nx, ny = cx + dx, cy + dy
                        if 0 <= nx < w and 0 <= ny < h and (nx, ny) not in seen and names[ny][nx] in keep:
                            seen.add((nx, ny))
                            stack.append((nx, ny))
            for c in comp:
                size[c] = len(comp)
    return size


def night_frame(img: Image.Image, lut: str | dict = "mid", keep: dict[str, str] | None = None,
                keep_max: int | dict[str, int] = 6, over: dict[str, str] | None = None, rim: bool = True,
                anchor_y: int | None = None, despeckle: bool = True,
                zones: list[tuple[tuple[int, int, int, int], dict[str, str]]] | None = None,
                near: list[tuple[str, tuple[str, ...], int, str]] | None = None,
                eyes: dict | None = None, socket_eyes: bool = False) -> Image.Image:
    """Remap one finished frame to the night look.

    keep: day colour -> colour it keeps as (the eye, the stolen glow), only in clusters of at most keep_max px
          (bigger clusters of those colours are body and go through the LUT).
    eyes: {"colours": (...), "max": 16, "socket": "night", "glow": "ice", "pupil": (...), "min": 2}: each small
          cluster of eye colours (an eye white) becomes a dark socket with one cold glowing point (its pupil, or
          the pixel nearest its middle when it has none). Bigger clusters of those colours are body.
    near: [(day, neighbour colours, min count of 8-neighbours in them, night)]: a pupil inside an eye white.
    over: per-kind LUT overrides. zones: [(x0, y0, x1, y1), {day: night}] overrides inside a box (a lamp, a belly).
    rim: one cool pixel on the lit (left/top) silhouette edge, never at or below the feet line (the baked shadow).
    """
    keep = keep or {}
    table = dict(LUTS[lut] if isinstance(lut, str) else lut)
    table.update(over or {})
    src = img.convert("RGBA")
    w, h = src.size
    px = src.load()
    names: list[list[str | None]] = [[None] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a:
                names[y][x] = NAME.get((r, g, b), "night")
    comp = _components(names, set(keep)) if keep else {}
    eye_set: dict[tuple[int, int], str] = {}
    if socket_eyes:
        # creature.eye(): an iris of <= 4 px boxed in a void socket -> a cold iris with one ice glint
        lit_names = [[(c if c not in (None, "void") else None) for c in row] for row in names]
        sz = _components(lit_names, {c for c in PAL if c != "void"})
        for (ex, ey), n_ in sz.items():
            if n_ > 4:
                continue
            ok = True
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                q = (ex + dx, ey + dy)
                if not (0 <= q[0] < w and 0 <= q[1] < h):
                    ok = False
                    break
                qn = names[q[1]][q[0]]
                if qn != "void" and sz.get(q, 99) > 4:
                    ok = False
                    break
            if ok:
                eye_set[(ex, ey)] = "ice" if luma(RGB[names[ey][ex]]) > 0.7 else "sky"
    if eyes:
        cols = set(eyes["colours"])
        csize = _components(names, cols)
        seen_e: set[tuple[int, int]] = set()
        for (ex, ey), sz in csize.items():
            if (ex, ey) in seen_e or not (eyes.get("min", 2) <= sz <= eyes.get("max", 16)):
                continue
            stack, cl = [(ex, ey)], []
            seen_e.add((ex, ey))
            while stack:
                cx, cy = stack.pop()
                cl.append((cx, cy))
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        q = (cx + dx, cy + dy)
                        if q not in seen_e and 0 <= q[0] < w and 0 <= q[1] < h and names[q[1]][q[0]] in cols:
                            seen_e.add(q)
                            stack.append(q)
            cset = set(cl)
            pupils = []
            for (cx, cy) in cl:
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        q = (cx + dx, cy + dy)
                        if q in cset or not (0 <= q[0] < w and 0 <= q[1] < h):
                            continue
                        if names[q[1]][q[0]] in eyes.get("pupil", ()):
                            k = sum(1 for a in (-1, 0, 1) for b in (-1, 0, 1) if (q[0] + a, q[1] + b) in cset)
                            if k >= 3 and q not in pupils:
                                pupils.append(q)
            for c in cl:
                eye_set[c] = eyes.get("socket", "night")
            if pupils:
                # one glowing pixel per pupil (a group of touching pupil pixels), the most enclosed one
                left = set(pupils)
                order = list(pupils)
                groups = 0
                while left and groups < eyes.get("pupils", 2):
                    seed = next(q for q in order if q in left)
                    left.discard(seed)
                    grp, st = [seed], [seed]
                    while st:
                        a = st.pop()
                        for dx in (-1, 0, 1):
                            for dy in (-1, 0, 1):
                                b2 = (a[0] + dx, a[1] + dy)
                                if b2 in left:
                                    left.discard(b2)
                                    grp.append(b2)
                                    st.append(b2)
                    for q in grp:
                        eye_set[q] = eyes.get("pupil_socket", eyes.get("socket", "night"))
                    best = max(grp, key=lambda q: (sum(1 for a in (-1, 0, 1) for b in (-1, 0, 1)
                                                       if (q[0] + a, q[1] + b) in cset), -q[1], -q[0]))
                    eye_set[best] = eyes.get("glow", "ice")
                    groups += 1
            elif eyes.get("need_pupil"):
                pass
            else:
                mx = sum(c[0] for c in cl) / len(cl)
                my = sum(c[1] for c in cl) / len(cl)
                best = min(cl, key=lambda c: (c[0] - mx) ** 2 + (c[1] - my) ** 2)
                eye_set[best] = eyes.get("glow", "ice")
    out: list[list[str | None]] = [[None] * w for _ in range(h)]
    lit: set[tuple[int, int]] = set()
    for y in range(h):
        for x in range(w):
            n = names[y][x]
            if n is None:
                continue
            zt = eye_set.get((x, y))
            for day, nb_set, need, night_c in near or ():
                if zt is not None:
                    break
                if n != day:
                    continue
                cnt = 0
                for dy in (-1, 0, 1):
                    for dx in (-1, 0, 1):
                        if (dx or dy) and 0 <= x + dx < w and 0 <= y + dy < h and names[y + dy][x + dx] in nb_set:
                            cnt += 1
                if cnt >= need:
                    zt = night_c
                    break
            for (x0, y0, x1, y1), zmap in zones or ():
                if zt is not None:
                    break
                if x0 <= x < x1 and y0 <= y < y1 and n in zmap:
                    zt = zmap[n]
                    break
            if zt is not None:
                out[y][x] = zt
                lit.add((x, y))
            elif n in keep and comp.get((x, y), 999) <= (keep_max.get(n, 6) if isinstance(keep_max, dict) else keep_max):
                out[y][x] = keep[n]
                lit.add((x, y))
            else:
                out[y][x] = table.get(n, n)
    if despeckle:
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                c = out[y][x]
                if c is None or (x, y) in lit:
                    continue
                nb = [out[y - 1][x], out[y + 1][x], out[y][x - 1], out[y][x + 1]]
                if None in nb or c in nb:
                    continue
                best = max(sorted(set(nb)), key=nb.count)
                if nb.count(best) >= 2:
                    out[y][x] = best
    if rim:
        feet = (anchor_y - 2) if anchor_y is not None else h
        rimmed = [row[:] for row in out]
        for y in range(h):
            if y >= feet:
                break
            for x in range(w):
                c = out[y][x]
                if c is None or (x, y) in lit or c not in RIM:
                    continue
                left = x == 0 or out[y][x - 1] is None
                top = y == 0 or out[y - 1][x] is None
                if left or top:
                    rimmed[y][x] = RIM[c]
        out = rimmed
    res = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    rp = res.load()
    for y in range(h):
        for x in range(w):
            if out[y][x] is not None:
                rp[x, y] = RGB[out[y][x]] + (255,)
    return res


def wrap_spec(spec, **kw):
    """Make a CreatureSpec render night frames: its own drawing, then night_frame(**kw). Returns the spec."""
    if getattr(spec, "id", "") in HAND_DRAWN:  # D9 INTEGRATE: a hand-drawn sheet never takes the remap
        raise SystemExit(f"wrap_spec: {spec.id} is hand-drawn now (tools/epic/creatures/{spec.id}.py); not remapped")
    import creature  # tools/epic/creature.py (shared with N4: read only)
    inner = spec.draw_frame
    def draw(ctx, _inner=inner, _spec=spec):
        if _inner is not None:
            fr = _inner(ctx)
        else:
            _spec.draw_frame = None
            try:
                fr = creature.render_rig_frame(_spec, ctx)
            finally:
                _spec.draw_frame = draw
        return night_frame(fr, anchor_y=spec.anchor[1], **kw)
    spec.draw_frame = draw
    return spec


# --------------------------------------------------------------------------------------------------------------
# Per-kind settings (the eye and the stolen glow each kind keeps; generators pass these to wrap_spec)
# --------------------------------------------------------------------------------------------------------------
# kinds whose identity is their light get it back on top of the shared rule (auto_cfg)
SPECIAL: dict[str, dict] = {
    "eclipse_eye": dict(eyes={"colours": ("cream", "gold"), "max": 90, "min": 6, "socket": "deep", "glow": "ice",
                              "pupil": ("void",), "pupil_socket": "sky", "pupils": 1, "need_pupil": True}),
    "satellite_eye": dict(keep={"ice": "ice", "sky": "sky", "cream": "ice", "gold": "sky", "apricot": "deep"},
                          keep_max={"ice": 30, "sky": 30, "cream": 30, "gold": 30, "apricot": 30}),
    "orrery_sentinel": dict(keep={"ice": "ice", "sky": "sky", "cream": "ice"}, keep_max={"ice": 14, "sky": 14, "cream": 14}),
    "slag_slime": dict(keep={"gold": "coral", "apricot": "wine", "cream": "apricot", "coral": "wine"},
                       keep_max={"coral": 200, "apricot": 200, "gold": 200, "cream": 200}),
    "false_lantern": dict(keep={"lime": "gold", "jade": "apricot", "gold": "gold", "cream": "cream"},
                          keep_max={"lime": 40, "jade": 40, "gold": 40, "cream": 40}),
}

KINDS: dict[str, dict] = {
    # --- the demo's generator kinds: eyes drawn in sky/ice, stolen light drawn in marker colours ---
    "lectern_eagle": dict(lut="strong", over={"apricot": "dusk", "gold": "plum", "coral": "dusk", "stone": "plum",
                                              "cream": "mauve"}, keep=dict(EYE), keep_max=dict(EYE_MAX)),
    "lamp_butler": dict(lut="strong", over={"jade": "night", "teal": "deep", "pine": "night"},
                        keep={**EYE, "lime": "gold", "rose": "cream", "blue": "apricot"},
                        keep_max={**EYE_MAX, "lime": 99, "rose": 99, "blue": 99}),
    "chandelet": dict(lut="strong", over={"stone": "dusk", "gold": "plum", "cream": "plum", "mauve": "dusk", "coral": "dusk",
                                          "apricot": "dusk"},
                      keep={**EYE, "blue": "coral", "lime": "gold", "rose": "cream"},
                      keep_max={**EYE_MAX, "blue": 20, "lime": 20, "rose": 20}),
    "tick_clock": dict(lut="strong", keep={**EYE, "blue": "wine", "lime": "coral", "rose": "apricot"},
                       keep_max={**EYE_MAX, "blue": 60, "lime": 60, "rose": 60}),
    "pew_mimic": dict(lut="soft", over={"gold": "plum", "apricot": "dusk", "stone": "plum", "mauve": "plum"},
                      keep=dict(EYE), keep_max=dict(EYE_MAX)),
    "snuffer_acolyte": dict(lut="mid", over={"mauve": "dusk", "stone": "plum"},
                            keep={**EYE, "blue": "coral", "lime": "apricot", "rose": "gold"},
                            keep_max={**EYE_MAX, "blue": 40, "lime": 40, "rose": 40}),
    "firedog": dict(lut="none", over={"stone": "plum", "rose": "plum"},
                    keep={**EYE, "coral": "coral", "apricot": "apricot", "gold": "gold", "cream": "cream"},
                    keep_max={**EYE_MAX, "coral": 999, "apricot": 999, "gold": 999, "cream": 999}),
    "firedog_cold": dict(lut="none", over={"stone": "plum", "rose": "plum"},
                         keep={**EYE, "coral": "coral", "apricot": "apricot"},
                         keep_max={**EYE_MAX, "coral": 4, "apricot": 4}),
    # thornhog: one cold eye; on its back the belly is the light it swallowed (the open window)
    "thornhog": dict(lut="strong", keep={"ice": "ice", "rose": "wine", "lime": "coral", "sky": "apricot"},
                     keep_max={"ice": 4, "rose": 999, "lime": 999, "sky": 999}),
    # warden (Parasol Toad): a night-black toad under a dusk parasol (the shield stays a distinct, paler shape);
    # the bulging eyes keep their shape, the pupils burn cold
    # owl (Hush Owl): night feathers, the pale facial disc a black mask, its dark eyes now burn cold
    "owl": dict(lut="strong", over={"stone": "dusk", "mauve": "night", "plum": "night", "cream": "plum",
                                   "wine": "dusk"},
                eyes={"colours": ("ice", "sky"), "max": 140, "socket": "night", "glow": "ice",
                      "pupil": ("void", "night", "cream"), "min": 3, "pupils": 2, "need_pupil": True}),
    # snatcher (Magpie, the Light Thief): already a black bird; the white belly and blue sheen go dark, the eye
    # burns cold, and the lantern it steals (drawn by the game) is the only warm light near it
    "snatcher": dict(lut="mid", over={"ice": "plum", "sky": "deep", "stone": "dusk", "mauve": "dusk",
                                      "teal": "deep", "jade": "deep", "blue": "deep"},
                     keep={"gold": "gold", "apricot": "apricot", "coral": "coral", "cream": "cream"},
                     keep_max={"gold": 40, "apricot": 40, "coral": 40, "cream": 3},
                     eyes={"colours": ("ice",), "max": 4, "min": 2, "socket": "night", "glow": "ice",
                           "pupil": ("void", "night"), "pupils": 1}),
    "warden": dict(lut="strong", over={"jade": "night", "lime": "deep", "teal": "void", "pine": "void",
                                       "ice": "mauve", "sky": "plum", "blue": "dusk", "deep": "night"},
                   eyes={"colours": ("ice", "sky", "blue"), "max": 30, "socket": "night", "glow": "ice",
                         "pupil": ("night", "pine"), "min": 4, "pupils": 1}),
}


HAND_DRAWN = {"warden", "owl", "snatcher", "thornhog", "lectern_eagle", "firedog", "lamp_butler", "chandelet",
              "tick_clock",  # D4D pilot (2026-12-04): the Doorman, tools/epic/creatures/warden.py
              # D9 INTEGRATE (2026-12-07): every sheet the D9 art pass redrew from its own generator (never remap them)
              "firedog_cold", "lamp_butler_hall", "footman", "wax_waltzer", "clockwork_valet", "clockwork_valet_d1",
              "clockwork_valet_d2", "clockwork_valet_d3", "chandelier", "chandelier_d1", "chandelier_d2", "chandelier_d3",
              "chandelier_d4", "chandelier_d5"}


def night_sheet(kind: str, src: Path, dst: Path, cfg: dict | None = None) -> None:
    """Every frame rect of a sheet through night_frame (for kinds whose generator is gone)."""
    if kind in HAND_DRAWN:  # redrawn by hand since the remap: re-running it would blacken the new sheet
        raise SystemExit(f"night_sheet: {kind} is hand-drawn now (tools/epic/creatures/{kind}.py); not remapped")
    j = json.loads((ENEMIES / f"{kind}.json").read_text())
    cfg = dict(cfg_for(kind) if cfg is None else cfg)
    day = Image.open(src).convert("RGBA")
    out = Image.new("RGBA", day.size, (0, 0, 0, 0))
    done: set[tuple[int, int]] = set()
    for a in j["animations"].values():
        fw, fh = a.get("frame", j["frame"])
        ay = a.get("anchor", j["anchor"])[1]
        for dd in a["dirs"].values():
            rects = dd.get("rects") or [[i * fw, dd["row"] * fh, fw, fh] for i in range(dd["frames"])]
            for x, y, w, h in rects:
                if (x, y) in done:
                    continue
                done.add((x, y))
                out.alpha_composite(night_frame(day.crop((x, y, x + w, y + h)), anchor_y=ay, **cfg), (x, y))
    dst.parent.mkdir(parents=True, exist_ok=True)
    out.save(dst)


AUTO_LUT: dict[str, str] = {
    "anchor_drowned": "strong", "ash_mole": "strong", "barnacle_sentry": "strong", "bellows_imp": "strong",
    "bramble_knight": "strong", "brine_lamprey": "strong", "buoy_mine": "strong", "burrow_beetle": "strong",
    "censer": "mid", "choir_gloam": "mid", "cinder_golem": "mid", "comet_hound": "strong", "crab_warden": "strong",
    "dandelion_drifter": "strong", "echo_moth": "strong", "eclipse_eye": "strong", "false_chest": "strong",
    "false_lantern": "mid", "glass_knight": "strong", "gloam": "soft", "grave_hand": "strong",
    "gull_thief": "strong", "heron_stalker": "strong", "hollow_wick": "strong", "hour_heron": "strong",
    "jumping_spider": "strong", "lily_hopper": "strong", "magnet_golem": "strong", "meteor_carrier": "strong",
    "mire_snuffer": "strong", "mist_eel": "strong", "moon_jelly": "strong", "moonshade_owl": "strong",
    "moonshade_snatcher": "mid", "moonshade_warden": "strong", "net_caster": "strong", "null_moth": "mid",
    "orrery_sentinel": "strong", "page_wraith": "strong", "petal_duelist": "strong", "phantom_owl": "strong",
    "pistol_shrimp": "strong", "piston_knight": "strong", "portrait_eye": "strong", "puppet": "strong",
    "rail_hopper": "strong", "rain_frog": "strong", "reef_skate": "strong", "reflection": "strong",
    "satellite_eye": "strong", "silvered_owl": "strong", "slag_slime": "strong", "smelter_wasp": "strong",
    "sporecap": "strong", "star_jelly": "strong", "stoker": "mid", "thorn_archer": "mid", "toll_clerk": "strong",
    "toll_moth": "strong", "topiary_knight": "strong", "vine_strangler": "strong",
}


def cfg_for(kind: str) -> dict:
    """What every generator and `sheet` passes to night_frame: the hand-tuned KINDS entry, else the shared rule."""
    if kind in KINDS:
        return dict(KINDS[kind])
    return shared_cfg(kind, AUTO_LUT.get(kind, "strong"))


def shared_cfg(kind: str, lut: str) -> dict:
    cfg = dict(lut=lut, socket_eyes=True,
               keep={"cream": "ice", "ice": "ice", "sky": "sky", "gold": "gold", "apricot": "apricot"},
               keep_max={"cream": 2, "ice": 2, "sky": 2, "gold": 12, "apricot": 12})
    sp = SPECIAL.get(kind, {})
    cfg["keep"] = {**cfg["keep"], **sp.get("keep", {})}
    cfg["keep_max"] = {**cfg["keep_max"], **sp.get("keep_max", {})}
    if "eyes" in sp:
        cfg["eyes"] = sp["eyes"]
    return cfg


def auto_cfg(day_png: Path, kind: str = "") -> dict:
    """The shared rule for the kinds without hand care: how bright the day sheet is picks the LUT; tiny clusters
    (<= 2 px) of the brightest colours are its eye glints and stay as one cold point."""
    im = Image.open(day_png).convert("RGBA")
    tot = bright = 0
    for r, g, b, a in im.getdata():
        if a:
            tot += 1
            bright += luma((r, g, b)) > 0.45
    f = bright / max(1, tot)
    return shared_cfg(kind, "strong" if f > 0.30 else ("mid" if f > 0.12 else "soft"))
