class_name LxHollowPit
extends RefCounted
## FINALE2 HOLLOWFIX (review item 3): the floor giving way under Wick in the pull. Round 1 drew a dashed oval rim, which
## read as a UI selection ring. Now a real break: a jagged hole whose far wall drops away in shadow (depth, the link's
## glow catching its top), the near floor slab's broken edge in front of him, slabs round the rim tipping in and
## dropping into the dark, chips falling away, dust puffing up. All on whole pixels in palette colours.
## c = the hole's centre, g = 0..1 how far it has opened, age = seconds since it gave, rx/ry = its full half-size.

const N: int = 26


static func _h(i: int, k: int) -> float: # a fixed jitter per point (no RNG: the same break every time)
	return fposmod(sin(float(i) * 12.9898 + float(k) * 78.233) * 43758.5453, 1.0)


static func _col(key: String, a: float = 1.0) -> Color:
	return Color(LxPalette.color(key), a)


## Behind Wick: the dark of the hole, its far wall, the rim slabs tipping in, the chips.
static func draw_back(cv: CanvasItem, c: Vector2, g: float, age: float, rx: float, ry: float, glow: float) -> void:
	if g <= 0.0:
		return
	var o := _scaled(c, g, rx, ry)
	_poly(cv, o, _col("void"))
	# the far wall: the north half's edge carried down into the dark (stone face lit by the link, then shadow)
	var depth := roundf(minf(ry * g * 0.9, 9.0))
	for i: int in N:
		var a := float(i) / float(N) * TAU
		if sin(a) > -0.15:
			continue
		var p := o[i]
		var q := o[(i + 1) % N]
		var face := PackedVector2Array([p, q, q + Vector2(0, depth), p + Vector2(0, depth)])
		_poly(cv, face, _col("night"))
		if absf(cos(a)) < 0.55: # only the middle of the far face catches the link's glow; its ends go dark
			cv.draw_line(p + Vector2(0, 1), q + Vector2(0, 1), _col("dusk" if glow < 0.4 else "plum"), 1.0)
		if i % 3 == 0: # strata lines down the face
			cv.draw_line(p + Vector2(0, 3), p + Vector2(0, depth - 1.0), _col("void", 0.8), 1.0)
	# the broken floor round the hole: cracked plates sagging toward it (darker than the floor, split by void seams), so
	# the break runs into the floor instead of sitting on it like a ring
	for i: int in 9:
		var a := (float(i) + 0.5 * _h(i, 9)) / 9.0 * TAU
		var r0 := Vector2(cos(a) * rx, sin(a) * ry) * g
		var p0 := c + r0 * 0.98
		var p1 := c + r0 * (1.25 + 0.2 * _h(i, 10))
		var side := Vector2(-r0.y, r0.x).normalized() * (3.0 + 2.0 * _h(i, 11)) * g
		_poly(cv, PackedVector2Array([(p0 - side).round(), (p0 + side).round(), (p1 + side * 0.6).round(), (p1 - side * 0.6).round()]), _col("night", 0.55))
		cv.draw_line(p0.round(), p1.round() + Vector2(1, 0), _col("void", 0.9), 1.0)
	# slabs round the rim tipping in: each hinges on the rim, its top face foreshortening as it tips, then it drops
	for i: int in 7:
		var a := (float(i) + 0.3 * _h(i, 4)) / 7.0 * TAU
		var k := clampf((age - 0.04 * float(i)) / 0.75, 0.0, 1.0)
		if k <= 0.0 or k >= 1.0:
			continue
		var rim := c + Vector2(cos(a) * rx * g, sin(a) * ry * g) * 0.92
		var inward := (c - rim).normalized()
		var tang := Vector2(-inward.y, inward.x)
		var w := 3.0 + 3.0 * _h(i, 5)
		var tip := clampf(k * 2.2, 0.0, 1.0) # tipping (first half), then falling (second)
		var fall := clampf(k * 2.0 - 1.0, 0.0, 1.0)
		var base := rim + inward * 6.0 * fall + Vector2(0, 10.0 * fall * fall)
		var reach := 5.0 * (1.0 - tip) + 2.0
		var quad := PackedVector2Array([
			(base - tang * w).round(), (base + tang * w).round(),
			(base + tang * w * 0.8 + inward * reach + Vector2(0, 2.0 * tip)).round(),
			(base - tang * w * 0.8 + inward * reach + Vector2(0, 2.0 * tip)).round()])
		var shade := "stone" if tip < 0.4 else ("mauve" if fall < 0.4 else "dusk")
		_poly(cv, quad, _col(shade, 1.0 - 0.6 * fall))
		cv.draw_line(quad[0], quad[1], _col("void", 1.0 - fall), 1.0) # its cut edge
	# chips falling away into the dark, shrinking and darkening as they go down
	for i: int in 14:
		var a := _h(i, 6) * TAU
		var k := clampf((age - 0.05 * float(i % 6)) / 0.9, 0.0, 1.0)
		if k <= 0.0 or k >= 1.0:
			continue
		var p := c + Vector2(cos(a) * rx * g * 0.8, sin(a) * ry * g * 0.8) * (1.0 - 0.6 * k) + Vector2(0, ry * g * 0.7 * k * k)
		var sz := roundf(3.0 - 2.0 * k)
		cv.draw_rect(Rect2(p.round(), Vector2(sz, sz)), _col("stone" if k < 0.3 else ("mauve" if k < 0.6 else "dusk")))


