class_name LxFiredogBrain
extends LxEnemyBrain
## Firedog, the roster's LIGHT foe: a hearth's andiron walked off the firebox (rules, numbers and how rooms place it:
## docs/fullgame/level_qa/room_foes/ROSTER_firedog.md). Hot in warm light (a room's fires and lamps, or Wick's own
## lantern, held or thrown; luxel/enemies/firedog/heat.gd): blows glance (bolts x0.25, kit x0.5, no stagger), fast bounds,
## it keeps to the light. Cold out of it: slow, full damage, it walks to the nearest warm light in its leash (or lies
## down). Its bound (tell 0.42 s, a dotted line to a dashed slam ring, cream for the last 0.08 s, Assist-scaled; a
## 0.24 s leap that leads a walking Wick; a 26 px slam) is dodged with a dash. Landing in the DARK quenches it: steam,
## heat 0 for 2.2 s, 1.6 s wide open, the kit x1.6. The answer is the game's trade: give up your light, dash the bound,
## punish with the kit. Spawn spec: `heat_from` [ids], `lantern_heats` (true), `sleeps_cold` (true).

const COLD_SHEET: String = "res://luxel/art/enemies/firedog_cold.json"
const BAND_NEAR: float = 40.0
const BAND_FAR: float = 76.0
const ATTACK_RANGE: float = 104.0
const TELL_HOT: float = 0.42
const TELL_COLD: float = 0.60
const LOCK_HOT: float = 0.08
const LOCK_COLD: float = 0.18
const LEAP_HOT: float = 0.24
const LEAP_COLD: float = 0.36
const LEAP_HEIGHT: float = 7.0
const LEAP_MAX: float = 112.0
const LEAD_K: float = 0.9
const SLAM_R: float = 26.0
const SLAM_HIT_R: float = 30.0
const CONTACT_R: float = 10.0
const RECOVER_HOT: float = 0.7
const RECOVER_COLD: float = 1.2
const RECOVER_QUENCH: float = 1.6
const QUENCH_HOLD: float = 2.2
const COOLDOWN_HOT: float = 0.25
const COOLDOWN_COLD: float = 1.0
const MULT_HOT_BOLT: float = 0.25
const MULT_HOT_KIT: float = 0.5
const MULT_OPEN_HOT_BOLT: float = 0.35
const MULT_QUENCH_KIT: float = 1.6
const HEAT_UP: float = 1.8
const COOL_DOWN: float = 0.5
const HOT_AT: float = 0.5
const WARM_ENOUGH: float = 0.9
const LIGHT_EVERY: float = 0.1
const SOURCES_EVERY: float = 1.0
const WARM_EVERY: float = 0.3
const NOTICE_TIME: float = 0.25
const WAKE_R: float = 30.0
const WAKE_LIGHT_R: float = 72.0
const CLOSE_FIGHT_R: float = 40.0
const BLOCKED_FRAC: float = 0.35
const PUFF_LIFE: float = 0.6

var heat: float = 1.0
var sleeping: bool = false
var land_at: Vector2 = Vector2.ZERO
var leap_from: Vector2 = Vector2.ZERO
var leap_t: float = 0.0
var leap_time: float = LEAP_HOT
var leap_blocked: bool = false
var aim_locked: bool = false
var hit_done: bool = false
var hot_bound: bool = true
var orbit_sign: float = 1.0
var wander_t: float = 0.0
var wander_dir: Vector2 = Vector2.ZERO
var quenched_t: float = 0.0
var quenches: int = 0            # bounds that came down in the dark (tests read it)
var puffs: Array[Dictionary] = []
var _ra: LxRosterAnim = LxRosterAnim.new()
var heat_src: LxFiredogHeat = null
var lantern_heats: bool = true
var sleeps_cold: bool = true
var _srcs_t: float = 0.0
var _lit_cache: bool = true
var _lit_t: float = 0.0
var _warm_target: Vector2 = Vector2.INF
var _warm_t: float = 0.0
var _angle_spot: Vector2 = Vector2.INF
var _angle_t: float = 0.0
var _wick_prev: Vector2 = Vector2.INF
var _wick_vel: Vector2 = Vector2.ZERO
var _hot_sheet: LxSpriteSheet = null
var _cold_sheet: LxSpriteSheet = null
var andiron: LxFiredogAndiron = null   # opt-in furniture disguise (luxel/enemies/firedog/andiron.gd); null = none
var _mo_prev: Vector2 = Vector2.INF     # drawing only (LxFiredogDraw.pick): where it stood at the last draw,
var _still_since: float = 0.0           # since when it has stood still,
var _notice_t0: float = -1.0            # when its NOTICE began


