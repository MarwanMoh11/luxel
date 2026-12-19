class_name LxEpilogue
extends Node
## Beats 11-12 (FINALE2 EPILOGUE): Afterimage (the empty cloak in the night sky, the eye slips away, a far toll), the way
## home (dawn descent to Bell Isle's Sundial Plaza, the cloak falls like a leaf), then E: TAKE, the reward card, the
## Arcade notice, Wick puts the cloak on, THANK YOU FOR PLAYING with ROAM BELL ISLE. Drawing: epilogue_draw/_sky.gd.

# EPIFIX: Wick lands on the paving south of the dial (its sunburst mosaic would frame him like a target), the cloak
# settles beside him; the camera frames both with the gnomon above.
const SUNDIAL_POS: Vector2 = Vector2(624.0, 404.0)
const CLOAK_POS: Vector2 = Vector2(664.0, 402.0)

# Beat 11 ("afterimage", 6 bars = 9.000 s)
const T_AFT_WICK_DRIFT: float = 1.500
const T_AFT_EYE_WAKE: float = 3.375
const T_AFT_EYE_SLIP: float = 4.125
const T_AFT_TOLL: float = 6.000       # matches LxFinaleMusic.AFTERIMAGE_TOLL_S
const T_AFT_END: float = 9.000

# Beat 12a ("home", 10 bars = 15.000 s -> chains to "dawn_roam")
const T_HOME_DAWN: float = 1.500      # matches LxFinaleMusic.HOME_DAWN_S
const T_HOME_LAND_XFADE: float = 7.500
const T_HOME_TOUCHDOWN: float = 9.000
const T_HOME_CLOAK_FALL: float = 11.250
const T_HOME_CLOAK_SETTLE: float = 14.250
const T_HOME_END: float = 15.000

# Beat 12b (Pickup ceremony timings)
const T_PICKUP_BEAT: float = 0.85
const T_CARD_CLOAK: float = 2.80
const T_CARD_ARCADE: float = 2.50
const T_WEAR_BEAT: float = 1.25
const CARD_SKIP_AFTER: float = 0.45
const SKIP_HOLD_S: float = 0.60

static var _inst: LxEpilogue = null
static var _seen: bool = false
static var from_white: bool = false # FINALE3: LxSkyWin played the afterimage (the cloak out of the white): start at the descent

var stage: String = "afterimage"  # afterimage | descent | landing | plaza_wait | pickup | card_cloak | card_arcade | wear_beat | thanks | done
var t: float = 0.0
var _region: Node = null
var _wick: LxWick = null
var _on_done: Callable = Callable()
var _finished: bool = false
var _fired: Dictionary = {}
var _skip_hold: float = 0.0
var _wick_sheet: LxSpriteSheet = null
var _hidden_live_wick: bool = false
var _motes: Array[Dictionary] = []

var _screen_layer: CanvasLayer = null
var _screen_draw: Node2D = null
var _world_layer: CanvasLayer = null
var _world_draw: Node2D = null
var _ui_layer: CanvasLayer = null
var _ui_draw: Node2D = null


## Starts Beats 11-12 after FUSION2's release. Safe to call while LxCinematic is active (seamless handoff).
static func play(region_root: Node, wick: LxWick, on_done: Callable = Callable()) -> Node:
	if running():
		if on_done.is_valid():
			var prev: Callable = _inst._on_done
			_inst._on_done = func() -> void:
				if prev.is_valid():
					prev.call()
				on_done.call()
		return _inst
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		if on_done.is_valid():
			on_done.call()
		return null
	var ep := LxEpilogue.new()
	ep.name = "LxEpilogue"
	ep._region = region_root
	ep._wick = wick
	ep._on_done = on_done
	_inst = ep
	tree.root.add_child(ep)
	return ep


static func running() -> bool:
	return _inst != null and is_instance_valid(_inst) and not _inst._finished


static func current() -> LxEpilogue:
	return _inst if running() else null


static func is_ceremony_calm() -> bool:
	if running():
		return true
	# Keep Sundial Plaza calm after dawn landing until the player takes the cloak.
	if LxFinale.enabled() and LxFinale.flag(LxFinale.FLAG_DONE) and not LxFinale.flag(LxFinale.FLAG_CLOAK):
		return Lx.state != null and Lx.state.island_id == 1 and Lx.state.region_id == "overworld"
	return false


