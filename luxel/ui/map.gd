class_name LxMapScreen
extends Node2D
const LxUiJuiceRef := preload("res://luxel/ui/ui_juice.gd")
## The map (docs/fullgame/epic/MAP_OVERHAUL.md): one screen and one zoom ladder, floor -> island -> world.
## It opens where Wick is. Q/E, the wheel or LB/RB zoom; arrows, the stick or the mouse look around; Enter travels
## from a lit waystone or opens a dungeon floor. It also keeps the explored-cells record ticking (LxMapFog).

signal closed()
signal fast_travel_requested(island_id: int, waystone_id: String)

enum View { ARCHIPELAGO, ISLAND, DUNGEON }

const PANEL_RECT := Rect2(12.0, 10.0, 296.0, 160.0)
const LEGEND_RECT := Rect2(252.0, 24.0, 52.0, 124.0)
const INFO_Y: float = 151.0
const FOOT_Y: float = 161.0
const LOOK_SPEED: float = 60.0 ## map px (tiles) per second
const FOG_TICK_S: float = 0.2
## World level: the journey snakes 1-2-3 / 6-5-4 / 7-8, the hub sits last.
const HUB_POS := Vector2(209.0, 126.0)
const ISLAND_POS: Array[Vector2] = [ # nudged off a strict grid so it reads as a sea chart (D4M)
	Vector2(56.0, 45.0), Vector2(133.0, 49.0), Vector2(208.0, 43.0), Vector2(211.0, 86.0),
	Vector2(130.0, 83.0), Vector2(53.0, 88.0), Vector2(58.0, 124.0), Vector2(134.0, 122.0),
]
const ISLES_PNG: String = "res://luxel/art/ui/map_isles.png"
const ISLES_JSON: String = "res://luxel/art/ui/map_isles.json"
const ISLES_CELL := Vector2i(48, 32)

var _view: int = View.ISLAND
var _selected_island: int = 1
var _floor_did: String = ""
var _island_data: Dictionary = {}
var _island_nodes: Array[Dictionary] = []
var _island_node_idx: int = -1 ## marker under the cursor
var _cursor: Vector2 = Vector2.ZERO
var _pan: Vector2 = Vector2.ZERO
var _goal: Dictionary = {}
var _hover_island: int = -1
var _elapsed: float = 0.0
var _fog_t: float = 0.0
var _from_pause: bool = false
var _look_active: bool = false
var _warm_bound: bool = false
## Lit waystones per island filter (-1 all, 0 hub, n island); travel itself happens on the island map.
var _ws_filter_island: int = -1
var _waystone_list: Array[Dictionary] = []
var _isles_tex: Texture2D = null
var _isles_rects: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func close() -> void:
	visible = false


func current_level() -> int:
	return _view


func open() -> void:
	if Lx.data_islands.is_empty(): Lx.load_all_data()
	LxMapFog.tick()
	var ret: Variant = Lx.ui.get("_return_screen") if Lx.ui != null else null
	_from_pause = ret is int and int(ret) == LxUiRoot.Screen.PAUSE
	var isl: int = Lx.state.island_id if Lx.state != null else 1
	var did: String = Lx.packs.dungeon_of(isl, Lx.state.region_id) if (Lx.state != null and Lx.packs != null) else ""
	_enter_island(isl)
	_floor_did = did
	_view = View.DUNGEON if not did.is_empty() else View.ISLAND
	_ws_filter_island = isl; _rebuild_waystones()
	_elapsed = 0.0; visible = true
	_play_ui_sfx("map_open")
	queue_redraw()


func set_view(v: int) -> void:
	_view = clampi(v, View.ISLAND if LxDemo.jam() else View.ARCHIPELAGO, View.DUNGEON) # jam: Bell Isle is the world
	if _view == View.ISLAND:
		_enter_island(_selected_island)
	elif _view == View.DUNGEON and (_floor_did.is_empty() or Lx.packs == null or int(Lx.packs.dungeon(_floor_did).get("island", -1)) != _selected_island):
		var dl: Array[Dictionary] = LxMapInfo.get_island_dungeons(_selected_island)
		_floor_did = str(dl[0].get("id", "")) if not dl.is_empty() else ""
	queue_redraw()


