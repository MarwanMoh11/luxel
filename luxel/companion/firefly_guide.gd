class_name LxFireflyGuide
extends RefCounted
## Wayfinding & room-objective intelligence for Pip the Firefly Companion.
## Priority order:
##   1. Unsolved puzzle/room objectives in the current room (shrines, perches, braziers,
##      beacons, great lamps, switches, plates, sensors, light plants, chests, blooms, relays).
##   2. Next progression doorway/exit toward the island's next unlit dungeon/beacon/region.
##   3. Nearby hidden secrets (uncaught moths, cracked walls, unrevealed phantom paths).
## Wall-aware: prefers direct line-of-sight targets and routes around corners via bounded
## walkable-tile BFS so Pip never points through solid walls or locked doors.

const OVERWORLD_OBJ_MAX: float = 340.0
const SECRET_BASE_RADIUS: float = 148.0
const BFS_MAX_POPS: int = 240
const CARDINAL_DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


static func find_guide_target(wick: LxWick, world_ctx: Node, sense_mult: float = 1.0, on_demand: bool = false) -> Dictionary:
	if wick == null or not is_instance_valid(wick):
		return {}
	var wp: Vector2 = wick.global_position
	var room_rect: Rect2 = _current_room_rect(world_ctx)
	var is_dng: bool = _is_dungeon(world_ctx)
	var obj_cap: float = 9999.0 if is_dng else ((OVERWORLD_OBJ_MAX * 1.45 if on_demand else OVERWORLD_OBJ_MAX) * sense_mult)

	# 1) Unsolved puzzle & companion objectives in the current room
	var best_obj: Dictionary = _find_room_objective(wick, world_ctx, wp, room_rect, is_dng, obj_cap)
	if not best_obj.is_empty():
		return best_obj

	# 2) Next progression doorway / exit
	var best_exit: Dictionary = _find_progression_exit(world_ctx, wp, room_rect, is_dng)
	if not best_exit.is_empty():
		return best_exit

	# 3) Nearby hidden secrets / moths
	var sec_cap: float = (SECRET_BASE_RADIUS * (1.55 if on_demand else 1.0)) * sense_mult
	return _find_secret_target(wick, world_ctx, wp, room_rect, is_dng, sec_cap)


static func find_passive_sense(wick: LxWick, world_ctx: Node, sense_mult: float = 1.0) -> Dictionary:
	if wick == null or not is_instance_valid(wick):
		return {}
	var wp: Vector2 = wick.global_position
	var room_rect: Rect2 = _current_room_rect(world_ctx)
	var is_dng: bool = _is_dungeon(world_ctx)
	var max_d: float = 118.0 * sense_mult
	var best_p: Vector2 = Vector2.INF
	var best_d: float = max_d
	var is_secret: bool = false
	if LxFireflyWorldContent.active_instance != null and is_instance_valid(LxFireflyWorldContent.active_instance):
		var wt: Vector2 = LxFireflyWorldContent.active_instance.find_nearest_sense_target(wp, max_d)
		if wt.is_finite() and _in_room(wt, room_rect, is_dng) and _has_clear_view(world_ctx, wp, wt, null, 0.0):
			best_p = wt
			best_d = wp.distance_to(wt)
	var cap: float = minf(best_d, 108.0 * sense_mult)
	for it_v: Variant in wick.world_get_interactables(world_ctx):
		if not _is_interactable_valid_target(it_v, world_ctx):
			continue
		var item: Object = it_v as Object
		var ip: Vector2 = wick.get_entity_pos(item)
		if not _in_room(ip, room_rect, is_dng):
			continue
		var k: String = str(item.get("kind")).to_lower()
		var ok: bool = false
		var sec_flag: bool = false
		if k == "chest" and not _bool_prop(item, "opened"):
			ok = true; sec_flag = true
		elif k == "moth" and not _bool_prop(item, "caught"):
			ok = true; sec_flag = true
		elif k == "cracked_wall" and not _bool_prop(item, "broken"):
			ok = true; sec_flag = true
		elif k == "beacon" and not _bool_prop(item, "lit") and _bool_prop(item, "ignitable"):
			ok = true
		elif k == "great_lamp" and not _bool_prop(item, "lit") and _is_great_lamp_ready(item):
			ok = true
		if ok:
			var d: float = wp.distance_to(ip)
			var pull_in: float = 10.0 if k == "cracked_wall" else 0.0
			if d < cap and _has_clear_view(world_ctx, wp, ip, item, pull_in):
				cap = d; best_p = ip; is_secret = sec_flag
	if best_p.is_finite():
		return {"pos": best_p, "is_secret": is_secret}
	return {}


