"""Luxel key art for the OpenGame page: Wick's lantern, the only warm light on Bell Isle, held up to the Curfew Keeper
as he drinks the night's lamps; the last letters of LUXEL are being pulled into his bell.

Run from the project root:
	uv run --no-project --with pillow --with numpy python tools/opengame/banner/make_banner.py
Writes publish/opengame/banner/luxel_banner.png (3840x2160), luxel_share.png (1200x630), luxel_banner_1x.png and
gate_art.png (the click-to-play page's backdrop, without the title), and inlines that art into
tools/opengame/jam_web/shell.html between its GATE_DATA markers."""
from __future__ import annotations

import math
import random
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pix  # noqa: E402
from pix import IDX, Cv  # noqa: E402

W, H = 192, 108  # the banner: 192x108 x20 = 3840x2160
SCALE = 20
MX, MY = 4, 2  # scene margin, so the 1200x630 share card is a whole-pixel crop (200x105 x6)
HZ = 62  # the island's far rim
PLAZA = (104, 92, 78, 17)  # sundial plaza: centre, radii
OUT = pix.ROOT / "publish/opengame/banner"

WICK = ("luxel/art/wick/wick.png", "luxel/art/wick/wick.json")
KEEPER = ("luxel/art/enemies/curfew_keeper.png", "luxel/art/enemies/curfew_keeper.json")

# where things stand (feet / anchors)
WICK_FEET = (70, 92)
KEEPER_FEET = (136, 101)
LANTERN = (WICK_FEET[0] - 22 + 33, WICK_FEET[1] - 36 + 28)  # throw/side/1: the lantern held out

RAMP = {
	"pave": ["void", "night", "dusk", "plum", "wine", "coral", "apricot", "gold"],
	"grass": ["void", "night", "pine", "teal", "jade", "lime", "gold"],
	"rim": ["void", "night", "dusk", "plum", "wine", "coral", "apricot"],
}
# one step warmer, used to rim-light sprites by the lantern
WARM = {
	"void": "night", "night": "plum", "dusk": "plum", "plum": "wine", "wine": "coral", "coral": "apricot",
	"apricot": "gold", "gold": "cream", "cream": "cream", "pine": "plum", "teal": "mauve", "jade": "lime",
	"lime": "gold", "deep": "plum", "blue": "mauve", "sky": "ice", "ice": "cream", "mauve": "rose",
	"stone": "apricot", "rose": "apricot",
}
WARM_I = np.array([IDX[WARM[n]] for n in pix.NAMES])


def lantern_light(cv: Cv) -> np.ndarray:
	"""Continuous light level 0..5 on the ground from the lantern (a flattened pool under it)."""
	lx, ly = LANTERN
	dx = (cv.xx + 0.5 - lx) / 62.0
	dy = (cv.yy + 0.5 - (ly + 8)) / 21.0
	d = np.sqrt(dx * dx + dy * dy)
	return np.clip(1.0 - d, 0, 1) ** 0.85 * 6.2


def keeper_shadow(cv: Cv) -> np.ndarray:
	"""The Keeper's shadow from the lantern: thrown long, away from Wick, toward the east."""
	fx, fy = KEEPER_FEET
	ang = math.atan2(fy - (LANTERN[1] + 9), fx - LANTERN[0])
	ux, uy = math.cos(ang), math.sin(ang) * 0.55
	px, py = cv.xx + 0.5 - fx, cv.yy + 0.5 - fy
	along = px * ux + py * uy
	across = -px * uy + py * ux
	width = 9 + along * 0.32
	return (along > -3) & (np.abs(across) < width * 0.5) & (along < 90)


