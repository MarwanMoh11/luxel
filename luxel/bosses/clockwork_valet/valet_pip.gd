extends RefCounted
## Pip's beats in the Clockwork Valet fight (1:manor_r5), answered through the brain's `pip_hint(wick)` and shown by
## LxPipGuide (docs/fullgame/PLAYTEST_DEMO_1.md row 5: "make how to beat the bosses more obvious"). Read only: it looks
## at the brain, the lantern and the room and changes nothing. Wordless; HARD MODE turns hints off, so this too.
## Each beat has its own key, so Pip's patience restarts as the fight moves on; `intro` shows a beat at once the first
## time it comes up (the thrown-lantern lure is first taught here).
##   back  the opening (valet_opening.gd): he waits with his back turned, key glowing: Pip stands behind him and rings
##         his back (a shot there starts the fight).
##   turn  the opening blow landed: he snaps round to Wick's lantern; Pip flinches behind Wick (a scare, once).
##   bait  lantern in hand: where to throw it. Pip first stands where the throw reaches past him, then sits where it
##         lands: beside his shoulder, clear of the trays (into the trays it is served straight back), or on a floor
##         hook on his far side.
##   zip   the light is out and he faces it, key glowing: Pip stands behind him, then rings the lantern (click: zip
##         through his back).
##   open  unwound: open all round, shoot him.
##   key   he trims a relit lamp (half wind), back to Wick: Pip stands behind him and rings the key.
##   wind  he winds a bench clock (valet_clocks.gd), turned to it: the same, while it winds.
##   lamp  lights out, lantern in hand: shoot a cold lamp on his far side; he turns his back to trim it.
##   jam   (D4J) phase II-III, lantern in hand, a well open within the throw: throw it in (the dial jams, he kneels).
##   stumble (D4J) he overshot a perfect dash: his key, from behind (a dash).
##   bait_nudge / lamp_nudge  the same beats once the fight stalls (valet_nudge.gd): shown again at once, repeated sooner.

const BS := LxBossBase.BossState
const MISS: float = 28.0        # how far the throw's line passes his centre (trays reach ~body_radius + 12)
const NEAR_MIN: float = 34.0
const NEAR_MAX: float = 86.0
const STAND_D: float = 64.0


