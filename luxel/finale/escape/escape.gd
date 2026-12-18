class_name LxEscape
extends Node
## FINALE2, ESCAPE (docs/fullgame/opengame/notes/FINALE2_ESCAPE.md):
## Beats 8-9 cinematic set piece replacing round 1's ground-explodes-and-float-up:
##   second_bite  (0.00..2.95 s) : Keeper swallows super lantern; repaired link holds; Wick braces
##   escape_shaft (2.95..6.50 s) : Keeper bolts up the shaft dragging Wick; ceiling, shelves, roots smash
##   sky_reveal   (6.50..7.90 s) : Belfry gate bursts open into the night sky over Bell Isle
##   too_bright   (7.90..10.43 s): Pip's light burns through Keeper's mask in 3 escalating pulses
##   cough        (10.43..11.35s): Keeper spits the winged lantern out; Wick reels it in
##   first_flight (11.35..12.75s): Wick catches it, spreads his moth wings, first wingbeat -> SKY2 hand-off.

const StageScript := preload("res://luxel/finale/escape/escape_stage.gd")
const AudioScript := preload("res://luxel/finale/escape/escape_audio.gd")
const SkipScript := preload("res://luxel/finale/escape/escape_skip.gd")
const DrawUtil := preload("res://luxel/finale/escape/escape_draw.gd")

const FLAG_SEEN: String = "fin_escape_seen"
const TOTAL_S: float = 12.75

# Key event timings (aligned with flight_code.txt 47.75..60.50 s & 160 BPM grid)
const T_INHALE: float = 0.20
const T_BITE: float = 1.72
const T_LAUNCH: float = 2.85
const T_SHAFT: float = 2.95
const T_SMASH_0: float = 3.79
const T_SMASH_1: float = 4.78
const T_SMASH_2: float = 5.77
const T_SKY_REVEAL: float = 6.50
const T_SMASH_GATE: float = 6.73
const T_FULL_SKY: float = 7.50
const T_TOO_BRIGHT: float = 7.90
const T_PULSE_1: float = 8.31
const T_PULSE_2: float = 9.16
const T_PULSE_3: float = 9.90
const T_COUGH: float = 10.43
const T_REEL: float = 10.80
const T_CATCH: float = 11.35
const T_WINGBEAT: float = 11.70

static var _inst: LxEscape = null

var t: float = 0.0
var stage: String = "second_bite"
var stage_log: Array[String] = []
var region: Node = null
var wick: LxWick = null
var keeper: Node = null
var floor_rect: Rect2 = Rect2(80.0, 96.0, 320.0, 192.0)

var _on_done: Callable = Callable()
var _finished: bool = false
var _fired: Dictionary = {}
var _stage_layer: CanvasLayer = null
var _stage: LxEscapeStage = null
var _flash_layer: CanvasLayer = null
var _flash_rect: ColorRect = null
var _audio: LxEscapeAudio = null
var _skip: LxEscapeSkip = null
var _music: LxFinaleMusic = null
var _hid_tells: Array[CanvasItem] = []
var _wick_was_vis: bool = true
var _keeper_was_vis: bool = true
var _super_layer_was_vis: bool = true
var _skip_allowed: bool = false


static func play(region_root: Node, p_wick: LxWick, p_keeper: Node, on_done: Callable = Callable()) -> LxEscape:
	if not LxFinale.enabled() or region_root == null or not is_instance_valid(region_root):
		if on_done.is_valid():
			on_done.call()
		return null
	if running():
		if on_done.is_valid():
			var prev: Callable = _inst._on_done
			_inst._on_done = func() -> void:
				if prev.is_valid():
					prev.call()
				on_done.call()
		return _inst
	var node := LxEscape.new()
	node.name = "LxEscape"
	node.region = region_root
	node.wick = p_wick
	node.keeper = p_keeper
	node._on_done = on_done
	_inst = node
	region_root.add_child(node)
	return node


static func running() -> bool:
	return _inst != null and is_instance_valid(_inst) and _inst.is_inside_tree() and not _inst._finished


static func current() -> LxEscape:
	return _inst if running() else null


static func abort() -> void:
	if _inst != null and is_instance_valid(_inst):
		_inst._abort_now()


