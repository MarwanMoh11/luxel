class_name LxFootmanBrain
extends LxEnemyBrain
## The Clockwork Valet's tin footman (1:manor_r5, D4J; design docs/fullgame/compete/work/D4J_VALET.md). A wind-up tin
## servant that rises on a floor hatch. It never attacks Wick (no attack token, no hearts): it tidies the lantern.
## - Routine: toddles in straight lines like a wind-up toy, turning at walls, the arena edge and open wells (the dial's
##   rings still carry it, and one carried into an open well is ground up).
## - A loose lantern (thrown and flying or lying, not on a hook, not jammed in a well) draws ONE footman (a claim on the
##   lantern): tell 0.45 s (Assist-scaled; its key whirrs, a pale dotted line to the lantern), then it marches straight
##   at it (90 px/s), picks it up and carries it to the Valet (56 px/s), who takes it, polishes it and serves it back.
##   The answer: zip first (the zip goes through anything between), recall it, or break the footman (it drops it).
## - HP 0.7 (two bolts); any heavy hit or a zip through it breaks it. Art: luxel/art/enemies/footman.json (ART_CONTRACT B);
##   until it lands, the base draw's box plus a few marks here.

const TELL_S: float = 0.45
const MARCH_SPEED: float = 90.0
const CARRY_SPEED: float = 56.0
const TODDLE_SPEED: float = 34.0
const PICK_R: float = 9.0
const DELIVER_R: float = 22.0
const CLAIM_META: StringName = &"lx_fm_claim"

enum Mode { TODDLE, WIND, MARCH } # its own beats: never the TELL/COMMIT states (it never attacks; the director counts those)

var mode: int = Mode.TODDLE
var mode_t: float = 0.0
var carrying_lantern: bool = false
var walk_dir: Vector2 = Vector2.RIGHT
var target_pos: Vector2 = Vector2.ZERO
var bow_t: float = 0.0
var rise_t: float = 0.0
var stats: Dictionary = {"marches": 0, "picks": 0, "deliveries": 0, "drops": 0}
var _stuck_t: float = 0.0
var _break_t: float = -1.0 # >= 0 once broken: the `break` pose plays out (0.42 s, its last frame held 0.4 s)
var _step_t: float = 0.0


func _init() -> void:
	kind = "footman"
	island_id = 1
	max_hp = 0.7
	hp = 0.7
	body_radius = 5.5
	routine_speed = TODDLE_SPEED
	leash_radius = 420.0
	notice_radius = 0.0
	tell_time = TELL_S
	recover_time = 0.6
	shard_drop = 1
	attack_damage = 0.0


func setup(spec: Dictionary, p_director: LxAttackDirector = null, p_world: Node = null) -> void:
	super.setup(spec, p_director, p_world)
	walk_dir = Vector2.from_angle(facing) if absf(facing) > 0.001 else Vector2.RIGHT
	carrying_lantern = false
	rise_t = float(spec.get("rise", 0.48))
	bow_t = 0.0


func wants_token() -> bool: return false


func _lantern() -> LxLantern:
	var w: LxWick = Lx.player as LxWick if (Lx.player is LxWick and is_instance_valid(Lx.player)) else null
	return w.lantern if (w != null and w.lantern != null and is_instance_valid(w.lantern)) else null


func _dial() -> LxWsDial:
	if world_ctx != null and is_instance_valid(world_ctx) and world_ctx.has_method("get_interactables"):
		for it_v: Variant in world_ctx.call("get_interactables") as Array:
			if it_v is LxWsDial:
				return it_v as LxWsDial
	return null


func _valet() -> LxBossBase:
	if world_ctx != null and is_instance_valid(world_ctx) and world_ctx.has_method("get_enemies"):
		for e_v: Variant in world_ctx.call("get_enemies") as Array:
			if e_v is LxBossBase and is_instance_valid(e_v) and (e_v as LxBossBase).kind == "clockwork_valet" and (e_v as LxBossBase).is_alive():
				return e_v as LxBossBase
	return null


## Loose: thrown (flying) or lying on the floor; not hooked, not lodged in a well, not in Wick's hand or another's.
static func lantern_loose(lan: LxLantern, dial: LxWsDial) -> bool:
	if lan == null or (lan.state != LxLantern.State.FLYING and lan.state != LxLantern.State.HANGING):
		return false
	if dial != null and (dial.is_jammed() or dial._on_hook(lan)):
		return false
	return true


func _claim_free(lan: LxLantern) -> bool:
	if not lan.has_meta(CLAIM_META):
		return true
	var cid: int = int(lan.get_meta(CLAIM_META))
	var o: Object = instance_from_id(cid)
	return cid == get_instance_id() or o == null or not is_instance_valid(o) or not (o as LxEnemyBrain).is_alive()


