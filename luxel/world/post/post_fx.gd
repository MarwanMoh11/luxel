class_name LxPostFx
extends Node
## BIG SCREENS D1 (docs/fullgame/bigscreen/WP_D1.md): three richness extras over the split lighting (package C), each
## behind its own flag, ALL OFF BY DEFAULT (with every flag off this node writes nothing and draws nothing: the picture
## and the frame time are today's):
##   `-- glow=1`   GLOW: a soft halo round each real light (the darkness layer's own light list: the lantern, bolts,
##                 lamps, braziers, the beacon fire, foes' stolen lights), plus the brightest saturated art pixels inside
##                 that halo, screen-blended and capped (never a whole-frame bloom; Flash Reduction lowers it).
##   `-- shafts=1` SHAFTS: moonlight from windows and from doorways that open on the night, slow rays round a lit
##                 beacon's crown (LxPostShafts; per room data in luxel/world/post/shafts.json).
##   `-- grade=1`  GRADE: the place's colour grade (LxPostGrade, luxel/data/grades.json), eased on a place change.
## Glow and shafts are worked out once per world px in a small field (post_field.gdshader, own SubViewport, two tiles,
## world-aligned like the light field) and read bilinear by the composite (darkness_composite.gdshader lx_glow /
## lx_grade, patched into a copy of the composite by LxPostComposite) at screen resolution. They exist only where the composite runs: the split Bell Isle night (LxLightField).
## Child of LxLightField, so it runs after that node has put the composite on the veil and copied this frame's lights.

const FIELD_SHADER: Shader = preload("res://luxel/world/post/post_field.gdshader")
const GLOW_K: float = 0.60 ## glow strength
const GLOW_K_FR: float = 0.32 ## under Flash Reduction
const GLOW_CAP: float = 0.45
const GLOW_CAP_FR: float = 0.22
const GLOW_EMIS: float = 0.50 ## how much the brightest art inside a halo blooms
const SHAFT_K: float = 0.55
const GRADE_EASE: float = 0.6 ## s to ease from one place's grade to the next
const MARGIN: float = 3.0

static var glow: bool = _flag("glow")
static var shafts: bool = _flag("shafts")
static var grade: bool = _flag("grade")
static var active_instance: LxPostFx = null

var _layer: CanvasLayer = null
var _vp: SubViewport = null
var _rect: ColorRect = null
var _fmat: ShaderMaterial = null
var _sent: Dictionary = {}
var _pmat: ShaderMaterial = null
var _names: Array[StringName] = []
var _copied: Dictionary = {}
var _fsent: Dictionary = {}
var _ever: bool = false
var _region_key: String = ""
var _static_shafts: Array[Dictionary] = []
var _grade_from: Dictionary = {}
var _grade_to: Dictionary = {}
var _grade_t: float = 1.0
var _tile: Vector2i = Vector2i.ZERO
## Tests: what the last frame used.
var shafts_now: Array[Dictionary] = []
var grade_now: Dictionary = {}
var grade_name: String = ""
var running: bool = false


static func _flag(k: String) -> bool:
	return OS.get_cmdline_user_args().has(k + "=1")


static func any() -> bool:
	return glow or shafts or grade


## Called by LxLightField._ready (only where the split can run).
static func attach(field: Node, layer: CanvasLayer) -> void:
	if field == null or layer == null:
		return
	var n := LxPostFx.new()
	n.name = "PostFx"
	n._layer = layer
	n.process_mode = Node.PROCESS_MODE_ALWAYS
	field.add_child(n)


func _ready() -> void:
	active_instance = self
	if any() and DisplayServer.get_name() != "headless":
		_ensure_vp() # compiles the field program now, not on the first frame of play
		var pm: ShaderMaterial = _patched()
		if pm != null: # and the patched composite, in a 4x4 one-shot draw
			var r := ColorRect.new()
			r.size = Vector2(4.0, 4.0)
			r.material = pm
			_vp.add_child(r)
			get_tree().create_timer(1.0, true).timeout.connect(r.queue_free)


