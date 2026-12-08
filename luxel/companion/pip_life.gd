class_name LxPipLife
extends RefCounted
## Pip as a companion in the Bell Isle demo, beyond the stuck-player hints (LxPipGuide). Wordless throughout.
## Help (off in HARD MODE, like the hints):
##   warn     an enemy near Wick starts its tell: a coral ring closes on it, Pip darts that way (a yelp when far).
##   opening  an enemy near Wick recovers or staggers: a gold ring opens round it ("now"); a lamp butler that turns
##            to a thrown lantern (or is dazzled by the Dawn bell) gets a gold ring on his back (double damage from behind).
##   lead     the current hint step has `lead`: Pip flies a little ahead of Wick along the way to it.
##   moments  a room's own `moments` (luxel/companion/pip_rooms/README.md): notice, look, dance, perch, hide, fear, cheer.
##   thief    the lantern is stolen: Pip flies at the thief.
## Company (always on): hugs Wick when he is hurt or on his last heart, comforts him after a respawn, cheers each step
## forward (a hint step done, a beacon, a boss, a seal, an ember piece), glows brighter while the lantern is out of his hand,
## rests above his head when he stands still a long time.

const WARN_R: float = 190.0
const WARN_GAP: float = 0.9
const OPEN_GAP: float = 1.4
const LEAD_DIST: float = 34.0
const LEAD_MIN: float = 72.0
const LEAD_REPATH: float = 0.5
const REST_IDLE_S: float = 22.0
const MOMENT_EVAL: float = 0.4
const FLY_SPEED: float = 96.0
const ACT_LEASH: float = 150.0
const CHEER_GAP: float = 5.0
const NO_TEACH: PackedStringArray = ["curfew_keeper"] # his call: nothing teaches the Keeper
const HELP_ACTS: PackedStringArray = ["notice", "look", "thief"]
const ACTS: PackedStringArray = ["notice", "look", "dance", "perch", "hide", "fear", "cheer"]

static var _fired: Dictionary = {} # "slot|room|moment" -> ticks ms when it last fired

var acting: bool = false
var act_kind: String = ""
var cheers: int = 0     # tests read these
var warns: int = 0
var openings: int = 0
var moments_fired: int = 0

var _bound: bool = false
var _pip: LxFireflyCompanion = null
var _region: String = ""
var _foe_st: Dictionary = {}
var _open_cd: Dictionary = {}
var _warn_cd: float = 0.0
var _cheer_cd: float = 0.0
var _cheer_q: float = 0.0
var _cheer_big: bool = false
var _hug_t: float = 0.0
var _hurt_cd: float = 0.0
var _dart: Vector2 = Vector2.ZERO
var _dart_t: float = 0.0
var _still_t: float = 0.0
var _resting: bool = false
var _lead_pt: Vector2 = Vector2.INF
var _lead_t: float = 0.0
var _moment_t: float = 0.0
var _moment_prev: Dictionary = {}
var _deaths: int = -1
var _comfort_q: bool = false
var _last_key: String = ""
var _thief: Object = null

# The act in progress (State.ACT with act_driver == self).
var _act: Dictionary = {}
var _path: PackedVector2Array = PackedVector2Array()
var _pi: int = 0
var _t: float = 0.0
var _fx: float = 0.0
var _hold: float = 0.0
var _at: bool = false
var _wait: float = 0.0


static func active() -> bool:
	return LxDemo.active()


static func helping() -> bool:
	return active() and LxPipHints.enabled()


func bind(pip: LxFireflyCompanion) -> void:
	if _bound or Lx.events == null:
		return
	_bound = true
	_pip = pip
	Lx.events.player_damaged.connect(_on_damaged)
	Lx.events.player_healed.connect(_on_healed)
	Lx.events.beacon_lit.connect(_on_big2.unbind(2))
	Lx.events.boss_defeated.connect(func(_b: String, _i: int) -> void: LxBossDeathBeat.after(_on_big2)) # D11 DEATHWAIT: cheers after the fall
	Lx.events.seal_broken.connect(_on_big2.unbind(2))
	Lx.events.ember_piece_collected.connect(_on_small.unbind(1))
	Lx.events.lantern_stolen.connect(_on_stolen)


