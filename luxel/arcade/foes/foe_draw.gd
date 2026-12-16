extends RefCounted
## Clean-room drawing for Arcade light-thieves (DEMO_STANDARDS.md sections 6-7):
## - December sheets under luxel/art/enemies/ loaded via LxSpriteSheet (cached).
## - Painted ground tells on Slot.GROUND: translucent wine fill, solid 2 px rose reach/edge (cream when locked),
##   directional rose chevrons on lanes, one travelling cream-on-rose front on rings, brief cream-and-rose strike flash.
## - Steady faint night rim (plum/sky), snapping to rose during TELL and cream on lock/commit, via foe_rim.gdshader.
## - Quiet 2-frame cream hit flash and ice freeze tint (STILL NIGHT) via foe_rim.gdshader mode 1; zero squash/stretch.
## - Gold dotted "open now" ellipse at feet when vulnerable; eye glints above dark; 1 px HP bar for 2 s after a hit;
##   grey/cream deflect sparks on guarded chips. Last Light palette only.

const RIM_SHADER := preload("res://luxel/arcade/foes/foe_rim.gdshader")
const SHEET_PATHS := {
	"collector": "res://luxel/art/enemies/snatcher.json",
	"pincushion": "res://luxel/art/enemies/thornhog.json",
	"watcher": "res://luxel/art/enemies/owl.json",
	"snuffer": "res://luxel/art/enemies/snuffer_acolyte.json",
	"grate_hound": "res://luxel/art/enemies/firedog.json",
	"grate_hound_cold": "res://luxel/art/enemies/firedog_cold.json",
}
const PAL: Dictionary = LxPalette.PAL

static var _sheets: Dictionary = {}

var host
var run
var tell_layer: Node2D
var rim_layer: Node2D
var flash_layer: Node2D
var fx_layer: Node2D
var _layers_ready := false


static func sheet(key: String) -> LxSpriteSheet:
	if _sheets.has(key):
		return _sheets[key] as LxSpriteSheet
	var path := str(SHEET_PATHS.get(key, ""))
	if path == "":
		return null
	var sh := LxSpriteSheet.load_sheet(path)
	_sheets[key] = sh
	return sh


static func warm_all() -> void:
	for k: String in SHEET_PATHS:
		sheet(k)


func setup(h, r) -> void:
	host = h
	run = r
	_layers_ready = false


func ensure_layers() -> void:
	if _layers_ready or run == null or run.view == null:
		return
	_layers_ready = true
	tell_layer = run.view.add_layer(run.view.Slot.GROUND, _paint_tells)
	rim_layer = run.view.add_layer(run.view.Slot.ABOVE, _paint_rims)
	var rim_mat := ShaderMaterial.new()
	rim_mat.shader = RIM_SHADER
	rim_mat.set_shader_parameter("mode", 0)
	rim_layer.material = rim_mat
	rim_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	flash_layer = run.view.add_layer(run.view.Slot.ABOVE, _paint_flashes)
	var flash_mat := ShaderMaterial.new()
	flash_mat.shader = RIM_SHADER
	flash_mat.set_shader_parameter("mode", 1)
	flash_layer.material = flash_mat
	flash_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fx_layer = run.view.add_layer(run.view.Slot.ABOVE, _paint_fx)


## Draws one foe's main sprite onto `ci` (`world_space` = true for flyers on Above, false for walker nodes).
func draw_body(ci: CanvasItem, e, world_space: bool) -> void:
	var sh := sheet(e.sheet_id())
	if sh == null:
		return
	var s: float = e.draw_scale() if world_space else 1.0
	var origin: Vector2 = (e.pos + Vector2(0.0, -e.hover_y)).round() if world_space else Vector2(0.0, -e.hover_y).round()
	var mod := Color.WHITE
	if e.dead:
		var u: float = clampf(1.0 - e.death_t / maxf(e.DEATH_LIFE, 0.01), 0.0, 1.0)
		mod = Color(1.0, 1.0, 1.0, u)
	sh.draw_actor(ci, origin, e.anim_name, e.facing, e.anim_t, mod, Vector2(s, s))


## Soft contact shadow under a foe (drawn on arcade_view's shade.gdshader layer).
func draw_shadow(ci: CanvasItem, e) -> void:
	if e.dead:
		return
	var s: float = e.draw_scale()
	var w := roundf(e.shadow_width() * s)
	var h := roundf(maxf(2.0, w * 0.28))
	var p: Vector2 = e.pos.round()
	if e.flyer() and e.hover_y > 1.0:
		var shrink := clampf(1.0 - e.hover_y / 44.0, 0.45, 1.0)
		w = roundf(w * shrink)
		h = roundf(maxf(2.0, h * shrink))
	ci.draw_rect(Rect2(p - Vector2(floorf(w * 0.5), floorf(h * 0.5)), Vector2(w, h)), Color.WHITE)


# ---- GROUND layer: danger tells & gold open-now feet ellipses -----------------------------------------------------

