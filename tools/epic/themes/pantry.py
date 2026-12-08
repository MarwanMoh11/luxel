"""The Pantry Safe's ground (theme `manor_pantry`, room 1:manor_r3).

The Manor's walls and materials (ManorPainter: wainscot, plum/wine/dusk woods, gold for brass), with the room's own floors:
- the butler's pantry (the aisle under the cupboard wall, rows 5-7 west of the end wall) and the passage from the
  banquet hall's pantry bay (rows 5-7 east of it): the servants' quarry tiles carried on from manor_r2, calm so the
  portrait's gaze reads on them; worn paler on the butler's daily walk from the safe to the lamp hook;
- the servants' passage behind the cupboard wall (rows 1-4): scrubbed stone setts in a running bond, a kerb of lighter
  stone at the turns, so the walk round reads as a back corridor, not a room;
- the coal chute (the shaft from the pantry's west end down under the house): oak slats running down the slope between
  two rails, darkening as it falls, a lip at its head where the one-way flap hangs; at its foot the coal run turns EAST
  under the banquet hall to the foyer (D3_O2: the way to the foyer leaves by the wall that faces it): dark boards laid
  across the run between two iron rails;
- stone sills at the exits.
No decals: every mark is architecture or the trace of use.
"""
from __future__ import annotations

from typing import Any

import numpy as np

from .base import ThemePainter, ThemeSpec
from .island_1_2 import SPECS_1_2, ManorPainter
from .kit import IX, hash01_grid

PANTRY = (16, 80, 256, 128)        # the aisle + the nook (rows 5-7, x 1-15)
PASSAGE_E = (272, 80, 448, 128)    # from the banquet hall's pantry bay to the passage stair
SERVANTS = (16, 16, 352, 80)       # rows 1-4: the servants' passage and its two turns
CHUTE = (16, 128, 48, 240)         # the coal chute (x 1-2, rows 8-14)
RUN = (16, 240, 448, 272)          # the coal run east to the foyer (rows 15-16)
WORN = (56, 88, 256, 112)          # the butler's walk: safe -> lamp hook


def _in(xs: np.ndarray, ys: np.ndarray, r: tuple[int, int, int, int]) -> np.ndarray:
    return (xs >= r[0]) & (xs < r[2]) & (ys >= r[1]) & (ys < r[3])


