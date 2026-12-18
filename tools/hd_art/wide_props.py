"""Bell Isle 2x props for the 384x216 camera, based on Stardew C. From the repo root:
uv run --no-project --with pillow --with numpy --with scipy python tools/hd_art/wide_props.py
"""
import json
import re
import sys
from collections import defaultdict
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as ndi

ROOT = Path(__file__).resolve().parents[2]
LOOK = ROOT / "docs/fullgame/hdlook"
SRC = ROOT / "luxel/art/props"
OUT = ROOT / "luxel/art_wide/props"
PROOF = LOOK / "wide/props"
sys.dont_write_bytecode = True  # the Stardew session is read-only
sys.path.insert(0, str(LOOK / "stardew"))
import pal, props  # noqa: E402

ROOMS = ("overworld cliff_foundry manor_gardens belfry_forecourt bell_yard "
         "manor_r1 manor_r2 manor_r3 manor_r4 manor_r5 manor_r6 manor_r7 manor_r8 "
         "manor_r9 manor_r10a manor_r10b manor_r11").split()
WOOD = re.compile("bench|board|book|box|case|chair|chest|console|cot_|cupboard|desk|door|dresser|"
                  "fence|hatch|larder|rack|settle|shelf|sideboard|stall|stand|table|wardrobe|workbench")
BRASS = re.compile("bell_hanging|spare_bell|boiler|clock|cog|copper|cope|drum|gong|harp|organ|pans|telescope|^chandelier$")
STONE = re.compile("arch|pillar|column|stone|pier|shrine|sundial|body_|lamp|hearth|pedestal|fountain|"
                   "cracked|balustrade|furnace|wall|beacon|brazier|rubble")
LIGHT = re.compile("lamp|brazier|beacon|shrine|candel|candle|fire|flame|sconce|hearth|chandelier|"
                   "waystone|lantern|arcade|vow|torch|bridge|barrier|eye_|portal|sideboard|"
                   "hall_console|town_gate|furnace|^range$|^copper$|^cottage_|wick_house")
ROOFS = {"wick_house": "coral", "cottage_moss": "teal", "cottage_slate": "deep",
         "cottage_wine": "wine"}
C_PALETTE = {tuple(col) for name in pal.RAMPS for col in pal.ramp_colors(name, True).astype(np.uint8)}


def entries(node):
    if isinstance(node, dict):
        yield node
        for v in node.values():
            yield from entries(v)
    elif isinstance(node, list):
        for v in node:
            yield from entries(v)


def sheets():
    # Walk nested props and state layers too. The base and puzzle sheets come
    # from interactable.gd. Some toys choose their art entirely in GDScript.
    names = {"island1_props", "puzzle_interactables"}
    for room in ROOMS:
        data = json.loads((ROOT / f"luxel/islands/1/{room}.json").read_text())
        kinds = set()
        for spec in entries(data):
            if spec.get("sheet"):
                names.add(Path(spec["sheet"]).stem)
            kinds.add(spec.get("kind"))
        if "arcade_booth" in kinds:
            names.add("arcade_booth")
        if "beacon" in kinds:
            names.add("beacon_bell")
        if "mv_bellpull" in kinds:
            names.add("manor_verdict")
        if "door" in kinds:
            theme = data["theme"]
            doors = f"theme_{theme}_doors"
            if not (SRC / f"{doors}.json").exists():
                doors = "theme_manor_doors" if theme.startswith("manor_") else "island1_doors"
            names.add(doors)
    atlases = {}
    for name in sorted(names):
        meta = json.loads((SRC / f"{name}.json").read_text())
        if name == "beacon_bell":
            groups = defaultdict(list)
            for key, i in meta["frames"].items():
                groups[re.sub(r"_\d+$", "", key)].append([i * meta["w"], 0, meta["w"], meta["h"]])
            png = "beacon_bell.png"
        else:
            png = meta["sheet"]
            groups = {k: v["rects"] for k, v in meta["props"].items()}
        # Manor, vault and cellar door JSONs all refer to one texture.
        assert png == Path(png).name and png.endswith(".png")
        existing = atlases.setdefault(png, groups)
        assert existing == groups, name
    return atlases


