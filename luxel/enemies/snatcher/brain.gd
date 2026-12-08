class_name LxSnatcherBrain
extends LxEnemyBrain
## Magpie Snatcher brain at full Act I parity.
## Wants the hung lantern, shies from Wick, swallows bolts for 0 damage,
## catches a lantern thrown straight at it, and shares single light claim + attack director.

signal bolt_swallowed(source: LxEnemyBrain, at_pos: Vector2)

enum SubState { PERCH, SHIFT, SHY, TELL, RUN, GRAB, CARRY, BAFFLED, STAGGER }
enum PipBeat { NONE, SWOOP, CARRY, PERCHED, RELEASED }

const WALK_SPEED: float = 44.0
const SHY_R_DEFAULT: float = 50.0
const SHY_SPEED_DEFAULT: float = 128.0
const SIGHT_R: float = 172.0
const TELL_DEFAULT: float = 0.50
const RUN_SPEED_DEFAULT: float = 105.0
const RUN_MAX_TIME: float = 2.4
const GRAB_TIME_DEFAULT: float = 0.72
const GRAB_R: float = 6.5
const CARRY_SPEED_DEFAULT: float = 36.0
const CARRY_AWAY: float = 44.0
const CARRY_MAX_TIME: float = 5.5
const BAFFLED_TIME: float = 1.05
const STAGGER_TIME: float = 0.65
const KNOCK_SPEED: float = 160.0
const AGAIN_CD: float = 1.15
const PERCH_MIN: float = 2.5
const PERCH_MAX: float = 4.2
const MOVE_MAX: float = 4.0
const GULP_TIME: float = 0.28
const PIP_SWOOP_SPEED: float = 152.0
const PIP_CARRY_SPEED: float = 96.0
const PIP_BAIT_RANGE: float = 108.0
const PIP_BAIT_HANG: float = 3.0
const PIP_FLEE_R: float = 92.0     # mid-chase: Wick this close and the thief flies on to its next perch
const PIP_ROOST_LEASH: float = 110.0
const PIP_HANG_Y: float = 8.0 # D7 ONBOARD3: Pip hangs clear under the thief's body (was 5: it merged into the bird at 1x)

var sub_state: int = SubState.PERCH
var perches: Array[Vector2] = []
var perch_i: int = 0
var goal: Vector2 = Vector2.ZERO
var run_from: Vector2 = Vector2.ZERO
var run_to: Vector2 = Vector2.ZERO
var carrying_lantern: bool = false
var gulp_t: float = 0.0
var gulp_count: int = 0
var pip_beat: PipBeat = PipBeat.NONE
var pip_route: Array[PackedVector2Array] = [] # flight legs; leg i ends on perch i, the last perch is the roost
var pip_leg: int = 0
var pip_hold: Dictionary = {} # leg -> enemy id: it keeps that perch while the guard lives (LxPipDemo, the bench frog)
var _pip_wp: int = 0
var _pip_grab_at: Vector2 = Vector2.ZERO
var _mo_prev: Vector2 = Vector2.ZERO # motion pass (LxSnatcherDraw.motion)
var _mo_hop: float = 0.0
var _mo_off: Vector2 = Vector2.ZERO
var _mo_seed: float = 0.0

var shy_r: float = SHY_R_DEFAULT
var shy_speed: float = SHY_SPEED_DEFAULT
var run_speed: float = RUN_SPEED_DEFAULT
var grab_time: float = GRAB_TIME_DEFAULT
var carry_speed: float = CARRY_SPEED_DEFAULT


func _init() -> void:
	kind = "snatcher"
	max_hp = 1.25
	hp = 1.25
	body_radius = 3.5
	routine_speed = WALK_SPEED
	leash_radius = 160.0
	notice_radius = SIGHT_R
	tell_time = TELL_DEFAULT
	recover_time = GRAB_TIME_DEFAULT
	shard_drop = 2


