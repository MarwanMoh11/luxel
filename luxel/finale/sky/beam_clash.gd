class_name LxBeamClash
extends Node
## BEAM2 (Dec 18; Marwan approved the mock "apply in the real game perfect": docs/fullgame/opengame/work/finale3/
## beam2/mock/): the beam clash, drawn on its own layer over the arena (CanvasLayer 8, world coordinates):
##   keeper  the Curfew Keeper from his maw rows, cold inside, cloak whipping, Wick's green veins creeping (beam_keeper)
##   light   the beams light everything under them in stepped, dithered pixel light (beam_light.gdshader)
##   fx      his open hood's cold glow, his dark beam welling out of his whole mouth, the muzzle flare, Wick's green
##           beam, the clash ball, shock rings, the lantern held up by its handle, wind, dust (beam_paint, beam_scene)
##   impact  two frames of the scene in two colours on each shove, answer and final push (beam_impact.gdshader)
##   white   (CanvasLayer 11, over the letterbox) the win's white swelling out of his mouth (beam_white.gdshader)
## Every effect is anchored to its source each frame: the beams start at his mouth (wherever his lunges, drive-backs
## and shudders put it) and at the lantern over Wick's raised hands.
## The clash's input and numbers live in sky_clash.gd; this only reads them: the ball sits at the advantage, his
## surges are his shoves (he lunges, Wick is driven down), Wick's presses are the answers (he is driven back).
## The win (sky_win.gd): the green beam floods his mouth, a burst of flame shards round a ragged core, the white
## swells out of his mouth until everything is white. He does NOT come apart (Marwan, Dec 18).

const Px := preload("res://luxel/finale/sky/beam_px.gd")
const Paint := preload("res://luxel/finale/sky/beam_paint.gd")
const Scene := preload("res://luxel/finale/sky/beam_scene.gd")
const Keeper := preload("res://luxel/finale/sky/beam_keeper.gd")
const LIGHT_SH := preload("res://luxel/finale/sky/beam_light.gdshader")
const IMPACT_SH := preload("res://luxel/finale/sky/beam_impact.gdshader")
const WHITE_SH := preload("res://luxel/finale/sky/beam_white.gdshader")
const LAMP := Vector2(0, -28)  # the lantern glass's centre, over Wick's raised hands (wick.png `clash_hold`)
const CAP := Vector2(0, -6)    # the lantern's top
const GROW_S: float = 0.5      # the beams leave the mouth and the lantern and meet (then the first impact)
const IMPACT_F: float = 0.075  # one impact frame (two per impact)
const LIME := Color(163.0 / 255.0, 207.0 / 255.0, 125.0 / 255.0)
const SKY := Color(120.0 / 255.0, 169.0 / 255.0, 218.0 / 255.0)
const CREAM := Color(1.0, 244.0 / 255.0, 220.0 / 255.0)

static var _inst: LxBeamClash = null

var f: LxSkyFinale = null
var layer: CanvasLayer
var white_layer: CanvasLayer
var n_keeper: Node2D
var n_light: Node2D
var n_fx: Node2D
var n_impact: Node2D
var n_white: Node2D
var impact_age: float = 9.0
var lunge: float = 0.0
var answer: float = 0.0
var push: float = 0.0
var ring_age: float = 9.0
var crack: float = 0.0
var wick_dy: float = 0.0
var _last_lime: float = 0.0
var _last_surge_t: float = 0.0
var _last_answer: float = -9.0
var _fired: Dictionary = {}
# this frame's picture (computed in _process, drawn by the nodes)
var mouth: Vector2 = Vector2.ZERO
var lamp: Vector2 = Vector2.ZERO
var knot: Vector2 = Vector2.ZERO
var tf: float = 0.0
var ti: int = 0
var _pose: Array = ["maw_hold", 0, 0.5] # the Keeper's frame this draw (the veins follow it)
var draw_us: float = 0.0 # the keeper + fx draw's CPU cost last frame (probes read it)


