extends RefCounted
## XP gems on the floor (JUICE, ARCADE_VS_SPEC.md 5.1), as packed arrays (no object per gem): a kill leaves one where
## the foe fell, its tier by value (spark 1-2, glow 3-9, flame 10-49, star 50+). Past `cap` gems the OLDEST lying gem's
## value goes into the HOARD (one wine gem, made at that gem's spot the first time), which pays it all at once; the
## new gem lies where its foe fell, so the gems round the fight stay worth walking to (INTEGRATE). A gem hops out
## of its foe and floats. Inside the pickup radius (PICK_R x magnet) it kicks away from Wick, then rushes to the lantern
## (KICK px/s outward, turned round at 900 px/s^2, to 320; Vampire Survivors' pull) and is taken 6 px from it: its light feeds the level-ups (prog.add_light) and the jam's chime ladder rings. A vacuum calls every gem in,
## staggered by distance over VACUUM_SPREAD s. Steps in world seconds only; draws in the pickups' painters.

const ART := preload("res://luxel/arcade/run/pickups/pickup_art.gd")
const CAP_DESKTOP := 240
const CAP_WEB := 160
const PICK_R := 40.0 ## px from Wick's body, x the magnet stat (16 until 2026-12-09: he had to stand on them)
const KICK := 110.0 ## px/s away from Wick as the pull takes hold (about 7 px)
const HOP := 0.28 ## s a new gem takes to hop out of its foe
const HOP_H := 9.0
const TRAIL := ["sky", "lime", "gold", "rose", "rose"] ## per tier (ART.Kind SPARK..HOARD): its streak flying in
const FLY_ACCEL := 900.0
const FLY_MAX := 320.0
const TAKE_R := 6.0 ## px from the lantern
const VACUUM_SPREAD := 1.2 ## s from the nearest gem's call to the farthest's
const CHIME_GAP := 0.035 ## s between two gem chimes (world time; the light is never held back)
const CHIME_GAP_VACUUM := 0.02
const TWINKLE := 0.45 ## s per twinkle frame
const ST_LIE := 0
const ST_WAIT := 1 ## called by a vacuum, waiting its turn
const ST_FLY := 2

var run ## arcade_run.gd, duck-typed
var art: ART
var cap := CAP_DESKTOP
var pos := PackedVector2Array()
var val := PackedFloat32Array()
var state := PackedByteArray()
var speed := PackedFloat32Array() ## px/s while flying; the wait left (s) while ST_WAIT
var born := PackedFloat32Array() ## run seconds it fell (the hoard starts at the oldest)
var hoard_on := false
var hoard_pos := Vector2.ZERO
var hoard_val := 0.0
var hoard_state := ST_LIE
var hoard_speed := 0.0
var taken := 0 ## gems collected this night (the hoard counts as one)
var light := 0.0 ## light they brought (after growth)
var merged := 0 ## gems that went into the hoard
var _chime_t := 0.0
var _vacuum_t := 0.0 ## s the vacuum's faster chimes still last


func setup(r, a: ART) -> void:
	run = r
	art = a
	cap = CAP_WEB if OS.has_feature("web") else CAP_DESKTOP


func reset() -> void:
	pos.clear()
	val.clear()
	state.clear()
	speed.clear()
	born.clear()
	hoard_on = false
	hoard_val = 0.0
	hoard_state = ST_LIE
	taken = 0
	light = 0.0
	merged = 0
	_chime_t = 0.0
	_vacuum_t = 0.0


func count() -> int:
	return pos.size() + (1 if hoard_on else 0)


## Tier (ART.Kind SPARK..STAR) for a gem of value `v`.
static func tier(v: float) -> int:
	if v >= 50.0:
		return ART.Kind.STAR
	if v >= 10.0:
		return ART.Kind.FLAME
	if v >= 3.0:
		return ART.Kind.GLOW
	return ART.Kind.SPARK


