class_name LxMapIsland
extends RefCounted
## Island level of the map (MAP_OVERHAUL.md): the island's real terrain (LxMapTerrain + LxMapFog), Wick's arrow,
## the markers he has seen, area names and the current goal. The whole island fits the view: 2 px per tile when it
## fits at that size, else 1 px per tile (Bell Isle). Beacons and dungeon doors always show, with their state (D4M).

const VIEW := Rect2(16.0, 24.0, 232.0, 124.0)
const SNAP_PX: float = 4.0 ## in map px (tiles)
## Landmarks a lamplighter's chart already shows before they are walked to: every beacon and every dungeon door.
const ALWAYS_KINDS: Array[String] = ["beacon", "dungeon"]
const SHOWN_KINDS: Array[String] = ["dungeon", "door", "waystone", "beacon"]
## Waystones inside dungeons show beside their dungeon's door; these have their own short names.
const INNER_WS_KEYS: Dictionary = {"ws_lighthouse_upper": "WS_LIGHTHOUSE_UPPER", "ws_oak_upper": "WS_OAK_UPPER"}


static func clear_cache() -> void:
	LxMapTerrain.clear_cache()


## Markers the player knows about (seen, lit, or entered), for the cursor and the pin.
static func build_island_nodes(isl: int) -> Array[Dictionary]:
	var data: Dictionary = LxMapTerrain.get_island(isl)
	var out: Array[Dictionary] = []
	for m: Dictionary in (data.get("markers", []) as Array):
		if str(m["kind"]) in SHOWN_KINDS and is_marker_known(isl, data, m):
			var nd: Dictionary = m.duplicate()
			nd["island"] = isl
			nd["on"] = is_marker_on(isl, m)
			out.append(nd)
	if Lx.state != null and isl > 0:
		for ws: String in Lx.state.lit_waystones:
			var loc: Dictionary = LxMapFormat.find_waystone(isl, ws)
			var reg: String = str(loc.get("region", ""))
			if reg.is_empty() or (data.get("regions", {}) as Dictionary).has(reg):
				continue
			var door: Dictionary = _door_of(isl, data, reg)
			if door.is_empty():
				continue
			var key: String = str(INNER_WS_KEYS.get(ws, ""))
			var lbl: String = LxStrings.text(key) if not key.is_empty() else LxUiNav.region_display_label(isl, reg, 18)
			out.append({"kind": "waystone", "id": ws, "region": reg, "island": isl, "on": true, "label": lbl,
				"local": door["local"], "pos": (door["pos"] as Vector2) + Vector2(4.0, -3.0), "world_pos": loc.get("pos", Vector2.ZERO)})
	return out


static func _door_of(isl: int, data: Dictionary, rid: String) -> Dictionary:
	var did: String = Lx.packs.dungeon_of(isl, rid) if Lx.packs != null else ""
	for m: Dictionary in (data.get("markers", []) as Array):
		if (not did.is_empty() and str(m.get("dungeon_id", "")) == did) or str(m.get("to", "")) == rid:
			return m
	return {}


static func _region_key(isl: int, rid: String) -> String:
	return "%d:%s" % [isl, rid]


static func region_size(data: Dictionary, rid: String) -> Vector2i:
	var r: Dictionary = (data.get("regions", {}) as Dictionary).get(rid, {}) as Dictionary
	return Vector2i(int(r.get("w", 1)), int(r.get("h", 1)))


static func is_marker_known(isl: int, data: Dictionary, m: Dictionary) -> bool:
	if Lx.state == null:
		return false
	if isl == 0: ## Wick's own house: always known
		return true
	var kind: String = str(m["kind"])
	if kind in ALWAYS_KINDS:
		return true
	if kind == "waystone" and Lx.state.lit_waystones.has(str(m["id"])):
		return true
	if kind == "beacon" and Lx.state.lit_beacons.has(str(m["id"])):
		return true
	if kind in ["dungeon", "door"] and Lx.state.visited_regions.has(_region_key(isl, str(m.get("to", "")))):
		return true
	var rid: String = str(m["region"])
	return LxMapFog.is_seen(_region_key(isl, rid), region_size(data, rid), m["local"] as Vector2)


static func is_marker_on(isl: int, m: Dictionary) -> bool:
	if Lx.state == null:
		return false
	match str(m["kind"]):
		"waystone": return Lx.state.lit_waystones.has(str(m["id"]))
		"beacon": return Lx.state.lit_beacons.has(str(m["id"])) or bool(Lx.state.story_flags.get(str(m["id"]), false))
		"dungeon":
			var did: String = str(m.get("dungeon_id", ""))
			return Lx.packs != null and LxMapDungeon.is_dungeon_done(Lx.packs.dungeon(did))
	return true