## The point the beams meet for a progress p (0 at the lantern's top, 1 at his mouth). Whole pixels.
static func contact(at_mouth: Vector2, cap: Vector2, progress: float) -> Vector2:
	return cap.lerp(at_mouth, clampf(progress, 0.0, 1.0)).round()


static func ensure(fin: LxSkyFinale) -> LxBeamClash:
	if _inst != null and is_instance_valid(_inst):
		return _inst
	_inst = LxBeamClash.new()
	_inst.name = "LxBeamClash"
	_inst.f = fin
	fin.add_child(_inst)
	return _inst


static func current() -> LxBeamClash:
	return _inst if _inst != null and is_instance_valid(_inst) else null


func _ready() -> void:
	layer = _layer(8)
	n_keeper = _node(layer, _draw_keeper, null)
	n_light = _node(layer, _draw_quad.bind(0), LIGHT_SH)
	n_fx = _node(layer, _draw_fx, null)
	var bb := BackBufferCopy.new() # the impact frame reads the screen again, after the beams (not the light pass's copy)
	bb.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	layer.add_child(bb)
	n_impact = _node(layer, _draw_quad.bind(1), IMPACT_SH)
	n_impact.visible = false
	white_layer = _layer(11)
	n_white = _node(white_layer, _draw_quad.bind(2), WHITE_SH)
	n_white.visible = false
	var w: LxWick = f.wick()
	if w != null:
		w.set_meta(&"lx_clash_hold", true)


func _exit_tree() -> void:
	_let_go_of_wick()
	if f != null and is_instance_valid(f) and f.back != null and is_instance_valid(f.back):
		f.back.set("clash_push", 0.0)
	if _inst == self:
		_inst = null


func _let_go_of_wick() -> void:
	if f == null or not is_instance_valid(f):
		return
	var w: LxWick = f.wick()
	if w != null and is_instance_valid(w):
		w.remove_meta(&"lx_clash_hold")


func _layer(n: int) -> CanvasLayer:
	var l := CanvasLayer.new()
	l.layer = n
	l.follow_viewport_enabled = true
	l.set_meta(&"lx_world_scale", true) # world art (the white flood over the clash): never at the UI scale (wide look)
	add_child(l)
	return l


func _node(parent: Node, cb: Callable, sh: Shader) -> Node2D:
	var n := Node2D.new()
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	n.draw.connect(func() -> void: cb.call(n))
	if sh != null:
		var m := ShaderMaterial.new()
		m.shader = sh
		n.material = m
	parent.add_child(n)
	return n


func impact() -> void:
	impact_age = 0.0
	push = 1.0
	ring_age = 0.0


# ---- state ---------------------------------------------------------------------------------------------------------

func _process(dt: float) -> void:
	if f == null or not is_instance_valid(f):
		queue_free()
		return
	var win: LxSkyWin = LxSkyWin.current()
	if win == null and (f.stage != "clash" or f.clash == null):
		queue_free()
		return
	if win != null and win.t >= LxSkyWin.T_WHITE + 0.05:
		queue_free() # all white: sky_win's screen white holds it from here (cloak, eyes, release)
		return
	impact_age += dt
	ring_age += dt
	lunge = maxf(0.0, lunge - dt * 2.2)
	answer = maxf(0.0, answer - dt * 2.5)
	var c := f.clash
	var floor_push: float = 0.0
	if win == null:
		if c.t >= GROW_S and _once("intro"):
			impact()
		if c.surge_t < _last_surge_t - 0.5 and c.t > 1.0: # his surge landed: he lunges and shoves
			impact()
			lunge = 1.0
		if c.lime > _last_lime + 0.5 and c.t - _last_answer > 0.6 and c.t > GROW_S: # Wick's press: the answer
			impact()
			answer = 1.0
			_last_answer = c.t
		_last_surge_t = c.surge_t
		_last_lime = c.lime
		floor_push = 0.25 if c.held_prev else 0.4
		crack = move_toward(crack, clampf((c.p - 0.45) / 0.5, 0.0, 1.0) * 0.9 + 0.1 * answer, dt * 1.2)
		tf = c.t * 12.0
	else:
		if _once("final"):
			impact()
		if win.t >= LxSkyWin.T_BOOM and _once("boom"):
			impact()
		floor_push = 1.0
		crack = move_toward(crack, 1.0, dt * 2.0)
		tf = (c.t + win.t) * 12.0
	push = maxf(floor_push, push - dt * 1.4)
	ti = int(tf)
	if f.back != null and is_instance_valid(f.back):
		f.back.set("clash_push", push)
	var strain: float = _strain()
	var down: bool = win == null and (strain > 0.3 or lunge > 0.2 or (not c.held_prev and c.p < 0.5))
	wick_dy = move_toward(wick_dy, 3.0 if down else 0.0, dt * 40.0)
	_frame(win)
	var fred: bool = LxHudFx.flash_reduced()
	n_impact.visible = impact_age < IMPACT_F * (1.0 if fred else 2.0) # Reduced Flashes: one milder frame only
	n_white.visible = _white_rad(win) > 0.0
	for n: Node2D in [n_keeper, n_light, n_fx, n_impact, n_white]:
		n.queue_redraw()


