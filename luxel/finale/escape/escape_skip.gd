class_name LxEscapeSkip
extends CanvasLayer
## Hold-to-skip overlay on layer 11 for LxEscape, active only after the first viewing
## (LxFinale.flag(LxEscape.FLAG_SEEN)). Matches LxPipIntroOverlay's pixel chevrons in the
## bottom letterbox bar; hides whenever paused or not in PLAY flow.

const SKIP_KEYS: Array[int] = [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_E]
const GLYPH_O: Vector2 = Vector2(300.0, 169.0)
const CHEVRON: Array[int] = [0, 1, 2, 3, 2, 1, 0]
const HOLD_S: float = 0.65
const SHOW_AT: float = 0.60
const FADE_IN_S: float = 0.30

var owner_escape: Node = null
var enabled_skip: bool = false
var hold_t: float = 0.0
var on_skip: Callable = Callable()

var _held: Dictionary = {}
var _draw_node: Node2D = null


func _ready() -> void:
	name = "LxEscapeSkip"
	layer = 11
	process_mode = Node.PROCESS_MODE_ALWAYS
	_draw_node = Node2D.new()
	_draw_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_draw_node)
	_draw_node.draw.connect(_draw_ui)
	visible = false


func _process(dt: float) -> void:
	if not enabled_skip or owner_escape == null or not is_instance_valid(owner_escape):
		visible = false
		return
	var in_play: bool = _is_in_play()
	var t_now: float = float(owner_escape.get("t"))
	var show: bool = in_play and t_now >= SHOW_AT
	if not show and not _held.is_empty():
		release_all()
	visible = show
	if show:
		if LxTouchUi.skip_pressed(self) or not _held.is_empty():
			hold_t = minf(HOLD_S, hold_t + dt)
			if hold_t >= HOLD_S and on_skip.is_valid():
				release_all()
				on_skip.call()
				return
		else:
			hold_t = maxf(0.0, hold_t - dt * 2.5)
		_draw_node.queue_redraw()


func release_all() -> void:
	_held.clear()
	hold_t = 0.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		release_all()


func _input(event: InputEvent) -> void:
	if not enabled_skip or not visible:
		return
	# The touch layer owns HOLD TO SKIP and II. A pause tap must never also count as a skip.
	if LxTouchUi.on() and (event is InputEventScreenTouch or event is InputEventMouseButton): return
	var id: String = _skip_id(event)
	if id.is_empty():
		return
	if event.is_pressed():
		if event is InputEventKey and (event as InputEventKey).echo:
			return
		_held[id] = true
		get_viewport().set_input_as_handled()
	elif _held.has(id):
		_held.erase(id)
		if _held.is_empty():
			hold_t = 0.0
		get_viewport().set_input_as_handled()


func _skip_id(event: InputEvent) -> String:
	if event is InputEventKey:
		var kc: int = (event as InputEventKey).keycode
		return ("k%d" % kc) if kc in SKIP_KEYS else ""
	if event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		return ("j%d_%d" % [jb.device, jb.button_index]) if jb.button_index in [JOY_BUTTON_A, JOY_BUTTON_B] else ""
	if event is InputEventScreenTouch:
		return "t%d" % (event as InputEventScreenTouch).index
	if event is InputEventMouseButton:
		return "m1" if (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT else ""
	return ""


func _is_in_play() -> bool:
	if Lx.root == null or not is_instance_valid(Lx.root):
		return true
	var main := Lx.root as LxMain
	if main == null:
		return true
	return main.flow == LxMain.Flow.PLAY and not get_tree().paused


func _draw_ui() -> void:
	if owner_escape == null or not is_instance_valid(owner_escape):
		return
	var t_now: float = float(owner_escape.get("t"))
	var appear: float = clampf((t_now - SHOW_AT) / FADE_IN_S, 0.0, 1.0)
	var dim: Color = LxPalette.fade_step(appear, "mauve")
	if dim.a <= 0.0:
		return
	var fill: float = clampf(hold_t / HOLD_S, 0.0, 1.0)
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
	var by: float = GLYPH_O.y + 9.0
	_draw_node.draw_rect(Rect2(Vector2(GLYPH_O.x, by), Vector2(width, 1.0)), LxPalette.fade_step(appear, "dusk"))
	if cut > 0.0:
		_draw_node.draw_rect(Rect2(Vector2(GLYPH_O.x, by), Vector2(cut, 1.0)), lit)
