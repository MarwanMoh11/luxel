class_name LxFightFloor
extends RefCounted
## D10 LITFLOOR (2026-12-07, docs/fullgame/compete/work/D10_LITFLOOR.md). Marwan's call after GAP_TO_MINA measured
## 76-87% of the boss and Keeper play area near-black (Minishoot'/Pipistrello ~25%, Mina 42%): "a fight lights its
## arena floor while its foes are awake: a mid-value floor inside the arena, the world outside stays dark".
## While a foe is awake (it noticed Wick, positions, waits, attacks, recovers or reels; a boss once engaged; the Curfew
## Keeper once his dread entrance is over) the floor of its arena lifts to a mid value in the shader (fight_* uniforms),
## and eases back when the fight ends; a boss's own dark (the Chandelier's veil) dims it. Arena = a boss's arena rect,
## the Keeper's yard (the whole room in the demo hunt),
## a foe's ground grown by GROUND_PAD, else its leash round home; always clipped to its zone and the room. Each arena
## fades in and out over FADE_S (never a pop) and holds HOLD_S after its foe calms (no flicker between states). The
## Dusk bell's night still wins (shader), the steal scene drops it. Bell Isle's night look only (the darkness layer's
## demo lighting). Visual only: no state, timer, hitbox or number is touched.
## Two parts: the floor's own art lifted just above the ground and under every actor (z FILL_Z, fight_floor_fill.gdshader:
## each pixel under LIFT_MID rises LIFT_K of the way to it, hue kept, near-blacks in the night's colour), so the
## floor lifts while foes, Wick, props and tells keep
## their own darker values (separation by value, not by rim); then the night shader's lift inside the arena (fight_*
## uniforms: the lifted floor x TINT, never darker than before). A/B: `-- litfloor=0` (or LxFightFloor.on = false).
## Knobs: LIFT_MID / LIFT_K / LIFT_SMAX, FILL_OUT / FILL_IN (the near-black's colour), TINT_OUT / TINT_IN (the grade).
## CALMFLOOR (D10) lowers the floor art's contrast on top of this: see D10_LITFLOOR.md.

const MAX_ARENAS: int = 6 ## must match fight_rects[] in darkness.gdshader
const FADE_S: float = 0.6
const HOLD_S: float = 1.2
const GROUND_PAD: float = 32.0 ## a foe with a ground attacks a little past it (lunges, shots from its edge)
const LEASH_PAD: float = 16.0
const KEEPER_PAD: float = 24.0
const KEEPER_LIFT: float = 0.5 ## the Curfew Keeper's yard (post and every hunt room) gets half the lift: he and the floor read, still his dark (Marwan, 2026-12-07)
const FEATHER: float = 40.0 ## px of soft edge, straddling the arena's border
const STRENGTH: float = 1.0
## The lit floor: the art times this (luma ~0.70 of the art), a cool moonlit grade outdoors, plum candle indoors.
const TINT_OUT: Vector3 = Vector3(0.75, 0.78, 0.90)
const TINT_IN: Vector3 = Vector3(0.84, 0.73, 0.75) # less blue than the art's plum: no lavender wash (agy round 1)
const LIFT_MID: float = 0.45 ## the floor's target luma (0..1) before the night's grade; brighter art isn't touched
const LIFT_K: float = 0.62 ## how far a darker floor pixel rises toward it (also flattens the pattern: CALMFLOOR's knob too)
const LIFT_SMAX: float = 2.0 ## the most a pixel's own colour is multiplied; the rest comes in FILL_*
const EDGE_FALL: float = 0.30 ## the lift falls this much from the arena's middle to its edge (depth, mood: agy round 1)
## The near-black floor's colour in the lift (palette deep outdoors: moonlight; plum indoors: candle-dark).
const FILL_OUT: Color = Color(0.149, 0.220, 0.451) # palette deep
const FILL_IN: Color = Color(0.416, 0.239, 0.435) # palette plum
const FILL_Z: int = -3 ## over the painted ground (-10), floor toys (-6..-4), the Valet's dial (-4); under decals (-2), tells (-1), actors (0)
const FILL_SHADER: Shader = preload("res://luxel/world/fight_floor_fill.gdshader")
## Only walkable ground takes the whole lift: walls stay darker than the floor (GAP #12: walls read apart from ground),
## void, pits and sky stay night. The night shader multiplies its lift by the mask; the floor lift starts above MASK_WALL.
const MASK_WATER: float = 0.6
const MASK_WALL: float = 0.4
const AWAKE: Array[int] = [
	LxEnemyBrain.State.NOTICE, LxEnemyBrain.State.POSITION, LxEnemyBrain.State.WAIT_TOKEN, LxEnemyBrain.State.TELL,
	LxEnemyBrain.State.COMMIT, LxEnemyBrain.State.RECOVER, LxEnemyBrain.State.STAGGER,
]

