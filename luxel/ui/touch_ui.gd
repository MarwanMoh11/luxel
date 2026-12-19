class_name LxTouchUi
extends RefCounted
## Touch helpers for menus on a phone (no keys, no mouse; a tap arrives as an emulated left click):
## touch wording for key hints, tappable pills, invisible slack on small targets, drag-to-scroll, and a
## guard so the tap that closes a menu never reaches the gameplay touch overlay.

const MIN_SIDE: float = 14.0 ## hit targets grow to at least this (view px; 1 px = 2 pt on an iPhone)
const PILL_H: float = 11.0
const PILL_GAP: float = 3.0
const SCROLL_STEP: float = 10.0 ## view px of finger travel per list row
## Hint id -> its touch wording (luxel/data/packs/touch_menus.json).
const HINTS: Dictionary = {
	"PAUSE_HINT": "TOUCH_PAUSE_HINT", "TITLE_PROMPT": "TOUCH_TITLE_PROMPT", "SLOT_HINT": "TOUCH_SLOT_HINT",
	"JOURNAL_HINT": "TOUCH_JOURNAL_HINT", "JOURNAL_HINT_ONE": "TOUCH_JOURNAL_HINT",
	"PANES_HINT_EDIT": "TOUCH_PANES_HINT", "SHOP_PAGE_HINT": "TOUCH_SHOP_HINT", "SHOP_BUY_HINT": "TOUCH_SHOP_HINT",
	"DEATH_RETRY_HINT": "TOUCH_DEATH_RETRY_HINT", "DEATH_TITLE_HINT": "TOUCH_DEATH_TITLE_HINT",
	"RESULTS_HINT": "TOUCH_RESULTS_HINT", "CREDITS_HINT": "TOUCH_CREDITS_HINT", "INTRO_SKIP": "TOUCH_SKIP_HINT",
	"ISL8_MENU_CONTROLS": "TOUCH_TOLL_HINT", "HUB_REMATCH_HINT": "TOUCH_REMATCH_HINT", "HUB_MUSIC_HINT": "TOUCH_MUSIC_HINT",
	"MAP_FOOT_LOOK": "TOUCH_MAP_LOOK", "MAP_FOOT_PICK": "TOUCH_MAP_PICK", "OPT_HINT": "TOUCH_OPT_HINT",
}
## Cards share this corner for SKIP or TITLE, clear of scrolling names.
const SKIP_RECT := Rect2(270.0, 3.0, 44.0, 11.0)


static func on() -> bool:
	return Lx.input != null and Lx.input.is_touch()


## The hint for `id`, in touch words on a touch device.
static func hint(id: String) -> String:
	if on() and HINTS.has(id):
		return LxStrings.text(str(HINTS[id]))
	return LxFolkData.tr_id(id)


## On touch, a target smaller than MIN_SIDE grows (centred) to it; the drawn size never changes.
static func fit(r: Rect2) -> Rect2:
	if not on():
		return r
	var gx: float = maxf(0.0, MIN_SIDE - r.size.x) * 0.5
	var gy: float = maxf(0.0, MIN_SIDE - r.size.y) * 0.5
	return r.grow_individual(gx, gy, gx, gy)


static func hits(r: Rect2, p: Vector2) -> bool:
	return fit(r).has_point(p)


static func draw_results_buttons(ci: CanvasItem) -> void:
	draw_pill(ci, SKIP_RECT, LxStrings.text("TOUCH_TITLE"))
	draw_pill(ci, Rect2(126, 151, 68, 11), hint("RESULTS_HINT"), true)


static func draw_skip_hint(ci: CanvasItem, at: Vector2) -> void:
	if on():
		draw_pill(ci, SKIP_RECT, LxStrings.text("TOUCH_SKIP"))
	else:
		LxPixelFont.draw_right(ci, hint("INTRO_SKIP"), at.x, at.y, LxPalette.PAL["mauve"], 1)


## A left press (a tap on touch) inside `r` (with slack).
static func tapped(event: InputEvent, r: Rect2) -> bool:
	var mb: InputEventMouseButton = event as InputEventMouseButton
	return mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and hits(r, mb.position)


## Rects for a row of pills (labels already translated) centred on cx, top at y.
static func pill_rects(labels: Array, cx: float, y: float) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var total: float = -PILL_GAP
	for l: Variant in labels:
		total += float(LxPixelFont.width(str(l), 1)) + 8.0 + PILL_GAP
	var x: float = roundf(cx - total * 0.5)
	for l: Variant in labels:
		var w: float = float(LxPixelFont.width(str(l), 1)) + 8.0
		out.append(Rect2(x, y, w, PILL_H))
		x += w + PILL_GAP
	return out


static func draw_pill(ci: CanvasItem, r: Rect2, label: String, hot: bool = false) -> void:
	LxPixelFont.draw_panel(ci, r, "plum" if hot else "night", "gold" if hot else "mauve", "void")
	LxPixelFont.draw_centered(ci, label, r.get_center().x, r.position.y + 3.0, LxPalette.PAL["gold" if hot else "cream"] as Color, 1)


## Index of the pill under p (with slack), or -1.
static func pill_at(rects: Array[Rect2], p: Vector2) -> int:
	for i: int in range(rects.size()):
		if hits(rects[i], p):
			return i
	return -1


