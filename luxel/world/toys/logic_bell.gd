class_name LxBell
extends LxToy
## Resonant island bell (dawn / dusk / war) that emits an occluded LxRingWave when struck or rung.
## Supports Echo Clapper (Island 1 `item_echo_clapper` flag: throw/zip strikes emit a 1.4 s delayed
## second LxRingWave with a diegetic countdown ring) and relay chains (with anti-loop chain_ids).
## Props: tone ("dawn"|"dusk"|"war"), wave_radius (float), speed (float), cooldown (float),
## relay (bool), relay_delay (float s before a relay answers, default 0.08; from 0.5 s a countdown ring shows),
## echo_delay (float, default 1.4), echo_enabled (bool), target_id/target_ids.
## look "fork" + strike false (manor_r6): a tuning fork on a sounding box that only answers song (a relay you can't
## ring by hand: a bolt or throw just clinks off it); drawn by LxChoirForkDraw.

const DEFAULT_ECHO_DELAY: float = 1.4
const MAX_WAVES: int = 12

var tone: String = "dawn"
var wave_radius: float = 176.0
var wave_speed: float = 135.0
var cooldown: float = 0.45
var relay: bool = false
var ring_count: int = 0
var echo_count: int = 0
var echo_delay_s: float = DEFAULT_ECHO_DELAY

var _cd_left: float = 0.0
var _swing_t: float = 0.0
var _relay_delay: float = -1.0
var relay_delay_s: float = 0.08
var _relay_chain: PackedStringArray = PackedStringArray()
var _clapper_echo_left: float = -1.0
var _clapper_echo_total: float = DEFAULT_ECHO_DELAY
var _waves: Array[LxRingWave] = []
var _tink_t: float = 0.0
var _tower: bool = false # look "tower" (D6 POLISH): sways while idle, so it redraws every tick


func _toy_setup() -> void:
	kind = "bell"
	_tower = str(props.get("look", "")) == "tower"
	tone = str(props.get("tone", "dawn")).strip_edges().to_lower()
	if tone not in ["dawn", "dusk", "war"]:
		tone = "dawn"
	wave_radius = maxf(32.0, float(props.get("wave_radius", props.get("range", 176.0))))
	wave_speed = maxf(32.0, float(props.get("speed", 135.0)))
	cooldown = maxf(0.15, float(props.get("cooldown", 0.45)))
	relay = bool(props.get("relay", false))
	relay_delay_s = clampf(float(props.get("relay_delay", 0.08)), 0.0, 6.0)
	echo_delay_s = maxf(0.2, float(props.get("echo_delay", DEFAULT_ECHO_DELAY)))
	radius = maxf(12.0, radius)
	_cd_left = 0.0
	_swing_t = 0.0
	_relay_delay = -1.0
	_relay_chain = PackedStringArray()
	_clapper_echo_left = -1.0
	_clapper_echo_total = echo_delay_s
	_clear_waves()
	queue_redraw()


func reset_toy() -> void:
	_clear_waves()
	_cd_left = 0.0
	_swing_t = 0.0
	_relay_delay = -1.0
	_relay_chain = PackedStringArray()
	_clapper_echo_left = -1.0
	if not persist and powered:
		set_powered(false)
		_notify_linked_targets(false)
	queue_redraw()


func _clear_waves() -> void:
	for w: LxRingWave in _waves:
		if w != null and is_instance_valid(w):
			w.queue_free()
	_waves.clear()


func is_echo_armed() -> bool:
	return _clapper_echo_left > 0.0


func has_echo_clapper() -> bool:
	if bool(props.get("echo_enabled", false)):
		return true
	return island_id == 1 and Lx.state != null and bool(Lx.state.story_flags.get("item_echo_clapper", false))


