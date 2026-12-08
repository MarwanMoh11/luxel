"""The Banquet Screen Hall's ground (theme `manor_banquet`, room 1:manor_r2).

The Manor's walls and materials (ManorPainter: wainscot, plum/wine/dusk woods, gold for brass), with the room's own floors:
- the great hall (and its sideboard bay): big ashlar flags of dark stone, quiet so the butlers' lamp cones read on them,
  and a wine runner from the baize door to the arch in the hall screen (the way the dishes went);
- the hall screen (the wall row between the hall and the screens passage, x 80-176): carved oak, not stone: linenfold
  panels on its face and a moulded top rail, the arch opening framed by the `screen_arch` prop;
- the screens passage and the pantry bay: the servants' quarry tiles, small and warm, worn paler down the middle where
  the staff walk from the arch to the pantry door;
- the vestibule from the foyer: an oak basketweave parquet (r6 boards north-south, r7 east-west, r8 chevrons);
- stone sills under the two moon gates and the exits.
No decals: every mark is architecture or the trace of use.
"""
from __future__ import annotations

from typing import Any

import numpy as np

from .base import ThemePainter, ThemeSpec
from .island_1_2 import SPECS_1_2, ManorPainter
from .kit import IX, hash01_grid

PASSAGE = (80, 32, 176, 128)     # x0, y0, x1, y1: the screens passage
BAY = (0, 80, 80, 128)           # the pantry bay before the pantry door
VESTIBULE = (320, 96, 416, 208)
SCREEN = (80, 128, 176, 144)     # the carved hall screen (wall row 8), arch at x 128-160
ARCH = (128, 128, 160, 144)
SILLS = ((304, 144, 320, 176), (16, 80, 32, 128), (400, 128, 416, 176), (0, 80, 16, 128))
RUNNER = (128, 160, 304, 176)    # baize door -> the arch (west end turns up into the arch)


def _in(xs: np.ndarray, ys: np.ndarray, r: tuple[int, int, int, int]) -> np.ndarray:
    return (xs >= r[0]) & (xs < r[2]) & (ys >= r[1]) & (ys < r[3])


