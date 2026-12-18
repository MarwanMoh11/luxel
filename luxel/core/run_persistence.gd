class_name LxRunPersistence
extends RefCounted
## Safe death-respawn waystone resolution, region autosave rules, and state flush helpers.
## Keeps LxMain compact while preventing cross-island respawn warps and quit-to-title state loss.

static var _entry_ws_cache: Dictionary = {}

static func should_autosave_region_load(
	allow_flow_save: bool, island_changed: bool, island_id: int, region_id: String, state: LxGameState
) -> bool:
	if not allow_flow_save or state == null: return false
	if region_id != "overworld" or island_changed: return true
	return not (island_id == 1 and not state.has_lantern())

static func save_now(
	active_slot: int, state: LxGameState, save_svc: LxSaveService, region_loader: Node, immediate: bool = false
) -> bool:
	if state == null or save_svc == null: return false
	if region_loader != null and is_instance_valid(region_loader) and region_loader.has_method("save_interactables_to_state"):
		region_loader.call("save_interactables_to_state")
	return save_svc.autosave_slot(active_slot, state, immediate)

static func flush_and_save(
	active_slot: int, state: LxGameState, save_svc: LxSaveService, region_loader: Node, player: Node, _reason: String = "exit"
) -> bool:
	if state == null or save_svc == null: return false
	if region_loader != null and is_instance_valid(region_loader) and region_loader.has_method("save_interactables_to_state"):
		region_loader.call("save_interactables_to_state")
	var safe_pos: Vector2 = _resolve_safe_player_pos(player, region_loader)
	if safe_pos.x >= 0.0: state.spawn_pos = safe_pos
	save_svc.flush_pending()
	return save_svc.save_slot(active_slot, state)

static func resolve_dungeon_respawn(state: LxGameState, region_loader: Node) -> Vector2:
	if region_loader != null and is_instance_valid(region_loader):
		if region_loader.has_method("get_room_anchor"):
			var anch: Vector2 = region_loader.call("get_room_anchor") as Vector2
			if anch.x >= 0.0 and _is_safe_spawn_point(anch, region_loader):
				return anch
	if state != null:
		var key: String = "%d:%s" % [state.island_id, state.region_id]
		if state.room_anchor_region == key and state.room_anchor_pos.x >= 0.0 and _is_safe_spawn_point(state.room_anchor_pos, region_loader):
			return state.room_anchor_pos
	if region_loader != null and is_instance_valid(region_loader) and region_loader.has_method("get_spawn_pos"):
		return region_loader.call("get_spawn_pos") as Vector2
	return state.spawn_pos if state != null else Vector2(160.0, 90.0)

static func _resolve_safe_player_pos(player: Node, region_loader: Node) -> Vector2:
	if player == null or not is_instance_valid(player) or not (player is Node2D) or (player.get("dead") == true):
		return Vector2(-1.0, -1.0)
	var candidates: Array[Vector2] = [(player as Node2D).global_position]
	var last_safe: Variant = player.get("_last_safe_pos")
	if last_safe is Vector2 and (last_safe as Vector2) != Vector2.ZERO:
		candidates.append(last_safe as Vector2)
	for cand: Vector2 in candidates:
		if _is_safe_spawn_point(cand, region_loader):
			return cand.round()
	return Vector2(-1.0, -1.0)

static func _is_safe_spawn_point(pt: Vector2, region_loader: Node) -> bool:
	if not pt.is_finite() or pt.x < 0.0 or pt.y < 0.0: return false
	if region_loader == null or not is_instance_valid(region_loader): return true
	if region_loader.has_method("get_bounds"):
		var b: Rect2 = region_loader.call("get_bounds") as Rect2
		if b.has_area() and not b.has_point(pt): return false
	if region_loader.has_method("is_lethal_void_at") and bool(region_loader.call("is_lethal_void_at", pt)):
		return false
	if _in_yard_guard_territory(pt, region_loader):
		return false
	if region_loader.has_method("tile_at") and region_loader.has_method("is_solid_tile"):
		if bool(region_loader.call("is_solid_tile", str(region_loader.call("tile_at", pt)), false, false)):
			return false
	return true

static func is_travel_blocked(region_loader: Node) -> bool:
	if LxHollow.current() != null and LxHollow.in_hollow(): return true # no waystone escape with the lantern stolen
	if region_loader == null or not is_instance_valid(region_loader):
		return false
	if region_loader.has_method("is_arena_locked") and bool(region_loader.call("is_arena_locked")):
		return true
	if LxBossHud.region_has_live_boss(region_loader): # e.g. a Curfew Keeper mid-fight
		return true
	var rscr: Variant = region_loader.get("room_script")
	if rscr is Object and is_instance_valid(rscr):
		var ch: Variant = (rscr as Object).get("active_challenge")
		if ch is Object and is_instance_valid(ch) and int((ch as Object).get("state")) == LxChallenge.State.RUNNING:
			return true
	return false