func tick(dt: float) -> void:
	super.tick(dt)
	_tick_island1_rule(dt)
	var dirty: bool = _tower and is_visible_in_tree()
	if _cd_left > 0.0:
		_cd_left = maxf(0.0, _cd_left - dt)
	if _swing_t > 0.0:
		_swing_t = maxf(0.0, _swing_t - dt)
		dirty = true
	if _tink_t > 0.0:
		_tink_t = maxf(0.0, _tink_t - dt)
		dirty = true
	if _relay_delay >= 0.0:
		_relay_delay -= dt
		dirty = dirty or relay_delay_s >= 0.5
		if _relay_delay <= 0.0:
			_relay_delay = -1.0
			var ch: PackedStringArray = _relay_chain.duplicate()
			_relay_chain = PackedStringArray()
			ring(false, ch)
	if _clapper_echo_left > 0.0:
		_clapper_echo_left -= dt
		dirty = true
		if _clapper_echo_left <= 0.0:
			_clapper_echo_left = -1.0
			ring(true)
	for i: int in range(_waves.size() - 1, -1, -1):
		var w: LxRingWave = _waves[i]
		if w == null or not is_instance_valid(w):
			_waves.remove_at(i)
			continue
		w.tick(dt)
		if w.done:
			w.queue_free()
			_waves.remove_at(i)
	if dirty:
		queue_redraw()


func _tick_island1_rule(dt: float) -> void:
	if island_id == 1 and Lx.world == region and region != null:
		var rnode: Node = region.get_node_or_null("Island1RuleOverlay")
		if rnode != null and rnode.has_method("tick_from_toy"):
			rnode.call("tick_from_toy", self, dt)


func on_hit(hit: LxHit) -> bool:
	if hit == null or not active or _cd_left > 0.0:
		return false
	if not _strikeable():
		if hit.source in ["bolt", "prism_bolt", "throw", "zip"]:
			_tink_t = 0.3
			_emit_sfx("bolt_chip")
			queue_redraw()
			return true
		return false
	if hit.source in ["bolt", "prism_bolt", "beam", "throw", "recall", "zip", "sunflare"]:
		ring(false)
		if hit.source in ["throw", "zip"] and has_echo_clapper():
			_arm_echo_clapper()
		return true
	return false


func _arm_echo_clapper() -> void:
	_clapper_echo_total = echo_delay_s
	_clapper_echo_left = echo_delay_s
	_emit_sfx(_pick_sfx("echo_clapper_pulse", "prop_chime"))
	queue_redraw()


func _strikeable() -> bool:
	return bool(props.get("strike", true))


func interact(_actor: Node = null) -> bool:
	if not active or _cd_left > 0.0 or not _strikeable():
		return false
	ring(false)
	return true


func on_ring(in_tone: String, _dir: Vector2) -> void:
	_accept_relay(in_tone, PackedStringArray())


func on_ring_wave(wave: LxRingWave, in_tone: String, _dir: Vector2) -> void:
	if wave != null and not id.is_empty() and wave.chain_ids.has(id):
		return
	_accept_relay(in_tone, wave.chain_ids if wave != null else PackedStringArray())


func _accept_relay(in_tone: String, in_chain: PackedStringArray) -> void:
	if not active or not relay or _cd_left > 0.0 or _relay_delay >= 0.0:
		return
	if in_tone == tone or bool(props.get("relay_any_tone", false)):
		_relay_chain = in_chain.duplicate()
		_relay_delay = relay_delay_s
		if str(props.get("look", "")) == "fork":
			_emit_sfx("prop_chime")
		queue_redraw()


