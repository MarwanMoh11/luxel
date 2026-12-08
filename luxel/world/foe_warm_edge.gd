class_name LxFoeWarmEdge
extends Node2D
## D11 LIGHTDIR-REFINE (the default look, off with `-- look=today`; docs/fullgame/compete/work/LIGHT_DIR_REFINE.md, fix 6): a foe lit by a
## real light shows it on the edge that faces that light: its outer pixels on that side in `apricot` (cream for a strong,
## close light), never gold (Wick's). The light is the strongest one on the foe's body (Wick's lantern, a lamp, a
## brazier, a burst; never its own carried light) that no wall stands in front of (LxLightRefine.clear_line). In the
## dark there is no warm edge: the steady rim (LxFoeSteadyRim) is the shape there; while the foe tells, the rose threat
## edge wins. On LxFoeLights' layer 7, drawn after the steady rims. Replaces the D4H moon rim for these foes.

const SHADER: Shader = preload("res://luxel/world/foe_warm_edge.gdshader")
const REACH: float = 1.15 ## a light reaches the edge a little past its floor pool (the edge stands up toward it)
const GAIN: float = 1.35
const MAX_A: float = 0.92
const HOT_AT: float = 0.70 ## light share where the edge starts to go cream

var _list: Array[Array] = [] ## [foe, dir, strength, hot]


func _ready() -> void:
	name = "WarmEdges"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("c_warm", LxPalette.PAL["apricot"] as Color)
	m.set_shader_parameter("c_hot", LxPalette.PAL["cream"] as Color)
	material = m


func begin() -> void:
	_list.clear()
	queue_redraw()


func add(e: LxEnemyBrain, wick_lights: PackedVector4Array, others: Array[Dictionary], threat: float) -> void:
	if threat > 0.5:
		return
	var body: Vector2 = e.global_position + Vector2(0.0, -maxf(6.0, e.body_radius))
	var best: float = 0.0
	var dir: Vector2 = Vector2.ZERO
	for L: Vector4 in wick_lights:
		var r: Array = _try(body, L, best)
		if not r.is_empty():
			best = float(r[0]); dir = r[1] as Vector2
	for c: Dictionary in others:
		if c.get("v") is Vector4:
			var r2: Array = _try(body, c["v"] as Vector4, best)
			if not r2.is_empty():
				best = float(r2[0]); dir = r2[1] as Vector2
	if best <= 0.04:
		return
	var a: float = minf(best * GAIN, MAX_A) * clampf(float(e.get_meta(&"occl_a", 1.0)), 0.0, 1.0) * LxLitIslandFoes.look_k(e, "rim")
	_list.append([e, dir, a, smoothstep(HOT_AT, 1.0, best)])


static func _try(body: Vector2, L: Vector4, best: float) -> Array:
	if L.z <= 1.0 or L.w <= 0.001:
		return []
	var lp := Vector2(L.x, L.y)
	var v: Vector2 = lp - body
	if v.length() < 6.0:
		return [] # a light on the foe itself (its own hit, its own ember): no side to face
	var s: float = LxFoeLights._lit_by(body, Vector4(L.x, L.y, L.z * REACH, L.w))
	if s <= best or not LxLightRefine.clear_line(body, LxLightRefine.emit_point(lp)):
		return []
	return [s, v.normalized()]


func _draw() -> void:
	for r: Array in _list:
		var e: LxEnemyBrain = r[0] as LxEnemyBrain
		if not is_instance_valid(e):
			continue
		var rec: Variant = (e.get_meta(&"lx_rec_draws") if e.has_meta(&"lx_rec_draws") else null)
		if not (rec is Array):
			continue
		var wdir: Vector2 = r[1] as Vector2
		var hx: Transform2D = e.get_global_transform()
		for ev: Variant in rec as Array:
			var en: Array = ev as Array
			if en.size() < 5 or not (en[0] is Texture2D):
				continue
			var tex: Texture2D = en[0] as Texture2D
			var dst: Rect2 = en[1] as Rect2
			var src: Rect2 = en[2] as Rect2
			var used: Rect2 = LxSpriteSheet.used_src(tex, src)
			if used.size.y <= 0.0:
				continue
			var xf: Transform2D = hx * Transform2D(0.0, en[4] as Vector2, 0.0, en[3] as Vector2)
			var d := Vector2(wdir.x * signf(xf.x.x if xf.x.x != 0.0 else 1.0), wdir.y * signf(xf.y.y if xf.y.y != 0.0 else 1.0))
			var x0: float = maxf(0.0, used.position.x - 1.0)
			var x1: float = minf(src.size.x, used.end.x + 1.0)
			var y0: float = maxf(0.0, used.position.y - 1.0)
			var y1: float = minf(src.size.y, used.end.y + 1.0)
			if y1 <= y0 or x1 <= x0:
				continue
			draw_set_transform_matrix(xf)
			draw_texture_rect_region(tex, Rect2(dst.position + Vector2(x0, y0), Vector2(x1 - x0, y1 - y0)),
				Rect2(src.position + Vector2(x0, y0), Vector2(x1 - x0, y1 - y0)),
				Color(d.x * 0.5 + 0.5, d.y * 0.5 + 0.5, float(r[3]), float(r[2])))
	draw_set_transform_matrix(Transform2D.IDENTITY)
