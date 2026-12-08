class_name LxPipHints
extends RefCounted
## Pip's hints for a stuck player (docs/fullgame/PLAYTEST_DEMO_1.md row 4): which object Pip shows, room by room.
## Data: one file per room in res://luxel/companion/pip_rooms/ (README.md there). Each room lists steps in order; the first step whose `when` holds and
## whose `done` doesn't is the current hint. A boss fight in range always comes first (LxPipBossHints).
## Pip only ever shows the object (flies there, rings, aims, waits for the moment); it never solves anything.
## HARD MODE (per slot): Pip follows, no hints.
##
## Condition atoms (joined with && and ||, `!` negates):
##   flag:X  move:X  obj:ISL1_OBJ_*  demo  clear  lantern (in hand)  has_lantern  foe:ENEMY_ID  foe:ENEMY_ID.member[=v]
##   it:ID.prop  it:ID.prop=val  it:ID.prop>n  it:ID.prop<n  it:ID.method(arg)   (property or zero/one-arg method)
##   near:ID:x:y:r  wnear:ID:r (Wick within r px of an object or foe:ID)   wx<n  wx>n  wy<n  wy>n   anything else goes to Lx.vars.eval.
## Targets: interactable id | foe:ID | exit:ID | next_exit | code:NAME | [x, y].

const DATA_PATH: String = "res://luxel/companion/pip_hints.json"
const ROOMS_DIR: String = "res://luxel/companion/pip_rooms/"
const ACTS: PackedStringArray = ["go", "ring", "shoot", "hang", "throw", "push", "stand", "wait", "line", "recall"]

static var _data: Dictionary = {}
static var _rooms: Dictionary = {}
static var _latched: Dictionary = {}
static var _obj_cache: String = ""
static var _obj_ms: int = -100000


static func data() -> Dictionary:
	if _data.is_empty():
		var f: FileAccess = FileAccess.open(DATA_PATH, FileAccess.READ)
		if f != null:
			var v: Variant = JSON.parse_string(f.get_as_text())
			if v is Dictionary:
				_data = v as Dictionary
	return _data


## Hints are on by default; HARD MODE (this slot) turns them off.
static func enabled() -> bool:
	return Lx.state != null and not Lx.state.is_hard_mode()


## HARD MODE lives on the save slot (story flag `mode_hard`). In a game the Options row shows and flips this slot's
## flag; on the title it shows and flips the default that new games start with (settings `hard_mode`).
static func in_game() -> bool:
	return Lx.state != null and Lx.root != null and Lx.root.get("flow") is int and int(Lx.root.get("flow")) >= 2


static func hard_shown(cfg: Dictionary) -> bool:
	return Lx.state.is_hard_mode() if in_game() else bool(cfg.get("hard_mode", false))


static func toggle_hard(cfg: Dictionary) -> void:
	if not in_game():
		cfg["hard_mode"] = not bool(cfg.get("hard_mode", false))
		return
	if Lx.state.is_hard_mode():
		Lx.state.story_flags.erase("mode_hard")
	else:
		Lx.state.story_flags["mode_hard"] = true
	if Lx.events != null:
		Lx.events.save_requested.emit("hard_mode")


static func room_key() -> String:
	return "%d:%s" % [Lx.state.island_id, Lx.state.region_id] if Lx.state != null else ""


## One room's companion data: res://luxel/companion/pip_rooms/<island>_<region>.json (steps, moments, pace).
static func room_spec(key: String) -> Dictionary:
	if not _rooms.has(key):
		var spec: Dictionary = {}
		var f: FileAccess = FileAccess.open(ROOMS_DIR + key.replace(":", "_") + ".json", FileAccess.READ)
		if f != null:
			var v: Variant = JSON.parse_string(f.get_as_text())
			if v is Dictionary:
				spec = v as Dictionary
		_rooms[key] = spec
	return _rooms[key] as Dictionary


## Every room that has a companion file, keyed "island:region".
static func all_rooms() -> Dictionary:
	var out: Dictionary = {}
	for fn: String in DirAccess.get_files_at(ROOMS_DIR):
		if fn.ends_with(".json") and fn.contains("_"):
			var u: int = fn.find("_")
			var key: String = fn.left(u) + ":" + fn.get_basename().substr(u + 1)
			out[key] = room_spec(key)
	return out