def draw_ground(cv: Cv) -> None:
	"""Bell Isle's lawn at night and the sundial plaza: a paved disc with its worn hour groove, lit only where the
	lantern reaches."""
	rng = random.Random(7)
	mat = np.full((cv.h, cv.w), "grass", dtype=object)
	base = np.zeros((cv.h, cv.w), dtype=float)
	pcx, pcy, prx, pry = PLAZA
	pd = np.sqrt(((cv.xx + 0.5 - pcx) / prx) ** 2 + ((cv.yy + 0.5 - pcy) / pry) ** 2)
	pave = pd <= 1.0
	mat[pave] = "pave"
	base[pave] = 1.0
	# kerb at the plaza's rim, the hour groove, a few slab joints running to the centre
	base[(pd > 0.95) & pave] = 1.0
	base[(np.abs(pd - 0.62) < 0.035)] = 0.0
	ang = np.arctan2((cv.yy + 0.5 - pcy) / pry, (cv.xx + 0.5 - pcx) / prx)
	for k in range(12):
		a = -math.pi + k * math.pi / 6 + 0.13
		m = pave & (pd > 0.66) & (pd < 0.95) & (np.abs(np.angle(np.exp(1j * (ang - a)))) < 0.018 / np.maximum(pd, 0.3))
		base[m] = 0.0
	for _ in range(90):
		x, y = rng.randrange(cv.w), rng.randrange(HZ + 1 + cv.oy, cv.h)
		if pave[y, x] and base[y, x] == 1.0 and rng.random() < 0.5:
			base[y, x] = 0.0 if rng.random() < 0.6 else 2.0
	# grass tufts
	for _ in range(300):
		x, y = rng.randrange(cv.w), rng.randrange(HZ + 2 + cv.oy, cv.h)
		if not pave[y, x]:
			base[y, x] = 1.0
			if rng.random() < 0.5:
				base[y - 1, x] = 1.0
	lq = np.floor(lantern_light(cv) + (cv.bay - 0.5) * 0.5).clip(0, None)
	lev = base + lq
	sh = keeper_shadow(cv)
	lev = np.where(sh, np.minimum(lev, base) - 1.0, lev)
	near = np.sqrt(((cv.xx - KEEPER_FEET[0]) / 26.0) ** 2 + ((cv.yy - KEEPER_FEET[1]) / 8.0) ** 2)
	lev -= np.clip(1.0 - near, 0, 1) * 1.6
	t = np.clip((cv.yy - HZ) / 26.0, 0, 1)
	lev -= np.where(lq > 0, 0.0, (1 - t) * 0.9)
	lvl = np.floor(lev + 0.5).astype(int)
	ground = cv.yy > HZ
	for name in ("pave", "grass"):
		ramp = RAMP[name]
		m = ground & (mat == name)
		ri = np.array([IDX[c] for c in ramp])
		cv.a[m] = ri[np.clip(lvl[m], 0, len(ramp) - 1)]


def draw_sky(cv: Cv) -> None:
	rng = random.Random(3)
	sky = cv.yy <= HZ
	# a faint dusk glow along the far rim, so the Keeper's head reads against it
	for _ in range(80):
		x, y = rng.randrange(-cv.ox, cv.w - cv.ox), rng.randrange(-cv.oy, HZ - 6)
		cv.put(x, y, rng.choice(["dusk", "dusk", "mauve", "deep", "blue"]))
	for x, y, c in [(18, 44, "ice"), (171, 9, "ice"), (150, 33, "sky"), (99, 6, "stone"), (184, 27, "sky"),
	                (6, 30, "stone"), (60, 40, "sky"), (118, 21, "ice")]:
		cv.put(x, y, c)
	for x, y in [(171, 9), (18, 44)]:
		for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
			cv.put(x + dx, y + dy, "deep")


