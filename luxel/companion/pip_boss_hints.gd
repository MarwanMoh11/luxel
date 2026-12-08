class_name LxPipBossHints
extends RefCounted
## What Pip shows in a boss fight (row 4 of docs/fullgame/PLAYTEST_DEMO_1.md: "HOW DO YOU KILL THE CHANDELIER").
## A boss brain may answer itself with `pip_hint(wick) -> {key, act, pos, cue}`; otherwise the reads below use the
## brains' public state. The key changes whenever the fight moves on, so Pip's patience restarts with each beat.
## Acts: "ring" a bell, "shoot" a spot, "throw" the lantern to a spot, "wait" at a spot until the moment (cue).

const ENGAGE_R: float = 230.0


static func probe(world: Node, wick: LxWick, kinds: Array) -> Dictionary:
	if kinds.is_empty():
		return {}
	var locked: bool = world.has_method("is_arena_locked") and bool(world.call("is_arena_locked"))
	for e_v: Variant in wick.world_get_enemies(world):
		if not is_instance_valid(e_v) or not (e_v is LxEnemyBrain):
			continue
		var e: LxEnemyBrain = e_v as LxEnemyBrain
		if not kinds.has(e.kind) or not wick.is_entity_alive(e):
			continue
		if not engaged(e, wick, locked):
			continue
		var r: Dictionary = {}
		if e.has_method("pip_hint"):
			var v: Variant = e.call("pip_hint", wick)
			r = v as Dictionary if v is Dictionary else {}
		else:
			match e.kind:
				"chandelier": r = _chandelier(e, world, wick)
				"clockwork_valet": r = _valet(e, world, wick)
				"curfew_keeper": r = _keeper_fear(e, wick, world)
		if r.is_empty():
			continue
		r["key"] = "boss:%s:%s" % [e.kind, str(r.get("key", ""))]
		r["boss"] = true
		r["foe"] = e
		r["pace"] = float(r.get("pace", 0.6))
		if not r.has("cue"):
			r["cue"] = true
		if not r.has("id"):
			r["id"] = ""
		return r
	return {}


static func engaged(e: LxEnemyBrain, wick: LxWick, locked: bool) -> bool:
	if e.has_meta(&"lx_boss_dormant"): # a boss waiting for the blow that starts its fight (the Valet's back): Pip shows it
		return e.pos.distance_to(wick.global_position) <= ENGAGE_R
	if e.state == LxEnemyBrain.State.ROUTINE or e.state == LxEnemyBrain.State.RETURN:
		return locked and e.pos.distance_to(wick.global_position) <= ENGAGE_R * 1.6
	return e.pos.distance_to(wick.global_position) <= ENGAGE_R * (1.6 if locked else 1.0)


## A bell in this room by its tone (the room's War / Dawn / Dusk bell).
static func bell(world: Node, tone: String, near: Vector2) -> Object:
	var best: Object = null
	var bd: float = INF
	if not world.has_method("get_interactables"):
		return null
	for it_v: Variant in (world.call("get_interactables") as Array):
		if it_v is LxBell and is_instance_valid(it_v) and (it_v as LxBell).tone == tone and (it_v as LxBell).active:
			var d: float = (it_v as LxBell).global_position.distance_to(near)
			if d < bd:
				bd = d
				best = it_v as Object
	return best


static func _ring(world: Node, tone: String, wick: LxWick, key: String) -> Dictionary:
	var b: Object = bell(world, tone, wick.global_position)
	if b == null:
		return {}
	return {"key": key, "act": "ring", "pos": (b as Node2D).global_position, "id": str(b.get("id"))}


## Ki: War makes the guy chains brittle, a bolt snaps one. Ten: in the dark only Dawn relights the sconces.
## Ketsu: on the king chain alone, War and Dawn inside one hum. Grounded: the open heart.
static func _chandelier(c: LxEnemyBrain, world: Node, wick: LxWick) -> Dictionary:
	var left: int = int(c.call("corners_left")) if c.has_method("corners_left") else 0
	if (c.has_method("is_grounded") and bool(c.call("is_grounded"))) or (c.has_method("heart_open") and bool(c.call("heart_open"))):
		return {"key": "heart%d" % left, "act": "shoot", "pos": c.pos}
	if c.has_method("room_lit") and not bool(c.call("room_lit")):
		return _ring(world, "dawn", wick, "dark%d" % left)
	if c.has_method("king_ready") and bool(c.call("king_ready")):
		var hum: String = str(c.call("get_hum_tone")) if c.has_method("get_hum_tone") else ""
		var want: String = "dawn" if hum == "war" else "war"
		var r: Dictionary = _ring(world, want, wick, "king_" + hum)
		r["pace"] = 0.45
		return r
	if c.has_method("brittle_left") and float(c.call("brittle_left")) > 0.0 and c.has_method("chain_list"):
		var best: Vector2 = Vector2.INF
		for ch_v: Variant in (c.call("chain_list") as Array):
			var ch: Dictionary = ch_v as Dictionary
			if not bool(ch.get("shootable", true)):
				continue
			var mid: Vector2 = (ch["a"] as Vector2).lerp(ch["b"] as Vector2, 0.6)
			if not best.is_finite() or mid.distance_to(wick.global_position) < best.distance_to(wick.global_position):
				best = mid
		if best.is_finite():
			return {"key": "chain%d" % left, "act": "shoot", "pos": best, "pace": 0.35}
	return _ring(world, "war", wick, "war%d" % left)


