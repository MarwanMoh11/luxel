class_name LxLitIslandFoes
extends RefCounted
## A lit island's outdoor foes are beaten back (D5_LITFOES, Marwan 2026-12-05: "when that happens, the enemies on the
## island should be weakened ... because it symbolizes that you cleared the area or you lit up the area ... they
## should always spawn. It's a good idea for late game, or when you want to go back to farm shards"; his picks: fewer
## and weaker, smaller shard drops, Bell Isle now and the rule for every island).
## The numbers and the per-room picks live in luxel/data/lit_islands.json; this file only reads them. Once an island
## listed there is lit (its `lit_flag`, `island_lit_<id>`, set by the beacon finale; or all its `lit_beacons` for
## saves from before that flag), in its outdoor rooms (not dungeons):
##  - fewer foes spawn: the room's `skip` ids stay away (an unlisted room keeps `keep_share`, spread evenly);
##  - every foe that spawns is dimmed: hp x hp_mult, its hits x damage_mult (half a heart), its kill x shard_mult,
##    its stolen light x look_pool, its eye glints x look_glint, its moon rim only x look_rim (it must still read:
##    the floor round it is lit by then) and its body x body, darker and cooler (LxFoeLights asks look_k);
##  - a foe already alive when the island lights is dimmed on the spot (its health kept in proportion) and fades
##    over fade_s, a few cold motes leaving it: never despawned mid-fight.
## Never: bosses, LxBossBase, the kinds in never_kinds (the Curfew Keeper, Marwan's standing rule: he is never eased),
## a foe with meta `lx_lit_never`. Tells, warnings, timings and fairness (LxFairness) are not touched: a dimmed foe is
## easier, never sneakier. Follows the save through the lit flag (nothing of its own is saved).
## Hooks (one line each): region_runtime.spawn_enemy_for_region (skips), brain.tick (watch), brain._emit_player_hit
## (damage), LxShardValue (shards, hp_mult), LxFoeLights (look_k).

const DATA_PATH: String = "res://luxel/data/lit_islands.json"
const META := &"lx_lit_dim"        # {hp, dmg, shard, look, fade, p}: set once, never removed while the foe lives
const META_SEEN := &"lx_lit_seen"  # looked at once while undimmed: a later dim is a live one (it fades)
const ALWAYS_NEVER: Array[String] = ["curfew_keeper"]
const BODY_DIM: Color = Color(0.64, 0.64, 0.76, 1.0) # the body's multiply when fully dimmed, unless the data says `body`
const PAL: Dictionary = LxPalette.PAL
const GUTTER_EVERY: float = 2.1 # s between the gutters of a dimmed foe's light
const GUTTER_LEN: float = 0.32 # s each gutter lasts (two dips)

static var _cfg: Dictionary = {}
static var enabled: bool = not OS.get_cmdline_user_args().has("nolit") # `-- nolit`: the rule off (A/B runs)
static var forced: PackedStringArray = _forced_from_args() # `-- lit=1,2`: these islands count as lit (room checks)
static var _loaded: bool = false


static func _forced_from_args() -> PackedStringArray:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("lit="):
			return a.get_slice("=", 1).split(",", false)
	return PackedStringArray()


static func config() -> Dictionary:
	if not _loaded:
		_loaded = true
		var txt: String = FileAccess.get_file_as_string(DATA_PATH)
		var parsed: Variant = JSON.parse_string(txt) if not txt.is_empty() else null
		_cfg = parsed as Dictionary if parsed is Dictionary else {}
	return _cfg


static func num(key: String, fallback: float) -> float:
	var d: Variant = config().get("defaults", {})
	return float((d as Dictionary).get(key, fallback)) if d is Dictionary else fallback


static func _island(island_id: int) -> Dictionary:
	var isls: Variant = config().get("islands", {})
	var isl: Variant = (isls as Dictionary).get(str(island_id)) if isls is Dictionary else null
	return isl as Dictionary if isl is Dictionary else {}


## The island is lit: its flag, or every beacon it lists.
static func is_lit(island_id: int) -> bool:
	var isl: Dictionary = _island(island_id)
	if not enabled or isl.is_empty() or Lx.state == null:
		return false
	if forced.has(str(island_id)):
		return true
	var flags: Dictionary = Lx.state.story_flags
	if bool(flags.get(str(isl.get("lit_flag", "island_lit_%d" % island_id)), false)):
		return true
	var bids: Array = isl.get("lit_beacons", []) as Array if isl.get("lit_beacons") is Array else []
	if bids.is_empty():
		return false
	for b: Variant in bids:
		if not Lx.state.lit_beacons.has(str(b)) and not bool(flags.get(str(b), false)):
			return false
	return true


