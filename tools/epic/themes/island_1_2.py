"""Islands 0, 1 & 2 themes: undercroft, manor, belfry_nave, great_toll_shaft, bell_outer, bell_cavern, wick_cellar, lighthouse, galleon, locks, leviathan_belly, seabed."""
from __future__ import annotations

from typing import Any

import numpy as np

from .base import ThemePainter, ThemeSpec
from .kit import IX, LIGHT_IX, SHADE_IX, chamfer_dist, fbm_grid, hash01_grid, ramp_blend
from . import manor_foyer as _foyer  # manor_r1 (The Grand Foyer) branches


class UndercroftPainter(ThemePainter):
    """Bell Isle catacombs: calm luminous flagstones (luma ~76-84), arched bone niches & crisp blue water."""

    def paint_floor(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_ground"]
        if not np.any(mask):
            return
        s = self.spec
        xs, ys = ctx["xs"], ctx["ys"]
        bg = ctx["bg"]
        nb = ctx["n_broad"]
        nf = ctx["n_fine"]
        warm = ctx["warm"]

        sh, sw = 10, 16
        row_id = ys // sh
        ox = np.where((row_id & 1) == 1, sw // 2, 0)
        sx = (xs + ox) % sw
        sy = ys % sh
        slab_h = hash01_grid((xs + ox) // sw, row_id, s.seed + 59)

        # Calm mid-tone catacomb slate: dusk -> plum -> mauve (~76-84 luma), clearly above dark walls (~44) & void (~14)
        slab_f = np.clip(nb * 0.46 + slab_h * 0.34 + warm * 0.08 + 0.14, 0.0, 0.96)
        out = ramp_blend(s.floor_ramp, slab_f, bg)

        # Soft Bayer-dithered mortar seams (never a harsh black brick grid)
        is_seam = ((sx == 0) | (sy == 0)) & (bg < 0.56)
        out = np.where(is_seam, IX["night"], out)
        # Gentle top-left catchlight on worn flagstones
        is_bev = (sy == 1) & (sx > 1) & (sx < sw - 2) & (slab_h > 0.68) & (bg < 0.36)
        out = np.where(is_bev, IX["stone"], out)
        # Damp moss veins near water/cool corners + sparse bronze echo flecks
        damp = (nb < 0.28) & (nf < 0.10) & (~is_seam)
        out = np.where(damp, IX["pine"], out)
        out = np.where((sx == 8) & (sy == 5) & (slab_h > 0.91), IX["apricot"], out)
        buf[mask] = out[mask]

    def paint_paths(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_path"]
        if not np.any(mask):
            return
        s = self.spec
        xs, ys, lx, ly, ts = ctx["xs"], ctx["ys"], ctx["lx"], ctx["ly"], ctx["ts"]
        bg, nb = ctx["bg"], ctx["n_broad"]

        is_edge = (
            ((~ctx["n_up_path"]) & (ly == 0))
            | ((~ctx["n_dn_path"]) & (ly == ts - 1))
            | ((~ctx["n_lt_path"]) & (lx == 0))
            | ((~ctx["n_rt_path"]) & (lx == ts - 1))
        )
        is_inner = (
            ((~ctx["n_up_path"]) & (ly == 1))
            | ((~ctx["n_dn_path"]) & (ly == ts - 2))
            | ((~ctx["n_lt_path"]) & (lx == 1))
            | ((~ctx["n_rt_path"]) & (lx == ts - 2))
        )
        main, hi, edge, trim = IX[s.path_main], IX[s.path_hi], IX[s.path_edge], IX[s.path_trim]
        dk = SHADE_IX[main]
        out = np.full(buf.shape, main, dtype=np.uint8)
        out = np.where((nb > 0.54) & (bg < 0.42), hi, out)
        out = np.where((((xs + ys) % 8) == 0) & (bg < 0.32), dk, out)
        out = np.where(is_inner & (((xs + ys) % 3) != 0), trim, out)
        out = np.where(is_edge, edge, out)
        buf[mask] = out[mask]

    def paint_post(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        m_wall = ctx["m_wall"]
        dn_open = ~ctx["n_dn_wall"]
        xs, ly, ts = ctx["xs"], ctx["ly"], ctx["ts"]
        # Arched crypt alcoves spaced every 32px along south-facing walls
        alcove = m_wall & dn_open & (ly >= ts - 5) & (ly <= ts - 2)
        ax = xs % 32
        in_arch = alcove & (ax >= 13) & (ax <= 18) & ~((ly == ts - 5) & ((ax == 13) | (ax == 18)))
        buf[in_arch] = IX["void"]
        # Tiny pale bone/urn glints inside crypt alcoves
        glint = alcove & (ly == ts - 3) & ((ax == 15) | (ax == 16))
        buf[glint] = IX["stone"]


class ManorPainter(ThemePainter):
    """Bellmaker's Manor: calm satin-wood parquet (zero visual static!), velvet runners & gilded portraits."""

    @staticmethod
    def _rid(ctx: dict[str, Any]) -> str:
        return str(ctx.get("meta", {}).get("id", "")).lower()

    def _gallery_boards(self, ctx: dict[str, Any], scale: int = 1) -> np.ndarray:
        """manor_r7 (Hall of Shifting Eyes): long east-west oak boards, plum with dusk seams, staggered joints, a rare
        lit board edge. No dither and no speckle, so the gaze cones read cleanly on top. scale=2 draws the same floor
        half size (the foyer far below the atrium)."""
        xs, ys = ctx["xs"] // scale, ctx["ys"] // scale
        bh = 5
        row = ys // bh
        rl = 18 + (hash01_grid(row, row * 3, self.spec.seed + 811) * 20).astype(np.int32)   # board length per row
        off = (hash01_grid(row, row, self.spec.seed + 817) * 31).astype(np.int32)
        bx = (xs + off) // rl
        tone = hash01_grid(bx, row, self.spec.seed + 823)
        out = np.full(xs.shape, IX["plum"], dtype=np.uint8)
        out = np.where(tone < 0.18, IX["dusk"], out)
        out = np.where((ys % bh == 1) & (tone > 0.86), IX["mauve"], out)            # a few boards catch the light
        out = np.where(ys % bh == 0, IX["dusk"], out)                                 # board seams
        out = np.where(((xs + off) % rl == 0) & (ys % bh != 0), IX["night"], out)     # end joints
        return out

    # ---- manor_r6 (Draped Choir Parlour) ----------------------------------------------------------------------
    R6_LOFT = (192, 64, 320, 96)       # x0, y0, x1, y1 of the choir loft stage (behind the two curtained arches)
    R6_VEST_Y = 240                    # the vestibule starts here (row 15)

    def _choir_boards(self, ctx: dict[str, Any]) -> np.ndarray:
        """Parlour and gallery floor: polished north-south boards (the gallery next door runs east-west), 6 px wide,
        plum with dusk seams and staggered night end joints, a rare lit edge. No dither, no speckle."""
        xs, ys = ctx["xs"], ctx["ys"]
        bw = 7
        col = xs // bw
        rl = 30 + (hash01_grid(col, col * 5, self.spec.seed + 911) * 26).astype(np.int32)
        off = (hash01_grid(col, col, self.spec.seed + 917) * 41).astype(np.int32)
        seg = (ys + off) // rl
        tone = hash01_grid(col, seg, self.spec.seed + 923)
        out = np.full(xs.shape, IX["plum"], dtype=np.uint8)
        out = np.where(tone < 0.10, IX["dusk"], out)
        out = np.where((xs % bw == 1) & (tone > 0.90), IX["mauve"], out)
        out = np.where(xs % bw == 0, IX["dusk"], out)
        out = np.where(((ys + off) % rl == 0) & (xs % bw != 0), IX["night"], out)
        return out

    def _choir_floor(self, ctx: dict[str, Any]) -> np.ndarray:
        """manor_r6: boards in the parlour and gallery, a calm marble chequer in the vestibule, and the lit stage boards
        of the choir loft (east-west, a storey up behind the arcade)."""
        xs, ys = ctx["xs"], ctx["ys"]
        out = self._choir_boards(ctx)
        # vestibule: large staggered flagstones (32x16), plum with dusk joints, a lit top edge on a few
        row = ys // 16
        sx = (xs + np.where(row % 2 == 1, 16, 0)) // 32
        ft = hash01_grid(sx, row, self.spec.seed + 947)
        mar = np.full(xs.shape, IX["plum"], dtype=np.uint8)
        mar = np.where(((xs + np.where(row % 2 == 1, 16, 0)) % 32 == 0) | (ys % 16 == 0), IX["dusk"], mar)
        mar = np.where((ys % 16 == 1) & (ft > 0.6) & ((xs + np.where(row % 2 == 1, 16, 0)) % 32 > 1), IX["mauve"], mar)
        out = np.where(ys >= self.R6_VEST_Y, mar, out)
        # choir loft stage
        x0, y0, x1, y1 = self.R6_LOFT
        loft = (xs >= x0) & (xs < x1) & (ys >= y0) & (ys < y1)
        out = np.where(loft, self._choir_stage(ctx), out)
        return out

    def _choir_stage(self, ctx: dict[str, Any]) -> np.ndarray:
        xs, ys = ctx["xs"], ctx["ys"]
        bh = 4
        row = ys // bh
        rl = 20 + (hash01_grid(row, row * 3, self.spec.seed + 931) * 18).astype(np.int32)
        off = (hash01_grid(row, row, self.spec.seed + 937) * 29).astype(np.int32)
        tone = hash01_grid((xs + off) // rl, row, self.spec.seed + 941)
        st = np.full(xs.shape, IX["mauve"], dtype=np.uint8)
        st = np.where(tone < 0.3, IX["plum"], st)
        st = np.where(ys % bh == 0, IX["plum"], st)
        st = np.where(((xs + off) % rl == 0) & (ys % bh != 0), IX["dusk"], st)
        st = np.where((ys % bh == 1) & (tone > 0.93), IX["stone"], st)
        return st

    def _choir_runner(self, ctx: dict[str, Any], mask: np.ndarray) -> np.ndarray:
        """The vestibule runner: night edge, gold trim, plum band, wine centre, a small gilt lozenge every 32 px."""
        xs, ys = ctx["xs"], ctx["ys"]
        dist_in = chamfer_dist(mask)
        out = np.full(mask.shape, IX["wine"], dtype=np.uint8)
        out = np.where(dist_in < 4.0, IX["plum"], out)
        out = np.where(dist_in < 3.0, IX["gold"], out)
        out = np.where(dist_in < 2.0, IX["plum"], out)
        out = np.where(dist_in < 1.0, IX["night"], out)
        ctr = (ys >= 264) & (ys < 288)            # the east-west leg, rows 16-17: lozenges on its centre line y 272
        loz = np.abs((xs % 32) - 16) + np.abs(ys - 271.5)
        out = np.where(ctr & (loz <= 2.5) & (dist_in > 6.0), IX["rose"], out)
        out = np.where(ctr & (loz <= 1.0) & (dist_in > 6.0), IX["gold"], out)
        return out

    def _choir_special(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        """The loft arcade's choir rail (R) and the back stair (S)."""
        xs, ys, lx, ly = ctx["xs"], ctx["ys"], ctx["lx"], ctx["ly"]
        if np.any(ctx["m_rail"]):
            # looking up into the loft through an arch: the stage boards, then a moulded rail on turned balusters
            m = ctx["m_rail"]
            out = self._choir_stage(ctx)
            out = np.where(ly == 5, IX["dusk"], out)                       # shadow under the rail cap
            out = np.where(ly == 6, IX["stone"], out)                      # rail cap, lit top
            out = np.where(ly == 7, IX["mauve"], out)
            out = np.where(ly == 8, IX["plum"], out)
            bal = (ly >= 9) & (ly <= 12)
            bx = (xs - 1) % 4
            out = np.where(bal & (bx == 0), IX["mauve"], out)
            out = np.where(bal & (bx == 1), IX["plum"], out)
            out = np.where(bal & (bx >= 2), IX["night"], out)
            out = np.where(bal & (bx == 0) & (ly == 10), IX["stone"], out)  # the baluster's swell catches the light
            out = np.where(ly == 13, IX["mauve"], out)                     # plinth
            out = np.where(ly == 14, IX["plum"], out)
            out = np.where(ly == 15, IX["night"], out)
            buf[m] = out[m]
        if np.any(ctx["m_stairs"]):
            # the back stair up to the gallery: oak treads, lit nosing, dark riser, the velvet runner carried up
            m = ctx["m_stairs"]
            st = ys % 6
            out = np.full(buf.shape, IX["plum"], dtype=np.uint8)
            out = np.where(st == 0, IX["mauve"], out)
            out = np.where(st >= 4, IX["dusk"], out)
            out = np.where(st == 5, IX["night"], out)
            run = (xs >= 360) & (xs < 376)
            rout = np.where(st == 0, IX["rose"], np.where(st >= 4, IX["plum"], IX["wine"]))
            rout = np.where((xs == 360) | (xs == 375), IX["gold"], rout)
            out = np.where(run, rout, out)
            buf[m] = out[m]

    # ---- manor_r8 (The Fireplace Study) -----------------------------------------------------------------------
    R8_INGLE = (144, 64, 304, 96)      # x0, y0, x1, y1: the inglenook flags in front of and beside the fire
    R8_HEARTH = (160, 64, 176, 80)     # the hearthstone, where the fire screen belongs
    R8_CLOSET = (96, 32, 160, 96)      # the steward's closet (and its doorway)

    @staticmethod
    def _in(xs: np.ndarray, ys: np.ndarray, r: tuple[int, int, int, int]) -> np.ndarray:
        return (xs >= r[0]) & (xs < r[2]) & (ys >= r[1]) & (ys < r[3])

    def _study_floor(self, ctx: dict[str, Any]) -> np.ndarray:
        """manor_r8: a chevron parquet (8 px columns of 4 px boards, slanting alternately so they meet in Vs), plum with
        dusk seams, a few warm boards; quiet so the firelight and the screen's shadow read on it. The closet gets plain
        dark north-south boards; the inglenook gets sooty stone flags; the hearthstone is black with soot except one
        clean, screen-shaped patch with two castor marks (where the screen stood before the steward moved it)."""
        xs, ys = ctx["xs"], ctx["ys"]
        seed = self.spec.seed
        col = xs // 8
        lx = xs % 8
        even = (col % 2) == 0
        diag = np.where(even, ys + lx, ys + 7 - lx)
        idx = diag // 4
        tone = hash01_grid(col, idx, seed + 881)
        out = np.full(xs.shape, IX["plum"], dtype=np.uint8)
        out = np.where(tone < 0.20, IX["dusk"], out)
        out = np.where((tone > 0.90) & (diag % 4 == 1), IX["wine"], out)
        out = np.where(diag % 4 == 0, IX["dusk"], out)
        out = np.where((lx == 0) & (diag % 4 != 0), IX["night"], out)
        # closet: narrow north-south boards, a shade darker than the study
        cl = self._in(xs, ys, self.R8_CLOSET)
        bx = xs // 6
        joint = (ys + (hash01_grid(bx, bx * 5, seed + 887) * 37).astype(np.int32)) % 29 == 0
        cb = np.where(hash01_grid(bx, bx, seed + 883) < 0.35, IX["dusk"], IX["plum"])
        cb = np.where(xs % 6 == 0, IX["night"], cb)
        cb = np.where(joint & (xs % 6 != 0), IX["night"], cb)
        out = np.where(cl, cb, out)
        # inglenook: big square hearth flags 16 x 16 laid in a grid (not a running bond, which read as a brick wall face
        # in play), pale and warm where the fire washes them, a lit top edge and a dark joint, soot round the fire
        ing = self._in(xs, ys, self.R8_INGLE)
        frow = (ys - 64) // 16
        fx = xs % 16
        fy = (ys - 64) % 16
        fid = hash01_grid(xs // 16, frow, seed + 889)
        soot = np.abs(xs - 168) + np.abs(ys - 64) * 2 < 30
        flag = np.where(fid < 0.30, IX["plum"], IX["mauve"])
        flag = np.where((fy == 1) & (fx > 0) & (fx < 15), IX["stone"], flag)              # lit top edge of each flag
        flag = np.where((fy >= 14) & (fx > 0), IX["dusk"], flag)                          # its lower edge, in shade
        flag = np.where((fy == 0) | (fx == 0), IX["night"], flag)                         # joints
        flag = np.where(soot & (flag != IX["night"]), IX["dusk"], flag)
        out = np.where(ing, flag, out)
        # the hearthstone: one sooty slab, and the clean footprint of the screen on it
        hs = self._in(xs, ys, self.R8_HEARTH)
        hx, hy = xs - 160, ys - 64
        slab = np.full(xs.shape, IX["night"], dtype=np.uint8)
        slab = np.where((hy == 0) | (hy == 15) | (hx == 0) | (hx == 15), IX["void"], slab)
        clean = (hx >= 2) & (hx <= 13) & (hy >= 9) & (hy <= 13)
        slab = np.where(clean, IX["mauve"], slab)
        slab = np.where(clean & (hy == 9), IX["stone"], slab)
        slab = np.where(clean & ((hx == 2) | (hx == 13)) & (hy == 13), IX["dusk"], slab)   # castor marks
        slab = np.where((hy >= 1) & (hy <= 3) & ((hx + hy) % 3 == 0) & (hx > 1) & (hx < 14), IX["void"], slab)
        out = np.where(hs, slab, out)
        return out

    def _study_rug(self, ctx: dict[str, Any], mask: np.ndarray) -> np.ndarray:
        """manor_r8 rug in front of the hearth (and the exit mats): a wine field, a night edge with a gold line and a
        coral band, and a rose lozenge medallion in the middle facing the fire."""
        xs, ys = ctx["xs"], ctx["ys"]
        dist_in = chamfer_dist(mask)
        out = np.full(xs.shape, IX["wine"], dtype=np.uint8)
        out = np.where(dist_in < 7.0, IX["plum"], out)
        out = np.where(dist_in < 5.0, IX["coral"], out)
        out = np.where(dist_in < 4.0, IX["plum"], out)
        out = np.where(dist_in < 3.0, IX["gold"], out)
        out = np.where(dist_in < 2.0, IX["plum"], out)
        out = np.where(dist_in < 1.0, IX["night"], out)
        rug = self._in(xs, ys, (112, 112, 224, 160))
        loz = np.abs(xs - 168) * 0.5 + np.abs(ys - 136)
        out = np.where(rug & (loz <= 12.0) & (dist_in > 8.0), IX["rose"], out)
        out = np.where(rug & (loz <= 10.0) & (dist_in > 8.0), IX["wine"], out)
        out = np.where(rug & (loz <= 6.0) & (dist_in > 8.0), IX["coral"], out)
        out = np.where(rug & (loz <= 3.0) & (dist_in > 8.0), IX["gold"], out)
        for cx in (124, 212):
            sm = np.abs(xs - cx) + np.abs(ys - 136) * 2
            out = np.where(rug & (sm <= 4) & (dist_in > 8.0), IX["rose"], out)
        return out

    def _study_fender(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        """manor_r8 'R' row: the inglenook's raised stone curb with a brass fender rail along it. Firelight passes over;
        Wick and the screen don't."""
        m = ctx["m_rail"]
        if not np.any(m):
            return
        xs, ly = ctx["xs"], ctx["ly"]
        out = np.full(buf.shape, IX["mauve"], dtype=np.uint8)
        out = np.where(ly <= 1, IX["stone"], out)
        out = np.where((ly >= 2) & (ly <= 7) & ((xs % 16) == 0), IX["dusk"], out)
        out = np.where(ly == 4, IX["gold"], out)                      # the brass rail
        out = np.where(ly == 5, IX["apricot"], out)
        out = np.where((ly >= 3) & (ly <= 6) & ((xs % 16) == 8), IX["apricot"], out)   # rail posts
        out = np.where((ly >= 3) & (ly <= 6) & ((xs % 16) == 8) & (ly == 3), IX["gold"], out)
        # a low curb: its face is only a few px tall, the floor carries on past it (it must not read as a wall)
        out = np.where((ly >= 8) & (ly <= 12), IX["mauve"], out)
        out = np.where(ly >= 12, IX["dusk"], out)                     # the curb's short face down to the study floor
        out = np.where(ly == 12, IX["stone"], out)
        out = np.where((ly >= 13) & ((xs % 16) == 0), IX["night"], out)
        out = np.where(ly >= 15, IX["night"], out)
        buf[m] = out[m]

    def paint_floor(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_ground"]
        if not np.any(mask):
            return
        if self._rid(ctx) == "manor_r8":
            out = self._study_floor(ctx)
            buf[mask] = out[mask]
            return
        if self._rid(ctx) == "manor_r1":
            out = _foyer.floor(self, ctx)
            buf[mask] = out[mask]
            return
        if self._rid(ctx) == "manor_r7":
            out = self._gallery_boards(ctx)
            buf[mask] = out[mask]
            return
        if self._rid(ctx) == "manor_r6":
            out = self._choir_floor(ctx)
            buf[mask] = out[mask]
            return
        s = self.spec
        xs, ys = ctx["xs"], ctx["ys"]
        bg = ctx["bg"]
        nb = ctx["n_broad"]
        warm = ctx["warm"]

        # Calm 16x16 alternating satin-wood parquet panels (low-contrast dusk/plum/wine, luma ~74-82)
        bx = xs // 16
        by = ys // 16
        horiz = ((bx + by) & 1) == 0
        pl_i = np.where(horiz, ys % 8, xs % 8)
        pl_id = np.where(horiz, ys // 8, xs // 8)
        bh = hash01_grid(bx, by * 7 + pl_id, s.seed + 71)
        tile_tone = np.where(horiz, 0.08, -0.05)
        field = np.clip(nb * 0.44 + bh * 0.24 + warm * 0.10 + tile_tone + 0.14, 0.0, 0.88)
        out = ramp_blend(s.floor_ramp, field, bg)

        # Soft dithered panel joints (never stark black-and-apricot TV static)
        panel_edge = ((xs % 16 == 0) | (ys % 16 == 0)) & (bg < 0.52)
        plank_seam = (pl_i == 0) & (bg < 0.34)
        out = np.where(panel_edge | plank_seam, IX["dusk"], out)
        out = np.where((xs % 16 == 0) & (ys % 16 == 0), IX["night"], out)

        # Quiet satin sheen on select boards + sparse subtle gilded marquetry pins
        sheen = (pl_i == 1) & (~panel_edge) & (bh > 0.78) & (bg < 0.22)
        out = np.where(sheen, IX["mauve"], out)
        pin = (xs % 16 == 8) & (ys % 16 == 8) & (bh > 0.88)
        out = np.where(pin, IX["apricot"], out)
        buf[mask] = out[mask]

    def paint_paths(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_path"]
        if not np.any(mask):
            return
        s = self.spec
        xs, ys, lx, ly, ts = ctx["xs"], ctx["ys"], ctx["lx"], ctx["ly"], ctx["ts"]
        bg, nb = ctx["bg"], ctx["n_broad"]
        if self._rid(ctx) == "manor_r6":
            out = self._choir_runner(ctx, mask)
            buf[mask] = out[mask]
            return
        if self._rid(ctx) == "manor_r8":
            out = self._study_rug(ctx, mask)
            buf[mask] = out[mask]
            return
        if self._rid(ctx) == "manor_r1":
            out = _foyer.runner(self, ctx, mask)
            buf[mask] = out[mask]
            return
        if self._rid(ctx) == "manor_r7":
            # a plain velvet runner: night edge, gold trim one pixel in, a plum band for depth, a wine centre, and
            # small gilt lozenges every 32 px on its centre line so the eye follows it to the exit
            dist_in = chamfer_dist(mask)
            peak = float(dist_in.max()) if dist_in.size else 0.0
            out = np.full(buf.shape, IX["wine"], dtype=np.uint8)
            out = np.where((dist_in < 6.0) & ((xs + ys) % 2 == 0), IX["plum"], out)
            out = np.where(dist_in < 4.0, IX["plum"], out)
            out = np.where(dist_in < 3.0, IX["gold"], out)
            out = np.where(dist_in < 2.0, IX["plum"], out)
            out = np.where(dist_in < 1.0, IX["night"], out)
            loz = np.abs((xs % 32) - 16) + np.abs(dist_in - peak) * 1.0
            out = np.where((loz <= 2.5) & (dist_in > 8.0), IX["rose"], out)
            out = np.where((loz <= 0.9) & (dist_in > 8.0), IX["gold"], out)
            buf[mask] = out[mask]
            return

        is_edge = (
            ((~ctx["n_up_path"]) & (ly == 0))
            | ((~ctx["n_dn_path"]) & (ly == ts - 1))
            | ((~ctx["n_lt_path"]) & (lx == 0))
            | ((~ctx["n_rt_path"]) & (lx == ts - 1))
        )
        is_inner = (
            ((~ctx["n_up_path"]) & (ly == 1))
            | ((~ctx["n_dn_path"]) & (ly == ts - 2))
            | ((~ctx["n_lt_path"]) & (lx == 1))
            | ((~ctx["n_rt_path"]) & (lx == ts - 2))
        )
        main, hi, edge, trim = IX[s.path_main], IX[s.path_hi], IX[s.path_edge], IX[s.path_trim]
        dk = SHADE_IX[main]
        # Refined velvet wine runner: calm plush weave + crisp warm trim border (no noisy per-tile diamonds)
        out = np.full(buf.shape, main, dtype=np.uint8)
        out = np.where((nb > 0.62) & (bg < 0.34), hi, out)
        out = np.where((((xs + ys) % 8) == 0) & (bg < 0.32), dk, out)
        out = np.where(is_inner & (((xs + ys) % 4) != 0), trim, out)
        out = np.where(is_edge, edge, out)
        buf[mask] = out[mask]

    def paint_post(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        m_wall = ctx["m_wall"]
        dn_open = ~ctx["n_dn_wall"]
        xs, ly, ts = ctx["xs"], ctx["ly"], ctx["ts"]
        # Hanging portrait frames every 48px on south walls
        px_i = xs % 48
        frame = m_wall & dn_open & (px_i >= 20) & (px_i <= 27) & (ly >= ts - 6) & (ly <= ts - 2)
        if self._rid(ctx) == "manor_r6":
            # no frames on the loft's back wall: the tuning fork and the organ stand in front of it
            frame = frame & ~((xs >= 192) & (xs < 320) & (ctx["ys"] < 64))
        if self._rid(ctx) == "manor_r1":
            frame = frame & False   # the foyer's walls carry its real portraits and ways, no painted frames
        border = frame & ((px_i == 20) | (px_i == 27) | (ly == ts - 6) | (ly == ts - 2))
        inner = frame & (~border)
        buf[inner] = IX["deep"]
        buf[border] = IX["gold"]
        # Tiny pale portrait face silhouette inside
        face = inner & (ly == ts - 4) & ((px_i == 23) | (px_i == 24))
        buf[face] = IX["apricot"]


    def paint_pit(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        if self._rid(ctx) != "manor_r7" or not np.any(ctx["m_pit"]):
            super().paint_pit(buf, ctx)
            return
        # The atrium: looking down on the foyer floor a storey below. The same boards at half size, sunk into the
        # dark (night/void), a dim velvet rug on them, and the gallery's 5 px drop face along the north edge.
        mask = ctx["m_pit"]
        xs, ys, ly = ctx["xs"], ctx["ys"], ctx["ly"]
        far = self._gallery_boards(ctx, scale=2)
        out = np.where(far == IX["plum"], IX["night"], np.where(far == IX["mauve"], IX["dusk"], IX["void"]))
        out = out.astype(np.uint8)
        # far-below rug (the foyer runner), centred under the chandelier
        rug = (xs >= 376) & (xs < 504) & (ys >= 152) & (ys < 192)
        out = np.where(rug, IX["night"], out)
        rug_in = (xs >= 378) & (xs < 502) & (ys >= 154) & (ys < 190)
        out = np.where(rug & ~rug_in, IX["plum"], out)
        out = np.where(rug_in, IX["dusk"], out)
        # depth: the floor below is darkest right under the gallery
        dist_n = chamfer_dist(mask)
        out = np.where((dist_n < 10.0) & ((xs + ys) % 2 == 0), IX["void"], out)
        out = np.where(dist_n < 5.0, IX["void"], out)
        drop_n = ctx["n_up_land"] & (ly < 6)
        out = np.where(drop_n & (ly < 4), IX["dusk"], out)
        out = np.where(drop_n & (ly == 0), IX["mauve"], out)
        out = np.where(drop_n & (ly >= 4), IX["void"], out)
        buf[mask] = out[mask]

    def paint_special_floors(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        super().paint_special_floors(buf, ctx)
        if self._rid(ctx) == "manor_r6":
            self._choir_special(buf, ctx)
            return
        if self._rid(ctx) == "manor_r8":
            self._study_fender(buf, ctx)
            return
        if self._rid(ctx) == "manor_r1":
            _foyer.special(self, buf, ctx)
            return
        if self._rid(ctx) != "manor_r7":
            return
        if np.any(ctx["m_stairs"]):
            # The gallery stair: oak treads with a lit nosing and a dark riser, the velvet runner carried down the middle.
            m = ctx["m_stairs"]
            xs, ys = ctx["xs"], ctx["ys"]
            st = ys % 6
            out = np.full(buf.shape, IX["plum"], dtype=np.uint8)
            out = np.where(st == 0, IX["mauve"], out)
            out = np.where(st >= 4, IX["dusk"], out)
            out = np.where(st == 5, IX["night"], out)
            run = (xs >= 30) & (xs < 50)
            rout = np.where(st == 0, IX["rose"], np.where(st >= 4, IX["plum"], IX["wine"]))
            rout = np.where((xs == 30) | (xs == 49), IX["gold"], rout)
            out = np.where(run, rout, out)
            buf[m] = out[m]
        if not np.any(ctx["m_rail"]):
            return
        # The parapet at the atrium edge (R): gallery boards up to a stone curb, then the curb's face dropping away.
        m = ctx["m_rail"]
        ly = ctx["ly"]
        out = self._gallery_boards(ctx)
        out = np.where(ly >= 9, IX["mauve"], out)
        out = np.where(ly == 9, IX["stone"], out)
        out = np.where(ly >= 11, IX["dusk"], out)
        out = np.where(ly >= 14, IX["night"], out)
        buf[m] = out[m]


class BellOuterPainter(ThemePainter):
    """Island 1 outer zones: organic meadow + domain-warped worn paths that break rigid '+' crosshairs in paint."""

    def paint_floor(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_ground"]
        if not np.any(mask):
            return
        s = self.spec
        xs, ys = ctx["xs"], ctx["ys"]
        bg, nb, nf, warm = ctx["bg"], ctx["n_broad"], ctx["n_fine"], ctx["warm"]
        rid = str(ctx.get("meta", {}).get("id", "")).lower()

        if "graveyard" in rid:
            ramp = ("pine", "teal", "jade")
            field = np.clip(nb * 0.68 + warm * 0.14 + 0.08, 0.0, 0.94)
        elif "manor" in rid:
            ramp = ("pine", "teal", "jade", "lime")
            field = np.clip(nb * 0.64 + warm * 0.16 + 0.10, 0.0, 0.92)
        elif "forecourt" in rid:
            ramp = ("pine", "teal", "jade")
            field = np.clip(nb * 0.66 + warm * 0.18 + 0.10, 0.0, 0.95)
        else:
            ramp = ("pine", "teal", "jade", "lime")
            field = np.clip(nb * 0.64 + warm * 0.20 + 0.12, 0.0, 0.96)

        if rid == "bell_yard":
            # Chime Town: a kept lawn. Two calm bands, dithered only in narrow seams, no gold confetti.
            ramp = ("teal", "teal", "jade")
            field = np.clip(nb * 0.55 + warm * 0.15 + 0.12, 0.0, 0.999)
            out = ramp_blend(ramp, field, bg)
            tuft = (nf < 0.006) & (nb > 0.45)
            out = np.where(tuft, LIGHT_IX[out], out)
            buf[mask] = out[mask]
            return
        out = ramp_blend(ramp, field, bg)
        # Subtle grass tuft strokes & sparse clover/petals (calm, organic meadow)
        tuft = (nf < 0.014) & (nb > 0.35)
        out = np.where(tuft, LIGHT_IX[out], out)
        shade_t = (nf > 0.986) & (nb < 0.65)
        out = np.where(shade_t, SHADE_IX[out], out)
        if "manor" in rid:
            # Asymmetric drifting estate rose petals in NW quadrant
            petal = (nf > 0.996) & (xs < ctx["W"] * 0.62) & (ys < ctx["H"] * 0.58)
            out = np.where(petal, IX["rose"], out)
        elif "yard" in rid:
            blossom = (nf > 0.9965) & (nb > 0.58)
            out = np.where(blossom, IX["gold"], out)
        buf[mask] = out[mask]

    def paint_paths(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_path"]
        if not np.any(mask):
            return
        s = self.spec
        H, W = ctx["H"], ctx["W"]
        xs, ys = ctx["xs"], ctx["ys"]
        bg, nb, nf, warm = ctx["bg"], ctx["n_broad"], ctx["n_fine"], ctx["warm"]
        rid = str(ctx.get("meta", {}).get("id", "")).lower()

        # Paint meadow grass underneath path first so encroaching grass & moss blends seamlessly!
        grass_buf = buf.copy()
        saved_m = ctx["m_ground"]
        ctx["m_ground"] = mask
        self.paint_floor(grass_buf, ctx)
        ctx["m_ground"] = saved_m

        dist_in = chamfer_dist(mask)
        if rid == "bell_yard":
            # Chime Town streets: laid cobbles with a stone kerb, gentle edges, no moss blotches or grass fringe.
            wob = (fbm_grid(H, W, 20.0, seed=s.seed + 351, octaves=2) - 0.5) * 5.0
            ed = dist_in + wob
            # flagstones 12x8 in a half-offset bond: flat faces, soft plum joints, a worn lit corner
            row_id = ys // 8
            ox = np.where((row_id & 1) == 1, 6, 0)
            cx = (xs + ox) % 12
            cy = ys % 8
            st_h = hash01_grid((xs + ox) // 12, row_id, s.seed + 353)
            stone = np.where(st_h < 0.12, IX["stone"], IX["mauve"]).astype(np.uint8)
            out = np.where((cx == 1) & (cy == 1), LIGHT_IX[stone], stone)
            out = np.where((cx == 0) | (cy == 0), IX["plum"], out)
            out = np.where(ed < 3.2, IX["mauve"], out)        # kerb stones
            out = np.where(ed < 2.2, IX["stone"], out)        # kerb's lit top
            out = np.where(ed < 1.2, IX["night"], out)        # kerb shadow line
            out = np.where(ed < 0.4, grass_buf, out)
            buf[mask] = out[mask]
            return
        # Asymmetric domain-warped distance inward from non-path tiles breaks straight '+' edges organically!
        # Per-zone seed shift + low-frequency meander warp so left/right & top/bottom NEVER mirror
        z_off = sum(ord(ch) for ch in rid) % 97
        warp_lo = fbm_grid(H, W, 44.0, seed=s.seed + 301 + z_off, octaves=2)
        warp_hi = fbm_grid(H, W, 18.0, seed=s.seed + 317 + z_off, octaves=2)
        # Asymmetric lateral bias shifts apparent trail centerline off-axis & breaks '+' symmetry in paint
        asym_bias = (warp_lo - 0.5) * 14.5 + (warp_hi - 0.5) * 6.0
        # Keep doorway approaches (near map border or exits) firmer; meander more in the open interior
        border_d = np.minimum(np.minimum(xs, W - 1 - xs), np.minimum(ys, H - 1 - ys)).astype(np.float32)
        interior_w = np.clip((border_d - 20.0) / 32.0, 0.12, 1.0)
        eff_dist = dist_in + asym_bias * interior_w

        # Weathered irregular cobble / stepping-stone pattern
        row_id = ys // 7
        ox = np.where((row_id & 1) == 1, 5, 0) + (warp_hi * 4.0).astype(np.int32)
        cx = (xs + ox) % 10
        cy = ys % 7
        st_h = hash01_grid((xs + ox) // 10, row_id, s.seed + 331 + z_off)

        if "graveyard" in rid:
            stone_ramp = ("dusk", "mauve", "stone")
            stone_f = np.clip(nb * 0.45 + st_h * 0.35 + 0.08, 0.0, 0.85)
        elif "forecourt" in rid:
            stone_ramp = ("dusk", "mauve", "stone")
            stone_f = np.clip(nb * 0.42 + st_h * 0.36 + warm * 0.14 + 0.12, 0.0, 0.92)
        else:
            stone_ramp = ("plum", "mauve", "stone")
            stone_f = np.clip(nb * 0.44 + st_h * 0.36 + warm * 0.12 + 0.12, 0.0, 0.92)

        cobble = ramp_blend(stone_ramp, stone_f, bg)
        # Irregular worn cobble joints (broken by moss/earth, never ruler-straight grids)
        joint = ((cx == 0) | (cy == 0)) & (bg < 0.58)
        cobble = np.where(joint, IX["dusk"] if "graveyard" not in rid else IX["night"], cobble)
        # Moss creeping between outer cobbles
        moss_joint = joint & (eff_dist < 9.5) & (warp_hi < 0.62)
        cobble = np.where(moss_joint, IX["pine"], cobble)

        # Grass encroachment along path rim + organic mossy tufts breaking up straight arms & square plazas
        is_grass = eff_dist < 4.4
        is_step_zone = (eff_dist >= 4.4) & (eff_dist < 8.4)
        step_stone = (cx >= 2) & (cx <= 7) & (cy >= 1) & (cy <= 5) & (st_h > 0.36)
        moss_patch = (dist_in > 7.5) & (warp_lo < 0.36) & (warp_hi < 0.55) & (bg < 0.74)

        out = np.where(is_grass, grass_buf, cobble)
        out = np.where(is_step_zone & (~step_stone) & (bg < 0.72), grass_buf, out)
        out = np.where(moss_patch, np.where(bg < 0.48, IX["teal"], IX["pine"]), out)

        # Subtle zone-specific focal details on paths
        if "manor" in rid:
            petal = (~is_grass) & (nf > 0.994) & (warp_lo > 0.45)
            out = np.where(petal, IX["rose"], out)
        elif "forecourt" in rid:
            # Asymmetric weathered bronze bell-court inlay rings offset slightly west of center
            rcx, rcy = W * 0.48, H * 0.52
            rad = np.hypot(xs - rcx, ys - rcy)
            ring = (~is_grass) & ((np.abs(rad - 34.0) < 0.9) | (np.abs(rad - 58.0) < 0.8)) & (warp_hi > 0.30)
            out = np.where(ring, IX["apricot"], out)

        buf[mask] = out[mask]

    def paint_post(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        # Drape organic creeping moss/ivy asymmetrically over deep twilight stone perimeter walls
        m_wall = ctx["m_wall"]
        if not np.any(m_wall):
            return
        H, W = ctx["H"], ctx["W"]
        bg = ctx["bg"]
        rid = str(ctx.get("meta", {}).get("id", "")).lower()
        z_off = sum(ord(ch) for ch in rid) % 73
        ivy_n = fbm_grid(H, W, 22.0, seed=self.spec.seed + 409 + z_off, octaves=2)
        dn_open = ~ctx["n_dn_wall"]
        ly, ts = ctx["ly"], ctx["ts"]
        if rid == "bell_yard" and np.any(ctx["m_water"]):
            # Chime Town basin: a dressed stone rim round the water (and the causeway islet), so it reads as built.
            d_w = chamfer_dist(~ctx["m_water"])
            near = (ctx["m_ground"] | ctx["m_path"]) & (d_w <= 4.6)
            xs_ = ctx["xs"]
            rim = np.where(d_w < 1.6, IX["stone"], np.where(d_w < 3.6, IX["mauve"], IX["dusk"])).astype(np.uint8)
            rim = np.where((d_w >= 1.6) & (d_w < 3.6) & ((xs_ + ctx["ys"]) % 9 == 0), IX["plum"], rim)
            buf[near] = rim[near]
        ivy_t = 2.0 if rid == "bell_yard" else 0.62
        cap_ivy = m_wall & (~(dn_open & (ly >= ts - 5))) & (ivy_n > ivy_t) & (bg < 0.62)
        buf[cap_ivy] = np.where(ivy_n > 0.80, IX["jade"], np.where(ivy_n > 0.70, IX["teal"], IX["pine"]))[cap_ivy]
        lip_ivy = m_wall & dn_open & (ly >= ts - 6) & (ly <= ts - 4) & (ivy_n > (2.0 if rid == "bell_yard" else 0.68))
        buf[lip_ivy] = IX["pine"]


class BelfryNavePainter(ThemePainter):
    """Lower Belfry Nave (belfry_r1..r9, r17, r18): luminous dressed cathedral slate flagstones,
    deep twilight vaulted walls with arched lancet niches & warm bronze wall-sconce light aprons,
    and calm royal plum/wine runners."""

    def paint_floor(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_ground"]
        if not np.any(mask):
            return
        s = self.spec
        H, W = ctx["H"], ctx["W"]
        xs, ys = ctx["xs"], ctx["ys"]
        bg, nb, warm = ctx["bg"], ctx["n_broad"], ctx["warm"]

        # Calm dressed cathedral slate flagstones (16x10 running bond, target walk luma ~83-88)
        sh, sw = 10, 16
        row_id = ys // sh
        ox = np.where((row_id & 1) == 1, sw // 2, 0)
        sx = (xs + ox) % sw
        sy = ys % sh
        slab_h = hash01_grid((xs + ox) // sw, row_id, s.seed + 59)

        # Gentle central nave lantern glow lifts focal arena space subtly
        dist_c = np.hypot((xs - W * 0.5) / max(1.0, W * 0.52), (ys - H * 0.5) / max(1.0, H * 0.54))
        nave_glow = np.clip(1.0 - dist_c, 0.0, 1.0) * 0.12
        slab_f = np.clip(nb * 0.42 + slab_h * 0.30 + warm * 0.08 + nave_glow + 0.16, 0.0, 0.94)
        out = ramp_blend(s.floor_ramp, slab_f, bg)

        # Soft Bayer-dithered mortar seams (zero harsh grid static)
        is_seam = ((sx == 0) | (sy == 0)) & (bg < 0.48)
        out = np.where(is_seam, IX["night"], out)
        # Gentle top-left catchlight on worn cathedral slabs
        is_bev = (sy == 1) & (sx > 1) & (sx < sw - 2) & (slab_h > 0.68) & (bg < 0.34)
        out = np.where(is_bev, IX["stone"], out)
        # Subtle brass bell-nave pin accents
        pin_hi = (sx == 8) & (sy == 5) & (slab_h > 0.96)
        pin_lo = (sx == 8) & (sy == 5) & (slab_h > 0.90) & (~pin_hi)
        out = np.where(pin_lo, IX["apricot"], out)
        out = np.where(pin_hi, IX["gold"], out)
        buf[mask] = out[mask]

    def paint_paths(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_path"]
        if not np.any(mask):
            return
        s = self.spec
        xs, ys, lx, ly, ts = ctx["xs"], ctx["ys"], ctx["lx"], ctx["ly"], ctx["ts"]
        bg, nb = ctx["bg"], ctx["n_broad"]

        is_edge = (
            ((~ctx["n_up_path"]) & (ly == 0))
            | ((~ctx["n_dn_path"]) & (ly == ts - 1))
            | ((~ctx["n_lt_path"]) & (lx == 0))
            | ((~ctx["n_rt_path"]) & (lx == ts - 1))
        )
        is_inner = (
            ((~ctx["n_up_path"]) & (ly == 1))
            | ((~ctx["n_dn_path"]) & (ly == ts - 2))
            | ((~ctx["n_lt_path"]) & (lx == 1))
            | ((~ctx["n_rt_path"]) & (lx == ts - 2))
        )
        main, hi, edge, trim = IX[s.path_main], IX[s.path_hi], IX[s.path_edge], IX[s.path_trim]
        dk = SHADE_IX[main]
        # Refined royal plum/wine cathedral runner with calm plush weave & apricot/gold trim
        out = np.full(buf.shape, main, dtype=np.uint8)
        out = np.where((nb > 0.56) & (bg < 0.38), hi, out)
        out = np.where((((xs + ys) % 8) == 0) & (bg < 0.28), dk, out)
        out = np.where(is_inner & (((xs + ys) % 4) != 0), IX["apricot"], out)
        out = np.where(is_inner & (((xs + ys) % 8) == 0), trim, out)
        out = np.where(is_edge, edge, out)
        buf[mask] = out[mask]

    def paint_post(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        m_wall = ctx["m_wall"]
        dn_open = ~ctx["n_dn_wall"]
        xs, ly, ts = ctx["xs"], ctx["ly"], ctx["ts"]
        bg = ctx["bg"]
        south_wall = m_wall & dn_open & (ctx["ty"] < ctx["h_t"] - 1)

        # Arched cathedral lancet niches spaced every 32px along south-facing walls
        ax = xs % 32
        in_arch = south_wall & (ly >= ts - 5) & (ly <= ts - 2) & (ax >= 13) & (ax <= 18) & ~((ly == ts - 5) & ((ax == 13) | (ax == 18)))
        buf[in_arch] = IX["void"]
        arch_mid = in_arch & (ly >= ts - 4) & (ax >= 14) & (ax <= 17)
        buf[arch_mid] = IX["deep"]
        glint = in_arch & (ly == ts - 4) & ((ax == 15) | (ax == 16))
        buf[glint] = IX["apricot"]

        # Warm glowing bronze wall-sconces mounted on piers between lancets (ax == 2..3)
        sconce = south_wall & (ax >= 2) & (ax <= 3) & (ly >= ts - 5) & (ly <= ts - 2)
        buf[sconce] = IX["apricot"]
        flame = south_wall & (ax >= 2) & (ax <= 3) & (ly == ts - 4)
        buf[flame] = IX["gold"]

        # Soft Bayer-dithered apricot/gold floor light aprons beneath south-facing wall sconces
        m_walk = ctx["m_walk"]
        if np.any(m_walk):
            dx = np.abs(((xs - 2 + 16) % 32) - 16).astype(np.float32)
            dy = ly.astype(np.float32)
            fall = np.clip(1.0 - np.hypot(dx / 9.0, dy / 7.5), 0.0, 1.0)
            zone = m_walk & ctx["n_up_wall"] & (ly < 8) & (fall > 0.0)
            buf[zone & ((fall * 0.42) > bg)] = IX["apricot"]
            buf[zone & (ly <= 3) & ((fall * 0.28) > bg)] = IX["gold"]


class GreatTollShaftPainter(ThemePainter):
    """Upper Belfry & Great Toll Shaft: deep dark riveted-iron bulkheads framing the iconic
    golden radial bell-deck, iron catwalks, gear-chasm abyss, and warm brass wall-sconce aprons."""

    def paint_walls(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        super().paint_walls(buf, ctx)
        m_wall = ctx["m_wall"]
        if not np.any(m_wall):
            return
        lx, ly, ts = ctx["lx"], ctx["ly"], ctx["ts"]
        tx, ty = ctx["tx"], ctx["ty"]
        dn_open = ~ctx["n_dn_wall"]
        up_open = ~ctx["n_up_wall"]
        # Mute repetitive bright-gold cap rivets into subtle dark-iron bolts (keep crisp gold cornice lip!)
        riv_top = m_wall & (~(dn_open & (ly >= ts - 6))) & ((lx == 2) | (lx == 13)) & ((ly == 2) | (ly == 6))
        buf[riv_top] = IX["dusk"]
        # Rare subtle warm bronze stud on select bulkhead plates
        accent_stud = riv_top & (lx == 2) & (ly == 2) & (((tx + ty) % 3) == 0)
        buf[accent_stud] = IX["apricot"]
        # Mute top-edge cornice lip on interior wall caps to subtle mauve/apricot so south gold cornice leads the eye
        north_lip = m_wall & up_open & (ly == 0)
        buf[north_lip] = IX["dusk"]

    def paint_post(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        m_wall = ctx["m_wall"]
        dn_open = ~ctx["n_dn_wall"]
        xs, ly, ts = ctx["xs"], ctx["ly"], ctx["ts"]
        bg = ctx["bg"]
        south_wall = m_wall & dn_open & (ctx["ty"] < ctx["h_t"] - 1)

        # Warm brass bulkhead sconces every 36px along south-facing iron walls
        sx_w = xs % 36
        bracket = south_wall & (sx_w >= 17) & (sx_w <= 19) & (ly >= ts - 5) & (ly <= ts - 2)
        buf[bracket] = IX["apricot"]
        core_l = south_wall & (sx_w == 18) & ((ly == ts - 4) | (ly == ts - 3))
        buf[core_l] = IX["gold"]

        # Soft Bayer-dithered warm brass sconce floor aprons on walkable deck tiles directly south
        m_walk = ctx["m_walk"]
        if np.any(m_walk):
            dx = np.abs(((xs - 18 + 18) % 36) - 18).astype(np.float32)
            dy = ly.astype(np.float32)
            fall = np.clip(1.0 - np.hypot(dx / 8.5, dy / 7.0), 0.0, 1.0)
            zone = m_walk & ctx["n_up_wall"] & (ly < 7) & (fall > 0.0)
            buf[zone & ((fall * 0.40) > bg)] = IX["apricot"]
            buf[zone & (ly <= 3) & ((fall * 0.26) > bg)] = IX["gold"]


class BellCavernPainter(ThemePainter):
    """Bell Isle acoustic limestone grottos (cave_echo_well, cave_lens_grotto): calm twilight
    acoustic slate (~82-88 luma), deep sculpted cavern rock walls (~38-44), worn mossy flagstone
    paths (zero yellow confetti!), crisp blue subterranean water with ice foam, and warm sconces."""

    def paint_floor(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_ground"]
        if not np.any(mask):
            return
        s = self.spec
        H, W = ctx["H"], ctx["W"]
        xs, ys = ctx["xs"], ctx["ys"]
        lx, ly, ts = ctx["lx"], ctx["ly"], ctx["ts"]
        bg, nb, nf, warm = ctx["bg"], ctx["n_broad"], ctx["n_fine"], ctx["warm"]

        # Calm acoustic twilight slate strata (~82-88 luma, clearly above ~40 rock walls)
        warp_n = fbm_grid(H, W, 32.0, seed=s.seed + 163, octaves=3)
        strata = np.clip(nb * 0.44 + warp_n * 0.32 + warm * 0.08 + 0.14, 0.0, 0.90)
        out = ramp_blend(s.floor_ramp, strata, bg)

        # Quiet natural limestone hairline crevices
        crack = (np.abs(warp_n - 0.46) < 0.011) & (nb < 0.54) & (bg < 0.65)
        out = np.where(crack, IX["night"], out)
        # Subtle catchlight along upper rock shelf edge
        shelf_hi = (np.abs(warp_n - 0.474) < 0.008) & (nb > 0.52) & (bg < 0.34)
        out = np.where(shelf_hi, IX["stone"], out)
        # Clean 3px damp stone darkening right along subterranean water edges
        damp_rim = (
            (ctx["n_dn_water"] & (ly >= ts - 3))
            | (ctx["n_up_water"] & (ly < 3))
            | (ctx["n_lt_water"] & (lx < 3))
            | (ctx["n_rt_water"] & (lx >= ts - 3))
        )
        out = np.where(damp_rim & (bg < 0.58) & (~crack), IX["dusk"], out)
        # Sparse cool moss flecks in damp pockets + rare bronze mineral glints
        out = np.where((nf < 0.008) & (warp_n < 0.36), IX["teal"], out)
        out = np.where((nf > 0.996) & (nb > 0.56), IX["apricot"], out)
        buf[mask] = out[mask]

    def paint_paths(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_path"]
        if not np.any(mask):
            return
        s = self.spec
        xs, ys = ctx["xs"], ctx["ys"]
        lx, ly, ts = ctx["lx"], ctx["ly"], ctx["ts"]
        bg, nb = ctx["bg"], ctx["n_broad"]

        # Worn mossy stepping flagstones (ZERO yellow sand_trail confetti!)
        sh, sw = 8, 12
        row_id = ys // sh
        ox = np.where((row_id & 1) == 1, sw // 2, 0)
        sx = (xs + ox) % sw
        sy = ys % sh
        st_h = hash01_grid((xs + ox) // sw, row_id, s.seed + 241)

        field = np.clip(nb * 0.42 + st_h * 0.32 + 0.24, 0.0, 0.92)
        out = ramp_blend(("dusk", "plum", "mauve"), field, bg)
        joint = ((sx == 0) | (sy == 0)) & (bg < 0.56)
        out = np.where(joint, IX["night"], out)
        # Soft moss creeping into damp flagstone seams
        moss_j = joint & (nb < 0.48) & (bg < 0.44)
        out = np.where(moss_j, IX["pine"], out)
        # Gentle worn stone catchlight on dry stepping stones
        out = np.where((sy == 1) & (sx > 1) & (sx < sw - 2) & (st_h > 0.68) & (bg < 0.32), IX["stone"], out)

        is_edge = (
            ((~ctx["n_up_path"]) & (ly == 0))
            | ((~ctx["n_dn_path"]) & (ly == ts - 1))
            | ((~ctx["n_lt_path"]) & (lx == 0))
            | ((~ctx["n_rt_path"]) & (lx == ts - 1))
        )
        out = np.where(is_edge & (bg < 0.68), IX["pine"], out)
        buf[mask] = out[mask]

    def paint_water(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_water"]
        if not np.any(mask):
            return
        s = self.spec
        H, W = ctx["H"], ctx["W"]
        xs, ys = ctx["xs"], ctx["ys"]
        ly = ctx["ly"]
        bg = ctx["bg"]

        # Luminous blue subterranean spring water with smooth ripples & crisp ice shoreline foam
        rip = fbm_grid(H, W, 18.0, seed=s.seed + 331, octaves=2, sx=0.65, sy=1.6)
        w_dist = chamfer_dist(mask)
        shallow = np.clip(1.0 - w_dist / 12.0, 0.0, 1.0) * 0.22
        field = np.clip(rip * 0.68 + shallow + 0.08, 0.0, 0.999)
        out = ramp_blend((s.water_deep, s.water_mid, s.water_hi), field, bg)

        # Crisp specular acoustic ripple dashes
        dash = (rip > 0.72) & (ys % 4 == 1) & (bg < 0.48) & (w_dist > 2.0)
        out = np.where(dash, IX[s.water_foam], out)

        # Crisp ice shoreline foam halo
        foam = (w_dist <= 2.4) & ((w_dist <= 1.1) | ((1.0 - w_dist / 2.8) > bg * 1.1))
        out = np.where(foam, IX[s.water_foam], out)

        # Recessed dark north stone overhang lip
        bank_n = ctx["n_up_land"] & (ly < 2)
        out = np.where(bank_n & (ly == 0), IX["void"], out)
        out = np.where(bank_n & (ly == 1) & (bg < 0.72), IX[s.water_foam], out)
        buf[mask] = out[mask]

    def paint_post(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        m_wall = ctx["m_wall"]
        dn_open = ~ctx["n_dn_wall"]
        xs, ly, ts = ctx["xs"], ctx["ly"], ctx["ts"]
        bg = ctx["bg"]
        south_wall = m_wall & dn_open & (ctx["ty"] < ctx["h_t"] - 1)

        # Warm cavern iron-mounted lanterns every 40px along south rock cliffs
        sx_w = xs % 40
        sconce = south_wall & (sx_w >= 19) & (sx_w <= 21) & (ly >= ts - 5) & (ly <= ts - 2)
        buf[sconce] = IX["apricot"]
        flame = south_wall & (sx_w == 20) & ((ly == ts - 4) | (ly == ts - 3))
        buf[flame] = IX["gold"]

        # Warm Bayer-dithered floor light aprons beneath cavern lanterns
        m_walk = ctx["m_walk"]
        if np.any(m_walk):
            dx = np.abs(((xs - 20 + 20) % 40) - 20).astype(np.float32)
            dy = ly.astype(np.float32)
            fall = np.clip(1.0 - np.hypot(dx / 9.0, dy / 7.5), 0.0, 1.0)
            zone = m_walk & ctx["n_up_wall"] & (ly < 8) & (fall > 0.0)
            buf[zone & ((fall * 0.42) > bg)] = IX["apricot"]
            buf[zone & (ly <= 3) & ((fall * 0.28) > bg)] = IX["gold"]


class WickCellarPainter(ThemePainter):
    """Wick House warmed stone-and-timber cellar (harmonizes with hub, breaks '+' crosshair in paint)."""

    def paint_floor(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_ground"]
        if not np.any(mask):
            return
        s = self.spec
        H, W = ctx["H"], ctx["W"]
        xs, ys = ctx["xs"], ctx["ys"]
        bg, nb, nf, warm = ctx["bg"], ctx["n_broad"], ctx["n_fine"], ctx["warm"]

        sh, sw = 10, 16
        row_id = ys // sh
        ox = np.where((row_id & 1) == 1, sw // 2, 0)
        sx = (xs + ox) % sw
        sy = ys % sh
        slab_h = hash01_grid((xs + ox) // sw, row_id, s.seed + 61)
        # Warm cellar hearth-lit radial gradient (offset slightly NW for asymmetric warmth)
        dist_c = np.hypot((xs - W * 0.44) / max(1.0, W * 0.55), (ys - H * 0.46) / max(1.0, H * 0.55))
        glow = np.clip(1.0 - dist_c, 0.0, 1.0) * 0.24
        field = np.clip(nb * 0.44 + slab_h * 0.30 + warm * 0.08 + glow + 0.14, 0.0, 0.94)
        out = ramp_blend(s.floor_ramp, field, bg)
        is_seam = ((sx == 0) | (sy == 0)) & (bg < 0.50)
        out = np.where(is_seam, IX["night"], out)
        out = np.where((sy == 1) & (sx > 1) & (sx < sw - 2) & (slab_h > 0.70) & (bg < 0.32), IX["stone"], out)
        # Subtle warm timber dust/barrel stain flecks
        out = np.where((nf < 0.012) & (nb > 0.55), IX["wine"], out)
        buf[mask] = out[mask]

    def paint_paths(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_path"]
        if not np.any(mask):
            return
        # Blend cellar path softly into warm hearthstone so the map's '+' path feels organic, not a rigid crosshair
        H, W = ctx["H"], ctx["W"]
        xs, ys = ctx["xs"], ctx["ys"]
        bg, nb = ctx["bg"], ctx["n_broad"]

        base_buf = buf.copy()
        saved_m = ctx["m_ground"]
        ctx["m_ground"] = mask
        self.paint_floor(base_buf, ctx)
        ctx["m_ground"] = saved_m

        dist_in = chamfer_dist(mask)
        warp = fbm_grid(H, W, 28.0, seed=self.spec.seed + 271, octaves=2)
        eff = dist_in + (warp - 0.5) * 8.0

        # Warm hearth-plank / wine-stone stepping blocks
        row_id = ys // 8
        ox = np.where((row_id & 1) == 1, 8, 0)
        sx = (xs + ox) % 16
        sy = ys % 8
        sh = hash01_grid((xs + ox) // 16, row_id, self.spec.seed + 277)
        p_out = ramp_blend(("plum", "wine", "mauve"), np.clip(nb * 0.48 + sh * 0.32 + 0.12, 0.0, 0.90), bg)
        p_out = np.where(((sx == 0) | (sy == 0)) & (bg < 0.45), IX["dusk"], p_out)

        out = np.where(eff < 3.6, base_buf, np.where((eff < 6.4) & (bg < 0.48), base_buf, p_out))
        buf[mask] = out[mask]


class LighthousePainter(ThemePainter):
    """Island 2 Lighthouse Tower (r1-r18): ONE unified identity — wet coastal slate + brass + warm lamp light."""

    def paint_floor(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_ground"]
        if not np.any(mask):
            return
        s = self.spec
        H, W = ctx["H"], ctx["W"]
        xs, ys = ctx["xs"], ctx["ys"]
        lx, ly, ts = ctx["lx"], ctx["ly"], ctx["ts"]
        bg, nb, warm = ctx["bg"], ctx["n_broad"], ctx["warm"]

        # Dressed wet coastal slate slabs (16x10 running bond), mean walkable luma ~74-82
        sh, sw = 10, 16
        row_id = ys // sh
        ox = np.where((row_id & 1) == 1, sw // 2, 0)
        sx = (xs + ox) % sw
        sy = ys % sh
        slab_h = hash01_grid((xs + ox) // sw, row_id, s.seed + 59)

        # Subtle warm central lamp wash radiates gently from room focus
        dist_c = np.hypot((xs - W * 0.5) / max(1.0, W * 0.48), (ys - H * 0.5) / max(1.0, H * 0.52))
        lamp_wash = np.clip(1.0 - dist_c, 0.0, 1.0) * 0.18
        field = np.clip(nb * 0.42 + slab_h * 0.28 + warm * 0.08 + lamp_wash + 0.08, 0.0, 0.90)
        out = ramp_blend(s.floor_ramp, field, bg)

        # Quiet dithered wet-slate mortar seams
        is_seam = ((sx == 0) | (sy == 0)) & (bg < 0.48)
        out = np.where(is_seam, IX["night"], out)
        # Clean 3px damp stone darkening right along water edges (zero green speckle confetti!)
        damp_rim = (
            (ctx["n_dn_water"] & (ly >= ts - 3))
            | (ctx["n_up_water"] & (ly < 3))
            | (ctx["n_lt_water"] & (lx < 3))
            | (ctx["n_rt_water"] & (lx >= ts - 3))
        )
        out = np.where(damp_rim & (bg < 0.62) & (~is_seam), IX["dusk"], out)
        # Crisp bevel catchlight on select dry flagstones
        out = np.where((sy == 1) & (sx > 1) & (sx < sw - 2) & (slab_h > 0.72) & (bg < 0.30), IX["stone"], out)

        # Subtle inlaid lighthouse brass compass/lens floor ring & sparse brass rivets
        cx, cy = W * 0.5, H * 0.5
        rad = np.hypot(xs - cx, ys - cy)
        brass_ring = (np.abs(rad - 44.0) < 0.75) & (((xs + ys) % 3) != 0) & (nb > 0.35)
        out = np.where(brass_ring, IX["apricot"], out)
        stud = (sx == 8) & (sy == 5) & (slab_h > 0.92)
        out = np.where(stud, IX["gold"], out)
        buf[mask] = out[mask]

    def paint_paths(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_path"]
        if not np.any(mask):
            return
        s = self.spec
        xs, ys, lx, ly, ts = ctx["xs"], ctx["ys"], ctx["lx"], ctx["ly"], ctx["ts"]
        bg, nb = ctx["bg"], ctx["n_broad"]

        is_edge = (
            ((~ctx["n_up_path"]) & (ly == 0))
            | ((~ctx["n_dn_path"]) & (ly == ts - 1))
            | ((~ctx["n_lt_path"]) & (lx == 0))
            | ((~ctx["n_rt_path"]) & (lx == ts - 1))
        )
        # Warm brass-riveted lighthouse gangway planks (distinct warm contrast against cool wet slate)
        main, hi, edge, trim = IX[s.path_main], IX[s.path_hi], IX[s.path_edge], IX[s.path_trim]
        dk = SHADE_IX[main]
        out = np.full(buf.shape, main, dtype=np.uint8)
        out = np.where((nb > 0.54) & (bg < 0.42), hi, out)
        out = np.where((ly % 6 == 0) & (bg < 0.52), dk, out)
        # Brass edge rivets along gangway curbing
        rivet = (
            (((~ctx["n_up_path"]) & (ly == 1)) | ((~ctx["n_dn_path"]) & (ly == ts - 2)))
            & (xs % 8 == 4)
        ) | (
            (((~ctx["n_lt_path"]) & (lx == 1)) | ((~ctx["n_rt_path"]) & (lx == ts - 2)))
            & (ys % 8 == 4)
        )
        out = np.where(rivet, trim, out)
        out = np.where(is_edge & (bg < 0.78), edge, out)
        buf[mask] = out[mask]

    def paint_post(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        # Brass lighthouse wall-sconces along south-facing masonry walls + subtle warm light apron on floor below
        m_wall = ctx["m_wall"]
        dn_open = ~ctx["n_dn_wall"]
        xs, ys, ly, ts = ctx["xs"], ctx["ys"], ctx["ly"], ctx["ts"]
        bg = ctx["bg"]

        sx_w = xs % 48
        # Wall sconce bracket & warm lantern glass
        sconce = m_wall & dn_open & (sx_w >= 22) & (sx_w <= 25) & (ly >= ts - 5) & (ly <= ts - 2)
        buf[sconce] = IX["apricot"]
        core_l = m_wall & dn_open & ((sx_w == 23) | (sx_w == 24)) & ((ly == ts - 4) | (ly == ts - 3))
        buf[core_l] = IX["gold"]
        # Iron vertical tower rib straps on walls every 48px
        strap = m_wall & (sx_w == 0) & (bg < 0.65)
        buf[strap] = IX["void"]

        # Warm lamp-light splash onto walkable slate tiles directly south of wall sconces
        walk_s = ctx["m_walk"] & ctx["n_up_wall"] & (ly < 8)
        dx_s = np.abs(sx_w - 23.5)
        fall = np.clip(1.0 - np.hypot(dx_s / 11.0, ly / 8.0), 0.0, 1.0)
        splash = walk_s & (fall * 0.65 > bg)
        buf[splash] = LIGHT_IX[buf[splash]]


class LocksPainter(ThemePainter):
    """Smugglers' Locks: dressed coastal twilight-slate quays (~82-88 luma), deep harbor masonry walls (~38-42),
    warm timber boardwalks, pine tide-marks & warm brass harbor-lantern wall sconces."""

    def paint_floor(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_ground"]
        if not np.any(mask):
            return
        s = self.spec
        xs, ys = ctx["xs"], ctx["ys"]
        lx, ly, ts = ctx["lx"], ctx["ly"], ctx["ts"]
        bg, nb, warm = ctx["bg"], ctx["n_broad"], ctx["warm"]

        # Dressed harbor granite flagstones (16x10 running bond, luma ~82-88, pops off both ~40 walls & blue canals!)
        sh, sw = 10, 16
        row_id = ys // sh
        ox = np.where((row_id & 1) == 1, sw // 2, 0)
        sx = (xs + ox) % sw
        sy = ys % sh
        slab_h = hash01_grid((xs + ox) // sw, row_id, s.seed + 59)

        field = np.clip(nb * 0.42 + slab_h * 0.30 + warm * 0.08 + 0.14, 0.0, 0.92)
        out = ramp_blend(s.floor_ramp, field, bg)

        # Soft Bayer-dithered harbor mortar seams
        is_seam = ((sx == 0) | (sy == 0)) & (bg < 0.50)
        out = np.where(is_seam, IX["night"], out)
        # Clean 3px damp stone darkening right along canal water edges
        damp_rim = (
            (ctx["n_dn_water"] & (ly >= ts - 3))
            | (ctx["n_up_water"] & (ly < 3))
            | (ctx["n_lt_water"] & (lx < 3))
            | (ctx["n_rt_water"] & (lx >= ts - 3))
        )
        out = np.where(damp_rim & (bg < 0.60) & (~is_seam), IX["deep"], out)
        # Subtle sea-salt catchlight on dry flagstones + sparse brass harbor cleats
        out = np.where((sy == 1) & (sx > 1) & (sx < sw - 2) & (slab_h > 0.72) & (~damp_rim) & (bg < 0.30), IX["stone"], out)
        out = np.where((sx == 8) & (sy == 5) & (slab_h > 0.92) & (~damp_rim), IX["apricot"], out)
        buf[mask] = out[mask]

    def paint_paths(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_path"]
        if not np.any(mask):
            return
        s = self.spec
        xs, ys, lx, ly, ts = ctx["xs"], ctx["ys"], ctx["lx"], ctx["ly"], ctx["ts"]
        bg, nb = ctx["bg"], ctx["n_broad"]

        is_edge = (
            ((~ctx["n_up_path"]) & (ly == 0))
            | ((~ctx["n_dn_path"]) & (ly == ts - 1))
            | ((~ctx["n_lt_path"]) & (lx == 0))
            | ((~ctx["n_rt_path"]) & (lx == ts - 1))
        )
        main, hi, edge, trim = IX[s.path_main], IX[s.path_hi], IX[s.path_edge], IX[s.path_trim]
        dk = SHADE_IX[main]
        # Warm timber lock boardwalk with 6px plank seams and brass edge studs
        out = np.full(buf.shape, main, dtype=np.uint8)
        out = np.where((nb > 0.56) & (bg < 0.40), hi, out)
        out = np.where((ly % 6 == 0) & (bg < 0.50), dk, out)
        rivet = (
            (((~ctx["n_up_path"]) & (ly == 1)) | ((~ctx["n_dn_path"]) & (ly == ts - 2)))
            & (xs % 8 == 4)
        ) | (
            (((~ctx["n_lt_path"]) & (lx == 1)) | ((~ctx["n_rt_path"]) & (lx == ts - 2)))
            & (ys % 8 == 4)
        )
        out = np.where(rivet, trim, out)
        out = np.where(is_edge & (bg < 0.78), edge, out)
        buf[mask] = out[mask]

    def paint_post(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        m_wall = ctx["m_wall"]
        dn_open = ~ctx["n_dn_wall"]
        xs, ly, ts = ctx["xs"], ctx["ly"], ctx["ts"]
        bg = ctx["bg"]
        south_wall = m_wall & dn_open & (ctx["ty"] < ctx["h_t"] - 1)

        # Subtle water-level pine tide-marks along south quay bases
        damp = south_wall & (ly == ts - 2) & (bg < 0.46)
        buf[damp] = IX["pine"]

        # Warm brass harbor-lantern sconces every 40px along south-facing quay walls above walkable ground
        dn_walk = np.roll(ctx["m_walk"], -ts, axis=0)
        dn_walk[-ts:, :] = False
        sconce_wall = south_wall & dn_walk
        sx_w = xs % 40
        sconce = sconce_wall & (sx_w >= 19) & (sx_w <= 21) & (ly >= ts - 5) & (ly <= ts - 2)
        buf[sconce] = IX["apricot"]
        flame = sconce_wall & (sx_w == 20) & ((ly == ts - 4) | (ly == ts - 3))
        buf[flame] = IX["gold"]

        # Soft Bayer-dithered warm light aprons onto walkable quay tiles directly south
        m_walk = ctx["m_walk"]
        if np.any(m_walk):
            dx = np.abs(((xs - 20 + 20) % 40) - 20).astype(np.float32)
            dy = ly.astype(np.float32)
            fall = np.clip(1.0 - np.hypot(dx / 9.0, dy / 7.5), 0.0, 1.0)
            zone = m_walk & ctx["n_up_wall"] & (ly < 8) & (fall > 0.0)
            buf[zone & ((fall * 0.40) > bg)] = IX["apricot"]
            buf[zone & (ly <= 3) & ((fall * 0.26) > bg)] = IX["gold"]


class LeviathanBellyPainter(ThemePainter):
    """Inside the Leviathan: calm plum-wine organic chamber (~78-86 luma), deep shadowy ribcage walls (~38-46),
    smooth bone-vertebrae causeways (zero white confetti glare!), and warm amber-lantern wall sconces."""

    def paint_floor(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_ground"]
        if not np.any(mask):
            return
        s = self.spec
        H, W = ctx["H"], ctx["W"]
        xs, ys = ctx["xs"], ctx["ys"]
        lx, ly, ts = ctx["lx"], ctx["ly"], ctx["ts"]
        bg, nb, nf, warm = ctx["bg"], ctx["n_broad"], ctx["n_fine"], ctx["warm"]

        # Calm organic membrane swells (dusk -> plum -> wine, luma ~76-84, zero harsh candy stripes!)
        swell = fbm_grid(H, W, 28.0, seed=s.seed + 131, octaves=3)
        dist_c = np.hypot((xs - W * 0.5) / max(1.0, W * 0.52), (ys - H * 0.5) / max(1.0, H * 0.54))
        center_lift = np.clip(1.0 - dist_c, 0.0, 1.0) * 0.14
        field = np.clip(nb * 0.42 + swell * 0.36 + warm * 0.08 + center_lift + 0.10, 0.0, 0.92)
        out = ramp_blend(s.floor_ramp, field, bg)

        # Gentle organic sinew contour veins (soft rose highlight + subtle night groove)
        vein = (np.abs(swell - 0.50) < 0.016) & (bg < 0.52)
        out = np.where(vein, IX["night"], out)
        ridge = (np.abs(swell - 0.525) < 0.012) & (nb > 0.48) & (bg < 0.36)
        out = np.where(ridge, IX["rose"], out)

        # Clean 3px damp membrane shadow rim around bubbling digestive acid pools
        damp_rim = (
            (ctx["n_dn_water"] & (ly >= ts - 3))
            | (ctx["n_up_water"] & (ly < 3))
            | (ctx["n_lt_water"] & (lx < 3))
            | (ctx["n_rt_water"] & (lx >= ts - 3))
        )
        out = np.where(damp_rim & (bg < 0.58), IX["night"], out)
        # Rare bioluminescent spore flecks
        out = np.where((nf > 0.9965) & (nb > 0.54) & (~damp_rim), IX["jade"], out)
        buf[mask] = out[mask]

    def paint_paths(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_path"]
        if not np.any(mask):
            return
        s = self.spec
        xs, ys, lx, ly, ts = ctx["xs"], ctx["ys"], ctx["lx"], ctx["ly"], ctx["ts"]
        bg, nb = ctx["bg"], ctx["n_broad"]

        # Smooth weathered bone-vertebrae / driftwood spine slabs (luma ~88-96, ZERO cream confetti!)
        sh, sw = 10, 16
        row_id = ys // sh
        ox = np.where((row_id & 1) == 1, sw // 2, 0)
        sx = (xs + ox) % sw
        sy = ys % sh
        bone_h = hash01_grid((xs + ox) // sw, row_id, s.seed + 223)

        field = np.clip(nb * 0.40 + bone_h * 0.30 + 0.16, 0.0, 0.84)
        out = ramp_blend(("plum", "mauve", "stone"), field, bg)
        joint = ((sx == 0) | (sy == 0)) & (bg < 0.50)
        out = np.where(joint, IX["dusk"], out)
        out = np.where((sy == 1) & (sx > 2) & (sx < sw - 3) & (bone_h > 0.72) & (bg < 0.28), IX["stone"], out)

        is_edge = (
            ((~ctx["n_up_path"]) & (ly == 0))
            | ((~ctx["n_dn_path"]) & (ly == ts - 1))
            | ((~ctx["n_lt_path"]) & (lx == 0))
            | ((~ctx["n_rt_path"]) & (lx == ts - 1))
        )
        out = np.where(is_edge & (bg < 0.78), IX["wine"], out)
        buf[mask] = out[mask]

    def paint_post(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        m_wall = ctx["m_wall"]
        dn_open = ~ctx["n_dn_wall"]
        xs, ly, ts = ctx["xs"], ctx["ly"], ctx["ts"]
        bg = ctx["bg"]
        south_wall = m_wall & dn_open & (ctx["ty"] < ctx["h_t"] - 1)

        # Warm swallowed ship-lanterns nestled between rib arches every 36px on south walls above walkable ground
        dn_walk = np.roll(ctx["m_walk"], -ts, axis=0)
        dn_walk[-ts:, :] = False
        sconce_wall = south_wall & dn_walk
        sx_w = xs % 36
        sconce = sconce_wall & (sx_w >= 17) & (sx_w <= 19) & (ly >= ts - 5) & (ly <= ts - 2)
        buf[sconce] = IX["apricot"]
        flame = sconce_wall & (sx_w == 18) & ((ly == ts - 4) | (ly == ts - 3))
        buf[flame] = IX["gold"]

        # Soft Bayer-dithered amber floor aprons directly south of rib-wall lanterns
        m_walk = ctx["m_walk"]
        if np.any(m_walk):
            dx = np.abs(((xs - 18 + 18) % 36) - 18).astype(np.float32)
            dy = ly.astype(np.float32)
            fall = np.clip(1.0 - np.hypot(dx / 8.5, dy / 7.5), 0.0, 1.0)
            zone = m_walk & ctx["n_up_wall"] & (ly < 8) & (fall > 0.0)
            buf[zone & ((fall * 0.38) > bg)] = IX["apricot"]
            buf[zone & (ly <= 3) & ((fall * 0.24) > bg)] = IX["gold"]


class SeabedPainter(ThemePainter):
    """Ebb Seabed & Coastal Reef Caves: calm teal-jade tidal sandbars (~80-88 luma), deep reef-rock walls (~36-42),
    weathered slate stepping paths (zero white sand_trail confetti!), and warm coastal reef lanterns."""

    def paint_floor(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_ground"]
        if not np.any(mask):
            return
        s = self.spec
        H, W = ctx["H"], ctx["W"]
        xs, ys = ctx["xs"], ctx["ys"]
        lx, ly, ts = ctx["lx"], ctx["ly"], ctx["ts"]
        bg, nb, nf, warm = ctx["bg"], ctx["n_broad"], ctx["n_fine"], ctx["warm"]

        # Calm ebb-tide sandbar ripples (pine -> teal -> jade, luma ~80-88, zero glaring stone crests)
        rip = fbm_grid(H, W, 24.0, seed=s.seed + 149, octaves=2, sx=0.7, sy=1.5)
        field = np.clip(nb * 0.44 + rip * 0.36 + warm * 0.10 + 0.08, 0.0, 0.94)
        out = ramp_blend(s.floor_ramp, field, bg)

        # Gentle sinusoidal ebb-tide ripple crests
        crest = (rip > 0.72) & (((ys + (nb * 4.0).astype(np.int32)) % 6) == 1) & (bg < 0.34)
        out = np.where(crest, IX["jade"], out)
        # Clean 3px wet tidal shadow rim along water banks
        damp_rim = (
            (ctx["n_dn_water"] & (ly >= ts - 3))
            | (ctx["n_up_water"] & (ly < 3))
            | (ctx["n_lt_water"] & (lx < 3))
            | (ctx["n_rt_water"] & (lx >= ts - 3))
        )
        out = np.where(damp_rim & (bg < 0.56), IX["deep"], out)
        # Sparse coral & shell flecks
        out = np.where((nf > 0.9965) & (nb > 0.56) & (~damp_rim), IX["coral"], out)
        out = np.where((nf < 0.004) & (nb > 0.48) & (~damp_rim), IX["apricot"], out)
        buf[mask] = out[mask]

    def paint_paths(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_path"]
        if not np.any(mask):
            return
        s = self.spec
        xs, ys, lx, ly, ts = ctx["xs"], ctx["ys"], ctx["lx"], ctx["ly"], ctx["ts"]
        bg, nb = ctx["bg"], ctx["n_broad"]

        # Weathered coastal slate stepping slabs (dusk -> plum -> mauve, ZERO sand_trail white confetti!)
        sh, sw = 8, 12
        row_id = ys // sh
        ox = np.where((row_id & 1) == 1, sw // 2, 0)
        sx = (xs + ox) % sw
        sy = ys % sh
        st_h = hash01_grid((xs + ox) // sw, row_id, s.seed + 257)

        field = np.clip(nb * 0.40 + st_h * 0.32 + 0.20, 0.0, 0.90)
        out = ramp_blend(("dusk", "plum", "mauve"), field, bg)
        joint = ((sx == 0) | (sy == 0)) & (bg < 0.54)
        out = np.where(joint, IX["night"], out)
        out = np.where(joint & (nb < 0.44) & (bg < 0.42), IX["pine"], out)
        out = np.where((sy == 1) & (sx > 1) & (sx < sw - 2) & (st_h > 0.72) & (bg < 0.28), IX["stone"], out)

        is_edge = (
            ((~ctx["n_up_path"]) & (ly == 0))
            | ((~ctx["n_dn_path"]) & (ly == ts - 1))
            | ((~ctx["n_lt_path"]) & (lx == 0))
            | ((~ctx["n_rt_path"]) & (lx == ts - 1))
        )
        out = np.where(is_edge & (bg < 0.70), IX["pine"], out)
        buf[mask] = out[mask]

    def paint_post(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        m_wall = ctx["m_wall"]
        dn_open = ~ctx["n_dn_wall"]
        xs, ly, ts = ctx["xs"], ctx["ly"], ctx["ts"]
        bg = ctx["bg"]
        south_wall = m_wall & dn_open & (ctx["ty"] < ctx["h_t"] - 1)

        # Warm coastal cave lanterns every 40px on south-facing reef cliffs above walkable ground (never ocean sea-stacks)
        dn_walk = np.roll(ctx["m_walk"], -ts, axis=0)
        dn_walk[-ts:, :] = False
        sconce_wall = south_wall & dn_walk
        sx_w = xs % 40
        sconce = sconce_wall & (sx_w >= 19) & (sx_w <= 21) & (ly >= ts - 5) & (ly <= ts - 2)
        buf[sconce] = IX["apricot"]
        flame = sconce_wall & (sx_w == 20) & ((ly == ts - 4) | (ly == ts - 3))
        buf[flame] = IX["gold"]

        m_walk = ctx["m_walk"]
        if np.any(m_walk):
            dx = np.abs(((xs - 20 + 20) % 40) - 20).astype(np.float32)
            dy = ly.astype(np.float32)
            fall = np.clip(1.0 - np.hypot(dx / 8.5, dy / 7.5), 0.0, 1.0)
            zone = m_walk & ctx["n_up_wall"] & (ly < 8) & (fall > 0.0)
            buf[zone & ((fall * 0.38) > bg)] = IX["apricot"]
            buf[zone & (ly <= 3) & ((fall * 0.24) > bg)] = IX["gold"]


class GalleonPainter(ThemePainter):
    """The Drowned Galleon: luminous lifted oak planks (luma ~76-86) clearly separated from darker ship hull walls."""

    def paint_floor(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_ground"]
        if not np.any(mask):
            return
        s = self.spec
        xs, ys = ctx["xs"], ctx["ys"]
        bg = ctx["bg"]
        nb = ctx["n_broad"]
        nf = ctx["n_fine"]
        warm = ctx["warm"]
        meta = ctx.get("meta", {})
        rid = str(meta.get("id", "")).lower()

        is_cabin = rid in ("galleon_r10",) or ("cabin" in rid) or ("boathouse" in rid)
        is_hold = rid in (
            "galleon_r1",
            "galleon_r2",
            "galleon_r3",
            "galleon_r4",
            "galleon_r5",
            "galleon_r6",
        )

        if is_hold:
            # Lower Hold: lifted warm damp oak planking (dusk -> plum -> mauve, luma ~76-82, clearly brighter than ~42 walls!)
            ph = 8
            pr = ys // ph
            py = ys % ph
            butt_off = (pr * 17) % 36
            px_b = (xs + butt_off) % 36
            plank_h = hash01_grid((xs + butt_off) // 36, pr, s.seed + 83)
            field = np.clip(nb * 0.44 + plank_h * 0.24 + warm * 0.10 + 0.18, 0.0, 0.88)
            out = ramp_blend(("dusk", "plum", "mauve"), field, bg)
            is_hseam = (py == 0) & (bg < 0.46)
            is_vseam = (px_b == 0) & (py > 0) & (bg < 0.40)
            out = np.where(is_hseam | is_vseam, IX["night"], out)
            # Clean damp wood darkening along bilge water edges (no speckle confetti)
            lx, ly, ts = ctx["lx"], ctx["ly"], ctx["ts"]
            damp_rim = (
                (ctx["n_dn_water"] & (ly >= ts - 3))
                | (ctx["n_up_water"] & (ly < 3))
                | (ctx["n_lt_water"] & (lx < 3))
                | (ctx["n_rt_water"] & (lx >= ts - 3))
            )
            out = np.where(damp_rim & (bg < 0.55) & (py > 0), IX["dusk"], out)
            out = np.where((py == 1) & (plank_h > 0.84) & (bg < 0.24), IX["stone"], out)
            out = np.where((px_b == 18) & (py == 4) & (plank_h > 0.90), IX["apricot"], out)
        elif is_cabin:
            # Captain's Cabin / Boathouse: warm varnished mahogany decking (dusk -> plum -> wine, luma ~78-85)
            ph = 7
            pr = ys // ph
            py = ys % ph
            butt_off = (pr * 19) % 40
            px_b = (xs + butt_off) % 40
            plank_h = hash01_grid((xs + butt_off) // 40, pr, s.seed + 97)
            field = np.clip(nb * 0.46 + plank_h * 0.24 + warm * 0.14 + 0.14, 0.0, 0.86)
            out = ramp_blend(("dusk", "plum", "wine"), field, bg)
            is_hseam = (py == 0) & (bg < 0.48)
            is_vseam = (px_b == 0) & (py > 0) & (bg < 0.40)
            out = np.where(is_hseam | is_vseam, IX["night"], out)
            out = np.where((py == 1) & (plank_h > 0.82) & (bg < 0.24), IX["mauve"], out)
            stud = (px_b == 20) & (py == 3) & (plank_h > 0.92)
            out = np.where(stud, IX["gold"], out)
        else:
            # Upper Weather / Gun / Keel / Prow Deck: salt-weathered oak timber (dusk -> plum -> mauve, luma ~78-84)
            ph = 8
            pr = ys // ph
            py = ys % ph
            butt_off = (pr * 15) % 32
            px_b = (xs + butt_off) % 32
            plank_h = hash01_grid((xs + butt_off) // 32, pr, s.seed + 109)
            field = np.clip(nb * 0.44 + plank_h * 0.24 + warm * 0.10 + 0.22, 0.0, 0.90)
            out = ramp_blend(("dusk", "plum", "mauve"), field, bg)
            is_hseam = (py == 0) & (bg < 0.46)
            is_vseam = (px_b == 0) & (py > 0) & (bg < 0.38)
            out = np.where(is_hseam | is_vseam, IX["night"], out)
            rib = (xs % 48 == 0) & (bg < 0.44)
            out = np.where(rib, IX["night"], out)
            out = np.where((py == 1) & (plank_h > 0.80) & (bg < 0.26), IX["stone"], out)
            salt = (nb > 0.84) & (nf > 0.94) & (bg < 0.28) & (py > 0)
            out = np.where(salt, IX["stone"], out)

        buf[mask] = out[mask]

    def paint_paths(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_path"]
        if not np.any(mask):
            return
        s = self.spec
        xs, ys = ctx["xs"], ctx["ys"]
        lx, ly = ctx["lx"], ctx["ly"]
        ts = ctx["ts"]
        bg = ctx["bg"]
        nb = ctx["n_broad"]

        edge_n = (~ctx["n_up_path"]) & (ly == 0)
        edge_s = (~ctx["n_dn_path"]) & (ly == ts - 1)
        edge_w = (~ctx["n_lt_path"]) & (lx == 0)
        edge_e = (~ctx["n_rt_path"]) & (lx == ts - 1)
        is_edge = edge_n | edge_s | edge_w | edge_e

        main = IX[s.path_main]
        hi = IX[s.path_hi]
        edge = IX[s.path_edge]
        dk = SHADE_IX[main]

        # Warm oak gangway runner with wide 8px cross-planks and quiet bevels
        out = np.full(buf.shape, main, dtype=np.uint8)
        out = np.where((nb > 0.56) & (bg < 0.38), hi, out)
        out = np.where((ly % 8 == 0) & (bg < 0.52), dk, out)
        out = np.where(is_edge & (bg < 0.74), edge, out)
        buf[mask] = out[mask]

    def paint_post(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        # Soft warm brass porthole light aprons cast south onto walkable ship planks beneath south hull walls
        m_walk = ctx["m_walk"]
        if not np.any(m_walk):
            return
        xs, ly = ctx["xs"], ctx["ly"]
        bg = ctx["bg"]
        # ship_hull portholes sit at xs % 32 in 14..17 (center 15.5)
        dx = np.abs(((xs - 16 + 16) % 32) - 16).astype(np.float32)
        dy = ly.astype(np.float32)
        fall = np.clip(1.0 - np.hypot(dx / 8.0, dy / 7.0), 0.0, 1.0)
        zone = m_walk & ctx["n_up_wall"] & (ly < 7) & (fall > 0.0)
        buf[zone & ((fall * 0.36) > bg)] = IX["apricot"]
        buf[zone & (ly <= 3) & ((fall * 0.22) > bg)] = IX["gold"]


SPECS_1_2: list[tuple[ThemeSpec, type[ThemePainter]]] = [
    (
        ThemeSpec(
            id="undercroft",
            name="The Undercroft",
            island=1,
            floor_style="flagstone_crypt",
            floor_ramp=("dusk", "plum", "mauve"),
            floor_seam="night",
            floor_bevel="stone",
            floor_accent_a="pine",
            floor_accent_b="apricot",
            path_style="carpet_runner",
            path_main="plum",
            path_hi="wine",
            path_edge="night",
            path_trim="gold",
            wall_style="masonry",
            wall_cap=("void", "night", "dusk"),
            wall_lip="mauve",
            wall_face="dusk",
            wall_face_hi="mauve",
            wall_base="void",
            water_style="rain_water",
            water_deep="deep",
            water_mid="blue",
            water_hi="sky",
            water_foam="ice",
            pit_style="crypt_abyss",
            void_style="crypt_abyss",
            rim_hi="stone",
            rim_mid="mauve",
            bridge_style="stone_arch",
            bridge_main="mauve",
            bridge_hi="stone",
            bridge_rail="apricot",
            bridge_dark="dusk",
            seed=111,
            prop_sheet="theme_undercroft",
            door_sheet="theme_undercroft_doors",
            special_tiles=("S:stairs", "D:carpet"),
            default_decor=("circle", "cracks", "stain"),
            notes="Bell Isle catacombs beneath the chapel; calm luminous flagstones, arched bone niches, bronze tone rings.",
        ),
        UndercroftPainter,
    ),
    (
        ThemeSpec(
            id="manor",
            name="The Bellmaker's Manor",
            island=1,
            floor_style="herringbone_parquet",
            floor_ramp=("dusk", "plum", "wine"),
            floor_seam="dusk",
            floor_bevel="mauve",
            floor_accent_a="apricot",
            floor_accent_b="gold",
            path_style="carpet_runner",
            path_main="wine",
            path_hi="rose",
            path_edge="night",
            path_trim="apricot",
            wall_style="wainscot",
            wall_cap=("void", "night", "dusk"),
            wall_lip="apricot",
            wall_face="dusk",
            wall_face_hi="plum",
            wall_base="void",
            water_style="rain_water",
            water_deep="deep",
            water_mid="blue",
            water_hi="sky",
            water_foam="ice",
            pit_style="crypt_abyss",
            void_style="crypt_abyss",
            rim_hi="gold",
            rim_mid="apricot",
            bridge_style="timber",
            bridge_main="wine",
            bridge_hi="apricot",
            bridge_rail="gold",
            bridge_dark="night",
            seed=121,
            prop_sheet="theme_manor",
            door_sheet="theme_manor_doors",
            special_tiles=("D:carpet", "S:stairs"),
            default_decor=("rug", "light_shaft", "window_strip"),
            notes="Stealth whodunit mansion: calm satin-wood parquet, velvet wine carpets, paneled wainscot & framed portraits.",
        ),
        ManorPainter,
    ),
    (
        ThemeSpec(
            id="bell_outer",
            name="Bell Isle Outer Grounds",
            island=1,
            floor_style="cave_floor",
            floor_ramp=("pine", "teal", "jade", "lime"),
            floor_seam="pine",
            floor_bevel="lime",
            floor_accent_a="jade",
            floor_accent_b="gold",
            path_style="sand_trail",
            path_main="mauve",
            path_hi="stone",
            path_edge="pine",
            path_trim="apricot",
            wall_style="masonry",
            wall_cap=("void", "night", "dusk"),
            wall_lip="mauve",
            wall_face="night",
            wall_face_hi="dusk",
            wall_base="void",
            water_style="rain_water",
            water_deep="deep",
            water_mid="blue",
            water_hi="sky",
            water_foam="ice",
            pit_style="crypt_abyss",
            void_style="starry_cosmos",
            rim_hi="stone",
            rim_mid="mauve",
            bridge_style="timber",
            bridge_main="wine",
            bridge_hi="apricot",
            bridge_rail="gold",
            bridge_dark="night",
            seed=141,
            organic_edges=True,
            prop_sheet="island1_scenery",
            door_sheet="island1_doors",
            special_tiles=(),
            default_decor=("stain",),
            notes="Bell Isle outer districts: twilight meadow grass with domain-warped mossy stone paths and grounded deep twilight walls.",
        ),
        BellOuterPainter,
    ),
    (
        ThemeSpec(
            id="belfry_nave",
            name="The Belfry Nave",
            island=1,
            floor_style="flagstone_crypt",
            floor_ramp=("dusk", "plum", "mauve"),
            floor_seam="night",
            floor_bevel="stone",
            floor_accent_a="apricot",
            floor_accent_b="gold",
            path_style="carpet_runner",
            path_main="plum",
            path_hi="wine",
            path_edge="night",
            path_trim="gold",
            wall_style="masonry",
            wall_cap=("void", "night", "dusk"),
            wall_lip="apricot",
            wall_face="night",
            wall_face_hi="dusk",
            wall_base="void",
            water_style="rain_water",
            water_deep="deep",
            water_mid="blue",
            water_hi="sky",
            water_foam="ice",
            pit_style="crypt_abyss",
            void_style="crypt_abyss",
            rim_hi="apricot",
            rim_mid="mauve",
            bridge_style="stone_arch",
            bridge_main="mauve",
            bridge_hi="stone",
            bridge_rail="apricot",
            bridge_dark="dusk",
            seed=115,
            prop_sheet="theme_great_toll_shaft",
            door_sheet="theme_great_toll_shaft_doors",
            special_tiles=("S:stairs", "D:carpet"),
            default_decor=("circle", "cracks", "light_shaft"),
            notes="Bell Isle lower belfry nave: luminous cathedral slate flagstones, royal plum runners, vaulted lancet niches & warm bronze sconces.",
        ),
        BelfryNavePainter,
    ),
    (
        ThemeSpec(
            id="bell_cavern",
            name="Bell Isle Acoustic Grotto",
            island=1,
            floor_style="cave_floor",
            floor_ramp=("dusk", "plum", "mauve"),
            floor_seam="night",
            floor_bevel="stone",
            floor_accent_a="teal",
            floor_accent_b="apricot",
            path_style="flagstone",
            path_main="plum",
            path_hi="mauve",
            path_edge="pine",
            path_trim="stone",
            wall_style="cavern_rock",
            wall_cap=("night", "night", "dusk"),
            wall_lip="mauve",
            wall_face="night",
            wall_face_hi="dusk",
            wall_base="void",
            water_style="rain_water",
            water_deep="deep",
            water_mid="blue",
            water_hi="sky",
            water_foam="ice",
            pit_style="crypt_abyss",
            void_style="crypt_abyss",
            rim_hi="stone",
            rim_mid="mauve",
            bridge_style="timber",
            bridge_main="plum",
            bridge_hi="apricot",
            bridge_rail="gold",
            bridge_dark="night",
            seed=161,
            prop_sheet="theme_cave_1",
            door_sheet="theme_cave_1_doors",
            special_tiles=(),
            default_decor=("stain", "cracks", "light_shaft"),
            notes="Acoustic twilight cavern beneath Bell Isle: calm slate strata, worn mossy stepping stones, luminous blue spring water & warm lanterns.",
        ),
        BellCavernPainter,
    ),
    (
        ThemeSpec(
            id="wick_cellar",
            name="Wick House Cellar",
            island=1,
            floor_style="flagstone_crypt",
            floor_ramp=("dusk", "plum", "mauve"),
            floor_seam="night",
            floor_bevel="stone",
            floor_accent_a="wine",
            floor_accent_b="apricot",
            path_style="sand_trail",
            path_main="plum",
            path_hi="wine",
            path_edge="dusk",
            path_trim="apricot",
            wall_style="masonry",
            wall_cap=("void", "night", "dusk"),
            wall_lip="apricot",
            wall_face="dusk",
            wall_face_hi="plum",
            wall_base="void",
            water_style="rain_water",
            water_deep="deep",
            water_mid="blue",
            water_hi="sky",
            water_foam="ice",
            pit_style="crypt_abyss",
            void_style="crypt_abyss",
            rim_hi="apricot",
            rim_mid="mauve",
            bridge_style="timber",
            bridge_main="wine",
            bridge_hi="apricot",
            bridge_rail="gold",
            bridge_dark="night",
            seed=151,
            prop_sheet="theme_wick_house",
            door_sheet="theme_wick_house_doors",
            special_tiles=(),
            default_decor=("stain", "cracks"),
            notes="Warmed stone-and-timber cellar beneath Wick House; cozy hearthlit flagstones & soft organic cobble wear.",
        ),
        WickCellarPainter,
    ),
    (
        ThemeSpec(
            id="great_toll_shaft",
            name="The Great Toll Shaft",
            island=1,
            floor_style="radial_shaft_deck",
            floor_ramp=("dusk", "mauve", "stone"),
            floor_seam="night",
            floor_bevel="stone",
            floor_accent_a="apricot",
            floor_accent_b="gold",
            path_style="catwalk_grate",
            path_main="plum",
            path_hi="mauve",
            path_edge="night",
            path_trim="gold",
            wall_style="riveted_iron",
            wall_cap=("void", "night", "dusk"),
            wall_lip="gold",
            wall_face="night",
            wall_face_hi="dusk",
            wall_base="void",
            water_style="rain_water",
            water_deep="void",
            water_mid="night",
            water_hi="deep",
            water_foam="sky",
            pit_style="gear_chasm",
            void_style="shaft_drop",
            rim_hi="gold",
            rim_mid="apricot",
            bridge_style="iron_grate",
            bridge_main="dusk",
            bridge_hi="mauve",
            bridge_rail="gold",
            bridge_dark="night",
            seed=131,
            prop_sheet="theme_great_toll_shaft",
            door_sheet="theme_great_toll_shaft_doors",
            special_tiles=("H:grate",),
            default_decor=("circle", "grate", "cracks"),
            notes="Falling belfry set piece: radial bell-tower decking, deep iron bulkheads, brass sconce aprons, bronze gear rings & vertical drop.",
        ),
        GreatTollShaftPainter,
    ),
    (
        ThemeSpec(
            id="lighthouse",
            name="The Tidewater Lighthouse",
            island=2,
            floor_style="quay_masonry",
            floor_ramp=("dusk", "plum", "mauve"),
            floor_seam="night",
            floor_bevel="stone",
            floor_accent_a="teal",
            floor_accent_b="gold",
            path_style="boardwalk",
            path_main="plum",
            path_hi="wine",
            path_edge="night",
            path_trim="apricot",
            wall_style="masonry",
            wall_cap=("void", "night", "dusk"),
            wall_lip="mauve",
            wall_face="dusk",
            wall_face_hi="mauve",
            wall_base="void",
            water_style="canal_water",
            water_deep="deep",
            water_mid="blue",
            water_hi="sky",
            water_foam="ice",
            pit_style="shaft_drop",
            void_style="shaft_drop",
            rim_hi="gold",
            rim_mid="sky",
            bridge_style="timber",
            bridge_main="wine",
            bridge_hi="apricot",
            bridge_rail="gold",
            bridge_dark="night",
            seed=201,
            prop_sheet="island2_scenery",
            door_sheet="island2_doors",
            special_tiles=("T:tide", "G:glass"),
            default_decor=("circle", "stain"),
            notes="Unified Tidewater Lighthouse Tower: luminous wet coastal slate, warm brass lamp sconces, crisp blue tidewater.",
        ),
        LighthousePainter,
    ),
    (
        ThemeSpec(
            id="galleon",
            name="The Drowned Galleon",
            island=2,
            floor_style="ship_planking",
            floor_ramp=("plum", "mauve", "stone"),
            floor_seam="dusk",
            floor_bevel="stone",
            floor_accent_a="wine",
            floor_accent_b="teal",
            path_style="boardwalk",
            path_main="wine",
            path_hi="coral",
            path_edge="night",
            path_trim="apricot",
            wall_style="ship_hull",
            wall_cap=("void", "night", "dusk"),
            wall_lip="apricot",
            wall_face="night",
            wall_face_hi="dusk",
            wall_base="void",
            water_style="canal_water",
            water_deep="deep",
            water_mid="blue",
            water_hi="sky",
            water_foam="ice",
            pit_style="crypt_abyss",
            void_style="crypt_abyss",
            rim_hi="apricot",
            rim_mid="gold",
            bridge_style="timber",
            bridge_main="wine",
            bridge_hi="coral",
            bridge_rail="apricot",
            bridge_dark="night",
            seed=211,
            prop_sheet="theme_galleon",
            door_sheet="theme_galleon_doors",
            special_tiles=("H:grate", "T:tide"),
            default_decor=("grate", "stain", "compass"),
            notes="Listing shipwreck: luminous weathered oak & mahogany decks clearly separated from darker ship hull walls & bilge water.",
        ),
        GalleonPainter,
    ),
    (
        ThemeSpec(
            id="locks",
            name="The Smugglers' Locks",
            island=2,
            floor_style="quay_masonry",
            floor_ramp=("dusk", "plum", "mauve"),
            floor_seam="night",
            floor_bevel="stone",
            floor_accent_a="teal",
            floor_accent_b="apricot",
            path_style="boardwalk",
            path_main="plum",
            path_hi="wine",
            path_edge="night",
            path_trim="apricot",
            wall_style="masonry",
            wall_cap=("void", "night", "dusk"),
            wall_lip="sky",
            wall_face="night",
            wall_face_hi="dusk",
            wall_base="void",
            water_style="canal_water",
            water_deep="deep",
            water_mid="blue",
            water_hi="sky",
            water_foam="ice",
            pit_style="crypt_abyss",
            void_style="crypt_abyss",
            rim_hi="ice",
            rim_mid="sky",
            bridge_style="timber",
            bridge_main="plum",
            bridge_hi="coral",
            bridge_rail="apricot",
            bridge_dark="night",
            seed=221,
            prop_sheet="theme_locks",
            door_sheet="theme_locks_doors",
            special_tiles=("R:rail", "T:tide"),
            default_decor=("grate", "stain"),
            notes="Canal locks and wharves: dressed twilight harbor slate quays, deep masonry walls, warm timber boardwalks & harbor lantern sconces.",
        ),
        LocksPainter,
    ),
    (
        ThemeSpec(
            id="leviathan_belly",
            name="The Leviathan's Belly",
            island=2,
            floor_style="organic_membrane",
            floor_ramp=("dusk", "plum", "wine"),
            floor_seam="night",
            floor_bevel="rose",
            floor_accent_a="coral",
            floor_accent_b="jade",
            path_style="flagstone",
            path_main="mauve",
            path_hi="stone",
            path_edge="wine",
            path_trim="rose",
            wall_style="organic_rib",
            wall_cap=("void", "night", "plum"),
            wall_lip="rose",
            wall_face="night",
            wall_face_hi="wine",
            wall_base="void",
            water_style="acid_digest",
            water_deep="pine",
            water_mid="teal",
            water_hi="jade",
            water_foam="lime",
            pit_style="crypt_abyss",
            void_style="crypt_abyss",
            rim_hi="stone",
            rim_mid="rose",
            bridge_style="bone_span",
            bridge_main="mauve",
            bridge_hi="stone",
            bridge_rail="rose",
            bridge_dark="plum",
            seed=231,
            prop_sheet="theme_leviathan_belly",
            door_sheet="theme_leviathan_belly_doors",
            special_tiles=(),
            default_decor=("stain", "cracks"),
            notes="Inside the Leviathan: deep twilight ribcage walls, smooth plum/wine organic chamber, weathered bone-vertebrae causeways & amber lanterns.",
        ),
        LeviathanBellyPainter,
    ),
    (
        ThemeSpec(
            id="seabed",
            name="Ebb Seabed",
            island=2,
            floor_style="tidal_seabed",
            floor_ramp=("pine", "teal", "jade"),
            floor_seam="deep",
            floor_bevel="jade",
            floor_accent_a="coral",
            floor_accent_b="apricot",
            path_style="flagstone",
            path_main="plum",
            path_hi="mauve",
            path_edge="pine",
            path_trim="stone",
            wall_style="cavern_rock",
            wall_cap=("void", "night", "deep"),
            wall_lip="teal",
            wall_face="night",
            wall_face_hi="deep",
            wall_base="void",
            water_style="canal_water",
            water_deep="deep",
            water_mid="blue",
            water_hi="sky",
            water_foam="ice",
            pit_style="crypt_abyss",
            void_style="crypt_abyss",
            rim_hi="ice",
            rim_mid="jade",
            bridge_style="timber",
            bridge_main="plum",
            bridge_hi="mauve",
            bridge_rail="sky",
            bridge_dark="night",
            seed=241,
            organic_edges=True,
            prop_sheet="theme_seabed",
            door_sheet="theme_seabed_doors",
            special_tiles=("T:tide",),
            default_decor=("stain", "circle"),
            notes="Exposed ocean floor at ebb tide: calm teal/jade sandbars, deep reef-rock walls, weathered coastal slate paths & warm lanterns.",
        ),
        SeabedPainter,
    ),
]
