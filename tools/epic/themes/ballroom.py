"""The Grand Ballroom's ground (theme `manor_ballroom`, room 1:manor_r11).

Everything comes from the room's tiles and its interactables:
- the dance floor (the `.` tiles): a dark Versailles parquet in panels, calm enough that the Chandelier's coral and gold
  tells read on it, inside a border band with a brass fillet;
- the marquetry medallion under the ceiling rose (the Chandelier's `rose` prop): a compass star with two inlaid rings,
  the inner one at the reach of its swing on four chains, so the floor shows where it hangs and how far it reaches;
- the pillars' plinth stones (each `mb_pillar`): a square of marble set into the parquet;
- the gallery (the `,` rows below the floor): a marble chequer, two steps down to the dance floor, and a wine runner
  from the south doors to the steps;
- the terrace alcove (the `,` tiles above the floor): stone flags and the threshold of the terrace doors.
No decals: every mark is architecture.
"""
from __future__ import annotations

from typing import Any

import numpy as np

from .base import ThemePainter, ThemeSpec
from .kit import IX, hash01_grid


class BallroomPainter(ThemePainter):
    """1:manor_r11: the Bellmaker's ballroom."""

    @staticmethod
    def _items(ctx: dict[str, Any], kind: str) -> list[dict[str, Any]]:
        return [i for i in ctx.get("meta", {}).get("interactables", []) if str(i.get("kind", "")) == kind]

    @staticmethod
    def _rose(ctx: dict[str, Any]) -> tuple[int, int]:
        for e in ctx.get("meta", {}).get("enemies", []):
            if str(e.get("kind", "")) == "chandelier":
                r = (e.get("props") or {}).get("rose") or e.get("pos")
                return int(r[0]), int(r[1])
        return 272, 168

    def paint_paths(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        return  # the gallery and the alcove are painted with everything else in paint_floor

    def paint_floor(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        walk = ctx["m_ground"] | ctx["m_path"]
        if not np.any(walk):
            return
        xs, ys = ctx["xs"], ctx["ys"]
        seed = self.spec.seed
        dance = ctx["m_ground"]
        out = np.full(xs.shape, IX["dusk"], dtype=np.uint8)

        # ---- the dance floor: Versailles panels 32 x 32 (a square frame, a lattice of diagonals inside)
        if np.any(dance):
            rx, ry = self._rose(ctx)
            x0, y0 = rx - 16, ry - 16  # the panel grid is centred on the medallion
            px, py = (xs - x0) % 32, (ys - y0) % 32
            h = hash01_grid((xs - x0) // 32, (ys - y0) // 32, seed + 3)
            panel = np.where(h < 0.5, IX["plum"], IX["dusk"])
            frame = (px < 3) | (py < 3)
            par = np.where(frame, IX["dusk"], panel)
            # the frame's boards run along the panel edge; a seam every 8 px
            par = np.where(frame & (((px < 3) & (ys % 8 == 0)) | ((py < 3) & (xs % 8 == 0))), IX["night"], par)
            diag = ((px + py) % 8 == 0) | ((px - py) % 8 == 0)
            par = np.where(~frame & diag, IX["night"], par)
            par = np.where((px == 0) | (py == 0), IX["night"], par)
            # a lit board edge here and there (moonlight from the north windows)
            par = np.where(~frame & ((px + py) % 8 == 1) & (hash01_grid(xs // 4, ys // 4, seed + 5) > 0.82), IX["mauve"], par)
            # the border band: 8 px of night boards with a brass fillet inside it
            # distance to the floor's edge, by erosion (the walls' bays and the loft bite into it)
            bd = np.full(xs.shape, 99, dtype=np.int32)
            inner = dance.copy()
            for step in range(10):
                nxt = inner.copy()
                nxt[1:, :] &= inner[:-1, :]
                nxt[:-1, :] &= inner[1:, :]
                nxt[:, 1:] &= inner[:, :-1]
                nxt[:, :-1] &= inner[:, 1:]
                bd = np.where(inner & ~nxt, step, bd)
                inner = nxt
            par = np.where((bd < 8), np.where(xs % 6 == 0, IX["void"], IX["night"]), par)
            par = np.where(bd == 8, IX["gold"], par)
            par = np.where(bd == 9, IX["wine"], par)
            out = np.where(dance, par, out)

            # ---- the medallion under the ceiling rose
            r = np.sqrt((xs - rx + 0.5) ** 2 + (ys - ry + 0.5) ** 2)
            ang = np.arctan2(ys - ry + 0.5, xs - rx + 0.5)
            med = dance & (r < 66)
            # D10 CALMFLOOR: a quieter mottle under the Chandelier (plum in 30% of the cells, was 50%; cells stay 3 px)
            mfill = np.where(hash01_grid(xs // 3, ys // 3, seed + 9) < 0.3, IX["plum"], IX["dusk"])
            # inlaid rings in the floor's own dark woods (no coral, gold or apricot: those are the fight's tells, BOSS-9)
            mfill = np.where((r > 40) & (r < 44), IX["night"], mfill)
            mfill = np.where((r > 41) & (r < 43), IX["dusk"], mfill)
            # an eight-point star: its rays narrow with the radius
            k = np.abs(((ang / (np.pi / 4.0)) + 0.5) % 1.0 - 0.5)
            star = (r < 38) & (k * 34.0 < (38.0 - r) * 0.55)
            mfill = np.where(star, IX["plum"], mfill)
            mfill = np.where(star & (k * 34.0 >= (38.0 - r) * 0.55 - 1.0), IX["mauve"], mfill)
            mfill = np.where(r < 5, IX["mauve"], mfill)
            mfill = np.where((r >= 5) & (r < 6), IX["night"], mfill)
            # the reach ring (its swing on four chains) and the outer rim
            mfill = np.where((r >= 63) & (r < 64), IX["mauve"], mfill)
            mfill = np.where((r >= 64) & (r < 66), IX["night"], mfill)
            out = np.where(med, mfill, out)

            # ---- each pillar's plinth stone, set into the parquet
            for p in self._items(ctx, "mb_pillar"):
                ppx, ppy = (int(v) for v in p["pos"])
                sq = dance & (np.abs(xs - ppx) <= 11) & (ys >= ppy - 10) & (ys <= ppy + 6)
                stone = np.where((xs + ys) % 5 == 0, IX["dusk"], IX["mauve"])
                stone = np.where((np.abs(xs - ppx) == 11) | (ys == ppy - 10) | (ys == ppy + 6), IX["night"], stone)
                stone = np.where((ys == ppy - 9) & (np.abs(xs - ppx) < 11), IX["stone"], stone)
                out = np.where(sq, stone, out)

        # ---- the gallery and the terrace alcove (the `,` tiles): marble chequer, the steps, the runner
        gal = ctx["m_path"]
        if np.any(gal):
            che = np.where(((xs // 16) + (ys // 16)) % 2 == 0, IX["mauve"], IX["dusk"])
            che = np.where((xs % 16 == 0) | (ys % 16 == 0), IX["night"], che)
            che = np.where((che == IX["mauve"]) & (hash01_grid(xs // 4, ys // 4, seed + 13) > 0.97), IX["stone"], che)
            out = np.where(gal, che, out)
            dyy, dxx = np.nonzero(dance) if np.any(dance) else (np.array([0]), np.array([0]))
            floor_y1 = int(dyy.max()) + 1
            # two steps up from the dance floor into the gallery (nosing lit, riser dark)
            for s, yy in enumerate((floor_y1, floor_y1 + 6)):
                band = gal & (ys >= yy) & (ys < yy + 6)
                st = np.where(ys == yy, IX["cream" if s == 1 else "stone"], np.where(ys < yy + 3, IX["mauve"], IX["dusk"]))
                st = np.where(ys == yy + 5, IX["night"], st)
                out = np.where(band, st, out)
            # the runner: from the south doors up to the steps, wine with a gold edge
            for ex in ctx.get("meta", {}).get("exits", []):
                er = ex.get("rect") or [0, 0, 0, 0]
                if int(er[1]) < floor_y1:
                    continue
                cx = int(er[0]) + int(er[2]) // 2
                run = gal & (np.abs(xs - cx) <= 12) & (ys >= floor_y1 + 12)
                rr = np.where(np.abs(xs - cx) >= 11, IX["gold"], np.where(np.abs(xs - cx) >= 9, IX["night"], IX["wine"]))
                rr = np.where((np.abs(xs - cx) < 9) & ((ys + np.abs(xs - cx)) % 8 == 0), IX["plum"], rr)
                out = np.where(run, rr, out)
            # the terrace alcove: flags and the threshold
            alc = gal & (ys < (int(dyy.min()) if np.any(dance) else 0))
            flag = np.where(hash01_grid(xs // 12, ys // 8, seed + 17) < 0.5, IX["dusk"], IX["plum"])
            flag = np.where((xs % 12 == 0) | (ys % 8 == 0), IX["night"], flag)
            out = np.where(alc, flag, out)

        buf[walk] = out[walk]


SPECS_BALLROOM: list[tuple[ThemeSpec, type[ThemePainter]]] = [
    (
        ThemeSpec(
            id="manor_ballroom",
            name="The Grand Ballroom",
            island=1,
            floor_style="flagstone_crypt",
            floor_ramp=("night", "dusk", "plum"),
            floor_seam="night",
            floor_bevel="plum",
            floor_accent_a="wine",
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
            seed=1111,
            organic_edges=False,
            prop_sheet="manor_ballroom",
            notes="1:manor_r11 only (review: docs/fullgame/level_qa/manor_r11_review.md).",
        ),
        BallroomPainter,
    ),
]
