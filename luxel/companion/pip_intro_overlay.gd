class_name LxPipIntroOverlay
extends CanvasLayer
## Screen layer of Pip's arrival scene (LxPipIntro): the hold-to-skip chevrons in the bottom letterbox bar
## and the held-skip-input tracking. Refreshed every frame (also while the sim is paused): it hides whenever
## a modal is open or the flow is not PLAY, so it never draws over the pause menu, map, options or shop, and
## it tells the intro to tear down when the flow leaves the game (quit to title, ending).

const SKIP_KEYS: Array[int] = [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_E]
const GLYPH_O: Vector2 = Vector2(300.0, 169.0) # inside the bottom bar (y 164-180), right side
const CHEVRON: Array[int] = [0, 1, 2, 3, 2, 1, 0] # x offset per row; each row is 2 px wide
const FADE_IN_S: float = 0.3

var intro: LxPipIntro = null

var _held: Dictionary = {} ## skip inputs pressed while the skip window was open and not released yet
var _draw_node: Node2D = null


func _ready() -> void:
	name = "PipIntroUi"
	layer = 11
	process_mode = Node.PROCESS_MODE_ALWAYS
	_draw_node = Node2D.new()
	_draw_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_draw_node)
	_draw_node.draw.connect(_draw_ui)
	visible = false


func _process(_delta: float) -> void:
	refresh()


## Visibility and teardown; public so tests can run it without waiting for a frame.
func refresh() -> void:
	if intro == null or not is_instance_valid(intro):
		return
	var fl: int = intro.flow_id()
	if fl not in [2, 3, 4, 5] and intro.is_scene_live(): # PLAY, PAUSE, MAP, REST_SHOP
		intro.teardown(false)
	var show: bool = intro.is_letterboxed() and fl == 2 and not intro.modal_open()
	if not show and not _held.is_empty():
		release_all()
	if visible != show:
		visible = show
	if show:
		_draw_node.queue_redraw()


func is_held() -> bool:
	if LxTouchUi.on() and is_instance_valid(intro) and intro.skip_glyph_visible():
		if LxTouchUi.skip_pressed(self): return true
		intro.reset_skip_hold()
	return not _held.is_empty()


func release_all() -> void:
	_held.clear()
	if intro != null and is_instance_valid(intro):
		intro.reset_skip_hold()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		release_all()


func _input(event: InputEvent) -> void:
	# The touch layer owns HOLD TO SKIP and II. A pause tap must never also count as a skip.
	if LxTouchUi.on() and (event is InputEventScreenTouch or event is InputEventMouseButton): return
	var id: String = _skip_id(event)
	if id.is_empty() or intro == null or not is_instance_valid(intro):
		return
	if event.is_pressed():
		if (event is InputEventKey and (event as InputEventKey).echo) or not intro.skip_window_open():
			return
		_held[id] = true
		get_viewport().set_input_as_handled()
	elif _held.has(id):
		_held.erase(id)
		if _held.is_empty():
			intro.reset_skip_hold() # a tap does nothing
		get_viewport().set_input_as_handled()


func _skip_id(event: InputEvent) -> String:
	if event is InputEventKey:
		var kc: int = (event as InputEventKey).keycode
		return ("k%d" % kc) if kc in SKIP_KEYS else ""
	if event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		return ("j%d_%d" % [jb.device, jb.button_index]) if jb.button_index in [JOY_BUTTON_A, JOY_BUTTON_B] else ""
	if event is InputEventScreenTouch: # a held finger skips too (also without mouse emulation)
		return "t%d" % (event as InputEventScreenTouch).index
	if event is InputEventMouseButton:
		return "m1" if (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT else ""
	return ""


## Two ">" chevrons, 2 px strokes, 7 px tall, in the bottom bar; they fill left to right with the hold.
func _draw_ui() -> void:
	if intro == null or not is_instance_valid(intro) or not intro.skip_glyph_visible():
		return
	var appear: float = clampf((intro.t - LxPipIntro.SKIP_GLYPH_T) / FADE_IN_S, 0.0, 1.0)
	var dim: Color = LxPalette.fade_step(appear, "mauve")
	if dim.a <= 0.0:
		return
	var fill: float = intro.skip_hold_ratio()
	var lit: Color = LxPalette.PAL["cream"] as Color if fill >= 1.0 else LxPalette.PAL["gold"] as Color
	var width: float = 11.0
	var cut: float = roundf(fill * width)
	for ci: int in range(2):
		var x0: float = GLYPH_O.x + float(ci) * 6.0
		for row: int in range(CHEVRON.size()):
			for sx: int in range(2):
				var x: float = x0 + float(CHEVRON[row] + sx)
				var c: Color = lit if (x - GLYPH_O.x) < cut else dim
				_draw_node.draw_rect(Rect2(Vector2(x, GLYPH_O.y + float(row)), Vector2.ONE), c)
	var by: float = GLYPH_O.y + 9.0 # the hold bar under the chevrons
	_draw_node.draw_rect(Rect2(Vector2(GLYPH_O.x, by), Vector2(width, 1.0)), LxPalette.fade_step(appear, "dusk"))
	if cut > 0.0:
		_draw_node.draw_rect(Rect2(Vector2(GLYPH_O.x, by), Vector2(cut, 1.0)), lit)
