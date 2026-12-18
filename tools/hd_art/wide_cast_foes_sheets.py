"""Contact sheets for wide_cast_foes.py: today (1x at 4x) beside the twin (2x at 2x), same display size, on a dark
floor, a lit floor and the night (the game's dark: colours x0.45 with a cool tint). One row per sheet: idle, tell,
attack, hurt, death (the first animations whose names match, front view, middle frame).

  uv run --no-project --with pillow --with numpy python tools/hd_art/wide_cast_foes_sheets.py [names...]
Writes docs/fullgame/hdlook/wide/cast_foes/<name>.png and index.png (first frames of all, smaller).
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(__file__))
from wide_cast_foes import SHEETS, SRC, DST, ROOT  # noqa: E402

OUT = os.path.join(ROOT, "docs", "fullgame", "hdlook", "wide", "cast_foes")
PICK = [("idle", ("routine", "idle", "perch", "hang", "sleep", "patrol", "walk")),
        ("tell", ("tell", "windup", "lunge_tell", "sweep_tell", "wind")),
        ("attack", ("commit", "attack", "swing", "lunge", "sweep_commit", "strike", "dive", "peck")),
        ("hurt", ("hurt", "stagger", "reel", "flinch")),
        ("death", ("death", "die", "dead", "fall", "break"))]
BGS = [(61, 44, 92), (194, 167, 174), None]          # dusk floor, stone floor, night


def frames_for(meta):
    anims = meta.get("animations", {})
    picks = []
    for label, keys in PICK:
        got = None
        for k in keys:
            for name in anims:
                if name == k or name.startswith(k) or (k in name and len(k) > 4):
                    got = name
                    break
            if got:
                break
        if not got:
            continue
        dirs = anims[got].get("dirs", {})
        d = dirs.get("front") or next(iter(dirs.values()), None)
        if not d or not d.get("rects"):
            continue
        r = d["rects"][len(d["rects"]) // 2]
        picks.append(("%s:%s" % (label, got), r))
    picks = [(l, tight(r)) for l, r in picks]
    if not picks:                                     # impact sheets: a strip of frames
        fw, fh = meta.get("frame", [40, 40])
        for i in range(min(5, int(meta.get("frames", 5)))):
            picks.append(("f%d" % i, [i * fw, 0, fw, fh]))
    return picks


_SRC_IM = None


def tight(r):
    """The frame rect cropped to its drawn pixels (+2 px), so the sheet shows the creature, not the empty frame."""
    x, y, w, h = r
    a = np.asarray(_SRC_IM.crop((x, y, x + w, y + h)))[..., 3]
    ys, xs = np.nonzero(a)
    if len(xs) == 0:
        return r
    x0, x1 = max(0, xs.min() - 2), min(w, xs.max() + 3)
    y0, y1 = max(0, ys.min() - 2), min(h, ys.max() + 3)
    return [x + x0, y + y0, x1 - x0, y1 - y0]


def night(im):
    a = np.asarray(im).astype(np.float32)
    a[..., :3] = a[..., :3] * np.array([0.42, 0.44, 0.62])
    return Image.fromarray(a.clip(0, 255).astype(np.uint8))


def tile(src_im, r, k, bg):
    x, y, w, h = r
    fr = src_im.crop((x * k, y * k, (x + w) * k, (y + h) * k)).resize((w * 4, h * 4), Image.NEAREST)
    canvas = Image.new("RGBA", fr.size, (13, 11, 30, 255) if bg is None else bg + (255,))
    if bg is None:
        canvas = Image.new("RGBA", fr.size, (43, 34, 70, 255))
    canvas.alpha_composite(fr)
    return night(canvas) if bg is None else canvas


EXTRA = {"curfew_keeper": ["rise", "climb", "eat", "maw_open", "maw_burst", "run", "pounce_air_p2", "devour"],
         "warden": ["bare_routine", "torn_routine", "shield_break", "bare_tell", "lunge_commit"],
         "chandelier": ["swing", "plunge", "fall", "torn", "drink"]}


def extra_picks(meta, names):
    anims = meta.get("animations", {})
    out = []
    for n in names:
        got = n if n in anims else next((k for k in anims if k.startswith(n)), None)
        if not got:
            continue
        dirs = anims[got].get("dirs", {})
        d = dirs.get("front") or next(iter(dirs.values()), None)
        if d and d.get("rects"):
            out.append((got, tight(d["rects"][len(d["rects"]) // 2])))
    return out


def sheet(rel, extra=False):
    meta = json.load(open(os.path.join(SRC, rel + ".json")))
    a = Image.open(os.path.join(SRC, rel + ".png")).convert("RGBA")
    b = Image.open(os.path.join(DST, rel + ".png")).convert("RGBA")
    global _SRC_IM
    _SRC_IM = a
    picks = extra_picks(meta, EXTRA[os.path.basename(rel)]) if extra else frames_for(meta)
    w = max(r[2] for _, r in picks) * 4
    h = max(r[3] for _, r in picks) * 4
    gap = 6
    cols = len(picks)
    W = cols * (2 * w + gap * 3)
    rows = len(BGS)
    H = rows * (h + gap) + 14
    im = Image.new("RGBA", (W, H), (13, 11, 30, 255))
    dr = ImageDraw.Draw(im)
    for c, (label, r) in enumerate(picks):
        x0 = c * (2 * w + gap * 3)
        dr.text((x0 + 2, 2), label + "  (today | twin)", fill=(255, 217, 140, 255))
        for ri, bg in enumerate(BGS):
            y0 = 14 + ri * (h + gap)
            im.alpha_composite(tile(a, r, 1, bg), (x0, y0))
            im.alpha_composite(tile(b, r, 2, bg), (x0 + w + gap, y0))
    os.makedirs(OUT, exist_ok=True)
    p = os.path.join(OUT, os.path.basename(rel) + ("_extra" if extra else "") + ".png")
    im.convert("RGB").save(p)
    return p


if __name__ == "__main__":
    names = sys.argv[1:]
    for rel in SHEETS:
        if names and os.path.basename(rel) not in names:
            continue
        print(sheet(rel))
        if os.path.basename(rel) in EXTRA:
            print(sheet(rel, True))