func _on_damaged(_a: float, _p: Vector2, _k: Vector2, _s: String) -> void:
	if _pip != null and is_instance_valid(_pip):
		_on_hurt(_pip)


func _on_healed(_a: float) -> void:
	if active() and _hug_t <= 0.0 and _pip != null and is_instance_valid(_pip) and _pip.state != LxFireflyCompanion.State.ABSENT:
		_pip._spawn_sparks(_pip.pos, 4, "lime", 10.0, 24.0, 0.4)


func _on_big2() -> void: cheer(true)
func _on_small() -> void: cheer(false)
func _on_stolen(thief: Object, _p: Vector2) -> void: _thief = thief


func reset() -> void:
	acting = false; act_kind = ""; _act = {}; _foe_st.clear(); _open_cd.clear(); _moment_prev.clear()
	_lead_pt = Vector2.INF; _lead_t = 0.0; _moment_t = 0.0; _hug_t = 0.0; _dart_t = 0.0; _still_t = 0.0
	_resting = false; _cheer_q = 0.0; _thief = null; _last_key = ""


## Every frame while Pip is with Wick (any state): combat watch, the cheer and comfort queues.
func overlay(pip: LxFireflyCompanion, dt: float, wick: LxWick, world: Node) -> void:
	if not active() or wick == null or not is_instance_valid(wick) or world == null or not is_instance_valid(world):
		return
	var reg: String = LxPipHints.room_key()
	if reg != _region:
		_region = reg
		reset()
	_warn_cd = maxf(0.0, _warn_cd - dt); _cheer_cd = maxf(0.0, _cheer_cd - dt); _hurt_cd = maxf(0.0, _hurt_cd - dt)
	_hug_t = maxf(0.0, _hug_t - dt); _dart_t = maxf(0.0, _dart_t - dt); _cheer_q = maxf(0.0, _cheer_q - dt)
	for k: Variant in _open_cd.keys():
		_open_cd[k] = float(_open_cd[k]) - dt
	if Lx.state != null:
		if _deaths >= 0 and Lx.state.deaths > _deaths:
			_comfort_q = true
		_deaths = Lx.state.deaths
	_watch_progress(pip)
	if helping() and not wick.dead:
		_watch_foes(pip, wick, world)


## Before the hints: comfort after a respawn, the lantern thief. True when an act started.
func first(pip: LxFireflyCompanion, wick: LxWick, world: Node, busy: bool) -> bool:
	if not active() or busy or wick.dead:
		return false
	if _comfort_q:
		_comfort_q = false
		return _start(pip, wick, world, {"do": "comfort"})
	if _thief != null and is_instance_valid(_thief) and helping() and wick.lantern != null and wick.lantern.state != LxLantern.State.IN_HAND:
		var th: Object = _thief
		_thief = null
		return _start(pip, wick, world, {"do": "thief", "foe": th})
	_thief = null
	return false


