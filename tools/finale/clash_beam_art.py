#!/usr/bin/env python3
"""BEAMFIX: hand-built pixel strips for the sky clash's beam struggle (Wick's light against the Curfew Keeper's dark).

Writes three horizontal strips into luxel/finale/sky/art/ (every frame loops, every pixel a hard colour, no alpha
blends):
  clash_knot.png        40x34 frames, 3 rows of 8: the knot where the beams meet; row 0 his dark pressing (surge),
                        row 1 even, row 2 Wick's light pressing. Dark half on top (his side), light below, a white-hot
                        seam where they grind, shard spikes thrown sideways.
  clash_flare_wick.png  30x22 frames, 6 strong + 6 weak (lantern held / guttering): the muzzle burst on the lantern's
                        top; origin (15, 17). Nothing drawn more than 3 px under the origin (Wick's head stays clear).
  clash_pour_dark.png   34x22 frames, 6: his dark gushing out of the open mouth, narrowing into the beam; origin
                        (17, 2) on the mouth's centre.
Light and effects may leave the 20 colours (DEMO_STANDARDS, Dec 15): white and a hot lime are added for the cores.
Run: uv run --no-project --with pillow python tools/finale/clash_beam_art.py [--preview <dir>]
"""
import math, os, sys
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "luxel", "finale", "sky", "art")

HEX = {
	"void": "0d0b1e", "night": "211a3b", "dusk": "3d2c5c", "plum": "6a3d6f", "wine": "a0466a", "coral": "e2725b",
	"apricot": "f5a96a", "gold": "ffd98c", "cream": "fff4dc", "jade": "4c9e78", "lime": "a3cf7d", "ice": "c7e5ef",
	"sky": "78a9da", "mauve": "8a6e91", "rose": "ec9fa8",
	"white": "ffffff", "hotlime": "dcf59c", "deep": "07060f",
}
C = {k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) + (255,) for k, v in HEX.items()}
CLEAR = (0, 0, 0, 0)
TAU = math.tau


def h(x: int, y: int, s: int = 0) -> float:
	"""Stable 0..1 hash of a pixel."""
	n = (x * 374761393 + y * 668265263 + s * 2246822519) & 0xFFFFFFFF
	n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
	return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def dith(x: int, y: int, level: float) -> bool:
	"""2x2 ordered dither: true on `level` of the pixels."""
	b = ((0, 2), (3, 1))[y & 1][x & 1]
	return level * 4.0 > b + 0.5


# ---- the knot --------------------------------------------------------------------------------------------------

KW, KH = 40, 34


