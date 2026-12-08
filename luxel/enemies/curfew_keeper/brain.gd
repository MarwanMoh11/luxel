class_name LxCurfewKeeperBrain
extends LxEnemyBrain
## The Curfew Keeper: Bell Isle's frontier guardian (docs/fullgame/epic/FRONTIER_GUARDIAN.md, Rounds 2-3).
## A predator in its yard: step in and the music dies, it turns, screams, then tears into Wick with a violent kit
## (moves.gd: rush chains that end in a Bell Slam, shockwaves, a leap smash, a spinning whirl; 2 hearts a hit).
## The one enemy that chases, and only inside its territory; it never hurts Wick outside it and gives up when he
## leaves. A front ward drinks bolts (heals, six lamps -> a frenzy chain), hyper armour (only a posture break
## interrupts it), a toll counter for dashes that end near it, a curfew line nobody crosses while it stands.
## Answer: keep moving, read each telegraph, then hit its back or side in the recovery.
## States: ROUTINE (dormant), NOTICE (the dread beat), POSITION/WAIT_TOKEN (ready), TELL/COMMIT/RECOVER (moves.gd),
## STAGGER (toll break or phase shift), RETURN (walk home and heal), DEAD.

const MovesScript := preload("res://luxel/enemies/curfew_keeper/moves.gd")
const DrawScript := preload("res://luxel/enemies/curfew_keeper/draw.gd")
const DreadScript := preload("res://luxel/enemies/curfew_keeper/dread.gd")
const YardScript := preload("res://luxel/enemies/curfew_keeper/yard.gd")
const SwallowScript := preload("res://luxel/enemies/curfew_keeper/keeper_swallow.gd") # it swallows the light: no hit marks
const DeathScript := preload("res://luxel/enemies/curfew_keeper/keeper_death.gd") # its fall: a boss's death

## The dread beat (R2.2) in real seconds, not Assist-scaled: it is synced to keeper_dread_enter, whose swell cuts
## dead at 2.05 s. The first charge's own tell (Assist-scaled) starts when the beat ends.
const DREAD_TIME: float = 2.25
const DREAD_GLIDE: Vector2 = Vector2(0.3, 1.5) # the window it may glide backwards
const DREAD_EYE_S: float = 1.7
const DREAD_SCREAM_S: float = 2.1
const DREAD_RAMP: float = 1.0 # the vignette closes in over this long
const GLIDE_SPEED: float = 70.0
const GLIDE_MIN_D: float = 72.0
const DREAD_TURN: Vector2 = Vector2(1.6, 9.0) # slow head turn, then a snap once the eye ignites
const GIVE_UP_TIME: float = 1.6
## One yard edge for everything: it attacks, takes hits and stays awake while Wick is inside the territory grown
## 4 px (the rush reaches that far: its feet clamp 11 px inside the edge, the hit radius is 15); outside it, hits
## glance and it gives up after GIVE_UP_TIME. No band where Wick can plink it while it neither fights nor leaves.
const YARD_EDGE: float = 4.0
const RETURN_SPEED: float = 60.0
const REGEN_RATE: float = 8.0
const WARD_FULL: float = 1.2217 # 70 deg
const WARD_NARROW: float = 0.6109 # 35 deg
const DRINK_HEAL: float = 0.2
const LAMPS_MAX: int = 6
const LAMP_DECAY: float = 1.5
const POSTURE_MAX: float = 10.0
const POSTURE_HEAVY: float = 2.0
const POSTURE_BOLT: float = 0.3
const POSTURE_SNEAK: float = 4.0
const POSTURE_DECAY: float = 0.6
const POSTURE_DECAY_DELAY: float = 2.5
const BREAK_TIME: float = 2.4
const BREAK_MULT: float = 1.3
const BREAK_IMMUNE: float = 6.0
const SHIFT_TIME: float = 1.0
const SNEAK_MULT: float = 2.0
const TURN_READY: Array[float] = [4.0, 5.0]
const TURN_TELL: float = 1.2
const FOOTING: Array[float] = [62.0, 80.0] # it stalks straight at Wick (R2.1)
const STALK_STOP: float = 40.0
const POST_GAP: Array[float] = [0.30, 0.15] # phase 2 frenzy: barely a breath between attacks
const WATCH_R: float = 120.0
const WATCH_LOSE_R: float = 140.0
const GAZE_TURN: float = 0.6
const GAZE_CLAMP: float = 0.8727 # 50 deg
const IDLE_TOLL: float = 4.2
const HEAVY_SOURCES: PackedStringArray = ["dash", "throw", "recall", "zip", "sunflare", "beam"]
const NAME_KEY: String = "ISL1_KEEPER"
const DEATH_SHOW: float = 2.4

