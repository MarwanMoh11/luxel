class_name LxLecternEagleBrain
extends LxEnemyBrain
## Roster kind `lectern_eagle` (the LANTERN-THROW foe; notes docs/fullgame/level_qa/room_foes/ROSTER_lectern_eagle.md).
## A library's brass eagle lectern come alive. It sees only light: Wick while the lantern is in his hand, the
## lantern itself once it is thrown (flying or hanging). Wick in the dark is nothing to it. Walls and solid
## furniture block its sight (the region's clear_view).
## FACING THE LIGHT it is dangerous and hard to hurt: its brass breast and spread wings turn heavy hits and take only a
## dent from a bolt (0.35x) from the front, and it hops in on whoever holds the light and strikes (tell 0.45 s,
## Assist-scaled: it rears with a thin dotted lane to where the beak will stop, coral, cream once locked; a 64 px beak lunge, one heart).
## THE ANSWER is a decoy: throw the lantern and it turns from Wick to the lantern, hops to it and pecks at it
## (it never takes or breaks it). While it pecks it is wide open from every side: zip onto the lantern (the zip
## and its arrival burst), recall the lantern through it, or dash it. A heavy strike while it pecks knocks it
## reeling (1.0 s, brass feathers, hit-stop): bolts land too while it reels. Catch the lantern, go again: two or
## three cycles (HP 5.0; zip 1.75, recall 2.0, dash 1.25, bolt 0.35). A throw during its tell pulls the strike.
## Spawn spec (all optional): `facing` (rad), `leash` (px, default 150), `ground` [x,y,w,h] (it never leaves it),
## `sight` (px, default 150), `gaze_deg` (width of the idle gaze cone, default 80), `sweep` (idle head turn, rad,
## default 0.5), `hp_scale`.

const DEF_SIGHT: float = 150.0
const DEF_GAZE_DEG: float = 80.0
const DEF_SWEEP: float = 0.5
const DEF_LEASH: float = 150.0
const SWEEP_RATE: float = 1.1
const BAND_NEAR: float = 34.0
const BAND_FAR: float = 58.0
const ATTACK_RANGE: float = 66.0
const STRIKE_TELL: float = 0.45
const LOCK_LEAD: float = 0.14
const LUNGE_SPEED: float = 300.0
const LUNGE_LEN: float = 64.0
const LUNGE_HIT_R: float = 6.0
const STRIKE_RECOVER: float = 0.75
const STRIKE_COOLDOWN: float = 0.40
const NOTICE_TIME: float = 0.30
const BLOCK_HALF: float = 1.75
const FRONT_BOLT_CHIP: float = 0.35 # D4_W1: bolts into the brass front (was 0: fully turned)
const HOP_RATE: float = 9.0
const LURE_HOP: float = 96.0
const PECK_DIST: float = 12.0
const PECK_EVERY: float = 0.34
const LURE_LOSE: float = 0.30
const STRUCK_TIME: float = 1.0
const OPENED_TIME: float = 0.60

var home_facing: float = 0.0
var ground: Rect2 = Rect2()
var sight_range: float = DEF_SIGHT
var sight_half: float = deg_to_rad(DEF_GAZE_DEG) * 0.5
var sweep_amp: float = DEF_SWEEP
var aim_dir: Vector2 = Vector2.RIGHT
var aim_locked: bool = false
var lane_len: float = LUNGE_LEN
var lunge_left: float = 0.0
var lunge_hit: bool = false
var lured: bool = false
var lure_lost_t: float = 0.0
var peck_t: float = 0.0
var peck_anim: float = 0.0
var pecking: bool = false        # at the decoy and pecking (its peck frames play on the peck clock)
var _ra: LxRosterAnim = LxRosterAnim.new()
var sweep_t: float = 0.0
var hop_phase: int = 0
var strafe_sign: float = 1.0
## Stats a room's check (and the roster helper) can read.
var strikes: int = 0
var lures: int = 0
var pecks: int = 0
var lure_hits: int = 0
var pulled_strikes: int = 0
var front_blocks: int = 0


func _init() -> void:
	kind = "lectern_eagle"
	island_id = 1
	max_hp = 5.0
	hp = 5.0
	body_radius = 7.0
	routine_speed = 50.0
	leash_radius = DEF_LEASH
	notice_radius = DEF_SIGHT
	tell_time = STRIKE_TELL
	recover_time = STRIKE_RECOVER
	give_up_time = 1.6
	shard_drop = 3
	attack_damage = 1.0


