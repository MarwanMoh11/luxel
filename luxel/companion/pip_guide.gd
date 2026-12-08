class_name LxPipGuide
extends RefCounted
## Pip guides a stuck player, wordlessly (docs/fullgame/PLAYTEST_DEMO_1.md row 4). LxPipHints picks the object;
## this flies Pip there along a path that never crosses a wall, shows what to do with it, and comes back.
## Escalation per hint (the clock restarts whenever the hint changes, i.e. whenever the player makes progress):
##   LOOK_S   Pip glances toward it and back.
##   ACT_S    Pip flies there and shows it once: rings the bell, marks where to aim, sits on the hook, rolls the
##            object along its way, waits at the spot and flares at the right moment.
##   + REPEAT_S each time after: again, holding longer and chirping once the player is plainly stuck.
## A step with `intro` is shown once on its own, INTRO_S after it first comes up (the room's teaching beat).
## A death in the room jumps straight to the first showing. Pip never touches anything: no hint solves the room.

const LOOK_S: float = 8.0
const ACT_S: float = 16.0
const REPEAT_S: float = 18.0
const INTRO_S: float = 1.2  # a step with `intro`: shown once, this long after it first comes up (no waiting to be stuck)
const LEASH: float = 132.0
const SPEED: float = 82.0
const BOSS_SPEED: float = 140.0
const WAIT_LEASH_S: float = 6.0
const HOLD_S: float = 2.6
const DEEP_HOLD_S: float = 4.4
const REQUERY_S: float = 0.25

enum Phase { OUT, STAND, AT, TRAIL }
const STAND_S: float = 1.2

var hint: Dictionary = {}
var stuck: float = 0.0
var acts: int = 0
var looked: bool = false
var shows: int = 0          # total showings (tests read it)
var last_key: String = ""
static var _intros: Dictionary = {} # "slot|step key" -> already introduced this session

var _key: String = ""
var _eval_t: float = 0.0
var _next_act: float = ACT_S
var _was_dead: bool = false
var _deaths: int = -1
var _setbacks: int = -1
var _boss_hp: float = -1.0
var _region: String = ""

# The act in progress (State.ACT with act_driver == self).
var acting: bool = false
var _phase: int = Phase.OUT
var _path: PackedVector2Array = PackedVector2Array()
var _pi: int = 0
var _trail: Array[Vector2] = []
var _ti: int = 0
var _hold: float = 0.0
var _wait: float = 0.0
var _fx_t: float = 0.0
var _act_t: float = 0.0
var _requery: float = 0.0
var _hold_from: float = 0.0
var _leg2: bool = false


func reset() -> void:
	hint = {}; _key = ""; stuck = 0.0; acts = 0; looked = false; _next_act = ACT_S; acting = false
	_eval_t = 0.0; _boss_hp = -1.0


## Called every frame while Pip follows Wick. Returns true when it took Pip for an act (Pip's state is now ACT/GLANCE).
func tick(pip: LxFireflyCompanion, dt: float, wick: LxWick, world: Node, busy: bool) -> bool:
	if not LxPipHints.enabled() or world == null or not is_instance_valid(world) or LxCinematic.on(): # no hint marks in a cutscene
		reset()
		return false
	var reg: String = LxPipHints.room_key()
	if reg != _region:
		_region = reg
		reset()
		_deaths = -1
		_setbacks = -1
	_eval_t -= dt
	if _eval_t <= 0.0:
		_eval_t = 0.3
		hint = LxPipHints.current(world, wick)
		var k: String = str(hint.get("key", ""))
		if k != _key:
			_key = k
			last_key = k
			stuck = 0.0; acts = 0; looked = false; _next_act = ACT_S
			_boss_hp = -1.0
			var ik: String = "%s|%s" % [str(Lx.state.slot_id), k]
			if bool(hint.get("intro", false)) and not _intros.has(ik):
				_intros[ik] = true
				looked = true # straight to the showing, no glance first
				stuck = maxf(0.0, ACT_S * maxf(0.2, float(hint.get("pace", 1.0))) - INTRO_S)
	if hint.is_empty():
		return false
	var pace: float = maxf(0.2, float(hint.get("pace", 1.0)))
	# Progress inside a boss beat (its health dropping) buys the player more time.
	var foe: Variant = hint.get("foe", null)
	if is_instance_valid(foe) and foe is Object and (foe as Object).get("hp") is float: # validity first: a freed foe can't be `is`-tested
		var hp: float = float((foe as Object).get("hp"))
		if _boss_hp >= 0.0 and hp < _boss_hp - 0.01:
			stuck = minf(stuck, ACT_S * pace * 0.5)
		_boss_hp = hp
	var deaths: int = Lx.state.deaths
	var sb: int = LxPipHints.setbacks(world)
	if (wick.dead and not _was_dead) or (_deaths >= 0 and deaths > _deaths) or (_setbacks >= 0 and sb > _setbacks):
		stuck = maxf(stuck, ACT_S * pace - 4.0) # died here (or caught: the room's `setback`): show it soon after
	_setbacks = sb
	_was_dead = wick.dead
	_deaths = deaths
	if busy and not (bool(hint.get("boss", false)) and _only_card(pip, wick)):
		return false # a boss's beats show through its name card (the Valet's opening, the Chandelier's descent)
	stuck += dt
	if stuck >= _next_act * pace:
		_next_act = stuck / pace + REPEAT_S
		if _start_act(pip, wick, world):
			acts += 1
			return true
	elif not looked and not bool(hint.get("boss", false)) and stuck >= LOOK_S * pace:
		looked = true
		return _look(pip, wick, world)
	return false