static func never_kind(kind: String) -> bool:
	if ALWAYS_NEVER.has(kind):
		return true
	var nk: Variant = (config().get("defaults", {}) as Dictionary).get("never_kinds", []) if config().get("defaults") is Dictionary else []
	return nk is Array and (nk as Array).has(kind)


static func eligible(e: LxEnemyBrain) -> bool:
	return e != null and is_instance_valid(e) and not e.is_boss and not (e is LxBossBase) \
		and not never_kind(e.kind) and not e.has_meta(&"lx_lit_never")


## This room's rule while its island is lit: {"room": its entry, "listed": bool}; {} where foes are untouched
## (not lit, a dungeon, an island not switched on, a room whose `after` flags aren't all set, or `off`).
static func room_rule(region: Node) -> Dictionary:
	if region == null or not is_instance_valid(region) or not (region is LxRegionLoader):
		return {}
	var rl: LxRegionLoader = region as LxRegionLoader
	if rl.is_dungeon or rl.current_region_id.is_empty():
		return {}
	var isl: Dictionary = _island(rl.current_island_id)
	if isl.is_empty() or not is_lit(rl.current_island_id):
		return {}
	var rooms: Dictionary = isl.get("rooms", {}) as Dictionary if isl.get("rooms") is Dictionary else {}
	var listed: bool = rooms.get(rl.current_region_id) is Dictionary
	var room: Dictionary = rooms[rl.current_region_id] as Dictionary if listed else {}
	if bool(room.get("off", false)):
		return {}
	for f: Variant in (room.get("after", []) as Array if room.get("after") is Array else []):
		if not bool(Lx.state.story_flags.get(str(f), false)):
			return {}
	return {"room": room, "listed": listed}


## Before a spawn: true when this authored foe stays away (only ids from the room's own list, never scripted ones).
static func skips(region: Node, spec: Dictionary) -> bool:
	var eid: String = str(spec.get("id", ""))
	if eid.is_empty() or never_kind(str(spec.get("kind", ""))):
		return false
	var rule: Dictionary = room_rule(region)
	if rule.is_empty():
		return false
	if bool(rule["listed"]):
		var sk: Variant = (rule["room"] as Dictionary).get("skip", [])
		return sk is Array and (sk as Array).has(eid)
	return fallback_skips(region as LxRegionLoader).has(eid)


## An unlisted outdoor room keeps keep_share of its authored foes (at least one), spread evenly through its list.
static func fallback_skips(rl: LxRegionLoader) -> Array[String]:
	var ids: Array[String] = []
	var specs: Variant = rl.region_data.get("enemies", [])
	for v: Variant in (specs as Array if specs is Array else []):
		var es: Dictionary = v as Dictionary if v is Dictionary else {}
		var k: String = str(es.get("kind", ""))
		if str(es.get("id", "")).is_empty() or never_kind(k) or _boss_kind(k):
			continue
		ids.append(str(es["id"]))
	var n: int = ids.size()
	var keep: int = mini(n, maxi(1, ceili(float(n) * clampf(num("keep_share", 0.5), 0.0, 1.0))))
	var kept: Dictionary = {}
	for i: int in keep:
		kept[int(floor(float(i) * float(n) / float(keep)))] = true
	var out: Array[String] = []
	for i: int in n:
		if not kept.has(i):
			out.append(ids[i])
	return out


static func _boss_kind(kind: String) -> bool:
	if kind.begins_with("boss_") or kind.begins_with("mini_"):
		return true
	return Lx.packs != null and Lx.packs.has_method("boss_meta") and not (Lx.packs.call("boss_meta", kind) as Dictionary).is_empty()


## Every brain tick: dims a foe the first time its room's rule holds (at spawn, or live when the island lights up)
## and runs its fade.
static func watch(e: LxEnemyBrain, dt: float) -> void:
	if e.has_meta(META):
		_tick_look(e, dt)
		return
	if not eligible(e) or room_rule(e.world_ctx).is_empty():
		if not e.has_meta(META_SEEN):
			e.set_meta(META_SEEN, true)
		return
	dim(e, e.has_meta(META_SEEN))