def layout(a):
    """The exact 1x footprint in texture coordinates, for masks and comparisons."""
    return a.repeat(2, axis=0).repeat(2, axis=1)


def constrain_contour(rid, t, material, value):
    """C strips the 1x dark border, then redraws a narrower one in the padding.
    Move it to the perimeter of the original footprint. Keep the light-facing rim,
    holes between spokes, isolated sparks and dark lines with no inner face.
    """
    opaque = material >= 0
    edge = opaque & ~ndi.binary_erosion(opaque)
    dark = (material == props.RI["stone"]) & (value <= 0.21)
    old = layout(edge & dark)
    mask = layout(opaque)
    border = old & ~ndi.binary_erosion(mask)
    ref_r, ref_t = layout(material), layout(value)
    # The inside half of a stripped line belongs to the adjacent surface.
    paint = mask & ~old & (rid >= 0)
    if paint.any():
        dist, (iy, ix) = ndi.distance_transform_edt(~paint, return_indices=True)
        grow = old & ~border & (dist <= 1.5)
        rid[grow] = rid[iy[grow], ix[grow]]
        t[grow] = t[iy[grow], ix[grow]]
    rid[~mask | border] = -1
    missing = mask & (rid < 0) & ~border
    rid[missing], t[missing] = ref_r[missing], ref_t[missing]
    props.outline(rid, t)
    missing = mask & (rid < 0)
    rid[missing], t[missing] = ref_r[missing], ref_t[missing]
    rid[~mask] = -1