static func handoff_state() -> Dictionary:
	var r: Rect2 = _inst.floor_rect if (_inst != null and is_instance_valid(_inst)) else Rect2(80.0, 96.0, 320.0, 192.0)
	var c: Vector2 = r.get_center()
	return {
		"floor_rect": r,
		"wick_pos": c + Vector2(0.0, r.size.y * 0.24),
		"keeper_pos": c + Vector2(0.0, -r.size.y * 0.16),
		"keeper_lift": 10.0,
		"camera_focus": c + Vector2(0.0, -4.0),
		"sky_ready": _inst != null and is_instance_valid(_inst) and _inst.t >= T_SKY_REVEAL,
	}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100
	process_physics_priority = 12
	_resolve_floor()
	_skip_allowed = LxFinale.flag(FLAG_SEEN)
	_enter_stage("second_bite")
	_prepare_actors()
	_hide_stale_tells()
	_clear_foe_bars()
	_setup_audio_and_music()
	_setup_layers()
	_start_cinematic()
	_suppress_reticle()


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
	if keeper != null and is_instance_valid(keeper) and keeper.has_meta(&"lx_hit_ms"):
		keeper.remove_meta(&"lx_hit_ms")
	if region is LxRegionLoader:
		for e: Variant in (region as LxRegionLoader).get_enemies():
			if e is Object and is_instance_valid(e) and (e as Object).has_meta(&"lx_hit_ms"):
				(e as Object).remove_meta(&"lx_hit_ms")


func _resolve_floor() -> void:
	if region is LxRegionLoader:
		var design: Dictionary = (region as LxRegionLoader).region_data.get("design", {}) as Dictionary
		var sky_d: Dictionary = design.get("sky", {}) as Dictionary
		var a: Variant = sky_d.get("floor", null)
		if a is Array and (a as Array).size() >= 4:
			var arr: Array = a as Array
			floor_rect = Rect2(float(arr[0]), float(arr[1]), float(arr[2]), float(arr[3]))


func _prepare_actors() -> void:
	var kit: LxSuperLantern = LxSuperLantern.current()
	if kit != null and is_instance_valid(kit):
		if kit.sim != null:
			kit.sim.clear()
		var kl: Variant = kit.get("_layer")
		if kl is CanvasLayer and is_instance_valid(kl):
			_super_layer_was_vis = (kl as CanvasLayer).visible
			(kl as CanvasLayer).visible = false
	if wick != null and is_instance_valid(wick):
		wick.release_fire()
		wick.mercy_t = maxf(wick.mercy_t, TOTAL_S + 2.0)
		_wick_was_vis = wick.visible
		wick.visible = false
	if keeper != null and is_instance_valid(keeper):
		if keeper.has_method("hold"):
			keeper.call("hold", true)
		if keeper is CanvasItem:
			_keeper_was_vis = (keeper as CanvasItem).visible
			(keeper as CanvasItem).visible = false


func _setup_audio_and_music() -> void:
	_audio = AudioScript.new()
	_audio.name = "EscapeAudio"
	add_child(_audio)
	_music = LxFinaleMusic.ensure(self)
	if _music != null and _music.cue_bars("escape") > 0:
		_music.play("escape", 0.08)
		var next_cue: String = "first_flight" if _music.cue_bars("first_flight") > 0 else "sky"
		_music.to(next_cue)


func _setup_layers() -> void:
	var c: Vector2 = floor_rect.get_center()
	_stage_layer = CanvasLayer.new()
	_stage_layer.name = "LxEscapeStageLayer"
	_stage_layer.layer = 8
	_stage_layer.follow_viewport_enabled = true
	add_child(_stage_layer)

	_stage = StageScript.new()
	_stage.name = "EscapeStage"
	_stage.ctrl = self
	_stage.origin = c
	_stage.floor_rect = floor_rect
	if wick != null and is_instance_valid(wick):
		_stage.w_entry_local = wick.global_position - c
	if keeper != null and is_instance_valid(keeper):
		var kp: Vector2 = _read_keeper_pos()
		_stage.k_entry_local = kp - c
	var gs: Variant = region.get("_ground_sprite") if region != null else null
	if gs is Sprite2D and is_instance_valid(gs) and (gs as Sprite2D).texture != null:
		_stage.room_ground_tex = (gs as Sprite2D).texture
	_stage_layer.add_child(_stage)

	_flash_layer = CanvasLayer.new()
	_flash_layer.name = "LxEscapeFlashLayer"
	_flash_layer.layer = 9
	add_child(_flash_layer)
	_flash_rect = ColorRect.new()
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.color = Color(LxPalette.PAL["cream"] as Color, 0.0)
	_flash_rect.size = Vector2(1920.0, 1080.0)
	_flash_layer.add_child(_flash_rect)

	_skip = SkipScript.new()
	_skip.owner_escape = self
	_skip.enabled_skip = _skip_allowed
	_skip.on_skip = _finish
	add_child(_skip)


