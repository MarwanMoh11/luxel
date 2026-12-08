class_name LxMapDungeon
extends RefCounted
## Builds and renders a room-graph dungeon map from region JSON exits + optional registry map:[col,row].
## Shows visited/adjacent/current rooms, locks, uncollected keys, boss/mini marks,
## unexplored exit stubs, and the active room respawn anchor.

static var _graph_cache: Dictionary = {} # "island:dungeon_id" -> static graph template


static func clear_cache() -> void:
	_graph_cache.clear()


static func build_graph(island_id: int, dungeon_id: String) -> Dictionary:
	var packs: LxPackRegistry = Lx.packs if Lx.packs != null else Lx.ensure_packs()
	var dmeta: Dictionary = packs.dungeon(dungeon_id)
	if dmeta.is_empty():
		return {}
	var key: String = "%d:%s" % [island_id, dungeon_id]
	var tpl: Dictionary
	if _graph_cache.has(key):
		tpl = _graph_cache[key] as Dictionary
	else:
		tpl = _build_template(island_id, dungeon_id, dmeta, packs)
		_graph_cache[key] = tpl
	return _decorate_live_state(tpl)


static func _build_template(island_id: int, dungeon_id: String, dmeta: Dictionary, packs: LxPackRegistry) -> Dictionary:
	var regs: Array[String] = []
	for r_v: Variant in (dmeta.get("regions", []) as Array):
		var rs: String = str(r_v).strip_edges()
		if not rs.is_empty() and not regs.has(rs):
			regs.append(rs)
	var entry_r: String = str(dmeta.get("entry", regs[0] if not regs.is_empty() else "")).strip_edges()
	if not entry_r.is_empty() and not regs.has(entry_r):
		regs.insert(0, entry_r)

	var boss_id: String = str(dmeta.get("boss", "")).strip_edges()
	var mini_id: String = str(dmeta.get("mini_boss", "")).strip_edges()
	var boss_reg: String = str(packs.boss_meta(boss_id).get("region", "")) if not boss_id.is_empty() else ""
	var mini_reg: String = str(packs.boss_meta(mini_id).get("region", "")) if not mini_id.is_empty() else ""

	var raw_nodes: Dictionary = {}
	for r: String in regs:
		var jpath: String = "res://luxel/islands/%d/%s.json" % [island_id, r]
		var mpath: String = "res://luxel/islands/%d/%s.map" % [island_id, r]
		var j: Dictionary = {}
		if FileAccess.file_exists(jpath):
			var p: Variant = JSON.parse_string(FileAccess.get_file_as_string(jpath))
			if p is Dictionary:
				j = p as Dictionary
		var bounds_sz: Vector2 = _read_map_bounds(mpath, j)
		var rmeta: Dictionary = packs.region_meta(island_id, r)
		var has_explicit: bool = false
		var explicit_pos := Vector2i.ZERO
		var mv: Variant = rmeta.get("map", j.get("map", null))
		if mv is Array and (mv as Array).size() >= 2:
			has_explicit = true
			explicit_pos = Vector2i(int((mv as Array)[0]), int((mv as Array)[1]))
		var cells := Vector2i.ONE
		var msv: Variant = rmeta.get("map_size", j.get("map_size", null))
		if msv is Array and (msv as Array).size() >= 2:
			cells = Vector2i(maxi(1, int((msv as Array)[0])), maxi(1, int((msv as Array)[1])))
		var has_b: bool = (not boss_reg.is_empty() and r == boss_reg)
		var has_m: bool = (not mini_reg.is_empty() and r == mini_reg)
		for en_v: Variant in (j.get("enemies", []) as Array):
			if en_v is Dictionary:
				var ek: String = str((en_v as Dictionary).get("kind", "")).to_lower()
				var eb: String = str((en_v as Dictionary).get("boss_id", "")).to_lower()
				if not boss_id.is_empty() and (ek == boss_id or eb == boss_id): has_b = true
				if not mini_id.is_empty() and (ek == mini_id or eb == mini_id): has_m = true
		var lock_door_ids: Array[String] = []
		var key_ids: Array[String] = []
		var boss_key_ids: Array[String] = []
		var has_anchor_obj: bool = false
		var looks: Dictionary = {}
		for it_v: Variant in (j.get("interactables", []) as Array):
			if not (it_v is Dictionary):
				continue
			var it: Dictionary = it_v as Dictionary
			var ik: String = str(it.get("kind", "")).to_lower()
			var iid: String = str(it.get("id", ""))
			if it.get("props") is Dictionary:
				looks[iid] = str((it["props"] as Dictionary).get("look", ""))
			if ik in ["locked_door", "boss_door", "boss_key", "door"]:
				var pr: Dictionary = it.get("props", {}) as Dictionary if it.get("props") is Dictionary else {}
				var dt: String = str(pr.get("door_type", ik))
				if dt in ["locked_door", "boss_door", "boss_key", "wick_key"]:
					lock_door_ids.append(iid)
			if ik == "wick_key":
				key_ids.append(iid)
			elif ik in ["boss_key", "keepers_flame"]:
				boss_key_ids.append(iid)
			elif ik == "room_anchor":
				has_anchor_obj = true
		var exit_list: Array[Dictionary] = []
		var outs: Array[Dictionary] = []
		var has_outside_exit: bool = false
		for ex_v: Variant in (j.get("exits", []) as Array):
			if not (ex_v is Dictionary): continue
			var ex: Dictionary = ex_v as Dictionary
			var to_isl: int = int(ex.get("to_island", island_id))
			var to_reg: String = str(ex.get("to_region", ""))
			var er: Rect2 = LxMapFormat.to_rect2(ex.get("rect", []))
			var door: Dictionary = _door_info(ex, er, bounds_sz, looks)
			if to_isl != island_id or not regs.has(to_reg):
				if not to_reg.is_empty():
					has_outside_exit = true
					outs.append(door)
				continue
			if to_reg == r: continue
			door.merge({
				"to": to_reg,
				"dir": _infer_dir(er, bounds_sz),
				"locked_door_id": str(ex.get("locked_door_id", "")),
				"requires_flags": (ex.get("requires_flags", []) as Array).duplicate() if ex.get("requires_flags") is Array else [],
				"to_spawn": LxMapFormat.to_vec2(ex.get("to_spawn", [])) if ex.get("to_spawn") is Array else Vector2(-1.0, -1.0),
			})
			exit_list.append(door)
		raw_nodes[r] = {
			"id": r, "has_explicit": has_explicit, "pos": explicit_pos,
			"exits": exit_list, "outs": outs, "cells": cells, "bounds": bounds_sz, "has_boss": has_b, "has_mini": has_m,
			"lock_door_ids": lock_door_ids, "key_ids": key_ids, "boss_key_ids": boss_key_ids,
			"has_anchor_obj": has_anchor_obj, "has_outside_exit": has_outside_exit,
			"is_entry": r == entry_r,
		}

	var occupied: Dictionary = {}
	var placed: Dictionary = {}
	for r: String in regs:
		var nd: Dictionary = raw_nodes[r] as Dictionary
		if bool(nd["has_explicit"]):
			var p: Vector2i = nd["pos"] as Vector2i
			placed[r] = p
			var csz: Vector2i = nd["cells"] as Vector2i
			for cy: int in range(csz.y):
				for cx: int in range(csz.x):
					occupied[p + Vector2i(cx, cy)] = r

	var q: Array[String] = []
	if not entry_r.is_empty() and raw_nodes.has(entry_r):
		if not placed.has(entry_r):
			var p0: Vector2i = _find_free_cell(Vector2i.ZERO, occupied)
			occupied[p0] = entry_r; placed[entry_r] = p0
		q.append(entry_r)
	for r: String in placed.keys():
		if not q.has(str(r)): q.append(str(r))

	var head: int = 0
	while head < q.size():
		var cur_r: String = q[head]; head += 1
		var cur_p: Vector2i = placed[cur_r] as Vector2i
		var nd: Dictionary = raw_nodes[cur_r] as Dictionary
		for ex: Dictionary in (nd["exits"] as Array):
			var nxt: String = str(ex["to"])
			if not placed.has(nxt) and raw_nodes.has(nxt):
				var np: Vector2i = _find_free_cell(cur_p + (ex["dir"] as Vector2i), occupied)
				occupied[np] = nxt; placed[nxt] = np; q.append(nxt)

	for r: String in regs:
		if not placed.has(r):
			var fp: Vector2i = _find_free_cell(Vector2i(placed.size(), 0), occupied)
			occupied[fp] = r; placed[r] = fp

	var min_x: int = 9999; var min_y: int = 9999; var max_x: int = -9999; var max_y: int = -9999
	for pr: Variant in placed.keys():
		var p: Vector2i = placed[pr] as Vector2i
		var pe: Vector2i = p + ((raw_nodes[pr] as Dictionary)["cells"] as Vector2i) - Vector2i.ONE
		min_x = mini(min_x, p.x); min_y = mini(min_y, p.y)
		max_x = maxi(max_x, pe.x); max_y = maxi(max_y, pe.y)
	if min_x > max_x:
		min_x = 0; min_y = 0; max_x = 0; max_y = 0

	var nodes_out: Dictionary = {}
	var edges_out: Array[Dictionary] = []
	var seen_edges: Dictionary = {}
	for r: String in regs:
		var nd: Dictionary = (raw_nodes[r] as Dictionary).duplicate(true)
		nd["pos"] = (placed[r] as Vector2i) - Vector2i(min_x, min_y)
		nodes_out[r] = nd
	for r: String in regs:
		for ex: Dictionary in ((nodes_out[r] as Dictionary)["exits"] as Array):
			var to_r: String = str(ex["to"])
			var ek: String = "%s|%s" % ([r, to_r] if r < to_r else [to_r, r])
			if not seen_edges.has(ek):
				seen_edges[ek] = true
				var back: Dictionary = {}
				for bx: Dictionary in ((nodes_out[to_r] as Dictionary)["exits"] as Array):
					if str(bx["to"]) == r:
						back = bx; break
				edges_out.append({
					"a": r, "b": to_r, "ea": ex, "eb": back,
					"locked_door_id": str(ex.get("locked_door_id", "")),
					"requires_flags": ex.get("requires_flags", []),
				})
	return {
		"island_id": island_id, "dungeon_id": dungeon_id, "dmeta": dmeta.duplicate(true),
		"nodes": nodes_out, "edges": edges_out,
		"grid_w": maxi(1, max_x - min_x + 1), "grid_h": maxi(1, max_y - min_y + 1),
	}