static func has_nearby_enemies(wick: LxWick, world_ctx: Node, radius: float = 112.0) -> bool:
	if wick == null or not is_instance_valid(wick):
		return false
	var wp: Vector2 = wick.global_position
	var r2: float = radius * radius
	for e_v: Variant in wick.world_get_enemies(world_ctx):
		if not is_instance_valid(e_v) or not (e_v is Object):
			continue
		var enemy: Object = e_v as Object
		if not wick.is_entity_alive(enemy):
			continue
		if enemy is CanvasItem and not (enemy as CanvasItem).visible:
			continue
		if wick.get_entity_pos(enemy).distance_squared_to(wp) <= r2:
			return true
	return false


static func _find_room_objective(
	wick: LxWick, world_ctx: Node, wp: Vector2, room_rect: Rect2, is_dng: bool, max_d: float
) -> Dictionary:
	var cands: Array[Dictionary] = []

	# Check companion world content (shrines, dungeon perches, active relays, blooms)
	if LxFireflyWorldContent.active_instance != null and is_instance_valid(LxFireflyWorldContent.active_instance):
		var fwc: LxFireflyWorldContent = LxFireflyWorldContent.active_instance
		var ft: Vector2 = fwc.find_nearest_sense_target(wp, max_d)
		if ft.is_finite() and _in_room(ft, room_rect, is_dng):
			var fd: float = wp.distance_to(ft)
			if fd >= 16.0:
				cands.append({"pos": ft, "kind": "pip_feature", "score": fd + 40.0, "item": null, "pull_in": 0.0})

	# Check world interactables (prioritise core room puzzles & ready beacons over side blooms)
	for it_v: Variant in wick.world_get_interactables(world_ctx):
		if not _is_interactable_valid_target(it_v, world_ctx):
			continue
		var item: Object = it_v as Object
		var ip: Vector2 = wick.get_entity_pos(item)
		if not _in_room(ip, room_rect, is_dng):
			continue
		var dist: float = wp.distance_to(ip)
		if dist < 16.0 or dist > max_d:
			continue
		var k: String = str(item.get("kind")).to_lower()
		var tier_pen: float = -1.0
		if k == "great_lamp" and not _bool_prop(item, "lit") and _is_great_lamp_ready(item):
			tier_pen = 0.0
		elif k == "beacon" and not _bool_prop(item, "lit") and _bool_prop(item, "ignitable"):
			tier_pen = 10.0
		elif (k == "brazier" or k == "road_lamp") and not _bool_prop(item, "lit"):
			tier_pen = 20.0
		elif k == "switch_eye" and not _bool_prop(item, "activated"):
			tier_pen = 22.0
		elif (k == "pressure_plate" or k == "floor_switch") and not _bool_prop(item, "powered") and not _bool_prop(item, "pressed"):
			tier_pen = 24.0
		elif k == "light_sensor" and not _bool_prop(item, "powered"):
			tier_pen = 26.0
		elif k == "light_plant" and str(item.get("grow_kind")) != "wall" and _int_prop(item, "stage") < 2:
			tier_pen = 28.0
		elif k == "chest" and not _bool_prop(item, "opened"):
			tier_pen = 55.0
		if tier_pen >= 0.0:
			cands.append({"pos": ip, "kind": k, "score": tier_pen + dist, "item": item, "pull_in": 0.0})

	return _select_visible_or_routed(world_ctx, wp, cands, room_rect, is_dng, 1)


