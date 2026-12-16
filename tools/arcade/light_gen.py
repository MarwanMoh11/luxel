#!/usr/bin/env python3
"""Draws the Arcade's light effects: one atlas (luxel/arcade/art/light.png) and its table (light.json).

Every sprite is drawn pixel by pixel in the 20 Last Light colours, made to read at 1x on a 320x180 screen.
Run from the project root:
  uv run --no-project --with pillow python tools/arcade/light_gen.py
Then re-import (Godot --headless --editor --quit). Never edit the PNG or JSON by hand.
"""
import json, math, os
from PIL import Image

OUT = "luxel/arcade/art"
PAL = {
	"void": "#0d0b1e", "night": "#211a3b", "dusk": "#3d2c5c", "plum": "#6a3d6f", "wine": "#a0466a",
	"coral": "#e2725b", "apricot": "#f5a96a", "gold": "#ffd98c", "cream": "#fff4dc", "pine": "#1d3d4c",
	"teal": "#2b6b68", "jade": "#4c9e78", "lime": "#a3cf7d", "deep": "#263873", "blue": "#3e6db0",
	"sky": "#78a9da", "ice": "#c7e5ef", "mauve": "#8a6e91", "stone": "#c2a7ae", "rose": "#ec9fa8",
}
RGB = {k: tuple(int(v[i:i + 2], 16) for i in (1, 3, 5)) + (255,) for k, v in PAL.items()}
# Colour keys a shot may carry: [bright, body, dim]
KEYS = {
	"gold": ["cream", "gold", "apricot"], "star": ["cream", "ice", "gold"], "rose": ["cream", "rose", "wine"],
	"lime": ["cream", "lime", "jade"], "sky": ["ice", "sky", "blue"], "coral": ["gold", "coral", "wine"],
	"blue": ["ice", "blue", "deep"],
}
TRAIL_ROWS = ["gold", "star", "rose", "lime", "sky", "coral", "blue"]
SHARD_ROWS = ["rose", "lime", "sky", "coral", "blue"]
NEEDLE_KEYS = ["star", "rose", "lime", "sky", "coral", "blue"]


class Frame:
	def __init__(self, w, h):
		self.w, self.h = w, h
		self.px = {}

	def put(self, x, y, c, over=True):
		x, y = int(round(x)), int(round(y))
		if 0 <= x < self.w and 0 <= y < self.h and (over or (x, y) not in self.px):
			self.px[(x, y)] = c

	def ring(self, cx, cy, r, c, step=1, phase=0, ry=None):
		ry = r if ry is None else ry
		if r < 0.5:
			self.put(cx, cy, c)
			return
		n = max(8, int(2 * math.pi * max(r, ry) * 1.3))
		seen = []
		for i in range(n):
			a = 2 * math.pi * i / n
			p = (int(round(cx + r * math.cos(a))), int(round(cy + ry * math.sin(a))))
			if p not in seen:
				seen.append(p)
		for k, p in enumerate(seen):
			if (k + phase) % step == 0:
				self.put(p[0], p[1], c)

	def disc(self, cx, cy, r, c):
		for y in range(self.h):
			for x in range(self.w):
				if (x - cx) ** 2 + (y - cy) ** 2 <= r * r + 0.25:
					self.put(x, y, c)

	def star(self, cx, cy, arm, c, tip=None, diag=0, dc=None):
		self.put(cx, cy, c)
		for d in range(1, arm + 1):
			col = tip if (tip and d == arm and arm > 1) else c
			for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
				self.put(cx + dx * d, cy + dy * d, col)
		for d in range(1, diag + 1):
			for dx, dy in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
				self.put(cx + dx * d, cy + dy * d, dc or c)

	def line(self, x0, y0, x1, y1, cols):
		"""cols: colour per step from (x0,y0) to (x1,y1)."""
		n = max(len(cols) - 1, 1)
		for i, c in enumerate(cols):
			t = i / n
			self.put(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, c)


SHEETS = {} # name -> dict(frames=[[Frame per frame] per row], size, origin, loop, ms, dirs)


def sheet(name, w, h, origin, loop, ms, rows, dirs=False):
	SHEETS[name] = {"rows": rows, "size": (w, h), "origin": origin, "loop": loop, "ms": ms, "dirs": dirs}


def make(w, h, n, fn):
	out = []
	for k in range(n):
		f = Frame(w, h)
		fn(f, k)
		out.append(f)
	return out


def dir_vec(row):
	a = row * 2 * math.pi / 16 # row 0 = east, clockwise on screen (y down)
	return math.cos(a), math.sin(a)