## In front of Wick (over his legs as he hangs): the near slab's broken edge with its thickness, and the dust.
static func draw_front(cv: CanvasItem, c: Vector2, g: float, age: float, rx: float, ry: float) -> void:
	if g <= 0.0:
		return
	var o := _scaled(c, g, rx, ry)
	for i: int in N:
		var a := float(i) / float(N) * TAU
		if sin(a) < 0.1:
			continue
		var p := o[i]
		var q := o[(i + 1) % N]
		var slab := PackedVector2Array([p + Vector2(0, -2), q + Vector2(0, -2), q, p])
		_poly(cv, slab, _col("night")) # the near floor's broken thickness, in its own shadow
		cv.draw_line(p + Vector2(0, -2), q + Vector2(0, -2), _col("dusk", 0.8), 1.0)
		cv.draw_line(p + Vector2(0, 1), q + Vector2(0, 1), _col("void"), 1.0)  # its underside into the dark
	# dust thrown up as it gives, drifting out and fading
	for i: int in 16:
		var a := _h(i, 7) * TAU
		var k := clampf((age - 0.03 * float(i % 5)) / 1.1, 0.0, 1.0)
		if k <= 0.0 or k >= 1.0:
			continue
		var p := c + Vector2(cos(a) * rx * g, sin(a) * ry * g) * (1.0 + 0.5 * k) + Vector2(0, -10.0 * k)
		var sz := roundf(2.0 + 2.0 * _h(i, 8) * (1.0 - k))
		cv.draw_rect(Rect2(p.round(), Vector2(sz, sz)), _col("stone" if i % 3 else "mauve", 0.55 * (1.0 - k)))


## A filled polygon, skipped if rounding to whole pixels has folded it (Godot can't triangulate those).
static func _poly(cv: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	if pts.size() >= 3 and not Geometry2D.triangulate_polygon(pts).is_empty():
		cv.draw_colored_polygon(pts, col)


static func _scaled(c: Vector2, g: float, rx: float, ry: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i: int in N:
		var a := float(i) / float(N) * TAU
		var j := 0.8 + 0.28 * _h(i, 1)
		var jy := 0.82 + 0.26 * _h(i, 2)
		pts.append((c + Vector2(cos(a) * rx * j, sin(a) * ry * jy) * g).round())
	return pts