func setup(spec: Dictionary, p_director: LxAttackDirector = null, p_world: Node = null) -> void:
	super.setup(spec, p_director, p_world)
	_mo_seed = float(absi(hash(enemy_id)) % 300) / 100.0 # its perch hops fall out of step with other birds' (no RNG draw)
	shy_r = float(spec.get("shy_r", SHY_R_DEFAULT))
	shy_speed = float(spec.get("shy_speed", SHY_SPEED_DEFAULT))
	run_speed = float(spec.get("run_speed", RUN_SPEED_DEFAULT))
	grab_time = maxf(MIN_RECOVER_TIME, float(spec.get("grab_time", GRAB_TIME_DEFAULT)))
	carry_speed = minf(routine_speed, float(spec.get("carry_speed", CARRY_SPEED_DEFAULT)))

	perches.clear()
	var raw_p: Variant = spec.get("perches", [])
	if raw_p is Array:
		for pt_v: Variant in (raw_p as Array):
			if pt_v is Vector2 or (pt_v is Array and (pt_v as Array).size() >= 2):
				perches.append(_clamp_point(_to_vec2(pt_v, home)))
	if perches.is_empty():
		var r_p: float = minf(68.0, leash_radius * 0.65)
		perches.append(_clamp_point(home + Vector2(-r_p, -r_p * 0.45)))
		perches.append(_clamp_point(home + Vector2(r_p, -r_p * 0.45)))
		perches.append(_clamp_point(home + Vector2(0.0, r_p * 0.55)))

	perch_i = 0
	pos = perches[0]
	goal = pos
	sub_state = SubState.PERCH
	state = State.ROUTINE
	state_timer = _randf_range(PERCH_MIN, PERCH_MAX)
	carrying_lantern = false
	gulp_t = 0.0
	gulp_count = 0
	var to_h: Vector2 = home - pos
	facing = to_h.angle() if to_h.length() > 0.01 else PI
	_clamp_to_leash()

	if Lx.events != null:
		if not Lx.events.lantern_recalled.is_connected(_on_lantern_recalled):
			Lx.events.lantern_recalled.connect(_on_lantern_recalled)
		if not Lx.events.lantern_caught.is_connected(_on_lantern_recalled):
			Lx.events.lantern_caught.connect(_on_lantern_recalled)


func is_flying() -> bool:
	return true


func wants_token() -> bool:
	return false


## The Light Thief (LxPipDemo) is spawned by the demo mission. All map-authored birds keep PipBeat.NONE.
## SWOOP to Pip, then fly each leg of `route` (scripted flight, no collision); mid-chase it waits on a perch until
## Wick comes near and flies on; only on the last perch (its roost, perches[0]) does a bait make it let Pip go.
func start_pip_rescue(swoop_from: Vector2, grab_at: Vector2, resume_at_perch: bool,
		route: Array[PackedVector2Array] = [], leg: int = 0) -> void:
	_pip_grab_at = grab_at
	pip_route = route.duplicate()
	if pip_route.is_empty():
		pip_route.append(PackedVector2Array([perches[0]]))
	pip_leg = clampi(leg, 0, pip_route.size() - 1)
	_pip_wp = 0
	leash_radius = 4000.0 # the chase crosses the island; the roost restores the leash
	pip_beat = PipBeat.PERCHED if resume_at_perch else PipBeat.SWOOP
	pos = pip_perch() if resume_at_perch else swoop_from
	if resume_at_perch and pip_roosting(): _settle_roost()
	global_position = pos.round()
	if not resume_at_perch: _emit_sfx("snatcher_dive")


func is_pip_rescue() -> bool: return pip_beat != PipBeat.NONE
func pip_perch() -> Vector2: return pip_route[pip_leg][pip_route[pip_leg].size() - 1]
## On its roost with Pip (a bait can work now), or Pip already let go.
func pip_roosting() -> bool: return pip_beat == PipBeat.RELEASED or (pip_beat == PipBeat.PERCHED and pip_leg >= pip_route.size() - 1)
func _settle_roost() -> void: home = perches[0]; leash_radius = PIP_ROOST_LEASH


func pip_talon_pos() -> Vector2:
	return pos + _visual_offset() + Vector2(roundf(cos(facing) * 2.0), PIP_HANG_Y)


func catch_lantern() -> bool:
	if is_pip_rescue() or state == State.DEAD or state == State.STAGGER or carrying_lantern:
		return false
	if director != null and not director.claim_light(self):
		return false
	_take_lantern()
	return true