static func can_skip() -> bool:
	return _seen or LxFinale.flag(LxFinale.FLAG_DONE)


static func mark_seen(v: bool = true) -> void:
	_seen = v


static func abort() -> void:
	if _inst != null and is_instance_valid(_inst):
		_inst._finish(true)


static func install_bridge(host: Node) -> void:
	if host == null or not is_instance_valid(host):
		return
	if host.get_node_or_null("LxEpilogueBridge") != null:
		return
	var br := LxEpilogueBridge.new()
	br.name = "LxEpilogueBridge"
	host.add_child(br)


static func start_cloak_pickup_ceremony(region_root: Node, wick: LxWick, on_done: Callable = Callable()) -> Node:
	if running():
		_inst._on_cloak_taken()
		return _inst
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		if on_done.is_valid():
			on_done.call()
		return null
	var ep := LxEpilogue.new()
	ep.name = "LxEpilogue"
	ep._region = region_root
	ep._wick = wick
	ep._on_done = on_done
	ep.stage = "pickup"
	_inst = ep
	tree.root.add_child(ep)
	return ep


static func notify_thanks_closed() -> void:
	if running() and _inst.stage == "thanks":
		_inst._finish(false)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_wick_sheet = LxSpriteSheet.load_sheet("res://luxel/art/wick/wick.json")
	_build_layers()
	LxKeeperCloakFx.ensure(get_tree().root)

	if stage == "pickup":
		_begin_pickup_stage()
		return

	# Normal Beat 11 -> Beat 12 entry from SKY2 after FUSION2 release.
	var w: LxWick = _live_wick()
	if w != null:
		LxSuperLantern.disable(w)
		w.remove_meta(&"lx_float")
		w.release_fire()
		w.velocity = Vector2.ZERO
		w.mercy_t = maxf(w.mercy_t, 20.0); w.set_meta(&"lx_calm_until", Time.get_ticks_msec() + 20000) # safe, not a hurt flicker
	if Lx.state != null:
		Lx.state.story_flags[LxFinale.FLAG_FUSED] = false
	var already_cine: bool = LxCinematic.on()
	LxCinematic.begin(self, Vector2.DOWN, 0.0 if already_cine else 0.35, true)
	_enter_stage("descent" if from_white else "afterimage")
	from_white = false


func _build_layers() -> void:
	# Sky canvas sits at layer 9 (above world/darkness/foe_lights, strictly below LxUiRoot letterbox layer 10).
	_screen_layer = CanvasLayer.new()
	_screen_layer.name = "EpilogueScreenLayer"
	_screen_layer.layer = 9
	add_child(_screen_layer)
	_screen_draw = _DrawRelay.new()
	_screen_draw.set("owner_ep", self)
	_screen_draw.set("fn", "draw_screen")
	_screen_draw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_screen_layer.add_child(_screen_draw)

	# World overlay for landing wings, falling cloak leaf, and pickup sparkle burst.
	_world_layer = CanvasLayer.new()
	_world_layer.name = "EpilogueWorldLayer"
	_world_layer.layer = 8
	_world_layer.follow_viewport_enabled = true
	add_child(_world_layer)
	_world_draw = _DrawRelay.new()
	_world_draw.set("owner_ep", self)
	_world_draw.set("fn", "draw_world")
	_world_draw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_world_layer.add_child(_world_draw)

	# Card / skip UI sits at layer 14 (above letterbox/HUD layer 10, below LxDemo end card layer 30).
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "EpilogueUiLayer"
	_ui_layer.layer = 14
	add_child(_ui_layer)
	_ui_draw = _DrawRelay.new()
	_ui_draw.set("owner_ep", self)
	_ui_draw.set("fn", "draw_ui")
	_ui_draw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ui_layer.add_child(_ui_draw)


func _exit_tree() -> void:
	_restore_live_wick()
	if _inst == self:
		_inst = null


