"""The verdict's two roads: grounds for 1:manor_r10a (theme `manor_vault`) and 1:manor_r10b (theme `manor_cellar`).

Both keep the Manor's walls (wainscot, gilt lip, portrait frames: ManorPainter) and paint their own floors from the
room's tiles and interactables, so moving a pin, a belt or the chute in the JSON moves what is painted under it.
- The Velvet Vault: large slate flags with gilt strips (a strongroom under the ballroom, stone where the rest of the
  house is wood), a velvet runner from the balustrade stair to the vault door, the ballroom stair's treads warming to
  gold as they rise, iron shackle sockets under the two `mv_pin`s, the chain's scrape marks between them.
- The Coal-Chute Cellar: a soot-dark brick floor; every `cc_belt` sits in a sunken iron bed with a kerb either side and
  a scorched apron at its firebox end; coal dust fans out under the chute where Wick lands; a cleaner flagged landing at
  the lift.
No decals: every mark is architecture or the trace of something the room uses.
"""
from __future__ import annotations

from typing import Any

import numpy as np

from .base import ThemePainter, ThemeSpec
from .island_1_2 import ManorPainter
from .kit import IX, hash01_grid


def _items(ctx: dict[str, Any], kind: str) -> list[dict[str, Any]]:
    return [i for i in ctx.get("meta", {}).get("interactables", []) if str(i.get("kind", "")) == kind]


def _rect(xs: np.ndarray, ys: np.ndarray, x0: int, y0: int, x1: int, y1: int) -> np.ndarray:
    return (xs >= x0) & (xs < x1) & (ys >= y0) & (ys < y1)