## The room's `setback` counter ("OBJECT_ID.member", e.g. "mg_relay.whistles": being caught). When it rises the
## hint comes as soon as after a death. -1 when the room has none.
static func setbacks(world: Node) -> int:
	var sb: String = str(room_spec(room_key()).get("setback", ""))
	var dot: int = sb.find(".")
	if dot <= 0 or world == null or not world.has_method("find_interactable"):
		return -1
	var it: Variant = world.call("find_interactable", sb.left(dot))
	if not (it is Object) or not is_instance_valid(it):
		return -1
	var v: Variant = member_value(it as Object, sb.substr(dot + 1))
	return int(v) if (v is int or v is float) else -1


static func clear_memory() -> void:
	_latched.clear()


## The hint for this moment: {key, act, pos, from?, via?, cue, pace, boss, id} or {} when Pip has nothing to show.
static func current(world: Node, wick: LxWick) -> Dictionary:
	if Lx.state == null or world == null or not is_instance_valid(world) or wick == null:
		return {}
	var boss: Dictionary = LxPipBossHints.probe(world, wick, data().get("bosses", []) as Array)
	if not boss.is_empty():
		return _bolts_first(boss, wick)
	var key: String = room_key()
	var spec: Dictionary = room_spec(key)
	var pace: float = float(spec.get("pace", 1.0))
	for s_v: Variant in (spec.get("steps", []) as Array):
		if not (s_v is Dictionary):
			continue
		var s: Dictionary = s_v as Dictionary
		var sid: String = key + "/" + str(s.get("id", ""))
		var lk: String = "%s|%s" % [Lx.state.slot_id, sid]
		if bool(_latched.get(lk, false)):
			continue
		if s.has("done") and cond(str(s["done"]), world, wick):
			if bool(s.get("latch", false)):
				_latched[lk] = true # done once this game: stays done (a shelf that slid back after the recall)
			continue
		if s.has("when") and not cond(str(s["when"]), world, wick):
			continue
		var r: Dictionary = resolve(s, world, wick)
		if r.is_empty():
			continue
		r["key"] = sid
		r["pace"] = pace * float(s.get("pace", 1.0))
		r["intro"] = bool(s.get("intro", false))
		r["lead"] = bool(s.get("lead", false))
		r["bolt"] = bool(s.get("bolt", false)) # opt-in: some rooms leave the lantern hung on purpose (a gate held open)
		return _bolts_first(r, wick)
	return {}


## A step or boss beat marked `bolt` needs the lantern in hand (bolts, ringing a bell by shot): while it lies out
## (thrown, hung) Pip first shows calling it back, flying from the lantern to Wick.
static func _bolts_first(r: Dictionary, wick: LxWick) -> Dictionary:
	if not bool(r.get("bolt", false)) or wick == null or wick.lantern == null or wick.lantern.state != LxLantern.State.HANGING:
		return r
	if (r.get("pos", Vector2.INF) as Vector2).distance_to(wick.lantern.pos) < 14.0:
		return r # the shot is the zip to the lantern itself
	return {"key": str(r.get("key", "")) + "/recall", "act": "recall", "pos": wick.lantern.pos, "id": "",
		"boss": bool(r.get("boss", false)), "cue": true, "pace": float(r.get("pace", 1.0)) * 0.5, "intro": bool(r.get("intro", false))}


## Turns one step into positions. Empty when its target isn't in the room right now (hidden, gone, not spawned).
static func resolve(s: Dictionary, world: Node, wick: LxWick) -> Dictionary:
	var act: String = str(s.get("act", "go"))
	var t: Dictionary = target_info(s.get("target", ""), world, wick)
	if t.is_empty():
		return {}
	var out: Dictionary = {"act": act, "pos": t["pos"], "id": str(t.get("id", "")), "boss": false,
		"cue": cond(str(s["cue"]), world, wick) if s.has("cue") else true}
	if s.has("from"):
		var f: Dictionary = target_info(s["from"], world, wick)
		if not f.is_empty():
			out["from"] = f["pos"]
	if s.has("via"):
		var pts: Array[Vector2] = []
		for v: Variant in (s["via"] as Array):
			var vi: Dictionary = target_info(v, world, wick)
			if vi.is_empty():
				return {}
			pts.append(vi["pos"] as Vector2)
		out["via"] = pts
	return out


