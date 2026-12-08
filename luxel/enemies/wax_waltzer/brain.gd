class_name LxWaxWaltzerBrain
extends LxEnemyBrain
## The Chandelier's second minion (D4J): a wax waltzer, two ball guests melted into one candle, locked in a waltz hold,
## a wick burning on each head. It rises out of a pool of her wax left un-doused (chandelier_floor.gd ->
## chandelier_brood.gd rise), never anywhere else. Art: ART_CONTRACT B in docs/fullgame/compete/work/D4J_CHANDELIER.md
## (luxel/art/enemies/wax_waltzer.png); until it lands a code-drawn placeholder stands in (_draw_extra).
## Its attack is the threat that moves at you: they bow toward Wick (tell 0.6 s: a bold lane 120 px toward him, locked
## the last 0.2 s), then twirl down it (260 px/s, one heart, the lane's whole length), then reel dizzy 0.9 s (open).
## Keeps 60-95 px from Wick, waltzing round him while it waits for the room's one attack token; keeps 46 px from other
## boss minions. HP 1.5 (about 4 bolts). War cracks it (one bolt left), the Dawn song dazzles it (shared rules).

const BAND_NEAR: float = 60.0
const BAND_FAR: float = 95.0
const ATTACK_RANGE: float = 118.0
const TELL_S: float = 0.60
const LOCK_LEAD: float = 0.20
const LUNGE_LEN: float = 120.0
const LUNGE_SPEED: float = 260.0
const HIT_R: float = 9.0
const LANE_W: float = 9.0
const RECOVER_S: float = 0.9
const COOLDOWN_S: float = 0.5
const NOTICE_S: float = 0.25
const SEP_R: float = 46.0
const MINION_KINDS: PackedStringArray = ["chandelet", "tick_clock", "wax_waltzer"]

var lunge_from: Vector2 = Vector2.ZERO
var lunge_to: Vector2 = Vector2.ZERO
var aim_locked: bool = false
var hit_done: bool = false
var orbit_sign: float = 1.0
var rise_t: float = 0.0
var rise_dur: float = 1.2
var _spin: float = 0.0
var _wander_t: float = 0.0
var _wander_dir: Vector2 = Vector2.ZERO
var clock := LxAnimClock.new()


func _init() -> void:
	kind = "wax_waltzer"
	island_id = 1
	max_hp = 1.5
	hp = 1.5
	body_radius = 7.0
	routine_speed = 64.0
	leash_radius = 200.0
	notice_radius = 160.0
	tell_time = TELL_S
	recover_time = RECOVER_S
	give_up_time = 1.6
	shard_drop = 1
	attack_damage = 1.0


func setup(spec: Dictionary, p_director: LxAttackDirector = null, p_world: Node = null) -> void:
	super.setup(spec, p_director, p_world)
	lunge_from = pos; lunge_to = pos
	aim_locked = false; hit_done = false
	orbit_sign = 1.0 if _randf_range(0.0, 1.0) < 0.5 else -1.0
	_wander_t = _randf_range(0.5, 1.2)


## Rising out of the pool (the brood calls this right after the spawn): drawn as `rise`, no attack before it stands.
func begin_rise(secs: float) -> void:
	rise_dur = maxf(0.2, secs); rise_t = rise_dur
	_anim_name = ""


func _step_brain(dt: float) -> void:
	rise_t = maxf(0.0, rise_t - dt)
	if has_meta(&"lx_slide_t"):
		var sl: float = float(get_meta(&"lx_slide_t")) - dt
		if sl <= 0.0: remove_meta(&"lx_slide_t")
		else: set_meta(&"lx_slide_t", sl)
	_step_inner(dt)
	clock.step(self)


func _step_inner(dt: float) -> void:
	match state:
		State.ROUTINE:
			_step_routine(dt)
		State.NOTICE:
			_face_wick(dt, 6.0)
			state_timer -= dt
			if state_timer <= 0.0: state = State.POSITION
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
				cooldown = COOLDOWN_S
				state = State.RETURN if _should_give_up() else State.POSITION
		State.RETURN:
			var to_h: Vector2 = home - pos
			if to_h.length() <= 3.5:
				pos = home; state = State.ROUTINE
			else:
				_move_step(to_h.limit_length(routine_speed * dt), false)
				if _has_player() and not _should_give_up() and _get_wick_pos().distance_to(pos) <= notice_radius * 0.6:
					_enter_notice()


func _step_routine(dt: float) -> void:
	_wander_t -= dt
	if _wander_t <= 0.0:
		_wander_t = _randf_range(0.8, 1.5)
		var off: Vector2 = home - pos
		_wander_dir = off.normalized() if off.length() > 16.0 else Vector2.from_angle(_randf_range(-PI, PI)) * 0.4
	_move_step(_wander_dir * routine_speed * 0.3 * dt, false)
	if _has_player():
		var wp: Vector2 = _get_wick_pos()
		if wp.distance_to(pos) <= notice_radius and _has_clear_view(pos, wp): _enter_notice()


func _enter_notice() -> void:
	state = State.NOTICE; state_timer = NOTICE_S; alert_t = 0.6; lost_t = 0.0
	_emit_sfx("d4j_chand_waltzer_bow")


