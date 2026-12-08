"""The Whispering Balustrade's ground (theme `verdict_balustrade`, room 1:manor_r9).

The landing at the head of the Manor's grand stair. Everything comes from the room's tiles and its interactables:
- the landing (`.`): polished stone slabs with small wine cabochons where four slabs meet; calm, so the portraits,
  cases and cords read on it. A velvet mat at the stair head;
- the trapdoor in front of every bell-pull (`mv_bellpull`, a 24 x 24 inset of boards in an iron frame, hinged on its
  north edge): identical at all three cords, so the floor warns that a pull is a risk without saying whose;
- the grand stair (`S`): oak treads stepping down south, the wine runner carried down the middle;
- the balustrade (`R`): a stone rail cap on turned balusters round the stairwell, newel posts at its ends; brass scored
  into the cap beside the `mv_rope_stub` (where the stolen clapper was hauled up over it);
- the stairwell (`O`): the foyer floor a storey below, dark, its rug far down, darkest under the landing;
- the vault passage behind the Steward's portrait (the `,` alcove in the north wall): dark steps up, hidden until the
  portrait swings.
No decals: every mark is architecture or the trace of something the room uses.
"""
from __future__ import annotations

from typing import Any

import numpy as np

from .base import ThemePainter, ThemeSpec
from .kit import IX, chamfer_dist, hash01_grid