func _exit_tree() -> void:
	if active_instance == self:
		active_instance = null
	var mat: ShaderMaterial = _layer.get("_mat") as ShaderMaterial if (_layer != null and is_instance_valid(_layer)) else null
	var veil: CanvasItem = _layer.get("_veil") as CanvasItem if (_layer != null and is_instance_valid(_layer)) else null
	if mat != null and veil != null and veil.material != mat:
		veil.material = mat


func _process(dt: float) -> void:
	var mat: ShaderMaterial = _layer.get("_mat") as ShaderMaterial if _layer != null else null
	var veil: CanvasItem = _layer.get("_veil") as CanvasItem if _layer != null else null
	if mat == null or veil == null:
		return
	var on: bool = any() and LxLightField.composite and mat.shader == LxLightRefine.COMPOSITE and _patched() != null
	running = on
	if not on:
		if _ever:
			_off(mat, veil)
		return
	_ever = true
	var pm: ShaderMaterial = _patched()
	_copy(mat, pm)
	if veil.material != pm:
		veil.material = pm
	var region: LxRegionLoader = Lx.world as LxRegionLoader if (Lx.world != null and is_instance_valid(Lx.world) and Lx.world is LxRegionLoader) else null
	_track_region(region)
	var need_field: bool = glow or shafts
	if need_field:
		_ensure_vp()
		_field(mat, pm, region)
	elif _vp != null and _vp.render_target_update_mode != SubViewport.UPDATE_DISABLED:
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var fr: bool = LxHudFx.flash_reduced()
	_mset(pm, &"post_glow", glow)
	_mset(pm, &"post_shafts", shafts)
	_mset(pm, &"post_grade", grade)
	_mset(pm, &"glow_k", GLOW_K_FR if fr else GLOW_K)
	_mset(pm, &"glow_cap", GLOW_CAP_FR if fr else GLOW_CAP)
	_mset(pm, &"glow_emis", GLOW_EMIS * (0.5 if fr else 1.0))
	_mset(pm, &"shaft_k", SHAFT_K)
	if grade:
		_grade_t = minf(1.0, _grade_t + dt / GRADE_EASE)
		var g: Dictionary = LxPostGrade.blend(_grade_from, _grade_to, smoothstep(0.0, 1.0, _grade_t))
		grade_now = g
		_mset(pm, &"grade_shadow", g["shadow"])
		_mset(pm, &"grade_high", g["high"])
		_mset(pm, &"grade_sat", g["sat"])
		_mset(pm, &"grade_gain", g["gain"])
		_mset(pm, &"grade_gamma", g["gamma"])
		_mset(pm, &"grade_lift", g["lift"])
		_mset(pm, &"grade_k", g["k"])


## Every flag off: the veil draws with the darkness layer's own material again (today's shader, untouched).
func _off(mat: ShaderMaterial, veil: CanvasItem) -> void:
	if veil.material != mat:
		veil.material = mat
	if _vp != null and _vp.render_target_update_mode != SubViewport.UPDATE_DISABLED:
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	shafts_now.clear()


## The veil's material while a flag is on: darkness_composite.gdshader patched with the extras (LxPostComposite).
func _patched() -> ShaderMaterial:
	if _pmat == null:
		var sh: Shader = LxPostComposite.shader()
		if sh == null:
			return null
		_pmat = ShaderMaterial.new()
		_pmat.shader = sh
		for u: Dictionary in LxLightRefine.COMPOSITE.get_shader_uniform_list():
			_names.append(StringName(str(u["name"])))
	return _pmat


## The darkness layer keeps writing its own material; its values are copied over each frame (only the changed ones).
func _copy(mat: ShaderMaterial, pm: ShaderMaterial) -> void:
	for k: StringName in _names:
		var v: Variant = mat.get_shader_parameter(k)
		if not _copied.has(k) or typeof(_copied[k]) != typeof(v) or _copied[k] != v:
			_copied[k] = v
			pm.set_shader_parameter(k, v)


