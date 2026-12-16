extends RefCounted
## The Arcade's camera and draw order. The camera keeps Wick centred inside the map (with a shake); the view owns the
## draw layers and slots them among the arena's nodes; it answers the walk-grid questions movers ask thousands of
## times a step; it hands the night's light list to the arena; it keeps the off-screen warnings for the HUD.
##
## Bottom to top: ground art, SHADOWS (shadow_step material, under the night so the ground it reads is the painted
## one), the night pass, GROUND layers (heal glow, dash ghosts, moon glints, shot motes, then the streams'), Sort
## (props, lamps, Wick's node, walking foes, y-sorted), SWARM layers, Over, ABOVE (hazards, fliers, far shots, light
## on top, the lantern's sips), then the streams' ABOVE layers.

enum Slot { GROUND, SWARM, ABOVE }

const SHADOW := preload("res://luxel/arcade/world/shadow_step.gd")
const WALK_LAYER := 1
const SHOT_LAYER := 2
const SHAKE_PX := 3
const LANTERN_LIGHT_R := 78.0
const LANTERN_LIGHT_TIER := 6.0
const NEAR_LANTERN := 16.0 ## px: a shot this close to its start is drawn with Wick (it leaves from behind him)
const DUST_LIFE := 0.35
const DUST_FALL := 160.0
const ENTRY_RINGS: Array[float] = [205.0, 245.0, 175.0] ## px from Wick where foes may walk in from
const ENTRY_TRIES := 8
const SHADOW_MARK := Color(1, 1, 1, 1) ## any opaque colour: the shadow material picks the real one

var run ## arcade_run.gd
var camera: Camera2D
var body: Node2D ## Wick's node in Sort, at his feet
var above: Node2D
var warn: Array = [] ## {pos, kind}
var pools := PackedVector3Array() ## lit lamps: x, y, radius
var shake := 0.0 ## s
var wick_painters: Array[Callable] = [] ## func(ci, feet) drawn over Wick
var syncs: Array[Callable] = [] ## called after every sync

var _island: Node2D
var _shadows: Node2D
var _own: Array[Node2D] = []
var _layers: Array[Node2D] = []
var _top_left := Vector2.ZERO ## the camera's corner this frame
var _dust: Array = [] ## [pos, vel, age]
var _light_list := PackedVector4Array()


func setup(owner_run) -> void:
	run = owner_run
	_island = owner_run.island


func build() -> void:
	_shadows = Node2D.new()
	_shadows.name = "Shadows"
	_shadows.material = SHADOW.material()
	_shadows.draw.connect(_paint_shadows.bind(_shadows))
	_island.add_child(_shadows)
	_island.move_child(_shadows, _island.night_node().get_index())
	for painter: Callable in [_paint_heal, _paint_ground_fx]:
		var n := _place(Slot.GROUND, painter)
		_own.append(n)
	above = _named_node("Above")
	above.draw.connect(_paint_above.bind(above))
	_island.add_child(above)
	body = _named_node("Wick")
	body.position = _island.spawn
	body.draw.connect(_draw_wick_node)
	_island.add_actor(body)
	_make_camera()


func _named_node(id: String) -> Node2D:
	var n := Node2D.new()
	n.name = id
	return n


## A camera whose position is the screen's top-left corner, owned by the run.
func _make_camera() -> void:
	var cam := Camera2D.new()
	cam.name = "ArcadeCamera"
	cam.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	run.add_child(cam)
	cam.make_current()
	camera = cam


func reset() -> void:
	shake = 0.0
	warn.clear()
	_dust.clear()


## Real-time effects: the shake fades, dust falls.
func step(tick: float) -> void:
	shake = maxf(shake - tick, 0.0)
	var i := 0
	while i < _dust.size():
		var d: Array = _dust[i]
		d[2] = float(d[2]) + tick
		if float(d[2]) >= DUST_LIFE:
			_dust.remove_at(i)
			continue
		d[1] = (d[1] as Vector2) + Vector2(0.0, DUST_FALL * tick)
		d[0] = (d[0] as Vector2) + (d[1] as Vector2) * tick
		i += 1


## Once a frame: the camera, every node's place and redraw, the lights.
func sync() -> void:
	var size := LxView.size()
	var map: Vector2 = _island.map_size
	var top: Vector2 = (run.wick_feet() - size * 0.5).round()
	top.x = clampf(top.x, 0.0, maxf(map.x - size.x, 0.0))
	top.y = clampf(top.y, 0.0, maxf(map.y - size.y, 0.0))
	if shake > 0.0:
		top += Vector2(randi_range(-SHAKE_PX, SHAKE_PX), randi_range(-SHAKE_PX, SHAKE_PX))
	_top_left = top
	if camera != null:
		camera.position = top
	for n: Node2D in [body, above, _shadows] + _own + _layers:
		n.queue_redraw()
	for group: Array in [run.enemies, run.remnants]:
		for foe in group:
			if foe.node == null:
				continue
			foe.node.position = (foe.pos as Vector2).round()
			if int(foe.body_key()) < 0:
				foe.node.queue_redraw()
			else:
				foe.redraw_body.call_deferred()
	_send_light_list()
	for c in syncs:
		c.call()


func origin() -> Vector2:
	return _top_left


func view_rect() -> Rect2:
	return Rect2(_top_left, LxView.size())


func place_wick(at: Vector2) -> void:
	if body != null:
		body.position = at.round()


