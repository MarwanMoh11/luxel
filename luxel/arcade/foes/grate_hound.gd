extends "res://luxel/arcade/foes/foe_base.gd"
## The Grate Hound (firedog + firedog_cold art): hot and guarded inside lamplight, cold and open in the dark!
## Routine: prowls toward lit lamplight to stay stoked, or circles Wick at 65-105 px to drag him near a lamp.
## Hot state (in_lamplight with 0.65 s warm grace): firedog.json, blocks() = true (30% chip + metallic sparks).
## Cold state (in the dark): plays quench transition, switches to firedog_cold.json, open_now = true (1.6x damage!).
## Tell -> Commit -> Recover: paints a wine/rose pounce lane (0.70 s, lock cream), bounds along it at 180 px/s,
## then pants in recover (0.95 s).

const PROWL_SPEED := 48.0
const POUNCE_SPEED := 182.0
const POUNCE_LEN := 88.0
const LANE_W := 16.0
const TELL_SECS := 0.70
const LOCK_AT := 0.52
const POUNCE_SECS := 0.46
const RECOVER_SECS := 0.95
const WARM_GRACE := 0.65
const STRIKE_FLASH := 0.14

var hot := true
var _warm_t := 0.0
var _quench_t := 0.0
var _prowl_sign := 1.0
var _pounce_dir := Vector2.RIGHT
var _pounce_from := Vector2.ZERO
var _cd := 1.0
var _strike_t := 0.0


func _on_spawn() -> void:
	id = "grate_hound"
	kind = 4
	anim_name = "routine"
	hot = in_lamplight(pos)
	open_now = not hot
	_prowl_sign = 1.0 if (get_instance_id() & 1) == 0 else -1.0
	_cd = randf_range(0.8, 1.6)


func reach() -> float:
	return 10.0


func centre_y() -> float:
	return 10.0


func shadow_width() -> float:
	return 16.0


func sheet_id() -> String:
	return "grate_hound" if hot else "grate_hound_cold"


func blocks(_from: Vector2) -> bool:
	return hot


func block_chip() -> float:
	return 0.45


func damage_mult() -> float:
	return 1.6 if not hot else 1.0


func eye_glint_color() -> Color:
	if state == State.TELL or state == State.COMMIT:
		return PAL["coral"]
	return PAL["apricot"] if hot else PAL["ice"]


func eye_offset() -> Vector2:
	var flip := -1.0 if facing.x < 0.0 else 1.0
	return Vector2(5.0 * flip, -15.0)


func draw_extra(ci: CanvasItem) -> void:
	# Subtle ember sparks rising off hot iron ribs vs cool steam flick when quenched
	var s := draw_scale()
	var base := centre()
	if hot:
		var t := anim_t * 3.5
		var p1 := (base + Vector2(sin(t) * 5.0 * s, -6.0 * s - fmod(t * 4.0, 7.0))).round()
		ci.draw_rect(Rect2(p1, Vector2.ONE), PAL["apricot"])
	elif _quench_t > 0.0:
		var u := 1.0 - _quench_t / 0.45
		for k in 3:
			var a := -PI * 0.5 + float(k - 1) * 0.55
			var sp := (base + Vector2.from_angle(a) * (4.0 + u * 9.0) * s).round()
			ci.draw_rect(Rect2(sp, Vector2.ONE), PAL["ice"])


func _update_heat(dt: float) -> void:
	if in_lamplight(pos):
		_warm_t = WARM_GRACE
		if not hot:
			hot = true
			play_sfx("gloam_open")
	else:
		_warm_t = maxf(_warm_t - dt, 0.0)
		if hot and _warm_t <= 0.0:
			hot = false
			_quench_t = 0.45
			if state == State.ROUTINE:
				anim_name = "quench"
				anim_t = 0.0
			play_sfx("gloam_hush")
	_quench_t = maxf(_quench_t - dt, 0.0)
	open_now = (not hot) or state == State.RECOVER or state == State.STAGGER


func _step_ai(dt: float) -> void:
	_update_heat(dt)
	if _strike_t > 0.0:
		_strike_t = maxf(_strike_t - dt, 0.0)
		if _strike_t > 0.0:
			tell = {"kind": "lane", "a": _pounce_from, "b": _pounce_from + _pounce_dir * POUNCE_LEN * draw_scale(),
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
	_cd = maxf(_cd - dt, 0.0)
	if anim_name == "quench" and _quench_t <= 0.0:
		anim_name = "routine"
		anim_t = 0.0
	var wf := wick_feet()
	var to_w := wf - pos
	var dist := to_w.length()
	var dir := to_w / maxf(dist, 0.01)
	# If cold and a lit lamp is nearby, lean toward the lamp to stoke its iron grate
	var move := (dir.orthogonal() * _prowl_sign + dir * (0.45 if dist > 95.0 else (-0.35 if dist < 56.0 else 0.1))).normalized()
	if not hot:
		var li := nearest_lit_lamp(pos)
		var lm = lamps()
		if lm != null and li >= 0:
			var lp: Vector2 = lm.pos(li)
			if pos.distance_to(lp) < 160.0:
				move = (move * 0.4 + (lp - pos).normalized() * 0.6).normalized()
	move_dir(move, PROWL_SPEED, dt)
	facing = dir
	if _cd <= 0.0 and dist >= 34.0 and dist <= 110.0 and ask_token():
		_pounce_dir = dir
		_pounce_from = pos
		enter_state(State.TELL, TELL_SECS, "tell")
		play_sfx("gloam_tick")


func _step_tell(dt: float) -> void:
	vel = Vector2.ZERO
	var prog := clampf(state_t / TELL_SECS, 0.0, 1.0)
	if state_t < LOCK_AT:
		var to_w := wick_feet() - pos
		if to_w.length_squared() > 4.0:
			_pounce_dir = _pounce_dir.lerp(to_w.normalized(), minf(dt * 4.5, 1.0)).normalized()
			facing = _pounce_dir
	else:
		tell_locked = true
	_pounce_from = pos
	var span := POUNCE_LEN * (1.2 if is_boss() else 1.0)
	tell = {"kind": "lane", "a": _pounce_from, "b": _pounce_from + _pounce_dir * span,
		"w": LANE_W * draw_scale(), "prog": prog, "locked": tell_locked, "strike": 0.0}
	if state_t >= TELL_SECS:
		enter_state(State.COMMIT, POUNCE_SECS, "commit")
		play_sfx("toad_whoosh")


func _step_commit(dt: float) -> void:
	var step_v := _pounce_dir * POUNCE_SPEED * dt
	pos = _walk_step(step_v)
	vel = _pounce_dir * POUNCE_SPEED
	facing = _pounce_dir
	var span := POUNCE_LEN * (1.2 if is_boss() else 1.0)
	tell = {"kind": "lane", "a": _pounce_from, "b": _pounce_from + _pounce_dir * span,
		"w": LANE_W * draw_scale(), "prog": 1.0, "locked": true, "strike": 0.0}
	if state_t >= state_len:
		_strike_t = STRIKE_FLASH
		drop_token()
		enter_state(State.RECOVER, RECOVER_SECS, "recover")


func _step_recover(_dt: float) -> void:
	vel = Vector2.ZERO
	if state_t >= state_len:
		_cd = randf_range(1.5, 2.3)
		_prowl_sign = -_prowl_sign
		enter_state(State.ROUTINE, 0.0, "routine")


func _on_death() -> void:
	play_sfx("gloam_unravel")
