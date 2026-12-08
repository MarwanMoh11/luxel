class_name LxBeaconFinale
extends CanvasLayer
## The third beacon links the island (D5_BEACON, 2026-12-05; Marwan's call: "build to a finale"). D10_BEACON
## (2026-12-07; Marwan: "the beacon light up is very cheap just three drawn lines"): the beams to the other crowns and
## the sky shafts are gone. The third beacon's own catch is the big moment (burst_big + its great flame,
## LxBeaconCeremony); then the other two beacons ANSWER (their crowns flare as they hear it, a cadence G minor, A major)
## and the light floods out over the whole island from all three (LxLightLift's flood, scheduled by the commit so the
## island-lit flag never lights it in one step), every road lamp still dark catching as the flood reaches it (D major,
## the bloom, a low toll). Camera stays on Wick. Where the island hands the player on to (the demo: the Manor bridge)
## is LxOwDemoCaveIn's hand-off, which starts with the flood (`handoff_target` lets the ceremony frame it).
##
##   0.00  the catch (LxBeaconCeremony)       0.45 / 0.70  the other beacons answer (G minor, A major)
##   0.90  the flood starts from all three (D major); lamps catch as it passes; the island is lit by ~flood +4 s

const LAYER: int = 6
const ANSWER_AT: Array[float] = [0.45, 0.70]
const FLOOD_AT: float = 0.90
const END_AFTER_FLOOD: float = 4.2
const PAL: Dictionary = LxPalette.PAL
const ART := preload("res://luxel/world/interactables/beacon_bell_art.gd")

var isl: int = 1
var origin: Vector2 = Vector2.ZERO          # the third beacon's crown, world
var targets: Array[Vector2] = []            # the other beacons' crowns
var arrive: Array[float] = []
var answer: Array = []                      # the other beacons (they flare when they answer)
var flood_t: float = 0.0
var t: float = 0.0
var lamps: Array[Dictionary] = []           # {node, at}
var _canvas: Node2D = null
var _snd: LxBeaconSound = null
var _fired: Dictionary = {}
var _waiting: Array[Dictionary] = []        # {at, cb}: things that open when the flood reaches them (the demo's ward)

static var current: LxBeaconFinale = null   # the finale playing now (cleared when it ends)
static var handoff_target: Vector2 = Vector2.INF  # where the island sends the player next (set by the island; INF = none)


## Called by the third beacon's commit BEFORE the island-lit flag is set. Returns the flood delay it scheduled.
static func begin(third: LxBeacon) -> LxBeaconFinale:
	var f := LxBeaconFinale.new()
	f.isl = third.island_id
	f.origin = third.pos + ART.CROWN
	var flood_at: float = FLOOD_AT
	var items: Array = third.region.call("get_interactables") as Array if (third.region != null and third.region.has_method("get_interactables")) else []
	var beacon_pts: Array[Vector2] = [third.pos]
	for it: Variant in items:
		if it is LxBeacon and is_instance_valid(it) and it != third:
			f.targets.append((it as LxBeacon).pos + ART.CROWN)
			f.answer.append(it)
			f.arrive.append(ANSWER_AT[mini(f.arrive.size(), ANSWER_AT.size() - 1)])
			beacon_pts.append((it as LxBeacon).pos)
	f.flood_t = flood_at
	LxLightLift.schedule_flood(f.isl, flood_at)
	for it: Variant in items:
		if it is LxRoadLamp and is_instance_valid(it) and not (it as LxRoadLamp).lit and (it as LxRoadLamp).active:
			var d: float = INF
			for bp: Vector2 in beacon_pts:
				d = minf(d, bp.distance_to((it as LxRoadLamp).pos))
			f.lamps.append({"node": it, "at": flood_at + d / LxLightLift.FLOOD_SPEED})
	third.add_child(f)
	current = f
	return f