func setup(spec: Dictionary, p_director: LxAttackDirector = null, p_world: Node = null) -> void:
	ground = Rect2()
	var gv: Variant = spec.get("ground", [])
	if gv is Array and (gv as Array).size() >= 4:
		var ga: Array = gv as Array
		ground = Rect2(float(ga[0]), float(ga[1]), float(ga[2]), float(ga[3]))
	sight_range = maxf(48.0, float(spec.get("sight", DEF_SIGHT)))
	sight_half = deg_to_rad(clampf(float(spec.get("gaze_deg", DEF_GAZE_DEG)), 20.0, 300.0)) * 0.5
	sweep_amp = clampf(float(spec.get("sweep", DEF_SWEEP)), 0.0, 1.5)
	super.setup(spec, p_director, p_world)
	notice_radius = sight_range
	home_facing = facing
	aim_dir = Vector2.from_angle(facing)
	aim_locked = false
	lunge_left = 0.0
	lunge_hit = false
	lured = false
	lure_lost_t = 0.0
	peck_t = 0.0
	peck_anim = 0.0
	pecking = false
	sweep_t = 0.0
	strikes = 0
	lures = 0
	pecks = 0
	lure_hits = 0
	pulled_strikes = 0
	front_blocks = 0
	strafe_sign = 1.0 if _randf_range(0.0, 1.0) < 0.5 else -1.0


## The leash circle, then the room's `ground` rect (body inside it).
func _clamp_to_leash() -> void:
	super._clamp_to_leash()
	if ground.has_area():
		var r: float = body_radius
		pos = Vector2(clampf(pos.x, ground.position.x + r, ground.end.x - r), clampf(pos.y, ground.position.y + r, ground.end.y - r))
		position = pos.round()


func wants_token() -> bool:
	return super.wants_token() and not lured


func _is_lured() -> bool:
	return lured and state != State.DEAD


## Open: pecking the decoy, or reeling.
func pip_open() -> bool:
	return lured or state == State.STAGGER


func light_pos() -> Vector2:
	return _get_lantern_pos() if _is_lantern_out() else _get_wick_pos()


func _sees_point(p: Vector2, cone_only: bool) -> bool:
	var to_l: Vector2 = p - pos
	var dl: float = to_l.length()
	if dl > sight_range:
		return false
	if ground.has_area() and not ground.grow(40.0).has_point(p):
		return false
	if cone_only and dl > 0.1 and absf(angle_difference(facing, to_l.angle())) > sight_half:
		return false
	return _has_clear_view(pos, p)


## True when it can see the light (the thrown lantern, or the lantern in Wick's hand).
func sees_light(cone_only: bool) -> bool:
	return _has_player() and _sees_point(light_pos(), cone_only)


## The thrown lantern in its sight: the decoy.
func sees_decoy() -> bool:
	return _has_player() and _is_lantern_out() and _sees_point(_get_lantern_pos(), false)


func _step_brain(dt: float) -> void:
	peck_anim = maxf(0.0, peck_anim - dt)
	if state in [State.POSITION, State.WAIT_TOKEN, State.RETURN] and not lured:
		var hp_i: int = int(anim_t * HOP_RATE / PI)
		if hp_i != hop_phase:
			hop_phase = hp_i
			if hp_i % 2 == 0:
				_emit_sfx("footstep_wood")
	if state in [State.NOTICE, State.POSITION, State.WAIT_TOKEN, State.TELL, State.RETURN] and not lured and sees_decoy():
		_begin_lure()
	match state:
		State.ROUTINE:
			_step_routine(dt)
		State.NOTICE:
			_face(light_pos(), 8.0, dt)
			state_timer -= dt
			if state_timer <= 0.0:
				state = State.POSITION
		State.POSITION, State.WAIT_TOKEN:
			if lured:
				_step_lured(dt)
			else:
				_step_hunt(dt)
		State.TELL:
			_step_tell(dt)
		State.COMMIT:
			_step_lunge(dt)
		State.RECOVER, State.STAGGER:
			if state == State.RECOVER and sees_light(false):
				_face(light_pos(), 2.5, dt)   # the brass comes slowly back round to the light
			state_timer -= dt
			if state_timer <= 0.0:
				_release_token()
				cooldown = STRIKE_COOLDOWN
				lost_t = 0.0
				if sees_decoy():
					_begin_lure()
				elif sees_light(false):
					facing = (light_pos() - pos).angle()
					state = State.POSITION
				else:
					state = State.RETURN
		State.RETURN:
			_step_return(dt)