## Pip following Wick (no hint act running). True when this positioned Pip or started an act.
func follow(pip: LxFireflyCompanion, dt: float, wick: LxWick, world: Node, busy: bool, in_combat: bool) -> bool:
	if not active():
		return false
	in_combat = in_combat and _engaged(wick, world)
	var calm: bool = not busy and not in_combat
	if _cheer_q > 0.0 and calm:
		_cheer_q = 0.0
		return _start(pip, wick, world, {"do": "cheer", "big": _cheer_big})
	if not busy and _moments(pip, dt, wick, world, in_combat):
		return true
	# Close to Wick: hurt, last heart, or the lantern out of his hand in a fight.
	var last_heart: bool = Lx.state != null and Lx.state.hearts <= 1.0
	if _hug_t > 0.0 or (in_combat and last_heart):
		var side: Vector2 = Vector2(-9.0, -12.0) + (_dart * 10.0 if _dart_t > 0.0 else Vector2.ZERO)
		pip.pos = pip.pos.lerp(wick.global_position + side, clampf(dt * 10.0, 0.0, 1.0))
		pip.vel = (pip.pos - pip.prev_pos) / maxf(dt, 0.0001)
		return true
	if _dart_t > 0.0:
		pip.pos += _dart * 70.0 * dt
		return false
	# Leading the way (a hint step with `lead`).
	if calm and helping() and bool(pip.guide.hint.get("lead", false)):
		_lead_t -= dt
		if _lead_t <= 0.0:
			_lead_t = LEAD_REPATH
			_lead_pt = _lead_point(world, wick, pip.guide.hint.get("pos", wick.global_position) as Vector2, str(pip.guide.hint.get("id", "")))
		if _lead_pt.is_finite():
			# A steady glide with a small bob (the wandering hover would drift into walls beside the way).
			var bob: Vector2 = Vector2(sin(pip._anim_t * 2.1) * 3.0, cos(pip._anim_t * 2.7) * 2.0 - 4.0)
			pip.pos = pip.pos.lerp(_lead_pt + bob, clampf(dt * 4.0, 0.0, 1.0))
			pip.vel = (pip.pos - pip.prev_pos) / maxf(dt, 0.0001)
			if fmod(pip._anim_t, 2.4) < dt:
				pip._spawn_ring(_lead_pt, 2.0, 9.0, 0.5, "gold", 1.0)
			return true
	# Resting above his head when he stands still a long time.
	_still_t = _still_t + dt if (wick.velocity.length_squared() < 4.0 and calm) else 0.0
	if _still_t >= REST_IDLE_S:
		if not _resting:
			_resting = true
			pip._spawn_ring(wick.global_position + Vector2(0.0, -17.0), 2.0, 9.0, 0.6, "lime", 1.0)
		pip.pos = pip.pos.lerp(wick.global_position + Vector2(1.0, -17.0 + sin(pip._anim_t * 1.6) * 0.6), clampf(dt * 3.0, 0.0, 1.0))
		pip.vel = (pip.pos - pip.prev_pos) / maxf(dt, 0.0001)
		return true
	if _resting:
		_resting = false
		pip._emit_sfx("pip_chirp", pip.pos, false)
	return false


## The cheer queue: a step forward. Drawn once Wick is clear of fights.
func cheer(big: bool) -> void:
	if not active() or _cheer_cd > 0.0:
		return
	_cheer_cd = CHEER_GAP
	_cheer_q = 6.0
	_cheer_big = big


func light(pip: LxFireflyCompanion) -> Vector4:
	if not active():
		return Vector4.ZERO
	if acting and _at:
		return Vector4(pip.pos.x, pip.pos.y - 3.0, 36.0, 0.55)
	var w: LxWick = pip._owner_wick
	if w != null and is_instance_valid(w) and w.lantern != null and w.lantern.state != LxLantern.State.IN_HAND:
		return Vector4(pip.pos.x, pip.pos.y - 3.0, 44.0, 0.6) # the lantern is out: Pip lights Wick's way
	return Vector4(pip.pos.x, pip.pos.y - 3.0, 32.0, 0.48)


# ---- watching ----

func _on_hurt(pip: LxFireflyCompanion) -> void:
	if not active() or pip.state == LxFireflyCompanion.State.ABSENT:
		return
	_hug_t = 1.6
	_still_t = 0.0
	if _hurt_cd <= 0.0:
		_hurt_cd = 1.0
		pip._emit_sfx("pip_yelp", pip.pos, false)
		pip._spawn_sparks(pip.pos, 5, "cream", 14.0, 34.0, 0.35)


## A hint step done (the room's next step, or the last one) is a step forward: cheer it.
func _watch_progress(pip: LxFireflyCompanion) -> void:
	var k: String = pip.guide.last_key
	if k == _last_key:
		return
	var before: String = _last_key
	_last_key = k
	if before.is_empty() or not before.begins_with(_region + "/"):
		return
	if k.is_empty() or _step_index(k) > _step_index(before):
		cheer(false)


func _step_index(key: String) -> int:
	var sid: String = key.substr(key.find("/") + 1)
	var steps: Array = LxPipHints.room_spec(_region).get("steps", []) as Array
	for i: int in steps.size():
		if steps[i] is Dictionary and str((steps[i] as Dictionary).get("id", "")) == sid:
			return i
	return -1


