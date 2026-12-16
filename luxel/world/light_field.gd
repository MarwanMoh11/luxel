class_name LxLightField
extends Node
## BIG SCREENS C (docs/fullgame/bigscreen/WP_C.md): lighting at screen resolution.
## On the big canvas (LxPresent, a cutscene's native canvas) the night veil covers up to 64x more canvas pixels than
## world pixels, and darkness_refine.gdshader ran its 24-light loop and wall march for every one of them while rounding
## the result to game pixels (blocky light, 7-15 ms a frame at 2560x1440 on the M5). This splits it in two:
##  1. the light field (light_field.gdshader) in a SubViewport: the loop, the march and the beacons' lift, once per world
##     pixel (field_res texels a px), world-aligned (whole-px origin, so it never crawls as the camera glides);
##  2. the composite (darkness_composite.gdshader: darkness_refine.gdshader's header and colour rules, its own program so
##     the GPU doesn't carry the old loops' registers): per screen pixel the art, the field read bilinear, the tile
##     classes, bells, mist and vignettes, with today's colour rules and a fine dither. Same levels, colours, pools and
##     moods; only the block edges go soft.
## The darkness layer keeps its one material and sends every uniform to it as before; while the split runs that
## material's shader is the composite (`composite`, read by LxLightRefine.shader_for, so the layer's own swap agrees).
## This node copies the field's share of the uniforms to the field's material each rendered frame (after
## LxLightFrame.apply, which runs in the layer's own _process: children process after their parent).
## Islands 2-8 and a relit Bell Isle (darkness.gdshader outside the Bell Isle night) take the same field for their relit
## zones and pools (field_mode 1, `use_field`); their own colour code runs per screen pixel without the game-pixel
## rounding (`px_smooth`), with the same dither. `-- look=today` (darkness.gdshader's Bell Isle night) stays one
## per-pixel pass (px_smooth only): a comparison look, not a default.
## Flags: `-- light=old` today's lighting exactly (no node, nothing set; LxPresent keeps its old 2x cap);
## `-- light=split` the split on any canvas (also the classic 320x180, for comparisons); default `auto` = the split
## wherever the veil has at least 1.5 canvas px per world px. `-- field=2` two field texels per world px.
## `-- dither=0` no dither (comparisons).

const FIELD_SHADER: Shader = preload("res://luxel/world/light_field.gdshader")
const MARGIN: float = 3.0 ## world px of field round the view (bilinear reads never touch a tile's edge)
const STEP: int = 16 ## the field's tile size is rounded up to this many texels (fewer reallocations)
## Uniforms the field pass reads, copied from the darkness layer's material each frame.
const FIELD_PARAMS: Array[StringName] = [&"lights", &"light_count", &"lantern_count", &"bell_lights", &"indoor",
	&"shader_clock", &"lift_spatial", &"lift_src", &"lift_front", &"lift_count", &"night_depth", &"spooky_on", &"sp_pool",
	&"sp_soft", &"sp_ragged", &"sp_flick", &"sp_lamp", &"light_tint", &"light_ex", &"occ_soft", &"occ_cls", &"occ_px",
	&"occ_tile", &"occ_on", &"rf_top", &"rf_top_out", &"rf_block_out", &"rf_face_fall", &"warm_pools", &"warm_count",
	&"drop_tex", &"mason_tex", &"drop_px", &"drop_on"]
## darkness.gdshader outside the Bell Isle night (field_mode 1): the relit zones and the pools.
const ZONE_PARAMS: Array[StringName] = [&"lights", &"light_count", &"lit_zones", &"lit_zone_fade", &"lit_zone_count"]
const TILES: int = 5 ## the field's tiles side by side (light_field.gdshader)

## "auto", "old" or "split" (from `-- light=`; tests may set it at run time).
static var mode: String = _arg("light", "auto")
static var field_res: int = clampi(int(_arg("field", "1")), 1, 4)
static var dither: float = 0.0 if _arg("dither", "1") == "0" else 1.0
static var active_instance: LxLightField = null
## The darkness material is on the split composite now (LxLightRefine.shader_for).
static var composite: bool = false

var _layer: CanvasLayer = null
var _vp: SubViewport = null
var _rect: ColorRect = null
var _fmat: ShaderMaterial = null
var _split: bool = false
var _smooth: bool = false
var _dfield: bool = false
var _tile: Vector2i = Vector2i.ZERO
var _last: Dictionary = {}
## The frame's field rect (tests): world origin of the field's first texel corner, tile size in texels.
var origin: Vector2 = Vector2.ZERO


