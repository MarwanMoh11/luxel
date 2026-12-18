class_name LxFireflyCompanion
extends Node2D
## Pip the Firefly Companion: a quiet, lively companion met on Island 2 (Tidewater).
## Adds personality (organic randomized hover, rare 3x5 speech bubbles, unique organic
## D-harmonic-minor chirps) and at most a rare, silent glance toward a goal if Wick has
## been stuck >90 s. No dedicated button, no puzzle-solving, no combat, no nectar.
## Starfall Radiance remains dormant/unreachable in code for a future narrative beat.

enum State { ABSENT, MEET, FOLLOW, GLANCE, SPECIAL, ACT }
enum Pose { NORMAL, BEAK, DAZED }
enum HoverMode { DRIFT, PAUSE, ORBIT, FIGURE8 }

const AIM_ASSIST_ENABLED: bool = false
const STARFALL_DORMANT: bool = true

# First meeting on Island 2 (Tidewater): walkable harbor landing road beside lamp_2_landing_w.
const MEET_I2_POS: Vector2 = Vector2(152.0, 248.0)
const MEET_RADIUS: float = 38.0

# Subtle stuck guidance: quiet glance only after >90 s with no progress, long cooldown, silent.
const GLANCE_STUCK_S: float = 95.0
const GLANCE_COOLDOWN_S: float = 150.0
const GLANCE_HOLD_S: float = 1.65
const GLANCE_DIST: float = 24.0
const GLANCE_SPEED: float = 54.0

# Rare idle speech bubbles (never during combat/ceremonies, >= 3 min apart).
const IDLE_BUBBLE_MIN_S: float = 185.0
const IDLE_BUBBLE_MAX_S: float = 275.0
const IDLE_BUBBLE_KEYS: PackedStringArray = [
	"PIP_IDLE_1", "PIP_IDLE_2", "PIP_IDLE_3", "PIP_IDLE_4",
	"PIP_IDLE_5", "PIP_IDLE_6", "PIP_IDLE_7", "PIP_IDLE_8",
]
const IDLE_VOICES: PackedStringArray = ["pip_chirp", "pip_happy", "pip_curious"]

const SPECIAL_DAMAGE: float = 4.5
const SPECIAL_SWOOP_S: float = 0.42
const SPECIAL_APEX_S: float = 0.16

var state: State = State.ABSENT
var pos: Vector2 = Vector2.ZERO
var prev_pos: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var special_cd: float = 0.0
var sanctuary_buff_active: bool = false

# Speech bubble state (drawn by LxFireflyDraw).
var bubble_text: String = ""
var bubble_t: float = 0.0
var bubble_dur: float = 0.0
var bubble_icon: String = ""
var pose: Pose = Pose.NORMAL
var act_driver: Object = null # LxPipSecrets (a hidden firefly spot) or LxPipGuide (showing a stuck player the way)
var guide: LxPipGuide = LxPipGuide.new()
var life: LxPipLife = LxPipLife.new() # the demo companion: warns, cheers, comforts, leads, a room's moments

var _owner_wick: LxWick = null
var _world_ctx: Node = null
var _anim_t: float = 0.0
var _wing_phase: float = 0.0
var _join_t: float = 0.0
var _meet_teased: bool = false

# Natural non-periodic hover controller.
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _hover_mode: HoverMode = HoverMode.DRIFT
var _hover_t: float = 0.0
var _hover_dur: float = 1.4
var _wander_off: Vector2 = Vector2(-10.0, -10.0)
var _wander_speed: float = 34.0
var _orbit_ang: float = 0.0
var _orbit_dir: float = 1.0
var _orbit_rad: Vector2 = Vector2(15.0, 10.0)
var _orbit_tilt: float = 0.0
var _noise_seed_x: float = 11.3
var _noise_seed_y: float = 37.9
var _noise_t: float = 0.0

