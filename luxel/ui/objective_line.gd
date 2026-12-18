class_name LxObjectiveLine
extends CanvasLayer
## Minimal, non-invasive objective line (320x180, strict Last Light palette).
## Listens to Lx.events.objective_changed(text_id); shows one short line in the
## bottom-right corner on change, fades after a few seconds, re-shows steadily on
## Pause and briefly when the player stands still. Empty id hides it; changing
## islands clears any stale objective so islands that never emit show nothing.

const SHOW_DURATION_S: float = 4.6
const IDLE_TRIGGER_S: float = 4.0
const IDLE_SHOW_S: float = 3.6
const FADE_IN_S: float = 0.24
const FADE_OUT_S: float = 0.65
const NEW_S: float = 0.7 # D4B_E1: a new step chimes; D11: shown whole at once (gold while new), no type-out or slide
const UiJuice := preload("res://luxel/ui/ui_juice.gd")

var _canvas: _LxObjectiveCanvas = null
var _text_id: String = ""
var _resolved: String = ""
var _island_id: int = -1
var _show_t: float = 0.0
var _show_dur: float = SHOW_DURATION_S
var _idle_s: float = 0.0
var _idle_reminded: bool = false
var _last_pos: Vector2 = Vector2.ZERO
var _has_pos: bool = false
var _bound: bool = false
var _bound_events: Object = null
var _sim_frame: int = -1
var _new_t: float = 0.0


func _ready() -> void:
	layer = 11
	process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas = _LxObjectiveCanvas.new()
	_canvas.owner_line = self
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_canvas.visible = false
	add_child(_canvas)
	bind_events()


func _exit_tree() -> void:
	if is_instance_valid(_bound_events):
		for p: Array in [
			[_bound_events.objective_changed, _on_objective_changed],
			[_bound_events.region_entered, _on_region_entered],
			[_bound_events.pause_toggled, _on_pause_toggled],
		]:
			if (p[0] as Signal).is_connected(p[1] as Callable):
				(p[0] as Signal).disconnect(p[1] as Callable)
	_bound = false
	_bound_events = null


func bind_events() -> void:
	if _bound or Lx.events == null:
		return
	_bound = true
	_bound_events = Lx.events
	for p: Array in [
		[Lx.events.objective_changed, _on_objective_changed],
		[Lx.events.region_entered, _on_region_entered],
		[Lx.events.pause_toggled, _on_pause_toggled],
	]:
		var sig: Signal = p[0] as Signal
		var cb: Callable = p[1] as Callable
		if not sig.is_connected(cb):
			sig.connect(cb)


func reset() -> void:
	_text_id = ""
	_resolved = ""
	_island_id = -1
	_show_t = 0.0
	_idle_s = 0.0
	_idle_reminded = false
	_has_pos = false
	if _canvas != null:
		_canvas.visible = false
		_canvas.queue_redraw()


func get_objective_id() -> String:
	return _text_id


func set_objective(text_id: String) -> void:
	var clean_id: String = text_id.strip_edges()
	if clean_id.is_empty():
		_text_id = ""
		_resolved = ""
		_show_t = 0.0
		_idle_s = 0.0
		_idle_reminded = false
		if _canvas != null:
			_canvas.visible = false
			_canvas.queue_redraw()
		return
	var raw: String = LxStrings.text(clean_id) if LxStrings.has_id(clean_id) else ""
	var line: String = LxStrings.sanitize(raw, 44).strip_edges()
	if line.is_empty():
		_text_id = ""
		_resolved = ""
		_show_t = 0.0
		if _canvas != null:
			_canvas.visible = false
		return
	if clean_id != _text_id: # a new step: shown whole (gold while new), chime (a "done" run first when it replaces one)
		_new_t = NEW_S
		if not _text_id.is_empty(): UiJuice.arp("shard_crystal", [0, 2, 4], 0.07, 0.0, -3.0); UiJuice.note("shard_tick", 7, 0.3, -2.0)
		else: UiJuice.arp("shard_tick", [4, 7], 0.07, 0.0, -2.0)
	_text_id = clean_id
	_resolved = line
	_island_id = Lx.state.island_id if Lx.state != null else -1
	_show_dur = SHOW_DURATION_S
	_show_t = SHOW_DURATION_S
	_idle_s = 0.0
	_idle_reminded = false
	_refresh_canvas()


func _on_objective_changed(text_id: String) -> void:
	set_objective(text_id)


func _on_region_entered(island_id: int, _region_id: String) -> void:
	if _island_id >= 0 and island_id != _island_id:
		set_objective("")


func _on_pause_toggled(_paused: bool) -> void:
	_refresh_canvas()


func tick_sim(delta: float) -> void:
	_sim_frame = Engine.get_process_frames()
	_step(delta)


func _process(delta: float) -> void:
	if not LxView.look and offset.x != LxView.pad(): offset.x = LxView.pad() # wide mode: the 320 layout sits centred (the wide look: LxView.centre_layer)
	if _sim_frame != Engine.get_process_frames():
		_step(delta)


func _step(delta: float) -> void:
	if _canvas == null:
		return
	if _resolved.is_empty() or Lx.ui == null:
		_canvas.visible = false
		return
	var scr: int = Lx.ui.current_screen
	if scr == LxUiRoot.Screen.PAUSE:
		_canvas.visible = true
		_canvas.queue_redraw()
		return
	if scr != LxUiRoot.Screen.HUD:
		_canvas.visible = false
		return
	if _is_hud_suppressed():
		_canvas.visible = false
		return
	_track_player_idle(delta)
	_new_t = maxf(0.0, _new_t - delta)
	if _show_t > 0.0:
		_show_t = maxf(0.0, _show_t - delta)
		_canvas.visible = _show_t > 0.0
		_canvas.queue_redraw()
	else:
		_canvas.visible = false


