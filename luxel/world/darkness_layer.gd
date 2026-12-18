class_name LxDarknessLayer
extends CanvasLayer
## Smooth feathered twilight overlay with biome-aware Last Light grading,
## dual-frequency candlelight flicker, reactive combat/discovery light bursts,
## relit zone transitions, subtle corner vignette, and an expanding dawn wave.

const DARKNESS_SHADER: Shader = preload("res://luxel/world/darkness.gdshader")
const VIEW_SIZE: Vector2 = Vector2(320.0, 180.0)
const MAX_LIGHTS: int = 24
const MAX_LIT_ZONES: int = 8
const MAX_BURST_LIGHTS: int = 12
const BELL_TONES: Array[String] = ["dawn", "dusk", "war"]
const BELL_LIGHT_SECONDS: Array[float] = [4.0, 3.5, 5.5]
const BELL_RELEASE_S: float = 0.75
const TINT_LERP_S: float = 0.6
const DEFAULT_TINT: Vector3 = Vector3(0.60, 0.58, 0.78)
## Bell Isle night depth outside every light (N3). 0.82 + 0.56 * 0.20 = 0.93 of the way to the night colour.
const NIGHT_BASE: float = 0.88 # was 0.82 (Marwan, 2026-12-04: the environment a bit darker, to match the dark foes)
const LIT_LEVEL: float = 0.30 # Bell Isle: the darkness left when every light of a place is lit (0 = full day)
const INDOOR_POOL_R: float = 0.72 # Bell Isle interiors: a room lamp's pool radius and strength against outdoors (1.0 = as before)
const INDOOR_POOL_I: float = 0.80

const BIOME_TINTS: Dictionary = {
	0: Vector3(0.72, 0.64, 0.78), # Wick House Hub: warm candlelit hearth interior
	1: Vector3(0.64, 0.58, 0.78), # Bell Isle: luminous warm dusk indigo
	2: Vector3(0.48, 0.68, 0.84), # Tidewater Harbor: crisp moonlit oceanic teal
	3: Vector3(0.56, 0.76, 0.72), # Thornwood Hollow: vibrant nocturnal forest emerald
	4: Vector3(0.58, 0.70, 0.80), # Mirefen Gardens: luminous moonlit rose-teal lagoon
	5: Vector3(0.50, 0.58, 0.88), # Starfall Observatory: rich royal astral sapphire
	6: Vector3(0.74, 0.50, 0.60), # Ashen Kiln: warm glowing volcanic hearth-crimson
	7: Vector3(0.46, 0.56, 0.78), # Moon Shoals: deeper slate-moonlight for crisp figure-ground contrast
	8: Vector3(0.62, 0.56, 0.78), # The Long Night: readable eclipsed plum-twilight
}

static var active_instance: LxDarknessLayer = null

var darkness_strength: float = 0.36
var vignette_strength: float = 0.08
var wave_active: bool = false
var wave_origin: Vector2 = Vector2.ZERO
var wave_radius: float = 0.0

var _veil: ColorRect = null
var _copy: BackBufferCopy = null # PERF: the veil's screen copy covers its own rect, not the whole window
var _mat: ShaderMaterial = null
var _clock: float = 0.0
var _wave_speed: float = 280.0
var _wave_max_radius: float = 1600.0
var _zone_fades: Dictionary = {}
var _current_tint: Vector3 = DEFAULT_TINT
var _from_tint: Vector3 = DEFAULT_TINT
var _target_tint: Vector3 = DEFAULT_TINT
var _tint_t: float = 1.0
var _tint_ready: bool = false
var _trans_fade: float = 0.0
var _trans_speed: float = 4.5
var _phase_flash: float = 0.0
var _focus_flash: float = 0.0
var _beacon_lift: float = 0.0
var _night_depth: float = 0.0
var _lift: LxLightLift = LxLightLift.new() # D5: light runs out from each lit source (DIMLIGHT: pools only, no flood)
var _sanctum_cleared: bool = false
var _boss_phase: int = 0
var _boss_vig: float = 0.0
var _burst_lights: Array[Dictionary] = []
var _bound_events: LxEventBus = null
var _demo_lighting: bool = false
## One visual wave per tone. XY is its world origin, Z its start, W its end.
var _bell_light_times := PackedVector4Array([Vector4.ZERO, Vector4.ZERO, Vector4.ZERO])
var _bell_lights := PackedVector4Array([Vector4.ZERO, Vector4.ZERO, Vector4.ZERO])
var _bell_ride: Array[Dictionary] = [{}, {}, {}] # Dusk's night rides its bell's ring wave (LxBellNight, D4J 2026-12-05)
var light_frame: LxLightFrame = LxLightFrame.new() # big screens A3: per rendered frame, the lights where their owners are drawn

func _ready() -> void:
	layer = 5
	active_instance = self
	_ensure_veil()
	LxLightField.attach(self) # big screens C: the light field and the split composite (WP_C.md)
	_sync_events()
	var sounds := LxAmbientSounds.new() # N3: Bell Isle's room beds, resting music and far one-shots
	sounds.name = "AmbientSounds"
	add_child(sounds)