func try_catch_lantern(lantern_obj: Object = null) -> bool:
	if is_pip_rescue() or state == State.DEAD or state == State.STAGGER or carrying_lantern:
		return false
	if director != null and not director.claim_light(self):
		return false
	carrying_lantern = true
	_release_token()
	goal = _nearest_perch(CARRY_AWAY)
	sub_state = SubState.CARRY
	state = State.RETURN
	state_timer = CARRY_MAX_TIME
	if lantern_obj != null and is_instance_valid(lantern_obj) and lantern_obj.has_method("on_grabbed"):
		lantern_obj.call("on_grabbed", self)
	elif Lx.events != null:
		Lx.events.lantern_stolen.emit(self, pos)
	_emit_sfx("snatcher_grab")
	return true


func take_hit(hit: LxHit) -> int:
	if state == State.DEAD or hit == null:
		return HitResult.GLANCED
	var h: Dictionary = _read_hit(hit)
	var src: String = str(h["source"])
	var dmg: float = float(h["damage"])
	var orig: Vector2 = h["origin"] as Vector2

	# Swallows bolts for 0 damage with flash & cue
	if src == "bolt" or src == "prism_bolt":
		gulp_t = GULP_TIME
		gulp_count += 1
		flash_t = 0.08
		bolt_swallowed.emit(self, pos)
		_emit_sfx("snatcher_gulp")
		_emit_enemy_hit(hit, HitResult.BLOCKED)
		return HitResult.BLOCKED

	# Even a throw aimed straight at the plaza bird lands as bait. Pip must be clear before a hit can hurt it.
	if is_pip_rescue() and (pip_beat != PipBeat.RELEASED or src == "throw"):
		_emit_enemy_hit(hit, HitResult.GLANCED)
		return HitResult.GLANCED

	# Caught if lantern thrown straight at it
	if src == "throw":
		if catch_lantern():
			_emit_enemy_hit(hit, HitResult.BLOCKED)
			return HitResult.BLOCKED

	if state == State.STAGGER:
		_emit_enemy_hit(hit, HitResult.GLANCED)
		return HitResult.GLANCED

	var is_opening: bool = sub_state == SubState.GRAB or sub_state == SubState.CARRY \
			or sub_state == SubState.BAFFLED or sub_state == SubState.STAGGER
	var rel: Vector2 = orig - pos
	hp -= dmg
	flash_t = 0.15
	if rel.length() > 0.01:
		knock = -rel.normalized() * KNOCK_SPEED

	_drop_carried_lantern()
	_release_all_claims()

	if hp <= 0.001:
		opened_kill = is_opening
		_die(hit)
		return HitResult.KILLED

	sub_state = SubState.STAGGER
	state = State.STAGGER
	state_timer = STAGGER_TIME
	_emit_enemy_hit(hit, HitResult.OPENED)
	return HitResult.OPENED


