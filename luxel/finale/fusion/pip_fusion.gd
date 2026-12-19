class_name LxPipFusion
extends Node
## Beat 7 Pip-into-Lantern fusion cinematic (10.500 s = 7 bars @ 160 BPM, letterboxed via LxCinematic)
## + Beat 10 Release / The Cost entrypoint (`LxPipFusion.release`).
## Published API & SCORE2 timing grid: docs/fullgame/opengame/notes/FINALE2_FUSION.md.
##
## Beat 7 timeline (matches flight.html 32.6-44.8 s with breathing room, hold-to-skip after first viewing):
##   0.000 - 1.500s : Pip's choice — flame gutters coral-red, Pip flashes twice (0.45s, 1.05s), lantern answers
##   1.500 - 3.000s : Crossfade into 320x180 close-up; top brass shutters slide open (1.875s); Pip enters
##   3.000 - 5.625s : Shutters close (3.00s); the heat throws Pip back twice (3.50s, 4.65s)
##   5.625 - 7.500s : Pip folds his wings round the flame (5.625s); synced pulses match (6.00s, 6.75s); vacuum (7.20s)
##   7.500 - 9.000s : Rebirth flash (7.50s, wings become part of lantern, FLAG_FUSED=true); close-up pulls back (8.40s)
##   9.000 - 10.500s: Massive world-space burst scatters the brood (9.00s -> on_burst); hearts refill (9.45s); on_done.

const DrawScript := preload("res://luxel/finale/fusion/pip_fusion_draw.gd")
const CloseupScript := preload("res://luxel/finale/fusion/pip_fusion_closeup.gd")

const TOTAL_S: float = 10.500
const T_GUTTER: float = 0.000
const T_FLASH1: float = 0.450
const T_FLASH2: float = 1.050
const T_CLOSEUP_IN: float = 1.500
const T_SHUTTERS_OPEN: float = 1.875
const T_SHUTTERS_CLOSE: float = 3.000
const T_HEAT1: float = 3.500
const T_HEAT2: float = 4.650
const T_FOLD: float = 5.625
const T_PULSE1: float = 6.000
const T_PULSE2: float = 6.750
const T_HB1: float = T_PULSE1
const T_HB2: float = T_PULSE2
const T_VACUUM: float = 7.200
const T_REBIRTH: float = 7.500
const T_CLOSEUP_OUT: float = 8.400
const T_BURST: float = 9.000
const T_HEAL: float = 9.450
const T_END_CINE: float = 10.100
const RELEASE_TOTAL_S: float = LxPipRelease.TOTAL_S
const SKIP_HOLD_S: float = 0.60

static var _inst: LxPipFusion = null
static var _seen_fusion: bool = false

var t: float = 0.0
var stage: String = "choice"
var _wick: LxWick = null
var _on_done: Callable = Callable()
var _on_burst: Callable = Callable()
var _finished: bool = false

var _pip_start: Vector2 = Vector2.ZERO
var _pip_hover: Vector2 = Vector2.ZERO
var _pip_pos: Vector2 = Vector2.ZERO
var _particles: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _fired: Dictionary = {}
var _hid_tells: Array[CanvasItem] = []
var _flash_a: float = 0.0
var _skip_hold: float = 0.0

var _world_layer: CanvasLayer = null
var _draw_node: Node2D = null
var _closeup_layer: CanvasLayer = null
var _closeup_node: Node2D = null
var _skip_layer: CanvasLayer = null
var _skip_node: Node2D = null


