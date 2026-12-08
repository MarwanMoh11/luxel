"""The Manor gardens' ground (theme `manor_gardens`, room 1:manor_gardens).

Everything comes from the room's tiles, so moving a hedge or a walk in the .map moves its paint:
- the Manor's facade (the wall rows above row 6): ashlar with a cornice, tall dark windows, a plinth; the porch steps
  in the door recess; the area steps down to the cellar (the tunnel's mouth) with an iron rail;
- the garden wall (wall tiles touching the void): brick under a stone coping;
- yew (every other wall tile): clipped tops (jade, teal, lime) and a pine front face where a hedge meets a walk, so the
  hedges read as tall, sight-proof walls of yew;
- the walks (entry, east, south, the servants' path): pale gravel with a thin lawn verge at the hedge foot;
- the plaza: stone flags laid in rings round the fountain; the fountain basin: an octagonal stone rim, dark water;
- the court before the door: large flags, a step up to the porch;
- the rose garden: lawn with a gravel border walk;
- gates (path tiles in a hedge): a stone threshold.
No decals: every mark is architecture or a garden's own material.
"""
from __future__ import annotations

from typing import Any

import numpy as np

from .base import ThemePainter, ThemeSpec
from .kit import IX, hash01_grid

FACADE_Y = 96          # wall rows above this are the Manor's front
FOUNTAIN = (384, 272)  # the basin's centre (water tiles cols 22-25, rows 15-18)