func select_island(isl: int) -> void:
	_enter_island(clampi(isl, 0, 8))
	queue_redraw()


## Zoom one step: dir < 0 out (floor -> island -> world), dir > 0 in.
func zoom(dir: int) -> void:
	if dir < 0:
		if _view == View.ARCHIPELAGO or (_view == View.ISLAND and LxDemo.jam()): _play_ui_sfx("denied"); return
		if _view == View.DUNGEON:
			_view = View.ISLAND
			for m: Dictionary in _island_nodes:
				if str(m.get("dungeon_id", "")) == _floor_did: _cursor = m["pos"] as Vector2; _center_on(_cursor); break
		else:
			_view = View.ARCHIPELAGO
	else:
		if _view == View.DUNGEON: _play_ui_sfx("denied"); return
		if _view == View.ARCHIPELAGO:
			if not _is_island_explored(_selected_island): _play_ui_sfx("denied"); return
			_enter_island(_selected_island); _view = View.ISLAND
		else:
			var did: String = _dungeon_to_open()
			if did.is_empty(): _play_ui_sfx("denied"); return
			_floor_did = did; _view = View.DUNGEON
	_play_ui_sfx("ui_move"); queue_redraw()


func _dungeon_to_open() -> String:
	if _island_node_idx >= 0 and _island_node_idx < _island_nodes.size():
		var hd: String = str(_island_nodes[_island_node_idx].get("dungeon_id", ""))
		if not hd.is_empty(): return hd
	if Lx.state != null and Lx.packs != null and Lx.state.island_id == _selected_island:
		return Lx.packs.dungeon_of(_selected_island, Lx.state.region_id)
	return ""


func _enter_island(isl: int) -> void:
	_selected_island = isl
	_island_data = LxMapTerrain.get_island(isl)
	_island_nodes = LxMapIsland.build_island_nodes(isl)
	var wk: Dictionary = LxMapIsland.wick_on_map(isl, _island_data)
	var sz := Vector2(_island_data.get("size", Vector2i(2, 2)) as Vector2i)
	_cursor = wk["pos"] as Vector2 if not wk.is_empty() else (sz * 0.5).round()
	_goal = LxMapIsland.goal(isl, _island_data, _cursor)
	_center_on(_cursor)
	_island_node_idx = LxMapIsland.marker_at(_island_nodes, _cursor)
	_look_active = false


func _center_on(p: Vector2) -> void:
	var sz := Vector2(_island_data.get("size", Vector2i(2, 2)) as Vector2i)
	var v: Vector2 = LxMapIsland.view_map_size(_island_data)
	_pan = Vector2(clampf(roundf(p.x - v.x * 0.5), 0.0, maxf(0.0, sz.x - v.x)), clampf(roundf(p.y - v.y * 0.5), 0.0, maxf(0.0, sz.y - v.y)))


## Builds the island map during the region-load frame, so the first open of an island costs nothing.
func _on_region_entered(isl: int, _rid: String) -> void:
	LxMapTerrain.get_island(isl)


func _process(delta: float) -> void:
	if not _warm_bound and Lx.events != null:
		_warm_bound = true
		Lx.events.region_entered.connect(_on_region_entered)
	_fog_t += delta
	if _fog_t >= FOG_TICK_S:
		_fog_t = 0.0
		LxMapFog.tick()
	if not visible:
		return
	_elapsed += delta
	if _view == View.ISLAND and not _island_data.is_empty():
		var v: Vector2 = Input.get_vector("lx_move_left", "lx_move_right", "lx_move_up", "lx_move_down")
		if v.length_squared() > 0.01:
			_look_at(_cursor + v * LOOK_SPEED * delta)
	queue_redraw()


func _look_at(p: Vector2) -> void:
	var sz := Vector2(_island_data.get("size", Vector2i(2, 2)) as Vector2i)
	_cursor = p.clamp(Vector2.ZERO, sz - Vector2.ONE)
	_pan = LxMapIsland.pan_to_show(_island_data, _pan, _cursor)
	_look_active = true
	var hi: int = LxMapIsland.marker_at(_island_nodes, _cursor)
	if hi != _island_node_idx:
		_island_node_idx = hi
		if hi >= 0: _play_ui_sfx("ui_move")


