class_name LxSkyDraw
extends RefCounted
## Small pixel-grid drawing helpers for the finale (2 px clusters on the world grid, never 1 px hairlines next to
## 2 px art: the Arcade's "too HD" lesson). Every shape snaps to whole world pixels.


static func ring_px(ci: CanvasItem, c: Vector2, r: float, color: Color, size: float = 2.0) -> void:
	if r < 1.0:
		return
	var n: int = clampi(int(r * 3.15), 12, 600)
	var last := Vector2.INF
	for i: int in n:
		var p: Vector2 = (c + Vector2.from_angle(TAU * float(i) / float(n)) * r).round()
		if p == last:
			continue
		last = p
		ci.draw_rect(Rect2(p - Vector2.ONE * floorf(size * 0.5), Vector2(size, size)), color)


## A 2 px checker fill of a disc (reads as a translucent fill on the pixel grid, no alpha blending needed).
static func dither_disc(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	if r < 2.0:
		return
	var cr: Vector2 = c.round()
	var ir: int = int(r)
	var y: int = -ir
	while y <= ir:
		var hw: int = int(sqrt(maxf(0.0, r * r - float(y * y))))
		var x: int = -hw
		while x <= hw:
			if ((x >> 1) + (y >> 1)) % 2 == 0:
				ci.draw_rect(Rect2(cr + Vector2(x, y), Vector2(2.0, 2.0)), color)
			x += 2
		y += 2


## A straight band of 2 px dots from a to b (lanes, aim lines).
static func dots(ci: CanvasItem, a: Vector2, b: Vector2, color: Color, gap: float = 4.0, size: float = 2.0) -> void:
	var d: float = a.distance_to(b)
	if d < 1.0:
		return
	var n: int = maxi(1, int(d / gap))
	for i: int in n + 1:
		var p: Vector2 = a.lerp(b, float(i) / float(n)).round()
		ci.draw_rect(Rect2(p - Vector2.ONE * floorf(size * 0.5), Vector2(size, size)), color)


## A filled lane (rect rotated along a -> b, width w) with rose edges: the rush's warning.
static func lane(ci: CanvasItem, a: Vector2, b: Vector2, w: float, fill: Color, edge: Color) -> void:
	var d: Vector2 = b - a
	if d.length() < 1.0:
		return
	var n: Vector2 = Vector2(-d.y, d.x).normalized() * w * 0.5
	polygon(ci, PackedVector2Array([(a + n).round(), (b + n).round(), (b - n).round(), (a - n).round()]), fill)
	dots(ci, a + n, b + n, edge, 2.0)
	dots(ci, a - n, b - n, edge, 2.0)
	for end: int in 2:
		var center := a if not end else b
		var front := n.angle() + PI * end
		for j: int in 32:
			var p := center + Vector2.from_angle(front + PI * j / 31.0) * w * 0.5
			ci.draw_rect(Rect2(p.round() - Vector2.ONE, Vector2(2, 2)), edge)
	# chevrons along the lane, pointing the way he will come
	var u: Vector2 = d.normalized()
	var steps: int = int(d.length() / 18.0)
	for i: int in range(1, steps):
		var p: Vector2 = a + u * (float(i) * 18.0)
		var s: Vector2 = Vector2(-u.y, u.x) * 4.0
		dots(ci, p - u * 3.0 + s, p, edge, 2.0)
		dots(ci, p - u * 3.0 - s, p, edge, 2.0)


## A soft light: concentric 2 px checker rings fading out (glow may leave the palette per the Bigscreen rule, but
## these keep palette colours with alpha).
static func glow(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	var cr: Vector2 = c.round()
	var steps: int = 4
	for i: int in steps:
		var rr: float = r * (1.0 - float(i) / float(steps))
		var col: Color = color
		col.a = color.a * (0.25 + 0.75 * float(i) / float(steps)) * 0.45
		oval(ci, cr, rr, rr, col)


## Filled convex silhouettes in whole world-pixel scanlines. Never rasterize a diagonal at display resolution.
## WIDE LOOK: on the 2x art grid (half world px scanlines), as the 2x art round them (LxSkyDraw.fine()).
static func polygon(ci: CanvasItem, points: PackedVector2Array, color: Color) -> void:
	if fine() > 1.0:
		_polygon_fine(ci, points, color, fine())
		return
	var lo := INF
	var hi := -INF
	for p: Vector2 in points:
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
	for row: int in range(floori(lo), ceili(hi)):
		var y := row + 0.5
		var left := INF
		var right := -INF
		var prev := points[-1]
		for p: Vector2 in points:
			if (prev.y <= y) != (p.y <= y):
				var x := lerpf(prev.x, p.x, (y - prev.y) / (p.y - prev.y))
				left = minf(left, x)
				right = maxf(right, x)
			prev = p
		if right >= left:
			ci.draw_rect(Rect2(floorf(left), row, maxf(1.0, ceilf(right) - floorf(left)), 1), color)


static func oval(ci: CanvasItem, center: Vector2, rx: float, ry: float, color: Color) -> void:
	if fine() > 1.0: # the same oval (rows -ry..ry, half widths rounded) on the 2x art grid
		var dd: float = fine()
		var u: float = 1.0 / dd
		var c0: Vector2 = center.round() + Vector2(0.5, 0.5)
		var by: float = float(floori(ry)) + 0.5
		var bx: float = rx + 0.5
		for row: int in range(roundi((c0.y - by) * dd), roundi((c0.y + by) * dd)):
			var v: float = ((float(row) + 0.5) * u - c0.y) / maxf(1.0, ry)
			var hw: float = bx * sqrt(maxf(0.0, 1.0 - v * v))
			var xa: float = roundf((c0.x - hw) * dd) * u
			var xb: float = roundf((c0.x + hw) * dd) * u
			if xb > xa:
				ci.draw_rect(Rect2(xa, float(row) * u, xb - xa, u), color)
		return
	var at := center.round()
	for y: int in range(-floori(ry), floori(ry) + 1):
		var x := roundf(rx * sqrt(maxf(0.0, 1.0 - y * y / maxf(1.0, ry * ry))))
		ci.draw_rect(Rect2(at + Vector2(-x, y), Vector2(2 * x + 1, 1)), color)


## WIDE LOOK (round 2): 2 while the look is on (silhouettes on the 2x art grid), else 1 (every shape as before).
static func fine() -> float:
	return 2.0 if LxWideLook.on() else 1.0


static func _polygon_fine(ci: CanvasItem, points: PackedVector2Array, color: Color, dd: float) -> void:
	var lo := INF
	var hi := -INF
	for p: Vector2 in points:
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
	var u: float = 1.0 / dd
	for row: int in range(floori(lo * dd), ceili(hi * dd)):
		var y := (float(row) + 0.5) * u
		var left := INF
		var right := -INF
		var prev := points[-1]
		for p: Vector2 in points:
			if (prev.y <= y) != (p.y <= y):
				var x := lerpf(prev.x, p.x, (y - prev.y) / (p.y - prev.y))
				left = minf(left, x)
				right = maxf(right, x)
			prev = p
		if right >= left:
			var xa: float = floorf(left * dd) * u
			ci.draw_rect(Rect2(xa, float(row) * u, maxf(u, ceilf(right * dd) * u - xa), u), color)


static func outline(ci: CanvasItem, points: PackedVector2Array, color: Color) -> void:
	for i: int in points.size():
		dots(ci, points[i-1], points[i], color, 1.7)
