extends RefCounted
## Relight the night (the arena's twist; docs/fullgame/opengame/BRIEF_ARCADE_REDO.md, Marwan's pick 1): the arena's
## lamps start dark. Wick lights one by standing at its post (a ring fills in LIGHT_TIME). A lit lamp's pool burns the
## swarm slowly and, while Wick stands in it, calls the pool's gems to him. Over the night the dark puts lamps out,
## faster in later acts: a doomed lamp flickers (its pool edge turns wine and rose) for FLICKER s first, and Wick
## standing at its post in time saves it. A lamp that went out can be lit again.
## The contract with the foes (FOES, luxel/arcade/foes/*): count, pos, radius, is_lit, lit_at, nearest, snuff. Never
## rename those. run.lamps is this object.

const REACH := 18.0 ## px from the post's foot to Wick's feet to light it (or to save a flickering one)
const LIGHT_TIME := 1.0 ## s of standing to light a lamp
const UNFILL := 1.6 ## fill lost per s while Wick is away
const POOL_R := 64.0 ## px: a lit pool
const BURN_GAP := 0.5 ## s between two burns of the pool
const BURN_BASE := 1.2 ## x10 damage a burn deals at 0:00
const BURN_PER_MIN := 0.45 ## ... more per minute on the clock (the swarm gets tougher)
const PULL_SPREAD := 0.5 ## s from the nearest gem's call to the farthest's
const FLICKER := 2.6 ## s a doomed lamp flickers before it goes out
## The dark's pace: seconds between two lamps going out, by act (0:00-3:00 none, then each act of 3 minutes).
const SNUFF_GAP: Array[float] = [46.0, 46.0, 34.0, 25.0, 17.0]
const SNUFF_FIRST := 150.0 ## s on the clock before the dark takes a lamp at all
const PAL: Dictionary = LxPalette.PAL

var run ## arcade_run.gd, duck-typed
var arena ## world/arena.gd
var lit := PackedByteArray() ## per lamp: 1 lit
var fill := PackedFloat32Array() ## per lamp: 0..1 of LIGHT_TIME stood
var doom := PackedFloat32Array() ## per lamp: s of flicker left (0 = none)
var lit_n := 0 ## lamps lit this night (the summary)
var out_n := 0 ## lamps the dark or a foe put out
var burned := 0 ## burns that hurt a foe
var _burn_t := 0.0
var _snuff_t := 0.0
var _found := PackedInt64Array()
var _layer: Node2D


func setup(r, arena_node) -> void:
	run = r
	arena = arena_node
	var n: int = arena.lamp_points.size()
	lit.resize(n)
	fill.resize(n)
	doom.resize(n)
	_found.resize(256)
	_layer = run.view.add_layer(run.view.Slot.GROUND, _paint)
	reset()


func reset() -> void:
	lit.fill(0)
	fill.fill(0.0)
	doom.fill(0.0)
	for i in count():
		arena.set_lamp(i, false)
	lit_n = 0
	out_n = 0
	burned = 0
	_burn_t = 0.0
	_snuff_t = 0.0


# ---- The contract (FOES reads these; never rename) ----------------------------------------------------------------

func count() -> int:
	return lit.size()


func pos(i: int) -> Vector2:
	return arena.lamp_points[i]


func radius(_i: int) -> float:
	return POOL_R


func is_lit(i: int) -> bool:
	return i >= 0 and i < lit.size() and lit[i] == 1


## A lit lamp whose pool holds `p`, else -1 (the nearest one if pools overlap).
func lit_at(p: Vector2) -> int:
	var best := -1
	var best_d := POOL_R * POOL_R
	for i in count():
		if lit[i] == 1:
			var d: float = p.distance_squared_to(pos(i))
			if d <= best_d:
				best_d = d
				best = i
	return best