func _start_cinematic() -> void:
	var aim: Vector2 = Vector2.RIGHT
	if wick != null and is_instance_valid(wick) and keeper != null and is_instance_valid(keeper):
		var d: Vector2 = _read_keeper_pos() - wick.global_position
		if d.length_squared() > 1.0:
			aim = d.normalized()
	LxCinematic.begin(self, aim, 0.35, true)
	LxCinematic.zoom(1.0, 0.0)
	if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("set_cinematic_focus"):
		Lx.camera.set_cinematic_focus(floor_rect.get_center(), 0.45)


func _physics_process(dt: float) -> void:
	if _finished:
		return
	if _is_in_title():
		_abort_now()
		return
	if not _is_in_play():
		if _audio != null:
			_audio.set_wind(0.0)
		return

	t += dt
	_update_stage_name()
	_trigger_events()
	_update_wind()
	_update_camera_and_flash()
	_sync_actors()

	if _stage != null and is_instance_valid(_stage):
		_stage.queue_redraw()
	if t >= TOTAL_S:
		_finish()


func _update_stage_name() -> void:
	var want: String = "second_bite"
	if t >= T_CATCH:
		want = "first_flight"
	elif t >= T_COUGH:
		want = "cough"
	elif t >= T_TOO_BRIGHT:
		want = "too_bright"
	elif t >= T_SKY_REVEAL:
		want = "sky_reveal"
	elif t >= T_SHAFT:
		want = "escape_shaft"
	if want != stage:
		_enter_stage(want)


func _enter_stage(s: String) -> void:
	stage = s
	if stage_log.is_empty() or stage_log[stage_log.size() - 1] != s:
		stage_log.append(s)
	LxPlaytestLog.note("fin_escape_" + s, {"t": snappedf(t, 0.01)})


func _trigger_events() -> void:
	if _once("inhale", t >= T_INHALE):
		_audio.play_sfx("escape_inhale", -1.5)
	if _once("bite", t >= T_BITE):
		_audio.play_sfx("escape_bite", 0.0)
		_shake(0.18)
		_kick(Vector2.RIGHT, 3.0)
		_rumble(0.35, 0.55, 0.18)
	if _once("launch", t >= T_LAUNCH):
		_audio.play_sfx("escape_launch", 0.0)
		_shake(0.14)
		_kick(Vector2.UP, 3.0)
	if _once("smash0", t >= T_SMASH_0):
		_audio.play_sfx("escape_smash_ceiling", 0.0)
		_shake(0.24)
		_kick(Vector2.DOWN, 4.0)
		_rumble(0.45, 0.7, 0.22)
	if _once("smash1", t >= T_SMASH_1):
		_audio.play_sfx("escape_smash_shelves", 0.0)
		_shake(0.22)
		_kick(Vector2.DOWN, 3.5)
		_rumble(0.4, 0.65, 0.20)
	if _once("smash2", t >= T_SMASH_2):
		_audio.play_sfx("escape_smash_roots", 0.0)
		_shake(0.24)
		_kick(Vector2.DOWN, 4.0)
		_rumble(0.45, 0.7, 0.22)
	if _once("smash_gate", t >= T_SMASH_GATE):
		_audio.play_sfx("escape_smash_gate", 0.5)
		_shake(0.32)
		_kick(Vector2.DOWN, 5.5)
		_rumble(0.65, 0.9, 0.35)
	if _once("full_sky", t >= T_FULL_SKY):
		if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
			LxDarknessLayer.active_instance.visible = false
		if _music != null and _music.cue_bars("escape") > 0 and _music.cue_bars("escape") <= 5:
			var next_cue: String = "first_flight" if _music.cue_bars("first_flight") > 0 else "sky"
			_music.to(next_cue)
	if _once("pulse1", t >= T_PULSE_1):
		_audio.play_sfx("escape_pulse_1", -0.5)
		_shake(0.14)
		_rumble(0.25, 0.45, 0.16)
	if _once("pulse2", t >= T_PULSE_2):
		_audio.play_sfx("escape_pulse_2", 0.0)
		_shake(0.18)
		_rumble(0.35, 0.60, 0.18)
	if _once("pulse3", t >= T_PULSE_3):
		_audio.play_sfx("escape_pulse_3", 0.5)
		_shake(0.24)
		_rumble(0.45, 0.75, 0.22)
	if _once("cough", t >= T_COUGH):
		_audio.play_sfx("escape_cough", 0.5)
		_shake(0.28)
		_kick(Vector2(-1.0, 0.4).normalized(), 4.5)
		_rumble(0.55, 0.85, 0.28)
	if _once("reel", t >= T_REEL):
		_audio.play_sfx("escape_reel", -0.5)
	if _once("catch", t >= T_CATCH):
		_shake(0.12)
		_kick(Vector2.LEFT, 2.5)
		_rumble(0.25, 0.4, 0.14)
	if _once("wingbeat", t >= T_WINGBEAT):
		_audio.play_sfx("escape_wingbeat", 0.0)
		_shake(0.08)
		_kick(Vector2.UP, 2.0)
		if _music != null:
			var air_cue: String = "first_flight" if _music.cue_bars("first_flight") > 0 else "sky"
			if _music.current_cue() != air_cue:
				_music.to(air_cue)


