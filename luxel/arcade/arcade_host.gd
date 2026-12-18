extends CanvasLayer
## Runs LUXEL ARCADE over the game without touching its state: the main scene is put to sleep (process disabled,
## its layers hidden, its sounds paused where they are), the arcade plays in its own SubViewport the size of the real view
## (320x180; wider on a phone, LxView: the cards keep their 320 layout, centred by LxView.centre_layer) (its own
## World2D, physics space and camera, so the arena never meets Bell Isle), and on leaving everything is put
## back as it was: the title, or Wick at the booth with the night exactly where he left it.
## Every key, pad and mouse event is taken here first and handed to the arcade (arcade_game.gd handle_event), so
## no main-game node sees input while the arcade is open.
## The way in and out (ARCWALK, arcade_door.gd): from the booth the island's last frame dives into the booth's little
## screen while the picture grows out of it; from elsewhere a CRT power-on. Leaving powers the picture off (and, from
## the booth, pulls back out of the screen) before the game wakes. While either plays the arcade takes no input; after
## the first time (LxArcade.door_seen) a press skips it.

const GAME := preload("res://luxel/arcade/arcade_game.gd")
const TOUCH := preload("res://luxel/arcade/arcade_touch.gd")
const DOOR := preload("res://luxel/arcade/arcade_door.gd")
const LAYER := 120

const MAIN_BUSES: PackedStringArray = ["LxMusic", "LxAmbience", "LxSfx", "LxUi"]

var from := "title" ## where leaving returns to: "title" or "island"
var main: Node ## the Luxel main scene (Lx.root)
var game: Node2D ## arcade_game.gd
var quiet := false ## checks: no sound
var _container: Control # the door animates this in world pixels
var _picture: SubViewportContainer
var _viewport: SubViewport
var _bg: ColorRect
var _under: Node2D
var _door: Node2D # arcade_door.gd
var _closing := false
var _revealed := false
var _hidden: Array = [] # [CanvasItem or CanvasLayer, was visible]
var _paused: Array = [] # audio players this paused
var _muted_buses: Array = [] # [bus_idx, was_muted]
var _main_mode: int = Node.PROCESS_MODE_INHERIT
var _mouse_mode: int = Input.MOUSE_MODE_VISIBLE


## Opens the arcade over `main_node`; `from_where` = "title" or "island".
static func open(main_node: Node, from_where: String, quiet_run := false) -> CanvasLayer:
	if LxArcade.running():
		return LxArcade.host as CanvasLayer
	var h: CanvasLayer = (load("res://luxel/arcade/arcade_host.gd") as GDScript).new()
	h.set("main", main_node)
	h.set("from", from_where)
	h.set("quiet", quiet_run)
	if LxView.look:
		h.set_meta(&"lx_world_scale", true)
		h.set_meta(LxCinematic.NATIVE, true)
	LxArcade.host = h
	main_node.get_tree().root.add_child(h)
	return h


func _ready() -> void:
	name = "LuxelArcade"
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not LxView.look: set_meta(LxCinematic.NATIVE, true) # classic phone view never centres this layer
	_suspend_main()
	_bg = ColorRect.new()
	_bg.color = LxPalette.PAL["void"]
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	_under = Node2D.new()
	_under.name = "DoorUnder"
	add_child(_under)
	_picture = SubViewportContainer.new()
	_picture.stretch = true
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_container = _picture
	if LxView.look:
		# Render once at art density. Keep the door, HUD and touch geometry in logical view units.
		_container = Control.new()
		_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_picture.scale = Vector2.ONE / GAME.DENSITY
		_container.add_child(_picture)
	add_child(_container)
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(LxView.size())
	_viewport.snap_2d_transforms_to_pixel = true
	_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_viewport.gui_disable_input = true
	_viewport.audio_listener_enable_2d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_picture.add_child(_viewport)
	game = GAME.new()
	game.set("quiet", quiet)
	_viewport.add_child(game)
	_mute_main_buses() # after game/fx copies user volume & mute from LxMusic/LxSfx onto the Arcade buses
	game.connect("leave_requested", close)
	_door = DOOR.new()
	_door.name = "Door"
	add_child(_door)
	_door.setup(self, _container, _under)
	_door.connect("finished", _on_door)
	var touch: Node2D = TOUCH.new()
	touch.set("host", self)
	add_child(touch)
	_fit()
	get_tree().root.size_changed.connect(_fit)
	_door.play_in(LxArcade.entry if from == "booth" else {})
	LxArcade.entry = {}
	_sting("coin_hi")
	_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Leaves the arcade: the power-off plays, then the game wakes exactly as it was.
func close() -> void:
	if _closing:
		return
	_closing = true
	_door.play_out()


## True while the way in or out plays (the arcade takes no input meanwhile).
func transitioning() -> bool:
	return _door != null and bool(_door.call("busy"))


func _on_door(mode: String) -> void:
	if mode == "in":
		LxArcade.note_door()
		_sting("ui_confirm")
	elif mode == "out":
		_finish_close()


func _sting(id: String) -> void:
	var fx: Object = game.get("fx") if game != null else null
	if fx != null and not quiet and fx.has_method("has_sound") and bool(fx.call("has_sound", id)):
		fx.call("play", id, 0.0)


