class_name LxHollowWave
extends LxInteractable
## FINALE2 HOLLOW2 "the pressure fix": a wave of the brood that drops out of the roots (Marwan after round 1: "the fights
## are short on pressure despite the difficulty"). Fights build instead of hitting harder:
##   - a second wave comes down when the first is cleared, or when a seal opens, or when Wick crosses into a zone;
##   - while a wave is in the room the ways out are woven shut with tar roots (the room seals until it is cleared);
##   - the Keeper's eye in the wall (trigger "eye"): if its cold light rests on Wick it calls one of the brood down on him.
## Every drop is warned (a shadow grows on the floor, a string of tar comes down, 0.9 s), the brood keep their own rules
## (one attacker at a time, tell / commit / recover, never chase): the pressure is in numbers, timing and the sealed room.
## Props: trigger "enter" | "cleared" | "flag" | "eye", zone [x, y, w, h] (enter), after ([enemy ids] that must be gone:
## cleared), flag_on (story flag: flag), eye (interactable id: eye), drops [[kind, x, y], ...], gap (s between drops),
## seal (bool), flag (story flag raised once cleared: the wave never comes again), calls (eye: drops it may call).

const DROP_WARN_S: float = 0.9
const EYE_REST_S: float = 0.9     # the eye's light on Wick this long calls one down
const EYE_NEAR_PX: float = 14.0
const EYE_COOLDOWN_S: float = 5.0

var started: bool = false
var cleared: bool = false
var spawned: Array[String] = []
var _drops: Array[Dictionary] = []   # {p, kind, t, done, id}
var _eye_t: float = 0.0
var _eye_cd: float = 0.0
var _calls: int = 0
var _beam_t: float = -1.0
var _beam_at: Vector2 = Vector2.ZERO
var _sealed: bool = false
var _seen: Dictionary = {}           # the `after` ids seen alive (a "cleared" wave waits for foes that exist first)
var _seal_t: float = 0.0


func setup(spec: Dictionary) -> void:
	super.setup(spec)
	kind = "hollow_wave"
	radius = 0.0
	var f := str(props.get("flag", ""))
	if not f.is_empty() and LxFinale.flag(f):
		cleared = true
	z_index = 3


func save_state() -> Dictionary:
	return {"active": active, "cleared": cleared}


func load_state(d: Dictionary) -> void:
	super.load_state(d)
	cleared = cleared or bool(d.get("cleared", false))


func get_interact_prompt() -> String:
	return ""


func wants_attention() -> bool:
	return false


func get_draw_rect() -> Rect2:
	return Rect2()


func _trigger() -> String:
	return str(props.get("trigger", "enter"))


func _wick() -> LxWick:
	return Lx.player as LxWick if (Lx.player is LxWick and is_instance_valid(Lx.player)) else null


func _alive(eid: String) -> bool:
	if region == null or not region.has_method("get_enemies"):
		return false
	for e: LxEnemyBrain in region.call("get_enemies") as Array[LxEnemyBrain]:
		if is_instance_valid(e) and e.enemy_id == eid and e.is_alive():
			return true
	return false


func _ready_to_start() -> bool:
	var w := _wick()
	match _trigger():
		"enter":
			var z: Array = props.get("zone", []) as Array
			return w != null and z.size() >= 4 and Rect2(float(z[0]), float(z[1]), float(z[2]), float(z[3])).has_point(w.global_position)
		"cleared":
			var all_gone := true
			for eid: Variant in props.get("after", []) as Array:
				if _alive(str(eid)):
					_seen[str(eid)] = true
					all_gone = false
				elif not _seen.has(str(eid)):
					all_gone = false
			return all_gone
		"flag":
			return LxFinale.flag(str(props.get("flag_on", "")))
	return false


func tick(dt: float) -> void:
	super.tick(dt)
	if not LxHollow.lantern_lost():
		return
	if (Lx.root as LxMain).flow != LxMain.Flow.PLAY:
		return
	if not cleared and _trigger() == "eye":
		_tick_eye(dt)
	elif not cleared and not started and _ready_to_start():
		_start()
	for d: Dictionary in _drops:
		d["t"] = float(d["t"]) + dt
		if not bool(d["done"]) and float(d["t"]) >= DROP_WARN_S:
			d["done"] = true
			_land(d)
	if started and not cleared and _trigger() != "eye" and pending() == 0 and alive_count() == 0:
		_clear()
	_beam_t = _beam_t + dt if _beam_t >= 0.0 else -1.0
	if _beam_t > 0.6:
		_beam_t = -1.0
	_seal_t = clampf(_seal_t + (dt if _sealed else -dt) * 3.0, 0.0, 1.0)
	queue_redraw()