static func play(wick: LxWick, on_done: Callable = Callable(), on_burst: Callable = Callable()) -> Node:
	if wick == null or not is_instance_valid(wick) or not wick.is_inside_tree():
		if on_burst.is_valid():
			on_burst.call()
		if on_done.is_valid():
			on_done.call()
		return null
	if fusion_running():
		if on_burst.is_valid():
			if _inst._fired.has("burst_cb"):
				on_burst.call()
			else:
				var prev_b: Callable = _inst._on_burst
				_inst._on_burst = func() -> void:
					if prev_b.is_valid(): prev_b.call()
					on_burst.call()
		if on_done.is_valid():
			var prev_d: Callable = _inst._on_done
			_inst._on_done = func() -> void:
				if prev_d.is_valid(): prev_d.call()
				on_done.call()
		return _inst
	var node := LxPipFusion.new()
	node.name = "LxPipFusion"
	node._wick = wick
	node._on_done = on_done
	node._on_burst = on_burst
	_inst = node
	wick.get_tree().root.add_child(node)
	return node


static func release(wick: LxWick, on_done: Callable = Callable()) -> Node:
	return LxPipRelease.play(wick, on_done)


static func fusion_running() -> bool:
	return _inst != null and is_instance_valid(_inst) and not _inst._finished


static func release_running() -> bool:
	return LxPipRelease.running()


static func running() -> bool:
	return fusion_running() or release_running()


static func can_skip_fusion() -> bool:
	return _seen_fusion or LxFinale.flag(LxFinale.FLAG_DONE)


static func mark_fusion_seen(val: bool = true) -> void:
	_seen_fusion = val


static func can_skip_release() -> bool:
	return LxPipRelease.can_skip()


static func mark_release_seen(val: bool = true) -> void:
	LxPipRelease.mark_seen(val)


static func abort() -> void:
	if _inst != null and is_instance_valid(_inst):
		_inst._abort_now()
	LxPipRelease.abort()


func get_hand_world() -> Vector2:
	if _wick == null or not is_instance_valid(_wick):
		return Vector2.ZERO
	return _wick.global_position + Vector2(6.0, -7.0)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100
	if _wick == null or not is_instance_valid(_wick):
		_finish()
		return
	LxFusionAudio.ensure(self)
	_wick.release_fire()
	_wick.facing = Vector2.RIGHT
	_wick.mercy_t = maxf(_wick.mercy_t, 14.0)
	_wick.velocity = Vector2.ZERO
	_wick.knock = Vector2.ZERO
	if _wick.lantern != null:
		_wick.lantern.reset_to_hand(_wick.global_position)
	LxFusionPipHide.hide_for(_wick)
	_hide_stale_tells()
	_clear_foe_bars()

	LxCinematic.begin(self, Vector2.RIGHT, 0.35, true)
	_suppress_reticle()
	if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("set_cinematic_focus"):
		Lx.camera.set_cinematic_focus(_wick.global_position + Vector2(8.0, -10.0), 0.65)

	_pip_start = _wick.global_position + Vector2(36.0, -24.0)
	_pip_hover = _wick.global_position + Vector2(20.0, -13.0)
	_pip_pos = _pip_start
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


func _hide_stale_tells() -> void:
	LxTellFx._buf.clear()
	for ov: Variant in [LxTellOverlay._inst, LxTellOverlay._ground]:
		if ov is CanvasItem and is_instance_valid(ov) and (ov as CanvasItem).visible:
			(ov as CanvasItem).visible = false
			_hid_tells.append(ov as CanvasItem)


func _restore_tells() -> void:
	for ov: CanvasItem in _hid_tells:
		if is_instance_valid(ov):
			ov.visible = true
	_hid_tells.clear()


