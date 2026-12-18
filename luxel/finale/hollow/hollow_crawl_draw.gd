class_name LxHollowCrawlDraw
extends RefCounted
## FINALE3 CRAWL: what the playable crawl (LxHollowCrawl) draws above the dark. Everything is lit only by Pip: Wick and
## his chain are dimmed by the light where they lie (`light_at`) and Wick gets a 1 px rim of Pip's lime on the side
## facing it; Pip lies on the floor far off, a weak light with a beat, until he reaches it; the keys show by him if he
## hasn't moved; dust kicks up where his hands plant and his body drags.

const RIM_SHADER: String = """
shader_type canvas_item;
uniform vec4 rim_col : source_color = vec4(0.64, 0.81, 0.49, 0.6);
void fragment() {
	COLOR = vec4(rim_col.rgb, texture(TEXTURE, UV).a * rim_col.a);
}
"""

static var _rim_mat: ShaderMaterial = null


static func rim_material() -> ShaderMaterial:
	if _rim_mat == null:
		var sh := Shader.new()
		sh.code = RIM_SHADER
		_rim_mat = ShaderMaterial.new()
		_rim_mat.shader = sh
	return _rim_mat


## The sheet's view for a heading (as LxSpriteSheet.draw_actor picks it).
static func dir_key(h: Vector2) -> String:
	if absf(h.y) > absf(h.x) * 1.15:
		return "front" if h.y >= 0.0 else "back"
	return "side"


## The way the sprite faces for a heading (side views mirror by x).
static func facing(h: Vector2) -> Vector2:
	return h if h.length() > 0.01 else Vector2.RIGHT


## Where Pip is: on the floor where it fell; once he reaches it, up off the floor to his face, then over his head.
static func pip_pos(cr: LxHollowCrawl) -> Vector2:
	var lie := LxHollowCrawl.PIP_SPOT
	if cr._reach_t < 0.0:
		return lie
	var k := smoothstep(0.0, LxHollowCrawl.REACH_LIFT, cr._reach_t)
	var up := smoothstep(LxHollowCrawl.REACH_RISE, LxHollowCrawl.REACH_LIT, cr._reach_t)
	var face := cr.pos + Vector2(signf(cr.heading.x + 0.001) * 6.0, lerpf(-12.0, -26.0, up))
	return lie.lerp(face, k) + Vector2(0.0, sin(cr.t * 5.0) * 1.0 * k)


static func _mod(l: float) -> Color:
	return Color(0.20, 0.17, 0.30).lerp(Color.WHITE, clampf(l, 0.0, 1.0))


## His silhouette in Pip's lime, 1 px toward Pip, drawn under him: a rim of its light on that side.
static func draw_rim(c: CanvasItem, cr: LxHollowCrawl) -> void:
	if cr.t < LxHollowCrawl.FLASH_A:
		return
	var l := cr.light_at(cr.pos + Vector2(0.0, -4.0))
	var to := pip_pos(cr) - cr.pos
	if to.length() < 0.5:
		return
	var off := Vector2(signf(to.x) if absf(to.x) > absf(to.y) * 0.4 else 0.0, signf(to.y) if absf(to.y) > absf(to.x) * 0.4 else 0.0)
	var lime := LxPalette.color("lime")
	rim_material().set_shader_parameter("rim_col", Color(lime, clampf(0.2 + 0.4 * l, 0.0, 0.55)))
	var a := cr.anim_now()
	LxHollowPose.sheet().draw_actor(c, (cr.pos + off).round(), str(a[0]), facing(cr.heading), float(a[1]))