func _start() -> void:
	started = true
	var gap := float(props.get("gap", 0.45))
	var i := 0
	for spec: Variant in props.get("drops", []) as Array:
		var a: Array = spec as Array
		_drops.append({"p": Vector2(float(a[1]), float(a[2])), "kind": str(a[0]), "t": -gap * float(i), "done": false,
			"id": "%s_%d" % [id, i]})
		i += 1
	if bool(props.get("seal", false)):
		_seal(true)
	_emit_sfx("hollow_far_bell")
	if Lx.events != null:
		Lx.events.shake_requested.emit(0.06 if LxHudFx.flash_reduced() else 0.12)


## The eye's call: its light resting on him brings one of the brood down where he stands (warned like every drop).
func _tick_eye(dt: float) -> void:
	_eye_cd = maxf(0.0, _eye_cd - dt)
	var eye := _eye()
	var w := _wick()
	if eye == null or w == null or _calls >= int(props.get("calls", 2)):
		if eye != null:
			eye.set_lock(0.0)
		if _calls > 0 and pending() == 0 and alive_count() == 0 and (eye == null or not eye.is_watching()):
			_clear()
		return
	var on := eye.is_watching() and eye.lid() > 0.6 and absf(eye.eye_x - w.global_position.x) <= EYE_NEAR_PX
	_eye_t = _eye_t + dt if (on and _eye_cd <= 0.0) else maxf(0.0, _eye_t - dt * 2.0)
	eye.set_lock(_eye_t / EYE_REST_S)
	if _eye_t < EYE_REST_S:
		return
	_eye_t = 0.0
	eye.set_lock(0.0)
	_eye_cd = EYE_COOLDOWN_S
	var all: Array = props.get("drops", []) as Array
	if all.is_empty():
		return
	var a: Array = all[_calls % all.size()] as Array
	var at := w.global_position + Vector2(-24.0 * signf(w.facing.x if absf(w.facing.x) > 0.1 else 1.0), 0.0)
	if region != null and region.has_method("find_nearest_safe_point"):
		at = region.call("find_nearest_safe_point", at) as Vector2
	_drops.append({"p": at, "kind": str(a[0]), "t": 0.0, "done": false, "id": "%s_eye_%d" % [id, _calls]})
	_calls += 1
	started = true
	_beam_t = 0.0
	_beam_at = at
	_emit_sfx("hollow_eye_slide")
	_emit_sfx("hollow_far_bell_hi")


func _eye() -> LxHollowEye:
	if region == null or not region.has_method("find_interactable"):
		return null
	var it: Variant = region.call("find_interactable", str(props.get("eye", "")))
	return it as LxHollowEye if it is LxHollowEye and is_instance_valid(it) else null


func _land(d: Dictionary) -> void:
	if region == null or not region.has_method("spawn_enemy"):
		return
	var p: Vector2 = d["p"] as Vector2
	var eid := str(d["id"])
	region.call("spawn_enemy", {"id": eid, "kind": str(d["kind"]), "pos": [p.x, p.y], "zone": "fin_hollow"})
	spawned.append(eid)
	if Lx.events != null:
		Lx.events.shake_requested.emit(0.05 if LxHudFx.flash_reduced() else 0.1)
		Lx.events.sfx_requested.emit("hollow_land", p, true)


func _clear() -> void:
	cleared = true
	_seal(false)
	var f := str(props.get("flag", ""))
	if not f.is_empty() and Lx.state != null:
		Lx.state.story_flags[f] = true
	_emit_sfx("hollow_root_snap")
	if region != null and region.has_method("save_interactables_to_state"):
		region.call("save_interactables_to_state")
	if not f.is_empty():
		_emit_save(f)


func _seal(on: bool) -> void:
	_sealed = on
	if region != null and region.has_method("lock_exits"):
		region.call("lock_exits", on)
	if on:
		_emit_sfx("hollow_membrane_crack")


## Still holding the room: not cleared yet (an eye's wave only while its called brood are falling or alive).
func blocking() -> bool:
	if cleared:
		return false
	return _trigger() != "eye" or pending() > 0 or alive_count() > 0


## Drops still warning (the check and LxHollowLantern read it).
func pending() -> int:
	var n := 0
	for d: Dictionary in _drops:
		if not bool(d["done"]):
			n += 1
	return n


func alive_count() -> int:
	var n := 0
	for eid: String in spawned:
		if _alive(eid):
			n += 1
	return n


func _c(n: String) -> Color:
	return LxPalette.color(n)


