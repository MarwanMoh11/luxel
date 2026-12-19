class_name LxPipRelease
extends Node
## Beat 10 — The Cost / Release cinematic (7.500 s = 5 bars @ 160 BPM, letterboxed via LxCinematic).
## Entrypoint: LxPipFusion.release(wick: LxWick, on_done: Callable = Callable()) -> Node.
##   0.000 - 1.000s : Letterbox in, beam clash stops, quiet spotlight focus on Wick.
##   1.000 - 2.250s : Super lantern wings dissolve; lantern drops to wrist & fades to ordinary apricot-gold.
##   2.250 - 3.375s : LxSuperLantern.disable(wick), FLAG_FUSED = false; hurt Pip tumbles out in a fragile arc.
##   3.375 - 3.900s : Wick catches Pip (WICK's `catch_pip` row via LxFists.pose).
##   3.900 - 5.250s : Pip's damaged right wing droops, his glow fades to quiet dusk/jade.
##   5.250 - 6.000s : One small living lime-cream heartbeat pulse & soft ring in Wick's cupped hands.
##   6.000 - 7.500s : Quiet pullback; hands off cleanly to on_done (SKY2 -> LxEpilogue).

const DrawScript := preload("res://luxel/finale/fusion/pip_release_draw.gd")

const TOTAL_S: float = 7.500
const T_DIM: float = 1.000
const T_DIM_RING2: float = 1.650
const T_TUMBLE: float = 2.250
const T_CATCH: float = 3.375
const T_FAINT: float = 3.900
const T_PULSE: float = 5.250
const T_PULLBACK: float = 6.000
const SKIP_HOLD_S: float = 0.60

static var _inst: LxPipRelease = null
static var _seen: bool = false

var t: float = 0.0
var stage: String = "focus"
var _wick: LxWick = null
var _on_done: Callable = Callable()
var _finished: bool = false
var _fired: Dictionary = {}
var _particles: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _mote_acc: float = 0.0
var _skip_hold: float = 0.0
var _prev_lantern_vis: bool = true
var _hid_lantern: bool = false

var _world_layer: CanvasLayer = null
var _draw_node: Node2D = null
var _skip_layer: CanvasLayer = null
var _skip_node: Node2D = null


static func play(wick: LxWick, on_done: Callable = Callable()) -> Node:
	if wick == null or not is_instance_valid(wick) or not wick.is_inside_tree():
		if on_done.is_valid():
			on_done.call()
		return null
	if running():
		if on_done.is_valid():
			var prev: Callable = _inst._on_done
			_inst._on_done = func() -> void:
				if prev.is_valid(): prev.call()
				on_done.call()
		return _inst
	var node := LxPipRelease.new()
	node.name = "LxPipRelease"
	node._wick = wick
	node._on_done = on_done
	_inst = node
	wick.get_tree().root.add_child(node)
	return node


static func running() -> bool:
	return _inst != null and is_instance_valid(_inst) and not _inst._finished


static func can_skip() -> bool:
	return _seen or LxFinale.flag(LxFinale.FLAG_DONE)


static func mark_seen(val: bool = true) -> void:
	_seen = val


static func abort() -> void:
	if _inst != null and is_instance_valid(_inst):
		_inst._abort_now()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100
	if _wick == null or not is_instance_valid(_wick):
		_finish()
		return
	LxFusionAudio.ensure(self)
	_wick.release_fire()
	_wick.facing = Vector2.RIGHT
	_wick.mercy_t = maxf(_wick.mercy_t, 12.0)
	_wick.velocity = Vector2.ZERO
	_wick.knock = Vector2.ZERO

	# Stop active beam clash cleanly while keeping super kit dormant until T_TUMBLE
	var kit: LxSuperLantern = LxSuperLantern.current()
	if kit != null:
		kit.set_beam_clash_mode(false)
		kit.sim.clear()

	if _wick.lantern != null:
		_prev_lantern_vis = _wick.lantern.visible
		_wick.lantern.reset_to_hand(_wick.global_position)
		_wick.lantern.visible = false
		_hid_lantern = true
	LxFusionPipHide.hide_for(_wick)
	_clear_foe_bars()

	LxCinematic.begin(self, Vector2.RIGHT, 0.45, true)
	_suppress_reticle()
	if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("set_cinematic_focus"):
		Lx.camera.set_cinematic_focus(_wick.global_position + Vector2(4.0, -10.0), 0.70)

	_setup_layers()


func _process(_dt: float) -> void:
	if not _finished and LxCinematic.on():
		_suppress_reticle()
		_clear_foe_bars()


func _suppress_reticle() -> void:
	if Lx.ui != null and is_instance_valid(Lx.ui):
		var cur: Variant = Lx.ui.get("_cursor_node")
		if cur is CanvasItem and is_instance_valid(cur):
			(cur as CanvasItem).visible = false


