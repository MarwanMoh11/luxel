class_name LxHollowBell
extends LxInteractable
## A hanging Belfry Toll-Bell in a ruined stone-and-iron yoke (FINALE3 ROOMS, 1:hollow_r4), wired by an inlaid floor
## resonance conduit straight to the bell-sealed East Gate (seal_hr4_membrane). Three sleeping Brood Pods sit visibly
## on the cavern floor from the start: striking the bell sends a golden-cream shockwave down the floor channel to crack
## the East Gate (2 tolls shatter it) AND shakes open the 3 sleeping Brood Pods as the sound ring washes over each one!
## Props: membrane (seal id), drop [[x, y], ...], drop_kinds [kind, ...].

const RING_S: float = 0.85
const RING_R: float = 190.0
const HATCH_SHAKE_S: float = 0.42
const ATLAS_PATH: String = "res://luxel/art/props/hollow.json"

var rings: Array[float] = []        # ages of expanding sound rings in flight
var rung: int = 0
var _dropped: bool = false          # this visit's sleeping pods have been woken
var _pods: Array[Dictionary] = []   # {p, kind, state: "idle"|"shake"|"done", shake_t, burst_t, arrive_t}
var _cd: float = 0.0
var _swing: float = 0.0
var _swing_dir: float = 1.0
var _sheet: LxSpriteSheet = null


func setup(spec: Dictionary) -> void:
	super.setup(spec)
	kind = "hollow_bell"
	radius = 14.0
	_sheet = LxSpriteSheet.load_sheet(ATLAS_PATH)
	_init_pods()


func _init_pods() -> void:
	_pods.clear()
	var pts: Array = props.get("drop", []) as Array
	var kinds: Array = props.get("drop_kinds", []) as Array
	for i: int in pts.size():
		var p: Vector2 = _parse_vec2(pts[i])
		var dist: float = pos.distance_to(p)
		var arrive: float = clampf(RING_S * dist / RING_R, 0.12, 0.65)
		_pods.append({
			"p": p,
			"kind": str(kinds[i]) if i < kinds.size() else "brood_wisp",
			"state": "idle",
			"ring_t": -1.0,
			"shake_t": 0.0,
			"burst_t": 0.0,
			"arrive_t": arrive,
		})


func save_state() -> Dictionary:
	return {"active": active, "rung": rung}


func load_state(d: Dictionary) -> void:
	super.load_state(d)
	rung = int(d.get("rung", 0))
	var m: Object = _membrane()
	if m != null and bool(m.call("is_open")):
		_dropped = true
		for pod: Dictionary in _pods:
			pod["state"] = "done"
			pod["burst_t"] = 9.0


func is_solid() -> bool:
	return true


func get_solid_rect() -> Rect2:
	return Rect2(pos + Vector2(-13.0, -7.0), Vector2(26.0, 9.0))


func get_draw_rect() -> Rect2:
	return Rect2(Vector2(-19.0, -34.0), Vector2(38.0, 40.0))


func wants_attention() -> bool:
	var m: Object = _membrane()
	return m != null and not bool(m.call("is_open"))


func on_hit(hit: LxHit) -> bool:
	if hit == null or _cd > 0.0:
		return hit != null
	ring_now(hit.dir)
	return true


func ring_now(dir: Vector2 = Vector2.RIGHT) -> void:
	_cd = 0.45
	rung += 1
	rings.append(0.0)
	_swing = 1.0
	_swing_dir = signf(dir.x) if absf(dir.x) > 0.1 else 1.0
	_emit_sfx("hollow_bell_punch")
	if Lx.events != null:
		Lx.events.shake_requested.emit(0.12 if LxHudFx.flash_reduced() else 0.24)
		Lx.events.hitstop_requested.emit(0.06)
	var m: Object = _membrane()
	if not _dropped and (m == null or not bool(m.call("is_open"))):
		_dropped = true
		for pod: Dictionary in _pods:
			if str(pod["state"]) == "idle":
				pod["ring_t"] = 0.0
	if region != null and region.has_method("save_interactables_to_state"):
		region.call("save_interactables_to_state")