func _init() -> void:
	kind = "firedog"
	island_id = 1
	max_hp = 4.5
	hp = 4.5
	body_radius = 7.0
	routine_speed = 62.0
	leash_radius = 100.0
	notice_radius = 112.0
	tell_time = TELL_HOT
	recover_time = RECOVER_HOT
	give_up_time = 1.6
	shard_drop = 2
	attack_damage = 1.0


func setup(spec: Dictionary, p_director: LxAttackDirector = null, p_world: Node = null) -> void:
	super.setup(spec, p_director, p_world)
	var pr: Dictionary = spec.get("props", {}) as Dictionary if spec.get("props") is Dictionary else {}
	heat_src = LxFiredogHeat.new(self, spec.get("heat_from", pr.get("heat_from", null)))
	lantern_heats = bool(spec.get("lantern_heats", pr.get("lantern_heats", true)))
	heat_src.lantern_heats = lantern_heats
	sleeps_cold = bool(spec.get("sleeps_cold", pr.get("sleeps_cold", true)))
	_hot_sheet = _sprite_sheet
	_cold_sheet = LxSpriteSheet.load_sheet(COLD_SHEET) if FileAccess.file_exists(COLD_SHEET) else null
	land_at = pos
	leap_from = pos
	leap_t = 0.0
	aim_locked = false
	hit_done = false
	quenched_t = 0.0
	quenches = 0
	puffs.clear()
	_srcs_t = 0.0
	_lit_t = 0.0
	_warm_t = 0.0
	_warm_target = Vector2.INF
	_wick_prev = Vector2.INF
	_wick_vel = Vector2.ZERO
	orbit_sign = 1.0 if _randf_range(0.0, 1.0) < 0.5 else -1.0
	wander_t = _randf_range(0.3, 1.0)
	wander_dir = Vector2.ZERO
	heat_src.refresh()
	_lit_cache = lit_at(pos)
	heat = 1.0 if _lit_cache else 0.0
	sleeping = sleeps_cold and not _lit_cache
	_sync_sheet()


## Is this point in warm light? (luxel/enemies/firedog/heat.gd: the rule every firedog shares; rooms choose sources.)
func lit_at(p: Vector2) -> bool:
	return heat_src.lit_at(p)


func is_hot() -> bool:
	return heat >= HOT_AT


func is_quenched() -> bool:
	return quenched_t > 0.0


func _sync_sheet() -> void:
	var want: LxSpriteSheet = _hot_sheet if (is_hot() or _cold_sheet == null) else _cold_sheet
	if want != null:
		_sprite_sheet = want


# --- Brain -----------------------------------------------------------------------------------------------------

func _step_brain(dt: float) -> void:
	_srcs_t -= dt
	if _srcs_t <= 0.0:
		_srcs_t = SOURCES_EVERY
		heat_src.refresh()
	_lit_t -= dt
	if _lit_t <= 0.0:
		_lit_t = LIGHT_EVERY
		_lit_cache = lit_at(pos)
	_track_wick(dt)
	quenched_t = maxf(0.0, quenched_t - dt)
	if state != State.COMMIT and quenched_t <= 0.0:
		heat = clampf(heat + (HEAT_UP if _lit_cache else -COOL_DOWN) * dt, 0.0, 1.0)
	_tick_puffs(dt)
	_sync_sheet()
	match state:
		State.ROUTINE:
			_step_routine(dt)
		State.NOTICE:
			_face_wick(dt, 8.0)
			state_timer -= dt
			if state_timer <= 0.0 and (andiron == null or not andiron.showing()): # a disguised dog acts only once a hound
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
				cooldown = (COOLDOWN_HOT if is_hot() else COOLDOWN_COLD) if state == State.RECOVER else 0.5
				state = State.RETURN if _should_give_up() else State.POSITION
		State.RETURN:
			_step_return(dt)


