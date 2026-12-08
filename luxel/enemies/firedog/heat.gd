class_name LxFiredogHeat
extends RefCounted
## Where a firedog's heat comes from (luxel/enemies/firedog/brain.gd; rules for rooms in
## docs/fullgame/level_qa/room_foes/ROSTER_firedog.md). A point is warm when any of these reaches it:
## - Wick's lantern (unless `lantern_heats` is false): within 85% of its light radius (82 px held, 70 px thrown or hung,
##   41 px carried off by a thief), with a clear line (walls and sight-blocking solids cast shadows);
## - an "exact" light: an interactable answering `lights_point(p)` (preferred) or `beam_illuminates_point(p)`, which
##   does its own shadows (the Fireplace Study's hearth);
## - a warm light pool (`get_light_pool()` on an interactable, or the region's `get_light_pools()`, which also holds lit
##   scenery lamps) at least 24 px wide and 0.3 bright: within 75% of its radius, with a clear line from its centre.
## `heat_from` (a list of interactable ids) limits the sources to those ids and the lantern (an empty list: the lantern
## alone); left out, every source in the region counts.

const POOL_MIN_R: float = 24.0
const POOL_MIN_W: float = 0.3
const POOL_FRAC: float = 0.75
const LANTERN_FRAC: float = 0.85

var brain: LxEnemyBrain = null
var heat_from: Array[String] = []
var heat_from_set: bool = false
var lantern_heats: bool = true
var beam_srcs: Array[Node] = []
var pools: Array[Vector4] = []


func _init(p_brain: LxEnemyBrain, hf: Variant = null) -> void:
	brain = p_brain
	heat_from_set = hf is Array
	if heat_from_set:
		for v: Variant in (hf as Array):
			heat_from.append(str(v))


## Re-reads the region's lights (lamps get lit, hearths get screened); the brain calls it about once a second.
func refresh() -> void:
	beam_srcs.clear()
	pools.clear()
	var ctx: Node = brain.world_ctx if brain != null else null
	if ctx == null or not is_instance_valid(ctx):
		return
	var skip_centres: Array[Vector2] = []
	if ctx.has_method("get_interactables"):
		for it_v: Variant in (ctx.call("get_interactables") as Array):
			if not (it_v is Node) or not is_instance_valid(it_v):
				continue
			var n: Node = it_v as Node
			if n.get("active") == false:
				continue
			if heat_from_set and not heat_from.has(str(n.get("id"))):
				continue
			if n.has_method("lights_point") or n.has_method("beam_illuminates_point"):
				beam_srcs.append(n)
				if n.has_method("get_light_pool"):
					var bp: Vector4 = n.call("get_light_pool") as Vector4
					skip_centres.append(Vector2(bp.x, bp.y))
			elif heat_from_set and n.has_method("get_light_pool"):
				_add_pool(n.call("get_light_pool") as Vector4)
	if heat_from_set or not ctx.has_method("get_light_pools"):
		return
	for p_v: Variant in (ctx.call("get_light_pools") as Array):
		var p: Vector4 = p_v as Vector4
		var c: Vector2 = Vector2(p.x, p.y)
		var dup: bool = false
		for sc: Vector2 in skip_centres:
			if sc.distance_to(c) < 2.0:
				dup = true
		if not dup:
			_add_pool(p)


func _add_pool(p: Vector4) -> void:
	if p.z >= POOL_MIN_R and p.w >= POOL_MIN_W:
		pools.append(p)


func _clear_line(a: Vector2, b: Vector2) -> bool:
	var d: float = a.distance_to(b)
	if d <= 10.0:
		return true
	var a2: Vector2 = a + (b - a) / d * 8.0   # leave the source's own body (a lamp post is solid)
	return LxToyDraw._clear_light_view(brain.world_ctx, a2, b, null, null)


func lit_at(p: Vector2) -> bool:
	if lantern_heats and lantern_lights(p):
		return true
	for s: Node in beam_srcs:
		if not is_instance_valid(s) or s.get("active") == false:
			continue
		var m: String = "lights_point" if s.has_method("lights_point") else "beam_illuminates_point"
		if bool(s.call(m, p)):
			return true
	for pl: Vector4 in pools:
		var c: Vector2 = Vector2(pl.x, pl.y)
		if c.distance_to(p) <= pl.z * POOL_FRAC and _clear_line(c, p):
			return true
	return false


func lantern_lights(p: Vector2) -> bool:
	if Lx.state != null and not Lx.state.has_lantern():
		return false
	var st: int = brain._get_lantern_state()
	var c: Vector2 = brain._get_real_wick_pos() if st == 0 else brain._get_lantern_pos()
	var r: float = 96.0 if st == 0 else (48.0 if st == 4 else 82.0)
	if Lx.player != null and is_instance_valid(Lx.player):
		var lan: Variant = Lx.player.get("lantern")
		if lan is Object and is_instance_valid(lan) and (lan as Object).has_method("get_light_radius"):
			r = float((lan as Object).call("get_light_radius"))
	if not c.is_finite() or c.distance_to(p) > r * LANTERN_FRAC:
		return false
	return _clear_line(c, p)