func _step_brain(dt: float) -> void:
	gulp_t = maxf(0.0, gulp_t - dt)
	if pip_beat in [PipBeat.SWOOP, PipBeat.CARRY, PipBeat.PERCHED]:
		_step_pip_rescue(dt)
		return
	match sub_state:
		SubState.PERCH:
			state = State.ROUTINE
			state_timer -= dt
			if _try_spot_lantern() or _try_shy():
				return
			if state_timer <= 0.0 and perches.size() > 1:
				perch_i = (perch_i + 1) % perches.size()
				_go_to(perches[perch_i], SubState.SHIFT, State.ROUTINE)
		SubState.SHIFT, SubState.SHY:
			if _try_spot_lantern() or (sub_state == SubState.SHIFT and _try_shy()):
				return
			var wick_p: Vector2 = _get_wick_pos()
			if sub_state == SubState.SHY and _has_player() and pos.distance_to(wick_p) < shy_r * 0.6 \
					and Geometry2D.get_closest_point_to_segment(wick_p, pos, goal).distance_to(wick_p) < 20.0:
				goal = _far_perch()
				perch_i = maxi(0, perches.find(goal))
			state_timer -= dt
			var spd: float = WALK_SPEED if sub_state == SubState.SHIFT else _safe_shy_speed(goal)
			if _walk_to(goal, spd, dt) or state_timer <= 0.0:
				if pos.distance_to(goal) <= 2.5:
					pos = goal
				sub_state = SubState.PERCH
				state = State.ROUTINE
				state_timer = _randf_range(PERCH_MIN, PERCH_MAX)
				_try_shy()
		SubState.TELL:
			state = State.TELL
			var lan_p: Vector2 = _get_lantern_pos()
			var to_l: Vector2 = lan_p - pos
			if to_l.length() > 0.01:
				facing = to_l.angle()
			state_timer -= dt
			if not _is_lantern_hung() or LxBeacon.cradle_holds(lan_p):
				_enter_baffled()
			elif state_timer <= 0.0:
				sub_state = SubState.RUN
				state = State.COMMIT
				state_timer = RUN_MAX_TIME
				run_from = pos
				run_to = _clamp_point(lan_p)
				_emit_sfx("snatcher_dive")
		SubState.RUN:
			state = State.COMMIT
			state_timer -= dt
			var arrived: bool = _walk_to(run_to, run_speed, dt)
			var lan_p: Vector2 = _get_lantern_pos()
			if _is_lantern_hung() and pos.distance_to(lan_p) <= GRAB_R:
				sub_state = SubState.GRAB
				state = State.RECOVER
				state_timer = maxf(MIN_RECOVER_TIME, grab_time)
				last_recover_duration = state_timer
			elif arrived or state_timer <= 0.0:
				_enter_baffled()
		SubState.GRAB:
			state = State.RECOVER
			state_timer -= dt
			var lan_p: Vector2 = _get_lantern_pos()
			if not _is_lantern_hung() or pos.distance_to(lan_p) > GRAB_R + 2.5 or LxBeacon.cradle_holds(lan_p):
				_enter_baffled()
			elif pip_beat == PipBeat.RELEASED:
				_hold_bait() # D4I 5.3: the Light Thief clutches the bait at its nest until Wick zips in (never steals it)
			elif state_timer <= 0.0:
				_take_lantern()
		SubState.CARRY:
			state = State.RETURN
			state_timer -= dt
			var ls: int = _get_lantern_state()
			if not carrying_lantern or (ls != 4 and ls != 2 and ls != 0):
				carrying_lantern = false
				_enter_baffled()
			elif _walk_to(goal, carry_speed, dt) or state_timer <= 0.0:
				if pos.distance_to(goal) <= 2.5:
					pos = goal
				carrying_lantern = false
				_release_all_claims()
				var lan_c: LxLantern = _carried_wick_lantern()
				if lan_c != null:
					lan_c.on_perched_loss()
				elif Lx.events != null:
					Lx.events.lantern_perched_loss.emit(pos)
				_emit_sfx("snatcher_perch_loss")
				sub_state = SubState.PERCH
				state = State.ROUTINE
				state_timer = _randf_range(PERCH_MIN, PERCH_MAX)
				cooldown = AGAIN_CD * 2.0
		SubState.BAFFLED:
			state = State.RECOVER
			state_timer -= dt
			if state_timer <= 0.0:
				_release_all_claims()
				_go_to(_nearest_perch(0.0), SubState.SHIFT, State.ROUTINE)
				_try_shy()
		SubState.STAGGER:
			state = State.STAGGER
			state_timer -= dt
			if state_timer <= 0.0:
				cooldown = AGAIN_CD
				_go_to(_far_perch(), SubState.SHY, State.POSITION)


func _step_pip_rescue(dt: float) -> void:
	match pip_beat:
		PipBeat.SWOOP:
			if _fly_to(_pip_grab_at, PIP_SWOOP_SPEED, dt):
				pip_beat = PipBeat.CARRY
				_pip_wp = 0
				_emit_sfx("snatcher_grab")
		PipBeat.CARRY:
			var leg_pts: PackedVector2Array = pip_route[pip_leg]
			if _fly_to(leg_pts[_pip_wp], PIP_CARRY_SPEED, dt):
				if _pip_wp < leg_pts.size() - 1: _pip_wp += 1
				else:
					pip_beat = PipBeat.PERCHED
					if pip_roosting(): _settle_roost()
		PipBeat.PERCHED:
			if pip_leg < pip_route.size() - 1:
				if _has_player() and pos.distance_to(_get_wick_pos()) <= PIP_FLEE_R and not _pip_guarded():
					pip_leg += 1; _pip_wp = 0; pip_beat = PipBeat.CARRY
					_emit_sfx("snatcher_dive")
				return
			var bait: LxLantern = _wick_lantern()
			if bait != null and bait.is_hanging() and pos.distance_to(bait.pos) <= PIP_BAIT_RANGE \
					and (director == null or director.light_claimer == null or director.light_claimer == self):
				pip_beat = PipBeat.RELEASED
				# Let the first bait stay lit while the plaza Warden finishes using the shared attack token.
				bait.hang_timer = maxf(bait.hang_timer, PIP_BAIT_HANG)
				bait.hang_max = maxf(bait.hang_max, bait.hang_timer)
				_try_spot_lantern()