func _update_wind() -> void:
	if _audio == null:
		return
	var rise: float = DrawUtil.u_ease(t, 2.75, 3.35)
	var fade_out: float = 1.0 - DrawUtil.u_ease(t, 7.25, 8.45)
	var air_bed: float = 0.22 * DrawUtil.u_ease(t, 7.20, 8.20) * (1.0 - DrawUtil.u_ease(t, 12.10, 12.75))
	var lv: float = clampf(rise * fade_out * 0.92 + air_bed, 0.0, 1.0)
	var pitch: float = lerpf(0.92, 1.24, DrawUtil.u_lin(t, 3.0, 6.75))
	_audio.set_wind(lv, pitch)


func _update_camera_and_flash() -> void:
	if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("set_cinematic_focus"):
		var target_c: Vector2 = floor_rect.get_center()
		if t >= 11.80:
			var e: float = DrawUtil.u_ease(t, 11.80, 12.60)
			target_c = floor_rect.get_center() + Vector2(0.0, -4.0 * e)
		Lx.camera.set_cinematic_focus(target_c, 0.25)

	if _flash_rect != null and is_instance_valid(_flash_rect):
		var fa: float = 0.0
		for at: float in [6.74, 10.45]:
			fa = maxf(fa, maxf(0.0, 1.0 - absf(t - at) * 6.0) * 0.42)
		if LxHudFx.flash_reduced():
			fa *= 0.35
		_flash_rect.color = Color(LxPalette.PAL["cream"] as Color, fa)


func _sync_actors() -> void:
	if _stage == null or not is_instance_valid(_stage):
		return
	var c: Vector2 = floor_rect.get_center()
	if wick != null and is_instance_valid(wick):
		wick.global_position = (c + _stage.cur_w_local).round()
	if keeper != null and is_instance_valid(keeper):
		var kp: Vector2 = (c + _stage.cur_k_local).round()
		if keeper is Node2D:
			(keeper as Node2D).position = kp
		if _has_prop(keeper, &"pos"):
			keeper.set("pos", kp)


func _read_keeper_pos() -> Vector2:
	if keeper == null or not is_instance_valid(keeper):
		return floor_rect.get_center() + Vector2(0.0, -32.0)
	if _has_prop(keeper, &"pos"):
		var pv: Variant = keeper.get("pos")
		if pv is Vector2:
			return pv as Vector2
	if keeper is Node2D:
		return (keeper as Node2D).global_position
	return floor_rect.get_center() + Vector2(0.0, -32.0)


func _has_prop(obj: Object, prop_name: StringName) -> bool:
	for p: Dictionary in obj.get_property_list():
		if StringName(str(p.get("name", ""))) == prop_name:
			return true
	return false