func _track_player_idle(delta: float) -> void:
	if Lx.player == null or not is_instance_valid(Lx.player) or not (Lx.player is Node2D):
		return
	var ppos: Vector2 = (Lx.player as Node2D).global_position
	if not _has_pos:
		_last_pos = ppos
		_has_pos = true
		return
	if ppos.distance_squared_to(_last_pos) > 2.25:
		_last_pos = ppos
		_idle_s = 0.0
		_idle_reminded = false
		return
	if _show_t <= 0.0 and not _idle_reminded:
		_idle_s += delta
		if _idle_s >= IDLE_TRIGGER_S:
			_idle_reminded = true
			_show_dur = IDLE_SHOW_S
			_show_t = IDLE_SHOW_S


func _is_hud_suppressed() -> bool:
	if LxHudFx.is_ceremony_active():
		return true
	var parent_hud: Node = get_parent()
	if parent_hud != null and bool(parent_hud.get("_boss_active")):
		return true
	return false


func _refresh_canvas() -> void:
	if _canvas == null:
		return
	if _resolved.is_empty() or Lx.ui == null:
		_canvas.visible = false
		return
	var scr: int = Lx.ui.current_screen
	_canvas.visible = (scr == LxUiRoot.Screen.PAUSE) or (scr == LxUiRoot.Screen.HUD and _show_t > 0.0 and not _is_hud_suppressed())
	_canvas.queue_redraw()


func _draw_on(ci: CanvasItem) -> void:
	if _resolved.is_empty() or Lx.ui == null:
		return
	var scr: int = Lx.ui.current_screen
	var on_pause: bool = scr == LxUiRoot.Screen.PAUSE
	if not on_pause and scr != LxUiRoot.Screen.HUD:
		return
	var fade: float = 1.0
	if not on_pause:
		var elapsed: float = _show_dur - _show_t
		fade = minf(elapsed / FADE_IN_S, _show_t / FADE_OUT_S)
		if LxHudFx.flash_reduced():
			fade = 1.0 if fade >= 0.35 else 0.0
	var txt_col: Color = LxPalette.fade_step(fade, "cream")
	if txt_col.a <= 0.0:
		return
	var isl: int = Lx.state.island_id if Lx.state != null else 1
	var bdr_key: String = LxBiomePalette.key(isl, "border")
	var glow_col: Color = LxPalette.fade_step(fade, LxBiomePalette.key(isl, "glow"))
	var pal: Dictionary = LxPalette.PAL
	var tw: float = float(LxPixelFont.width(_resolved, 1))
	var w: float = minf(tw + 14.0, 308.0)
	var h: float = 11.0
	var x: float = 0.0
	var y: float = 0.0
	if on_pause:
		x = roundf(160.0 - w * 0.5)
		y = 168.0 + LxView.hud_bottom()
	else:
		x = roundf(315.0 + LxView.hud_right() - w)
		y = _hud_anchor_y(x) + LxView.hud_bottom() # the bottom-right corner (the wide look's real edge)
	var rect := Rect2(x, y, w, h)
	# A dark pill with a 1 px biome rule along its top (no boxed border: D3_UI.md), the same weight as a prompt.
	var a_bg: float = clampf(fade, 0.0, 1.0)
	var pill: Color = Color(pal["void"] as Color, 0.78 * a_bg)
	ci.draw_rect(Rect2(x + 1.0, y, w - 2.0, h), pill)
	ci.draw_rect(Rect2(x, y + 1.0, w, h - 2.0), pill)
	ci.draw_rect(Rect2(x + 2.0, y, w - 4.0, 1.0), Color(pal[bdr_key] as Color, 0.7 * a_bg))
	# Crisp 3x3 diamond beacon pip before the objective line
	var px: float = x + 4.0
	var py: float = y + 4.0
	ci.draw_rect(Rect2(px + 1.0, py, 1.0, 3.0), glow_col)
	ci.draw_rect(Rect2(px, py + 1.0, 3.0, 1.0), glow_col)
	ci.draw_rect(Rect2(px + 1.0, py + 1.0, 1.0, 1.0), txt_col)
	# D11 UXBUGS item 10 (blind round 7: the type-in and the slide from past the screen edge "read as clipped text"): a
	# new step shows its whole line from its first frame, in gold while it is new, then cream; it fades as before.
	var new_c: bool = _new_t > NEW_S - 0.45 and not on_pause
	if _new_t > NEW_S - 0.06 and not on_pause and not LxHudFx.flash_reduced(): # the pip catches once
		ci.draw_rect(Rect2(px - 1.0, py + 1.0, 5.0, 1.0), Color(pal["cream"] as Color, a_bg))
	LxPixelFont.draw_left(ci, _resolved, Vector2(x + 10.0, y + 3.0), LxPalette.fade_step(fade, "gold") if new_c else txt_col, 1)


func _hud_anchor_y(box_x: float) -> float:
	if Lx.state != null and Lx.state.has_move("sunflare"):
		return 145.0
	var unlocked_n: int = 0
	if Lx.state != null:
		if Lx.data_moves.is_empty():
			Lx.load_all_data()
		for item: Variant in (Lx.data_moves.get("order", []) as Array):
			if LxHudOverlays.tray_shows(str(item)):
				unlocked_n += 1
	var tray_end: float = 5.0 + float(unlocked_n) * 21.0
	if box_x < tray_end + 4.0:
		return 145.0
	return 166.0


class _LxObjectiveCanvas extends Node2D:
	var owner_line: LxObjectiveLine = null
	func _draw() -> void:
		if owner_line != null:
			owner_line._draw_on(self)