func _unhandled_input(event: InputEvent) -> void:
	event = LxView.local_event(self, event) # wide mode: the UI layer sits LxView.pad() px right (the UI scale: UI.md)
	if not visible: return
	if _from_pause and LxUiNav.handle_tab_bar_key(event, 4):
		get_viewport().set_input_as_handled(); return
	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if mm.relative.length_squared() > 0.0 and not LxTouchUi.on(): _on_mouse_move(mm.position) # no hover on touch
		return
	if event is InputEventScreenDrag and _view == View.ISLAND and not _island_data.is_empty():
		_drag_pan((event as InputEventScreenDrag).relative); get_viewport().set_input_as_handled(); return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if not mb.pressed: return
		match mb.button_index:
			MOUSE_BUTTON_LEFT:
				if _from_pause and LxUiNav.handle_tab_bar_click(mb.position, 4): pass
				elif LxTouchUi.on() and _touch_pill(mb.position): pass
				else: _on_click(mb.position)
			MOUSE_BUTTON_RIGHT: _close()
			MOUSE_BUTTON_WHEEL_UP: zoom(1)
			MOUSE_BUTTON_WHEEL_DOWN: zoom(-1)
		get_viewport().set_input_as_handled(); return
	# Q/E / LB/RB zoom when the map is open on its own; from pause they walk the tabs (LxUiNav), so there Z/X, the wheel
	# and the triggers zoom (D4M, blind round 2 item 7).
	var zs: int = LxUiNav.page_step(event)
	if zs != 0:
		zoom(zs); get_viewport().set_input_as_handled(); return
	if _key_just(event, KEY_Q) or _joy_btn(event, JOY_BUTTON_LEFT_SHOULDER):
		zoom(-1); get_viewport().set_input_as_handled(); return
	if _key_just(event, KEY_E) or _joy_btn(event, JOY_BUTTON_RIGHT_SHOULDER):
		zoom(1); get_viewport().set_input_as_handled(); return
	if event.is_action_pressed("lx_ui_cancel") or event.is_action_pressed("lx_map") or _key_just(event, KEY_ESCAPE) or (not _from_pause and _key_just(event, KEY_TAB)):
		_close(); get_viewport().set_input_as_handled(); return
	var accept: bool = event.is_action_pressed("lx_ui_accept") or _key_just(event, KEY_ENTER) or _key_just(event, KEY_SPACE)
	if _view == View.ARCHIPELAGO:
		var step: int = 0
		if event.is_action_pressed("lx_move_left") or _key_just(event, KEY_LEFT): step = -1
		elif event.is_action_pressed("lx_move_right") or _key_just(event, KEY_RIGHT): step = 1
		if step != 0:
			_enter_island(posmod(_selected_island + step, 9)); _play_ui_sfx("ui_move"); queue_redraw()
			get_viewport().set_input_as_handled()
		elif accept:
			zoom(1); get_viewport().set_input_as_handled()
	elif _view == View.ISLAND and accept:
		_activate_marker(); get_viewport().set_input_as_handled()


func _close() -> void:
	_play_ui_sfx("menu_close"); closed.emit()


func _on_mouse_move(mpos: Vector2) -> void:
	if _view == View.ISLAND and LxMapIsland.VIEW.has_point(mpos) and not _island_data.is_empty():
		_look_at((mpos - LxMapIsland.image_origin(_island_data, _pan)) / LxMapIsland.px(_island_data))
	elif _view == View.ARCHIPELAGO:
		var hv: int = _world_hit(mpos)
		if hv != _hover_island:
			_hover_island = hv
			if hv >= 0: _play_ui_sfx("ui_move")


