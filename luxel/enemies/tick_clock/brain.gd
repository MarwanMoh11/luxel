class_name LxTickClockBrain
extends LxEnemyBrain
## Manor boss minion: Tick Clock, the Clockwork Valet's staff (HP 1.0 = 3 bolts, Shards 1).
## The Mantel Valet (D4E): a black drum mantel clock on spindly legs, the Valet's key too big for it turning in its
## back, the winding holes its eyes, the hands its weapon (art tools/epic/creatures/tick_clock.py; drawing
## tick_clock_draw.gd).
## It keeps its distance: waddles tick-tock to 100-130 px, backs off when Wick comes inside ~80 px, and keeps
## 44+ px from other boss minions. Its attack echoes the Valet's Return Service. Tell 0.48 s: the key winds,
## the alarm rings, it aims (a thin dotted line, coral, cream once locked in the last 0.16 s). Commit: it
## throws its two clock hands as gold darts 0.14 s apart along the locked aim (170 px/s, 160 px, stopped by
## walls, one heart, one hit per volley). Recover 0.8 s: wound down, key turning slowly, open.
## Never placed in a room yet: the Valet's fight may spawn it later (docs/fullgame/level_qa/boss_minions.md).

const BAND_BACK: float = 80.0
const BAND_NEAR: float = 100.0
const BAND_FAR: float = 130.0
const ATTACK_RANGE: float = 150.0
const WIND_TELL: float = 0.48
const LOCK_LEAD: float = 0.16
const THROW_GAP: float = 0.14
const THROW_TIME: float = 0.24
const DART_SPEED: float = 170.0
const DART_RANGE: float = 160.0
const DART_HIT_R: float = 6.0
const DART_LEN: float = 5.0
const AIM_LEN: float = 60.0
const THROW_RECOVER: float = 0.8
const THROW_COOLDOWN: float = 0.45
const NOTICE_TIME: float = 0.24
const TICK_RATE: float = 7.0
const SEP_R: float = 46.0
const MINION_KINDS: PackedStringArray = ["chandelet", "tick_clock"]

var aim_dir: Vector2 = Vector2.RIGHT
var aim_locked: bool = false
var throw_t: float = 0.0
var throws_done: int = 0
var volley: int = 0
var volley_hit: int = -1
var darts: Array[Dictionary] = []
var tick_phase: int = 0
var strafe_sign: float = 1.0
var wander_t: float = 0.0
var wander_dir: Vector2 = Vector2.ZERO
var clock := LxAnimClock.new() # one-shot anims from frame 0; gait() keeps the waddle and tick (kit/anim_clock.gd)


func _init() -> void:
	kind = "tick_clock"
	island_id = 1
	max_hp = 1.0
	hp = 1.0
	body_radius = 6.5
	routine_speed = 66.0
	leash_radius = 170.0
	notice_radius = 140.0
	tell_time = WIND_TELL
	recover_time = THROW_RECOVER
	give_up_time = 1.6
	shard_drop = 1
	attack_damage = 1.0


func setup(spec: Dictionary, p_director: LxAttackDirector = null, p_world: Node = null) -> void:
	super.setup(spec, p_director, p_world)
	aim_dir = Vector2.from_angle(facing)
	aim_locked = false
	throw_t = 0.0
	throws_done = 0
	volley = 0
	volley_hit = -1
	darts.clear()
	strafe_sign = 1.0 if _randf_range(0.0, 1.0) < 0.5 else -1.0
	wander_t = _randf_range(0.5, 1.3)


func _step_brain(dt: float) -> void:
	_step_brain_inner(dt)
	clock.step(self)


func _step_brain_inner(dt: float) -> void:
	_tick_darts(dt)
	# Audible tick-tock while it walks (every half waddle).
	if state in [State.POSITION, State.WAIT_TOKEN, State.RETURN]:
		var tp: int = int(clock.gait(self) * TICK_RATE / PI)
		if tp != tick_phase:
			tick_phase = tp
			if tp % 4 == 0:
				_emit_sfx("footstep_wood")
	match state:
		State.ROUTINE:
			_step_routine(dt)
		State.NOTICE:
			_face_wick(dt, 7.0)
			state_timer -= dt
			if state_timer <= 0.0:
				state = State.POSITION
		State.POSITION, State.WAIT_TOKEN:
			_step_position(dt)
		State.TELL:
			_step_tell(dt)
		State.COMMIT:
			_step_commit(dt)
		State.RECOVER, State.STAGGER:
			state_timer -= dt
			if state_timer <= 0.0:
				_release_token()
				cooldown = THROW_COOLDOWN if state == State.RECOVER else 0.5
				state = State.RETURN if _should_give_up() else State.POSITION
		State.RETURN:
			_step_return(dt)


func _waddle_speed(base: float) -> float:
	# Tick-tock gait averaging ~base: a lurch on each step.
	return base * (0.3 + 1.1 * absf(sin(clock.gait(self) * TICK_RATE)))


