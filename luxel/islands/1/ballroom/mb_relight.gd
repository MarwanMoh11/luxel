class_name LxMbRelight
extends LxInteractable
## The ballroom lights up when the Last Dancer dies (Marwan, 2026-12-05: "keep the fight lit, bigger death beat").
## She calls start(her position) at her death; the pillars hold their own victory relight (mb_pillar.hold_for_wave).
## A ring of light rolls out from where she fell: each sconce and lamp catches as the front reaches it (a flare, and
## the world's lamp chime climbing D harmonic minor, LxWorldJuice), her darkness lifting behind it; once all are lit
## the room's glow swells a beat above the lit level and settles; then the two terrace lamps catch. About 2.7 s.
## Ticked by the room (the sim), so headless checks play it too. Light and sound only: no rule, flag or collider;
## the flags (`manor_cleared` ...) are set at her death as before, and a reload just finds everything lit.
## Reduced flashes: a thinner, dimmer ring, a smaller swell.

const START_DELAY_S: float = 0.25 ## the kill's burst first
const SPEED: float = 260.0 ## px/s: every light stands 180-250 px from where she falls: they catch at ~0.95-1.2 s
const REACH_BY_S: float = 1.15 ## after START_DELAY_S: a fall in a corner speeds the front so the farthest light still catches by ~1.4 s
const LIFT_EVERY_S: float = 0.08 ## the darkness behind the front lifts as a growing pool of light
const SWELL_AFTER_S: float = 0.20 ## after the last light the front reached
const TERRACE_AFTER_S: float = 0.45 ## after the swell, then TERRACE_GAP_S between the two terrace lamps
const TERRACE_GAP_S: float = 0.25
const END_AFTER_S: float = 0.6

var running: bool = false
var lit_order: Array[String] = [] ## QA: the ids in the order the wave lit them
var swelled: bool = false
var _t: float = 0.0
var _origin: Vector2 = Vector2.ZERO
var _front: float = 0.0
var _speed: float = SPEED
var _queue: Array[Dictionary] = [] ## {it, d, done}
var _terrace: Array[LxInteractable] = []
var _all_at: float = -1.0
var _lift_t: float = 0.0
var _layer: CanvasLayer = null
var _drawer: Node2D = null


func setup(spec: Dictionary) -> void:
	super.setup(spec)
	radius = 0.0


func interact(_actor: Node = null) -> bool: return false
func get_interact_prompt() -> String: return ""
func save_state() -> Dictionary: return {}
func load_state(_d: Dictionary) -> void: pass


## Her death: the wave starts from where she fell.
func start(origin: Vector2) -> void:
	_origin = origin
	_t = 0.0
	_front = 0.0
	_all_at = -1.0
	_lift_t = 0.0
	swelled = false
	lit_order.clear()
	_queue.clear()
	_terrace.clear()
	if region != null and region.has_method("get_interactables"):
		for it_v: Variant in (region.call("get_interactables") as Array):
			if not (it_v is LxInteractable) or not is_instance_valid(it_v): continue
			var it: LxInteractable = it_v as LxInteractable
			if it.kind == "mb_pillar" or it is LxRoadLamp:
				if it is LxRoadLamp and str(it.props.get("lit_flag", "")) == "manor_cleared":
					_terrace.append(it) # the way out lights last
				else:
					_queue.append({"it": it, "d": it.pos.distance_to(origin), "done": false})
	_queue.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["d"]) < float(b["d"]))
	_terrace.sort_custom(func(a: LxInteractable, b: LxInteractable) -> bool: return a.pos.x < b.pos.x)
	var far: float = float(_queue.back()["d"]) if not _queue.is_empty() else 0.0
	_speed = maxf(SPEED, far / REACH_BY_S)
	running = true
	_ensure_drawer()


