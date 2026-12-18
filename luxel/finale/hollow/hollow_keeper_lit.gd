class_name LxHollowKeeperLit
extends CanvasLayer
## FINALE2 HOLLOWFIX (coordinator's review, item 1): in the pull the Keeper is dark navy on a dark night, so the chain
## ran into nothing and the eating didn't read. The lantern is the last light: this draws him as it shows him, over the
## steal's last-light dark (same layer 9, added after it under the steal so it sorts above):
##   - his `eat` frame again, his own art where the lantern's pool reaches him (warmed toward the flame), nothing past
##     the pool's edge (the night stays dim: Marwan's rule, pools of light, never a brighter scene);
##   - a warm 1 px edge on the side of his silhouette that faces the light and a faint cold edge round the rest, so his
##     shape holds against the night (only his outer silhouette: no tar is traced);
##   - the bell mouth catching the light as the lantern nears it (warm inside the maw), the light inside him after it
##     goes in, and his eye: a cold slit with a glint.
## Drawing only. The pull (hollow_pull.gd) owns the timeline; this reads it each frame.

const SHADER: Shader = preload("res://luxel/finale/hollow/hollow_keeper_lit.gdshader")
## His eye in the `eat` side frames (teal pixels on tools/epic/creatures/curfew_keeper.py's sheet, from the feet,
## facing right), frames 0-5.
const EYE: Array[Vector2] = [Vector2(11, -54), Vector2(14, -52), Vector2(18, -51), Vector2(18, -50), Vector2(18, -51),
	Vector2(12, -54)]

var pull: Node = null
var _body: Node2D
var _fx: Node2D
var _eye: Node2D
var _mat: ShaderMaterial


static func attach(p: Node, steal: Node) -> LxHollowKeeperLit:
	var l := LxHollowKeeperLit.new()
	l.pull = p
	l.layer = 9
	l.follow_viewport_enabled = true
	# A child of the steal, after its own layer-9 children: same layer, later index, drawn above its last light.
	var host: Node = steal if (steal != null and is_instance_valid(steal)) else p
	host.add_child(l)
	return l


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("rim_lit", _rgb("apricot"))
	_mat.set_shader_parameter("rim_cold", _rgb("mauve"))
	_body = Node2D.new()
	_body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_body.material = _mat
	_body.set_meta(&"lx_rec_draws", []) # FINALE3: the eye redraws a patch of this frame (keeper_eye.gd)
	add_child(_body)
	_body.draw.connect(_draw_body)
	_eye = Node2D.new()
	_eye.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_eye)
	_eye.draw.connect(_draw_eye)
	_fx = Node2D.new()
	_fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_fx)
	_fx.draw.connect(_draw_fx)


static func _rgb(key: String) -> Vector3:
	var c := LxPalette.color(key)
	return Vector3(c.r, c.g, c.b)


func _keeper() -> LxCurfewKeeperBrain:
	if pull == null or not is_instance_valid(pull):
		return null
	return pull.call("_keeper") as LxCurfewKeeperBrain


func _process(_dt: float) -> void:
	if pull == null or not is_instance_valid(pull):
		queue_free()
		return
	var on := _on()
	_body.visible = on
	_fx.visible = on
	_eye.visible = on
	if not on:
		return
	var vp := get_viewport()
	var steal: Variant = pull.get("steal")
	var lp: Vector2 = pull.call("_lantern_pos") as Vector2
	var r: float = 100.0
	if steal is Node and is_instance_valid(steal):
		lp = (steal as Node).get("_light") as Vector2
		r = float((steal as Node).get("_r"))
	var xf := vp.get_canvas_transform()
	var zs := xf.get_scale().x
	_mat.set_shader_parameter("light", xf * lp)
	_mat.set_shader_parameter("radius", maxf(r, 70.0) * 1.08 * zs)
	_mat.set_shader_parameter("px", maxf(1.0, zs))
	_mat.set_shader_parameter("org", xf.origin)
	_mat.set_shader_parameter("flip", -1.0 if float(pull.get("_fx")) > 0.0 else 1.0)
	_mat.set_shader_parameter("strength", _strength())
	_body.queue_redraw()
	_fx.queue_redraw()
	_eye.queue_redraw()


