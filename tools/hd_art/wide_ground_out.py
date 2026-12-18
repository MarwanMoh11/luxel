#!/usr/bin/env python3
"""WIDE LOOK (Candidate C, 2x density, ext=True) outdoor ground builder for Bell Isle.

Builds all 5 outdoor demo rooms and all 6 state-layer ground PNGs natively at 2x density
into luxel/art_wide/islands/1/<same filename>, verifies palette & pixel-for-pixel material
alignment against luxel/art/islands/1/ doubled, and emits before/after comparison crops to
docs/fullgame/hdlook/wide/ground_out/.

Usage:
  python3 tools/hd_art/wide_ground_out.py
  python3 tools/hd_art/wide_ground_out.py --rooms overworld
"""
from __future__ import annotations

import argparse
import json
import sys
import time
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw, ImageFont

REPO_ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(REPO_ROOT))
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(REPO_ROOT / "docs" / "fullgame" / "swarm" / "tools" / "maps"))

import paint as legacy_paint  # noqa: E402
from tools.epic.themes.layers import _apply_tile_patches  # noqa: E402
from wide_out_overworld import paint_overworld  # noqa: E402
from wide_out_pal import NAMES, midnight_shift, quantize, verify_extended_palette  # noqa: E402
from wide_out_rooms import (  # noqa: E402
    paint_bell_yard,
    paint_belfry_forecourt,
    paint_cliff_foundry,
    paint_manor_gardens,
)
from wide_out_tex import upsample_mask_exact  # noqa: E402

D = 2
SRC_DIR = REPO_ROOT / "luxel" / "art" / "islands" / "1"
DST_DIR = REPO_ROOT / "luxel" / "art_wide" / "islands" / "1"
DOC_DIR = REPO_ROOT / "docs" / "fullgame" / "hdlook" / "wide" / "ground_out"

OUTDOOR_ROOMS = [
    "overworld",
    "cliff_foundry",
    "manor_gardens",
    "belfry_forecourt",
    "bell_yard",
]


def _paint_room_rt(rid_name: str, grid: list[list[str]], ts: int, meta: dict[str, Any], is_layer: bool = False):
    if rid_name == "overworld":
        return paint_overworld(grid, ts, meta)
    if rid_name == "cliff_foundry":
        return paint_cliff_foundry(grid, ts, meta, is_layer=is_layer)
    if rid_name == "manor_gardens":
        return paint_manor_gardens(grid, ts, meta, is_layer=is_layer)
    if rid_name == "belfry_forecourt":
        return paint_belfry_forecourt(grid, ts, meta, is_layer=is_layer)
    if rid_name == "bell_yard":
        return paint_bell_yard(grid, ts, meta, is_layer=is_layer)
    raise KeyError(f"Unknown outdoor room: {rid_name}")


