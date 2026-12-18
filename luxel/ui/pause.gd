class_name LxPauseMenu
extends Node2D
const LxUiJuiceRef := preload("res://luxel/ui/ui_juice.gd")
## Pause overlay: Resume, Options, Retry Checkpoint, Title. Map, Journal and Panes live only in the tab bar above
## (LxUiNav); the arrows move into it and Enter/A opens the highlighted tab, Q/E or LB/RB open the previous / next tab
## at once, mouse clicks it.

signal resume_requested()
signal map_requested()
signal journal_requested()
signal panes_requested()
signal options_requested()
signal retry_checkpoint_requested()
signal title_requested()

const ITEMS: Array[String] = [
	"PAUSE_RESUME",
	"PAUSE_OPTIONS",
	"PAUSE_RETRY",
	"PAUSE_TITLE_BTN",
]
## Demo builds add SEND FEEDBACK before TITLE (the stranger test: reachable at any time, not only at the end card).
const ITEMS_DEMO: Array[String] = [
	"PAUSE_RESUME",
	"PAUSE_OPTIONS",
	"PAUSE_RETRY",
	"DEMO_FEEDBACK",
	"PAUSE_TITLE_BTN",
]

const PANEL_RECT := Rect2(70.0, 26.0, 180.0, 114.0)

var _idx: int = 0
var _tab: int = -1 ## highlighted tab in the bar (1 MAP, 2 JOURNAL, 3 PANES); -1 = the list has focus
var _elapsed: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func open() -> void:
	_idx = 0
	_tab = -1
	_elapsed = 0.0
	visible = true
	_play_ui_sfx("ui_pause")
	queue_redraw()