func _setup_layers() -> void:
	_world_layer = CanvasLayer.new()
	_world_layer.name = "LxPipFusionWorld"
	_world_layer.layer = 8
	_world_layer.follow_viewport_enabled = true
	add_child(_world_layer)

	_draw_node = DrawScript.new() as Node2D
	_draw_node.name = "FusionDraw"
	_draw_node.set("owner_fusion", self)
	_world_layer.add_child(_draw_node)

	# Screen-space 320x180 close-up layer (layer 10 inserted right BEFORE Lx.ui so it covers
	# every world/particle layer 0..9 while sitting cleanly UNDER the letterbox bars!)
	_closeup_layer = CanvasLayer.new()
	_closeup_layer.name = "LxPipFusionCloseup"
	_closeup_layer.layer = 10
	_closeup_layer.set_meta(&"lx_world_scale", true) # a picture: magnified with the world, never at the UI scale (wide look)
	var ui_node: Node = Lx.ui if (Lx.ui != null and is_instance_valid(Lx.ui) and Lx.ui.get_parent() != null) else null
	if ui_node != null:
		ui_node.get_parent().add_child(_closeup_layer)
		ui_node.get_parent().move_child(_closeup_layer, ui_node.get_index())
	else:
		_closeup_layer.layer = 9
		add_child(_closeup_layer)

	_closeup_node = CloseupScript.new() as Node2D
	_closeup_node.name = "CloseupDraw"
	_closeup_node.set("owner_fusion", self)
	_closeup_layer.add_child(_closeup_node)

	# Hold-to-skip bar above the bottom letterbox bar (only drawn on replays)
	_skip_layer = CanvasLayer.new()
	_skip_layer.name = "LxPipFusionSkip"
	_skip_layer.layer = 12
	add_child(_skip_layer)

	_skip_node = Node2D.new()
	_skip_node.name = "SkipBar"
	_skip_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_skip_node.draw.connect(_draw_skip_bar)
	_skip_layer.add_child(_skip_node)


func _draw_skip_bar() -> void:
	if not can_skip_fusion() or t < 0.35:
		return
	var a: float = 0.90 if _skip_hold > 0.02 else 0.48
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
	_tick_flash(step)

	if _draw_node != null and is_instance_valid(_draw_node):
		_draw_node.queue_redraw()
	if _closeup_node != null and is_instance_valid(_closeup_node):
		_closeup_node.queue_redraw()
	if _skip_node != null and is_instance_valid(_skip_node):
		_skip_node.queue_redraw()
	if t >= TOTAL_S:
		_finish()


func _tick_skip(dt: float) -> bool:
	if not can_skip_fusion() or t < 0.35:
		_skip_hold = 0.0
		return false
	var held: bool = LxTouchUi.skip_pressed(self) or Input.is_action_pressed("lx_interact") or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER)
	_skip_hold = _skip_hold + dt if held else maxf(0.0, _skip_hold - dt * 2.5)
	if _skip_hold >= SKIP_HOLD_S:
		if Lx.state != null:
			Lx.state.story_flags[LxFinale.FLAG_FUSED] = true
		_fire_burst()
		if _once("heal", true):
			_refill_hearts()
		_finish()
		return true
	return false