static func target_info(t: Variant, world: Node, wick: LxWick) -> Dictionary:
	if t is Array and (t as Array).size() >= 2:
		return {"pos": Vector2(float((t as Array)[0]), float((t as Array)[1])), "id": ""}
	var s: String = str(t)
	if s.is_empty():
		return {}
	if s == "next_exit":
		var room_r: Rect2 = world.call("get_current_room_rect") as Rect2 if world.has_method("get_current_room_rect") else Rect2()
		var ex: Dictionary = LxFireflyGuide._find_progression_exit(world, wick.global_position, room_r, bool(world.get("is_dungeon")))
		return {} if ex.is_empty() else {"pos": ex.get("final_pos", ex["pos"]), "id": "next_exit"}
	if s.begins_with("exit:"):
		var eid: String = s.substr(5)
		for ex_v: Variant in (world.get("exits") as Array if world.get("exits") is Array else []):
			if ex_v is Dictionary and str((ex_v as Dictionary).get("id", "")) == eid:
				var r: Rect2 = LxMapFormat.to_rect2((ex_v as Dictionary).get("rect", []))
				if not LxRegionRuntime.exit_requirements_met(ex_v as Dictionary):
					return {}
				return {"pos": r.get_center(), "id": s}
		return {}
	if s.begins_with("foe:"):
		var e: Object = find_foe(world, wick, s.substr(4))
		return {} if e == null else {"pos": wick.get_entity_pos(e), "id": s}
	if s.begins_with("code:"):
		match s.substr(5):
			"demo_cavein": return {"pos": LxOwDemoCaveIn.TRIGGER.get_center(), "id": s}
			"manor_gate": return {"pos": LxOwManorGate.CENTER, "id": s}
			"reward_drop": return {} if not LxRewardDrop.spot().is_finite() else {"pos": LxRewardDrop.spot(), "id": s}
		return {}
	if not world.has_method("find_interactable"):
		return {}
	var it: Variant = world.call("find_interactable", s)
	if not LxFireflyGuide._is_interactable_valid_target(it, world):
		return {}
	return {"pos": wick.get_entity_pos(it as Object), "id": s}


static func find_foe(world: Node, wick: LxWick, eid: String) -> Object:
	for e_v: Variant in wick.world_get_enemies(world):
		if is_instance_valid(e_v) and e_v is Object and str((e_v as Object).get("enemy_id")) == eid and wick.is_entity_alive(e_v as Object):
			return e_v as Object
	return null


# ---- Conditions ----

static func cond(expr: String, world: Node, wick: LxWick) -> bool:
	for or_part: String in expr.split("||", false):
		var ok: bool = true
		for a: String in or_part.split("&&", false):
			if not atom(a.strip_edges(), world, wick):
				ok = false
				break
		if ok:
			return true
	return false