# ---- the lantern's tells and volleys ---------------------------------------------------------------------------

def flare(f, k):
	c = 7
	if k == 0:
		f.star(c, c, 1, "gold")
		f.put(c, c, "cream")
	elif k == 1:
		f.disc(c, c, 1, "cream")
		f.ring(c, c, 2, "gold")
	elif k == 2:
		f.ring(c, c, 3.5, "apricot", step=2)
		f.disc(c, c, 2, "gold")
		f.disc(c, c, 1, "cream")
	elif k == 3:
		f.ring(c, c, 4.5, "apricot")
		f.ring(c, c, 3.2, "gold")
		f.disc(c, c, 2, "cream")
		f.star(c, c, 6, "gold", tip="cream")
	else:
		f.ring(c, c, 6, "gold", step=3)
		for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
			f.put(c + dx * 6, c + dy * 6, "cream")
			f.put(c + dx * 5, c + dy * 5, "apricot")


def smear(row):
	vx, vy = dir_vec(row)
	def draw(f, k):
		c = 12
		length = [5, 9, 11][k]
		start = [0, 3, 6][k]
		cols_k = [["cream", "gold"], ["gold", "cream"], ["apricot", "gold"]][k]
		px, py = -vy, vx
		for i in range(start, length + 1):
			t = i / length
			col = cols_k[1] if t > 0.7 else cols_k[0]
			if k == 2 and i % 2:
				continue
			f.put(c + vx * i, c + vy * i, col)
			if k == 0 and i < 4:
				f.put(c + vx * i + px, c + vy * i + py, "gold")
				f.put(c + vx * i - px, c + vy * i - py, "gold")
		if k == 1:
			f.put(c + vx * (length + 1), c + vy * (length + 1), "cream")
	return draw


def prism_glint(f, k):
	c = 11
	arm = [3, 7, 10, 5][k]
	f.star(c, c, arm, "cream", tip="sky")
	for d in (arm - 2, arm - 4):
		if d > 1:
			for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
				f.put(c + dx * d, c + dy * d, "rose" if (dx + dy) > 0 else "ice")
	if k in (1, 2):
		f.star(c, c, 0, "cream", diag=2 + k, dc="gold")


# ---- trails ---------------------------------------------------------------------------------------------------

def trail_t0(key):
	b, m, d = KEYS[key]
	def draw(f, k):
		c = 2
		if k == 0:
			f.star(c, c, 1, m)
			f.put(c, c, b)
		elif k == 1:
			f.put(c, c, m)
			f.put(c + 1, c, d)
		elif k == 2:
			f.put(c, c, m)
		else:
			f.put(c, c + 1, d)
	return draw


def trail_needle(key):
	b, m, d = KEYS[key]
	def draw(f, k):
		if k == 0:
			f.put(1, 1, b)
			f.put(0, 1, m)
		elif k == 1:
			f.put(1, 1, m)
		else:
			f.put(1, 1, d)
	return draw


def fly_trail(f, k):
	c = 2
	[lambda: (f.star(c, c, 1, "lime"), f.put(c, c, "gold")), lambda: (f.put(c, c, "lime"), f.put(c, c - 1, "jade")),
		lambda: f.put(c, c, "lime"), lambda: f.put(c, c, "jade"), lambda: f.put(c, c + 1, "teal")][k]()


# ---- impacts --------------------------------------------------------------------------------------------------

def impact(f, k):
	"""A landed hit: a burst that opens into a 2 px ring (the weight of the sprites' own outlines, never a hairline),
	then breaks into four 2x2 chips flung to the corners."""
	c = 8
	if k == 0:
		f.disc(c, c, 3.5, "gold")
		f.disc(c, c, 2, "cream")
	elif k == 1:
		f.ring(c, c, 5, "gold")
		f.ring(c, c, 4, "cream")
		f.disc(c, c, 1.5, "cream")
	elif k == 2:
		f.ring(c, c, 6, "apricot")
		f.ring(c, c, 5, "gold")
		_chips(f, c, 5, "cream")
	elif k == 3:
		f.ring(c, c, 7, "wine")
		f.ring(c, c, 6, "wine")
		_chips(f, c, 6, "gold")
	elif k == 4:
		_chips(f, c, 7, "apricot")
	else:
		_chips(f, c, 7, "wine")


def _chips(f, c, d, col):
	"""Four 2x2 chips on the diagonals, `d` px out from the centre `c`."""
	for s in (-1, 1):
		for t in (-1, 1):
			x, y = c + s * d - (1 if s < 0 else 0), c + t * d - (1 if t < 0 else 0)
			for dx in (0, 1):
				for dy in (0, 1):
					f.put(x + dx, y + dy, col)


