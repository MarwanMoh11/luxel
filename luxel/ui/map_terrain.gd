class_name LxMapTerrain
extends RefCounted
## Island map data from the real rooms (docs/fullgame/epic/MAP_OVERHAUL.md): every outdoor region of an island
## laid out by following its exits, one pixel per tile, plus markers, area names and exit links.
## Built once per island and cached; LxMapFog adds what Wick has seen.

const INTERIOR_PREFIXES: Array[String] = ["cave_", "trial_", "sb_", "superboss_", "_proof"]
const TILE_COL: Dictionary = {
	"wall": "void", "cracked": "void", "pit": "void", "path": "stone", "rail": "stone", "stairs": "stone",
	"bridge": "apricot", "water": "blue", "tide": "blue", "bramble": "pine", "phantom": "dusk",
}
const LAND: String = "teal"
const SEA: String = "deep"
const FOG_LAND: String = "dusk"
const GAP: float = 2.0 ## tiles between an exit and the arrival point drawn beyond it
const MARGIN: int = 3

static var _cache: Dictionary = {}


static func clear_cache() -> void:
	_cache.clear()


static func get_island(isl: int) -> Dictionary:
	if not _cache.has(isl):
		_cache[isl] = _build(isl)
	return _cache[isl] as Dictionary


static func is_outdoor(isl: int, rid: String) -> bool:
	for p: String in INTERIOR_PREFIXES:
		if rid.begins_with(p):
			return false
	if Lx.packs != null and not Lx.packs.dungeon_of(isl, rid).is_empty():
		return false
	return true


## Region-local pixel position -> composite map pixel (1 px per tile). Vector2(-1, -1) when the region isn't drawn.
static func to_map(data: Dictionary, rid: String, local_px: Vector2) -> Vector2:
	var regs: Dictionary = data.get("regions", {}) as Dictionary
	if not regs.has(rid):
		return Vector2(-1.0, -1.0)
	var r: Dictionary = regs[rid] as Dictionary
	return Vector2(r["origin"] as Vector2i) + local_px / float(int(r["ts"]))


static func _read_json(isl: int, rid: String) -> Dictionary:
	var path: String = "res://luxel/islands/%d/%s.json" % [isl, rid]
	if not FileAccess.file_exists(path):
		return {}
	var p: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return p as Dictionary if p is Dictionary else {}


static func _load_region(isl: int, rid: String) -> Dictionary:
	var j: Dictionary = _read_json(isl, rid)
	var mpath: String = "res://luxel/islands/%d/%s.map" % [isl, rid]
	if j.is_empty() or bool(j.get("is_dungeon", false)) or not FileAccess.file_exists(mpath):
		return {}
	var m: Dictionary = LxMapFormat.parse_map(mpath)
	var w: int = int(m.get("width", 0)); var h: int = int(m.get("height", 0))
	if w <= 0 or h <= 0:
		return {}
	var grid: Array = m.get("grid", []) as Array
	var x0: int = w; var y0: int = h; var x1: int = -1; var y1: int = -1
	for y: int in range(h):
		var row: PackedStringArray = grid[y] as PackedStringArray
		for x: int in range(row.size()):
			if row[x] != "void":
				x0 = mini(x0, x); y0 = mini(y0, y); x1 = maxi(x1, x); y1 = maxi(y1, y)
	if x1 < 0:
		return {}
	return {"id": rid, "json": j, "grid": grid, "w": w, "h": h, "ts": int(j.get("tile_size", 16)),
		"land": Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1), "origin": Vector2i.ZERO}


static func _edge_dir(c: Vector2, size: Vector2) -> Vector2:
	var best: float = c.y; var d := Vector2(0.0, -1.0)
	if size.y - c.y < best: best = size.y - c.y; d = Vector2(0.0, 1.0)
	if c.x < best: best = c.x; d = Vector2(-1.0, 0.0)
	if size.x - c.x < best: d = Vector2(1.0, 0.0)
	return d


static func _land_at(r: Dictionary, origin: Vector2i) -> Rect2i:
	var l: Rect2i = r["land"] as Rect2i
	return Rect2i(l.position + origin, l.size).grow(1)


## First origin near `base` whose land clears every placed region: push outward along d, or slide sideways.
static func _find_free(base: Vector2, d: Vector2, r: Dictionary, placed: Array[Dictionary]) -> Vector2i:
	var side := Vector2(absf(d.y), absf(d.x))
	for step: int in range(0, 160):
		for k: int in range(0, step + 1):
			var m: int = step - k
			for sgn: int in ([1] if m == 0 else [1, -1]):
				var o := Vector2i((base + d * float(k) + side * float(m * sgn)).round())
				var lr: Rect2i = _land_at(r, o)
				var hit: bool = false
				for p: Dictionary in placed:
					if lr.intersects(_land_at(p, p["origin"] as Vector2i)):
						hit = true; break
				if not hit:
					return o
	return Vector2i(base.round())


