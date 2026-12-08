extends Node2D
## CUT_KEEPER, the ember ending (docs/fullgame/compete/work/DRAFT_CLIFFHANGER.md option A, CUT_KEEPER.md): in the black
## after the steal the stolen light beats twice inside the Keeper (the second lights his outline from inside), then keeps
## burning, faint, under THANK YOU FOR PLAYING: the lantern isn't gone, it's inside him. demo_steal.gd owns the timing
## (stage "beat", beat_times); this draws it above the last-light dark (layer 9, world space, after the drain).
## Big enough to read at 1x on a phone: the second beat's glow is ~50 px across and his whole edge lights.

const SHADER_PATH: String = "res://luxel/core/demo_steal_ember.gdshader"
const EMBER_S: float = 0.9      # after the lamps: the stolen light dims out in his bell
const EYE_S: float = 0.6        # his eye alone in the dark
const BLACK_S: float = 1.2      # black, near-silence
const BEAT_AT: Array[float] = [0.0, 0.62] # of the beat stage: the stolen light beats twice inside him
const BURN_S: float = 1.9       # the beats and the burn, then the card (it keeps burning under it)
const AMPS: Array[float] = [0.55, 1.0] # the first beat small, the second big
const RISE_S: float = 0.06
const DECAY: float = 4.2
const BURN: float = 0.3 # what keeps burning after the second beat
const CHEST: Vector2 = Vector2(0.0, -34.0) # the ember in him, from his feet (standing)

var steal: Node = null
var _clk: float = 0.0
var _sil: Node2D = null
var _mat: ShaderMaterial = null


func setup(s: Node) -> Node:
	steal = s
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mat = ShaderMaterial.new()
	_mat.shader = load(SHADER_PATH) as Shader
	_mat.set_shader_parameter("rim_hot", LxPalette.color("rose"))
	_mat.set_shader_parameter("rim_cold", LxPalette.color("wine"))
	_mat.set_shader_parameter("core_col", LxPalette.color("apricot"))
	_sil = Node2D.new()
	_sil.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sil.material = _mat
	_sil.draw.connect(_draw_sil)
	add_child(_sil)
	return self


static func col(key: String) -> Color: return LxPalette.color(key)


func _process(dt: float) -> void:
	if steal == null or not is_instance_valid(steal):
		queue_free()
		return
	_clk += dt
	queue_redraw()
	_sil.queue_redraw()


## 0..1: the light's strength now (the beats' pulses, then the slow burn).
func intensity() -> float:
	var bt: Array = steal.get("beat_times") as Array
	if bt.is_empty():
		return 0.0
	var now: float = float(steal.get("t"))
	var v: float = 0.0
	for i: int in range(bt.size()):
		var x: float = now - float(bt[i])
		if x < 0.0:
			continue
		var p: float = x / RISE_S if x < RISE_S else exp(-(x - RISE_S) * DECAY)
		v = maxf(v, p * AMPS[mini(i, AMPS.size() - 1)])
	if bt.size() >= 2:
		var since: float = now - float(bt[1])
		var burn: float = BURN * clampf((since - 0.25) / 0.5, 0.0, 1.0)
		var breath: float = 0.0 if LxHudFx.flash_reduced() else 0.07 * sin(_clk * 2.6)
		v = maxf(v, burn + breath * clampf(since - 0.5, 0.0, 1.0))
	return clampf(v, 0.0, 1.0)


## His edge lit only on the second beat (the first is small and inside); the burn keeps a faint rim.
func _outline_amount() -> float:
	var bt: Array = steal.get("beat_times") as Array
	if bt.size() < 2:
		return 0.0
	var x: float = float(steal.get("t")) - float(bt[1])
	var p: float = x / RISE_S if x < RISE_S else exp(-(x - RISE_S) * 2.6)
	return clampf(maxf(p, 0.22 * clampf((x - 0.3) / 0.6, 0.0, 1.0)), 0.0, 1.0)


func _ember_at() -> Vector2:
	var k: Variant = steal.get("keeper")
	if k is Node2D and is_instance_valid(k):
		return ((k as Node2D).global_position + CHEST).round() # inside him, where his heart would be
	return (steal.call("orb_point") as Vector2).round()


func _draw() -> void:
	if steal == null or not is_instance_valid(steal):
		return
	var bt: Array = steal.get("beat_times") as Array
	if bt.is_empty():
		return
	var e: Vector2 = _ember_at()
	var v: float = intensity()
	var now: float = float(steal.get("t"))
	for i: int in range(bt.size()): # a ring runs out from each beat
		var x: float = now - float(bt[i])
		if x >= 0.0 and x < 0.55:
			var f: float = x / 0.55
			var rr: float = roundf(lerpf(6.0, 30.0 if i == 0 else 44.0, f))
			draw_arc(e + Vector2(0.5, 0.5), rr, 0.0, TAU, 28, col("rose" if f < 0.5 else "wine"), 1.0)
	if v <= 0.02:
		return
	var halo: float = roundf(4.0 + 22.0 * v)
	_dither_disc(e, halo, col("wine"), 0.5 + 0.5 * v)
	draw_circle(e, roundf(3.0 + 9.0 * v), col("rose"))
	draw_circle(e, roundf(2.0 + 5.0 * v), col("apricot"))
	var c: float = 1.0 + roundf(2.0 * v)
	draw_rect(Rect2(e - Vector2(c, c), Vector2(c * 2.0 + 1.0, c * 2.0 + 1.0)), col("cream" if v > 0.35 else "apricot"))


