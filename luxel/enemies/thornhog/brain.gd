class_name LxThornhogBrain
extends LxEnemyBrain
## Thornhog, the shared roster's DASH enemy (any outdoor ground on Bell Isle; taught in 1:manor_gardens). A night
## hedgehog of thorns that owns a patch of ground and never leaves it. Roster notes, every spawn prop and how a room
## places and checks it: docs/fullgame/level_qa/room_foes/ROSTER_thornhog.md.
## The loop (2-3 cycles kill it):
## - Notice: Wick inside its ground, within 100 px and in plain view: a "!", then it hops in to 40-72 px.
## - Tell 0.45 s (Assist-scaled): it curls into a ball and bristles while a thin dotted lane runs to where the roll
##   will stop (coral; cream once the aim locks, the last 0.16 s).
## - Commit: a 320 px/s roll, up to 210 px, that leans after Wick (it leads a walking Wick, so stepping aside or
##   backing away along the lane gets him rolled over). Curled, its thorns turn every bolt, throw and early dash.
## - The answer: DASH across the roll at the last moment (started with the ball within 64 px, across the lane; or any
##   dash with the ball within 30 px; or a dash through it). It can't follow a dash: it flips onto its back and
##   slides, wide open 1.0 s (2x damage), with a hit-stop, a counter chime and a squeal the room can hear (`foe_noise`).
## - Awake and not open, its thorns are up: a bolt bites at 0.65x (D4 bolt weight: shooting always wears it down, the
##   flip ends it fast), a lantern blow only scratches (0.25x); curled, or from outside its ground, it glances.
## - A plain miss (lane end): it brakes in a spin and sits up dizzy 0.65 s (1x). Into a wall or hedge: it crashes
##   onto its back 1.0 s (1.5x) with a loud thump (`foe_noise`). After a hit on Wick it bounces off, dizzy 0.6 s.
## - Optional: a room toy that answers `lights_point(p)` (the garden butlers' lamps) freezes it in its routine and
##   dazzles it in a fight (open 1.3 s, 1.5x); it won't curl up while lit.
## Spawn props (all optional): ground [x, y, w, h], roll_max, attack_range, noise (bool), lamp_dazzle (bool).

const NOTICE_TIME: float = 0.28
const NOTICE_R: float = 100.0
const BAND_NEAR: float = 40.0
const BAND_FAR: float = 72.0
const ATTACK_RANGE: float = 100.0
const ROLL_TELL: float = 0.45
const LOCK_LEAD: float = 0.16
const ROLL_SPEED: float = 320.0
const ROLL_MAX: float = 210.0
const ROLL_TURN: float = 3.4
const ROLL_LEAD_MAX: float = 0.35
const ROLL_HIT_R: float = 12.0
const NEAR_MISS_R: float = 30.0
const DODGE_START_R: float = 64.0
const ACROSS_DOT: float = 0.75
const DODGE_LATE: float = 0.12
const BRAKE_TIME: float = 0.3
const DIZZY_TIME: float = 0.65
const BOUNCE_TIME: float = 0.6
const FLIP_TIME: float = 1.0
const FLIP_SLIDE: float = 150.0
const CRASH_TIME: float = 1.0
const DAZZLE_TIME: float = 1.3
const ROLL_COOLDOWN: float = 0.45
const NOISE_CRASH: float = 96.0
const NOISE_FLIP: float = 80.0
const NOISE_DEATH: float = 72.0
const NOISE_SHOW: float = 0.5
const LIGHT_POLL: float = 0.1
const BLOCKED_FRAC: float = 0.4
const MARCH_STEP: float = 4.0
const DEFAULT_GROUND: float = 200.0
const THORN_CHIP: float = 0.25 # a heavy blow (throw, recall, zip) on its thorns only scratches it
const THORN_CHIP_BOLT: float = 0.65 # D4_W1: was 0.25; a bolt bites through and reads as a landed chip (>RESIST_SHARE)