func _step_routine(dt: float) -> void:
	wander_t -= dt
	if wander_t <= 0.0:
		wander_t = _randf_range(0.8, 1.6)
		var off: Vector2 = home - pos
		wander_dir = off.normalized() if off.length() > 18.0 else Vector2.from_angle(_randf_range(-PI, PI)) * 0.5
	if wander_dir.length_squared() > 0.01:
		_move_step(wander_dir * _waddle_speed(routine_speed * 0.3) * dt, false)
		_turn_toward(wander_dir.angle(), 4.0, dt)
	if _has_player():
		var wp: Vector2 = _get_wick_pos()
		if wp.distance_to(pos) <= notice_radius and _has_clear_view(pos, wp):
			_enter_notice()


## Away-push from other live boss minions within SEP_R (any director), length <= 1.
func _minion_separation() -> Vector2:
	var par: Node = get_parent()
	if par == null:
		return Vector2.ZERO
	var acc: Vector2 = Vector2.ZERO
	for n: Node in par.get_children():
		if n == self or not (n is LxEnemyBrain):
			continue
		var o: LxEnemyBrain = n as LxEnemyBrain
		if not o.is_alive() or not (o.kind in MINION_KINDS):
			continue
		var d: Vector2 = pos - o.pos
		var dl: float = d.length()
		if dl >= SEP_R:
			continue
		var away: Vector2 = d / dl if dl > 0.5 else Vector2.from_angle(float(get_instance_id() % 628) * 0.01)
		acc += away * (SEP_R - dl) / SEP_R
	return acc.limit_length(1.0)


func _step_position(dt: float) -> void:
	if _should_give_up():
		lost_t += dt
		if lost_t >= give_up_time:
			_release_token()
			state = State.RETURN
			lost_t = 0.0
			return
	else:
		lost_t = 0.0

	var to_w: Vector2 = _get_wick_pos() - pos
	var dist: float = to_w.length()
	if dist > 0.1:
		var dir: Vector2 = to_w / dist
		_face_wick(dt, 6.0)
		var step: Vector2 = Vector2.ZERO
		if dist > BAND_FAR:
			step = dir * _waddle_speed(routine_speed)
		elif dist < BAND_BACK:
			step = -dir * _waddle_speed(routine_speed * 0.9)
		elif dist < BAND_NEAR:
			step = -dir * _waddle_speed(routine_speed * 0.5)
		else:
			step = Vector2(-dir.y, dir.x) * strafe_sign * _waddle_speed(routine_speed * 0.45)
		step += _minion_separation() * routine_speed
		var before: Vector2 = pos
		_move_step(step * dt, false)
		if step.length_squared() > 1.0 and before.distance_to(pos) < step.length() * dt * 0.2:
			strafe_sign = -strafe_sign

	var can_tok: bool = _can_claim_token()
	state = State.POSITION if can_tok else State.WAIT_TOKEN
	if can_tok and cooldown <= 0.0 and dist <= ATTACK_RANGE and _is_on_screen() and _has_clear_view(pos, _get_wick_pos()) and _claim_token():
		aim_dir = to_w.normalized() if dist > 0.1 else Vector2.from_angle(facing)
		facing = aim_dir.angle()
		state = State.TELL
		is_counter_attack = false
		aim_locked = false
		last_tell_duration = _scaled_tell(WIND_TELL, false, attack_damage)
		state_timer = last_tell_duration
		_emit_attack_started()
		_emit_sfx("clockwork_chime")


func _step_tell(dt: float) -> void:
	# Aims at Wick until the last 0.16 s (scaled), then the aim locks.
	if not aim_locked and state_timer <= LOCK_LEAD * _assist_tell_scale():
		aim_locked = true
	if not aim_locked and _has_player():
		var to_w: Vector2 = _get_wick_pos() - pos
		if to_w.length() > 0.1:
			aim_dir = to_w.normalized()
			_turn_toward(aim_dir.angle(), 8.0, dt)
	state_timer -= dt
	if state_timer <= 0.0:
		aim_locked = true
		state = State.COMMIT
		throw_t = 0.0
		throws_done = 0
		volley += 1
		_throw_dart()


func _step_commit(dt: float) -> void:
	throw_t += dt
	if throws_done < 2 and throw_t >= THROW_GAP:
		_throw_dart()
	if throw_t >= THROW_TIME and throws_done >= 2:
		state = State.RECOVER
		state_timer = maxf(MIN_RECOVER_TIME, THROW_RECOVER)
		last_recover_duration = state_timer


func _throw_dart() -> void:
	throws_done += 1
	var side: Vector2 = Vector2(-aim_dir.y, aim_dir.x) * (1.0 if throws_done == 1 else -1.0)
	darts.append({"p": pos + aim_dir * (body_radius + 2.0) + side, "d": aim_dir, "left": DART_RANGE, "v": volley})
	_emit_sfx("dash_whoosh")


