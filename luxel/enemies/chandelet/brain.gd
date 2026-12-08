class_name LxChandeletBrain
extends LxEnemyBrain
## Manor boss minion: Chandelet, the Chandelier's brood (HP 1.0 = 3 bolts, Shards 1).
## A candle-kneed iron spider with a melted wax face (D4E art: tools/epic/creatures/chandelet.py; its own poses are
## picked by chandelet_draw.gd). It scuttles in on its ring-arm legs to 70-90 px, orbiting while it waits for the token and keeping 44+ px from other boss minions.
## Its attack echoes the Chandelier's plunge. Tell 0.42 s: its flames flare, it crouches, and a thin
## dashed ring marks the spot it will land on (Wick, locked in the last 0.16 s: coral, then cream).
## Commit: a 0.4 s leap in an arc (sprite up to 22 px, shadow left on the floor) that crashes on the spot,
## one hit within 16 px, a splash of wax drops and a spark; walls stop it short. Recover 0.7 s, guttering, open.
## The Chandelier's snapped chains shake it loose in manor_r11 (luxel/bosses/chandelier/chandelier_brood.gd).

const BAND_NEAR: float = 70.0
const BAND_FAR: float = 90.0
const ATTACK_RANGE: float = 104.0
const DIVE_TELL: float = 0.42
const LOCK_LEAD: float = 0.16
const LEAP_TIME: float = 0.4
const LEAP_HEIGHT: float = 22.0
const LEAP_MAX: float = 116.0
const LAND_HIT_R: float = 16.0
const MARK_R: float = 16.0 ## the drawn crash ring = its hit (LAND_HIT_R): D4L WARNSTYLE
const LAND_FLASH: float = 0.18 ## s the crash ring flashes after it lands (the struck look of every other blow)
const DIVE_RECOVER: float = 0.7
const DIVE_COOLDOWN: float = 0.35
const NOTICE_TIME: float = 0.22
const HOP_RATE: float = 9.0
const BLOCKED_FRAC: float = 0.35
const SEP_R: float = 46.0
const MINION_KINDS: PackedStringArray = ["chandelet", "tick_clock", "wax_waltzer"]
const DROP_LIFE: float = 0.38

var land_at: Vector2 = Vector2.ZERO
var leap_from: Vector2 = Vector2.ZERO
var leap_t: float = 0.0
var leap_blocked: bool = false
var aim_locked: bool = false
var hit_done: bool = false
var orbit_sign: float = 1.0
var wander_t: float = 0.0
var wander_dir: Vector2 = Vector2.ZERO
var drops: Array[Dictionary] = []
var clock := LxAnimClock.new() # one-shot anims from frame 0; gait() steers the hops (kit/anim_clock.gd)
var look := LxChandeletDraw.new() # drawing only: its own poses (tic, wake, notice, crash) and where its flames are


func _init() -> void:
	kind = "chandelet"
	island_id = 1
	max_hp = 1.0
	hp = 1.0
	body_radius = 6.5
	routine_speed = 72.0
	leash_radius = 170.0
	notice_radius = 140.0
	tell_time = DIVE_TELL
	recover_time = DIVE_RECOVER
	give_up_time = 1.6
	shard_drop = 1
	attack_damage = 1.0


func setup(spec: Dictionary, p_director: LxAttackDirector = null, p_world: Node = null) -> void:
	super.setup(spec, p_director, p_world)
	land_at = pos
	leap_from = pos
	leap_t = 0.0
	leap_blocked = false
	aim_locked = false
	hit_done = false
	drops.clear()
	orbit_sign = 1.0 if _randf_range(0.0, 1.0) < 0.5 else -1.0
	wander_t = _randf_range(0.4, 1.2)
	wander_dir = Vector2.ZERO


func _step_brain(dt: float) -> void:
	_step_brain_inner(dt)
	clock.step(self)


func _step_brain_inner(dt: float) -> void:
	_tick_drops(dt)
	match state:
		State.ROUTINE:
			_step_routine(dt)
		State.NOTICE:
			_face_wick(dt, 8.0)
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
				cooldown = DIVE_COOLDOWN if state == State.RECOVER else 0.5
				state = State.RETURN if _should_give_up() else State.POSITION
		State.RETURN:
			_step_return(dt)


func _hop_speed(base: float) -> float:
	# Bursty hops averaging ~base: slow at the bottom of a hop, fast at its peak.
	return base * (0.25 + 1.15 * absf(sin(clock.gait(self) * HOP_RATE)))