func _pip_guarded() -> bool:
	var gid: String = str(pip_hold.get(pip_leg, ""))
	return not gid.is_empty() and world_ctx != null and world_ctx.has_method("get_enemies") \
			and (world_ctx.call("get_enemies") as Array).any(func(e: Variant) -> bool: return e is LxEnemyBrain and (e as LxEnemyBrain).enemy_id == gid and (e as LxEnemyBrain).is_alive())


func _try_spot_lantern() -> bool:
	if cooldown > 0.0 or not _is_lantern_hung() or not _is_on_screen() or LxBeacon.cradle_holds(_get_lantern_pos()): # D11: a beacon's cradle shelters it
		return false
	var lan_p: Vector2 = _get_lantern_pos()
	if pos.distance_to(lan_p) > notice_radius or lan_p.distance_to(home) > leash_radius:
		return false
	if director != null:
		var free: bool = is_pip_rescue() # the Light Thief answers its bait whatever else attacks (an owl's dive held the token and wasted the throw)
		if not free and not director.can_claim_token(self):
			return false
		if not director.claim_light(self):
			return false
		if not free and not director.claim_token(self):
			director.release_light(self)
			return false
	sub_state = SubState.TELL
	state = State.TELL
	is_counter_attack = false
	last_tell_duration = tell_time if is_pip_rescue() else _scaled_tell(tell_time, false, 1.0)
	state_timer = last_tell_duration
	_emit_attack_started()
	_emit_sfx("snatcher_tell")
	return true


func _try_shy() -> bool:
	if not _has_player():
		return false
	if pos.distance_to(_get_wick_pos()) >= shy_r:
		return false
	_go_to(_far_perch(), SubState.SHY, State.POSITION)
	_emit_sfx("snatcher_shy")
	return true


## D4I LEGIBLE 5.3, the bug the blind player hit: after letting Pip go for the bait, the Light Thief used to finish
## its grab like any snatcher (2.2 s), carry the lantern off and cost Wick a heart (perched loss); the lantern snapped
## back, Pip was left free beside him, the thief was alive again (bolts swallowed) and the thank-you never came. Now it
## clutches the light at its nest and keeps it lit there, an opening, until Wick zips (or dashes) in, or recalls it
## (baffled, as before). Only the Light Thief after the release (PipBeat.RELEASED); every other bird is unchanged.
func _hold_bait() -> void:
	state_timer = maxf(state_timer, MIN_RECOVER_TIME)
	last_recover_duration = state_timer
	var lan: LxLantern = _wick_lantern()
	if lan != null and lan.is_hanging():
		lan.hang_timer = maxf(lan.hang_timer, 0.5)
		lan.hang_max = maxf(lan.hang_max, lan.hang_timer)


func _take_lantern() -> void:
	carrying_lantern = true
	_release_token() # Free combat token while carrying; light_claimer stays held.
	goal = _nearest_perch(CARRY_AWAY)
	sub_state = SubState.CARRY
	state = State.RETURN
	state_timer = CARRY_MAX_TIME
	var lan: LxLantern = _wick_lantern()
	if lan != null and lan.is_lure_active():
		lan.on_grabbed(self)
	elif Lx.events != null:
		Lx.events.lantern_stolen.emit(self, pos)
	_emit_sfx("snatcher_grab")


func _enter_baffled() -> void:
	_release_all_claims()
	carrying_lantern = false
	sub_state = SubState.BAFFLED
	state = State.RECOVER
	state_timer = maxf(MIN_RECOVER_TIME, BAFFLED_TIME)
	last_recover_duration = state_timer
	cooldown = AGAIN_CD
	_emit_sfx("snatcher_baffled")


