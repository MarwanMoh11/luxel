class_name LxLightLift
extends RefCounted
## Light is progress, and it comes FROM the lights (D5_BEACON, 2026-12-05; Marwan: "it feels like the beacon lights up
## and then a switch somewhere else lights the whole island up ... make it more realistic").
##
## Before: a place's darkness was one number for the whole map, the share of its lights that were lit (beacons x3),
## eased in over ~3 s, so lighting the Orchard beacon lifted the far east of the island as much as the Orchard.
## Now, outdoors where a place has beacons (Bell Isle's overworld): every lit beacon, road lamp and brazier lifts the
## night only round itself, strongest at the source and falling off to nothing at its reach, and that lift runs out
## from the source as a visible front the moment it catches. Every beacon lights its own surroundings only, the third
## too: DIMLIGHT (2026-12-08, Marwan on v20c: "not off but dimmed more shows more quality") removed the island flood.
## A lit island stays a dim night with pools of light; the finale's timing (lamps catching, the runner) still reads
## flood_age, but no flood source lifts the night any more. Places without beacons keep the share rule
## (share_progress): all lit = lit up. The darkness shader takes the sources (lift_src / lift_front) and works out the
## lift per pixel: depth = product of (1 - amp * falloff * front) over the sources.

const MAX_SRC: int = 24
const FRONT_SPEED: float = 230.0    # px/s: how fast a source's light runs out over the land when it catches
const FLOOD_SPEED: float = 300.0    # px/s: the island flood from the three beacons
const FRONT_SOFT: float = 150.0   # the front's soft width (px; darkness_refine.gdshader LIFT_SOFT)
const FLOOD_R: float = 100000.0     # a flood source reaches everything
const FLOOD_SETTLE_S: float = 4.5   # after this the flood has covered Bell Isle's overworld (farthest point ~1200 px)
## kind -> [reach px, strength 0..1]. Strength 1 would be "fully lit" at the source; a lone beacon stays partial.
## DIMLIGHT: smaller and weaker (were beacon 196 / 0.72, lamp 96 / 0.42, brazier 110 / 0.50): a pool, never a wash.
const REACH: Dictionary = {"beacon": [130.0, 0.38], "road_lamp": [70.0, 0.22], "brazier": [84.0, 0.26]}

static var _flood_age: Dictionary = {}     # island id -> seconds since its flood started (sim time; negative = scheduled)

var spatial: bool = false
var src := PackedVector4Array()   # x, y, reach, strength
var front := PackedFloat32Array()  # radius the source's light has run out to so far
var count: int = 0
var warm := PackedVector4Array()  # lit beacons' footings: x, y, reach, strength (the fire warms the stones round it)
var _clock: float = 0.0
var _region_id: int = 0
var _lit_at: Dictionary = {}      # instance id -> _clock when it caught (-1 = already lit when we first looked)


## True once the island's last beacon has been lit (Lx.state.story_flags["island_lit_<id>"], saved). Other systems
## (fewer, weaker foes on a lit island) key off this.
static func island_lit(isl: int) -> bool:
	return Lx.state != null and bool(Lx.state.story_flags.get("island_lit_%d" % isl, false))


static func flag_island_lit(isl: int) -> void:
	if Lx.state != null:
		Lx.state.story_flags["island_lit_%d" % isl] = true


## The flood starts `delay` s from now (the finale's beams link the beacons first). Called before the island-lit flag
## is set, so the flag never lights the island in one step. LxBeaconFinale advances it in sim time (set_flood_age) and
## marks it done (INF) when it ends; a lit island with no flood this session (a load) is simply lit.
static func schedule_flood(isl: int, delay: float) -> void:
	_flood_age[isl] = -maxf(0.0, delay)


static func set_flood_age(isl: int, age: float) -> void:
	_flood_age[isl] = age


static func flood_age(isl: int) -> float:
	return float(_flood_age.get(isl, INF))


static func flood_settled(isl: int) -> bool:
	return island_lit(isl) and flood_age(isl) >= FLOOD_SETTLE_S


static func _weight(it: Object) -> float:
	if it is LxBeacon:
		return 3.0
	if it is LxRoadLamp or it is LxBrazier:
		return 1.0
	return 0.0


static func _reach_key(it: Object) -> String:
	if it is LxBeacon:
		return "beacon"
	if it is LxRoadLamp:
		return "road_lamp"
	return "brazier"