static func resolve_safe_entry_spawn(region_loader: Node, wick: Node, spawn_at: Vector2) -> Vector2:
	if region_loader == null or not is_instance_valid(region_loader):
		return spawn_at
	if wick != null and is_instance_valid(wick) and wick.has_method("is_mounted") and bool(wick.call("is_mounted")):
		return spawn_at
	if region_loader.has_method("is_point_safe") and not bool(region_loader.call("is_point_safe", spawn_at)):
		if region_loader.has_method("find_nearest_safe_point"):
			var safe_pt: Vector2 = region_loader.call("find_nearest_safe_point", spawn_at) as Vector2
			if safe_pt.x >= 0.0:
				return safe_pt
	return spawn_at


## Where a death puts Wick back (LxMain.retry_from_death). A death in a room whose Curfew Keeper still stands
## wakes him outside, at the top of the way in (Foundry: its stair on the overworld), so his "not yet" is a place;
## an overworld death stays on overworld waystones; a death in a dungeon room retries at the room's anchor.
static func resolve_death_respawn(state: LxGameState, region_loader: Node, in_dungeon: bool) -> Dictionary:
	var out: Dictionary = keeper_retreat(state, region_loader)
	if not out.is_empty():
		return out
	if in_dungeon and state != null:
		return {"island": state.island_id, "region": state.region_id, "pos": resolve_dungeon_respawn(state, region_loader)}
	return resolve_overworld_respawn(state, true)


## A live Curfew Keeper in this room: {island, region, pos} of the way in on Wick's side of its curfew rope (the
## open exit nearest where he fell), landing where that exit lands. {} when no Keeper stands here.
static func keeper_retreat(state: LxGameState, region_loader: Node) -> Dictionary:
	if state == null or region_loader == null or not is_instance_valid(region_loader) or not region_loader.has_method("get_enemies"):
		return {}
	var keeper: LxEnemyBrain = null
	for e_v: Variant in (region_loader.call("get_enemies") as Array):
		if is_instance_valid(e_v) and e_v is LxEnemyBrain and (e_v as LxEnemyBrain).kind == "curfew_keeper" and (e_v as LxEnemyBrain).is_alive():
			keeper = e_v as LxEnemyBrain
			break
	if keeper == null or not (region_loader.get("exits") is Array) or not region_loader.has_method("get_spawn_pos"):
		return {}
	var sp: Vector2 = region_loader.call("get_spawn_pos") as Vector2
	if Lx.player is Node2D and is_instance_valid(Lx.player):
		sp = (Lx.player as Node2D).global_position
	var ly: float = float(keeper.get("line_y")) if keeper.get("has_line") == true else -1.0
	var best: Dictionary = {}
	var bd: float = INF
	for ex_v: Variant in (region_loader.get("exits") as Array):
		var ex: Dictionary = ex_v as Dictionary
		var r: Rect2 = LxMapFormat.to_rect2(ex.get("rect", []))
		var to_r: String = str(ex.get("to_region", ""))
		if to_r.is_empty() or not r.has_area() or LxDemo.is_sealed(state.island_id, state.region_id, str(ex.get("id", ""))):
			continue
		if ly >= 0.0 and (r.get_center().y < ly) != (sp.y < ly):
			continue # the way in on Wick's side of the curfew rope
		if r.get_center().distance_to(sp) < bd:
			bd = r.get_center().distance_to(sp); best = ex
	if best.is_empty():
		return {}
	var isl: int = int(best.get("to_island", state.island_id))
	return {"island": isl, "region": str(best["to_region"]), "pos": LxMapFormat.to_vec2(best.get("to_spawn", []), Vector2(-1.0, -1.0))}


## True while island 1's Curfew Keeper still mans his post in that room (LxIsland1TutorialFlow.KEEPER_POSTS: not
## beaten there, no `until` met). Read-only twin of the tutorial flow's post_met, for places with no flow node.
static func keeper_post_manned(state: LxGameState, island: int, region: String) -> bool:
	if state == null or island != LxIsland1TutorialFlow.ISLAND_ID:
		return false
	if LxFinale.enabled() and bool(state.story_flags.get(LxFinale.FLAG_DONE, false)):
		return false
	for post: Dictionary in LxIsland1TutorialFlow.KEEPER_POSTS:
		if str(post["region"]) != region or not bool(post.get("enabled", true)):
			continue
		if LxRegionRuntime.flag_truthy(state.story_flags.get(LxIsland1TutorialFlow.SENTINEL_PREFIX + str(post["id"]) + LxIsland1TutorialFlow.KEEPER_DOWN_SUFFIX, false)):
			continue
		var met: bool = false
		for cond_v: Variant in (post.get("until", []) as Array):
			var cond: Dictionary = cond_v as Dictionary
			var ok: bool = not cond.is_empty()
			for f: Variant in (cond.get("flags", []) as Array): ok = ok and LxRegionRuntime.flag_truthy(state.story_flags.get(str(f), false))
			for b: Variant in (cond.get("beacons", []) as Array): ok = ok and state.lit_beacons.has(str(b))
			for bo: Variant in (cond.get("bosses", []) as Array): ok = ok and state.defeated_bosses.has(str(bo))
			for m: Variant in (cond.get("moves", []) as Array): ok = ok and state.has_move(str(m))
			met = met or ok
		if not met:
			return true
	return false