func _on_click(mpos: Vector2) -> void:
	if _view == View.ISLAND and LxMapIsland.VIEW.has_point(mpos):
		var prev: int = _island_node_idx
		_on_mouse_move(mpos)
		# Touch has no hover: the first tap picks a marker, a second tap on it travels/opens.
		if not LxTouchUi.on() or (prev >= 0 and prev == _island_node_idx): _activate_marker()
	elif _view == View.ARCHIPELAGO:
		var hit: int = _world_hit(mpos)
		if hit < 0: return
		if hit == _selected_island: zoom(1)
		else: _enter_island(hit); _play_ui_sfx("ui_move")


## Touch: a finger drag on the island view slides the map (half-tile steps keep whole screen pixels).
func _drag_pan(rel: Vector2) -> void:
	var sz := Vector2(_island_data.get("size", Vector2i(2, 2)) as Vector2i)
	var room: Vector2 = (sz - LxMapIsland.view_map_size(_island_data)).max(Vector2.ZERO)
	_pan = (_pan - rel / LxMapIsland.px(_island_data)).clamp(Vector2.ZERO, room).snapped(Vector2(0.5, 0.5))
	_look_active = false
	queue_redraw()


## Touch: the footer's tappable pills as [label, action]; action is out, in, act (travel/open) or back.
func _touch_pills() -> Array:
	var out: Array = [[LxStrings.text("TOUCH_ZOOM_OUT"), "out"], [LxStrings.text("TOUCH_ZOOM_IN"), "in"], [LxStrings.text("OPT_BACK"), "back"]]
	if _view == View.ISLAND and _island_node_idx >= 0 and _island_node_idx < _island_nodes.size():
		var nd: Dictionary = _island_nodes[_island_node_idx]
		if str(nd["kind"]) == "waystone" and bool(nd.get("on", false)) and not _is_here(nd): out.push_front([LxStrings.text("TOUCH_MAP_TRAVEL"), "act"])
		elif str(nd["kind"]) == "dungeon": out.push_front([LxStrings.text("TOUCH_MAP_OPEN"), "act"])
	return out


## Pill rects, right-aligned in the footer row.
func touch_pill_rects() -> Array[Rect2]:
	var pills: Array = _touch_pills()
	var rs: Array[Rect2] = LxTouchUi.pill_rects(pills.map(func(pl: Array) -> String: return str(pl[0])), 0.0, FOOT_Y - 3.0)
	var dx: float = PANEL_RECT.end.x - 5.0 - rs[rs.size() - 1].end.x
	for i: int in range(rs.size()): rs[i].position.x += dx
	return rs


func _touch_pill(p: Vector2) -> bool:
	var pills: Array = _touch_pills()
	var hit: int = LxTouchUi.pill_at(touch_pill_rects(), p)
	if hit < 0: return false
	match str(pills[hit][1]):
		"out": zoom(-1)
		"in": zoom(1)
		"act": _activate_marker()
		_: _close()
	return true


func _draw_touch_footer() -> void:
	var h: String = "" if _view == View.DUNGEON else LxTouchUi.hint("MAP_FOOT_PICK" if _view == View.ARCHIPELAGO else "MAP_FOOT_LOOK")
	LxPixelFont.draw_left(self, h, Vector2(17.0, FOOT_Y), LxPalette.PAL["stone"], 1)
	var pills: Array = _touch_pills()
	var rs: Array[Rect2] = touch_pill_rects()
	for i: int in range(rs.size()): LxTouchUi.draw_pill(self, rs[i], str(pills[i][0]), str(pills[i][1]) == "act")


func _world_hit(mpos: Vector2) -> int:
	if mpos.distance_to(HUB_POS) <= 14.0: return 0
	for i: int in range(ISLAND_POS.size()):
		if mpos.distance_to(ISLAND_POS[i]) <= 16.0: return i + 1
	return -1


func _activate_marker() -> void:
	if _island_node_idx < 0 or _island_node_idx >= _island_nodes.size():
		_play_ui_sfx("denied"); return
	var nd: Dictionary = _island_nodes[_island_node_idx]
	match str(nd.get("kind", "")):
		"waystone":
			if LxDemo.active() and _selected_island != LxDemo.ISLAND: _play_ui_sfx("denied"); return
			if bool(nd.get("on", false)) and not _is_here(nd):
				_play_ui_sfx("ui_confirm"); fast_travel_requested.emit(_selected_island, str(nd["id"])); return
		"dungeon":
			zoom(1); return
	_play_ui_sfx("denied")