func ring(is_echo_wave: bool = false, in_chain: PackedStringArray = PackedStringArray()) -> LxRingWave:
	if not is_echo_wave:
		_cd_left = cooldown
	_swing_t = 0.85
	ring_count += 1
	if is_echo_wave:
		echo_count += 1
	var wave := LxRingWave.new()
	var parent_n: Node = region if (region != null and is_instance_valid(region)) else get_parent()
	if parent_n != null:
		parent_n.add_child(wave)
	else:
		add_child(wave)
	wave.setup(pos, tone, region, wave_speed, wave_radius, id, is_echo_wave, in_chain)
	if _waves.size() >= MAX_WAVES:
		var old_w: LxRingWave = _waves[0]
		if is_instance_valid(old_w):
			old_w.queue_free()
		_waves.remove_at(0)
	_waves.append(wave)
	var sfx_id: String = _tone_sfx(is_echo_wave)
	_emit_sfx(sfx_id)
	_emit_gust(64.0, 42.0, Vector2(0.0, -8.0))
	if tone == "war" and not is_echo_wave and Lx.camera != null and Lx.camera.has_method("add_shake"):
		Lx.camera.call("add_shake", 0.3) # the shockwave leaves the bell with a jolt
	var lighting: LxDarknessLayer = LxDarknessLayer.active_instance
	if is_instance_valid(lighting) and not lighting.ring_demo_bell(tone, pos, region, wave): # Dusk's night rides this wave
		lighting.add_burst_light(pos, 62.0, 0.72 if LxHudFx.flash_reduced() else 1.08, 0.34)
	set_powered(true)
	_notify_linked_targets(true)
	if region != null and region.has_method("notify"):
		region.call("notify", "bell_rung", {"id": id, "tone": tone, "pos": pos, "echo": is_echo_wave})
	queue_redraw()
	return wave


func _tone_sfx(is_echo_wave: bool) -> String:
	if is_echo_wave:
		return _pick_sfx("echo_clapper_pulse", "prop_chime")
	if tone == "dawn":
		return _pick_sfx("bell_dawn_ring", "bell_toll")
	if tone == "dusk":
		return _pick_sfx("bell_dusk_ring", "clockwork_chime")
	return _pick_sfx("bell_war_ring", "bell_slam")


func _pick_sfx(preferred: String, fallback: String) -> String:
	if Lx.packs != null and not Lx.packs.sfx_cue(preferred).is_empty():
		return preferred
	return fallback


func get_active_waves() -> Array[LxRingWave]:
	return _waves


func get_interact_prompt() -> String:
	return "PROMPT_RING_BELL" if active and _strikeable() else ""


func get_light_pool() -> Vector4:
	if not active:
		return Vector4.ZERO
	if _swing_t > 0.0 or _clapper_echo_left > 0.0:
		return Vector4(pos.x, pos.y - 6.0, 52.0 if _clapper_echo_left > 0.0 else 48.0, 0.88)
	return Vector4(pos.x, pos.y - 6.0, 26.0, 0.35)


## Art box for tests/luxel/demo_overlap_check (frame posts, beam and bell; the fork look reports none).
func get_draw_rect() -> Rect2:
	var lk: String = str(props.get("look", ""))
	if lk == "tower":
		return Rect2(-13.0, -31.0, 26.0, 37.0)
	return Rect2() if lk == "fork" else Rect2(-10.0, -16.0, 20.0, 22.0)