var territory: Rect2 = Rect2()
var watch: Rect2 = Rect2()
var has_line: bool = false
var line_x0: float = 0.0
var line_x1: float = 0.0
var line_y: float = 0.0
var line_side: int = 0 # +1: Wick kept at y > line, -1: kept at y < line; 0 = not decided yet
var line_bump_t: float = 0.0
var line_bump_at: Vector2 = Vector2.ZERO
var home_facing: float = PI * 0.5
var mode: String = "" # STAGGER sub-mode: "break" | "shift"
var lamps: int = 0
var posture: float = 0.0
var posture_immune_t: float = 0.0
var ward_flash_t: float = 0.0
var death_t: float = 0.0
var dread_len: float = DREAD_TIME
var dread_level: float = 0.0 # the screen vignette's target
var dread_shown: float = 0.0 # eased toward dread_level in sim time; dread.gd draws it
var scream_t: float = -1.0 # seconds since the last scream (draw: the cold ring), -1 = none
var eye_lit_t: float = -1.0 # seconds since the eye ignited in the dread beat
var killed_wick: bool = false
var music_on: bool = false # its own cue (or dead air) is playing: restore the region's when it stands down
var yard_guard: bool = true # HUD: no title card over the wake, no world prompts while it fights
var bar_top: bool = false # HUD: the boss bar takes the screen band away from the Keeper (south of Wick -> top)
var moving: bool = false
var gaze_lit: float = 0.0
var draw_count: int = 0

var moves: RefCounted = null
var rng := RandomNumberGenerator.new()
var stats: Dictionary = {}

var _lamp_t: float = 0.0
var _since_hit: float = 99.0
var _out_t: float = 0.0
var _idle_t: float = 0.0
var _was_burst: bool = false
var _burst_age: float = 99.0
var _burst_pos: Vector2 = Vector2.ZERO
var _burst_ready: bool = false
var _first_tick: bool = true
var _screamed: bool = false
var _dread: CanvasLayer = null


func _init() -> void:
	kind = "curfew_keeper"; max_hp = 72.0; hp = 72.0; body_radius = 11.0; routine_speed = 60.0 # its walk (stalk, walk home)
	set_meta(&"no_hit_react", true); set_meta(&"no_damage_state", true); set_meta(&"bolt_catch", true); set_meta(&"lx_swallows_bells", true) # it drinks the light, bolts and bells (keeper_swallow.gd)
	leash_radius = 160.0; notice_radius = WATCH_R; tell_time = 0.6; recover_time = 1.1
	shard_drop = 0; attack_damage = 2.0; give_up_time = GIVE_UP_TIME


func setup(spec: Dictionary, p_director: LxAttackDirector = null, p_world: Node = null) -> void:
	super.setup(spec, p_director, p_world)
	shard_drop = 0
	rng.seed = int(spec.get("seed", 2026))
	home_facing = facing
	territory = _to_rect(spec.get("territory", null), Rect2(home - Vector2(112.0, 72.0), Vector2(224.0, 144.0)))
	watch = _to_rect(spec.get("watch", null), territory)
	var lv: Variant = spec.get("line", null)
	has_line = lv is Array and (lv as Array).size() >= 3
	if has_line:
		line_x0 = float((lv as Array)[0]); line_x1 = float((lv as Array)[1]); line_y = float((lv as Array)[2])
	var far: float = 0.0
	for c: Vector2 in [territory.position, territory.end, Vector2(territory.position.x, territory.end.y), Vector2(territory.end.x, territory.position.y)]:
		far = maxf(far, home.distance_to(c))
	leash_radius = far + 1.0
	moves = MovesScript.new()
	moves.call("reset_all")
	stats = {"heals": 0, "blocked_bolts": 0, "blocked": 0, "frenzies": 0, "tolls": 0, "rushes": 0, "rush_hits": 0,
		"breaks": 0, "phase2": false, "attacks": {}, "fair": [], "returns": 0, "line_bumps": 0, "wake_t": -1.0, "clock": 0.0}
	_reset_combat()
	_alias_sheet_anims()
	queue_redraw()