static func _sorted_exits(j: Dictionary) -> Array[Dictionary]:
	var open_ex: Array[Dictionary] = []; var gated: Array[Dictionary] = []
	for e_v: Variant in (j.get("exits", []) as Array):
		if e_v is Dictionary:
			var e: Dictionary = e_v as Dictionary
			var locked: bool = not str(e.get("locked_door_id", "")).is_empty() or not (e.get("requires_flags", []) as Array).is_empty()
			(gated if locked else open_ex).append(e)
	return open_ex + gated


static func _build(isl: int) -> Dictionary:
	var root: Dictionary = _load_region(isl, "overworld")
	if root.is_empty():
		return {}
	var regions: Dictionary = {"overworld": root}
	var placed: Array[Dictionary] = [root]
	var links: Array[Dictionary] = []
	var exits_out: Array[Dictionary] = [] ## exits leaving the drawn land: doors, dungeons, other islands
	var q: Array[String] = ["overworld"]
	while not q.is_empty():
		var rid: String = q.pop_front()
		var reg: Dictionary = regions[rid] as Dictionary
		var ts: float = float(int(reg["ts"]))
		for ex: Dictionary in _sorted_exits(reg["json"] as Dictionary):
			var to: String = str(ex.get("to_region", ""))
			var er: Rect2 = LxMapFormat.to_rect2(ex.get("rect", []))
			var c: Vector2 = er.get_center() / ts
			if to.is_empty() or to == rid or regions.has(to):
				continue
			if to.contains(":") or int(ex.get("to_island", isl)) != isl or not is_outdoor(isl, to):
				exits_out.append({"region": rid, "to": to, "local": c, "exit": ex})
				continue
			var child: Dictionary = _load_region(isl, to)
			if child.is_empty():
				exits_out.append({"region": rid, "to": to, "local": c, "exit": ex})
				continue
			# A room can name the region it is drawn beside ("map_parent"): placed only from that one.
			var mp: String = str((child["json"] as Dictionary).get("map_parent", ""))
			if not mp.is_empty() and mp != rid and _read_json(isl, mp).size() > 0:
				continue
			var cts: float = float(int(child["ts"]))
			var sp: Vector2 = LxMapFormat.to_vec2(ex.get("to_spawn", []), Vector2(child["land"].get_center()) * cts) / cts
			var d: Vector2 = _edge_dir(c, Vector2(float(int(reg["w"])), float(int(reg["h"]))))
			var base: Vector2 = Vector2(reg["origin"] as Vector2i) + c + d * GAP - sp
			child["origin"] = _find_free(base, d, child, placed)
			regions[to] = child; placed.append(child); q.append(to)
			links.append({"region": rid, "to": to, "local": c, "a": Vector2(reg["origin"] as Vector2i) + c, "b": Vector2(child["origin"] as Vector2i) + sp})
	_add_door_roads(regions, links)
	# Crop to the land plus a margin and move every origin so the map starts at (0, 0).
	var bounds: Rect2i = _land_at(root, root["origin"] as Vector2i)
	for r: Dictionary in placed:
		bounds = bounds.merge(_land_at(r, r["origin"] as Vector2i))
	bounds = bounds.grow(MARGIN)
	for r: Dictionary in placed:
		r["origin"] = (r["origin"] as Vector2i) - bounds.position
	var shift := Vector2(bounds.position)
	for lk: Dictionary in links:
		lk["a"] = (lk["a"] as Vector2) - shift; lk["b"] = (lk["b"] as Vector2) - shift
	var out: Dictionary = {"island": isl, "size": bounds.size, "regions": regions, "order": placed.map(func(r: Dictionary) -> String: return str(r["id"])), "links": links}
	_paint(out)
	out["markers"] = _collect_markers(isl, out, exits_out)
	out["names"] = _collect_names(isl, out)
	return out