func _clear_foe_bars() -> void:
	if Lx.world is LxRegionLoader:
		for e: Variant in (Lx.world as LxRegionLoader).get_enemies():
			if e is Object and is_instance_valid(e) and (e as Object).has_meta(&"lx_hit_ms"):
				(e as Object).remove_meta(&"lx_hit_ms")


func _setup_layers() -> void:
	_world_layer = CanvasLayer.new()
	_world_layer.name = "LxPipReleaseWorld"
	_world_layer.layer = 8
	_world_layer.follow_viewport_enabled = true
	add_child(_world_layer)

	_draw_node = DrawScript.new() as Node2D
	_draw_node.name = "ReleaseDraw"
	_draw_node.set("owner_release", self)
	_world_layer.add_child(_draw_node)

	_skip_layer = CanvasLayer.new()
	_skip_layer.name = "LxPipReleaseSkip"
	_skip_layer.layer = 12
	add_child(_skip_layer)

	_skip_node = Node2D.new()
	_skip_node.name = "SkipBar"
	_skip_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_skip_node.draw.connect(_draw_skip_bar)
	_skip_layer.add_child(_skip_node)


func _draw_skip_bar() -> void:
	if not can_skip() or t < 0.35:
		return
	var a: float = 0.88 if _skip_hold > 0.02 else 0.45
	LxFusionArt.px_skip_bar(_skip_node, _skip_hold / SKIP_HOLD_S, a)


func _physics_process(dt: float) -> void:
	if _finished or LxFinalePause.on(): # FINALE3: the pause menu holds the scene (it never pauses the tree)
		return
	if _wick == null or not is_instance_valid(_wick):
		_finish()
		return
	var step: float = minf(dt, 0.05)
	t += step
	_wick.mercy_t = maxf(_wick.mercy_t, 6.0)
	_wick.facing = Vector2.RIGHT
	if Lx.input != null:
		Lx.input.set_cinematic_aim(Vector2.RIGHT)

	if _tick_skip(step):
		return

	_tick_timeline(step)
	_tick_particles(step)

	if _draw_node != null and is_instance_valid(_draw_node):
		_draw_node.queue_redraw()
	if _skip_node != null and is_instance_valid(_skip_node):
		_skip_node.queue_redraw()
	if t >= TOTAL_S:
		_finish()


func _tick_skip(dt: float) -> bool:
	if not can_skip() or t < 0.35:
		_skip_hold = 0.0
		return false
	var held: bool = LxTouchUi.skip_pressed(self) or Input.is_action_pressed("lx_interact") or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER)
	_skip_hold = _skip_hold + dt if held else maxf(0.0, _skip_hold - dt * 2.5)
	if _skip_hold >= SKIP_HOLD_S:
		_ensure_power_down()
		_finish()
		return true
	return false


func _tick_timeline(dt: float) -> void:
	var wpos: Vector2 = _wick.global_position
	var lamp_pos: Vector2 = wpos + Vector2(-8.0, -4.0)

	if t < T_DIM:
		stage = "focus"
	elif t < T_TUMBLE:
		stage = "dim"
		if _once("dim_start", true):
			LxFusionAudio.play("release_dim", wpos, false, 0.0)
			_add_ring(wpos + Vector2(4.0, -9.0), 3.0, 15.0, 0.58, LxFusionArt.C_CORAL, 1)
		if _once("dim_ring2", t >= T_DIM_RING2):
			_add_ring(wpos + Vector2(-2.0, -5.0), 2.0, 13.0, 0.55, LxFusionArt.C_CORAL, 1)
		_mote_acc += dt
		if _mote_acc >= 0.09:
			_mote_acc = 0.0
			_spawn_drift_motes(wpos + Vector2(1.0, -7.0), 2)
	elif t < T_CATCH:
		stage = "tumble"
		if _once("tumble", true):
			_ensure_power_down()
			LxFusionAudio.play("release_tumble", lamp_pos, false, 0.0)
			_spawn_shards(lamp_pos + Vector2(1.0, -2.0), 11, 14.0, 34.0, 0.65)
	elif t < T_FAINT:
		stage = "catch"
		if _once("catch", true):
			LxFists.pose(_wick, "catch_pip", TOTAL_S - T_CATCH + 0.15)
			LxFusionAudio.play("release_catch", wpos, false, 0.0)
			_add_ring(wpos + Vector2(9.0, -10.0), 2.0, 11.0, 0.45, LxFusionArt.C_LIME, 1)
	elif t < T_PULSE:
		stage = "faint"
	elif t < T_PULLBACK:
		stage = "pulse"
		if _once("pulse", true):
			LxFusionAudio.play("release_pulse", wpos + Vector2(9.0, -10.0), false, 0.0)
			_add_ring(wpos + Vector2(9.0, -10.0), 2.0, 10.0, 0.95, LxFusionArt.C_LIME, 1)
			if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
				LxDarknessLayer.active_instance.add_burst_light(wpos + Vector2(9.0, -10.0), 42.0, 0.55, 0.70)
	else:
		stage = "pullback"


