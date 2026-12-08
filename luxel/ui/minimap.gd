class_name LxMinimap
extends RefCounted
## Compact 52x30 corner minimap of the current room, drawn as the same map as the full one (LxUiMap):
## same terrain colours, same fog, same Wick glyph.

const PANEL_W: float = 52.0
const PANEL_H: float = 30.0
const INNER_W: float = 48.0
const INNER_H: float = 26.0

static var _tex: ImageTexture = null
static var _tex_stamp: String = ""


## D10 BEACON: a place the island is sending the player to (the demo's Manor bridge after the third beacon): an
## expanding gold ring pulses round it on the minimap. INF = none. Set by the island's set pieces.
static var goal_pulse: Vector2 = Vector2.INF


static func draw_minimap(c: CanvasItem, origin: Vector2, blink_t: float) -> void:
	if c == null or Lx.world == null:
		return
	var bounds_v: Variant = Lx.world.call("get_bounds") if Lx.world.has_method("get_bounds") else Lx.world.get("bounds")
	if not (bounds_v is Rect2):
		return
	var bounds: Rect2 = bounds_v as Rect2
	if bounds.size.x <= 1.0 or bounds.size.y <= 1.0:
		return

	var o: Vector2 = origin.round()
	var isl_id: int = int(Lx.world.get("current_island_id")) if Lx.world.get("current_island_id") != null else 1
	LxPixelFont.draw_panel(c, Rect2(o, Vector2(PANEL_W, PANEL_H)), "night", LxBiomePalette.key(isl_id, "border"), "void")
	var inner := Rect2(o + Vector2(2.0, 2.0), Vector2(INNER_W, INNER_H))
	_draw_terrain(c, inner)
	_draw_frame_accents(c, o, inner, isl_id)
	_draw_exits(c, bounds, inner)
	_draw_way_back(c, bounds, inner)
	_draw_interactables(c, bounds, inner, blink_t)
	_draw_boss_alerts(c, bounds, inner, blink_t)
	_draw_goal_pulse(c, bounds, inner, blink_t)
	_draw_player(c, bounds, inner, blink_t)
	_draw_map_hint(c, o)


static func _draw_frame_accents(c: CanvasItem, o: Vector2, inner: Rect2, isl_id: int = 1) -> void:
	var gold: Color = LxBiomePalette.col(isl_id, "glow")
	var apr: Color = LxBiomePalette.col(isl_id, "hi")
	var dusk: Color = LxPalette.PAL["dusk"]
	var x1: float = o.x + PANEL_W - 2.0
	var y1: float = o.y + PANEL_H - 2.0
	# 1 px biome-tinted corner accents on frame border.
	for corner: Array in [[o.x + 1.0, o.y + 1.0, 1.0, 1.0], [x1, o.y + 1.0, -1.0, 1.0], [o.x + 1.0, y1, 1.0, -1.0], [x1, y1, -1.0, -1.0]]:
		var cx0: float = float(corner[0])
		var cy0: float = float(corner[1])
		c.draw_rect(Rect2(cx0, cy0, 1.0, 1.0), gold)
		c.draw_rect(Rect2(cx0 + float(corner[2]), cy0, 1.0, 1.0), apr)
		c.draw_rect(Rect2(cx0, cy0 + float(corner[3]), 1.0, 1.0), apr)
	# Faint N/S/E/W cardinal tick notches on inner border.
	var mx: float = floorf(inner.position.x + inner.size.x * 0.5) - 1.0
	var my: float = floorf(inner.position.y + inner.size.y * 0.5) - 1.0
	c.draw_rect(Rect2(mx, o.y + 1.0, 2.0, 1.0), apr)
	c.draw_rect(Rect2(mx, inner.position.y, 2.0, 1.0), dusk)
	c.draw_rect(Rect2(mx, y1, 2.0, 1.0), dusk)
	c.draw_rect(Rect2(mx, inner.end.y - 1.0, 2.0, 1.0), dusk)
	c.draw_rect(Rect2(o.x + 1.0, my, 1.0, 2.0), dusk)
	c.draw_rect(Rect2(inner.position.x, my, 1.0, 2.0), dusk)
	c.draw_rect(Rect2(x1, my, 1.0, 2.0), dusk)
	c.draw_rect(Rect2(inner.end.x - 1.0, my, 1.0, 2.0), dusk)
	# Compact Biome Micro-Crest tucked neatly left of the minimap border (+ Relit / Harmony / 8/8 Dawn badges)
	c.draw_rect(Rect2(o + Vector2(-8.0, 1.0), Vector2(7.0, 7.0)), LxPalette.PAL["void"] as Color)
	LxHudFx.draw_biome_crest(c, isl_id, o + Vector2(-5.0, 4.0), gold, LxPalette.PAL["cream"] as Color)
	if Lx.state != null:
		if Lx.state.relit_islands.size() >= 8:
			c.draw_rect(Rect2(o + Vector2(-6.0, -1.0), Vector2(3.0, 1.0)), LxPalette.PAL["gold"] as Color)
			c.draw_rect(Rect2(o + Vector2(-5.0, -2.0), Vector2(1.0, 2.0)), LxPalette.PAL["cream"] as Color)
		if Lx.state.relit_islands.has(isl_id):
			c.draw_rect(Rect2(o + Vector2(-7.0, 9.0), Vector2(5.0, 3.0)), LxPalette.PAL["void"] as Color)
			c.draw_rect(Rect2(o + Vector2(-6.0, 10.0), Vector2(3.0, 1.0)), LxPalette.PAL["gold"] as Color)
			c.draw_rect(Rect2(o + Vector2(-5.0, 9.0), Vector2(1.0, 2.0)), LxPalette.PAL["cream"] as Color)
		if bool(Lx.state.story_flags.get("disc_all_%d" % isl_id, false)):
			var sy: float = 15.0 if Lx.state.relit_islands.has(isl_id) else 11.0
			var sc := (o + Vector2(-5.0, sy)).round()
			c.draw_rect(Rect2(sc + Vector2(-2.0, -2.0), Vector2(5.0, 5.0)), LxPalette.PAL["void"] as Color)
			c.draw_rect(Rect2(sc + Vector2(-1.0, 0.0), Vector2(3.0, 1.0)), gold)
			c.draw_rect(Rect2(sc + Vector2(0.0, -1.0), Vector2(1.0, 3.0)), gold)
			c.draw_rect(Rect2(sc, Vector2.ONE), LxPalette.PAL["cream"] as Color)