static func _find_progression_exit(world_ctx: Node, wp: Vector2, room_rect: Rect2, is_dng: bool) -> Dictionary:
	if world_ctx == null or not is_instance_valid(world_ctx):
		return {}
	if world_ctx.has_method("is_arena_locked") and bool(world_ctx.call("is_arena_locked")):
		return {}
	var exits_v: Variant = world_ctx.get("exits")
	if not (exits_v is Array):
		return {}
	var cur_isl: int = int(world_ctx.get("current_island_id")) if world_ctx.get("current_island_id") is int else (Lx.state.island_id if Lx.state != null else 1)
	var layers: Variant = world_ctx.get("_layers")
	var rscript: Variant = world_ctx.get("room_script")
	var cands: Array[Dictionary] = []
	for ex_v: Variant in (exits_v as Array):
		if not (ex_v is Dictionary):
			continue
		var ex: Dictionary = ex_v as Dictionary
		var eid: String = str(ex.get("id", ""))
		if is_instance_valid(layers) and layers is Object and (layers as Object).has_method("is_exit_disabled") and bool((layers as Object).call("is_exit_disabled", eid)):
			continue
		if is_instance_valid(rscript) and rscript is Object and (rscript as Object).has_method("is_exit_locked") and bool((rscript as Object).call("is_exit_locked", eid)):
			continue
		if not LxRegionRuntime.exit_requirements_met(ex):
			continue
		var door_id: String = str(ex.get("locked_door_id", ""))
		if not door_id.is_empty() and world_ctx.has_method("find_interactable"):
			var door: Variant = world_ctx.call("find_interactable", door_id)
			if is_instance_valid(door) and door is Object and (door as Object).has_method("is_solid") and bool((door as Object).call("is_solid")):
				continue
		var er: Rect2 = LxMapFormat.to_rect2(ex.get("rect", []))
		if not er.has_area():
			continue
		var ep: Vector2 = er.get_center()
		if is_dng and room_rect.has_area() and not room_rect.grow(4.0).intersects(er):
			continue
		var d: float = wp.distance_to(ep)
		if d < 18.0:
			continue
		var to_reg: String = str(ex.get("to_region", ""))
		var to_isl: int = int(ex.get("to_island", cur_isl))
		var reg_key: String = "%d:%s" % [to_isl, to_reg]
		var unvisited: bool = Lx.state != null and not to_reg.is_empty() and not Lx.state.visited_regions.has(reg_key)
		var is_to_dng: bool = not to_reg.is_empty() and to_reg != "overworld" and not to_reg.begins_with("cave_")
		var bonus: float = 0.0
		if unvisited:
			bonus -= 180.0
		if is_to_dng:
			bonus -= 90.0
		if to_isl > cur_isl:
			bonus -= 60.0
		cands.append({"pos": ep, "kind": "exit", "score": d + bonus, "item": null, "pull_in": 8.0})
	return _select_visible_or_routed(world_ctx, wp, cands, room_rect, is_dng, 2)


static func _find_secret_target(
	wick: LxWick, world_ctx: Node, wp: Vector2, room_rect: Rect2, is_dng: bool, max_d: float
) -> Dictionary:
	var cands: Array[Dictionary] = []
	for it_v: Variant in wick.world_get_interactables(world_ctx):
		if not _is_interactable_valid_target(it_v, world_ctx):
			continue
		var item: Object = it_v as Object
		var ip: Vector2 = wick.get_entity_pos(item)
		if not _in_room(ip, room_rect, is_dng):
			continue
		var k: String = str(item.get("kind")).to_lower()
		var ok: bool = (k == "moth" and not _bool_prop(item, "caught")) \
			or (k == "cracked_wall" and not _bool_prop(item, "broken")) \
			or (k == "phantom_platform" and not _bool_prop(item, "revealed") and Lx.state != null and Lx.state.has_move("lens"))
		if ok:
			var d: float = wp.distance_to(ip)
			if d >= 14.0 and d < max_d:
				cands.append({"pos": ip, "kind": k, "score": d, "item": item, "pull_in": 10.0 if k == "cracked_wall" else 0.0})
	return _select_visible_or_routed(world_ctx, wp, cands, room_rect, is_dng, 3)


