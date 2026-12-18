class_name LxBroodBrain
extends LxEnemyBrain
## The Curfew Keeper's shadow brood (FINALE, session FISTS; notes docs/fullgame/opengame/notes/FINALE_FISTS.md): the
## things that live in the Hollow under the Bell, his larder of stolen light. Shared rules for brood_wisp, brood_husk
## and brood_maw, the Warden's three: its own routine (it idles at its post with a tic, drifts a little), one attacker
## at a time (the room's director token), every attack a tell, a commit and a recovery; it never chases: between attacks
## it takes one measured step to a fixed post, then holds it.
## A kind fills in: `_pick_attack(dist) -> String` (or ""), `_tell_len(atk)`, `_tell_step`, `_begin_commit`,
## `_commit_step(dt) -> bool` (true = done), `_recover_len(atk)`, and `_draw_tell(off)` for its danger shape (LxTellFx).
## Drawing: the sheet's routine / walk / tic / notice / tell_<atk> / commit_<atk> / recover_<atk> / stagger / death rows.

const NOTICE_TIME: float = 0.32
const TIC_EVERY: Vector2 = Vector2(3.0, 6.0)
const DEATH_HOLD: float = 0.25

var post: Vector2 = Vector2.ZERO
var post_distance: float = 24.0
var attack_range: float = 64.0
var orbit_sign: float = 1.0
var wander_t: float = 0.0
var wander_dir: Vector2 = Vector2.ZERO
var tic_left: float = 0.0
var tic_wait: float = 4.0
var atk: String = ""
var atk_dir: Vector2 = Vector2.RIGHT
var atk_from: Vector2 = Vector2.ZERO
var atk_to: Vector2 = Vector2.ZERO
var atk_t: float = 0.0
var aim_locked: bool = false
var hit_done: bool = false
var death_t: float = -1.0
var moving: bool = false
var stats: Dictionary = {"attacks": 0, "hits": 0, "staggers": 0, "blocked": 0}



func setup(spec: Dictionary, p_director: LxAttackDirector = null, p_world: Node = null) -> void:
	super.setup(spec, p_director, p_world)
	orbit_sign = 1.0 if _randf_range(0.0, 1.0) < 0.5 else -1.0
	wander_t = _randf_range(0.2, 1.2)
	tic_wait = _randf_range(TIC_EVERY.x, TIC_EVERY.y)
	tic_left = 0.0
	atk = ""
	death_t = -1.0


# --- Hooks a kind fills in ---------------------------------------------------------------------------------------

func _pick_attack(_dist: float) -> String: return "lunge"
func _tell_len(_a: String) -> float: return tell_time
func _lock_at(_a: String) -> float: return 0.22
func _tell_step(_dt: float) -> void: pass
func _begin_commit() -> void: pass
func _commit_step(_dt: float) -> bool: return true
func _recover_len(_a: String) -> float: return recover_time
func _draw_tell(_off: Vector2) -> void: pass
func _tic_len() -> float: return LxBrainDraw.anim_len(_sprite_sheet, "tic") if (_sprite_sheet != null and _sprite_sheet.animations.has("tic")) else 0.0
func _turn_rate() -> float: return 9.0


# --- Brain ---------------------------------------------------------------------------------------------------------

func _step_brain(dt: float) -> void:
	var before := pos
	tic_left = maxf(0.0, tic_left - dt)
	match state:
		State.ROUTINE:
			_step_routine(dt)
		State.NOTICE:
			_face_wick(dt, _turn_rate())
			state_timer -= dt
			if state_timer <= 0.0:
				_choose_post()
		State.POSITION, State.WAIT_TOKEN:
			_step_position(dt)
		State.TELL:
			atk_t += dt
			if not aim_locked:
				var wp: Vector2 = _get_wick_pos()
				var to_w: Vector2 = wp - pos
				if to_w.length() > 0.5:
					_turn_toward(to_w.angle(), _turn_rate(), dt)
					atk_dir = Vector2.from_angle(facing)
				if state_timer <= _lock_at(atk) * _assist_tell_scale():
					aim_locked = true
			_tell_step(dt)
			state_timer -= dt
			if state_timer <= 0.0:
				aim_locked = true
				state = State.COMMIT
				atk_t = 0.0
				atk_from = pos
				hit_done = false
				_begin_commit()
		State.COMMIT:
			atk_t += dt
			if _commit_step(dt):
				state = State.RECOVER
				state_timer = maxf(MIN_RECOVER_TIME, _recover_len(atk))
				last_recover_duration = state_timer
		State.RECOVER, State.STAGGER:
			state_timer -= dt
			if state_timer <= 0.0:
				_release_token()
				cooldown = _randf_range(0.5, 1.1) if state == State.RECOVER else 0.4
				atk = ""
				_choose_post()
		State.RETURN:
			_step_return(dt)
	moving = pos.distance_squared_to(before) > 0.001


