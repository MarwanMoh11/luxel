class_name LxLightRefine
extends RefCounted
## D11 LIGHTDIR-REFINE (docs/fullgame/compete/work/LIGHT_DIR_REFINE.md): today's Bell Isle night evolved. The DEFAULT
## look on Bell Isle since 2026-12-08 (Marwan picked it over today's and Practical's); `-- look=today` (or `look=0`)
## brings back the look before it for A/B, every old path kept. Bell Isle's night only: islands 2-8 keep their own look.
## Visual only: no state, timer, hitbox or number changes.
## The darkness layer swaps its shader for darkness_refine.gdshader while the Bell Isle night look is on and calls
## `send` once a frame after its light list is built. This sends:
##  - each light's tint (the lantern's warm grade, lamps warm, bursts near white, a foe's carried light its own colour:
##    candidates may carry "c" = Vector3) and where it leaves from (a light hanging in a wall is moved to the floor in
##    front of it, so the wall it hangs on doesn't stop its own light);
##  - the room's tile mask (one texel a tile: r wall, g floor or water, b void) for occlusion and wall faces;
##  - one darkness level per place (RF_LIT_SHADE outdoors / indoors when every light of the place is lit, RF_DARK when
##    none or under the Dusk bell);
##  - in the Curfew Keeper's moments, a floor that reads (the ambient of the outdoor night, not his near-black): he is
##    the dark thing on it (LxFoeLights / LxFoeRead drop his lift in this look; his rim and eye stay).
## It also keeps the contact shadows (LxContactShadows) and the foes' warm edges (LxFoeWarmEdge) running.

const SHADER: Shader = preload("res://luxel/world/darkness_refine.gdshader")
## Big screens C (WP_C.md): the same look as SHADER at screen resolution, reading LxLightField's light field; swapped in
## while the split runs (LxLightField.composite), same uniforms.
const COMPOSITE: Shader = preload("res://luxel/world/darkness_composite.gdshader")
const MAX_LIGHTS: int = 24
const TINT_LANTERN: Vector3 = Vector3(1.08, 0.95, 0.74) ## today's lantern pool grade, kept at the art's value (no added gold)
const TINT_LAMP: Vector3 = Vector3(1.08, 0.97, 0.80) ## lamps, braziers, beacons, candles, room props
const TINT_SOFT: Vector3 = Vector3(1.0, 0.97, 0.92) ## bursts, Pip, Wick's own small glow
const TINT_FOE: Vector3 = Vector3(1.0, 0.84, 0.70) ## a foe's stolen ember (default)
const TINT_KEEPER_EYE: Vector3 = Vector3(0.86, 0.96, 1.10) ## the Curfew Keeper's ice eye lights his bell cold
## A foe's stolen light by kind (LxFoeLights.LIGHTS), else TINT_FOE.
const FOE_TINTS: Dictionary = {
	"firedog": Vector3(1.10, 0.78, 0.60), "chandelet": Vector3(1.02, 0.90, 0.72), "wax_waltzer": Vector3(1.02, 0.90, 0.72),
	"lamp_butler": Vector3(1.02, 0.90, 0.72), "snatcher": Vector3(1.0, 0.97, 0.92), "lectern_eagle": Vector3(1.0, 0.95, 0.86),
}
const RF_LIT_SHADE_OUT: float = 0.80 ## a place whose lights are all lit, outdoors (was 0.70; DIMLIGHT: lit stays night)
const RF_LIT_SHADE_IN: float = 0.52 ## and indoors (today: ~0.47)
const RF_DARK: float = 0.985
const KEEPER_AMBIENT: float = 0.40 ## his moments: the outdoor night's floor ambient (today's level 3: 0.14)
const KEEPER_COLD: float = 0.38
const FIXTURE_R: float = 1.00 ## indoors the fixtures are the room's real light: today's pool size (LIGHTMATCH 2026-12-08: was 1.10)
const FIXTURE_I: float = 1.05 ## (LIGHTMATCH: was 1.25; the room read lit wall to wall)
const BEACON_POOL_R: float = 0.75 ## DIMLIGHT: the drawn pool of a beacon outdoors (its gameplay pool is unchanged)
const BEACON_POOL_I: float = 0.85
const NOT_FIXTURES: Array[String] = ["door", "tone_door", "chest", "wick_key", "key", "waystone", "switch_eye", "mirror", "web",
	"bramble", "cracked_wall", "phantom_platform", "obsidian_seal", "shrine", "npc", "lore_stone", "lying_portrait"]