# Rare quiet glance state (no nagging timers, no hint chirps).
var _stuck_t: float = 0.0
var _stuck_anchor: Vector2 = Vector2.INF
var _glance_cd: float = 30.0
var _glance_goal: Vector2 = Vector2.ZERO
var _glance_dir: Vector2 = Vector2.RIGHT
var _glance_t: float = 0.0
var _glance_shimmered: bool = false

# Rare idle personality bubble pacing.
var _idle_bubble_cd: float = 150.0
var _last_idle_idx: int = -1

var _special_t: float = 0.0
var _special_burst_done: bool = false

var _trail_acc: float = 0.0
var _trail: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []


func _ready() -> void:
	top_level = true; z_index = 4; texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rng.randomize()
	_noise_seed_x = _rng.randf_range(3.0, 97.0); _noise_seed_y = _rng.randf_range(103.0, 211.0)
	_idle_bubble_cd = _rng.randf_range(135.0, 220.0)


func setup(p_wick: LxWick) -> void:
	_owner_wick = p_wick; Lx.companion = self; life.bind(self)
	reset_for_room(p_wick.global_position if p_wick != null else Vector2.ZERO)


func _exit_tree() -> void:
	if Lx.companion == self: Lx.companion = null


func reset_for_room(at_pos: Vector2) -> void:
	vel = Vector2.ZERO; sanctuary_buff_active = false; _join_t = 0.0; _meet_teased = false
	_stuck_t = 0.0; _stuck_anchor = at_pos; _glance_t = 0.0; _glance_shimmered = false
	_glance_cd = maxf(_glance_cd, 20.0); _special_t = 0.0; _special_burst_done = false
	bubble_text = ""; bubble_t = 0.0; bubble_dur = 0.0; bubble_icon = ""; pose = Pose.NORMAL; act_driver = null
	_trail.clear(); _rings.clear(); _sparks.clear(); guide.acting = false; life.acting = false # the guide keeps its patience across a respawn

	var on_i2_ow: bool = Lx.state != null and Lx.state.island_id == 2 and Lx.state.region_id == "overworld"
	if LxFireflyState.is_joined():
		state = State.FOLLOW; visible = true; pos = at_pos + Vector2(-10.0, -10.0); _pick_next_hover_mode(true)
	elif LxPipDemo.applies():
		LxPipDemo.on_room(self, at_pos); _pick_next_hover_mode(true)
	elif on_i2_ow:
		state = State.MEET; visible = false; pos = MEET_I2_POS; _pick_next_hover_mode(true)
	else:
		state = State.ABSENT; visible = false; pos = at_pos
	prev_pos = pos; global_position = pos.round(); queue_redraw()


func show_bubble(key_or_text: String, sfx_id: String = "pip_chirp", dur: float = 2.6, force: bool = false) -> bool:
	if state == State.ABSENT or key_or_text.is_empty():
		return false
	if _owner_wick != null and is_instance_valid(_owner_wick) and _owner_wick.dead:
		return false
	if LxHudFx.is_ceremony_active() or _is_modal_open():
		return false
	if not force and _is_in_combat(_world_ctx):
		return false
	var resolved: String = LxFolkData.tr_id(key_or_text) if LxStrings.has_id(key_or_text) else LxStrings.sanitize(key_or_text, 28)
	if resolved.is_empty():
		return false
	bubble_text = resolved
	bubble_icon = ""
	bubble_t = clampf(dur, 1.2, 4.0)
	bubble_dur = bubble_t
	_idle_bubble_cd = _rng.randf_range(IDLE_BUBBLE_MIN_S, IDLE_BUBBLE_MAX_S)
	if not sfx_id.is_empty():
		_emit_sfx(sfx_id, pos, false)
	queue_redraw()
	return true


func show_icon_bubble(icon: String, dur: float = 2.6) -> bool:
	if state == State.ABSENT or LxHudFx.is_ceremony_active() or _is_modal_open():
		return false
	bubble_text = " "; bubble_icon = icon; bubble_t = clampf(dur, 1.2, 4.0); bubble_dur = bubble_t
	queue_redraw()
	return true


