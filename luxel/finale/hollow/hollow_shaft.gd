class_name LxHollowShaft
extends RefCounted
## FINALE2 HOLLOW2: the shaft under the Bell, drawn whole for the fall (LxHollowPull). Three depths rush upward (ribbed
## masonry, strings of drained jars, iron hoops); Wick tumbles in the middle with the lantern falling beside him on its
## broken chain until a ledge juts out of the wall: the lantern strikes it, bounces into a side passage and its glow goes
## with it. He falls on alone, smaller, into the black.

static var _c: CanvasItem


static func _rect(at: Vector2, size: Vector2, color: String, alpha: float = 1.0) -> void:
	_c.draw_rect(Rect2(at.round(), size.round()), Color(LxPalette.color(color), alpha))


## `s` = seconds since the cut into the shaft; the lantern meets the ledge at `ledge_s`; black at `black_s`.
static func draw(owner: Node, canvas: CanvasItem, s: float, ledge_s: float, black_s: float, fx: float) -> void:
	_c = canvas
	var vp := owner.get_viewport()
	var mid := (vp.get_canvas_transform().affine_inverse() * (vp.get_visible_rect().size * 0.5)).round()
	var half := LxCinematic.world_half() + Vector2(8, 8)
	var u := clampf(s / black_s, 0.0, 1.0)
	var travel := 120.0 * s + 150.0 * s * s
	_rect(mid - half, half * 2, "void")
	for side: int in [-1, 1]:
		for i: int in 16: # far masonry ribs
			var y := fposmod(float(i) * 15.0 - travel * 0.54, 240.0) - 120.0
			var edge := 69 + ((i * 29 + side * 3) % 19)
			var x0 := mid.x + (float(edge) if side > 0 else -half.x)
			_rect(Vector2(x0, mid.y + y), Vector2(half.x - float(edge), 15), "night")
			_rect(Vector2(x0, mid.y + y), Vector2(half.x - float(edge), 1), "void") # the courses of the shaft's masonry
			var jx := float((i * 7) % 12)
			while jx < half.x - float(edge):
				_rect(Vector2(x0 + jx, mid.y + y + 1.0), Vector2(1, 14), "void")
				jx += 12.0
			_rect(mid + Vector2(float(edge * side), y), Vector2(3, 11), "dusk")
		for j: int in 9: # strings of drained jars
			var y := fposmod(float(j) * 61.0 - travel + float(side * 17), 549.0) - 125.0
			if y > 146.0:
				continue
			var jar := mid + Vector2(float(side) * (43.0 + float((j * 17 + side * 5) % 28)), y)
			_rect(jar - Vector2(1, 45), Vector2(2, 39), "plum")
			_rect(jar - Vector2(6, 6), Vector2(12, 15), "dusk")
			_rect(jar - Vector2(4, 4), Vector2(8, 11), "night")
			_rect(jar - Vector2(5, 5), Vector2(2, 6), "sky")
			_rect(jar + Vector2(-1, 1), Vector2(2, 2), "mauve")
		for j: int in 3: # iron hoops crossing in front
			var y := fposmod(float(j) * 113.0 - travel * 1.65, 339.0) - 140.0
			for q: int in 6:
				var x := float(side) * (85.0 - 5.0 * float(q))
				_rect(mid + Vector2(x, y + float(q * q)), Vector2(9, 14), "void")
				_rect(mid + Vector2(x, y + float(q * q)), Vector2(8, 3), "plum")
	for j: int in 28: # dust streaming up past him
		var p := mid + Vector2(float((j * 41) % 211) - 105.0, fposmod(float(j) * 57.0 - travel * 1.3, 222.0) - 111.0)
		_rect(p, Vector2(2.0, 2.0 + u * float(j % 7)), "dusk" if j % 4 else "mauve")
	# the ledge: a slab of the wall that rises into view and passes the lantern; a dark passage cut beside it
	var side_x := -fx # the lantern falls on the side away from the Keeper's pull
	var ly := mid.y + 150.0 - 260.0 * (s / ledge_s) if s < ledge_s + 1.2 else -999.0
	var lx := mid.x + side_x * 78.0
	if ly > mid.y - 140.0:
		_rect(Vector2(lx - 30.0, ly), Vector2(60, 7), "dusk")
		_rect(Vector2(lx - 30.0, ly), Vector2(60, 2), "stone")
		_rect(Vector2(lx - 30.0, ly + 7.0), Vector2(60, 3), "void")
		var arch := Vector2(lx + side_x * 22.0 - 13.0, ly - 26.0) # the side passage the lantern goes into
		_rect(arch, Vector2(26, 26), "void")
		_rect(arch + Vector2(0, -2), Vector2(26, 2), "plum")
	# the lantern on its broken chain, falling beside him until the ledge
	var wick_at := mid + Vector2(sin(u * TAU) * 8.0, -34.0 + 66.0 * u)
	if s < ledge_s:
		var k := s / ledge_s
		var lp := mid + Vector2(side_x * lerpf(26.0, 72.0, k * k), lerpf(-56.0, -6.0, k) + sin(s * 9.0) * 2.0)
		_glow(lp, 22.0)
		LxHollowPose.draw_chain(_c, lp + Vector2(0.0, -6.0), lp + Vector2(-side_x * 8.0, -24.0), 4.0, 1.0, 0.0, s)
		LxHollowPose.draw_lantern(_c, lp, s)
	elif s < ledge_s + 0.55: # struck: up off the ledge and into the passage, its glow going with it
		var b := (s - ledge_s) / 0.55
		var hit := Vector2(lx, ly) if ly > -900.0 else mid
		var lp := hit + Vector2(side_x * 26.0 * b, -10.0 - 22.0 * sin(b * PI) + 6.0 * b)
		_glow(lp, 22.0 * (1.0 - b))
		LxHollowPose.draw_lantern(_c, lp, s, 1.0 - b)
		if b < 0.3: # sparks off the stone
			for i: int in 8:
				var d := Vector2.from_angle(float(i) * 0.79 - PI * 0.5)
				_rect(hit + d * b * 40.0 + Vector2(0, -4), Vector2(2, 1), "gold" if i % 2 else "cream")
	# Wick, tumbling (smaller as he falls away once the light has gone)
	var shrink := smoothstep(ledge_s + 0.4, black_s, s)
	if shrink < 0.98:
		LxHollowPose.draw_wick(_c, wick_at.round(), "tumble", Vector2(fx, 0.0), s)
	_rect(mid - half, half * 2, "void", maxf(1.0 - smoothstep(0.0, 0.12, s), smoothstep(black_s - 0.9, black_s - 0.05, s)))


## A soft lantern glow on the shaft walls (stepped rings, no alpha ramps finer than the palette needs).
static func _glow(p: Vector2, r: float) -> void:
	if r <= 1.0:
		return
	for i: int in 3:
		var rr := r * (1.0 - 0.3 * float(i))
		_c.draw_circle(p.round(), rr, Color(LxPalette.color("apricot" if i < 2 else "gold"), 0.08 + 0.05 * float(i)))