func _tick_timeline(_dt: float) -> void:
	var hand: Vector2 = get_hand_world()
	var fred: bool = LxHudFx.flash_reduced()

	# Act 1: Pip's Choice (0.000 .. 1.500 s) — flame gutters, Pip flashes twice, lantern answers
	if t < T_CLOSEUP_IN:
		stage = "choice"
		var u: float = clampf(t / 1.35, 0.0, 1.0)
		var ease_u: float = u * u * (3.0 - 2.0 * u)
		var hover_bob := Vector2(0.0, sin(t * 4.2) * 1.4) if not fred else Vector2.ZERO
		_pip_pos = _pip_start.lerp(_pip_hover, ease_u) + hover_bob
		if _once("gutter", true):
			LxFusionAudio.play("fusion_gutter", hand, false, 0.0)
			_spawn_outward_sparks(hand, 10, 14.0, 38.0, 0.45, LxFusionArt.C_CORAL)
			_add_ring(hand, 2.0, 12.0, 0.36, LxFusionArt.C_CORAL, 1)
		if _once("flash1", t >= T_FLASH1):
			LxFusionAudio.play("fusion_flash", _pip_pos, false, -0.5)
			_add_ring(_pip_pos, 2.0, 15.0, 0.38, LxFusionArt.C_LIME, 1)
			_burst_light(_pip_pos, 54.0, 0.90, 0.38)
		if _once("flash2", t >= T_FLASH2):
			LxFusionAudio.play("fusion_flash", _pip_pos, false, 0.5)
			_add_ring(_pip_pos, 2.0, 19.0, 0.42, LxFusionArt.C_CREAM, 2)
			_add_ring(hand, 2.0, 16.0, 0.40, LxFusionArt.C_GOLD, 1)
			_burst_light(hand, 78.0, 1.15, 0.48)
			if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("set_cinematic_focus"):
				Lx.camera.set_cinematic_focus(hand, 0.60)

	# Act 2a: Close-up — brass shutters open & Pip enters (1.500 .. 3.000 s)
	elif t < T_SHUTTERS_CLOSE:
		stage = "shutters"
		if _once("shutter_open", t >= T_SHUTTERS_OPEN):
			LxFusionAudio.play("fusion_shutter", hand, false, 0.0)
		if _once("dive_in", t >= T_SHUTTERS_OPEN + 0.45):
			LxFusionAudio.play("fusion_dive", hand, false, -1.0)

	# Act 2b: Inside — shutters shut, heat throws Pip back twice (3.000 .. 5.625 s)
	elif t < T_FOLD:
		stage = "inside"
		if _once("shutter_close", true):
			LxFusionAudio.play("fusion_shutter", hand, false, -1.0)
		if _once("heat1", t >= T_HEAT1):
			LxFusionAudio.play("fusion_heat_push", hand, false, 0.5)
			_shake(0.14)
		if _once("heat2", t >= T_HEAT2):
			LxFusionAudio.play("fusion_heat_push", hand, false, 0.0)
			_shake(0.11)

	# Act 2c: Folds wings round the flame until their pulses match (5.625 .. 7.500 s)
	elif t < T_REBIRTH:
		stage = "sync"
		if _once("fold", true):
			LxFusionAudio.play("fusion_look", hand, false, -1.0)
		if _once("pulse1", t >= T_PULSE1):
			LxFusionAudio.play("fusion_heartbeat", hand, false, 0.5)
			_shake(0.12)
		if _once("pulse2", t >= T_PULSE2):
			LxFusionAudio.play("fusion_heartbeat", hand, false, 1.5)
			_shake(0.16)

	# Act 2d: Rebirth — wings become part of the lantern inside the close-up (7.500 .. 9.000 s)
	elif t < T_BURST:
		stage = "rebirth"
		if _once("rebirth", true):
			LxFusionAudio.play("fusion_rebirth", hand, false, 1.0)
			_flash_a = 0.22 if fred else 0.65
			_shake(0.24)
			if Lx.state != null:
				Lx.state.story_flags[LxFinale.FLAG_FUSED] = true

	# Act 3: World-space brood-scatter burst (9.000 s) & hearts refill -> handoff (10.500 s)
	else:
		stage = "burst"
		if _once("burst_fx", true):
			LxFusionAudio.play("fusion_burst_scatter", hand, false, 1.2)
			_flash_a = 0.20 if fred else 0.52
			_burst_light(hand, 130.0, 1.35, 0.8) # SKYFIX: 250 px lifted the dark as one flat disc
			_shake(0.30)
			_kick(Vector2.UP, 2.8)
			_spawn_outward_sparks(hand, 36, 48.0, 142.0, 0.78, LxFusionArt.C_LIME)
			_fire_burst()
		if _once("heal", t >= T_HEAL):
			stage = "reborn"
			_refill_hearts()
			LxFusionAudio.play("pickup_knock", _wick.global_position, false, 0.5, true)
			_add_ring(_wick.global_position + Vector2(0.0, -8.0), 3.0, 34.0, 0.44, LxFusionArt.C_LIME, 1)
			_spawn_outward_sparks(_wick.global_position + Vector2(0.0, -8.0), 14, 18.0, 58.0, 0.58, LxFusionArt.C_GOLD)
		if _once("end_cine", t >= T_END_CINE):
			LxCinematic.end(0.40, true, false, true)
			if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("clear_cinematic_focus"):
				Lx.camera.clear_cinematic_focus(0.40)


