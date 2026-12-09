extends RefCounted
## Where the swarm comes from (ARCADE_VS_SPEC.md 2.6): packs and blobs come in just outside the screen's rectangle
## (EDGE_IN-EDGE_OUT px past the view's edge, on walkable cells), so a foe is on screen within a second or two
## (deviation: the spec's 200-240 px circle puts the top and bottom 110-150 px past the edge, 3-4 s of walking);
## rings stay circles of RING_MIN round Wick (they read as rings closing in). The event shapes: packs, STREAM
## (flyers crossing in a line), RING (walkers closing in from every side), SWARM (a blob from one point). The walk
## grid (`walk`, a copy of view.blocked_fast per 4 px cell) lives here for the spawns and the horde's walls.
## Owned by HORDE.

const KINDS := preload("res://luxel/arcade/run/horde/horde_kinds.gd")

const RING_MIN := 200.0 ## px from Wick (the 320 view's half-diagonal is 184; + LxView.pad() on a phone)
const RING_MAX := 240.0
const EDGE_IN := 10.0 ## px past the view's edge a pack's anchor stands, at least ...
const EDGE_OUT := 34.0 ## ... and at most
const RING_TRIES := 12
const INWARD_TRIES := 8 ## a ring point on blocked ground steps this many times toward Wick
const INWARD_STEP := 10.0
const STREAM_GAP := 9.0 ## px between flyers across a stream
const STREAM_BACK := 18.0 ## px a stream staggers along its heading
const AHEAD_SPREAD := 1.0 ## radians either side of Wick's heading for a recycled walker

const GRID := 4.0 ## px: the walk grid's cell (arcade_view.gd's CELL)

var horde ## arcade_horde.gd
var run
var walk := PackedByteArray() ## per GRID cell: 1 = blocked for a walker (a copy of view.blocked_fast)
var wcols := 0
var wrows := 0


func setup(h) -> void:
	horde = h
	run = h.run
	var map: Vector2 = run.island.map_size
	wcols = ceili(map.x / GRID)
	wrows = ceili(map.y / GRID)
	walk.resize(wcols * wrows)
	var view = run.view
	for y in wrows: # view.blocked_fast is a lookup of the same cells: one sample at each cell's centre
		for x in wcols:
			walk[y * wcols + x] = 1 if view.blocked_fast(Vector2(x * GRID + 2.0, y * GRID + 2.0)) else 0


## A walker may not stand at `p` (the walk grid; off the map = blocked).
func blocked(p: Vector2) -> bool:
	if p.x < 0.0 or p.y < 0.0:
		return true
	var gx := int(p.x / GRID)
	var gy := int(p.y / GRID)
	return gx >= wcols or gy >= wrows or walk[gy * wcols + gx] != 0


## A blocked step `p` -> `np`: the x step alone, else the y step alone, else stay.
func slide(p: Vector2, np: Vector2) -> Vector2:
	var nx := Vector2(np.x, p.y)
	if not blocked(nx):
		return nx
	var ny := Vector2(p.x, np.y)
	return ny if not blocked(ny) else p


## A walkable point just outside the screen's rectangle (EDGE_IN-EDGE_OUT px past an edge, the side picked by the
## edge's length), else on the RING_MIN-RING_MAX circle round Wick; INF when none found.
func edge_point(walker := true) -> Vector2:
	var vr: Rect2 = run.view_rect()
	var w := vr.size.x
	var h := vr.size.y
	for t in RING_TRIES:
		var out := randf_range(EDGE_IN, EDGE_OUT)
		var along := randf() * (w + h) * 2.0
		var p: Vector2
		if along < w:
			p = Vector2(vr.position.x + along, vr.position.y - out)
		elif along < w * 2.0:
			p = Vector2(vr.position.x + along - w, vr.end.y + out)
		elif along < w * 2.0 + h:
			p = Vector2(vr.position.x - out, vr.position.y + along - w * 2.0)
		else:
			p = Vector2(vr.end.x + out, vr.position.y + along - w * 2.0 - h)
		if _ok(p, walker):
			return p
	var feet: Vector2 = run.wick_feet()
	for t in RING_TRIES:
		var p := feet + Vector2.from_angle(randf() * TAU) * (randf_range(RING_MIN, RING_MAX) + LxView.pad())
		if _ok(p, walker):
			return p
	return Vector2.INF


## A walkable point just outside the screen's edge in front of where Wick is heading (a recycled walker; within
## AHEAD_SPREAD radians of the heading), else any edge point; INF when none.
func ahead_point() -> Vector2:
	var vr: Rect2 = run.view_rect()
	var v: Vector2 = run.player.vel
	var a := v.angle() if v.length_squared() > 1.0 else randf() * TAU
	var c := vr.get_center()
	var half := vr.size * 0.5
	for t in RING_TRIES:
		var d := Vector2.from_angle(a + randf_range(-AHEAD_SPREAD, AHEAD_SPREAD))
		var reach := minf(half.x / maxf(absf(d.x), 0.001), half.y / maxf(absf(d.y), 0.001))
		var p := c + d * (reach + randf_range(EDGE_IN, EDGE_OUT))
		if _ok(p, true):
			return p
	return edge_point(true)


