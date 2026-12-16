"""The jam build's icon: Wick's own idle frame (luxel/art/wick) in a pool of lantern light, 40x40 scaled x6.
cd <project> && uv run --no-project --with pillow python tools/opengame/make_jam_icon.py
"""
import json, math
from PIL import Image

PAL = {"void": (13, 11, 30), "night": (33, 26, 59), "plum": (106, 61, 111), "gold": (255, 217, 140)}
meta = json.load(open("luxel/art/wick/wick.json"))
front = meta["animations"]["idle"]["dirs"]["front"]
x, y, w, h = front["rects"][0]
ex, ey = front["emit"][0]
ax, ay = meta["animations"]["idle"]["anchor"]
sheet = Image.open("luxel/art/wick/" + meta["sheet"]).convert("RGBA")
wick = sheet.crop((x, y, x + w, y + h))
box = wick.getbbox()
wick = wick.crop(box)
S = 40
img = Image.new("RGBA", (S, S), PAL["void"] + (255,))
px = img.load()
ox = (S - wick.width) // 2
oy = (S - wick.height) // 2 + 1
lx, ly = ox + (ax + ex - box[0]), oy + (ay + ey - box[1])
for j in range(S):
	for i in range(S):
		d = math.hypot(i + 0.5 - lx, j + 0.5 - ly)
		c = math.hypot(i + 0.5 - S / 2, j + 0.5 - S / 2 - 1)
		if d < 5:
			px[i, j] = PAL["plum"] + (255,) if d < 3.5 or (i + j) % 2 == 0 else PAL["night"] + (255,)
		elif c < 19:
			px[i, j] = PAL["night"] + (255,) if c < 15 or (i + j) % 2 == 0 else PAL["void"] + (255,)
img.alpha_composite(wick, (ox, oy))
for dx, dy in ((0, 0), (1, 0), (0, 1), (-1, 0), (0, -1)):
	gx, gy = int(lx) + dx, int(ly) + dy
	if 0 <= gx < S and 0 <= gy < S and px[gx, gy][3] == 255 and px[gx, gy][:3] in (PAL["plum"], PAL["night"]):
		px[gx, gy] = PAL["gold"] + (255,)
img.resize((S * 6, S * 6), Image.NEAREST).save("luxel/art/ui/jam_icon.png")
print("wrote luxel/art/ui/jam_icon.png", img.size, "lantern at", (round(lx, 1), round(ly, 1)))
