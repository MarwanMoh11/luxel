class_name LxHollowPlunge
extends RefCounted
## FINALE3 PULL (Marwan, Dec 17: "the fall should take much longer and make it more intense"). Round 2's shaft was
## 2.3 s. The plunge is FALL_S (8.2 s) in four stretches, each faster than the last:
##   BREAK  (0.0-2.6)  down with the forecourt: broken plates of its floor tumble round him (some flash past in front,
##                     big and dark), a lamp post and bricks; above, the hole he fell through shrinks to a slit of night.
##   SHAFT  (2.6-5.2)  the Bell's shaft: ribbed masonry, strings of drained jars, iron hoops, rushing faster; the lantern
##                     falls beside him on its broken chain until it strikes a ledge and bounces into a side passage,
##                     its glow going with it.
##   ROOTS  (5.2-7.4)  the shaft gives way to the Hollow: roots as thick as the tower rush up past him, tar strands; a
##                     root catches him (a jolt, he spins faster); far below the Hollow's cold light grows.
##   BOTTOM (7.4-8.2)  speed lines everywhere, then black.
## Drawn whole on the pull's layer in world pixels (1 px rects, no smooth shapes); `s` = seconds since the cut.

const FALL_S: float = 8.2
const BREAK_S: float = 2.6
const SHAFT_S: float = 5.2
const ROOTS_S: float = 7.4
const LEDGE_S: float = 3.7     # the lantern meets the ledge
const HITS: Array[float] = [1.35, 6.05] # a plate, then a root, strike him

static var _c: CanvasItem


static func _rect(at: Vector2, size: Vector2, color: String, alpha: float = 1.0) -> void:
	_c.draw_rect(Rect2(at.floor(), size.round()), Color(LxPalette.color(color), alpha))


static func _h(i: int, k: int) -> float:
	return fposmod(sin(float(i) * 12.9898 + float(k) * 78.233) * 43758.5453, 1.0)


## How far he has fallen (px) after `s`: slow off the lip, then a long hard acceleration.
static func travel(s: float) -> float:
	return 70.0 * s + 52.0 * s * s + 9.0 * s * s * s


static func speed(s: float) -> float:
	return 70.0 + 104.0 * s + 27.0 * s * s


static func draw(owner: Node, canvas: CanvasItem, s: float, fx: float) -> void:
	_c = canvas
	var vp := owner.get_viewport()
	var mid := (vp.get_canvas_transform().affine_inverse() * (vp.get_visible_rect().size * 0.5)).round()
	var half := LxCinematic.world_half() + Vector2(8, 8)
	var tr := travel(s)
	var fred := LxHudFx.flash_reduced()
	_rect(mid - half, half * 2, "void")
	var walls := smoothstep(BREAK_S - 0.6, BREAK_S + 0.2, s) * (1.0 - smoothstep(SHAFT_S - 0.2, SHAFT_S + 0.5, s))
	var roots := smoothstep(SHAFT_S - 0.3, SHAFT_S + 0.4, s)
	# far below: the Hollow's cold light, growing as he nears it
	var deep := smoothstep(SHAFT_S, FALL_S - 0.3, s)
	if deep > 0.0:
		for i: int in 5:
			var w := (half.x * 2.0) * (0.25 + 0.15 * float(i)) * (0.5 + deep)
			var y := mid.y + half.y - 10.0 - float(i) * 9.0 * (0.4 + deep)
			_rect(Vector2(mid.x - w * 0.5, y), Vector2(w, 9.0), "deep", (0.10 + 0.05 * float(i)) * deep)
	if s < BREAK_S + 0.4:
		_draw_hole_above(mid, half, s)
	if walls > 0.0:
		_draw_shaft(mid, half, tr, walls)
	if roots > 0.0:
		_draw_roots(mid, half, tr, roots, s, false)
	# speed lines: more and longer as he goes faster
	var n := int(10.0 + 30.0 * clampf(speed(s) / 900.0, 0.0, 1.0))
	var ln := clampf(speed(s) / 40.0, 3.0, 26.0)
	for j: int in n:
		var p := mid + Vector2(float((j * 53) % 307) - 153.0, fposmod(float(j) * 71.0 - tr * (1.1 + 0.3 * _h(j, 1)), 260.0) - 130.0)
		_rect(p, Vector2(1, ln * (0.6 + 0.4 * _h(j, 2))), "dusk" if j % 3 else "mauve", 0.5 + 0.3 * _h(j, 3))
	if s < BREAK_S + 0.8:
		_draw_debris(mid, half, s, false)
	var side_x := -fx
	_draw_lantern(mid, s, side_x, tr, walls)
	# Wick, tumbling; each strike jolts him sideways and spins him faster
	var jolt := 0.0
	for hit: float in HITS:
		if s >= hit and s < hit + 0.35:
			jolt = (1.0 - (s - hit) / 0.35)
	var spin := s * (1.0 + 0.6 * float(s > HITS[0]) + 0.8 * float(s > HITS[1]))
	var wick_at := mid + Vector2(sin(spin * 2.2) * 9.0 + jolt * 14.0 * fx, -10.0 + sin(s * 1.7) * 6.0)
	var fade := smoothstep(FALL_S - 1.0, FALL_S - 0.2, s)
	LxHollowPose.draw_wick(_c, wick_at.round(), "tumble", Vector2(fx if int(spin * 2.0) % 2 == 0 else -fx, 0.0), spin, Color(1, 1, 1, 1.0 - fade))
	if jolt > 0.6 and not fred:
		for i: int in 6:
			_rect(wick_at + Vector2(-fx * 6.0, -10.0) + Vector2.from_angle(float(i) * 1.05) * (1.0 - jolt) * 16.0, Vector2(2, 1), "cream" if i % 2 else "stone")
	# in front of him: the nearest debris and roots (big, dark, fast)
	if s < BREAK_S + 0.8:
		_draw_debris(mid, half, s, true)
	if roots > 0.0:
		_draw_roots(mid, half, tr, roots, s, true)
	# cut in from the light of the hole, out to black at the bottom
	_rect(mid - half, half * 2, "void", maxf(1.0 - smoothstep(0.0, 0.15, s), smoothstep(FALL_S - 0.7, FALL_S - 0.05, s)))
	if s < 0.12 and not fred:
		_rect(mid - half, half * 2, "cream", 0.25 * (1.0 - s / 0.12))