func _reset_combat() -> void:
	lamps = 0; posture = 0.0; posture_immune_t = 0.0; phase = 1; mode = ""; _lamp_t = 0.0
	_since_hit = 99.0; _out_t = 0.0


static func _to_rect(v: Variant, fallback: Rect2) -> Rect2:
	if v is Rect2: return v as Rect2
	if v is Array and (v as Array).size() >= 4:
		var a: Array = v as Array
		return Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3]))
	return fallback


## The validator and the base contract expect tell/commit/recover; the Keeper's sheet names its moves.
func _alias_sheet_anims() -> void:
	if _sprite_sheet == null:
		return
	var an: Dictionary = _sprite_sheet.animations
	for pair: Array in [["tell", "vault_tell"], ["commit", "walk"], ["recover", "sweep_recover"], ["routine", "guard"], ["stagger", "guard"]]:
		if not an.has(str(pair[0])) and an.has(str(pair[1])):
			an[str(pair[0])] = an[str(pair[1])]


# ---- helpers used by moves.gd and draw.gd ---------------------------------------------------------------

func real_wick() -> LxWick:
	if not is_instance_valid(Lx.player) or not (Lx.player is LxWick):
		return null
	var w: LxWick = Lx.player as LxWick
	return w if w.global_position.distance_to(_get_real_wick_pos()) < 1.5 else null


func wick_pos() -> Vector2: return _get_wick_pos()
func turn_rate() -> float: return TURN_READY[1 if phase >= 2 else 0]
func wick_in_territory(grow: float = 8.0) -> bool: return _has_player() and territory.grow(grow).has_point(_get_real_wick_pos())
func is_breaking() -> bool: return state == State.STAGGER and mode == "break"
func is_shifting() -> bool: return state == State.STAGGER and mode == "shift"
func dmg_scale() -> float: return attack_damage / 2.0
func scaled_tell(base: float, counter: bool, dmg: float) -> float: return _scaled_tell(base, counter, dmg)
func emit_sfx(id: String) -> void: _emit_sfx(id)
func _emit_enemy_hit(hit: Object, result: int) -> void: SwallowScript.on_hit(self, hit, result); super._emit_enemy_hit(hit, result)
func bolt_catch_t(a: Vector2, b: Vector2) -> float: return SwallowScript.catch_t(self, a, b) # bolt.gd: caught out in its dark
func on_ring_wave(wave: Object, tone: String, dir: Vector2) -> void: SwallowScript.on_bell(self, wave, tone, dir) # no bell touches him
func walk_to(target: Vector2, speed: float, dt: float) -> void:
	var to_t: Vector2 = target - pos
	if to_t.length() > 0.5:
		_move_step(to_t.normalized() * minf(speed * dt, to_t.length()), false)
		moving = true
	clamp_territory()


func clamp_territory() -> void:
	var r: Rect2 = territory.grow(-body_radius)
	if r.size.x > 0.0 and r.size.y > 0.0:
		pos = Vector2(clampf(pos.x, r.position.x, r.end.x), clampf(pos.y, r.position.y, r.end.y))
	position = pos.round()


## Hearts land through the event bus (mercy, i-frames, perfect dodge, assist apply). It only harms in its yard.
func deal(dmg: float, from_p: Vector2) -> bool:
	if not wick_in_territory(YARD_EDGE + 4.0):
		return false
	var wp: Vector2 = _get_wick_pos()
	moves.call("log_damage", self, dmg)
	_emit_player_hit(wp - from_p, dmg * dmg_scale())
	var w: LxWick = real_wick()
	if w != null and w.dead and not killed_wick:
		killed_wick = true
		_emit_sfx("keeper_kill")
	return true


## Six blocked bolts make the next chain a frenzy: one extra rush (R2.4).
func take_frenzy() -> bool:
	if lamps < LAMPS_MAX:
		return false
	lamps = 0; _lamp_t = 0.0
	stats["frenzies"] = int(stats["frenzies"]) + 1
	return true


