class_name LxActorLight
extends RefCounted
## PANTRY_WHEEL rounds 3-4 (2026-12-17, docs/fullgame/compete/work/PANTRY_WHEEL.md). Marwan at the pantry wheel: "look at
## the weird light clipping". The lighting shades each screen pixel by what the room's tile there is, so an actor
## standing with its back to a wall took the wall's dark, greyed tone above the tile line and the floor's below it, a
## hard cut across the body (Wick's ears read as a faded X on the cupboard behind him). Round 3 fixed Wick; round 4
## every foe, boss and Pip: each rendered frame LxActorMask writes every actor's drawn frame with its feet row, and the
## light shaders (darkness_composite / darkness_refine, act_floor) light each such pixel as the floor point under it at
## those feet. Look only. `-- actorlight=0` for the old look.

static var on: bool = not OS.get_cmdline_user_args().has("actorlight=0")
## Tests read what was sent last.
static var sent: bool = false
static var _mask: LxActorMask = null
## CPU time of the last apply (the mask's gathering), microseconds (perf probes).
static var last_us: int = 0


## Each rendered frame (LxDarknessLayer._process, after the interpolated positions are written): the mask over the
## view the darkness material draws (its cam_origin / view_size), then the shader's act_* uniforms.
static func apply(mat: ShaderMaterial, host: Node = null) -> void:
	if mat == null:
		return
	var t0: int = Time.get_ticks_usec()
	sent = on and host != null and is_instance_valid(host) and host.is_inside_tree() and LxLightRefine.is_refine(mat.shader)
	mat.set_shader_parameter("act_on", sent)
	if not sent:
		return
	if _mask == null or not is_instance_valid(_mask):
		_mask = LxActorMask.new()
		host.add_child(_mask)
	var cam: Variant = mat.get_shader_parameter("cam_origin")
	var vs: Variant = mat.get_shader_parameter("view_size")
	_mask.refresh(Rect2(cam as Vector2 if cam is Vector2 else Vector2.ZERO, vs as Vector2 if vs is Vector2 else Vector2(320.0, 180.0)))
	mat.set_shader_parameter("act_mask", _mask.get_texture())
	mat.set_shader_parameter("act_origin", _mask.origin)
	last_us = Time.get_ticks_usec() - t0


static func mask() -> LxActorMask:
	return _mask if (_mask != null and is_instance_valid(_mask)) else null


## Sends Wick's last drawn frame as act_* uniforms (act_on false when there is none); with_feet adds act_feet. Also used
## by layers that cut out under his exact silhouette (the pantry's overlays). Returns whether a frame was sent.
static func send(mat: ShaderMaterial, with_feet: bool = false) -> bool:
	if mat == null:
		return false
	var entry: Array = _entry()
	mat.set_shader_parameter("act_on", not entry.is_empty())
	if entry.is_empty():
		return false
	var w: Node2D = Lx.player as Node2D
	var rot: float = float(entry[5]) if entry.size() > 5 else 0.0
	var xf: Transform2D = w.get_global_transform() * Transform2D(rot, entry[4] as Vector2, 0.0, entry[3] as Vector2)
	var inv: Transform2D = xf.affine_inverse()
	var dst: Rect2 = entry[1] as Rect2
	var src: Rect2 = entry[2] as Rect2
	mat.set_shader_parameter("act_tex", entry[0])
	mat.set_shader_parameter("act_x", Vector4(inv.x.x, inv.x.y, inv.y.x, inv.y.y))
	mat.set_shader_parameter("act_o", inv.origin)
	mat.set_shader_parameter("act_dst", Vector4(dst.position.x, dst.position.y, dst.size.x, dst.size.y))
	mat.set_shader_parameter("act_src", Vector4(src.position.x, src.position.y, src.size.x, src.size.y))
	if with_feet:
		mat.set_shader_parameter("act_feet", w.global_position.y)
	return true


## Wick's body frame as he drew it last (a canvas item keeps its last draw until it redraws, so an older record is still
## what shows): [tex, dst, src, origin, scale(, rotation)] in his own space, or [].
static func _entry() -> Array:
	if not on or Lx.player == null or not is_instance_valid(Lx.player) or not (Lx.player is Node2D):
		return []
	var w: Node2D = Lx.player as Node2D
	if not w.is_visible_in_tree():
		return []
	if not w.has_meta(&"lx_rec_draws"):
		w.set_meta(&"lx_rec_draws", []) # his next draw records its frame (LxSpriteSheet._rec_draw)
		return []
	var rec: Array = w.get_meta(&"lx_rec_draws") as Array
	if rec.is_empty() or not (rec[rec.size() - 1] is Array):
		return []
	var e: Array = rec[rec.size() - 1] as Array
	if e.size() < 5 or not (e[0] is Texture2D):
		return []
	return e