def twinkle(f, k):
	arm = [1, 3, 5, 2, 4, 1][k]
	f.star(7, 7, arm, "cream", tip="gold")


def chime(tier):
	rmax = [3.0, 4.5, 6.0][tier]
	def draw(f, k):
		c = 6
		r = rmax * [0.45, 0.8, 1.0, 1.1][k]
		col = ["cream", "gold", "apricot", "wine"][k]
		f.ring(c, c, r, col, step=2 if k == 3 else 1)
		if k < 2:
			f.put(c, c + 1, "gold")
			f.put(c, c, "cream")
	return draw


def toll(size, n):
	rmax = size // 2 - 1
	def draw(f, k):
		c = size // 2
		u = (k + 1) / n
		r = 3 + (rmax - 3) * (1 - (1 - u) ** 2)
		late = u > 0.7
		f.ring(c, c, r, "apricot" if late else "gold", step=2 if u > 0.85 else 1)
		if r > 6:
			f.ring(c, c, r - 2, "wine" if late else "apricot", step=2 if late else 1, phase=1)
		if k < 2:
			f.disc(c, c, 2 - k, "cream")
	return draw


def sting(f, k):
	c = 8
	if k == 0:
		f.star(c, c, 2, "lime")
		f.put(c, c, "cream")
	elif k == 1:
		f.star(c, c, 5, "lime", tip="cream")
	elif k == 2:
		f.star(c, c, 6, "lime", tip="jade", diag=3, dc="lime")
		f.put(c, c, "cream")
	elif k == 3:
		f.star(c, c, 0, "jade", diag=4, dc="jade")
		for d in (5, 6):
			f.put(c + d, c, "jade")
			f.put(c - d, c, "jade")
	else:
		for dx, dy in ((7, 0), (-7, 0), (0, 7), (0, -7)):
			f.put(c + dx, c + dy, "teal")


def heal(f, k):
	cx, cy = 22, 22
	u = k / 9
	rx = 7 + 9 * u
	ry = rx * 0.38
	rise = 6 * u
	col = "lime" if u < 0.4 else "jade" if u < 0.75 else "teal"
	f.ring(cx, cy - rise, rx, col, step=1 if u < 0.6 else 2, ry=ry)
	for i, (ox, sp) in enumerate(((-9, 1.6), (5, 2.1), (11, 1.3), (-3, 2.4), (-13, 1.9))):
		y = cy - 2 - k * sp * 1.4 - i
		if y > 1:
			f.put(cx + ox, y, "cream" if (k + i) % 3 == 0 else "lime")


# ---- fireflies ------------------------------------------------------------------------------------------------

def firefly(f, k):
	c = 5
	glow = [1, 1, 2, 2, 1, 1][k]
	if glow == 2:
		f.ring(c, c, 2.5, "lime", step=2, phase=k)
	f.star(c, c, 1, "gold")
	f.put(c, c, "cream")
	if k % 3 != 2:
		f.put(c - 2, c - 1, "ice")
		f.put(c + 2, c - 1, "ice")
	else:
		f.put(c - 1, c - 2, "stone")
		f.put(c + 1, c - 2, "stone")


def dart(row):
	vx, vy = dir_vec(row)
	def draw(f, k):
		c = 9
		f.star(c, c, 1, "gold")
		f.put(c, c, "cream")
		tail = 7 if k == 0 else 5
		for i in range(2, tail + 1):
			col = "lime" if i < 5 else "jade"
			if k == 1 and i % 2:
				continue
			f.put(c - vx * i, c - vy * i, col)
	return draw


# ---- the weapons' shots ---------------------------------------------------------------------------------------

def shard(key):
	b, m, d = KEYS[key]
	def draw(f, k):
		c = 6
		a = k * math.pi / 4
		ux, uy = math.cos(a), math.sin(a)
		px, py = -uy, ux
		for i in range(-4, 5):
			w = 1 if abs(i) < 3 else 0
			f.put(c + ux * i, c + uy * i, m)
			for j in range(1, w + 1):
				f.put(c + ux * i + px * j, c + uy * i + py * j, d)
		f.put(c + ux * -2, c + uy * -2, b)
		f.put(c + ux * 4, c + uy * 4, b)
	return draw