func close() -> void:
	visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	_elapsed += delta
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	event = LxView.local_event(self, event) # wide mode: the UI layer sits LxView.pad() px right (the UI scale: UI.md)
	if not visible:
		return
	if LxUiNav.handle_tab_bar_key(event, 3):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		var p: Vector2 = (event as InputEventMouseMotion).position
		for ti: int in range(1, LxUiNav.tab_count()):
			if LxUiNav.tab_rect(ti).has_point(p):
				if _tab != ti:
					_tab = ti
					_play_ui_sfx("ui_move")
					queue_redraw()
				return
		for i: int in range(items().size()):
			if _row_rect(i).has_point(p):
				if _idx != i or _tab >= 0:
					_idx = i
					_tab = -1
					_play_ui_sfx("ui_move")
					queue_redraw()
				return
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if LxUiNav.handle_tab_bar_click(mb.position, 3):
				get_viewport().set_input_as_handled()
				return
			for i: int in range(items().size()):
				if LxTouchUi.hits(_row_rect(i), mb.position):
					_idx = i
					_activate(_idx)
					get_viewport().set_input_as_handled()
					return
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			_play_ui_sfx("ui_back")
			resume_requested.emit()
			get_viewport().set_input_as_handled()
		return

	var tabs_n: int = LxUiNav.tab_count() # D11: no PANES tab in the demo
	# Q/E and LB/RB switch tabs straight away (blind review 2026-12-04: they only moved the highlight, so the page
	# never changed); the arrows still walk the bar and Enter opens.
	if _key_just(event, KEY_Q) or _joy_btn(event, JOY_BUTTON_LEFT_SHOULDER):
		_open_tab(tabs_n - 1)
		get_viewport().set_input_as_handled()
	elif _key_just(event, KEY_E) or _joy_btn(event, JOY_BUTTON_RIGHT_SHOULDER):
		_open_tab(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("lx_move_left") or _key_just(event, KEY_LEFT):
		_tab = tabs_n - 1 if _tab <= 1 else _tab - 1
		_play_ui_sfx("ui_move")
		queue_redraw()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("lx_move_right") or _key_just(event, KEY_RIGHT):
		_tab = 1 if (_tab < 1 or _tab >= tabs_n - 1) else _tab + 1
		_play_ui_sfx("ui_move")
		queue_redraw()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("lx_move_up") or _key_just(event, KEY_UP):
		if _tab >= 0:
			_tab = -1
			_idx = items().size() - 1
		elif _idx == 0:
			_tab = 1
		else:
			_idx -= 1
		_play_ui_sfx("ui_move")
		queue_redraw()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("lx_move_down") or _key_just(event, KEY_DOWN):
		if _tab >= 0:
			_tab = -1
			_idx = 0
		elif _idx == items().size() - 1:
			_tab = 1
		else:
			_idx += 1
		_play_ui_sfx("ui_move")
		queue_redraw()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("lx_ui_accept") or _key_just(event, KEY_ENTER) or _key_just(event, KEY_SPACE):
		if _tab >= 1:
			_open_tab(_tab)
		else:
			_activate(_idx)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("lx_ui_cancel") or event.is_action_pressed("lx_pause") or _key_just(event, KEY_ESCAPE):
		_play_ui_sfx("ui_back")
		resume_requested.emit()
		get_viewport().set_input_as_handled()


static func items() -> Array[String]:
	return ITEMS_DEMO if LxDemo.active() else ITEMS


func _activate(i: int) -> void:
	_play_ui_sfx("ui_confirm")
	var all: Array[String] = items()
	match all[clampi(i, 0, all.size() - 1)]:
		"PAUSE_RESUME": resume_requested.emit()
		"PAUSE_OPTIONS": options_requested.emit()
		"PAUSE_RETRY": retry_checkpoint_requested.emit()
		"DEMO_FEEDBACK": LxDemoFeedback.open_form("pause")
		"PAUSE_TITLE_BTN": title_requested.emit()


## Same route as clicking the tab (LxUiRoot.switch_pause_tab); the signals stay for callers without a UI root.
func _open_tab(t: int) -> void:
	_play_ui_sfx("ui_confirm")
	if Lx.ui != null and Lx.ui.has_method("switch_pause_tab") and t >= 0 and t < LxUiNav.TAB_TARGETS.size():
		Lx.ui.call("switch_pause_tab", LxUiNav.TAB_TARGETS[t])
		return
	match t:
		1: map_requested.emit()
		2: journal_requested.emit()
		3: panes_requested.emit()


func _draw() -> void:
	_draw_dimmed_frame()
	var isl: int = Lx.state.island_id if Lx.state != null else 1
	var bkey: String = LxBiomePalette.key(isl, "border")
	LxPixelFont.draw_panel(self, PANEL_RECT, "dusk", bkey, "night")
	_draw_brass_filigree(isl)
	LxUiNav.draw_pause_tab_bar(self, 3, _tab)
	var b_hi: Color = LxBiomePalette.col(isl, "hi")
	LxHudFx.draw_biome_crest(self, isl, Vector2(PANEL_RECT.position.x + 14.0, PANEL_RECT.position.y + 12.0), b_hi, LxPalette.PAL["cream"] as Color)
	LxHudFx.draw_biome_crest(self, isl, Vector2(PANEL_RECT.end.x - 15.0, PANEL_RECT.position.y + 12.0), b_hi, LxPalette.PAL["cream"] as Color)
	LxPixelFont.draw_centered(self, LxStrings.text("PAUSE_TITLE"), 160.0, PANEL_RECT.position.y + 8.0, LxPalette.PAL["gold"], 2)
	_draw_status_ribbon(isl)
	for i: int in range(items().size()):
		var r: Rect2 = _row_rect(i)
		var sel: bool = i == _idx and _tab < 0
		if sel:
			LxPixelFont.draw_panel(self, r, "plum", bkey, "night")
			_draw_wick_lantern(r.position.x + 5.0, r.position.y + 2.0)
			_draw_wick_lantern(r.end.x - 12.0, r.position.y + 2.0)
		var col: Color = LxPalette.PAL["gold"] if sel else LxPalette.PAL["cream"]
		LxPixelFont.draw_centered(self, LxFolkData.tr_id(items()[i]), r.get_center().x, r.position.y + 3.0, col, 1)
	LxPixelFont.draw_centered(self, LxTouchUi.hint("PAUSE_HINT"), 160.0, PANEL_RECT.end.y - 11.0, LxPalette.PAL["stone"], 1)
	var sold_n: int = LxSold.current().get_sold_count()
	if sold_n > 0:
		LxHudOverlays.draw_sold_badge(self, Vector2(PANEL_RECT.end.x - 6.0, PANEL_RECT.position.y - 4.0), sold_n, true, true)


func _draw_status_ribbon(isl: int) -> void:
	var rib := Rect2(PANEL_RECT.position.x + 10.0, PANEL_RECT.position.y + 25.0, PANEL_RECT.size.x - 20.0, 11.0)
	LxPixelFont.draw_panel(self, rib, "night", "dusk", "void")
	var data: Dictionary = Lx.get_island_data(isl)
	var isl_name: String = LxStrings.sanitize(str(data.get("name", "")), 20)
	var left_txt: String = LxStrings.fmt("MAP_ISLAND_FMT", [isl, isl_name])
	var b_glow: Color = LxBiomePalette.col(isl, "glow")
	LxPixelFont.draw_left(self, left_txt, Vector2(rib.position.x + 4.0, rib.position.y + 3.0), b_glow, 1)
	var beacons: int = _count_beacons(isl)
	var relit: bool = Lx.state != null and Lx.state.relit_islands.has(isl)
	var b_txt: String = LxStrings.fmt("MAP_BEACONS", [beacons])
	var b_short: String = LxStrings.fmt("MAP_WS_COUNT_FMT", [beacons, 3])
	var b_col: Color = LxPalette.PAL["lime"] if relit else LxPalette.PAL["cream"]
	var left_w: float = float(LxPixelFont.width(left_txt, 1))
	var right_w: float = float(LxPixelFont.width(b_txt, 1))
	var avail_w: float = rib.size.x - 25.0
	if left_w + right_w + 6.0 <= avail_w:
		LxPixelFont.draw_right(self, b_txt, rib.end.x - 21.0, rib.position.y + 3.0, b_col, 1)
	elif left_w + float(LxPixelFont.width(b_short, 1)) + 3.0 <= avail_w:
		LxPixelFont.draw_right(self, b_short, rib.end.x - 21.0, rib.position.y + 3.0, b_col, 1)
	for bk: int in range(3):
		var bx: float = rib.end.x - 18.0 + float(bk) * 5.0
		var lit_b: bool = bk < beacons
		draw_rect(Rect2(bx, rib.position.y + 3.0, 4.0, 4.0), b_glow if lit_b else LxPalette.PAL["void"])
		draw_rect(Rect2(bx + 1.0, rib.position.y + 4.0, 2.0, 2.0), LxPalette.PAL["cream" if lit_b else "mauve"])


func _count_beacons(isl_id: int) -> int:
	if Lx.state == null:
		return 0
	var count: int = 0
	var p1: String = "isl%d_" % isl_id
	var p2: String = "%d:" % isl_id
	var p3: String = "beacon_%d_" % isl_id
	var p4: String = "beacon_isl%d_" % isl_id
	for b: String in Lx.state.lit_beacons:
		if b.begins_with(p1) or b.begins_with(p2) or b.begins_with(p3) or b.begins_with(p4) or (isl_id == 1 and b in ["beacon_orchard", "beacon_observatory", "beacon_bridge"]):
			count += 1
	return mini(count, 3)


func _draw_dimmed_frame() -> void:
	var v: Color = LxPalette.PAL["void"]
	var n: Color = LxPalette.PAL["night"]
	# Subtle pixel-stepped atmospheric frame border on viewport edges.
	var sr: Rect2 = LxView.screen_rect(self) # the real screen edges (wide mode and the wide look reach past 0..320 x 0..180)
	var l: float = sr.position.x
	var r: float = sr.end.x
	var t: float = sr.position.y
	var b: float = sr.end.y
	draw_rect(Rect2(l, t, r - l, 2.0), v)
	draw_rect(Rect2(l, b - 2.0, r - l, 2.0), v)
	draw_rect(Rect2(l, t + 2.0, 2.0, b - t - 4.0), v)
	draw_rect(Rect2(r - 2.0, t + 2.0, 2.0, b - t - 4.0), v)
	for c: Vector2 in [Vector2(l + 2.0, t + 2.0), Vector2(r - 6.0, t + 2.0), Vector2(l + 2.0, b - 6.0), Vector2(r - 6.0, b - 6.0)]:
		draw_rect(Rect2(c, Vector2(4.0, 4.0)), n)
	# Recessed drop shadow + outer void rim behind pause panel.
	draw_rect(Rect2(PANEL_RECT.position + Vector2(3.0, 3.0), PANEL_RECT.size), v)
	draw_rect(PANEL_RECT.grow(1.0), v)


func _draw_brass_filigree(isl: int) -> void:
	var p: Vector2 = PANEL_RECT.position
	var e: Vector2 = PANEL_RECT.end
	var gold: Color = LxBiomePalette.col(isl, "hi")
	var apr: Color = LxBiomePalette.col(isl, "mid")
	var dusk: Color = LxPalette.PAL["dusk"]
	var night: Color = LxPalette.PAL["night"]
	# Corner brass brackets (gold tips + apricot arms).
	draw_rect(Rect2(p.x + 1.0, p.y + 1.0, 6.0, 1.0), apr)
	draw_rect(Rect2(p.x + 1.0, p.y + 1.0, 1.0, 6.0), apr)
	draw_rect(Rect2(e.x - 7.0, p.y + 1.0, 6.0, 1.0), apr)
	draw_rect(Rect2(e.x - 2.0, p.y + 1.0, 1.0, 6.0), apr)
	draw_rect(Rect2(p.x + 1.0, e.y - 2.0, 6.0, 1.0), apr)
	draw_rect(Rect2(p.x + 1.0, e.y - 7.0, 1.0, 6.0), apr)
	draw_rect(Rect2(e.x - 7.0, e.y - 2.0, 6.0, 1.0), apr)
	draw_rect(Rect2(e.x - 2.0, e.y - 7.0, 1.0, 6.0), apr)
	for tip: Vector2 in [
		Vector2(p.x + 1.0, p.y + 1.0), Vector2(e.x - 3.0, p.y + 1.0),
		Vector2(p.x + 1.0, e.y - 3.0), Vector2(e.x - 3.0, e.y - 3.0),
	]:
		draw_rect(Rect2(tip, Vector2(2.0, 2.0)), gold)
	# Decorative lantern-chain divider under PAUSE_TITLE.
	var cy: float = p.y + 21.0
	draw_rect(Rect2(p.x + 14.0, cy, PANEL_RECT.size.x - 28.0, 1.0), night)
	var x: float = p.x + 16.0
	while x < e.x - 16.0:
		draw_rect(Rect2(x, cy, 2.0, 1.0), apr if int(x) % 8 == 0 else dusk)
		draw_rect(Rect2(x + 2.0, cy + 1.0, 1.0, 1.0), night)
		x += 4.0
	draw_rect(Rect2(p.x + 13.0, cy - 1.0, 2.0, 3.0), gold)
	draw_rect(Rect2(e.x - 15.0, cy - 1.0, 2.0, 3.0), gold)
	var glow: bool = LxHudFx.flash_reduced() or fmod(_elapsed * 2.2, 1.0) < 0.55
	draw_rect(Rect2(158.0, cy, 5.0, 1.0), apr)
	draw_rect(Rect2(159.0, cy - 1.0, 3.0, 3.0), gold)
	draw_rect(Rect2(160.0, cy, 1.0, 1.0), LxPalette.PAL["cream"] if glow else gold)
	var b_glow: Color = LxBiomePalette.col(isl, "glow")
	if Lx.state != null:
		if Lx.state.relit_islands.has(isl):
			draw_rect(Rect2(152.0, cy - 1.0, 2.0, 3.0), LxPalette.PAL["gold"])
			draw_rect(Rect2(166.0, cy - 1.0, 2.0, 3.0), LxPalette.PAL["gold"])
		if bool(Lx.state.story_flags.get("disc_all_%d" % isl, false)):
			draw_rect(Rect2(148.0, cy, 1.0, 1.0), LxPalette.PAL["cream"] if glow else b_glow)
			draw_rect(Rect2(171.0, cy, 1.0, 1.0), LxPalette.PAL["cream"] if glow else b_glow)
	if not LxHudFx.flash_reduced():
		for ei: int in range(4):
			var eu: float = fposmod(_elapsed * 0.26 + float(ei) * 0.25, 1.0)
			var ex: float = (p.x + 5.0 + float(ei % 2) * 2.0) if ei < 2 else (e.x - 7.0 + float(ei % 2))
			var ey: float = roundf(e.y - 16.0 - eu * 86.0)
			var ea: float = sin(eu * PI) * 0.68
			if ea > 0.05:
				draw_rect(Rect2(ex, ey, 1.0, 1.0), Color((LxPalette.PAL["cream"] as Color) if ei % 2 == 0 else b_glow, ea))


func _draw_wick_lantern(ox: float, oy: float) -> void:
	var x: float = roundf(ox)
	var y: float = roundf(oy)
	var fr: bool = LxHudFx.flash_reduced()
	var bright: bool = fr or fmod(_elapsed * 2.4, 1.0) < 0.55
	var shift: float = 0.0 if (fr or fmod(_elapsed * 4.8, 1.0) < 0.5) else 1.0
	draw_rect(Rect2(x + 2.0, y + 2.0, 3.0, 5.0), LxPalette.PAL["night"])
	draw_rect(Rect2(x + 2.0, y, 3.0, 1.0), LxPalette.PAL["apricot"])
	draw_rect(Rect2(x + 1.0, y + 2.0, 1.0, 4.0), LxPalette.PAL["apricot"])
	draw_rect(Rect2(x + 5.0, y + 2.0, 1.0, 4.0), LxPalette.PAL["apricot"])
	draw_rect(Rect2(x + 1.0, y + 6.0, 5.0, 1.0), LxPalette.PAL["apricot"])
	draw_rect(Rect2(x + 3.0, y, 1.0, 1.0), LxPalette.PAL["gold"])
	draw_rect(Rect2(x + 1.0, y + 1.0, 5.0, 1.0), LxPalette.PAL["gold"])
	draw_rect(Rect2(x + 2.0, y + 6.0, 3.0, 1.0), LxPalette.PAL["gold"])
	draw_rect(Rect2(x + 2.0, y + 2.0, 3.0, 4.0), LxPalette.PAL["gold"] if bright else LxPalette.PAL["apricot"])
	draw_rect(Rect2(x + 3.0, y + 2.0, 1.0, 3.0), LxPalette.PAL["cream"])
	draw_rect(Rect2(x + 2.0 + shift, y + 3.0, 1.0, 1.0), LxPalette.PAL["cream"])
	if bright:
		draw_rect(Rect2(x, y + 3.0, 1.0, 1.0), LxPalette.PAL["gold"])
		draw_rect(Rect2(x + 6.0, y + 3.0, 1.0, 1.0), LxPalette.PAL["gold"])


func _row_rect(i: int) -> Rect2:
	var step: float = 14.0 if items().size() <= 4 else 12.0 # five rows still clear the hint line
	return Rect2(PANEL_RECT.position.x + 12.0, PANEL_RECT.position.y + 40.0 + float(i) * step, PANEL_RECT.size.x - 24.0, 11.0)


func _play_ui_sfx(sfx_id: String) -> void:
	LxUiJuiceRef.ui_sfx(sfx_id, self) # scale-walked cursor, quiet layers, a settle on open (D4B_E1)


static func _joy_btn(event: InputEvent, btn: JoyButton) -> bool:
	return event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == btn


static func _key_just(event: InputEvent, kc: Key) -> bool:
	return event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == kc