func _process(_d: float) -> void: light_frame.apply(); LxActorLight.apply(_mat, self) # big screens A3 (no-op unless LxInterp is on); Wick lit as where he stands
func _exit_tree() -> void:
	if active_instance == self:
		active_instance = null
	_set_events(_bound_events, false)
	_bound_events = null

func _ensure_veil() -> void:
	if _veil != null:
		return
	_mat = ShaderMaterial.new()
	_mat.shader = DARKNESS_SHADER
	_veil = ColorRect.new()
	_veil.name = "TwilightVeil"
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.position = Vector2.ZERO
	_veil.size = VIEW_SIZE
	_veil.color = LxPalette.PAL["cream"] as Color
	_veil.material = _mat
	_copy = BackBufferCopy.new()
	_copy.copy_mode = BackBufferCopy.COPY_MODE_RECT
	add_child(_copy)
	add_child(_veil)

func _sync_events() -> void:
	if Lx.events == null or not is_instance_valid(Lx.events) or _bound_events == Lx.events:
		return
	_set_events(_bound_events, false)
	_bound_events = Lx.events
	_set_events(_bound_events, true)

func _set_events(ev: LxEventBus, bind: bool) -> void:
	if ev == null or not is_instance_valid(ev):
		return
	var pairs: Array = [
		[&"enemy_hit", _on_enemy_hit], [&"enemy_killed", _on_enemy_killed], [&"lantern_hung", _on_lantern_hung],
		[&"lantern_caught", _on_lantern_caught], [&"lantern_struck", _on_lantern_struck],
		[&"beacon_lit", _on_beacon_lit], [&"waystone_lit", _on_waystone_lit],
		[&"shrine_claimed", _on_shrine_claimed], [&"seal_broken", _on_seal_broken],
		[&"boss_phase_changed", _on_boss_phase_changed],
		[&"boss_defeated", _on_boss_defeated], [&"great_lamp_relit", _on_great_lamp_relit],
		[&"ember_piece_collected", _on_ember_piece], [&"upgrade_purchased", _on_upgrade_purchased],
		[&"player_healed", _on_player_healed], [&"shard_collected", _on_shard_collected],
	]
	for pair: Array in pairs:
		var sig: StringName = pair[0] as StringName
		var cb: Callable = pair[1] as Callable
		if bind and not ev.is_connected(sig, cb):
			ev.connect(sig, cb)
		elif not bind and ev.is_connected(sig, cb):
			ev.disconnect(sig, cb)

func set_darkness(strength: float) -> void:
	darkness_strength = clampf(strength, 0.0, 1.0)

func reset_zones() -> void:
	_zone_fades.clear()
	_burst_lights.clear()
	_sanctum_cleared = false
	_boss_phase = 0
	_boss_vig = 0.0
	_bell_light_times.fill(Vector4.ZERO)

func ring_demo_bell(tone: String, pos: Vector2, region: Node, wave: Object = null) -> bool:
	if not _demo_lighting or region != Lx.world:
		return false
	var slot: int = BELL_TONES.find(tone)
	if slot < 0:
		return false
	if _bell_light_times[slot].w > _clock and _clock - _bell_light_times[slot].z < 0.65:
		return true
	for i: int in BELL_TONES.size():
		if i != slot and _bell_light_times[i].w > _clock:
			var previous: Vector4 = _bell_light_times[i]
			previous.w = minf(previous.w, _clock + BELL_RELEASE_S)
			_bell_light_times[i] = previous
	if tone == "war": # War is a shockwave on the floor (LxRingWave), never a tint over the screen (Marwan, 2026-12-01)
		return false
	_bell_ride[slot] = LxBellNight.ride(tone, wave)
	_bell_light_times[slot] = Vector4(pos.x, pos.y, _clock, _clock + BELL_LIGHT_SECONDS[slot] + LxBellNight.hold_extra(_bell_ride[slot]))
	return true

func _sync_demo_lighting(flash_reduced: bool, dt: float = 0.0) -> void:
	for i: int in BELL_TONES.size():
		var timing: Vector4 = _bell_light_times[i]
		if timing.w <= _clock:
			_bell_lights[i] = Vector4.ZERO
			continue
		var age: float = _clock - timing.z
		var rise: float = smoothstep(0.0, 0.28 if flash_reduced else 0.18, age)
		var tail: float = smoothstep(0.0, BELL_RELEASE_S, timing.w - _clock)
		var reach: float = 154.0 if i == 0 else 420.0
		var radius: float = minf(reach, 8.0 + age * 260.0)
		radius = LxBellNight.radius(_bell_ride[i], reach, radius, dt)
		_bell_lights[i] = Vector4(timing.x, timing.y, radius, rise * tail * (0.68 if flash_reduced else 1.0))
	_mat.set_shader_parameter("bell_lights", _bell_lights)

