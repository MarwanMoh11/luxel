extends CanvasLayer
## Runs LUXEL ARCADE over the game without touching its state: the main scene is put to sleep (process disabled,
## its layers hidden, its sounds paused where they are), the arcade plays in its own SubViewport the size of the real view
## (320x180; wider on a phone, LxView: the cards keep their 320 layout, centred by LxView.centre_layer) (its own
## World2D, physics space and camera, so the jam's island never meets Bell Isle), and on leaving everything is put
## back as it was: the title, or Wick on the islet with the night exactly where he left it.
## Every key, pad and mouse event is taken here first and handed to the arcade (arcade_game.gd handle_event), so
## no main-game node sees input while the arcade is open.

const GAME := preload("res://luxel/arcade/arcade_game.gd")
const TOUCH := preload("res://luxel/arcade/arcade_touch.gd")
const LAYER := 120
const FADE_IN := 0.35

var from := "title" ## where leaving returns to: "title" or "island"
var main: Node ## the Luxel main scene (Lx.root)
var game: Node2D ## arcade_game.gd
var quiet := false ## checks: no sound
var _container: SubViewportContainer
var _viewport: SubViewport
var _bg: ColorRect
var _hidden: Array = [] # [CanvasItem or CanvasLayer, was visible]
var _paused: Array = [] # audio players this paused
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
	LxArcade.host = h
	main_node.get_tree().root.add_child(h)
	return h


func _ready() -> void:
	name = "LuxelArcade"
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_meta(LxCinematic.NATIVE, true) # covers the real screen itself: wide mode never centres this layer
	_suspend_main()
	_bg = ColorRect.new()
	_bg.color = LxPalette.PAL["void"]
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	_container = SubViewportContainer.new()
	_container.stretch = true
	_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_container)
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(LxView.size())
	_viewport.snap_2d_transforms_to_pixel = true
	_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_viewport.gui_disable_input = true
	_viewport.audio_listener_enable_2d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_container.add_child(_viewport)
	game = GAME.new()
	game.set("quiet", quiet)
	_viewport.add_child(game)
	game.connect("leave_requested", close)
	var touch: Node2D = TOUCH.new()
	touch.set("host", self)
	add_child(touch)
	_fit()
	get_tree().root.size_changed.connect(_fit)
	_container.modulate = Color(1, 1, 1, 0) # a short fade in from the night
	create_tween().tween_property(_container, "modulate:a", 1.0, FADE_IN)
	_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Leaves the arcade: the game wakes exactly as it was.
func close() -> void:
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
	return _container.position + Vector2(LxView.pad(), 0.0) if _container != null else Vector2.ZERO


func _process(_delta: float) -> void:
	LxView.refresh(get_window()) # the UI root that polls it sleeps while the arcade is open (a phone turned round)
	if _container.size != LxView.size():
		_fit()


func _fit() -> void:
	offset = Vector2.ZERO
	var size: Vector2 = get_viewport().get_visible_rect().size
	_bg.position = Vector2.ZERO
	_bg.size = size
	_container.size = LxView.size()
	_container.position = ((size - LxView.size()) * 0.5).floor()


func _input(event: InputEvent) -> void:
	if game == null:
		return
	if event is InputEventMouse and TOUCH.touchy():
		get_viewport().set_input_as_handled() # a finger's copy as a mouse: arcade_touch.gd reads the finger itself
		return
	var mouse: Vector2
	if event is InputEventMouse:
		mouse = (event as InputEventMouse).position - origin()
	else:
		mouse = get_viewport().get_mouse_position() - origin()
	game.call("handle_event", event, mouse)
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and game != null:
		game.call("focus_lost")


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
	for p in main.find_children("*", "AudioStreamPlayer", true, false):
		var a := p as AudioStreamPlayer
		if a.playing and not a.stream_paused:
			a.stream_paused = true
			_paused.append(a)
	for p in main.find_children("*", "AudioStreamPlayer2D", true, false):
		var a := p as AudioStreamPlayer2D
		if a.playing and not a.stream_paused:
			a.stream_paused = true
			_paused.append(a)


func _resume_main() -> void:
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