func _membrane() -> Object:
	var mid: String = str(props.get("membrane", ""))
	if mid.is_empty() or region == null or not region.has_method("find_interactable"):
		return null
	return region.call("find_interactable", mid) as Object


func tick(dt: float) -> void:
	super.tick(dt)
	_cd = maxf(0.0, _cd - dt)
	_swing = move_toward(_swing, 0.0, dt * 1.15)
	var membrane := _membrane() as LxHollowSeal
	for i: int in range(rings.size() - 1, -1, -1):
		var was := rings[i]
		rings[i] += dt
		if membrane != null and not membrane.open:
			var arrival := RING_S * pos.distance_to(membrane.pos) / RING_R
			if arrival <= RING_S and was < arrival and rings[i] >= arrival:
				membrane.ring(pos)
		if rings[i] > RING_S:
			rings.remove_at(i)
	for i: int in _pods.size():
		var pod: Dictionary = _pods[i]
		var st: String = str(pod["state"])
		if st == "idle" and float(pod["ring_t"]) >= 0.0:
			pod["ring_t"] = float(pod["ring_t"]) + dt
			if float(pod["ring_t"]) >= float(pod["arrive_t"]):
				pod["state"] = "shake"
				pod["shake_t"] = 0.0
				_emit_sfx("hollow_membrane_crack")
		elif st == "shake":
			pod["shake_t"] = float(pod["shake_t"]) + dt
			if float(pod["shake_t"]) >= HATCH_SHAKE_S:
				pod["state"] = "done"
				pod["burst_t"] = 0.0
				_hatch_pod(pod, i)
		elif st == "done" and float(pod["burst_t"]) < 1.0:
			pod["burst_t"] = float(pod["burst_t"]) + dt
	queue_redraw()


func _hatch_pod(pod: Dictionary, idx: int) -> void:
	if region == null or not region.has_method("spawn_enemy"):
		return
	var p: Vector2 = pod["p"] as Vector2
	region.call("spawn_enemy", {"id": "%s_drop_%d" % [id, idx], "kind": str(pod["kind"]), "pos": [p.x, p.y], "zone": "fin_hollow"})
	if Lx.events != null:
		Lx.events.shake_requested.emit(0.04 if LxHudFx.flash_reduced() else 0.09)
		Lx.events.sfx_requested.emit("hollow_land", p, true)


## Pods still hatching (the check reads it).
func drops_pending() -> int:
	var n: int = 0
	for pod: Dictionary in _pods:
		if str(pod["state"]) != "done":
			n += 1
	return n


# ---- drawing --------------------------------------------------------------------------------------------------

func _c(n: String) -> Color:
	return LxPalette.color(n)


func _draw_raw_prop(key: String, at: Vector2, frame_idx: int) -> void:
	# Draws without recording into lx_rec_draws, so LxInteractCue outlines ONLY the Belfry Bell (not the brood pods).
	if _sheet == null or _sheet.tex == null or not _sheet.props.has(key):
		return
	var pinfo: Dictionary = _sheet.props[key] as Dictionary
	var rects: Array = pinfo.get("rects", []) as Array
	if rects.is_empty():
		return
	var fi: int = clampi(frame_idx, 0, rects.size() - 1)
	var r: Array = rects[fi] as Array
	var anc: Array = pinfo.get("anchor", [0, 0]) as Array
	var src := Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
	var dst := Rect2((at - Vector2(float(anc[0]), float(anc[1]))).round(), src.size)
	draw_texture_rect_region(_sheet.tex, dst, src, Color.WHITE)