## True for a marker within a few tiles of Wick (travelling there would go nowhere).
func _is_here(nd: Dictionary) -> bool:
	var wk: Dictionary = LxMapIsland.wick_on_map(_selected_island, _island_data)
	return not wk.is_empty() and not bool(wk["inside"]) and (wk["pos"] as Vector2).distance_to(nd["pos"] as Vector2) <= 8.0


func _rebuild_waystones() -> void:
	_waystone_list.clear()
	if Lx.state == null: return
	if _ws_filter_island <= 0:
		_waystone_list.append({"island_id": 0, "waystone_id": "ws_hub"})
	for ws: String in Lx.state.lit_waystones:
		var isl: int = _waystone_island(ws)
		if (_ws_filter_island < 0 or isl == _ws_filter_island) and not (isl == 0 and ws == "ws_hub"):
			_waystone_list.append({"island_id": isl, "waystone_id": ws})


func _waystone_island(ws_id: String) -> int:
	if ws_id == "ws_hub": return 0
	var found: Dictionary = LxMapFormat.find_waystone_any(ws_id)
	if not found.is_empty(): return int(found.get("island", 1))
	var low: String = ws_id.to_lower()
	for n: int in range(1, 9):
		for pfx: String in ["isl%d_" % n, "ws_isl%d" % n, "ws_%d_" % n, "%d:" % n]:
			if low.begins_with(pfx): return n
	return 1


# ---- Drawing ----

func _draw() -> void:
	draw_rect(Rect2(PANEL_RECT.position + Vector2(3.0, 3.0), PANEL_RECT.size), LxPalette.PAL["void"])
	LxPixelFont.draw_panel(self, PANEL_RECT, "night", "mauve", "void")
	if _from_pause: LxUiNav.draw_pause_tab_bar(self, 4)
	LxPixelFont.draw_panel(self, LEGEND_RECT, "void", "dusk", "night")
	match _view:
		View.ISLAND: _draw_island_level()
		View.DUNGEON: _draw_floor_level()
		_: _draw_world_level()
	draw_rect(Rect2(LxMapIsland.VIEW.position - Vector2.ONE, Vector2(LxMapIsland.VIEW.size.x + 2.0, 1.0)), LxPalette.PAL["dusk"])
	draw_rect(Rect2(LxMapIsland.VIEW.position.x - 1.0, LxMapIsland.VIEW.end.y, LxMapIsland.VIEW.size.x + 2.0, 1.0), LxPalette.PAL["dusk"])


func _draw_header(title: String, place: String) -> void:
	var line: String = title if place.is_empty() or place == title else LxStrings.fmt("MAP_PLACE_FMT", [title, place])
	LxPixelFont.draw_left(self, line.substr(0, 60), Vector2(17.0, 15.0), LxPalette.PAL["gold"], 1)


func _draw_footer(hints: Array[String], info_left: String, info_right: String) -> void:
	var left_end: float = 17.0
	if not info_left.is_empty():
		_draw_mini_goal(Vector2(19.0, INFO_Y + 2.0))
		var gl: String = info_left.substr(0, 34)
		LxPixelFont.draw_left(self, gl, Vector2(25.0, INFO_Y), LxPalette.PAL["cream"], 1)
		left_end = 25.0 + float(LxPixelFont.width(gl, 1))
	var room: int = int((LxMapIsland.VIEW.end.x - left_end - 8.0) / 4.0)
	if not info_right.is_empty() and room >= 4:
		LxPixelFont.draw_right(self, info_right.substr(0, mini(26, room)), LxMapIsland.VIEW.end.x, INFO_Y, LxPalette.PAL["sky"], 1)
	if LxTouchUi.on(): _draw_touch_footer(); return
	LxPixelFont.draw_centered(self, "  ".join(hints), PANEL_RECT.get_center().x, FOOT_Y, LxPalette.PAL["stone"], 1)