static func _decorate_live_state(tpl: Dictionary) -> Dictionary:
	var out: Dictionary = tpl.duplicate(true)
	var isl: int = int(out.get("island_id", 1))
	var nodes: Dictionary = out["nodes"] as Dictionary
	var visited_set: Dictionary = {}
	var anchor_reg: String = Lx.state.room_anchor_region if Lx.state != null else ""
	for r_v: Variant in nodes.keys():
		var r: String = str(r_v)
		var rkey: String = "%d:%s" % [isl, r]
		var vis: bool = Lx.state != null and Lx.state.visited_regions.has(rkey)
		if vis: visited_set[r] = true
		var nd: Dictionary = nodes[r] as Dictionary
		nd["visited"] = vis
		nd["current"] = Lx.state != null and Lx.state.island_id == isl and Lx.state.region_id == r
		nd["is_anchor"] = (anchor_reg == rkey) or (vis and bool(nd.get("has_anchor_obj", false)) and anchor_reg.is_empty() and bool(nd.get("current", false)))
		var has_lock: bool = false
		for did: Variant in (nd.get("lock_door_ids", []) as Array):
			var ds: String = str(did)
			if not ds.is_empty() and not _door_opened(isl, [r], ds):
				has_lock = true; break
		nd["has_lock"] = has_lock
		nd["has_key"] = _any_uncollected(isl, r, nd.get("key_ids", []) as Array)
		nd["has_boss_key"] = _any_uncollected(isl, r, nd.get("boss_key_ids", []) as Array)
		nd["unexplored_dirs"] = []
	for e: Dictionary in (out["edges"] as Array):
		var a: String = str(e["a"]); var b: String = str(e["b"])
		var locked: bool = false
		var ld: String = str(e.get("locked_door_id", ""))
		if not ld.is_empty() and not _door_opened(isl, [a, b], ld):
			locked = true
		for fl: Variant in (e.get("requires_flags", []) as Array):
			if not LxRegionLoader.check_flag_static(str(fl)):
				locked = true
		e["locked"] = locked
		if visited_set.has(a) and not visited_set.has(b) and nodes.has(b):
			(nodes[b] as Dictionary)["adjacent"] = true
			var pa: Vector2i = (nodes[a] as Dictionary)["pos"] as Vector2i
			var pb: Vector2i = (nodes[b] as Dictionary)["pos"] as Vector2i
			((nodes[a] as Dictionary)["unexplored_dirs"] as Array).append((pb - pa).clamp(Vector2i(-1, -1), Vector2i(1, 1)))
		elif visited_set.has(b) and not visited_set.has(a) and nodes.has(a):
			(nodes[a] as Dictionary)["adjacent"] = true
			var pa2: Vector2i = (nodes[b] as Dictionary)["pos"] as Vector2i
			var pb2: Vector2i = (nodes[a] as Dictionary)["pos"] as Vector2i
			((nodes[b] as Dictionary)["unexplored_dirs"] as Array).append((pb2 - pa2).clamp(Vector2i(-1, -1), Vector2i(1, 1)))
	return out


