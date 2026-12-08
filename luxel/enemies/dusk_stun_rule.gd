class_name LxDuskStunRule
extends RefCounted
## The bell stun on a foe. Since D4C (Marwan, 2026-12-04: "the one for the light bell is the one that stuns them, and
## the Darkness Bell doesn't"; every foe is a creature of the dark that steals light) it is the light bell's (Dawn):
## the Island 1 rule calls it for a Dawn ring and never for a Dusk one. The file and class keep their D3 names (other
## sessions and checks call them); read "dusk" in the names as "the bell stun".
## The song stuns any foe it reaches at any moment (D3, 2026-12-03: "its intended to stun anytime"), mid-attack too: a
## rolling thornhog, a lunging eagle, a bounding firedog, a diving owl, a frog mid-swing. The stun cancels the attack in
## progress (the kinds check their hits only while committing, so the state change takes the hitbox away; kind flags
## that would resume it are cleared; the attack token goes back), the foe slides a few px to a stop and holds its pose,
## dazzled (LxDuskStun), and when the stun ends it thaws into a short recovery, never straight back into an attack (nor
## into a stagger's counter, e.g. the frog's).
## A foe going about its routine (patrol, sleep, walking home) only stands still while stunned: the stun doesn't wake
## or aggravate it. Bosses keep their own rules: a boss that answers the bell itself (on_ring) never gets here, and a
## boss reached by the generic stun only stands still (its attack machine is its own).
## The Pip thief (snatcher) keeps its sub-state machine: only the look and the stand-still apply.
## Durations stay the caller's (Island 1 rule: LIGHT_STUN_S).
## No bell lock (D4, Marwan 2026-12-04: no enemy stagger-locked): a stun is never refreshed or extended by another
## ring while it holds (the foe thaws when the first one would have ended), and after a thaw the foe gets GUARD_S
## before the next stun can take it (it is free to attack in between).

const THAW_RECOVER_S: float = 0.3 # the recovery the foe thaws into (the look's thaw is LxDuskStun.THAW_S)
const SLIDE_SPEED: float = 70.0 # a committed foe skids ~4 px to a stop (knock decays at 600 px/s^2)
## Kind flags that carry an attack across a state change; cleared so nothing resumes after the stun.
const ATTACK_FLAGS: Array[StringName] = [&"braking", &"_dodge_armed", &"lunge_attack", &"is_counter_attack", &"aim_locked"]
## Missiles a kind keeps in flight as part of its attack (the tick clock's thrown hands): they drop when it is stunned.
const ATTACK_SHOTS: Array[StringName] = [&"darts"]
const SKIP_KINDS: Array[String] = ["snatcher"]
const GUARD_S: float = 2.5 # after a thaw: no new stun for this long (LxEnemyBrain.dusk_guard_t)

const S := LxEnemyBrain.State