static func _select_visible_or_routed(
	world_ctx: Node, wp: Vector2, cands: Array[Dictionary], room_rect: Rect2, is_dng: bool, priority: int
) -> Dictionary:
	if cands.is_empty():
		return {}
	var best_vis: Dictionary = {}
	var best_vis_sc: float = INF
	for c: Dictionary in cands:
		var sc: float = float(c["score"])
		if sc >= best_vis_sc:
			continue
		var cp: Vector2 = c["pos"] as Vector2
		var it: Object = c["item"] as Object if (c["item"] is Object) else null
		if _has_clear_view(world_ctx, wp, cp, it, float(c["pull_in"])):
			best_vis_sc = sc
			best_vis = c
	if not best_vis.is_empty():
		var vp: Vector2 = best_vis["pos"] as Vector2
		return {"pos": vp, "final_pos": vp, "kind": str(best_vis["kind"]), "priority": priority, "routed": false}
	cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) < float(b["score"]))
	var tries: int = mini(4, cands.size())
	for i: int in range(tries):
		var c: Dictionary = cands[i]
		var cp: Vector2 = c["pos"] as Vector2
		var it: Object = c["item"] as Object if (c["item"] is Object) else null
		var wpt: Vector2 = _route_waypoint(world_ctx, wp, cp, room_rect, is_dng, it)
		if wpt.is_finite():
			return {"pos": wpt, "final_pos": cp, "kind": str(c["kind"]), "priority": priority, "routed": true}
	return {}


static func _has_clear_view(
	world_ctx: Node, a: Vector2, b: Vector2, skip_item: Object = null, pull_in: float = 0.0
) -> bool:
	var dist: float = a.distance_to(b)
	if dist <= 8.0 or world_ctx == null or not is_instance_valid(world_ctx):
		return true
	var b_end: Vector2 = b
	if pull_in > 0.0 and dist > pull_in + 4.0:
		b_end = b + ((a - b) / dist) * pull_in
	if world_ctx is LxRegionLoader:
		var reg: LxRegionLoader = world_ctx as LxRegionLoader
		if reg.width <= 0 or reg.height <= 0 or reg.tile_size <= 0:
			return true
		var sk: LxInteractable = skip_item as LxInteractable if (skip_item is LxInteractable) else null
		return LxRegionArena.clear_view_world(reg, a, b_end, sk)
	if world_ctx.has_method("clear_view"):
		return bool(world_ctx.call("clear_view", a, b_end))
	return true


