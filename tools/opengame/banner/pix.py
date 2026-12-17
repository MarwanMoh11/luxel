"""Pixel kit for the OpenGame key art: a palette-index canvas in the 20 Last Light colours.

Every image is drawn small and scaled up by a whole number (nearest), so each art pixel is a square.
Pixel sources are the jam build's own art (luxel/art) and font bits (luxel/ui/pixel_font.gd)."""
from __future__ import annotations

import json
import re
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[3]

PAL = {
	"void": "0d0b1e", "night": "211a3b", "dusk": "3d2c5c", "plum": "6a3d6f", "wine": "a0466a",
	"coral": "e2725b", "apricot": "f5a96a", "gold": "ffd98c", "cream": "fff4dc", "pine": "1d3d4c",
	"teal": "2b6b68", "jade": "4c9e78", "lime": "a3cf7d", "deep": "263873", "blue": "3e6db0",
	"sky": "78a9da", "ice": "c7e5ef", "mauve": "8a6e91", "stone": "c2a7ae", "rose": "ec9fa8",
}
NAMES = list(PAL)
IDX = {n: i for i, n in enumerate(NAMES)}
RGB = np.array([[int(h[i:i + 2], 16) for i in (0, 2, 4)] for h in PAL.values()], dtype=np.uint8)
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=float) / 16.0 + 1 / 32


def font_bits() -> dict[str, str]:
	src = (ROOT / "luxel/ui/pixel_font.gd").read_text()
	block = src[src.index("GLYPH_BITS"):]
	block = block[:block.index("}")]
	return dict(re.findall(r'"(.)": "([.#]{15})"', block))


GLYPHS = font_bits()


def glyph(ch: str) -> list[tuple[int, int]]:
	bits = GLYPHS.get(ch, "")
	return [(i % 3, i // 3) for i, b in enumerate(bits) if b == "#"]


class Cv:
	def __init__(self, w: int, h: int, bg: str = "void", ox: int = 0, oy: int = 0):
		"""(ox, oy): where scene coordinate (0, 0) sits in the array, so a scene can carry a margin."""
		self.w, self.h, self.ox, self.oy = w, h, ox, oy
		self.a = np.full((h, w), IDX[bg], dtype=np.int16)
		gy, gx = np.mgrid[0:h, 0:w]
		self.yy, self.xx = gy - oy, gx - ox
		self.bay = BAYER[gy & 3, gx & 3]

	def put(self, x: int, y: int, c: str) -> None:
		x, y = x + self.ox, y + self.oy
		if 0 <= x < self.w and 0 <= y < self.h:
			self.a[y, x] = IDX[c]

	def fill(self, mask, c: str) -> None:
		self.a[mask] = IDX[c]

	def ell(self, cx, cy, rx, ry):
		return ((self.xx + 0.5 - cx) / rx) ** 2 + ((self.yy + 0.5 - cy) / ry) ** 2 <= 1.0

	def rect(self, x0, y0, x1, y1):
		return (self.xx >= x0) & (self.xx < x1) & (self.yy >= y0) & (self.yy < y1)

	def sprite(self, spr: np.ndarray, x: int, y: int) -> None:
		"""spr: index array, -1 = transparent; (x, y) = top-left."""
		h, w = spr.shape
		x, y = x + self.ox, y + self.oy
		for sy in range(h):
			ty = y + sy
			if not 0 <= ty < self.h:
				continue
			for sx in range(w):
				v = spr[sy, sx]
				tx = x + sx
				if v >= 0 and 0 <= tx < self.w:
					self.a[ty, tx] = v

	def text(self, s: str, x: int, y: int, c: str, outline: str | None = "night") -> None:
		pts = []
		for i, ch in enumerate(s):
			pts += [(x + i * 4 + gx, y + gy) for gx, gy in glyph(ch)]
		if outline:
			for px, py in pts:
				for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1), (1, 1)):
					self.put(px + dx, py + dy, outline)
		for px, py in pts:
			self.put(px, py, c)

	def image(self, scale: int = 1) -> Image.Image:
		im = Image.fromarray(RGB[self.a], "RGB")
		return im.resize((self.w * scale, self.h * scale), Image.NEAREST) if scale > 1 else im


def load_frame(png: str, js: str, anim: str, direction: str, n: int, flip: bool = False):
	"""Returns (index array with -1 transparent, anchor (x, y))."""
	meta = json.loads((ROOT / js).read_text())
	a = meta["animations"][anim]
	r = a["dirs"][direction]["rects"][n]
	im = np.array(Image.open(ROOT / png).convert("RGBA"))[r[1]:r[1] + r[3], r[0]:r[0] + r[2]]
	out = np.full(im.shape[:2], -1, dtype=np.int16)
	lut = {tuple(c): i for i, c in enumerate(RGB.tolist())}
	for y in range(im.shape[0]):
		for x in range(im.shape[1]):
			if im[y, x, 3] > 0:
				out[y, x] = lut[tuple(im[y, x, :3].tolist())]
	ax, ay = a["anchor"]
	if flip:
		out = out[:, ::-1].copy()
		ax = out.shape[1] - ax
	return out, (ax, ay)


def off_palette(path: Path) -> int:
	a = np.array(Image.open(path).convert("RGB")).reshape(-1, 3)
	ok = np.zeros(len(a), dtype=bool)
	for c in RGB:
		ok |= (a == c).all(axis=1)
	return int((~ok).sum())