static func _any_uncollected(isl: int, reg: String, ids: Array) -> bool:
	if ids.is_empty():
		return false
	if Lx.state == null:
		return true
	for iid_v: Variant in ids:
		var iid: String = str(iid_v)
		var st_v: Variant = Lx.state.interactable_states.get("%d:%s:%s" % [isl, reg, iid], Lx.state.interactable_states.get(iid, null))
		if st_v is Dictionary and (bool((st_v as Dictionary).get("collected", false)) or bool((st_v as Dictionary).get("opened", false))):
			continue
		return true
	return false


## Name, rooms seen/total, keys held and whether the floor is cleared.
static func floor_stats(graph: Dictionary) -> Dictionary:
	if graph.is_empty():
		return {}
	var did: String = str(graph.get("dungeon_id", ""))
	var dmeta: Dictionary = graph.get("dmeta", {}) as Dictionary
	var nodes: Dictionary = graph.get("nodes", {}) as Dictionary
	var seen: int = 0
	for nd_v: Variant in nodes.values():
		if bool((nd_v as Dictionary).get("visited", false)): seen += 1
	var keys_n: int = (Lx.state.get_key_count(did, "wick_key") + Lx.state.get_key_count(did, "keepers_flame")) if Lx.state != null else 0
	return {"name": _dungeon_display_name(dmeta, did), "seen": seen, "total": nodes.size(), "keys": keys_n, "done": is_dungeon_done(dmeta)}