## A gem of `v` light falls at `at` (into the hoard past the cap).
func drop(at: Vector2, v: float) -> void:
	if v <= 0.0:
		return
	if pos.size() >= cap: # the oldest lying gem goes into the hoard; the new one falls where the fight is (INTEGRATE)
		var oldest := -1
		for i in born.size():
			if state[i] == ST_LIE and (oldest < 0 or born[i] < born[oldest]):
				oldest = i
		if oldest < 0: # every gem is flying in: this one joins the hoard
			_hoard_add(at, v)
			return
		_hoard_add(pos[oldest], val[oldest])
		_swap_remove(oldest)
	pos.append(at.round())
	val.append(v)
	state.append(ST_LIE)
	speed.append(0.0)
	born.append(float(run.run_time))


## `v` light into the hoard (made at `at` the first time).
func _hoard_add(at: Vector2, v: float) -> void:
	if not hoard_on:
		hoard_on = true
		hoard_pos = at.round()
		hoard_state = ST_LIE
		hoard_val = 0.0
	hoard_val += v
	merged += 1


## Every gem on the map flies in, the nearest first, the farthest VACUUM_SPREAD s later.
func vacuum() -> void:
	var body: Vector2 = run.player.body_centre()
	var far := 1.0
	for i in pos.size():
		far = maxf(far, body.distance_to(pos[i]))
	if hoard_on:
		far = maxf(far, body.distance_to(hoard_pos))
	for i in pos.size():
		if state[i] == ST_LIE:
			state[i] = ST_WAIT
			speed[i] = VACUUM_SPREAD * body.distance_to(pos[i]) / far
	if hoard_on and hoard_state == ST_LIE:
		hoard_state = ST_WAIT
		hoard_speed = VACUUM_SPREAD * body.distance_to(hoard_pos) / far
	_vacuum_t = VACUUM_SPREAD + 0.6


## The lying gems within `r` of `p` (and the hoard) leave the floor; returns their light (THE MAGPIE KING's theft).
func steal(p: Vector2, r: float) -> float:
	var got := 0.0
	var r2 := r * r
	for i in range(pos.size() - 1, -1, -1):
		if state[i] == ST_LIE and p.distance_squared_to(pos[i]) <= r2:
			got += val[i]
			_swap_remove(i)
	if hoard_on and hoard_state == ST_LIE and p.distance_squared_to(hoard_pos) <= r2:
		got += hoard_val
		hoard_on = false
		hoard_val = 0.0
	return got


## World seconds: the magnet, the flights, the takes.
func step(dt: float) -> void:
	_chime_t = maxf(_chime_t - dt, 0.0)
	_vacuum_t = maxf(_vacuum_t - dt, 0.0)
	var body: Vector2 = run.player.body_centre()
	var target: Vector2 = run.lantern()
	var r := PICK_R * float(_stat("magnet", 1.0))
	var r2 := r * r
	var i := 0
	while i < pos.size():
		var s := state[i]
		if s == ST_LIE:
			if body.distance_squared_to(pos[i]) <= r2:
				state[i] = ST_FLY
				speed[i] = -KICK
		elif s == ST_WAIT:
			speed[i] -= dt
			if speed[i] <= 0.0:
				state[i] = ST_FLY
				speed[i] = -KICK
		if state[i] == ST_FLY:
			var v := minf(speed[i] + FLY_ACCEL * dt, FLY_MAX)
			speed[i] = v
			var d := target - pos[i]
			var dist := d.length()
			if v > 0.0 and dist <= TAKE_R + v * dt:
				var gv := val[i]
				_swap_remove(i)
				_take(gv, false)
				continue
			pos[i] += d / maxf(dist, 0.01) * v * dt
		i += 1
	if hoard_on:
		_step_hoard(dt, body, target, r2)