def needle(key):
	b, m, d = KEYS[key]
	def make_row(row):
		vx, vy = dir_vec(row)
		def draw(f, k):
			c = 14
			f.put(c + vx, c + vy, b)
			f.put(c, c, b)
			for i in range(1, 10):
				col = m if i < 6 else d
				if i >= 7 and (i + k) % 2:
					continue
				f.put(c - vx * i, c - vy * i, col)
			if k % 2 == 0:
				f.put(c + vx * 2, c + vy * 2, "cream")
		return draw
	return make_row


def bolt(key):
	b, m, d = KEYS[key]
	def make_row(row):
		vx, vy = dir_vec(row)
		px, py = -vy, vx
		def draw(f, k):
			c = 6
			f.put(c, c, b)
			f.put(c + vx, c + vy, b)
			for s in (-1, 1):
				f.put(c + px * s, c + py * s, m)
			f.put(c - vx, c - vy, m)
			tail = [4, 5, 4, 3][k]
			for i in range(2, tail + 2):
				f.put(c - vx * i, c - vy * i, m if i < 4 else d)
			if k % 2:
				f.put(c - vx * 2 + px, c - vy * 2 + py, d)
		return draw
	return make_row


def ember(f, k):
	c = 5
	f.disc(c, c + 1, 1, "coral")
	f.put(c, c + 1, "gold")
	f.put(c, c + 2, "apricot")
	tail = [("apricot", 0), ("gold", 1), ("coral", -1), ("apricot", 0)][k]
	f.put(c + tail[1], c - 1, tail[0])
	f.put(c - tail[1], c - 3, "wine" if k % 2 else "coral")
	if k == 1:
		f.put(c + 1, c - 2, "gold")


def moon(row):
	def draw(f, k, n):
		cx, cy = 7, 3
		u = k / max(n - 1, 1)
		col = "ice" if u < 0.3 else "sky" if u < 0.6 else "blue" if u < 0.85 else "deep"
		if row == 2:
			f.star(cx, cy, 2 if u < 0.5 else 1, col)
			if u < 0.3:
				f.put(cx, cy, "cream")
			return
		w = 6 if row == 0 else 4
		for x in range(-w, w + 1):
			t = x / w
			y = cy + round(1.6 * t * t) - (1 if row == 0 else 0)
			if u > 0.6 and (x + k) % 2:
				continue
			f.put(cx + x, y, col)
		if u < 0.35:
			f.put(cx, cy - (1 if row == 0 else 0), "cream")
	return draw


def wake(f, k):
	u = k / 6
	rx = 4 + 9 * u
	col = "ice" if u < 0.3 else "sky" if u < 0.6 else "blue" if u < 0.85 else "deep"
	f.ring(13, 6, rx, col, step=1 if u < 0.6 else 2, ry=rx * 0.38)
	if k < 3:
		f.ring(13, 6, rx * 0.55, "ice" if k == 0 else "sky", step=2, ry=rx * 0.2)


def sip(size, n, colours):
	def draw(f, k):
		c = size // 2
		r = (c - 1) * (1 - k / n) + 0.5
		f.ring(c, c, r, colours[0] if k < n - 2 else colours[1], step=1 if k < n - 1 else 2)
		for i in range(3):
			a = i * 2.1 + k * 0.7
			f.put(c + math.cos(a) * (r + 1), c + math.sin(a) * (r + 1), colours[1])
		if k >= n - 2:
			f.put(c, c, "cream")
	return draw


