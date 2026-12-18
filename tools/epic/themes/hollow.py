"""The Hollow under the Bell (theme `hollow`, rooms 1:hollow_r1 .. 1:hollow_r5; the new demo ending, FINALE_HOLLOW).

Under Bell Isle, where the Curfew Keeper keeps the light he steals. Not a cave of the island's limestone: the rock here
is the Keeper's own stuff, set tar (night/void with a plum sheen), with the bone-white metal of swallowed bells
(stone/cream) broken into it, and roots that came down looking for light (plum/dusk). The floor must read under Pip's
small pool (a dim base, never murky void): fused slag flags in dusk and plum, worn mauve where something walked,
night seams; tar lies in pools; bell-metal shards glint; ash where he fell.
- walls: rounded off the tile grid (a ragged rubble rim breaks every staircase corner), a tar cap veined with roots, a
  south face of wet tar that drips, a broken bell-metal lip along its top in places;
- per room (paint_post): r1 the landing (a scorched ring of ash and shards under the shaft he fell down), r3 the bell
  causeway (sunk bell plates from the south door to the east), r4 the bell floor (a great cracked bell rim set flush),
  r5 the north crack (where the Keeper climbs up) and the hoard ring round the lantern's fall.
Code draws everything that moves or lights (jars, roots, the eye, the lantern) on top.
"""
from __future__ import annotations

from typing import Any

import numpy as np

from .base import ThemePainter, ThemeSpec
from .island_1_2 import SPECS_1_2
from .kit import IX, hash01_grid, vnoise_grid


def _in(xs: np.ndarray, ys: np.ndarray, r: tuple[int, int, int, int]) -> np.ndarray:
    return (xs >= r[0]) & (xs < r[2]) & (ys >= r[1]) & (ys < r[3])


def _disc(xs: np.ndarray, ys: np.ndarray, cx: float, cy: float, rx: float, ry: float) -> np.ndarray:
    return ((xs - cx) / rx) ** 2 + ((ys - cy) / ry) ** 2


