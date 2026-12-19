extends Node
## FINALE3 KEEPFIGHT: the Keeper is never see-through (Marwan, screenshot 4: "I dont like how you can see through him
## and see the lantern at all times fix that"). Two causes, both fixed here, both finale-only:
##   1. the brood stretch's Keeper is the hunt brain, whose drawing fades him to 55 % while Wick stands behind him (a
##      hunt aid). LxSkyFinale's ReturnKeeper hides Wick from that test while it draws (sky_return.gd), so he stays solid.
##   2. after the fusion Wick's super lantern is drawn on its own layer above the night (LxSuperDraw, layer 7), so it showed
##      through his body. This node gives that draw node a mask (sky_keeper_cover.gdshader): while Wick is behind the
##      Keeper, the lantern's pixels inside the Keeper's drawn frame are not drawn: it sits at Wick's depth, like Wick.
## Wick himself is drawn under the Keeper by the y-sort; so he is never lost there, cream corner brackets (void-backed)
## mark his body box while he is behind him (draw_wick_marker).
## Read by finale3_keepfight_check: `exposed` counts frames the lantern was inside his body unmasked (must stay 0).

const SHADER: Shader = preload("res://luxel/finale/sky/sky_keeper_cover.gdshader")
const BODY_HALF_W: float = 15.0
const BODY_H: float = 62.0
const LANTERN_BOX: Vector2 = Vector2(28.0, 26.0) # the hand lantern sprite (20x16) and its glow disc round the hand

static var exposed: int = 0
static var masked: int = 0

var _mat: ShaderMaterial = null
var _target: CanvasItem = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 200 # after the actors moved this frame
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER


func _exit_tree() -> void:
	if _target != null and is_instance_valid(_target) and _target.material == _mat:
		_target.material = null
	_target = null


## Wick's feet are just north of the Keeper's and inside his body's width: the y-sort draws Wick under him.
static func wick_behind(keeper_pos: Vector2, wp: Vector2, lift: float = 0.0) -> bool:
	var dy: float = keeper_pos.y - wp.y
	return dy > 1.0 and dy < BODY_H + lift and absf(wp.x - keeper_pos.x) < BODY_HALF_W + 6.0


func _process(_dt: float) -> void:
	if OS.get_cmdline_user_args().has("cover=0"): # A/B for the before stills
		return
	var f: LxSkyFinale = LxSkyFinale.current if LxSkyFinale.running() else null
	var kit: LxSuperLantern = LxSuperLantern.current()
	var node: CanvasItem = kit.get("_draw_node") as CanvasItem if (kit != null and is_instance_valid(kit)) else null
	if node == null or not is_instance_valid(node):
		return
	if node != _target:
		if node.material != null and node.material != _mat:
			return # someone else's material: leave it (notes, Asks)
		node.material = _mat
		_target = node
	var k: LxSkyKeeper = f.keeper if (f != null and f.keeper != null and is_instance_valid(f.keeper)) else null
	var w: LxWick = f.wick() if f != null else null
	var on: bool = false
	if k != null and w != null and k.visible and f.stage in ["hurts", "sky"]:
		var behind: bool = w.global_position.y < k.pos.y # the y-sort draws Wick (and so his lantern) under him
		var inside: bool = _point(k, kit.get_hand_world(), behind)
		on = behind and inside
		if inside and not on and w.global_position.y < k.pos.y:
			exposed += 1
		elif on:
			masked += 1
	_mat.set_shader_parameter("on", on)


## Point the mask at the frame the Keeper drew last (LxSpriteSheet records it under `lx_rec_draws`); returns whether
## the hand lantern sits on an opaque pixel of his body. `set` = load the mask uniforms.
func _point(k: LxSkyKeeper, hand: Vector2, set_mask: bool) -> bool:
	if not k.has_meta(&"lx_rec_draws"):
		k.set_meta(&"lx_rec_draws", [])
		return false
	var rec: Array = k.get_meta(&"lx_rec_draws") as Array
	if rec.is_empty():
		return false
	var e: Array = rec[0] as Array # [tex, dst (-anchor, size), src, origin (local), scale]
	var tex: Texture2D = e[0] as Texture2D
	var dst: Rect2 = e[1] as Rect2
	var src: Rect2 = e[2] as Rect2
	var sc: Vector2 = e[4] as Vector2
	var org: Vector2 = k.get_global_transform() * (e[3] as Vector2)
	if set_mask:
		_mat.set_shader_parameter("mask_tex", tex)
		_mat.set_shader_parameter("src_rect", Vector4(src.position.x, src.position.y, src.size.x, src.size.y))
		_mat.set_shader_parameter("sheet_size", Vector2(tex.get_width(), tex.get_height()))
		_mat.set_shader_parameter("origin", org)
		_mat.set_shader_parameter("anchor", -dst.position)
		_mat.set_shader_parameter("flip", -1.0 if sc.x < 0.0 else 1.0)
		var box := Rect2(hand - LANTERN_BOX * 0.5, LANTERN_BOX)
		_mat.set_shader_parameter("clip", Vector4(box.position.x, box.position.y, box.size.x, box.size.y))
	var fp: Vector2 = Vector2((hand.x - org.x) * (-1.0 if sc.x < 0.0 else 1.0), hand.y - org.y) - dst.position
	return Rect2(Vector2.ZERO, src.size).has_point(fp) and _alpha_at(tex, src.position + fp.floor()) > 0.5


static var _img_cache: Dictionary = {}


static func _alpha_at(tex: Texture2D, p: Vector2) -> float:
	var key: String = LxHdArt.src_path(tex)
	if not _img_cache.has(key): # PERF 2026-12-19: the sprite cache's copy (the hunt keeps his pinned), not a 2nd read
		LxSpriteSheet.used_src(tex, Rect2(0.0, 0.0, 1.0, 1.0))
		var shared: Variant = LxSpriteSheet._img_cache.get(key)
		_img_cache[key] = shared if shared is Image else LxHdArt.image_1x(tex)
	var img: Image = _img_cache[key] as Image
	if img == null or p.x < 0 or p.y < 0 or p.x >= img.get_width() or p.y >= img.get_height():
		return 0.0
	return img.get_pixelv(Vector2i(p)).a


## Cream corner brackets round Wick's body box while he is behind the Keeper (he is never lost there).
static func draw_wick_marker(ci: CanvasItem, keeper_pos: Vector2, wp: Vector2, lift: float = 0.0) -> void:
	if not wick_behind(keeper_pos, wp, lift):
		return
	var b: Rect2 = Rect2((wp + Vector2(-7.0, -16.0)).round(), Vector2(14.0, 18.0))
	var cream: Color = LxPalette.color("cream")
	var void_c: Color = LxPalette.color("void")
	for corner: Vector2 in [b.position, Vector2(b.end.x, b.position.y), Vector2(b.position.x, b.end.y), b.end]:
		var sx: float = 1.0 if corner.x == b.position.x else -1.0
		var sy: float = 1.0 if corner.y == b.position.y else -1.0
		var p: Vector2 = corner + Vector2(0.0 if sx > 0.0 else -2.0, 0.0 if sy > 0.0 else -2.0)
		var hx := Rect2(p + Vector2(0.0 if sx > 0.0 else -2.0, 0.0), Vector2(4.0, 2.0))
		var vy := Rect2(p + Vector2(0.0, 0.0 if sy > 0.0 else -2.0), Vector2(2.0, 4.0))
		ci.draw_rect(hx.grow(1.0), void_c)
		ci.draw_rect(vy.grow(1.0), void_c)
		ci.draw_rect(hx, cream)
		ci.draw_rect(vy, cream)