func _track_wick(dt: float) -> void:
	if not _has_player():
		return
	var wp: Vector2 = _get_wick_pos()
	if _wick_prev.is_finite() and dt > 0.0:
		var v: Vector2 = (wp - _wick_prev) / dt
		_wick_vel = _wick_vel.lerp(v.limit_length(140.0) if v.length() < 400.0 else Vector2.ZERO, 0.35)
	_wick_prev = wp


func _speed() -> float:
	return routine_speed * lerpf(0.5, 1.0, heat)


func _step_routine(dt: float) -> void:
	if sleeping:
		if heat >= HOT_AT:
			_wake()
		elif _has_player():
			var wd: float = _get_wick_pos().distance_to(pos)
			var lamp_near: bool = lantern_heats and _get_lantern_state() == 0 and wd <= WAKE_LIGHT_R and _has_clear_view(pos, _get_wick_pos())
			if wd <= WAKE_R or lamp_near:
				_wake() # Wick, or his light coming close, wakes it (cold: it goes for his light to heat up)
		return
	if sleeps_cold and heat <= 0.0 and not _lit_cache:
		sleeping = true # out of all light: it lies down cold where it stands
		return
	wander_t -= dt
	if wander_t <= 0.0:
		wander_t = _randf_range(0.8, 1.6)
		var off: Vector2 = home - pos
		wander_dir = off.normalized() if off.length() > 14.0 else Vector2.from_angle(_randf_range(-PI, PI)) * 0.4
	if wander_dir.length_squared() > 0.01:
		_move_step(wander_dir * _speed() * 0.4 * dt, false)
		_turn_toward(wander_dir.angle(), 5.0, dt)
	if _has_player():
		var wp: Vector2 = _get_wick_pos()
		if wp.distance_to(pos) <= notice_radius and wp.distance_to(home) <= leash_radius + 24.0 and _has_clear_view(pos, wp):
			_enter_notice()


## The nearest warm spot inside its leash: its post, Wick's lantern (held or out), the room's lights.
func _find_warmth() -> Vector2:
	var cands: Array[Vector2] = [home]
	if lantern_heats and _has_player():
		var st: int = _get_lantern_state()
		var lp: Vector2 = _get_real_wick_pos() if st == 0 else _get_lantern_pos()
		if lp.is_finite():
			cands.append(lp + (pos - lp).limit_length(30.0))
	for pl: Vector4 in heat_src.pools:
		var c: Vector2 = Vector2(pl.x, pl.y)
		cands.append(c + (pos - c).limit_length(pl.z * 0.5))
	for s: Node in heat_src.beam_srcs:
		if is_instance_valid(s) and s.get("fire") is Vector2:
			var f: Vector2 = s.get("fire") as Vector2
			cands.append(f + (pos - f).limit_length(40.0))
	var best: Vector2 = Vector2.INF
	for c2: Vector2 in cands:
		var q: Vector2 = home + (c2 - home).limit_length(maxf(8.0, leash_radius - 8.0))
		if lit_at(q) and (not best.is_finite() or q.distance_to(pos) < best.distance_to(pos)):
			best = q
	return best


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
	var wp: Vector2 = _get_wick_pos()
	var to_w: Vector2 = wp - pos
	var dist: float = to_w.length()
	_warm_t -= dt
	if _warm_t <= 0.0:
		_warm_t = WARM_EVERY
		_warm_target = _find_warmth() if heat < WARM_ENOUGH else Vector2.INF
	var seeking: bool = heat < WARM_ENOUGH and not is_hot() and _warm_target.is_finite() and dist > CLOSE_FIGHT_R
	if seeking:
		# Cold: to the nearest warm light before it fights again (it never fights cold while warmth is in reach).
		var to_h: Vector2 = _warm_target - pos
		if to_h.length() > 3.0 and not _lit_cache:
			_turn_toward(to_h.angle(), 5.0, dt)
			_move_step(to_h.limit_length(_speed() * dt), false)
		else:
			_face_wick(dt, 6.0)
		state = State.POSITION if _can_claim_token() else State.WAIT_TOKEN
		return
	var sees: bool = _has_clear_view(pos, wp)
	_angle_t -= dt
	if sees:
		_angle_spot = Vector2.INF
	elif _angle_t <= 0.0:
		_angle_t = WARM_EVERY
		_angle_spot = _find_angle(wp)
	if not sees and _angle_spot.is_finite() and pos.distance_to(_angle_spot) > 3.0:
		# Wick is out of sight (behind furniture, in a shadow): it prowls the light's edge for an angle on him.
		var to_a: Vector2 = _angle_spot - pos
		_turn_toward(to_a.angle(), 6.0, dt)
		_move_step(to_a.limit_length(_speed() * dt), false)
	elif dist > 0.1:
		var dir: Vector2 = to_w / dist
		_face_wick(dt, 7.0)
		var step: Vector2 = Vector2.ZERO
		if dist > BAND_FAR:
			step = dir * _speed()
		elif dist < BAND_NEAR:
			step = -dir * _speed() * 0.6
		else:
			step = Vector2(-dir.y, dir.x) * orbit_sign * _speed() * 0.45
		var nxt: Vector2 = pos + step * dt
		# Hot, it keeps to the light: it won't walk into a shadow (it bounds in from the light instead).
		if is_hot() and _lit_cache and step.length_squared() > 1.0 and not lit_at(nxt + step.normalized() * 6.0):
			orbit_sign = -orbit_sign
		else:
			var before: Vector2 = pos
			_move_step(step * dt, false)
			if step.length_squared() > 1.0 and before.distance_to(pos) < step.length() * dt * 0.2:
				orbit_sign = -orbit_sign
	var can_tok: bool = _can_claim_token()
	state = State.POSITION if can_tok else State.WAIT_TOKEN
	if can_tok and cooldown <= 0.0 and dist <= ATTACK_RANGE and _is_on_screen() and _has_clear_view(pos, wp) and _claim_token():
		hot_bound = is_hot()
		land_at = wp
		facing = to_w.angle() if dist > 0.1 else facing
		state = State.TELL
		is_counter_attack = false
		aim_locked = false
		last_tell_duration = _scaled_tell(TELL_HOT if hot_bound else TELL_COLD, false, attack_damage)
		state_timer = last_tell_duration
		hit_done = false
		_emit_attack_started()
		_emit_sfx("furnace_draw")


