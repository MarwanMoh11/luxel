class_name LxHudHearts
extends RefCounted
## Wick's hearts on the HUD (D4M follow-up, his OK 2026-12-05: "bigger hearts"; both blind reviews found the 5x5
## hearts tiny, so fights and the trailer showed no stakes). An 8x7 heart (1.6x the old 5x5) with a 1 px void
## outline that follows the silhouette, on a 9 px pitch, six to a row: six hearts end at x 60, clear of the top boss
## band (x 64); a second row (7-12 hearts) sits 9 px lower. Losing one: the row shakes, the heart flashes cream and
## breaks in two (hud_juice.gd); the last heart breathes slowly (a rose rim that comes and goes; steady with Reduced
## flashes). Only the 20 colours; every rect on whole pixels.

const PITCH: float = 9.0          # x and y step between hearts
const PER_ROW: int = 6
const W: float = 8.0              # heart silhouette size (without the outline)
const H: float = 7.0
const ROW_H: float = 9.0          # one row's footprint with its outline (7 + 2)
## The silhouette, row by row ('#' = heart). Half hearts use the left four columns.
const ROWS: PackedStringArray = [
	".##..##.",
	"########",
	"########",
	"########",
	".######.",
	"..####..",
	"...##...",
]
const SHINE: Array[Vector2] = [Vector2(1, 1), Vector2(2, 1), Vector2(1, 2)]   # rose catch-light, top left
const SHADE: Array[Vector2] = [Vector2(6, 3), Vector2(5, 4), Vector2(4, 5)]     # wine on the lower right

static var _fill: Array[Rect2] = []     # the silhouette as row runs
static var _half: Array[Rect2] = []     # its left half
static var _outline: Array[Rect2] = []  # the 1 px ring round it (silhouette grown by 1, minus the silhouette)


static func slot_pos(origin: Vector2, i: int) -> Vector2:
	return origin + Vector2(float(i % PER_ROW) * PITCH, float(i / PER_ROW) * PITCH)


## Width of the row the hearts take (for whatever sits to their right: the half-lantern count, the spare wick pip,
## LAST HEART), and the height of the whole block.
static func row_w(max_h: int) -> float:
	var cols: int = mini(maxi(max_h, 1), PER_ROW)
	return float(cols - 1) * PITCH + W + 2.0


static func block_h(max_h: int) -> float:
	return ROW_H + (PITCH if max_h > PER_ROW else 0.0)


static func fill_rects() -> Array[Rect2]:
	_build()
	return _fill


static func half_rects() -> Array[Rect2]:
	_build()
	return _half


static func outline_rects() -> Array[Rect2]:
	_build()
	return _outline


static func _on(x: int, y: int) -> bool:
	return y >= 0 and y < ROWS.size() and x >= 0 and x < ROWS[y].length() and ROWS[y][x] == "#"


static func _build() -> void:
	if not _fill.is_empty():
		return
	for y: int in ROWS.size():
		var x: int = 0
		while x < ROWS[y].length():
			if _on(x, y):
				var x0: int = x
				while _on(x, y): x += 1
				_fill.append(Rect2(x0, y, x - x0, 1))
				var hx: int = mini(x, 4)
				if hx > x0: _half.append(Rect2(x0, y, hx - x0, 1))
			else:
				x += 1
	for y: int in range(-1, ROWS.size() + 1):
		for x: int in range(-1, int(W) + 1):
			if _on(x, y): continue
			var near: bool = false
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if _on(x + d.x, y + d.y): near = true
			if near: _outline.append(Rect2(x, y, 1, 1))


## One heart. fill: 1 full, 0.5 half, 0 empty. flash: a cream silhouette (the hit). rim: the outline's colour.
static func draw_heart(ci: CanvasItem, at: Vector2, fill: float, rim: Color, flash: bool = false) -> void:
	var p: Vector2 = at.round()
	var pal: Dictionary = LxPalette.PAL
	for r: Rect2 in outline_rects(): ci.draw_rect(Rect2(p + r.position, r.size), rim)
	for r: Rect2 in fill_rects(): ci.draw_rect(Rect2(p + r.position, r.size), pal["dusk"] as Color)
	if flash:
		for r: Rect2 in fill_rects(): ci.draw_rect(Rect2(p + r.position, r.size), pal["cream"] as Color)
		return
	if fill >= 0.75:
		for r: Rect2 in fill_rects(): ci.draw_rect(Rect2(p + r.position, r.size), pal["coral"] as Color)
		for s: Vector2 in SHADE: ci.draw_rect(Rect2(p + s, Vector2.ONE), pal["wine"] as Color)
		for s: Vector2 in SHINE: ci.draw_rect(Rect2(p + s, Vector2.ONE), pal["rose"] as Color)
	elif fill >= 0.25:
		for r: Rect2 in half_rects(): ci.draw_rect(Rect2(p + r.position, r.size), pal["coral"] as Color)
		for s: Vector2 in SHINE: ci.draw_rect(Rect2(p + s, Vector2.ONE), pal["rose"] as Color)
	else:
		# empty: a plum hollow so the slot still reads as a heart to win back
		ci.draw_rect(Rect2(p + Vector2(1, 1), Vector2(2, 1)), pal["plum"] as Color)
		ci.draw_rect(Rect2(p + Vector2(5, 1), Vector2(2, 1)), pal["plum"] as Color)