func _tick_darts(dt: float) -> void:
	for k: int in range(darts.size() - 1, -1, -1):
		var dd: Dictionary = darts[k]
		var p0: Vector2 = dd["p"] as Vector2
		var dir: Vector2 = dd["d"] as Vector2
		var step: float = minf(DART_SPEED * dt, float(dd["left"]))
		var p1: Vector2 = p0 + dir * step
		if not _has_clear_view(p0, p1):
			darts.remove_at(k) # stopped by a wall
			continue
		var vid: int = int(dd["v"])
		if volley_hit != vid and _has_player():
			var wp: Vector2 = _get_wick_pos()
			if Geometry2D.get_closest_point_to_segment(wp, p0, p1).distance_to(wp) <= DART_HIT_R:
				volley_hit = vid
				_emit_player_hit(dir)
				darts.remove_at(k)
				continue
		dd["p"] = p1
		dd["left"] = float(dd["left"]) - step
		if float(dd["left"]) <= 0.01:
			darts.remove_at(k)


func _step_return(dt: float) -> void:
	var to_h: Vector2 = home - pos
	if to_h.length() <= 3.5:
		pos = home
		state = State.ROUTINE
		lost_t = 0.0
		return
	_turn_toward(to_h.angle(), 4.0, dt)
	_move_step(to_h.limit_length(routine_speed * dt), false)
	if _has_player() and not _should_give_up() and _get_wick_pos().distance_to(pos) <= notice_radius * 0.6:
		_enter_notice()


func _face_wick(dt: float, rate: float) -> void:
	if not _has_player():
		return
	var to_w: Vector2 = _get_wick_pos() - pos
	if to_w.length() > 0.1:
		_turn_toward(to_w.angle(), rate, dt)


func _should_give_up() -> bool:
	return not _has_player() or _get_wick_pos().distance_to(home) > leash_radius + 24.0


func _enter_notice() -> void:
	state = State.NOTICE
	state_timer = NOTICE_TIME
	alert_t = 0.6
	lost_t = 0.0
	_emit_sfx("clockwork_chime")


func take_hit(hit: LxHit) -> int:
	if state == State.DEAD or hit == null:
		return HitResult.GLANCED
	var open: bool = state == State.RECOVER or state == State.STAGGER
	var res: int = super.take_hit(hit)
	if res == HitResult.CHIPPED:
		_emit_sfx("shield_clang")
		if state == State.ROUTINE or state == State.RETURN:
			_enter_notice()
		if open:
			return HitResult.OPENED
	return res


func _die(hit: Object) -> void:
	_spawn_death_burst()
	super._die(hit)


func _spawn_death_burst() -> void:
	_emit_sfx("cuckoo_pop")
	LxDamageFx.boss_impact(pos, 0.05, 30.0, 40.0, 38.0, 1.25, 0.22)
	if not LxDeathFx.owns(kind) and Lx.player != null and is_instance_valid(Lx.player) and Lx.player.has_method("spawn_sparks"): # D10: its own death
		# Springs (stone) and cogs (gold / apricot) flying out.
		for si: int in range(8):
			var sd: Vector2 = Vector2.from_angle(float(si) * (TAU / 8.0) + 0.4)
			var col: Color = (PAL["gold"] if si % 2 == 0 else (PAL["stone"] if si % 4 == 1 else PAL["apricot"])) as Color
			Lx.player.call("spawn_sparks", pos, sd, 2, col, 36.0, 90.0, 0.36)


func _body_color() -> Color:
	return PAL["apricot"] as Color


func _visual_offset() -> Vector2:
	if state == State.TELL:
		var prog: float = 1.0 - clampf(state_timer / maxf(last_tell_duration, 0.05), 0.0, 1.0)
		var shake: float = 0.0 if LxHudFx.flash_reduced() else (1.0 if int(anim_t * 30.0) % 2 == 0 else -1.0) * prog
		return (-aim_dir * 2.0 * prog + Vector2(shake, 0.0)).round()
	if state == State.COMMIT:
		# leans into the throw, then the hands leaving kick it back a step (draw only; the darts leave from pos)
		var kick: float = clampf(1.0 - (throw_t - THROW_GAP) / 0.10, 0.0, 1.0) if throw_t >= THROW_GAP else 0.0
		return (aim_dir * (2.0 - 5.0 * kick)).round()
	if state == State.RECOVER:
		# wound down: it rocks back on its heels and sags, ticking slower
		var rock: float = maxf(0.0, 1.0 - anim_t / 0.3)
		var sag: float = 0.0 if LxHudFx.flash_reduced() else roundf(absf(sin(anim_t * 3.0)) * 1.0)
		return (-aim_dir * 2.0 * rock + Vector2(0.0, 1.0 + sag)).round()
	if state == State.POSITION or state == State.WAIT_TOKEN:
		return Vector2(0.0, -roundf(absf(sin(anim_t * TICK_RATE)) * 1.0))
	return Vector2.ZERO


func _draw() -> void:
	LxTickClockDraw.pick(self) # its own walk / notice anims (drawing only)
	super._draw()


func _draw_extra(off: Vector2) -> void:
	LxTickClockDraw.draw_extra(self, off) # the aim line and the thrown hands (tick_clock_draw.gd)