func _watch_foes(pip: LxFireflyCompanion, wick: LxWick, world: Node) -> void:
	var wp: Vector2 = wick.global_position
	for e_v: Variant in wick.world_get_enemies(world):
		if not is_instance_valid(e_v) or not (e_v is LxEnemyBrain):
			continue
		var e: LxEnemyBrain = e_v as LxEnemyBrain
		if not wick.is_entity_alive(e) or NO_TEACH.has(str(e.get("kind"))) or (e is CanvasItem and not (e as CanvasItem).visible):
			continue
		var id: int = e.get_instance_id()
		var boss: bool = e is LxBossBase
		var bst: int = (e as LxBossBase).boss_state if boss else e.state
		var tell: bool = bst == (LxBossBase.BossState.TELL if boss else LxEnemyBrain.State.TELL)
		var open: bool = bst in ([LxBossBase.BossState.RECOVER, LxBossBase.BossState.STAGGER] if boss else [LxEnemyBrain.State.RECOVER, LxEnemyBrain.State.STAGGER])
		# A foe may say when it is really open: its own `pip_open()`; the Chandelier's heart; the Valet's key.
		for rule: String in ["pip_open", "heart_open", "is_key_exposed"]:
			if e.has_method(rule):
				open = bool(e.call(rule))
				break
		var st: int = (100 if boss else 0) + bst + (1000 if open else 0)
		if e.has_method("_is_lured"):
			_watch_back(pip, wick, e, id)
		var prev: int = int(_foe_st.get(id, -1))
		_foe_st[id] = st
		if prev == st or prev < 0:
			continue
		var ep: Vector2 = wick.get_entity_pos(e)
		var d: float = ep.distance_to(wp)
		if tell and d <= WARN_R and _warn_cd <= 0.0:
			_warn_cd = WARN_GAP
			warns += 1
			var dir: Vector2 = (ep - pip.pos).normalized() if ep.distance_to(pip.pos) > 1.0 else Vector2.RIGHT
			for i: int in 3:
				pip._sparks.append({"pos": pip.pos + dir * float(4 + i * 5), "vel": dir * 30.0, "age": 0.0, "life": 0.35, "col": "coral"})
			_dart = dir; _dart_t = 0.22
			if d > 100.0:
				pip._emit_sfx("pip_yelp", pip.pos, false)
		elif open and d <= WARN_R * 1.1 and float(_open_cd.get(id, 0.0)) <= 0.0:
			_open_cd[id] = OPEN_GAP
			openings += 1
			_cheer_toward(pip, ep) # the foe's gold mark at its feet shows the opening; Pip's own sparks point at it


## A lamp butler that turns to inspect a thrown lantern (or stands dazzled by the Dawn bell) shows his back: double damage
## from behind. A gold ring on his back each time it opens, while Wick is near.
func _watch_back(pip: LxFireflyCompanion, wick: LxWick, e: LxEnemyBrain, id: int) -> void:
	var open: bool = bool(e.call("_is_lured")) or float(e.get("dusk_frozen_t") if e.get("dusk_frozen_t") != null else 0.0) > 0.0
	var key: String = "back%d" % id
	var was: bool = bool(_foe_st.get(key, false))
	_foe_st[key] = open
	if not open or was or e.state in [LxEnemyBrain.State.TELL, LxEnemyBrain.State.COMMIT]:
		return
	var ep: Vector2 = wick.get_entity_pos(e)
	if ep.distance_to(wick.global_position) > WARN_R * 1.1:
		return
	openings += 1
	var back: Vector2 = ep - Vector2.from_angle(e.facing) * 9.0
	_cheer_toward(pip, back)


## Pip's "now!": a short spray of gold sparks from Pip toward the opening (no ring on the foe: one mark per threat).
func _cheer_toward(pip: LxFireflyCompanion, at: Vector2) -> void:
	var dir: Vector2 = (at - pip.pos).normalized() if at.distance_to(pip.pos) > 1.0 else Vector2.RIGHT
	for i: int in 3:
		pip._sparks.append({"pos": pip.pos + dir * float(3 + i * 4), "vel": dir * 34.0, "age": 0.0, "life": 0.3, "col": "gold" if i % 2 == 0 else "cream"})