func _hop_speed(base: float) -> float:
	return base * (0.25 + 1.2 * absf(sin(anim_t * HOP_RATE)))


func _face(p: Vector2, rate: float, dt: float) -> void:
	var to_p: Vector2 = p - pos
	if to_p.length() > 0.1:
		_turn_toward(to_p.angle(), rate, dt)


func _step_routine(dt: float) -> void:
	sweep_t += dt
	_turn_toward(home_facing + sin(sweep_t * SWEEP_RATE) * sweep_amp, 3.0, dt)
	if pos.distance_to(home) > 2.0:
		_move_step((home - pos).limit_length(routine_speed * 0.5 * dt), false)
	if sees_decoy():
		_begin_lure()
	elif sees_light(true):
		_enter_notice()


## Hunting whoever holds the light: hop into its band and strike when the director allows.
func _step_hunt(dt: float) -> void:
	if not sees_light(false):
		lost_t += dt
		if lost_t >= give_up_time:
			_release_token()
			state = State.RETURN
			lost_t = 0.0
		return
	lost_t = 0.0
	var tgt: Vector2 = light_pos()
	var to_t: Vector2 = tgt - pos
	var dist: float = to_t.length()
	if dist > 0.1:
		var dir: Vector2 = to_t / dist
		_turn_toward(dir.angle(), 7.0, dt)
		var step: Vector2 = Vector2.ZERO
		if dist > BAND_FAR:
			step = dir * _hop_speed(routine_speed)
		elif dist < BAND_NEAR:
			step = -dir * _hop_speed(routine_speed * 0.8)
		else:
			step = Vector2(-dir.y, dir.x) * strafe_sign * _hop_speed(routine_speed * 0.3)
		var before: Vector2 = pos
		_move_step(step * dt, false)
		if step.length_squared() > 1.0 and before.distance_to(pos) < step.length() * dt * 0.2:
			strafe_sign = -strafe_sign
	var can_tok: bool = _can_claim_token()
	state = State.POSITION if can_tok else State.WAIT_TOKEN
	if can_tok and cooldown <= 0.0 and dist <= ATTACK_RANGE and _is_on_screen() and _claim_token():
		aim_dir = to_t.normalized() if dist > 0.1 else Vector2.from_angle(facing)
		facing = aim_dir.angle()
		aim_locked = false
		is_counter_attack = false
		lane_len = _lane_length(aim_dir)
		last_tell_duration = _scaled_tell(STRIKE_TELL, false, attack_damage)
		state_timer = last_tell_duration
		state = State.TELL
		_emit_attack_started()
		_emit_sfx("owl_lock")


## How far the lunge along `dir` runs: to just past the light it aimed at (it never overshoots into a back
## turned to Wick), stopped short by a wall or solid furniture; at most LUNGE_LEN.
func _lane_length(dir: Vector2) -> float:
	var cap: float = clampf(light_pos().distance_to(pos) - body_radius + 4.0, 12.0, LUNGE_LEN)
	var d: float = 6.0
	while d <= cap:
		var p: Vector2 = pos + dir * d
		if not _has_clear_view(pos, p) or (ground.has_area() and not ground.grow(-body_radius + 0.5).has_point(p)):
			return maxf(0.0, d - 4.0)
		d += 4.0
	return cap


func _step_tell(dt: float) -> void:
	if not aim_locked and state_timer <= LOCK_LEAD * _assist_tell_scale():
		aim_locked = true
	if not aim_locked and sees_light(false):
		_face(light_pos(), 9.0, dt)
		aim_dir = Vector2.from_angle(facing)
		lane_len = _lane_length(aim_dir)
	state_timer -= dt
	if state_timer <= 0.0:
		aim_locked = true
		facing = aim_dir.angle()
		lane_len = _lane_length(aim_dir)
		state = State.COMMIT
		lunge_left = lane_len
		lunge_hit = false
		strikes += 1
		_emit_sfx("owl_dive")