func tick(dt: float) -> void:
	super.tick(dt)
	if not running or LxBossDeathBeat.running(): return # D11 DEATHWAIT: her fall reads alone, then the wave rolls out
	_t += dt
	var fred: bool = LxHudFx.flash_reduced()
	_front = maxf(0.0, _t - START_DELAY_S) * _speed
	var all_done: bool = true
	for q: Dictionary in _queue:
		if bool(q["done"]): continue
		if float(q["d"]) <= _front:
			q["done"] = true
			_light(q["it"] as LxInteractable)
		else:
			all_done = false
	var dl: LxDarknessLayer = LxDarknessLayer.active_instance
	if _front > 0.0 and _all_at < 0.0:
		_lift_t -= dt
		if _lift_t <= 0.0 and dl != null and is_instance_valid(dl):
			_lift_t = LIFT_EVERY_S
			dl.add_burst_light(_origin, _front, 0.55 if fred else 0.85, 0.22)
	if all_done and _all_at < 0.0:
		_all_at = _t
	if _all_at >= 0.0:
		var since: float = _t - _all_at
		if not swelled and since >= SWELL_AFTER_S:
			swelled = true # the room's glow swells a beat above the lit level and settles
			if dl != null and is_instance_valid(dl):
				dl.add_burst_light(_room_centre(), 300.0, 0.9 if fred else 1.4, 1.1)
		for i: int in _terrace.size():
			var lamp: LxInteractable = _terrace[i]
			if is_instance_valid(lamp) and not lit_order.has(lamp.id) \
					and since >= SWELL_AFTER_S + TERRACE_AFTER_S + TERRACE_GAP_S * float(i):
				_light(lamp)
		if since >= SWELL_AFTER_S + TERRACE_AFTER_S + TERRACE_GAP_S * float(_terrace.size()) + END_AFTER_S:
			running = false
	if _drawer != null and is_instance_valid(_drawer): _drawer.queue_redraw()


## One light catches: a sconce relights (its victory flare), a lamp ignites; already burning, it flares anyway.
## Both sound as a lamp so the world juice climbs the scale through the chain.
func _light(it: LxInteractable) -> void:
	if it == null or not is_instance_valid(it): return
	lit_order.append(it.id)
	if it.kind == "mb_pillar":
		it.call("relight", true, "lamp_lit")
	elif it is LxRoadLamp:
		if bool(it.get("lit")):
			it.set("_ignite_t", 0.30)
			it.call("_emit_sfx", "lamp_lit")
		else:
			it.call("_ignite")


func _room_centre() -> Vector2:
	if region != null and "width" in region and "height" in region and "tile_size" in region:
		var ts: float = float(region.get("tile_size"))
		return Vector2(float(region.get("width")) * ts, float(region.get("height")) * ts) * 0.5
	return _origin


## The front is drawn above the night (the boss's own overlay layer: 6, following the world).
func _ensure_drawer() -> void:
	if _drawer != null and is_instance_valid(_drawer): return
	_layer = CanvasLayer.new()
	_layer.layer = 6
	_layer.follow_viewport_enabled = true
	_layer.name = "RelightOverlay"
	add_child(_layer)
	_drawer = Node2D.new()
	_drawer.draw.connect(_draw_front)
	_layer.add_child(_drawer)


func _draw_front() -> void:
	if not running or _front <= 0.0 or _all_at >= 0.0 and _t - _all_at > 0.35: return
	var fred: bool = LxHudFx.flash_reduced()
	var fade: float = 1.0 if _all_at < 0.0 else clampf(1.0 - (_t - _all_at) / 0.35, 0.0, 1.0)
	var r: float = roundf(_front)
	var head: Color = Color(PAL["apricot" if fred else "cream"] as Color, (0.55 if fred else 0.95) * fade)
	var tail: Color = Color(PAL["gold"] as Color, (0.30 if fred else 0.55) * fade)
	var o: Vector2 = _origin.round()
	_drawer.draw_arc(o, r, 0.0, TAU, maxi(24, int(r * 0.6)), head, 1.0 if fred else 2.0)
	if r > 6.0 and not fred:
		_drawer.draw_arc(o, r - 5.0, 0.0, TAU, maxi(24, int(r * 0.6)), tail, 1.0)