## Turns vertical finger drags into list steps (+1 = show later rows). One per scrolling screen.
class DragScroll:
	extends RefCounted
	var _acc: float = 0.0

	## Rows to scroll for this event (0 for anything but a ScreenDrag). Finger up = later rows.
	func feed(event: InputEvent, step: float = SCROLL_STEP) -> int:
		if event is InputEventScreenTouch:
			_acc = 0.0
			return 0
		var d: InputEventScreenDrag = event as InputEventScreenDrag
		if d == null:
			return 0
		_acc -= d.relative.y
		var n: int = int(_acc / step)
		_acc -= float(n) * step
		return n


## Added last under LxUiRoot so its _input runs before the touch overlay's. (1) When a tap closes a menu (the
## overlay was off last frame and is live now), that finger is swallowed, so it never also walks, aims, or
## reopens the map/pause from the overlay's corner zones. (2) While a hub or toll menu is open (they are not
## LxUiRoot screens, so the overlay stays live under them), touches go to that menu, never the overlay.
class TapGuard:
	extends Node
	var overlay: Node = null
	var _live_before: bool = true
	var _eat: int = -1

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _process(_delta: float) -> void:
		_live_before = _live()

	func _live() -> bool:
		return overlay != null and is_instance_valid(overlay) and bool(overlay.call("_active")) and not _side_menu_open()

	static func _side_menu_open() -> bool:
		var tm: LxTollMenu = LxTollMenu.active_instance
		return LxHubMenuHost.is_any_open() or (tm != null and is_instance_valid(tm) and tm.is_open())

	func _input(event: InputEvent) -> void:
		if not (event is InputEventScreenTouch or event is InputEventScreenDrag):
			return
		if _side_menu_open():
			if LxHubMenuHost.is_any_open():
				LxHubMenuHost.active._active_panel.call("handle_menu_input", LxView.shift_event(event, LxHubMenuHost.active.offset.x))
			get_viewport().set_input_as_handled()
			return
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st != null and st.pressed and not _live_before and _live():
			_eat = st.index
		var idx: int = st.index if st != null else (event as InputEventScreenDrag).index
		if idx == _eat:
			if st != null and not st.pressed:
				_eat = -1
			get_viewport().set_input_as_handled()


## Request a button only during the scene's own skip window. The scene keeps its timing and
## first-view rules. A held finger belongs to one scene, never the one that follows.
static func skip_pressed(scene: Object, tap: bool = false) -> bool:
	if not on() or not is_instance_valid(Lx.ui):
		return false
	var button := Lx.ui.get_node_or_null("TouchCutscene") as Cutscene
	return button != null and button.request(scene.get_instance_id(), tap)


class Cutscene:
	extends CanvasLayer
	var canvas := Node2D.new()
	var _owner_id: int = 0
	var _last_frame: int = -10
	var _finger: int = -1
	var _tap: bool = false
	var _pressed: bool = false
	var _pause: bool = false

	func _ready() -> void:
		layer = 29 # above finale art and letterboxing, below the end card
		visible = false
		add_child(canvas)
		canvas.draw.connect(_draw_buttons)

	func request(id: int, tap: bool) -> bool:
		if id != _owner_id or tap != _tap:
			_release()
		_owner_id = id
		_tap = tap
		_last_frame = Engine.get_physics_frames()
		var down := _finger >= 0 or _pressed
		_pressed = false
		return down

	func _release() -> void:
		_finger = -1
		_pressed = false
		_owner_id = 0

	func _notification(what: int) -> void:
		if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
			_release()

	func _process(_dt: float) -> void:
		if not LxTouchUi.on() or not is_instance_valid(Lx.root) or Lx.root.get("flow") != LxMain.Flow.PLAY \
				or Lx.ui.is_modal_open() or get_tree().paused or LxArcade.running():
			visible = false
			_release()
			return
		if Engine.get_physics_frames() - _last_frame > 1:
			_release()
		_pause = Lx.input.is_cinematic_hold()
		visible = _pause or _owner_id != 0
		if visible:
			LxView.centre_layer(self)
			canvas.queue_redraw()

	func skip_rect() -> Rect2:
		return Rect2(248.0 - maxf(0.0, LxView.safe_r - LxView.ui_pad()), 3.0 + LxView.safe_t, 64.0, 12.0)

	func pause_rect() -> Rect2:
		return Rect2(8.0 + maxf(0.0, LxView.safe_l - LxView.ui_pad()), 3.0 + LxView.safe_t, 24.0, 12.0)

	func _draw_buttons() -> void:
		if _pause:
			LxTouchUi.draw_pill(canvas, pause_rect(), "II")
		if _owner_id != 0:
			LxTouchUi.draw_pill(canvas, skip_rect(), "SKIP" if _tap else "HOLD TO SKIP", _finger >= 0)

	func _input(event: InputEvent) -> void:
		if not visible or not event is InputEventScreenTouch or get_tree().paused:
			return
		var e := LxView.local_event(canvas, event) as InputEventScreenTouch
		if not e.pressed:
			if e.index != _finger: return
			_finger = -1
		elif _pause and LxTouchUi.hits(pause_rect(), e.position):
			Lx.input.touch_emit_action("lx_pause")
		elif _owner_id != 0 and LxTouchUi.hits(skip_rect(), e.position):
			_finger = e.index
			_pressed = true
		else:
			return
		get_viewport().set_input_as_handled()