## Terrain as the island map draws it (D4M): outdoors it samples that map's own images (LxMapTerrain "terrain" where
## Wick has been, "shape" where he hasn't: the same coast, roads and water in night colours); indoors the dungeon's
## look. Cached as one small image; rebuilt only when the room or the fog changes.
static func _draw_terrain(c: CanvasItem, inner: Rect2) -> void:
	var grid_v: Variant = Lx.world.get("grid")
	if not (grid_v is Array) or (grid_v as Array).is_empty():
		return
	var grid: Array = grid_v as Array
	var gh: int = grid.size()
	var gw: int = (grid[0] as PackedStringArray).size()
	if gw <= 0 or gh <= 0:
		return
	var key: String = _fog_key()
	var stamp: String = "%s|%s|%d|%d|%d" % [str(Lx.world.get("current_island_id")), str(Lx.world.get("current_region_id")), gw, gh, LxMapFog.revision() if not key.is_empty() else 0]
	if stamp != _tex_stamp or _tex == null:
		_tex = ImageTexture.create_from_image(_build_image(grid, gw, gh, key))
		_tex_stamp = stamp
	c.draw_texture(_tex, inner.position)


static func _build_image(grid: Array, gw: int, gh: int, key: String) -> Image:
	var iw: int = int(INNER_W); var ih: int = int(INNER_H)
	var img: Image = Image.create(iw, ih, false, Image.FORMAT_RGBA8)
	img.fill(LxPalette.color(LxMapTerrain.SEA))
	var land_c: Color = LxPalette.color(LxMapTerrain.LAND)
	var fog_c: Color = LxPalette.color(LxMapTerrain.FOG_LAND)
	var cols: Dictionary = {}
	for k: String in LxMapTerrain.TILE_COL.keys():
		cols[k] = LxPalette.color(str(LxMapTerrain.TILE_COL[k]))
	# Indoors: the dungeon's own interior look (LxMapStyle), never the outdoor sea and teal land.
	var isl_v: Variant = Lx.world.get("current_island_id")
	var rid_v: Variant = Lx.world.get("current_region_id")
	var style: Dictionary = LxMapStyle.for_region(int(isl_v) if isl_v is int else 1, str(rid_v) if rid_v is String else "")
	if not style.is_empty():
		img.fill(LxMapStyle.col(style, "bg"))
		land_c = LxMapStyle.col(style, "floor")
		for k2: String in ["path", "rail", "stairs", "carpet"]:
			cols[k2] = LxMapStyle.col(style, "grain")
		cols["pit"] = LxMapStyle.col(style, "bg")
	var size_t := Vector2i(gw, gh)
	if style.is_empty() and not key.is_empty() and _paint_from_island(img, gw, gh, key, size_t):
		return img
	for py: int in range(ih):
		var ty: int = clampi(int(floor((float(py) + 0.5) / INNER_H * float(gh))), 0, gh - 1)
		var row: PackedStringArray = grid[ty] as PackedStringArray
		for px: int in range(iw):
			var tx: int = clampi(int(floor((float(px) + 0.5) / INNER_W * float(gw))), 0, row.size() - 1)
			var t: String = row[tx]
			if t == "void":
				continue
			var seen: bool = key.is_empty() or LxMapFog.is_seen(key, size_t, Vector2(tx, ty))
			img.set_pixel(px, py, (cols.get(t, land_c) as Color) if seen else fog_c)
	return img