func _step_lunge(dt: float) -> void:
	var want: float = minf(LUNGE_SPEED * dt, lunge_left)
	var p0: Vector2 = pos
	_move_step(aim_dir * want, false)
	lunge_left -= want
	if not lunge_hit and _has_player():
		var wp: Vector2 = _get_real_wick_pos()
		var tip0: Vector2 = p0 + aim_dir * body_radius
		var tip1: Vector2 = pos + aim_dir * body_radius
		if Geometry2D.get_closest_point_to_segment(wp, tip0, tip1).distance_to(wp) <= LUNGE_HIT_R + 3.0:
			lunge_hit = true
			_emit_player_hit(aim_dir)
			_emit_sfx("beak_strike")
	if lunge_left <= 0.01 or (want > 0.5 and p0.distance_to(pos) < want * 0.35):
		state = State.RECOVER
		state_timer = maxf(MIN_RECOVER_TIME, STRIKE_RECOVER)
		last_recover_duration = state_timer


## The decoy: it turns from Wick to the thrown lantern. A throw during its tell pulls the strike.
func _begin_lure() -> void:
	if state == State.TELL:
		pulled_strikes += 1
	_release_token()
	if not lured:
		lures += 1
		alert_t = 0.0
		_emit_sfx("owl_lock")
	lured = true
	lure_lost_t = 0.0
	peck_t = PECK_EVERY * 0.5
	aim_locked = false
	state = State.POSITION
	lost_t = 0.0


func _end_lure() -> void:
	lured = false
	pecking = false
	lure_lost_t = 0.0
	lost_t = 0.0
	state = State.POSITION if sees_light(false) else State.RETURN
	if state == State.POSITION:
		_enter_notice()


func _step_lured(dt: float) -> void:
	if not sees_decoy():
		lure_lost_t += dt
		if lure_lost_t >= LURE_LOSE:
			_end_lure()
		return
	lure_lost_t = 0.0
	var lp: Vector2 = _get_lantern_pos()
	var to_l: Vector2 = lp - pos
	var dist: float = to_l.length()
	_face(lp, 12.0, dt)
	pecking = false
	if dist > PECK_DIST + 2.0:
		var before: Vector2 = pos
		_move_step(to_l.normalized() * minf(_hop_speed(LURE_HOP) * dt, dist - PECK_DIST), false)
		if before.distance_to(pos) > 0.05:
			return
	# At the lantern (or as close as its ground allows): it pecks at it. It never moves or takes it.
	pecking = true
	peck_t -= dt
	if peck_t <= 0.0:
		peck_t = PECK_EVERY
		peck_anim = 0.12
		pecks += 1
		if dist <= PECK_DIST + 6.0:
			_emit_sfx("beak_strike")
			if Lx.player != null and is_instance_valid(Lx.player) and Lx.player.has_method("spawn_sparks"):
				Lx.player.call("spawn_sparks", lp, (pos - lp).normalized() if dist > 0.1 else Vector2.UP, 2, PAL["rose"] as Color, 14.0, 40.0, 0.18)


func _step_return(dt: float) -> void:
	var to_h: Vector2 = home - pos
	if to_h.length() <= 3.0:
		pos = home
		state = State.ROUTINE
		sweep_t = 0.0
		lost_t = 0.0
		return
	_turn_toward(to_h.angle(), 4.0, dt)
	_move_step(to_h.limit_length(_hop_speed(routine_speed) * dt), false)
	if sees_light(true):
		_enter_notice()


func _enter_notice() -> void:
	state = State.NOTICE
	state_timer = NOTICE_TIME
	alert_t = 0.6
	lost_t = 0.0
	_emit_sfx("owl_lock")