static var on: bool = false ## OFF by default since 2026-12-08 (Marwan: "I don't like how the floor is being lit up"); `-- litfloor=1` turns it on for A/B
static var instant: bool = false ## captures / checks: fades jump to their target
static var _arg_read: bool = false
static var _entries: Dictionary = {} ## foe instance id -> {rect, round, fade, hold, boss}
static var _region_key: String = ""
static var last_weight: float = 0.0 ## the strongest arena fade sent this frame (checks read it)
static var _fill: Node2D = null
static var _mask: ImageTexture = null ## per room, one texel a tile: walkable floor 1, water MASK_WATER, walls MASK_WALL, void/pit 0
static var _mask_px: Vector2 = Vector2.ONE


static func enabled() -> bool:
	if not _arg_read:
		_arg_read = true
		var args: PackedStringArray = OS.get_cmdline_user_args()
		if args.has("litfloor=0"):
			on = false
		elif args.has("litfloor=1"):
			on = true
	return on


## Called every frame by LxDarknessLayer.sync (after LxSpookyLook). `night` = Bell Isle's night look is on.
static func send(mat: ShaderMaterial, dt: float, region: LxRegionLoader, night: bool) -> void:
	var key: String = ""
	if region != null and is_instance_valid(region):
		key = "%d:%s" % [region.get_instance_id(), region.current_region_id]
	if key != _region_key:
		_entries.clear() # a new room: the old room's arenas are in other coordinates
		_region_key = key
		_mask = _build_mask(region)
	var live: bool = night and enabled() and region != null and is_instance_valid(region) and not LxDemoHunt.scene_playing()
	var found: Dictionary = {}
	if live:
		for a: Dictionary in arenas(region):
			found[int(a["key"])] = a
	var step: float = 1.0 if (instant or dt <= 0.0) else dt / FADE_S
	for k: int in found:
		var a: Dictionary = found[k]
		var en: Dictionary = _entries.get(k, {"fade": 0.0})
		en["rect"] = a["rect"]; en["round"] = a["round"]; en["boss"] = a["boss"]; en["dim"] = a["dim"]; en["hold"] = HOLD_S
		en["fade"] = move_toward(float(en["fade"]), 1.0, step)
		_entries[k] = en
	for k: int in _entries.keys():
		if found.has(k):
			continue
		var en: Dictionary = _entries[k]
		en["hold"] = float(en["hold"]) - maxf(dt, 0.0)
		if float(en["hold"]) <= 0.0 or not live or instant:
			en["fade"] = move_toward(float(en["fade"]), 0.0, step)
		if float(en["fade"]) <= 0.0:
			_entries.erase(k)
	var rects := PackedVector4Array()
	var rounds := PackedFloat32Array()
	var fades := PackedFloat32Array()
	last_weight = 0.0
	for en: Dictionary in _sorted_entries():
		if rects.size() >= MAX_ARENAS:
			break
		var r: Rect2 = en["rect"] as Rect2
		rects.append(Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
		rounds.append(float(en["round"]))
		var f: float = float(en["fade"])
		fades.append(f * f * (3.0 - 2.0 * f) * STRENGTH * float(en.get("dim", 1.0)))
		last_weight = maxf(last_weight, f)
	var n: int = rects.size()
	_sync_fill(region, rects, rounds, fades, night)
	rects.resize(MAX_ARENAS); rounds.resize(MAX_ARENAS); fades.resize(MAX_ARENAS)
	mat.set_shader_parameter("fight_rects", rects)
	mat.set_shader_parameter("fight_round", rounds)
	mat.set_shader_parameter("fight_fade", fades)
	mat.set_shader_parameter("fight_count", n)
	mat.set_shader_parameter("fight_feather", FEATHER)
	mat.set_shader_parameter("fight_tint_out", TINT_OUT)
	mat.set_shader_parameter("fight_tint_in", TINT_IN)
	mat.set_shader_parameter("fight_mask", _mask)
	mat.set_shader_parameter("fight_mask_px", _mask_px)


## The floor lift under the actors: one rect per arena, parented to the region (world coordinates), faded like the arena and
## out under the Dusk bell's night (its strength now; the shader drops the lift per pixel as its wave passes).
static func _sync_fill(region: LxRegionLoader, rects: PackedVector4Array, rounds: PackedFloat32Array, fades: PackedFloat32Array, night: bool) -> void:
	var want: bool = rects.size() > 0 and region != null and is_instance_valid(region)
	if _fill != null and (not is_instance_valid(_fill) or (want and _fill.get_parent() != region)):
		if is_instance_valid(_fill): _fill.queue_free()
		_fill = null
	if not want:
		if _fill != null: _fill.visible = false
		return
	if _fill == null:
		_fill = Node2D.new()
		_fill.name = "FightFloorFill"
		_fill.z_as_relative = false
		_fill.z_index = FILL_Z
		region.add_child(_fill)
	_fill.visible = true
	var dusk_k: float = 1.0 - _dusk_now()
	var col: Color = FILL_IN if region.is_dungeon else FILL_OUT
	for i: int in MAX_ARENAS:
		var cr: ColorRect = _fill.get_child(i) as ColorRect if i < _fill.get_child_count() else null
		if cr == null:
			cr = ColorRect.new()
			cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var m := ShaderMaterial.new()
			m.shader = FILL_SHADER
			cr.material = m
			_fill.add_child(cr)
		cr.visible = i < rects.size() and night
		if not cr.visible:
			continue
		var v: Vector4 = rects[i]
		cr.position = Vector2(v.x, v.y) - Vector2(FEATHER, FEATHER) * 0.5
		cr.size = Vector2(v.z, v.w) + Vector2(FEATHER, FEATHER)
		var sm: ShaderMaterial = cr.material as ShaderMaterial
		sm.set_shader_parameter("fill_col", Vector3(col.r, col.g, col.b))
		sm.set_shader_parameter("lift_mid", LIFT_MID)
		sm.set_shader_parameter("lift_k", LIFT_K)
		sm.set_shader_parameter("lift_smax", LIFT_SMAX)
		sm.set_shader_parameter("edge_fall", EDGE_FALL)
		sm.set_shader_parameter("floor_mask", _mask)
		sm.set_shader_parameter("mask_px", _mask_px)
		sm.set_shader_parameter("mask_wall", MASK_WALL)
		sm.set_shader_parameter("rect_origin", cr.position)
		sm.set_shader_parameter("arena_size", Vector2(v.z, v.w))
		sm.set_shader_parameter("round_r", rounds[i])
		sm.set_shader_parameter("feather", FEATHER)
		sm.set_shader_parameter("fade", fades[i] * dusk_k)


static func _build_mask(region: LxRegionLoader) -> ImageTexture:
	if region == null or not is_instance_valid(region) or region.width <= 0 or region.height <= 0 or region.grid.size() < region.height:
		_mask_px = Vector2.ONE
		return null
	var img := Image.create(region.width, region.height, false, Image.FORMAT_L8)
	for y: int in region.height:
		var row: PackedStringArray = region.grid[y]
		for x: int in mini(region.width, row.size()):
			var t: String = row[x]
			var v: float = 0.0
			if t in ["water", "tide"]: v = MASK_WATER
			elif t in ["pit", "phantom", "void"]: v = 0.0
			elif t in ["rail", "grate"] or not LxMapFormat.is_solid_tile(t): v = 1.0 # rails and grates lie in the floor
			else: v = MASK_WALL
			img.set_pixel(x, y, Color(v, v, v))
	_mask_px = Vector2(region.width, region.height) * float(region.tile_size)
	return ImageTexture.create_from_image(img)


static func _dusk_now() -> float:
	var dl: LxDarknessLayer = LxDarknessLayer.active_instance
	if dl == null or not is_instance_valid(dl):
		return 0.0
	var bl: Variant = dl.get("_bell_lights")
	return clampf((bl as PackedVector4Array)[1].w, 0.0, 1.0) if bl is PackedVector4Array and (bl as PackedVector4Array).size() > 1 else 0.0


## Bosses and the Keeper first, then the arenas nearest Wick.
static func _sorted_entries() -> Array:
	var arr: Array = _entries.values()
	var wp: Vector2 = LxNightLightSources.player_pos()
	arr.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if bool(a["boss"]) != bool(b["boss"]):
			return bool(a["boss"])
		return (a["rect"] as Rect2).get_center().distance_squared_to(wp) < (b["rect"] as Rect2).get_center().distance_squared_to(wp))
	return arr


