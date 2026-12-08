class_name LxDeathFx
extends CanvasLayer
## D10 DEATHS (GAP_TO_MINA #5, 2026-12-07): each demo foe dies its own way instead of the shared kill pop. The body
## breaks into chunks of the frame it drew last and what it carried breaks out, both above the night (at 1x in the
## dark, chunks under the night vanished: agy round 1), the pieces in the 20 colours (LxDeathKinds: the frog's umbrella folds, the hog's
## hatpins scatter, the eagle's pages flutter, the firedog's grate falls to cooling coals ...). The shards are still
## CREDITED at the kill (saves, shop and bots never wait), but held and burst from the body only once it has broken
## (LxShardDrops.hold / release_held). Hits stay quiet: this is the kill only. Bosses keep their own defeat beat.
## Entry point: LxEnemyBrain._die -> on_die(enemy, shards, hit). `-- deaths=0` turns it off (the old kill, for A/B).

const LAYER: int = 6           # world-following, above the night (with the shards), under FOEREAD's layer 7
const MAX_PIECES: int = 260
const CHUNK_HOLD_S: float = 0.06 # the creature reads whole for a beat before it comes apart

static var on: bool = true
static var _args_read: bool = false
static var _inst: LxDeathFx = null
static var _size_cache: Dictionary = {} # tex_path|src.position -> frame size

var _deaths: Array[Dictionary] = []
var _above: Node2D = null
var _events: LxEventBus = null
var started: int = 0            # for checks
var released: int = 0


static func owns(kind: String) -> bool:
	if not _args_read:
		_args_read = true
		if OS.get_cmdline_user_args().has("deaths=0"): on = false
	return on and LxDeathKinds.owns(kind)


static func instance() -> LxDeathFx:
	if _inst != null and is_instance_valid(_inst): return _inst
	var host: Node = Lx.world if Lx.world != null and is_instance_valid(Lx.world) else null
	if host == null: return null
	_inst = LxDeathFx.new()
	_inst.name = "DeathFx"
	host.add_child(_inst)
	return _inst


## Called by LxEnemyBrain._die in place of LxShardDrops.drop. A kind without its own death (or a boss) drops at once.
static func on_die(e: LxEnemyBrain, shards: int, hit: Object) -> void:
	var own: bool = e != null and is_instance_valid(e) and not e.is_boss and owns(e.kind)
	var fx: LxDeathFx = instance() if own else null
	if fx == null:
		if Lx.state != null and shards > 0: LxShardDrops.drop(e, shards)
		return
	fx._begin(e, shards, hit)


func _ready() -> void:
	layer = LAYER
	follow_viewport_enabled = true
	_above = Node2D.new()
	_above.name = "Above"
	add_child(_above)
	_above.draw.connect(_draw_above)
	_events = Lx.events
	if _events != null:
		_events.region_entered.connect(_on_leave)
		_events.room_changed.connect(_on_leave)


func _exit_tree() -> void:
	for d: Dictionary in _deaths:
		_release(d, false)
		var n: Variant = d.get("node")
		if n is Node2D and is_instance_valid(n as Node2D): (n as Node2D).queue_free()
	_deaths.clear()
	if _events != null:
		if _events.region_entered.is_connected(_on_leave): _events.region_entered.disconnect(_on_leave)
		if _events.room_changed.is_connected(_on_leave): _events.room_changed.disconnect(_on_leave)
	if _inst == self: _inst = null


## Leaving the room: the held shards land at once (nothing is ever lost), the pieces go with the room.
func _on_leave(_i: int, _r: String) -> void:
	for d: Dictionary in _deaths:
		_release(d, false)
		var n: Variant = d.get("node")
		if n is Node2D and is_instance_valid(n as Node2D): (n as Node2D).queue_free()
	_deaths.clear()
	_above.queue_redraw()


func live_pieces() -> int:
	var n: int = 0
	for d: Dictionary in _deaths: n += (d["pieces"] as Array).size()
	return n


func deaths() -> Array[Dictionary]:
	return _deaths