func ward_half() -> float:
	var sw: float = float((moves.get("snuff") as RefCounted).call("ward", moves)) if moves != null else -1.0 # D10 pounce: pin / reel
	if sw >= 0.0: return sw
	match state:
		State.POSITION, State.WAIT_TOKEN, State.TELL, State.RETURN:
			return WARD_FULL
		State.COMMIT: # whirling, the pole is out and the coat open: no ward; a leap is out of reach (take_hit glances)
			return 0.0 if bool(moves.call("is_whirling")) else WARD_FULL
		State.RECOVER: # the punish window: a narrow ward, so its side or back
			return WARD_NARROW
	return 0.0


# ---- hits -------------------------------------------------------------------------------------------------

func take_hit(hit: LxHit) -> int:
	if state == State.DEAD or hit == null:
		return HitResult.GLANCED
	var h: Dictionary = _read_hit(hit)
	var src: String = str(h["source"])
	var heavy: bool = HEAVY_SOURCES.has(src) or bool(h["stagger"])
	var is_bolt: bool = src == "bolt" or src == "prism_bolt"
	var rel: Vector2 = (h["origin"] as Vector2) - pos
	if state == State.NOTICE or killed_wick or is_shifting() or not wick_in_territory(YARD_EDGE) or bool(moves.call("is_airborne")):
		clank_t = 0.10
		_emit_enemy_hit(hit, HitResult.GLANCED)
		return HitResult.GLANCED
	if bool((moves.get("snuff") as RefCounted).call("rip_hit", self, src)): h["pierce"] = true # D10: the light torn out of his pin
	var wh: float = ward_half()
	if wh > 0.0 and not bool(h["pierce"]) and rel.length() > 0.01 and absf(angle_difference(facing, rel.angle())) <= wh:
		clank_t = 0.14; ward_flash_t = 0.16
		stats["blocked"] = int(stats["blocked"]) + 1
		if is_bolt:
			hp = minf(max_hp, hp + DRINK_HEAL)
			lamps = mini(LAMPS_MAX, lamps + 1); _lamp_t = 0.0
			stats["heals"] = int(stats["heals"]) + 1
			stats["blocked_bolts"] = int(stats["blocked_bolts"]) + 1
			moves.call("spawn_mote", self, h["origin"] as Vector2)
		if not is_bolt: _emit_sfx("keeper_ward") # a bolt's dull tink: keeper_swallow.gd (no drink chime: it read as a hit)
		_emit_enemy_hit(hit, HitResult.BLOCKED)
		return HitResult.BLOCKED
	var dmg: float = float(h["damage"])
	var sneak: bool = state == State.ROUTINE and heavy
	if sneak: dmg *= SNEAK_MULT
	if is_breaking(): dmg *= BREAK_MULT
	hp -= dmg
	flash_t = 0.15 if heavy else 0.07
	_since_hit = 0.0
	if not is_breaking() and posture_immune_t <= 0.0:
		posture += POSTURE_SNEAK if sneak else (POSTURE_HEAVY if heavy else (POSTURE_BOLT if is_bolt else 0.6))
	if hp <= 0.001 and has_meta(&"lx_spare"): # the demo's hunt (demo_hunt.gd): it never falls, it takes the light
		hp = 0.01; (get_meta(&"lx_spare") as Callable).call(); _emit_enemy_hit(hit, HitResult.OPENED); return HitResult.OPENED
	if hp <= 0.001:
		opened_kill = state in [State.RECOVER, State.STAGGER, State.ROUTINE]
		_die(hit)
		return HitResult.KILLED
	if state == State.ROUTINE:
		_wake()
	elif state == State.RETURN:
		_rejoin()
	if phase == 1 and hp <= max_hp * 0.5 and state != State.STAGGER:
		_start_shift()
		_emit_enemy_hit(hit, HitResult.OPENED)
		return HitResult.OPENED
	if posture >= POSTURE_MAX and not is_breaking() and posture_immune_t <= 0.0 and state != State.NOTICE:
		_start_break()
		_emit_enemy_hit(hit, HitResult.OPENED)
		return HitResult.OPENED
	_emit_enemy_hit(hit, HitResult.OPENED if heavy else HitResult.CHIPPED)
	return HitResult.OPENED if heavy else HitResult.CHIPPED