class HollowPainter(ThemePainter):
    """1:hollow_r*: tar rock, bell-metal shards, roots."""

    @staticmethod
    def _rid(ctx: dict[str, Any]) -> str:
        return str(ctx.get("meta", {}).get("id", ""))

    # ------------------------------------------------------------------------------------------------ floor
    def _slag(self, xs: np.ndarray, ys: np.ndarray, seed: int) -> np.ndarray:
        """Fused slag: irregular cells (a jittered Voronoi, 22 x 15) split by night seams, dusk and plum by a broad
        noise, a mauve lit top edge on some, so the floor reads as cracked poured stone, never as bricks."""
        cw, chh = 22, 15
        cx0, cy0 = xs // cw, ys // chh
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
        return out

    def paint_floor(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        xs, ys = ctx["xs"], ctx["ys"]
        seed = self.spec.seed
        H, W = ctx["H"], ctx["W"]
        out = self._slag(xs, ys, seed)
        # tar pools: broad blobs, flat night with a plum sheen on their upper lip and void specks in them
        tar_n = vnoise_grid(H, W, 24.0, seed=seed + 61) * 0.7 + vnoise_grid(H, W, 9.0, seed=seed + 67) * 0.3
        tar = tar_n > 0.71
        out = np.where(tar, IX["night"], out)
        lip = tar & ~np.roll(tar, 1, axis=0)
        out = np.where(lip, IX["plum"], out)
        out = np.where(tar & (hash01_grid(xs // 2, ys // 2, seed + 71) < 0.05), IX["void"], out)
        # roots: 2 px runners along a few noise contours, a plum top
        rn = vnoise_grid(H, W, 40.0, seed=seed + 81)
        root = (np.abs(rn - 0.5) < 0.009) & ~tar
        out = np.where(root | np.roll(root, 1, axis=0), IX["night"], out)
        out = np.where(root & ~np.roll(root, -1, axis=0), IX["plum"], out)
        # bell-metal chips: 3 x 2 bone-white flecks, a cream top pixel
        ch = hash01_grid(xs // 7, ys // 6, seed + 91)
        cxo = (hash01_grid(xs // 7, ys // 6, seed + 93) * 4).astype(np.int32)
        chip = (ch > 0.965) & ((xs % 7) >= cxo) & ((xs % 7) < cxo + 3) & ((ys % 6) >= 2) & ((ys % 6) < 4) & ~tar
        out = np.where(chip, IX["stone"], out)
        out = np.where(chip & ((ys % 6) == 2) & ((xs % 7) == cxo + 1), IX["cream"], out)
        out = np.where(chip & ((ys % 6) == 3), IX["mauve"], out)
        ctx["h_floor"] = out

    def paint_paths(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        return  # the exits' ',' tiles: floor that runs on into the dark (composed in paint_wall_ao)

    # ------------------------------------------------------------------------------------------------ walls
    def paint_walls(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        xs, ys = ctx["xs"], ctx["ys"]
        H, W = ctx["H"], ctx["W"]
        seed = self.spec.seed
        n1 = vnoise_grid(H, W, 9.0, seed=seed + 101)
        cap = np.where(n1 > 0.66, IX["night"], IX["void"])
        cap = np.where((n1 > 0.84) & (hash01_grid(xs // 2, ys // 2, seed + 103) < 0.4), IX["dusk"], cap)
        vn = vnoise_grid(H, W, 26.0, seed=seed + 107)
        vein = np.abs(vn - 0.5) < 0.010
        cap = np.where(vein | np.roll(vein, 1, axis=1), IX["night"], cap)
        cap = np.where(vein & (n1 > 0.5), IX["plum"], cap)
        ctx["h_cap"] = cap

    @staticmethod
    def _blur(m: np.ndarray, r: int) -> np.ndarray:
        """Box blur (separable, edge-clamped)."""
        k = 2 * r + 1
        p = np.pad(m, r, mode="edge")
        c = np.cumsum(np.cumsum(p, axis=0), axis=1)
        c = np.pad(c, ((1, 0), (1, 0)))
        return (c[k:, k:] - c[:-k, k:] - c[k:, :-k] + c[:-k, :-k]) / float(k * k)

    def paint_wall_ao(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        """Compose the room: the cave's outline is drawn round, not on the tile grid (the walkable mask blurred twice and
        cut at half, with a little noise so the edge is ragged); rock that has floor below it shows a 3/4 face of wet
        tar with drips and a few bone-white bell shards in its lip; the floor under a face lies in its shadow."""
        walk = (ctx["m_ground"] | ctx["m_path"]).astype(np.float32)
        xs, ys = ctx["xs"], ctx["ys"]
        H, W = ctx["H"], ctx["W"]
        seed = self.spec.seed
        b = self._blur(self._blur(walk, 4), 3)
        jag = (vnoise_grid(H, W, 5.0, seed=seed + 123) - 0.5) * 0.30
        vf = (b + jag) > 0.5
        vf = vf | (ctx["m_path"] & (b > 0.2))           # the exits always read open
        floor = ctx["h_floor"]
        out = ctx["h_cap"].copy()
        out = np.where(vf, floor, out)
        # the face: rock pixels with floor within FACE px below them
        face_h = 10
        k_below = np.full((H, W), 99, dtype=np.int32)
        for k in range(face_h, 0, -1):
            below = np.zeros_like(vf)
            below[:-k] = vf[k:]
            k_below = np.where(~vf & below, k, k_below)
        face = k_below <= face_h
        fy = face_h - k_below                            # 0 at the lip, face_h-1 at the floor
        drip = hash01_grid(xs, xs * 0 + 1, seed + 111)
        fc = np.where(fy < 3, IX["dusk"], np.where(fy < 7, IX["night"], IX["void"]))
        dlen = 2 + (drip * 97).astype(np.int32) % 6
        fc = np.where((drip > 0.84) & (fy >= 1) & (fy < dlen), IX["plum"], fc)
        fc = np.where((drip > 0.84) & (fy == dlen), IX["night"], fc)
        lip_shard = hash01_grid(xs // 6, ys // 16, seed + 113) > 0.80
        fc = np.where(fy == 0, np.where(lip_shard, IX["stone"], IX["plum"]), fc)
        fc = np.where((fy == 1) & lip_shard, IX["mauve"], fc)
        fc = np.where((fy == 0) & lip_shard & ((xs % 6) == 2), IX["cream"], fc)
        out = np.where(face, fc, out)
        # shadow on the floor just under a face, and a dark ragged rim where floor meets rock elsewhere
        shadow = np.zeros_like(vf)
        for k in (1, 2, 3):
            sh = np.zeros_like(vf)
            sh[k:] = ~vf[:-k]
            shadow |= sh
        n = hash01_grid(xs // 2, ys // 2, seed + 121)
        out = np.where(vf & shadow & (n < 0.75), IX["night"], out)
        rim = vf & (self._blur(vf.astype(np.float32), 1) < 0.99) & ~shadow
        out = np.where(rim, IX["night"], out)
        buf[:, :] = out
        ctx["hollow_vf"] = vf

    def paint_exits(self, buf: np.ndarray, ctx: dict[str, Any], exits: list[dict[str, Any]]) -> None:
        return  # the throats are drawn by the cave outline

    # ------------------------------------------------------------------------------------------------ rooms
    def paint_post(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        rid = self._rid(ctx)
        xs, ys = ctx["xs"], ctx["ys"]
        walk = ctx.get("hollow_vf", ctx["m_ground"] | ctx["m_path"])
        seed = self.spec.seed
        if rid == "hollow_r1":
            self._landing(buf, xs, ys, walk, 104.0, 108.0, seed)
        elif rid == "hollow_r3":
            self._causeway(buf, xs, ys, walk, seed)
            self._eye_fissure(buf, xs, ys, walk, seed)
        elif rid == "hollow_r4":
            self._bell_rim(buf, xs, ys, walk, 184.0, 126.0, 74.0, 42.0, seed)
            self._bell_conduit(buf, xs, ys, walk, 282.0, 92.0, 358.0, 120.0)
        elif rid == "hollow_r5":
            self._crack(buf, xs, ys, walk, seed)
            self._hoard(buf, xs, ys, walk, 240.0, 236.0, seed)

    def _landing(self, buf, xs, ys, walk, cx, cy, seed) -> None:
        """Where he fell: grey ash settled in a rough splash (no hard ring: it must not read as an eye), cracks
        running out of it, bell shards thrown out along a few rays."""
        H, W = buf.shape
        n = vnoise_grid(H, W, 4.0, seed=seed + 131)
        wob = vnoise_grid(H, W, 11.0, seed=seed + 137) * 0.55
        e = _disc(xs, ys, cx, cy, 30.0, 19.0) + wob
        ash = walk & (e < 0.95)
        # HOLLOWFIX (review item 6): a dark scorch with sparse grey flecks; the old pale splash (dusk/mauve/stone) read
        # as a white blob in the Hollow's light and the actor light washed Wick standing on it
        # (the floor is darkened one step, so its slabs still show: no shape of its own)
        out = buf.copy()
        for a_, b_ in (("stone", "mauve"), ("mauve", "plum"), ("plum", "dusk"), ("dusk", "night")):
            out = np.where(buf == IX[a_], IX[b_], out)
        out = np.where((n > 0.88) & (hash01_grid(xs, ys, seed + 139) > 0.55) & (e > 0.35), IX["mauve"], out)
        buf[ash] = out[ash]
        ang = np.arctan2((ys - cy) / 19.0, (xs - cx) / 30.0)
        crack = walk & (np.abs(np.sin(ang * 5.0 + 0.3)) < 0.035) & (e > 0.3) & (e < 1.9)
        buf[crack] = IX["night"]
        ray = (np.abs(np.sin(ang * 7.0 + 0.6)) < 0.08) & (e >= 1.05) & (e < 2.4) & walk
        shard = ray & (hash01_grid(xs // 3, ys // 2, seed + 133) > 0.62)
        buf[shard] = IX["stone"]
        buf[shard & ((xs + ys) % 3 == 0)] = IX["cream"]

    def _causeway(self, buf, xs, ys, walk, seed) -> None:
        """Weathered sunken bell-metal flagstones from the south door up and east: staggered courses, ragged eroded
        edges where cave tar laps over the outer slabs, muted mauve/dusk tones (no uniform graph-paper grid)."""
        H, W = buf.shape
        erode = (vnoise_grid(H, W, 11.0, seed=seed + 145) - 0.5) * 10.0
        # Softened L-corridor mask with organic eroded border
        vert = (xs >= 194 + erode * 0.6) & (xs < 238 + erode * 0.6) & (ys >= 104) & (ys < 208)
        horz = (xs >= 194 + erode * 0.6) & (xs < 448) & (ys >= 82 + erode * 0.5) & (ys < 126 + erode * 0.5)
        lane = (vert | horz) & walk
        # Staggered stone flagstone courses (row height 14, width 22, brick-staggered by half-slab per row)
        row_i = (ys - 80) // 14
        stagger = (row_i % 2) * 11
        sx = (xs - 190 + stagger) % 22
        sy = (ys - 80) % 14
        col_i = (xs - 190 + stagger) // 22
        h = hash01_grid(col_i, row_i, seed + 141)
        # Missing/sunk outer slabs let the cave slag show through naturally
        edge_dist = np.minimum(
            np.where(vert, np.minimum(xs - 194, 238 - xs), 99),
            np.where(horz, np.minimum(ys - 82, 126 - ys), 99),
        )
        # Compute clean distance inside the union of corridors
        dv = np.where(vert, np.minimum(xs - 194, 238 - xs), -99)
        dh = np.where(horz, np.minimum(ys - 82, 126 - ys), -99)
        edge_dist = np.maximum(dv, dh)
        keep_slab = lane & ~((edge_dist < 6) & (h > 0.78))
        # Muted weathered bell-metal slabs (dusk/plum/mauve, subtle stone lip only on worn slabs)
        plate = np.where(h < 0.35, IX["dusk"], np.where(h < 0.78, IX["plum"], IX["mauve"]))
        seam = (sx == 0) | (sy == 0)
        plate = np.where(seam, IX["night"], plate)
        # Soft worn top bevel (mauve/stone, never harsh cream gridlines)
        plate = np.where((sy == 1) & (sx > 1) & (sx < 20) & (h > 0.45), IX["mauve"], plate)
        plate = np.where((sy == 1) & (sx > 3) & (sx < 16) & (h > 0.76), IX["stone"], plate)
        plate = np.where((sy == 13) | (sx == 21), IX["night"], plate)
        # Subtle organic hair-cracks & encroaching tar patches
        crack_n = vnoise_grid(H, W, 6.0, seed=seed + 143)
        plate = np.where((np.abs(crack_n - 0.5) < 0.014) & ~seam, IX["night"], plate)
        tar_n = vnoise_grid(H, W, 16.0, seed=seed + 147)
        plate = np.where(tar_n > 0.76, IX["night"], plate)
        # Soft dark rim around the outside of the causeway so it sits recessed in the floor
        rim = walk & ~keep_slab & (self._blur(keep_slab.astype(np.float32), 1) > 0.15)
        buf[rim] = IX["night"]
        buf[keep_slab] = plate[keep_slab]

    def _eye_fissure(self, buf, xs, ys, walk, seed) -> None:
        """Room 3 north wall: a natural jagged horizontal rock-and-tar fissure where the Keeper's eye watches from.
        Lives strictly on the solid north wall face (never on walkable floor), tapering smoothly at both ends."""
        H, W = buf.shape
        x0, x1 = 88.0, 360.0
        t = np.clip((xs - x0) / (x1 - x0), 0.0, 1.0)
        end_fade = np.sin(t * np.pi) ** 0.55
        wob = (vnoise_grid(H, W, 14.0, seed=seed + 171) - 0.5) * 4.0
        mid_y = 42.0 + wob * end_fade
        half_h = (2.6 + (vnoise_grid(H, W, 7.0, seed=seed + 173) - 0.5) * 1.4) * end_fade
        in_span = (~walk) & (xs >= x0) & (xs <= x1)
        crack = in_span & (np.abs(ys - mid_y) < half_h)
        upper_lip = in_span & (ys >= mid_y - half_h - 1.6) & (ys < mid_y - half_h) & (half_h > 0.8)
        lower_lip = in_span & (ys > mid_y + half_h) & (ys <= mid_y + half_h + 1.4) & (half_h > 0.8)
        buf[upper_lip] = IX["plum"]
        buf[lower_lip] = IX["dusk"]
        buf[crack] = IX["void"]

    def _bell_rim(self, buf, xs, ys, walk, cx, cy, rx, ry, seed) -> None:
        """Room 4: a weathered, half-buried sunken bell-metal sanctuary circle integrated into the cave floor
        (broken in places, beveled with dark seams, buried under encroaching tar — never a clean geometric oval)."""
        H, W = buf.shape
        wob = (vnoise_grid(H, W, 18.0, seed=seed + 181) - 0.5) * 0.07
        e = _disc(xs, ys, cx, cy, rx, ry) + wob
        ang = np.degrees(np.arctan2(ys - cy, xs - cx))
        # Broken in three weathered gaps (SE, W, and N-E near the conduit) so it reads as ancient ruins
        broken = ((ang > 18) & (ang < 54)) | ((ang > 158) & (ang < 188)) | ((ang > -42) & (ang < -14))
        tar_bury = vnoise_grid(H, W, 14.0, seed=seed + 183) > 0.72
        band = walk & (e >= 0.84) & (e < 1.0) & ~broken & ~tar_bury
        outer_groove = walk & (e >= 1.0) & (e < 1.05) & ~broken & ~tar_bury
        inner_groove = walk & (e >= 0.78) & (e < 0.84) & ~broken & ~tar_bury
        buf[outer_groove | inner_groove] = IX["night"]
        # Segmented weathered bronze/stone blocks along the ring
        seg_seam = (np.abs(np.sin(np.radians(ang * 9.0))) < 0.06) & band
        lit = band & (ys < cy)
        buf[band] = IX["dusk"]
        buf[band & (e > 0.89)] = IX["mauve"]
        buf[lit & (e > 0.88)] = IX["stone"]
        buf[band & (e > 0.92) & (e < 0.96) & (ys < cy - ry * 0.4)] = IX["stone"]
        buf[seg_seam] = IX["night"]

    def _bell_conduit(self, buf, xs, ys, walk, bx, by, gx, gy) -> None:
        """Room 4: carved stone-and-bell-metal resonance channel inlaid into the floor connecting the Belfry Bell
        directly to the East Resonant Gate — makes 'ring bell -> shatter east gate' unmistakable without words."""
        # Grounded circular stone plinth pad under the belfry bell
        pad = walk & (_disc(xs, ys, bx, by + 2.0, 20.0, 11.0) < 1.0)
        pad_rim = walk & (_disc(xs, ys, bx, by + 2.0, 22.0, 12.5) < 1.0) & ~pad
        buf[pad_rim] = IX["night"]
        buf[pad] = IX["dusk"]
        buf[pad & (_disc(xs, ys, bx, by + 2.0, 17.0, 9.0) > 0.72)] = IX["mauve"]
        # Distance from each pixel to the line segment (bx, by) -> (gx, gy)
        vx, vy = gx - bx, gy - by
        l2 = vx * vx + vy * vy
        proj = np.clip(((xs - bx) * vx + (ys - by) * vy) / l2, 0.0, 1.0)
        px = bx + proj * vx
        py = by + proj * vy
        dist = np.hypot(xs - px, ys - py)
        # Recessed dark channel with inlaid bell-metal rails & resonance node pips every 18 px
        chan_outer = walk & (dist <= 4.2) & (proj > 0.14) & (proj < 0.98)
        chan_mid = walk & (dist <= 2.4) & (proj > 0.14) & (proj < 0.98)
        chan_core = walk & (dist <= 1.0) & (proj > 0.14) & (proj < 0.98)
        buf[chan_outer] = IX["night"]
        buf[chan_mid] = IX["dusk"]
        buf[chan_core] = IX["mauve"]
        # Periodic bell-metal inlay studs along the channel
        for u in (0.30, 0.50, 0.70, 0.88):
            nx, ny = bx + vx * u, by + vy * u
            node = walk & (np.hypot(xs - nx, ys - ny) <= 3.0)
            buf[node] = IX["night"]
            buf[walk & (np.hypot(xs - nx, ys - ny) <= 1.8)] = IX["stone"]
            buf[walk & (np.hypot(xs - nx, ys - ny) <= 0.9)] = IX["cream"]

    def _crack(self, buf, xs, ys, walk, seed) -> None:
        """r5's north crack: a jagged split in the floor at the fight floor's north edge (x 176-304, y 64-90), black
        tar welling in it, the slab edges lifted; the Keeper climbs up out of it (SKYFALL)."""
        cx = 240.0
        half = 64.0 * (1.0 - np.abs(xs - cx) / 70.0)
        jag = (hash01_grid(xs // 3, xs * 0, seed + 151) * 6.0) - 3.0
        mid = 76.0 + jag * 0.6 + 3.0 * np.sin((xs - cx) / 9.0)
        width = np.clip(half / 64.0, 0.0, 1.0) * (6.0 + 3.0 * np.cos((xs - cx) / 13.0))
        inside = walk & (np.abs(ys - mid) < width) & (np.abs(xs - cx) < 70)
        lip_t = walk & (np.abs(ys - (mid - width)) < 1.5) & (np.abs(xs - cx) < 70) & (width > 1.0)
        lip_b = walk & (np.abs(ys - (mid + width)) < 1.5) & (np.abs(xs - cx) < 70) & (width > 1.0)
        buf[inside] = IX["void"]
        buf[inside & (hash01_grid(xs // 2, ys // 2, seed + 153) > 0.9)] = IX["night"]
        buf[lip_t] = IX["night"]
        buf[lip_b] = IX["mauve"]
        buf[lip_b & ((xs % 4) == 0)] = IX["stone"]

    def _hoard(self, buf, xs, ys, walk, cx, cy, seed) -> None:
        """Round the lantern's fall: a ring of shattered jars' glass (gold/apricot glints on night) and a splash of the
        floor cracked by its landing."""
        e = _disc(xs, ys, cx, cy, 30.0, 18.0)
        ring = walk & (e < 1.0) & (e > 0.25)
        n = hash01_grid(xs // 2, ys // 2, seed + 161)
        buf[ring & (n < 0.35)] = IX["night"]
        glass = ring & (n > 0.93)
        buf[glass] = IX["apricot"]
        buf[glass & ((xs + ys) % 2 == 0)] = IX["gold"]
        ang = np.arctan2((ys - cy) / 18.0, (xs - cx) / 30.0)
        cr = walk & (e < 1.7) & (e > 0.15) & (np.abs(np.sin(ang * 5.0 + 1.1)) < 0.05)
        buf[cr] = IX["void"]


def _spec() -> ThemeSpec:
    base = next(s for s, _p in SPECS_1_2 if s.id == "manor")
    fields = dict(base.__dict__)
    fields.update(
        id="hollow",
        name="The Hollow under the Bell",
        seed=4711,
        prop_sheet="hollow",
        door_sheet="",
        default_decor=(),
        notes="1:hollow_r1..r5 only (the finale; docs/fullgame/opengame/notes/FINALE_HOLLOW.md).",
    )
    return ThemeSpec(**fields)


SPECS_HOLLOW: list[tuple[ThemeSpec, type[ThemePainter]]] = [(_spec(), HollowPainter)]