def knot_frame(f: int, n: int, bal: int) -> Image.Image:
	im = Image.new("RGBA", (KW, KH), CLEAR)
	px = im.load()
	cx, cy = KW / 2 - 0.5, KH / 2 - 0.5
	ph = TAU * f / n
	seam0 = cy + bal * 2.5  # dark pressing (+): the seam sinks toward Wick; light pressing (-): it climbs
	rx, ry = 9.5 + abs(bal) * 0.5, 8.0
	shape: dict[tuple[int, int], str] = {}
	for y in range(KH):
		for x in range(KW):
			dx, dy = x - cx, y - cy
			r = math.hypot(dx, dy)
			a = math.atan2(dy, dx)
			re = 1.0 / math.sqrt((math.cos(a) / rx) ** 2 + (math.sin(a) / ry) ** 2)
			R = re + 0.8 * math.sin(3 * a + ph) + 0.5 * math.sin(5 * a - ph) + 0.4 * math.sin(8 * a + 2 * ph)
			seam = seam0 + 1.1 * math.sin(x * 0.6 + ph) + 0.7 * math.sin(x * 1.4 - 2 * ph)
			side_k = max(0.0, 1.0 - abs(math.sin(a)) / 0.30)  # sideways: where the collision sprays out
			spike = side_k * 9.0 * max(0.0, math.sin(5 * a + 2 * ph + (1.7 if dx < 0 else 0.0))) ** 2
			dark = y < seam
			if r > R:
				if r <= R + spike and abs(dy) <= 2.6 and 0 < x < KW - 1:
					tip = (r - R) / max(1.0, spike)
					if dark:
						shape[(x, y)] = "ice" if tip > 0.6 else "wine"
					else:
						shape[(x, y)] = "white" if tip > 0.6 else "gold"
				continue
			rn = r / max(1.0, R)
			ds = y - seam
			if r < 2.2 or abs(ds) <= 0.5 + 0.9 * (1.0 - rn):
				shape[(x, y)] = "white"
				continue
			if abs(ds) <= 1.6 + 0.8 * (1.0 - rn):
				shape[(x, y)] = "cream" if not dark else ("ice" if dith(x, y, 0.5) else "cream")
				continue
			swirl = math.sin(3.0 * (a - ph * (1 if dark else -1)) + r * 0.8)
			if dark:
				if rn > 0.86:
					col = "wine"
				elif rn > 0.74:
					col = "plum" if dith(x, y, 0.5) else "wine"
				elif swirl > 0.55:
					col = "dusk"
				elif swirl < -0.35:
					col = "deep"
				else:
					col = "void"
				if col in ("void", "deep", "dusk") and abs(ds) < 4.0 and h(x, y, f) > 0.8:
					col = "ice"  # his cold crackle catching on the seam
				shape[(x, y)] = col
			else:
				if rn > 0.86:
					col = "jade"
				elif rn > 0.74:
					col = "lime"
				elif swirl > 0.5:
					col = "hotlime"
				elif swirl < -0.4:
					col = "lime"
				else:
					col = "gold"
				shape[(x, y)] = col
	for (x, y), col in shape.items():
		px[x, y] = C[col]
	# a void outline round the light half (it reads over his blazing throat as well as over the night)
	for (x, y), col in shape.items():
		if col in ("jade", "lime", "gold", "white"):
			for ox, oy in ((1, 0), (-1, 0), (0, 1)):
				q = (x + ox, y + oy)
				if q not in shape and 0 <= q[0] < KW and 0 <= q[1] < KH and q[1] > cy - 2:
					px[q[0], q[1]] = C["void"]
	return im


# ---- Wick's muzzle flare ---------------------------------------------------------------------------------------

FW, FH, FOX, FOY = 30, 22, 15, 17


def flare_frame(f: int, n: int, strong: bool) -> Image.Image:
	im = Image.new("RGBA", (FW, FH), CLEAR)
	px = im.load()
	ph = TAU * f / n
	k = 1.0 if strong else 0.55
	core = (3.4 + 0.6 * math.sin(2 * ph)) * k
	hspike = (11.0 + 2.5 * math.sin(ph + 0.6)) * k  # sideways rays
	dspike = (7.0 + 1.5 * math.sin(2 * ph + 1.0)) * k  # up-left / up-right rays
	uspike = (8.0 + 2.0 * math.sin(ph)) * k  # straight up into the beam
	cx, cy = FOX - 0.5, FOY - 0.5
	for y in range(FH):
		if y > FOY + 2:
			continue
		for x in range(FW):
			dx, dy = x - cx, y - cy
			r = math.hypot(dx, dy)
			col = None
			if r <= core * 0.55:
				col = "white"
			elif r <= core:
				col = "cream"
			elif r <= core + 1.2:
				col = "gold"
			elif r <= core + 2.2 and dith(x, y, 0.5):
				col = "lime"
			# rays: thin, two-tone, tips flicker
			if col is None and abs(dy) <= 0.6 and abs(dx) <= hspike:
				col = "cream" if abs(dx) < hspike * 0.55 else ("lime" if (x + f) % 2 else "gold")
			if col is None and dy < 0 and abs(abs(dx) + dy) <= 0.6 and -dy <= dspike:
				col = "gold" if -dy < dspike * 0.7 else "lime"
			if col is None and abs(dx) <= 0.6 and dy < 0 and -dy <= uspike:
				col = "white" if -dy < uspike * 0.5 else "cream"
			if col is None and strong:  # a few motes thrown off the rim
				if core + 3 <= r <= core + 7 and dy < 1 and h(x, y, f * 7 + 1) > 0.93:
					col = "hotlime" if h(x, y, 3) > 0.5 else "gold"
			if col is None and not strong and r <= core + 4 and dy < 0 and h(x, y, f * 5) > 0.9:
				col = "lime"  # the guttering lantern spits
			if col:
				px[x, y] = C[col]
	return im