## Every door between two drawn rooms gets its road on the map, from door to door, not only the door each room was
## placed from (the forecourt is drawn above the gardens' lane; the town's road to it is drawn too).
static func _add_door_roads(regions: Dictionary, links: Array[Dictionary]) -> void:
	var have: Dictionary = {}
	for lk: Dictionary in links:
		have["%s|%s" % [lk["region"], lk.get("to", "")]] = true
		have["%s|%s" % [lk.get("to", ""), lk["region"]]] = true
	for rid_v: Variant in regions.keys():
		var rid: String = str(rid_v)
		var reg: Dictionary = regions[rid] as Dictionary
		var ts: float = float(int(reg["ts"]))
		for ex: Dictionary in _sorted_exits(reg["json"] as Dictionary):
			var to: String = str(ex.get("to_region", ""))
			if to == rid or not regions.has(to) or have.has("%s|%s" % [rid, to]) or bool(ex.get("one_way", false)):
				continue
			var other: Dictionary = regions[to] as Dictionary
			var back: Rect2 = Rect2()
			for bx: Dictionary in _sorted_exits(other["json"] as Dictionary):
				if str(bx.get("to_region", "")) == rid:
					back = LxMapFormat.to_rect2(bx.get("rect", []))
					break
			if not back.has_area():
				continue
			var c: Vector2 = LxMapFormat.to_rect2(ex.get("rect", [])).get_center() / ts
			links.append({"region": rid, "to": to, "local": c, "a": Vector2(reg["origin"] as Vector2i) + c,
				"b": Vector2(other["origin"] as Vector2i) + back.get_center() / float(int(other["ts"]))})
			have["%s|%s" % [rid, to]] = true
			have["%s|%s" % [to, rid]] = true


## The two island images, one pixel per tile: "terrain" (seen, full colour) and "shape" (not yet seen: the same
## coast, roads and water in the dim night colours, so the island reads as a map before it is walked; D4M).
## A region's outer wall mass is carved away (only walls beside floor stay, as its cliff edge), so rooms show their
## true shape instead of a rectangle; land gets a 1 px surf rim and a 1 px shadow below.
static func _paint(data: Dictionary) -> void:
	var sz: Vector2i = data["size"] as Vector2i
	var cls := PackedByteArray(); cls.resize(sz.x * sz.y); cls.fill(0)
	for rid: String in data["order"]:
		var r: Dictionary = (data["regions"] as Dictionary)[rid] as Dictionary
		_classify(r, r["origin"] as Vector2i, sz, cls)
	data["cls"] = cls ## kept for the world level's silhouette baker (tests/luxel/map_isles_bake.gd)
	data["terrain"] = _paint_image(sz, cls, SEEN_COL)
	data["shape"] = _paint_image(sz, cls, FOG_COL)


## Tile classes on the composite map (0 = nothing drawn).
enum Px { NONE, LAND, ROAD, BRIDGE, WATER, EDGE, PIT, GREEN, MASS }
const SEEN_COL: Dictionary = {Px.LAND: "teal", Px.ROAD: "stone", Px.BRIDGE: "apricot", Px.WATER: "blue", Px.EDGE: "pine",
	Px.PIT: "void", Px.GREEN: "jade", Px.MASS: "night", "rim": "blue", "drop": "void"}
const FOG_COL: Dictionary = {Px.LAND: "dusk", Px.ROAD: "plum", Px.BRIDGE: "mauve", Px.WATER: "deep", Px.EDGE: "night",
	Px.PIT: "void", Px.GREEN: "dusk", Px.MASS: "night", "rim": "blue", "drop": "void"}
const TILE_PX: Dictionary = {"path": Px.ROAD, "rail": Px.ROAD, "stairs": Px.ROAD, "carpet": Px.ROAD, "bridge": Px.BRIDGE,
	"water": Px.WATER, "tide": Px.WATER, "pit": Px.PIT, "bramble": Px.GREEN, "foliage": Px.GREEN, "phantom": Px.PIT}