func _begin(e: LxEnemyBrain, shards: int, hit: Object) -> void:
	var ground: Vector2 = e.pos
	var rec: Dictionary = _frame_of(e)
	var c: Vector2 = ground + Vector2(0.0, -8.0)
	if not rec.is_empty():
		c = rec["centre"] as Vector2
	var dir: Vector2 = Vector2.ZERO
	if hit is LxHit: dir = (hit as LxHit).dir
	if dir.length_squared() < 0.0001 and Lx.player is Node2D: dir = c - (Lx.player as Node2D).global_position
	dir = dir.normalized() if dir.length_squared() > 0.0001 else Vector2.UP
	var pieces: Array[Dictionary] = []
	if not rec.is_empty() and LxDeathKinds.breaks_body(e.kind):
		_chunks(rec, ground, c, dir, pieces)
	var ctx: Dictionary = {"e": e, "c": c, "g": ground, "dir": dir, "rec": rec, "hot": not e.has_method("is_hot") or bool(e.call("is_hot"))}
	LxDeathKinds.build(e.kind, ctx, pieces)
	var node := Node2D.new() # the world part (under the night, y-sorted at the foe's feet)
	node.name = "Death_%s" % e.kind
	node.position = ground.round()
	node.z_index = e.z_index
	var host: Node = e.get_parent()
	if host != null and is_instance_valid(host):
		host.add_child(node)
	else:
		node = null
	var d: Dictionary = {"kind": e.kind, "t": 0.0, "brk": LxDeathKinds.break_s(e.kind), "at": c, "g": ground,
		"pieces": pieces, "node": node, "total": 0, "tier": 0, "held": false, "shown": false, "end": 0.0}
	for p: Dictionary in pieces:
		d["end"] = maxf(float(d["end"]), float(p["t0"]) + float(p["life"]))
	if node != null:
		node.draw.connect(_draw_world.bind(d))
	# Credit now, show after the break.
	if Lx.state != null and shards > 0:
		var tier: int = LxShardValue.tier_of(e)
		var total: int = LxShardValue.payout(e, shards, tier)
		if total > 0:
			Lx.state.shards = maxi(0, Lx.state.shards + total)
			LxShardDrops.hold(total)
			d["total"] = total; d["tier"] = tier; d["held"] = true
	var fred: bool = LxHudFx.flash_reduced()
	var dl: LxDarknessLayer = LxDarknessLayer.active_instance
	if dl != null and is_instance_valid(dl):
		dl.add_burst_light(c, 58.0, 1.1 * (0.6 if fred else 1.0), 0.8) # the floor lit under the break: dark chunks read on it
	var sfx: String = LxDeathKinds.sound(e.kind)
	if not sfx.is_empty() and Lx.events != null: Lx.events.sfx_requested.emit(sfx, c, true)
	if _deaths.size() >= 12: _finish(_deaths.pop_front())
	while live_pieces() + pieces.size() > MAX_PIECES and not _deaths.is_empty(): _finish(_deaths.pop_front())
	_deaths.append(d)
	started += 1


## The frame the foe drew last (LxHurtShape's record): sheet texture, atlas rect, anchor, where, flip.
func _frame_of(e: LxEnemyBrain) -> Dictionary:
	if not e.has_meta(LxHurtShape.META): return {}
	var rec: Variant = e.get_meta(LxHurtShape.META)
	if not (rec is Array) or (rec as Array).size() < 6: return {}
	var a: Array = rec as Array
	var tex: Texture2D = load(str(a[0])) as Texture2D if ResourceLoader.exists(str(a[0])) else null
	if tex == null: return {}
	var sp: Vector2 = a[1] as Vector2
	var size: Vector2 = _frame_size(e, str(a[0]), sp)
	if size.x <= 0.0: return {}
	var src := Rect2(sp, size)
	var used: Rect2 = LxSpriteSheet.used_src(tex, src)
	if used.size.x <= 0.0: return {}
	var anchor: Vector2 = a[2] as Vector2
	var origin: Vector2 = (a[3] as Vector2) + e.pos.round() # local -> world
	var sc: Vector2 = a[4] as Vector2
	var mid: Vector2 = used.position + used.size * 0.5 - anchor
	return {"tex": tex, "src": src, "used": used, "anchor": anchor, "origin": origin, "sc": sc,
		"centre": origin + Vector2(mid.x * sc.x, mid.y * sc.y), "top": origin.y + (used.position.y - anchor.y) * sc.y}


static func _frame_size(e: LxEnemyBrain, tex_path: String, sp: Vector2) -> Vector2:
	var key: String = "%s|%d,%d" % [tex_path, int(sp.x), int(sp.y)]
	if _size_cache.has(key): return _size_cache[key] as Vector2
	var out := Vector2.ZERO
	var sh: Variant = e.get("_sprite_sheet")
	if sh is LxSpriteSheet:
		for an: Variant in (sh as LxSpriteSheet).animations.values():
			if not (an is Dictionary): continue
			for dv: Variant in ((an as Dictionary).get("dirs", {}) as Dictionary).values():
				if not (dv is Dictionary): continue
				for r: Variant in (dv as Dictionary).get("rects", []) as Array:
					if r is Array and (r as Array).size() >= 4 and int((r as Array)[0]) == int(sp.x) and int((r as Array)[1]) == int(sp.y):
						out = Vector2(float((r as Array)[2]), float((r as Array)[3]))
						break
				if out.x > 0.0: break
			if out.x > 0.0: break
	_size_cache[key] = out
	return out


