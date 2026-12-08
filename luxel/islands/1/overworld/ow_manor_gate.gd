class_name LxOwManorGate
extends Node2D
## Ironbound rope-bridge latch. The two wings retract into the painted bridge posts.
## D4I LEGIBLE (blind review 5.2: "I walk onto the bridge's first planks and simply stop: no barrier drawn"): the
## latch reads at 1x in the night: its iron straps and brass lock are lit above the darkness, the lock plate carries the
## three beacon braziers that open it (cold until each beacon is lit: the reason, wordless), and pushing against it
## rattles the latch with a dull clank. Drawing and sound only: when it opens is unchanged (LxDemo.manor_bridge_open).
## It also hangs the island-crossing plaque on the bridge of light (LxOwLightBridgePlaque) in the demo.

const CENTER := Vector2(1256.0, 360.0)
const OPEN_TIME: float = 0.48

var _blocker: LxDoor
var _amount: float = 0.0
var _opening: bool = false
var _layer: CanvasLayer = null
var _ov: Node2D = null
var _rattle: float = 0.0
var _rattle_cd: float = 0.0
var rattles: int = 0 # bumps answered (checks read it)
var _flare_t: float = -1.0 # D10: seconds into the arrival flare (-1 = none)
const FLARE_S: float = 0.55
const BEACONS: Array[String] = ["beacon_orchard", "beacon_observatory", "beacon_bridge"]


func _ready() -> void:
	position = CENTER
	var world: LxRegionLoader = Lx.world as LxRegionLoader
	_blocker = world.spawn_interactable({
		"id": "demo_manor_latch", "kind": "door", "pos": [CENTER.x, CENTER.y],
		"props": {"size": [6, 48]},
	}) as LxDoor
	_blocker.hide()
	if LxDemo.manor_bridge_open():
		_amount = 1.0
		_blocker.active = false
	_layer = CanvasLayer.new()
	_layer.name = "GazeOverlay" # capture tools keep world overlays of this name visible
	_layer.layer = 6
	_layer.follow_viewport_enabled = true
	add_child(_layer)
	_ov = Node2D.new()
	_ov.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_layer.add_child(_ov)
	_ov.draw.connect(_draw_lock)
	var deck := _Deck.new() # D10 INTEGRATE: the bridge deck reads as planks, not bars
	deck.name = "BridgeDeck"
	deck.z_index = -7 # on the ground, under the actors and the night
	world.add_child(deck)
	var plaque := LxOwLightBridgePlaque.new()
	plaque.name = "LightBridgePlaque"
	world.add_child(plaque)


## D10 BEACON: the hand-off's runner of firelight reaches the latch: its three braziers flare, the lock bursts with
## light, then the wings pull back (open()). The thing in view visibly answers the beacons.
func arrive_open() -> void:
	if _amount >= 1.0 or _opening or _flare_t >= 0.0:
		return
	_flare_t = 0.0
	if Lx.events != null:
		Lx.events.sfx_requested.emit("e4_bloom", CENTER, true)
		Lx.events.sfx_requested.emit("star_ignite", CENTER, true)
	if is_instance_valid(LxDarknessLayer.active_instance):
		LxDarknessLayer.active_instance.add_burst_light(CENTER, 70.0, 1.2, 0.9)


func open() -> void:
	if _amount >= 1.0 or _opening:
		return
	_opening = true
	if Lx.events != null:
		Lx.events.sfx_requested.emit("door_open", CENTER, true)
	if is_instance_valid(LxDarknessLayer.active_instance):
		LxDarknessLayer.active_instance.add_burst_light(CENTER, 46.0, 0.9, 0.54)


func _physics_process(delta: float) -> void:
	if not Lx.root is LxMain or (Lx.root as LxMain).flow != LxMain.Flow.PLAY:
		return
	_tick_bump(delta)
	if _flare_t >= 0.0:
		_flare_t += delta
		if _ov != null: _ov.queue_redraw()
		if _flare_t >= FLARE_S and not _opening and _amount < 1.0:
			open()
		if _flare_t >= FLARE_S + 0.9:
			_flare_t = -1.0
	if not _opening:
		return
	_amount = minf(1.0, _amount + delta / OPEN_TIME)
	if _amount >= 1.0:
		_opening = false
		if is_instance_valid(_blocker):
			_blocker.active = false
		if _flare_t >= 0.0 and is_instance_valid(LxDarknessLayer.active_instance): # D10: the opened way stays lit a while
			LxDarknessLayer.active_instance.add_burst_light(CENTER + Vector2(8.0, 0.0), 58.0, 1.0, 4.5)
	queue_redraw()


