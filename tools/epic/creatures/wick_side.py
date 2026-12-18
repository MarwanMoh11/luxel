"""Wick's side view and his empty-handed pose, fixed in place on luxel/art/wick/wick.png (2026-12-18).

Marwan (2026-12-18): "Wick's sideways view, or the view of him without the lantern, looks very awful and awkward",
and the opening shows exactly that frame. What read wrong, and what this pass does:
  1. The folded wing's eye-spot (a 5x5 rose ring round a dark centre) sat mid-belly in every side frame and read as a
     target. It is painted back to wing (wine) with a small coral fleck where the spot was, so the moth hint stays.
  2. Side-on only the near antenna showed: one long swept blade that read as a horn. A thin far antenna (mauve, stone
     tip, night edge) now rises up and forward from the crown, behind everything, so the head reads as the front
     view's V. Not on dash / zip-like frames (the antennae are swept back there).
  3. Without the lantern he was drawn as one frozen frame (the last `throw` frame, clock pinned), a statue that slid
     when he walked, and the side frame's empty hand floated at the chin like a beak. New rows:
       empty_idle (4 x 220 ms, loop)  breathing; side: the hand resting at the belly where it holds the lantern
       empty_walk (6 x 70 ms, loop)   the hop
     built from that same empty-handed frame (after fixes 1-2), front / back / side, appended at the bottom.
Every other pixel is untouched; the pass is idempotent (a second run changes nothing and rebuilds the two rows).
ORDER: run this after every other Wick script except wick_wings.py, which runs after it. wick_hood.py, wick_fists.py, wick_chain.py and the later appenders rebuild the sheet below
their own first row and would drop the empty_* rows; their base frames already carry fixes 1-2 once this has run.
Then refresh the wide-look twin: tools/hd_art/wide_cast_wick.py. 20-colour Last Light palette only.

Run from the repo root:  uv run --no-project --with pillow python tools/epic/creatures/wick_side.py
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import wick_fists as F  # noqa: E402  (shared helpers: palette, no_stub, crouch, hop, _line)

ROOT = Path(__file__).resolve().parents[3]
PNG = ROOT / "luxel/art/wick/wick.png"
JSON = ROOT / "luxel/art/wick/wick.json"
FW, FH = 44, 40
NEW = ["empty_idle", "empty_walk"]
DIRS = ["front", "back", "side"]
THROW_ROW = {"front": 12, "back": 13, "side": 14}
THROW_COL = 3
NAME = {v: k for k, v in F.PAL.items()}
SPOT = {"rose", "coral", "apricot", "night", "ice", "cream"}
# Side anims that get the far antenna (upright poses; swept-back motion frames keep the single antenna).
FAR_ANT = {"idle", "walk", "shoot", "throw", "bare_idle", "bare_walk", "jab_a", "jab_b", "hook", "heavy_wind", "heavy",
           "float", "pickup_lantern", "chain_idle", "chain_walk", "catch_pip", "reunite", "empty_idle", "empty_walk"}
SKIP = ("hood_", "kcloak_")  # the cowl covers head and wing
DARK_FILL = {"night", "dusk"}
OPEN_WINGS = {"fly", "glide", "descend", "clash_hold"}  # wick_wings.py: their wing eye-spots are meant (run it after this)


def px(n: str) -> tuple:
    return F.rgba(n)


def name_at(im: Image.Image, x: int, y: int) -> str | None:
    p = im.getpixel((x, y))
    return NAME.get(p[:3]) if p[3] else None


def soften_spot(im: Image.Image) -> Image.Image:
    """The wing eye-spot below the collar painted back to wine, a small coral fleck left at its centre."""
    out = im.copy()
    rose = {(x, y) for y in range(22, FH) for x in range(FW) if name_at(out, x, y) == "rose"}
    # Rose pixels in clusters (gaps of 1 px bridged): the spot is a compact ring; a hand, Pip or a hem trim nearby is
    # its own cluster and never widens the spot's box.
    clusters: list = []
    while rose:
        stack = [rose.pop()]
        group = []
        while stack:
            q = stack.pop()
            group.append(q)
            for dx in range(-2, 3):
                for dy in range(-2, 3):
                    n = (q[0] + dx, q[1] + dy)
                    if n in rose:
                        rose.discard(n)
                        stack.append(n)
        clusters.append(group)
    for group in clusters:
        if len(group) < 4:  # already softened (the fleck has one rose pixel), or a trim
            continue
        xs = [p[0] for p in group]
        ys = [p[1] for p in group]
        x0, x1, y0, y1 = min(xs), max(xs), min(ys), max(ys)
        if x1 - x0 > 6 or y1 - y0 > 6 or x1 - x0 < 2 or y1 - y0 < 2:  # a ring 3-7 px across (the cheek is 1 px)
            continue
        inner = [name_at(out, x, y) for y in range(y0 + 1, y1) for x in range(x0 + 1, x1)]
        if "night" not in inner and "ice" not in inner:  # a ring round a dark eye, not a patch of rose cloth
            continue
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if name_at(out, x, y) in SPOT:
                    out.putpixel((x, y), px("wine"))
        cx, cy = (x0 + x1) // 2, (y0 + y1) // 2
        for (x, y), c in (((cx, cy), "coral"), ((cx + 1, cy), "coral"), ((cx, cy - 1), "rose"), ((cx + 1, cy + 1), "plum")):
            out.putpixel((x, y), px(c))
    return out


def crown(im: Image.Image) -> tuple[int, int] | None:
    """The top of the hood dome: the first row with coral (rows above are the antennae), its middle."""
    for y in range(FH):
        xs = [x for x in range(FW) if name_at(im, x, y) == "coral"]
        if xs:
            return (min(xs) + max(xs)) // 2, y
    return None


def far_antenna(im: Image.Image) -> Image.Image:
    """A thin antenna behind the near one, rising up and forward from the crown (only into empty pixels)."""
    out = im.copy()
    c = crown(im)
    if c is None:
        return out
    cx, ht = c
    x0, y0, x1, y1 = cx + 1, ht, cx + 5, ht - 5
    add = {p: "mauve" for p in F._line(x0, y0, x1, y1)}
    add[(x1, y1)] = "stone"
    add[(x1 + 1, y1)] = "stone"
    add[(x1 + 1, y1 + 1)] = "rose"
    for (x, y), col in add.items():
        if 0 <= x < FW and 0 <= y < FH and out.getpixel((x, y))[3] == 0:
            out.putpixel((x, y), px(col))
    for (x, y) in list(add):
        for nx, ny in ((x + 1, y), (x, y - 1), (x - 1, y), (x, y + 1)):
            if (nx, ny) not in add and 0 <= nx < FW and 0 <= ny < FH and out.getpixel((nx, ny))[3] == 0:
                out.putpixel((nx, ny), px("night"))
    return out


def rest_hand(im: Image.Image) -> Image.Image:
    """Side: the empty hand resting against the belly (where it holds the lantern), lit from the top-left."""
    out = im.copy()
    x, y = 27, 29
    for (a, b), c in (((x, y), "cream"), ((x + 1, y), "rose"), ((x, y + 1), "rose"), ((x + 1, y + 1), "coral"),
                      ((x, y + 2), "coral")):
        out.putpixel((a, b), px(c))
    for (a, b) in ((x + 2, y), (x + 2, y + 1), (x + 1, y + 2), (x, y + 3)):
        if out.getpixel((a, b))[3] == 0 or name_at(out, a, b) in DARK_FILL:
            out.putpixel((a, b), px("void"))
    return out


def empty_rows(sheet: Image.Image) -> dict:
    out: dict = {}
    for d in DIRS:
        r0 = THROW_ROW[d] * FH
        base = sheet.crop((THROW_COL * FW, r0, THROW_COL * FW + FW, r0 + FH))
        if d == "side":
            base = rest_hand(F.no_stub(base, d))
        idle = [base, base, F.crouch(base), F.crouch(base)]
        walk = [F.hop(base, h) for h in (0, 1, 3, 4, 3, 1)]
        if d == "side":
            idle = [far_antenna(f) for f in idle]
            walk = [far_antenna(f) for f in walk]
        out[d] = {"empty_idle": (idle, [220.0] * 4, True), "empty_walk": (walk, [70.0] * 6, True)}
    return out


def main() -> None:
    sheet = Image.open(PNG).convert("RGBA")
    meta = json.loads(JSON.read_text())
    anims: dict = meta["animations"]
    # Drop the rows this script appended last time (they are the last rows of the sheet).
    old_rows = [r["row"] for n in NEW if n in anims for r in anims[n]["dirs"].values()]
    if old_rows:
        keep = min(old_rows)
        if keep * FH < sheet.height:  # else an appender (wick_clash.py) already cut them off
            assert keep + len(old_rows) == sheet.height // FH, "empty_* rows are not the last rows: rerun order broken"
            sheet = sheet.crop((0, 0, sheet.width, keep * FH))
        for n in NEW:
            anims.pop(n, None)
    changed = 0
    for name, a in anims.items():
        if name.startswith(SKIP) or name in OPEN_WINGS or "side" not in a["dirs"]:
            continue
        for rect in a["dirs"]["side"]["rects"]:
            x, y, w, h = rect
            fr = sheet.crop((x, y, x + w, y + h))
            nf = soften_spot(fr)
            if name in FAR_ANT:
                nf = far_antenna(nf)
            if nf.tobytes() != fr.tobytes():
                sheet.paste(nf, (x, y))
                changed += 1
    per = empty_rows(sheet)
    row = sheet.height // FH
    new = Image.new("RGBA", (sheet.width, (row + len(NEW) * len(DIRS)) * FH), (0, 0, 0, 0))
    new.paste(sheet, (0, 0))
    for name in NEW:
        dirs: dict = {}
        for d in DIRS:
            frames, ms, loop = per[d][name]
            rects = []
            for i, fr in enumerate(frames):
                bx0, by0, bx1, by1 = fr.getbbox()
                assert bx0 > 0 and by0 > 0 and bx1 < FW and by1 < FH, (name, d, i, fr.getbbox())
                new.paste(fr, (i * FW, row * FH))
                rects.append([i * FW, row * FH, FW, FH])
            dirs[d] = {"row": row, "frames": len(frames), "ms": ms, "rects": rects, "emit": [[6.5, -4.5]] * len(frames)}
            row += 1
        anims[name] = {"loop": True, "frame": [FW, FH], "anchor": [22, 36], "dirs": dirs}
    allowed = {tuple(bytes.fromhex(v[1:])) for v in meta["palette"].values()}
    for y in range(new.height):
        for x in range(new.width):
            p = new.getpixel((x, y))
            if p[3] > 0:
                assert p[:3] in allowed and p[3] == 255, (x, y, p)
    meta["sheet_size"] = [new.width, new.height]
    if "wick_side.py" not in meta["notes"]:
        meta["notes"] += ("; side frames: wing spot softened + far antenna, and empty_idle / empty_walk appended last "
                          "(tools/epic/creatures/wick_side.py, run after every other Wick script)")
    new.save(PNG)
    JSON.write_text(json.dumps(meta, indent=1) + "\n")
    print(f"wick_side: {changed} side frames fixed, empty_idle / empty_walk at rows {row - 6}-{row - 1}, "
          f"sheet {new.width}x{new.height}")


if __name__ == "__main__":
    main()