func _mset(mat: ShaderMaterial, k: StringName, v: Variant) -> void:
	if not _sent.has(k) or _sent[k] != v:
		_sent[k] = v
		mat.set_shader_parameter(k, v)


func _fset(k: StringName, v: Variant) -> void:
	if not _fsent.has(k) or typeof(_fsent[k]) != typeof(v) or _fsent[k] != v:
		_fsent[k] = v
		_fmat.set_shader_parameter(k, v)


## A new region (or the first frame): its fixed shafts and its grade (eased from the last place's).
func _track_region(region: LxRegionLoader) -> void:
	var key: String = "" if region == null else "%d:%s#%d" % [region.current_island_id, region.current_region_id, region.get_instance_id()]
	if key == _region_key:
		return
	var first: bool = _region_key == ""
	_region_key = key
	_static_shafts = LxPostShafts.build(region)
	var to: Dictionary = LxPostGrade.for_place(region.current_island_id, region.current_region_id) if region != null else LxPostGrade.neutral()
	grade_name = str(to.get("name", ""))
	_grade_from = LxPostGrade.neutral() if first or grade_now.is_empty() else grade_now.duplicate()
	if first:
		_grade_from = to
	_grade_to = to
	_grade_t = 1.0 if first else 0.0


func _field(mat: ShaderMaterial, pm: ShaderMaterial, region: LxRegionLoader) -> void:
	if _vp.render_target_update_mode != SubViewport.UPDATE_ALWAYS:
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var view: Vector2 = mat.get_shader_parameter("view_size") as Vector2 if mat.get_shader_parameter("view_size") is Vector2 else Vector2(320.0, 180.0)
	var cam: Vector2 = mat.get_shader_parameter("cam_origin") as Vector2 if mat.get_shader_parameter("cam_origin") is Vector2 else Vector2.ZERO
	var res: float = float(LxLightField.field_res)
	var tile: Vector2i = LxLightField.tile_for(view)
	if tile != _tile:
		_tile = tile
		_vp.size = Vector2i(tile.x * 2, tile.y)
		_rect.size = Vector2(_vp.size)
	var origin: Vector2 = cam.floor() - Vector2(MARGIN, MARGIN)
	_fset(&"post_origin", origin)
	_fset(&"post_tile", Vector2(tile))
	_fset(&"post_res", res)
	_fset(&"shader_clock", float(mat.get_shader_parameter("shader_clock")) if mat.get_shader_parameter("shader_clock") != null else 0.0)
	_fset(&"do_glow", glow)
	_fset(&"do_shafts", shafts)
	var fr: bool = LxHudFx.flash_reduced()
	if glow:
		_glow_params(mat, fr, LxPostShafts.beacon_fires(region))
	if shafts:
		_shaft_params(region, cam + view * 0.5, view * 0.5, fr)
	_mset(pm, &"post_tex", _vp.get_texture())
	_mset(pm, &"post_origin", origin)
	_mset(pm, &"post_tile", Vector2(tile))
	_mset(pm, &"post_res", res)


