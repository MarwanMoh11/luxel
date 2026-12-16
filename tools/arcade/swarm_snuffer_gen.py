#!/usr/bin/env python3
"""The swarm Snuffer: a half-size sheet made from the Mire Snuffer (luxel/art/enemies/mire_snuffer.*).

Each 2x2 block of the source becomes one pixel: transparent unless at least two of the four are opaque, else the
most common opaque colour (ties go to the darker one, so outlines survive). Colours stay in the palette.
Writes luxel/arcade/art/swarm_snuffer.png + .json: rows hop front/back/side (the routine clip), then death_pop
(the stagger clip, front). Run from the project root:
  uv run --no-project --with pillow python tools/arcade/swarm_snuffer_gen.py
"""
import json
from collections import Counter
from PIL import Image

SRC = "luxel/art/enemies/mire_snuffer"
OUT = "luxel/arcade/art/swarm_snuffer"
CLIPS = [("hop", "front", "routine"), ("hop", "back", "routine"), ("hop", "side", "routine"),
	("death_pop", "front", "stagger")]


def luma(c):
	return 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]


def half(frame):
	w, h = frame.size
	out = Image.new("RGBA", (w // 2, h // 2), (0, 0, 0, 0))
	for y in range(h // 2):
		for x in range(w // 2):
			px = [frame.getpixel((x * 2 + i, y * 2 + j)) for j in (0, 1) for i in (0, 1)]
			solid = [p for p in px if p[3] >= 128]
			if len(solid) < 2:
				continue
			counts = Counter(p[:3] for p in solid)
			best = max(counts.items(), key=lambda kv: (kv[1], -luma(kv[0])))[0]
			out.putpixel((x, y), best + (255,))
	return out


def main():
	meta = json.load(open(SRC + ".json"))
	sheet = Image.open(SRC + ".png").convert("RGBA")
	fw, fh = meta["frame"]
	ax, ay = meta["anchor"]
	cols = max(meta["animations"][a]["dirs"][d]["frames"] for _, d, a in CLIPS)
	img = Image.new("RGBA", (cols * fw // 2, len(CLIPS) * fh // 2), (0, 0, 0, 0))
	clips = {}
	for row, (name, d, src) in enumerate(CLIPS):
		info = meta["animations"][src]["dirs"][d]
		for k, r in enumerate(info["rects"]):
			small = half(sheet.crop((r[0], r[1], r[0] + r[2], r[1] + r[3])))
			img.paste(small, (k * fw // 2, row * fh // 2))
		clips.setdefault(name, {})[d] = {"row": row, "frames": info["frames"], "ms": info["ms"]}
	img.save(OUT + ".png")
	json.dump({"frame": [fw // 2, fh // 2], "anchor": [ax // 2, ay // 2], "clips": clips}, open(OUT + ".json", "w"),
		indent=1)
	print("swarm_snuffer %dx%d frames %dx%d" % (img.width, img.height, fw // 2, fh // 2))


if __name__ == "__main__":
	main()
