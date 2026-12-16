extends "res://luxel/arcade/foes/foe_base.gd"
## The Snuffer (snuffer_acolyte art): robed light-thief carrying a brass candle-snuffer.
## Primary routine (Relight the Night): marches deliberately toward the nearest lit lamp (when the host's lamp-snuff
## cooldown is ready), paints a clear 2.2 s wine/rose ring tell while raising its snuffer, then puts the lamp out via
## run.lamps.snuff(i, "snuffer") and triggers an 18 s cooldown so relighting lamps stays worthwhile all night.
## Secondary routine (no lit lamp or on lamp cooldown, or Wick steps close): flanks Wick and telegraphs a snuffer swing.

const MARCH_SPEED := 24.0
const FLANK_SPEED := 38.0
const LAMP_REACH := 18.0
const LAMP_TELL_SECS := 2.2
const LAMP_SNUFF_CD := 18.0
const WICK_RANGE := 38.0
const WICK_TELL_SECS := 0.78
const LOCK_AT := 0.58
const SWING_SECS := 0.42
const SWING_R := 24.0
const RECOVER_SECS := 1.05
const STRIKE_FLASH := 0.16

var _lamp_idx := -1
var _snuffing_lamp := false
var _swing_center := Vector2.ZERO
var _swing_hit := false
var _flank_sign := 1.0
var _cd := 1.0
var _strike_t := 0.0


func _on_spawn() -> void:
	id = "snuffer"
	kind = 0
	anim_name = "routine"
	_flank_sign = 1.0 if (get_instance_id() & 1) == 0 else -1.0


func reach() -> float:
	return 11.0


func centre_y() -> float:
	return 12.0


func shadow_width() -> float:
	return 15.0


func _step_ai(dt: float) -> void:
	if _strike_t > 0.0:
		_strike_t = maxf(_strike_t - dt, 0.0)
		if _strike_t > 0.0:
			tell = {"kind": "ring", "c": _swing_center, "r": SWING_R * draw_scale(), "prog": 1.0,
				"locked": true, "strike": _strike_t / STRIKE_FLASH}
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
	var lm = lamps()
	var can_lamp: bool = host == null or bool(host.can_snuff_lamp())
	_lamp_idx = nearest_lit_lamp(pos) if can_lamp else -1
	var wick_d := pos.distance_to(wick_feet())
	# If Wick steps right into swing range, telegraph a swing at Wick
	if _cd <= 0.0 and wick_d <= WICK_RANGE * draw_scale() and ask_token():
		_snuffing_lamp = false
		_swing_center = pos + (wick_feet() - pos).normalized() * 14.0
		_swing_hit = false
		enter_state(State.TELL, WICK_TELL_SECS, "tell")
		play_sfx("gloam_open")
		return
	if lm != null and _lamp_idx >= 0:
		var lp: Vector2 = lm.pos(_lamp_idx)
		var to_l := lp - pos
		var ld := to_l.length()
		if ld <= LAMP_REACH * draw_scale() and _cd <= 0.0:
			_snuffing_lamp = true
			_swing_center = lp
			_swing_hit = false
			facing = to_l.normalized() if ld > 1.0 else Vector2.DOWN
			enter_state(State.TELL, LAMP_TELL_SECS, "tell")
			play_sfx("gloam_open")
			return
		var dir := to_l / maxf(ld, 0.01)
		move_dir(dir, MARCH_SPEED, dt)
		return
	# No lit lamps or lamp cooldown active: flank toward Wick in an arc (never straight line)
	var to_w := wick_feet() - pos
	var d := to_w.length()
	var fwd := to_w / maxf(d, 0.01)
	var arc := (fwd * 0.72 + fwd.orthogonal() * (0.69 * _flank_sign)).normalized()
	move_dir(arc, FLANK_SPEED, dt)


func _step_tell(dt: float) -> void:
	vel = Vector2.ZERO
	open_now = false
	var lm = lamps()
	if _snuffing_lamp:
		if lm == null or _lamp_idx < 0 or not bool(lm.is_lit(_lamp_idx)) or (host != null and not host.can_snuff_lamp()):
			enter_state(State.ROUTINE, 0.0, "routine")
			return
		var prog := clampf(state_t / LAMP_TELL_SECS, 0.0, 1.0)
		tell_locked = prog >= 0.80
		tell = {"kind": "ring", "c": _swing_center, "r": 16.0 * draw_scale(), "prog": prog,
			"locked": tell_locked, "strike": 0.0}
		if state_t >= LAMP_TELL_SECS:
			enter_state(State.COMMIT, SWING_SECS, "commit")
			play_sfx("gloam_hush")
		return
	var prog2 := clampf(state_t / WICK_TELL_SECS, 0.0, 1.0)
	if state_t < LOCK_AT:
		var to_w := wick_feet() - pos
		if to_w.length_squared() > 1.0:
			facing = to_w.normalized()
			_swing_center = pos + facing * 14.0
	else:
		tell_locked = true
	tell = {"kind": "ring", "c": _swing_center, "r": SWING_R * draw_scale(), "prog": prog2,
		"locked": tell_locked, "strike": 0.0}
	if state_t >= WICK_TELL_SECS:
		enter_state(State.COMMIT, SWING_SECS, "commit")
		play_sfx("gloam_hiss")


func _step_commit(_dt: float) -> void:
	vel = Vector2.ZERO
	if _snuffing_lamp:
		if not _swing_hit and state_t >= SWING_SECS * 0.4:
			_swing_hit = true
			var lm = lamps()
			if lm != null and _lamp_idx >= 0 and bool(lm.is_lit(_lamp_idx)):
				lm.snuff(_lamp_idx, "snuffer")
				if host != null:
					host.note_lamp_snuffed(LAMP_SNUFF_CD)
				_strike_t = STRIKE_FLASH
				play_sfx("snuffer_pop")
				if run != null:
					run.popped.emit(LxStrings.text("ARCADE_F_LAMP_OUT"), _swing_center + Vector2(0.0, -14.0), "mauve")
		if state_t >= state_len:
			open_now = true
			enter_state(State.RECOVER, RECOVER_SECS, "recover")
		return
	if not _swing_hit and state_t >= SWING_SECS * 0.35:
		_swing_hit = true
		_strike_t = STRIKE_FLASH
		var rr := SWING_R * draw_scale() + (float(run.player.BODY_RADIUS) if run != null and run.player != null else 3.5)
		if wick_body().distance_to(_swing_center) <= rr:
			if run != null and run.player != null and run.player.hittable():
				run.hurt_wick("snuffer")
	if state_t >= state_len:
		drop_token()
		open_now = true
		enter_state(State.RECOVER, RECOVER_SECS, "recover")


func _step_recover(_dt: float) -> void:
	vel = Vector2.ZERO
	open_now = true
	if state_t >= state_len:
		open_now = false
		_cd = randf_range(1.6, 2.4)
		_flank_sign = -_flank_sign
		enter_state(State.ROUTINE, 0.0, "routine")


func _on_death() -> void:
	play_sfx("snuffer_pop")
