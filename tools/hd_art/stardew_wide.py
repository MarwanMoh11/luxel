"""Stardew B ("STARDEW WIDE") into the game's HD test switch, for Marwan to play (2026-12-18).

Writes hd_art/islands/1/overworld_ground.png (today's ground with the mock's hand-textured plaza patch over it, rocks
baked in) and hd_art/props/island1_{props,scenery}.png (the mock's 1x reshade on the plaza props, every frame).
Wick and the Doorman are today's sprites, as in the mock. The art comes from docs/fullgame/hdlook/stardew/ (read only).
Play: Godot --path . res://luxel/luxel.tscn -- demo hd=1 tall=480x270
  uv run --no-project --with pillow --with numpy --with scipy python tools/hd_art/stardew_wide.py
"""
import json, os, sys
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))) + "/"
SD = ROOT + "docs/fullgame/hdlook/stardew"
sys.path.insert(0, SD)
import make, ground, props, pal  # noqa: E402

OUT = ROOT + "hd_art/"
c = make.CANDS["B"]
x0, y0, w, h = c["view"]

# --- ground: the mock's patch (ground + rocks + contact shadows, no plaza props / actors) over today's ground
items = make.ITEMS
make.ITEMS = []                          # rocks and ground only; props stay real sprites in the game
patch, _ = make.build(c)
make.ITEMS = items
patch = np.asarray(patch.convert("RGBA"))
full = Image.open(ROOT + "luxel/art/islands/1/overworld_ground.png").convert("RGBA")
arr = np.asarray(full).copy()
arr[y0:y0 + h, x0:x0 + w] = patch[:, :, :4]
os.makedirs(OUT + "islands/1", exist_ok=True)
Image.fromarray(arr).save(OUT + "islands/1/overworld_ground.png")

# --- props: reshade every frame of the plaza props in their sheets
KEYS = {"luxel/art/props/island1_props": ["rest_shrine", "waystone", "road_lamp"],
        "luxel/art/props/island1_scenery": ["sundial_pillar", "stone_bench"]}
os.makedirs(OUT + "props", exist_ok=True)
for base, keys in KEYS.items():
    d = json.load(open(ROOT + base + ".json"))
    sheet = Image.open(ROOT + base + ".png").convert("RGBA")
    for k in keys:
        e = d["props"][k] if "props" in d else d[k]
        for r in e["rects"]:
            box = (r[0], r[1], r[0] + r[2], r[1] + r[3])
            rid, t = props.reshade1x(sheet.crop(box), True)
            im = Image.fromarray(pal.quantize(rid, t, props.NAMES, True))
            sheet.paste(Image.new("RGBA", im.size, (0, 0, 0, 0)), box[:2])
            sheet.paste(im, box[:2])
    sheet.save(OUT + base.replace("luxel/art/", "") + ".png")
print("stardew wide baked:", sorted(os.path.relpath(os.path.join(a, f), OUT) for a, _, fs in os.walk(OUT) for f in fs))