def draw_moon(cv: Cv, cx: float, cy: float, r: float) -> None:
	"""A low, muted moon behind the Keeper: enough to cut his silhouette out of the sky, dimmer than the lantern."""
	d = np.sqrt((cv.xx + 0.5 - cx) ** 2 + (cv.yy + 0.5 - cy) ** 2) / r
	disc = d <= 1.0
	# lit from the upper left; the far side falls back into the night
	lx = ((cv.xx + 0.5 - cx) * -0.6 + (cv.yy + 0.5 - cy) * -0.8) / r
	v = 1.1 + lx * 0.9 - d * 0.35 + (cv.bay - 0.5) * 0.35
	cv.fill(disc, "deep")
	cv.fill(disc & (v > 1.2), "blue")
	cv.fill(disc & (v > 1.9), "sky")
	# a few seas
	for sx, sy, sr in ((-6, 3, 4.5), (5, -5, 3.0), (2, 8, 2.5), (-9, -6, 2.0)):
		sea = disc & (np.sqrt((cv.xx + 0.5 - cx - sx) ** 2 + (cv.yy + 0.5 - cy - sy) ** 2) < sr)
		cv.a[sea] = np.where(cv.a[sea] == IDX["sky"], IDX["blue"], IDX["deep"])
	ring = (d > 1.0) & (d < 1.18) & (cv.bay < 0.3)
	cv.fill(ring, "night")


def draw_far(cv: Cv) -> None:
	"""The island's far rim against the void: a lip of lawn, a few trees in silhouette and, far off, the Grand
	Belfry, where the light must go."""
	rng = random.Random(11)
	for x in range(-cv.ox, cv.w - cv.ox):
		cv.put(x, HZ, "night")
		cv.put(x, HZ + 1, "night")
		if rng.random() < 0.35:
			cv.put(x, HZ - 1, "night")
	def tree(x, h, r):
		for y in range(HZ - h, HZ + 1):
			t = (y - (HZ - h)) / max(h, 1)
			half = int(round(r * math.sin(min(1.0, t * 1.25) * math.pi * 0.5 + 0.0) * (1.0 if t < 0.85 else 0.8)))
			for dx in range(-half, half + 1):
				cv.put(x + dx, y, "night")
	for x, h, r in [(6, 9, 2), (12, 13, 2), (58, 7, 3), (66, 11, 2), (98, 6, 3), (156, 10, 2), (163, 7, 3),
	                (176, 12, 2)]:
		tree(x, h, r)
	# the Belfry
	bx = 9
	for y in range(HZ - 26, HZ + 1):
		half = 3 if y > HZ - 17 else 2
		for x in range(bx - half, bx + half + 1):
			cv.put(x, y, "night")
	for y in range(HZ - 32, HZ - 25):
		cv.put(bx, y, "night")
		if y > HZ - 30:
			cv.put(bx - 1, y, "night")
			cv.put(bx + 1, y, "night")
	cv.put(bx, HZ - 21, "dusk")
	cv.put(bx, HZ - 20, "dusk")
	cv.put(bx - 1, HZ - 20, "night")


def draw_lamp(cv: Cv, x: int, y: int, h: int) -> None:
	"""A snuffed road lamp: post, cold cage, a thread of smoke."""
	for yy in range(y - h, y + 1):
		cv.put(x, yy, "night")
	for dx in (-1, 0, 1):
		cv.put(x + dx, y, "night")
	top = y - h
	for dy in range(4):
		cv.put(x - 1, top - dy, "dusk")
		cv.put(x + 1, top - dy, "night")
		cv.put(x, top - dy, "void")
	for dx in (-2, -1, 0, 1, 2):
		cv.put(x + dx, top - 4, "night")
	cv.put(x, top - 5, "night")
	cv.put(x - 2, top, "night")
	cv.put(x + 2, top, "night")
	for i, (dx, dy) in enumerate([(0, -7), (1, -8), (1, -9), (0, -10)]):
		cv.put(x + dx, top + dy, "dusk" if i < 2 else "night")


SHADE = {
	"void": "void", "night": "void", "dusk": "night", "plum": "dusk", "wine": "plum", "coral": "wine",
	"apricot": "coral", "gold": "apricot", "cream": "cream", "pine": "void", "teal": "pine", "jade": "teal",
	"lime": "jade", "deep": "night", "blue": "deep", "sky": "blue", "ice": "ice", "mauve": "plum",
	"stone": "mauve", "rose": "wine",
}
SHADE_I = np.array([IDX[SHADE[n]] for n in pix.NAMES])
COLD = {"void": "night", "night": "deep", "dusk": "deep", "plum": "deep", "deep": "blue", "mauve": "blue",
        "blue": "sky", "wine": "deep"}