func take_hit(hit: LxHit) -> int:
	if state == State.DEAD or hit == null:
		return HitResult.GLANCED
	var h: Dictionary = _read_hit(hit)
	var src: String = str(h["source"])
	var rel: Vector2 = (h["origin"] as Vector2) - pos
	var heavy: bool = src in [LxHit.SOURCE_DASH, LxHit.SOURCE_THROW, LxHit.SOURCE_RECALL, LxHit.SOURCE_ZIP, LxHit.SOURCE_SUNFLARE, LxHit.SOURCE_BEAM] \
			or bool(h["stagger"]) or bool(h["pierce"])
	var was_lured: bool = lured
	var reeling: bool = state == State.STAGGER
	var from_front: bool = rel.length() > 0.01 and absf(angle_difference(facing, rel.angle())) < BLOCK_HALF
	# Facing the light (hunting, striking, recovering): the brass front turns what comes at it.
	if not was_lured and not reeling and from_front and (not heavy or state != State.RECOVER):
		clank_t = 0.14
		front_blocks += 1
		_emit_sfx("shield_clang")
		if state == State.ROUTINE or state == State.RETURN:
			_enter_notice()
		# Out of its reach (Wick outside its ground) the brass turns everything: no shooting it from a safe strip.
		if heavy or (ground.has_area() and _has_player() and not ground.grow(4.0).has_point(_get_wick_pos())):
			_emit_enemy_hit(hit, HitResult.BLOCKED)
			return HitResult.BLOCKED
		# D4_W1: a bolt dents the brass (FRONT_BOLT_CHIP, reads resisted): shooting wears it down, the throw opens it.
		hp -= float(h["damage"]) * FRONT_BOLT_CHIP
		if hp <= 0.001:
			opened_kill = false
			_die(hit)
			return HitResult.KILLED
		_emit_enemy_hit(hit, HitResult.CHIPPED)
		return HitResult.CHIPPED
	hp -= float(h["damage"])
	flash_t = 0.12
	if hp <= 0.001:
		opened_kill = was_lured or reeling or state == State.RECOVER
		_die(hit)
		return HitResult.KILLED
	if was_lured and heavy:
		lure_hits += 1
		_reel(rel, STRUCK_TIME, true)
		_emit_enemy_hit(hit, HitResult.OPENED)
		return HitResult.OPENED
	if heavy and not reeling:
		_reel(rel, OPENED_TIME, false)
		_emit_enemy_hit(hit, HitResult.OPENED)
		return HitResult.OPENED
	if rel.length() > 0.01:
		knock = -rel.normalized() * 24.0
	if state == State.ROUTINE or state == State.RETURN:
		_enter_notice()
	_emit_sfx("bolt_chip")
	var res: int = HitResult.OPENED if (was_lured or reeling) else HitResult.CHIPPED
	_emit_enemy_hit(hit, res)
	return res


## Knocked reeling: the window. Caught pecking it is a big, crisp hit (brass feathers fly).
func _reel(rel: Vector2, secs: float, caught: bool) -> void:
	_release_token()
	lured = false
	pecking = false
	lure_lost_t = 0.0
	state = State.STAGGER
	state_timer = secs
	last_recover_duration = secs
	if rel.length() > 0.01:
		knock = -rel.normalized() * (120.0 if caught else 80.0)
	_emit_sfx("heavy_hit")
	if caught:
		_emit_sfx("shield_shatter")
		LxDamageFx.boss_impact(pos, 0.05, 26.0, 34.0, 30.0, 1.1, 0.18)
		_feathers(6, 70.0)


func _feathers(n: int, spd: float) -> void:
	if Lx.player == null or not is_instance_valid(Lx.player) or not Lx.player.has_method("spawn_sparks"):
		return
	for si: int in range(n):
		var sd: Vector2 = Vector2.from_angle(float(si) * (TAU / float(n)) + 0.4)
		var col: Color = (PAL["gold"] if si % 3 == 0 else (PAL["apricot"] if si % 3 == 1 else PAL["cream"])) as Color
		Lx.player.call("spawn_sparks", pos + Vector2(0.0, -10.0), sd, 2, col, spd * 0.4, spd, 0.4)


func _die(hit: Object) -> void:
	lured = false
	_emit_sfx("stone_break")
	LxDamageFx.boss_impact(pos, 0.05, 30.0, 40.0, 38.0, 1.25, 0.22)
	if not LxDeathFx.owns(kind): _feathers(10, 85.0) # D10: its own death (pages, book) replaces the sparks
	super._die(hit)


func debug_state() -> Dictionary:
	var d: Dictionary = super.debug_state()
	d["lured"] = lured
	d["strikes"] = strikes
	d["lures"] = lures
	d["pecks"] = pecks
	d["lure_hits"] = lure_hits
	d["pulled_strikes"] = pulled_strikes
	d["front_blocks"] = front_blocks
	d["sees_light"] = sees_light(false)
	return d