## A real fight near Wick: a foe within 118 px that is doing something (not on its round, asleep or walking home).
## Sleeping guardians, posted sentries and a dormant Keeper don't stop Pip's moments and cheers.
func _engaged(wick: LxWick, world: Node) -> bool:
	if world != null and world.has_method("is_arena_locked") and bool(world.call("is_arena_locked")):
		return true
	for e_v: Variant in wick.world_get_enemies(world):
		if not is_instance_valid(e_v) or not (e_v is Object) or not wick.is_entity_alive(e_v as Object):
			continue
		if wick.get_entity_pos(e_v as Object).distance_to(wick.global_position) > 118.0:
			continue
		if not (e_v is LxEnemyBrain):
			return true
		var b: LxEnemyBrain = e_v as LxEnemyBrain
		if b is LxBossBase:
			if (b as LxBossBase).boss_state != LxBossBase.BossState.IDLE: return true
		elif not b.state in [LxEnemyBrain.State.ROUTINE, LxEnemyBrain.State.RETURN]:
			return true
	return false


func _lead_point(world: Node, wick: LxWick, goal: Vector2, skip: String) -> Vector2:
	var from: Vector2 = wick.global_position + Vector2(0.0, -8.0)
	if from.distance_to(goal) < LEAD_MIN:
		return Vector2.INF
	var path: PackedVector2Array = LxPipHints.flight_path(world, from, goal, skip, 2500)
	if path.is_empty():
		return Vector2.INF
	var left: float = LEAD_DIST
	var last: Vector2 = from
	for p: Vector2 in path:
		var seg: float = last.distance_to(p)
		if seg >= left:
			return last + (p - last) / seg * left
		left -= seg
		last = p
	return last


# ---- moments (room data) ----

## Out of a fight every moment can fire; with a foe close only `fear`, `hide` and moments marked `fight`.
func _moments(pip: LxFireflyCompanion, dt: float, wick: LxWick, world: Node, in_combat: bool) -> bool:
	_moment_t -= dt
	var all: bool = _moment_t <= 0.0 # hide and fear are checked every frame (a butler's catch takes 0.3 s)
	if all:
		_moment_t = MOMENT_EVAL
	var list: Array = LxPipHints.room_spec(_region).get("moments", []) as Array
	var now: int = Time.get_ticks_msec()
	var slot: String = str(Lx.state.slot_id) if Lx.state != null else ""
	for m_v: Variant in list:
		if not (m_v is Dictionary):
			continue
		var m: Dictionary = m_v as Dictionary
		var mid: String = str(m.get("id", ""))
		var doing: String = str(m.get("do", "notice"))
		if not all and not doing in ["fear", "hide"]:
			continue
		if (HELP_ACTS.has(doing) and not LxPipHints.enabled()) or (in_combat and not doing in ["fear", "hide"] and not bool(m.get("fight", false))):
			continue
		var on: bool = LxPipHints.cond(str(m.get("when", "true")), world, wick)
		var edge: Variant = m.get("edge", false)
		if str(edge) == "live" and not _moment_prev.has(mid):
			_moment_prev[mid] = on # a live edge: the state on entering the room is the baseline, not a change
			continue
		var was: bool = bool(_moment_prev.get(mid, false))
		_moment_prev[mid] = on
		if not on or ((edge is bool and bool(edge) or str(edge) == "live") and was):
			continue
		var fk: String = "%s|%s|%s" % [slot, _region, mid]
		if _fired.has(fk):
			if bool(m.get("once", true)) or now - int(_fired[fk]) < int(float(m.get("cooldown", 20.0)) * 1000.0):
				continue
		if m.has("near") and wick.global_position.distance_to(_target_pos(m, world, wick, wick.global_position)) > float(m["near"]):
			continue
		if _start(pip, wick, world, m):
			_fired[fk] = now
			moments_fired += 1
			return true
	return false


