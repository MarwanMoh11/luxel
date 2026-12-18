"""WIDE LOOK round 2, FINALE: the five Hollow rooms' grounds drawn natively at 2x density (D=2).

The Hollow's own painter (tools/epic/themes/hollow.py, HollowPainter) is run on a grid of half-world-pixel coordinates:
every noise field, cell, pool and shard sits where it sits at 1x (world px), but each is sampled at 2 art px per world
px, so lines that were one world px (seams, lit tops, lips, roots, rims) come out one art px wide. Never a scaler: the
1x PNG is not read except to verify. Then candidate C's language (docs/fullgame/hdlook/stardew): a two-tier bevel on
every slag slab and the bell-metal plates in the in-between shades of the `toad` ramp (pal.py ext=True: void .. stone,
exactly the Hollow's colours), 1-art-px drips with a sheen, sparse grain.
Alignment: the cave outline (rock vs floor) is the 1x outline, pixel for pixel (each 2x2 block takes the 1x pixel's
side), so the twin lines up with the 1x walls; inside a block the 2x edge may round off.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "docs/fullgame/swarm/tools/maps"))
sys.path.insert(0, str(ROOT / "docs/fullgame/hdlook/stardew"))
sys.dont_write_bytecode = True

import paint as legacy_paint  # noqa: E402
import pal  # noqa: E402
from tools.epic.themes import hollow as hollow_mod  # noqa: E402
from tools.epic.themes import kit  # noqa: E402
from tools.epic.themes.hollow import HollowPainter, SPECS_HOLLOW  # noqa: E402
from tools.epic.themes.kit import IX, hash01_grid, expand_tile_mask  # noqa: E402

D = 2
ROOMS = ["hollow_r1", "hollow_r2", "hollow_r3", "hollow_r4", "hollow_r5"]
SRC = ROOT / "luxel/art/islands/1"
OUT = ROOT / "luxel/art_wide/islands/1"

# the in-between shades: toad ramp (void night dusk plum mauve stone) with one mid between each pair (pal.py)
_TOAD = np.round(pal.ramp_colors("toad", True)).astype(np.uint8)  # 11 colours: void, m, night, m, dusk, m, plum, m, mauve, m, stone
EXT = {  # extra index -> RGB
    100: _TOAD[1],  # void|night
    101: _TOAD[3],  # night|dusk
    102: _TOAD[5],  # dusk|plum
    103: _TOAD[7],  # plum|mauve
    104: _TOAD[9],  # mauve|stone
}
UP = {IX["night"]: 101, IX["dusk"]: 102, IX["plum"]: 103, IX["mauve"]: 104}     # a step lighter, in between
DOWN = {IX["dusk"]: 101, IX["plum"]: 102, IX["mauve"]: 103, IX["stone"]: 104}   # a step darker, in between


def _vnoise2(h, w, scale, seed=0, ox=0.0, oy=0.0):
    """kit.vnoise_grid on the 2x grid: the same field in world px (scale doubled)."""
    return kit.vnoise_grid(h, w, scale * D, seed=seed, ox=ox * D, oy=oy * D)


class Hollow2(HollowPainter):
    """HollowPainter on half-world-pixel coordinates."""

    def _slag(self, xs, ys, seed):
        # as HollowPainter._slag with integer cell ids (the 1x code feeds ints to the hash)
        cw, chh = 22, 15
        cx0 = np.floor(xs / cw).astype(np.int64)
        cy0 = np.floor(ys / chh).astype(np.int64)
        d1 = np.full(xs.shape, 1e9, dtype=np.float32)
        d2 = np.full(xs.shape, 1e9, dtype=np.float32)
        idn = np.zeros(xs.shape, dtype=np.int64)
        id2 = np.zeros(xs.shape, dtype=np.int64)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                gx, gy = cx0 + dx, cy0 + dy
                px = gx * cw + hash01_grid(gx, gy, seed + 1) * cw
                py = gy * chh + hash01_grid(gx, gy, seed + 2) * chh
                d = ((xs - px) ** 2 + ((ys - py) * 1.3) ** 2).astype(np.float32)
                closer = d < d1
                cid = gx * 7919 + gy * 104729
                second = ~closer & (d < d2)
                id2 = np.where(closer, idn, np.where(second, cid, id2))
                d2 = np.where(closer, d1, np.minimum(d2, d))
                idn = np.where(closer, cid, idn)
                d1 = np.where(closer, d, d1)
        edge = np.sqrt(d2) - np.sqrt(d1)
        h = hash01_grid(idn, idn * 0 + 5, seed + 3)
        out = np.where(h < 0.42, IX["plum"], IX["dusk"])
        out = np.where(h > 0.90, IX["mauve"], out)
        h2 = hash01_grid(id2, id2 * 0 + 5, seed + 3)
        band = lambda v: np.where(v < 0.42, 0, np.where(v > 0.90, 2, 1))  # noqa: E731
        fused = (band(h) == band(h2)) & (hash01_grid(idn + id2, idn * 0 + 9, seed + 4) < 0.55)
        seam = (edge < 1.6) & ~fused
        out = np.where(seam, IX["night"], out)
        out = np.where((edge < 1.0) & fused & (hash01_grid(xs // 2, ys // 2, seed + 6) < 0.35), IX["night"], out)
        top = ~seam & np.roll(seam, 1, axis=0) & (h > 0.55)
        out = np.where(top, IX["mauve"], out)
        out = np.where(top & (h > 0.93), IX["stone"], out)
        # candidate C: the second tier of the lit top bevel, and a darker tier over the seam below each slab
        self._bevel_up = ~seam & ~top & np.roll(top, 1, axis=0)
        self._bevel_dn = ~seam & np.roll(seam, -1, axis=0) & (edge > 0.6)
        return out

    def paint_wall_ao(self, buf, ctx):
        """HollowPainter.paint_wall_ao at D=2; the cave outline taken from the 1x outline (ctx["vf1"])."""
        xs, ys = ctx["xs"], ctx["ys"]
        H, W = ctx["H"], ctx["W"]
        seed = self.spec.seed
        walk = (ctx["m_ground"] | ctx["m_path"]).astype(np.float32)
        b = self._blur(self._blur(walk, 4 * D), 3 * D)
        jag = (kit.vnoise_grid(H, W, 5.0 * D, seed=seed + 123) - 0.5) * 0.30
        vf = (b + jag) > 0.5
        vf = vf | (ctx["m_path"] & (b > 0.2))
        vf1 = np.repeat(np.repeat(ctx["vf1"], D, 0), D, 1)
        # each 1x pixel's block keeps its side; the 2x edge may only round a block that sits on the 1x edge
        edge1 = vf1 != np.roll(vf1, D, 0)
        for sh, ax in ((-D, 0), (D, 1), (-D, 1)):
            edge1 |= vf1 != np.roll(vf1, sh, ax)
        vf = np.where(edge1, vf, vf1)
        blk = vf.reshape(H // D, D, W // D, D).sum(axis=(1, 3))
        agree = np.repeat(np.repeat((blk * 2 >= D * D) == ctx["vf1"], D, 0), D, 1)
        vf = np.where(agree, vf, vf1)
        floor = ctx["h_floor"]
        out = ctx["h_cap"].copy()
        out = np.where(vf, floor, out)
        face_h = 10 * D
        k_below = np.full((H, W), 999, dtype=np.int32)
        for k in range(face_h, 0, -1):
            below = np.zeros_like(vf)
            below[:-k] = vf[k:]
            k_below = np.where(~vf & below, k, k_below)
        face = k_below <= face_h
        fa = face_h - k_below            # art px from the lip
        fy = fa / float(D)               # world px from the lip
        drip = hash01_grid(xs, xs * 0 + 1, seed + 111)
        fc = np.where(fy < 3, IX["dusk"], np.where(fy < 7, IX["night"], IX["void"]))
        fc = np.where((fy >= 2.5) & (fy < 3), 101, fc)                     # soft step dusk -> night
        dlen = 2 + (drip * 97).astype(np.int32) % 6
        thread = (drip > 0.84) & ((xs * D).astype(np.int64) % 2 == 0)       # a 1-art-px drip thread
        fc = np.where(thread & (fy >= 1) & (fy < dlen), IX["plum"], fc)
        fc = np.where(thread & (fy >= 1) & (fy < 1.5), 103, fc)               # its wet sheen
        fc = np.where(thread & (fy >= dlen) & (fy < dlen + 0.5), IX["night"], fc)
        lip_shard = hash01_grid(xs // 6, ys // 16, seed + 113) > 0.80
        fc = np.where(fa == 0, np.where(lip_shard, IX["stone"], IX["plum"]), fc)
        fc = np.where((fa == 1) & ~lip_shard, 102, fc)                        # the lip rolls under (dusk|plum)
        fc = np.where((fa >= 1) & (fa <= 2) & lip_shard, IX["mauve"], fc)
        fc = np.where((fa == 3) & lip_shard, 103, fc)
        fc = np.where((fa == 0) & lip_shard & ((xs % 6) == 2), IX["cream"], fc)
        out = np.where(face, fc, out)
        shadow = np.zeros_like(vf)
        for k in range(1, 3 * D + 1):
            sh = np.zeros_like(vf)
            sh[k:] = ~vf[:-k]
            shadow |= sh
        n = hash01_grid(xs // 2, ys // 2, seed + 121)
        out = np.where(vf & shadow & (n < 0.75), IX["night"], out)
        far = np.zeros_like(vf)                                                # the shadow's soft foot, in between
        far[3 * D + 1:] = ~vf[:-(3 * D + 1)]
        out = np.where(vf & far & ~shadow & (n < 0.75), 101, out)
        rim = vf & (self._blur(vf.astype(np.float32), 1) < 0.99) & ~shadow
        out = np.where(rim, IX["night"], out)
        buf[:, :] = out
        ctx["hollow_vf"] = vf
        self._vf = vf


def _grid_meta(rid):
    _w, _h, ts, grid = legacy_paint.parse_map(ROOT / f"luxel/islands/1/{rid}.map")
    meta = json.loads((ROOT / f"luxel/islands/1/{rid}.json").read_text())
    return ts, grid, meta


def paint_1x(rid):
    spec, cls = SPECS_HOLLOW[0]
    ts, grid, meta = _grid_meta(rid)
    buf, ctx = cls(spec).paint_buffer(grid, ts=ts, meta=meta)
    return buf, ctx["hollow_vf"]


def paint_2x(rid):
    spec, _cls = SPECS_HOLLOW[0]
    ts, grid, meta = _grid_meta(rid)
    buf1, vf1 = paint_1x(rid)
    norm = [["ground" if ch in ("bramble", "cracked") else ch for ch in row] for row in grid]
    H, W = len(grid) * ts * D, len(grid[0]) * ts * D
    xs = np.broadcast_to((np.arange(W, dtype=np.float64) / D)[None, :], (H, W))
    ys = np.broadcast_to((np.arange(H, dtype=np.float64) / D)[:, None], (H, W))
    ctx = {"H": H, "W": W, "xs": xs, "ys": ys, "ts": ts, "meta": meta, "grid": norm, "vf1": vf1,
           "m_ground": expand_tile_mask(norm, {"ground"}, ts * D), "m_path": expand_tile_mask(norm, {"path"}, ts * D),
           "m_wall": expand_tile_mask(norm, {"wall"}, ts * D)}
    p = Hollow2(spec)
    saved = hollow_mod.vnoise_grid
    hollow_mod.vnoise_grid = _vnoise2   # the painter's own noise calls, in world px
    try:
        buf = np.full((H, W), IX["void"], dtype=np.int32)
        p.paint_floor(buf, ctx)
        floor = ctx["h_floor"].astype(np.int32)
        floor = np.where(p._bevel_up, np.vectorize(lambda v: UP.get(int(v), int(v)))(floor), floor)
        floor = np.where(p._bevel_dn, np.vectorize(lambda v: DOWN.get(int(v), int(v)))(floor), floor)
        grain = (hash01_grid((xs * D).astype(np.int64), (ys * D).astype(np.int64), spec.seed + 7) < 0.025)
        grain &= np.isin(floor, [IX["dusk"], IX["plum"]])
        floor = np.where(grain, np.vectorize(lambda v: DOWN.get(int(v), int(v)))(floor), floor)
        ctx["h_floor"] = floor
        p.paint_walls(buf, ctx)
        ctx["h_cap"] = ctx["h_cap"].astype(np.int32)
        p.paint_wall_ao(buf, ctx)
        p.paint_post(buf, ctx)
    finally:
        hollow_mod.vnoise_grid = saved
    return buf, buf1, vf1, p._vf


def to_rgb(buf):
    table = np.zeros((256, 3), np.uint8)
    table[:len(kit.PAL_RGB_ARR)] = kit.PAL_RGB_ARR
    for k, v in EXT.items():
        table[k] = v
    rgb = table[buf.astype(np.int64)]
    return Image.fromarray(np.dstack([rgb, np.full(buf.shape, 255, np.uint8)]), "RGBA")


def build(rid, check_only=False):
    buf2, buf1, vf1, vf2 = paint_2x(rid)
    today = Image.open(SRC / f"{rid}_ground.png").convert("RGBA")
    same_1x = np.array_equal(np.asarray(kit.buf_to_image(buf1.astype(np.uint8))), np.asarray(today))
    blk = vf2.reshape(vf1.shape[0], D, vf1.shape[1], D).sum(axis=(1, 3)) * 2 >= D * D
    mism = int((blk != vf1).sum())
    img = to_rgb(buf2)
    assert img.size == (today.width * D, today.height * D)
    cols = {c for _n, c in img.getcolors(1 << 16)}
    ok_cols = {tuple(int(v) for v in c) + (255,) for c in pal.all_colors(True)}
    off = [c for c in cols if c not in ok_cols]
    if not check_only:
        OUT.mkdir(parents=True, exist_ok=True)
        img.save(OUT / f"{rid}_ground.png", optimize=True)
    print(f"{rid}: {today.width}x{today.height} -> {img.width}x{img.height}  1x painter reproduces today: {same_1x}  "
          f"outline blocks off the 1x: {mism}  colours {len(cols)} (off C palette: {len(off)})")
    return img, today


if __name__ == "__main__":
    names = [a for a in sys.argv[1:] if not a.startswith("--")] or ROOMS
    for r in names:
        build(r, "--check" in sys.argv)