class ManorPantryPainter(ManorPainter):
    """1:manor_r3: the butler's pantry, the servants' passage behind it, and the coal chute to the foyer."""

    def _quarry(self, xs: np.ndarray, ys: np.ndarray, seed: int) -> np.ndarray:
        """Quarry tiles 8 x 8 (as manor_r2's servants' passage): wine and plum, night grout, paler on the worn walk."""
        """Calm: mostly plum, a scattering of wine tiles, dusk grout; a lit top edge on a few."""
        h = hash01_grid(xs // 8, ys // 8, seed + 37)
        out = np.where(h < 0.16, IX["wine"], IX["plum"])
        worn = _in(xs, ys, WORN)
        out = np.where(worn & (h < 0.16), IX["plum"], out)
        out = np.where(worn & (h > 0.94), IX["mauve"], out)
        out = np.where(((ys % 8) == 1) & ((xs % 8) > 0) & (h > 0.82), IX["wine"], out)
        out = np.where(((xs % 8) == 0) | ((ys % 8) == 0), IX["dusk"], out)
        return out

    def _setts(self, xs: np.ndarray, ys: np.ndarray, seed: int) -> np.ndarray:
        """Scrubbed stone setts 12 x 6 in a running bond: dusk, a few mauve, night joints, a lit top edge on some."""
        row = ys // 6
        sx = xs + np.where(row % 2 == 1, 6, 0)
        fx, fy = sx % 12, ys % 6
        h = hash01_grid(sx // 12, row, seed + 53)
        out = np.where(h < 0.18, IX["mauve"], IX["dusk"])
        out = np.where((fy == 1) & (fx > 1) & (fx < 10) & (h > 0.66), IX["mauve"], out)
        out = np.where((fx == 0) | (fy == 0), IX["night"], out)
        return out

    def _chute(self, xs: np.ndarray, ys: np.ndarray) -> np.ndarray:
        """Oak slats down the slope between two rails; darker as it falls; the head lip at y 128-131."""
        x0, y0, x1, y1 = CHUTE
        out = np.where(((ys - y0) % 6) < 4, IX["plum"], IX["dusk"])
        out = np.where(((ys - y0) % 6) == 0, IX["wine"], out)
        deep = ys >= 200
        out = np.where(deep & (((ys - y0) % 6) < 4), IX["dusk"], out)
        out = np.where(deep & (((ys - y0) % 6) == 0), IX["plum"], out)
        rail = (xs == 16) | (xs == 17) | (xs == 46) | (xs == 47)
        rail = rail & (ys < 240)
        out = np.where(rail, IX["night"], out)
        out = np.where(((xs == 18) | (xs == 45)) & (ys < 240), IX["mauve"], out)
        out = np.where((ys >= 128) & (ys < 131), IX["stone"], out)       # the chute's head lip
        out = np.where(ys == 131, IX["night"], out)
        return out

    def _run(self, xs: np.ndarray, ys: np.ndarray) -> np.ndarray:
        """The coal run: dark boards laid across it (every 6 px along x), an iron rail along each side, coal dust
        thinning toward the foyer end."""
        x0, y0, x1, y1 = RUN
        out = np.where(((xs - x0) % 6) < 4, IX["dusk"], IX["night"])
        out = np.where(((xs - x0) % 6) == 0, IX["plum"], out)
        rail = (ys == y0 + 6) | (ys == y1 - 7)
        out = np.where(rail, IX["night"], out)
        out = np.where((ys == y0 + 5) | (ys == y1 - 8), IX["mauve"], out)
        dust = (hash01_grid(xs // 2, ys // 2, 311) < (0.10 - 0.09 * (xs - x0) / float(x1 - x0))) & ~rail
        out = np.where(dust, IX["void"], out)
        return out

    def paint_floor(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        if self._rid(ctx) != "manor_r3":
            return super().paint_floor(buf, ctx)
        mask = ctx["m_ground"] | ctx["m_path"]
        if not np.any(mask):
            return
        xs, ys = ctx["xs"], ctx["ys"]
        seed = self.spec.seed
        out = self._setts(xs, ys, seed)
        out = np.where(_in(xs, ys, PANTRY) | _in(xs, ys, PASSAGE_E), self._quarry(xs, ys, seed), out)
        out = np.where(_in(xs, ys, CHUTE), self._chute(xs, ys), out)
        out = np.where(_in(xs, ys, RUN), self._run(xs, ys), out)
        # stone sills under the exits: the east door and the coal run's mouth
        for r in ((432, 80, 448, 128), (432, 240, 448, 272)):
            sm = _in(xs, ys, r)
            sill = np.where(((ys - r[1]) % 16) == 0, IX["night"], IX["mauve"])
            sill = np.where(((ys - r[1]) % 16) == 1, IX["stone"], sill)
            out = np.where(sm, sill, out)
        buf[mask] = out[mask]

    def paint_paths(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        if self._rid(ctx) != "manor_r3":
            return super().paint_paths(buf, ctx)
        return  # the exits' ',' tiles are painted as sills in paint_floor

    def paint_post(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        if self._rid(ctx) != "manor_r3":
            return super().paint_post(buf, ctx)
        xs, ys = ctx["xs"], ctx["ys"]
        # the cupboard wall's face over the pantry (wall rows 3-4, x 48-256): oak panelling, not stone: a cornice, tall
        # boards above a gilt dado rail, raised panels below it, a night skirting at the floor
        face = _in(xs, ys, (48, 48, 256, 80)) & ctx["m_wall"]
        if np.any(face):
            ly = ys - 48
            lx = xs - 48
            out = np.full(xs.shape, IX["plum"], dtype=np.uint8)
            out = np.where((lx % 8) == 0, IX["dusk"], out)                       # board joints
            out = np.where(((lx % 8) == 1) & (ly < 14), IX["wine"], out)          # lit board edge
            out = np.where(ly <= 1, IX["night"], out)                             # cornice
            out = np.where(ly == 2, IX["wine"], out)
            out = np.where((ly >= 14) & (ly <= 15), IX["gold"], out)              # dado rail
            out = np.where(ly == 16, IX["night"], out)
            px, py = lx % 24, ly - 17
            panel = (ly >= 17) & (ly <= 28)
            out = np.where(panel, IX["dusk"], out)
            inner = panel & (px >= 3) & (px <= 20) & (py >= 2) & (py <= 9)
            out = np.where(inner, IX["plum"], out)
            out = np.where(inner & (py == 2), IX["wine"], out)                    # lit top bevel
            out = np.where(inner & (px == 20), IX["night"], out)
            out = np.where(ly >= 29, IX["night"], out)                            # skirting
            out = np.where(ly == 29, IX["void"], out)
            buf[face] = out[face]


def _spec() -> ThemeSpec:
    base = next(s for s, _p in SPECS_1_2 if s.id == "manor")
    fields = dict(base.__dict__)
    fields.update(
        id="manor_pantry",
        name="The Pantry Safe",
        seed=3131,
        prop_sheet="manor_pantry",
        default_decor=(),
        notes="1:manor_r3 only (review: docs/fullgame/level_qa/manor_r3_review.md).",
    )
    return ThemeSpec(**fields)


SPECS_MANOR_PANTRY: list[tuple[ThemeSpec, type[ThemePainter]]] = [(_spec(), ManorPantryPainter)]
