class_name LxLightFrame
extends RefCounted
## Big screens A3 (docs/fullgame/bigscreen/WP_A2.md): the lighting follows the drawn frame.
## LxDarknessLayer.sync builds the shader's light list once per sim tick, from sim positions. With render
## interpolation on (LxInterp, A1) the world is drawn between ticks, so lamp pools, wall shading and the tile masks sat
## up to a tick's motion off the drawn ground on in-between frames. Each rendered frame (the layer's _process, after
## LxInterp.apply_frame) this sets the camera origin from the drawn camera and moves every light that rides a moving
## owner (Wick's lantern and glow, a thrown lantern, Pip, a bolt, a foe's carried light, a boss's light) by how far that
## owner is drawn from where the tick saw it. Sizes, strengths, tints and every other uniform stay as the tick set them:
## the look does not change, only where the inputs sit. Off (`-- interp=0`, headless, tests) nothing here writes.
## Package C (screen-resolution lighting) can feed its light field from the same per-frame values (lights_now()).

var _mat: ShaderMaterial = null
var _lights := PackedVector4Array()
var _ex := PackedVector4Array() # darkness_refine's light_ex (where each light leaves from), empty for other shaders
var _owners: Array = [] # per light: the Node2D or bolt it rides, null = fixed
var _at := PackedVector2Array() # each owner's position when the tick built the list
var _pending: Array = [] # owners in light order while sync builds the list
var _view: Vector2 = Vector2(320.0, 180.0)
var _live: bool = false
var _now := PackedVector4Array() # the last per-frame list (tests, package C)
## `-- a3=0`: the lights and camera origin stay as the tick set them, interpolation on or not (the A/B for A3).
static var on: bool = not OS.get_cmdline_user_args().has("a3=0")


## Wick's lights (LxNightLightSources) and Pip's, tagged with what they ride. Returns how many the lantern gave (the
## shader's lantern_count, before Pip's).
func player_lights(lights: PackedVector4Array, flicker: float, is_dng: bool, demo: bool) -> int:
	_pending.clear()
	var n0: int = lights.size()
	LxNightLightSources.append_player_lights(lights, flicker, is_dng, demo)
	var lan_n: int = lights.size()
	var w: Node2D = Lx.player as Node2D if (Lx.player != null and is_instance_valid(Lx.player) and Lx.player is Node2D) else null
	var lan: Node2D = null
	if w != null and w.get("lantern") is Node2D and is_instance_valid(w.get("lantern")):
		lan = w.get("lantern") as Node2D
		if not (bool(lan.call("is_out")) if lan.has_method("is_out") else lan.get("is_held") == false):
			lan = null
	for i: int in range(n0, lan_n):
		_pending.append(lan if (lan != null and i == lan_n - 1) else w) # a thrown lantern's own pool is the last one
	if is_instance_valid(Lx.player) and is_instance_valid(Lx.companion) and Lx.companion.has_method("get_light_pool"):
		var pip: Vector4 = Lx.companion.call("get_light_pool") as Vector4
		if pip.z > 1.0 and pip.w > 0.001:
			lights.append(Vector4(pip.x, pip.y, pip.z * flicker, pip.w))
			_pending.append(Lx.companion if Lx.companion is Node2D else null)
	return lan_n


## The next light appended rides `owner` (a candidate's "o": a Node2D, a bolt, or null).
func own(owner: Variant) -> void:
	_pending.append(owner)


## After the list is sent (and LxLightRefine's light_ex): remember it and where each owner stood in this tick.
func capture(mat: ShaderMaterial, lights: PackedVector4Array, lcount: int, view: Vector2) -> void:
	_mat = mat
	_view = view
	_lights = lights.duplicate()
	_ex = PackedVector4Array()
	if mat != null and LxLightRefine.is_refine(mat.shader) and mat.get_shader_parameter("light_ex") is PackedVector4Array:
		_ex = (mat.get_shader_parameter("light_ex") as PackedVector4Array).duplicate()
	_owners.resize(lcount)
	_at.resize(lcount)
	for i: int in lcount:
		var o: Variant = _pending[i] if i < _pending.size() else null
		if o is Object and not is_instance_valid(o):
			o = null
		_owners[i] = o
		_at[i] = _sim_pos(o)
	_pending.clear()
	_live = true


## Once a rendered frame (LxDarknessLayer._process): the camera origin and the riding lights where they are drawn.
## The camera origin is the camera as drawn: camera_rig.draw_center() on the present grid (whole game px, or package
## B's 1/S: its interpolated centre, or B's `_fine_camera` offset target while interpolation is off). With interpolation
## off and no big canvas nothing is written here: the tick's value is today's picture.
func apply() -> void:
	if not _live or _mat == null or not on:
		return
	var interp: bool = LxInterp.enabled()
	if not interp and is_equal_approx(LxInterp.present_grid, 1.0):
		return
	var cam: LxCameraRig = Lx.camera
	if cam != null and is_instance_valid(cam):
		_mat.set_shader_parameter("cam_origin", LxInterp.snap(cam.draw_center() - _view * 0.5))
	if not interp:
		return
	var lights: PackedVector4Array = _lights.duplicate()
	var ex: PackedVector4Array = _ex.duplicate()
	var any: bool = false
	for i: int in _owners.size():
		var o: Variant = _owners[i]
		if o == null:
			continue
		any = true
		var d: Vector2 = _drawn_delta(o, _at[i])
		if d == Vector2.ZERO:
			continue
		var L: Vector4 = lights[i]
		lights[i] = Vector4(L.x + d.x, L.y + d.y, L.z, L.w)
		if i < ex.size() and ex[i].z > 0.0:
			var e: Vector2 = LxLightRefine.emit_point(Vector2(L.x + d.x, L.y + d.y))
			ex[i] = Vector4(e.x, e.y, ex[i].z, ex[i].w)
	_now = lights
	if any:
		_mat.set_shader_parameter("lights", lights)
		if not ex.is_empty():
			_mat.set_shader_parameter("light_ex", ex)


## The light list as last sent per frame (the tick's own list when nothing rides or interpolation is off).
func lights_now() -> PackedVector4Array:
	return _now if (_live and LxInterp.enabled() and not _now.is_empty()) else _lights


func owner_of(i: int) -> Variant:
	return _owners[i] if i >= 0 and i < _owners.size() else null


static func _sim_pos(o: Variant) -> Vector2:
	if o is Node2D:
		return (o as Node2D).global_position
	if o is Object and (o as Object).get("pos") is Vector2:
		return (o as Object).get("pos") as Vector2
	return Vector2.ZERO


## How far `o` is drawn from where the tick saw it: a node by its drawn position (LxInterp has placed it by now), a bolt
## by its last two tick positions.
static func _drawn_delta(o: Variant, at: Vector2) -> Vector2:
	if not (o is Object) or not is_instance_valid(o):
		return Vector2.ZERO
	if o is Node2D:
		var n: Node2D = o as Node2D
		return n.global_position - at if n.is_inside_tree() else Vector2.ZERO
	var ob: Object = o as Object
	var p: Variant = ob.get("pos")
	var pp: Variant = ob.get("prev_pos")
	if p is Vector2 and pp is Vector2:
		return LxInterp.blend(pp as Vector2, p as Vector2) - (p as Vector2)
	return Vector2.ZERO