var _ra: LxRosterAnim = LxRosterAnim.new()
var ground: Rect2 = Rect2()
var roll_max: float = ROLL_MAX
var attack_range: float = ATTACK_RANGE
var noise_on: bool = true
var lamp_dazzle: bool = true
var roll_dir: Vector2 = Vector2.RIGHT
var roll_len: float = 0.0
var roll_end: Vector2 = Vector2.ZERO
var rolled: float = 0.0
var aim_locked: bool = false
var braking: bool = false
var passed_wick: bool = false
var flipped: bool = false
var crashed: bool = false
var dazzled: bool = false
var lit: bool = false
var shy_t: float = 0.0
var noise_at: Vector2 = Vector2.ZERO
var noise_r: float = 0.0
var noise_t: float = 0.0
var wander_t: float = 0.0
var wander_dir: Vector2 = Vector2.ZERO
var orbit_sign: float = 1.0
## Counters for checks: rolls started, flips (dodged by a dash), hits landed on Wick, crashes, plain misses.
var stats: Dictionary = {"rolls": 0, "flips": 0, "hits": 0, "crashes": 0, "misses": 0}
var active_attack_id: String = "roll"
var _brake_t: float = 0.0
var _brake_v: float = 0.0
var _after_hit: bool = false
var _dash_seen_t: float = 99.0
var _was_dashing: bool = false
var _dodge_armed: bool = false
var _dodge_from: Vector2 = Vector2.ZERO
var _light_t: float = 0.0
var _march_t: float = 0.0


func _init() -> void:
	kind = "thornhog"
	island_id = 1
	max_hp = 3.5
	hp = 3.5
	body_radius = 7.5
	routine_speed = 58.0
	leash_radius = 150.0
	notice_radius = NOTICE_R
	tell_time = ROLL_TELL
	recover_time = DIZZY_TIME
	give_up_time = 1.2
	shard_drop = 2
	attack_damage = 1.0
	set_meta(&"commit_anims", {"brake": "commit"})


func setup(spec: Dictionary, p_director: LxAttackDirector = null, p_world: Node = null) -> void:
	ground = Rect2()
	var g: Variant = spec.get("ground", null)
	if g is Array and (g as Array).size() >= 4:
		var ga: Array = g as Array
		ground = Rect2(float(ga[0]), float(ga[1]), float(ga[2]), float(ga[3])).abs()
	roll_max = clampf(float(spec.get("roll_max", ROLL_MAX)), 64.0, 320.0)
	attack_range = clampf(float(spec.get("attack_range", ATTACK_RANGE)), 48.0, 160.0)
	noise_on = bool(spec.get("noise", true))
	lamp_dazzle = bool(spec.get("lamp_dazzle", true))
	super.setup(spec, p_director, p_world)
	if not ground.has_area() or not ground.has_point(home):
		var half: float = DEFAULT_GROUND * 0.5
		ground = Rect2(home - Vector2(half, half), Vector2(half, half) * 2.0)
	# The leash reaches every corner of its ground, so the base clamp never fights the patch.
	var far: float = 0.0
	for c: Vector2 in [ground.position, ground.end, Vector2(ground.position.x, ground.end.y), Vector2(ground.end.x, ground.position.y)]:
		far = maxf(far, c.distance_to(home))
	leash_radius = far + 4.0
	roll_dir = Vector2.from_angle(facing); roll_len = 0.0; rolled = 0.0
	aim_locked = false; braking = false; passed_wick = false; flipped = false; crashed = false; dazzled = false
	lit = false; shy_t = 0.0; noise_t = 0.0; _dash_seen_t = 99.0; _dodge_armed = false; _was_dashing = false
	stats = {"rolls": 0, "flips": 0, "hits": 0, "crashes": 0, "misses": 0}
	wander_t = _randf_range(0.5, 1.4)
	wander_dir = Vector2.ZERO
	orbit_sign = 1.0 if _randf_range(0.0, 1.0) < 0.5 else -1.0


func in_ground(p: Vector2, grow: float = 4.0) -> bool:
	return ground.grow(grow).has_point(p)


func is_curled() -> bool:
	return state == State.TELL or state == State.COMMIT


func is_open() -> bool:
	return state == State.RECOVER or state == State.STAGGER


## Pip's gold ring (pip_life.gd): only the real windows, on its back or dazzled.
func pip_open() -> bool:
	return state == State.STAGGER


func _wick() -> LxWick:
	return Lx.player as LxWick if (Lx.player != null and is_instance_valid(Lx.player) and Lx.player is LxWick) else null


func _wick_dashing() -> bool:
	var wk: LxWick = _wick()
	return wk != null and (wk.is_dashing() or (wk.move_dash != null and wk.move_dash.has_iframes()))