func _once(key: String) -> bool:
	if _fired.has(key):
		return false
	_fired[key] = true
	return true


func _strain() -> float:
	var c := f.clash
	return clampf(c.surge_tell / c.SURGE_TELL, 0.0, 1.0) if c.surge_tell >= 0.0 else 0.0


func _shudder() -> int:
	if not LxHudFx.shake_enabled():
		return 0
	return (ti % 2) * 2 - 1


## Where everything sits this frame: his mouth (moved by his lunges, drive-backs and shudder), the lantern, the knot.
func _frame(win: LxSkyWin) -> void:
	var c := f.clash
	var w: LxWick = f.wick()
	lamp = ((w.global_position if w != null else c.wick_at) + LAMP).round()
	var kdy: float
	var kdx: int = 0
	if win == null:
		var losing: float = 1.0 if (not c.held_prev and c.p < 0.5) else 0.0
		var strain: float = _strain()
		kdy = 4.0 * strain + 6.0 * lunge + 3.0 * losing - 14.0 * smoothstep(0.45, 1.0, c.p) - 3.0 * answer
		if strain > 0.15 or lunge > 0.3:
			kdx = _shudder()
		mouth = (c.maw + Vector2(float(kdx), roundf(kdy))).round()
		knot = contact(mouth, lamp + CAP, c.p)
	else:
		var wk: float = _win_k(win)
		kdy = -10.0 - wk
		kdx = _shudder() if win.t < LxSkyWin.T_BOOM + 0.6 else 0
		mouth = (win.mouth + Vector2(float(kdx), roundf(kdy))).round()
		knot = mouth


func _win_k(win: LxSkyWin) -> float:
	return clampf(win.t / 1.0 * 3.0, 0.0, 3.0)


# ---- drawing -------------------------------------------------------------------------------------------------------

func _view() -> Rect2:
	var cen: Vector2 = Lx.camera.get_screen_center_position() if Lx.camera != null and is_instance_valid(Lx.camera) else mouth
	var h: Vector2 = LxCinematic.world_half() * 1.25 + Vector2(48, 48)
	return Rect2(cen - h, h * 2.0)


func _draw_keeper(ci: Node2D) -> void:
	var c := f.clash
	var win: LxSkyWin = LxSkyWin.current()
	var anim: String = "maw_hold"
	var fi: int = int(c.t / 0.14) % 4
	var flutter: float = 0.5
	if win != null:
		anim = "maw_burst"
		fi = 3 if win.t < LxSkyWin.T_BOOM else 2 + (ti / 2) % 2
		flutter = 1.8
	else:
		var strain: float = _strain()
		var losing: bool = not c.held_prev and c.p < 0.5
		flutter = 0.5 + (0.2 if c.held_prev else 0.0) + 0.5 * maxf(strain, lunge) + 0.8 * answer + 0.8 * smoothstep(0.6, 1.0, c.p)
		if c.p >= 0.84:
			anim = "maw_burst"
			fi = 1 + (ti / 2) % 3
		elif strain > 0.0 or lunge > 0.3 or losing:
			anim = "maw_strain"
			fi = mini(1, int(strain / 0.15)) if strain > 0.0 and strain < 0.3 else 2 + (ti / 2) % 2
	var t0: int = Time.get_ticks_usec()
	Keeper.draw(ci, f.keeper, mouth, anim, fi, tf, ti, flutter, crack)
	_pose = [anim, fi, flutter]
	draw_us = float(Time.get_ticks_usec() - t0)


