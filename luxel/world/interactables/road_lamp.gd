class_name LxRoadLamp
extends LxInteractable
## Road lantern post that ignites when struck or when Wick's lantern passes near it.

var lit: bool = false
var _ignite_t: float = 0.0
var _near_unlit: bool = false


func setup(spec: Dictionary) -> void:
	super.setup(spec)
	kind = "road_lamp"
	lit = bool(props.get("lit", false)) or _return_lit()
	if not lit and Lx.state != null and Lx.state.relit_islands.has(island_id) and region_id == "overworld":
		lit = true
	# Bell Isle starts dark and the player lights it (Marwan, 2026-12-04: "we start completely dark, and we just light
	# up the island and we light up everything"): a lamp authored lit starts unlit there until Wick lights it (a
	# bolt, the lantern passing by); the region's saved state keeps it lit. `keep_lit` opts a lamp out.
	if lit and island_id == LxDemo.ISLAND and not _return_lit() and not bool(props.get("keep_lit", false)) \
			and not (Lx.state != null and Lx.state.relit_islands.has(island_id)):
		lit = false
	_uses_prop_anim = lit
	_ignite_t = 0.0
	_near_unlit = false
	queue_redraw()


func tick(dt: float) -> void:
	_uses_prop_anim = lit
	super.tick(dt)
	if _ignite_t > 0.0:
		_ignite_t = maxf(0.0, _ignite_t - dt)
		queue_redraw()
	if not lit and active and Lx.player is Node2D and is_instance_valid(Lx.player):
		var near_now: bool = (Lx.player as Node2D).global_position.distance_squared_to(pos) <= 4096.0
		if near_now != _near_unlit:
			_near_unlit = near_now
			queue_redraw()
		elif near_now and not LxHudFx.flash_reduced():
			queue_redraw()


func interact(_actor: Node = null) -> bool:
	if not active or lit:
		return false
	return _ignite()


func on_hit(hit: LxHit) -> bool:
	if hit == null or not active or lit:
		return false
	if hit.source in ["bolt", "prism_bolt", "throw", "recall", "zip", "beam", "sunflare"]:
		return _ignite()
	return false


func on_light(light_radius: float, source: String) -> void:
	if not active or lit or light_radius < 20.0:
		return
	if source in ["wick_lantern", "thrown_lantern", "lantern", "sunflare", "beam", "lens"] or source.begins_with("lantern"):
		if source == "lantern_hand" or source == "lens":
			if Lx.player != null and is_instance_valid(Lx.player) and Lx.player is Node2D:
				if (Lx.player as Node2D).global_position.distance_to(pos) > 48.0:
					return
		_ignite()


func _ignite() -> bool:
	lit = true
	_ignite_t = 0.30
	_uses_prop_anim = true
	_emit_sfx("lamp_lit")
	_emit_gust(42.0, 26.0, Vector2(0.0, -10.0))
	_notify_linked_targets(true)
	queue_redraw()
	return true


func get_light_pool() -> Vector4:
	if not lit:
		return Vector4.ZERO
	var surge: float = (sin((1.0 - clampf(_ignite_t / 0.30, 0.0, 1.0)) * PI) * (0.55 if LxHudFx.flash_reduced() else 1.0)) if _ignite_t > 0.0 else 0.0
	return Vector4(pos.x, pos.y - 10.0, 54.0 + surge * 24.0, 0.95 + surge * 0.32)


func save_state() -> Dictionary:
	return {"active": active, "lit": lit}


func load_state(d: Dictionary) -> void:
	super.load_state(d)
	lit = bool(d.get("lit", lit)) or _return_lit()
	_uses_prop_anim = lit
	queue_redraw()


## Light the road home when a story beat is complete or the destination has been visited.
func _return_lit() -> bool:
	var state: LxGameState = Lx.state
	if state == null:
		return false
	var flag: String = str(props.get("lit_flag", ""))
	var destination: String = str(props.get("lit_after_visit", ""))
	return bool(state.story_flags.get(flag, false)) or state.visited_regions.has(destination)


func _draw() -> void:
	var shadow: Color = Color(PAL["void"] as Color, 0.0 if LxGrounding.is_grounded(self) else 1.0) # painted footing (D5_GROUNDED)
	draw_rect(Rect2(-6.0, 1.0, 12.0, 2.0), shadow)
	draw_rect(Rect2(-4.0, 0.0, 8.0, 4.0), shadow)
	var frame_ov: int = -1 if lit else 0
	if not _draw_prop_sprite("road_lamp" if lit else "road_lamp_unlit", Vector2.ZERO, frame_ov):
		_draw_fallback()
	if lit:
		_draw_lantern_embers()
	elif _near_unlit:
		var gx_u: float = 4.0 if island_id >= 5 else 0.0
		var pu: float = 0.72 if LxHudFx.flash_reduced() else (0.45 + 0.55 * absf(sin(_clock * 3.8)))
		draw_rect(Rect2(gx_u, -15.0, 1.0, 1.0), Color(LxBiomePalette.col(island_id, "glow"), pu))
		draw_rect(Rect2(gx_u - 1.0, -15.0, 3.0, 1.0), Color(LxBiomePalette.col(island_id, "hi"), pu * 0.45))
	_draw_signal_pulses()


func _draw_fallback() -> void:
	draw_rect(Rect2(-2.0, -14.0, 4.0, 16.0), PAL["night"] as Color)
	draw_rect(Rect2(-1.0, -13.0, 2.0, 14.0), PAL["plum"] as Color)
	draw_rect(Rect2(-4.0, -17.0, 8.0, 5.0), PAL["dusk"] as Color)
	if lit:
		draw_rect(Rect2(-3.0, -16.0, 6.0, 3.0), PAL["gold"] as Color)
		draw_rect(Rect2(-1.0, -15.0, 2.0, 2.0), PAL["cream"] as Color)
	else:
		draw_rect(Rect2(-3.0, -16.0, 6.0, 3.0), PAL["pine"] as Color)


func _draw_lantern_embers() -> void:
	var c_cream: Color = LxBiomePalette.col(island_id, "core")
	var c_gold: Color = LxBiomePalette.col(island_id, "glow")
	var phase: float = absf(pos.x * 0.029 + pos.y * 0.017)
	var gx: float = 4.0 if island_id >= 5 else 0.0
	for i: int in range(2):
		var t: float = fmod(_clock * 0.42 + phase + float(i) * 0.5, 1.0)
		var px: float = roundf(gx + sin(_clock * 1.6 + phase + float(i) * 3.1) * (2.5 + t * 2.5))
		var py: float = roundf(-12.0 - t * 11.0)
		draw_rect(Rect2(px, py, 1.0, 1.0), c_cream if t < 0.4 else c_gold)
	if Lx.state != null and Lx.state.relit_islands.has(island_id):
		var cy_r: float = -21.0 + (0.0 if LxHudFx.flash_reduced() else roundf(sin(_clock * 2.2 + phase) * 1.0))
		draw_rect(Rect2(gx, cy_r, 1.0, 1.0), PAL["gold"] as Color)
	if _ignite_t > 0.0:
		var u: float = 1.0 - clampf(_ignite_t / 0.30, 0.0, 1.0)
		draw_arc(Vector2(gx, -14.0), roundf(lerpf(3.0, 14.0, u)), 0.0, TAU, 14, c_cream if u < 0.4 else c_gold, 1.0, false)