class ManorBanquetPainter(ManorPainter):
    """1:manor_r2: the Manor's great hall, its carved screen and the servants' passage behind it."""

    def _hall_flags(self, xs: np.ndarray, ys: np.ndarray, seed: int) -> np.ndarray:
        """Ashlar flags 16 x 16, every other row offset by 8: dusk stone, a few plum, night joints, a lit top edge."""
        row = ys // 16
        sx = xs + np.where(row % 2 == 1, 8, 0)
        fx, fy = sx % 16, ys % 16
        h = hash01_grid(sx // 16, row, seed + 31)
        out = np.where(h < 0.22, IX["plum"], IX["dusk"])
        out = np.where((fy == 1) & (fx > 1) & (fx < 14) & (h > 0.62), IX["plum"], out)
        out = np.where((fy == 1) & (fx > 2) & (fx < 13) & (h > 0.92), IX["mauve"], out)
        out = np.where((fx == 0) | (fy == 0), IX["night"], out)
        return out

    def _quarry(self, xs: np.ndarray, ys: np.ndarray, seed: int) -> np.ndarray:
        """Quarry tiles 8 x 8: wine and plum, night grout, paler (plum) down the worn walk from the arch to the door."""
        h = hash01_grid(xs // 8, ys // 8, seed + 37)
        worn = ((ys >= 88) & (ys < 120) & (xs < 144)) | ((xs >= 128) & (xs < 160) & (ys >= 96))
        out = np.where(h < 0.16, IX["wine"], IX["plum"])
        out = np.where(~worn & (h > 0.80), IX["dusk"], out)      # the corners, out of the staff's way, stay darker
        out = np.where(worn & ((xs % 8) == 1) & ((ys % 8) == 1) & (h > 0.5), IX["rose"], out)
        out = np.where(((xs % 8) == 0) | ((ys % 8) == 0), IX["night"], out)
        return out

    def _basketweave(self, xs: np.ndarray, ys: np.ndarray, seed: int) -> np.ndarray:
        """Oak basketweave 16 x 16: four 4 px boards, horizontal and vertical squares alternating."""
        bx, by = xs // 16, ys // 16
        horiz = ((bx + by) % 2) == 0
        lane = np.where(horiz, (ys % 16) // 4, (xs % 16) // 4)
        h = hash01_grid(bx * 4 + lane, by * 7 + lane, seed + 41)
        out = np.where(h < 0.25, IX["dusk"], IX["plum"])
        seam = np.where(horiz, (ys % 4) == 0, (xs % 4) == 0)
        out = np.where(seam, IX["dusk"], out)
        out = np.where(((xs % 16) == 0) | ((ys % 16) == 0), IX["night"], out)
        return out

    def _runner(self, xs: np.ndarray, ys: np.ndarray) -> np.ndarray:
        """Wine runner with a night edge, a gold line and a rose lozenge band every 32 px."""
        x0, y0, x1, y1 = RUNNER
        d = np.minimum(np.minimum(xs - x0, x1 - 1 - xs), np.minimum(ys - y0, y1 - 1 - ys))
        out = np.full(xs.shape, IX["wine"], dtype=np.uint8)
        out = np.where(d <= 2, IX["plum"], out)
        out = np.where(d == 1, IX["gold"], out)
        out = np.where(d == 0, IX["night"], out)
        loz = (np.abs((xs - x0) % 32 - 16) + np.abs(ys - (y0 + y1) // 2)) <= 3
        out = np.where(loz & (d > 3), IX["rose"], out)
        return out

    def paint_floor(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        if self._rid(ctx) != "manor_r2":
            return super().paint_floor(buf, ctx)
        mask = ctx["m_ground"] | ctx["m_path"]
        if not np.any(mask):
            return
        xs, ys = ctx["xs"], ctx["ys"]
        seed = self.spec.seed
        out = self._hall_flags(xs, ys, seed)
        service = _in(xs, ys, PASSAGE) | _in(xs, ys, BAY)
        out = np.where(service, self._quarry(xs, ys, seed), out)
        out = np.where(_in(xs, ys, VESTIBULE), self._basketweave(xs, ys, seed), out)
        out = np.where(_in(xs, ys, RUNNER), self._runner(xs, ys), out)
        # stone sills under the moon gates and the exits: a mauve slab, lit top, night joints
        for r in SILLS:
            sm = _in(xs, ys, r)
            sill = np.where((ys - r[1]) % 16 == 0, IX["night"], IX["dusk"])
            sill = np.where(((xs - r[0]) == 0) | ((xs - r[0]) == r[2] - r[0] - 1), IX["night"], sill)
            sill = np.where(((ys - r[1]) % 16) == 1, IX["mauve"], sill)
            out = np.where(sm, sill, out)
        buf[mask] = out[mask]

    def paint_paths(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        if self._rid(ctx) != "manor_r2":
            return super().paint_paths(buf, ctx)
        return  # the exits' ',' tiles are painted as sills in paint_floor

    def paint_post(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        if self._rid(ctx) != "manor_r2":
            return super().paint_post(buf, ctx)
        xs, ys = ctx["xs"], ctx["ys"]
        ly = ctx["ly"]
        # the carved oak hall screen: a moulded top rail, then linenfold panels down its face (its south side)
        scr = _in(xs, ys, SCREEN) & ~_in(xs, ys, ARCH) & ctx["m_wall"]
        if np.any(scr):
            px = (xs - SCREEN[0]) % 12
            out = np.full(xs.shape, IX["plum"], dtype=np.uint8)
            out = np.where(ly <= 1, IX["night"], out)
            out = np.where(ly == 2, IX["wine"], out)
            out = np.where(ly == 3, IX["gold"], out)
            out = np.where(ly == 4, IX["wine"], out)
            out = np.where(ly == 5, IX["night"], out)
            fold = (ly >= 6) & (ly <= 14)
            out = np.where(fold & ((px == 0) | (px == 11)), IX["night"], out)
            out = np.where(fold & ((px == 2) | (px == 6)), IX["wine"], out)
            out = np.where(fold & ((px == 3) | (px == 7)), IX["rose"], out)
            out = np.where(fold & ((px == 4) | (px == 8)), IX["dusk"], out)
            out = np.where(fold & (ly == 6) & (px > 0) & (px < 11), IX["dusk"], out)
            out = np.where(ly == 15, IX["void"], out)
            buf[scr] = out[scr]


def _spec() -> ThemeSpec:
    base = next(s for s, _p in SPECS_1_2 if s.id == "manor")
    fields = dict(base.__dict__)
    fields.update(
        id="manor_banquet",
        name="The Banquet Screen Hall",
        seed=2121,
        prop_sheet="manor_banquet",
        door_sheet="theme_manor_doors",
        default_decor=(),
        notes="1:manor_r2 only (review: docs/fullgame/level_qa/manor_r2_review.md).",
    )
    return ThemeSpec(**fields)


SPECS_MANOR_BANQUET: list[tuple[ThemeSpec, type[ThemePainter]]] = [(_spec(), ManorBanquetPainter)]
