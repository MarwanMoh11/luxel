"""The Manor Kitchen's ground (theme `manor_kitchen`, room 1:manor_r4).

The walls are the Manor's own (ManorPainter's wainscot, no portraits: these are the servants' rooms). The floor tells
where each part of the kitchen is, and is laid from the room's tiles and its interactables:
- the servants' passage from the foyer (the floor rows 8-12 west of the kitchen): narrow oak boards running east-west;
- the coal stair up to the garden tunnel (the `,` column): stone treads stepping up north;
- the kitchen: large stone flags;
- the hearth in front of the range (`kn_range` look range): a brick hearth, sooty at the firebox mouth, with a stone
  kerb along the front where the warming benches stand;
- the scullery (south of the stone sill): quarry tiles and a drain channel running to a grate under the sink;
- the larder (the alcove in the north wall): cold slate;
- the moon gate's doorway: a stone threshold, a rush mat on the flags before it;
- traces of use on the open floor (no furniture: it is the fight floor): a long rag runner on the way the staff walk
  from the passage to the workshop door, and a floor drain with its damp
  stain just above the scullery sill, in line with the copper.
No decals: every mark is architecture or a trace of use.
"""
from __future__ import annotations

import dataclasses
from typing import Any

import numpy as np

from .base import ThemeSpec
from .island_1_2 import SPECS_1_2, ManorPainter
from .kit import IX, hash01_grid

SILL_Y = 208          # the scullery starts here (row 13)
PASSAGE = (0, 128, 144, 208)
LARDER = (208, 16, 256, 48)


def _in(xs: np.ndarray, ys: np.ndarray, r: tuple[int, int, int, int]) -> np.ndarray:
    return (xs >= r[0]) & (xs < r[2]) & (ys >= r[1]) & (ys < r[3])