## Samples the island map's images for this outdoor room, so the corner and the full map read as one map. False when
## the room isn't drawn on the island map (the caller falls back to the plain tile colours).
static func _paint_from_island(img: Image, gw: int, gh: int, key: String, size_t: Vector2i) -> bool:
	var isl: int = int(key.get_slice(":", 0)); var rid: String = key.get_slice(":", 1)
	var data: Dictionary = LxMapTerrain.get_island(isl)
	var regs: Dictionary = data.get("regions", {}) as Dictionary
	if not regs.has(rid) or not (data.get("terrain") is Image) or not (data.get("shape") is Image):
		return false
	var o: Vector2i = (regs[rid] as Dictionary)["origin"] as Vector2i
	var terrain: Image = data["terrain"] as Image; var shape: Image = data["shape"] as Image
	var full: bool = LxMapFog.is_full(key)
	for py: int in range(img.get_height()):
		var ty: int = clampi(int(floor((float(py) + 0.5) / INNER_H * float(gh))), 0, gh - 1)
		for px: int in range(img.get_width()):
			var tx: int = clampi(int(floor((float(px) + 0.5) / INNER_W * float(gw))), 0, gw - 1)
			var mp := Vector2i(o.x + tx, o.y + ty)
			if mp.x < 0 or mp.y < 0 or mp.x >= terrain.get_width() or mp.y >= terrain.get_height():
				continue
			var seen: bool = full or LxMapFog.is_seen(key, size_t, Vector2(tx, ty))
			img.set_pixel(px, py, (terrain if seen else shape).get_pixelv(mp))
	return true


## "<island>:<region>" when this room keeps a fog record (outdoor regions); "" means draw it all as seen.
static func _fog_key() -> String:
	var isl_v: Variant = Lx.world.get("current_island_id")
	var rid_v: Variant = Lx.world.get("current_region_id")
	if not (isl_v is int) or not (rid_v is String) or (rid_v as String).is_empty() or _prop_bool(Lx.world, "is_dungeon"):
		return ""
	if not LxMapTerrain.is_outdoor(isl_v as int, rid_v as String):
		return ""
	return "%d:%s" % [isl_v as int, rid_v as String]


## False for a world point on land Wick hasn't seen yet, so markers don't give away the fog.
static func _seen_at(wpos: Vector2, bounds: Rect2) -> bool:
	var key: String = _fog_key()
	if key.is_empty():
		return true
	var ts: float = float(maxi(1, int(Lx.world.get("tile_size"))))
	var w: int = int(Lx.world.get("width")); var h: int = int(Lx.world.get("height"))
	if w <= 0 or h <= 0:
		return true
	return LxMapFog.is_seen(key, Vector2i(w, h), (wpos - bounds.position) / ts)