## Busy only because of a title card (no menu, no cut scene, Wick alive).
func _only_card(pip: LxFireflyCompanion, wick: LxWick) -> bool:
	return not wick.dead and not pip._is_modal_open() and not (Lx.input != null and Lx.input.is_cinematic_hold())


func _look(pip: LxFireflyCompanion, wick: LxWick, world: Node) -> bool:
	var path: PackedVector2Array = LxPipHints.flight_path(world, wick.global_position + Vector2(0.0, -8.0), hint["pos"] as Vector2, str(hint.get("id", "")))
	if path.is_empty():
		return false
	var to: Vector2 = path[0] - wick.global_position
	if to.length() < 6.0:
		return false
	pip._glance_dir = to.normalized()
	pip._glance_goal = wick.global_position + Vector2(0.0, -8.0) + pip._glance_dir * minf(26.0, to.length() - 4.0)
	pip._glance_t = LxFireflyCompanion.GLANCE_HOLD_S
	pip._glance_shimmered = false
	pip.state = LxFireflyCompanion.State.GLANCE
	return true


func _start_act(pip: LxFireflyCompanion, wick: LxWick, world: Node) -> bool:
	var act: String = str(hint.get("act", "go"))
	var first: Vector2 = hint.get("from", hint["pos"]) as Vector2
	if act == "push" or act == "line":
		first = hint["pos"] as Vector2
	_path = LxPipHints.flight_path(world, pip.pos, first, str(hint.get("id", "")))
	if _path.is_empty():
		return false
	_trail.clear()
	if hint.has("via"):
		for v: Vector2 in (hint["via"] as Array[Vector2]):
			_trail.append(v)
	_pi = 0; _ti = 0; _phase = Phase.OUT; _wait = 0.0; _leg2 = false; _fx_t = 0.0; _act_t = 0.0; _requery = REQUERY_S
	_hold = DEEP_HOLD_S if acts >= 2 else HOLD_S
	acting = true
	shows += 1
	pip.act_driver = self
	pip.state = LxFireflyCompanion.State.ACT
	if acts >= 1 and not bool(hint.get("boss", false)):
		pip._emit_sfx("pip_curious", pip.pos, false)
	return true


func end(pip: LxFireflyCompanion) -> void:
	acting = false
	if pip.act_driver == self:
		pip.act_driver = null
		pip.state = LxFireflyCompanion.State.FOLLOW
		pip._pick_next_hover_mode(false)