func _target_pos(m: Dictionary, world: Node, wick: LxWick, fallback: Vector2) -> Vector2:
	if m.has("foe") and is_instance_valid(m["foe"]) and m["foe"] is Object:
		return wick.get_entity_pos(m["foe"] as Object)
	if not m.has("target"):
		return fallback
	var t: Dictionary = LxPipHints.target_info(m["target"], world, wick)
	return fallback if t.is_empty() else t["pos"] as Vector2


# ---- acts ----

func _start(pip: LxFireflyCompanion, wick: LxWick, world: Node, m: Dictionary) -> bool:
	var doing: String = str(m.get("do", "notice"))
	var at: Vector2 = _target_pos(m, world, wick, Vector2.INF)
	if doing in ["notice", "dance", "perch", "thief"]:
		if not at.is_finite():
			return false
		_path = LxPipHints.flight_path(world, pip.pos, at, str(m.get("target", "")))
		if _path.is_empty():
			return false
	elif doing == "look":
		if not at.is_finite():
			return false
		var to: Vector2 = at - wick.global_position
		if to.length() < 8.0:
			return false
		pip._glance_dir = to.normalized()
		pip._glance_goal = pip._find_clear_glance_goal(world, wick.global_position + Vector2(0.0, -8.0), pip._glance_dir, minf(28.0, to.length() - 4.0))
		pip._glance_t = LxFireflyCompanion.GLANCE_HOLD_S; pip._glance_shimmered = false
		pip.state = LxFireflyCompanion.State.GLANCE
		return true
	_act = m.duplicate()
	_act["at"] = at
	act_kind = doing
	_pi = 0; _t = 0.0; _fx = 9.0; _at = false; _wait = 0.0
	_hold = float(m.get("hold", {"notice": 2.2, "dance": 2.4, "perch": 4.0, "thief": 1.6, "cheer": 1.5, "comfort": 1.6, "fear": 2.6, "hide": 2.6}.get(doing, 2.0)))
	if doing == "cheer" and bool(m.get("big", false)):
		_hold = 2.2
	acting = true
	pip.act_driver = self
	pip.state = LxFireflyCompanion.State.ACT
	match doing:
		"cheer":
			cheers += 1
			pip._emit_sfx("pip_happy", pip.pos, false)
		"comfort": pip._emit_sfx("pip_greet", pip.pos, false)
		"fear", "thief": pip._emit_sfx("pip_yelp", pip.pos, false)
		_: pip._emit_sfx("pip_curious", pip.pos, false)
	return true


func end(pip: LxFireflyCompanion) -> void:
	acting = false
	act_kind = ""
	if pip.act_driver == self:
		pip.act_driver = null
		pip.state = LxFireflyCompanion.State.FOLLOW
		pip._pick_next_hover_mode(false)