## A spot inside its leash with a clear view of Wick at bounding range, in the light while it is hot (else any).
func _find_angle(wp: Vector2) -> Vector2:
	var best: Vector2 = Vector2.INF
	for ring: float in [BAND_NEAR + 8.0, BAND_FAR - 6.0, ATTACK_RANGE - 12.0]:
		for k: int in range(16):
			var q: Vector2 = wp + Vector2.from_angle(float(k) * TAU / 16.0) * ring
			if q.distance_to(home) > leash_radius - 6.0 or not _has_clear_view(q, wp) or not _has_clear_view(pos, q):
				continue
			if is_hot() and not lit_at(q):
				continue
			if not best.is_finite() or q.distance_to(pos) < best.distance_to(pos):
				best = q
	if not best.is_finite() and is_hot():
		best = home + (wp - home).limit_length(leash_radius - 6.0) # no lit angle: it comes for him anyway, cooling
	return best


func _lead_spot() -> Vector2:
	var lead_t: float = ((LOCK_HOT if hot_bound else LOCK_COLD) * _assist_tell_scale() + (LEAP_HOT if hot_bound else LEAP_COLD)) * LEAD_K
	var p: Vector2 = _get_wick_pos() + _wick_vel * lead_t
	var off: Vector2 = p - pos
	return pos + off.limit_length(LEAP_MAX)


func _step_tell(dt: float) -> void:
	var lock_at: float = (LOCK_HOT if hot_bound else LOCK_COLD) * _assist_tell_scale()
	if not aim_locked and state_timer <= lock_at:
		aim_locked = true
		land_at = _lead_spot()
		_emit_sfx("anvil_clang_skip")
	if not aim_locked and _has_player():
		land_at = _lead_spot()
		var to_w: Vector2 = land_at - pos
		if to_w.length() > 0.1:
			_turn_toward(to_w.angle(), 7.0, dt)
	state_timer -= dt
	if state_timer <= 0.0:
		aim_locked = true
		state = State.COMMIT
		leap_from = pos
		leap_t = 0.0
		leap_time = LEAP_HOT if hot_bound else LEAP_COLD
		leap_blocked = false
		hit_done = false
		_emit_sfx("forge_gust")