## The way out is done: the game wakes.
func _finish_close() -> void:
	if LxArcade.host == self:
		LxArcade.host = null
	LxArcade.touch_move = Vector2.ZERO
	if get_tree().root.size_changed.is_connected(_fit):
		get_tree().root.size_changed.disconnect(_fit)
	_resume_main()
	Input.mouse_mode = _mouse_mode as Input.MouseMode
	queue_free()


## The top-left of the cards' centred 320x180 layout on the real screen (fingers and the mouse map through it).
func origin() -> Vector2:
	return _container.position + Vector2(LxView.pad(), LxView.pad_y()) if _container != null else Vector2.ZERO


func _process(_delta: float) -> void:
	LxView.refresh(get_window()) # the UI root that polls it sleeps while the arcade is open (a phone turned round)
	if _container.size != LxView.size() or (LxView.look and (offset != LxPresent.margin or scale.x != float(LxPresent.scale))):
		_fit()
	# leaving to somewhere without a booth screen: once the picture is a dot, the black fades to show the game
	if _closing and not _revealed and not bool(_door.get("dive")) and float(_door.get("t")) > DOOR.POWER_OFF:
		_revealed = true
		_bg.visible = false
		for pair: Array in _hidden:
			var n: Object = pair[0]
			if is_instance_valid(n):
				n.set("visible", bool(pair[1]))


func _fit() -> void:
	if not is_inside_tree():
		return # the window resized while the tree tears down (LxPresent's _exit_tree at quit)
	offset = Vector2.ZERO
	var size: Vector2 = get_viewport().get_visible_rect().size
	if LxView.look:
		scale = Vector2.ONE * LxPresent.scale
		offset = LxPresent.margin
		size = LxView.size()
		_picture.size = size * GAME.DENSITY
		game.call("fit_layers")
	_bg.position = Vector2.ZERO
	_bg.size = size
	_container.size = LxView.size()
	if not transitioning():
		_container.position = ((size - LxView.size()) * 0.5).floor()


## The host and touch node can receive input before the root's fill pass re-pushes it.
func local_point(point: Vector2, event: InputEvent) -> Vector2:
	if not LxView.look:
		return point
	var raw := point if event.has_meta(LxPresent.REPUSHED) else LxPresent.unmagnify(point)
	return transform.affine_inverse() * raw


func _input(event: InputEvent) -> void:
	if game == null:
		return
	if transitioning() or _closing:
		get_viewport().set_input_as_handled() # nothing reaches the arcade or the game while the door plays
		if LxArcade.door_seen() and event.is_pressed() and not event.is_echo() and not (event is InputEventMouseMotion):
			_door.call("skip")
		return
	if event is InputEventMouse and TOUCH.touchy():
		get_viewport().set_input_as_handled() # a finger's copy as a mouse: arcade_touch.gd reads the finger itself
		return
	var mouse: Vector2
	if event is InputEventMouse:
		mouse = local_point((event as InputEventMouse).position, event) - origin()
	else:
		mouse = local_point(get_viewport().get_mouse_position(), event) - origin()
	game.call("handle_event", event, mouse)
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and game != null:
		game.call("focus_lost")


func _exit_tree() -> void:
	_unmute_main_buses()


func _suspend_main() -> void:
	if main == null or not is_instance_valid(main):
		return
	_main_mode = main.process_mode
	main.process_mode = Node.PROCESS_MODE_DISABLED
	for n in main.get_children():
		if n is CanvasLayer:
			_hidden.append([n, (n as CanvasLayer).visible])
			(n as CanvasLayer).visible = false
		elif n is CanvasItem:
			_hidden.append([n, (n as CanvasItem).visible])
			(n as CanvasItem).visible = false
	var tree_root: Node = get_tree().root if get_tree() != null else main
	for cls: String in ["AudioStreamPlayer", "AudioStreamPlayer2D"]:
		for p in tree_root.find_children("*", cls, true, false):
			if p == self or is_ancestor_of(p):
				continue
			if bool(p.get("playing")) and not bool(p.get("stream_paused")):
				var bus_name: String = str(p.get("bus"))
				if bus_name == "LxUi" or not main.is_ancestor_of(p):
					p.call("stop") # transient UI/root click: never replay stale tail on exit
				else:
					p.set("stream_paused", true)
					_paused.append(p)


func _mute_main_buses() -> void:
	_muted_buses.clear()
	for bus_name: String in MAIN_BUSES:
		var idx: int = AudioServer.get_bus_index(bus_name)
		if idx >= 0:
			_muted_buses.append([idx, AudioServer.is_bus_mute(idx)])
			AudioServer.set_bus_mute(idx, true)


func _unmute_main_buses() -> void:
	for pair: Array in _muted_buses:
		var idx: int = int(pair[0])
		if idx >= 0 and idx < AudioServer.bus_count:
			AudioServer.set_bus_mute(idx, bool(pair[1]))
	_muted_buses.clear()


func _resume_main() -> void:
	_unmute_main_buses()
	for pair: Array in _hidden:
		var n: Object = pair[0]
		if is_instance_valid(n):
			n.set("visible", bool(pair[1]))
	_hidden.clear()
	for a: Object in _paused:
		if is_instance_valid(a):
			a.set("stream_paused", false)
	_paused.clear()
	if main != null and is_instance_valid(main):
		main.process_mode = _main_mode as Node.ProcessMode