static func atom(a: String, world: Node, wick: LxWick) -> bool:
	if a.is_empty() or a == "true":
		return true
	if a.begins_with("!"):
		return not atom(a.substr(1).strip_edges(), world, wick)
	if a.begins_with("it:"):
		return _it_atom(a.substr(3), world)
	if a.begins_with("foe:"):
		# foe:ID (alive) or foe:ID.member[=v|>n|<n] (a live foe's property or method, like it:)
		var fb: String = a.substr(4)
		var fd: int = fb.find(".")
		var fo: Object = find_foe(world, wick, fb if fd < 0 else fb.left(fd))
		return fo != null and (fd < 0 or _member_atom(fo, fb.substr(fd + 1)))
	if a.begins_with("move:"):
		return Lx.state.has_move(a.substr(5))
	if a.begins_with("obj:"):
		return objective() == a.substr(4)
	if a.begins_with("wnear:"):
		# Wick within r px of an object or a live foe: wnear:ID:r / wnear:foe:ID:r
		var q: PackedStringArray = a.substr(6).rsplit(":", false, 1)
		if q.size() < 2:
			return false
		var ti: Dictionary = target_info(q[0], world, wick)
		return not ti.is_empty() and wick.global_position.distance_to(ti["pos"] as Vector2) <= float(q[1])
	if a.begins_with("near:"):
		var p: PackedStringArray = a.substr(5).split(":")
		if p.size() < 4 or not world.has_method("find_interactable"):
			return false
		var it: Variant = world.call("find_interactable", p[0])
		return it is Object and is_instance_valid(it) and wick.get_entity_pos(it as Object).distance_to(Vector2(float(p[1]), float(p[2]))) <= float(p[3])
	if a.length() > 3 and (a.begins_with("wx") or a.begins_with("wy")) and (a[2] == "<" or a[2] == ">"):
		var wv: float = wick.global_position.x if a[1] == "x" else wick.global_position.y
		return wv < float(a.substr(3)) if a[2] == "<" else wv > float(a.substr(3))
	match a:
		"demo": return LxDemo.active()
		"has_lantern": return Lx.state.has_lantern()
		"lantern": return wick.lantern != null and wick.lantern.state == LxLantern.State.IN_HAND
		"clear":
			var rr: Rect2 = world.call("get_current_room_rect") as Rect2 if world.has_method("get_current_room_rect") else Rect2()
			for e_v: Variant in wick.world_get_enemies(world):
				if is_instance_valid(e_v) and e_v is Object and wick.is_entity_alive(e_v as Object) and (not rr.has_area() or rr.has_point(wick.get_entity_pos(e_v as Object))):
					return false
			return true
	if Lx.vars == null and a.begins_with("flag:"):
		return bool(Lx.state.story_flags.get(a.substr(5), false))
	return Lx.vars != null and Lx.vars.eval(a, Lx.state.island_id, Lx.state.region_id)


## it:ID.name[(arg)][=v|>n|<n]
static func _it_atom(body: String, world: Node) -> bool:
	var dot: int = body.find(".")
	if dot <= 0 or not world.has_method("find_interactable"):
		return false
	var it: Variant = world.call("find_interactable", body.left(dot))
	if not (it is Object) or not is_instance_valid(it):
		return false
	return _member_atom(it as Object, body.substr(dot + 1))


## name[(arg)][=v|>n|<n] on one object.
static func _member_atom(obj: Object, rest: String) -> bool:
	var op: String = ""
	var rhs: String = ""
	for o: String in ["=", ">", "<"]:
		var oi: int = rest.find(o)
		if oi > 0 and not rest.left(oi).contains("("):
			op = o; rhs = rest.substr(oi + 1); rest = rest.left(oi)
			break
	var v: Variant = member_value(obj, rest)
	match op:
		"=": return str(v) == rhs
		">": return (v is int or v is float) and float(v) > float(rhs)
		"<": return (v is int or v is float) and float(v) < float(rhs)
	return _truthy(v)


## A property, or a method with no argument or one string argument: `name` / `name(arg)`.
static func member_value(obj: Object, expr: String) -> Variant:
	var arg: String = ""
	var name: String = expr
	var lp: int = expr.find("(")
	if lp > 0 and expr.ends_with(")"):
		name = expr.left(lp)
		arg = expr.substr(lp + 1, expr.length() - lp - 2)
	if obj.has_method(name):
		if lp > 0 and not (arg.is_empty() and obj.get_method_argument_count(name) == 0):
			return obj.call(name, arg)
		return obj.call(name)
	return obj.get(name)


static func has_member(obj: Object, expr: String) -> bool:
	var name: String = expr.left(expr.find("(")) if expr.find("(") > 0 else expr
	if obj.has_method(name):
		return true
	for p: Dictionary in obj.get_property_list():
		if str(p["name"]) == name:
			return true
	return false


static func _truthy(v: Variant) -> bool:
	if v is bool: return v as bool
	if v is int or v is float: return float(v) != 0.0
	if v is String: return not (v as String).is_empty()
	return v != null


static func objective() -> String:
	var now: int = Time.get_ticks_msec()
	if now - _obj_ms > 500:
		_obj_ms = now
		_obj_cache = LxIsland1TutorialFlow.new().current_objective() if Lx.state != null and Lx.state.island_id == 1 else ""
	return _obj_cache


# ---- Pip's flight: a path that never crosses a wall or a shut door ----

