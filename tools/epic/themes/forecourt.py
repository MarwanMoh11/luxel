"""The Belfry Forecourt's ground (theme `belfry_forecourt`, room 1:belfry_forecourt).

Everything is read from the room's tiles and the great door's position, so moving the door or a lawn bed in the JSON
moves the paving with it:
- the road from Chime Town to the Manor gardens (the full-width `,` rows): Chime Town's flagstones and kerb, unchanged
  across the room, so both seams read as one road;
- the Belfry square north of it: big dressed flags of the tower's stone, a size up from the town's;
- the processional, a 32 px runner of long slabs between two bronze lines, from the road to the door's threshold;
- the porch and the stair beyond the door (the `,` above the door's threshold): treads climbing into the dark;
- the lawn beds and verges: Chime Town's kept lawn, the square's beds edged by a clipped box hedge;
- the tower base (the wall mass round the door): lancet windows in the ashlar; the south wall: a balustrade.
No decals: every mark is architecture.
"""
from __future__ import annotations

from typing import Any

import numpy as np

from .base import ThemePainter, ThemeSpec
from .kit import IX, LIGHT_IX, chamfer_dist, fbm_grid, hash01_grid, ramp_blend


class ForecourtPainter(ThemePainter):
    """1:belfry_forecourt: the crossroads at the foot of the Grand Belfry."""

    # ------------------------------------------------------------------ layout read from the room
    @staticmethod
    def _door(ctx: dict[str, Any]) -> tuple[int, int]:
        for i in ctx.get("meta", {}).get("interactables", []):
            if str(i.get("kind", "")) in ("bf_belfry_door", "ow_twin_clapper_seal"):
                return int(i["pos"][0]), 48
        return ctx["W"] // 2, 48

    @staticmethod
    def _road_rows(ctx: dict[str, Any]) -> tuple[int, int]:
        """Pixel rows of the road: the path rows that cross the room (west gate to the estate's corner)."""
        m = ctx["m_path"]
        full = np.where(m.mean(axis=1) > 0.9)[0]
        if full.size == 0:
            return ctx["H"], ctx["H"]
        return int(full.min()), int(full.max()) + 1

    # ------------------------------------------------------------------ ground: Chime Town's lawn
    def paint_floor(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_ground"]
        if not np.any(mask):
            return
        bg, nb, nf, warm = ctx["bg"], ctx["n_broad"], ctx["n_fine"], ctx["warm"]
        field = np.clip(nb * 0.55 + warm * 0.15 + 0.12, 0.0, 0.999)
        out = ramp_blend(("teal", "teal", "jade"), field, bg)
        tuft = (nf < 0.006) & (nb > 0.45)
        out = np.where(tuft, LIGHT_IX[out], out)
        # the square's beds: a clipped box hedge along every edge that meets paving
        xs, ys = ctx["xs"], ctx["ys"]
        r0, _ = self._road_rows(ctx)
        d_p = chamfer_dist(~ctx["m_path"])
        bed = mask & (ys < r0 - 16)
        hedge = bed & (d_p < 4.5)
        hedge_c = np.where(d_p < 1.5, IX["pine"], np.where(d_p < 3.0, IX["teal"], IX["jade"])).astype(np.uint8)
        hedge_c = np.where((d_p >= 1.5) & (d_p < 3.0) & (hash01_grid(xs // 2, ys // 2, self.spec.seed + 7) < 0.25),
                           IX["jade"], hedge_c)
        out = np.where(hedge, hedge_c, out)
        buf[mask] = out[mask]

    # ------------------------------------------------------------------ paving
    def paint_paths(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_path"]
        if not np.any(mask):
            return
        H, W = ctx["H"], ctx["W"]
        xs, ys = ctx["xs"], ctx["ys"]
        seed = self.spec.seed
        grass = buf.copy()
        saved = ctx["m_ground"]
        ctx["m_ground"] = mask
        self.paint_floor(grass, ctx)
        ctx["m_ground"] = saved
        dist_in = chamfer_dist(mask)
        dx, dy = self._door(ctx)
        r0, r1 = self._road_rows(ctx)

        # 1. the road: Chime Town's flagstones 12 x 8 in a half bond, kerbed where it meets the lawn
        wob = (fbm_grid(H, W, 20.0, seed=seed + 351, octaves=2) - 0.5) * 5.0
        ed = dist_in + wob
        row_id = ys // 8
        ox = np.where((row_id & 1) == 1, 6, 0)
        cx, cy = (xs + ox) % 12, ys % 8
        st_h = hash01_grid((xs + ox) // 12, row_id, seed + 353)
        stone = np.where(st_h < 0.12, IX["stone"], IX["mauve"]).astype(np.uint8)
        road = np.where((cx == 1) & (cy == 1), LIGHT_IX[stone], stone)
        road = np.where((cx == 0) | (cy == 0), IX["plum"], road)
        near_lawn = chamfer_dist(~ctx["m_ground"]) < 4.0
        kerb = near_lawn
        road = np.where(kerb & (ed < 3.2), IX["mauve"], road)
        road = np.where(kerb & (ed < 2.2), IX["stone"], road)
        road = np.where(kerb & (ed < 1.2), IX["night"], road)
        road = np.where(kerb & (ed < 0.4), grass, road)
        out = road

        # 2. the Belfry square: the tower's darker dressed flags, square 16 x 16 on a grid, each bevelled (lit top-left,
        #    shadowed bottom-right) so they read as floor, not as the masonry of the walls
        sq = mask & (ys < r0) & (ys >= dy)
        sx, sy = xs % 16, ys % 16
        sh = hash01_grid(xs // 16, ys // 16, seed + 361)
        flag = np.where(sh < 0.07, IX["plum"], IX["dusk"]).astype(np.uint8)
        flag = np.where(((sy == 1) & (sx >= 1) & (sx <= 14)) | ((sx == 1) & (sy >= 1) & (sy <= 14)), IX["mauve"], flag)
        flag = np.where(((sy == 15) & (sx >= 1)) | ((sx == 15) & (sy >= 1)), IX["night"], flag)
        flag = np.where((sx == 0) | (sy == 0), IX["void"], flag)
        flag = np.where((sx == 3) & (sy == 3) & (sh > 0.8), IX["mauve"], flag)
        flag = np.where(sq & near_lawn & (dist_in < 1.2), IX["void"], flag)   # the hedge's shadow line
        out = np.where(sq, flag, out)

        # 3. the processional: pale slabs 16 x 12 in a half bond between two bronze lines, threshold to road
        pr = mask & (np.abs(xs - dx + 0.5) < 16) & (ys >= dy) & (ys < r0)
        prow = (ys - dy) // 12
        pox = np.where((prow & 1) == 1, 8, 0)
        px_, py_ = (xs - dx + 16 + pox) % 16, (ys - dy) % 12
        ph = hash01_grid((xs - dx + 16 + pox) // 16, prow, seed + 367)
        slab = np.where(ph < 0.35, IX["stone"], IX["mauve"]).astype(np.uint8)
        slab = np.where((px_ == 1) & (py_ == 1), LIGHT_IX[slab], slab)
        slab = np.where((px_ == 0) | (py_ == 0), IX["plum"], slab)
        slab = np.where(np.abs(xs - dx + 0.5) > 14, IX["apricot"], slab)
        slab = np.where(np.abs(xs - dx + 0.5) > 15, IX["night"], slab)
        out = np.where(pr, slab, out)

        # 4. the stair beyond the door: treads 6 px climbing north into the dark
        st = mask & (ys < dy)
        ty = ys % 6
        depth = np.clip(ys / max(1.0, float(dy)), 0.0, 1.0)
        tread_lit = np.where(depth > 0.5, IX["mauve"], IX["dusk"])
        tread = np.where(ty == 0, np.where(depth > 0.5, IX["stone"], IX["mauve"]), np.where(ty <= 2, tread_lit, np.where(ty <= 4, IX["dusk"], IX["night"])))
        tread = np.where(np.abs(xs - dx + 0.5) > 15, IX["night"], tread)
        out = np.where(st, tread, out)

        buf[mask] = out[mask]

    # ------------------------------------------------------------------ the tower base and the balustrade
    def paint_post(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        m_wall = ctx["m_wall"]
        xs, ys = ctx["xs"], ctx["ys"]
        dx, dy = self._door(ctx)
        H, W = ctx["H"], ctx["W"]
        # lancet windows in the tower base, two each side of the door, dark (the Belfry is unlit)
        for ox in (-88, -56, 56, 88):
            lx = dx + ox
            y0, y1 = 10, 40
            win = (np.abs(xs - lx + 0.5) <= 3) & (ys >= y0) & (ys < y1)
            if not np.all(m_wall[win]):
                continue
            frame = win & ((np.abs(xs - lx + 0.5) > 2) | (ys == y0) | (ys == y0 + 1) & (np.abs(xs - lx + 0.5) > 1))
            glass = win & ~frame
            buf[frame] = IX["mauve"]
            buf[glass] = IX["void"]
            buf[win & (ys == y1 - 1)] = IX["stone"]                       # sill
            buf[glass & (ys == y0 + 3) & (xs == lx - 1)] = IX["dusk"]       # a cold glint on the glass
            mull = glass & (xs == lx) & (ys > y0 + 4)
            buf[mull] = IX["night"]
        # the south wall is a balustrade over the drop: balusters on its face, a rail on top
        r0, r1 = self._road_rows(ctx)
        south = m_wall & (ys >= r1 + 8)
        if np.any(south):
            top = int(ys[south].min())
            rail = south & (ys >= top) & (ys < top + 3)
            buf[rail] = np.where(ys[rail] == top, IX["stone"], IX["mauve"])
            bal_zone = south & (ys >= top + 3) & (ys < top + 12)
            bal = bal_zone & ((xs % 8) >= 2) & ((xs % 8) <= 4)
            buf[bal_zone] = IX["night"]
            buf[bal] = np.where((xs[bal] % 8) == 2, IX["stone"], IX["mauve"])
            buf[south & (ys == top + 12)] = IX["mauve"]
            buf[south & (ys == top + 13)] = IX["dusk"]
        _ = (H, W)


SPECS_FORECOURT: list[tuple[ThemeSpec, type[ThemePainter]]] = [
    (
        ThemeSpec(
            id="belfry_forecourt",
            name="The Belfry Forecourt",
            island=1,
            floor_style="cave_floor",
            floor_ramp=("pine", "teal", "jade"),
            floor_seam="pine",
            floor_bevel="jade",
            floor_accent_a="jade",
            floor_accent_b="teal",
            path_style="inlaid_strip",
            path_main="mauve",
            path_hi="stone",
            path_edge="night",
            path_trim="plum",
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
            seed=1919,
            organic_edges=False,
            prop_sheet="belfry_forecourt",
            door_sheet="island1_doors",
            special_tiles=(),
            default_decor=(),
            notes="1:belfry_forecourt only (review: docs/fullgame/level_qa/belfry_forecourt_review.md).",
        ),
        ForecourtPainter,
    ),
]