## He faces the light: the lantern thrown past him turns him, the key on his back glows; hit it.
## In the dark (P2) a relit bench lamp on his far side draws him away instead.
static func _valet(v: LxEnemyBrain, world: Node, wick: LxWick) -> Dictionary:
	var face_to: Vector2 = v.call("attention_pos") as Vector2 if v.has_method("attention_pos") else wick.global_position
	var fwd: Vector2 = (face_to - v.pos).normalized() if face_to.distance_to(v.pos) > 1.0 else Vector2.DOWN
	if v.has_method("is_key_exposed") and bool(v.call("is_key_exposed")):
		return {"key": "key", "act": "shoot", "pos": v.pos - fwd * 10.0, "pace": 0.3}
	var lantern_home: bool = wick.lantern != null and wick.lantern.state == LxLantern.State.IN_HAND
	if bool(v.get("lights_out")) and lantern_home and world.has_method("get_interactables"):
		var best: Object = null
		var bd: float = -INF
		for it_v: Variant in (world.call("get_interactables") as Array):
			if not (it_v is Object) or not is_instance_valid(it_v) or str((it_v as Object).get("kind")) != "ws_bench_lamp":
				continue
			var lamp: Object = it_v as Object
			if bool(lamp.get("lit")) or not bool(lamp.get("in_arena")):
				continue
			var lp: Vector2 = wick.get_entity_pos(lamp)
			var far: float = lp.distance_to(wick.global_position) - lp.distance_to(v.pos)
			if far > bd:
				bd = far
				best = lamp
		if best != null:
			return {"key": "lamp", "act": "shoot", "pos": wick.get_entity_pos(best), "id": str(best.get("id"))}
	if lantern_home:
		var away: Vector2 = (v.pos - wick.global_position).normalized() if v.pos.distance_to(wick.global_position) > 1.0 else Vector2.UP
		return {"key": "bait", "act": "throw", "pos": v.pos + away * 40.0}
	return {"key": "back", "act": "shoot", "pos": v.pos - fwd * 10.0, "pace": 0.4}


## The Curfew Keeper gets no help, only fear (Marwan: "Pip gets scared and wants to leave"): Pip flies toward the
## room's way out on Wick's side of the curfew rope (the Foundry's north exit: back to the island, where the dash is
## learned) and trembles and yelps there, never how to fight it. No open exit that side: the yard edge nearest Wick.
static func _keeper_fear(k: LxEnemyBrain, wick: LxWick, world: Node = null) -> Dictionary:
	var wp: Vector2 = wick.global_position
	var way: Vector2 = _keeper_way_out(k, wp, world)
	if way.x >= 0.0:
		var d: float = wp.distance_to(way)
		return {"key": "flee", "act": "flee", "pos": wp + (way - wp) / maxf(d, 1.0) * minf(d, 96.0), "cue": true, "pace": 0.1}
	var away: Vector2 = (wp - k.pos).normalized() if wp.distance_to(k.pos) > 1.0 else Vector2.UP
	var out: Vector2 = wp + away * 64.0
	var terr: Variant = k.get("territory")
	if terr is Rect2 and (terr as Rect2).has_area():
		var t: Rect2 = terr as Rect2
		var edges: Array[Vector2] = [Vector2(wp.x, t.position.y - 18.0), Vector2(wp.x, t.end.y + 18.0),
				Vector2(t.position.x - 18.0, wp.y), Vector2(t.end.x + 18.0, wp.y)]
		var bd: float = INF
		for e2: Vector2 in edges:
			if e2.distance_to(wp) < bd and e2.distance_to(k.pos) > wp.distance_to(k.pos) * 0.6:
				bd = e2.distance_to(wp); out = e2
	return {"key": "flee", "act": "flee", "pos": out, "cue": true, "pace": 0.1}


## The nearest open exit on Wick's side of the curfew rope (sealed demo exits and layer-closed exits skipped).
static func _keeper_way_out(k: LxEnemyBrain, wp: Vector2, world: Node) -> Vector2:
	if world == null or not (world.get("exits") is Array) or k.get("has_line") != true:
		return Vector2(-1.0, -1.0)
	var ly: float = float(k.get("line_y"))
	var layers: Variant = world.get("_layers")
	var best := Vector2(-1.0, -1.0)
	var bd: float = INF
	for ex_v: Variant in (world.get("exits") as Array):
		var ex: Dictionary = ex_v as Dictionary
		var eid: String = str(ex.get("id", ""))
		var r: Rect2 = LxMapFormat.to_rect2(ex.get("rect", []))
		if not r.has_area() or LxDemo.is_sealed(Lx.state.island_id, Lx.state.region_id, eid):
			continue
		if layers is Object and is_instance_valid(layers) and bool((layers as Object).call("is_exit_disabled", eid)):
			continue
		var c: Vector2 = r.get_center()
		if (c.y < ly) != (wp.y < ly) or c.distance_to(wp) >= bd:
			continue
		bd = c.distance_to(wp); best = c
	return best