## Tile path for a flying Pip from a to b (walls, glass and closed sight-blocking doors stop it; pits and water don't).
## Returns world points (the last is b itself), or [] when b can't be reached without passing a wall.
static func flight_path(world: Node, a: Vector2, b: Vector2, skip_id: String = "", max_pops: int = 4000) -> PackedVector2Array:
	var out := PackedVector2Array()
	if not (world is LxRegionLoader):
		out.append(b)
		return out
	var reg: LxRegionLoader = world as LxRegionLoader
	var ts: float = float(reg.tile_size)
	if reg.width <= 0 or reg.height <= 0 or ts <= 0.0:
		out.append(b)
		return out
	var s_t := Vector2i(clampi(int(a.x / ts), 0, reg.width - 1), clampi(int(a.y / ts), 0, reg.height - 1))
	var g_t := Vector2i(clampi(int(b.x / ts), 0, reg.width - 1), clampi(int(b.y / ts), 0, reg.height - 1))
	var blockers: Array[Rect2] = []
	for it: LxInteractable in reg.get_interactables():
		if it != null and it.id != skip_id and it.blocks_sight() and it.is_solid():
			var sr: Rect2 = it.get_solid_rect()
			if sr.has_area():
				blockers.append(sr)
	var parent: Dictionary = {s_t: s_t}
	var queue: Array[Vector2i] = [s_t]
	var head: int = 0
	var found := Vector2i(-1, -1)
	while head < queue.size() and head < max_pops:
		var cur: Vector2i = queue[head]
		head += 1
		if absi(cur.x - g_t.x) <= 1 and absi(cur.y - g_t.y) <= 1:
			found = cur
			break
		for d: Vector2i in LxFireflyGuide.CARDINAL_DIRS:
			var nb: Vector2i = cur + d
			if nb.x < 0 or nb.y < 0 or nb.x >= reg.width or nb.y >= reg.height or parent.has(nb):
				continue
			if LxMapFormat.blocks_sight_tile(reg.grid[nb.y][nb.x]):
				continue
			var c := Vector2((float(nb.x) + 0.5) * ts, (float(nb.y) + 0.5) * ts)
			var blocked: bool = false
			for br: Rect2 in blockers:
				if br.has_point(c):
					blocked = true
					break
			if blocked:
				continue
			parent[nb] = cur
			queue.append(nb)
	if found.x < 0:
		return out
	var tiles: Array[Vector2i] = []
	var w: Vector2i = found
	while w != s_t:
		tiles.append(w)
		w = parent[w] as Vector2i
	tiles.reverse()
	# Keep only the corners (each kept point sees the next), so Pip flies straight where it can.
	var last: Vector2 = a
	var pts: Array[Vector2] = []
	for t: Vector2i in tiles:
		pts.append(Vector2((float(t.x) + 0.5) * ts, (float(t.y) + 0.5) * ts))
	pts.append(b)
	var i: int = 0
	while i < pts.size():
		var j: int = pts.size() - 1
		while j > i and not (LxRegionArena.clear_view_world(reg, last, pts[j], reg.find_interactable(skip_id) if not skip_id.is_empty() else null) and _leg_clear(reg, last, pts[j])):
			j -= 1
		out.append(pts[j])
		last = pts[j]
		i = j + 1
	return out


## A straight leg Pip may fly: every pixel along it, with a 1 px margin, stays off sight-blocking tiles.
## clear_view_world samples every 4 px, so a shortcut it accepts can still cut a wall corner by a pixel or two.
static func _leg_clear(reg: LxRegionLoader, a: Vector2, b: Vector2) -> bool:
	var ts: float = float(reg.tile_size)
	var steps: int = maxi(1, int(ceil(a.distance_to(b))))
	for i: int in range(1, steps):
		var pt: Vector2 = a.lerp(b, float(i) / float(steps))
		for o: Vector2 in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(-1.0, 1.0), Vector2(1.0, 1.0)]:
			var q: Vector2 = pt + o
			var tx: int = int(floorf(q.x / ts))
			var ty: int = int(floorf(q.y / ts))
			if tx < 0 or ty < 0 or tx >= reg.width or ty >= reg.height or LxMapFormat.blocks_sight_tile(reg.grid[ty][tx]):
				return false
	return true
