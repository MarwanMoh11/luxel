extends RefCounted
## BEAM2: pixel primitives for the clash (port of the approved mock's PIL calls, work/finale3/beam2/mock/beamlib.py).
## Everything lands on whole world pixels (one game pixel each): rows, scanline-filled polygons and ellipses,
## Bresenham lines. No smooth vectors, so nothing is drawn finer than the game's grid on a big canvas.

const PALKEYS: Array[String] = ["void", "night", "dusk", "plum", "wine", "coral", "apricot", "mauve", "stone", "gold",
	"cream", "jade", "teal", "pine", "lime", "deep", "blue", "sky", "ice"]
static var _pal: Dictionary = {}


## WIDE LOOK (round 2): with the look on, silhouettes (polygons, ellipses) and lines are rasterised on the 2x art grid
## (half a world px), as the 2x art round them is drawn; single dots and bands (glints, debris) stay a world px.
## 1 when the look is off: every call below draws exactly what it drew before.
static func fine() -> float:
	return 2.0 if LxWideLook.on() else 1.0


static func c(key: String, a: float = 1.0) -> Color:
	if _pal.is_empty():
		for k: String in PALKEYS:
			_pal[k] = LxPalette.color(k)
		_pal["mint"] = Color8(0xd9, 0xf2, 0xb8)
		_pal["white"] = Color(1, 1, 1)
	var col: Color = _pal.get(key, Color.MAGENTA)
	col.a = a
	return col


## Inclusive span x0..x1 on row y (PIL rectangle semantics).
static func band(ci: CanvasItem, x0: int, x1: int, y0: int, y1: int, col: Color) -> void:
	if x1 < x0:
		var s: int = x0
		x0 = x1
		x1 = s
	if y1 < y0:
		var s2: int = y0
		y0 = y1
		y1 = s2
	ci.draw_rect(Rect2(x0, y0, x1 - x0 + 1, y1 - y0 + 1), col)


static func dot(ci: CanvasItem, x: int, y: int, col: Color) -> void:
	ci.draw_rect(Rect2(x, y, 1, 1), col)


## Bresenham through whole pixels (a jagged line is still on the grid).
static func line(ci: CanvasItem, a: Vector2i, b: Vector2i, col: Color) -> void:
	if fine() > 1.0:
		_line_fine(ci, a, b, col)
		return
	var dx: int = absi(b.x - a.x)
	var dy: int = -absi(b.y - a.y)
	var sx: int = 1 if a.x < b.x else -1
	var sy: int = 1 if a.y < b.y else -1
	var err: int = dx + dy
	var x: int = a.x
	var y: int = a.y
	for _i: int in 512:
		dot(ci, x, y, col)
		if x == b.x and y == b.y:
			return
		var e2: int = 2 * err
		if e2 >= dy:
			err += dy
			x += sx
		if e2 <= dx:
			err += dx
			y += sy


## Bresenham on the 2x art grid between the two world pixels' centres: a one-art-px line.
static func _line_fine(ci: CanvasItem, a: Vector2i, b: Vector2i, col: Color) -> void:
	var dd: int = int(fine())
	var x: int = a.x * dd + dd / 2
	var y: int = a.y * dd + dd / 2
	var x1: int = b.x * dd + dd / 2
	var y1: int = b.y * dd + dd / 2
	var dx: int = absi(x1 - x)
	var dy: int = -absi(y1 - y)
	var sx: int = 1 if x < x1 else -1
	var sy: int = 1 if y < y1 else -1
	var err: int = dx + dy
	var u: float = 1.0 / float(dd)
	for _i: int in 1024:
		ci.draw_rect(Rect2(float(x) * u, float(y) * u, u, u), col)
		if x == x1 and y == y1:
			return
		var e2: int = 2 * err
		if e2 >= dy:
			err += dy
			x += sx
		if e2 <= dx:
			err += dx
			y += sy


static func polyline(ci: CanvasItem, pts: Array, col: Color) -> void:
	for i: int in pts.size() - 1:
		line(ci, pts[i], pts[i + 1], col)