func _draw_quad(ci: Node2D, kind: int) -> void:
	var m: ShaderMaterial = ci.material as ShaderMaterial
	var win: LxSkyWin = LxSkyWin.current()
	if kind == 0:
		_set_lights(m, win)
	elif kind == 1:
		m.set_shader_parameter("inv", impact_age >= IMPACT_F)
		m.set_shader_parameter("mix_k", 0.45 if LxHudFx.flash_reduced() else 1.0)
	else:
		m.set_shader_parameter("center", mouth)
		m.set_shader_parameter("rad", _white_rad(win))
	ci.draw_rect(_view(), Color.WHITE)


func _white_rad(win: LxSkyWin) -> float:
	if win == null or win.t < LxSkyWin.T_BOOM + 0.1:
		return 0.0
	var u: float = clampf((win.t - LxSkyWin.T_BOOM - 0.1) / 1.1, 0.0, 1.0)
	return (0.05 + 1.05 * u * u) * 260.0


func _set_lights(m: ShaderMaterial, win: LxSkyWin) -> void:
	var seg: Array = []
	var col: Array = []
	var rad: Array = []
	var cap: Vector2 = lamp + CAP
	if win == null:
		var c := f.clash
		var g: float = 0.8 * clampf(c.t / GROW_S, 0.0, 1.0)
		var gw: float = _gw()
		var R: float = _radius()
		seg = [Vector4(knot.x, knot.y, cap.x, cap.y), Vector4(mouth.x, mouth.y, knot.x, knot.y), Vector4(knot.x, knot.y, knot.x, knot.y)]
		var near: float = 1.0 - 0.45 * smoothstep(0.7, 1.0, c.p) # at his mouth the knot would flood his chest flat
		col = [Vector4(LIME.r, LIME.g, LIME.b, 0.8 * g * minf(1.15, gw / 8.0) * near), Vector4(SKY.r, SKY.g, SKY.b, 0.3 * g), Vector4(CREAM.r, CREAM.g, CREAM.b, 0.9 * g * near)]
		rad = [56.0, 34.0, 34.0 + R]
	else:
		var wk: float = _win_k(win)
		seg = [Vector4(mouth.x, mouth.y, cap.x, cap.y), Vector4(mouth.x, mouth.y, mouth.x, mouth.y), Vector4.ZERO]
		col = [Vector4(LIME.r, LIME.g, LIME.b, 0.8), Vector4(CREAM.r, CREAM.g, CREAM.b, 0.6 + 0.12 * wk), Vector4.ZERO]
		rad = [60.0, 40.0 + 6.0 * wk, 1.0]
	m.set_shader_parameter("seg", PackedVector4Array(seg))
	m.set_shader_parameter("col", PackedVector4Array(col))
	m.set_shader_parameter("rad", PackedFloat32Array(rad))
	m.set_shader_parameter("count", 3 if win == null else 2)


func _gw() -> float:
	var c := f.clash
	var losing: bool = not c.held_prev and c.p < 0.5
	return 8.0 + 3.0 * answer + 5.0 * smoothstep(0.75, 1.0, c.p) - (2.0 if (_strain() > 0.0 or losing) else 0.0)


func _radius() -> float:
	return 12.0 + float((ti / 2) % 2) + 4.0 * maxf(lunge, answer) + 3.0 * smoothstep(0.84, 1.0, f.clash.p)