func _apply_final_handoff() -> void:
	var c: Vector2 = floor_rect.get_center()
	var w_end: Vector2 = c + Vector2(0.0, floor_rect.size.y * 0.24)
	var k_end: Vector2 = c + Vector2(0.0, -floor_rect.size.y * 0.16)
	if Lx.state != null:
		Lx.state.story_flags[FLAG_SEEN] = true
		Lx.state.story_flags[LxFinale.FLAG_SKY] = true
	if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
		LxDarknessLayer.active_instance.visible = false
	if wick != null and is_instance_valid(wick):
		wick.global_position = w_end.round()
		wick.facing = Vector2.UP
		wick.mercy_t = maxf(wick.mercy_t, 1.0)
		wick.set_meta(&"lx_float", true)
		wick.set_meta(&"lx_fly", true)
		wick.visible = true
	if keeper != null and is_instance_valid(keeper):
		if _has_prop(keeper, &"pos"):
			keeper.set("pos", k_end)
		if keeper is Node2D:
			(keeper as Node2D).position = k_end.round()
		if _has_prop(keeper, &"lift"):
			keeper.set("lift", 10.0)
		if _has_prop(keeper, &"facing"):
			keeper.set("facing", PI * 0.5)
		if _has_prop(keeper, &"body_anim"):
			keeper.set("body_anim", "")
		if keeper is CanvasItem:
			(keeper as CanvasItem).visible = true
	var kit: LxSuperLantern = LxSuperLantern.current()
	if kit != null and is_instance_valid(kit):
		var kl: Variant = kit.get("_layer")
		if kl is CanvasLayer and is_instance_valid(kl):
			(kl as CanvasLayer).visible = true


func _restore_on_abort() -> void:
	if wick != null and is_instance_valid(wick):
		wick.visible = _wick_was_vis
	if keeper != null and is_instance_valid(keeper) and keeper is CanvasItem:
		(keeper as CanvasItem).visible = _keeper_was_vis
	var kit: LxSuperLantern = LxSuperLantern.current()
	if kit != null and is_instance_valid(kit):
		var kl: Variant = kit.get("_layer")
		if kl is CanvasLayer and is_instance_valid(kl):
			(kl as CanvasLayer).visible = _super_layer_was_vis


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


func _shake(amount: float) -> void:
	var eff: float = amount * (0.45 if LxHudFx.flash_reduced() else 1.0)
	if Lx.events != null:
		Lx.events.shake_requested.emit(eff)
	elif Lx.camera != null and is_instance_valid(Lx.camera):
		Lx.camera.add_shake(eff)


func _kick(dir: Vector2, px: float) -> void:
	if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("add_kick"):
		Lx.camera.call("add_kick", dir, px * (0.5 if LxHudFx.flash_reduced() else 1.0))


func _rumble(weak: float, strong: float, secs: float) -> void:
	if Lx.input != null and is_instance_valid(Lx.input):
		Lx.input.rumble(weak, strong, secs)


func _once(key: String, cond: bool) -> bool:
	if not cond or _fired.has(key):
		return false
	_fired[key] = true
	return true


func _is_in_title() -> bool:
	return is_instance_valid(Lx.root) and (Lx.root as LxMain) != null and (Lx.root as LxMain).flow == LxMain.Flow.TITLE


func _is_in_play() -> bool:
	if not is_instance_valid(Lx.root) or (Lx.root as LxMain) == null:
		return not get_tree().paused
	return (Lx.root as LxMain).flow == LxMain.Flow.PLAY and not get_tree().paused


func _abort_now() -> void:
	if _finished:
		return
	_finished = true
	stage = "done"
	if _audio != null and is_instance_valid(_audio):
		_audio.stop_all()
	_restore_tells()
	_restore_on_abort()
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
	stage = "done"
	if _audio != null and is_instance_valid(_audio):
		_audio.stop_all()
	if _music != null and is_instance_valid(_music) and _music.current_cue() == "escape":
		var air_cue: String = "first_flight" if _music.cue_bars("first_flight") > 0 else "sky"
		_music.play(air_cue, 0.12)
	_restore_tells()
	_apply_final_handoff()
	if LxCinematic.on():
		LxCinematic.end(0.35, true, false, true)
	if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("clear_cinematic_focus"):
		Lx.camera.clear_cinematic_focus(0.35)
	var cb: Callable = _on_done
	_on_done = Callable()
	if _inst == self:
		_inst = null
	queue_free()
	if cb.is_valid():
		cb.call()


func _exit_tree() -> void:
	_restore_tells()
	if _inst == self:
		_inst = null
