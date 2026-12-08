class_name LxOwBeaconHandoff
extends CanvasLayer
## D10 BEACON (a): the third beacon hands the player on to where they go next (GAP_TO_MINA #4; blind rounds 4-6, A #2:
## "BELL ARCH OPEN!" over a switch, with no view of the place). In the demo the way on is the Manor bridge (the arch
## caves in under the bell's last toll, out of sight): with the island flood a runner of firelight leaves the third
## beacon and runs along the island's roads to the bridge's latch. The road lamps on its way catch as it passes; when it
## reaches the latch, the latch answers (LxOwManorGate.arrive_open: its three braziers flare, the wings pull back) and
## the minimap pulses the bridge until Wick crosses it. Camera stays on Wick (the third beacon's letterbox may frame the
## bridge too when it is that close). Drawn above the night (it is light), palette pixels only, flash-reduction aware.
## Roads: 1:overworld.json ground_plan (beacon road, observatory road, the plaza, river road), traced from the beacon.

const LAYER: int = 6
const SPEED: float = 330.0
const TRAIL_PX: float = 150.0
const LAMP_R: float = 34.0
const LATCH := Vector2(1252.0, 360.0)
const ACROSS := Vector2(1282.0, 360.0)   # past the latch: the runner carries on over the rope bridge and away east
const LINGER_S: float = 3.0              # the bridge planks keep a trail of embers this long after it passed
const RIVER_ROAD: Array[Vector2] = [
	Vector2(560.0, 366.0), Vector2(640.0, 368.0), Vector2(736.0, 366.0), Vector2(800.0, 374.0), Vector2(880.0, 364.0),
	Vector2(960.0, 360.0), Vector2(1088.0, 360.0), Vector2(1136.0, 368.0), Vector2(1200.0, 364.0), Vector2(1240.0, 360.0),
]
const FROM_ORCHARD: Array[Vector2] = [
	Vector2(318.0, 244.0), Vector2(370.0, 240.0), Vector2(420.0, 248.0), Vector2(452.0, 264.0), Vector2(458.0, 290.0),
	Vector2(462.0, 314.0), Vector2(484.0, 340.0), Vector2(520.0, 360.0),
]
const FROM_OBSERVATORY: Array[Vector2] = [
	Vector2(140.0, 480.0), Vector2(200.0, 452.0), Vector2(250.0, 430.0), Vector2(310.0, 404.0), Vector2(380.0, 388.0),
	Vector2(440.0, 366.0), Vector2(484.0, 344.0), Vector2(520.0, 360.0),
]

var path: PackedVector2Array = PackedVector2Array()
var on_arrive: Callable = Callable()
var _cum: PackedFloat32Array = PackedFloat32Array()
var _len: float = 0.0
var _d: float = 0.0
var _delay: float = 0.0
var _arrived: bool = false
var _lamps: Array = []       # [{node, d}] road lamps beside the route, caught as the runner passes
var _light_cd: float = 0.0
var _clock: float = 0.0
var _latch_d: float = 0.0   # distance along the path where the latch is
var _since: float = 0.0     # seconds since the runner arrived
var _canvas: Node2D = null

static var current: LxOwBeaconHandoff = null


## The route from beacon `from` (its ground point) to the Manor latch along the roads.
static func route_from(from: Vector2) -> PackedVector2Array:
	var pts: Array[Vector2] = [from + Vector2(0.0, 10.0)]
	var start_i: int = 0
	if from.x < 220.0:
		pts.append_array(FROM_OBSERVATORY)
	elif from.x < 600.0:
		pts.append_array(FROM_ORCHARD)
	else: # a beacon on the river road: join it at the nearest point east of it
		start_i = RIVER_ROAD.size() - 1
		for i: int in RIVER_ROAD.size():
			if RIVER_ROAD[i].x >= from.x - 8.0:
				start_i = i
				break
	for i: int in range(start_i, RIVER_ROAD.size()):
		pts.append(RIVER_ROAD[i])
	pts.append(LATCH)
	pts.append(ACROSS)
	return PackedVector2Array(pts)


## Starts a runner from `from` after `delay` s (the flood's start); `arrive` is called when it reaches the latch.
static func begin(parent: Node, from: Vector2, delay: float, arrive: Callable) -> LxOwBeaconHandoff:
	var h := LxOwBeaconHandoff.new()
	h.path = route_from(from)
	h._delay = maxf(0.0, delay)
	h.on_arrive = arrive
	parent.add_child(h)
	current = h
	return h


func _ready() -> void:
	layer = LAYER
	follow_viewport_enabled = true
	_canvas = Node2D.new()
	_canvas.name = "GazeOverlay" # capture tools keep world overlays of this name visible
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_canvas.draw.connect(_draw_canvas)
	add_child(_canvas)
	_cum.resize(path.size())
	_len = 0.0
	for i: int in path.size():
		if i > 0:
			_len += path[i - 1].distance_to(path[i])
		_cum[i] = _len
	_latch_d = _cum[maxi(0, path.size() - 2)]
	var w: Node = Lx.world
	if w != null and w.has_method("get_interactables"):
		for it: Variant in (w.call("get_interactables") as Array):
			if it is LxRoadLamp and is_instance_valid(it) and not (it as LxRoadLamp).lit and (it as LxRoadLamp).active:
				var best: float = INF
				var at: float = 0.0
				for i: int in range(1, path.size()):
					var q: Vector2 = Geometry2D.get_closest_point_to_segment((it as LxRoadLamp).pos, path[i - 1], path[i])
					var dd: float = q.distance_to((it as LxRoadLamp).pos)
					if dd < best:
						best = dd
						at = _cum[i - 1] + path[i - 1].distance_to(q)
				if best <= LAMP_R:
					_lamps.append({"node": it, "d": at})