static func dim(e: LxEnemyBrain, live: bool = false) -> void:
	if not eligible(e) or e.has_meta(META):
		return
	var hp_m: float = clampf(num("hp_mult", 0.65), 0.1, 1.0)
	var d: Dictionary = {
		"hp": hp_m, "dmg": clampf(num("damage_mult", 0.5), 0.25, 1.0), "shard": clampf(num("shard_mult", 0.5), 0.0, 1.0),
		"pool": clampf(num("look_pool", 0.3), 0.0, 1.0), "rim": clampf(num("look_rim", 0.75), 0.0, 1.0),
		"glint": clampf(num("look_glint", 0.5), 0.0, 1.0), "fade": maxf(0.05, num("fade_s", 0.9)) if live else 0.0,
		"p": 0.0 if live else 1.0,
	}
	e.set_meta(META, d)
	e.max_hp = maxf(0.25, e.max_hp * hp_m)
	if e.is_alive():
		e.hp = clampf(e.hp * hp_m, minf(0.05, e.max_hp), e.max_hp)
	_tick_look(e, 0.0)
	if live and e.is_alive():
		_puff(e)


static func is_dimmed(e: Object) -> bool:
	return e != null and is_instance_valid(e) and e is Node and (e as Node).has_meta(META)


static func _d(e: Object) -> Dictionary:
	return (e as Node).get_meta(META) as Dictionary if is_dimmed(e) else {}


static func _tick_look(e: LxEnemyBrain, dt: float) -> void:
	var d: Dictionary = e.get_meta(META) as Dictionary
	var p: float = float(d.get("p", 1.0))
	if p < 1.0:
		p = minf(1.0, p + dt / maxf(0.05, float(d.get("fade", 0.9))))
		d["p"] = p
	elif e.modulate == body_dim():
		return
	e.modulate = Color(1.0, 1.0, 1.0, 1.0).lerp(body_dim(), p)


## The body's multiply when fully dimmed (data `body`: [r, g, b]).
static func body_dim() -> Color:
	var b: Variant = (config().get("defaults", {}) as Dictionary).get("body") if config().get("defaults") is Dictionary else null
	return Color(float((b as Array)[0]), float((b as Array)[1]), float((b as Array)[2]), 1.0) if b is Array and (b as Array).size() >= 3 else BODY_DIM


## 1.0 for a normal foe; once dimmed its share for `part`: "pool" (its stolen light), "rim" (the moon rim), "glint".
## Once fully dimmed its stolen light and glints gutter now and then like a dying ember (a still tint alone is easy to
## miss at 1x in motion); not with reduced flashes.
static func look_k(e: Object, part: String = "pool") -> float:
	var d: Dictionary = _d(e)
	if d.is_empty():
		return 1.0
	var p: float = float(d.get("p", 1.0))
	var k: float = lerpf(1.0, float(d.get(part, 1.0)), p)
	if part != "rim" and p >= 1.0 and not LxHudFx.flash_reduced():
		var cyc: float = fmod(float(Time.get_ticks_msec()) * 0.001 + float(e.get_instance_id() % 89) * 0.071, GUTTER_EVERY)
		if cyc < GUTTER_LEN:
			k *= 0.35 if fmod(cyc, 0.16) < 0.08 else 0.7
	return k


static func damage(e: Object, amt: float) -> float:
	var d: Dictionary = _d(e)
	return amt if d.is_empty() else amt * float(d.get("dmg", 1.0))


static func hp_mult(e: Object) -> float:
	var d: Dictionary = _d(e)
	return 1.0 if d.is_empty() else maxf(0.1, float(d.get("hp", 1.0)))


static func shards(e: Object, v: int) -> int:
	var d: Dictionary = _d(e)
	return v if (d.is_empty() or v <= 0) else maxi(1, roundi(float(v) * float(d.get("shard", 1.0))))


## The live beat: a few cold motes leave the foe's light as it dims (and a soft snuff).
static func _puff(e: LxEnemyBrain) -> void:
	var host: Node = e.get_parent()
	if host == null:
		return
	var fx := Puff.new()
	fx.position = (e.global_position + Vector2(0.0, -maxf(6.0, e.body_radius * 1.4))).round()
	fx.z_index = 40
	host.add_child(fx)
	if Lx.events != null:
		Lx.events.sfx_requested.emit("star_snuff", e.global_position, true)


class Puff extends Node2D:
	const LIFE: float = 0.9
	var t: float = 0.0

	func _process(dt: float) -> void:
		t += dt
		if t >= LIFE:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var k: float = t / LIFE
		var a: float = 1.0 - k
		if not LxHudFx.flash_reduced(): # the light drawn out of it: a ring closing in
			var r: float = roundf(lerpf(12.0, 3.0, k))
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 20, Color(PAL["sky"] as Color, 0.55 * a), 1.0)
		for i: int in 5:
			var ang: float = -PI * 0.5 + (float(i) - 2.0) * 0.5
			var p: Vector2 = (Vector2.from_angle(ang) * (3.0 + 9.0 * k) + Vector2(0.0, -6.0 * k)).round()
			draw_rect(Rect2(p, Vector2.ONE), Color(PAL["ice" if i % 2 == 0 else "sky"] as Color, a))