func _draw_mini_goal(c: Vector2) -> void:
	var col: Color = LxPalette.PAL["coral"] as Color
	draw_rect(Rect2(c - Vector2(3.0, 3.0), Vector2(7.0, 7.0)), LxPalette.PAL["void"])
	draw_rect(Rect2(c - Vector2(2.0, 2.0), Vector2(5.0, 5.0)), col)
	draw_rect(Rect2(c - Vector2.ONE, Vector2(3.0, 3.0)), LxPalette.PAL["void"])
	draw_rect(Rect2(c, Vector2.ONE), col)


func _island_title(isl: int) -> String:
	if isl == 0: return LxStrings.text("MAP_HUB_LABEL")
	var nm: String = LxStrings.sanitize(str(Lx.get_island_data(isl).get("name", "")), 24)
	return nm if not nm.is_empty() else LxStrings.fmt("MAP_ISLAND_FMT", [isl, ""]).strip_edges()


func _draw_island_level() -> void:
	var isl: int = _selected_island
	var place: String = ""
	var wk: Dictionary = LxMapIsland.wick_on_map(isl, _island_data)
	if not wk.is_empty():
		place = LxUiNav.region_display_label(isl, Lx.state.region_id, 22) if bool(wk["inside"]) else LxMapIsland.name_at(_island_data, wk["pos"] as Vector2)
	_draw_header(_island_title(isl), place)
	LxMapIsland.draw_island(self, isl, _island_data, _pan, _island_nodes, _island_node_idx, _cursor, _look_active, _goal, _elapsed)
	# Legend: only the kinds this island has, then its beacon count.
	var items: Array = [["wick", true, LxStrings.text("MAP_KEY_YOU")]]
	if not _goal.is_empty(): items.append(["goal", true, LxStrings.text("MAP_KEY_GOAL")])
	var lit: int = 0; var total: int = 0
	var kinds: Dictionary = {}
	for m: Dictionary in (_island_data.get("markers", []) as Array):
		kinds[str(m["kind"])] = true
		if str(m["kind"]) == "beacon":
			total += 1
			if LxMapIsland.is_marker_on(isl, m): lit += 1
	for k: Array in [["dungeon", true, "MAP_TAB_DUNGEON"], ["door", true, "MAP_KEY_CAVE"], ["waystone", true, "MAP_KEY_WAYSTONE"], ["beacon", true, "MAP_KEY_BEACON"]]:
		if kinds.has(str(k[0])): items.append([k[0], k[1], LxStrings.text(str(k[2]))])
	if total > lit: items.append(["beacon", false, LxStrings.text("MAP_KEY_UNLIT")])
	LxMapGlyphs.draw_legend(self, LEGEND_RECT, items, _elapsed)
	if total > 0:
		LxPixelFont.draw_centered(self, LxStrings.fmt("MAP_BEACONS_FMT", [lit, total]), LEGEND_RECT.get_center().x, LEGEND_RECT.end.y - 9.0, LxPalette.PAL["gold"] if lit >= total else LxPalette.PAL["stone"], 1)
	var right: String = ""
	var hints: Array[String] = []
	if _island_node_idx >= 0 and _island_node_idx < _island_nodes.size():
		var nd: Dictionary = _island_nodes[_island_node_idx]
		right = str(nd.get("label", ""))
		if str(nd["kind"]) == "waystone" and bool(nd.get("on", false)) and not _is_here(nd): hints.append(LxStrings.text("MAP_FOOT_TRAVEL"))
		elif str(nd["kind"]) == "dungeon": hints.append(LxStrings.text("MAP_FOOT_OPEN"))
	elif _look_active:
		right = LxMapIsland.name_at(_island_data, _cursor)
	if hints.is_empty(): hints.append(LxStrings.text("MAP_FOOT_LOOK"))
	hints.append(LxStrings.text("MAP_FOOT_ZOOM_TABS" if _from_pause else "MAP_FOOT_ZOOM")); hints.append(LxStrings.text("MAP_FOOT_BACK"))
	_draw_footer(hints, str(_goal.get("text", "")), right)