func _step_hoard(dt: float, body: Vector2, target: Vector2, r2: float) -> void:
	if hoard_state == ST_LIE and body.distance_squared_to(hoard_pos) <= r2:
		hoard_state = ST_FLY
		hoard_speed = -KICK
	elif hoard_state == ST_WAIT:
		hoard_speed -= dt
		if hoard_speed <= 0.0:
			hoard_state = ST_FLY
			hoard_speed = -KICK
	if hoard_state != ST_FLY:
		return
	hoard_speed = minf(hoard_speed + FLY_ACCEL * dt, FLY_MAX)
	var d := target - hoard_pos
	if hoard_speed > 0.0 and d.length() <= TAKE_R + hoard_speed * dt:
		hoard_on = false
		var v := hoard_val
		hoard_val = 0.0
		_take(v, true)
		return
	hoard_pos += d.normalized() * hoard_speed * dt


## A gem's light reaches the lantern.
func _take(v: float, hoard: bool) -> void:
	var g := v * float(_stat("growth", 1.0))
	var big := hoard or tier(v) >= ART.Kind.FLAME
	var gap := CHIME_GAP_VACUUM if _vacuum_t > 0.0 else CHIME_GAP
	if hoard:
		run.shard_audio.star_run(run.prog.light_fill())
		run.fx.play("shard_cascade", 0.0)
	elif _chime_t <= 0.0 or big:
		run.shard_audio.arrive(run.prog.fill_after(g), big)
		_chime_t = gap
	run.shard_fx.drink(run.lantern(), big)
	var ups: int = run.prog.add_light(g)
	if ups > 0:
		run.shard_audio.full()
	run.scoring.on_shard(g)
	taken += 1
	light += g
	run.events.xp_gained.emit(g)
	run.events.pickup.emit("gem", g, run.lantern())


func _swap_remove(i: int) -> void:
	var last := pos.size() - 1
	if i != last:
		pos[i] = pos[last]
		val[i] = val[last]
		state[i] = state[last]
		speed[i] = speed[last]
		born[i] = born[last]
	pos.resize(last)
	val.resize(last)
	state.resize(last)
	speed.resize(last)
	born.resize(last)


func _stat(id: String, dflt: float) -> float:
	if run.build == null:
		return dflt
	return float(run.build.stats.get(id, dflt))


## Lying and waiting gems (GROUND layer) or flying ones (ABOVE), inside `rect`.
func draw(ci: CanvasItem, rect: Rect2, flying: bool) -> void:
	var t: float = run.anim_time
	var now: float = run.run_time
	var target: Vector2 = run.lantern()
	var shade: Color = LxPalette.PAL["void"]
	shade.a = 0.45
	for i in pos.size():
		if (state[i] == ST_FLY) != flying:
			continue
		var p := pos[i]
		if not rect.has_point(p):
			continue
		var ph := born[i] * 3.7 + p.x * 0.11 if not flying else 0.0 # its own beat (slots move, so never by index)
		var k := tier(val[i])
		if flying:
			_trail(ci, p, target, speed[i], k)
		else:
			ci.draw_rect(Rect2(p.round() + Vector2(-2, 3), Vector2(4, 1)), shade)
			var hop := (now - born[i]) / HOP
			p.y -= HOP_H * 4.0 * hop * (1.0 - hop) if hop < 1.0 else 1.0 + sin(t * 4.0 + ph)
		art.draw(ci, k, int(t / TWINKLE + ph) % 2, p)
	if hoard_on and (hoard_state == ST_FLY) == flying and rect.has_point(hoard_pos):
		if flying:
			_trail(ci, hoard_pos, target, hoard_speed, ART.Kind.HOARD)
		art.draw(ci, ART.Kind.HOARD, int(t / (TWINKLE * 0.5)) % 2, hoard_pos)


## The streak behind a gem rushing in, longer the faster it flies.
func _trail(ci: CanvasItem, p: Vector2, target: Vector2, v: float, k: int) -> void:
	if v <= 40.0:
		return
	var back := target.direction_to(p) * minf(v * 0.02, 6.0)
	var c: Color = LxPalette.PAL[TRAIL[k]]
	ci.draw_rect(Rect2((p + back - Vector2.ONE).round(), Vector2(3, 3)), c)
	ci.draw_rect(Rect2((p + back * 2.0 - Vector2.ONE).round(), Vector2(2, 2)), c)
	ci.draw_rect(Rect2((p + back * 3.0).round(), Vector2.ONE), c)