func _step_brain(dt: float) -> void:
	noise_t = maxf(0.0, noise_t - dt)
	shy_t = maxf(0.0, shy_t - dt)
	var dashing_now: bool = _wick_dashing()
	_dash_seen_t = 0.0 if dashing_now else _dash_seen_t + dt
	if dashing_now and not _was_dashing and state == State.COMMIT and not braking:
		_arm_dodge()
	_was_dashing = dashing_now
	_light_t -= dt
	if _light_t <= 0.0:
		_light_t = LIGHT_POLL
		lit = lamp_dazzle and _lit_by_lamp()
	if lit and state in [State.NOTICE, State.POSITION, State.WAIT_TOKEN, State.TELL]:
		_dazzle()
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
			if braking:
				_step_brake(dt)
			else:
				_step_roll(dt)
		State.RECOVER, State.STAGGER:
			state_timer -= dt
			if state_timer <= 0.0:
				_release_token()
				cooldown = ROLL_COOLDOWN
				if dazzled:
					shy_t = 1.0
				flipped = false
				crashed = false
				dazzled = false
				state = State.RETURN if _should_give_up() else State.POSITION
		State.RETURN:
			_step_return(dt)
	pos = pos.clamp(ground.position, ground.end)
	position = pos.round()


## Duck-typed: any room toy with a lamp (`lights_point(p)`, e.g. the garden butlers) that lights this spot.
func _lit_by_lamp() -> bool:
	if world_ctx == null or not is_instance_valid(world_ctx) or not world_ctx.has_method("get_interactables"):
		return false
	for it: Variant in world_ctx.call("get_interactables") as Array:
		if it is Node and is_instance_valid(it) and (it as Node).has_method("lights_point"):
			if bool((it as Node).call("lights_point", pos)):
				return true
	return false


func _dazzle() -> void:
	_release_token()
	dazzled = true
	flipped = false
	crashed = false
	braking = false
	state = State.STAGGER
	state_timer = DAZZLE_TIME
	last_recover_duration = DAZZLE_TIME
	alert_t = 0.0
	_emit_sfx("crystal_clank")


func _hop_speed(base: float) -> float:
	return base * (0.3 + 1.1 * absf(sin(anim_t * 8.0)))


func _step_routine(dt: float) -> void:
	if not lit:
		# Snuffles about its patch; in a lamp's light it freezes like a stone.
		wander_t -= dt
		if wander_t <= 0.0:
			wander_t = _randf_range(0.9, 1.8)
			var off: Vector2 = home - pos
			wander_dir = off.normalized() if off.length() > 20.0 else (Vector2.from_angle(_randf_range(-PI, PI)) * 0.5 if _randf_range(0.0, 1.0) < 0.6 else Vector2.ZERO)
		if wander_dir.length_squared() > 0.01:
			_move_step(wander_dir * _hop_speed(routine_speed * 0.3) * dt, false)
			_turn_toward(wander_dir.angle(), 5.0, dt)
	if _sees_wick():
		_enter_notice()


func _sees_wick() -> bool:
	if not _has_player():
		return false
	var wp: Vector2 = _get_wick_pos()
	return in_ground(wp, 8.0) and wp.distance_to(pos) <= notice_radius and _has_clear_view(pos, wp)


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
	if dist > 0.1:
		var dir: Vector2 = to_w / dist
		_face_wick(dt, 7.0)
		var step: Vector2 = Vector2.ZERO
		if shy_t > 0.0 or lit:
			step = (home - pos).limit_length(1.0) * _hop_speed(routine_speed * 0.8)
		elif dist > BAND_FAR:
			step = dir * _hop_speed(routine_speed)
		elif dist < BAND_NEAR:
			step = -dir * _hop_speed(routine_speed * 0.6)
		else:
			step = Vector2(-dir.y, dir.x) * orbit_sign * _hop_speed(routine_speed * 0.45)
		var before: Vector2 = pos
		_move_step(step * dt, false)
		if not in_ground(pos, 0.0):
			pos = before
			orbit_sign = -orbit_sign
		elif step.length_squared() > 1.0 and before.distance_to(pos) < step.length() * dt * 0.2:
			orbit_sign = -orbit_sign
	var can_tok: bool = _can_claim_token()
	state = State.POSITION if can_tok else State.WAIT_TOKEN
	if can_tok and cooldown <= 0.0 and shy_t <= 0.0 and not lit and dist <= attack_range and in_ground(wp, 8.0) \
			and _is_on_screen() and _has_clear_view(pos, wp) and _claim_token():
		roll_dir = to_w / dist if dist > 0.1 else Vector2.from_angle(facing)
		facing = roll_dir.angle()
		state = State.TELL
		is_counter_attack = false
		aim_locked = false
		last_tell_duration = _scaled_tell(ROLL_TELL, false, attack_damage)
		state_timer = last_tell_duration
		_march_lane()
		_emit_attack_started()
		_emit_sfx("thorn_burst")