func _enter_stage(next: String) -> void:
	stage = next
	t = 0.0
	_fired.clear()
	match next:
		"afterimage":
			var m := LxFinaleMusic.ensure(self)
			if m != null and m.current_cue() != "afterimage":
				m.play("afterimage", 0.25)
		"descent":
			var m := LxFinaleMusic.ensure(self)
			if m != null:
				m.play("home", 0.35)
				m.to("dawn_roam")
		"landing":
			t = T_HOME_LAND_XFADE
			_transition_to_bell_isle_plaza()
		"plaza_wait":
			_seen = true
			_dawn_veil(true)
			_restore_live_wick()
			if LxCinematic.on():
				LxCinematic.end(0.0)
			_free_camera()
			LxKeeperCloakPickup.spawn_in_region(_live_region(), CLOAK_POS, _on_cloak_taken)
			_ensure_dawn_roam_music()
		"pickup":
			_begin_pickup_stage()
		"card_cloak":
			_sfx("shrine_unlock")
		"card_arcade":
			_sfx("ui_confirm")
		"wear_beat":
			_sfx("shadow_whisper")
			var w: LxWick = _live_wick()
			if w != null:
				w.facing = Vector2.DOWN
		"thanks":
			_open_thanks_card()


func _process(dt: float) -> void:
	if _finished:
		return
	LxView.centre_layer(_screen_layer)
	LxView.centre_layer(_ui_layer)
	if LxFinalePause.on(): # FINALE3: the pause menu holds the scene on its frame
		return
	t += dt
	_step_motes(dt)
	if stage in ["afterimage", "descent", "landing"] and Lx.ui != null and Lx.ui.get("_cursor_node") is CanvasItem:
		(Lx.ui.get("_cursor_node") as CanvasItem).visible = false # no aim reticle in the cinematic (as ESCAPE)

	match stage:
		"afterimage":
			_tick_skip_cinematic(dt)
			if t >= T_AFT_EYE_WAKE and _once("eye_wake"):
				_sfx("shadow_whisper")
			if t >= T_AFT_TOLL and _once("toll"):
				_sfx("keeper_idle")
			if t >= T_AFT_END:
				_enter_stage("descent")
		"descent":
			_tick_skip_cinematic(dt)
			if t >= T_HOME_DAWN and _once("dawn_open"):
				_sfx("shrine_unlock")
			if t >= T_HOME_LAND_XFADE:
				_enter_stage("landing")
		"landing":
			_tick_skip_cinematic(dt)
			_dawn_veil(false) # the night veil holds stale under the letterbox: the landing is lit as plain dawn
			if t >= T_HOME_TOUCHDOWN and _once("touchdown"):
				_restore_live_wick()
				_sfx("prop_rustle")
				_spawn_burst(SUNDIAL_POS + Vector2(0.0, -8.0), "gold", 12)
			if t >= T_HOME_CLOAK_SETTLE and _once("cloak_settle"):
				_sfx("prop_rustle")
				_spawn_burst(CLOAK_POS + Vector2(0.0, -4.0), "sky", 10)
				LxKeeperCloakPickup.spawn_in_region(_live_region(), CLOAK_POS, _on_cloak_taken)
				if LxCinematic.on():
					LxCinematic.end(0.55)
			if t >= T_HOME_END:
				_enter_stage("plaza_wait")
		"plaza_wait":
			# Waiting for player to walk up to the cloak on Sundial Plaza and press E: TAKE.
			if LxFinale.flag(LxFinale.FLAG_CLOAK):
				_enter_stage("pickup")
		"pickup":
			var w: LxWick = _live_wick()
			if w != null:
				w.velocity = Vector2.ZERO
				w.facing = Vector2.DOWN
			if t >= T_PICKUP_BEAT:
				_enter_stage("card_cloak")
		"card_cloak":
			if _card_skip_pressed() or t >= T_CARD_CLOAK:
				_enter_stage("card_arcade")
		"card_arcade":
			if _card_skip_pressed() or t >= T_CARD_ARCADE:
				_enter_stage("wear_beat")
		"wear_beat":
			if t >= T_WEAR_BEAT:
				_enter_stage("thanks")
		"thanks":
			pass

	_screen_draw.visible = stage in ["afterimage", "descent", "landing"]
	_world_draw.visible = stage in ["landing", "pickup", "card_cloak", "card_arcade", "wear_beat"] or not _motes.is_empty()
	_ui_draw.visible = stage in ["card_cloak", "card_arcade"] or _skip_hold > 0.01
	if _screen_draw.visible:
		_screen_draw.queue_redraw()
	if _world_draw.visible:
		_world_draw.queue_redraw()
	if _ui_draw.visible:
		_ui_draw.queue_redraw()