## Stuns `eb` for `secs` (its routine speed and cooldown are the caller's to hold and restore). Returns true when an
## attack in progress (a tell or a commit) was cancelled.
static func stun(eb: LxEnemyBrain, secs: float) -> bool:
	if eb == null or not is_instance_valid(eb) or eb.state == S.DEAD:
		return false
	if eb.has_meta(&"lx_dusk_stunned"):
		# rung again while it is held: never longer (the caller's clock runs on; keep() thaws it on the first one's end)
		var left0: float = float(eb.get_meta(&"lx_dusk_left", secs))
		eb.set_meta(&"lx_dusk_cut", float(eb.get_meta(&"lx_dusk_cut", 0.0)) + maxf(0.0, secs - left0))
		eb.set_meta(&"lx_dusk_left", secs)
		return false
	if eb.dusk_guard_t > 0.0:
		eb.set_meta(&"lx_dusk_refused", true) # just thawed: this ring doesn't take it (no look either, LxDuskStun.hold)
		return false
	if eb.has_meta(&"lx_dusk_refused"): eb.remove_meta(&"lx_dusk_refused")
	eb.cooldown = maxf(eb.cooldown, secs)
	var cancelled: bool = false
	var engaged: bool = eb.state in [S.NOTICE, S.POSITION, S.WAIT_TOKEN, S.TELL, S.COMMIT, S.RECOVER, S.STAGGER]
	var boss: bool = eb.is_boss or not eb.boss_id.is_empty()
	if engaged and not boss and not SKIP_KINDS.has(eb.kind):
		cancelled = eb.state in [S.TELL, S.COMMIT]
		if eb.state == S.COMMIT:
			# stopped dead mid-attack: a short skid, a scuffed wake, a beat of hit-stop and a flash of light
			eb.knock = Vector2.from_angle(eb.facing) * SLIDE_SPEED
			eb.set_meta(&"lx_dusk_skid", Vector2.from_angle(eb.facing))
			eb.call("_emit_sfx", "lamp_lit") # a flash of light, not ice (D4C)
			if Lx.events != null:
				Lx.events.hitstop_requested.emit(0.06)
		for f: StringName in ATTACK_FLAGS:
			if f in eb and eb.get(f) is bool:
				eb.set(f, false)
		for a: StringName in ATTACK_SHOTS:
			if a in eb and eb.get(a) is Array:
				(eb.get(a) as Array).clear()
		if &"active_attack_id" in eb and eb.kind == "thornhog":
			eb.set(&"active_attack_id", "roll")
		eb.call("_release_token")
		eb.state = S.STAGGER
		# a margin past the stun, so the caller's thaw (not the kind's own stagger exit) ends it
		eb.state_timer = maxf(eb.state_timer, secs + 0.25)
		eb.set_meta(&"lx_dusk_stunned", true)
		eb.set_meta(&"lx_dusk_left", secs)
		eb.set_meta(&"lx_dusk_cut", 0.0)
	elif engaged and eb.state in [S.TELL, S.POSITION, S.NOTICE] and not SKIP_KINDS.has(eb.kind):
		# bosses and the thief: today's rule (a tell or an approach is held as a stagger)
		eb.state = S.STAGGER
		eb.state_timer = maxf(eb.state_timer, secs)
	LxDuskStun.hold(eb, secs, secs)
	return cancelled


## The stun ended: the look thaws, and a foe the stun put in a stagger thaws into a short recovery.
static func thaw(eb: LxEnemyBrain) -> void:
	if eb == null or not is_instance_valid(eb):
		return
	LxDuskStun.release(eb)
	if eb.has_meta(&"lx_dusk_refused"): eb.remove_meta(&"lx_dusk_refused")
	if not eb.has_meta(&"lx_dusk_stunned"):
		return
	_end(eb)


## The stun's own end (the first ring's length): the guard starts and it thaws into a short recovery.
static func _end(eb: LxEnemyBrain) -> void:
	for m: StringName in [&"lx_dusk_stunned", &"lx_dusk_left", &"lx_dusk_cut"]:
		if eb.has_meta(m): eb.remove_meta(m)
	eb.dusk_guard_t = GUARD_S
	if eb.state == S.STAGGER:
		eb.state = S.RECOVER
		eb.state_timer = THAW_RECOVER_S
		eb.last_recover_duration = THAW_RECOVER_S


## Called every sim tick while the stun lasts (`left` seconds to go): a hit's own stagger (or anything else) can't
## end the stun early and let the foe act while it is held.
static func keep(eb: LxEnemyBrain, left: float) -> void:
	if eb == null or not is_instance_valid(eb) or not eb.has_meta(&"lx_dusk_stunned") or eb.state == S.DEAD:
		return
	eb.set_meta(&"lx_dusk_left", left)
	if left <= float(eb.get_meta(&"lx_dusk_cut", 0.0)):
		# a later ring stretched the caller's clock: the stun ends where the first ring's would have
		LxDuskStun.release(eb)
		eb.set_meta(&"lx_dusk_refused", true) # the caller still holds it: no look until its clock runs out
		_end(eb)
		return
	if eb.state != S.STAGGER:
		eb.state = S.STAGGER
	eb.state_timer = maxf(eb.state_timer, left + 0.25)