func _blocked_at(p: Vector2) -> bool:
	for ctx: Node in [world_ctx, Lx.world]:
		if ctx != null and is_instance_valid(ctx) and ctx.has_method("is_lethal_void_at"):
			return bool(ctx.call("is_lethal_void_at", p))
	return false


## Where a straight roll down roll_dir stops: a wall, water or a drop (a crash), or the edge of its ground (brakes).
func _march_lane() -> void:
	var p: Vector2 = pos
	var d: float = 0.0
	while d < roll_max:
		var want: Vector2 = p + roll_dir * MARCH_STEP
		if not in_ground(want, 0.0) or _blocked_at(want):
			break
		var got: Vector2 = _collide_move(p, want, false)
		if got.distance_to(p) < MARCH_STEP * BLOCKED_FRAC:
			break
		d += got.distance_to(p)
		p = got
	roll_len = d
	roll_end = p


func _step_tell(dt: float) -> void:
	if not aim_locked and state_timer <= LOCK_LEAD * _assist_tell_scale():
		aim_locked = true
	if not aim_locked and _has_player():
		var to_w: Vector2 = _get_wick_pos() - pos
		if to_w.length() > 0.1:
			_turn_toward(to_w.angle(), 6.0, dt)
			roll_dir = Vector2.from_angle(facing)
		_march_t -= dt
		if _march_t <= 0.0:
			_march_t = 0.05
			_march_lane()
	state_timer -= dt
	if state_timer <= 0.0:
		aim_locked = true
		_march_lane()
		state = State.COMMIT
		active_attack_id = "roll"
		rolled = 0.0
		braking = false
		passed_wick = false
		_after_hit = false
		_dodge_armed = false
		stats["rolls"] = int(stats["rolls"]) + 1
		_emit_sfx("dash_whoosh")


func _step_roll(dt: float) -> void:
	var has_w: bool = _has_player()
	var wp: Vector2 = _get_wick_pos() if has_w else pos
	var dashing: bool = _wick_dashing()
	var to_w: Vector2 = wp - pos
	if has_w and not passed_wick and to_w.dot(roll_dir) < -4.0 and rolled > 6.0:
		passed_wick = true
	# It leans after a walking Wick (aiming where he will be), but a dash is too quick for it.
	if has_w and not passed_wick and not dashing and _dash_seen_t > DODGE_LATE:
		var lead: Vector2 = Vector2.ZERO
		var wk: LxWick = _wick()
		if wk != null:
			lead = wk.velocity * clampf(to_w.length() / ROLL_SPEED, 0.0, ROLL_LEAD_MAX)
		var aim: Vector2 = wp + lead - pos
		if aim.length() > 2.0:
			var diff: float = angle_difference(roll_dir.angle(), aim.angle())
			roll_dir = Vector2.from_angle(roll_dir.angle() + clampf(diff, -ROLL_TURN * dt, ROLL_TURN * dt))
	facing = roll_dir.angle()
	if _dodge_armed and (pos - _dodge_from).dot(roll_dir) >= -2.0:
		_flip()
		return
	var want: float = ROLL_SPEED * dt
	var next: Vector2 = pos + roll_dir * want
	if _dodge_armed and (rolled >= roll_max or not in_ground(next, 0.0) or _blocked_at(next)):
		_flip()
		return
	if rolled >= roll_max or not in_ground(next, 0.0) or _blocked_at(next):
		_start_brake(false)
		return
	var before: Vector2 = pos
	_move_step(roll_dir * want, false)
	var moved: float = before.distance_to(pos)
	rolled += moved
	# Contact and near misses, checked along the whole step so a fast roll can't skip past Wick.
	if has_w and not passed_wick:
		var d: float = Geometry2D.get_closest_point_to_segment(wp, before, pos).distance_to(wp)
		var dodge: bool = _dash_seen_t <= DODGE_LATE
		if d <= ROLL_HIT_R:
			if dashing:
				_emit_player_hit(roll_dir)  # inside the dash's i-frames: Wick's own perfect dodge
			if dodge:
				_flip()
				return
			stats["hits"] = int(stats["hits"]) + 1
			_emit_player_hit(roll_dir)
			knock = -roll_dir * 90.0
			_start_brake(true)
			return
		if dodge and d <= NEAR_MISS_R:
			_flip()
			return
	if moved < want * BLOCKED_FRAC:
		if _dodge_armed:
			_flip()
		else:
			_crash()