static func _arg(key: String, fb: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return a.get_slice("=", 1)
	return fb


## Adds the node under the darkness layer (LxDarknessLayer._ready). `-- light=old`: nothing.
static func attach(layer: CanvasLayer) -> void:
	if mode == "old" or layer == null:
		return
	var n := LxLightField.new()
	n.name = "LightField"
	n._layer = layer
	n.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(n)


func _ready() -> void:
	active_instance = self
	_prewarm()
	LxPostFx.attach(self, _layer) # D1 extras (glow, shafts, grade): all off by default, inert while off


## The field and composite programs compiled once at boot (the darkness layer exists from the title on), in a 4x4
## one-shot SubViewport: a GL driver compiles a shader on its first draw, and in a browser that is a visible hitch.
func _prewarm() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var vp := SubViewport.new()
	vp.name = "Prewarm"
	vp.size = Vector2i(4, 4)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	for sh: Shader in [FIELD_SHADER, LxLightRefine.COMPOSITE, LxLightRefine.SHADER]:
		var m := ShaderMaterial.new()
		m.shader = sh
		var r := ColorRect.new()
		r.size = Vector2(4.0, 4.0)
		r.material = m
		vp.add_child(r)
	add_child(vp)
	get_tree().create_timer(1.0, true).timeout.connect(vp.queue_free)


func _exit_tree() -> void:
	if active_instance == self:
		active_instance = null
		composite = false


## True while the split is drawing (the veil reads the field).
func split() -> bool:
	return _split


func _process(_d: float) -> void:
	var mat: ShaderMaterial = _layer.get("_mat") as ShaderMaterial if _layer != null else null
	var veil: Control = _layer.get("_veil") as Control if _layer != null else null
	if mat == null or veil == null:
		return
	var view: Vector2 = _param(mat, &"view_size", Vector2(320.0, 180.0)) as Vector2
	var dense: bool = view.x > 0.0 and veil.size.x >= view.x * 1.5
	var refine: bool = LxLightRefine.is_refine(mat.shader)
	var on_any: bool = mode != "old" and (mode == "split" or dense)
	var want: bool = on_any and refine
	var smooth: bool = on_any and not refine and mat.shader == LxDarknessLayer.DARKNESS_SHADER
	var dfield: bool = smooth and not bool(_param(mat, &"demo_lighting", false))
	if smooth != _smooth:
		_smooth = smooth
		mat.set_shader_parameter("px_smooth", smooth)
		mat.set_shader_parameter("px_dither", dither)
	if dfield != _dfield:
		_dfield = dfield
		mat.set_shader_parameter("use_field", dfield)
	if want != _split:
		_split = want
		composite = want
		if refine:
			mat.shader = LxLightRefine.COMPOSITE if want else LxLightRefine.SHADER
	var need: bool = want or dfield
	if need:
		_ensure_vp()
	if _vp != null:
		var upd: SubViewport.UpdateMode = SubViewport.UPDATE_ALWAYS if need else SubViewport.UPDATE_DISABLED
		if _vp.render_target_update_mode != upd:
			_vp.render_target_update_mode = upd
	if not need:
		return
	if want and mat.shader != LxLightRefine.COMPOSITE:
		mat.shader = LxLightRefine.COMPOSITE
	var tile: Vector2i = tile_for(view)
	if tile != _tile:
		_tile = tile
		_vp.size = Vector2i(tile.x * TILES, tile.y)
		_rect.size = Vector2(_vp.size)
	var cam: Vector2 = _param(mat, &"cam_origin", Vector2.ZERO) as Vector2
	origin = cam.floor() - Vector2(MARGIN, MARGIN)
	for k: StringName in (FIELD_PARAMS if want else ZONE_PARAMS):
		var v: Variant = mat.get_shader_parameter(k)
		if not _last.has(k) or typeof(_last[k]) != typeof(v) or _last[k] != v:
			_last[k] = v
			_fmat.set_shader_parameter(k, v)
	var fm: int = 0 if want else 1
	if _last.get(&"field_mode", -1) != fm:
		_last[&"field_mode"] = fm
		_fmat.set_shader_parameter("field_mode", fm)
	var t := Vector2(tile)
	for m: ShaderMaterial in [_fmat, mat]:
		m.set_shader_parameter("field_origin", origin)
		m.set_shader_parameter("field_tile", t)
		m.set_shader_parameter("field_res", float(field_res))
	if mat.get_shader_parameter("field_tex") != _vp.get_texture():
		mat.set_shader_parameter("field_tex", _vp.get_texture())
		mat.set_shader_parameter("split_dither", dither)


func _ensure_vp() -> void:
	if _vp != null:
		return
	_fmat = ShaderMaterial.new()
	_fmat.shader = FIELD_SHADER
	_vp = SubViewport.new()
	_vp.name = "Field"
	_vp.transparent_bg = true # RGBA8 with a full alpha channel (an opaque GL target keeps only 2 bits of alpha)
	_vp.disable_3d = true
	_vp.use_hdr_2d = false
	_vp.snap_2d_transforms_to_pixel = false
	_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.size = Vector2i(STEP * TILES, STEP)
	_rect = ColorRect.new()
	_rect.color = Color.WHITE
	_rect.material = _fmat
	_rect.position = Vector2.ZERO
	_rect.size = Vector2(_vp.size)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp.add_child(_rect)
	add_child(_vp)


## One field tile (texels) for a world view: the view plus MARGIN round it and a px for the camera's fraction.
static func tile_for(view: Vector2) -> Vector2i:
	return Vector2i(_round_up(ceili((view.x + MARGIN * 2.0 + 1.0) * field_res)), _round_up(ceili((view.y + MARGIN * 2.0 + 1.0) * field_res)))


static func _round_up(n: int) -> int:
	return ((n + STEP - 1) / STEP) * STEP


static func _param(mat: ShaderMaterial, k: StringName, fb: Variant) -> Variant:
	var v: Variant = mat.get_shader_parameter(k)
	return fb if v == null else v


## The field's texture (tests: read back the tiles).
func texture() -> Texture2D:
	return _vp.get_texture() if _vp != null else null