func _step_commit(dt: float) -> void:
	leap_t += dt
	var u: float = clampf(leap_t / leap_time, 0.0, 1.0)
	if not leap_blocked:
		var want: Vector2 = leap_from.lerp(land_at, u) - pos
		var before: Vector2 = pos
		_move_step(want, false)
		var wl: float = want.length()
		if wl > 0.5 and before.distance_to(pos) < wl * BLOCKED_FRAC:
			leap_blocked = true
	if not hit_done and u > 0.3 and u < 0.95 and _has_player() and pos.distance_to(_get_wick_pos()) <= CONTACT_R:
		hit_done = true
		_emit_player_hit(_get_wick_pos() - leap_from)
	if u >= 1.0:
		_land()


func _land() -> void:
	if not hit_done and _has_player() and pos.distance_to(_get_wick_pos()) <= SLAM_HIT_R:
		hit_done = true
		_emit_player_hit(_get_wick_pos() - pos)
	_lit_cache = lit_at(pos)
	_lit_t = LIGHT_EVERY
	var dark: bool = not _lit_cache
	var rec: float = RECOVER_HOT if hot_bound else RECOVER_COLD
	if dark:
		heat = 0.0 # it came down in the dark: quenched
		quenched_t = QUENCH_HOLD
		quenches += 1
		rec = RECOVER_QUENCH
		_emit_sfx("snuffer_snuff")
		_spawn_steam(8)
		LxDamageFx.boss_impact(pos, 0.04, 0.0, 0.0, 24.0, 0.9, 0.14)
	else:
		_emit_sfx("anvil_clang_skip")
		if Lx.events != null:
			Lx.events.shake_requested.emit(0.04)
	_sync_sheet()
	state = State.RECOVER
	state_timer = maxf(MIN_RECOVER_TIME, rec)
	last_recover_duration = state_timer


func _step_return(dt: float) -> void:
	var to_h: Vector2 = home - pos
	if to_h.length() <= 3.5:
		pos = home
		state = State.ROUTINE
		lost_t = 0.0
		return
	_turn_toward(to_h.angle(), 5.0, dt)
	_move_step(to_h.limit_length(_speed() * dt), false)
	if _has_player() and not _should_give_up() and _get_wick_pos().distance_to(pos) <= notice_radius * 0.6:
		_enter_notice()


func _face_wick(dt: float, rate: float) -> void:
	var to_w: Vector2 = (_get_wick_pos() - pos) if _has_player() else Vector2.ZERO
	if to_w.length() > 0.1:
		_turn_toward(to_w.angle(), rate, dt)


func _should_give_up() -> bool:
	return not _has_player() or _get_wick_pos().distance_to(home) > leash_radius + 24.0


func _enter_notice() -> void:
	state = State.NOTICE
	state_timer = NOTICE_TIME
	alert_t = 0.6
	lost_t = 0.0
	_emit_sfx("bellows_notice")


func _wake() -> void:
	sleeping = false
	_enter_notice()


## Pip's gold ring: only quenched iron is really open (a hot landing is a trap for bolts).
func pip_open() -> bool:
	return quenched_t > 0.0 and (state == State.RECOVER or state == State.STAGGER)


func is_open() -> bool:
	return state == State.RECOVER or state == State.STAGGER or sleeping


## How much of a blow gets through. Hot iron shrugs most of it off; cold it takes it all; quenched, the kit bites deep.
func damage_mult(heavy: bool) -> float:
	if quenched_t > 0.0:
		return MULT_QUENCH_KIT if heavy else 1.0
	if not is_hot():
		return 1.0
	if is_open():
		return 1.0 if heavy else MULT_OPEN_HOT_BOLT
	return MULT_HOT_KIT if heavy else MULT_HOT_BOLT