## Scanline fill of a closed polygon, one rect per covered row span (sampled at the pixel row's centre).
static func poly(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	var n: int = pts.size()
	if n < 3:
		return
	if fine() > 1.0:
		_poly_fine(ci, pts, col, fine())
		return
	var y0: float = pts[0].y
	var y1: float = pts[0].y
	for p: Vector2 in pts:
		y0 = minf(y0, p.y)
		y1 = maxf(y1, p.y)
	for y: int in range(floori(y0), ceili(y1) + 1):
		var yc: float = float(y) + 0.5
		var xs: PackedFloat32Array = PackedFloat32Array()
		for i: int in n:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[(i + 1) % n]
			if (a.y <= yc and b.y > yc) or (b.y <= yc and a.y > yc):
				xs.append(a.x + (yc - a.y) / (b.y - a.y) * (b.x - a.x))
		if xs.size() < 2:
			continue
		xs.sort()
		var k: int = 0
		while k + 1 < xs.size():
			var xa: int = roundi(xs[k])
			var xb: int = roundi(xs[k + 1]) - 1
			if xb >= xa:
				ci.draw_rect(Rect2(xa, y, xb - xa + 1, 1), col)
			k += 2


## poly() on the 2x art grid: scanlines every half world px, spans snapped to half world px.
static func _poly_fine(ci: CanvasItem, pts: PackedVector2Array, col: Color, dd: float) -> void:
	var n: int = pts.size()
	var y0: float = pts[0].y
	var y1: float = pts[0].y
	for p: Vector2 in pts:
		y0 = minf(y0, p.y)
		y1 = maxf(y1, p.y)
	var u: float = 1.0 / dd
	for row: int in range(floori(y0 * dd), ceili((y1 + 1.0) * dd) + 1):
		var yc: float = (float(row) + 0.5) * u
		var xs: PackedFloat32Array = PackedFloat32Array()
		for i: int in n:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[(i + 1) % n]
			if (a.y <= yc and b.y > yc) or (b.y <= yc and a.y > yc):
				xs.append(a.x + (yc - a.y) / (b.y - a.y) * (b.x - a.x))
		if xs.size() < 2:
			continue
		xs.sort()
		var k: int = 0
		while k + 1 < xs.size():
			var xa: float = roundf(xs[k] * dd) * u
			var xb: float = roundf(xs[k + 1] * dd) * u
			if xb > xa:
				ci.draw_rect(Rect2(xa, float(row) * u, xb - xa, u), col)
			k += 2


static func tri(ci: CanvasItem, a: Vector2, b: Vector2, d: Vector2, col: Color) -> void:
	poly(ci, PackedVector2Array([a.round(), b.round(), d.round()]), col)


## Filled ellipse centred on a pixel (PIL ellipse [cx-rx, cy-ry, cx+rx, cy+ry]).
static func ellipse(ci: CanvasItem, cx: int, cy: int, rx: int, ry: int, col: Color) -> void:
	if rx <= 0 or ry <= 0:
		dot(ci, cx, cy, col)
		return
	if fine() > 1.0: # the same ellipse (centre on the pixel's centre, rx + 0.5 by ry + 0.5) on the 2x art grid
		var dd: float = fine()
		var u: float = 1.0 / dd
		var ccx: float = float(cx) + 0.5
		var ccy: float = float(cy) + 0.5
		var bx: float = float(rx) + 0.5
		var by: float = float(ry) + 0.5
		for row: int in range(roundi((ccy - by) * dd), roundi((ccy + by) * dd)):
			var v: float = ((float(row) + 0.5) * u - ccy) / by
			var hw: float = bx * sqrt(maxf(0.0, 1.0 - v * v))
			var xa: float = roundf((ccx - hw) * dd) * u
			var xb: float = roundf((ccx + hw) * dd) * u
			if xb > xa:
				ci.draw_rect(Rect2(xa, float(row) * u, xb - xa, u), col)
		return
	for dy: int in range(-ry, ry + 1):
		var k: float = 1.0 - pow(float(dy) / (float(ry) + 0.5), 2.0)
		var hw: int = roundi(float(rx) * sqrt(maxf(0.0, k)))
		ci.draw_rect(Rect2(cx - hw, cy + dy, hw * 2 + 1, 1), col)


## A short arc of single pixels on an ellipse (degrees, clockwise from +x as PIL).
static func arc(ci: CanvasItem, cx: int, cy: int, rx: int, ry: int, a0: float, a1: float, col: Color) -> void:
	var steps: int = maxi(4, int((a1 - a0) / 360.0 * TAU * float(maxi(rx, ry))))
	var last := Vector2i(-99999, -99999)
	for i: int in steps + 1:
		var a: float = deg_to_rad(lerpf(a0, a1, float(i) / float(steps)))
		var q := Vector2i(cx + roundi(cos(a) * rx), cy + roundi(sin(a) * ry))
		if q != last:
			dot(ci, q.x, q.y, col)
			last = q


static func rng(seed_v: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	return r