static func _classify(r: Dictionary, o: Vector2i, sz: Vector2i, cls: PackedByteArray) -> void:
	var grid: Array = r["grid"] as Array
	var h: int = grid.size()
	var w: int = int(r["w"])
	var t := PackedStringArray(); t.resize(w * h); t.fill("void")
	for y: int in range(h):
		var row: PackedStringArray = grid[y] as PackedStringArray
		for x: int in range(mini(row.size(), w)):
			t[y * w + x] = row[x]
	# Walls next to anything walkable are the cliff edge; the rest of the wall mass is carved away when it touches
	# the void or the room's border (an outer rim), and kept as a dark mass when enclosed (a ruin, a cliff block).
	var kind := PackedByteArray(); kind.resize(w * h); kind.fill(0) # 0 none, 1 edge wall, 2 inner wall, 3 floor
	for i: int in range(w * h):
		var tt: String = t[i]
		if tt == "void": continue
		if tt != "wall" and tt != "cracked": kind[i] = 3; continue
		kind[i] = 2
		var x: int = i % w; var y: int = i / w
		for dy: int in [-1, 0, 1]:
			for dx: int in [-1, 0, 1]:
				var nx: int = x + dx; var ny: int = y + dy
				if nx >= 0 and ny >= 0 and nx < w and ny < h and t[ny * w + nx] != "void" and t[ny * w + nx] != "wall" and t[ny * w + nx] != "cracked":
					kind[i] = 1
	var outer := PackedByteArray(); outer.resize(w * h); outer.fill(0)
	var q: Array[int] = []
	for i: int in range(w * h):
		var x: int = i % w; var y: int = i / w
		if kind[i] == 2 and (x == 0 or y == 0 or x == w - 1 or y == h - 1):
			outer[i] = 1; q.append(i)
		elif kind[i] == 2:
			for nb: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + nb.x; var ny: int = y + nb.y
				if nx >= 0 and ny >= 0 and nx < w and ny < h and t[ny * w + nx] == "void":
					outer[i] = 1; q.append(i); break
	while not q.is_empty():
		var i: int = q.pop_back()
		var x: int = i % w; var y: int = i / w
		for nb: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = x + nb.x; var ny: int = y + nb.y
			if nx >= 0 and ny >= 0 and nx < w and ny < h:
				var j: int = ny * w + nx
				if kind[j] == 2 and outer[j] == 0:
					outer[j] = 1; q.append(j)
	# Open water that reaches the room's border or the void is the sea: carved away so the coast shows.
	q.clear()
	for i: int in range(w * h):
		if not (t[i] == "water" or t[i] == "tide"): continue
		var x: int = i % w; var y: int = i / w
		var open_sea: bool = x == 0 or y == 0 or x == w - 1 or y == h - 1
		for nb: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = x + nb.x; var ny: int = y + nb.y
			if nx >= 0 and ny >= 0 and nx < w and ny < h and t[ny * w + nx] == "void": open_sea = true
		if open_sea:
			kind[i] = 0; q.append(i)
	while not q.is_empty():
		var i: int = q.pop_back()
		var x: int = i % w; var y: int = i / w
		for nb: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = x + nb.x; var ny: int = y + nb.y
			if nx >= 0 and ny >= 0 and nx < w and ny < h:
				var j: int = ny * w + nx
				if kind[j] == 3 and (t[j] == "water" or t[j] == "tide"):
					kind[j] = 0; q.append(j)
	for i: int in range(w * h):
		var px := Vector2i(o.x + i % w, o.y + i / w)
		if px.x < 0 or px.y < 0 or px.x >= sz.x or px.y >= sz.y: continue
		var c: int = Px.NONE
		match kind[i]:
			1: c = Px.EDGE
			2: c = Px.NONE if outer[i] == 1 else Px.MASS
			3: c = int(TILE_PX.get(t[i], Px.LAND))
		if c != Px.NONE:
			cls[px.y * sz.x + px.x] = c


static func _paint_image(sz: Vector2i, cls: PackedByteArray, table: Dictionary) -> Image:
	var img: Image = Image.create(sz.x, sz.y, false, Image.FORMAT_RGBA8)
	img.fill(LxPalette.color(SEA))
	var cols: Dictionary = {}
	for k: Variant in table.keys():
		cols[k] = LxPalette.color(str(table[k]))
	for y: int in range(sz.y):
		for x: int in range(sz.x):
			var c: int = cls[y * sz.x + x]
			if c != Px.NONE:
				img.set_pixel(x, y, cols[c] as Color)
				continue
			var above: bool = y > 0 and cls[(y - 1) * sz.x + x] != Px.NONE
			if above:
				img.set_pixel(x, y, cols["drop"] as Color)
				continue
			for nb: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1)]:
				var nx: int = x + nb.x; var ny: int = y + nb.y
				if nx >= 0 and ny >= 0 and nx < sz.x and ny < sz.y and cls[ny * sz.x + nx] != Px.NONE:
					img.set_pixel(x, y, cols["rim"] as Color)
					break
	return img


static func _marker(kind: String, id: String, rid: String, local: Vector2, pos: Vector2, label: String, extra: Dictionary = {}) -> Dictionary:
	var m: Dictionary = {"kind": kind, "id": id, "region": rid, "local": local, "pos": pos.round(), "label": label}
	m.merge(extra)
	return m


