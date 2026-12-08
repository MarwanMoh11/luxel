class_name LxMapFog
extends RefCounted
## What Wick has seen of each outdoor region (MAP_OVERHAUL.md "Explored rule and save field").
## Cells of CELL x CELL tiles; a cell is seen once it was within REVEAL px of Wick (about his screen).
## Saved as a base64 bitmask per region in Lx.state.world_vars[SCOPE]["<island>:<region>"]; "*" = all seen.

const CELL: int = 2
const REVEAL := Vector2(224.0, 128.0)
const SCOPE: String = "map_seen"
const LEGACY_PLAY_S: float = 60.0

static var _masks: Dictionary = {}
static var _bound_scope: Dictionary = {}
static var _bound_vars: Dictionary = {}
static var _rev: int = 1
static var _tex: Dictionary = {} ## island -> {"rev": int, "tex": ImageTexture}


static func revision() -> int:
	_root()
	return _rev


static func _root() -> Dictionary:
	if Lx.state == null:
		return {}
	var wv: Dictionary = Lx.state.world_vars
	if not is_same(wv, _bound_vars) or not (wv.get(SCOPE) is Dictionary) or not is_same(wv[SCOPE], _bound_scope):
		if not (wv.get(SCOPE) is Dictionary):
			var d: Dictionary = {}
			if Lx.state.play_time_s > LEGACY_PLAY_S: ## a save from before this field: trust visited_regions
				for vr: String in Lx.state.visited_regions:
					d[vr] = "*"
			wv[SCOPE] = d
		_bound_vars = wv; _bound_scope = wv[SCOPE] as Dictionary
		_masks.clear(); _rev += 1
	return _bound_scope


static func cells_for(size_tiles: Vector2i) -> Vector2i:
	return Vector2i(ceili(float(size_tiles.x) / float(CELL)), ceili(float(size_tiles.y) / float(CELL)))


static func _mask(key: String, cells: Vector2i) -> PackedByteArray:
	if _masks.has(key):
		return _masks[key] as PackedByteArray
	var raw: Variant = _root().get(key, "")
	var m := PackedByteArray()
	if raw is String and not (raw as String).is_empty() and raw != "*":
		m = Marshalls.base64_to_raw(raw as String)
	var need: int = (cells.x * cells.y + 7) / 8
	if m.size() != need:
		m.resize(need); m.fill(0)
	_masks[key] = m
	return m


static func is_full(key: String) -> bool:
	return _root().get(key, "") == "*"


static func is_seen(key: String, size_tiles: Vector2i, tile: Vector2) -> bool:
	if is_full(key):
		return true
	var cells: Vector2i = cells_for(size_tiles)
	var cx: int = clampi(floori(tile.x / float(CELL)), 0, cells.x - 1)
	var cy: int = clampi(floori(tile.y / float(CELL)), 0, cells.y - 1)
	var idx: int = cy * cells.x + cx
	var m: PackedByteArray = _mask(key, cells)
	return idx >> 3 < m.size() and (m[idx >> 3] & (1 << (idx & 7))) != 0


static func any_seen(key: String, size_tiles: Vector2i) -> bool:
	if is_full(key):
		return true
	for b: int in _mask(key, cells_for(size_tiles)):
		if b != 0:
			return true
	return false


## Marks the cells around a region-local pixel position. Returns true when something new was seen.
static func reveal(isl: int, rid: String, pos_px: Vector2, tile_px: int, size_tiles: Vector2i) -> bool:
	var key: String = "%d:%s" % [isl, rid]
	var root: Dictionary = _root()
	if Lx.state == null or root.get(key, "") == "*":
		return false
	var cells: Vector2i = cells_for(size_tiles)
	var m: PackedByteArray = _mask(key, cells)
	var cpx: float = float(maxi(1, tile_px * CELL))
	var x0: int = clampi(floori((pos_px.x - REVEAL.x) / cpx), 0, cells.x - 1)
	var x1: int = clampi(floori((pos_px.x + REVEAL.x) / cpx), 0, cells.x - 1)
	var y0: int = clampi(floori((pos_px.y - REVEAL.y) / cpx), 0, cells.y - 1)
	var y1: int = clampi(floori((pos_px.y + REVEAL.y) / cpx), 0, cells.y - 1)
	var changed: bool = false
	for cy: int in range(y0, y1 + 1):
		for cx: int in range(x0, x1 + 1):
			var idx: int = cy * cells.x + cx
			var bit: int = 1 << (idx & 7)
			if (m[idx >> 3] & bit) == 0:
				m[idx >> 3] = m[idx >> 3] | bit
				changed = true
	if changed:
		_masks[key] = m
		root[key] = Marshalls.raw_to_base64(m)
		_rev += 1
	return changed