## Wick, the chain round him (behind / in front by depth), dust, Pip and its flashes, the keys.
static func draw_scene(c: CanvasItem, cr: LxHollowCrawl, chain: LxHollowCrawlChain, dust: Array[Vector3]) -> void:
	var lit := Callable(cr, "light_at")
	if cr.t >= LxHollowCrawl.FLASH_A:
		chain.draw(c, lit, false, cr.pos.y)
		var a := cr.anim_now()
		LxHollowPose.sheet().draw_actor(c, cr.pos.round(), str(a[0]), facing(cr.heading), float(a[1]), _mod(cr.light_at(cr.pos + Vector2(0.0, -4.0))))
		chain.draw(c, lit, true, cr.pos.y)
		for d: Vector3 in dust:
			var k := clampf((cr.t - d.z) / 0.6, 0.0, 1.0)
			var p := Vector2(d.x, d.y)
			var col := Color(_mod(cr.light_at(p)) * LxPalette.color("stone"), 1.0 - k)
			for j: int in 3:
				var q := p + Vector2(float(j - 1) * (2.0 + 3.0 * k), -1.0 - float(j % 2) - 3.0 * k)
				c.draw_rect(Rect2(q.round(), Vector2.ONE), col)
	_draw_pip(c, cr)
	_draw_keys(c, cr)


## Pip: dead dark until the flash; a burst of light that runs out over the floor; out; again; then a weak light lying
## on its side on the floor, wings flat, its core beating, guttering now and then, stirring as he gets close.
static func _draw_pip(c: CanvasItem, cr: LxHollowCrawl) -> void:
	var t := cr.t
	if t < LxHollowCrawl.FLASH_A or (t >= LxHollowCrawl.FLASH_A + 0.35 and t < LxHollowCrawl.FLASH_B):
		return
	if cr._reach_t >= LxHollowCrawl.REACH_LIT + 0.4:
		return # the real Pip takes over when the room is lit
	var fred := LxHudFx.flash_reduced()
	var pl := cr.pip_light()
	var p := pip_pos(cr).round()
	var tint: Dictionary = LxFireflyState.get_tint_colors()
	var core: Color = tint["core"] as Color
	var glow: Color = tint["glow"] as Color
	var wing: Color = tint["wing"] as Color
	var lime := LxPalette.color("lime")
	# its light on the floor round it
	# its own glow: a small cross of light on the pixel grid (the shader's pool lights the floor round it)
	var g := Color(lime, 0.25 + 0.35 * pl)
	var h := p + Vector2(0, -2)
	c.draw_rect(Rect2(h + Vector2(-3, 0), Vector2(7, 1)), g)
	c.draw_rect(Rect2(h + Vector2(0, -3), Vector2(1, 7)), g)
	c.draw_rect(Rect2(h + Vector2(-1, -1), Vector2(3, 3)), Color(lime, 0.2 + 0.3 * pl))
	if not fred: # a mote of its light drifting up off it now and then
		var mt := fmod(t * 0.9, 1.0)
		var mp := p + Vector2(sin(t * 2.3) * 3.0, -4.0 - 10.0 * mt)
		c.draw_rect(Rect2(mp.round(), Vector2.ONE), Color(lime, (1.0 - mt) * pl))
	var flying := cr._reach_t >= 0.0
	if flying: # up off the floor: its own little body, wings beating
		var flap := 0.0 if fred else (1.0 if int(t * 18.0) % 2 == 0 else -1.0)
		var b := p + Vector2(0, -3)
		c.draw_rect(Rect2(b + Vector2(-4, -3 + flap), Vector2(3, 3)), LxPalette.color("void"))
		c.draw_rect(Rect2(b + Vector2(1, -3 - flap), Vector2(3, 3)), LxPalette.color("void"))
		c.draw_rect(Rect2(b + Vector2(-3, -2 + flap), Vector2(2, 1)), wing)
		c.draw_rect(Rect2(b + Vector2(2, -2 - flap), Vector2(2, 1)), wing)
		c.draw_rect(Rect2(b + Vector2(-2, -2), Vector2(5, 6)), LxPalette.color("void"))
		c.draw_rect(Rect2(b + Vector2(-1, -1), Vector2(3, 2)), glow)
		c.draw_rect(Rect2(b + Vector2(-1, 1), Vector2(3, 2)), core)
		c.draw_rect(Rect2(b + Vector2(0, 1), Vector2(1, 2)), LxPalette.color("cream"))
	else: # lying on its side: a 5 x 3 body, wings flat on the floor, its core the light
		var stir := smoothstep(0.55, 0.9, cr.progress())
		var tw := 1.0 if (not fred and stir > 0.0 and int(t * (4.0 + 10.0 * stir)) % 3 == 0) else 0.0
		c.draw_rect(Rect2(p + Vector2(-5, -3), Vector2(11, 4)), LxPalette.color("void"))
		c.draw_rect(Rect2(p + Vector2(-4, -2 - tw), Vector2(3, 1)), wing)
		c.draw_rect(Rect2(p + Vector2(2, -2), Vector2(3, 1)), wing)
		c.draw_rect(Rect2(p + Vector2(-1, -2), Vector2(3, 2)), Color(glow.lerp(core, pl), 1.0))
		c.draw_rect(Rect2(p + Vector2(0, -2), Vector2(1, 1)), Color(LxPalette.color("cream"), 0.4 + 0.6 * pl))
	# the flashes: a ring of its light running out over the floor
	for f: float in [LxHollowCrawl.FLASH_A, LxHollowCrawl.FLASH_B]:
		var k := (t - f) / 0.45
		if k < 0.0 or k > 1.0:
			continue
		var reach := (150.0 if f == LxHollowCrawl.FLASH_A else 70.0) * k
		var a := (1.0 - k) * (0.5 if fred else 1.0)
		c.draw_rect(Rect2(p + Vector2(-2, -3), Vector2(5, 3)), Color(LxPalette.color("cream"), a))
		for i: int in 28:
			var ang := float(i) / 28.0 * TAU
			var q := p + Vector2(cos(ang), sin(ang) * 0.55) * (6.0 + reach)
			c.draw_rect(Rect2(q.round(), Vector2(2, 1)), Color(LxPalette.color("lime" if i % 2 else "gold"), a))
	# it lights the room: a flare and its light running out over the whole floor
	if cr._reach_t >= LxHollowCrawl.REACH_LIT:
		var k2 := clampf((cr._reach_t - LxHollowCrawl.REACH_LIT) / 0.5, 0.0, 1.0)
		var fl := (1.0 - k2) * (0.5 if fred else 1.0)
		c.draw_rect(Rect2(p + Vector2(-2, -5), Vector2(5, 5)), Color(LxPalette.color("cream"), 0.6 * fl))
		for i: int in 24:
			var ang2 := float(i) / 24.0 * TAU
			var q2 := p + Vector2(cos(ang2), sin(ang2) * 0.6) * (8.0 + 150.0 * k2)
			c.draw_rect(Rect2(q2.round(), Vector2(2, 2)), Color(LxPalette.color("lime" if i % 2 else "gold"), 1.0 - k2))