func _draw() -> void:
	# 1. Sleeping / shaking / hatched Brood Pods sitting visibly on the floor (always readable before & after toll!)
	for i: int in _pods.size():
		var pod: Dictionary = _pods[i]
		var lp: Vector2 = (pod["p"] as Vector2) - pos
		var st: String = str(pod["state"])
		if st == "idle":
			var fi: int = int(_clock * 3.0 + float(i)) % 4
			_draw_raw_prop("brood_pod", lp, fi)
		elif st == "shake":
			var k: float = clampf(float(pod["shake_t"]) / HATCH_SHAKE_S, 0.0, 1.0)
			var fi2: int = int(float(pod["shake_t"]) * 14.0) % 4
			_draw_raw_prop("brood_pod_shake", lp, fi2)
			# Crisp danger pulse around the cracking pod
			var rr: float = roundf(8.0 + 4.0 * k)
			for q: int in 8:
				var aq: float = float(q) / 8.0 * TAU + _clock * 3.0
				draw_rect(Rect2((lp + Vector2(cos(aq) * rr, sin(aq) * rr * 0.45)).round(), Vector2(2.0, 1.0)), _c("rose" if k > 0.5 else "wine"))
		else:
			var bt: float = float(pod["burst_t"])
			var bfi: int = 0 if bt < 0.12 else (1 if bt < 0.26 else 2)
			_draw_raw_prop("brood_pod_burst", lp, bfi)
			if bt < 0.35:
				var s: float = bt / 0.35
				for q2: int in 6:
					var aq2: float = float(q2) / 6.0 * TAU
					draw_rect(Rect2((lp + Vector2(cos(aq2) * 12.0 * s, sin(aq2) * 5.0 * s - 4.0 * (1.0 - s))).round(), Vector2(2.0, 2.0)), _c("plum" if q2 % 2 == 0 else "night"))

	# 2. Golden-cream traveling resonance pulse racing along the floor channel straight into the East Gate!
	var m := _membrane() as LxHollowSeal
	var gate_lp: Vector2 = (m.pos - pos) if m != null else Vector2(78.0, 28.0)
	for a: float in rings:
		var u: float = a / RING_S
		var r: float = roundf(lerpf(12.0, RING_R, u))
		var col: String = "cream" if u < 0.3 else ("gold" if u < 0.6 else "stone")
		_ring(Vector2(0.0, -10.0), r, col)
		# Traveling spark packet down the conduit straight to the East Gate
		var arrival_u: float = clampf(pos.distance_to(pos + gate_lp) / RING_R, 0.1, 1.0)
		if u <= arrival_u:
			var cu: float = clampf(u / arrival_u, 0.0, 1.0)
			var cp: Vector2 = (gate_lp * cu).round()
			draw_rect(Rect2(cp - Vector2(3.0, 2.0), Vector2(6.0, 4.0)), _c("apricot"))
			draw_rect(Rect2(cp - Vector2(2.0, 1.0), Vector2(4.0, 2.0)), _c("cream"))
			# Illuminated conduit trail behind the pulse
			for step_i: int in 5:
				var su: float = maxf(0.0, cu - float(step_i + 1) * 0.08)
				draw_rect(Rect2((gate_lp * su).round() - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), _c("gold" if step_i < 2 else "apricot"))

	# 3. Handcrafted Hanging Belfry Bell drawn via draw_prop so LxInteractCue outlines ONLY the bell!
	if _sheet != null:
		var ang: float = sin(_clock * 15.0) * _swing * _swing_dir if _swing > 0.04 else 0.0
		var frame_idx: int = clampi(2 + int(roundf(ang * 2.2)), 0, 4)
		_sheet.draw_prop(self, Vector2.ZERO, "belfry_bell", _clock, Color.WHITE, frame_idx)


func _ring(c: Vector2, r: float, col: String) -> void:
	var n: int = maxi(16, int(r * 0.85))
	for i: int in n:
		var a: float = float(i) / float(n) * TAU
		var p: Vector2 = (c + Vector2(cos(a) * r, sin(a) * r * 0.55)).round()
		draw_rect(Rect2(p, Vector2(2.0, 2.0)), _c(col))