const PUSH_STEPS: Array[Vector2i] = [Vector2i(0, 1), Vector2i(0, 2), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1)]

static var on: bool = _arg()
## DARKFIX: the deep night reads the art through an edge-keeping blur (darkness_refine/composite night_soft); `-- nightsmooth=0` = off.
static var night_smooth: float = 0.0 if OS.get_cmdline_user_args().has("nightsmooth=0") else 1.0
static var _mask: ImageTexture = null
static var _mask_near: ImageTexture = null ## DARKFIX: occ_cls gets its own texture object (GL compat keeps the filter per texture: one object bound linear AND nearest is read nearest by both, the soft edges came out tile-hard)
static var _mask_key: String = ""
static var _mask_px: Vector2 = Vector2.ONE
static var _tile: float = 16.0
static var _solid: PackedByteArray = PackedByteArray() ## 1 = a wall tile (stops light), per tile, for the GDScript checks
static var _w: int = 0
static var _h: int = 0


static func _arg() -> bool:
	for a: String in OS.get_cmdline_user_args():
		if a == "look=today" or a == "look=0":
			return false
	return true


static func foe_tint(kind: String) -> Vector3:
	return FOE_TINTS.get(kind, TINT_FOE) as Vector3


## The room's floor lights: only real fixtures (lamps, braziers, beacons, fires, candles, a dropped lantern...). Doors,
## chests, keys, waystones, bells, portals, portraits, mirrors and seals glow in their own sprite only (LIGHTDIR-PRACTICAL
## "existing source mapping", Marwan's pick 2026-12-08: light from real fixtures).
static func fixture_pools(region: LxRegionLoader) -> Array[Vector4]:
	var pools: Array[Vector4] = []
	if region == null or not is_instance_valid(region):
		return pools
	for it: LxInteractable in region.get_interactables():
		if it == null or not it.active or not _fixture_kind(it.kind):
			continue
		var p: Vector4 = it.get_light_pool()
		if p.z > 1.0 and p.w > 0.001:
			if region.is_dungeon: # indoors the fixtures are the room's light; outdoors on pale stone the boost blew out (agy rounds 2-4)
				p = Vector4(p.x, p.y, p.z * FIXTURE_R, minf(p.w * FIXTURE_I, 1.6))
			elif it is LxBeacon: # DIMLIGHT: a lit beacon is a fire and its own pool, not a lit lawn (drawn pool only)
				p = Vector4(p.x, p.y, p.z * BEACON_POOL_R, p.w * BEACON_POOL_I)
			pools.append(p)
	for sp: LxSceneryProp in region.get("_scenery_props") as Array:
		if sp != null and sp.light_pool.z > 1.0:
			pools.append(sp.light_pool)
	return pools


static func _fixture_kind(k: String) -> bool:
	if NOT_FIXTURES.has(k) or k.ends_with("_door") or k.contains("bell") or k.contains("portrait") or k.contains("portal"):
		return false
	return true


## The shader the darkness layer should use now (refine only in the Bell Isle night look; its split composite while
## LxLightField runs the split).
static func shader_for(night: bool, base: Shader) -> Shader:
	return (COMPOSITE if LxLightField.composite else SHADER) if (on and night) else base


## The refine look, whole (SHADER) or split (COMPOSITE).
static func is_refine(sh: Shader) -> bool:
	return sh != null and (sh == SHADER or sh == COMPOSITE)