class GardensPainter(ThemePainter):
    """1:manor_gardens: the Manor's front garden at night."""

    @staticmethod
    def _rect(xs: np.ndarray, ys: np.ndarray, x0: int, y0: int, x1: int, y1: int) -> np.ndarray:
        return (xs >= x0) & (xs < x1) & (ys >= y0) & (ys < y1)

    def _tile(self, ctx: dict[str, Any], tx: int, ty: int) -> str:
        g = ctx["grid"]
        if 0 <= ty < len(g) and 0 <= tx < len(g[0]):
            return g[ty][tx]
        return "void"

    # ------------------------------------------------------------------ floor
    def paint_paths(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        return  # every walkable material is painted in paint_floor

    def paint_floor(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        walk = ctx["m_ground"] | ctx["m_path"]
        if not np.any(walk):
            return
        xs, ys = ctx["xs"], ctx["ys"]
        seed = self.spec.seed
        tx, ty = ctx["tx"], ctx["ty"]

        # gravel: pale stone chips on dusk, a few plum, the odd bright chip
        g = hash01_grid(xs // 3, ys // 2, seed + 3)
        gravel = np.where(g < 0.16, IX["mauve"], np.where(g < 0.88, IX["dusk"], IX["plum"]))
        gravel = np.where(hash01_grid(xs, ys, seed + 5) > 0.992, IX["stone"], gravel)

        # lawn: mown night grass in broad stripes (pine / teal)
        stripe = (ys // 12) % 2
        lw = hash01_grid(xs // 2, ys // 3, seed + 7)
        lawn = np.where(stripe == 0, np.where(lw < 0.80, IX["pine"], IX["teal"]), np.where(lw < 0.55, IX["teal"], IX["pine"]))
        lawn = np.where(hash01_grid(xs, ys, seed + 9) > 0.992, IX["jade"], lawn)

        # stone flags, laid in rings round the fountain (the plaza)
        fx, fy = FOUNTAIN
        r = np.sqrt((xs - fx + 0.5) ** 2 + (ys - fy + 0.5) ** 2)
        ang = np.arctan2(ys - fy + 0.5, xs - fx + 0.5)
        ring = (r // 14).astype(np.int32)
        seg = ((ang + np.pi) / (2 * np.pi) * (8 + ring * 6)).astype(np.int32)
        fh = hash01_grid(ring, seg, seed + 11)
        flags_ring = np.where(fh < 0.25, IX["plum"], IX["dusk"])
        joint = ((r % 14) < 1.0) | (np.abs(((ang + np.pi) / (2 * np.pi) * (8 + ring * 6)) - seg - 0.5) > 0.46)
        flags_ring = np.where(joint, IX["night"], flags_ring)
        flags_ring = np.where((~joint) & ((r % 14) < 2.0) & (fh > 0.6), IX["mauve"], flags_ring)

        # large court flags (24 x 16, staggered)
        row = ys // 16
        sx = xs + np.where(row % 2 == 1, 12, 0)
        ch = hash01_grid(sx // 24, row, seed + 13)
        court = np.where(ch < 0.2, IX["dusk"], IX["plum"])
        court = np.where(((ys % 16) == 1) & (ch > 0.6), IX["wine"], court)
        court = np.where(((sx % 24) == 0) | ((ys % 16) == 0), IX["night"], court)

        out = np.full(xs.shape, IX["dusk"], dtype=np.uint8)
        # regions by tile
        plaza = (tx >= 18) & (tx <= 29) & (ty >= 12) & (ty <= 19)
        court_m = (ty >= 5) & (ty <= 10) & (tx >= 18) & (tx <= 29)
        rose = (tx >= 27) & (tx <= 42) & (ty >= 21) & (ty <= 27)
        out = np.where(walk, gravel, out)
        out = np.where(plaza, flags_ring, out)
        out = np.where(court_m, court, out)
        # the rose garden: lawn inside a gravel border walk (one tile wide)
        rose_in = (tx >= 28) & (tx <= 41) & (ty >= 22) & (ty <= 26)
        out = np.where(rose, np.where(rose_in, lawn, gravel), out)
        # the open lawns the staff walk their rounds on: the parterre (north-west) and the yew lawn (south-west),
        # mown grass with a gravel edge one tile wide where they meet a walk or the plaza
        parterre = (tx >= 3) & (tx <= 15) & (ty >= 7) & (ty <= 10)
        yew_lawn = (tx >= 3) & (tx <= 20) & (ty >= 19) & (ty <= 27) & ~plaza
        lawn_in = (parterre & (tx >= 4) & (tx <= 14) & (ty >= 8) & (ty <= 9)) | \
            (yew_lawn & (tx >= 4) & (tx <= 19) & (ty >= 20) & (ty <= 26))
        out = np.where(lawn_in, lawn, out)
        # lawn verges where a walk meets a hedge's foot (3 px)
        ly, lx = ctx["ly"], ctx["lx"]
        verge = (~plaza) & (~court_m) & (~rose) & (~lawn_in) & (
            (ctx["n_up_wall"] & (ly < 3)) | (ctx["n_dn_wall"] & (ly > 12)) | (ctx["n_lt_wall"] & (lx < 3)) | (ctx["n_rt_wall"] & (lx > 12)))
        out = np.where(verge, lawn, out)
        # gates and doorways: stone thresholds
        gate = ctx["m_path"]
        thr = np.where(((xs % 8) == 0) | ((ys % 8) == 0), IX["dusk"], IX["mauve"])
        thr = np.where(hash01_grid(xs // 8, ys // 8, seed + 15) > 0.7, np.where(thr == IX["mauve"], IX["stone"], thr), thr)
        out = np.where(gate, thr, out)
        out = np.where(gate & self._rect(xs, ys, 560, 96, 592, 208), gravel, out)   # the servants' path is a walk
        out = np.where(gate & self._rect(xs, ys, 688, 0, 720, 240), gravel, out)    # the lane up to the forecourt
        # the porch steps in the door recess (row 5) and the area steps down to the cellar
        porch = self._rect(xs, ys, 352, 80, 416, 96)
        steps = np.where((ys % 5) == 0, IX["stone"], np.where((ys % 5) <= 2, IX["mauve"], IX["dusk"]))
        out = np.where(porch, steps, out)
        area = self._rect(xs, ys, 560, 48, 592, 112)
        tread = np.where((ys % 6) == 0, IX["mauve"], np.where((ys % 6) <= 2, IX["dusk"], IX["night"]))
        tread = np.where(ys < 64, IX["night"], tread)
        out = np.where(area, tread, out)
        buf[walk] = out[walk]

    # ------------------------------------------------------------------ water: the fountain basin
    def paint_water(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        m = ctx["m_water"]
        if not np.any(m):
            return
        xs, ys = ctx["xs"], ctx["ys"]
        fx, fy = FOUNTAIN
        dx, dy = np.abs(xs - fx + 0.5), np.abs(ys - fy + 0.5)
        octo = np.maximum(np.maximum(dx, dy), (dx + dy) * 0.72)
        rim = octo >= 27
        rim_out = octo >= 31
        w = hash01_grid(xs // 3, ys // 2, self.spec.seed + 21)
        water = np.where(w < 0.75, IX["deep"], IX["blue"])
        rip = ((np.sqrt(dx ** 2 + dy ** 2).astype(np.int32)) % 7 == 0) & (w > 0.4)
        water = np.where(rip, IX["blue"], water)
        water = np.where(hash01_grid(xs, ys, 23) > 0.993, IX["sky"], water)
        lit = (xs - fx) + (ys - fy) < 0
        stone = np.where(lit, IX["stone"], IX["mauve"])
        stone = np.where(octo >= 30.0, IX["dusk"], stone)
        stone = np.where(rim_out, np.where(hash01_grid(xs // 4, ys // 4, 25) > 0.5, IX["dusk"], IX["plum"]), stone)
        stone = np.where((octo >= 31) & (octo < 32), IX["night"], stone)
        stone = np.where((octo >= 27) & (octo < 28) & ~lit, IX["night"], stone)
        out = np.where(rim, stone, water)
        buf[m] = out[m]

    # ------------------------------------------------------------------ walls: facade, garden wall, yew
    def paint_walls(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        m = ctx["m_wall"]
        if not np.any(m):
            return
        xs, ys, lx, ly, tx, ty = ctx["xs"], ctx["ys"], ctx["lx"], ctx["ly"], ctx["tx"], ctx["ty"]
        seed = self.spec.seed
        grid = ctx["grid"]
        h_t, w_t = ctx["h_t"], ctx["w_t"]

        # which wall tiles touch the void (garden wall) and which have a walk below (a hedge's front face)
        edge = np.zeros((h_t, w_t), dtype=bool)
        face_t = np.zeros((h_t, w_t), dtype=bool)
        walk_t = {"ground", "path", "water"}
        for r in range(h_t):
            for c in range(w_t):
                if grid[r][c] != "wall":
                    continue
                for (dr, dc) in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    rr, cc = r + dr, c + dc
                    nb = grid[rr][cc] if (0 <= rr < h_t and 0 <= cc < w_t) else "void"
                    if nb == "void":
                        edge[r, c] = True
                if r + 1 < h_t and grid[r + 1][c] in walk_t:
                    face_t[r, c] = True
        E = edge[ty, tx]
        F = face_t[ty, tx]

        # yew: a dark clipped top (teal with jade leaf clumps), cut into 48 px blocks by shadowed seams, its edges lit
        # where they face the night sky of a walk to the north or west; a pine face 11 px tall where it meets a walk
        k = hash01_grid(xs // 3, ys // 3, seed + 31)
        k2 = hash01_grid(xs, ys, seed + 32)
        top = np.where(k < 0.28, IX["jade"], np.where(k < 0.92, IX["teal"], IX["pine"]))
        top = np.where((top == IX["jade"]) & (k2 > 0.8), IX["lime"], top)
        seam = ((xs % 48) == 0) | ((ys % 48) == 0)
        top = np.where(seam, IX["pine"], top)
        walk_up = np.zeros((h_t, w_t), dtype=bool)
        walk_lt = np.zeros((h_t, w_t), dtype=bool)
        for r in range(h_t):
            for c in range(w_t):
                if grid[r][c] == "wall":
                    walk_up[r, c] = r > 0 and grid[r - 1][c] in walk_t
                    walk_lt[r, c] = c > 0 and grid[r][c - 1] in walk_t
        rim = (walk_up[ty, tx] & (ly < 2)) | (walk_lt[ty, tx] & (lx < 2))
        top = np.where(rim, np.where((ly == 0) | (lx == 0), IX["lime"], IX["jade"]), top)
        fk = hash01_grid(xs // 2, ys // 3, seed + 33)
        face = np.where(fk < 0.7, IX["pine"], IX["teal"])
        face = np.where(((xs % 5) == 0) & (fk > 0.4), IX["night"], face)
        is_face = F & (ly >= 5)
        yew = np.where(is_face, face, top)
        yew = np.where(F & (ly == 5), IX["lime"], yew)
        yew = np.where(F & (ly == 15), IX["night"], yew)

        # the garden wall: brick under a stone coping
        brow = ys // 4
        bx = xs + np.where(brow % 2 == 1, 4, 0)
        brick = np.where(((ys % 4) == 0) | ((bx % 8) == 0), IX["night"], IX["wine"])
        brick = np.where((brick == IX["wine"]) & (hash01_grid(bx // 8, brow, seed + 35) < 0.3), IX["plum"], brick)
        gw = np.where(ly < 3, np.where(ly == 0, IX["stone"], IX["mauve"]), brick)

        # the Manor's facade: ashlar, a cornice, tall windows every 32 px, a plinth
        arow = ys // 8
        ax = xs + np.where(arow % 2 == 1, 8, 0)
        ash = np.where(((ys % 8) == 0) | ((ax % 16) == 0), IX["night"], IX["dusk"])
        ash = np.where((ash == IX["dusk"]) & (hash01_grid(ax // 16, arow, seed + 37) < 0.25), IX["plum"], ash)
        fac = ash
        fac = np.where((ys >= 32) & (ys < 38), np.where(ys == 32, IX["stone"], np.where(ys < 35, IX["mauve"], IX["night"])), fac)
        wx = (xs - 8) % 32
        win = (ys >= 44) & (ys < 80) & (wx >= 10) & (wx < 22)
        wframe = win & ((wx == 10) | (wx == 21) | (ys == 44) | (ys == 79))
        glass = np.where(hash01_grid(xs // 32, ys // 18, seed + 39) > 0.82, IX["wine"], IX["night"])
        glass = np.where(win & (wx == 15) | win & (ys == 61), IX["dusk"], glass)
        fac = np.where(win, np.where(wframe, IX["mauve"], glass), fac)
        fac = np.where((ys >= 80) & (ys < 82) & (wx >= 9) & (wx < 23), IX["stone"], fac)
        fac = np.where((ys >= 88) & (ys < 96), np.where(ys == 88, IX["stone"], IX["mauve"]), fac)
        fac = np.where((ys >= 94), IX["night"], fac)
        # no windows over the door recess or the area steps: the porch lintel and the area wall
        near_door = (xs >= 336) & (xs < 432)
        near_area = (xs >= 544) & (xs < 608)
        fac = np.where(win & (near_door | near_area), ash, fac)
        # the area steps' iron rail on the wall tiles either side
        rail = ((xs == 552) | (xs == 599)) & (ys >= 40) & (ys < 96)
        fac = np.where(rail, IX["night"], fac)
        fac = np.where(((xs >= 548) & (xs < 556) | (xs >= 596) & (xs < 604)) & ((ys == 40) | (ys == 68)), IX["night"], fac)

        facade = (ys < FACADE_Y) & (xs < 688)   # the house ends at the lane to the forecourt; the garden wall beyond
        out = np.where(facade, fac, np.where(E, gw, yew))
        # the fountain's plinth (wall tiles inside the basin): water round a stone foot; the statue is a prop
        fx, fy = FOUNTAIN
        plinth = (np.abs(xs - fx + 0.5) < 32) & (np.abs(ys - fy + 0.5) < 32)
        pw = np.where(hash01_grid(xs // 3, ys // 2, seed + 21) < 0.75, IX["deep"], IX["blue"])
        foot = (np.abs(xs - fx + 0.5) < 10) & (ys >= fy + 8) & (ys < fy + 16)
        pw = np.where(foot, np.where(ys == fy + 8, IX["stone"], IX["dusk"]), pw)
        out = np.where(plinth, pw, out)
        # the rose beds (wall tiles inside the rose garden): low clipped box round roses, a stone kerb, the cover the
        # rose butler's lamp can't see through
        bed_t = np.zeros((h_t, w_t), dtype=bool)
        for r in range(22, 27):
            for c in range(28, 42):
                if 0 <= r < h_t and 0 <= c < w_t and grid[r][c] == "wall":
                    bed_t[r, c] = True
        if np.any(bed_t):
            def nb(dr: int, dc: int) -> np.ndarray:
                sh = np.zeros_like(bed_t)
                r0, r1 = max(0, -dr), h_t - max(0, dr)
                c0, c1 = max(0, -dc), w_t - max(0, dc)
                sh[r0:r1, c0:c1] = bed_t[r0 + dr:r1 + dr, c0 + dc:c1 + dc]
                return sh
            up, dn, lt, rt = nb(-1, 0)[ty, tx], nb(1, 0)[ty, tx], nb(0, -1)[ty, tx], nb(0, 1)[ty, tx]
            B = bed_t[ty, tx]
            rk = hash01_grid(xs // 2, ys // 2, seed + 41)
            leaf = np.where(rk < 0.55, IX["pine"], IX["teal"])
            leaf = np.where(hash01_grid(xs // 3, ys // 3, seed + 43) > 0.86, IX["jade"], leaf)
            bloom = hash01_grid(xs // 2, ys // 2, seed + 45)
            leaf = np.where(bloom > 0.80, IX["rose"], np.where(bloom > 0.70, IX["wine"], leaf))
            leaf = np.where((bloom > 0.94) & (ly < 9), IX["coral"], leaf)
            face = (~dn) & (ly >= 10)
            bedc = np.where(face, np.where(ly >= 14, IX["night"], np.where(((xs % 4) == 0), IX["night"], IX["pine"])), leaf)
            kerb = ((~up) & (ly < 1)) | ((~lt) & (lx < 1)) | ((~rt) & (lx > 14)) | ((~dn) & (ly == 15))
            bedc = np.where(kerb, np.where((~up) & (ly < 1) | (~lt) & (lx < 1), IX["stone"], IX["mauve"]), bedc)
            out = np.where(B, bedc, out)
        buf[m] = out[m]

    def paint_wall_ao(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        # the hedges' shadow on the ground below them (3 px), nothing on the sides: light from the top left
        walk = ctx["m_walk"] | ctx["m_water"]
        ly = ctx["ly"]
        sh = walk & ctx["n_up_wall"] & (ly < 3) & (ctx["ys"] >= FACADE_Y)
        dark = {IX["mauve"]: IX["dusk"], IX["dusk"]: IX["plum"], IX["plum"]: IX["night"], IX["teal"]: IX["pine"],
                IX["pine"]: IX["night"], IX["stone"]: IX["mauve"], IX["wine"]: IX["plum"], IX["jade"]: IX["teal"]}
        for a, b in dark.items():
            sel = sh & (buf == a)
            buf[sel] = b

    def paint_exits(self, buf: np.ndarray, ctx: dict[str, Any], exits: list[dict[str, Any]]) -> None:
        return  # the gates are painted as thresholds; the hedges frame them

    def paint_decor(self, buf: np.ndarray, ctx: dict[str, Any], decor_list: list[dict[str, Any]]) -> None:
        return  # no decals


SPECS_GARDENS: list[tuple[ThemeSpec, type[ThemePainter]]] = [
    (
        ThemeSpec(
            id="manor_gardens",
            name="The Manor Gardens",
            island=1,
            floor_style="flagstone_crypt",
            floor_ramp=("night", "dusk", "plum"),
            floor_seam="night",
            floor_bevel="plum",
            floor_accent_a="apricot",
            floor_accent_b="gold",
            path_style="inlaid_strip",
            path_main="plum",
            path_hi="mauve",
            path_edge="night",
            path_trim="dusk",
            wall_style="masonry",
            wall_cap=("void", "night", "dusk"),
            wall_lip="wine",
            wall_face="night",
            wall_face_hi="plum",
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
            bridge_main="plum",
            bridge_hi="wine",
            bridge_rail="dusk",
            bridge_dark="night",
            seed=2311,
            organic_edges=False,
            prop_sheet="manor_gardens",
            notes="1:manor_gardens only (review: docs/fullgame/level_qa/manor_gardens_review.md).",
        ),
        GardensPainter,
    ),
]