func _body_color() -> Color:
	return PAL["dusk"] as Color


func _visual_offset() -> Vector2:
	if state == State.TELL:
		var prog: float = 1.0 - clampf(state_timer / maxf(last_tell_duration, 0.05), 0.0, 1.0)
		var shake: float = 0.0 if LxHudFx.flash_reduced() else (1.0 if int(anim_t * 30.0) % 2 == 0 else -1.0) * prog
		return (-aim_dir * 2.0 * prog + Vector2(shake, 0.0)).round()
	if state == State.POSITION or state == State.WAIT_TOKEN or state == State.RETURN:
		return Vector2(0.0, -roundf(absf(sin(anim_t * HOP_RATE)) * 2.0))
	return Vector2.ZERO


## Its sprite (D4E, the Sermon Bird): tell and lunge play through (LxRosterAnim); the peck cycle runs on the peck
## clock (frame 0 = the strike); at its post it reads the room and turns a page (idle); NOTICE snaps its hooded head
## round once (notice, on the notice clock); hunting the light or hopping to the decoy its gilded hook is lit (hunt);
## walking home it is dark (routine).
func _draw() -> void:
	var custom: String = ""
	var ct: float = -1.0
	if lured and pecking:
		custom = "peck"
		ct = clampf(PECK_EVERY - peck_t, 0.0, PECK_EVERY - 0.001)
	elif state == State.ROUTINE:
		custom = "idle"
	elif state == State.NOTICE:
		custom = "notice"
		ct = clampf(NOTICE_TIME - state_timer, 0.0, NOTICE_TIME - 0.001)
	elif lured or state == State.POSITION or state == State.WAIT_TOKEN:
		custom = "hunt"
	_ra.begin(self, last_tell_duration if state == State.TELL else maxf(0.05, lane_len / LUNGE_SPEED), custom, ct)
	super._draw()
	_ra.end(self)


func _draw_extra(_off: Vector2) -> void:
	if state == State.ROUTINE or state == State.RETURN:
		_draw_gaze()
	elif state == State.TELL:
		_draw_lane(aim_locked)
	elif state == State.COMMIT and lane_len > 0.0 and lunge_left > 2.0: # the lunge struck: what is left of its lane, fading (D4H)
		LxTellFx.strike_lane(self, Vector2.ZERO, (aim_dir * (lunge_left + body_radius)).round(), LUNGE_HIT_R, clampf(lunge_left / lane_len * 2.0 - 1.0, 0.0, 1.0), body_radius + 4.0)
	elif lured:
		_draw_fixation()


## Its gaze while it reads: two thin dotted edges of the cone, pale ice over a void underline so they read on dark parquet.
func _draw_gaze() -> void:
	var base: Vector2 = Vector2(0.0, -24.0)
	var reach: float = minf(52.0, sight_range)
	for sgn: float in [-1.0, 1.0]:
		var dir: Vector2 = Vector2.from_angle(facing + sgn * sight_half)
		LxTellFx.dots(self, base, base + dir * reach, PAL["ice"] as Color, 0.55, 5.0, 12.0)


## The strike's lane (D4H, LxTellFx's bold zone): the band to where the beak will stop, its fill growing as the tell runs;
## coral, cream-edged once locked. LUNGE_HIT_R each side: where Wick is hit.
func _draw_lane(locked: bool) -> void:
	LxTellFx.lane(self, Vector2.ZERO, (aim_dir * (lane_len + body_radius)).round(), locked, LxTellFx.tell_alpha(self), body_radius + 4.0, LxTellFx.tell_prog(self), LUNGE_HIT_R)


## Pecking the decoy: a thin dotted thread from its eye to the lantern (it sees nothing else: it is open). D11 UXBUGS
## item 13: rose, the foes' colour (gold is Wick's own: DEMO_STANDARDS, danger in wine/rose, gold only for Wick).
func _draw_fixation() -> void:
	var lp: Vector2 = _get_lantern_pos() - pos
	var eye: Vector2 = Vector2(roundf(cos(facing) * 5.0), -19.0)   # from its gilded hook
	var span: Vector2 = lp - eye
	var ln: float = span.length()
	if ln < 4.0:
		return
	LxTellFx.dots(self, eye, eye + span / ln * (ln - 3.0), PAL["rose"] as Color, 0.7, 5.0, 6.0)