func _paint_tells(ci: Node2D) -> void:
	if host == null or host.list.is_empty():
		return
	var rect: Rect2 = run.view_rect().grow(120.0)
	var gold: Color = PAL["gold"]
	for e in host.list:
		if e.dead:
			continue
		if e.open_now and rect.has_point(e.pos):
			var s: float = e.draw_scale()
			_dotted_ellipse(ci, e.pos.round(), Vector2(e.reach() * 0.95, e.reach() * 0.36) * s, gold, e.anim_t)
		var t: Dictionary = e.tell
		var kind := str(t.get("kind", "none"))
		if kind == "none":
			continue
		if kind == "lane":
			_paint_lane(ci, t)
		elif kind == "ring":
			_paint_ring(ci, t)


func _paint_lane(ci: Node2D, t: Dictionary) -> void:
	var a: Vector2 = t["a"]
	var b: Vector2 = t["b"]
	var half_w: float = float(t["w"]) * 0.5
	var prog: float = clampf(float(t.get("prog", 0.0)), 0.0, 1.0)
	var locked: bool = bool(t.get("locked", false))
	var strike: float = float(t.get("strike", 0.0))
	var dir := b - a
	var length := dir.length()
	if length < 4.0:
		return
	var fwd := dir / length
	var side := fwd.orthogonal()
	var cut := minf(4.0, half_w * 0.5)
	var poly := PackedVector2Array([
		(a + side * half_w).round(),
		(b - fwd * cut + side * half_w).round(),
		(b + fwd * cut).round(),
		(b - fwd * cut - side * half_w).round(),
		(a - side * half_w).round(),
	])
	var wine: Color = PAL["wine"]
	var rose: Color = PAL["rose"]
	var cream: Color = PAL["cream"]
	var fill_a := 0.42 * strike if strike > 0.0 else (0.30 if locked else lerpf(0.16, 0.24, prog))
	ci.draw_colored_polygon(poly, Color(wine, fill_a))
	if strike <= 0.0 and prog > 0.05:
		var g_end := a + fwd * (length * prog)
		var gpoly := PackedVector2Array([
			(a + side * (half_w - 1.0)).round(),
			(g_end + side * (half_w - 1.0)).round(),
			(g_end - side * (half_w - 1.0)).round(),
			(a - side * (half_w - 1.0)).round(),
		])
		ci.draw_colored_polygon(gpoly, Color(wine, 0.20))
		ci.draw_line((g_end + side * (half_w - 1.0)).round(), (g_end - side * (half_w - 1.0)).round(),
			Color(cream if locked else rose, 0.85), 1.0)
	# Directional chevrons along the lane so motion reads immediately
	if strike <= 0.0:
		var chev_col := Color(cream if locked else rose, 0.72)
		var step_px := 20.0
		var shift := fmod(prog * 32.0, step_px)
		var d := 10.0 + shift
		while d < length - 8.0:
			var tip := a + fwd * d
			var lpt := tip - fwd * 4.0 + side * minf(half_w - 2.0, 5.0)
			var rpt := tip - fwd * 4.0 - side * minf(half_w - 2.0, 5.0)
			ci.draw_line(lpt.round(), tip.round(), chev_col, 1.0)
			ci.draw_line(rpt.round(), tip.round(), chev_col, 1.0)
			d += step_px
	var edge := poly.duplicate()
	edge.append(poly[0])
	var edge_col := Color(cream, strike) if strike > 0.0 else (cream if locked else rose)
	ci.draw_polyline(edge, edge_col, 1.0)


func _paint_ring(ci: Node2D, t: Dictionary) -> void:
	var c: Vector2 = (t["c"] as Vector2).round()
	var r: float = roundf(float(t["r"]))
	if r < 3.0:
		return
	var prog: float = clampf(float(t.get("prog", 0.0)), 0.0, 1.0)
	var locked: bool = bool(t.get("locked", false))
	var strike: float = float(t.get("strike", 0.0))
	var wine: Color = PAL["wine"]
	var rose: Color = PAL["rose"]
	var cream: Color = PAL["cream"]
	var void_c: Color = PAL["void"]
	var fill_a := 0.38 * strike if strike > 0.0 else (0.26 if locked else lerpf(0.14, 0.20, prog))
	ci.draw_circle(c, r - 1.0, Color(wine, fill_a))
	# Full reach outline from first frame (D10 TELLS2): dark outer row + solid 2 px rose/cream reach
	ci.draw_arc(c, r + 1.0, 0.0, TAU, 36, Color(void_c, 0.75), 1.0)
	var reach_col := Color(cream, strike) if strike > 0.0 else (cream if locked else rose)
	ci.draw_arc(c, r, 0.0, TAU, 36, reach_col, 2.0)
	# One bright inner front travelling out to meet the reach on strike
	if strike <= 0.0 and prog < 0.96:
		var gr := roundf(lerpf(3.0, r - 2.0, prog))
		if gr >= 3.0 and gr <= r - 3.0:
			ci.draw_arc(c, gr, 0.0, TAU, 28, Color(cream, 0.72), 1.0)
			ci.draw_arc(c, gr - 1.0, 0.0, TAU, 28, Color(rose, 0.45), 1.0)