## The body as 5-12 chunks of its own drawn frame, thrown a little along the kill and falling to the floor.
func _chunks(rec: Dictionary, ground: Vector2, c: Vector2, dir: Vector2, out: Array[Dictionary]) -> void:
	var tex: Texture2D = rec["tex"] as Texture2D
	var src: Rect2 = rec["src"] as Rect2
	var used: Rect2 = rec["used"] as Rect2
	var anchor: Vector2 = rec["anchor"] as Vector2
	var origin: Vector2 = rec["origin"] as Vector2
	var sc: Vector2 = rec["sc"] as Vector2
	var cell: float = clampf(roundf(maxf(used.size.x, used.size.y) / 2.8), 6.0, 11.0) # few, chunky: they read at 1x
	var cols: int = maxi(1, ceili(used.size.x / cell))
	var rows: int = maxi(1, ceili(used.size.y / cell))
	for ry: int in rows:
		for cx: int in cols:
			var cr := Rect2(src.position + used.position + Vector2(float(cx) * cell, float(ry) * cell), Vector2(cell, cell))
			cr = cr.intersection(Rect2(src.position + used.position, used.size))
			if cr.size.x < 1.0 or cr.size.y < 1.0: continue
			var tight: Rect2 = LxSpriteSheet.used_src(tex, cr)
			if tight.size.x < 1.0: continue
			var a_src := Rect2(cr.position + tight.position, tight.size) # atlas rect of the chunk
			var mid: Vector2 = a_src.position - src.position + a_src.size * 0.5 - anchor
			var at: Vector2 = origin + Vector2(mid.x * sc.x, mid.y * sc.y)
			var away: Vector2 = (at - c)
			away = away.normalized() if away.length_squared() > 0.25 else Vector2.from_angle(randf() * TAU)
			var fly: Vector2 = (away * 0.65 + dir * 0.55).normalized()
			var p: Dictionary = LxDeathKinds.pc("chunk", Vector2(at.x, ground.y + randf_range(-2.0, 3.0)), maxf(0.0, ground.y - at.y),
				Vector2(fly.x, fly.y * 0.55) * randf_range(14.0, 34.0), randf_range(26.0, 58.0), randf_range(0.85, 1.1), "dusk", 1.0, 1)
			p["tex"] = tex; p["src"] = a_src; p["sx"] = signf(sc.x) if sc.x != 0.0 else 1.0
			p["t0"] = CHUNK_HOLD_S; p["w"] = randf_range(-5.0, 5.0); p["b"] = 0.2; p["crumble"] = true
			out.append(p)
			if out.size() >= 12: return


func _process(delta: float) -> void:
	if _deaths.is_empty(): return
	var i: int = 0
	while i < _deaths.size():
		var d: Dictionary = _deaths[i]
		d["t"] = float(d["t"]) + delta
		if not bool(d["shown"]) and float(d["t"]) >= float(d["brk"]):
			_release(d, true)
		var pieces: Array = d["pieces"] as Array
		var adds: Array[Dictionary] = []
		var j: int = 0
		while j < pieces.size():
			var p: Dictionary = pieces[j] as Dictionary
			if LxDeathKinds.step(p, delta, adds):
				j += 1
			else:
				pieces.remove_at(j)
		pieces.append_array(adds)
		var n: Variant = d.get("node")
		if n is Node2D and is_instance_valid(n as Node2D): (n as Node2D).queue_redraw()
		if bool(d["shown"]) and pieces.is_empty():
			_finish(d)
			_deaths.remove_at(i)
		else:
			i += 1
	_above.queue_redraw()


## The shards burst from where the body broke (after the break); `show` false = they land at once (room left).
func _release(d: Dictionary, show: bool) -> void:
	if bool(d["shown"]): return
	d["shown"] = true
	if not bool(d["held"]): return
	d["held"] = false
	var total: int = int(d["total"])
	LxShardDrops.release_held(total)
	var sd: LxShardDrops = LxShardDrops.instance() if show else null
	if sd != null:
		sd._spawn(d["at"] as Vector2, total, int(d["tier"]))
	elif Lx.events != null:
		Lx.events.shard_collected.emit(total)
	released += 1


func _finish(d: Dictionary) -> void:
	_release(d, true)
	var n: Variant = d.get("node")
	if n is Node2D and is_instance_valid(n as Node2D): (n as Node2D).queue_free()


func _draw_world(d: Dictionary) -> void:
	var n: Variant = d.get("node")
	if not (n is Node2D) or not is_instance_valid(n as Node2D): return
	var off: Vector2 = -(n as Node2D).position
	for p: Variant in d["pieces"] as Array:
		if int((p as Dictionary)["lay"]) == 0: LxDeathDraw.piece(n as Node2D, p as Dictionary, off)


func _draw_above() -> void:
	for d: Dictionary in _deaths:
		for p: Variant in d["pieces"] as Array:
			if int((p as Dictionary)["lay"]) == 1: LxDeathDraw.piece(_above, p as Dictionary, Vector2.ZERO)