func _go_to(dest: Vector2, sub: int, st: int) -> void:
	goal = _clamp_point(dest)
	sub_state = sub
	state = st
	state_timer = MOVE_MAX
	perch_i = maxi(0, perches.find(goal))


func _wick_lantern() -> LxLantern:
	if Lx.player is LxWick and is_instance_valid(Lx.player):
		var lan: LxLantern = (Lx.player as LxWick).lantern
		if lan != null and is_instance_valid(lan):
			return lan
	return null


func _carried_wick_lantern() -> LxLantern:
	var lan: LxLantern = _wick_lantern()
	if lan != null and lan.state == LxLantern.State.CARRIED and lan.carrier == self:
		return lan
	return null


func _drop_carried_lantern() -> void:
	if not carrying_lantern:
		return
	carrying_lantern = false
	var lan_c: LxLantern = _carried_wick_lantern()
	if lan_c != null:
		lan_c.on_dropped(pos)
	elif Lx.events != null:
		Lx.events.lantern_dropped.emit(pos)


func _release_all_claims() -> void:
	_release_token()
	if director != null:
		director.release_light(self)


func _on_lantern_recalled(_at: Vector2) -> void:
	if carrying_lantern:
		carrying_lantern = false
		_enter_baffled()


func _safe_shy_speed(dest: Vector2) -> float:
	if not _has_player():
		return WALK_SPEED
	var to_dest: Vector2 = dest - pos
	var to_wick: Vector2 = _get_wick_pos() - pos
	if to_dest.length() > 0.01 and to_wick.length() > 0.01:
		# Ensure SHY never closes on Wick faster than routine_speed
		if to_dest.normalized().dot(to_wick.normalized()) > 0.05:
			return routine_speed * 0.85
	return shy_speed


func _far_perch() -> Vector2:
	var best: Vector2 = perches[0]
	var best_score: float = -1.0
	var wick_p: Vector2 = _get_wick_pos()
	for p: Vector2 in perches:
		if p.distance_to(pos) <= 4.0:
			continue
		var pass_by: float = Geometry2D.get_closest_point_to_segment(wick_p, pos, p).distance_to(wick_p)
		var score: float = pass_by * 4.0 + p.distance_to(wick_p)
		if score > best_score:
			best_score = score
			best = p
	return best


func _nearest_perch(min_away: float) -> Vector2:
	var best: Vector2 = perches[0]
	var best_d: float = INF
	var far: Vector2 = perches[0]
	var far_d: float = -1.0
	for p: Vector2 in perches:
		var d: float = p.distance_to(pos)
		if d >= min_away and d < best_d:
			best_d = d
			best = p
		if d > far_d:
			far_d = d
			far = p
	return best if best_d < INF else far


## Scripted flight (the Light Thief): straight at the point, over walls and water.
func _fly_to(dest: Vector2, spd: float, dt: float) -> bool:
	if pos.distance_to(dest) > 0.01: facing = (dest - pos).angle()
	pos = pos.move_toward(dest, spd * dt)
	return pos.distance_to(dest) <= 0.5


func _walk_to(dest: Vector2, spd: float, dt: float) -> bool:
	var d: Vector2 = dest - pos
	if d.length() <= 1.5:
		return true
	facing = d.angle()
	_move_step(d.limit_length(spd * dt), true)
	return pos.distance_to(dest) <= 1.5


func _clamp_point(pt: Vector2) -> Vector2:
	var cap: float = maxf(0.0, leash_radius - 1.0)
	if pt.distance_to(home) > cap:
		return home + (pt - home).normalized() * cap
	return pt


func _body_color() -> Color:
	if gulp_t > 0.0:
		return PAL["gold"] as Color
	return PAL["blue"] as Color


func _visual_offset() -> Vector2: return LxSnatcherDraw.flight_offset(self) + _mo_off


func _draw() -> void:
	LxSnatcherDraw.sync_anim(self)
	var m: Array = LxSnatcherDraw.motion(self)
	_mo_off = m[0] as Vector2
	var base_sc: Vector2 = _sprite_scale
	_sprite_scale = base_sc * (m[1] as Vector2)
	super._draw()
	_sprite_scale = base_sc


func _draw_extra(off: Vector2) -> void: LxSnatcherDraw.draw_extra(self, off)