func _draw() -> void:
	if str(props.get("look", "")) == "fork":
		LxChoirForkDraw.draw_fork(self, tone, _swing_t, _relay_delay, relay_delay_s, _clock, _tink_t, LxHudFx.flash_reduced())
		_draw_signal_pulses()
		return
	if str(props.get("look", "")) == "tower":
		_draw_tower()
		_draw_signal_pulses()
		return
	var trip: Array[Color] = LxToyDraw.color_triplet(tone)
	var c_void: Color = PAL["void"] as Color
	var c_frame_d: Color = PAL["night"] as Color
	var c_frame_m: Color = PAL["dusk"] as Color
	var c_frame_h: Color = PAL["mauve"] as Color
	var sway_x: float = 0.0 if (LxHudFx.flash_reduced() or _swing_t <= 0.0) else roundf(sin(_swing_t * 22.0) * 2.0 * (_swing_t / 0.85))

	LxToyDraw.draw_contact_shadow(self, Vector2(1.0, 6.0), 8.0, 2.5)
	# Belfry frame posts & beam (muted wood/stone so the bell stands out, not a grey box border)
	LxToyDraw.draw_bevel_box(self, Rect2(-9.0, -14.0, 4.0, 20.0), c_frame_d, c_frame_m, c_frame_h, c_void)
	LxToyDraw.draw_bevel_box(self, Rect2(5.0, -14.0, 4.0, 20.0), c_frame_d, c_frame_m, c_frame_h, c_void)
	LxToyDraw.draw_bevel_box(self, Rect2(-10.0, -16.0, 20.0, 4.0), c_frame_d, c_frame_m, c_frame_h, c_void)

	# Hanging sculpted bell silhouette (rounded crown, tapered body, flared lip)
	var bx: float = sway_x
	draw_rect(Rect2(bx - 1.0, -12.0, 2.0, 2.0), c_void)
	draw_rect(Rect2(bx - 3.0, -11.0, 6.0, 3.0), c_void)
	draw_rect(Rect2(bx - 4.0, -9.0, 8.0, 6.0), c_void)
	draw_rect(Rect2(bx - 5.0, -4.0, 10.0, 4.0), c_void)
	draw_rect(Rect2(bx - 2.0, -10.0, 4.0, 2.0), trip[1])
	draw_rect(Rect2(bx - 3.0, -8.0, 6.0, 5.0), trip[0])
	draw_rect(Rect2(bx - 4.0, -3.0, 8.0, 2.0), trip[1])
	draw_rect(Rect2(bx - 2.0, -9.0, 2.0, 6.0), trip[1])
	draw_rect(Rect2(bx - 2.0, -9.0, 1.0, 5.0), trip[2])
	draw_rect(Rect2(bx - 3.0, -1.0, 6.0, 1.0), c_frame_d)
	# Clapper
	draw_rect(Rect2(bx - 1.0 + sway_x * 0.5, -1.0, 2.0, 2.0), PAL["cream"] as Color if (_swing_t > 0.0 or _clapper_echo_left > 0.0) else trip[2])
	# Relay chime dots on posts
	if relay:
		draw_rect(Rect2(-8.0, -7.0, 2.0, 2.0), trip[2])
		draw_rect(Rect2(6.0, -7.0, 2.0, 2.0), trip[2])
	# Echo Clapper armed countdown ring (1.4 s delayed second wave); a slow relay's pending answer shows the same ring
	var slow_relay: bool = _relay_delay > 0.0 and relay_delay_s >= 0.5
	if _clapper_echo_left > 0.0 or slow_relay:
		var frac: float = clampf(_clapper_echo_left / maxf(0.05, _clapper_echo_total), 0.0, 1.0) if _clapper_echo_left > 0.0 else clampf(_relay_delay / relay_delay_s, 0.0, 1.0)
		var pulse_r: float = roundf(lerpf(11.0, 16.0, frac))
		draw_arc(Vector2(0.0, -6.0), pulse_r, -PI * 0.5, -PI * 0.5 + TAU * frac, 20, PAL["cream"] as Color, 1.0)
		draw_arc(Vector2(0.0, -6.0), pulse_r - 2.0, 0.0, TAU, 16, Color(trip[1], 0.65), 1.0)
	# Tone crest on top crossbar (colour-blind distinct)
	LxToyDraw.draw_tone_crest(self, Vector2(0.0, -18.0), tone, _swing_t > 0.0 or _clapper_echo_left > 0.0 or slow_relay)
	_draw_signal_pulses()