func _exit_tree() -> void:
	if not _arrived and on_arrive.is_valid(): # cut short (a region change): the latch still answers
		_arrived = true
		on_arrive.call()
	if current == self:
		current = null


func _physics_process(dt: float) -> void:
	if not Lx.root is LxMain or (Lx.root as LxMain).flow != LxMain.Flow.PLAY:
		return
	_clock += dt
	if _delay > 0.0:
		_delay -= dt
		return
	_d += SPEED * dt
	if _arrived and _since < 1.05:   # it waits at the lock while the latch flares and pulls back, then runs on over
		_d = _latch_d
	for i: int in range(_lamps.size() - 1, -1, -1):
		if _d >= float(_lamps[i]["d"]):
			var lamp: Variant = _lamps[i]["node"]
			_lamps.remove_at(i)
			if is_instance_valid(lamp) and not (lamp as LxRoadLamp).lit:
				(lamp as LxRoadLamp).interact(null)
	_light_cd -= dt
	if _light_cd <= 0.0 and _d < _len and LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
		_light_cd = 0.07
		LxDarknessLayer.active_instance.add_burst_light(point_at(_d), 52.0, 1.05, 0.32)
	if not _arrived and _d >= _latch_d:
		_arrived = true
		if on_arrive.is_valid():
			on_arrive.call()
	if _arrived:
		_since += dt
	_canvas.queue_redraw()
	if _arrived and _since >= LINGER_S + 1.05:
		queue_free()


func point_at(d: float) -> Vector2:
	if path.is_empty():
		return Vector2.ZERO
	d = clampf(d, 0.0, _len)
	for i: int in range(1, path.size()):
		if _cum[i] >= d:
			var seg: float = maxf(0.001, _cum[i] - _cum[i - 1])
			return path[i - 1].lerp(path[i], (d - _cum[i - 1]) / seg)
	return path[path.size() - 1]


func runner_pos() -> Vector2:
	return point_at(_d)


func arrived() -> bool:
	return _arrived


func _draw_canvas() -> void:
	if _delay > 0.0 or path.size() < 2:
		return
	var fred: bool = LxHudFx.flash_reduced()
	var pal: Dictionary = LxPalette.PAL
	# the trail: a ribbon of firelight on the road behind the head, cooling down the ladder as it falls behind
	var step: float = 3.0 if fred else 2.0
	var s: float = maxf(0.0, _d - TRAIL_PX)
	if _arrived: # the bridge keeps its embers a while: the way on stays lit
		s = minf(s, _latch_d - 24.0)
	while s < minf(_d, _len):
		var back: float = clampf((_d - s) / TRAIL_PX, 0.0, 1.0)
		if _arrived and s < _latch_d - 24.0: # the road behind it cools away while it waits at the lock
			back = back + _since * 2.5
			if back >= 0.99:
				s += step
				continue
		if _arrived and s >= _latch_d - 24.0:
			back = clampf(0.3 + _since / LINGER_S * 0.7 + (0.25 if int(s * 0.5 + _clock * 6.0) % 4 == 0 else 0.0), 0.0, 0.99)
		var p: Vector2 = point_at(s)
		var wob: float = 0.0 if fred else roundf(sin(s * 0.21 + _clock * 9.0) * 1.0)
		var key: String = "cream" if back < 0.08 else ("gold" if back < 0.3 else ("apricot" if back < 0.6 else ("coral" if back < 0.85 else "wine")))
		_canvas.draw_rect(Rect2((p + Vector2(0.0, wob)).round(), Vector2.ONE), pal[key] as Color)
		if back < 0.45:
			_canvas.draw_rect(Rect2((p + Vector2(0.0, wob + 1.0)).round(), Vector2.ONE), pal["apricot"] as Color)
			_canvas.draw_rect(Rect2((p + Vector2(0.0, wob - 1.0)).round(), Vector2.ONE), pal["coral"] as Color)
		s += step
	if _d >= _len:
		return
	# the head: a running flame (the beacon's climbing tongue) with sparks thrown behind it
	var h: Vector2 = runner_pos().round()
	if LxBeaconBellArt.ready():
		LxBeaconBellArt.frame(_canvas, "head_%d" % (int(_clock * 14.0) % 4), h + Vector2(0.0, 1.0))
	_canvas.draw_rect(Rect2(h + Vector2(-2.0, -1.0), Vector2(5.0, 3.0)), pal["gold"] as Color)
	_canvas.draw_rect(Rect2(h + Vector2(-1.0, -2.0), Vector2(3.0, 5.0)), pal["gold"] as Color)
	_canvas.draw_rect(Rect2(h + Vector2(-1.0, -1.0), Vector2(3.0, 3.0)), pal["cream"] as Color)
	if fred:
		return
	var dir: Vector2 = (point_at(_d + 4.0) - point_at(_d - 4.0)).normalized()
	for k: int in 4:
		var a: float = _clock * 17.0 + float(k) * 1.9
		var off: Vector2 = -dir * (4.0 + fposmod(_clock * 40.0 + float(k) * 3.0, 9.0)) + Vector2(cos(a), sin(a) * 0.6) * 2.0
		_canvas.draw_rect(Rect2((h + off).round(), Vector2.ONE), pal["gold" if k % 2 == 0 else "apricot"] as Color)