## A walker far behind for FAR_TIME s is moved to a point just off screen ahead of Wick (the pressure never leaks).
## Returns its flags.
func far(i: int, f: int, p: Vector2, feet: Vector2, far2: float, now: float) -> int:
	if p.distance_squared_to(feet) < far2:
		return f & ~horde.FAR_T
	if f & horde.FAR_T == 0:
		horde.far_from[i] = now
		return f | horde.FAR_T
	if now - horde.far_from[i] < horde.FAR_TIME:
		return f
	var q: Vector2 = ahead_point()
	if q != Vector2.INF:
		horde.pos[i] = q
		horde.push[i] = Vector2.ZERO
		return f & ~(horde.FAR_T | horde.PUSHED)
	return f


func _ok(p: Vector2, walker: bool) -> bool:
	var map: Vector2 = run.island.map_size
	if p.x < 4.0 or p.y < 4.0 or p.x > map.x - 4.0 or p.y > map.y - 4.0:
		return false
	return not walker or not blocked(p)


## `count` foes of kind `k` around one edge point (the steady spawns); returns how many came.
func pack(k: int, count: int, hp_x := 1.0) -> int:
	var walker := not KINDS.flyer(k)
	var anchor := edge_point(walker)
	if anchor == Vector2.INF:
		return 0
	var spread := 6.0 + 3.0 * count
	var made := 0
	for j in count:
		var p := anchor
		if j > 0:
			for t in 4:
				var q := anchor + Vector2.from_angle(randf() * TAU) * randf_range(spread * 0.3, spread)
				if _ok(q, walker):
					p = q
					break
		made += _one(k, p, hp_x, Vector2.ZERO, 0, false)
	return made


## STREAM: `count` flyers enter from `side` (0 left, 1 right, 2 top, 3 bottom; -1 random) just outside that edge in
## a staggered line, and cross the view on a fixed heading through Wick's spot. A walker kind comes as a SWARM instead.
func stream(k: int, count: int, side := -1, hp_x := 1.0) -> int:
	if not KINDS.flyer(k):
		return blob(k, count, hp_x)
	if side < 0:
		side = randi() % 4
	var feet: Vector2 = run.wick_feet()
	var dir: Vector2 = [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP][side]
	var across := Vector2(-dir.y, dir.x)
	var spd: float = KINDS.speed_at(k, run.director.time() / 60.0, horde.speed_mult)
	var vr: Rect2 = run.view_rect()
	var start := feet # on Wick's line, just outside the edge it enters by
	match side:
		0:
			start.x = vr.position.x - EDGE_IN
		1:
			start.x = vr.end.x + EDGE_IN
		2:
			start.y = vr.position.y - EDGE_IN
		_:
			start.y = vr.end.y + EDGE_IN
	var made := 0
	for j in count:
		var off := (float(j) - float(count - 1) * 0.5) * STREAM_GAP
		var back := float(j % 3) * STREAM_BACK + randf() * 4.0
		var p := start + across * off - dir * back
		made += _one(k, p, hp_x, dir * spd)
	return made


## RING: `count` foes on a circle of `radius` round Wick, closing in; a point on blocked ground steps inward up to
## INWARD_TRIES times, else that foe is skipped. A ring meant to start off screen (RING_MIN or more) starts as far out
## as the wider phone view needs.
func ring(k: int, count: int, radius := RING_MIN, hp_x := 1.0, extra := 0) -> int:
	var feet: Vector2 = run.wick_feet()
	var walker := not KINDS.flyer(k)
	var a0 := randf() * TAU
	if radius >= RING_MIN:
		radius += LxView.pad()
	var made := 0
	for j in count:
		var dir := Vector2.from_angle(a0 + TAU * float(j) / float(count))
		var p := feet + dir * radius
		var placed := false
		for t in INWARD_TRIES:
			if _ok(p, walker):
				placed = true
				break
			p -= dir * INWARD_STEP
		if placed:
			made += _one(k, p, hp_x, Vector2.ZERO, extra)
	return made


## SWARM: a blob of `count` from one off-screen point, homing.
func blob(k: int, count: int, hp_x := 1.0) -> int:
	var walker := not KINDS.flyer(k)
	var anchor := edge_point(walker)
	if anchor == Vector2.INF:
		return 0
	var spread := 4.0 * sqrt(float(count)) + 6.0
	var made := 0
	for j in count:
		var p := anchor
		for t in 4:
			var q := anchor + Vector2.from_angle(randf() * TAU) * randf() * spread
			if _ok(q, walker):
				p = q
				break
		made += _one(k, p, hp_x)
	return made


## One swarm foe (0 when the field is full).
func _one(k: int, p: Vector2, hp_x: float, heading := Vector2.ZERO, extra := 0, over := true) -> int:
	return 1 if horde.spawn(k, p, extra, hp_x, heading, over) > 0 else 0
