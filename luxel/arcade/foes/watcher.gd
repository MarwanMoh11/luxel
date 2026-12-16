extends "res://luxel/arcade/foes/foe_base.gd"
## The Watcher (owl art): high-circling flyer that punishes standing still (lighting a lamp!).
## Routine: orbits overhead at medium range (80-130 px), eyes gleaming in the dark.
## Trigger: Wick stands still for STILL_TRIGGER s, or after ORBIT_MAX s when it holds the attack token.
## Tell: hovers high with wings spread, sets lx_wick_lock meta (off-screen coral edge pip), paints a full-reach
## wine/rose ring over Wick that locks cream before the strike.
## Commit: committed dive straight into the locked ring at DIVE_SPEED.
## Recover: lands ruffled on the floor (open_now = true, 1.35x damage taken) before lifting back into orbit.

const CRUISE_HOVER := 16.0
const ORBIT_R := 96.0
const ORBIT_SPEED := 64.0
const STILL_TRIGGER := 0.80
const ORBIT_MAX := 5.2
const TELL_SECS := 0.85
const LOCK_AT := 0.65
const DIVE_SPEED := 235.0
const DIVE_RING_R := 19.0
const RECOVER_SECS := 1.05
const STRIKE_FLASH := 0.16

var _orbit_a := 0.0
var _orbit_dir := 1.0
var _still_t := 0.0
var _orbit_t := 0.0
var _dive_target := Vector2.ZERO
var _strike_t := 0.0


func _on_spawn() -> void:
	id = "watcher"
	kind = 1
	hover_y = CRUISE_HOVER
	anim_name = "cruise"
	_orbit_a = (pos - wick_feet()).angle()
	_orbit_dir = 1.0 if (get_instance_id() & 1) == 0 else -1.0


func flyer() -> bool:
	return true


func reach() -> float:
	return 10.0


func centre_y() -> float:
	return 12.0


func shadow_width() -> float:
	return 11.0


func damage_mult() -> float:
	return 1.35 if open_now else 1.0


func rim_color() -> Color:
	if state == State.TELL:
		return PAL["cream"] if tell_locked else PAL["rose"]
	if state == State.COMMIT:
		return PAL["cream"]
	return Color(PAL["sky"], 0.65) # thin owl legs read clearly in the dark


func eye_offset() -> Vector2:
	var flip := -1.0 if facing.x < 0.0 else 1.0
	return Vector2(2.0 * flip, -18.0)


func touches(body: Vector2, body_r: float) -> bool:
	# Only hurts Wick on the dive itself or when grounded right on top of him, never while high overhead.
	if dead or hover_y > 8.0:
		return false
	return super.touches(body, body_r)


func _step_ai(dt: float) -> void:
	if _strike_t > 0.0:
		_strike_t = maxf(_strike_t - dt, 0.0)
		if _strike_t > 0.0:
			tell = {"kind": "ring", "c": _dive_target, "r": DIVE_RING_R * draw_scale(), "prog": 1.0,
				"locked": true, "strike": _strike_t / STRIKE_FLASH}
		elif state != State.TELL:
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
	hover_y = move_toward(hover_y, CRUISE_HOVER, 28.0 * dt)
	_orbit_t += dt
	var wvel: Vector2 = run.player_vel if run != null else Vector2.ZERO
	if wvel.length_squared() < 324.0: # Wick standing still (e.g. lighting a lamp)
		_still_t += dt
	else:
		_still_t = maxf(_still_t - dt * 0.6, 0.0)
	_orbit_a += _orbit_dir * (ORBIT_SPEED / ORBIT_R) * dt
	var goal := wick_feet() + Vector2.from_angle(_orbit_a) * ORBIT_R
	var to_goal := goal - pos
	if to_goal.length() > 4.0:
		move_dir(to_goal.normalized(), ORBIT_SPEED, dt, false)
	var dist := pos.distance_to(wick_feet())
	var wants_dive := (_still_t >= STILL_TRIGGER and dist < 180.0) or (_orbit_t >= ORBIT_MAX and dist < 175.0)
	if wants_dive and ask_token():
		_still_t = 0.0
		_orbit_t = 0.0
		_dive_target = wick_feet()
		enter_state(State.TELL, TELL_SECS, "tell")
		set_meta("lx_wick_lock", true)
		play_sfx("owl_hoot")


func _step_tell(dt: float) -> void:
	open_now = false
	hover_y = move_toward(hover_y, CRUISE_HOVER + 4.0, 20.0 * dt)
	var prog := clampf(state_t / TELL_SECS, 0.0, 1.0)
	if state_t < LOCK_AT:
		_dive_target = _dive_target.lerp(wick_feet(), minf(dt * 4.5, 1.0))
	else:
		tell_locked = true
	var to_t := _dive_target - pos
	if to_t.length_squared() > 1.0:
		facing = to_t.normalized()
	tell = {"kind": "ring", "c": _dive_target, "r": DIVE_RING_R * draw_scale(), "prog": prog,
		"locked": tell_locked, "strike": 0.0}
	if state_t >= TELL_SECS:
		enter_state(State.COMMIT, 1.2, "commit")
		tell = {"kind": "ring", "c": _dive_target, "r": DIVE_RING_R * draw_scale(), "prog": 1.0,
			"locked": true, "strike": 0.0}
		play_sfx("owl_whoosh")


func _step_commit(dt: float) -> void:
	var to_t := _dive_target - pos
	var dist := to_t.length()
	var step_len := DIVE_SPEED * dt
	if dist <= step_len + 4.0 or state_t >= state_len:
		pos = _walk_step(to_t)
		hover_y = 0.0
		_strike_t = STRIKE_FLASH
		tell = {"kind": "ring", "c": _dive_target, "r": DIVE_RING_R * draw_scale(), "prog": 1.0,
			"locked": true, "strike": 1.0}
		play_sfx("owl_thud")
		drop_token()
		open_now = true
		enter_state(State.RECOVER, RECOVER_SECS, "recover")
		return
	var dir := to_t / dist
	facing = dir
	pos = _walk_step(dir * step_len)
	vel = dir * DIVE_SPEED
	hover_y = lerpf(0.0, CRUISE_HOVER, clampf(dist / 85.0, 0.0, 1.0))


func _step_recover(dt: float) -> void:
	vel = Vector2.ZERO
	open_now = true
	hover_y = move_toward(hover_y, 0.0, 40.0 * dt)
	if state_t >= state_len:
		open_now = false
		_orbit_a = (pos - wick_feet()).angle()
		enter_state(State.ROUTINE, 0.0, "cruise")


func _on_death() -> void:
	play_sfx("owl_squawk")