func _step_routine(dt: float) -> void:
	wander_t -= dt
	if wander_t <= 0.0:
		wander_t = _randf_range(0.7, 1.4)
		var off: Vector2 = home - pos
		wander_dir = off.normalized() if off.length() > 18.0 else Vector2.from_angle(_randf_range(-PI, PI)) * 0.5
	if wander_dir.length_squared() > 0.01:
		_move_step(wander_dir * _hop_speed(routine_speed * 0.35) * dt, false)
		_turn_toward(wander_dir.angle(), 5.0, dt)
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
		_face_wick(dt, 7.0)
		var step: Vector2 = Vector2.ZERO
		if dist > BAND_FAR:
			step = dir * _hop_speed(routine_speed)
		elif dist < BAND_NEAR:
			step = -dir * _hop_speed(routine_speed * 0.6)
		else:
			# In its band: swing round Wick, never idle.
			step = Vector2(-dir.y, dir.x) * orbit_sign * _hop_speed(routine_speed * 0.55)
		step += _minion_separation() * routine_speed
		var before: Vector2 = pos
		_move_step(step * dt, false)
		if step.length_squared() > 1.0 and before.distance_to(pos) < step.length() * dt * 0.2:
			orbit_sign = -orbit_sign

	var can_tok: bool = _can_claim_token()
	state = State.POSITION if can_tok else State.WAIT_TOKEN
	if can_tok and cooldown <= 0.0 and dist <= ATTACK_RANGE and _is_on_screen() and _has_clear_view(pos, _get_wick_pos()) and _claim_token():
		land_at = _get_wick_pos()
		facing = to_w.angle() if dist > 0.1 else facing
		state = State.TELL
		is_counter_attack = false
		aim_locked = false
		last_tell_duration = _scaled_tell(DIVE_TELL, false, attack_damage)
		state_timer = last_tell_duration
		hit_done = false
		_emit_attack_started()
		_emit_sfx("brazier_lit")


func _step_tell(dt: float) -> void:
	# The landing mark follows Wick until the last 0.16 s (scaled), then locks.
	if not aim_locked and state_timer <= LOCK_LEAD * _assist_tell_scale():
		aim_locked = true
	if not aim_locked and _has_player():
		land_at = _get_wick_pos()
		var to_w: Vector2 = land_at - pos
		if to_w.length() > 0.1:
			_turn_toward(to_w.angle(), 6.0, dt)
	state_timer -= dt
	if state_timer <= 0.0:
		aim_locked = true
		var off: Vector2 = land_at - pos
		if off.length() > LEAP_MAX:
			land_at = pos + off.normalized() * LEAP_MAX
		state = State.COMMIT
		leap_from = pos
		leap_t = 0.0
		leap_blocked = false
		hit_done = false
		_emit_sfx("gust_whoosh")


func _step_commit(dt: float) -> void:
	leap_t += dt
	var u: float = clampf(leap_t / LEAP_TIME, 0.0, 1.0)
	if not leap_blocked:
		var want: Vector2 = leap_from.lerp(land_at, u) - pos
		var before: Vector2 = pos
		_move_step(want, false)
		var wl: float = want.length()
		if wl > 0.5 and before.distance_to(pos) < wl * BLOCKED_FRAC:
			leap_blocked = true # a wall: it comes down where it is
	if u >= 1.0:
		_land()


func _land() -> void:
	var unsafe: bool = world_ctx != null and is_instance_valid(world_ctx) and world_ctx.has_method("is_point_safe") and not bool(world_ctx.call("is_point_safe", pos))
	if unsafe and world_ctx.has_method("find_nearest_safe_point"):
		var safe: Vector2 = world_ctx.call("find_nearest_safe_point", pos) as Vector2
		if safe.distance_to(pos) <= 24.0:
			pos = safe
			_clamp_to_leash()
	if not hit_done and _has_player() and pos.distance_to(_get_wick_pos()) <= LAND_HIT_R:
		hit_done = true
		_emit_player_hit(_get_wick_pos() - leap_from)
	_emit_sfx("crystal_clank")
	var fred: bool = LxHudFx.flash_reduced()
	drops.clear()
	for k: int in range(4):
		var ang: float = -PI * 0.5 + (float(k) - 1.5) * 0.7 + _randf_range(-0.15, 0.15)
		drops.append({"p": Vector2.ZERO, "v": Vector2.from_angle(ang) * _randf_range(34.0, 52.0), "t": 0.0})
	if Lx.player != null and is_instance_valid(Lx.player) and Lx.player.has_method("spawn_sparks"):
		Lx.player.call("spawn_sparks", pos, Vector2.UP, 2 if fred else 4, PAL["gold"] as Color, 24.0, 60.0, 0.22)
	state = State.RECOVER
	state_timer = maxf(MIN_RECOVER_TIME, DIVE_RECOVER)
	last_recover_duration = state_timer