func _separation() -> Vector2:
	var par: Node = get_parent()
	if par == null: return Vector2.ZERO
	var acc: Vector2 = Vector2.ZERO
	for n: Node in par.get_children():
		if n == self or not (n is LxEnemyBrain): continue
		var o: LxEnemyBrain = n as LxEnemyBrain
		if not o.is_alive() or not (o.kind in MINION_KINDS): continue
		var d: Vector2 = pos - o.pos
		var dl: float = d.length()
		if dl >= SEP_R: continue
		acc += (d / dl if dl > 0.5 else Vector2.RIGHT) * (SEP_R - dl) / SEP_R
	return acc.limit_length(1.0)


func _step_position(dt: float) -> void:
	if _should_give_up():
		lost_t += dt
		if lost_t >= give_up_time:
			_release_token(); state = State.RETURN; lost_t = 0.0
			return
	else:
		lost_t = 0.0
	var to_w: Vector2 = _get_wick_pos() - pos
	var dist: float = to_w.length()
	if dist > 0.1:
		var dir: Vector2 = to_w / dist
		_face_wick(dt, 6.0)
		var step: Vector2 = Vector2.ZERO
		if dist > BAND_FAR: step = dir * routine_speed
		elif dist < BAND_NEAR: step = -dir * routine_speed * 0.6
		else: step = Vector2(-dir.y, dir.x) * orbit_sign * routine_speed * 0.5 # waltzing round him
		step += _separation() * routine_speed
		var before: Vector2 = pos
		_move_step(step * dt, false)
		if step.length_squared() > 1.0 and before.distance_to(pos) < step.length() * dt * 0.2: orbit_sign = -orbit_sign
	var can_tok: bool = _can_claim_token()
	state = State.POSITION if can_tok else State.WAIT_TOKEN
	if rise_t <= 0.0 and can_tok and cooldown <= 0.0 and dist <= ATTACK_RANGE and _is_on_screen() and _has_clear_view(pos, _get_wick_pos()) and _claim_token():
		state = State.TELL
		is_counter_attack = false; aim_locked = false; hit_done = false
		lunge_from = pos
		_aim(_get_wick_pos())
		last_tell_duration = _scaled_tell(TELL_S, false, attack_damage)
		state_timer = last_tell_duration
		_emit_attack_started()
		_emit_sfx("d4j_chand_waltzer_bow")


func _aim(at: Vector2) -> void:
	var d: Vector2 = at - pos
	var dir: Vector2 = d.normalized() if d.length() > 0.5 else Vector2.from_angle(facing)
	lunge_to = pos + dir * LUNGE_LEN # a wall stops the twirl short (_step_commit)
	facing = dir.angle()


func _step_tell(dt: float) -> void:
	if not aim_locked and state_timer <= LOCK_LEAD * _assist_tell_scale(): aim_locked = true
	if not aim_locked and _has_player():
		lunge_from = pos
		_aim(_get_wick_pos())
	state_timer -= dt
	if state_timer <= 0.0:
		aim_locked = true; hit_done = false
		state = State.COMMIT
		state_timer = lunge_from.distance_to(lunge_to) / LUNGE_SPEED + 0.05
		_emit_sfx("d4j_chand_waltzer_twirl")


func _step_commit(dt: float) -> void:
	_spin += dt * 30.0
	var to_e: Vector2 = lunge_to - pos
	var before: Vector2 = pos
	_move_step(to_e.limit_length(LUNGE_SPEED * dt), false)
	if not hit_done and _has_player():
		var wp: Vector2 = _get_wick_pos()
		if Geometry2D.get_closest_point_to_segment(wp, before, pos).distance_to(wp) <= HIT_R:
			hit_done = true
			_emit_player_hit(lunge_to - lunge_from)
	state_timer -= dt
	var stuck: bool = before.distance_to(pos) < 0.2 and to_e.length() > 2.0
	if state_timer <= 0.0 or to_e.length() <= 1.0 or stuck:
		state = State.RECOVER
		state_timer = maxf(MIN_RECOVER_TIME, RECOVER_S)
		last_recover_duration = state_timer


func _face_wick(dt: float, rate: float) -> void:
	if not _has_player(): return
	var to_w: Vector2 = _get_wick_pos() - pos
	if to_w.length() > 0.1: _turn_toward(to_w.angle(), rate, dt)


func _should_give_up() -> bool:
	return not _has_player() or _get_wick_pos().distance_to(home) > leash_radius + 24.0


func take_hit(hit: LxHit) -> int:
	if state == State.DEAD or hit == null: return HitResult.GLANCED
	var open: bool = state == State.RECOVER or state == State.STAGGER
	var res: int = super.take_hit(hit)
	if res == HitResult.CHIPPED and open: return HitResult.OPENED
	return res


func _die(hit: Object) -> void:
	_emit_sfx("d4j_chand_waltzer_melt")
	LxDamageFx.boss_impact(pos, 0.05, 30.0, 40.0, 40.0, 1.3, 0.22)
	super._die(hit)


func _body_color() -> Color: return PAL["wine"] as Color