func take_hit(hit: LxHit) -> int:
	if state == State.DEAD or hit == null:
		return HitResult.GLANCED
	if andiron != null and andiron.is_furniture() and state == State.ROUTINE:
		_emit_sfx("shield_clang") # standing as the hearth's andiron: a blow from any side rings off furniture
		LxFiredogAndiron.spark(self, hit.dir)
		return HitResult.GLANCED
	var was_open: bool = is_open() or quenched_t > 0.0
	var hot_shrug: bool = is_hot() and not is_open()
	var m: float = damage_mult(hit.is_heavy())
	var base_dmg: float = hit.damage
	var base_stag: bool = hit.stagger
	hit.damage = base_dmg * m
	if hot_shrug or state == State.COMMIT:
		hit.stagger = false # red-hot iron (or iron in the air) doesn't stagger
	var keep_state: int = state
	var keep_timer: float = state_timer
	var res: int = super.take_hit(hit)
	hit.damage = base_dmg
	hit.stagger = base_stag
	if res == HitResult.OPENED and (keep_state == State.RECOVER and keep_timer > 0.45):
		state = State.RECOVER # a stagger never shortens a quench / landing window
		state_timer = keep_timer
	if res == HitResult.CHIPPED or res == HitResult.OPENED:
		_emit_sfx("shield_clang" if hot_shrug else "anvil_clang_skip")
		if sleeping:
			sleeping = false
		if state == State.ROUTINE or state == State.RETURN:
			_enter_notice()
		if hot_shrug:
			clank_t = 0.15
			return HitResult.CHIPPED
		if was_open:
			return HitResult.OPENED
	return res


func _die(hit: Object) -> void:
	_emit_sfx("magma_crack")
	LxDamageFx.boss_impact(pos, 0.05, 30.0, 40.0, 40.0, 1.3, 0.22)
	if Lx.player != null and is_instance_valid(Lx.player) and Lx.player.has_method("spawn_sparks"):
		for si: int in range(8):
			var sd: Vector2 = Vector2.from_angle(float(si) * (TAU / 8.0) + 0.3)
			Lx.player.call("spawn_sparks", pos, sd, 2, (PAL["apricot"] if si % 2 == 0 else PAL["gold"]) as Color, 36.0, 90.0, 0.34)
	super._die(hit)


func _spawn_steam(n: int) -> void:
	for k: int in range(n):
		puffs.append({"p": Vector2(_randf_range(-6.0, 6.0), -6.0), "v": Vector2(_randf_range(-12.0, 12.0), _randf_range(-38.0, -20.0)), "t": 0.0})
	if Lx.player != null and is_instance_valid(Lx.player) and Lx.player.has_method("spawn_sparks"):
		Lx.player.call("spawn_sparks", pos, Vector2.UP, 2 if LxHudFx.flash_reduced() else 5, PAL["ice"] as Color, 20.0, 54.0, 0.3)


func _tick_puffs(dt: float) -> void:
	for k: int in range(puffs.size() - 1, -1, -1):
		var d: Dictionary = puffs[k]
		d["t"] = float(d["t"]) + dt
		if float(d["t"]) >= PUFF_LIFE:
			puffs.remove_at(k)
			continue
		d["p"] = (d["p"] as Vector2) + (d["v"] as Vector2) * dt
	if quenched_t > 0.4 and puffs.size() < 3 and fmod(anim_t, 0.3) < 0.02:
		puffs.append({"p": Vector2(_randf_range(-4.0, 4.0), -8.0), "v": Vector2(_randf_range(-6.0, 6.0), -22.0), "t": 0.0})


# --- Drawing ---------------------------------------------------------------------------------------------------

func _body_color() -> Color:
	return (PAL["wine"] if is_hot() else PAL["night"]) as Color


func _visual_offset() -> Vector2:
	if state == State.TELL:
		var prog: float = 1.0 - clampf(state_timer / maxf(last_tell_duration, 0.05), 0.0, 1.0)
		return Vector2(-roundf(Vector2.from_angle(facing).x * 2.0 * prog), roundf(1.0 * prog))
	if state == State.COMMIT:
		var u: float = clampf(leap_t / maxf(leap_time, 0.05), 0.0, 1.0)
		return Vector2(0.0, -roundf(sin(u * PI) * LEAP_HEIGHT))
	return Vector2.ZERO


## Its sprite: tell and bound play through over their real lengths (LxRosterAnim); asleep it lies down; disguised (the
## kitchen's hearth dog) it stands as an andiron or plays its transform; its tic, notice and quench poses
## (LxFiredogDraw.pick).
func _draw() -> void:
	var pk: Array = LxFiredogDraw.pick(self)
	_ra.begin(self, last_tell_duration if state == State.TELL else leap_time, str(pk[0]), float(pk[1]))
	super._draw()
	_ra.end(self)


func _draw_extra(off: Vector2) -> void:
	LxFiredogDraw.draw_extra(self, off)