## The nearest lamp to `p` (only lit ones with `lit_only`), else -1.
func nearest(p: Vector2, lit_only: bool) -> int:
	var best := -1
	var best_d := INF
	for i in count():
		if lit_only and lit[i] != 1:
			continue
		var d: float = p.distance_squared_to(pos(i))
		if d < best_d:
			best_d = d
			best = i
	return best


## Puts lamp `i` out (`cause`: "dark", a foe's id ...). Nothing if it is dark already.
func snuff(i: int, cause: String) -> void:
	if not is_lit(i):
		return
	lit[i] = 0
	fill[i] = 0.0
	doom[i] = 0.0
	out_n += 1
	arena.set_lamp(i, false)
	run.fx.play("snuff", 0.04, 0.9)
	run.stat("lamps_out_" + cause)
	if run.events != null:
		run.events.lamp_out.emit(i, cause)


# ---- More for the run, the HUD and the bots -----------------------------------------------------------------------

func lit_count() -> int:
	var n := 0
	for v in lit:
		n += v
	return n


## Lamp `i` is flickering: the dark will take it unless Wick reaches its post.
func dooming(i: int) -> bool:
	return doom[i] > 0.0


## Light pools for the night shader and the brains (x, y, radius, strength).
func pools() -> PackedVector4Array:
	var out := PackedVector4Array()
	for i in count():
		if lit[i] == 1:
			var s := 1.0
			if doom[i] > 0.0: # the flicker shows in the light too
				s = 0.55 if int(doom[i] * 9.0) % 2 == 0 else 1.0
			out.append(Vector4(pos(i).x, pos(i).y - 6.0, POOL_R, s))
	return out


func summary() -> Dictionary:
	return {"lamps_lit": lit_n, "lamps_out": out_n, "lamp_burns": burned}


## World seconds: lighting by standing, the burns, the gem calls, the dark.
func step(dt: float) -> void:
	var feet: Vector2 = run.wick_feet()
	var alive: bool = not run.dead()
	for i in count():
		var near := alive and feet.distance_to(pos(i)) <= REACH
		if lit[i] == 1:
			if doom[i] > 0.0:
				if near:
					doom[i] = 0.0 # saved
					run.fx.play("star_chime", 0.0, 1.2)
					run.stat("lamps_saved")
				else:
					doom[i] -= dt
					if doom[i] <= 0.0:
						snuff(i, "dark")
			continue
		if near:
			var before := fill[i]
			fill[i] = minf(fill[i] + dt / LIGHT_TIME, 1.0)
			if int(before * 4.0) != int(fill[i] * 4.0) and fill[i] < 1.0:
				run.fx.play("star_chime", 0.0, 0.8 + fill[i] * 0.5)
			if fill[i] >= 1.0:
				_light(i)
		else:
			fill[i] = maxf(fill[i] - dt * UNFILL, 0.0)
	_burn_t -= dt
	if _burn_t <= 0.0:
		_burn_t = BURN_GAP
		_burn()
	var here := lit_at(feet)
	if here >= 0 and alive:
		_call_gems(here)
	_dark(dt)


func _light(i: int) -> void:
	lit[i] = 1
	fill[i] = 0.0
	lit_n += 1
	arena.set_lamp(i, true)
	run.fx.play("star_home", 0.0)
	run.stat("lamps_lit")
	if run.events != null:
		run.events.lamp_lit.emit(i)


## Every lit pool hurts the swarm and the foes inside it a little.
func _burn() -> void:
	var m: float = run.run_time / 60.0
	var dmg := roundi(BURN_BASE + BURN_PER_MIN * m)
	for i in count():
		if lit[i] != 1:
			continue
		var n: int = run.targets.in_circle(pos(i), POOL_R, _found)
		for k in n:
			run.targets.damage(int(_found[k]), dmg, Vector2.ZERO, Vector2.INF, "lamp")
			burned += 1


