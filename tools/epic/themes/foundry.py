"""The Sunken Foundry's ground (theme `sunken_foundry`, room 1:cliff_foundry).

Everything comes from the room's tiles and its interactables, so moving a cart's rail or the cope in the JSON moves the
painted rail and pit with it:
- the stair from the Glasshouse cliff (the `,` column above the landing): stone treads stepping down;
- the stair-head landing and the cooling yard: large calm flags, so the Curfew Keeper and its coral tells read on them;
- the cart road along the cliff (the `,` rows): granite setts between a kerb (where the Keeper's rope runs) and a gutter;
- the casting hall: packed moulding sand inside a firebrick border, the casting pit round the cope (a coped rim, a dark
  sunken floor, bronze splashes, the iron cradle where the Dawn rail ends), soot fanned out under the furnace;
- every `cf_bell_cart`'s rail: two iron rails on sleepers along its polyline, a turntable where it turns, buffer stops.
No decals: every mark is architecture or the trace of something the room uses.
"""
from __future__ import annotations

from typing import Any

import numpy as np

from .base import ThemePainter, ThemeSpec
from .kit import IX, hash01_grid


class FoundryPainter(ThemePainter):
    """1:cliff_foundry: a bell foundry cut into Bell Isle's south cliff."""

    # ------------------------------------------------------------------ helpers
    @staticmethod
    def _rect(xs: np.ndarray, ys: np.ndarray, x0: int, y0: int, x1: int, y1: int) -> np.ndarray:
        return (xs >= x0) & (xs < x1) & (ys >= y0) & (ys < y1)

    @staticmethod
    def _items(ctx: dict[str, Any], kind: str) -> list[dict[str, Any]]:
        return [i for i in ctx.get("meta", {}).get("interactables", []) if str(i.get("kind", "")) == kind]

    def _flags(self, xs: np.ndarray, ys: np.ndarray, fw: int, fh: int, seed: int, base: str = "dusk") -> np.ndarray:
        """Staggered flagstones fw x fh: base stone, a few plum stones, night joints, a lit top edge on some."""
        row = ys // fh
        sx = xs + np.where(row % 2 == 1, fw // 2, 0)
        fx, fy = sx % fw, ys % fh
        h = hash01_grid(sx // fw, row, seed)
        out = np.where(h < 0.12, IX["plum"], IX[base])
        out = np.where((fy == 1) & (fx > 1) & (fx < fw - 2) & (h > 0.70), IX["plum"], out)
        out = np.where((h > 0.93) & (fy == 1) & (fx > 2) & (fx < fw - 3), IX["mauve"], out)
        out = np.where((fx == 0) | (fy == 0), IX["night"], out)
        return out

    # ------------------------------------------------------------------ floor
    def paint_paths(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        return  # the road and the stair are painted with everything else in paint_floor

    def paint_floor(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        walk = ctx["m_ground"] | ctx["m_path"]
        if not np.any(walk):
            return
        xs, ys = ctx["xs"], ctx["ys"]
        seed = self.spec.seed
        out = np.full(xs.shape, IX["dusk"], dtype=np.uint8)

        # landing and yard (rows 3-12): big calm flags; the landing a size smaller and a shade lighter
        yard = ys < 208
        out = np.where(yard, self._flags(xs, ys, 24, 16, seed + 3), out)
        landing = (ys >= 48) & (ys < 128) & (xs >= 192) & (xs < 432)
        out = np.where(landing, self._flags(xs, ys, 16, 16, seed + 5, base="dusk"), out)

        # the stair down from the Glasshouse cliff: treads 6 px, lit nosing, a riser and its shadow
        stair = ys < 48
        sy = ys % 6
        tread = np.where(sy == 0, IX["stone"], np.where(sy <= 2, IX["mauve"], np.where(sy <= 4, IX["dusk"], IX["night"])))
        tread = np.where((xs % 32 == 0) | (xs % 32 == 31), IX["night"], tread)
        out = np.where(stair, tread, out)

        # the cart road (rows 13-14): granite setts, a kerb on the yard side, a gutter at the parapet
        road = (ys >= 208) & (ys < 240)
        srow = (ys - 208) // 6
        ssx = xs + np.where(srow % 2 == 1, 4, 0)
        sh = hash01_grid(ssx // 8, srow, seed + 11)
        sett = np.where(sh < 0.35, IX["dusk"], IX["plum"])
        sett = np.where(((ys - 208) % 6 == 1) & (sh > 0.55), IX["mauve"], sett)
        sett = np.where((ssx % 8 == 0) | ((ys - 208) % 6 == 0), IX["night"], sett)
        sett = np.where(ys == 208, IX["mauve"], sett)               # kerb top
        sett = np.where(ys == 209, IX["dusk"], sett)
        sett = np.where(ys == 210, IX["night"], sett)
        sett = np.where(ys >= 237, IX["night"], sett)              # gutter
        sett = np.where((ys == 237) & (xs % 12 < 2), IX["dusk"], sett)
        out = np.where(road, sett, out)

        # the passage through the hall's north wall: firebrick threshold
        passage = self._rect(xs, ys, 384, 240, 432, 272)
        brick = np.where(((ys - 240) % 4 == 0) | (((xs + np.where(((ys - 240) // 4) % 2 == 1, 4, 0)) % 8) == 0), IX["night"], IX["wine"])
        brick = np.where((brick == IX["wine"]) & (hash01_grid(xs // 8, ys // 4, seed + 13) < 0.3), IX["plum"], brick)
        out = np.where(passage, brick, out)

        # the casting hall: moulding sand (plum, a few dusk grains) inside an 8 px firebrick border
        hall = ys >= 272
        g = hash01_grid(xs // 2, ys // 2, seed + 17)
        sand = np.where(g < 0.035, IX["dusk"], IX["plum"])
        hx0, hx1, hy0, hy1 = 128, 480, 272, 384
        border = hall & ((xs < hx0 + 8) | (xs >= hx1 - 8) | (ys >= hy1 - 8))
        bb = np.where(((ys % 4) == 0) | (((xs + np.where((ys // 4) % 2 == 1, 4, 0)) % 8) == 0), IX["night"], IX["wine"])
        bb = np.where((bb == IX["wine"]) & (hash01_grid(xs // 8, ys // 4, seed + 19) < 0.35), IX["plum"], bb)
        hall_out = np.where(border, bb, sand)
        inner_edge = hall & ~border & ((xs == hx0 + 8) | (xs == hx1 - 9) | (ys == hy1 - 9))
        hall_out = np.where(inner_edge, IX["dusk"], hall_out)
        out = np.where(hall, hall_out, out)

        # soot fanned out under the furnace's firebox (cold ash: dusk and night, densest at the mouth)
        for f in self._items(ctx, "cf_furnace"):
            fx, fy = (int(v) for v in f["pos"])
            fw = int((f.get("props", {}).get("size") or [48, 24])[0])
            base_y = fy + 12
            d = np.abs(xs - fx) * 0.6 + np.abs(ys - base_y) * 1.4
            ash = hall & (ys >= base_y) & (d < 20)
            out = np.where(ash & (hash01_grid(xs, ys, seed + 23) < 0.55 - d * 0.02), IX["dusk"], out)
            out = np.where(ash & (d < 9) & (hash01_grid(xs, ys, seed + 29) < 0.5), IX["night"], out)
            _ = fw

        self._paint_pit(out, ctx)
        self._paint_rails(out, ctx)
        buf[walk] = out[walk]

    # ------------------------------------------------------------------ the casting pit
    def _paint_pit(self, out: np.ndarray, ctx: dict[str, Any]) -> None:
        xs, ys = ctx["xs"], ctx["ys"]
        seed = self.spec.seed
        for c in self._items(ctx, "cf_clay"):
            if str(c.get("props", {}).get("look", "")) != "cope":
                continue
            cx, cy = (int(v) for v in c["pos"])
            r = np.sqrt((xs - cx + 0.5) ** 2 + (ys - cy + 0.5) ** 2)
            floor_ok = ys >= 272
            rim = floor_ok & (r >= 18) & (r < 22)
            lit = (xs - cx) + (ys - cy) < -6
            out[:] = np.where(rim, np.where(lit, IX["stone"], IX["mauve"]), out)
            out[:] = np.where(floor_ok & (r >= 21) & (r < 22), IX["night"], out)
            out[:] = np.where(floor_ok & (r >= 18) & (r < 19) & ~lit, IX["dusk"], out)
            pit = floor_ok & (r < 18)
            pf = np.where((r >= 15) & ((ys - cy) < 0), IX["dusk"], IX["night"])   # the north inner wall catches a little light
            out[:] = np.where(pit, pf, out)
            # bronze splashes on the rim and just outside it, from old pours
            for i in range(9):
                a = hash01_grid(np.array([i]), np.array([1]), seed + 31)[0] * 6.283
                rr = 19.5 + hash01_grid(np.array([i]), np.array([2]), seed + 37)[0] * 6.0
                px, py = int(round(cx + np.cos(a) * rr)), int(round(cy + np.sin(a) * rr))
                if py < 274:
                    continue
                sel = (xs == px) & (ys == py)
                out[:] = np.where(sel, IX["gold"] if i % 3 == 0 else IX["apricot"], out)
                out[:] = np.where((xs == px + 1) & (ys == py), IX["apricot"] if i % 3 == 0 else IX["coral"], out)
            # the iron cradle the bell cart's castors drop into: a saddle across the pit's centre
            sad = self._rect(xs, ys, cx - 9, cy + 3, cx + 9, cy + 8)
            out[:] = np.where(sad, IX["dusk"], out)
            out[:] = np.where(self._rect(xs, ys, cx - 9, cy + 3, cx + 9, cy + 4), IX["mauve"], out)
            out[:] = np.where(self._rect(xs, ys, cx - 9, cy + 7, cx + 9, cy + 8), IX["void"], out)
            for sx in (cx - 6, cx + 5):
                out[:] = np.where(self._rect(xs, ys, sx, cy + 4, sx + 2, cy + 7), IX["night"], out)

    # ------------------------------------------------------------------ the cart rails
    def _paint_rails(self, out: np.ndarray, ctx: dict[str, Any]) -> None:
        xs, ys = ctx["xs"], ctx["ys"]
        for cart in self._items(ctx, "cf_bell_cart"):
            pts = [(int(p[0]), int(p[1])) for p in cart.get("props", {}).get("rail", [])]
            if len(pts) < 2:
                continue
            in_hall = ys >= 272
            rail_c = np.where(in_hall, IX["mauve"], IX["stone"])
            # sleepers first, rails over them
            for (a, b) in zip(pts[:-1], pts[1:]):
                horiz = a[1] == b[1]
                if horiz:
                    x0, x1 = min(a[0], b[0]) - 7, max(a[0], b[0]) + 8
                    y = a[1]
                    seg = (xs >= x0) & (xs < x1)
                    sl = seg & (((xs - x0) % 6) < 2) & (ys >= y + 1) & (ys <= y + 7)
                    out[:] = np.where(sl, IX["night"], out)
                    for oy in (y + 2, y + 6):
                        out[:] = np.where(seg & (ys == oy), rail_c, out)
                        out[:] = np.where(seg & (ys == oy + 1), IX["void"], out)
                else:
                    y0, y1 = min(a[1], b[1]) - 7, max(a[1], b[1]) + 8
                    x = a[0]
                    seg = (ys >= y0) & (ys < y1)
                    sl = seg & (((ys - y0) % 6) < 2) & (xs >= x - 6) & (xs <= x + 5)
                    out[:] = np.where(sl, IX["night"], out)
                    for ox in (x - 4, x + 3):
                        out[:] = np.where(seg & (xs == ox), rail_c, out)
                        out[:] = np.where(seg & (xs == ox + 1), IX["void"], out)
            # a turntable wherever the rail turns
            for (a, p, b) in zip(pts[:-2], pts[1:-1], pts[2:]):
                if (a[0] == p[0]) == (p[0] == b[0]):
                    continue
                r = np.sqrt((xs - p[0] + 0.5) ** 2 + (ys - p[1] - 4 + 0.5) ** 2)
                out[:] = np.where(r < 11, IX["dusk"], out)
                out[:] = np.where((r >= 9.5) & (r < 11), IX["mauve"], out)
                out[:] = np.where((r >= 10.5) & (r < 11.5), IX["night"], out)
                out[:] = np.where(r < 2, IX["night"], out)
                for oy in (p[1] + 2, p[1] + 6):
                    out[:] = np.where((r < 9.5) & (ys == oy), IX["stone"], out)
                for ox in (p[0] - 4, p[0] + 3):
                    out[:] = np.where((r < 9.5) & (xs == ox), IX["stone"], out)
            # buffer stops at both ends (a timber block across the rails), skipped where a cradle ends the rail
            ends = [(pts[0], pts[1]), (pts[-1], pts[-2])]
            home = cart.get("props", {}).get("home")
            for (e, nxt) in ends:
                if home is not None and [int(home[0]), int(home[1])] == [e[0], e[1]]:
                    continue
                dx, dy = np.sign(e[0] - nxt[0]), np.sign(e[1] - nxt[1])
                bx, by = e[0] + dx * 10, e[1] + 4 + dy * 10
                blk = (np.abs(xs - bx) <= (1 if dx else 6)) & (np.abs(ys - by) <= (6 if dx else 1))
                out[:] = np.where(blk, IX["wine"], out)
                out[:] = np.where(blk & ((xs == bx - (1 if dx else 6)) | (ys == by - (6 if dx else 1))), IX["coral"], out)


SPECS_FOUNDRY: list[tuple[ThemeSpec, type[ThemePainter]]] = [
    (
        ThemeSpec(
            id="sunken_foundry",
            name="The Sunken Foundry",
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
            seed=1717,
            organic_edges=False,
            prop_sheet="foundry",
            notes="1:cliff_foundry only (review: docs/fullgame/level_qa/cliff_foundry_review.md).",
        ),
        FoundryPainter,
    ),
]