func _tick_skip_cinematic(dt: float) -> void:
	if not can_skip() or stage not in ["afterimage", "descent", "landing"]:
		_skip_hold = 0.0
		return
	var held: bool = LxTouchUi.skip_pressed(self) or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_E)
	if held:
		_skip_hold += dt
		if _skip_hold >= SKIP_HOLD_S:
			_skip_hold = 0.0
			_skip_to_plaza()
	else:
		_skip_hold = maxf(0.0, _skip_hold - dt * 2.5)


func _skip_to_plaza() -> void:
	_transition_to_bell_isle_plaza()
	_restore_live_wick()
	_enter_stage("plaza_wait")


func _card_skip_pressed() -> bool:
	if t < CARD_SKIP_AFTER:
		return false
	if LxTouchUi.on(): return LxTouchUi.skip_pressed(self, true)
	return Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_E) \
		or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)


func _transition_to_bell_isle_plaza() -> void:
	apply_dawn_state()
	var main := Lx.root as LxMain
	var already_ow: bool = Lx.state != null and Lx.state.island_id == 1 and Lx.state.region_id == "overworld"
	if main != null and not already_ow:
		if LxActorLight.mask() != null:
			LxActorLight.mask()._actors.clear()
		main.load_island_region(1, "overworld", SUNDIAL_POS)
		if LxActorLight.mask() != null:
			LxActorLight.mask()._actors.clear()
	_region = _live_region()
	_wick = _live_wick()
	if _wick != null:
		_wick.reset_for_room(SUNDIAL_POS)
		_wick.facing = Vector2.DOWN
		_wick.velocity = Vector2.ZERO
		_wick.mercy_t = maxf(_wick.mercy_t, 5.0); _wick.set_meta(&"lx_calm_until", Time.get_ticks_msec() + 5000)
		if _wick.lantern != null:
			_wick.lantern.visible = true
		if Lx.state != null:
			Lx.state.hearts = float(Lx.state.max_hearts)
			_wick._local_hearts = Lx.state.hearts
		if stage == "landing":
			_wick.visible = false
			_hidden_live_wick = true
	if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
		LxDarknessLayer.active_instance.visible = true
		if LxDarknessLayer.active_instance.has_method("set_darkness"):
			LxDarknessLayer.active_instance.call("set_darkness", 0.0)
		var zf: Variant = LxDarknessLayer.active_instance.get("_zone_fades")
		if zf is Dictionary:
			for zk: String in ["plaza", "orchard", "observatory", "bridge", "east_woods", "bell_crown"]:
				(zf as Dictionary)[zk] = 1.0
	if Lx.camera != null and is_instance_valid(Lx.camera):
		Lx.camera.set_cinematic_focus((SUNDIAL_POS + CLOAK_POS) * 0.5 + Vector2(0.0, -10.0), 0.1)


## Marks the finale complete & Bell Isle bathed in first dawn (also used on continued saves; LxEpilogueBridge).
static func apply_dawn_state() -> void:
	LxEpilogueBridge.apply_dawn_state()


func _on_cloak_taken() -> void:
	if stage == "plaza_wait" or stage == "landing":
		_enter_stage("pickup")


func _begin_pickup_stage() -> void:
	stage = "pickup"
	t = 0.0
	_fired.clear()
	apply_dawn_state()
	if Lx.state != null:
		Lx.state.story_flags[LxFinale.FLAG_CLOAK] = true
		Lx.state.story_flags[LxFinale.FLAG_CLOAK_ON] = true
	LxHoodCloak.set_keeper_cloak(true, _live_wick())
	# Unlock THE KEEPER in Luxel Arcade immediately & persist to arcade.cfg
	LxArcade.put("chars", "keeper", true)
	LxArcade.flush()
	if Lx.events != null:
		Lx.events.save_requested.emit("fin_cloak")
	_sfx("prop_rustle")
	_sfx("shrine_claimed")
	var w: LxWick = _live_wick()
	var at: Vector2 = w.global_position if w != null else CLOAK_POS
	_spawn_burst(at + Vector2(0.0, -10.0), "sky", 14)
	_spawn_burst(at + Vector2(0.0, -10.0), "gold", 10)
	if Lx.input != null:
		Lx.input.set_cinematic_hold(true)