func trigger_dawn_wave(origin: Vector2, speed: float = 280.0, max_radius: float = 1600.0) -> void:
	wave_active = true
	wave_origin = origin
	wave_radius = 0.0
	_wave_speed = maxf(20.0, speed)
	_wave_max_radius = maxf(100.0, max_radius)

func stop_dawn_wave() -> void:
	wave_active = false
	wave_radius = 0.0

func trigger_transition_fade(dur: float = 0.22) -> void:
	var flash_red: bool = Lx.save != null and bool(Lx.save.settings.get("flash_reduction", false))
	_trans_fade = 0.65 if flash_red else 0.92
	_trans_speed = _trans_fade / maxf(0.08, dur * (0.7 if flash_red else 1.0))

func trigger_focus_flash(strength: float = 0.85) -> void:
	var flash_red: bool = Lx.save != null and bool(Lx.save.settings.get("flash_reduction", false))
	_focus_flash = maxf(_focus_flash, strength * (0.35 if flash_red else 1.0))

func add_burst_light(pos: Vector2, radius: float, intensity: float, duration: float) -> void:
	if _burst_lights.size() >= MAX_BURST_LIGHTS:
		_burst_lights.pop_front()
	_burst_lights.append({
		"pos": pos, "r": maxf(8.0, radius),
		"i": clampf(intensity, 0.1, 2.0), "age": 0.0, "dur": clampf(duration, 0.08, 1.2),
	})