func _fire_burst() -> void:
	if _fired.has("burst_cb"):
		return
	_fired["burst_cb"] = true
	var cb: Callable = _on_burst
	_on_burst = Callable()
	if cb.is_valid():
		cb.call()


func _refill_hearts() -> void:
	if _wick == null or not is_instance_valid(_wick):
		return
	var max_h: float = float(_wick.get_max_hearts())
	var prev_h: float = _wick.get_hearts()
	if Lx.state != null:
		Lx.state.hearts = max_h
		_wick._local_hearts = max_h
		_wick._local_max_hearts = Lx.state.max_hearts
	else:
		_wick._local_hearts = max_h
	var gained: float = maxf(0.0, max_h - prev_h)
	if Lx.events != null:
		Lx.events.player_healed.emit(gained if gained > 0.0 else max_h)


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
		d["vel"] = vel * pow(0.18, dt)
		if float(d["age"]) >= float(d["life"]):
			_particles.remove_at(i)


func _tick_flash(dt: float) -> void:
	if _flash_a > 0.0:
		_flash_a = maxf(0.0, _flash_a - dt * 1.30)


func _spawn_outward_sparks(center: Vector2, count: int, min_s: float, max_s: float, life: float, accent: Color) -> void:
	var cols: Array[Color] = [LxFusionArt.C_CREAM, accent, LxFusionArt.C_GOLD, LxFusionArt.C_APRICOT]
	for i: int in range(count):
		var ang: float = (float(i) / float(maxi(1, count))) * TAU + randf_range(-0.18, 0.18)
		var spd: float = randf_range(min_s, max_s)
		_particles.append({
			"pos": center,
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"age": 0.0,
			"life": life * randf_range(0.75, 1.15),
			"sz": 2.0,
			"col": cols[i % cols.size()],
		})


func _add_ring(at_pos: Vector2, r0: float, r1: float, life: float, col: Color, w: int) -> void:
	_rings.append({"pos": at_pos, "r0": r0, "r1": r1, "age": 0.0, "life": life, "col": col, "w": w})


func _burst_light(at_pos: Vector2, rad: float, intensity: float, dur: float) -> void:
	if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
		var sc: float = 0.62 if LxHudFx.flash_reduced() else 1.0
		LxDarknessLayer.active_instance.add_burst_light(at_pos, rad, intensity * sc, dur)


func _shake(amount: float) -> void:
	var eff: float = amount * (0.45 if LxHudFx.flash_reduced() else 1.0)
	if Lx.camera != null and is_instance_valid(Lx.camera):
		Lx.camera.add_shake(eff)


func _kick(dir: Vector2, px: float) -> void:
	if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("add_kick"):
		Lx.camera.call("add_kick", dir, px)


func _once(key: String, cond: bool) -> bool:
	if not cond or _fired.has(key):
		return false
	_fired[key] = true
	return true


func _abort_now() -> void:
	_finished = true
	stage = "done"
	_restore_tells()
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
	_seen_fusion = true
	stage = "done"
	_restore_tells()
	if LxCinematic.on():
		LxCinematic.end(0.40, true, false, true)
	if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("clear_cinematic_focus"):
		Lx.camera.clear_cinematic_focus(0.40)
	if _wick != null and is_instance_valid(_wick):
		_wick.mercy_t = minf(_wick.mercy_t, 1.0)
	var cb: Callable = _on_done
	_on_done = Callable()
	if _inst == self:
		_inst = null
	queue_free()
	if cb.is_valid():
		cb.call()


func _exit_tree() -> void:
	_restore_tells()
	if _closeup_layer != null and is_instance_valid(_closeup_layer):
		_closeup_layer.queue_free()
	_closeup_layer = null
	if _inst == self:
		_inst = null