func tick_sim(dt: float, wick: LxWick, world_ctx: Node) -> void:
	_owner_wick = wick; _world_ctx = world_ctx; _anim_t += dt; prev_pos = pos; sanctuary_buff_active = false
	special_cd = maxf(0.0, special_cd - dt); _join_t = maxf(0.0, _join_t - dt); _glance_cd = maxf(0.0, _glance_cd - dt)
	if bubble_t > 0.0:
		bubble_t = maxf(0.0, bubble_t - dt)
		if bubble_t <= 0.0:
			bubble_text = ""; bubble_icon = ""
	_age_fx(dt)

	if state == State.ABSENT:
		if LxFireflyState.is_joined():
			state = State.FOLLOW
			visible = true
			pos = (wick.global_position if wick != null else pos) + Vector2(-10.0, -10.0)
			prev_pos = pos
			_pick_next_hover_mode(true)
		else:
			visible = false
			return

	visible = true
	if state != State.MEET and wick != null: life.overlay(self, dt, wick, world_ctx)
	var spd_ratio: float = clampf(vel.length() / 65.0, 0.0, 1.5)
	_wing_phase += dt * (11.5 + spd_ratio * 9.0 + _noise1d(_anim_t * 1.3, 5.1) * 3.0)

	match state:
		State.MEET:
			if LxPipDemo.applies(): LxPipDemo.drive(self, dt, wick, world_ctx)
			else: _tick_meet(dt, wick)
		State.FOLLOW:
			if wick != null and is_instance_valid(wick):
				_tick_follow(dt, wick, world_ctx)
		State.GLANCE:
			_tick_glance(dt, wick)
		State.SPECIAL:
			_tick_special(dt, wick, world_ctx)
		State.ACT:
			if act_driver == guide and wick != null: guide.drive_pip(self, dt, wick)
			elif act_driver == life and wick != null: life.drive_pip(self, dt, wick)
			elif act_driver != null and is_instance_valid(act_driver) and wick != null:
				act_driver.call("drive_pip", self, dt, wick)
			else:
				act_driver = null; state = State.FOLLOW

	_emit_trail(dt)
	global_position = pos.round()
	queue_redraw()


func _tick_meet(dt: float, wick: LxWick) -> void:
	if LxFireflyState.is_joined():
		state = State.FOLLOW; pose = Pose.NORMAL
		return
	var mt: LxPipMeeting = LxPipMeeting.active
	if mt != null and is_instance_valid(mt) and not mt.is_finished():
		mt.drive_pip(self, dt, wick)
		vel = (pos - prev_pos) / maxf(dt, 0.0001)
		return
	# Fallback (no meeting overlay loaded): the old walk-up greeting.
	_tick_organic_hover(dt, MEET_I2_POS, Vector2.ZERO, false)
	if wick == null or not is_instance_valid(wick) or wick.dead:
		return
	var dist_anchor: float = wick.global_position.distance_to(MEET_I2_POS)
	var dist_pip: float = wick.global_position.distance_to(pos)
	if not _meet_teased and dist_anchor <= 68.0 and dist_anchor > MEET_RADIUS:
		_meet_teased = true
		show_bubble("PIP_MEET_WAIT", "pip_curious", 1.8, true)
	if dist_anchor <= MEET_RADIUS or dist_pip <= 28.0:
		complete_meeting(wick)


