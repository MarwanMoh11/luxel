class_name LxIsland1CueQuery
extends RefCounted
## World queries the Island 1 tutorial cues read (split out of tutorial_cues.gd to keep it under 600 lines).


static func find_bait_ground(wpos: Vector2, sn: LxSnatcherBrain) -> Vector2:
	var raw: Vector2 = wpos.lerp(sn.pos, 0.5)
	var leash_cap: float = maxf(20.0, sn.leash_radius - 12.0)
	if raw.distance_to(sn.home) > leash_cap:
		raw = sn.home + (raw - sn.home).normalized() * leash_cap
	var from_w: Vector2 = raw - wpos
	var d: float = from_w.length()
	if d < 22.0:
		var dir_to_sn: Vector2 = (sn.pos - wpos).normalized() if sn.pos.distance_to(wpos) > 1.0 else Vector2.RIGHT
		raw = wpos + dir_to_sn * 28.0
	elif d > 92.0:
		raw = wpos + (from_w / d) * 92.0
	if is_open_ground(raw):
		return raw
	for off: Vector2 in [Vector2(0.0, 12.0), Vector2(0.0, -12.0), Vector2(12.0, 0.0), Vector2(-12.0, 0.0)]:
		var cand: Vector2 = raw + off
		if is_open_ground(cand):
			return cand
	return raw


## D7 ONBOARD3: the Light Thief's bait mark lies just PAST the thief (seen from Wick), so the zip that follows crosses
## its nest: throw past it, it turns for the light, zip through. Within a throw's reach; falls back to find_bait_ground.
static func find_rescue_bait(wpos: Vector2, sn: LxSnatcherBrain) -> Vector2:
	var to_sn: Vector2 = sn.pos - wpos
	if to_sn.length() < 4.0:
		return find_bait_ground(wpos, sn)
	var dir: Vector2 = to_sn.normalized()
	var want: Vector2 = sn.pos + dir * 24.0
	if wpos.distance_to(want) > 96.0:
		want = wpos + dir * 96.0
	if want.distance_to(sn.home) <= sn.leash_radius - 12.0 and want.distance_to(sn.pos) <= 90.0:
		for off: Vector2 in [Vector2.ZERO, Vector2(0.0, 8.0), Vector2(0.0, -8.0)]:
			if is_open_ground(want + off):
				return (want + off).round()
	return find_bait_ground(wpos, sn)


static func is_open_ground(pt: Vector2) -> bool:
	if Lx.world == null or not is_instance_valid(Lx.world) or not Lx.world.has_method("tile_at"):
		return true
	var tt: String = str(Lx.world.call("tile_at", pt))
	return not LxMapFormat.is_solid_tile(tt, false, false)


static func is_snatcher_active_substate(ss: int) -> bool:
	return ss == LxSnatcherBrain.SubState.TELL or ss == LxSnatcherBrain.SubState.RUN \
			or ss == LxSnatcherBrain.SubState.GRAB or ss == LxSnatcherBrain.SubState.CARRY \
			or ss == LxSnatcherBrain.SubState.BAFFLED


static func compute_core_suppressed() -> bool:
	var st: LxGameState = Lx.state
	if st == null:
		return false
	if bool(st.story_flags.get("tut_belfry_entered", false)) or bool(st.story_flags.get("isl1_belfry_entered", false)):
		return true
	if st.relit_islands.has(1) or st.defeated_bosses.has("bellkeeper"):
		return true
	if all_island1_beacons_lit():
		return true
	for vr: String in st.visited_regions:
		if vr.begins_with("1:belfry_"):
			return true
	return false


static func any_island1_beacon_lit() -> bool:
	return is_beacon_lit("beacon_orchard") or is_beacon_lit("beacon_observatory") or is_beacon_lit("beacon_bridge")


static func all_island1_beacons_lit() -> bool:
	return is_beacon_lit("beacon_orchard") and is_beacon_lit("beacon_observatory") and is_beacon_lit("beacon_bridge")


