extends "res://luxel/arcade/foes/foe_base.gd"
## The Collector (snatcher art): skittish light-thief that steals floor gems/chests and flees; kill to drop 2x back!
## Routine: darts toward nearby floor gem clusters, gulps them via run.pickups.steal_gems(), switches to `carry`
## with a bright golden glint, and flees in wide zig-zags away from Wick.
## Carrier / Boss mode: carries a chest (lx_chest = true), taunting along the edge until killed or leave_after expires.
## Cornered tell -> commit -> recover: if Wick closes within 44 px and it holds the attack token, paints a short
## wine/rose peck-swoop lane (0.55 s) and darts cleanly past Wick, then lands baffled (open_now).

const HUNT_SPEED := 58.0
const FLEE_SPEED := 62.0
const SWOOP_SPEED := 175.0
const STEAL_R := 14.0
const PAY_BONUS_CAP := 50.0 # returns 100% stolen + up to this bonus (never doubles a giant hoard gem)
const PAY_GEMS := 6
const TELL_SECS := 0.55
const LOCK_AT := 0.40
const SWOOP_SECS := 0.36
const SWOOP_LEN := 68.0
const LANE_W := 14.0
const RECOVER_SECS := 0.72
const STRIKE_FLASH := 0.12

var stolen_xp := 0.0
var _zig_t := 0.0
var _zig_sign := 1.0
var _swoop_dir := Vector2.RIGHT
var _swoop_from := Vector2.ZERO
var _cd := 1.4
var _strike_t := 0.0
var _steal_t := 0.0


func _on_spawn() -> void:
	id = "collector"
	kind = 5
	anim_name = "hop"
	_zig_sign = 1.0 if (get_instance_id() & 1) == 0 else -1.0


func reach() -> float:
	return 9.0


func centre_y() -> float:
	return 11.0


func shadow_width() -> float:
	return 11.0


func eye_offset() -> Vector2:
	var flip := -1.0 if facing.x < 0.0 else 1.0
	return Vector2(2.0 * flip, -16.0)


func carrying() -> bool:
	return stolen_xp > 0.0 or bool(get_meta("lx_chest", false))


func draw_extra(ci: CanvasItem) -> void:
	if not carrying():
		return
	var s := draw_scale()
	var flip := -1.0 if facing.x < 0.0 else 1.0
	var p := (pos + Vector2(5.0 * flip * s, -14.0 * s)).round()
	var pulse := fmod(anim_t, 0.5) < 0.25
	ci.draw_rect(Rect2(p - Vector2.ONE, Vector2(3.0, 3.0)), PAL["apricot"])
	ci.draw_rect(Rect2(p, Vector2.ONE), PAL["cream"] if pulse else PAL["gold"])


func _step_ai(dt: float) -> void:
	if _strike_t > 0.0:
		_strike_t = maxf(_strike_t - dt, 0.0)
		if _strike_t > 0.0:
			tell = {"kind": "lane", "a": _swoop_from, "b": _swoop_from + _swoop_dir * SWOOP_LEN * draw_scale(),
				"w": LANE_W * draw_scale(), "prog": 1.0, "locked": true, "strike": _strike_t / STRIKE_FLASH}
		elif state != State.TELL and state != State.COMMIT:
			tell = {"kind": "none"}
	match state:
		State.ROUTINE:
			_step_routine(dt)
		State.TELL:
			_step_tell(dt)
		State.COMMIT:
			_step_commit(dt)
		State.RECOVER, State.STAGGER:
			_step_recover(dt)