func _draw() -> void:
	if _amount >= 1.0:
		return
	var length: float = ceilf(20.0 * (1.0 - smoothstep(0.0, 1.0, _amount)))
	var cv: Color = LxPalette.color("night")
	var wood: Color = LxPalette.color("plum")
	var edge: Color = LxPalette.color("mauve")
	var strap: Color = LxPalette.color("dusk")
	for y: float in [-20.0, 20.0 - length]:
		draw_rect(Rect2(-4, y, 8, length), cv)
		draw_rect(Rect2(-3, y, 5, length), wood)
		draw_rect(Rect2(-3, y, 1, length), edge)
		for seam: int in range(5, int(length), 5):
			draw_rect(Rect2(-3, y + seam, 5, 1), strap)
	if _amount < 0.2:
		draw_rect(Rect2(-4, -3, 8, 6), cv)
		draw_rect(Rect2(-3, -2, 5, 4), LxPalette.color("apricot"))
		draw_rect(Rect2(-2, -1, 2, 2), LxPalette.color("gold"))


## Wick pushing against the shut latch: it rattles (a 0.3 s shake and a dull clank, at most once a second).
func _tick_bump(dt: float) -> void:
	_rattle = maxf(0.0, _rattle - dt)
	_rattle_cd = maxf(0.0, _rattle_cd - dt)
	if _amount > 0.0 or _opening or not (Lx.player is LxWick) or not is_instance_valid(Lx.player):
		if _ov != null: _ov.queue_redraw()
		return
	var w: LxWick = Lx.player as LxWick
	var d: Vector2 = CENTER - w.global_position
	var mv: Vector2 = Lx.input.get_move_vector() if Lx.input != null and Lx.input.has_method("get_move_vector") else w.velocity
	if absf(d.y) < 22.0 and absf(d.x) < 14.0 and mv.x * signf(d.x) > 0.3 and _rattle_cd <= 0.0:
		_rattle = 0.3
		_rattle_cd = 1.0
		rattles += 1
		if Lx.events != null:
			Lx.events.sfx_requested.emit("door_locked", CENTER, true)
	queue_redraw()
	if _ov != null: _ov.queue_redraw()


## Above the dark: the latch's lit edges and its brass lock with the three beacon braziers (lit for each beacon lit).
func _draw_lock() -> void:
	if _ov == null:
		return
	if _flare_t >= 0.0:
		_draw_flare()
	if _amount >= 1.0:
		return
	var shake: float = 0.0
	if _rattle > 0.0 and not LxHudFx.flash_reduced():
		shake = 1.0 if int(_rattle * 40.0) % 2 == 0 else -1.0
	var o: Vector2 = CENTER.round() + Vector2(shake, 0.0)
	var length: float = ceilf(20.0 * (1.0 - smoothstep(0.0, 1.0, _amount)))
	var c_moon: Color = LxPalette.color("sky")
	for y: float in [-20.0, 20.0 - length]:
		_ov.draw_rect(Rect2(o + Vector2(-4.0, y), Vector2(1.0, length)), Color(c_moon, 0.85))
		for seam: int in range(5, int(length), 10):
			_ov.draw_rect(Rect2(o + Vector2(-3.0, y + float(seam)), Vector2(5.0, 1.0)), Color(LxPalette.color("stone"), 0.8))
	if _amount >= 0.2:
		return
	# the lock plate: brass, three braziers on it
	_ov.draw_rect(Rect2(o + Vector2(-6.0, -5.0), Vector2(12.0, 10.0)), LxPalette.color("void"))
	_ov.draw_rect(Rect2(o + Vector2(-5.0, -4.0), Vector2(10.0, 8.0)), LxPalette.color("wine"))
	_ov.draw_rect(Rect2(o + Vector2(-5.0, -4.0), Vector2(10.0, 1.0)), LxPalette.color("apricot"))
	_ov.draw_rect(Rect2(o + Vector2(-5.0, 3.0), Vector2(10.0, 1.0)), LxPalette.color("dusk"))
	for i: int in 3:
		var lit: bool = Lx.state != null and bool(Lx.state.story_flags.get(BEACONS[i], false))
		var bx: Vector2 = o + Vector2(-4.0 + float(i) * 3.0, -1.0)
		_ov.draw_rect(Rect2(bx + Vector2(0.0, 1.0), Vector2(2.0, 1.0)), LxPalette.color("stone") if lit else LxPalette.color("night"))
		_ov.draw_rect(Rect2(bx, Vector2(2.0, 1.0)), LxPalette.color("gold") if lit else LxPalette.color("plum"))
		if lit:
			_ov.draw_rect(Rect2(bx + Vector2(0.0, -1.0), Vector2(1.0, 1.0)), LxPalette.color("cream"))