func _open_thanks_card() -> void:
	if Lx.input != null:
		Lx.input.set_cinematic_hold(false)
	var demo: Node = LxDemoHunt.current.get_parent() if (LxDemoHunt.current != null and is_instance_valid(LxDemoHunt.current)) else null
	if demo != null and demo.has_method("show_thanks"):
		demo.call("show_thanks", false)
	else:
		_finish(false)


func _ensure_dawn_roam_music() -> void:
	var m := LxFinaleMusic.ensure(self)
	if m != null and m.current_cue() not in ["home", "dawn_roam"]:
		m.play("dawn_roam", 0.45)


func _finish(aborted: bool) -> void:
	if _finished:
		return
	_finished = true
	_restore_live_wick()
	_dawn_veil(true)
	if Lx.input != null:
		Lx.input.set_cinematic_hold(false)
	if LxCinematic.on():
		LxCinematic.end(0.0)
	_free_camera()
	var cb: Callable = _on_done
	_on_done = Callable()
	if _inst == self:
		_inst = null
	if cb.is_valid():
		cb.call()
	queue_free()


## FINALE3: the landing focused the camera on the plaza (Sundial + cloak) and nothing gave it back, so after
## EXPLORE / ROAM BELL ISLE it stayed on the island's centre. Control returns -> the camera follows Wick again.
func _free_camera() -> void:
	if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.is_cinematic():
		Lx.camera.clear_cinematic_focus(0.6)


func _dawn_veil(on: bool) -> void:
	if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
		LxDarknessLayer.active_instance.visible = on


func _restore_live_wick() -> void:
	if _hidden_live_wick:
		_hidden_live_wick = false
		var w: LxWick = _live_wick()
		if w != null:
			w.visible = true


func _live_wick() -> LxWick:
	if Lx.player is LxWick and is_instance_valid(Lx.player):
		_wick = Lx.player as LxWick
	return _wick if is_instance_valid(_wick) else null


func _live_region() -> Node:
	if Lx.world != null and is_instance_valid(Lx.world):
		_region = Lx.world
	return _region if is_instance_valid(_region) else null


func _once(key: String) -> bool:
	var first: bool = not _fired.has(key)
	_fired[key] = true
	return first


func _sfx(id: String) -> void:
	if Lx.events != null:
		var w: LxWick = _live_wick()
		Lx.events.sfx_requested.emit(id, w.global_position if w != null else Vector2.ZERO, false)


func _spawn_burst(at: Vector2, col: String, n: int) -> void:
	for i: int in n:
		var a: float = TAU * float(i) / float(maxi(1, n)) + float(i % 3) * 0.15
		var sp: float = 24.0 + float(i % 4) * 14.0
		_motes.append({"p": at, "v": Vector2(cos(a) * sp, sin(a) * sp * 0.7 - 16.0), "t": 0.0, "dur": 0.65 + float(i % 3) * 0.12, "col": col})


func _step_motes(dt: float) -> void:
	for i: int in range(_motes.size() - 1, -1, -1):
		var m: Dictionary = _motes[i]
		m["t"] = float(m["t"]) + dt
		if float(m["t"]) >= float(m["dur"]):
			_motes.remove_at(i)
			continue
		var v: Vector2 = (m["v"] as Vector2) * maxf(0.0, 1.0 - 2.6 * dt)
		m["v"] = v
		m["p"] = (m["p"] as Vector2) + v * dt


# DRAWING CALLBACKS