# ---- ABOVE layers: steady rims, quiet hit flash / freeze, glints & bars -------------------------------------------

func _paint_rims(ci: Node2D) -> void:
	if host == null or host.list.is_empty():
		return
	var rect: Rect2 = run.view_rect().grow(40.0)
	for e in host.list:
		if e.dead or not rect.has_point(e.pos):
			continue
		var sh := sheet(e.sheet_id())
		if sh == null:
			continue
		var rim: Color = e.rim_color()
		if rim.a <= 0.01:
			continue
		var s: float = e.draw_scale()
		sh.draw_actor(ci, (e.pos + Vector2(0.0, -e.hover_y)).round(), e.anim_name, e.facing, e.anim_t, rim, Vector2(s, s))


func _paint_flashes(ci: Node2D) -> void:
	if host == null or host.list.is_empty():
		return
	var rect: Rect2 = run.view_rect().grow(40.0)
	var cream: Color = PAL["cream"]
	var ice: Color = PAL["ice"]
	for e in host.list:
		if e.dead or not rect.has_point(e.pos):
			continue
		var col := Color(0, 0, 0, 0)
		if e.flash_t > 0.0:
			col = Color(cream, 0.85)
		elif e.hit_stop > 0.15:
			col = Color(ice, 0.55)
		if col.a <= 0.01:
			continue
		var sh := sheet(e.sheet_id())
		if sh == null:
			continue
		var s: float = e.draw_scale()
		sh.draw_actor(ci, (e.pos + Vector2(0.0, -e.hover_y)).round(), e.anim_name, e.facing, e.anim_t, col, Vector2(s, s))


func _paint_fx(ci: Node2D) -> void:
	if host == null:
		return
	var rect: Rect2 = run.view_rect().grow(32.0)
	var void_c: Color = PAL["void"]
	var coral: Color = PAL["coral"]
	var dusk: Color = PAL["dusk"]
	var stone: Color = PAL["stone"]
	var cream: Color = PAL["cream"]
	for e in host.list:
		if e.dead or not rect.has_point(e.pos):
			continue
		var s: float = e.draw_scale()
		# Kind-specific subtle world cues (e.g. Collector's stolen treasure glint, Grate Hound embers)
		e.draw_extra(ci)
		# Guarded deflect spark (dull grey/cream cross, never zero feedback)
		if e.deflect_t > 0.0:
			var dp: Vector2 = e.deflect_at.round()
			ci.draw_rect(Rect2(dp - Vector2(3.0, 1.0), Vector2(6.0, 2.0)), stone) # 2 px arms: the sprites' weight
			ci.draw_rect(Rect2(dp - Vector2(1.0, 3.0), Vector2(2.0, 6.0)), stone)
			ci.draw_rect(Rect2(dp - Vector2.ONE, Vector2(2.0, 2.0)), cream)
		# 1 px HP bar for 2 s after a hit (non-bosses; bosses have the HUD bar)
		if e.hp_bar_t > 0.0 and not bool(e.get_meta("lx_boss", false)) and e.hp < e.max_hp:
			var bw := roundf(clampf(e.reach() * 1.6 * s, 10.0, 22.0))
			var fill := roundf(bw * clampf(float(e.hp) / maxf(float(e.max_hp), 1.0), 0.0, 1.0))
			var top: Vector2 = (e.centre() - Vector2(floorf(bw * 0.5), e.reach() * s + 7.0)).round()
			ci.draw_rect(Rect2(top - Vector2.ONE, Vector2(bw + 2.0, 3.0)), Color(void_c, 0.75))
			ci.draw_rect(Rect2(top, Vector2(bw, 1.0)), dusk)
			if fill > 0.0:
				ci.draw_rect(Rect2(top, Vector2(fill, 1.0)), coral)
	# Death puffs on remnants
	for r in host.remnants:
		if not rect.has_point(r.pos):
			continue
		var u: float = clampf(r.death_t / maxf(r.DEATH_LIFE, 0.01), 0.0, 1.0)
		var spread := 3.0 + u * 10.0
		var c: Vector2 = r.centre().round()
		var col: Color = PAL["mauve"] if u > 0.5 else PAL["apricot"]
		for q in 4:
			var d := Vector2.from_angle(TAU * float(q) / 4.0 + u * 1.2)
			ci.draw_rect(Rect2((c + d * spread).round() - Vector2.ONE, Vector2(2.0, 2.0)), col) # 2x2 chips


static func _dotted_ellipse(ci: CanvasItem, at: Vector2, r: Vector2, c: Color, t: float) -> void:
	var dots := clampi(int((r.x + r.y) * 0.75), 10, 22)
	var spin := t * 1.2
	for k in dots:
		if k % 2 == 0:
			var a := spin + TAU * float(k) / float(dots)
			var p := (at + Vector2(cos(a) * r.x, sin(a) * r.y)).round()
			ci.draw_rect(Rect2(p, Vector2.ONE), c)