## The hole he fell through, up top: the forecourt's night, shrinking to a slit as he falls away from it.
static func _draw_hole_above(mid: Vector2, half: Vector2, s: float) -> void:
	var k := clampf(s / (BREAK_S + 0.4), 0.0, 1.0)
	var w := lerpf(half.x * 1.7, 10.0, pow(k, 0.6))
	var h := lerpf(70.0, 4.0, pow(k, 0.6))
	var top := mid.y - half.y + 2.0
	var x0 := mid.x - w * 0.5
	_rect(Vector2(x0, top), Vector2(w, h), "night")
	_rect(Vector2(x0, top), Vector2(w, 1), "deep")
	var steps := int(w / 6.0)
	for i: int in steps: # the jagged broken edge of the forecourt floor round it
		var jag := roundf(2.0 + 3.0 * _h(i, 5)) * (1.0 - k * 0.6)
		_rect(Vector2(x0 + float(i) * 6.0, top + h - jag), Vector2(6, jag + 1.0), "dusk")
		_rect(Vector2(x0 + float(i) * 6.0, top + h), Vector2(6, 1), "void")
	for i: int in 6: # stars in the night above (the island's sky, going)
		var p := Vector2(x0 + w * _h(i, 8), top + h * 0.6 * _h(i, 9))
		_rect(p, Vector2.ONE, "ice" if i % 2 else "sky", 1.0 - k)