## Wick started a dash during the roll: if the ball was close and the dash goes across its lane (not back along it),
## the ball flips as it passes where he stood.
func _arm_dodge() -> void:
	var wk: LxWick = _wick()
	if wk == null or wk.move_dash == null or passed_wick:
		return
	var wp: Vector2 = wk.global_position
	var to_w: Vector2 = wp - pos
	if to_w.length() > DODGE_START_R or to_w.dot(roll_dir) <= 0.0:
		return
	if absf(wk.move_dash.dash_dir.normalized().dot(roll_dir)) > ACROSS_DOT:
		return
	_dodge_armed = true
	_dodge_from = wp


func _start_brake(after_hit: bool) -> void:
	braking = true
	active_attack_id = "brake"
	_after_hit = after_hit
	_brake_t = BRAKE_TIME
	_brake_v = 40.0 if after_hit else ROLL_SPEED * 0.6
	if not after_hit:
		stats["misses"] = int(stats["misses"]) + 1
	_emit_sfx("footstep_grass")


## A plain miss (or a bounce off Wick): it skids and spins, still a ball, then sits up dizzy.
func _step_brake(dt: float) -> void:
	_brake_t -= dt
	_brake_v = move_toward(_brake_v, 0.0, (ROLL_SPEED * 0.6 / BRAKE_TIME) * dt)
	facing = wrapf(facing + 18.0 * dt, -PI, PI)
	var next: Vector2 = pos + roll_dir * _brake_v * dt
	if _brake_v > 1.0 and in_ground(next, 0.0) and not _blocked_at(next):
		_move_step(roll_dir * _brake_v * dt, false)
	if _brake_t <= 0.0:
		braking = false
		facing = roll_dir.angle()
		state = State.RECOVER
		state_timer = BOUNCE_TIME if _after_hit else DIZZY_TIME
		last_recover_duration = state_timer


## The dash beat it: it flips onto its back and slides, open.
func _flip() -> void:
	braking = false
	_dodge_armed = false
	flipped = true
	crashed = false
	dazzled = false
	stats["flips"] = int(stats["flips"]) + 1
	state = State.STAGGER
	state_timer = FLIP_TIME * _assist_tell_scale()
	last_recover_duration = state_timer
	knock = roll_dir * FLIP_SLIDE
	flash_t = 0.15
	_emit_sfx("perfect_counter")
	if Lx.events != null:
		Lx.events.hitstop_requested.emit(0.05 if LxHudFx.flash_reduced() else 0.07)
	var wk: LxWick = _wick()
	if wk != null:
		var n: int = 3 if LxHudFx.flash_reduced() else 6
		for si: int in range(n):
			var sd: Vector2 = Vector2.from_angle(float(si) * TAU / float(n) + 0.4)
			wk.spawn_sparks(pos + Vector2(0.0, -6.0), sd, 1, (PAL["gold"] if si % 2 == 0 else PAL["cream"]) as Color, 30.0, 80.0, 0.25)
	_make_noise(NOISE_FLIP)


func _crash() -> void:
	braking = false
	crashed = true
	flipped = false
	dazzled = false
	stats["crashes"] = int(stats["crashes"]) + 1
	state = State.STAGGER
	state_timer = CRASH_TIME
	last_recover_duration = CRASH_TIME
	_emit_sfx("heavy_hit")
	_make_noise(NOISE_CRASH)
	if Lx.events != null:
		Lx.events.shake_requested.emit(0.03 if LxHudFx.flash_reduced() else 0.06)