def _verify_alignment(
    room_id: str,
    orig_path: Path,
    twin_rgba: np.ndarray,
    masks: dict[str, np.ndarray],
    grid: list[list[str]],
    ts: int,
) -> dict[str, Any]:
    """Verify exact 2x dimensions, exact alpha mask match, and material-mask alignment against today doubled."""
    orig = np.asarray(Image.open(orig_path).convert("RGBA"))
    H1, W1 = orig.shape[:2]
    H2, W2 = twin_rgba.shape[:2]
    assert (H2, W2) == (H1 * D, W1 * D), f"{orig_path.name}: expected {(W1*D, H1*D)}, got {(W2, H2)}"

    # Alpha mask exact check (crucial for tile-patch state layers!)
    orig_alpha2 = upsample_mask_exact(orig[..., 3] > 0, D)
    twin_alpha = twin_rgba[..., 3] > 0
    alpha_diff = int(np.count_nonzero(orig_alpha2 != twin_alpha))

    # For base grounds, check tile-grid hard boundary alignment (walls & walkable colliders)
    norm = [["ground" if ch in ("bramble", "cracked") else ch for ch in row] for row in grid]
    h_t, w_t = len(norm), len(norm[0])
    wall1 = np.zeros((H1, W1), bool)
    walk1 = np.zeros((H1, W1), bool)
    water1 = np.zeros((H1, W1), bool)
    open1 = np.zeros((H1, W1), bool)
    for r in range(h_t):
        for c in range(w_t):
            ch = norm[r][c]
            sl = (slice(r * ts, (r + 1) * ts), slice(c * ts, (c + 1) * ts))
            if ch == "wall":
                wall1[sl] = True
            elif ch in ("ground", "path", "bridge"):
                walk1[sl] = True
            elif ch in ("water", "tide"):
                water1[sl] = True
            elif ch in ("void", "pit"):
                open1[sl] = True

    stats: dict[str, Any] = {
        "file": orig_path.name,
        "orig_size": [W1, H1],
        "twin_size": [W2, H2],
        "alpha_mismatch_px": alpha_diff,
    }
    if "wall" in masks:
        w_ref = upsample_mask_exact(wall1, D)
        stats["wall_mismatch_px"] = int(np.count_nonzero(masks["wall"] != w_ref))
    if "walk" in masks:
        wk_ref = upsample_mask_exact(walk1, D)
        stats["walk_mismatch_px"] = int(np.count_nonzero(masks["walk"] != wk_ref))
    if "water" in masks and room_id != "overworld":
        wt_ref = upsample_mask_exact(water1, D)
        stats["water_mismatch_px"] = int(np.count_nonzero(masks["water"] != wt_ref))
    if room_id == "overworld":
        # Compare downsampled 2x masks against bell_isle's exact 1x masks
        from tools.epic.themes import bell_isle as bi
        from wide_out_overworld import _compute_water_masks_1x

        meta = json.loads((REPO_ROOT / "luxel" / "islands" / "1" / "overworld.json").read_text())
        C = bi._setup(grid, ts, meta)
        wat1, _, _ = _compute_water_masks_1x(C)
        # Majority-vote downsample of 2x smooth masks back to 1x to measure sub-pixel drift
        for name, ref1 in (("open", C.open), ("water", wat1)):
            m2 = masks[name]
            ds = m2.reshape(H1, D, W1, D).mean(axis=(1, 3)) >= 0.5
            diff1 = int(np.count_nonzero(ds != ref1))
            stats[f"{name}_1x_diff_px"] = diff1
            stats[f"{name}_match_pct"] = round(100.0 * (1.0 - diff1 / float(H1 * W1)), 3)
        # Ensure zero walkable tile leaked into open sky beyond bell_isle's own 1x open mask
        leaked_walk = int(np.count_nonzero(masks["open"] & upsample_mask_exact(C.walk & ~C.open, D)))
        stats["walk_leaked_to_open_px"] = leaked_walk
    return stats


def _font(size: int):
    try:
        return ImageFont.truetype("/System/Library/Fonts/Menlo.ttc", size)
    except Exception:
        return ImageFont.load_default()


def _make_pair(today_im: Image.Image, twin_im: Image.Image, title: str, scale: int = 1) -> Image.Image:
    """Side-by-side BEFORE (today doubled to match 2x) | AFTER (2x twin) with header bar."""
    t_big = today_im.convert("RGB").resize(twin_im.size, Image.NEAREST)
    w_im = twin_im.convert("RGB")
    if scale > 1:
        sz = (twin_im.width * scale, twin_im.height * scale)
        t_big = t_big.resize(sz, Image.NEAREST)
        w_im = w_im.resize(sz, Image.NEAREST)
    W, H = w_im.size
    gap = 12
    fsize = 18 if W >= 800 else (14 if W >= 560 else 11)
    hdr = fsize + 14
    out = Image.new("RGB", (W * 2 + gap, H + hdr), (13, 11, 30))
    dr = ImageDraw.Draw(out)
    f = _font(fsize)
    dr.text((8, 6), f"TODAY — {title}", fill=(194, 167, 174), font=f)
    dr.text((W + gap + 8, 6), f"WIDE 2x — {title}", fill=(255, 217, 140), font=f)
    out.paste(t_big, (0, hdr))
    out.paste(w_im, (W + gap, hdr))
    return out


