class_name LxMapInfo
extends RefCounted
## Map data helpers kept from the old info sidebar (the sidebar itself is gone, MAP_OVERHAUL.md).

const EMBER_TOTAL: int = 54 # 52 placed + the two Curfew Keeper rewards (2026-11-28)

const DUNGEON_NAME_KEYS: Dictionary = {
	1: "ZONE_BELFRY", 2: "DUNGEON_2_NAME", 3: "DUNGEON_3_NAME", 4: "DUNGEON_4_NAME",
	5: "DUNGEON_5_NAME", 6: "DUNGEON_6_NAME", 7: "DUNGEON_7_NAME", 8: "DUNGEON_8_NAME",
}


static func get_island_dungeons(isl_id: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if Lx.packs != null:
		for d: Dictionary in Lx.packs.dungeons_for_island(isl_id):
			if not bool(d.get("debug_only", false)):
				out.append(d)
	return out


static func get_dungeon_name(isl_id: int, data: Dictionary) -> String:
	var key: String = str(DUNGEON_NAME_KEYS.get(isl_id, ""))
	return LxStrings.text(key) if (not key.is_empty() and LxStrings.has_id(key)) else LxStrings.sanitize(str(data.get("dungeon_name", "")), 20)


static func count_secrets() -> int:
	if Lx.state == null:
		return 0
	var count: int = 0
	for k_var: Variant in Lx.state.interactable_states.keys():
		var st_v: Variant = Lx.state.interactable_states[k_var]
		if not (st_v is Dictionary) or not bool((st_v as Dictionary).get("opened", false)):
			continue
		var key_s: String = str(k_var)
		var sep: int = key_s.rfind(":")
		var iid: String = key_s.substr(sep + 1) if sep >= 0 else key_s
		if iid.begins_with("chest"):
			count += 1
	for f_var: Variant in Lx.state.story_flags.keys():
		var fk: String = str(f_var)
		if not ((fk.begins_with("disc_") and not fk.begins_with("disc_all_")) or fk.begins_with("chime_1_")):
			continue
		var fv: Variant = Lx.state.story_flags[f_var]
		if fv is bool and bool(fv):
			count += 1
	return count


static func count_beacons(isl_id: int) -> int:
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