class KitchenPainter(ManorPainter):
    """1:manor_r4: the Manor's kitchen and scullery at night."""

    @staticmethod
    def _items(ctx: dict[str, Any], kind: str) -> list[dict[str, Any]]:
        return [i for i in ctx.get("meta", {}).get("interactables", []) if str(i.get("kind", "")) == kind]

    def _flags(self, xs: np.ndarray, ys: np.ndarray, seed: int) -> np.ndarray:
        """Kitchen flags 24 x 16 in staggered courses: dusk stone, a few plum stones, night joints, a lit top edge on
        some."""
        row = ys // 16
        sx = xs + np.where(row % 2 == 1, 12, 0)
        fx, fy = sx % 24, ys % 16
        h = hash01_grid(sx // 24, row, seed)
        out = np.where(h < 0.16, IX["plum"], IX["dusk"])
        out = np.where((fy == 1) & (fx > 1) & (fx < 22) & (h > 0.72), IX["plum"], out)
        out = np.where((h > 0.94) & (fy == 1) & (fx > 3) & (fx < 20), IX["mauve"], out)
        out = np.where((fx == 0) | (fy == 0), IX["night"], out)
        return out

    def paint_floor(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        mask = ctx["m_ground"]
        if not np.any(mask):
            return
        xs, ys = ctx["xs"], ctx["ys"]
        seed = self.spec.seed
        out = self._flags(xs, ys, seed + 401)
        # servants' passage: narrow oak boards east-west, staggered joints
        pas = _in(xs, ys, PASSAGE) & (ys < SILL_Y)
        by = ys // 6
        joint = ((xs + (hash01_grid(by, by * 3, seed + 411) * 53).astype(np.int32)) % 37) == 0
        tone = hash01_grid(by, by * 5, seed + 413)
        board = np.where(tone < 0.3, IX["dusk"], IX["plum"])
        board = np.where((ys % 6 == 1) & (tone > 0.75), IX["wine"], board)
        board = np.where((ys % 6 == 0) | joint, IX["night"], board)
        out = np.where(pas, board, out)

        # larder: cold slate, big dark slabs
        lar = _in(xs, ys, LARDER)
        sl = np.where(hash01_grid(xs // 16, ys // 16, seed + 419) < 0.4, IX["night"], IX["dusk"])
        sl = np.where((xs % 16 == 0) | (ys % 16 == 0), IX["void"], sl)
        out = np.where(lar, sl, out)

        # scullery: quarry tiles 16 x 8 behind a stone sill, mostly plum with wine tiles, a lit edge on a few
        scu = (ys >= SILL_Y) & ~pas
        qrow = (ys - SILL_Y) // 8
        qx = xs + np.where(qrow % 2 == 1, 8, 0)
        qh = hash01_grid(qx // 16, qrow, seed + 421)
        quarry = np.where(qh < 0.30, IX["wine"], IX["plum"])
        quarry = np.where(((ys - SILL_Y) % 8 == 1) & (qh > 0.85) & (qx % 16 > 1) & (qx % 16 < 14), IX["wine"], quarry)
        quarry = np.where((qx % 16 == 0) | ((ys - SILL_Y) % 8 == 0), IX["dusk"], quarry)
        sill = (ys >= SILL_Y - 3) & (ys < SILL_Y) & ~pas & (xs >= 144)
        out = np.where(sill, np.where(ys == SILL_Y - 3, IX["stone"], np.where(ys == SILL_Y - 1, IX["night"], IX["mauve"])), out)

        # the drain: a channel along the scullery from the copper to a grate under the sink
        sinks = [i for i in ctx.get("meta", {}).get("scenery", []) if i.get("prop") == "sink"]
        if sinks:
            gx, gy = (int(v) for v in sinks[0]["pos"])
            gy += 8
            chan = (ys >= gy - 1) & (ys <= gy) & (xs >= gx) & (xs <= gx + 104) & scu
            out = np.where(chan, np.where(ys == gy - 1, IX["night"], IX["dusk"]), out)
            grate = _in(xs, ys, (gx - 5, gy - 4, gx + 5, gy + 3))
            out = np.where(grate, np.where((xs + ys) % 2 == 0, IX["night"], IX["void"]), out)
            out = np.where(grate & ((xs == gx - 5) | (xs == gx + 4) | (ys == gy - 4) | (ys == gy + 2)), IX["mauve"], out)

        # traces of use on the open floor: the staff's rag runner from the passage toward the moon gate, a floor drain
        # above the sill in line with the copper (no furniture: the middle is the fight floor)
        gates = self._items(ctx, "shadow_gate")
        main = (ys < SILL_Y - 3) & (xs >= PASSAGE[2]) & ~_in(xs, ys, LARDER)
        if gates:
            ex, ey = (int(v) for v in gates[0]["pos"])
            ex -= 12
            # the staff's way to the gate: a long rag runner on the flags, striped along its length, fringed ends
            ry0, ry1, rx0, rx1 = ey, ey + 16, PASSAGE[2] + 10, ex - 44
            run = main & _in(xs, ys, (rx0, ry0, rx1, ry1))
            band = ys - ry0
            rstr = np.where(np.isin(band, [3, 4, 11, 12]), IX["wine"], IX["plum"])
            rstr = np.where(np.isin(band, [6, 7, 8, 9]), IX["dusk"], rstr)
            rstr = np.where((band == 3) & (hash01_grid(xs // 3, ys, seed + 441) < 0.3), IX["coral"], rstr)
            rstr = np.where(np.isin(band, [1, 14]) & (xs % 4 == 0), IX["mauve"], rstr)
            rstr = np.where((ys == ry0) | (ys == ry1 - 1), IX["night"], rstr)
            fringe = (ys > ry0) & (ys < ry1 - 1) & ((xs == rx0) | (xs == rx1 - 1)) & (ys % 2 == 0)
            rstr = np.where(fringe, IX["stone"], rstr)
            out = np.where(run, rstr, out)
            # the rush mat before the gate: a woven rush weave with bound edges
            mx0, mx1, my0, my1 = ex - 36, ex - 10, ey - 20, ey + 22
            mat = _in(xs, ys, (mx0, my0, mx1, my1))
            weave = np.where(((xs // 2) + (ys // 3)) % 2 == 0, IX["wine"], IX["plum"])
            weave = np.where((ys % 3 == 0) & ((xs // 2) % 2 == 0), IX["mauve"], weave)
            edge = (xs == mx0) | (xs == mx1 - 1) | (ys == my0) | (ys == my1 - 1)
            out = np.where(mat, np.where(edge, IX["night"], weave), out)
            out = np.where(mat & ((xs == mx0 + 1) | (xs == mx1 - 2)) & ~edge, IX["stone"], out)
        for cp in [i for i in self._items(ctx, "kn_range") if str(i.get("props", {}).get("look", "")) == "copper"][:1]:
            dx, dy = int(cp["pos"][0]) + 4, SILL_Y - 18
            damp = main & (np.hypot((xs - dx) * 0.55, ys - dy) < 10) & (hash01_grid(xs, ys, seed + 451) < 0.6)
            out = np.where(damp & (out != IX["night"]), IX["night"], out)
            grate = _in(xs, ys, (dx - 6, dy - 4, dx + 6, dy + 4))
            out = np.where(grate, np.where((xs + ys) % 2 == 0, IX["night"], IX["void"]), out)
            out = np.where(grate & ((xs == dx - 6) | (xs == dx + 5) | (ys == dy - 4) | (ys == dy + 3)), IX["mauve"], out)

        # the hearth before the range: brick in a basket weave, soot fanned from the firebox, a stone kerb in front
        for rg in self._items(ctx, "kn_range"):
            if str(rg.get("props", {}).get("look", "range")) != "range":
                continue
            rx, ry = (int(v) for v in rg["pos"])
            w, h = (int(v) for v in rg.get("props", {}).get("size", [64, 24]))
            top = ry + h // 2
            kerb_y = top + 26
            hearth = _in(xs, ys, (rx - w // 2 - 16, top, rx + w // 2, kerb_y))
            bw = ((xs // 8) + (ys // 8)) % 2 == 0
            brick = np.where(bw, np.where(ys % 4 == 0, IX["night"], IX["wine"]), np.where(xs % 4 == 0, IX["night"], IX["wine"]))
            brick = np.where((brick == IX["wine"]) & (hash01_grid(xs // 4, ys // 4, seed + 431) < 0.25), IX["plum"], brick)
            dsoot = np.abs(xs - rx) * 0.5 + np.abs(ys - top) * 1.2
            soot = hearth & (dsoot < 16) & (hash01_grid(xs, ys, seed + 433) < 0.7 - dsoot * 0.035)
            out = np.where(hearth, brick, out)
            out = np.where(soot, IX["night"], out)
            kerb = _in(xs, ys, (rx - w // 2 - 16, kerb_y, rx + w // 2, kerb_y + 4))
            out = np.where(kerb, np.where(ys == kerb_y, IX["stone"], np.where(ys == kerb_y + 3, IX["night"], IX["mauve"])), out)

        # the moon gate's doorway (and the room beyond it): a stone threshold
        for g in self._items(ctx, "shadow_gate"):
            gx, gy = (int(v) for v in g["pos"])
            gw, gh = (int(v) for v in g.get("props", {}).get("size", [16, 48]))
            th = _in(xs, ys, (gx - gw // 2 - 4, gy - gh // 2, ctx["xs"].max() + 1, gy + gh // 2))
            ts = np.where(((ys - (gy - gh // 2)) % 16 == 0) | (xs == gx - gw // 2 - 4), IX["night"], IX["mauve"])
            ts = np.where((ys - (gy - gh // 2)) % 16 == 1, IX["stone"], ts)
            out = np.where(th, ts, out)
        buf[mask] = out[mask]

    def paint_paths(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        """The coal stair up to the garden tunnel: stone treads 6 px, a lit nosing, the riser's shadow."""
        mask = ctx["m_path"]
        if not np.any(mask):
            return
        xs, ys = ctx["xs"], ctx["ys"]
        sy = ys % 6
        tread = np.where(sy == 0, IX["stone"], np.where(sy <= 2, IX["mauve"], np.where(sy <= 4, IX["dusk"], IX["night"])))
        tread = np.where((xs % 32 == 0) | (xs % 32 == 31), IX["night"], tread)
        buf[mask] = tread[mask]

    def paint_post(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        return  # no portraits below stairs

    def paint_special_floors(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        return


def _kitchen_spec() -> ThemeSpec:
    manor = next(s for s, _ in SPECS_1_2 if s.id == "manor")
    return dataclasses.replace(
        manor,
        id="manor_kitchen",
        name="The Manor Kitchen",
        prop_sheet="manor_kitchen",
        seed=404,
        default_decor=(),
        notes="1:manor_r4 only (review: docs/fullgame/level_qa/manor_r4_review.md).",
    )


SPECS_KITCHEN: list[tuple[ThemeSpec, type[ManorPainter]]] = [(_kitchen_spec(), KitchenPainter)]