## The forecourt falling with him: plates of its floor (paving and lawn colours), bricks, a lamp post.
static func _draw_debris(mid: Vector2, half: Vector2, s: float, near: bool) -> void:
	var count := 7 if near else 12
	for i: int in count:
		var sd := i + (40 if near else 0)
		var size := Vector2(12.0 + 22.0 * _h(sd, 1), 6.0 + 9.0 * _h(sd, 2)) * (1.6 if near else 1.0)
		var x := mid.x + (_h(sd, 3) * 2.0 - 1.0) * half.x * 0.9
		var rate := (40.0 + 60.0 * _h(sd, 4)) * (1.0 if not near else 1.9) # relative to him: slower ones float, faster rise past
		var y := mid.y + half.y * (0.4 + _h(sd, 5)) - rate * s * (0.6 + s * 0.35) * (1.0 if not near else 1.3)
		if near:
			y = mid.y + half.y + 30.0 - rate * (s - 0.3 * float(i)) * 1.4
			if s < 0.3 * float(i):
				continue
		if y < mid.y - half.y - 40.0 or y > mid.y + half.y + 40.0:
			continue
		var tilt := roundf(sin(s * (2.0 + 2.0 * _h(sd, 6)) + float(sd)) * size.y * 0.4)
		var top := "stone" if _h(sd, 7) < 0.5 else ("pine" if _h(sd, 7) < 0.75 else "mauve")
		var dark := 0.35 if near else 0.0
		for r: int in int(size.y):
			var off := roundf(tilt * (float(r) / size.y - 0.5))
			var key := top if r < 2 else ("dusk" if r < int(size.y) - 2 else "night")
			if near:
				key = "night" if r < int(size.y) - 1 else "void"
			_rect(Vector2(x + off, y + float(r)), Vector2(size.x, 1), key, 1.0 - dark * 0.0)
		if not near and _h(sd, 9) < 0.3: # a lamp post riding a plate down
			_rect(Vector2(x + size.x * 0.5, y - 14.0), Vector2(1, 14), "night")
			_rect(Vector2(x + size.x * 0.5 - 1.0, y - 16.0), Vector2(3, 2), "dusk")
	if not near:
		for j: int in 24: # bricks and chips
			var p := mid + Vector2(float((j * 37) % 280) - 140.0, half.y - fposmod(float(j) * 23.0 + s * (90.0 + 40.0 * _h(j, 1)), half.y * 2.4))
			_rect(p, Vector2(2 + j % 2, 2), "stone" if j % 3 == 0 else "mauve")


## The Bell's shaft walls (masonry ribs, drained jars, iron hoops), `a` = how present they are (they come and go).
static func _draw_shaft(mid: Vector2, half: Vector2, tr: float, a: float) -> void:
	for side: int in [-1, 1]:
		var inset := lerpf(half.x + 10.0, 69.0, a)
		for i: int in 18:
			var y := fposmod(float(i) * 15.0 - tr * 0.6, 270.0) - 135.0
			var edge := inset + float((i * 29 + side * 3) % 19)
			var x0 := mid.x + (edge if side > 0 else -half.x)
			var w := half.x - edge
			if w <= 0.0:
				continue
			_rect(Vector2(x0, mid.y + y), Vector2(w, 15), "night")
			_rect(Vector2(x0, mid.y + y), Vector2(w, 1), "void")
			var jx := float((i * 7) % 12)
			while jx < w:
				_rect(Vector2(x0 + jx, mid.y + y + 1.0), Vector2(1, 14), "void")
				jx += 12.0
			_rect(mid + Vector2(edge * float(side) - (3.0 if side > 0 else 0.0), y), Vector2(3, 11), "dusk")
		for j: int in 9: # strings of drained jars
			var y := fposmod(float(j) * 61.0 - tr + float(side * 17), 549.0) - 125.0
			if y > 146.0:
				continue
			var jar := mid + Vector2(float(side) * (inset - 26.0 + float((j * 17 + side * 5) % 22)), y)
			_rect(jar - Vector2(1, 45), Vector2(2, 39), "plum")
			_rect(jar - Vector2(6, 6), Vector2(12, 15), "dusk")
			_rect(jar - Vector2(4, 4), Vector2(8, 11), "night")
			_rect(jar - Vector2(5, 5), Vector2(2, 6), "sky")
		for j: int in 3: # iron hoops crossing in front, fast
			var y := fposmod(float(j) * 113.0 - tr * 1.7, 339.0) - 140.0
			for q: int in 6:
				var x := float(side) * (inset + 16.0 - 5.0 * float(q))
				_rect(mid + Vector2(x, y + float(q * q)), Vector2(9, 14), "void")
				_rect(mid + Vector2(x, y + float(q * q)), Vector2(8, 3), "plum")


