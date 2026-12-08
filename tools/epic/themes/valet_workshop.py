"""The Valet's Workshop's ground (theme `valet_workshop`, room 1:manor_r5). Review: docs/fullgame/level_qa/manor_r5_review.md.

The Manor's walls (ManorPainter's wainscot), and a floor of its own, all from the room's tiles and toys:
- the workshop (the arena): an end-grain wood-block floor, 12 px blocks laid in staggered courses, plum with some dusk,
  dusk joints, a rare growth ring: a working floor, calm under the Valet's coral and ice tells;
- the kitchen passage (west, x < 80, below y 112): stone flags, the same as the house's service side;
- the dumbwaiter landing (north-west, x < 80, above y 112: the lift faces the foyer, west, D3_O2): an iron tread
  plate with brass studs in front of the cage;
- the east bay (x >= 400): the workshop's blocks;
- the mannequin's niche (north): a wine velvet dais with a gold edge;
- D4J: the great clock dial on the arena floor (valet_dial.py, centre (240, 160)): the fixed hub (r 0-28), a dark pit
  under the two turning rings the game draws (r 28-104), the fixed bezel with its XII (r 104-110), a dark joint where
  the bezel meets the blocks. The rings, wells, cogs and the great hand are drawn by the room's dial toy.
No decals: every mark is architecture or a trace of something the room uses.
"""
from __future__ import annotations

from typing import Any

import numpy as np

from .base import ThemeSpec
from .island_1_2 import ManorPainter
from .kit import IX, hash01_grid
from .valet_dial import DIAL_C, R_BEZ1, paint_static, polar


class ValetWorkshopPainter(ManorPainter):
    """1:manor_r5: the Clockwork Valet's workshop."""

    def paint_paths(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        return

    def _blocks(self, xs: np.ndarray, ys: np.ndarray, seed: int) -> np.ndarray:
        """End-grain blocks, 12 px, staggered courses: mostly plum, some dusk, dusk joints with a night corner; quiet,
        so the Valet's coral and ice tells read on it."""
        row = ys // 12
        sx = xs + np.where(row % 2 == 1, 6, 0)
        bx, fx, fy = sx // 12, sx % 12, ys % 12
        h = hash01_grid(bx, row, seed)
        out = np.where(h < 0.30, IX["dusk"], IX["plum"])
        ring = ((fx - 6) ** 2 + (fy - 6) ** 2 >= 6) & ((fx - 6) ** 2 + (fy - 6) ** 2 <= 9) & (h > 0.86) & (h < 0.92)
        out = np.where(ring, IX["dusk"], out)
        out = np.where((fy == 1) & (fx > 1) & (fx < 11) & (h > 0.55) & (h < 0.70), IX["wine"], out)
        out = np.where((fx == 0) | (fy == 0), IX["dusk"], out)
        out = np.where((fx == 0) & (fy == 0), IX["night"], out)
        return out

    def _flags(self, xs: np.ndarray, ys: np.ndarray, seed: int) -> np.ndarray:
        row = ys // 16
        sx = xs + np.where(row % 2 == 1, 12, 0)
        fx, fy = sx % 24, ys % 16
        h = hash01_grid(sx // 24, row, seed)
        out = np.where(h < 0.30, IX["plum"], IX["dusk"])
        out = np.where((fy == 1) & (fx > 1) & (fx < 22), IX["mauve"], out)
        out = np.where((fx == 0) | (fy == 0), IX["night"], out)
        return out

    def _plate(self, xs: np.ndarray, ys: np.ndarray) -> np.ndarray:
        """Iron tread plate: a dusk plate with raised night diamond ribs and a stone rivet at every other crossing."""
        out = np.full(xs.shape, IX["dusk"], dtype=np.int64)
        dia = ((xs + ys) % 12 == 0) | ((xs - ys) % 12 == 0)
        out = np.where(dia, IX["night"], out)
        out = np.where((xs % 24 == 0) & (ys % 24 == 0), IX["stone"], out)
        return out

    def paint_floor(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_ground"] | ctx["m_path"]
        if not np.any(mask):
            return
        xs, ys = ctx["xs"], ctx["ys"]
        seed = self.spec.seed
        out = self._blocks(xs, ys, seed)
        west = xs < 80
        out = np.where(west & (ys >= 112), self._flags(xs, ys, seed + 7), out)
        out = np.where(west & (ys < 112), self._plate(xs, ys), out)
        # threshold sills where the passage and the landing meet the workshop
        out = np.where((xs >= 78) & (xs < 80) & (ys >= 112), IX["stone"], out)
        out = np.where((xs >= 78) & (xs < 80) & (ys < 112), IX["mauve"], out)
        out = np.where((xs >= 80) & (xs < 82), IX["night"], out)
        # the mannequin's niche: a velvet dais
        niche = (ys < 48) & (xs >= 208) & (xs < 272)
        dais = niche & (ys >= 20) & (ys < 46) & (xs >= 212) & (xs < 268)
        out = np.where(niche, IX["night"], out)
        out = np.where(dais, IX["wine"], out)
        out = np.where(dais & ((ys == 20) | (xs == 212) | (xs == 267)), IX["gold"], out)
        out = np.where(dais & (ys == 45), IX["night"], out)
        # D4J: the dial (its fixed parts; the turning rings are the dial toy's)
        r, th, dx, dy = polar(xs.astype(np.float64), ys.astype(np.float64), DIAL_C[0], DIAL_C[1])
        names = np.full(xs.shape, None, dtype=object)
        paint_static(names, r, th, dx, dy)
        for nm in set(n for n in names.ravel() if n is not None):
            out = np.where(names == nm, IX[nm], out)
        out = np.where((r >= R_BEZ1) & (r < R_BEZ1 + 1.0), IX["night"], out)   # the joint into the blocks
        buf[mask] = out[mask]


SPECS_WORKSHOP: list[tuple[ThemeSpec, type]] = [
    (
        ThemeSpec(
            id="valet_workshop",
            name="The Valet's Workshop",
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
            seed=505,
            organic_edges=False,
            prop_sheet="manor_workshop",
            door_sheet="theme_manor_doors",
            notes="1:manor_r5 only (review: docs/fullgame/level_qa/manor_r5_review.md).",
        ),
        ValetWorkshopPainter,
    ),
]