## Called by the map screen every few frames, visible or not.
static func tick() -> void:
	if Lx.state == null or Lx.world == null or not is_instance_valid(Lx.world) or Lx.player == null or not is_instance_valid(Lx.player):
		return
	if not (Lx.player is Node2D) or bool(Lx.world.get("is_dungeon")):
		return
	var isl_v: Variant = Lx.world.get("current_island_id"); var rid_v: Variant = Lx.world.get("current_region_id")
	if not (isl_v is int) or not (rid_v is String) or (rid_v as String).is_empty():
		return
	var isl: int = isl_v as int; var rid: String = rid_v as String
	if not LxMapTerrain.is_outdoor(isl, rid):
		return
	var w: int = int(Lx.world.get("width")); var h: int = int(Lx.world.get("height")); var ts: int = int(Lx.world.get("tile_size"))
	if w > 0 and h > 0:
		reveal(isl, rid, (Lx.player as Node2D).global_position, ts, Vector2i(w, h))


## The island's map image with unseen land as a flat silhouette. Rebuilt only when something new was seen.
static func texture_for(data: Dictionary) -> ImageTexture:
	var isl: int = int(data.get("island", -1))
	var rev: int = revision()
	var c: Dictionary = _tex.get(isl, {}) as Dictionary
	if not c.is_empty() and int(c.get("rev", -1)) == rev and is_same(c.get("data"), data):
		return c["tex"] as ImageTexture
	var terrain: Image = data["terrain"] as Image
	var img: Image = (data["shape"] as Image).duplicate() as Image
	var regions: Dictionary = data["regions"] as Dictionary
	for rid: String in data["order"]:
		var r: Dictionary = regions[rid] as Dictionary
		var key: String = "%d:%s" % [isl, rid]
		var o: Vector2i = r["origin"] as Vector2i
		var size_t := Vector2i(int(r["w"]), int(r["h"]))
		var full: bool = is_full(key)
		var cells: Vector2i = cells_for(size_t)
		var m: PackedByteArray = _mask(key, cells)
		var grid: Array = r["grid"] as Array
		for cy: int in range(cells.y):
			for cx: int in range(cells.x):
				var idx: int = cy * cells.x + cx
				if (full or (m[idx >> 3] & (1 << (idx & 7))) != 0) and _cell_has_land(grid, cx, cy):
					var src := Rect2i(o + Vector2i(cx, cy) * CELL, Vector2i(CELL, CELL))
					img.blit_rect(terrain, src, src.position)
	var road: Color = LxPalette.PAL["stone"] as Color
	for lk: Dictionary in data["links"]:
		var r2: Dictionary = regions[str(lk["region"])] as Dictionary
		if not is_seen("%d:%s" % [isl, str(lk["region"])], Vector2i(int(r2["w"]), int(r2["h"])), lk["local"] as Vector2):
			continue
		var a: Vector2 = lk["a"] as Vector2; var b: Vector2 = lk["b"] as Vector2
		var n: int = maxi(1, int(a.distance_to(b)))
		for i: int in range(0, n + 1, 2):
			var p := Vector2i(a.lerp(b, float(i) / float(n)).round())
			if p.x >= 0 and p.y >= 0 and p.x < img.get_width() and p.y < img.get_height() and img.get_pixelv(p) == (LxPalette.color(LxMapTerrain.SEA)):
				img.set_pixelv(p, road)
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_tex[isl] = {"rev": rev, "tex": tex, "data": data}
	return tex


static func _cell_has_land(grid: Array, cx: int, cy: int) -> bool:
	for y: int in range(cy * CELL, mini(cy * CELL + CELL, grid.size())):
		var row: PackedStringArray = grid[y] as PackedStringArray
		for x: int in range(cx * CELL, mini(cx * CELL + CELL, row.size())):
			if row[x] != "void":
				return true
	return false