## Seconds from now until the flood front reaches `p` (from the nearest beacon).
func flood_reaches_in(p: Vector2) -> float:
	var d: float = origin.distance_to(p)
	for c: Vector2 in targets:
		d = minf(d, c.distance_to(p))
	return maxf(0.0, flood_t + d / LxLightLift.FLOOD_SPEED - t)


## Calls `cb` when the flood reaches `p` (no camera move, no input hold: the camera stays on Wick).
func when_flood_reaches(p: Vector2, cb: Callable) -> void:
	_waiting.append({"at": t + flood_reaches_in(p), "cb": cb})


func _exit_tree() -> void:
	LxLightLift.set_flood_age(isl, INF) # done (or cut short by a region change): the island is lit
	for e: Dictionary in _waiting:
		if (e["cb"] as Callable).is_valid():
			(e["cb"] as Callable).call()
	_waiting.clear()
	if current == self:
		current = null


func _ready() -> void:
	layer = LAYER
	follow_viewport_enabled = true
	_canvas = Node2D.new()
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_canvas.draw.connect(_draw_canvas)
	add_child(_canvas)
	_snd = LxBeaconSound.new()
	add_child(_snd)


## Driven by the beacon's tick (bots step the sim without frames).
func step(dt: float) -> void:
	t += dt
	LxLightLift.set_flood_age(isl, t - flood_t)
	_snd.tick(dt)
	for i: int in arrive.size():
		if _cue("arrive%d" % i, arrive[i]):
			var ch: Array = [5.0, 10.0, 14.0] if i == 0 else [7.0, 11.0, 16.0]     # G minor, then A major
			_snd.chord("e4_lamp_note", ch, -7.0, 0.0, 0.06)
			if i < answer.size() and is_instance_valid(answer[i]) and (answer[i] as Object).has_method("answer_flare"):
				(answer[i] as Object).call("answer_flare")
	if _cue("flood", flood_t):
		_snd.chord("e4_lamp_note", [12.0, 16.0, 19.0, 24.0], -5.0, 0.0, 0.07)   # D major: the island is lit
		_snd.play("e4_solve", 0.0, -3.0, 0.12)
		_snd.play("great_lamp_bloom", 0.0, -7.0, 0.05)
		_snd.play("bell_toll_heavy", 0.0, -10.0, 0.20)
		if Lx.events != null:
			Lx.events.shake_requested.emit(0.16)
		if Lx.camera != null and is_instance_valid(Lx.camera):
			Lx.camera.add_kick(Vector2.UP, 1.5)
	for i: int in range(lamps.size() - 1, -1, -1):
		var e: Dictionary = lamps[i]
		if t >= float(e["at"]):
			lamps.remove_at(i)
			var lamp: Variant = e["node"]
			if is_instance_valid(lamp) and not (lamp as LxRoadLamp).lit:
				(lamp as LxRoadLamp).interact(null)
	for i: int in range(_waiting.size() - 1, -1, -1):
		if t >= float(_waiting[i]["at"]):
			var cb: Callable = _waiting[i]["cb"] as Callable
			_waiting.remove_at(i)
			if cb.is_valid():
				cb.call()
	_canvas.queue_redraw()
	if t >= flood_t + END_AFTER_FLOOD and lamps.is_empty() and _waiting.is_empty():
		queue_free()


func _cue(key: String, at: float) -> bool:
	if _fired.has(key) or t < at:
		return false
	_fired[key] = true
	return true


## 0..1 brightness step for a fading element; returns a palette key ladder index (no alpha: palette steps).
func _fade_key(u: float, hot: bool) -> String:
	if u > 0.75:
		return "cream" if hot else "gold"
	if u > 0.5:
		return "gold" if hot else "apricot"
	if u > 0.25:
		return "apricot" if hot else "coral"
	return "coral" if hot else "wine"


func _draw_canvas() -> void:
	pass # D10: no beams or shafts (the "three drawn lines"); the beacons themselves and the flood carry the finale