class VerdictPainter(ThemePainter):
    """1:manor_r9: the stair landing where the verdict is given."""

    @staticmethod
    def _rect(xs: np.ndarray, ys: np.ndarray, x0: int, y0: int, x1: int, y1: int) -> np.ndarray:
        return (xs >= x0) & (xs < x1) & (ys >= y0) & (ys < y1)

    @staticmethod
    def _items(ctx: dict[str, Any], kind: str) -> list[dict[str, Any]]:
        return [i for i in ctx.get("meta", {}).get("interactables", []) if str(i.get("kind", "")) == kind]

    # ------------------------------------------------------------------ landing
    def _slabs(self, ctx: dict[str, Any]) -> np.ndarray:
        xs, ys = ctx["xs"], ctx["ys"]
        seed = self.spec.seed
        sx, sy = xs % 16, ys % 16
        h = hash01_grid(xs // 16, ys // 16, seed + 3)
        out = np.where(h < 0.16, IX["dusk"], IX["plum"]).astype(np.uint8)
        out = np.where((sy == 1) & (sx > 2) & (sx < 13) & (h > 0.70), IX["mauve"], out)     # a polished glint on some
        out = np.where((sx == 0) | (sy == 0), IX["night"], out)
        bx, by = xs % 32, ys % 32
        cd = np.minimum(bx, 32 - bx) + np.minimum(by, 32 - by)                              # to the nearest 32 px corner
        out = np.where(cd <= 2, IX["wine"], out)
        out = np.where(cd == 0, IX["gold"], out)
        return out

    def paint_floor(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_ground"]
        if not np.any(mask):
            return
        xs, ys = ctx["xs"], ctx["ys"]
        out = self._slabs(ctx)
        # a velvet mat at the stair head, where the stair's runner arrives (rounded, gold line, coral band)
        for s in self._stair_cols(ctx):
            x0, x1 = s
            mat = self._rect(xs, ys, x0 - 4, 116, x1 + 4, 144)
            d = chamfer_dist(mat)
            m = np.full(xs.shape, IX["wine"], dtype=np.uint8)
            m = np.where(d < 4.0, IX["coral"], m)
            m = np.where(d < 3.0, IX["wine"], m)
            m = np.where(d < 2.0, IX["gold"], m)
            m = np.where(d < 1.0, IX["night"], m)
            out = np.where(mat, m, out)
        self._paint_trapdoors(out, ctx)
        buf[mask] = out[mask]

    def _stair_cols(self, ctx: dict[str, Any]) -> list[tuple[int, int]]:
        m = ctx["m_stairs"]
        if not np.any(m):
            return []
        cols = np.where(m.any(axis=0))[0]
        return [(int(cols.min()), int(cols.max()) + 1)]

    def _paint_trapdoors(self, out: np.ndarray, ctx: dict[str, Any]) -> None:
        xs, ys = ctx["xs"], ctx["ys"]
        for b in self._items(ctx, "mv_bellpull"):
            bx, by = (int(v) for v in b["pos"])
            x0, y0 = bx - 12, by + 2
            td = self._rect(xs, ys, x0, y0, x0 + 24, y0 + 24)
            lx, ly = xs - x0, ys - y0
            # a hinged hatch let into the slab floor (compete WP5b, MNR-8: the old flush boards read as floor tiles or
            # cabinets): oak planks with lit left edges and dark seams, sunk in a void recess with an iron frame
            # (shadow inside the top/left lip, a lit lip bottom/right), brass hinge pins on the north edge and a black
            # gap along the free edge, so "this floor opens" reads before the cord is pulled
            boards = np.where(hash01_grid((xs - x0) // 6, ys // 32, self.spec.seed + 11) < 0.35, IX["dusk"], IX["plum"])
            boards = np.where(((lx % 6) == 1) & (ly > 2) & (ly < 21), IX["mauve"], boards)              # plank lit edge
            boards = np.where(((lx % 6) == 0) & (lx > 0), IX["night"], boards)                          # plank seams
            boards = np.where((lx == 2) | (lx == 21) | (ly == 2), IX["dusk"], boards)                   # inner frame
            boards = np.where((ly == 1) | (lx == 1), IX["night"], boards)                               # lip shadow
            boards = np.where(((ly == 22) | (lx == 22)) & (lx > 1) & (ly > 1), IX["mauve"], boards)     # lit lip
            edge = (ly == 0) | (ly == 23) | (lx == 0) | (lx == 23)
            boards = np.where(edge, IX["void"], boards)                                                 # the recess
            for hx in (5, 16):                                                               # hinge straps + pins
                boards = np.where((ly >= 2) & (ly <= 4) & (lx >= hx) & (lx < hx + 4), IX["night"], boards)
                boards = np.where((ly == 3) & (lx >= hx + 1) & (lx < hx + 3), IX["gold"], boards)
            boards = np.where((ly == 21) & (lx > 2) & (lx < 21), IX["void"], boards)           # the gap at the free edge
            out[:] = np.where(td, boards, out)

    # ------------------------------------------------------------------ exits and the vault passage
    def paint_paths(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_path"]
        if not np.any(mask):
            return
        xs, ys = ctx["xs"], ctx["ys"]
        out = self._slabs(ctx)
        # the Steward's passage (the path cut into the north wall): dark steps rising north, hidden behind his portrait
        north = ys < 32
        st = np.where((ys % 6) == 0, IX["dusk"], np.where((ys % 6) == 1, IX["night"], IX["void"]))
        st = np.where(north & ((xs % 32) < 2), IX["night"], st)
        out = np.where(north, st, out)
        buf[mask] = out[mask]

    # ------------------------------------------------------------------ stair and balustrade
    def paint_special_floors(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        super().paint_special_floors(buf, ctx)
        xs, ys = ctx["xs"], ctx["ys"]
        if np.any(ctx["m_stairs"]):
            m = ctx["m_stairs"]
            st = ys % 6
            out = np.full(buf.shape, IX["plum"], dtype=np.uint8)
            out = np.where(st == 0, IX["mauve"], out)
            out = np.where(st >= 4, IX["dusk"], out)
            out = np.where(st == 5, IX["night"], out)
            for (x0, x1) in self._stair_cols(ctx):
                run = (xs >= x0 + 4) & (xs < x1 - 4)
                rout = np.where(st == 0, IX["rose"], np.where(st >= 4, IX["plum"], IX["wine"]))
                rout = np.where((xs == x0 + 4) | (xs == x1 - 5), IX["gold"], rout)
                out = np.where(run, rout, out)
                # brass stair rods holding the runner at every third tread
                out = np.where(run & (st == 1) & (((ys // 6) % 3) == 0), IX["gold"], out)
            out = np.where(ys >= ctx["H"] - 6, np.where(out == IX["night"], IX["void"], IX["night"]), out)  # into the dark
            buf[m] = out[m]
        if np.any(ctx["m_rail"]):
            self._paint_balustrade(buf, ctx)

    def _paint_balustrade(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        m = ctx["m_rail"]
        xs, ys, lx, ly = ctx["xs"], ctx["ys"], ctx["lx"], ctx["ly"]
        grid = ctx["grid"]
        ts = ctx["ts"]
        h_t, w_t = ctx["h_t"], ctx["w_t"]

        def tile(tx: int, ty: int) -> str:
            return grid[ty][tx] if 0 <= ty < h_t and 0 <= tx < w_t else "wall"

        out = self._slabs(ctx)                                     # landing behind the cap
        tx, ty = xs // ts, ys // ts
        # horizontal runs (a rail tile with landing to its north): cap at ly 5..8, balusters 9..15 over the well
        horiz = np.zeros(xs.shape, dtype=bool)
        vert = np.zeros(xs.shape, dtype=bool)
        for y in range(h_t):
            for x in range(w_t):
                if grid[y][x] != "rail":
                    continue
                sel = (tx == x) & (ty == y)
                if tile(x, y - 1) not in ("rail", "pit"):
                    horiz |= sel
                else:
                    vert |= sel
        well = np.where(((ys // 2) % 2) == 0, IX["night"], IX["void"])
        h_out = np.where(ly < 5, out, well)
        h_out = np.where((ly >= 9) & ((xs % 4) == 1), IX["mauve"], h_out)                # turned balusters
        h_out = np.where((ly >= 9) & ((xs % 4) == 2), IX["dusk"], h_out)
        h_out = np.where((ly >= 9) & ((xs % 4) == 1) & (ly % 3 == 0), IX["stone"], h_out)
        h_out = np.where(ly == 5, IX["cream"], h_out)                                    # the cap, lit from the candles
        h_out = np.where((ly == 6) | (ly == 7), IX["stone"], h_out)
        h_out = np.where(ly == 8, IX["mauve"], h_out)
        h_out = np.where(ly == 4, IX["night"], h_out)                                    # its shadow on the landing
        # vertical runs beside the stair: the cap seen from above (lx 5..9), balusters as dots either side
        v_out = np.where(((ys // 2) % 2) == 0, IX["night"], IX["void"])
        v_out = np.where((lx >= 5) & (lx <= 9), IX["stone"], v_out)
        v_out = np.where(lx == 5, IX["cream"], v_out)
        v_out = np.where(lx == 9, IX["mauve"], v_out)
        v_out = np.where(((lx == 4) | (lx == 10)) & ((ys % 4) == 0), IX["dusk"], v_out)
        res = np.where(horiz, h_out, np.where(vert, v_out, out))
        # newel posts: where a rail meets the stair or a wall, a square block with a gilt finial
        for y in range(h_t):
            for x in range(w_t):
                if grid[y][x] != "rail":
                    continue
                ends = [tile(x - 1, y), tile(x + 1, y)] if tile(x, y - 1) not in ("rail", "pit") else []
                if not (any(e in ("stairs", "ground", "wall") for e in ends) or (tile(x, y + 1) == "rail" and tile(x, y - 1) not in ("rail", "pit"))):
                    continue
                cx, cy = x * ts + 8, y * ts + 7
                post = self._rect(xs, ys, cx - 4, cy - 4, cx + 4, cy + 5)
                p = np.full(xs.shape, IX["mauve"], dtype=np.uint8)
                p = np.where((xs == cx - 4) | (ys == cy - 4), IX["cream"], p)
                p = np.where((xs == cx + 3) | (ys == cy + 4), IX["dusk"], p)
                p = np.where(self._rect(xs, ys, cx - 1, cy - 1, cx + 1, cy + 1), IX["gold"], p)
                res = np.where(post, p, res)
        # brass scored into the cap beside the cut rope, where the clapper went over the rail
        for r in self._items(ctx, "mv_rope_stub"):
            rx, ry = (int(v) for v in r["pos"])
            # gouges along the cap, deepest by the newel and thinning out: short scratches, gold over apricot
            for i in range(7):
                gx = rx + 6 + int(hash01_grid(np.array([i]), np.array([3]), self.spec.seed + 23)[0] * 30)
                gy = ry - 1 - (i % 3)
                ln = 3 + int(hash01_grid(np.array([i]), np.array([5]), self.spec.seed + 29)[0] * 6)
                sel = horiz & (ys == gy) & (xs >= gx) & (xs < gx + ln)
                res = np.where(sel, IX["gold"] if i % 2 == 0 else IX["apricot"], res)
        buf[m] = res[m]

    # ------------------------------------------------------------------ the stairwell
    def paint_pit(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_pit"]
        if not np.any(mask):
            return
        xs, ys, ly = ctx["xs"], ctx["ys"], ctx["ly"]
        # the foyer floor a storey below: the same slabs at half size, sunk into the dark, a dim rug far down
        fx, fy = xs // 2, ys // 2
        sx, sy = fx % 16, fy % 16
        far = np.where((sx == 0) | (sy == 0), IX["void"], IX["night"])
        far = np.where((np.minimum(sx, 16 - sx) + np.minimum(sy, 16 - sy)) <= 2, IX["dusk"], far)
        out = far.astype(np.uint8)
        rug = (ys >= 168) & (ys < 208)
        out = np.where(rug & ((ys == 168) | (ys == 207)), IX["plum"], out)
        out = np.where(rug & (ys > 168) & (ys < 207), np.where(((xs + ys) % 4) == 0, IX["wine"], IX["plum"]), out)
        dist_n = chamfer_dist(mask)
        out = np.where((dist_n < 12.0) & ((xs + ys) % 2 == 0), IX["void"], out)
        out = np.where(dist_n < 6.0, IX["void"], out)
        # the landing's drop face under the rail along the north edge
        drop_n = ctx["n_up_land"] & (ly < 6)
        out = np.where(drop_n & (ly < 3), IX["dusk"], out)
        out = np.where(drop_n & (ly >= 3), IX["night"], out)
        buf[mask] = out[mask]


SPECS_VERDICT: list[tuple[ThemeSpec, type[ThemePainter]]] = [
    (
        ThemeSpec(
            id="verdict_balustrade",
            name="The Whispering Balustrade",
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
            seed=909,
            organic_edges=False,
            prop_sheet="manor_verdict",
            door_sheet="theme_verdict_balustrade_doors",
            notes="1:manor_r9 only (review: docs/fullgame/level_qa/manor_r9_review.md).",
        ),
        VerdictPainter,
    ),
]