static func _collect_markers(isl: int, data: Dictionary, exits_out: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var regions: Dictionary = data["regions"] as Dictionary
	for rid: String in data["order"]:
		var r: Dictionary = regions[rid] as Dictionary
		var ts: float = float(int(r["ts"]))
		var o := Vector2(r["origin"] as Vector2i)
		for it_v: Variant in ((r["json"] as Dictionary).get("interactables", []) as Array):
			if not (it_v is Dictionary):
				continue
			var it: Dictionary = it_v as Dictionary
			var kind: String = str(it.get("kind", ""))
			if not kind in ["waystone", "beacon", "lantern_pickup"]:
				continue
			var lp: Vector2 = LxMapFormat.to_vec2(it.get("pos", [])) / ts
			var pr: Dictionary = it.get("props", {}) as Dictionary if it.get("props") is Dictionary else {}
			var nk: String = str(pr.get("name_key", ""))
			var lbl: String = LxFolkData.tr_id(nk) if (not nk.is_empty() and LxFolkData.has_str(nk)) else LxUiNav.region_display_label(isl, rid, 16)
			out.append(_marker(kind, str(it.get("id", "")), rid, lp, o + lp, lbl.substr(0, 18), {"world_pos": lp * ts}))
	for eo: Dictionary in exits_out:
		var rid: String = str(eo["region"]); var to: String = str(eo["to"])
		var r: Dictionary = regions[rid] as Dictionary
		var lp: Vector2 = eo["local"] as Vector2
		var pos: Vector2 = Vector2(r["origin"] as Vector2i) + lp
		var ex: Dictionary = eo["exit"] as Dictionary
		var extra: Dictionary = {"world_pos": lp * float(int(r["ts"])), "to": to, "exit_id": str(ex.get("id", ""))}
		if to.contains(":") or int(ex.get("to_island", isl)) != isl:
			out.append(_marker("isle_exit", "exit_" + to.replace(":", "_"), rid, lp, pos, "", extra))
			continue
		var did: String = Lx.packs.dungeon_of(isl, to) if Lx.packs != null else ""
		if not did.is_empty():
			extra["dungeon_id"] = did
			out.append(_marker("dungeon", "dng_" + did + "_" + to, rid, lp, pos, LxMapDungeon._dungeon_display_name(Lx.packs.dungeon(did), did).substr(0, 18), extra))
		else:
			out.append(_marker("door", "door_" + to, rid, lp, pos, LxUiNav.region_display_label(isl, to, 18), extra))
	# Gated exits between drawn regions are goals too (the Belfry arch): keep them as hidden markers.
	for rid: String in data["order"]:
		var r: Dictionary = regions[rid] as Dictionary
		for ex_v: Variant in ((r["json"] as Dictionary).get("exits", []) as Array):
			var ex: Dictionary = ex_v as Dictionary if ex_v is Dictionary else {}
			var ld: String = str(ex.get("locked_door_id", ""))
			if not ld.is_empty() and regions.has(str(ex.get("to_region", ""))):
				var lp: Vector2 = LxMapFormat.to_rect2(ex.get("rect", [])).get_center() / float(int(r["ts"]))
				out.append(_marker("gate", ld, rid, lp, Vector2(r["origin"] as Vector2i) + lp, "", {"exit_id": str(ex.get("id", ""))}))
	return out


static func _collect_names(isl: int, data: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var regions: Dictionary = data["regions"] as Dictionary
	for rid: String in data["order"]:
		var r: Dictionary = regions[rid] as Dictionary
		var ts: float = float(int(r["ts"]))
		var o := Vector2(r["origin"] as Vector2i)
		var zones: Array = (r["json"] as Dictionary).get("zones", []) as Array
		var named: int = 0
		if zones.size() > 1:
			for z_v: Variant in zones:
				var z: Dictionary = z_v as Dictionary if z_v is Dictionary else {}
				var nk: String = str(z.get("name_key", ""))
				if nk.is_empty() or not LxFolkData.has_str(nk):
					continue
				var zr: Rect2 = LxMapFormat.to_rect2(z.get("rect", []))
				var rect := Rect2(o + zr.position / ts, zr.size / ts)
				out.append({"text": LxFolkData.tr_id(nk).substr(0, 18), "region": rid, "rect": rect, "pos": _land_center(r, rect)})
				named += 1
		if named == 0:
			var land: Rect2i = r["land"] as Rect2i
			var rect2 := Rect2(o + Vector2(land.position), Vector2(land.size))
			out.append({"text": LxUiNav.region_display_label(isl, rid, 18), "region": rid, "rect": rect2, "pos": rect2.get_center().round()})
	return out


static func _land_center(r: Dictionary, rect: Rect2) -> Vector2:
	var o := Vector2(r["origin"] as Vector2i)
	var land: Rect2i = r["land"] as Rect2i
	var lr := Rect2(o + Vector2(land.position), Vector2(land.size))
	var cut: Rect2 = rect.intersection(lr)
	return (cut.get_center() if cut.has_area() else rect.get_center()).round()