## Shown from the gape until he reels back after the snap (the shaft is drawn whole on the pull's own layer).
func _on() -> bool:
	var t: float = float(pull.get("t"))
	return _keeper() != null and t < float(LxHollowPull.SHAFT_AT)


func _strength() -> float:
	var t: float = float(pull.get("t"))
	return clampf(t / 0.2, 0.0, 1.0) * (1.0 - smoothstep(LxHollowPull.SNAP_AT + 0.1, LxHollowPull.SHAFT_AT, t))


func _draw_body() -> void:
	var k := _keeper()
	if k == null or k._sprite_sheet == null:
		return
	var name := "eat"
	if k.has_meta(&"stage_anim"):
		name = str(k.get_meta(&"stage_anim"))
	if k.phase >= 2 and k._sprite_sheet.animations.has(name + "_p2"):
		name += "_p2"
	var at := float(k.get_meta(&"stage_anim_t", 0.05))
	k._sprite_sheet.draw_actor(_body, k.position, name, Vector2.from_angle(k.facing), at, Color.WHITE)


func _c(key: String, a: float = 1.0) -> Color:
	return Color(LxPalette.color(key), a)


func _rect(p: Vector2, s: Vector2, key: String, a: float = 1.0) -> void:
	_fx.draw_rect(Rect2(p.round(), s), _c(key, a))


## FINALE3: the maw warming as the lantern nears it (stepped pixel glow, no smooth circles; the lantern itself and its
## swallow are LxHollowEat's, above him). The light inside him after it goes in is the sheet's own (frames 6-11).
func _draw_fx() -> void:
	var k := _keeper()
	if k == null:
		return
	var t: float = float(pull.get("t"))
	var s := _strength()
	var fr: int = int(pull.call("_eat_frame"))
	if t >= LxHollowPull.LIP_AT or fr < 1:
		return
	var m: Vector2 = (pull.call("_maw") as Vector2).floor()
	var lp: Vector2 = pull.call("_lantern_pos") as Vector2
	var near := 1.0 - clampf((lp.distance_to(m) - 8.0) / 70.0, 0.0, 1.0)
	var a := (0.2 + 0.6 * near) * s
	for ring: int in 3: # inside the opening only (its ellipse 7 x 9, stepped)
		var rx := 6.0 - 2.0 * float(ring)
		var ry := 8.0 - 2.5 * float(ring)
		var key := ["wine", "coral", "apricot"][ring] as String
		_fx.draw_rect(Rect2(m - Vector2(rx, ry * 0.6).floor(), (Vector2(rx, ry * 0.6) * 2.0).floor()), _c(key, a * (0.3 + 0.2 * float(ring))))
		_fx.draw_rect(Rect2(m - Vector2(rx * 0.6, ry).floor(), (Vector2(rx * 0.6, ry) * 2.0).floor()), _c(key, a * (0.3 + 0.2 * float(ring))))


## FINALE3: his eye in the eat. Not on his hood any more (the old cold slit sat on the cowl, over his crown): it lives
## in the dark of the open bell, looking out of the maw at the light it is drinking, dimmed while the lantern burns
## inside, then leaking through the seam of the shut jaws while the light sinks down him (keeper_eye.gd).
func _draw_eye() -> void:
	var k := _keeper()
	if k == null or not _body.has_meta(&"lx_rec_draws"):
		return
	var rec: Array = _body.get_meta(&"lx_rec_draws") as Array
	if rec.is_empty():
		return
	var t: float = float(pull.get("t"))
	var fr: int = int(pull.call("_eat_frame"))
	var anchor := Vector2(56, 92)
	var m: Vector2 = LxHollowPull._Steal.EAT_MAW[clampi(fr, 0, LxHollowPull._Steal.EAT_MAW.size() - 1)]
	var eye := anchor + m + (Vector2(-3, -1) if fr <= 4 else Vector2(0, 1))
	var st := _strength() * LxKeeperEye.pulse(t, 3)
	var fl := 0.0
	if fr == 4:
		st *= 0.25 # the lantern's own light fills the maw
	elif fr >= 5:
		fl = 0.6
	elif t < 0.5:
		fl = 1.0 - t / 0.5 # the gape: it fixes on the light
	LxKeeperEye.draw(_eye, Transform2D.IDENTITY, rec[0] as Array, eye, st, fl, k.phase >= 2, t, 8.0)