## The floor: drawn by LxMapFloor (rooms on their walls' sides, doors, passages, the dungeon's own look).
static func draw_floor(ci: CanvasItem, rect: Rect2, graph: Dictionary, elapsed: float) -> void:
	LxMapFloor.draw(ci, rect, graph, elapsed)


static func is_dungeon_done(dmeta: Dictionary) -> bool:
	if Lx.state == null: return false
	var df: String = str(dmeta.get("done_flag", "dungeon_done:" + str(dmeta.get("id", ""))))
	if not df.is_empty() and LxRegionLoader.check_flag_static(df): return true
	var boss: String = str(dmeta.get("boss", ""))
	return not boss.is_empty() and _is_boss_dead(boss)


static func _is_boss_dead(boss_id: String) -> bool:
	if boss_id.is_empty() or Lx.state == null: return false
	if Lx.state.defeated_bosses.has(boss_id): return true
	if Lx.packs != null:
		var canon: String = str(Lx.packs.boss_meta(boss_id).get("id", boss_id))
		if Lx.state.defeated_bosses.has(canon): return true
	return false


static func _dungeon_display_name(dmeta: Dictionary, fallback_id: String) -> String:
	var nk: String = str(dmeta.get("name_key", ""))
	if not nk.is_empty() and LxFolkData.has_str(nk): return LxFolkData.tr_id(nk)
	var nm: String = str(dmeta.get("name", fallback_id))
	return LxStrings.sanitize(nm, 28)