class VaultPainter(ManorPainter):
    """1:manor_r10a, the Velvet Vault."""

    def _vault_floor(self, ctx: dict[str, Any]) -> np.ndarray:
        xs, ys = ctx["xs"], ctx["ys"]
        seed = self.spec.seed
        # 24 px slate flags, staggered by half a flag every other row; a few plum stones; night joints with a gilt
        # strip along every third joint line (the strongroom's brass inlay), lit top edges
        fw, fh = 24, 24
        row = ys // fh
        sx = xs + np.where(row % 2 == 1, fw // 2, 0)
        fx, fy = sx % fw, ys % fh
        h = hash01_grid(sx // fw, row, seed)
        out = np.where(h < 0.16, IX["plum"], IX["dusk"])
        out = np.where((fy == 1) & (fx > 1) & (fx < fw - 2), IX["mauve"], out)
        out = np.where((h > 0.9) & (fy == 2) & (fx > 4) & (fx < fw - 5), IX["mauve"], out)
        joint = (fx == 0) | (fy == 0)
        out = np.where(joint, IX["night"], out)
        out = np.where((fy == 0) & (row % 3 == 0) & (fx % 6 != 0), IX["apricot"], out)
        return out

    def _runner(self, xs: np.ndarray, ys: np.ndarray, r: tuple[int, int, int, int]) -> np.ndarray:
        x0, y0, x1, y1 = r
        out = np.full(xs.shape, IX["wine"], dtype=np.uint8)
        edge = (xs == x0) | (xs == x1 - 1)
        trim = (xs == x0 + 1) | (xs == x1 - 2)
        out = np.where(((xs + ys) % 2 == 0) & ((xs == x0 + 3) | (xs == x1 - 4)), IX["plum"], out)
        out = np.where(trim, IX["gold"], out)
        out = np.where(edge, IX["night"], out)
        cx = (x0 + x1) // 2
        loz = (np.abs(xs - cx) + np.abs((ys % 24) - 12) <= 2)
        out = np.where(loz, IX["apricot"], out)
        out = np.where(loz & (np.abs(xs - cx) + np.abs((ys % 24) - 12) == 0), IX["gold"], out)
        return out

    def paint_floor(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        walk = ctx["m_ground"] | ctx["m_path"]
        if not np.any(walk):
            return
        xs, ys = ctx["xs"], ctx["ys"]
        out = self._vault_floor(ctx)
        # the velvet runner: balustrade stair (south exit) up the antechamber to the vault door, and on to the cradle
        for door in [d for d in _items(ctx, "door") if str(d.get("props", {}).get("door_kind", "")) == "switch_door"]:
            dx, dy = (int(v) for v in door["pos"])
            r = (dx - 12, dy + 8, dx + 12, int(ys.max()) + 1)
            m = _rect(xs, ys, *r)
            out = np.where(m, self._runner(xs, ys, r), out)
            r2 = (dx - 12, dy - 56, dx + 12, dy + 8)
            m2 = _rect(xs, ys, *r2)
            out = np.where(m2, self._runner(xs, ys, r2), out)
        # the ballroom stair: treads stepping up north, warming to gold toward the stairwell's light
        stair = ctx["m_path"] & (ys < 32)
        sy = ys % 6
        tread = np.where(sy == 0, IX["night"], np.where(sy <= 2, IX["mauve"], IX["dusk"]))
        tread = np.where((sy == 1) & (ys < 14), IX["apricot"], tread)
        tread = np.where((sy == 1) & (ys < 6), IX["gold"], tread)
        out = np.where(stair, tread, out)
        # iron sockets under the shackle pins and the scrape the chain cut into the stone between them
        pins = _items(ctx, "mv_pin")
        for p in pins:
            px, py = (int(v) for v in p["pos"])
            sock = (np.abs(xs - px) <= 6) & (np.abs(ys - py) <= 5)
            out = np.where(sock, IX["night"], out)
            out = np.where(sock & ((np.abs(xs - px) == 6) | (np.abs(ys - py) == 5)), IX["void"], out)
            out = np.where((np.abs(xs - px) <= 1) & (np.abs(ys - py) <= 1), IX["void"], out)
        if len(pins) >= 2:
            ys0 = int(pins[0]["pos"][1]) + 2
            xa, xb = sorted(int(p["pos"][0]) for p in pins[:2])
            scr = (xs > xa + 8) & (xs < xb - 8) & ((ys == ys0) | (ys == ys0 + 3)) & (hash01_grid(xs // 3, ys, self.spec.seed + 7) < 0.6)
            out = np.where(scr, IX["night"], out)
        buf[walk] = out[walk]

    def paint_paths(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        return  # painted with the floor

    def paint_special_floors(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        return


class CellarPainter(ManorPainter):
    """1:manor_r10b, the Coal-Chute Cellar."""

    def _brick_id(self, xs: np.ndarray, ys: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
        row = ys // 6
        sx = xs + np.where(row % 2 == 1, 6, 0)
        return sx // 12, row, sx

    def paint_floor(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        walk = ctx["m_ground"] | ctx["m_path"]
        if not np.any(walk):
            return
        xs, ys = ctx["xs"], ctx["ys"]
        seed = self.spec.seed
        bx_i, by_i, sx = self._brick_id(xs, ys)
        h = hash01_grid(bx_i, by_i, seed)
        # calm brick: mostly dusk, some plum, a rare wine brick; a lit top edge on a few; night mortar
        out = np.where(h < 0.22, IX["plum"], IX["dusk"])
        out = np.where(h > 0.96, IX["wine"], out)
        out = np.where(((ys % 6) == 1) & (h > 0.6) & (h < 0.8) & ((sx % 12) > 1) & ((sx % 12) < 10), IX["mauve"], out)
        # soot, brick by brick: whole bricks go dark toward the fireboxes on the east wall
        east = int(xs.max())
        bcx = bx_i * 12 + 6
        sootp = np.clip((bcx - (east - 150)) / 200.0, 0.0, 0.6)
        out = np.where(hash01_grid(bx_i, by_i, seed + 3) < sootp, IX["night"], out)
        # coal dust under the chute where Wick lands: whole bricks, thinning out from the heap
        spawn = ctx.get("meta", {}).get("spawn", [224, 240])
        spx, spy = int(spawn[0]), int(spawn[1])
        bcy = by_i * 6 + 3
        dd = np.sqrt(((bcx - spx) * 0.6) ** 2 + (bcy - spy - 14) ** 2)
        out = np.where(hash01_grid(bx_i, by_i, seed + 17) < np.clip(0.9 - dd * 0.022, 0.0, 0.9), IX["night"], out)
        out = np.where(((sx % 12) == 0) | ((ys % 6) == 0), IX["night"], out)
        for b in _items(ctx, "cc_belt"):
            bx, by = (int(v) for v in b["pos"])
            bw, bh = (int(v) for v in (b.get("props", {}).get("size") or [64, 32]))
            x0, y0, x1, y1 = bx - bw // 2, by - bh // 2, bx + bw // 2, by + bh // 2
            bed = _rect(xs, ys, x0 - 1, y0 - 3, x1 + 1, y1 + 3)
            out = np.where(bed, IX["void"], out)
            kerb = bed & ((ys == y0 - 3) | (ys == y1 + 2))
            out = np.where(kerb, IX["stone"], out)
            out = np.where(bed & ((ys == y0 - 2) | (ys == y1 + 1)), IX["mauve"], out)
            out = np.where(kerb & (xs % 8 == 4), IX["night"], out)
            # the scorched apron at the firebox end: whole bricks charred, a few with embers' wine glow
            fx = x1 if str(b.get("props", {}).get("dir", "e")) == "e" else x0
            d = np.abs(bcx - fx) + np.abs(bcy - by) * 0.7
            apron = ~bed & (d < 30)
            out = np.where(apron & ((sx % 12) != 0) & ((ys % 6) != 0), np.where(hash01_grid(bx_i, by_i, seed + 13) < 0.15, IX["wine"], IX["night"]), out)
        # the lift landing: plain flags in front of the lift
        for ex in ctx.get("meta", {}).get("exits", []):
            if "lift" not in str(ex.get("id", "")):
                continue
            ex0, ey0, ew, eh = (int(v) for v in ex["rect"])
            land = _rect(xs, ys, ex0 - 8, ey0, ex0 + ew + 8, ey0 + 64)
            fl = np.where(((xs - ex0) % 16 == 0) | (ys % 16 == 0), IX["night"], IX["dusk"])
            fl = np.where((ys % 16 == 1) & ((xs - ex0) % 16 != 0), IX["mauve"], fl)
            out = np.where(land, fl, out)
        buf[walk] = out[walk]

    def paint_paths(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        return

    def paint_special_floors(self, buf: np.ndarray, ctx: dict[str, Any]) -> None:
        return


def _spec(tid: str, name: str, sheet: str, seed: int, notes: str) -> ThemeSpec:
    return ThemeSpec(
        id=tid, name=name, island=1,
        floor_style="herringbone_parquet", floor_ramp=("dusk", "plum", "wine"), floor_seam="dusk", floor_bevel="mauve",
        floor_accent_a="apricot", floor_accent_b="gold",
        path_style="carpet_runner", path_main="wine", path_hi="rose", path_edge="night", path_trim="apricot",
        wall_style="wainscot", wall_cap=("void", "night", "dusk"), wall_lip="apricot", wall_face="dusk",
        wall_face_hi="plum", wall_base="void",
        water_style="rain_water", water_deep="deep", water_mid="blue", water_hi="sky", water_foam="ice",
        pit_style="crypt_abyss", void_style="crypt_abyss", rim_hi="gold", rim_mid="apricot",
        bridge_style="timber", bridge_main="wine", bridge_hi="apricot", bridge_rail="gold", bridge_dark="night",
        seed=seed, prop_sheet=sheet, door_sheet="theme_manor_doors", notes=notes,
    )


SPECS_MANOR_R10: list[tuple[ThemeSpec, type[ThemePainter]]] = [
    (_spec("manor_vault", "The Velvet Vault", "manor_vault", 1010,
           "1:manor_r10a only (review: docs/fullgame/level_qa/manor_r10a_review.md)."), VaultPainter),
    (_spec("manor_cellar", "The Coal-Chute Cellar", "manor_cellar", 1011,
           "1:manor_r10b only (review: docs/fullgame/level_qa/manor_r10b_review.md)."), CellarPainter),
]