func sync(dt: float, region: LxRegionLoader = null, extra_lights: Array[Vector4] = []) -> void:
	_ensure_veil()
	if _mat == null:
		return
	if _bound_events != Lx.events:
		_sync_events()
	_clock += dt
	_boss_phase = _active_boss_phase(region)
	var relit_ow: bool = (not wave_active) and region != null and (not region.is_dungeon) and Lx.state != null and is_instance_valid(Lx.state) and Lx.state.relit_islands.has(region.current_island_id)
	var relit_dng: bool = (not wave_active) and region != null and region.is_dungeon and Lx.state != null and is_instance_valid(Lx.state) and Lx.state.relit_islands.has(region.current_island_id)
	var lit_b: int = 0 if (relit_ow or wave_active) else _lit_beacon_count(region)
	var flash_red: bool = LxHudFx.flash_reduced()
	_update_biome_tint(dt, region, lit_b, flash_red)
	_tick_burst_lights(dt)

	if wave_active:
		wave_radius += _wave_speed * dt
		if wave_radius >= _wave_max_radius:
			darkness_strength = maxf(0.0, darkness_strength - dt * 0.65)
			if darkness_strength <= 0.002:
				wave_active = false

	var veil_r: Rect2 = LxPresent.veil_rect(get_viewport(), VIEW_SIZE) # PERF: under the sharp fill only the view
	var view_sz: Vector2 = veil_r.size
	_veil.position = veil_r.position; _veil.size = view_sz; _copy.rect = veil_r
	view_sz = LxCinematic.world_view(view_sz) # a cutscene's zoom (CUT_CINEMA): the world the camera shows on the veil

	var cam_center: Vector2 = Lx.camera.global_position if (Lx.camera != null and is_instance_valid(Lx.camera)) else view_sz * 0.5
	var lit_b_lift: int = 0 if (_lift.spatial and region != null) else lit_b # DIMLIGHT: lit beacons never lift the whole place
	var target_lift: float = 0.14 if relit_ow else (0.17 if _sanctum_cleared else (0.09 if relit_dng else (0.032 * float(lit_b_lift))))
	_beacon_lift = move_toward(_beacon_lift, target_lift, dt * 0.16) if dt > 0.0 else target_lift
	var b_off: float = LxBiomeRules.active_instance.get_darkness_offset() if (LxBiomeRules.active_instance != null and is_instance_valid(LxBiomeRules.active_instance)) else 0.0
	var b_phase: float = LxBiomeRules.active_instance.get_shader_phase() if (LxBiomeRules.active_instance != null and is_instance_valid(LxBiomeRules.active_instance)) else 0.5
	var b_id: int = region.current_island_id if (region != null and region.current_island_id >= 0) else 1
	# Bell Isle's night look (lantern pool, bell moods) in the full game and the demo alike; only the full game's relit
	# (dawn) Bell Isle, which the demo never reaches, keeps the old lifted lighting. (The name predates the full game.)
	var bell_relit: bool = Lx.state != null and is_instance_valid(Lx.state) and Lx.state.relit_islands.has(b_id)
	_demo_lighting = region != null and b_id == LxDemo.ISLAND and not bell_relit
	if _mat.shader != LxLightRefine.shader_for(_demo_lighting, DARKNESS_SHADER): _mat.shader = LxLightRefine.shader_for(_demo_lighting, DARKNESS_SHADER) # D11 refine, the default (`-- look=today` for the look before)
	var is_dng: bool = region != null and region.is_dungeon
	var max_dark: float = 0.24 if b_id == 0 else (0.38 if is_dng else 0.44)
	var eff_dark: float = clampf((darkness_strength + b_off) * 0.58 - _beacon_lift, 0.0, max_dark)
	if _demo_lighting:
		# N3 (2026-12-04): a deeper night outside the light (was 0.58 + d * 0.30, clamp 0.48-0.90). Knob: NIGHT_BASE.
		eff_dark = clampf(NIGHT_BASE + darkness_strength * 0.20 + b_off * 0.50 - _beacon_lift * 0.65, 0.60, 0.97)
		_sync_demo_lighting(flash_red, dt)
	# A place starts as dark as the Dusk bell's night and its own lights lift it: light them all and it is lit up
	# (Marwan, 2026-12-04; LIT_LEVEL is how light "all lit" is). See _lit_progress.
	# D5: outdoors where a place has beacons the lift is spatial (LxLightLift: per source, run out as a front; the
	# shader lifts each pixel by the lights near it). Elsewhere one share for the place, eased in.
	if _demo_lighting: _lift.update(dt, region)
	else: _lift.spatial = false
	var spatial: bool = _demo_lighting and _lift.spatial
	var lit_p: float = (_lift.lit_at(_player_pos()) if spatial else _lit_progress(region)) if _demo_lighting else 1.0
	var depth_t: float = (1.0 - lit_p) if _demo_lighting else 0.0
	_night_depth = depth_t if (spatial or dt <= 0.0) else move_toward(_night_depth, depth_t, dt * 0.35)
	if _demo_lighting and not spatial:
		eff_dark = lerpf(LIT_LEVEL, eff_dark, _night_depth)
		_mat.set_shader_parameter("darkness_strength", eff_dark)
	_lift.send(_mat)
	_mat.set_shader_parameter("lit_level", LIT_LEVEL)
	_mat.set_shader_parameter("night_depth", _night_depth)
	_mat.set_shader_parameter("demo_lighting", _demo_lighting)
	_mat.set_shader_parameter("indoor", 1.0 if is_dng else 0.0)
	LxSpookyLook.send(_mat, dt, region, is_dng, _demo_lighting) # D5 spooky night; revert: luxel/data/look.json enabled false
	LxFightFloor.send(_mat, dt, region, _demo_lighting) # D10 LITFLOOR: a fight lights its arena floor while its foes are awake
	var target_vig: float = 0.0
	if b_id >= 2 and _boss_phase >= 2:
		var fr_v: float = 0.65 if flash_red else 1.0
		target_vig = minf(float(_boss_phase - 1) * 0.03 * fr_v, maxf(0.0, 0.18 - vignette_strength))
	_boss_vig = move_toward(_boss_vig, target_vig, dt * 0.18) if dt > 0.0 else target_vig
	_mat.set_shader_parameter("cam_origin", (cam_center - view_sz * 0.5).round())
	_mat.set_shader_parameter("view_size", view_sz)
	_mat.set_shader_parameter("darkness_strength", eff_dark)
	_mat.set_shader_parameter("biome_tint", _current_tint)
	_mat.set_shader_parameter("biome_id", b_id)
	_mat.set_shader_parameter("biome_phase", clampf(b_phase, 0.0, 1.0))
	_mat.set_shader_parameter("vignette_strength", clampf(vignette_strength + _boss_vig, 0.0, 0.5))
	var dpulse: float = 0.0
	if Lx.state != null and is_instance_valid(Lx.state) and Lx.state.hearts > 0.0 and Lx.state.hearts <= 1.0:
		dpulse = 0.45 if flash_red else (0.52 + 0.48 * sin(_clock * 6.4))
	_mat.set_shader_parameter("danger_pulse", dpulse)
	if _trans_fade > 0.0 and dt > 0.0:
		_trans_fade = maxf(0.0, _trans_fade - _trans_speed * dt)
	if _phase_flash > 0.0 and dt > 0.0:
		_phase_flash = maxf(0.0, _phase_flash - dt * 1.85)
	if _focus_flash > 0.0 and dt > 0.0:
		_focus_flash = maxf(0.0, _focus_flash - dt * 3.4)
	_mat.set_shader_parameter("transition_fade", clampf(_trans_fade, 0.0, 1.0))
	_mat.set_shader_parameter("phase_flash", clampf(_phase_flash, 0.0, 1.0))
	_mat.set_shader_parameter("focus_flash", clampf(_focus_flash, 0.0, 1.0))
	_mat.set_shader_parameter("shader_clock", _clock)
	var use_shafts: float = (0.10 if _demo_lighting else 0.80) if is_dng else 0.0 # 0.22 before: interiors stay dark (2026-12-04)
	_mat.set_shader_parameter("dungeon_shafts", use_shafts)

	# Dual-frequency organic flame breath (calm gentle breath when flash_reduction is enabled)
	var flicker: float = (0.985 + 0.015 * sin(_clock * 2.4)) if flash_red else (0.955 + 0.030 * sin(_clock * 5.2) + 0.015 * sin(_clock * 13.7))
	if _demo_lighting:
		flicker = 0.993 + 0.007 * sin(_clock * 2.4)
	var lights := PackedVector4Array()
	var lan_n: int = light_frame.player_lights(lights, flicker, is_dng, _demo_lighting) # Wick's lantern lights, then Pip's
	_mat.set_shader_parameter("lantern_count", lan_n if _demo_lighting else 0)

	var candidates: Array[Dictionary] = []
	for b: Dictionary in _burst_lights:
		var bpos: Vector2 = b["pos"] as Vector2
		var u: float = clampf(float(b["age"]) / maxf(0.01, float(b["dur"])), 0.0, 1.0)
		var br: float = float(b["r"]) * (0.62 + 0.38 * (1.0 - u))
		var bi: float = float(b["i"]) * (1.0 - u) * (1.0 - u)
		var lim_b: float = 320.0 + br
		var d2_b: float = bpos.distance_squared_to(cam_center)
		if bi > 0.02 and d2_b <= lim_b * lim_b:
			candidates.append({"d": d2_b - 1800.0, "v": Vector4(bpos.x, bpos.y, br, bi), "c": LxLightRefine.TINT_SOFT})

	if region != null:
		for pool: Vector4 in (LxLightRefine.fixture_pools(region) if (LxLightRefine.on and _demo_lighting) else region.get_light_pools()):
			if pool.z <= 1.0 or pool.w <= 0.001:
				continue
			var p := Vector2(pool.x, pool.y)
			var lim_p: float = 340.0 + pool.z
			var d2_p: float = p.distance_squared_to(cam_center)
			if d2_p <= lim_p * lim_p:
				# Indoors the dark stays (Marwan, 2026-12-04: "the dark ambient environment remains even inside ... we start
				# completely dark, and we just light up the island"): a room's lamps are small candle pools, not room light.
				var in_k: Vector2 = Vector2(INDOOR_POOL_R, INDOOR_POOL_I) if (is_dng and _demo_lighting) else Vector2.ONE
				candidates.append({"d": d2_p, "v": Vector4(pool.x, pool.y, pool.z * flicker * in_k.x, pool.w * in_k.y)})
		for e: LxEnemyBrain in region.get_enemies():
			if e != null and is_instance_valid(e) and e.is_alive() and e.is_boss and not (LxLightRefine.on and _demo_lighting and e.kind != "chandelier"):
				var bp: Vector2 = e.global_position + Vector2(0.0, -10.0)
				var d2_e: float = bp.distance_squared_to(cam_center)
				if d2_e <= 102400.0:
					var ph_b: float = float(maxi(0, e.phase - 1))
					candidates.append({"d": d2_e - 2400.0, "v": Vector4(bp.x, bp.y, (70.0 + ph_b * 10.0) * flicker, 0.94 + ph_b * 0.12), "o": e})

	if LxBiomeRules.active_instance != null and is_instance_valid(LxBiomeRules.active_instance):
		for bpool: Vector4 in LxBiomeRules.active_instance.get_light_pools():
			var bp2 := Vector2(bpool.x, bpool.y)
			var lim_br: float = 320.0 + bpool.z
			var d2_br: float = bp2.distance_squared_to(cam_center)
			if d2_br <= lim_br * lim_br:
				candidates.append({"d": d2_br - 800.0, "v": bpool})
	if region != null and not region.is_dungeon:
		var dpts: Array[Vector2] = []
		if b_id == 1 and LxBellChimes.active_instance != null and is_instance_valid(LxBellChimes.active_instance):
			dpts = LxBellChimes.active_instance.get_found_positions()
		elif b_id >= 2 and LxBiomeDiscoveries.active_instance != null and is_instance_valid(LxBiomeDiscoveries.active_instance):
			dpts = LxBiomeDiscoveries.active_instance.get_found_positions()
		var harm_d: bool = Lx.state != null and bool(Lx.state.story_flags.get("disc_all_%d" % b_id, false))
		var dr_d: float = (48.0 if harm_d else 36.0) * flicker
		var di_d: float = 0.72 if harm_d else 0.52
		for dp: Vector2 in dpts:
			var d2_dp: float = dp.distance_squared_to(cam_center)
			if d2_dp <= 90000.0:
				candidates.append({"d": d2_dp + 1200.0, "v": Vector4(dp.x, dp.y - 6.0, dr_d, di_d)})
		if relit_ow:
			var kp: Vector2 = _interactable_pos("door_ward_barrier" if b_id == 1 else "door_dungeon_%d" % b_id, "door")
			var d2_kp: float = kp.distance_squared_to(cam_center)
			if kp != Vector2.ZERO and d2_kp <= 102400.0:
				candidates.append({"d": d2_kp + 600.0, "v": Vector4(kp.x, kp.y - 28.0, 88.0 * flicker, 0.96)})
	if LxPortalFx.active_instance != null and is_instance_valid(LxPortalFx.active_instance):
		for ppool: Vector4 in LxPortalFx.active_instance.get_light_pools():
			var pp_v := Vector2(ppool.x, ppool.y)
			var lim_pp: float = 300.0 + ppool.z
			var d2_pp: float = pp_v.distance_squared_to(cam_center)
			if d2_pp <= lim_pp * lim_pp:
				candidates.append({"d": d2_pp + 900.0, "v": Vector4(ppool.x, ppool.y, ppool.z * flicker, ppool.w)})
	if region != null and region.has_method("get_firefly_light_pools"):
		for fpool: Vector4 in (region.call("get_firefly_light_pools") as Array):
			if fpool.z <= 1.0 or fpool.w <= 0.001: continue
			var fp_v := Vector2(fpool.x, fpool.y)
			var lim_fp: float = 300.0 + fpool.z
			var d2_fp: float = fp_v.distance_squared_to(cam_center)
			if d2_fp <= lim_fp * lim_fp:
				candidates.append({"d": d2_fp + 400.0, "v": Vector4(fpool.x, fpool.y, fpool.z * flicker, fpool.w)})

	for extra: Vector4 in extra_lights:
		if extra.z <= 1.0 or extra.w <= 0.001:
			continue
		var ep := Vector2(extra.x, extra.y)
		var lim_ex: float = 300.0 + extra.z
		var d2_ex: float = ep.distance_squared_to(cam_center)
		if d2_ex <= lim_ex * lim_ex:
			candidates.append({"d": d2_ex + 2500.0, "v": extra})

	LxNightLightSources.append_move_candidates(candidates, cam_center)
	LxFoeLights.tick(self, region, candidates, cam_center, _demo_lighting, is_dng, dt) # D4H: foes' moon rims and stolen-light pools

	if candidates.size() > MAX_LIGHTS - lights.size():
		candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["d"]) < float(b["d"]))
	var base_n: int = lights.size()
	for entry: Dictionary in candidates:
		if lights.size() >= MAX_LIGHTS:
			break
		lights.append(entry["v"] as Vector4)
		light_frame.own(entry.get("o", null))

	var lcount: int = mini(lights.size(), MAX_LIGHTS)
	lights.resize(MAX_LIGHTS)
	_mat.set_shader_parameter("lights", lights)
	_mat.set_shader_parameter("light_count", lcount)
	if LxLightRefine.on: LxLightRefine.send(_mat, region, lights, lcount, base_n, int(_mat.get_shader_parameter("lantern_count")), candidates, is_dng)
	light_frame.capture(_mat, lights, lcount, view_sz)

	var zrects := PackedVector4Array()
	var zfades := PackedFloat32Array()
	if region != null:
		var reg_zones: Array[Dictionary] = region.get_zones()
		if not reg_zones.is_empty():
			var isl_relit: bool = Lx.state != null and Lx.state.relit_islands.has(region.current_island_id)
			var lit_zmap: Dictionary = {}
			if not isl_relit and not _lift.spatial: # DIMLIGHT: a lit beacon never lights its zones (no flood)
				for it: LxInteractable in region.get_interactables():
					if it != null and it.kind == "beacon" and (it.get("lit") == true):
						var bz: String = str(it.props.get("zone", ""))
						if not bz.is_empty(): lit_zmap[bz] = true
						var rz: Variant = it.props.get("relit_zones", [])
						if rz is Array:
							for rzv: Variant in (rz as Array): lit_zmap[str(rzv)] = true
			for z: Dictionary in reg_zones:
				var zid: String = str(z.get("id", ""))
				if zid.is_empty(): continue
				var z_lit: bool = isl_relit or not bool(z.get("dark", true)) or lit_zmap.has(zid)
				var target: float = 1.0 if z_lit else 0.0
				var cur: float = float(_zone_fades.get(zid, target))
				cur = move_toward(cur, target, dt * 1.15) if dt > 0.0 else target
				_zone_fades[zid] = cur
				if cur > 0.005 and zrects.size() < MAX_LIT_ZONES:
					var r: Rect2 = LxMapFormat.to_rect2(z.get("rect", []))
					zrects.append(Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
					zfades.append(clampf(cur, 0.0, 1.0))

	var zcount: int = mini(zrects.size(), MAX_LIT_ZONES)
	zrects.resize(MAX_LIT_ZONES)
	zfades.resize(MAX_LIT_ZONES)
	_mat.set_shader_parameter("lit_zones", zrects)
	_mat.set_shader_parameter("lit_zone_fade", zfades)
	_mat.set_shader_parameter("lit_zone_count", zcount)
	_mat.set_shader_parameter("wave_active", 1.0 if wave_active else 0.0)
	if wave_active:
		_mat.set_shader_parameter("wave_origin", wave_origin)
		_mat.set_shader_parameter("wave_radius", wave_radius)

func _update_biome_tint(dt: float, region: LxRegionLoader, lit_b: int = -1, flash_red: bool = false) -> void:
	var isl_id: int = 1
	if region != null and region.current_island_id >= 0:
		isl_id = region.current_island_id
	elif Lx.state != null and is_instance_valid(Lx.state) and Lx.state.island_id >= 0:
		isl_id = Lx.state.island_id
	var desired: Vector3 = BIOME_TINTS.get(clampi(isl_id, 0, 8), DEFAULT_TINT) as Vector3
	if region != null and not region.is_dungeon:
		if Lx.state != null and is_instance_valid(Lx.state) and Lx.state.relit_islands.has(isl_id):
			desired = desired.lerp(Vector3(0.58, 0.52, 0.66), 0.38)
		else:
			var lb: int = lit_b if lit_b >= 0 else _lit_beacon_count(region)
			if lb > 0:
				desired = desired.lerp(Vector3(0.58, 0.52, 0.66), 0.085 * float(lb))
	elif region != null and region.is_dungeon and (_sanctum_cleared or (Lx.state != null and is_instance_valid(Lx.state) and Lx.state.relit_islands.has(isl_id))):
		desired = desired.lerp(Vector3(0.58, 0.52, 0.66), 0.32 if _sanctum_cleared else 0.18)
	if isl_id >= 2 and _boss_phase >= 2:
		var fr_p: float = 0.65 if flash_red else 1.0
		if isl_id == 8 and _boss_phase >= 4:
			desired = desired.lerp(Vector3(0.76, 0.56, 0.64), 0.38 * fr_p)
		else:
			var avg: float = (desired.x + desired.y + desired.z) / 3.0
			var intense := Vector3(
				clampf((desired.x + (desired.x - avg) * 0.28) * 0.88, 0.38, 0.90),
				clampf((desired.y + (desired.y - avg) * 0.28) * 0.88, 0.38, 0.90),
				clampf((desired.z + (desired.z - avg) * 0.28) * 0.88, 0.38, 0.90)
			)
			var step: float = float(mini(_boss_phase - 1, 2))
			desired = desired.lerp(intense, clampf(0.45 * step * fr_p, 0.0, 0.90))
	if not _tint_ready:
		_current_tint = desired
		_from_tint = desired
		_target_tint = desired
		_tint_t = 1.0
		_tint_ready = true
		return
	if not desired.is_equal_approx(_target_tint):
		_from_tint = _current_tint
		_target_tint = desired
		_tint_t = 0.0
	if _tint_t < 1.0 and dt > 0.0:
		_tint_t = minf(1.0, _tint_t + dt / TINT_LERP_S)
		_current_tint = _from_tint.lerp(_target_tint, _tint_t * _tint_t * (3.0 - 2.0 * _tint_t))

func _active_boss_phase(region: LxRegionLoader) -> int:
	if region == null or not region.has_method("get_enemies"):
		return 0
	var max_p: int = 0
	for e: LxEnemyBrain in region.get_enemies():
		if e != null and is_instance_valid(e) and e.is_alive() and e.is_boss:
			max_p = maxi(max_p, clampi(e.phase, 1, 4))
	return max_p

## How lit a place is, 0..1, by the share of its lights that are lit (LxLightLift.share_progress). Places with beacons
## light spatially instead (LxLightLift); checks still read this.
func _lit_progress(region: LxRegionLoader) -> float:
	return LxLightLift.share_progress(region)

func _lit_beacon_count(region: LxRegionLoader) -> int:
	if region == null or region.is_dungeon or not region.has_method("get_interactables"):
		return 0
	var items_v: Variant = region.call("get_interactables")
	if not (items_v is Array):
		return 0
	var n: int = 0
	for it: Variant in (items_v as Array):
		if it is LxBeacon and is_instance_valid(it) and (it as LxBeacon).lit:
			n += 1
	return mini(n, 3)

func _tick_burst_lights(dt: float) -> void:
	if dt <= 0.0 or _burst_lights.is_empty():
		return
	for i: int in range(_burst_lights.size() - 1, -1, -1):
		var b: Dictionary = _burst_lights[i]
		var age: float = float(b["age"]) + dt
		if age >= float(b["dur"]):
			_burst_lights.remove_at(i)
		else:
			b["age"] = age

func _player_pos() -> Vector2:
	return LxNightLightSources.player_pos()

func _interactable_pos(id: String, fallback_kind: String = "") -> Vector2:
	if Lx.world != null and is_instance_valid(Lx.world):
		if not id.is_empty() and Lx.world.has_method("find_interactable"):
			var it: Variant = Lx.world.call("find_interactable", id)
			if it is Node2D and is_instance_valid(it):
				return (it as Node2D).global_position
		if not fallback_kind.is_empty() and Lx.world.has_method("get_interactables"):
			var arr: Variant = Lx.world.call("get_interactables")
			if arr is Array:
				for item: Variant in (arr as Array):
					if item is Node2D and is_instance_valid(item) and str((item as Object).get("kind")) == fallback_kind:
						return (item as Node2D).global_position
	return _player_pos()

func _boss_pos(boss_id: String) -> Vector2:
	if Lx.world != null and is_instance_valid(Lx.world) and Lx.world.has_method("get_enemies"):
		var enemies: Variant = Lx.world.call("get_enemies")
		if enemies is Array:
			for e: Variant in (enemies as Array):
				if e is Node2D and is_instance_valid(e) and (str((e as Object).get("kind")) == boss_id or (e as Object).get("is_boss") == true):
					return (e as Node2D).global_position
	return _player_pos()

func _on_enemy_hit(enemy: Object, _hit: Object, result: int) -> void:
	if result == 2 and enemy is Node2D and is_instance_valid(enemy):
		add_burst_light((enemy as Node2D).global_position + Vector2(0.0, -5.0), 66.0, 1.38 * _fr_scale(), 0.28)
func _on_enemy_killed(_e: Object, _k: String, pos: Vector2, opened: bool) -> void:
	if LxBossDeathBeat.holds(_e): return # D11 DEATHWAIT r3: a boss with a death beat: its beat lights the body
	add_burst_light(pos, 76.0 if opened else 54.0, (1.40 if opened else 1.05) * _fr_scale(), 0.42 if opened else 0.26)
	if opened: LxDamageFx.gust_arena(pos, 52.0, 55.0)
func _on_lantern_hung(pos: Vector2) -> void: add_burst_light(pos, 64.0, 1.22 * _fr_scale(), 0.28)
func _on_lantern_caught(pos: Vector2) -> void: add_burst_light(pos, 56.0, 1.12 * _fr_scale(), 0.22)
func _on_lantern_struck(pos: Vector2) -> void: add_burst_light(pos, 84.0, 1.48 * _fr_scale(), 0.36)
func _fr_scale() -> float: return 0.70 if (Lx.save != null and bool(Lx.save.settings.get("flash_reduction", false))) else 1.0
func _on_beacon_lit(_i: int, bid: String) -> void:
	if _i != 1: add_burst_light(_interactable_pos(bid, "beacon"), 124.0, 1.60 * _fr_scale(), 0.68) # Bell Isle: the ceremony's own
func _on_waystone_lit(_i: int, wid: String) -> void: add_burst_light(_interactable_pos(wid, "waystone"), 112.0, 1.50 * _fr_scale(), 0.60)
func _on_shrine_claimed(sid: String, _m: String) -> void:
	# D5: never on Wick. Bell Isle's Orchard beacon grants the dash as "shrine_dash", a shrine removed at load, and the
	# old player fallback flashed a 118 px light on Wick (the "beam out of Wick" Marwan saw). No shrine, no burst.
	var it: Variant = Lx.world.call("find_interactable", sid) if (Lx.world != null and is_instance_valid(Lx.world) and Lx.world.has_method("find_interactable")) else null
	if it is Node2D and is_instance_valid(it): add_burst_light((it as Node2D).global_position, 118.0, 1.55 * _fr_scale(), 0.64)
func _on_seal_broken(_i: int, sid: String) -> void:
	var p: Vector2 = _interactable_pos(sid, "obsidian_seal")
	if p != _player_pos(): add_burst_light(p, 104.0, 1.52 * _fr_scale(), 0.50) # D5: never a seal burst on Wick
func _on_boss_phase_changed(bid: String, _p: int) -> void:
	var bp: Vector2 = _boss_pos(bid)
	add_burst_light(bp, 112.0, 1.52 * _fr_scale(), 0.56)
	LxDamageFx.trigger_boss_phase_burst(bid, bp)
	var flash_red: bool = Lx.save != null and bool(Lx.save.settings.get("flash_reduction", false))
	_phase_flash = maxf(_phase_flash, 0.35 if flash_red else 0.95)
func _on_boss_defeated(bid: String, _i: int) -> void:
	if LxBossDeathBeat.running(): LxBossDeathBeat.after(Callable(self, "set").bind("_sanctum_cleared", true)); return # D11 DEATHWAIT r3: no 144 px light or gust; the room's lift after the beat
	_sanctum_cleared = true
	var bp: Vector2 = _boss_pos(bid)
	add_burst_light(bp, 144.0, 1.72 * _fr_scale(), 0.75)
	LxDamageFx.gust_arena(bp, 150.0, 145.0)
func _on_great_lamp_relit(_i: int) -> void: add_burst_light(_interactable_pos("great_lamp", "great_lamp"), 154.0, 1.80 * _fr_scale(), 0.75)
func _on_ember_piece(_total: int) -> void: add_burst_light(_player_pos(), 96.0, 1.45 * _fr_scale(), 0.52)
func _on_upgrade_purchased(_id: String, _rank: int) -> void: add_burst_light(_player_pos(), 108.0, 1.50 * _fr_scale(), 0.55)
func _on_player_healed(_a: float) -> void: add_burst_light(_player_pos(), 72.0, 1.25 * _fr_scale(), 0.36)
func _on_shard_collected(amount: int) -> void:
	if amount >= 10:
		add_burst_light(_player_pos(), 58.0, 1.15 * _fr_scale(), 0.26)