def build():
	sheet("flare", 15, 15, (7, 7), False, [40, 40, 50, 60, 60], [make(15, 15, 5, flare)])
	sheet("smear", 25, 25, (12, 12), False, [40, 50, 60], [make(25, 25, 3, smear(r)) for r in range(16)], True)
	sheet("prism_glint", 23, 23, (11, 11), False, [40, 50, 60, 70], [make(23, 23, 4, prism_glint)])
	sheet("trail_t0", 5, 5, (2, 2), False, [60, 70, 80, 90], [make(5, 5, 4, trail_t0(k)) for k in TRAIL_ROWS])
	sheet("trail_needle", 3, 3, (1, 1), False, [50, 60, 70], [make(3, 3, 3, trail_needle(k)) for k in TRAIL_ROWS])
	sheet("impact", 17, 17, (8, 8), False, [30, 40, 40, 50, 50, 60], [make(17, 17, 6, impact)])
	sheet("twinkle", 15, 15, (7, 7), False, [50, 60, 60, 50, 60, 70], [make(15, 15, 6, twinkle)])
	sheet("chime", 13, 13, (6, 6), False, [40, 50, 60, 70], [make(13, 13, 4, chime(t)) for t in range(3)])
	for i, (size, n) in enumerate(((33, 8), (43, 9), (53, 10))):
		sheet("toll_%d" % (i + 1), size, size, (size // 2, size // 2), False, [45] * n, [make(size, size, n, toll(size, n))])
	sheet("fly_trail", 5, 5, (2, 2), False, [60, 60, 70, 80, 90], [make(5, 5, 5, fly_trail)])
	sheet("sting", 17, 17, (8, 8), False, [40, 50, 60, 70, 80], [make(17, 17, 5, sting)])
	sheet("heal", 45, 31, (22, 22), False, [60] * 10, [make(45, 31, 10, heal)])
	sheet("firefly", 11, 11, (5, 5), True, [90, 80, 110, 110, 80, 90], [make(11, 11, 6, firefly)])
	sheet("dart", 19, 19, (9, 9), True, [60, 60], [make(19, 19, 2, dart(r)) for r in range(16)], True)
	sheet("shard", 13, 13, (6, 6), True, [60] * 4, [make(13, 13, 4, shard(k)) for k in SHARD_ROWS])
	for key in NEEDLE_KEYS:
		mk = needle(key)
		sheet("needle_" + key, 29, 29, (14, 14), True, [60] * 4, [make(29, 29, 4, mk(r)) for r in range(16)], True)
	for key, look in (("gold", "bolt"), ("star", "bolt_sun")):
		mk = bolt(key)
		sheet(look, 13, 13, (6, 6), True, [60] * 4, [make(13, 13, 4, mk(r)) for r in range(16)], True)
	sheet("moon_t1", 15, 7, (7, 3), False, [70] * 9, [make(15, 7, 9, lambda f, k, r=r: moon(r)(f, k, 9)) for r in range(2)])
	sheet("moon_t2", 15, 7, (7, 3), False, [70] * 12, [make(15, 7, 12, lambda f, k, r=r: moon(r)(f, k, 12)) for r in range(3)])
	sheet("wake", 27, 11, (13, 6), False, [60] * 7, [make(27, 11, 7, wake)])
	sheet("ember", 11, 11, (5, 5), True, [70, 60, 70, 60], [make(11, 11, 4, ember)])
	sheet("sip_small", 11, 11, (5, 5), False, [40, 50, 50, 60], [make(11, 11, 4, sip(11, 4, ["gold", "apricot"]))])
	sheet("sip_large", 15, 15, (7, 7), False, [40, 50, 50, 50, 60], [make(15, 15, 5, sip(15, 5, ["cream", "gold"]))])


def orbits():
	out = {}
	for n in range(1, 7):
		flies = []
		for k in range(n):
			ticks = []
			for t in range(24):
				a = 2 * math.pi * (t / 24 + k / n)
				bob = round(math.sin(2 * math.pi * t / 12 + k * 1.7))
				ticks.append({"dx": round(17 * math.cos(a)), "dy": round(-13 + 7 * math.sin(a)) + bob,
					"behind": math.sin(a) < 0, "frame": t % 6})
			flies.append(ticks)
		out[str(n)] = flies
	return out


def main():
	build()
	width = 1024
	x = y = shelf = 0
	place = {}
	for name in sorted(SHEETS, key=lambda s: -SHEETS[s]["size"][1] * len(SHEETS[s]["rows"])):
		s = SHEETS[name]
		w = s["size"][0] * len(s["rows"][0])
		h = s["size"][1] * len(s["rows"])
		if x + w > width:
			x, y, shelf = 0, y + shelf, 0
		place[name] = (x, y)
		x += w
		shelf = max(shelf, h)
	img = Image.new("RGBA", (width, y + shelf), (0, 0, 0, 0))
	table = {"sheets": {}, "fireflies": {"orbits": orbits()}}
	for name, s in SHEETS.items():
		ox, oy = place[name]
		fw, fh = s["size"]
		for r, frames in enumerate(s["rows"]):
			for k, f in enumerate(frames):
				for (px, py), c in f.px.items():
					img.putpixel((ox + k * fw + px, oy + r * fh + py), RGB[c])
		table["sheets"][name] = {"x": ox, "y": oy, "frame_size": [fw, fh], "origin": list(s["origin"]),
			"loop": s["loop"], "ms": s["ms"], "frames": len(s["rows"][0]), "rows": len(s["rows"]), "dirs": s["dirs"]}
	os.makedirs(OUT, exist_ok=True)
	img.save(os.path.join(OUT, "light.png"))
	with open(os.path.join(OUT, "light.json"), "w") as fh:
		json.dump(table, fh, indent=1)
	print("light.png %dx%d, %d sheets" % (img.width, img.height, len(SHEETS)))


if __name__ == "__main__":
	main()