## A layer drawn by `painter(layer)` at `slot`.
func add_layer(slot: int, painter: Callable) -> Node2D:
	var n := _place(slot, painter)
	_layers.append(n)
	return n


## True if `p` is off the island or a mask bit's cell blocks there.
func blocked_fast(p: Vector2, mask := WALK_LAYER) -> bool:
	var b: int = _island.bits(p)
	if b & 1 == 0:
		return true
	return (mask & WALK_LAYER != 0 and b & 2 != 0) or (mask & SHOT_LAYER != 0 and b & 4 != 0)


func open(at: Vector2, layers := WALK_LAYER, need_land := true) -> bool:
	var cell: int = _island.bits(at)
	if need_land and cell & 1 == 0:
		return false
	return not ((layers & WALK_LAYER != 0 and cell & 2 != 0) or (layers & SHOT_LAYER != 0 and cell & 4 != 0))


func ground_speed(_p: Vector2) -> float:
	return 1.0


## Three motes kicked up where a hop lands.
func puff(feet: Vector2) -> void:
	for c in ["mauve", "stone", "lime"]:
		var at := feet + Vector2(randf_range(-3.0, 3.0), 0.0)
		_dust.append([at, Vector2(randf_range(-22.0, 22.0), -randf_range(18.0, 38.0)), 0.0, c])


## A walkable point just off screen for a foe to walk in from (the arena's spawn if none is found).
func entry_point() -> Vector2:
	var centre: Vector2 = run.wick_feet()
	for ring in ENTRY_RINGS:
		for attempt in ENTRY_TRIES:
			var spot := centre + Vector2.from_angle(randf() * TAU) * (ring + LxView.pad())
			if open(spot):
				return spot
	return _island.spawn


## A walking foe's body on its own node.
func paint_brain(foe) -> void:
	if foe.node != null and not foe.flyer():
		foe.draw_body(foe.node)


# ---- painters ------------------------------------------------------------------------------------------------

func _place(slot: int, painter: Callable) -> Node2D:
	var n := Node2D.new()
	n.name = "Layer%d_%d" % [slot, _layers.size() + _own.size()]
	n.draw.connect(painter.bind(n))
	_island.add_child(n)
	match slot:
		Slot.GROUND:
			_island.move_child(n, _island.get_node("Sort").get_index())
		Slot.SWARM:
			_island.move_child(n, _island.get_node("Over").get_index())
	return n


func _paint_shadows(ci: Node2D) -> void:
	for group: Array in [run.enemies, run.remnants, run.hazards]:
		for thing in group:
			if thing.has_method("draw_shadow"):
				thing.draw_shadow(ci)
	run.wick.draw_shadow(ci, run.wick_feet(), SHADOW_MARK)


func _paint_heal(ci: Node2D) -> void:
	run.light.draw_layer(ci, run.light.GROUND, run.wick_feet(), run.wick.emit())


func _paint_ground_fx(ci: Node2D) -> void:
	run.player.draw_dash_trail(ci)
	var at: Vector2 = run.wick_feet()
	var glass: Vector2 = run.wick.emit()
	for layer: int in [run.light.MOON, run.light.TRAIL]:
		run.light.draw_layer(ci, layer, at, glass)


func _paint_above(ci: Node2D) -> void:
	for hz in run.hazards:
		if hz.has_method("draw"):
			hz.draw(ci)
	for group: Array in [run.enemies, run.remnants]:
		for foe in group:
			if foe.flyer():
				foe.draw_body(ci)
	run.light.draw_shots(ci, run.bullets, false)
	run.light.draw_layer(ci, run.light.OVER, run.wick_feet(), run.wick.emit())
	run.paint_shards(ci, Vector2.ZERO)


## Wick's node: everything here is drawn relative to his feet (the node sits on them).
func _draw_wick_node() -> void:
	var ci := body
	var local: Vector2 = run.wick_feet() - body.position
	var glass: Vector2 = run.wick.emit()
	var live: bool = run.started and not run.dead()
	var glass_behind := bool(run.wick.lantern_behind())
	if live:
		run.light.draw_flies(ci, Vector2.ZERO, true)
	run.light.draw_layer(ci, run.light.UNDER_HERO, Vector2.ZERO, glass)
	ci.draw_set_transform(-body.position) # world positions from here
	_draw_near_shots(ci)
	for d: Array in _dust:
		ci.draw_rect(Rect2((d[0] as Vector2).round(), Vector2.ONE), LxPalette.PAL[d[3]])
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	for pass_i in 2:
		if (pass_i == 0) == glass_behind:
			run.light.draw_layer(ci, run.light.OVER_HERO, Vector2.ZERO, glass)
		if pass_i == 0:
			run.wick.draw(ci, local)
			for painter in wick_painters:
				painter.call(ci, local)
	if live:
		run.light.draw_flies(ci, Vector2.ZERO, false)


func _draw_near_shots(ci: CanvasItem) -> void:
	if run.bullets.is_empty():
		return
	run.light.draw_shots(ci, run.bullets, true)


func _send_light_list() -> void:
	_light_list.clear()
	pools.clear()
	var glass: Vector2 = run.lantern() + Vector2(0.0, 4.0)
	_light_list.append(Vector4(glass.x, glass.y, LANTERN_LIGHT_R + LANTERN_LIGHT_TIER * float(run.light.glow_tier()), 1.0))
	if run.lamps != null:
		for l: Vector4 in run.lamps.pools():
			_light_list.append(l)
			pools.append(Vector3(l.x, l.y, l.z))
	_island.set_lights(_light_list, view_rect())