COLD_I = np.array([IDX[COLD.get(n, n)] for n in pix.NAMES])


def cold_eye(spr: np.ndarray, ex: int, ey: int, r: float) -> np.ndarray:
	"""The Keeper's eye lights his own hood: hard rings of cold light on the sprite."""
	out = spr.copy()
	h, w = spr.shape
	for y in range(h):
		for x in range(w):
			v = out[y, x]
			if v < 0 or pix.NAMES[v] in ("ice", "cream"):
				continue
			d = math.hypot(x - ex, (y - ey) * 1.3)
			if d < r * 0.5:
				out[y, x] = COLD_I[COLD_I[v]]
			elif d < r:
				out[y, x] = COLD_I[v]
	return out


def warm_rim(spr: np.ndarray, ax: int, ay: int, feet, strength: int = 2) -> np.ndarray:
	"""Light the sprite's edges that face the lantern, one or two steps warmer (hard bands, no blur)."""
	out = spr.copy()
	h, w = spr.shape
	lx, ly = LANTERN
	for y in range(h):
		for x in range(w):
			v = spr[y, x]
			if v < 0:
				continue
			wx, wy = feet[0] - ax + x, feet[1] - ay + y
			dx, dy = lx - wx, ly - wy
			dist = math.hypot(dx, dy)
			sx, sy = (1 if dx > 0 else -1), (1 if dy > 0 else -1)
			# exposed toward the light?
			edge = (0 <= x - 1 and spr[y, x - 1] < 0) if sx < 0 else (x + 1 < w and spr[y, x + 1] < 0)
			edge2 = (0 <= x - 2 and spr[y, x - 2] < 0) if sx < 0 else (x + 2 < w and spr[y, x + 2] < 0)
			if x == 0 and sx < 0:
				edge = True
			reach = 80
			if dist > reach:
				continue
			if edge:
				c = WARM_I[v]
				if strength > 1 and dist < reach * 0.4:
					c = WARM_I[c]
				out[y, x] = c
			elif edge2 and dist < reach * 0.42:
				out[y, x] = WARM_I[v]
	return out