static func _route_waypoint(
	world_ctx: Node, wp: Vector2, goal: Vector2, room_rect: Rect2, is_dng: bool, skip_item: Object = null
) -> Vector2:
	if not (world_ctx is LxRegionLoader):
		return Vector2.INF
	var reg: LxRegionLoader = world_ctx as LxRegionLoader
	if reg.width <= 0 or reg.height <= 0 or reg.tile_size <= 0:
		return Vector2.INF
	var ts: float = float(reg.tile_size)
	var start_t := Vector2i(clampi(int(floorf(wp.x / ts)), 0, reg.width - 1), clampi(int(floorf(wp.y / ts)), 0, reg.height - 1))
	var goal_t := Vector2i(clampi(int(floorf(goal.x / ts)), 0, reg.width - 1), clampi(int(floorf(goal.y / ts)), 0, reg.height - 1))
	if start_t == goal_t:
		return Vector2.INF
	var search_r: Rect2 = room_rect.grow(16.0) if (is_dng and room_rect.has_area()) else Rect2(wp, Vector2.ZERO).expand(goal).grow(96.0)
	var min_x: int = clampi(int(floorf(search_r.position.x / ts)), 0, reg.width - 1)
	var max_x: int = clampi(int(floorf(search_r.end.x / ts)), 0, reg.width - 1)
	var min_y: int = clampi(int(floorf(search_r.position.y / ts)), 0, reg.height - 1)
	var max_y: int = clampi(int(floorf(search_r.end.y / ts)), 0, reg.height - 1)
	var blockers: Array[Rect2] = []
	for it: LxInteractable in reg.get_interactables():
		if it != null and it != skip_item and it.blocks_sight() and it.is_solid():
			var sr: Rect2 = it.get_solid_rect()
			if sr.has_area() and sr.intersects(search_r):
				blockers.append(sr)
	var queue: Array[Vector2i] = [start_t]
	var parent: Dictionary = {start_t: start_t}
	var head: int = 0
	var found_t := Vector2i(-1, -1)
	while head < queue.size() and head < BFS_MAX_POPS:
		var cur: Vector2i = queue[head]
		head += 1
		if absi(cur.x - goal_t.x) + absi(cur.y - goal_t.y) <= 1:
			found_t = cur
			break
		for d: Vector2i in CARDINAL_DIRS:
			var nb: Vector2i = cur + d
			if nb.x < min_x or nb.x > max_x or nb.y < min_y or nb.y > max_y or parent.has(nb):
				continue
			var tt: String = reg.grid[nb.y][nb.x]
			if LxMapFormat.is_solid_tile(tt, false, false):
				if nb != goal_t or LxMapFormat.blocks_sight_tile(tt):
					continue
			var nbc := Vector2((float(nb.x) + 0.5) * ts, (float(nb.y) + 0.5) * ts)
			var blocked: bool = false
			if nb != goal_t:
				for br: Rect2 in blockers:
					if br.has_point(nbc):
						blocked = true
						break
			if blocked:
				continue
			parent[nb] = cur
			queue.append(nb)
	if found_t.x < 0:
		return Vector2.INF
	var path: Array[Vector2i] = []
	var walk_t: Vector2i = found_t
	while walk_t != start_t and path.size() <= BFS_MAX_POPS:
		path.append(walk_t)
		walk_t = parent[walk_t] as Vector2i
	path.reverse()
	for i: int in range(path.size() - 1, -1, -1):
		var pt: Vector2i = path[i]
		var wpt := Vector2((float(pt.x) + 0.5) * ts, (float(pt.y) + 0.5) * ts)
		if wp.distance_to(wpt) >= 12.0 and _has_clear_view(reg, wp, wpt, null, 0.0):
			return wpt
	return Vector2.INF


static func _is_interactable_valid_target(it_v: Variant, world_ctx: Node) -> bool:
	if not is_instance_valid(it_v) or not (it_v is Object):
		return false
	var item: Object = it_v as Object
	if item.get("active") is bool and not bool(item.get("active")):
		return false
	if item is CanvasItem and not (item as CanvasItem).visible:
		return false
	if world_ctx != null and is_instance_valid(world_ctx):
		var layers: Variant = world_ctx.get("_layers")
		var iid: String = str(item.get("id")) if item.get("id") != null else ""
		if not iid.is_empty() and is_instance_valid(layers) and layers is Object and (layers as Object).has_method("is_interactable_disabled"):
			if bool((layers as Object).call("is_interactable_disabled", iid)):
				return false
	return true


static func _is_great_lamp_ready(item: Object) -> bool:
	if item.has_method("get_interact_prompt"):
		return not str(item.call("get_interact_prompt")).is_empty()
	if item.get("_ready_cache") is bool:
		return bool(item.get("_ready_cache"))
	return true


static func _current_room_rect(world_ctx: Node) -> Rect2:
	if world_ctx != null and is_instance_valid(world_ctx) and world_ctx.has_method("get_current_room_rect"):
		var r: Variant = world_ctx.call("get_current_room_rect")
		if r is Rect2:
			return r as Rect2
	return Rect2()


static func _bool_prop(obj: Object, prop: String) -> bool:
	var v: Variant = obj.get(prop)
	return (v as bool) if (v is bool) else false


static func _int_prop(obj: Object, prop: String) -> int:
	var v: Variant = obj.get(prop)
	return int(v) if (v is int or v is float) else 0


static func _is_dungeon(world_ctx: Node) -> bool:
	return world_ctx != null and is_instance_valid(world_ctx) and _bool_prop(world_ctx, "is_dungeon")


static func _in_room(p: Vector2, room_rect: Rect2, is_dng: bool) -> bool:
	if not is_dng or not room_rect.has_area():
		return true
	return room_rect.has_point(p)