func draw_screen(ci: CanvasItem) -> void:
	var reduced: bool = LxHudFx.flash_reduced()
	match stage:
		"afterimage":
			LxEpilogueDraw.draw_afterimage(ci, t, reduced, _wick_sheet)
		"descent":
			LxEpilogueDraw.draw_descent(ci, t, _wick_sheet, reduced)
		"landing":
			# Golden dawn veil parting smoothly over the live Sundial Plaza (7.50 .. 8.55 s)
			var veil: float = 1.0 - LxEpilogueDraw._u(t, T_HOME_LAND_XFADE, T_HOME_LAND_XFADE + 1.05)
			var sr: Rect2 = LxView.screen_rect(ci)
			LxKeeperCloakFx.draw_dawn_grade(ci, sr, 1.0 - 0.6 * LxEpilogueDraw._u(t, T_HOME_TOUCHDOWN, T_HOME_END), t, reduced)
			if veil > 0.01:
				ci.draw_rect(sr.grow(2.0), Color(LxPalette.color("apricot" if not reduced else "gold"), veil))


func draw_world(ci: CanvasItem) -> void:
	var reduced: bool = LxHudFx.flash_reduced()
	if stage == "landing":
		# Wick descending onto Sundial Plaza (7.50 .. 9.00 s) with folding moth wings
		if t < T_HOME_TOUCHDOWN:
			var u: float = LxEpilogueDraw._u(t, T_HOME_LAND_XFADE, T_HOME_TOUCHDOWN)
			var wp := Vector2(SUNDIAL_POS.x + sin(u * PI) * 5.0, lerpf(SUNDIAL_POS.y - 54.0, SUNDIAL_POS.y, u))
			var wing_open: float = clampf(1.0 - maxf(0.0, (u - 0.65) / 0.35), 0.0, 1.0)
			# Soft landing shadow growing on the stone below
			LxEpilogueDraw._oval(ci, SUNDIAL_POS.x, SUNDIAL_POS.y + 1.0, 4.0 + 5.0 * u, 2.0 + 1.5 * u, Color(LxPalette.color("void"), 0.35 * u))
			LxEpilogueDraw.draw_descend_wick(ci, wp, t, _wick_sheet, reduced, wing_open)
		# Keeper's cloak drifting down like a leaf onto Sundial Plaza (11.25 .. 14.25 s)
		if t >= T_HOME_CLOAK_FALL and t < T_HOME_CLOAK_SETTLE:
			var cu: float = clampf((t - T_HOME_CLOAK_FALL) / (T_HOME_CLOAK_SETTLE - T_HOME_CLOAK_FALL), 0.0, 1.0)
			var sway: float = sin(cu * TAU * 1.35) * (1.0 - cu * 0.85)
			var cp := Vector2(CLOAK_POS.x + sway * 24.0, lerpf(CLOAK_POS.y - 108.0, CLOAK_POS.y, LxEpilogueDraw._s(cu)))
			LxEpilogueDraw._oval(ci, CLOAK_POS.x + sway * 10.0, CLOAK_POS.y + 3.0, 3.0 + 8.0 * cu, 1.5 + 2.0 * cu, Color(LxPalette.color("void"), 0.4 * cu))
			LxEpilogueDraw.draw_cloak_item(ci, cp, sway, false, t, reduced)
	# Pickup & landing sparkle motes
	for m: Dictionary in _motes:
		var a: float = clampf(1.0 - float(m["t"]) / float(m["dur"]), 0.0, 1.0)
		var p: Vector2 = (m["p"] as Vector2).round()
		ci.draw_rect(Rect2(p, Vector2(2.0, 2.0) if a > 0.45 else Vector2.ONE), Color(LxPalette.color(str(m["col"])), a))


func draw_ui(ci: CanvasItem) -> void:
	var reduced: bool = LxHudFx.flash_reduced()
	if stage == "card_cloak":
		LxEpilogueDraw.draw_cloak_card(ci, t, reduced)
	elif stage == "card_arcade":
		LxEpilogueDraw.draw_arcade_notice(ci, t, reduced)
	if _skip_hold > 0.01:
		LxEpilogueDraw.draw_skip_bar(ci, _skip_hold / SKIP_HOLD_S)


class _DrawRelay extends Node2D:
	var owner_ep: Object = null
	var fn: String = ""
	func _draw() -> void:
		if owner_ep != null and not fn.is_empty():
			owner_ep.call(fn, self)