static func _draw_interactables(c: CanvasItem, bounds: Rect2, inner: Rect2, blink_t: float) -> void:
	if not Lx.world.has_method("get_interactables"):
		return
	var items_v: Variant = Lx.world.call("get_interactables")
	if not (items_v is Array):
		return
	var pulse_on: bool = LxHudFx.flash_reduced() or fmod(blink_t, 0.7) < 0.35
	for item: Variant in (items_v as Array):
		if not is_instance_valid(item) or not (item is Object):
			continue
		var obj: Object = item as Object
		if not _prop_bool(obj, "active"):
			continue
		var kind: String = str(obj.get("kind"))
		var wpos_v: Variant = obj.get("pos")
		var wpos: Vector2 = (wpos_v as Vector2) if wpos_v is Vector2 else ((obj as Node2D).global_position if obj is Node2D else Vector2.ZERO)
		if kind != "beacon" and not _seen_at(wpos, bounds): # beacons are on the chart from the start (D4M)
			continue
		match kind:
			"beacon": # the island map's colours: gold lit, ice unlit, on a void ground so it reads on any terrain
				var bp: Vector2 = _map_pt(wpos, bounds, inner, 2.0, 2.0)
				c.draw_rect(Rect2(bp - Vector2.ONE, Vector2(4.0, 4.0)), LxPalette.PAL["void"])
				var bid: String = str(obj.get("id"))
				var b_lit: bool = _prop_bool(obj, "lit") or (Lx.state != null and (Lx.state.lit_beacons.has(bid) or bool(Lx.state.story_flags.get(bid, false))))
				c.draw_rect(Rect2(bp, Vector2(2.0, 2.0)), LxPalette.PAL["gold" if b_lit else "ice"])
			"shrine":
				if not _prop_bool(obj, "claimed"):
					var sp: Vector2 = _map_pt(wpos, bounds, inner, 2.0, 2.0)
					c.draw_rect(Rect2(sp, Vector2(2.0, 2.0)), LxPalette.PAL["sky"])
					if pulse_on:
						c.draw_rect(Rect2(sp, Vector2(1.0, 1.0)), LxPalette.PAL["cream"])
			"waystone":
				var ws_col: Color = LxPalette.PAL["ice"] if _prop_bool(obj, "lit") else (LxPalette.PAL["sky"] if pulse_on else LxPalette.PAL["blue"])
				_draw_pip(c, wpos, bounds, inner, 1.0, ws_col)
			"rest_shrine":
				_draw_pip(c, wpos, bounds, inner, 2.0, LxPalette.PAL["apricot"])
			"great_lamp", "great_belfry_brazier":
				var gp: Vector2 = _map_pt(wpos, bounds, inner, 3.0, 3.0)
				c.draw_rect(Rect2(gp.x + 1.0, gp.y, 1.0, 3.0), LxPalette.PAL["gold"])
				c.draw_rect(Rect2(gp.x, gp.y + 1.0, 3.0, 1.0), LxPalette.PAL["gold"])
				c.draw_rect(Rect2(gp.x + 1.0, gp.y + 1.0, 1.0, 1.0), LxPalette.PAL["cream"])
			"door", "locked_door", "switch_door", "combat_gate", "ward_barrier", "dungeon_entrance":
				if _prop_bool(obj, "opened"):
					continue
				var dt_str: String = str(obj.get("door_type"))
				var dp: Vector2 = _map_pt(wpos, bounds, inner, 3.0, 2.0)
				if dt_str == "boss_key":
					c.draw_rect(Rect2(dp, Vector2(3.0, 2.0)), LxPalette.PAL["coral"] if pulse_on else LxPalette.PAL["plum"])
					c.draw_rect(Rect2(dp.x + 1.0, dp.y, 1.0, 2.0), LxPalette.PAL["gold"])
				elif dt_str == "ward_barrier" or kind == "ward_barrier":
					c.draw_rect(Rect2(dp, Vector2(3.0, 2.0)), LxPalette.PAL["deep"])
					c.draw_rect(Rect2(dp.x + 1.0, dp.y, 1.0, 2.0), LxPalette.PAL["ice"] if pulse_on else LxPalette.PAL["sky"])
				else:
					c.draw_rect(Rect2(dp, Vector2(3.0, 2.0)), LxPalette.PAL["plum"])
					c.draw_rect(Rect2(dp.x + 1.0, dp.y, 1.0, 2.0), LxPalette.PAL["apricot"])
			"wick_key", "boss_key", "keepers_flame":
				if _prop_bool(obj, "collected"):
					continue
				var is_boss_key: bool = kind == "boss_key" or kind == "keepers_flame" or str(obj.get("key_kind")) == "keepers_flame"
				if is_boss_key:
					var kp: Vector2 = _map_pt(wpos, bounds, inner, 3.0, 3.0)
					var kc: Color = LxPalette.PAL["gold"] if pulse_on else LxPalette.PAL["coral"]
					c.draw_rect(Rect2(kp.x + 1.0, kp.y, 1.0, 3.0), kc)
					c.draw_rect(Rect2(kp.x, kp.y + 1.0, 3.0, 1.0), kc)
					c.draw_rect(Rect2(kp.x + 1.0, kp.y + 1.0, 1.0, 1.0), LxPalette.PAL["cream"])
				else:
					_draw_pip(c, wpos, bounds, inner, 2.0, LxPalette.PAL["gold"] if pulse_on else LxPalette.PAL["apricot"])
			"bridge", "bridge_platform":
				c.draw_rect(Rect2(_map_pt(wpos, bounds, inner, 3.0, 1.0), Vector2(3.0, 1.0)), LxPalette.PAL["apricot"])
			"road_lamp":
				if _prop_bool(obj, "lit"):
					_draw_pip(c, wpos, bounds, inner, 1.0, LxPalette.PAL["gold"])
			"chest":
				if not _prop_bool(obj, "opened"):
					c.draw_rect(Rect2(_map_pt(wpos, bounds, inner, 2.0, 1.0), Vector2(2.0, 1.0)), LxPalette.PAL["gold"] if pulse_on else LxPalette.PAL["apricot"])
	# Subtle glints ONLY for already-discovered overworld micro-discoveries (never unfound secrets).
	if not _prop_bool(Lx.world, "is_dungeon"):
		var d_isl: int = int(Lx.world.get("current_island_id")) if Lx.world.get("current_island_id") != null else 1
		var fpts: Array[Vector2] = []
		if d_isl == 1 and LxBellChimes.active_instance != null and is_instance_valid(LxBellChimes.active_instance):
			fpts = LxBellChimes.active_instance.get_found_positions()
		elif d_isl >= 2 and LxBiomeDiscoveries.active_instance != null and is_instance_valid(LxBiomeDiscoveries.active_instance):
			fpts = LxBiomeDiscoveries.active_instance.get_found_positions()
		var d_col: Color = LxPalette.PAL["cream"] if pulse_on else LxBiomePalette.col(d_isl, "glow")
		for fp: Vector2 in fpts:
			_draw_pip(c, fp, bounds, inner, 1.0, d_col)