def _crop_pair(
    orig_path: Path,
    twin_path: Path,
    box_1x: tuple[int, int, int, int],
    title: str,
    out_path: Path,
    display_scale: int = 2,
    composite_base: tuple[Path, Path] | None = None,
) -> None:
    """Save a crisp side-by-side crop (today vs 2x twin). box_1x is in 1x world px (x0, y0, x1, y1)."""
    orig = Image.open(orig_path).convert("RGBA")
    twin = Image.open(twin_path).convert("RGBA")
    if composite_base is not None:
        bo = Image.open(composite_base[0]).convert("RGBA")
        bt = Image.open(composite_base[1]).convert("RGBA")
        bo.alpha_composite(orig); orig = bo
        bt.alpha_composite(twin); twin = bt
    x0, y0, x1, y1 = box_1x
    co = orig.crop((x0, y0, x1, y1))
    ct = twin.crop((x0 * D, y0 * D, x1 * D, y1 * D))
    pair = _make_pair(co, ct, title, scale=display_scale)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    pair.save(out_path)


def build_all(rooms: list[str], make_stills: bool = True) -> list[dict[str, Any]]:
    DST_DIR.mkdir(parents=True, exist_ok=True)

    reports: list[dict[str, Any]] = []

    for room_id in rooms:
        t0 = time.time()
        map_path = REPO_ROOT / "luxel" / "islands" / "1" / f"{room_id}.map"
        json_path = REPO_ROOT / "luxel" / "islands" / "1" / f"{room_id}.json"
        meta = json.loads(json_path.read_text(encoding="utf-8"))
        _, _, ts, grid = legacy_paint.parse_map(map_path)

        # 1. Base ground
        rid, t, masks = _paint_room_rt(room_id, grid, ts, meta, is_layer=False)
        rgba = quantize(rid, t, NAMES, ext=True)
        n_cols = verify_extended_palette(rgba, f"{room_id}_ground")
        out_name = f"{room_id}_ground.png"
        out_path = DST_DIR / out_name
        Image.fromarray(rgba, "RGBA").save(out_path)

        st = _verify_alignment(room_id, SRC_DIR / out_name, rgba, masks, grid, ts)
        st["colors_used"] = n_cols
        st["secs"] = round(time.time() - t0, 2)
        reports.append(st)
        print(f"OK {out_name}: {st['twin_size'][0]}x{st['twin_size'][1]}, {n_cols} cols, {st['secs']}s, align={st}")

        # 2. State-layer grounds
        for layer in meta.get("layers", []):
            if not isinstance(layer, dict):
                continue
            lid = str(layer.get("id", "")).strip()
            if not lid:
                continue
            layer_name = f"{room_id}__{lid}.png"
            orig_layer = SRC_DIR / layer_name
            if not orig_layer.exists():
                continue
            t1 = time.time()
            patches = layer.get("tiles", [])
            patched_grid, tile_rects = _apply_tile_patches(grid, patches if isinstance(patches, list) else [])
            tint = str(layer.get("tint", "")).strip().lower()
            if not tint and ("midnight" in lid.lower() or "midnight" in str(layer.get("when", "")).lower()):
                tint = "midnight"

            if not tile_rects:
                # Full-frame tint (e.g., midnight): reuse base continuous (rid, t)!
                l_rid, l_t = (midnight_shift(rid, t) if tint == "midnight" else (rid.copy(), t.copy()))
                l_masks = masks
            else:
                # Tile-patch layer (e.g., evening_shed_gate, evening_pond): repaint patched grid with identical seeds!
                l_rid, l_t, l_masks = _paint_room_rt(room_id, patched_grid, ts, meta, is_layer=True)
                if tint == "midnight":
                    l_rid, l_t = midnight_shift(l_rid, l_t)

            full_frame = bool(layer.get("full_frame", False)) or (tint == "midnight") or (not tile_rects)
            alpha_mask: np.ndarray | None = None
            if not full_frame:
                H2, W2 = l_rid.shape
                alpha_mask = np.zeros((H2, W2), bool)
                margin2 = 4 * D
                for x0, y0, x1, y1 in tile_rects:
                    px0 = max(0, x0 * ts * D - margin2)
                    py0 = max(0, y0 * ts * D - margin2)
                    px1 = min(W2, x1 * ts * D + margin2)
                    py1 = min(H2, y1 * ts * D + margin2)
                    alpha_mask[py0:py1, px0:px1] = True

            l_rgba = quantize(l_rid, l_t, NAMES, ext=True, alpha_mask=alpha_mask)
            ln_cols = verify_extended_palette(l_rgba, layer_name)
            l_out = DST_DIR / layer_name
            Image.fromarray(l_rgba, "RGBA").save(l_out)

            lst = _verify_alignment(room_id, orig_layer, l_rgba, l_masks, patched_grid, ts)
            lst["colors_used"] = ln_cols
            lst["secs"] = round(time.time() - t1, 2)
            reports.append(lst)
            print(f"OK {layer_name}: {lst['twin_size'][0]}x{lst['twin_size'][1]}, {ln_cols} cols, {lst['secs']}s, alpha_diff={lst['alpha_mismatch_px']}")

    if make_stills:
        _generate_stills(rooms)
    return reports