func _step_brain(dt: float) -> void:
	if rise_t > 0.0:
		rise_t -= dt # standing up out of its hatch
		return
	var lan: LxLantern = _lantern()
	var dial: LxWsDial = _dial()
	if state == State.RECOVER or state == State.STAGGER:
		state_timer -= dt
		if state_timer <= 0.0:
			state = State.ROUTINE
		return
	state = State.ROUTINE
	if bow_t > 0.0:
		bow_t -= dt
		return
	if carrying_lantern:
		_step_carry(dt, lan)
		return
	match mode:
		Mode.TODDLE:
			if lantern_loose(lan, dial) and _claim_free(lan) and _nearest_free(lan):
				lan.set_meta(CLAIM_META, get_instance_id())
				mode = Mode.WIND
				mode_t = TELL_S * _assist_tell_scale()
				last_tell_duration = mode_t
				target_pos = lan.pos
				stats["marches"] = int(stats["marches"]) + 1
				_emit_sfx("d4j_fm_wind")
				return
			_toddle(dt, dial)
		Mode.WIND:
			mode_t -= dt
			if not lantern_loose(lan, dial):
				_give_up(lan); return
			target_pos = lan.pos
			_turn_toward((target_pos - pos).angle(), 8.0, dt)
			if mode_t <= 0.0:
				mode = Mode.MARCH
		Mode.MARCH:
			if not lantern_loose(lan, dial):
				_give_up(lan); return
			target_pos = lan.pos
			var to: Vector2 = target_pos - pos
			facing = to.angle()
			_move_step(to.normalized() * minf(MARCH_SPEED * dt, to.length()), false)
			_step_t -= dt
			if _step_t <= 0.0:
				_step_t = 0.18; _emit_sfx("d4j_fm_step")
			if pos.distance_to(lan.pos) <= PICK_R:
				_pick(lan)


## Of the live footmen, only the nearest unclaimed one goes for it.
func _nearest_free(lan: LxLantern) -> bool:
	var me: float = pos.distance_to(lan.pos)
	if world_ctx != null and world_ctx.has_method("get_enemies"):
		for e_v: Variant in world_ctx.call("get_enemies") as Array:
			if e_v is LxFootmanBrain and e_v != self and is_instance_valid(e_v):
				var f: LxFootmanBrain = e_v as LxFootmanBrain
				if f.is_alive() and f.rise_t <= 0.0 and not f.carrying_lantern and f.mode == Mode.TODDLE and f.pos.distance_to(lan.pos) < me:
					return false
	return true


func _give_up(lan: LxLantern) -> void:
	if lan != null and lan.has_meta(CLAIM_META) and int(lan.get_meta(CLAIM_META)) == get_instance_id():
		lan.remove_meta(CLAIM_META)
	mode = Mode.TODDLE


func _pick(lan: LxLantern) -> void:
	carrying_lantern = true
	lan.state = LxLantern.State.CARRIED
	lan.carrier = self
	lan.vel = Vector2.ZERO
	lan.hit_ids.clear()
	lan.pos = pos
	stats["picks"] = int(stats["picks"]) + 1
	mode = Mode.TODDLE
	_emit_sfx("d4j_fm_pick")


func _step_carry(dt: float, lan: LxLantern) -> void:
	if lan == null or lan.state != LxLantern.State.CARRIED or lan.carrier != self:
		carrying_lantern = false; _give_up(lan); return
	var v: LxBossBase = _valet()
	if v == null:
		_drop(); return
	var to: Vector2 = v.pos - pos
	facing = to.angle()
	if to.length() <= DELIVER_R + v.body_radius:
		carrying_lantern = false
		stats["deliveries"] = int(stats["deliveries"]) + 1
		if lan.has_meta(CLAIM_META): lan.remove_meta(CLAIM_META)
		v.call("receive_lantern", self)
		bow_t = 1.2
		return
	_move_step(to.normalized() * CARRY_SPEED * dt, false)
	_hold_lantern(lan)


## The lantern stands on its raised salver (ART_CONTRACT B `points.carry`), not at its feet: drawing only (lan.pos,
## which zips and hits read, stays at the footman).
func _hold_lantern(lan: LxLantern) -> void:
	var cp: Vector2 = Vector2(0.0, -28.0)
	if _sprite_sheet != null and _sprite_sheet.get("raw") is Dictionary:
		var pts: Variant = ((_sprite_sheet.get("raw") as Dictionary).get("points", {}) as Dictionary).get("carry")
		if pts is Array and (pts as Array).size() >= 2:
			cp = Vector2(float(pts[0]) - 16.0, float(pts[1]) - 31.0)
	lan.global_position = (pos + cp).round()


func _drop() -> void:
	if not carrying_lantern:
		return
	carrying_lantern = false
	stats["drops"] = int(stats["drops"]) + 1
	var lan: LxLantern = _lantern()
	if lan != null and lan.state == LxLantern.State.CARRIED and lan.carrier == self:
		if lan.has_meta(CLAIM_META): lan.remove_meta(CLAIM_META)
		lan.on_dropped(pos)