static func send(mat: ShaderMaterial, region: LxRegionLoader, lights: PackedVector4Array, lcount: int, base_n: int,
		lantern_n: int, candidates: Array[Dictionary], is_dng: bool) -> void:
	if mat == null or not is_refine(mat.shader):
		LxContactShadows.tick(null)
		return
	_ensure_mask(region)
	var tints := PackedVector3Array()
	var ex := PackedVector4Array()
	tints.resize(MAX_LIGHTS)
	ex.resize(MAX_LIGHTS)
	for i: int in mini(lcount, MAX_LIGHTS):
		var L: Vector4 = lights[i]
		var t: Vector3 = TINT_LAMP
		if i < lantern_n:
			t = TINT_LANTERN if L.z > 60.0 else TINT_SOFT
		elif i < base_n:
			t = TINT_SOFT
		elif i - base_n < candidates.size():
			var c: Variant = candidates[i - base_n].get("c", null)
			if c is Vector3:
				t = c as Vector3
		tints[i] = t
		var o: Vector2 = emit_point(Vector2(L.x, L.y))
		ex[i] = Vector4(o.x, o.y, 1.0, 0.0)
	mat.set_shader_parameter("light_tint", tints)
	mat.set_shader_parameter("light_ex", ex)
	mat.set_shader_parameter("occ_soft", _mask)
	mat.set_shader_parameter("occ_cls", _mask_near)
	mat.set_shader_parameter("occ_px", _mask_px)
	mat.set_shader_parameter("occ_tile", _tile)
	mat.set_shader_parameter("occ_on", 1.0 if _mask != null else 0.0)
	mat.set_shader_parameter("night_smooth", night_smooth)
	LxDropMask.send(mat, region, is_dng) # DARKFIX r2: the drop from the painted cliff edge (outdoors)
	mat.set_shader_parameter("rf_lit_shade", RF_LIT_SHADE_IN if is_dng else RF_LIT_SHADE_OUT)
	mat.set_shader_parameter("rf_dark_shade", RF_DARK)
	if LxSpookyLook.keeper_moment(region):
		var amb: Variant = mat.get_shader_parameter("sp_ambient")
		var cold: Variant = mat.get_shader_parameter("sp_cold")
		mat.set_shader_parameter("sp_ambient", maxf(float(amb) if amb != null else 1.0, KEEPER_AMBIENT))
		mat.set_shader_parameter("sp_cold", minf(float(cold) if cold != null else 0.0, KEEPER_COLD))
	LxContactShadows.tick(region)


## The room's tile mask (rebuilt when the room changes).
static func _ensure_mask(region: LxRegionLoader) -> void:
	if region == null or not is_instance_valid(region) or region.width <= 0 or region.height <= 0 or region.grid.size() < region.height:
		_mask = null
		_mask_near = null
		_mask_key = ""
		_w = 0
		return
	var key: String = "%s|%d|%d|%d" % [str(region.get("region_id")), region.get_instance_id(), region.width, region.height]
	if key == _mask_key and _mask != null:
		return
	_mask_key = key
	_w = region.width
	_h = region.height
	_tile = float(region.tile_size)
	_solid = PackedByteArray()
	_solid.resize(_w * _h)
	var img := Image.create(_w, _h, false, Image.FORMAT_RGBA8)
	for y: int in _h:
		var row: PackedStringArray = region.grid[y]
		for x: int in _w:
			var t: String = row[x] if x < row.size() else "void"
			var col := Color(0.0, 1.0, 0.0, 1.0) # floor
			if t in ["pit", "phantom", "void"]:
				col = Color(0.0, 0.0, 1.0, 1.0)
			elif t in ["water", "tide", "rail", "grate"] or not LxMapFormat.is_solid_tile(t):
				col = Color(0.0, 1.0, 0.0, 1.0)
			else:
				col = Color(1.0, 0.0, 0.0, 1.0)
				_solid[y * _w + x] = 1
			img.set_pixel(x, y, col)
	_mask_px = Vector2(_w, _h) * _tile
	_mask = ImageTexture.create_from_image(img)
	_mask_near = ImageTexture.create_from_image(img)


static func _wall_at(p: Vector2) -> bool:
	if _w <= 0:
		return false
	var tx: int = int(floorf(p.x / _tile))
	var ty: int = int(floorf(p.y / _tile))
	if tx < 0 or ty < 0 or tx >= _w or ty >= _h:
		return false
	return _solid[ty * _w + tx] == 1


## Where a light at `p` leaves from: itself, or (hung in a wall) the nearest open tile in front of it.
static func emit_point(p: Vector2) -> Vector2:
	if not _wall_at(p):
		return p
	var tx: float = floorf(p.x / _tile)
	var ty: float = floorf(p.y / _tile)
	for s: Vector2i in PUSH_STEPS:
		var q := Vector2((tx + float(s.x)) * _tile + _tile * 0.5, (ty + float(s.y)) * _tile + _tile * 0.5)
		if not _wall_at(q):
			return Vector2(p.x if s.x == 0 else q.x, q.y - _tile * 0.5 + 2.0 if s.y > 0 else q.y)
	return p


## 1 when nothing solid stands between a and b (a light's fixture excepted), for the foes' warm edge.
static func clear_line(a: Vector2, b: Vector2) -> bool:
	if _w <= 0:
		return true
	var d: Vector2 = b - a
	var n: int = clampi(int(d.length() / 8.0), 1, 40)
	for k: int in range(1, n):
		var t: float = float(k) / float(n)
		if (1.0 - t) * d.length() < 9.0:
			break
		if _wall_at(a + d * t):
			return false
	return true