## Pip chooses Wick: joins, saves, and "speaks" once with a picture of the lantern.
func complete_meeting(wick: LxWick) -> void:
	LxFireflyState.mark_joined()
	state = State.FOLLOW; pose = Pose.NORMAL; visible = true
	_join_t = 1.65
	_stuck_t = 0.0
	_stuck_anchor = wick.global_position
	_spawn_ring(pos, 2.0, 18.0, 0.42, "lime", 1.0)
	_spawn_sparks(pos, 8, "gold", 16.0, 48.0, 0.40)
	_emit_sfx("pip_greet", pos, false)
	show_icon_bubble("lantern", 3.0)
	if Lx.events != null:
		Lx.events.narration_requested.emit("PIP_JOIN_TITLE", "title", 2.4)
		Lx.events.save_requested.emit("pip_joined")
	queue_redraw()


func _tick_follow(dt: float, wick: LxWick, world_ctx: Node) -> void:
	var in_combat: bool = _is_in_combat(world_ctx)
	var busy: bool = in_combat or LxHudFx.is_ceremony_active() or _is_modal_open() or wick.dead

	# Track stuck progress (resets whenever Wick moves >96 px or enters combat).
	if busy or not _stuck_anchor.is_finite() or wick.global_position.distance_to(_stuck_anchor) > 96.0:
		_stuck_anchor = wick.global_position
		_stuck_t = 0.0
	else:
		_stuck_t += dt

	# Room hints (LxPipGuide) when the player stays stuck; they run in fights too. HARD MODE: none at all.
	var ui_busy: bool = LxHudFx.is_ceremony_active() or _is_modal_open() or (Lx.input != null and Lx.input.is_cinematic_hold())
	if _join_t <= 0.0 and (life.first(self, wick, world_ctx, ui_busy or wick.dead) or guide.tick(self, dt, wick, world_ctx, ui_busy or wick.dead)):
		return
	if _join_t <= 0.0 and life.follow(self, dt, wick, world_ctx, ui_busy or wick.dead, in_combat): return
	# Rare, silent subtle glance toward a goal only after >90 s with zero progress (rooms without hint data).
	if not busy and LxPipHints.enabled() and guide.hint.is_empty() and _join_t <= 0.0 and _glance_cd <= 0.0 and _stuck_t >= GLANCE_STUCK_S:
		if _try_start_subtle_glance(wick, world_ctx):
			return

	# Rare idle personality bubble when calm (no more than once every 3-4.5 min).
	if not busy and _join_t <= 0.0 and bubble_t <= 0.0:
		_idle_bubble_cd -= dt
		if _idle_bubble_cd <= 0.0:
			_say_idle_bubble()

	if _join_t > 0.0:
		var u: float = _join_t / 1.65
		var rad: float = lerpf(11.0, 22.0, u)
		var ang: float = _anim_t * 7.2
		var desired: Vector2 = wick.global_position + Vector2(cos(ang) * rad, sin(ang) * rad * 0.62 - 9.0 - sin(u * PI) * 6.0)
		pos = pos.lerp(desired, clampf(dt * 9.0, 0.0, 1.0))
		vel = (pos - prev_pos) / maxf(dt, 0.0001)
		return

	_tick_organic_hover(dt, wick.global_position, wick.velocity, wick.velocity.length_squared() > 900.0)