## Pick once, on notice or recovery. Moving the cursor or circling the foe never moves its post.
## Wisps skip sideways, husks defend their bell, the maw heaves back towards its lair.
func _choose_post() -> void:
	if _should_give_up():
		state = State.RETURN
		return
	state = State.POSITION
	var line := (_get_wick_pos() - home).normalized()
	orbit_sign = -orbit_sign
	post = home + (line + line.orthogonal() * orbit_sign * 0.55).normalized() * post_distance
	if not _has_clear_view(home, post):
		post = home


func _step_routine(dt: float) -> void:
	tic_wait -= dt
	if tic_wait <= 0.0 and tic_left <= 0.0:
		tic_left = _tic_len()
		tic_wait = _randf_range(TIC_EVERY.x, TIC_EVERY.y)
	wander_t -= dt
	if wander_t <= 0.0:
		wander_t = _randf_range(1.0, 2.2)
		var off: Vector2 = home - pos
		wander_dir = off.normalized() * 0.6 if off.length() > 14.0 else (Vector2.from_angle(_randf_range(-PI, PI)) * 0.35 if _randf_range(0.0, 1.0) < 0.55 else Vector2.ZERO)
	if tic_left <= 0.0 and wander_dir.length_squared() > 0.01:
		_move_step(wander_dir * routine_speed * dt, false)
		_turn_toward(wander_dir.angle(), 5.0, dt)
	if _has_player():
		var wp: Vector2 = _get_wick_pos()
		if wp.distance_to(pos) <= notice_radius and wp.distance_to(home) <= leash_radius + 24.0 and _has_clear_view(pos, wp):
			state = State.NOTICE
			state_timer = NOTICE_TIME
			alert_t = 0.6
			tic_left = 0.0
			_emit_sfx("%s_notice" % kind)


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
	_face_wick(dt, _turn_rate())
	if post.distance_to(pos) > 0.5:
		_move_step((post - pos).limit_length(routine_speed * dt))
		to_w = wp - pos
		dist = to_w.length()
	var can_tok: bool = _can_claim_token() and not bool(get_meta(&"fin_hold", false)) # FINALE3: another's turn
	state = State.POSITION if can_tok else State.WAIT_TOKEN
	if not can_tok or cooldown > 0.0 or not _is_on_screen() or not _has_clear_view(pos, wp):
		return
	var pick: String = _pick_attack(dist)
	if pick.is_empty() or absf(angle_difference(facing, to_w.angle())) > 0.35 or not _claim_token():
		return
	atk = pick
	atk_dir = to_w / dist if dist > 0.1 else Vector2.from_angle(facing)
	facing = atk_dir.angle()
	atk_t = 0.0
	aim_locked = false
	hit_done = false
	state = State.TELL
	is_counter_attack = false
	last_tell_duration = _scaled_tell(_tell_len(atk), false, attack_damage)
	state_timer = last_tell_duration
	stats["attacks"] = int(stats["attacks"]) + 1
	_emit_attack_started()
	_emit_sfx("%s_tell" % kind)


func _step_return(dt: float) -> void:
	var to_h: Vector2 = home - pos
	if to_h.length() <= 3.0:
		pos = home
		state = State.ROUTINE
		lost_t = 0.0
		return
	_turn_toward(to_h.angle(), 6.0, dt)
	_move_step(to_h.limit_length(routine_speed * dt), false)
	if _has_player() and not _should_give_up() and _get_wick_pos().distance_to(pos) <= notice_radius * 0.6:
		state = State.NOTICE
		state_timer = NOTICE_TIME


func _face_wick(dt: float, rate: float) -> void:
	if not _has_player():
		return
	var to_w: Vector2 = _get_wick_pos() - pos
	if to_w.length() > 0.1:
		_turn_toward(to_w.angle(), rate, dt)


func _should_give_up() -> bool:
	return not _has_player() or _get_wick_pos().distance_to(home) > leash_radius + 24.0


## Wick's body touched by a point or a disc this frame (commit only): one heart, once per attack.
func _try_hit(at: Vector2, r: float, from_dir: Vector2) -> bool:
	if state != State.COMMIT or hit_done or not _has_player():
		return false
	var wp := _get_wick_pos()
	if wp.distance_to(at) > r or not _has_clear_view(pos, wp):
		return false
	hit_done = true
	stats["hits"] = int(stats["hits"]) + 1
	_emit_player_hit(from_dir)
	return true


## A lane a body moves down: where it stops (a wall, or its full length).
func _lane_end(from_p: Vector2, d: Vector2, ln: float) -> Vector2:
	# Sweep in short steps. collide_step slides at corners, but a locked attack cannot bend.
	var last := from_p
	for i: int in range(1, ceili(ln / 3.0) + 1):
		var point := from_p + d * minf(ln, i * 3.0)
		if point.distance_to(home) > leash_radius - 0.5 or _collide_move(last, point, false).distance_to(point) > 0.05:
			break
		last = point
	return last


