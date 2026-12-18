"""Arcade twins. Run from the root with
uv run --no-project --with numpy --with scipy --with pillow python tools/hd_art/wide_arcade.py
"""
import base64
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

import wide_cast_foes as cast
import wide_out_tex as tex
from wide_out_pal import G, S, quantize, verify_extended_palette

ROOT = Path(cast.ROOT)
sys.path.insert(0, str(ROOT))
from tools.arcade import arena_gen as arena
import wide_out_overworld as isle

LUXEL = ROOT / "luxel"
OUT = LUXEL / "art_wide"
ARCADE = OUT / "_luxel" / "arcade"
exact = tex.upsample_mask_exact
I = cast.IDX


def verify(src, dst):
    a = np.asarray(Image.open(src).convert("RGBA"))
    b = np.asarray(Image.open(dst).convert("RGBA"))
    assert np.array_equal(b[..., 3], exact(a[..., 3])), src
    changed = np.any(b != exact(a), axis=2) & (b[..., 3] != 0)
    assert changed.any()
    print(dst.name, b.shape[1], b.shape[0], "exact alpha, changed %.1f%%" %
          (100 * changed.sum() / (b[..., 3] != 0).sum()), flush=True)


def cast_twin(src, dst):
    """Keep the full footprint. Cut the thin outline into the inside of it."""
    g = cast.load_index(src)
    h, w = g.shape
    meta = json.loads(src.with_suffix(".json").read_text())
    lab = cast.labels_of(cast.rects_of(meta, w, h), w, h)
    assert np.all(lab[g > 0] > 0)
    labels = exact(lab)
    dots = exact(cast.lone_dots(g, lab))
    under = exact(g)
    o = cast.redither(g, lab, cast.epx(g, lab))
    o = cast.thin(o, labels, dots)
    o = np.where((under == 0) | (o == 0), under, o)
    # Border stays ink. Pull the adjacent flat colour out to meet the border.
    exposed = np.zeros(o.shape, bool)
    dirs = [(0, -1), (-1, 0), (0, 1), (1, 0)]
    for dx, dy in dirs:
        exposed |= cast.nb(o, labels, dx, dy) == 0
    ink = cast.LINE[o] & ~dots & ~exposed
    final = o.copy()
    for dx, dy in dirs:
        edge = cast.nb(o, labels, dx, dy)
        fill = cast.nb(o, labels, -dx, -dy)
        inner = ink & (edge == o) & cast.shift(exposed, dx, dy) & (cast.LUM[fill] > cast.LUM[o])
        final[inner] = fill[inner]
    # Lit threads in the miniatures' clothes, cold metal along the snuffers' hoods.
    if src.stem in ("mini_keeper", "hollow_wick_boss"):
        cast.stitches(final, labels, "plum", "mauve", 5)
    elif src.stem == "valet_mini":
        cast.seam_light(final, labels, "apricot", "gold", 3)
    elif src.stem == "pip":
        cast.seam_light(final, labels, "sky", "ice", 3)
    else:
        cast.seam_light(final, labels, "mauve", "stone", 4)
    cast.catchlights(g, lab, final)
    cast.save_index(final, dst)
    verify(src, dst)


def lantern():
    """Light atlas. Paint gold/ice facets on the lit side and a dim rim on the tail.
    Keep the impact's solid 2-world-pixel ring and chips at full weight.
    """
    src = LUXEL / "arcade/art/light.png"
    dst = ARCADE / "art/light.png"
    g = cast.load_index(src)
    o = np.zeros((g.shape[0] * 2, g.shape[1] * 2), g.dtype)
    bright = np.arange(len(cast.RGB))
    dim = bright.copy()
    for a, b, c in [("wine", "rose", "cream"), ("jade", "lime", "cream"),
                    ("deep", "blue", "sky"), ("blue", "sky", "ice"),
                    ("wine", "coral", "apricot"), ("coral", "apricot", "gold"),
                    ("apricot", "gold", "cream"), ("sky", "ice", "cream")]:
        bright[I[b]] = I[c]
        dim[I[b]] = I[a]
    for name, spec in json.loads(src.with_suffix(".json").read_text())["sheets"].items():
        w, h = spec["frame_size"]
        for row in range(spec["rows"]):
            angle = 2 * np.pi * row / spec["rows"] if spec["dirs"] else -np.pi * 0.7
            for i in range(spec["frames"]):
                x, y = spec["x"] + w*i, spec["y"] + h*row
                plate = exact(g[y:y+h, x:x+w])
                yy, xx = np.nonzero(plate)
                if not len(xx):
                    continue
                # Light from the point of a flying bolt, or upper left on a free spark.
                u = (xx - xx.mean()) * np.cos(angle) + (yy - yy.mean()) * np.sin(angle)
                v = (xx - xx.mean()) * np.sin(angle) - (yy - yy.mean()) * np.cos(angle)
                a = plate[yy, xx]
                if spec["dirs"]:
                    tip = (u > 0.25) & (np.abs(v) < 1.2)
                    tail = (u < -0.5) & (v > 0.25)
                elif name.startswith("toll") or name == "impact":
                    # Concentric bright caustic just inside each wave.
                    r = np.hypot(u, v)
                    tip = (r < np.median(r)) & (u > 0.0)
                    tail = (r > np.median(r)) & (u < 0.0)
                else:
                    tip = ((xx % 2) == 0) & ((yy % 2) == 0)
                    tail = ((xx % 2) == 1) & ((yy % 2) == 1) & (u < 0)
                o[y*2+yy, x*2+xx] = np.where(tip, bright[a], np.where(tail, dim[a], a))
    cast.save_index(o, dst)
    verify(src, dst)