def _generate_stills(rooms: list[str]) -> None:
    DOC_DIR.mkdir(parents=True, exist_ok=True)
    # Full room before/after comparisons
    for r in rooms:
        orig_p = SRC_DIR / f"{r}_ground.png"
        twin_p = DST_DIR / f"{r}_ground.png"
        if not twin_p.exists():
            continue
        im_o = Image.open(orig_p)
        im_t = Image.open(twin_p)
        # Scale full-overworld down to 1x (1280x720 per side) so sheet stays crisp & reasonable size; sub-rooms at native 2x
        if r == "overworld":
            im_t_s = im_t.resize((1280, 720), Image.NEAREST)
            pair = _make_pair(im_o, im_t_s, f"1:{r} (full map preview)", scale=1)
        else:
            pair = _make_pair(im_o, im_t, f"1:{r} (native 2x)", scale=1)
        pair.save(DOC_DIR / f"full_{r}.png")

    # Targeted high-detail crops (display_scale=2 -> 2 screen px per 2x art px = 4x world px!)
    if "overworld" in rooms:
        op, tp = SRC_DIR / "overworld_ground.png", DST_DIR / "overworld_ground.png"
        _crop_pair(op, tp, (510, 235, 790, 480), "overworld: Sundial Plaza", DOC_DIR / "crop_overworld_plaza.png", display_scale=2)
        _crop_pair(op, tp, (360, 200, 620, 405), "overworld: Curved Road & Crack Bridge", DOC_DIR / "crop_overworld_road_crack.png", display_scale=2)
        _crop_pair(op, tp, (940, 480, 1180, 720), "overworld: Cliff Edge, River & Waterfall", DOC_DIR / "crop_overworld_cliff_waterfall.png", display_scale=2)
        _crop_pair(op, tp, (340, 505, 620, 680), "overworld: Pond, Shed & Glasshouse", DOC_DIR / "crop_overworld_water_glass.png", display_scale=2)

    if "cliff_foundry" in rooms:
        op, tp = SRC_DIR / "cliff_foundry_ground.png", DST_DIR / "cliff_foundry_ground.png"
        _crop_pair(op, tp, (220, 180, 480, 390), "cliff_foundry: Cart Road, Rails & Pit", DOC_DIR / "crop_cliff_foundry_pit_rails.png", display_scale=2)
        _crop_pair(SRC_DIR / "cliff_foundry__midnight_foundry.png", DST_DIR / "cliff_foundry__midnight_foundry.png",
                   (220, 180, 480, 390), "cliff_foundry: Midnight Layer", DOC_DIR / "crop_layer_midnight_foundry.png", display_scale=2)

    if "manor_gardens" in rooms:
        op, tp = SRC_DIR / "manor_gardens_ground.png", DST_DIR / "manor_gardens_ground.png"
        _crop_pair(op, tp, (260, 160, 520, 380), "manor_gardens: Fountain Plaza, Gravel & Yew", DOC_DIR / "crop_manor_gardens_fountain.png", display_scale=2)
        _crop_pair(SRC_DIR / "manor_gardens__evening_shed_gate.png", DST_DIR / "manor_gardens__evening_shed_gate.png",
                   (600, 180, 768, 330), "manor_gardens: Evening Shed Gate Layer (composited)",
                   DOC_DIR / "crop_layer_evening_shed_gate.png", display_scale=2, composite_base=(op, tp))
        _crop_pair(SRC_DIR / "manor_gardens__midnight_gardens.png", DST_DIR / "manor_gardens__midnight_gardens.png",
                   (260, 160, 520, 380), "manor_gardens: Midnight Layer", DOC_DIR / "crop_layer_midnight_gardens.png", display_scale=2)

    if "belfry_forecourt" in rooms:
        op, tp = SRC_DIR / "belfry_forecourt_ground.png", DST_DIR / "belfry_forecourt_ground.png"
        _crop_pair(op, tp, (160, 20, 420, 270), "belfry_forecourt: Square, Processional & Road", DOC_DIR / "crop_belfry_forecourt_square.png", display_scale=2)
        _crop_pair(SRC_DIR / "belfry_forecourt__midnight_forecourt.png", DST_DIR / "belfry_forecourt__midnight_forecourt.png",
                   (160, 20, 420, 270), "belfry_forecourt: Midnight Layer", DOC_DIR / "crop_layer_midnight_forecourt.png", display_scale=2)

    if "bell_yard" in rooms:
        op, tp = SRC_DIR / "bell_yard_ground.png", DST_DIR / "bell_yard_ground.png"
        _crop_pair(op, tp, (220, 64, 540, 320), "bell_yard: Pond, Bridges & Street Junction", DOC_DIR / "crop_bell_yard_pond_road.png", display_scale=2)
        _crop_pair(SRC_DIR / "bell_yard__evening_pond.png", DST_DIR / "bell_yard__evening_pond.png",
                   (260, 72, 508, 240), "bell_yard: Evening Pond Layer (composited)",
                   DOC_DIR / "crop_layer_evening_pond.png", display_scale=2, composite_base=(op, tp))
        _crop_pair(SRC_DIR / "bell_yard__midnight_town.png", DST_DIR / "bell_yard__midnight_town.png",
                   (220, 64, 540, 320), "bell_yard: Midnight Layer", DOC_DIR / "crop_layer_midnight_town.png", display_scale=2)

    print(f"Stills written to {DOC_DIR}")