static func hint(v: LxBossBase, wick: LxWick) -> Dictionary:
	var wp: Vector2 = wick.global_position
	var lan: LxLantern = wick.lantern
	if lan == null:
		return {}
	var in_hand: bool = lan.is_in_hand()
	var face_to: Vector2 = v.call("attention_pos") as Vector2
	var fwd: Vector2 = (face_to - v.pos).normalized() if face_to.distance_to(v.pos) > 1.0 else Vector2.from_angle(v.facing)
	var arena: Rect2 = v.get_arena_rect().grow(-16.0) if v.get_arena_rect().has_area() else Rect2(v.pos - Vector2(150, 110), Vector2(300, 220))
	var lure: int = int(v.get("lure"))
	var exposed: bool = bool(v.call("is_key_exposed"))
	var stats: Dictionary = v.get("stats") as Dictionary if v.get("stats") is Dictionary else {}
	var op: Variant = v.get("opening")
	if op is LxValetOpening and (op as LxValetOpening).waiting and v.boss_state == BS.IDLE: # Marwan 2026-12-05: hit his back
		var key_w: Vector2 = v.pos + preload("res://luxel/bosses/clockwork_valet/valet_draw.gd").key_at(v as LxClockworkValetBoss, Vector2.ZERO)
		return {"key": "back", "act": "shoot", "pos": key_w, "from": _clamp(v.pos - Vector2.from_angle(v.facing) * 56.0, arena), "intro": true, "pace": 0.2}
	# The opening's scare outlasts the name card (no hint shows under it): until his first move, once.
	var opening: bool = float(v.get("_clock")) < 4.8 and int(stats.get("blocked", 0)) + int(stats.get("bows", 0)) == 0
	if v.boss_state == BS.INTRO or (opening and in_hand and not exposed and v.boss_state in [BS.READY, BS.TELL, BS.COMMIT, BS.RECOVER]):
		var back: Vector2 = (wp - v.pos).normalized() if wp.distance_to(v.pos) > 1.0 else Vector2.DOWN
		return {"key": "turn", "act": "flee", "pos": wp + back * 18.0 + Vector2(0.0, -4.0), "intro": true, "pace": 0.2}
	match v.boss_state:
		BS.STAGGER:
			return {"key": "open", "act": "shoot", "pos": v.pos, "intro": true, "pace": 0.2}
		BS.DEATH, BS.PHASE_SHIFT, BS.IDLE:
			return {}
	var behind: Vector2 = _clamp(v.pos - fwd * 40.0, arena)
	if exposed and not in_hand and lan.is_lure_active():
		return {"key": "zip", "act": "shoot", "pos": lan.pos, "from": behind, "intro": true, "pace": 0.2}
	if exposed and in_hand and lure >= 3: # trimming, winding, stumbling: back turned, the lantern in hand. Any blow on
		# his key turns it now, bolts too (2026-12-18), so Pip marks the key from behind as a shot
		var bk: String = "wind" if lure == 4 else ("stumble" if lure == 6 else "key")
		return {"key": bk, "act": "shoot", "pos": v.pos - fwd * 8.0, "from": behind, "intro": true, "pace": 0.2}
	if not in_hand:
		return {} # the light is on its way back or he is mid-attack: nothing to add
	# A stalled fight (valet_nudge.gd: no lure for a while, only returned bolts): the beat comes up again at once under a
	# new key and repeats sooner, in step with his glance.
	var nudged: bool = v.get("nudge") != null and bool((v.get("nudge") as Object).call("stalled"))
	var well: Vector2 = _open_well(v, wick)
	if well != Vector2.INF: # D4J: a spanner in his works: the lantern thrown into an open well jams the dial
		return {"key": "jam", "act": "throw", "pos": well, "from": wp, "intro": true, "pace": 0.3}
	if bool(v.get("lights_out")):
		var lamp: Object = _far_lamp(v, wp)
		if lamp != null:
			return {"key": "lamp_nudge" if nudged else "lamp", "act": "shoot", "pos": wick.get_entity_pos(lamp), "id": str(lamp.get("id")), "intro": true, "pace": 0.2 if nudged else 0.4}
	var r: Dictionary = _bait(v, wick, arena)
	if nudged:
		r["key"] = "bait_nudge"; r["pace"] = 0.25
	return r


## Where the throw goes: the lantern always flies its full range in the aimed direction.
static func _bait(v: LxBossBase, wick: LxWick, arena: Rect2) -> Dictionary:
	var wp: Vector2 = wick.global_position
	var rng: float = maxf(60.0, wick.lantern.max_range)
	var d: float = wp.distance_to(v.pos)
	var origin: Vector2 = wp
	if d < NEAR_MIN or d > minf(NEAR_MAX, rng - 22.0):
		var from_dir: Vector2 = (wp - v.pos).normalized() if d > 1.0 else Vector2.DOWN
		origin = _clamp(v.pos + from_dir * STAND_D, arena)
	# `from` always (where to throw from: here, or a step closer): LxPipGuide re-reads a boss hint mid-show.
	var r: Dictionary = {"key": "bait", "act": "throw", "intro": true, "pace": 0.5, "from": origin}
	var away: Vector2 = (v.pos - origin).normalized() if origin.distance_to(v.pos) > 1.0 else Vector2.UP
	# A floor hook on his far side within the throw: the lantern hangs there and holds his bow.
	var hook: Object = _far_hook(v, origin, away, rng)
	if hook != null:
		r["act"] = "hang"
		r["pos"] = (hook as Node2D).global_position
		r["id"] = str(hook.get("id"))
		return r
	var od: float = maxf(1.0, origin.distance_to(v.pos))
	var off: float = atan2(MISS, od)
	# Prefer the side where the full throw lands in the arena; else where the line runs furthest past him before a
	# wall (the lantern lands where a wall stops it). Pip sits on the line itself, so the aim stays clear of the trays.
	var best: Vector2 = Vector2.INF
	var best_t: float = -1.0
	for side: float in [1.0, -1.0]:
		var dir: Vector2 = away.rotated(off * side)
		var t: float = rng
		while t > od and not arena.has_point(origin + dir * t):
			t -= 4.0
		if t > best_t:
			best_t = t
			best = origin + dir * t
		if t >= rng:
			break
	r["pos"] = best
	return r


