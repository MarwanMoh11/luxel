#!/usr/bin/env python3
"""Hurt shapes: where each enemy/boss sprite frame actually has a body, for the player's attacks (D3_HITBOX).

For every actor sheet in luxel/art/{enemies,bosses} (and wick/wick, which the Hollow Wick borrows) this reads each
animation frame, keeps the opaque pixels above the feet (rows below anchor.y + FOOT_SLACK are the baked long
shadow, never body), cuts them into bands about BAND_H px tall, and in each band keeps the runs of columns that are
really filled (a 1 px horizontal line, like a trailing pole, is not a body). Each run becomes a box.

Writes luxel/art/hurt/<dir>/<sheet>.json: {"v": 1, "frames": {"x,y": [x0, y0, x1, y1, x0, y0, ...]}} in frame pixels
(the frame's own top-left), so the game maps them with the anchor, flip and scale it drew the frame with
(LxSpriteSheet records that per foe; LxHurtShape tests against it).

Run after any sheet export:  uv run --no-project --with pillow python tools/epic/hurt_shapes.py [names...]
"""
import json
import math
import os
import sys

from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
ART = os.path.join(ROOT, "luxel", "art")
OUT = os.path.join(ART, "hurt")
SOURCES = ["enemies", "bosses"]
EXTRA = [("wick", "wick")]
BAND_H = 6
FOOT_SLACK = 2  # rows kept below the anchor (feet planted on it)
GAP = 2  # columns of air allowed inside one run


def frame_boxes(img, rect, anchor):
    x, y, w, h = rect
    px = img.load()
    bottom = min(h, int(anchor[1]) + FOOT_SLACK)
    rows = []
    for yy in range(bottom):
        rows.append([px[x + xx, y + yy][3] > 0 for xx in range(w)])
    top = next((i for i, r in enumerate(rows) if any(r)), None)
    if top is None:
        return []
    boxes = []
    for b0 in range(top, bottom, BAND_H):
        b1 = min(bottom, b0 + BAND_H)
        bh = b1 - b0
        thr = 1 if bh < 3 else max(2, math.ceil(bh * 0.3))
        counts = [sum(1 for yy in range(b0, b1) if rows[yy][xx]) for xx in range(w)]
        dense = [c >= thr for c in counts]
        xx = 0
        while xx < w:
            if not dense[xx]:
                xx += 1
                continue
            x0 = xx
            last = xx
            while xx < w and (dense[xx] or (xx - last) <= GAP):
                if dense[xx]:
                    last = xx
                xx += 1
            x1 = last + 1
            ys = [yy for yy in range(b0, b1) if any(rows[yy][x0:x1])]
            if ys:
                boxes.append([x0, ys[0], x1, ys[-1] + 1])
    return boxes


def do_sheet(sub, name):
    jp = os.path.join(ART, sub, name + ".json")
    pp = os.path.join(ART, sub, name + ".png")
    if not (os.path.exists(jp) and os.path.exists(pp)):
        return None
    d = json.load(open(jp))
    anims = d.get("animations")
    if not isinstance(anims, dict):
        return None
    img = Image.open(pp).convert("RGBA")
    default_anchor = d.get("anchor", [0, 0])
    frames = {}
    for an in anims.values():
        if not isinstance(an, dict) or not isinstance(an.get("dirs"), dict):
            continue
        anchor = an.get("anchor", default_anchor) or default_anchor
        for dinfo in an["dirs"].values():
            for r in dinfo.get("rects", []):
                key = "%d,%d" % (r[0], r[1])
                if key in frames or r[2] <= 0 or r[3] <= 0:
                    continue
                frames[key] = [v for b in frame_boxes(img, r, anchor) for v in b]
    if not frames:
        return None
    os.makedirs(os.path.join(OUT, sub), exist_ok=True)
    out = os.path.join(OUT, sub, name + ".json")
    with open(out, "w") as f:
        json.dump({"v": 1, "frames": frames}, f, separators=(",", ":"))
    return out, len(frames), sum(len(b) // 4 for b in frames.values())


def main():
    only = set(sys.argv[1:])
    total = 0
    for sub in SOURCES:
        for fn in sorted(os.listdir(os.path.join(ART, sub))):
            if not fn.endswith(".json"):
                continue
            name = fn[:-5]
            if only and name not in only:
                continue
            r = do_sheet(sub, name)
            if r:
                total += os.path.getsize(r[0])
                print("%s/%s frames=%d boxes=%d" % (sub, name, r[1], r[2]))
    for sub, name in EXTRA:
        if not only or name in only:
            r = do_sheet(sub, name)
            if r:
                total += os.path.getsize(r[0])
                print("%s/%s frames=%d boxes=%d" % (sub, name, r[1], r[2]))
    print("HURT SHAPES DONE bytes=%d" % total)


if __name__ == "__main__":
    main()