func _draw_floor_level() -> void:
	var graph: Dictionary = LxMapDungeon.build_graph(_selected_island, _floor_did) if not _floor_did.is_empty() else {}
	var st: Dictionary = LxMapDungeon.floor_stats(graph)
	_draw_header(str(st.get("name", _island_title(_selected_island))), _island_title(_selected_island))
	LxMapDungeon.draw_floor(self, LxMapIsland.VIEW, graph, _elapsed)
	var items: Array = [["wick", true, LxStrings.text("MAP_KEY_YOU")], ["boss", false, LxStrings.text("MAP_DUNGEON_BOSS")],
		["lock", true, LxStrings.text("MAP_DUNGEON_LOCKED")], ["key", true, LxStrings.text("MAP_KEY_KEY")]]
	for pk: String in LxMapFloor.passage_kinds(graph):
		items.append([pk, true, LxStrings.text({"lift": "MAP_KEY_LIFT", "stair": "MAP_KEY_STAIR"}.get(pk, "MAP_KEY_CHUTE"))])
	LxMapGlyphs.draw_legend(self, LEGEND_RECT, items, _elapsed)
	if not st.is_empty():
		LxPixelFont.draw_centered(self, LxStrings.fmt("MAP_DUNGEON_ROOMS_FMT", [int(st["seen"]), int(st["total"])]), LEGEND_RECT.get_center().x, LEGEND_RECT.end.y - 18.0, LxPalette.PAL["stone"], 1)
		LxPixelFont.draw_centered(self, LxStrings.fmt("MAP_DUNGEON_KEYS_FMT", [int(st["keys"])]), LEGEND_RECT.get_center().x, LEGEND_RECT.end.y - 9.0, LxPalette.PAL["apricot"] if int(st["keys"]) > 0 else LxPalette.PAL["stone"], 1)
	var goal_text: String = str(_goal.get("text", "")) if Lx.state != null and Lx.state.island_id == _selected_island else ""
	var here: String = ""
	if Lx.state != null and Lx.state.island_id == _selected_island and (graph.get("nodes", {}) as Dictionary).has(Lx.state.region_id):
		here = LxUiNav.region_display_label(_selected_island, Lx.state.region_id, 18)
	_draw_footer([LxStrings.text("MAP_FOOT_ZOOM_TABS" if _from_pause else "MAP_FOOT_ZOOM"), LxStrings.text("MAP_FOOT_BACK")], goal_text, here)


func _draw_world_level() -> void:
	_draw_header(LxStrings.text("MAP_TITLE"), "")
	var view: Rect2 = LxMapIsland.VIEW
	draw_rect(view, LxPalette.PAL["deep"])
	_draw_bridges()
	for isl: int in range(0, 9):
		_draw_world_island(isl)
	var relit: int = Lx.state.relit_islands.size() if Lx.state != null else 0
	LxMapGlyphs.draw_legend(self, LEGEND_RECT, [["wick", true, LxStrings.text("MAP_KEY_YOU")], ["relit", true, LxStrings.text("MAP_LEGEND_RELIT")]], _elapsed)
	LxPixelFont.draw_centered(self, LxStrings.fmt("MAP_RELIT_FMT", [relit, 8]), LEGEND_RECT.get_center().x, LEGEND_RECT.end.y - 9.0, LxPalette.PAL["stone"], 1)
	var sel: String = _island_title(_selected_island) if _is_island_explored(_selected_island) else LxStrings.text("MAP_UNEXPLORED")
	var hints: Array[String] = [LxStrings.text("MAP_FOOT_PICK"), LxStrings.text("MAP_FOOT_ZOOM_TABS" if _from_pause else "MAP_FOOT_ZOOM"), LxStrings.text("MAP_FOOT_BACK")]
	_draw_footer(hints, "", sel)


func _world_pos(isl: int) -> Vector2:
	return HUB_POS if isl == 0 else ISLAND_POS[isl - 1]