## The move keys by him (W over A S D, or the pad's), faint, until he has crawled a little.
static func _draw_keys(c: CanvasItem, cr: LxHollowCrawl) -> void:
	var a := cr.prompt_alpha()
	if a <= 0.01 or Lx.input == null or Lx.input.is_touch():
		return
	var at := cr.pos.round() + Vector2(0, -30)
	var g := [Lx.input.get_glyph("lx_move_up"), Lx.input.get_glyph("lx_move_left"), Lx.input.get_glyph("lx_move_down"),
		Lx.input.get_glyph("lx_move_right")]
	var lit := cr.stage == "crawl"
	LxCueFx.keycap(c, at, str(g[0]), lit, a)
	LxCueFx.keycap(c, at + Vector2(-11, 11), str(g[1]), lit, a)
	LxCueFx.keycap(c, at + Vector2(0, 11), str(g[2]), lit, a)
	LxCueFx.keycap(c, at + Vector2(11, 11), str(g[3]), lit, a)


## The marks his body drags across the floor (drawn under the dark: seen only in Pip's light).
static func draw_scrapes(c: CanvasItem, pts: PackedVector2Array) -> void:
	var col := LxPalette.color("void")
	for i: int in pts.size():
		var p := pts[i]
		c.draw_rect(Rect2(p + Vector2(-2, 0), Vector2(2, 1)), Color(col, 0.55))
		c.draw_rect(Rect2(p + Vector2(1, 2), Vector2(2, 1)), Color(col, 0.45))