static func resolve_overworld_respawn(state: LxGameState, overworld_only: bool = false) -> Dictionary:
	if state == null:
		return {"island": 1, "region": "overworld", "pos": Vector2(-1.0, -1.0)}
	var cur_isl: int = maxi(1, state.island_id)
	if state.last_waystone_island == cur_isl and not state.last_waystone_id.is_empty():
		var direct: Dictionary = LxMapFormat.find_waystone(cur_isl, state.last_waystone_id)
		if _respawn_ok(state, direct, overworld_only): return direct
	for i: int in range(state.lit_waystones.size() - 1, -1, -1):
		var ws_id: String = state.lit_waystones[i]
		var loc: Dictionary = LxMapFormat.find_waystone(cur_isl, ws_id)
		if _respawn_ok(state, loc, overworld_only):
			state.last_waystone_island = cur_isl
			state.last_waystone_id = ws_id
			return loc
	var entry_loc: Dictionary = find_island_entry_waystone(cur_isl)
	if not entry_loc.is_empty():
		var eid: String = str(entry_loc.get("waystone_id", ""))
		if bool(entry_loc.get("prelit", false)) and not eid.is_empty():
			if not state.lit_waystones.has(eid): state.lit_waystones.append(eid)
			state.last_waystone_island = cur_isl
			state.last_waystone_id = eid
		return entry_loc
	var fallback: Dictionary = LxMapFormat.find_waystone(state.last_waystone_island, state.last_waystone_id)
	return fallback if not fallback.is_empty() else {"island": cur_isl, "region": "overworld", "pos": Vector2(-1.0, -1.0)}

## A waystone to wake at: never in a room whose Keeper still mans his post (NAV-7: the Foundry's ws_foundry sits
## 32 px above his watch line), and on the overworld only when asked (an overworld death).
static func _respawn_ok(state: LxGameState, loc: Dictionary, overworld_only: bool) -> bool:
	if loc.is_empty():
		return false
	var reg: String = str(loc.get("region", "overworld"))
	if overworld_only and reg != "overworld":
		return false
	return not keeper_post_manned(state, int(loc.get("island", state.island_id)), reg)


static func find_island_entry_waystone(island_id: int) -> Dictionary:
	if _entry_ws_cache.has(island_id):
		return (_entry_ws_cache[island_id] as Dictionary).duplicate()
	var path: String = "res://luxel/islands/%d/overworld.json" % island_id
	var best: Dictionary = {}
	var best_rank: int = -1
	if FileAccess.file_exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			for it_v: Variant in ((parsed as Dictionary).get("interactables", []) as Array):
				if not (it_v is Dictionary) or str((it_v as Dictionary).get("kind", "")) != "waystone":
					continue
				var it: Dictionary = it_v as Dictionary
				var wid: String = str(it.get("id", ""))
				var wpos: Vector2 = LxMapFormat.to_vec2(it.get("pos", []), Vector2(-1.0, -1.0))
				if wid.is_empty() or wpos.x < 0.0: continue
				var pr: Dictionary = it.get("props", {}) as Dictionary if it.get("props") is Dictionary else {}
				var prelit: bool = bool(pr.get("lit", false))
				var is_entry: bool = wid.contains("entry") or wid.contains("landing") or wid.contains("hub") or wid.contains("plaza")
				var rank: int = (4 if prelit else 0) + (2 if is_entry else 1)
				if rank > best_rank:
					best_rank = rank
					best = {"island": island_id, "region": "overworld", "pos": wpos + Vector2(0.0, 14.0), "waystone_id": wid, "prelit": prelit}
	_entry_ws_cache[island_id] = best
	return best.duplicate()


## A save made inside a living yard guard's patch must not respawn Wick on top of it.
static func _in_yard_guard_territory(pt: Vector2, region_loader: Node) -> bool:
	if not region_loader.has_method("get_enemies"):
		return false
	var raw: Variant = region_loader.call("get_enemies")
	if not (raw is Array):
		return false
	for e_v: Variant in (raw as Array):
		if is_instance_valid(e_v) and e_v is LxEnemyBrain and (e_v as LxEnemyBrain).is_alive() and (e_v as Object).get("yard_guard") == true:
			var t: Variant = (e_v as Object).get("territory")
			if t is Rect2 and (t as Rect2).has_point(pt):
				return true
	return false