def check_cells(c):
    """Rebuild the saved walk grid, including physical props and lamp posts."""
    data = json.loads((LUXEL / "arcade/world/arena.json").read_text())
    cells = np.frombuffer(base64.b64decode(data["cells"]), np.uint8).reshape(data["rows"], data["cols"])
    walk = c.land & ~c.wallvis & ~c.water & ~c.water_t
    step = data["cell"]
    center = slice(step//2, None, step)
    assert np.array_equal(walk[center, center], (cells & 1) != 0)
    blocked = ~walk[center, center].copy()
    shots = c.woods_vis[center, center].copy()
    for prop in data["props"]:
        w, h = prop["foot"]
        if w:
            x, y = prop["pos"]
            box = np.s_[(y-h)//step:y//step+1, (x-w//2)//step:(x+w//2)//step+1]
            blocked[box] = True
            shots[box] |= prop["shots"]
    for lamp in data["lamps"]:
        x, y = (p//step for p in lamp["pos"])
        blocked[y-1:y+1, x-1:x+1] = True
    assert np.array_equal(blocked, (cells & 2) != 0)
    assert np.array_equal(shots, (cells & 4) != 0)
    print("arena land/block/shot", cells.size, "cells match", flush=True)


def ground():
    """Run the original layout for its exact land, collision and pond masks.
    All visible materials are drawn at D=2 in world coordinates.
    """
    grid, meta = arena.build_grid()
    c = arena.bi._setup(grid, arena.TS, meta)
    for paint in (arena.bi.paint_lawn, arena.bi.paint_roads, arena.bi.paint_water, arena.bi.paint_walls):
        paint(c)
    check_cells(c)
    y, x = (np.indices((2*c.H, 2*c.W), dtype=np.float32) + 0.5) / 2
    rid = np.zeros(x.shape, np.int16)
    t = np.zeros_like(x)
    sky, land, water = map(exact, (c.open, c.land, c.water))
    wall, woods, hedge = map(exact, (c.wallvis, c.woods_vis, c.vis["hedge"]))
    floor = land & ~wall & ~water & ~exact(c.water_t)
    assert np.array_equal(floor, exact(c.land & ~c.wallvis & ~c.water & ~c.water_t))
    isle._paint_sky_2x(rid, t, c, sky, x, y)
    tex.paint_grass(rid, t, land, x, y, warm=1 - x/c.W, tuft_density=0.65,
                    flower_density=0.35, edge_boost_mask=ndi.binary_dilation(wall, iterations=8))
    isle._paint_side_roads_2x(rid, t, c, floor, x, y)
    isle._paint_main_roads_2x(rid, t, c, floor, water, x, y)
    isle._paint_bowl_2x(rid, t, c, land, floor, x, y)
    # Small worn aprons under the twelve road lamps, fitted to the paths.
    for k, (lx, ly) in enumerate(arena.LAMPS):
        sl = np.s_[int(ly*2)-20:int(ly*2)+20, int(lx*2)-36:int(lx*2)+36]
        u, v = x[sl] - lx, y[sl] - ly
        apron = floor[sl] & ((u/15)**2 + (v/8)**2 < 1 + 0.14*np.sin(u*0.7+k))
        tex.paint_brick_grid(rid[sl], t[sl], apron, x[sl], y[sl], bw=8, bh=4,
                             seed=120+k, base_t=0.61, mortar_t=0.33, corner_t=0.22)
        t[sl][apron & (abs(u) < 3) & (abs(v) < 1)] *= 0.55
    tex.paint_water(rid, t, water, x, y, mode="pond", lily_pads=True, seed=55)
    # Clip the canopy stamps to the same wall pixels the movement grid sampled.
    rid[woods] = G
    t[woods] = 0.18
    isle._paint_woods_2x(rid, t, c, woods, water, x, y)
    depth = arena.bi.run_down(hedge)
    rid[hedge] = G
    t[hedge] = np.where(depth[hedge] <= 10, 0.26, 0.64) + 0.22 * (
        tex.vnoise(x[hedge], y[hedge], 2.2, 981) - 0.5)
    t[hedge & (depth == 11)] = 0.83
    t[hedge & (depth == 1)] = 0.12
    coast = wall & ~woods & ~hedge
    t[coast] *= 0.72
    rng = np.random.default_rng(arena.SEED)
    for j, i in zip(*np.nonzero(coast[::18, ::18])):
        tex.stamp_rock(rid, t, i*9, j*9, rng.uniform(8, 15), rng.uniform(6, 10),
                       j*1000+i, allow_mask=coast)
    lip = land & ndi.binary_dilation(sky)
    rid[lip] = S
    t[lip] = np.where(np.roll(sky, 1, axis=0)[lip], 0.63, 0.21)
    isle._paint_skirt_and_waterfall_2x(rid, t, c, sky, land, water, exact(c.bridge), floor, x, y)
    rgba = quantize(rid, t, ext=True)
    print("arena palette", verify_extended_palette(rgba), flush=True)
    dst = ARCADE / "world/arena_ground.png"
    dst.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(rgba).save(dst)
    verify(LUXEL / "arcade/world/arena_ground.png", dst)


if __name__ == "__main__":
    for path in ("enemies/snuffer_acolyte.png", "bosses/hollow_wick_boss.png"):
        cast_twin(LUXEL / "art" / path, OUT / path)
    for path in ("art/chars/mini_keeper.png", "art/chars/pip.png", "art/chars/valet_mini.png", "art/swarm_snuffer.png"):
        cast_twin(LUXEL / "arcade" / path, ARCADE / path)
    lantern()
    ground()