func _draw() -> void:
	# 1. Drop warnings: organic widening stepped tar puddle + wine/rose warning rim + falling tar droplets (no flat bars!)
	for d: Dictionary in _drops:
		var t: float = float(d["t"])
		if t < 0.0:
			continue
		var lp: Vector2 = (d["p"] as Vector2) - pos
		if not bool(d["done"]):
			var k: float = clampf(t / DROP_WARN_S, 0.0, 1.0)
			var rx: float = roundf(4.0 + 9.0 * k)
			var ry: float = roundf(2.0 + 3.0 * k)
			var rim_c: Color = _c("rose" if k > 0.65 else "wine")
			# Stepped elliptical tar pool
			draw_rect(Rect2((lp + Vector2(-rx, -ry + 1.0)).round(), Vector2(rx * 2.0, maxf(2.0, ry * 2.0 - 2.0))), _c("void"))
			draw_rect(Rect2((lp + Vector2(-rx + 2.0, -ry)).round(), Vector2(maxf(2.0, rx * 2.0 - 4.0), ry * 2.0)), _c("void"))
			draw_rect(Rect2((lp + Vector2(-rx + 2.0, -ry + 1.0)).round(), Vector2(maxf(2.0, rx * 2.0 - 4.0), maxf(1.0, ry * 2.0 - 2.0))), _c("night"))
			# Crisp dotted warning ring along the puddle's outer rim
			for qi: int in 10:
				var qa: float = float(qi) / 10.0 * TAU + _clock * 2.4
				draw_rect(Rect2((lp + Vector2(cos(qa) * rx, sin(qa) * ry)).round(), Vector2(2.0, 1.0)), rim_c)
			# Falling tar droplets descending from ceiling shadow (no rigid vertical pole!)
			if k > 0.25:
				for di: int in 3:
					var du: float = clampf((k - 0.2 - float(di) * 0.12) / 0.55, 0.0, 1.0)
					if du <= 0.0 or du >= 1.0:
						continue
					var dy: float = roundf(lerpf(-42.0, -3.0, du * du))
					var dx: float = float(di - 1) * 2.0
					draw_rect(Rect2((lp + Vector2(dx - 1.0, dy - 2.0)).round(), Vector2(3.0, 4.0)), _c("void"))
					draw_rect(Rect2((lp + Vector2(dx, dy - 1.0)).round(), Vector2(1.0, 2.0)), _c("plum" if di == 1 else "night"))
		elif t < DROP_WARN_S + 0.35:
			var s: float = (t - DROP_WARN_S) / 0.35
			for q: int in 8:
				var aq: float = float(q) / 8.0 * TAU
				draw_rect(Rect2((lp + Vector2(cos(aq) * 12.0 * s, sin(aq) * 5.0 * s)).round(), Vector2(2.0, 2.0)), _c("plum" if q % 2 == 0 else "night"))
	# 2. The eye's summoning shaft: crisp whole-pixel stepped beam (PIXTELLS compliant, zero smooth draw_line)
	if _beam_t >= 0.0:
		var eye := _eye()
		if eye != null:
			var top := Vector2(eye.eye_x, eye.pos.y + 4.0) - pos
			var bot := _beam_at - pos
			var a := 1.0 - _beam_t / 0.6
			var steps := maxi(6, int(top.distance_to(bot) / 4.0))
			for si: int in steps:
				var u: float = float(si) / float(steps)
				var bp: Vector2 = top.lerp(bot, u).round()
				draw_rect(Rect2(bp - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), Color(_c("wine" if si % 2 == 0 else "sky"), 0.55 * a))
				draw_rect(Rect2(bp - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), Color(_c("cream" if u < 0.3 else "rose"), 0.85 * a))
	# 3. Sealed ways out: organic gnarled weaving tar roots across each exit throat (no striped zebra ladder!)
	if _seal_t > 0.0 and region != null:
		for ex: Variant in region.get("exits") as Array:
			var r: Array = (ex as Dictionary).get("rect", []) as Array
			if r.size() < 4:
				continue
			var rr := Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
			rr.position -= pos
			var horiz := rr.size.x > rr.size.y
			var span: float = rr.size.x if horiz else rr.size.y
			var depth: float = rr.size.y if horiz else rr.size.x
			# 4 organic curving root tendrils anchored into opposite exit lips
			for v: int in 4:
				var g := clampf(_seal_t * 1.35 - float(v) * 0.1, 0.0, 1.0)
				if g <= 0.02:
					continue
				var steps := maxi(8, int(span * g * 0.5))
				for si: int in steps:
					var u := float(si) / float(maxi(1, steps))
					var along := u * span * g
					var base_d := depth * (0.2 + 0.2 * float(v))
					var wave := sin(u * TAU * (1.2 + float(v) * 0.35) + float(v) * 1.7) * 3.0
					var p := rr.position + (Vector2(along, base_d + wave) if horiz else Vector2(base_d + wave, along))
					var q := p.round()
					draw_rect(Rect2(q - Vector2.ONE, Vector2(4.0, 4.0)), _c("void"))
					draw_rect(Rect2(q, Vector2(2.0, 2.0)), _c("night" if (si + v) % 3 != 0 else "dusk"))
					if (si + v) % 4 == 0:
						draw_rect(Rect2(q, Vector2(1.0, 1.0)), _c("plum"))
					if si == steps / 2 and v % 2 == 0:
						draw_rect(Rect2(q - Vector2.ONE, Vector2(3.0, 3.0)), _c("wine"))
						draw_rect(Rect2(q, Vector2(1.0, 1.0)), _c("rose"))