## The arrival flare over the lock: a ring of firelight bursting out and eight rays, then fading (palette steps).
func _draw_flare() -> void:
	var u: float = clampf(_flare_t / (FLARE_S + 0.9), 0.0, 1.0)
	var e: float = 1.0 - pow(1.0 - u, 2.0)
	var o: Vector2 = CENTER.round()
	var key: String = "cream" if u < 0.2 else ("gold" if u < 0.5 else ("apricot" if u < 0.75 else "coral"))
	# D10 INTEGRATE (BEACON's open item): the latch is 24 px from the map's east edge, where the camera clamps; its flare
	# fits the view: the ring stops short of the right edge and the rays fan out over the side the island is on.
	var room: float = 30.0
	if Lx.camera != null and is_instance_valid(Lx.camera):
		room = clampf(Lx.camera.global_position.x + 160.0 + LxView.pad() - o.x - 2.0, 12.0, 30.0)
	var r: float = roundf(lerpf(4.0, room, e))
	_ov.draw_arc(o, r, 0.0, TAU, 28, LxPalette.color(key), 2.0 if u < 0.35 else 1.0, false)
	if LxHudFx.flash_reduced():
		return
	var fan: float = TAU if room >= 30.0 else PI * 1.25 # the western five eighths when the right edge is close
	for i: int in 8:
		var a: float = (float(i) * TAU / 8.0 + 0.2) if fan >= TAU else (PI - fan * 0.5 + fan * float(i) / 7.0)
		var r0: float = 6.0 + e * 10.0
		for s: int in 3:
			_ov.draw_rect(Rect2((o + Vector2(cos(a), sin(a)) * (r0 + float(s) * 3.0 * (1.0 - u))).round(), Vector2.ONE), LxPalette.color(key))


## D10 INTEGRATE (BEACON's open item, agy: "the rope bridge's vertical planks still read as bars"): the painted deck
## alternates light and dark planks (mauve / plum, 4 px, 1 px seams), which reads as a barred gate at 1x in the night.
## On the floor, the dark planks are drawn the light planks' colour, so the deck reads as one walkway of boards with
## thin seams. Read from the ground art itself (no hand-placed pixels), only on the bridge east of the latch.
class _Deck extends Node2D:
	const AREA := Rect2(1236.0, 340.0, 44.0, 41.0)
	var _runs: Array[Rect2] = []

	func _ready() -> void:
		var tex: Texture2D = load("res://luxel/art/islands/1/overworld_ground.png") as Texture2D
		var img: Image = tex.get_image() if tex != null else null
		if img == null:
			return
		var plum: Color = LxPalette.color("plum")
		for x: int in range(int(AREA.position.x), mini(int(AREA.end.x), img.get_width())):
			var y0: int = -1
			for y: int in range(int(AREA.position.y), int(AREA.end.y) + 1):
				var is_plum: bool = y < int(AREA.end.y) and img.get_pixel(x, y).is_equal_approx(plum)
				if is_plum and y0 < 0:
					y0 = y
				elif not is_plum and y0 >= 0:
					_runs.append(Rect2(x, y0, 1, y - y0))
					y0 = -1
		queue_redraw()

	func _draw() -> void:
		var c: Color = LxPalette.color("mauve")
		for r: Rect2 in _runs:
			draw_rect(r, c)