## Wick on this island's map: {"pos", "facing", "inside"} or {} when he is elsewhere.
static func wick_on_map(isl: int, data: Dictionary) -> Dictionary:
	if Lx.state == null or Lx.state.island_id != isl or data.is_empty():
		return {}
	var rid: String = Lx.state.region_id
	var facing: Vector2 = Vector2.DOWN
	var local: Vector2 = Lx.state.spawn_pos
	if Lx.player != null and is_instance_valid(Lx.player) and Lx.player is Node2D:
		var fv: Variant = Lx.player.get("facing")
		if fv is Vector2:
			facing = fv as Vector2
		if Lx.world != null and is_instance_valid(Lx.world) and str(Lx.world.get("current_region_id")) == rid:
			local = (Lx.player as Node2D).global_position
	var p: Vector2 = LxMapTerrain.to_map(data, rid, local)
	if p.x >= 0.0:
		return {"pos": p.round(), "facing": facing, "inside": false}
	# Inside a dungeon or a cave: stand on its door.
	var door: Dictionary = _door_of(isl, data, rid)
	return {} if door.is_empty() else {"pos": door["pos"], "facing": facing, "inside": true}


## The goal: {"text": String, "points": Array[Vector2]} from Bell Isle's objective, else beacons -> lamp -> onward.
static func goal(isl: int, data: Dictionary, from: Vector2) -> Dictionary:
	var markers: Array = data.get("markers", []) as Array
	var pts: Array[Vector2] = []
	var text_id: String = ""
	if isl == 1 and Lx.state != null:
		text_id = LxIsland1TutorialFlow.new().current_objective()
		match text_id:
			"ISL1_OBJ_LANTERN": pts = _points(markers, "lantern_pickup", "")
			"ISL1_OBJ_WARDEN": pts = _points(markers, "waystone", "ws_plaza")
			"ISL1_OBJ_BEACONS", "DEMO_OBJ_ORCHARD": pts = _next_beacon(isl, markers) # Pip's order: the Orchard first, the others stay plain
			"ISL1_OBJ_ARCH", "ISL1_OBJ_BELFRY", "ISL1_OBJ_LAMP": pts = _dungeon_points(markers, "belfry")
			"ISL1_OBJ_UNDERCROFT": pts = _dungeon_points(markers, "undercroft")
			"DEMO_OBJ_ARCH":
				pts = [LxMapTerrain.to_map(data, "overworld", LxOwDemoCaveIn.TRIGGER.get_center()).round()]
			"ISL1_OBJ_MANOR":
				pts = _dungeon_points(markers, "manor")
				if LxDemo.active() and Lx.state.region_id == "overworld":
					pts = [LxMapTerrain.to_map(data, "overworld", LxOwManorGate.CENTER).round()]
			"DEMO_OBJ_TOWN":
				pts = [LxMapTerrain.to_map(data, "bell_yard", Vector2(384, 464)).round()]
				# The arch is rubble from this side: ring the Manor bridge, where Pip and the needle point.
				if Lx.state.region_id == "overworld" and not bool(Lx.state.story_flags.get(LxDemo.FLAG_ARCH_CLEARED, false)):
					pts = [LxMapTerrain.to_map(data, "overworld", LxOwManorGate.CENTER).round()]
			"DEMO_OBJ_DOOR", "DEMO_OBJ_DOOR_HOME": # the clapper home to the Belfry's great door; from the overworld the way runs over the Manor bridge
				pts = [LxMapTerrain.to_map(data, "belfry_forecourt", Vector2(288, 41)).round()]
				if pts[0].x < 0.0 or (Lx.state.region_id == "overworld" and not bool(Lx.state.story_flags.get(LxDemo.FLAG_ARCH_CLEARED, false))):
					pts = [LxMapTerrain.to_map(data, "overworld", LxOwManorGate.CENTER).round()]
			"DEMO_OBJ_DONE", "DEMO_OBJ_HUNT": return {}
			"ISL1_OBJ_EAST": pts = _points(markers, "isle_exit", "")
		if not pts.is_empty():
			return {"text": LxFolkData.tr_id(text_id), "points": pts}
	if isl <= 0 or Lx.state == null:
		return {}
	pts = _unlit_beacons(isl, markers)
	if not pts.is_empty():
		return {"text": LxStrings.text("MAP_GOAL_BEACONS"), "points": [_nearest(pts, from)]}
	if not Lx.state.relit_islands.has(isl):
		for m: Dictionary in markers:
			if str(m["kind"]) == "dungeon" and not is_marker_on(isl, m):
				pts.append(m["pos"] as Vector2)
		if not pts.is_empty():
			return {"text": LxStrings.text("MAP_GOAL_LAMP"), "points": [_nearest(pts, from)]}
	pts = _points(markers, "isle_exit", "")
	return {"text": LxStrings.text("MAP_GOAL_ONWARD"), "points": pts} if not pts.is_empty() else {}