static func _read_map_bounds(mpath: String, j: Dictionary) -> Vector2:
	var ts: float = float(j.get("tile_size", 16))
	if FileAccess.file_exists(mpath):
		var m: Dictionary = LxMapFormat.parse_map(mpath)
		return Vector2(float(int(m.get("width", 20))) * ts, float(int(m.get("height", 12))) * ts)
	return Vector2(320.0, 192.0)


## Which wall a door is in, how far along it (start and centre, 0..1) and what kind of passage it is.
static func _door_info(ex: Dictionary, er: Rect2, bounds_sz: Vector2, looks: Dictionary) -> Dictionary:
	var side: Vector2i = _infer_dir(er, bounds_sz)
	var t0: float = 0.5; var tc: float = 0.5
	if er.has_area() and bounds_sz.x > 1.0 and bounds_sz.y > 1.0:
		if side.y != 0:
			t0 = er.position.x / bounds_sz.x; tc = er.get_center().x / bounds_sz.x
		else:
			t0 = er.position.y / bounds_sz.y; tc = er.get_center().y / bounds_sz.y
	var tag: String = ("%s %s %s" % [ex.get("id", ""), ex.get("locked_door_id", ""), looks.get(str(ex.get("locked_door_id", "")), "")]).to_lower()
	var kind: String = "door"
	if tag.contains("lift") or tag.contains("dumbwaiter"): kind = "lift"
	elif tag.contains("chute") or tag.contains("trap"): kind = "chute"
	elif tag.contains("stair") or tag.contains("gallery") or tag.contains("_short"): kind = "stair"
	return {"side": side, "t0": clampf(t0, 0.0, 0.999), "tc": clampf(tc, 0.0, 1.0), "kind": kind, "one_way": bool(ex.get("one_way", false))}


static func _infer_dir(er: Rect2, bounds_sz: Vector2) -> Vector2i:
	if not er.has_area() or bounds_sz.x <= 1.0 or bounds_sz.y <= 1.0:
		return Vector2i(1, 0)
	# A wide gap is in the north or south wall, a tall one in the west or east wall: the nearer of the two (a door low
	# in an east wall is still an east door, a door at the right end of a south wall still a south door).
	var d_n: float = er.position.y
	var d_s: float = bounds_sz.y - er.end.y
	var d_w: float = er.position.x
	var d_e: float = bounds_sz.x - er.end.x
	if er.size.x > er.size.y:
		return Vector2i(0, -1) if d_n <= d_s else Vector2i(0, 1)
	if er.size.y > er.size.x:
		return Vector2i(-1, 0) if d_w <= d_e else Vector2i(1, 0)
	var best: float = minf(minf(d_n, d_s), minf(d_w, d_e))
	if best == d_n: return Vector2i(0, -1)
	if best == d_s: return Vector2i(0, 1)
	if best == d_w: return Vector2i(-1, 0)
	return Vector2i(1, 0)


static func _find_free_cell(want: Vector2i, occupied: Dictionary) -> Vector2i:
	if not occupied.has(want):
		return want
	for radius: int in range(1, 16):
		for dy: int in range(-radius, radius + 1):
			for dx: int in range(-radius, radius + 1):
				if absi(dx) != radius and absi(dy) != radius:
					continue
				var cand := want + Vector2i(dx, dy)
				if not occupied.has(cand):
					return cand
	return want + Vector2i(16, 0)


## Doors are saved as "island:region:id" (bare ids only for legacy regions in old saves).
static func _door_opened(isl: int, regions: Array, door_id: String) -> bool:
	if Lx.state == null:
		return false
	for reg_v: Variant in regions:
		var reg: String = str(reg_v)
		if Lx.state.opened_doors.has("%d:%s:%s" % [isl, reg, door_id]):
			return true
		if LxLegacy.is_legacy_region(isl, reg) and Lx.state.opened_doors.has(door_id):
			return true
	return false