## The Hollow's roots: far ones behind him (dusk), near ones in front (black, huge, fast); tar strands hang off them.
static func _draw_roots(mid: Vector2, half: Vector2, tr: float, a: float, s: float, near: bool) -> void:
	var count := 4 if near else 7
	for i: int in count:
		var sd := i + (20 if near else 0)
		var side := -1.0 if _h(sd, 1) < 0.5 else 1.0
		var base_x := mid.x + side * (half.x - (8.0 if near else 30.0) * (0.5 + _h(sd, 2)) - (1.0 - a) * 60.0)
		var rate := 1.8 if near else 1.0
		var y0 := fposmod(float(sd) * 97.0 - tr * rate, 420.0) - 210.0
		var thick := (14.0 + 10.0 * _h(sd, 3)) * (1.8 if near else 1.0)
		var reach := (60.0 + 70.0 * _h(sd, 4)) * (1.3 if near else 1.0)
		for r: int in 40: # a root growing in from the wall and curling down
			var u := float(r) / 39.0
			var p := Vector2(base_x - side * reach * u, mid.y + y0 + 40.0 * u * u + 8.0 * sin(u * 5.0 + float(sd)))
			var w := thick * (1.0 - 0.75 * u)
			_rect(p - Vector2(w * 0.5, w * 0.5), Vector2(maxf(2.0, w * 0.5), w), "void" if near else "night")
			if not near and r % 4 == 0:
				_rect(p - Vector2(w * 0.5, w * 0.5), Vector2(maxf(1.0, w * 0.25), 1), "dusk")
		if not near: # tar strands
			for k: int in 3:
				var at := Vector2(base_x - side * reach * (0.3 + 0.25 * float(k)), mid.y + y0 + 10.0)
				_rect(at, Vector2(1, 10.0 + 12.0 * _h(sd + k, 6)), "void")
	if not near and s > HITS[1] - 0.6 and s < HITS[1] + 0.1: # the root that catches him, rising toward him
		var k := clampf((s - (HITS[1] - 0.6)) / 0.6, 0.0, 1.0)
		var y := mid.y + half.y - k * (half.y + 4.0)
		_rect(Vector2(mid.x - 40.0, y), Vector2(80, 10), "night")
		_rect(Vector2(mid.x - 40.0, y), Vector2(80, 1), "dusk")


## The lantern on its broken chain falling beside him, until it strikes the ledge and bounces into a side passage.
static func _draw_lantern(mid: Vector2, s: float, side_x: float, tr: float, walls: float) -> void:
	var ly := mid.y + 150.0 - 260.0 * ((s - BREAK_S) / (LEDGE_S - BREAK_S)) if s >= BREAK_S - 0.3 else 999.0
	var lx := mid.x + side_x * 78.0
	if s >= BREAK_S - 0.3 and s < LEDGE_S + 1.2 and ly > mid.y - 140.0:
		_rect(Vector2(lx - 30.0, ly), Vector2(60, 7), "dusk")
		_rect(Vector2(lx - 30.0, ly), Vector2(60, 2), "stone")
		_rect(Vector2(lx - 30.0, ly + 7.0), Vector2(60, 3), "void")
		var arch := Vector2(lx + side_x * 22.0 - 13.0, ly - 26.0)
		_rect(arch, Vector2(26, 26), "void")
		_rect(arch + Vector2(0, -2), Vector2(26, 2), "plum")
	if s < LEDGE_S:
		var k := clampf(s / LEDGE_S, 0.0, 1.0)
		var lp := mid + Vector2(side_x * lerpf(22.0, 72.0, k * k), lerpf(-50.0, -6.0, k) + sin(s * 9.0) * 3.0)
		_glow(lp, 26.0)
		LxHollowEat.chain(_c, lp + Vector2(-side_x * 9.0, -34.0), lp + Vector2(0.0, -16.0), 4.0, 1.0, 0.0, s, s * 20.0, lp, 60.0)
		LxHollowEat.lantern(_c, lp, s, roundf(sin(s * 7.0) * 3.0), lp + Vector2(0, -30), 1.0)
	elif s < LEDGE_S + 0.55:
		var b := (s - LEDGE_S) / 0.55
		var hit := Vector2(lx, mid.y + 150.0 - 260.0)
		var lp := hit + Vector2(side_x * 26.0 * b, -10.0 - 22.0 * sin(b * PI) + 6.0 * b)
		_glow(lp, 26.0 * (1.0 - b))
		LxHollowEat.lantern(_c, lp, s, roundf(sin(s * 30.0) * 3.0), lp + Vector2(side_x * 20.0, 0), 1.0 - b)
		if b < 0.3:
			for i: int in 10:
				var d := Vector2.from_angle(float(i) * 0.63 - PI * 0.5)
				_rect(hit + d * b * 44.0 + Vector2(0, -4), Vector2(2, 1), "gold" if i % 2 else "cream")


## A lantern glow on whole pixels: three stepped squares-with-cut-corners (no smooth circles).
static func _glow(p: Vector2, r: float) -> void:
	if r <= 2.0:
		return
	for i: int in 3:
		var rr := roundf(r * (1.0 - 0.3 * float(i)))
		var col := "apricot" if i < 2 else "gold"
		var a := 0.06 + 0.04 * float(i)
		_rect(p - Vector2(rr, rr * 0.6), Vector2(rr * 2.0, rr * 1.2), col, a)
		_rect(p - Vector2(rr * 0.6, rr), Vector2(rr * 1.2, rr * 2.0), col, a)