def tendrils(cv: Cv) -> None:
	"""The Keeper's dark creeping over the paving toward Wick; each reach stops where the lantern's light holds,
	its tip scorched."""
	light = lantern_light(cv)
	rng = random.Random(5)
	fx, fy = KEEPER_FEET
	tx, ty = LANTERN[0], LANTERN[1] + 8
	for k, (ox, oy, bend) in enumerate([(-6, 2, -9), (-3, 6, 6), (-10, -1, -16), (2, 9, 12), (-8, 5, 0)]):
		x0, y0 = fx + ox, fy + oy
		x2, y2 = tx + rng.uniform(-6, 6), ty + rng.uniform(-3, 5) + k
		x1, y1 = (x0 + x2) / 2 + bend * 0.4, (y0 + y2) / 2 + bend * 0.5
		prev = None
		n = 120
		path = []
		for i in range(n):
			t = i / n
			x, y = bezier((x0, y0), (x1, y1), (x2, y2), t)
			x += math.sin(t * 9 + k) * 1.2
			p = (int(round(x)), int(round(y)))
			if p == prev:
				continue
			prev = p
			ax, ay = p[0] + cv.ox, p[1] + cv.oy
			if not (0 <= ax < cv.w and 0 <= ay < cv.h) or light[ay, ax] > 3.9:
				break
			path.append((p, t))
		for j, (p, t) in enumerate(path):
			left = len(path) - j
			wdt = 3 if left > 14 else (2 if left > 5 else 1)
			for dy in range(wdt):
				cv.put(p[0], p[1] + dy - wdt // 2, "void")
		for p, t in path[-2:]:
			cv.put(p[0], p[1], "wine")
		if path:
			cv.put(path[-1][0][0], path[-1][0][1], "coral")


def sprite_mask(cv: Cv, spr: np.ndarray, x: int, y: int) -> np.ndarray:
	m = np.zeros((cv.h, cv.w), dtype=bool)
	h, w = spr.shape
	for sy in range(h):
		for sx in range(w):
			if spr[sy, sx] >= 0 and 0 <= y + sy < cv.h and 0 <= x + sx < cv.w:
				m[y + sy, x + sx] = True
	return m


def bezier(p0, p1, p2, t):
	a = (1 - t) ** 2
	b = 2 * (1 - t) * t
	c = t * t
	return a * p0[0] + b * p1[0] + c * p2[0], a * p0[1] + b * p1[1] + c * p2[1]


def stream(cv: Cv, p0, p1, p2, seed: int, dim: bool = False) -> None:
	"""Stolen light: motes drawn along a curve into the Keeper's bell; they thin, cool and go out near him."""
	rng = random.Random(seed)
	cols = ["apricot", "coral", "wine", "plum"] if dim else ["cream", "gold", "apricot", "coral", "wine", "plum"]
	n = 9 if dim else 26
	ts = [min(0.93, (i + rng.uniform(0.1, 0.9)) / n * 0.93) for i in range(n)]
	for t in ts:
		x, y = bezier(p0, p1, p2, t)
		x, y = int(round(x)), int(round(y + math.sin(t * 11 + seed) * 0.8))
		c = cols[min(len(cols) - 1, int(t * len(cols)))]
		cv.put(x, y, c)
		if t < 0.45 and not dim:  # the brighter motes trail behind them
			x0, y0 = bezier(p0, p1, p2, max(0.0, t - 0.025))
			cv.put(int(round(x0)), int(round(y0)), cols[min(len(cols) - 1, int(t * len(cols)) + 2)])
		if t < 0.2 and not dim:
			cv.put(x, y - 1, cols[1])


LOOK = {
	"lit": ("gold", "cream", "apricot"),
	"dim": ("apricot", "gold", "coral"),
	"ember": ("coral", "apricot", "wine"),
	"cold": ("wine", "coral", "plum"),
	"unlit": ("dusk", "plum", "night"),
}


def luxel(cv: Cv, x: int, y: int, look: str, block: int = 3) -> None:
	body, lit, shade = LOOK[look]
	cv.fill(cv.rect(x - 1, y - 1, x + block + 1, y + block + 1), "night")
	cv.fill(cv.rect(x, y, x + block, y + block), body)
	cv.fill(cv.rect(x + 1, y + block - 1, x + block, y + block), shade)
	cv.fill(cv.rect(x + block - 1, y + 1, x + block, y + block), shade)
	cv.fill(cv.rect(x, y, x + block - 1, y + 1), lit)
	cv.fill(cv.rect(x, y, x + 1, y + block - 1), lit)


def wordmark(cv: Cv, x0: int, y0: int, cell: int, drained: dict) -> dict:
	"""LUXEL in luxels; `drained` maps (col, row) -> look ("gone" leaves the cell empty). Returns cell centres."""
	centres = {}
	cells = []
	for i, ch in enumerate("LUXEL"):
		for gx, gy in pix.glyph(ch):
			cells.append((i * 4 + gx, gy))
	for col, row in sorted(cells):
		look = drained.get((col, row), "lit")
		centres[(col, row)] = (x0 + col * cell + 1, y0 + row * cell + 1)
		if look != "gone":
			luxel(cv, x0 + col * cell, y0 + row * cell, look, cell - 1)
	return centres


AIR = {
	"void": "night", "night": "dusk", "dusk": "plum", "deep": "dusk", "pine": "dusk", "plum": "wine",
	"wine": "coral", "mauve": "rose", "blue": "mauve", "teal": "mauve",
}
AIR_I = np.array([IDX[AIR.get(n, n)] for n in pix.NAMES])


def air_glow(cv: Cv, cx: float, cy: float, r: float, skip=None) -> None:
	"""The lantern's light in the air: hard rings, each one palette step warmer, with a thin dithered seam."""
	d = np.sqrt((cv.xx + 0.5 - cx) ** 2 + ((cv.yy + 0.5 - cy) * 1.1) ** 2) / r
	lvl = np.floor((1.0 - d) * 3.2 + (cv.bay - 0.5) * 0.5).astype(int)
	lvl = np.clip(lvl, 0, 3)
	if skip is not None:
		lvl[skip] = 0
	for _ in range(3):
		m = lvl > 0
		cv.a[m] = AIR_I[cv.a[m]]
		lvl -= 1


def compose(gate: bool = False):
	cv = Cv(W + 2 * MX, H + 2 * MY, ox=MX, oy=MY)
	draw_sky(cv)
	draw_moon(cv, 151, 29, 18)
	draw_ground(cv)
	draw_far(cv)
	lamps = [(22, 80, 16), (184, 74, 12)]
	for lx, ly, lh in lamps:
		draw_lamp(cv, lx, ly, lh)
	# the Keeper: lights-out, his cloak thrown wide; a step darker than the sprite so he looms out of the night,
	# his eye lighting his hood cold, his lantern-side edges caught warm
	k0, (kax, kay) = pix.load_frame(*KEEPER, "lightsout_tell", "front", 4)
	k = np.where(k0 >= 0, SHADE_I[np.maximum(k0, 0)], -1)
	k = np.where((k0 == IDX["ice"]) | (k0 == IDX["cream"]), k0, k)
	k = cold_eye(k, 56, 40, 9)
	k = warm_rim(k, kax, kay, KEEPER_FEET, 2)
	kx, ky = KEEPER_FEET[0] - kax, KEEPER_FEET[1] - kay
	# where the pool reaches his hem, the lantern catches it
	lit = lantern_light(cv)
	for sy in range(k.shape[0]):
		for sx in range(k.shape[1]):
			wx, wy = kx + sx + cv.ox, ky + sy + cv.oy
			if k[sy, sx] >= 0 and 0 <= wx < cv.w and 0 <= wy < cv.h and lit[wy, wx] > 1.2 and ky + sy > 70:
				k[sy, sx] = WARM_I[k[sy, sx]]
	cv.sprite(k, kx, ky)
	tendrils(cv)
	eye = (kx + 56, ky + 40)
	# Wick: the lantern held out toward him
	wk, (wax, way) = pix.load_frame(*WICK, "throw", "side", 1)
	wx, wy = WICK_FEET[0] - wax, WICK_FEET[1] - way
	for i in range(9):  # his small shadow, thrown back from the lantern
		cv.put(WICK_FEET[0] - 4 - i, WICK_FEET[1] + (1 if i > 3 else 0), "night")
		cv.put(WICK_FEET[0] - 4 - i, WICK_FEET[1] - 1 + (1 if i > 3 else 0), "night" if i < 6 else "dusk")
	cv.sprite(wk, wx, wy)
	embers(cv)
	# title: lit west to east, its last lamps being drunk by the Keeper
	cell = 4
	tx, ty = 12, 12
	drained = {
		(13, 0): "dim", (14, 0): "ember", (14, 2): "dim", (14, 4): "dim",
		(16, 0): "ember", (16, 1): "ember", (16, 2): "cold", (16, 3): "cold", (16, 4): "unlit",
		(17, 4): "unlit", (18, 4): "gone",
	}
	ex, ey = centres_of(tx, ty, cell)[(18, 4)]
	curve = [(ex + 1, ey), (ex + 34, ey - 6), (eye[0] - 2, eye[1] - 3)]
	data = {"tx": tx, "ty": ty, "cell": cell, "curve": curve, "eye": eye,
	        "drained": [[c, r, look] for (c, r), look in drained.items()]}
	if gate:  # the web page draws the title and the stolen light itself, animated
		lamp_streams(cv, lamps, eye)
		fade_edges(cv)
		return cv, data
	wordmark(cv, tx, ty, cell, drained)
	cv.text("THE LAST LANTERN", tx + 6, ty + 5 * cell + 6, "stone")
	stream(cv, *curve, 1)
	lamp_streams(cv, lamps, eye)
	return cv, data


def centres_of(x0: int, y0: int, cell: int) -> dict:
	return {(i * 4 + gx, gy): (x0 + (i * 4 + gx) * cell + 1, y0 + gy * cell + 1)
	        for i, ch in enumerate("LUXEL") for gx, gy in pix.glyph(ch)}


def lamp_streams(cv: Cv, lamps, eye) -> None:
	for i, (lx, ly, lh) in enumerate(lamps):
		hx, hy = lx, ly - lh - 2
		mid = ((hx + eye[0]) / 2, min(hy, eye[1]) - 12)
		stream(cv, (hx, hy - 1), mid, (eye[0] + (2 if hx > eye[0] else -2), eye[1] - 2), 2 + i, dim=True)


def fade_edges(cv: Cv) -> None:
	"""For the web page: the scene's edges dither away into the void, so it floats at any window shape."""
	ex = np.minimum(cv.xx + 0.5, W - cv.xx - 0.5) / 10.0
	ey = (H - cv.yy - 0.5) / 12.0
	f = np.clip(np.minimum(ex, ey), 0, 1)
	cv.fill(f < cv.bay, "void")


def embers(cv: Cv) -> None:
	"""A few sparks rising off the lantern."""
	rng = random.Random(9)
	lx, ly = LANTERN
	for i in range(7):
		y = ly - 3 - i * 3 - rng.randint(0, 2)
		x = lx + int(round(math.sin(i * 1.7) * (1 + i * 0.6)))
		cv.put(x, y, ["cream", "gold", "gold", "apricot", "apricot", "coral", "wine"][i])


def main() -> None:
	OUT.mkdir(parents=True, exist_ok=True)
	cv, data = compose()
	full = cv.image(1)
	art = full.crop((MX, MY, MX + W, MY + H))
	art.save(OUT / "luxel_banner_1x.png")
	art.resize((W * SCALE, H * SCALE), pix.Image.NEAREST).save(OUT / "luxel_banner.png", optimize=True)
	# share card 1200x630: the scene 200 wide (its margins included), rows 4..109, x6
	share = full.crop((0, 4, W + 2 * MX, 4 + 105))
	share.resize((1200, 630), pix.Image.NEAREST).save(OUT / "luxel_share.png", optimize=True)
	gcv, data = compose(gate=True)
	gate = gcv.image(1).crop((MX, MY, MX + W, MY + H))
	gate.save(OUT / "gate_art.png", optimize=True)
	patch_shell(OUT / "gate_art.png", data)
	for p in (OUT / "luxel_banner.png", OUT / "luxel_share.png", OUT / "gate_art.png"):
		print(p.name, pix.Image.open(p).size, "off-palette px:", pix.off_palette(p))


def patch_shell(art: Path, data: dict) -> None:
	"""Inline the gate art (a data URI: the page fetches nothing but the game) and the font bits into shell.html."""
	import base64
	import json
	shell = pix.ROOT / "tools/opengame/jam_web/shell.html"
	text = shell.read_text()
	a, b = "/*GATE_DATA*/", "/*END_GATE_DATA*/"
	if a not in text:
		print("shell.html has no", a, "marker: not patched")
		return
	uri = "data:image/png;base64," + base64.b64encode(art.read_bytes()).decode()
	gate = dict(data, art=uri, font=pix.GLYPHS, pal=pix.PAL, w=W, h=H)
	body = "const GATE = " + json.dumps(gate, separators=(",", ":")) + ";"
	text = text[:text.index(a) + len(a)] + "\n" + body + "\n" + text[text.index(b):]
	shell.write_text(text)
	print("shell.html: gate data", len(body), "bytes")


if __name__ == "__main__":
	main()