func _tick_drops(dt: float) -> void:
	for k: int in range(drops.size() - 1, -1, -1):
		var d: Dictionary = drops[k]
		d["t"] = float(d["t"]) + dt
		if float(d["t"]) >= DROP_LIFE:
			drops.remove_at(k)
			continue
		var v: Vector2 = (d["v"] as Vector2) + Vector2(0.0, 240.0 * dt)
		d["v"] = v
		d["p"] = (d["p"] as Vector2) + v * dt


func _step_return(dt: float) -> void:
	var to_h: Vector2 = home - pos
	if to_h.length() <= 3.5:
		pos = home
		state = State.ROUTINE
		lost_t = 0.0
		return
	_turn_toward(to_h.angle(), 5.0, dt)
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
	_emit_sfx("prop_chime")


func take_hit(hit: LxHit) -> int:
	if state == State.DEAD or hit == null:
		return HitResult.GLANCED
	var open: bool = state == State.RECOVER or state == State.STAGGER
	var res: int = super.take_hit(hit)
	if res == HitResult.CHIPPED:
		_emit_sfx("crystal_clank")
		if state == State.ROUTINE or state == State.RETURN:
			_enter_notice()
		if open:
			return HitResult.OPENED
	return res


func _die(hit: Object) -> void:
	_spawn_death_burst()
	super._die(hit)


func _spawn_death_burst() -> void:
	_emit_sfx("crystal_clank")
	LxDamageFx.boss_impact(pos, 0.05, 30.0, 40.0, 40.0, 1.3, 0.22)
	if not LxDeathFx.owns(kind) and Lx.player != null and is_instance_valid(Lx.player) and Lx.player.has_method("spawn_sparks"): # D10: its own death
		for si: int in range(8):
			var sd: Vector2 = Vector2.from_angle(float(si) * (TAU / 8.0) + 0.2)
			var col: Color = (PAL["ice"] if si % 2 == 0 else (PAL["sky"] if si % 4 == 1 else PAL["gold"])) as Color
			Lx.player.call("spawn_sparks", pos, sd, 2, col, 40.0, 96.0, 0.34)


func _body_color() -> Color:
	return PAL["apricot"] as Color


func _visual_offset() -> Vector2:
	if state == State.TELL:
		# Crouch: sinks 2 px as the flames flare.
		var prog: float = 1.0 - clampf(state_timer / maxf(last_tell_duration, 0.05), 0.0, 1.0)
		return Vector2(0.0, roundf(2.0 * prog))
	if state == State.COMMIT:
		# The leap: the sprite rises in an arc, its shadow stays on the floor.
		var u: float = clampf(leap_t / LEAP_TIME, 0.0, 1.0)
		return Vector2(0.0, -roundf(sin(u * PI) * LEAP_HEIGHT))
	if state == State.RECOVER:
		# the crash: it sinks into the landing, then gutters and wobbles back up
		var land: float = maxf(0.0, 1.0 - anim_t / 0.18)
		return Vector2(roundf(sin(anim_t * 7.0) * 1.0), roundf(1.0 + 3.0 * land))
	return Vector2.ZERO


func _draw() -> void:
	look.sync(self, clock.gait(self))
	super._draw()


## Its three flames as drawn this frame: Vector3(x, y, size) from its position (LxChandeletDraw.flame_points).
func flame_points() -> Array[Vector3]:
	return LxChandeletDraw.flame_points(self)


func _draw_extra(_off: Vector2) -> void:
	# The guttering flames are in the sprite now (recover / crash frames); the generic gold mark says it is open.
	if state == State.TELL or state == State.COMMIT:
		_draw_land_mark((land_at - position).round(), aim_locked)
	elif state == State.RECOVER and last_recover_duration - state_timer < LAND_FLASH:
		# D4L: it crashes down (RECOVER starts only there): the ring it hit with flashes and fades where it landed
		LxTellFx.strike_ring(self, Vector2.ZERO, MARK_R, LxTellFx.strike_alpha(self, last_recover_duration, LAND_FLASH))
	for d: Dictionary in drops: # the wax thrown up by the crash
		var dp: Vector2 = (d["p"] as Vector2).round()
		LxTellFx.dot(self, dp, PAL["mauve"] as Color, 1.0)


## The landing's bold zone (D4H, LxTellFx): its fill growing as the tell runs, coral while it follows Wick, cream-edged
## once locked and while it falls.
func _draw_land_mark(at: Vector2, locked: bool) -> void:
	var tell: bool = state == State.TELL
	LxTellFx.zone_ring(self, at, MARK_R, PAL["coral"] as Color, LxTellFx.tell_alpha(self) if tell else 1.0, LxTellFx.tell_prog(self) if tell else 1.0, locked or not tell)