func drive_pip(pip: LxFireflyCompanion, dt: float, wick: LxWick) -> void:
	if wick.dead or pip._is_modal_open() or LxHudFx.is_ceremony_active():
		end(pip)
		return
	_t += dt
	_fx += dt
	var doing: String = act_kind
	var wp: Vector2 = wick.global_position
	var fred: bool = LxHudFx.flash_reduced()
	if _t > 14.0:
		end(pip)
		return
	if doing in ["notice", "dance", "perch", "thief"] and not _at:
		if doing == "thief" and is_instance_valid(_act.get("foe")) and _act.get("foe") is Object:
			_act["at"] = wick.get_entity_pos(_act["foe"] as Object)
			_path = PackedVector2Array([_act["at"] as Vector2])
			_pi = 0
		if _fly(pip, dt, wick):
			_at = true
			_fx = 9.0
		pip.vel = (pip.pos - pip.prev_pos) / maxf(dt, 0.0001)
		return
	var at: Vector2 = _act.get("at", wp) as Vector2
	match doing:
		"notice":
			pip.pos = pip.pos.lerp(at + Vector2(0.0, -7.0), clampf(dt * 5.0, 0.0, 1.0))
			if _fx > 0.6:
				_fx = 0.0
				pip._spawn_ring(at, 3.0, 14.0, 0.6, "cream", 1.0)
				pip._spawn_sparks(at + Vector2(0.0, -4.0), 3, "gold", 8.0, 20.0, 0.5)
		"thief":
			if is_instance_valid(_act.get("foe")) and _act.get("foe") is Object:
				at = wick.get_entity_pos(_act["foe"] as Object)
			var jit: Vector2 = Vector2.ZERO if fred else Vector2(sin(_t * 40.0), cos(_t * 33.0)) * 2.0
			pip.pos = pip.pos.lerp(at + Vector2(0.0, -10.0) + jit, clampf(dt * 8.0, 0.0, 1.0))
			if _fx > 0.4:
				_fx = 0.0
				pip._spawn_ring(at, 16.0, 3.0, 0.4, "coral", 2.0)
		"dance":
			var a: float = _t * 6.0
			pip.pos = pip.pos.lerp(at + Vector2(cos(a) * 12.0, sin(a) * 7.0 - 8.0), clampf(dt * 9.0, 0.0, 1.0))
			if _fx > 0.25:
				_fx = 0.0
				pip._sparks.append({"pos": pip.pos, "vel": Vector2(0.0, -10.0), "age": 0.0, "life": 0.6, "col": str(_act.get("col", "gold"))})
		"perch":
			pip.pos = pip.pos.lerp(at + Vector2(0.0, -6.0), clampf(dt * 5.0, 0.0, 1.0))
			if _fx > 1.4:
				_fx = 0.0
				pip._spawn_ring(at + Vector2(0.0, -6.0), 2.0, 10.0, 0.7, "lime", 1.0)
		"cheer", "comfort":
			var big: bool = bool(_act.get("big", false))
			var spin: float = _t * (9.0 if doing == "cheer" else 4.0)
			var rad: float = (16.0 if big else 13.0) if doing == "cheer" else 11.0
			pip.pos = pip.pos.lerp(wp + Vector2(cos(spin) * rad, sin(spin) * rad * 0.6 - 11.0), clampf(dt * 10.0, 0.0, 1.0))
			if _fx > (0.18 if doing == "cheer" else 0.5):
				_fx = 0.0
				if doing == "cheer":
					pip._sparks.append({"pos": pip.pos, "vel": Vector2(0.0, -14.0), "age": 0.0, "life": 0.5, "col": "gold"})
				else:
					pip._spawn_ring(wp + Vector2(0.0, -6.0), 3.0, 15.0, 0.6, "lime", 1.0)
		"fear", "hide":
			var away: Vector2 = (wp - at).normalized() if at.is_finite() and at.distance_to(wp) > 1.0 else Vector2(-1.0, 0.0)
			var jit2: Vector2 = Vector2.ZERO if (fred or doing == "hide") else Vector2(sin(_t * 61.0), cos(_t * 47.0)) * 1.2
			pip.pos = pip.pos.lerp(wp + away * 9.0 + Vector2(0.0, -9.0) + jit2, clampf(dt * 10.0, 0.0, 1.0))
			if doing == "fear" and _fx > 1.1:
				_fx = 0.0
				pip._spawn_sparks(pip.pos, 2, "dusk", 8.0, 18.0, 0.3)
	_hold -= dt
	if _hold <= 0.0:
		end(pip)
	pip.vel = (pip.pos - pip.prev_pos) / maxf(dt, 0.0001)


func _fly(pip: LxFireflyCompanion, dt: float, wick: LxWick) -> bool:
	if _pi >= _path.size():
		return true
	var goal: Vector2 = _path[_pi]
	var nxt: Vector2 = pip.pos.move_toward(goal, FLY_SPEED * dt)
	var wd: float = nxt.distance_to(wick.global_position)
	if wd > ACT_LEASH and wd > pip.pos.distance_to(wick.global_position):
		_wait += dt
		if _wait > 3.0:
			end(pip)
		return false
	_wait = 0.0
	pip.pos = nxt
	if pip.pos.distance_to(goal) < 1.5:
		_pi += 1
	return _pi >= _path.size()