func _start_break() -> void:
	moves.call("abort", self)
	_release_token()
	state = State.STAGGER; mode = "break"; state_timer = BREAK_TIME; posture = POSTURE_MAX
	stats["breaks"] = int(stats["breaks"]) + 1
	LxDamageFx.boss_impact(pos, 0.12, 54.0, 64.0, 50.0, 1.2, 0.26)
	_emit_sfx("keeper_break"); _emit_sfx("keeper_break_bell")


func _start_shift() -> void:
	moves.call("abort", self)
	_release_token()
	state = State.STAGGER; mode = "shift"; state_timer = SHIFT_TIME; phase = 2
	lamps = 0; posture = 0.0; stats["phase2"] = true; (moves.get("snuff") as RefCounted).call("arm", self)
	YardScript.shift_push(self)
	LxDamageFx.boss_impact(pos, 0.14, 60.0, 70.0, 56.0, 1.25, 0.30)
	_emit_sfx("keeper_phase")
	_scream(true)


## The dread beat (R2.2): dead air, the vignette closes in, the head turns, it glides back, the eye ignites, it screams.
func _wake() -> void:
	moves.call("abort", self)
	_release_token()
	dread_len = DREAD_TIME
	state = State.NOTICE; state_timer = dread_len; anim_t = 0.0; mode = ""
	boss_id = NAME_KEY
	alert_t = 0.0; eye_lit_t = -1.0; _screamed = false
	stats["wake_t"] = float(stats["clock"])
	_emit_sfx("keeper_dread_enter")
	DreadScript.music_cut()
	music_on = true
	_ensure_dread()


func _ensure_dread() -> void:
	if _dread == null or not is_instance_valid(_dread):
		_dread = DreadScript.attach(self)


func _scream(p2: bool) -> void:
	_screamed = true; scream_t = 0.0
	_emit_sfx("keeper_scream")
	if Lx.events != null: Lx.events.shake_requested.emit(0.05 if LxHudFx.flash_reduced() else 0.10)
	DreadScript.music_cue(p2)
	music_on = true


## Wick walked back into the yard while it went home: no second beat, straight back to the fight and its music.
func _rejoin() -> void:
	boss_id = NAME_KEY
	if not music_on or (Lx.audio != null and not str(Lx.audio.get("current_track_group")).begins_with("keeper_dread")):
		DreadScript.music_cue(phase >= 2)
		music_on = true
	_ensure_dread()
	_enter_ready(0.3)


func _stand_down_music() -> void:
	if music_on:
		music_on = false
		DreadScript.music_restore()


func _die(hit: Object) -> void:
	moves.call("abort", self)
	DeathScript.begin(self) # burst, hit-stop and slow-mo, the cracked toll, dead air (its music comes back in tick)
	super._die(hit)
	death_t = 0.0
	dread_level = 0.0
	set_process(true)


func _process(dt: float) -> void:
	if state != State.DEAD:
		set_process(false)
		return
	death_t += dt
	DeathScript.tick(self)
	dread_shown = move_toward(dread_shown, 0.0, dt * 0.9)
	queue_redraw()
	if death_t > DEATH_SHOW + 2.0:
		set_process(false)


# ---- the brain --------------------------------------------------------------------------------------------

func _step_brain(dt: float) -> void:
	moving = false
	_since_hit += dt
	ward_flash_t = maxf(0.0, ward_flash_t - dt)
	line_bump_t = maxf(0.0, line_bump_t - dt)
	posture_immune_t = maxf(0.0, posture_immune_t - dt)
	stats["clock"] = float(stats["clock"]) + dt
	if scream_t >= 0.0: scream_t += dt
	if eye_lit_t >= 0.0: eye_lit_t += dt
	if _first_tick:
		_first_tick = false
		YardScript.first_tick(self)
	_sample_wick(dt)
	YardScript.enforce_line(self)
	_tick_passives(dt)
	moves.call("tick_fx", self, dt)
	var wp: Vector2 = _get_wick_pos()
	if killed_wick:
		dread_level = 0.8
		return
	match state:
		State.ROUTINE:
			_step_dormant(dt, wp)
		State.NOTICE:
			if _check_give_up(dt): return
			_step_dread(dt, wp)
		State.POSITION, State.WAIT_TOKEN:
			_step_ready(dt, wp)
		State.TELL, State.COMMIT, State.RECOVER:
			if _check_give_up(dt): return
			moves.call("step", self, dt)
		State.STAGGER:
			if _check_give_up(dt): return
			state_timer -= dt
			if state_timer <= 0.0:
				if mode == "break":
					posture = 0.0; posture_immune_t = BREAK_IMMUNE
				mode = ""
				_enter_ready(POST_GAP[1 if phase >= 2 else 0])
		State.RETURN:
			_step_return(dt, wp)
	clamp_territory()