## Its own poses over the state's frames: `rise` out of the pool, `slide` while the floor leans (ART_CONTRACT B); and
## the pose and time the frame is picked from, for flame_points (the sheet's per-frame "flames").
func _draw() -> void:
	var want: String = ""
	if rise_t > 0.0: want = "rise"
	elif has_meta(&"lx_slide_t") and state != State.TELL and state != State.COMMIT: want = "slide"
	var cur: String = str(get_meta(&"anim_override", ""))
	if not want.is_empty() and _sprite_sheet != null and _sprite_sheet.animations.has(want):
		if cur != want:
			set_meta(&"anim_override", want)
	elif cur == "rise" or cur == "slide":
		remove_meta(&"anim_override")
	var nm: String = str(get_meta(&"anim_override", _STATE_ANIMS.get(state, "routine")))
	set_meta(&"lx_pose_anim", nm)
	set_meta(&"lx_pose_t", LxBrainDraw.anim_time(self, nm))
	super._draw()


## Its two wick flames as drawn: Vector3(x, y, size) from its position (the brood draws them above the blackout).
func flame_points() -> Array[Vector3]:
	if _sprite_sheet != null:
		var fp: Array[Vector3] = LxChandeletDraw.flame_points(self) # reads the sheet's per-frame "flames" (same layout)
		if not fp.is_empty(): return fp
	var off: Vector2 = _visual_offset()
	var sp: float = _spin if state == State.COMMIT else clock.gait(self) * 1.4
	var dx: float = roundf(cos(sp) * 3.0)
	return [Vector3(off.x - 3.0 + dx, off.y - 21.0, 1.0), Vector3(off.x + 3.0 - dx, off.y - 19.0, 1.0 if state != State.RECOVER else 0.3)]


func _visual_offset() -> Vector2:
	if rise_t > 0.0 and _sprite_sheet == null: return Vector2(0.0, roundf(8.0 * rise_t / rise_dur)) # the sheet's `rise` carries it
	if state == State.TELL:
		var prog: float = 1.0 - clampf(state_timer / maxf(last_tell_duration, 0.05), 0.0, 1.0)
		return Vector2(0.0, roundf(2.0 * prog)) # the bow
	if state == State.RECOVER: return Vector2(roundf(sin(anim_t * 9.0) * 1.0), 0.0)
	return Vector2.ZERO


func _draw_extra(off: Vector2) -> void:
	if state == State.TELL or state == State.COMMIT:
		draw_lane_world(self, 1.0, true)
	if _sprite_sheet == null: _draw_placeholder(off)


## Its lane as a bold filled tell (LxTellFx): coral while it follows Wick, cream-edged once locked and as it twirls.
func draw_lane_world(ci: CanvasItem, alpha: float, local: bool = false) -> void:
	if state != State.TELL and state != State.COMMIT: return
	var o: Vector2 = position if local else Vector2.ZERO
	var a: Vector2 = (pos - o).round() if state == State.COMMIT else (lunge_from - o).round()
	var e: Vector2 = (lunge_to - o).round()
	var tell: bool = state == State.TELL
	LxTellFx.zone_lane(ci, a, e, LANE_W, PAL["coral"] as Color, LxTellFx.tell_alpha(self) * alpha if tell else alpha,
		LxTellFx.tell_prog(self) if tell else 1.0, aim_locked or not tell)


## Until its sheet lands: two thin wax figures in a hold, a wick on each head, turning (and spinning in the twirl).
func _draw_placeholder(off: Vector2) -> void:
	var o: Vector2 = off.round()
	var rising: float = clampf(rise_t / maxf(0.05, rise_dur), 0.0, 1.0)
	var h: float = roundf(18.0 * (1.0 - rising))
	var sp: float = _spin if state == State.COMMIT else clock.gait(self) * 1.4
	var dx: float = roundf(cos(sp) * 3.0)
	draw_rect(Rect2(o + Vector2(-7.0, -1.0), Vector2(14.0, 3.0)), PAL["plum"] as Color) # the wax train
	for side: float in [-1.0, 1.0]:
		var x: float = side * 3.0 + (dx if side < 0.0 else -dx)
		var body: Color = (PAL["wine"] if side < 0.0 else PAL["plum"]) as Color
		if flash_t > 0.0: body = PAL["mauve"] as Color
		draw_rect(Rect2(o + Vector2(x - 2.0, -h), Vector2(4.0, h)), PAL["void"] as Color)
		draw_rect(Rect2(o + Vector2(x - 1.0, -h), Vector2(3.0, h)), body)
		draw_rect(Rect2(o + Vector2(x - 1.0, -h - 3.0), Vector2(3.0, 3.0)), PAL["mauve"] as Color) # a melted face
		if h >= 12.0:
			draw_rect(Rect2(o + Vector2(x, -h - 5.0), Vector2(1.0, 2.0)), (PAL["apricot"] if state != State.RECOVER else PAL["coral"]) as Color)
	if h >= 12.0:
		draw_rect(Rect2(o + Vector2(-2.0, -h + 5.0), Vector2(4.0, 1.0)), PAL["dusk"] as Color) # the hold, arm in arm