func _tick_organic_hover(dt: float, anchor: Vector2, anchor_vel: Vector2, anchor_running: bool) -> void:
	_noise_t += dt
	_hover_t += dt
	if _hover_t >= _hover_dur:
		_pick_next_hover_mode(false)

	var fred: bool = LxHudFx.flash_reduced()
	var n_scale: float = 0.35 if fred else 1.0
	var nx: float = _noise1d(_noise_t * 0.43, _noise_seed_x) * 4.2 \
		+ _noise1d(_noise_t * 1.13, _noise_seed_x + 19.7) * 2.1 \
		+ _noise1d(_noise_t * 2.57, _noise_seed_x + 41.3) * 0.9
	var ny: float = _noise1d(_noise_t * 0.47, _noise_seed_y) * 3.4 \
		+ _noise1d(_noise_t * 1.29, _noise_seed_y + 23.1) * 1.8 \
		+ _noise1d(_noise_t * 2.71, _noise_seed_y + 53.9) * 0.8
	var noise_off := Vector2(nx, ny) * n_scale

	var target: Vector2 = anchor + _wander_off + noise_off
	var max_spd: float = _wander_speed
	var steer_k: float = 4.6

	if anchor_running:
		# Lag softly behind a running Wick with organic curved catch-up.
		var lag_dir: Vector2 = -anchor_vel.normalized()
		target = anchor + lag_dir * 13.0 + Vector2(0.0, -11.0) + noise_off * 0.85
		max_spd = maxf(115.0, anchor_vel.length() * 1.28)
		steer_k = 6.8
	else:
		match _hover_mode:
			HoverMode.DRIFT:
				target = anchor + _wander_off + noise_off
				max_spd = _wander_speed
				steer_k = 4.2
			HoverMode.PAUSE:
				target = anchor + _wander_off + noise_off * 0.42
				max_spd = 16.0
				steer_k = 3.2
			HoverMode.ORBIT:
				var om: float = (1.6 if fred else 2.4) * _orbit_dir * (0.85 + 0.3 * _noise1d(_noise_t * 0.9, _noise_seed_x + 7.0))
				_orbit_ang += dt * om
				var raw_o := Vector2(cos(_orbit_ang) * _orbit_rad.x, sin(_orbit_ang) * _orbit_rad.y)
				target = anchor + Vector2(0.0, -9.0) + raw_o.rotated(_orbit_tilt) + noise_off * 0.55
				max_spd = 62.0
				steer_k = 5.6
			HoverMode.FIGURE8:
				var f8_s: float = 1.4 if fred else 2.15
				_orbit_ang += dt * f8_s * _orbit_dir
				var raw_8 := Vector2(sin(_orbit_ang) * _orbit_rad.x, sin(_orbit_ang * 2.0) * _orbit_rad.y * 0.58)
				target = anchor + Vector2(0.0, -11.0) + raw_8.rotated(_orbit_tilt) + noise_off * 0.45
				max_spd = 56.0
				steer_k = 5.2

	var delta: Vector2 = target - pos
	var dist: float = delta.length()
	if dist > 168.0:
		pos = anchor + Vector2(-10.0, -10.0)
		vel = Vector2.ZERO
		return
	var desired_vel: Vector2 = (delta / maxf(dist, 0.001)) * minf(max_spd, dist * 3.4)
	vel = vel.lerp(desired_vel, clampf(dt * steer_k, 0.0, 1.0))
	pos += vel * dt


func _pick_next_hover_mode(initial: bool) -> void:
	_hover_t = 0.0
	var roll: float = _rng.randf()
	if initial or roll < 0.46:
		_hover_mode = HoverMode.DRIFT
		_hover_dur = _rng.randf_range(1.1, 2.5)
		var ang: float = _rng.randf_range(0.0, TAU)
		var rad: float = _rng.randf_range(9.0, 24.0)
		_wander_off = Vector2(cos(ang) * rad, sin(ang) * rad * 0.65 - _rng.randf_range(6.0, 15.0))
		_wander_speed = _rng.randf_range(22.0, 50.0)
	elif roll < 0.72:
		_hover_mode = HoverMode.PAUSE
		_hover_dur = _rng.randf_range(0.55, 1.45)
		_wander_speed = 14.0
	elif roll < 0.88:
		_hover_mode = HoverMode.ORBIT
		_hover_dur = _rng.randf_range(1.4, 2.4)
		_orbit_ang = (pos - (_owner_wick.global_position if _owner_wick != null else MEET_I2_POS)).angle()
		_orbit_dir = -1.0 if _rng.randf() < 0.5 else 1.0
		_orbit_rad = Vector2(_rng.randf_range(13.0, 21.0), _rng.randf_range(8.0, 14.0))
		_orbit_tilt = _rng.randf_range(-0.45, 0.45)
	else:
		_hover_mode = HoverMode.FIGURE8
		_hover_dur = _rng.randf_range(1.8, 2.9)
		_orbit_ang = _rng.randf_range(0.0, TAU)
		_orbit_dir = -1.0 if _rng.randf() < 0.5 else 1.0
		_orbit_rad = Vector2(_rng.randf_range(14.0, 22.0), _rng.randf_range(9.0, 15.0))
		_orbit_tilt = _rng.randf_range(-0.5, 0.5)