## The gems lying in pool `i` fly to Wick (nearest first).
func _call_gems(i: int) -> void:
	var gems = run.pickups.gems if run.pickups != null else null
	if gems == null:
		return
	var c := pos(i)
	var r2 := POOL_R * POOL_R
	for k in gems.pos.size():
		if gems.state[k] == gems.ST_LIE and c.distance_squared_to(gems.pos[k]) <= r2:
			gems.state[k] = gems.ST_WAIT
			gems.speed[k] = PULL_SPREAD * c.distance_to(gems.pos[k]) / POOL_R


## The dark takes lamps from 2:30 on: the lit lamp farthest from Wick starts to flicker.
func _dark(dt: float) -> void:
	if run.run_time < SNUFF_FIRST:
		return
	_snuff_t -= dt
	if _snuff_t > 0.0:
		return
	var act := clampi(int(run.run_time / 180.0), 1, SNUFF_GAP.size() - 1)
	_snuff_t = SNUFF_GAP[act]
	var feet: Vector2 = run.wick_feet()
	var pick := -1
	var far := -1.0
	for i in count():
		if lit[i] == 1 and doom[i] <= 0.0:
			var d: float = feet.distance_squared_to(pos(i))
			if d > far:
				far = d
				pick = i
	if pick >= 0:
		doom[pick] = FLICKER
		run.fx.play("gloam_hush", 0.05)
		if run.events != null:
			run.events.lamp_dooming.emit(pick)


# ---- Drawing (a GROUND layer: over the night, under the actors) ------------------------------------------------------

func _paint(ci: Node2D) -> void:
	if not run.started and run.phase != 0:
		return
	var rect: Rect2 = run.view_rect().grow(POOL_R + 8.0)
	var t: float = run.anim_time
	for i in count():
		var p := pos(i)
		if not rect.has_point(p):
			continue
		if lit[i] == 1:
			var doomed := doom[i] > 0.0
			var c: Color = PAL["apricot"]
			if doomed:
				c = PAL["rose"] if int(t * 8.0) % 2 == 0 else PAL["wine"]
			_dotted(ci, p + Vector2(0, -6), POOL_R, c, 56 if doomed else 28, t * (3.0 if doomed else 0.4), doomed)
			if doomed: # how long it has: a shrinking arc round the post
				_arc(ci, p, REACH, doom[i] / FLICKER, PAL["rose"])
		else: # a dark post: its ring says where to stand, brighter as Wick comes near
			var near: bool = run.wick_feet().distance_to(p) < 72.0
			_dotted(ci, p, REACH, PAL["cream"] if near else PAL["stone"], 12, t * 0.6)
			if int(t * 2.0 + i) % 3 == 0: # a cold glint on the glass now and then
				ci.draw_rect(Rect2(p + Vector2(-1, -22), Vector2(2, 2)), PAL["ice"])
			if fill[i] > 0.0:
				_arc(ci, p, REACH, fill[i], PAL["cream"])
				_arc(ci, p, REACH - 2.0, fill[i], PAL["gold"])


func _dotted(ci: CanvasItem, c: Vector2, r: float, col: Color, n: int, spin: float, bold := false) -> void:
	var dot := Vector2(2, 2) if bold else Vector2(2, 1)
	for k in n:
		var a := TAU * float(k) / n + spin
		var q := (c + Vector2(cos(a) * r, sin(a) * r * 0.62)).round()
		if bold:
			ci.draw_rect(Rect2(q - Vector2.ONE, dot + Vector2(2, 2)), PAL["void"])
		ci.draw_rect(Rect2(q, dot), col)


func _arc(ci: CanvasItem, c: Vector2, r: float, u: float, col: Color) -> void:
	var steps := int(36.0 * clampf(u, 0.0, 1.0))
	for k in steps:
		var a := -PI / 2.0 + TAU * float(k) / 36.0
		var q := (c + Vector2(cos(a) * r, sin(a) * r * 0.62)).round()
		ci.draw_rect(Rect2(q, Vector2.ONE), col)