def main() -> int:
    ap = argparse.ArgumentParser(description="Build 2x WIDE LOOK outdoor grounds for Bell Isle.")
    ap.add_argument("--rooms", nargs="*", default=OUTDOOR_ROOMS, help="Subset of rooms to build")
    ap.add_argument("--no-stills", action="store_true", help="Skip generating before/after stills")
    args = ap.parse_args()
    reports = build_all(args.rooms, make_stills=not args.no_stills)
    out_json = DOC_DIR / "alignment_report.json"
    out_json.parent.mkdir(parents=True, exist_ok=True)
    # Merge with the rooms not rebuilt this run (a --rooms subset never drops the others' rows)
    merged: dict[str, dict[str, Any]] = {}
    if out_json.exists():
        for row in json.loads(out_json.read_text(encoding="utf-8")):
            merged[str(row.get("file", ""))] = row
    for row in reports:
        merged[str(row["file"])] = row
    def _key(row: dict[str, Any]) -> tuple[int, int, str]:
        f = str(row["file"])
        ri = next((i for i, r in enumerate(OUTDOOR_ROOMS) if f.startswith(r + "_")), 99)
        return (ri, 0 if f.endswith("_ground.png") else 1, f)

    rows = sorted(merged.values(), key=_key)
    out_json.write_text(json.dumps(rows, indent=2) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