## LxFireflyCompanion calls this every frame while it is ACT with act_driver == self.
func drive_pip(pip: LxFireflyCompanion, dt: float, wick: LxWick) -> void:
	var world: Node = pip._world_ctx
	if world == null or not is_instance_valid(world) or wick.dead or pip._is_modal_open() or (LxHudFx.is_ceremony_active() and not bool(hint.get("boss", false))):
		end(pip)
		return
	_act_t += dt
	_fx_t += dt
	_requery -= dt
	if _requery <= 0.0:
		_requery = REQUERY_S
		var h: Dictionary = LxPipHints.current(world, wick)
		if str(h.get("key", "")) != _key:
			end(pip) # the player moved on: nothing left to show
			return
		if bool(h.get("boss", false)) or str(h.get("act", "")) == "wait":
			hint = h
	if _act_t > 16.0:
		end(pip)
		return
	match _phase:
		Phase.OUT:
			if _fly_path(pip, dt, wick):
				var act: String = str(hint.get("act", ""))
				if hint.has("from") and act != "wait" and not _leg2:
					# Stand here first (where the shot / throw works from), then show the object itself.
					_phase = Phase.STAND
					_hold_from = STAND_S
				else:
					_phase = Phase.TRAIL if (act in ["push", "line"] and not _trail.is_empty()) else Phase.AT
				_fx_t = 9.0
				if not bool(hint.get("boss", false)):
					pip._emit_sfx("pip_chirp", pip.pos, false)
		Phase.STAND:
			pip.pos = pip.pos.lerp((hint.get("from", hint["pos"]) as Vector2) + Vector2(0.0, -2.0), clampf(dt * 6.0, 0.0, 1.0))
			if _fx_t > 0.5:
				_fx_t = 0.0
				pip._spawn_ring(hint.get("from", hint["pos"]) as Vector2, 2.0, 11.0, 0.5, "lime", 1.0)
			_hold_from -= dt
			if _hold_from <= 0.0:
				_path = LxPipHints.flight_path(pip._world_ctx, pip.pos, hint["pos"] as Vector2, str(hint.get("id", "")))
				if _path.is_empty():
					end(pip)
					return
				_pi = 0
				_leg2 = true # second leg: no stand again
				_phase = Phase.OUT
		Phase.TRAIL:
			_glide(pip, dt, _trail[_ti], SPEED * 0.55)
			if _fx_t > 0.12:
				_fx_t = 0.0
				pip._sparks.append({"pos": pip.pos + Vector2(0.0, -2.0), "vel": Vector2(0.0, -6.0), "age": 0.0, "life": 0.9, "col": "gold"})
			if pip.pos.distance_to(_trail[_ti]) < 2.0:
				_ti += 1
				if _ti >= _trail.size():
					_phase = Phase.AT
		Phase.AT:
			_show(pip, dt)
			_hold -= dt
			if _hold <= 0.0:
				end(pip)
	pip.vel = (pip.pos - pip.prev_pos) / maxf(dt, 0.0001)


## Follows the path; waits at the leash's end for Wick. True once at the end of it.
func _fly_path(pip: LxFireflyCompanion, dt: float, wick: LxWick) -> bool:
	if _pi >= _path.size():
		return true
	var goal: Vector2 = _path[_pi]
	if _pi == _path.size() - 1 and bool(hint.get("boss", false)):
		goal = hint.get("from", hint["pos"]) as Vector2
	var spd: float = BOSS_SPEED if bool(hint.get("boss", false)) else SPEED
	var nxt: Vector2 = pip.pos.move_toward(goal, spd * dt)
	if nxt.distance_to(wick.global_position) > LEASH and nxt.distance_to(wick.global_position) > pip.pos.distance_to(wick.global_position):
		_wait += dt
		pip.pos += Vector2(0.0, sin(_act_t * 5.0) * 0.25)
		if _fx_t > 0.8:
			_fx_t = 0.0
			pip._spawn_ring(pip.pos, 2.0, 12.0, 0.5, "lime", 1.0)
		if _wait > WAIT_LEASH_S:
			end(pip)
		return false
	_wait = 0.0
	pip.pos = nxt
	if pip.pos.distance_to(goal) < 1.5:
		_pi += 1
	return _pi >= _path.size()


func _glide(pip: LxFireflyCompanion, dt: float, goal: Vector2, spd: float) -> void:
	pip.pos = pip.pos.move_toward(goal, spd * dt)