## A palette-true soft edge: every other pixel of a ring band, denser toward the middle.
func _dither_disc(c: Vector2, r: float, cl: Color, density: float) -> void:
	var ri: int = int(r)
	for y: int in range(-ri, ri + 1):
		for x: int in range(-ri, ri + 1):
			var d: float = Vector2(x, y).length()
			if d > r:
				continue
			var keep: float = density * (1.0 - d / r) * 2.0
			var th: float = 0.25 if ((x + y) & 1) == 0 else 0.75
			if keep > th:
				draw_rect(Rect2(c + Vector2(x, y), Vector2.ONE), cl)


func _draw_sil() -> void:
	var amt: float = _outline_amount()
	var k: Variant = steal.get("keeper") if (steal != null and is_instance_valid(steal)) else null
	if amt <= 0.01 or not (k is LxCurfewKeeperBrain) or not is_instance_valid(k):
		return
	var kb: LxCurfewKeeperBrain = k as LxCurfewKeeperBrain
	var sheet: LxSpriteSheet = kb._sprite_sheet
	if sheet == null:
		return
	var ds: GDScript = LxCurfewKeeperBrain.DrawScript
	var name: String = str(ds.call("_anim_name", kb))
	if kb.phase >= 2 and sheet.animations.has(name + "_p2"):
		name += "_p2"
	if not sheet.animations.has(name):
		return
	_mat.set_shader_parameter("ember", _ember_at())
	_mat.set_shader_parameter("amount", amt)
	var at: float = float(ds.call("_anim_time", kb, sheet, name))
	sheet.draw_actor(_sil, kb.position, name, Vector2.from_angle(kb.facing), at, Color.WHITE, Vector2.ONE)


## demo_steal.gd's timeline after the dark is down (g = seconds since): ember, eye, black, beat. True when it's over.
static func tick(st: Node, k: LxCurfewKeeperBrain, w: LxWick, g: float) -> bool:
	var e_black: float = EMBER_S + EYE_S
	var e_beat: float = e_black + BLACK_S
	if g < EMBER_S: # the light he took dims out in his bell
		st.set("stage", "ember")
		w.set_light_scale(lerpf(0.5, 0.1, clampf(g / EMBER_S, 0.0, 1.0)))
		st.set("_r", lerpf(30.0, 15.0, clampf(g / 0.12, 0.0, 1.0)))
		st.set("_pow", 1.0 - clampf(g / EMBER_S, 0.0, 1.0))
	elif g < e_black:
		st.set("stage", "eye")
		st.set("_pow", 0.0)
		w.set_light_scale(0.1)
	elif g < e_beat:
		if str(st.get("stage")) != "black": # unseen in the black: he stands tall, and the camera finds him
			k.set_meta(&"stage_anim", "guard") # (_p2 added by the draw)
			k.set_meta(&"stage_anim_t", 0.0)
			st.call("_focus", k.pos + CHEST, 0.0)
			LxCinematic.zoom(1.0, 0.0) # back to the game's own scale in the black: the beats read big (CUT CINEMA)
		st.set("stage", "black")
	elif g < e_beat + BURN_S:
		st.set("stage", "beat") # in the black it still beats: once small, once big (his outline lit from inside)
		var bt: Array = st.get("beat_times") as Array
		for i: int in range(BEAT_AT.size()):
			if bt.size() == i and g >= e_beat + BEAT_AT[i]:
				bt.append(float(st.get("t")))
				k.emit_sfx("keeper_drink")
				if i == 1:
					w.emit_sfx("bell_toll", k.pos, true)
					if Lx.events != null:
						Lx.events.shake_requested.emit(0.04 if LxHudFx.flash_reduced() else 0.1)
	else:
		return true
	return false


## The jaws' hit-stop: the SFX and ambience buses muted (music is already silent), then given back.
static func mute(st: Node, on: bool) -> void:
	var muted: Array = st.get("_muted") as Array
	if on:
		for bn: String in [LxAudioService.BUS_SFX, "LxAmbience"]:
			var i: int = AudioServer.get_bus_index(bn)
			if i >= 0 and not AudioServer.is_bus_mute(i):
				AudioServer.set_bus_mute(i, true)
				muted.append(i)
	else:
		for i: Variant in muted:
			AudioServer.set_bus_mute(int(i), false)
		muted.clear()