func apply_separation_push(push: Vector2) -> void:
	if state != State.TELL and state != State.COMMIT:
		super.apply_separation_push(push)


func _draw_lane(half_width: float, length: float, nose: float = 0.0) -> void:
	var start := pos if state == State.TELL else atk_from
	var end := _lane_end(pos, atk_dir, length) if state == State.TELL else atk_to
	var a := (start - position - atk_dir * half_width).round()
	var b := (end - position + atk_dir * nose).round()
	if state == State.RECOVER:
		LxTellFx.strike_lane(self, a, b, half_width, LxTellFx.strike_alpha(self, last_recover_duration, 0.18))
	else:
		var prog := LxTellFx.tell_prog(self) if state == State.TELL else 1.0
		LxTellReach.charge_lane(self, a, b, half_width, prog, aim_locked, 0.0)


func take_hit(hit: LxHit) -> int:
	if hit == null or state == State.DEAD:
		return HitResult.GLANCED
	var was := state
	var requested := hit.stagger
	var parry: bool = hit.has_meta(&"lx_chain_parry") # FINALE3 (CHAIN's parry): poise never turns a parry away
	if was == State.STAGGER or (poise_t > 0.0 and was != State.COMMIT and not parry):
		hit.stagger = false # no timer reset or loss of the token on an owed attack
	# FINALE3: called by the Keeper after the fusion (sky_brood_call.gd toughen): a stream of super-lantern bolts never
	# stagger-locks it; a dash, a parry, or a hit in its own recover still does.
	if has_meta(&"fin_poise") and not parry and hit.source != LxHit.SOURCE_DASH and was != State.RECOVER:
		hit.stagger = false
	var res := super.take_hit(hit)
	hit.stagger = requested
	if res == HitResult.OPENED:
		stats["staggers"] = int(stats["staggers"]) + 1
	if res == HitResult.CHIPPED and (was == State.ROUTINE or was == State.RETURN):
		state = State.NOTICE
		state_timer = NOTICE_TIME * 0.5
	return res


func _die(hit: Object) -> void:
	death_t = 0.0
	_emit_sfx("%s_die" % kind)
	super._die(hit)


func _process(delta: float) -> void:
	if state == State.DEAD and death_t >= 0.0 and death_t < _death_len() + DEATH_HOLD:
		death_t += delta
		queue_redraw()


func _death_len() -> float:
	return LxBrainDraw.anim_len(_sprite_sheet, "death") if (_sprite_sheet != null and _sprite_sheet.animations.has("death")) else 0.4


# --- Drawing -------------------------------------------------------------------------------------------------------

func _anim_for_state() -> String:
	var sh: LxSpriteSheet = _sprite_sheet
	var want: String = "routine"
	match state:
		State.TELL:
			want = "tell_" + atk
		State.COMMIT:
			want = "commit_" + atk
		State.RECOVER:
			want = "recover_" + atk
		State.STAGGER:
			want = "stagger"
		State.NOTICE:
			want = "notice"
		_:
			if tic_left > 0.0:
				want = "tic"
			elif moving:
				want = "walk"
	if sh != null and not sh.animations.has(want):
		var base: String = want.get_slice("_", 0)
		want = base if sh.animations.has(base) else ("walk" if moving and sh.animations.has("walk") else "routine")
	return want


func _draw() -> void:
	if state == State.DEAD:
		if death_t >= 0.0 and death_t < _death_len() + DEATH_HOLD and _sprite_sheet != null and _sprite_sheet.animations.has("death"):
			_sprite_sheet.draw_actor(self, Vector2.ZERO, "death", Vector2.from_angle(facing), minf(death_t, _death_len() - 0.001))
		return
	if _sprite_sheet == null:
		super._draw()
		return
	# These three have their own danger shapes. Do not stack the base brain's generic wedge on top.
	var off := _visual_offset().round()
	var fred := LxHudFx.flash_reduced()
	if state != State.TELL and state != State.COMMIT:
		LxBrainDraw.attack_marks(self, off, body_radius, fred)
	var anim := _anim_for_state()
	_sprite_sheet.draw_actor(self, off, anim, Vector2.from_angle(facing), LxBrainDraw.anim_time(self, anim))
	LxBrainDraw.overhead(self, off, off, body_radius, fred)
	_draw_extra(off)


func _draw_extra(off: Vector2) -> void:
	if state == State.TELL or state == State.COMMIT or (state == State.RECOVER and last_recover_duration - state_timer < 0.18):
		_draw_tell(off)


func debug_state() -> Dictionary:
	var d: Dictionary = super.debug_state()
	d["atk"] = atk
	d["stats"] = stats.duplicate()
	return d