func _try_start_subtle_glance(wick: LxWick, world_ctx: Node) -> bool:
	var target: Dictionary = LxFireflyGuide.find_guide_target(wick, world_ctx, 1.0, false)
	if target.is_empty():
		_stuck_t = 0.0
		return false
	var tpos: Vector2 = target["pos"] as Vector2
	var delta: Vector2 = tpos - wick.global_position
	var dist: float = delta.length()
	if dist < 24.0:
		_stuck_t = 0.0
		return false
	_glance_dir = delta / dist
	var step_d: float = minf(GLANCE_DIST, dist - 12.0)
	_glance_goal = _find_clear_glance_goal(world_ctx, wick.global_position + Vector2(0.0, -8.0), _glance_dir, maxf(12.0, step_d))
	_glance_t = GLANCE_HOLD_S
	_glance_shimmered = false
	_glance_cd = GLANCE_COOLDOWN_S
	_stuck_t = 0.0
	state = State.GLANCE
	return true


func _tick_glance(dt: float, wick: LxWick) -> void:
	if wick == null or not is_instance_valid(wick) or wick.dead or _is_in_combat(_world_ctx):
		state = State.FOLLOW
		return
	_glance_t -= dt
	var delta: Vector2 = _glance_goal - pos
	var dlen: float = delta.length()
	if dlen > 1.5:
		var step: float = minf(GLANCE_SPEED * dt, dlen)
		vel = (delta / dlen) * (step / maxf(dt, 0.0001))
		pos += (delta / dlen) * step
	else:
		vel = vel.lerp(Vector2.ZERO, clampf(dt * 8.0, 0.0, 1.0))
		if not _glance_shimmered:
			_glance_shimmered = true
			# Quiet single subtle spark in the goal direction, completely silent (no hint chirp).
			if _sparks.size() < 24:
				_sparks.append({"pos": pos + Vector2(0.0, -3.0), "vel": _glance_dir * 22.0, "age": 0.0, "life": 0.42, "col": "gold"})
	if _glance_t <= 0.0:
		state = State.FOLLOW
		_pick_next_hover_mode(false)


func _say_idle_bubble() -> void:
	var n: int = IDLE_BUBBLE_KEYS.size()
	var idx: int = _rng.randi_range(0, n - 1)
	if idx == _last_idle_idx and n > 1:
		idx = (idx + 1) % n
	_last_idle_idx = idx
	var voice: String = IDLE_VOICES[_rng.randi_range(0, IDLE_VOICES.size() - 1)]
	show_bubble(IDLE_BUBBLE_KEYS[idx], voice, 2.5, false)


# ---- Dormant Starfall Radiance (kept in code, unreachable in gameplay) ----

func trigger_special(world_ctx: Node) -> bool:
	_world_ctx = world_ctx
	if STARFALL_DORMANT or not LxFireflyState.is_special_unlocked():
		return false
	if not is_joined() or _owner_wick == null or not is_instance_valid(_owner_wick) or _owner_wick.dead:
		return false
	if special_cd > 0.01 or state == State.SPECIAL:
		return false
	special_cd = LxFireflyState.get_special_cooldown()
	state = State.SPECIAL
	_special_t = SPECIAL_SWOOP_S
	_special_burst_done = false
	_spawn_ring(pos, 2.0, 16.0, 0.22, "gold", 2.0)
	_emit_sfx("pip_greet", pos, false)
	queue_redraw()
	return true