func _draw_bridges() -> void:
	for i: int in range(1, 8):
		var a: Vector2 = _world_pos(i); var b: Vector2 = _world_pos(i + 1)
		var open_bridge: bool = Lx.state != null and Lx.state.relit_islands.has(i)
		var n: int = int(a.distance_to(b) / 4.0)
		for s: int in range(2, n - 1):
			var p: Vector2 = a.lerp(b, float(s) / float(n)).round()
			draw_rect(Rect2(p, Vector2(2.0, 1.0)), LxBiomePalette.col(i, "glow") if open_bridge else LxPalette.PAL["dusk"])


## Each island as its own silhouette, baked from its map (tests/luxel/map_isles_bake.gd -> luxel/art/ui/map_isles.png):
## locked islands a dark shape, explored ones in their land and road colours, relit ones lit (D4M).
func _draw_world_island(isl: int) -> void:
	var c: Vector2 = _world_pos(isl)
	var explored: bool = _is_island_explored(isl)
	var relit: bool = Lx.state != null and Lx.state.relit_islands.has(isl)
	var half := Vector2(12.0, 8.0)
	if _load_isles() and _isles_rects.has(str(isl)):
		var r: Array = _isles_rects[str(isl)] as Array
		var row: int = 2 if relit else (1 if explored or isl == 0 else 0)
		var src := Rect2(float(isl * ISLES_CELL.x + int(r[0])), float(row * ISLES_CELL.y + int(r[1])), float(r[2]), float(r[3]))
		half = (src.size * 0.5).floor()
		draw_texture_rect_region(_isles_tex, Rect2((c - half).round(), src.size), src)
	if relit: LxMapGlyphs.draw_marker(self, "relit", c + Vector2(half.x + 3.0, -half.y - 1.0), true)
	var sel: bool = isl == _selected_island
	var label: String = LxStrings.text("MAP_HUB_SHORT") if isl == 0 else (_island_title(isl).substr(0, 18) if explored else str(isl))
	var lc: Color = (LxPalette.PAL["gold"] if sel else (LxPalette.PAL["cream"] if explored else LxPalette.PAL["mauve"])) as Color
	LxPixelFont.draw_centered(self, label, c.x, c.y + half.y + 2.0, lc, 1, LxPalette.PAL["void"] as Color)
	if sel or isl == _hover_island:
		var col: Color = (LxPalette.PAL["gold"] if sel else LxPalette.PAL["sky"]) as Color
		for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var k: Vector2 = (c + Vector2(s.x * (half.x + 3.0), s.y * (half.y + 2.0) - (0.0 if s.y < 0.0 else -1.0))).round()
			draw_rect(Rect2(k.x - (0.0 if s.x < 0.0 else 2.0), k.y, 3.0, 1.0), col)
			draw_rect(Rect2(k.x, k.y - (0.0 if s.y < 0.0 else 2.0), 1.0, 3.0), col)
	if Lx.state != null and Lx.state.island_id == isl:
		LxMapGlyphs.draw_wick(self, c + Vector2(-half.x - 7.0, 0.0), Vector2.RIGHT, _elapsed)


func _load_isles() -> bool:
	if _isles_tex != null:
		return true
	if not ResourceLoader.exists(ISLES_PNG) or not FileAccess.file_exists(ISLES_JSON):
		return false
	_isles_tex = load(ISLES_PNG) as Texture2D
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(ISLES_JSON))
	if j is Dictionary:
		_isles_rects = (j as Dictionary).get("rects", {}) as Dictionary
	return _isles_tex != null


func _is_island_explored(isl_id: int) -> bool:
	if isl_id == 0: return true
	if Lx.state == null: return isl_id == 1
	if Lx.state.island_id == isl_id or Lx.state.relit_islands.has(isl_id): return true
	var prefix: String = "%d:" % isl_id
	for vr: String in Lx.state.visited_regions:
		if vr.begins_with(prefix): return true
	return false


func _play_ui_sfx(sfx_id: String) -> void:
	LxUiJuiceRef.ui_sfx(sfx_id, self) # scale-walked cursor, quiet layers, a settle on open (D4B_E1)


static func _key_just(event: InputEvent, kc: Key) -> bool:
	return event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == kc


static func _joy_btn(event: InputEvent, btn: JoyButton) -> bool:
	return event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == btn