func _step_routine(dt: float) -> void:
	open_now = false
	_cd = maxf(_cd - dt, 0.0)
	_zig_t += dt
	if _zig_t >= 1.3:
		_zig_t = 0.0
		_zig_sign = -_zig_sign
	_steal_t += dt
	if not is_boss() and _steal_t >= 0.25:
		_steal_t = 0.0
		_try_steal()
	var wf := wick_feet()
	var from_w := pos - wf
	var dist := from_w.length()
	var want_anim := "carry" if carrying() else "flit"
	if anim_name != want_anim:
		anim_name = want_anim
	# If cornered close to Wick, telegraph a darting peck-swoop past him
	if _cd <= 0.0 and dist < 44.0 and ask_token():
		_swoop_dir = (-from_w).normalized() if dist > 1.0 else Vector2.RIGHT
		_swoop_from = pos
		enter_state(State.TELL, TELL_SECS, "tell")
		play_sfx("magpie_alarm")
		return
	if carrying():
		# Flee in wide zig-zags while staying roughly within arena reach so Wick can catch it
		var away := from_w / maxf(dist, 0.01)
		var zig := away.orthogonal() * (0.65 * _zig_sign)
		var pull := -away * 0.45 if dist > 155.0 else away * 0.85
		move_dir((pull + zig).normalized(), FLEE_SPEED, dt)
		return
	var gem_target := _nearest_gem()
	if gem_target != Vector2.INF:
		var to_g := gem_target - pos
		if to_g.length() > 3.0:
			move_dir(to_g.normalized(), HUNT_SPEED, dt)
			return
	# Patrol arc around Wick looking for gems
	var orbit := (from_w.normalized().orthogonal() * _zig_sign + (-from_w.normalized() if dist > 125.0 else from_w.normalized() * 0.3)).normalized()
	move_dir(orbit, HUNT_SPEED, dt)


func _try_steal() -> void:
	if run == null or run.pickups == null or not run.pickups.has_method("steal_gems"):
		return
	var took := float(run.pickups.steal_gems(centre(), STEAL_R * draw_scale()))
	if took > 0.0:
		stolen_xp += took
		play_sfx("magpie_chatter")


func _nearest_gem() -> Vector2:
	if run == null or run.pickups == null or run.pickups.get("gems") == null:
		return Vector2.INF
	var g = run.pickups.gems
	var best := Vector2.INF
	var best_d2 := 180.0 * 180.0
	for p: Vector2 in g.pos:
		var d2 := pos.distance_squared_to(p)
		if d2 < best_d2:
			best_d2 = d2
			best = p
	return best


func _step_tell(dt: float) -> void:
	vel = Vector2.ZERO
	var prog := clampf(state_t / TELL_SECS, 0.0, 1.0)
	if state_t < LOCK_AT:
		var to_w := wick_feet() - pos
		if to_w.length_squared() > 4.0:
			_swoop_dir = _swoop_dir.lerp(to_w.normalized(), minf(dt * 4.0, 1.0)).normalized()
			facing = _swoop_dir
	else:
		tell_locked = true
	_swoop_from = pos
	tell = {"kind": "lane", "a": _swoop_from, "b": _swoop_from + _swoop_dir * SWOOP_LEN * draw_scale(),
		"w": LANE_W * draw_scale(), "prog": prog, "locked": tell_locked, "strike": 0.0}
	if state_t >= TELL_SECS:
		enter_state(State.COMMIT, SWOOP_SECS, "commit")
		play_sfx("owl_whoosh")


func _step_commit(dt: float) -> void:
	pos = _walk_step(_swoop_dir * SWOOP_SPEED * dt)
	vel = _swoop_dir * SWOOP_SPEED
	facing = _swoop_dir
	tell = {"kind": "lane", "a": _swoop_from, "b": _swoop_from + _swoop_dir * SWOOP_LEN * draw_scale(),
		"w": LANE_W * draw_scale(), "prog": 1.0, "locked": true, "strike": 0.0}
	if state_t >= state_len:
		_strike_t = STRIKE_FLASH
		drop_token()
		open_now = true
		enter_state(State.RECOVER, RECOVER_SECS, "baffled")


func _step_recover(_dt: float) -> void:
	vel = Vector2.ZERO
	open_now = true
	if state_t >= state_len:
		open_now = false
		_cd = randf_range(1.6, 2.4)
		enter_state(State.ROUTINE, 0.0, "carry" if carrying() else "flit")


func _on_death() -> void:
	play_sfx("magpie_squawk")
	# Pay back 100% of stolen floor gems + capped bonus on death (bosses.gd handles Grand Collector's hoard)
	if stolen_xp > 0.0 and not is_boss() and run != null and run.pickups != null:
		var total := stolen_xp + minf(stolen_xp, PAY_BONUS_CAP)
		var gems := clampi(ceili(total / 8.0), 1, PAY_GEMS)
		for k in gems:
			run.pickups.drop_gem(pos + Vector2.from_angle(TAU * float(k) / float(gems)) * 12.0, total / float(gems))
		stolen_xp = 0.0