func _tick_special(dt: float, wick: LxWick, world_ctx: Node) -> void:
	if wick == null or not is_instance_valid(wick):
		state = State.FOLLOW
		vel = Vector2.ZERO
		return
	_special_t -= dt
	var elapsed: float = SPECIAL_SWOOP_S - _special_t
	var u: float = clampf(elapsed / SPECIAL_SWOOP_S, 0.0, 1.0)
	var ang: float = u * TAU * 1.5
	var rad: float = sin(u * PI) * 18.0
	pos = wick.global_position + Vector2(cos(ang) * rad, sin(ang) * rad * 0.55 - 10.0 - sin(u * PI) * 10.0)
	vel = (pos - prev_pos) / maxf(dt, 0.0001)
	if not _special_burst_done and elapsed >= SPECIAL_APEX_S:
		_special_burst_done = true
		_execute_starfall_radiance(wick, world_ctx, wick.global_position)
	if _special_t <= 0.0:
		state = State.FOLLOW
		vel = Vector2.ZERO


func _execute_starfall_radiance(wick: LxWick, world_ctx: Node, center: Vector2) -> void:
	var wave_r: float = LxFireflyState.get_special_radius()
	_spawn_ring(center, 6.0, wave_r, 0.40, "gold", 2.0)
	_spawn_ring(center, 4.0, wave_r * 0.72, 0.32, "lime", 2.0)
	_spawn_sparks(center, 14, "gold", 42.0, 120.0, 0.36)
	_emit_sfx("dawn_burst", center, false)
	wick.trigger_shake(0.14)
	for e_v: Variant in wick.world_get_enemies(world_ctx):
		if not is_instance_valid(e_v) or not (e_v is Object):
			continue
		var enemy: Object = e_v as Object
		var pats: Variant = enemy.get("patterns")
		if is_instance_valid(pats) and pats is Object and (pats as Object).has_method("clear_bolts_in_radius"):
			(pats as Object).call("clear_bolts_in_radius", center, wave_r)
		if not wick.is_entity_alive(enemy):
			continue
		var epos: Vector2 = wick.get_entity_pos(enemy)
		if epos.distance_to(center) <= wave_r:
			var ndir: Vector2 = (epos - center).normalized() if epos.distance_to(center) > 0.1 else Vector2.RIGHT
			wick.apply_hit_to_entity(enemy, LxHit.make("pip_special", SPECIAL_DAMAGE, ndir, center, 2.2, true, false, wick, false))


# ---- Public / Compatibility Queries ----

func on_lantern_picked_up(_pickup_pos: Vector2) -> void: pass

func is_out() -> bool: return false
func is_perched() -> bool: return false # (no Pip perch; logic_plate / phantom_platform still ask)
func is_guiding() -> bool: return state == State.GLANCE
func is_joined() -> bool: return LxFireflyState.is_joined()
func is_special_ready() -> bool: return false


func get_light_pool() -> Vector4:
	if LxHollow.current() != null and LxHollow.in_hollow() and LxHollow.lantern_lost(): return LxHollow.pip_light(self)
	if state == State.MEET and LxPipMeeting.active != null and is_instance_valid(LxPipMeeting.active):
		return LxPipMeeting.active.pip_light()
	if state == State.ACT and act_driver == guide: return guide.light(self)
	if state != State.ABSENT and LxPipLife.active(): return life.light(self)
	return Vector4.ZERO if state == State.ABSENT else Vector4(pos.x, pos.y - 3.0, 26.0, 0.42)


func get_hud_state() -> Dictionary:
	# Keep "joined": false so legacy HUD firefly slot stays hidden until W3 removes it.
	return {"joined": false, "met": is_joined(), "state": state, "out": false, "perched": false, "guiding": is_guiding(), "special_unlocked": false, "special_ready": false, "tint": LxFireflyState.get_tint_id()}