## look "tower" (D6 POLISH, the forecourt bell; Codex r2: "the bell still reads as a wall sign"): a standing belfry, not
## a plaque. Two splayed timber legs set in stone footings, a pitched roof, a bell twice the size hung clear below the
## headstock with daylight round it, a clapper, and a slow idle sway with a glint on the lip, so it reads as a bell you
## can ring at 1x. Same rules, prompt and ring as any bell.
func _draw_tower() -> void:
	var trip: Array[Color] = LxToyDraw.color_triplet(tone)
	var c_void: Color = PAL["void"] as Color
	var c_d: Color = PAL["night"] as Color
	var c_m: Color = PAL["dusk"] as Color
	var c_h: Color = PAL["mauve"] as Color
	var red: bool = LxHudFx.flash_reduced()
	var ring_sway: float = 0.0 if (red or _swing_t <= 0.0) else sin(_swing_t * 22.0) * 3.0 * (_swing_t / 0.85)
	var idle_sway: float = 0.0 if red else sin(_clock * 1.6) * 0.7
	var sx: float = roundf(ring_sway + idle_sway)
	LxToyDraw.draw_contact_shadow(self, Vector2(0.0, 5.0), 13.0, 3.0)
	# stone footings and splayed legs
	for side: float in [-1.0, 1.0]:
		draw_rect(Rect2(side * 10.0 - 3.0, 2.0, 6.0, 4.0), c_void)
		draw_rect(Rect2(side * 10.0 - 2.0, 2.0, 4.0, 3.0), PAL["stone"] as Color)
		draw_rect(Rect2(side * 10.0 - 2.0, 2.0, 4.0, 1.0), c_h)
		for y: int in range(-24, 3):
			var lean: float = roundf(side * (9.0 + float(y + 24) / 26.0 * 1.0))
			draw_rect(Rect2(lean - 2.0, float(y), 4.0, 1.0), c_void)
			draw_rect(Rect2(lean - 1.0, float(y), 2.0, 1.0), c_m if side < 0.0 else c_d)
	# headstock beam and pitched roof
	draw_rect(Rect2(-12.0, -25.0, 24.0, 4.0), c_void)
	draw_rect(Rect2(-11.0, -24.0, 22.0, 2.0), c_m)
	draw_rect(Rect2(-11.0, -24.0, 22.0, 1.0), c_h)
	for i: int in range(6):
		var w: float = 26.0 - float(i) * 4.0
		draw_rect(Rect2(-w * 0.5, -26.0 - float(i), w, 1.0), c_void if i == 5 else (c_d if i % 2 == 0 else c_m))
	# the bell: crown, waist, flared lip, hung from the headstock
	var b: float = sx
	draw_rect(Rect2(b - 1.0, -21.0, 2.0, 3.0), c_void)
	draw_rect(Rect2(b - 4.0, -18.0, 8.0, 3.0), c_void)
	draw_rect(Rect2(b - 5.0, -15.0, 10.0, 8.0), c_void)
	draw_rect(Rect2(b - 7.0, -7.0, 14.0, 4.0), c_void)
	draw_rect(Rect2(b - 3.0, -17.0, 6.0, 2.0), trip[1])
	draw_rect(Rect2(b - 4.0, -15.0, 8.0, 8.0), trip[0])
	draw_rect(Rect2(b - 6.0, -7.0, 12.0, 3.0), trip[1])
	draw_rect(Rect2(b - 3.0, -15.0, 2.0, 8.0), trip[1])
	draw_rect(Rect2(b - 3.0, -15.0, 1.0, 7.0), trip[2])
	draw_rect(Rect2(b - 6.0, -7.0, 12.0, 1.0), trip[2])
	# lip glint runs along the rim every few seconds
	if not red:
		var g: float = fposmod(_clock * 0.5, 1.0)
		if g < 0.4:
			draw_rect(Rect2(b - 5.0 + roundf(g / 0.4 * 9.0), -7.0, 2.0, 1.0), PAL["cream"] as Color)
	# clapper below the lip
	var lit: bool = _swing_t > 0.0 or _clapper_echo_left > 0.0
	draw_rect(Rect2(b + roundf(sx * 0.5) - 1.0, -4.0, 2.0, 3.0), PAL["cream"] as Color if lit else c_d)
	if relay:
		draw_rect(Rect2(-10.0, -12.0, 2.0, 2.0), trip[2])
		draw_rect(Rect2(8.0, -12.0, 2.0, 2.0), trip[2])
	LxToyDraw.draw_tone_crest(self, Vector2(0.0, -34.0), tone, lit)