## The awake foes' arenas this frame: [{key, rect, round, boss}]. A minion's arena inside a boss arena is dropped.
static func arenas(region: LxRegionLoader) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var big: Array[Rect2] = []
	var rest: Array[Dictionary] = []
	for e: LxEnemyBrain in region.get_enemies():
		if not is_instance_valid(e) or not awake(e):
			continue
		var a: Dictionary = arena_of(e, region)
		if not (a["rect"] as Rect2).has_area():
			continue
		if bool(a["boss"]):
			out.append(a)
			big.append(a["rect"] as Rect2)
		else:
			rest.append(a)
	for a: Dictionary in rest:
		var r: Rect2 = a["rect"] as Rect2
		var inside: bool = false
		for b: Rect2 in big:
			if b.grow(GROUND_PAD).encloses(r):
				inside = true
				break
		if not inside:
			out.append(a)
	return out


static func awake(e: LxEnemyBrain) -> bool:
	if not e.is_alive() or not e.visible:
		return false
	if e is LxCurfewKeeperBrain:
		return e.state in AWAKE and e.state != LxEnemyBrain.State.NOTICE # his dread entrance plays in the dark
	if e is LxBossBase:
		return (e as LxBossBase).engaged
	return e.state in AWAKE


static func arena_of(e: LxEnemyBrain, region: LxRegionLoader) -> Dictionary:
	var r := Rect2()
	var rr: float = 12.0
	var boss: bool = false
	var keeper: bool = false
	if e is LxCurfewKeeperBrain:
		r = (e.get("territory") as Rect2).grow(KEEPER_PAD) # Wick fights from just outside his yard's edge
		boss = true
		keeper = true
	elif e is LxBossBase:
		r = (e as LxBossBase).arena_rect
		boss = true
		if not r.has_area():
			r = region.bounds
	else:
		var g: Variant = e.get("ground")
		if g is Rect2 and (g as Rect2).has_area():
			r = (g as Rect2).grow(GROUND_PAD)
			rr = minf(r.size.x, r.size.y) * 0.4 # a soft pool, not a box (blind rounds read boxes as debug overlays)
		else:
			var l: float = e.leash_radius + LEASH_PAD
			r = Rect2(e.home - Vector2(l, l), Vector2(l, l) * 2.0)
			rr = l
		var zr: Rect2 = _zone_rect(region, e.zone)
		if zr.has_area() and zr.intersects(r):
			r = r.intersection(zr)
	if region.bounds.has_area() and region.bounds.intersects(r):
		r = r.intersection(region.bounds)
	rr = minf(rr, minf(r.size.x, r.size.y) * 0.5)
	# a boss's own darkness wins (the Chandelier's Dusk night and her Last Dance: veil_amt, drawn above the night)
	var veil: Variant = e.get("veil_amt")
	var dim: float = 1.0 - clampf(float(veil), 0.0, 1.0) if (veil is float or veil is int) else 1.0
	if keeper: dim *= KEEPER_LIFT
	return {"key": e.get_instance_id(), "rect": r, "round": rr, "boss": boss, "dim": dim}


static func _zone_rect(region: LxRegionLoader, zid: String) -> Rect2:
	if zid.is_empty():
		return Rect2()
	for z: Dictionary in region.get_zones():
		if str(z.get("id", "")) == zid:
			return LxMapFormat.to_rect2(z.get("rect", []))
	return Rect2()


## Tests: the strongest arena weight over a world point (fade x shape, ignoring the feather's falloff outside).
static func weight_at(p: Vector2) -> float:
	var w: float = 0.0
	for en: Dictionary in _entries.values():
		if (en["rect"] as Rect2).has_point(p):
			w = maxf(w, float(en["fade"]))
	return w


static func reset() -> void:
	_mask = null
	if _fill != null and is_instance_valid(_fill): _fill.queue_free()
	_fill = null
	_entries.clear()
	_region_key = ""
	last_weight = 0.0