def finishes(src, key, rid, base, t):
    """Small 2x material accents on the original layout."""
    yy, xx = np.indices(base.shape)
    y, x = yy // 2, xx // 2

    def is_color(c):
        return (src[..., :3] == pal.RGB[c]).all(2)

    if WOOD.search(key):
        # Broken threads along the board, only on open faces.
        board = (rid == props.RI["cloth"]) & (base < 0.8)
        wood = ndi.binary_erosion(board, structure=np.ones((3, 5)))
        t[wood & (yy % 9 == 3) & ((xx + yy * 3) % 37 < 11)] -= 0.075
        t[wood & (yy % 9 == 6) & ((xx - yy * 4) % 41 < 7)] += 0.065
    if BRASS.search(key):
        # A narrow specular band that leans slightly with the metal.
        warm = (rid == props.RI["glow"]) | ((rid == props.RI["cloth"]) & (base >= 0.6))
        t[ndi.binary_erosion(warm) & ((xx + yy // 7) % 23 < 2)] += 0.08

    if key in ROOFS:
        # Match sets_town's 4-row courses, including the alternating nail offset.
        # Two short highlights per shingle. Let the eaves shade the plaster.
        roof = ROOFS[key]
        r = y - (13 if key == "wick_house" else 9)
        hip = np.rint(((src.shape[1] // 2 - 6) // 6) * (1 - r / 33)).astype(int)
        nail = hip + 4 + (r // 4 % 2) * 2
        tile = (x - nail) % 5
        t[r < 35] = 0.2 * t[r < 35] + 0.8 * base[r < 35]
        face = is_color(roof) & (r >= 2) & (r <= 30) & (x > hip + 2)
        t[face & (r % 4 == 1) & (yy % 2 == 0) & (tile < 3)] += 0.1
        t[face & (r % 4 == 3) & (yy % 2 == 1) & (tile >= 3)] -= 0.1
        plaster = is_color("stone") | is_color("mauve")
        wall = plaster & (r >= 35)
        t[wall] = 0.35 * t[wall] + 0.65 * base[wall]
        # Recessed window and door lintels, with a two-pixel shadow under the roof.
        t[wall & ((r < 37) | (x >= src.shape[1] // 2 - 14))] -= 0.1
        t[wall & (r > 38) & np.roll(is_color("plum"), 1, 0)] -= 0.1
    elif key == "door_closed":
        # Each plank runs vertically between iron straps. No reflected blobs.
        leaf = is_color("wine") & (x >= 16) & (x < 64) & (y >= 17)
        plank = (x - np.where(x < 40, 16, 40)) % 5
        t[leaf] = base[leaf]
        t[leaf & (plank == 1) & (xx % 2 == 0) & ((y + x * 3) % 17 < 12)] += 0.1
        t[leaf & (plank == 3) & (xx % 2 == 1) & ((y + x) % 19 < 7)] -= 0.1
    elif key in {"entry_arch", "furnace", "estate_pier"}:
        # Preserve continuous mortar around the terracotta bricks.
        t[:] = base + 0.3 * (t - base)
        brick = is_color("wine")
        t[brick & np.roll(is_color("plum"), 1, 0) & np.roll(brick, -1, 0)] += 0.1
        t[brick & np.roll(is_color("plum"), -1, 1)] -= 0.1
    elif key == "boiler":
        # Copper drum. Follow the curvature without haloing the rivets or gauge.
        t[:] = base + 0.3 * (t - base)
        glint = (x - 18) ** 2 + (y - 10) ** 2 * 4
        t[is_color("wine") & (glint < 110)] += 0.1
        t[is_color("plum") & (x < 17) & (y < 19)] += 0.1
        t[is_color("plum") & ((x >= 38) | (y >= 23))] -= 0.1
    elif key == "banquet_table":
        # Keep place settings clear, fold the hanging cloth beneath them.
        t[:] = base + 0.3 * (t - base)
        t[is_color("mauve") & (y >= 22) & (x % 6 == 5)] += 0.1
        t[is_color("mauve") & (y >= 22) & (x % 6 == 3)] -= 0.1
        t[is_color("stone") & ((y == 20) | (y == 9))] -= 0.1
    elif key.startswith("wingback_"):
        t[:] = base + 0.3 * (t - base)
        t[is_color("wine") & ((y == 4) | (x == 4))] += 0.1
        t[is_color("wine") & ((y == 16) | (x == 17))] -= 0.1
    elif key == "notice_board":
        t[12:28, 8:36] = base[12:28, 8:36]
    elif key in {"garden_wall", "garden_wall_short", "town_pier"}:
        # Keep the low wall's two courses separate, including the pier's carving.
        t[:] = base + 0.3 * (t - base)
        face = is_color("mauve") & (y >= 6)
        t[face & np.roll(is_color("dusk"), 1, 0)] += 0.1
        t[face & np.roll(is_color("dusk"), -1, 1)] -= 0.1
    elif key == "tall_window":
        # A common reflection crossing the panes behind the mullions.
        glass = is_color("deep") | is_color("blue")
        t[glass] = base[glass]
        t[is_color("deep") & np.isin(xx + yy, [42, 43, 44, 45, 46, 52, 84, 85, 86])] += 0.1
    elif key == "velvet_drape":
        # Velvet darkens under the rail, with a soft band across its pleats.
        t[is_color("wine") & (y < 8)] -= 0.1
        t[is_color("wine") & (x % 4 == 3) & (y + x // 3 >= 11) & (y + x // 3 < 17)] += 0.1
        t[is_color("wine") & (y > 28)] -= 0.1
    elif key in {"pantry_creak", "pantry_portrait", "pantry_swing", "pantry_safe_open"}:
        t[:24] = base[:24]  # the clock and status indicators
        # A thin reflection in the portrait glass, clear of the face and hardware.
        t[is_color("deep")] = base[is_color("deep")]
        t[is_color("deep") & (y > 16) & (x >= 22) & ((xx + yy) % 28 < 5)] += 0.1
    elif key == "firebox":
        t[18:] = np.maximum(t[18:], base[18:])
    return np.clip(t, base - 0.13, base + 0.13)


def light_mask(src, sheet, key):
    # Match all colours in the flame ramp and the centres of cool lights.
    if sheet == "beacon_bell" or LIGHT.search(key):
        colors = ("wine", "coral", "apricot", "gold", "cream", "sky", "ice", "rose", "lime")
    else:
        colors = ("cream", "ice")
    return np.logical_or.reduce([(src[..., :3] == pal.RGB[c]).all(2) for c in colors])


def luma(src):
    return src[..., :3].astype(np.int32) @ [2126, 7152, 722]


def paint(frame, sheet, key):
    # C works on individual 1x design frames, and returns material and shade
    # maps including a temporary border. The atlas has no space for that pad.
    r, t, pad = props.redraw2x(frame)
    r, t = r[pad:-pad, pad:-pad].copy(), t[pad:-pad, pad:-pad].copy()
    material, value = props.to_rt(frame)
    src = layout(np.asarray(frame))
    base, original = layout(value), layout(material)
    # C's stone ramp also contains linen, parchment, faces and porcelain.
    # Subtract its seeded flecks there and temper them on actual masonry.
    yy, xx = np.indices(t.shape)
    grain = props.hsh(xx + pad, yy + pad, 3)
    flecks = np.where(grain > 0.93, -0.1, np.where(grain < 0.05, 0.08, 0))
    neutral = (r == original) & (r == props.RI["stone"]) & (base > 0.5) & (abs(t - base) < 0.25)
    t[neutral] -= flecks[neutral] * (0.5 if STONE.search(key) else 1.0)
    # Materials must stay on their own ramp when adding detail. This keeps
    # C's 2x checker dither and corner work intact at material boundaries.
    same = (r == original) & (abs(t - base) < 0.15)
    finish = finishes(src, key, original, base, t.copy())
    t[same] = finish[same]
    constrain_contour(r, t, material, value)
    if WOOD.search(key):
        plum = same & (r == props.RI["cloth"]) & (base == 0.4) & (t < base)
        r[plum] = len(props.NAMES)
        t[plum] += 0.2
    if BRASS.search(key) or key == "wick_house":
        coral = same & (r == props.RI["cloth"]) & (base == 0.8) & (t > base)
        r[coral] = props.RI["glow"]
        t[coral] -= 0.4
    if key == "pantry_wheel":
        # Thin moving spokes share a fixed rim. Burnish the top-left arc
        # without joining the spokes across their single-pixel gaps.
        r[:], t[:] = original, base
        radius = (xx - 8.5) ** 2 + (yy - 8.5) ** 2
        rim = (r == props.RI["glow"]) & (radius >= 60)
        t[rim & (xx + yy < 13)] += 0.1
        t[rim & (xx + yy > 23)] -= 0.1
    dst = pal.quantize(r, t, props.NAMES + ["toad"], ext=True)
    # No dim flames. Retain the exact glass and lettering in both booth layers.
    protect = light_mask(src, sheet, key) & (luma(dst) < luma(src))
    if sheet == "arcade_booth":
        protect[72:100, 22:72] = True
        protect[10:36, :92] = True
    # These portraits and glyphs rely on single-pixel gaps. Keep their
    # features registered while repainting the surrounds and frames.
    elif key in {"portrait_butler", "portrait_choir", "portrait_steward"}:
        protect[8:32, 20:44] = True
    elif key.startswith("gilded_portrait_"):
        protect[14:30, 14:30] = True
    elif key == "steward_portrait":
        protect[20:32, 16:32] = True
    elif key.startswith("music_stand_"):
        protect[6:20, 6:26] = True
    elif key == "writing_desk":
        protect[6:18, 20:48] = True
    elif key in {"pantry_creak", "pantry_portrait", "pantry_swing", "pantry_safe_open"}:
        protect[4:18, 54:86] = True
        if key != "pantry_safe_open":
            protect[34:50, 48:72] = True
    elif key == "key_board":
        protect[8:34, 12:52] = True
    dst[protect] = src[protect]
    return Image.fromarray(dst)


def paint_strip(original, rects, sheet, key):
    frames = [original.crop((x, y, x + w, y + h)) for x, y, w, h in rects]
    src = np.stack([layout(np.asarray(frame)) for frame in frames])
    dst = np.stack([np.asarray(paint(frame, sheet, key)) for frame in frames])
    if len(frames) > 1:
        # A moving leaf or flame changes C's distance field. Don't let that
        # animate a neighbouring stationary pixel. Preserve any exposed outline.
        fixed = (src == src[0]).all(axis=(0, 3))
        unstable = fixed & (dst != dst[0]).any(axis=(0, 3))
        dst[:, unstable] = src[:, unstable]
        assert (dst[:, fixed] == dst[0, fixed]).all()
    return frames, [Image.fromarray(a) for a in dst]


def contact(name, pairs):
    """One frame per prop, choosing the one with most edits. Both halves at exact 4x."""
    font = ImageFont.load_default(size=15)
    title = ImageFont.load_default(size=20)
    cells = []
    for key, (count, idx, before, after) in pairs.items():
        box = before.getbbox()
        if box is None:
            continue
        a, b = before.crop(box), after.crop(tuple(v * 2 for v in box))
        w, h = a.width * 4, a.height * 4
        label = key + (f"  #{idx + 1}" if idx else "") + ("" if count else "  =")
        cell = Image.new("RGB", (max(w * 2 + 40, int(font.getlength(label)) + 20), h + 47), "#36314d")
        draw = ImageDraw.Draw(cell)
        mid = cell.width // 2
        draw.text((mid, 6), label, "#fff4dc" if count else "#c2a7ae", font, anchor="mt")
        draw.line((mid, 28, mid, h + 39), fill="#605675")
        for im, x in ((a, mid - 10 - w), (b, mid + 10)):
            crop = im.resize((w, h), Image.Resampling.NEAREST)
            cell.paste(crop, (x, 34), crop)
        cells.append(cell)
    rows = [[]]
    for cell in sorted(cells, key=lambda c: -c.height):
        if sum(c.width + 6 for c in rows[-1]) + cell.width > 1152:
            rows.append([])
        rows[-1].append(cell)
    page = Image.new("RGB", (max(600, max(sum(c.width + 6 for c in row) for row in rows) + 6),
                             54 + sum(row[0].height + 6 for row in rows)), "#151327")
    draw = ImageDraw.Draw(page)
    draw.text((12, 12), name, "#ffd98c", title)
    draw.text((page.width - 12, 17), "TODAY   /   WIDE 2x      4x      = unchanged", "#c7e5ef", font, anchor="rt")
    y = 54
    for row in rows:
        x = 6
        for cell in row:
            page.paste(cell, (x, y))
            x += cell.width + 6
        y += row[0].height + 6
    page.save(PROOF / f"{name}.png")


def build(png, groups):
    name = Path(png).stem
    original = Image.open(SRC / png).convert("RGBA")
    result = Image.new("RGBA", (original.width * 2, original.height * 2))
    occupied = np.zeros(original.size[::-1], bool)
    pairs = {}
    frames = edits = 0
    for key, rects in groups.items():
        originals, twins = paint_strip(original, rects, name, key)
        for i, (x, y, w, h) in enumerate(rects):
            used = occupied[y:y+h, x:x+w]
            assert used.shape == (h, w) and not used.any(), (name, key, i)
            used[:] = True
            before, after = originals[i], twins[i]
            a, b = layout(np.asarray(before)), np.asarray(after)
            changed = (a != b).any(2)
            assert np.array_equal(a[..., 3], b[..., 3]), (name, key, i)
            assert not (light_mask(a, name, key) & (luma(b) < luma(a))).any(), (name, key, i)
            count = int(changed.sum())
            frames += 1
            edits += int(count > 0)
            if key not in pairs or count > pairs[key][0]:
                pairs[key] = count, i, before, after
            result.paste(after, (x * 2, y * 2))
    alpha = np.asarray(original.getchannel("A"))
    assert not ((alpha > 0) & ~occupied).any(), name
    assert np.array_equal(layout(alpha), np.asarray(result.getchannel("A"))), name
    assert result.size == (original.width * 2, original.height * 2)
    assert {rgba[:3] for _, rgba in result.getcolors() if rgba[3]} <= C_PALETTE
    result.save(OUT / png)
    contact(name, pairs)
    same = [k for k, v in pairs.items() if not v[0]]
    print(f"{name}: {edits}/{frames} frames, {len(pairs)-len(same)}/{len(pairs)} props. Kept: {', '.join(same)}")
    return edits, frames, len(pairs) - len(same), len(pairs)


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True, parents=True)
    PROOF.mkdir(exist_ok=True, parents=True)
    atlases = sheets()
    e, f, c, p = np.sum([build(png, groups) for png, groups in atlases.items()], axis=0)
    print(f"WIDE PROPS PASS. {len(atlases)} PNGs, {e}/{f} frames and {c}/{p} props changed.")