## The old rule, kept for places without beacons: the share of the place's lights that are lit (beacons x3), or, where
## it has none of those, how much of its floor its burning lights cover. All lit = 1 = the place is lit up.
static func share_progress(region: LxRegionLoader) -> float:
	if region == null or not region.has_method("get_interactables"):
		return 0.0
	var total: float = 0.0
	var lit_w: float = 0.0
	for it: Variant in (region.call("get_interactables") as Array):
		if it == null or not is_instance_valid(it) or not (it as LxInteractable).active:
			continue
		var w: float = _weight(it as Object)
		if w <= 0.0:
			continue
		total += w
		if bool((it as Object).get("lit")):
			lit_w += w
	var by_count: float = (lit_w / total) if total > 0.0 else 0.0
	var area: float = maxf(1.0, float(region.width * region.height * region.tile_size * region.tile_size))
	var cover: float = 0.0
	for pool: Vector4 in region.get_light_pools():
		cover += PI * pool.z * pool.z * clampf(pool.w, 0.0, 1.0)
	return clampf(maxf(by_count, cover * 3.0 / area), 0.0, 1.0)


## Rebuilds the source list for this frame. spatial = false for places without beacons (share_progress applies).
func update(dt: float, region: LxRegionLoader) -> void:
	_clock += maxf(dt, 0.0)
	count = 0
	src.resize(MAX_SRC)
	front.resize(MAX_SRC)
	spatial = false
	if region == null or region.is_dungeon or not region.has_method("get_interactables"):
		return
	var items: Array = region.call("get_interactables") as Array
	var beacons: Array[LxBeacon] = []
	for it: Variant in items:
		if it is LxBeacon and is_instance_valid(it) and (it as LxBeacon).active:
			beacons.append(it as LxBeacon)
	if beacons.is_empty():
		return
	spatial = true
	warm.clear()
	for b: LxBeacon in beacons:
		if b.lit and warm.size() < 3:
			warm.append(Vector4(b.pos.x, b.pos.y - 3.0, 60.0, 1.0))
	var rid: int = region.get_instance_id()
	var first_look: bool = rid != _region_id
	if first_look:
		_region_id = rid
		_lit_at.clear()
	var isl: int = region.current_island_id
	if first_look and not island_lit(isl): # a save from before D5 with every beacon lit: the island is lit
		var all_lit: bool = beacons.size() >= 3
		for b: LxBeacon in beacons:
			all_lit = all_lit and b.lit
		if all_lit:
			flag_island_lit(isl)
	# DIMLIGHT: no island flood (a lit island is the same pools of light in a dim night).
	for it: Variant in items:
		if count >= MAX_SRC:
			break
		if it == null or not is_instance_valid(it) or not (it as LxInteractable).active:
			continue
		var o: Object = it as Object
		if _weight(o) <= 0.0:
			continue
		var key: int = o.get_instance_id()
		var is_lit: bool = bool(o.get("lit"))
		if not is_lit:
			_lit_at.erase(key)
			continue
		if not _lit_at.has(key):
			_lit_at[key] = -1.0 if first_look else _clock
		var reach: Array = REACH[_reach_key(o)] as Array
		var at: float = float(_lit_at[key])
		var p: Vector2 = (it as LxInteractable).pos
		src[count] = Vector4(p.x, p.y - 8.0, float(reach[0]), float(reach[1]))
		front[count] = FLOOD_R if at < 0.0 else (_clock - at) * FRONT_SPEED
		count += 1


## The lift at one world point, 0..1 (the shader's own sum, for checks and CPU readers).
func lit_at(p: Vector2) -> float:
	var keep: float = 1.0
	for i: int in range(count):
		var s: Vector4 = src[i]
		var d: float = p.distance_to(Vector2(s.x, s.y))
		var f: float = 1.0 - smoothstep(front[i] - FRONT_SOFT, front[i], d)
		var fall: float = 1.0 - smoothstep(s.z * 0.25, s.z, d)
		keep *= 1.0 - s.w * fall * f
	return 1.0 - keep


func send(mat: ShaderMaterial) -> void:
	var w := warm.duplicate()
	var wn: int = w.size() if spatial else 0
	w.resize(3)
	mat.set_shader_parameter("warm_pools", w)
	mat.set_shader_parameter("warm_count", wn)
	mat.set_shader_parameter("lift_spatial", spatial)
	mat.set_shader_parameter("lift_count", count if spatial else 0)
	mat.set_shader_parameter("lift_src", src)
	mat.set_shader_parameter("lift_front", front)