static func _far_hook(v: LxBossBase, origin: Vector2, away: Vector2, rng: float) -> Object:
	var world: Node = v.world_ctx if v.world_ctx != null and is_instance_valid(v.world_ctx) else Lx.world
	if world == null or not world.has_method("get_interactables"):
		return null
	for it_v: Variant in (world.call("get_interactables") as Array):
		if not (it_v is LxLanternHook) or not is_instance_valid(it_v) or not (it_v as LxLanternHook).active:
			continue
		var hp: Vector2 = (it_v as Node2D).global_position
		var rel: Vector2 = hp - v.pos
		if rel.length() < 20.0 or rel.normalized().dot(away) < 0.35 or origin.distance_to(hp) > rng - 6.0:
			continue
		if Geometry2D.get_closest_point_to_segment(v.pos, origin, hp).distance_to(v.pos) < v.body_radius + 14.0:
			continue # the line runs into his trays
		return it_v as Object
	return null


## A cold lamp in the arena on his far side that a bolt can relight now.
static func _far_lamp(v: LxBossBase, wp: Vector2) -> Object:
	var world: Node = v.world_ctx if v.world_ctx != null and is_instance_valid(v.world_ctx) else Lx.world
	if world == null or not world.has_method("get_interactables"):
		return null
	var best: Object = null
	var bs: float = 0.2
	var to_far: Vector2 = (v.pos - wp).normalized() if v.pos.distance_to(wp) > 1.0 else Vector2.UP
	for it_v: Variant in (world.call("get_interactables") as Array):
		if not (it_v is Object) or not is_instance_valid(it_v) or str((it_v as Object).get("kind")) != "ws_bench_lamp":
			continue
		var l: Object = it_v as Object
		if not bool(l.get("in_arena")) or not bool(l.call("can_relight")):
			continue
		var lp: Vector2 = l.get("pos") as Vector2
		var s: float = (lp - v.pos).normalized().dot(to_far) - lp.distance_to(v.pos) / 400.0
		if s > bs:
			bs = s
			best = l
	return best


## An open well of his dial within the throw from Wick, not under him (ws_dial.gd), or INF.
static func _open_well(v: LxBossBase, wick: LxWick) -> Vector2:
	var ctl: Object = v.get("dial")
	var dial: LxWsDial = ctl.get("dial") as LxWsDial if ctl != null else null
	if dial == null or dial.is_jammed() or v.phase < 2:
		return Vector2.INF
	var wp: Vector2 = wick.global_position
	var rng: float = maxf(60.0, wick.lantern.max_range) - 6.0
	var best: Vector2 = Vector2.INF
	for i: int in range(dial.wells.size()):
		if dial.well_state(i) != LxWsDial.Well.OPEN:
			continue
		var c: Vector2 = dial.well_center(i)
		if c.distance_to(wp) > rng or c.distance_to(wp) < 24.0 or c.distance_to(v.pos) < 30.0:
			continue
		if best == Vector2.INF or c.distance_to(wp) < best.distance_to(wp):
			best = c
	return best


static func _clamp(p: Vector2, r: Rect2) -> Vector2:
	return Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