## Each light's glow: (weight, halo radius px). The lantern a small halo at the glass; bursts, Pip and Wick's own glow
## (the soft tint) little; lamps, braziers, bolts, the beacon fire and foes' stolen lights their full halo.
func _glow_params(mat: ShaderMaterial, fr: bool, fires: Array[PackedVector2Array]) -> void:
	var lights: PackedVector4Array = mat.get_shader_parameter("lights") as PackedVector4Array if mat.get_shader_parameter("lights") is PackedVector4Array else PackedVector4Array()
	var tints: Variant = mat.get_shader_parameter("light_tint")
	var n: int = mini(int(mat.get_shader_parameter("light_count")) if mat.get_shader_parameter("light_count") != null else 0, lights.size())
	var lan: int = int(mat.get_shader_parameter("lantern_count")) if mat.get_shader_parameter("lantern_count") != null else 0
	var gp := PackedVector2Array()
	gp.resize(24)
	var tn := PackedVector3Array()
	tn.resize(24)
	var soft: Vector3 = LxLightRefine.TINT_SOFT
	for i: int in n:
		var L: Vector4 = lights[i]
		var t: Vector3 = Vector3.ONE
		if tints is PackedVector3Array and i < (tints as PackedVector3Array).size():
			t = (tints as PackedVector3Array)[i]
		tn[i] = t
		var w: float = 0.85
		var r: float = clampf(L.z * 0.11, 3.5, 13.0)
		if i < lan:
			w = 0.55; r = clampf(L.z * 0.06, 4.0, 7.0)
		elif t.distance_to(soft) < 0.02:
			w = 0.30; r = clampf(L.z * 0.08, 3.0, 8.0)
		elif L.z > 150.0:
			r = 15.0
		for f: PackedVector2Array in fires: # a beacon's pool glows at its fire, not mid-pillar
			if Vector2(L.x, L.y).distance_to(f[1]) < 3.0:
				w = 0.0
		gp[i] = Vector2(w * (0.6 if fr else 1.0), r)
	var glights: PackedVector4Array = lights.duplicate()
	glights.resize(24)
	for f: PackedVector2Array in fires:
		if n >= 24:
			break
		glights[n] = Vector4(f[0].x, f[0].y, 100.0, 1.0)
		tn[n] = LxLightRefine.TINT_LAMP
		gp[n] = Vector2(0.9 * (0.6 if fr else 1.0), 13.0)
		n += 1
	lights = glights
	_fset(&"lights", lights)
	_fset(&"light_count", n)
	_fset(&"light_tint", tn)
	_fset(&"glow_p", gp)


func _shaft_params(region: LxRegionLoader, cc: Vector2, hv: Vector2, fr: bool) -> void:
	var all: Array[Dictionary] = _static_shafts.duplicate()
	LxPostShafts.dynamic(region, all)
	shafts_now = LxPostShafts.pick(all, cc, hv)
	var a := PackedVector4Array()
	var b := PackedVector4Array()
	var c := PackedVector4Array()
	a.resize(LxPostShafts.MAX); b.resize(LxPostShafts.MAX); c.resize(LxPostShafts.MAX)
	for i: int in shafts_now.size():
		var s: Dictionary = shafts_now[i]
		var o: Vector2 = s["o"] as Vector2
		var d: Vector2 = s["d"] as Vector2
		var col: Vector3 = s["col"] as Vector3
		a[i] = Vector4(o.x, o.y, d.x, d.y)
		b[i] = Vector4(float(s["len"]), float(s["w"]), float(s["spread"]), float(s["k"]))
		c[i] = Vector4(col.x, col.y, col.z, float(s["kind"]))
	_fset(&"shaft_a", a)
	_fset(&"shaft_b", b)
	_fset(&"shaft_c", c)
	_fset(&"shaft_count", shafts_now.size())
	_fset(&"shaft_breathe", 0.0 if fr else 1.0)


func _ensure_vp() -> void:
	if _vp != null:
		return
	_fmat = ShaderMaterial.new()
	_fmat.shader = FIELD_SHADER
	_vp = SubViewport.new()
	_vp.name = "PostField"
	_vp.transparent_bg = true # RGBA8 with a full alpha channel
	_vp.disable_3d = true
	_vp.use_hdr_2d = false
	_vp.snap_2d_transforms_to_pixel = false
	_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_vp.size = Vector2i(32, 16)
	_rect = ColorRect.new()
	_rect.color = Color.WHITE
	_rect.material = _fmat
	_rect.size = Vector2(_vp.size)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp.add_child(_rect)
	add_child(_vp)


## The field texture (tests).
func texture() -> Texture2D:
	return _vp.get_texture() if _vp != null else null