func _sample_wick(dt: float) -> void:
	var bdy: float = pos.y - _get_real_wick_pos().y
	bar_top = true if bdy > 20.0 else (false if bdy < 12.0 else bar_top) # its feet and rings low on screen, its crown clear of the top bar
	var w: LxWick = real_wick()
	var burst: bool = false
	if w != null:
		burst = w.is_dashing() or w.is_zipping() or w.bounce_t > 0.0 # a blocked dash ends in its bounce
	elif world_ctx != null and is_instance_valid(world_ctx) and world_ctx.has_method("get_last_wick_move"):
		burst = str(world_ctx.call("get_last_wick_move")) in ["dash", "zip"]
	_burst_age += dt
	if _was_burst and not burst:
		_burst_age = 0.0; _burst_pos = _get_wick_pos()
		_burst_ready = state == State.POSITION or state == State.WAIT_TOKEN
	_was_burst = burst


func _tick_passives(dt: float) -> void:
	_lamp_t += dt
	if lamps > 0 and _lamp_t >= LAMP_DECAY:
		lamps -= 1; _lamp_t = 0.0
	if _since_hit >= POSTURE_DECAY_DELAY and not is_breaking():
		posture = maxf(0.0, posture - POSTURE_DECAY * dt)
	var awake: bool = state != State.ROUTINE and state != State.RETURN and state != State.DEAD
	dread_level = (clampf((dread_len - state_timer) / DREAD_RAMP, 0.0, 1.0) if state == State.NOTICE else 0.65) if awake else 0.0
	dread_shown = move_toward(dread_shown, dread_level, dt * (2.2 if dread_level > dread_shown else 0.9))


func _step_dread(dt: float, wp: Vector2) -> void:
	var el: float = dread_len - state_timer
	var to_w: Vector2 = wp - pos
	_turn_toward(to_w.angle(), DREAD_TURN.y if eye_lit_t >= 0.0 else DREAD_TURN.x, dt)
	if el >= DREAD_GLIDE.x and el < DREAD_GLIDE.y and to_w.length() < GLIDE_MIN_D:
		_move_step(_glide_dir(to_w) * GLIDE_SPEED * dt, false) # away, without a step: wrong
		clamp_territory()
	if eye_lit_t < 0.0 and el >= DREAD_EYE_S:
		eye_lit_t = 0.0
	if not _screamed and el >= DREAD_SCREAM_S:
		_scream(phase >= 2)
	state_timer -= dt
	if state_timer > 0.0:
		return
	# No idle: the first attack (whirl close, slam at mid range, leap from afar) starts at once.
	if wick_in_territory(YARD_EDGE) and _is_on_screen() and _claim_token():
		var pick: String = str(moves.call("opening", to_w.length()))
		moves.call("begin", self, pick)
		_count_attack(pick)
	else:
		_enter_ready(0.0)


## Away from Wick but mostly sideways: the screen is wide and the Keeper tall, so its head and eye stay in view
## (in bell_yard the camera sits on Wick at the room's bottom edge; straight back would lift the head off screen).
func _glide_dir(to_w: Vector2) -> Vector2:
	var sx: float = -signf(to_w.x)
	if absf(to_w.x) < 2.0:
		sx = 1.0 if (territory.end.x - pos.x) > (pos.x - territory.position.x) else -1.0
	var dy: float = clampf(-to_w.y / maxf(to_w.length(), 1.0), -0.15, 0.15)
	return Vector2(sx, dy).normalized()