func _is_in_combat(world_ctx: Node) -> bool:
	if world_ctx != null and is_instance_valid(world_ctx) and world_ctx.has_method("is_arena_locked") and bool(world_ctx.call("is_arena_locked")):
		return true
	return LxFireflyGuide.has_nearby_enemies(_owner_wick, world_ctx, 118.0)


func _is_modal_open() -> bool:
	return Lx.ui != null and Lx.ui.has_method("is_modal_open") and bool(Lx.ui.call("is_modal_open"))


func _find_clear_glance_goal(world_ctx: Node, origin: Vector2, dir: Vector2, dist: float) -> Vector2:
	var out: Vector2 = origin
	var steps: int = maxi(1, int(ceilf(dist / 6.0)))
	for i: int in range(1, steps + 1):
		var cand: Vector2 = origin + dir * (dist * float(i) / float(steps))
		if _is_wall_tile(world_ctx, cand): break
		out = cand
	return out


func _is_wall_tile(world_ctx: Node, p: Vector2) -> bool:
	if world_ctx == null or not is_instance_valid(world_ctx) or not world_ctx.has_method("tile_at"): return false
	var t: String = str(world_ctx.call("tile_at", p))
	return t == "wall" or t == "pillar"


static func _hash1d(i: int, seed_v: float) -> float:
	var x: float = sin(float(i) * 127.1 + seed_v * 311.7) * 43758.5453123
	return (x - floorf(x)) * 2.0 - 1.0


static func _noise1d(t: float, seed_v: float) -> float:
	var i0: int = int(floorf(t)); var f: float = t - float(i0); var u: float = f * f * (3.0 - 2.0 * f)
	return lerpf(_hash1d(i0, seed_v), _hash1d(i0 + 1, seed_v), u)


func _emit_trail(dt: float) -> void:
	_trail_acc += dt
	if _trail_acc < (0.16 if LxHudFx.flash_reduced() else 0.10): return
	_trail_acc = 0.0
	if _trail.size() >= 5: _trail.pop_front()
	_trail.append({"pos": pos + Vector2(0.0, -3.0), "age": 0.0, "life": 0.28})


func _age_fx(dt: float) -> void:
	for arr: Array[Dictionary] in [_trail, _rings, _sparks]:
		for i: int in range(arr.size() - 1, -1, -1):
			var item: Dictionary = arr[i]; item["age"] = float(item["age"]) + dt
			if item.has("vel"): item["pos"] = (item["pos"] as Vector2) + (item["vel"] as Vector2) * dt
			if float(item["age"]) >= float(item["life"]): arr.remove_at(i)


func _spawn_ring(p: Vector2, r0: float, r1: float, life: float, col: String, w: float) -> void:
	if _rings.size() >= 8: _rings.pop_front()
	_rings.append({"pos": p, "r0": r0, "r1": r1, "age": 0.0, "life": life, "col": col, "w": clampf(roundf(w), 1.0, 2.0)})


func _spawn_sparks(p: Vector2, count: int, col: String, min_s: float, max_s: float, life: float) -> void:
	var n: int = maxi(1, count / 2) if LxHudFx.flash_reduced() else count
	for i: int in range(n):
		if _sparks.size() >= 24: _sparks.pop_front()
		var a: float = (TAU * float(i)) / float(maxi(1, n)) + _anim_t * 1.7
		var spd: float = lerpf(min_s, max_s, fmod(float(i) * 0.37, 1.0))
		_sparks.append({"pos": p, "vel": Vector2(cos(a), sin(a)) * spd, "age": 0.0, "life": life, "col": col})


func _emit_sfx(sfx_id: String, at_p: Vector2, spatial: bool) -> void:
	if Lx.events != null: Lx.events.sfx_requested.emit(sfx_id, at_p, spatial)
	elif Lx.audio != null: Lx.audio.play_sfx(sfx_id, at_p, spatial)


func _draw() -> void:
	LxFireflyDraw.draw_companion(self, self)