## A wind-up toy's walk: straight on until a wall, the arena edge or an open well is ahead, then a right-angle turn.
func _toddle(dt: float, dial: LxWsDial) -> void:
	var ahead: Vector2 = pos + walk_dir * 12.0
	var blocked: bool = false
	if dial != null and dial.well_at(ahead, 4.0, true) >= 0:
		blocked = true
	var v: LxBossBase = _valet()
	if v != null and v.get_arena_rect().has_area() and not v.get_arena_rect().grow(-10.0).has_point(ahead):
		blocked = true
	var before: Vector2 = pos
	if not blocked:
		_move_step(walk_dir * TODDLE_SPEED * dt, false)
		if pos.distance_to(before) < TODDLE_SPEED * dt * 0.3:
			_stuck_t += dt
			blocked = _stuck_t > 0.15
		else:
			_stuck_t = 0.0
	if blocked:
		_stuck_t = 0.0
		walk_dir = walk_dir.rotated(PI * 0.5 * (1.0 if _randf_range(0.0, 1.0) < 0.5 else -1.0))
	_turn_toward(walk_dir.angle(), 6.0, dt)


func take_hit(hit: LxHit) -> int:
	if state == State.DEAD or hit == null:
		return HitResult.GLANCED
	if hit.is_heavy():
		hp = 0.0 # tin: any heavy blow breaks it
	var res: int = super.take_hit(hit)
	if carrying_lantern:
		_drop()
	return res


func _die(hit: Object) -> void:
	_break_t = 0.0
	_drop()
	var lan: LxLantern = _lantern()
	if lan != null and lan.has_meta(CLAIM_META) and int(lan.get_meta(CLAIM_META)) == get_instance_id():
		lan.remove_meta(CLAIM_META)
	_emit_sfx("d4j_fm_break")
	super._die(hit)


func _body_color() -> Color: return PAL["dusk"] as Color


func _process(delta: float) -> void:
	if state == State.DEAD and _break_t >= 0.0 and _break_t < 0.9:
		_break_t += delta
		queue_redraw()


## The base draw picks the anim from the state; the toy walk, the march and the carry are named here.
func _draw() -> void:
	if state == State.DEAD:
		if not LxDeathFx.owns(kind) and _break_t >= 0.0 and _break_t < 0.82 and _sprite_sheet != null and _sprite_sheet.animations.has("break"): # D10: LxDeathFx draws it above the night
			_sprite_sheet.draw_actor(self, Vector2.ZERO, "break", Vector2.from_angle(facing), _break_t)
		return
	var want: String = "routine"
	if state == State.STAGGER or state == State.RECOVER: want = "hurt"
	elif rise_t > 0.0: want = "rise"
	elif carrying_lantern: want = "carry"
	elif mode == Mode.WIND: want = "tell"
	elif mode == Mode.MARCH: want = "march"
	elif state == State.ROUTINE and bow_t <= 0.0: want = "walk"
	if _sprite_sheet != null and _sprite_sheet.animations.has(want):
		set_meta(&"anim_override", want)
	elif has_meta(&"anim_override"):
		remove_meta(&"anim_override")
	super._draw()


func _draw_extra(off: Vector2) -> void:
	if state == State.DEAD:
		return
	var c: Vector2 = off.round()
	if _sprite_sheet == null:
		# placeholder until ART_CONTRACT B lands: the key in its back, turning; a pale face plate
		var back: Vector2 = -Vector2.from_angle(facing) * 6.0
		var spin: float = 0.0 if LxHudFx.flash_reduced() else _clock_s() * (14.0 if mode == Mode.WIND else 4.0)
		var kv: Vector2 = Vector2.from_angle(spin) * 3.0
		draw_line((c + back - kv).round(), (c + back + kv).round(), PAL["mauve"] as Color, 1.0)
		draw_rect(Rect2((c + Vector2.from_angle(facing) * 3.0 + Vector2(-1.0, -4.0)).round(), Vector2(2.0, 2.0)), PAL["cream"] as Color)
	if mode == Mode.WIND or mode == Mode.MARCH:
		# where it is going: a pale dotted line to the lantern (it never hurts Wick, so never a tell colour)
		var tl: Vector2 = target_pos - pos
		if tl.length() > 10.0:
			LxTellFx.dots(self, c + tl.normalized() * 6.0, c + tl, PAL["cream"] as Color, 0.75, 5.0, 0.0)


func _clock_s() -> float:
	return float(Time.get_ticks_msec()) / 1000.0


func debug_state() -> Dictionary:
	var d: Dictionary = super.debug_state()
	d["carrying"] = carrying_lantern
	d["stats"] = stats.duplicate()
	return d