func _draw_fx(ci: Node2D) -> void:
	var t0: int = Time.get_ticks_usec()
	_draw_fx_body(ci)
	draw_us += float(Time.get_ticks_usec() - t0)


func _draw_fx_body(ci: Node2D) -> void:
	var win: LxSkyWin = LxSkyWin.current()
	Keeper.draw_veins(ci, f.keeper, mouth, str(_pose[0]), int(_pose[1]), tf, ti, float(_pose[2]), crack)
	var m := Vector2i(mouth)
	var src := Vector2i(lamp) + Vector2i(0, 3)
	if win == null:
		var c := f.clash
		var cap: Vector2 = lamp + CAP
		var gu: float = c.t / GROW_S # the intro: each beam reaches 60% of the way, so they meet; then no limit
		var grow: float = (cap.y - mouth.y) * (0.6 * gu if gu < 1.0 else 2.0)
		var gtop: int = int(maxf(knot.y, cap.y - grow))
		var dbot: int = int(minf(knot.y, mouth.y + grow))
		var dw: float = 8.0 + 3.0 * maxf(_strain(), lunge) - 3.0 * smoothstep(0.6, 1.0, c.p)
		var lean: float = 0.4 * maxf(maxf(_strain(), lunge), 1.0 if (not c.held_prev and c.p < 0.5) else 0.0) \
			- 0.4 * answer - 0.6 * smoothstep(0.7, 1.0, c.p)
		Paint.mouth_glow(ci, m, tf, ti, 1.0)
		Paint.dark_beam(ci, m, Vector2i(int(knot.x), dbot), dw, tf, ti)
		Paint.muzzle_flare(ci, m, tf, ti)
		Paint.gold_beam(ci, src, Vector2i(int(knot.x), gtop), _gw(), tf, ti)
		if gtop <= int(knot.y) + 1:
			Paint.ball(ci, knot, _radius(), tf, ti, lean, LxHudFx.flash_reduced())
		if ring_age < 0.42:
			Paint.ring(ci, knot, 6 + int(ring_age * 72.0))
		Scene.lantern(ci, Vector2i(lamp), ti, answer)
		if push > 0.2:
			Scene.wind(ci, knot, tf, ti, push)
		_prompt(ci, c)
	else:
		var wk: float = _win_k(win)
		Paint.mouth_glow(ci, m, tf, ti, 1.0 + 0.15 * wk)
		Paint.gold_beam(ci, src, Vector2i(m.x, m.y - 2 - int(3.0 * wk)), minf(16.0, 13.0 + wk), tf, ti)
		if wk >= 1.0:
			Scene.burst(ci, mouth, tf, ti, wk)
		Scene.lantern(ci, Vector2i(lamp), ti, 1.0)
		Scene.wind(ci, mouth, tf, ti, 1.0)
	if wick_dy > 0.5:
		Scene.dust(ci, lamp - LAMP, tf, ti, 1.0)


## How to win, shown while the light is losing ground (and the first moments).
func _prompt(ci: CanvasItem, c: Object) -> void:
	var held: bool = Lx.input != null and Lx.input.is_action_active("lx_fire")
	if not (float(c.get("t")) < 3.0 or (not held and float(c.get("p")) < 0.5)):
		return
	var g: String = Lx.input.get_glyph("lx_fire") if Lx.input != null else "LMB"
	var txt: String = "HOLD " + g
	var pos: Vector2 = (lamp - LAMP + Vector2(16.0, -14.0)).round() # beside Wick, clear of the beams
	var blink: bool = LxHudFx.flash_reduced() or int(float(c.get("t")) * 3.0) % 2 == 0
	LxPixelFont.draw_panel(ci, Rect2(pos - Vector2(4, 3), Vector2(float(LxPixelFont.width(txt)) + 8.0, 11.0)), "night", "gold" if blink else "mauve", "void")
	LxPixelFont.draw_left(ci, txt, pos, LxPalette.color("gold"), 1, Color(0.0, 0.0, 0.0, 0.0))