static func _points(markers: Array, kind: String, id: String) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for m: Dictionary in markers:
		if str(m["kind"]) == kind and (id.is_empty() or str(m["id"]) == id):
			out.append(m["pos"] as Vector2)
	return out


static func _dungeon_points(markers: Array, did_part: String) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for m: Dictionary in markers:
		if str(m["kind"]) == "dungeon" and str(m.get("dungeon_id", "")).contains(did_part):
			out.append(m["pos"] as Vector2)
	return out


static func _unlit_beacons(isl: int, markers: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for m: Dictionary in markers:
		if str(m["kind"]) == "beacon" and not is_marker_on(isl, m):
			out.append(m["pos"] as Vector2)
	return out


## Bell Isle's beacons in the order Pip leads to them (Orchard -> Observatory -> Bridge): the first unlit one.
const BEACON_ORDER: Array[String] = ["beacon_orchard", "beacon_observatory", "beacon_bridge"]


static func _next_beacon(isl: int, markers: Array) -> Array[Vector2]:
	for bid: String in BEACON_ORDER:
		for m: Dictionary in markers:
			if str(m["kind"]) == "beacon" and str(m["id"]) == bid and not is_marker_on(isl, m):
				var one: Array[Vector2] = [m["pos"] as Vector2]
				return one
	return _unlit_beacons(isl, markers)


static func _nearest(pts: Array[Vector2], from: Vector2) -> Vector2:
	var best: Vector2 = pts[0]
	for p: Vector2 in pts:
		if p.distance_squared_to(from) < best.distance_squared_to(from):
			best = p
	return best


## Screen px per map px (tile) for this island: 2 when the whole island fits the view at that size, else 1.
static func px(data: Dictionary) -> float:
	var sz := Vector2(data.get("size", Vector2i.ONE) as Vector2i)
	return 2.0 if sz.x * 2.0 <= VIEW.size.x and sz.y * 2.0 <= VIEW.size.y else 1.0


static func view_map_size(data: Dictionary) -> Vector2:
	return VIEW.size / px(data)


## Top-left of the map image on screen: centred when it fits, else scrolled by `pan` (map px).
static func image_origin(data: Dictionary, pan: Vector2) -> Vector2:
	var S: float = px(data)
	var sz := Vector2(data.get("size", Vector2i.ONE) as Vector2i) * S
	var ox: float = VIEW.position.x + floorf((VIEW.size.x - sz.x) * 0.5) if sz.x <= VIEW.size.x else VIEW.position.x - pan.x * S
	var oy: float = VIEW.position.y + floorf((VIEW.size.y - sz.y) * 0.5) if sz.y <= VIEW.size.y else VIEW.position.y - pan.y * S
	return Vector2(ox, oy).round()


## Pan (map px) that keeps `p` inside the view with a margin.
static func pan_to_show(data: Dictionary, pan: Vector2, p: Vector2, margin: float = 12.0) -> Vector2:
	var sz := Vector2(data.get("size", Vector2i.ONE) as Vector2i)
	var out: Vector2 = pan
	for ax: int in [0, 1]:
		var vs: float = view_map_size(data)[ax]
		if sz[ax] <= vs:
			out[ax] = 0.0
			continue
		if p[ax] - out[ax] < margin: out[ax] = p[ax] - margin
		elif p[ax] - out[ax] > vs - margin: out[ax] = p[ax] - vs + margin
		out[ax] = clampf(roundf(out[ax]), 0.0, sz[ax] - vs)
	return out


static func name_at(data: Dictionary, p: Vector2) -> String:
	var best: String = ""
	var best_area: float = INF
	for n: Dictionary in (data.get("names", []) as Array):
		var r: Rect2 = n["rect"] as Rect2
		if r.has_point(p) and r.get_area() < best_area:
			best = str(n["text"]); best_area = r.get_area()
	return best


static func marker_at(nodes: Array[Dictionary], p: Vector2) -> int:
	var best: int = -1
	var best_d: float = SNAP_PX * SNAP_PX
	for i: int in range(nodes.size()):
		var d: float = (nodes[i]["pos"] as Vector2).distance_squared_to(p)
		if d <= best_d:
			best = i; best_d = d
	return best


static func draw_island(ci: CanvasItem, isl: int, data: Dictionary, pan: Vector2, nodes: Array[Dictionary], hover: int, cursor: Vector2, show_cursor: bool, goal_d: Dictionary, elapsed: float) -> void:
	ci.draw_rect(VIEW, LxPalette.color(LxMapTerrain.SEA))
	if data.is_empty():
		LxPixelFont.draw_centered(ci, LxStrings.text("MAP_UNEXPLORED"), VIEW.get_center().x, VIEW.get_center().y - 3.0, LxPalette.PAL["mauve"] as Color, 1)
		return
	var S: float = px(data)
	var o: Vector2 = image_origin(data, pan)
	var tex: ImageTexture = LxMapFog.texture_for(data)
	var src := Rect2((VIEW.position - o) / S, VIEW.size / S).intersection(Rect2(Vector2.ZERO, Vector2(data["size"] as Vector2i)))
	if src.has_area():
		ci.draw_texture_rect_region(tex, Rect2(o + src.position * S, src.size * S), src)
	var wk: Dictionary = wick_on_map(isl, data)
	var wp: Vector2 = Vector2(-99.0, -99.0)
	if not wk.is_empty():
		wp = o + (wk["pos"] as Vector2) * S
		wp = Vector2(clampf(wp.x, VIEW.position.x + 6.0, VIEW.end.x - 7.0), clampf(wp.y, VIEW.position.y + 6.0, VIEW.end.y - 7.0))
	var busy: Array[Vector2] = [wp]
	for nd: Dictionary in nodes:
		busy.append(o + (nd["pos"] as Vector2) * S)
	for gp0: Variant in (goal_d.get("points", []) as Array):
		busy.append(o + (gp0 as Vector2) * S)
	# Area names first so markers sit on top of them; the ones Wick has seen are placed first and never overlap.
	var labels: Array = []
	for n: Dictionary in (data.get("names", []) as Array):
		var rid: String = str(n["region"])
		var origin := Vector2((data["regions"] as Dictionary)[rid]["origin"] as Vector2i)
		labels.append([n, LxMapFog.is_seen(_region_key(isl, rid), region_size(data, rid), (n["pos"] as Vector2) - origin)])
	labels.sort_custom(func(x: Array, y: Array) -> bool: return bool(x[1]) and not bool(y[1]))
	var placed: Array[Rect2] = []
	for lb: Array in labels:
		var n: Dictionary = lb[0] as Dictionary
		var seen: bool = bool(lb[1])
		var np: Vector2 = o + (n["pos"] as Vector2) * S
		var half: float = float(LxPixelFont.width(str(n["text"]), 1)) * 0.5
		np.x = clampf(np.x, VIEW.position.x + half + 2.0, VIEW.end.x - half - 2.0)
		for dy: float in [0.0, -8.0, 8.0, -14.0, 14.0]:
			var lp := Vector2(np.x, np.y + dy)
			var lr := Rect2(lp.x - half - 1.0, lp.y - 3.0, half * 2.0 + 2.0, 7.0)
			if not VIEW.grow(-2.0).encloses(lr) or busy.any(func(bp: Vector2) -> bool: return lr.grow(5.0).has_point(bp)):
				continue
			if placed.any(func(pr: Rect2) -> bool: return pr.grow(2.0).intersects(lr)):
				continue
			LxPixelFont.draw_centered(ci, str(n["text"]), lp.x, lp.y - 2.0, LxPalette.PAL["stone" if seen else "mauve"] as Color, 1, LxPalette.PAL["void"] as Color)
			placed.append(lr)
			break
	for i: int in range(nodes.size()):
		var mp: Vector2 = o + (nodes[i]["pos"] as Vector2) * S
		if VIEW.grow(-2.0).has_point(mp):
			LxMapGlyphs.draw_marker(ci, str(nodes[i]["kind"]), mp, bool(nodes[i].get("on", true)))
	for gp_v: Variant in (goal_d.get("points", []) as Array):
		var gp: Vector2 = o + (gp_v as Vector2) * S
		if VIEW.has_point(gp):
			LxMapGlyphs.draw_goal(ci, gp, elapsed, marker_at(nodes, gp_v as Vector2) < 0)
	if not wk.is_empty():
		LxMapGlyphs.draw_wick(ci, wp, wk["facing"] as Vector2, elapsed)
	if show_cursor:
		LxMapGlyphs.draw_cursor(ci, o + ((nodes[hover]["pos"] as Vector2) if hover >= 0 else cursor) * S)