## What Pip does at the object. Every act is drawn only from Pip's own rings, sparks and pose.
func _show(pip: LxFireflyCompanion, dt: float) -> void:
	var act: String = str(hint.get("act", "go"))
	var at: Vector2 = hint["pos"] as Vector2
	var cue: bool = bool(hint.get("cue", true))
	var fred: bool = LxHudFx.flash_reduced()
	match act:
		"ring":
			# Pip knocks against the bell, three taps, ripples like a ring.
			var tap: float = fmod(_act_t * 2.4, 1.0)
			pip.pos = pip.pos.lerp(at + Vector2(-5.0 + tap * 5.0, -2.0), clampf(dt * 12.0, 0.0, 1.0))
			if _fx_t > 0.42:
				_fx_t = 0.0
				pip._spawn_ring(at, 3.0, 18.0, 0.5, "gold", 1.0)
				pip._spawn_sparks(at, 4, "cream", 20.0, 40.0, 0.3)
		"shoot":
			# Aim here: a ring closing in on the spot, like the reticle.
			pip.pos = pip.pos.lerp(at + Vector2(0.0, -6.0), clampf(dt * 6.0, 0.0, 1.0))
			if _fx_t > 0.55:
				_fx_t = 0.0
				pip._spawn_ring(at, 14.0, 2.0, 0.5, "cream", 1.0) # cream: coral is kept for danger
		"hang", "throw":
			# Pip hangs where the lantern goes, glowing like it.
			pip.pos = pip.pos.lerp(at + Vector2(0.0, -4.0), clampf(dt * 5.0, 0.0, 1.0))
			if _fx_t > 0.9:
				_fx_t = 0.0
				pip._spawn_ring(at, 4.0, 22.0, 0.8, "gold", 1.0)
		"recall":
			# Call the lantern back: Pip flies from where it lies to Wick, again and again, trailing gold.
			var w: LxWick = pip._owner_wick
			var home: Vector2 = (w.global_position + Vector2(0.0, -8.0)) if w != null and is_instance_valid(w) else at
			var u: float = fmod(_act_t * 0.7, 1.0)
			pip.pos = pip.pos.lerp(at.lerp(home, u * u) + Vector2(0.0, -5.0), clampf(dt * 10.0, 0.0, 1.0))
			if _fx_t > 0.1:
				_fx_t = 0.0
				pip._sparks.append({"pos": pip.pos, "vel": Vector2.ZERO, "age": 0.0, "life": 0.5, "col": "gold"})
			if u < 0.05 and _fx_t == 0.0:
				pip._spawn_ring(at, 3.0, 12.0, 0.4, "gold", 1.0)
		"stand":
			pip.pos = pip.pos.lerp(at + Vector2(0.0, -2.0), clampf(dt * 5.0, 0.0, 1.0))
			if _fx_t > 0.7:
				_fx_t = 0.0
				pip._spawn_ring(at, 3.0, 14.0, 0.6, "lime", 1.0)
		"wait":
			# Waits by the spot; flares only in the moment (the eye shut, the back open, the fork humming).
			var spot: Vector2 = at if cue else (hint.get("from", at + Vector2(0.0, -14.0)) as Vector2)
			pip.pos = pip.pos.lerp(spot + Vector2(0.0, -5.0), clampf(dt * (9.0 if cue else 4.0), 0.0, 1.0))
			if cue and _fx_t > (0.6 if fred else 0.45):
				_fx_t = 0.0
				pip._spawn_ring(at, 3.0, 16.0, 0.4, "gold", 1.0)
			if cue:
				_hold = maxf(_hold, 1.0) # stay through the moment
		"flee":
			# Terrified (the Curfew Keeper): trembling just outside its yard, a yelp now and then. The way out.
			var jit: Vector2 = Vector2.ZERO if fred else Vector2(sin(_act_t * 61.0), cos(_act_t * 47.0)) * 1.5
			pip.pos = pip.pos.lerp(at + Vector2(0.0, -6.0) + jit, clampf(dt * 10.0, 0.0, 1.0))
			if _fx_t > 1.2:
				_fx_t = 0.0
				pip._emit_sfx("pip_yelp", pip.pos, false)
				pip._spawn_sparks(pip.pos, 3, "dusk", 10.0, 24.0, 0.3)
			_hold = maxf(_hold, 1.0)
		_:
			# go: here. A slow ring from the object.
			pip.pos = pip.pos.lerp(at + Vector2(0.0, -7.0), clampf(dt * 5.0, 0.0, 1.0))
			if _fx_t > 0.7:
				_fx_t = 0.0
				pip._spawn_ring(at, 3.0, 16.0, 0.6, "gold", 1.0)


## Pip glows brighter while it shows something, so the object reads in the dark.
func light(pip: LxFireflyCompanion) -> Vector4:
	return Vector4(pip.pos.x, pip.pos.y - 3.0, 38.0 if _phase == Phase.AT else 30.0, 0.55)