static func _draw_exits(c: CanvasItem, bounds: Rect2, inner: Rect2) -> void:
	if not _prop_bool(Lx.world, "is_dungeon"):
		return
	var exits_v: Variant = Lx.world.get("exits")
	if not (exits_v is Array):
		return
	for ex_v: Variant in (exits_v as Array):
		if not (ex_v is Dictionary):
			continue
		var ex: Dictionary = ex_v as Dictionary
		var did: String = str(ex.get("locked_door_id", ""))
		if not did.is_empty() and Lx.world.has_method("find_interactable"):
			var door: Variant = Lx.world.call("find_interactable", did)
			if is_instance_valid(door) and door is Object and (door as Object).has_method("is_solid") and bool((door as Object).call("is_solid")):
				continue
		var r: Rect2 = LxMapFormat.to_rect2(ex.get("rect", []))
		if r.size.x > 0.0 and r.size.y > 0.0:
			_draw_pip(c, r.get_center(), bounds, inner, 2.0, LxPalette.PAL["gold"])


## The door Wick came in by: a pale chevron on its wall pointing out (LxMapWayBack).
static func _draw_way_back(c: CanvasItem, bounds: Rect2, inner: Rect2) -> void:
	var wb: Dictionary = LxMapWayBack.entry_exit()
	if wb.is_empty():
		return
	var side: Vector2i = wb["side"] as Vector2i
	var p: Vector2 = _map_pt((wb["rect"] as Rect2).get_center(), bounds, inner.grow(-2.0), 1.0, 1.0)
	LxMapWayBack.draw_chevron(c, p, side)


static func _draw_boss_alerts(c: CanvasItem, bounds: Rect2, inner: Rect2, blink_t: float) -> void:
	if not Lx.world.has_method("get_enemies"):
		return
	var enemies_v: Variant = Lx.world.call("get_enemies")
	if not (enemies_v is Array):
		return
	var pulse_on: bool = LxHudFx.flash_reduced() or fmod(blink_t, 0.5) < 0.28
	for item: Variant in (enemies_v as Array):
		if not is_instance_valid(item) or not (item is Object):
			continue
		var obj: Object = item as Object
		if not _prop_bool(obj, "is_boss"):
			continue
		var alive: bool = bool(obj.call("is_alive")) if obj.has_method("is_alive") else (not (obj.get("hp") is float or obj.get("hp") is int) or float(obj.get("hp")) > 0.0)
		if not alive:
			continue
		var wpos: Vector2 = (obj as Node2D).global_position if obj is Node2D else (obj.get("pos") as Vector2 if obj.get("pos") is Vector2 else Vector2.ZERO)
		var pt: Vector2 = _map_pt(wpos, bounds, inner, 2.0, 2.0)
		if pulse_on:
			c.draw_rect(Rect2(pt.x - 1.0, pt.y - 1.0, 4.0, 4.0), LxPalette.PAL["void"])
		c.draw_rect(Rect2(pt, Vector2(2.0, 2.0)), LxPalette.PAL["coral"] if pulse_on else LxPalette.PAL["wine"])