func _step_dormant(dt: float, wp: Vector2) -> void:
	if pos.distance_to(home) > 1.5:
		walk_to(home, RETURN_SPEED, dt)
	var d: float = wp.distance_to(pos)
	if _has_player() and d <= WATCH_R:
		var want: float = (wp - pos).angle()
		var lim: float = clampf(angle_difference(home_facing, want), -GAZE_CLAMP, GAZE_CLAMP)
		_turn_toward(home_facing + lim, GAZE_TURN, dt)
		gaze_lit = clampf(1.0 - (d - 64.0) / 56.0, 0.0, 1.0)
	elif d >= WATCH_LOSE_R or not _has_player():
		_turn_toward(home_facing, GAZE_TURN, dt)
		gaze_lit = maxf(0.0, gaze_lit - dt)
	_idle_t += dt
	if _idle_t >= IDLE_TOLL:
		_idle_t = 0.0
		if _is_on_screen(): _emit_sfx("keeper_idle")
	if _has_player() and watch.has_point(_get_real_wick_pos()):
		_wake()


func _enter_ready(gap: float) -> void:
	state = State.POSITION
	cooldown = maxf(cooldown, gap)


func _check_give_up(dt: float) -> bool:
	if wick_in_territory(YARD_EDGE):
		_out_t = 0.0
		return false
	_out_t += dt
	if _out_t < GIVE_UP_TIME:
		return false
	moves.call("abort", self)
	_release_token()
	state = State.RETURN; _out_t = 0.0
	boss_id = "" # lets the room's exits open as soon as it gives up (no arena lock on a yard guard)
	stats["returns"] = int(stats["returns"]) + 1
	_stand_down_music()
	return true


## READY: turn to Wick and stalk straight at him (the one enemy that chases, inside its yard only), then charge.
func _step_ready(dt: float, wp: Vector2) -> void:
	if _check_give_up(dt):
		return
	var to_w: Vector2 = wp - pos
	var dist: float = to_w.length()
	_turn_toward(to_w.angle(), turn_rate(), dt)
	var holder_other: bool = director != null and director.token_holder != null and director.token_holder != self
	state = State.WAIT_TOKEN if holder_other else State.POSITION
	var in_yard: bool = wick_in_territory(YARD_EDGE)
	if in_yard and not holder_other and _is_on_screen():
		var pick: String = _select(dist)
		if not pick.is_empty() and _claim_token():
			moves.call("begin", self, pick)
			_count_attack(pick)
			return
	if in_yard and dist > STALK_STOP:
		walk_to(wp, FOOTING[1 if phase >= 2 else 0], dt)


## Deterministic selection (moves.select, R3.2). Returns "" while it should only stalk.
func _select(dist: float) -> String:
	var counter_ok: bool = _burst_age <= 0.25 and _burst_ready and _burst_pos.distance_to(pos) <= 60.0
	var pick: String = str(moves.call("select", self, dist, counter_ok))
	if pick == "toll": _burst_ready = false
	return pick


func _count_attack(pick: String) -> void:
	var a: Dictionary = stats["attacks"] as Dictionary
	a[pick] = int(a.get(pick, 0)) + 1
	if pick == "toll": stats["tolls"] = int(stats["tolls"]) + 1


func after_attack() -> void:
	_release_token()
	_enter_ready(POST_GAP[1 if phase >= 2 else 0])


func _step_return(dt: float, _wp: Vector2) -> void:
	if watch.has_point(_get_real_wick_pos()) and _has_player():
		_rejoin()
		return
	if pos.distance_to(home) > 1.5:
		walk_to(home, RETURN_SPEED, dt)
		_turn_toward((home - pos).angle(), TURN_READY[0], dt)
		return
	_turn_toward(home_facing, TURN_READY[0], dt)
	hp = minf(max_hp, hp + REGEN_RATE * dt)
	if hp >= max_hp - 0.001:
		hp = max_hp
		_reset_combat()
		boss_id = ""
		state = State.ROUTINE; anim_t = 0.0


func debug_state() -> Dictionary:
	var d: Dictionary = super.debug_state()
	d["attack_id"] = str(moves.get("atk")) if moves != null else ""
	d["posture"] = posture
	d["hunger"] = lamps
	d["phase"] = phase
	d["ward_deg"] = rad_to_deg(ward_half())
	d["mode"] = mode
	d["boss_id"] = boss_id
	return d


func _draw() -> void:
	draw_count += 1
	DrawScript.draw_keeper(self)