func _ensure_power_down() -> void:
	if _fired.has("powered_down"):
		return
	_fired["powered_down"] = true
	if _wick != null and is_instance_valid(_wick):
		LxSuperLantern.disable(_wick)
		_wick.set_light_scale(1.0)
		if _wick.lantern != null:
			_wick.lantern.visible = false
		# Keep real companion hidden until release() completes so Pip stays cradled in Wick's hands
		LxFusionPipHide.hide_for(_wick)
	if Lx.state != null:
		Lx.state.story_flags[LxFinale.FLAG_FUSED] = false


func _tick_particles(dt: float) -> void:
	for i: int in range(_rings.size() - 1, -1, -1):
		_rings[i]["age"] = float(_rings[i]["age"]) + dt
		if float(_rings[i]["age"]) >= float(_rings[i]["life"]):
			_rings.remove_at(i)
	for i: int in range(_particles.size() - 1, -1, -1):
		var d: Dictionary = _particles[i]
		d["age"] = float(d["age"]) + dt
		var vel: Vector2 = d["vel"] as Vector2
		d["pos"] = (d["pos"] as Vector2) + vel * dt
		if bool(d.get("grav", false)):
			vel.y += 42.0 * dt
		d["vel"] = vel * pow(0.32, dt)
		if float(d["age"]) >= float(d["life"]):
			_particles.remove_at(i)


func _spawn_drift_motes(center: Vector2, count: int) -> void:
	var cols: Array[Color] = [LxFusionArt.C_LIME, LxFusionArt.C_GOLD, LxFusionArt.C_APRICOT]
	for i: int in range(count):
		_particles.append({
			"pos": center + Vector2(randf_range(-6.0, 6.0), randf_range(-4.0, 4.0)),
			"vel": Vector2(randf_range(-10.0, 10.0), randf_range(-22.0, -8.0)),
			"grav": false,
			"age": 0.0,
			"life": randf_range(0.55, 0.90),
			"sz": 1.0,
			"col": cols[i % cols.size()],
		})


func _spawn_shards(center: Vector2, count: int, min_s: float, max_s: float, life: float) -> void:
	var cols: Array[Color] = [LxFusionArt.C_LIME, LxFusionArt.C_CREAM, LxFusionArt.C_GOLD]
	for i: int in range(count):
		var ang: float = randf_range(-PI * 0.9, -PI * 0.1) + randf_range(-0.35, 0.35)
		var spd: float = randf_range(min_s, max_s)
		_particles.append({
			"pos": center,
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"grav": true,
			"age": 0.0,
			"life": life * randf_range(0.75, 1.15),
			"sz": 2.0 if i % 4 == 0 else 1.0,
			"col": cols[i % cols.size()],
		})


func _add_ring(at_pos: Vector2, r0: float, r1: float, life: float, col: Color, w: int) -> void:
	_rings.append({"pos": at_pos, "r0": r0, "r1": r1, "age": 0.0, "life": life, "col": col, "w": w})


func _once(key: String, cond: bool) -> bool:
	if not cond or _fired.has(key):
		return false
	_fired[key] = true
	return true


func _restore_lantern() -> void:
	if _hid_lantern and _wick != null and is_instance_valid(_wick) and _wick.lantern != null:
		_wick.lantern.visible = _prev_lantern_vis
	_hid_lantern = false


func _abort_now() -> void:
	_finished = true
	stage = "done"
	_ensure_power_down()
	_restore_lantern()
	if _wick != null and is_instance_valid(_wick):
		LxFusionPipHide.restore_for(_wick)
	if LxCinematic.on() and LxCinematic._inst != null and LxCinematic._inst._owner == self:
		LxCinematic.abort()
	if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("clear_cinematic_focus"):
		Lx.camera.clear_cinematic_focus(0.0)
	if _inst == self:
		_inst = null
	queue_free()


func _finish() -> void:
	if _finished:
		return
	_finished = true
	_seen = true
	stage = "done"
	_ensure_power_down()
	_restore_lantern()
	if _wick != null and is_instance_valid(_wick):
		LxFusionPipHide.restore_for(_wick)
		_wick.mercy_t = minf(_wick.mercy_t, 1.0)
	if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("clear_cinematic_focus"):
		Lx.camera.clear_cinematic_focus(0.35)
	var cb: Callable = _on_done
	_on_done = Callable()
	if _inst == self:
		_inst = null
	if cb.is_valid():
		cb.call()
	# End LxCinematic cleanly if no successor (like LxEpilogue) claimed it inside on_done
	if LxCinematic.on() and LxCinematic._inst != null and LxCinematic._inst._owner == self:
		LxCinematic.end(0.35, true, false, true)
	queue_free()


func _exit_tree() -> void:
	_restore_lantern()
	if _inst == self:
		_inst = null