static func _draw_player(c: CanvasItem, bounds: Rect2, inner: Rect2, blink_t: float) -> void:
	if Lx.player == null or not is_instance_valid(Lx.player) or not (Lx.player is Node2D):
		return
	var lan_v: Variant = Lx.player.get("lantern")
	if is_instance_valid(lan_v) and lan_v is Object and (lan_v as Object).has_method("is_out") and bool((lan_v as Object).call("is_out")):
		var lpos_v: Variant = (lan_v as Object).get("pos")
		if lpos_v is Vector2:
			var lp: Vector2 = _map_pt(lpos_v as Vector2, bounds, inner, 2.0, 2.0)
			var stolen: bool = int((lan_v as Object).get("state")) == 4
			c.draw_rect(Rect2(lp, Vector2(2.0, 2.0)), LxPalette.PAL["coral"] if (stolen and (LxHudFx.flash_reduced() or fmod(blink_t, 0.4) < 0.2)) else LxPalette.PAL["gold"])
	var p: Vector2 = _map_pt((Lx.player as Node2D).global_position, bounds, inner.grow(-3.0), 1.0, 1.0)
	var f_v: Variant = Lx.player.get("facing")
	LxMapGlyphs.draw_wick(c, p, (f_v as Vector2) if f_v is Vector2 else Vector2.DOWN, blink_t)


static func _draw_map_hint(c: CanvasItem, origin: Vector2) -> void:
	var glyph: String = "-"
	if Lx.input != null:
		var raw: String = LxStrings.sanitize(Lx.input.get_glyph("lx_map"), 6)
		if not raw.is_empty():
			glyph = raw
	var hint: String = LxStrings.fmt("HUD_MAP_HINT", [glyph])
	LxPixelFont.draw_right(c, hint, origin.x + PANEL_W, origin.y + PANEL_H + 2.0, LxPalette.PAL["stone"], 1)


static func _map_pt(wpos: Vector2, bounds: Rect2, inner: Rect2, w: float, h: float) -> Vector2:
	var nx: float = clampf((wpos.x - bounds.position.x) / bounds.size.x, 0.0, 1.0)
	var ny: float = clampf((wpos.y - bounds.position.y) / bounds.size.y, 0.0, 1.0)
	var px: float = clampf(floorf(inner.position.x + nx * (inner.size.x - w)), inner.position.x, inner.end.x - w)
	var py: float = clampf(floorf(inner.position.y + ny * (inner.size.y - h)), inner.position.y, inner.end.y - h)
	return Vector2(px, py)


static func _draw_pip(c: CanvasItem, wpos: Vector2, bounds: Rect2, inner: Rect2, sz: float, col: Color) -> void:
	c.draw_rect(Rect2(_map_pt(wpos, bounds, inner, sz, sz), Vector2(sz, sz)), col)


static func _prop_bool(obj: Object, prop: String) -> bool:
	var v: Variant = obj.get(prop)
	return v is bool and bool(v)


static func _draw_goal_pulse(c: CanvasItem, bounds: Rect2, inner: Rect2, blink_t: float) -> void:
	if not goal_pulse.is_finite() or Lx.state == null or Lx.state.island_id != 1 or Lx.state.region_id != "overworld":
		return
	var pt: Vector2 = _map_pt(goal_pulse, bounds, inner, 2.0, 2.0) + Vector2.ONE
	var ph: float = 0.0 if LxHudFx.flash_reduced() else fmod(blink_t, 1.0)
	var r: float = roundf(2.0 + ph * 5.0)
	var col: Color = LxPalette.PAL["gold" if ph < 0.5 else "apricot"] as Color
	c.draw_rect(Rect2(pt + Vector2(-r, -r), Vector2(r * 2.0, r * 2.0)), col, false, 1.0)
	c.draw_rect(Rect2(pt - Vector2.ONE, Vector2(2.0, 2.0)), LxPalette.PAL["cream"] as Color)