static func has_lantern() -> bool:
	if Lx.state == null: return true
	if Lx.state.has_method("has_lantern"): return bool(Lx.state.call("has_lantern"))
	if bool(Lx.state.story_flags.get("lantern_picked_up", false)): return true
	if Lx.world != null and Lx.world.has_method("find_interactable"): return Lx.world.call("find_interactable", "lantern_pickup_1") == null
	return true


static func player_pos() -> Vector2:
	return (Lx.player as Node2D).global_position if (Lx.player is Node2D and is_instance_valid(Lx.player)) else Vector2(708.0, 366.0)


static func player_is_dashing() -> bool:
	return Lx.player != null and is_instance_valid(Lx.player) and Lx.player.has_method("is_dashing") and bool(Lx.player.call("is_dashing"))


static func lantern_status() -> Dictionary:
	if Lx.player == null or not is_instance_valid(Lx.player):
		return {"out": false, "carried": false, "in_hand": true, "pos": Vector2.ZERO}
	var lv: Variant = Lx.player.get("lantern")
	if not (lv is Object) or not is_instance_valid(lv):
		return {"out": false, "carried": false, "in_hand": true, "pos": Vector2.ZERO}
	var lan: Object = lv as Object
	var is_out: bool = lan.has_method("is_lure_active") and bool(lan.call("is_lure_active"))
	var st_v: Variant = lan.get("state")
	var st_i: int = int(st_v) if (st_v is int or st_v is float) else 0
	var is_carried: bool = st_i == int(LxLantern.State.CARRIED)
	var in_hand: bool = (lan.has_method("is_in_hand") and bool(lan.call("is_in_hand"))) or (not is_out and not is_carried and st_i == int(LxLantern.State.IN_HAND))
	return {"out": is_out, "carried": is_carried, "in_hand": in_hand, "pos": lan.get("pos") as Vector2 if lan.get("pos") is Vector2 else Vector2.ZERO}


static func find_warden() -> LxEnemyBrain:
	if Lx.world == null or not is_instance_valid(Lx.world) or not Lx.world.has_method("get_enemies"): return null
	var arr: Variant = Lx.world.call("get_enemies")
	if arr is Array:
		for e: Variant in (arr as Array):
			if e is LxEnemyBrain and is_instance_valid(e) and (e as LxEnemyBrain).enemy_id == "warden_plaza_0": return e as LxEnemyBrain
	return null


static func interactable_pos(id: String, fallback: Vector2) -> Vector2:
	if Lx.world != null and is_instance_valid(Lx.world) and Lx.world.has_method("find_interactable"):
		var it: Variant = Lx.world.call("find_interactable", id)
		if it is LxInteractable and is_instance_valid(it): return (it as LxInteractable).pos
	return fallback


static func is_inter_bool(id: String, prop: String) -> bool:
	if Lx.world != null and is_instance_valid(Lx.world) and Lx.world.has_method("find_interactable"):
		var it: Variant = Lx.world.call("find_interactable", id)
		if it is LxInteractable and is_instance_valid(it): return bool((it as Object).get(prop))
	return false


static func is_beacon_lit(bid: String) -> bool:
	return (Lx.state != null and (Lx.state.lit_beacons.has(bid) or bool(Lx.state.story_flags.get(bid, false)))) or is_inter_bool(bid, "lit")


static func is_ceremony_open() -> bool:
	if Lx.ui == null or not is_instance_valid(Lx.ui): return false
	var hv: Variant = Lx.ui.get("hud")
	if not (hv is Object) or not is_instance_valid(hv): return false
	var cv: Variant = (hv as Object).get("ceremony")
	if not (cv is Object) or not is_instance_valid(cv): return false
	var cer: Object = cv as Object
	if cer.has_method("is_ceremony_active"): return bool(cer.call("is_ceremony_active"))
	var rc: Variant = cer.get("reward_card"); var bi: Variant = cer.get("boss_intro")
	return (rc is Dictionary and bool((rc as Dictionary).get("active", false))) or (bi is Dictionary and bool((bi as Dictionary).get("active", false)))