## A thump the room can hear: the room event `foe_noise` (the gardens' staff come to look). Off with `noise: false`.
func _make_noise(r: float) -> void:
	noise_at = pos
	noise_r = r
	noise_t = NOISE_SHOW
	if noise_on and world_ctx != null and is_instance_valid(world_ctx) and world_ctx.has_method("notify"):
		world_ctx.call("notify", "foe_noise", {"pos": pos, "r": r, "id": enemy_id, "kind": kind})


func _step_return(dt: float) -> void:
	var to_h: Vector2 = home - pos
	if to_h.length() <= 3.5:
		pos = home
		state = State.ROUTINE
		lost_t = 0.0
		return
	_turn_toward(to_h.angle(), 5.0, dt)
	_move_step(to_h.limit_length(routine_speed * dt), false)
	if _sees_wick() and _get_wick_pos().distance_to(pos) <= notice_radius * 0.7:
		_enter_notice()


func _face_wick(dt: float, rate: float) -> void:
	if not _has_player():
		return
	var to_w: Vector2 = _get_wick_pos() - pos
	if to_w.length() > 0.1:
		_turn_toward(to_w.angle(), rate, dt)


func _should_give_up() -> bool:
	return not _has_player() or not in_ground(_get_wick_pos(), 16.0)


func _enter_notice() -> void:
	state = State.NOTICE
	state_timer = NOTICE_TIME
	alert_t = 0.6
	lost_t = 0.0
	_emit_sfx("footstep_grass")


func take_hit(hit: LxHit) -> int:
	if state == State.DEAD or hit == null:
		return HitResult.GLANCED
	var h: Dictionary = _read_hit(hit)
	var src: String = str(h["source"])
	var dmg: float = float(h["damage"])
	var heavy: bool = bool(h["stagger"]) or src in [LxHit.SOURCE_THROW, LxHit.SOURCE_RECALL, LxHit.SOURCE_ZIP]
	if state == State.COMMIT and not braking and src == LxHit.SOURCE_DASH:
		# A dash straight through the rolling ball is the answer too: flipped, and the dash bites.
		_flip()
		dmg *= 0.5
	elif is_curled() or (not is_open() and state != State.ROUTINE and _should_give_up()):
		# Thorns turn everything while it is a ball (an early dash bounces off), and shots from outside its ground.
		clank_t = 0.12
		_emit_sfx("shield_clang")
		_emit_enemy_hit(hit, HitResult.GLANCED)
		return HitResult.GLANCED
	var open: bool = is_open() and not (state == State.RECOVER and _after_hit)  # bouncing off Wick it keeps its thorns up
	if open:
		dmg *= 2.0 if flipped else (1.5 if (crashed or dazzled) else 1.0)
	elif state != State.ROUTINE:
		dmg *= THORN_CHIP if heavy else THORN_CHIP_BOLT  # thorns up: a bolt still bites, a lantern blow only scratches
	hp -= dmg
	flash_t = 0.15 if open else 0.08
	var rel: Vector2 = (h["origin"] as Vector2) - pos
	if rel.length() > 0.01 and not open:
		knock = -rel.normalized() * (70.0 if heavy else 20.0)
	if hp <= 0.001:
		opened_kill = open
		_make_noise(NOISE_DEATH)
		LxThornhogDraw.death_burst(self)
		_die(hit)
		return HitResult.KILLED
	if heavy and open:
		state_timer = maxf(state_timer, 0.6)
	if state == State.ROUTINE or state == State.RETURN:
		_enter_notice()
	_emit_sfx("bolt_chip")
	_emit_enemy_hit(hit, HitResult.OPENED if open else HitResult.CHIPPED)
	return HitResult.OPENED if open else HitResult.CHIPPED


func _body_color() -> Color: return PAL["night"] as Color
func _visual_offset() -> Vector2: return LxThornhogDraw.visual_offset(self)
func _draw_extra(off: Vector2) -> void: LxThornhogDraw.draw_extra(self, off)


## Its sprite: the curl plays through the tell, the ball spins the whole roll (LxRosterAnim); standing it sniffs and
## rattles (idle), in a lamp's light it holds stock-still; the Pincushion's own poses via LxThornhogDraw.pick_view.
func _draw() -> void:
	LxThornhogDraw.pick_view(self)
	_ra.begin(self, last_tell_duration, "idle" if state == State.ROUTINE and (lit or wander_dir.length_squared() <= 0.01) else "", 0.0 if lit else -1.0, true)
	super._draw()
	_ra.end(self)