# ---- the Keeper's dark pouring from his mouth ------------------------------------------------------------------

PW, PH, POX, POY = 34, 22, 17, 2


def pour_frame(f: int, n: int) -> Image.Image:
	im = Image.new("RGBA", (PW, PH), CLEAR)
	px = im.load()
	ph = TAU * f / n
	cx = POX - 0.5
	for y in range(PH):
		u = (y - POY) / (PH - POY)
		if u < 0:
			continue
		# a gush: narrow at the throat, bulging over the lip, narrowing into the beam (half width ~5)
		hw = 5.0 + 6.5 * math.sin(math.pi * min(1.0, u / 0.7)) - 2.0 * (1.0 - u) ** 6
		hw += 0.8 * math.sin(y * 0.7 - 2 * ph) + 0.5 * math.sin(y * 1.7 + ph)
		jag = round(1.4 * math.sin(y * 0.9 + 3 * ph) + 0.8 * math.sin(y * 2.3 - ph))  # crackle line, joined row to row
		prev_jag = round(1.4 * math.sin((y - 1) * 0.9 + 3 * ph) + 0.8 * math.sin((y - 1) * 2.3 - ph))
		lo, hi = min(jag, prev_jag), max(jag, prev_jag)
		for x in range(PW):
			dx = x - cx
			ax = abs(dx)
			if ax > hw + 1.0:
				# drips flung off the gush
				if ax <= hw + 4 and 0.18 < u < 0.7 and h(x, y // 2, f) > 0.94:
					px[x, y] = C["wine"]
				continue
			if ax > hw:
				if dith(x, y, 0.5):
					px[x, y] = C["coral"] if (y + f) % 5 == 0 else C["wine"]
				continue
			en = ax / max(1.0, hw)
			if en > 0.8:
				col = "wine"
			elif en > 0.62:
				col = "plum" if dith(x, y, 0.5) else "night"
			else:
				band = math.sin(y * 0.6 - 2 * ph + dx * 0.25)
				col = "dusk" if band > 0.6 else ("deep" if band < -0.4 else "void")
			if lo <= round(dx) <= hi and u > 0.05:
				col = "ice" if (y + f) % 4 else "white"
			px[x, y] = C[col]
	return im


def strip(frames: list[Image.Image], rows: int = 1) -> Image.Image:
	per = len(frames) // rows
	w, h_ = frames[0].size
	out = Image.new("RGBA", (w * per, h_ * rows), CLEAR)
	for i, fr in enumerate(frames):
		out.paste(fr, ((i % per) * w, (i // per) * h_))
	return out


def main() -> None:
	os.makedirs(OUT, exist_ok=True)
	knot = strip([knot_frame(f, 8, b) for b in (1, 0, -1) for f in range(8)], rows=3)
	flare = strip([flare_frame(f, 6, True) for f in range(6)] + [flare_frame(f, 6, False) for f in range(6)])
	pour = strip([pour_frame(f, 6) for f in range(6)])
	files = {"clash_knot.png": knot, "clash_flare_wick.png": flare, "clash_pour_dark.png": pour}
	for name, im in files.items():
		im.save(os.path.join(OUT, name))
		print("wrote", name, im.size)
	if "--preview" in sys.argv:
		d = sys.argv[sys.argv.index("--preview") + 1]
		os.makedirs(d, exist_ok=True)
		for name, im in files.items():
			bg = Image.new("RGBA", im.size, C["night"])
			bg.alpha_composite(im)
			bg.resize((im.size[0] * 5, im.size[1] * 5), Image.NEAREST).save(os.path.join(d, "prev_" + name))


if __name__ == "__main__":
	main()
