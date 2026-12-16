extends "res://luxel/arcade/foes/foe_base.gd"
## The Pincushion (thornhog art): rolls through the swarm on a painted lane; dashing across it flips it belly-up!
## Routine: strafes at an angle 75-120 px from Wick (never chasing straight at him).
## Guard: spines resist hits (blocks() -> 35% chip) while curled/rolling; flipped belly-up takes 2.0x damage!
## Tell: curls up with spikes out, paints a wide wine/rose lane with directional chevrons (locks cream).
## Commit: spins rapidly down the painted lane, shoving nearby swarm foes aside. If Wick dashes across it
## (wick_dashing() within flip reach) or it slams into a wall, it flips belly-up into STAGGER with gold open-now ring!

const STRAFE_SPEED := 36.0
const ROLL_SPEED := 142.0
const ROLL_LEN := 124.0
const LANE_W := 18.0
const TELL_SECS := 0.85
const LOCK_AT := 0.65
const ROLL_MAX := 0.95
const RECOVER_SECS := 0.95
const FLIP_SECS := 3.2
const CRASH_SECS := 1.4
const STRIKE_FLASH := 0.14

var _strafe_dir := 1.0
var _roll_dir := Vector2.RIGHT
var _roll_from := Vector2.ZERO
var _roll_done := 0.0
var _cd := 1.2
var _strike_t := 0.0


func _on_spawn() -> void:
	id = "pincushion"
	kind = 2
	anim_name = "routine"
	_strafe_dir = 1.0 if (get_instance_id() & 1) == 0 else -1.0
	_cd = randf_range(0.9, 1.8)


func reach() -> float:
	return 10.0


func centre_y() -> float:
	return 9.0


func shadow_width() -> float:
	return 16.0


func blocks(_from: Vector2) -> bool:
	return state == State.TELL or state == State.COMMIT


func block_chip() -> float:
	return 0.50


func damage_mult() -> float:
	return 2.0 if open_now else 1.0


func eye_offset() -> Vector2:
	var flip := -1.0 if facing.x < 0.0 else 1.0
	return Vector2(4.0 * flip, -11.0)


func touches(body: Vector2, body_r: float) -> bool:
	if state == State.STAGGER:
		return false # flipped belly-up: safe to walk near and punish
	return super.touches(body, body_r)


func _step_ai(dt: float) -> void:
	if _strike_t > 0.0:
		_strike_t = maxf(_strike_t - dt, 0.0)
		if _strike_t > 0.0:
			tell = {"kind": "lane", "a": _roll_from, "b": _roll_from + _roll_dir * ROLL_LEN * draw_scale(),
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
		State.RECOVER:
			_step_recover(dt)
		State.STAGGER:
			_step_stagger(dt)


func _step_routine(dt: float) -> void:
	open_now = false
	_cd = maxf(_cd - dt, 0.0)
	var to_w := wick_feet() - pos
	var dist := to_w.length()
	var dir := to_w / maxf(dist, 0.01)
	var tang := dir.orthogonal() * _strafe_dir
	var radial := 0.45 if dist > 115.0 else (-0.45 if dist < 68.0 else 0.0)
	var move := (tang + dir * radial).normalized()
	move_dir(move, STRAFE_SPEED, dt)
	facing = dir
	if _cd <= 0.0 and dist >= 42.0 and dist <= 155.0 and ask_token():
		_roll_dir = dir
		_roll_from = pos
		_roll_done = 0.0
		enter_state(State.TELL, TELL_SECS, "tell")
		play_sfx("toad_croak")


func _step_tell(dt: float) -> void:
	vel = Vector2.ZERO
	open_now = false
	var prog := clampf(state_t / TELL_SECS, 0.0, 1.0)
	if state_t < LOCK_AT:
		var to_w := wick_feet() - pos
		if to_w.length_squared() > 4.0:
			_roll_dir = _roll_dir.lerp(to_w.normalized(), minf(dt * 4.0, 1.0)).normalized()
			facing = _roll_dir
	else:
		tell_locked = true
	_roll_from = pos
	var span := ROLL_LEN * (1.2 if is_boss() else 1.0)
	tell = {"kind": "lane", "a": _roll_from, "b": _roll_from + _roll_dir * span,
		"w": LANE_W * draw_scale(), "prog": prog, "locked": tell_locked, "strike": 0.0}
	if state_t >= TELL_SECS:
		enter_state(State.COMMIT, ROLL_MAX, "commit")
		play_sfx("toad_whoosh")


func _step_commit(dt: float) -> void:
	# Dash across the rolling Pincushion -> flips it belly-up!
	var flip_r := reach() * draw_scale() + 18.0
	if wick_dashing() and pos.distance_to(wick_feet()) <= flip_r:
		_flip_open(FLIP_SECS, true)
		return
	var step_v := _roll_dir * ROLL_SPEED * dt
	var before := pos
	pos = _walk_step(step_v)
	vel = _roll_dir * ROLL_SPEED
	facing = _roll_dir
	var moved := pos.distance_to(before)
	_roll_done += moved
	_shove_swarm()
	var span := ROLL_LEN * (1.2 if is_boss() else 1.0)
	tell = {"kind": "lane", "a": _roll_from, "b": _roll_from + _roll_dir * span,
		"w": LANE_W * draw_scale(), "prog": 1.0, "locked": true, "strike": 0.0}
	# Hit a wall / rim mid-roll -> crash stagger!
	if moved < step_v.length() * 0.35 and state_t > 0.08:
		_flip_open(CRASH_SECS, false)
		return
	if _roll_done >= span or state_t >= state_len:
		_strike_t = STRIKE_FLASH
		drop_token()
		open_now = true
		enter_state(State.RECOVER, RECOVER_SECS, "brake")


func _flip_open(secs: float, by_dash: bool) -> void:
	drop_token()
	open_now = true
	tell = {"kind": "none"}
	vel = Vector2.ZERO
	enter_state(State.STAGGER, secs, "stagger" if by_dash else "crash")
	play_sfx("crystal_clank" if by_dash else "toad_block")
	if by_dash and run != null:
		run.popped.emit(LxStrings.text("ARCADE_F_FLIPPED"), centre() + Vector2(0.0, -10.0), "gold")


func _shove_swarm() -> void:
	if run == null or run.horde == null:
		return
	var h = run.horde
	if h.has_method("shove"):
		h.shove(pos, reach() * draw_scale() + 10.0, 120.0)


func _step_recover(_dt: float) -> void:
	vel = Vector2.ZERO
	open_now = true
	if state_t >= state_len:
		open_now = false
		_cd = randf_range(2.2, 3.0)
		_strafe_dir = -_strafe_dir
		enter_state(State.ROUTINE, 0.0, "routine")


func _step_stagger(_dt: float) -> void:
	vel = Vector2.ZERO
	open_now = true
	if anim_name == "crash" and state_t > 0.45:
		anim_name = "stagger"
		anim_t = 0.0
	if state_t >= state_len:
		open_now = false
		_cd = randf_range(2.2, 3.0)
		enter_state(State.ROUTINE, 0.0, "routine")


func _on_death() -> void:
	play_sfx("toad_death")
