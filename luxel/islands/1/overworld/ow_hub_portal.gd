class_name LxOwHubPortal
extends LxToy
## Chime Town Wick House Portal (`bell_yard`).
## Unlocked by completing Grandma's `q1_cold_hearth` quest (`hub_door_1`) or relighting Island 1 (`great_lamp_1`).
## Interacting fast-travels straight to Wick House Hub (`LxHubTravel.fast_travel_to_hub()`).

var _pulse_t: float = 0.0


func _toy_setup() -> void:
	kind = "ow_hub_portal"
	size = Vector2(24.0, 26.0)
	radius = 20.0
	persist = true
	queue_redraw()


func is_unlocked() -> bool:
	if Lx.state == null or LxDemo.active():
		return false
	return bool(Lx.state.story_flags.get("hub_door_1", false)) \
		or bool(Lx.state.story_flags.get("great_lamp_1", false)) \
		or Lx.state.relit_islands.has(1)


func get_interact_prompt() -> String:
	if not active:
		return ""
	return "ISL1_PROMPT_HUB" if is_unlocked() else "PROMPT_INSPECT"


func interact(_actor: Node = null) -> bool:
	if not active:
		return false
	_pulse_t = 0.45
	if not is_unlocked():
		_emit_sfx("door_locked")
		var hint: String = "DEMO_HOUSE_SHUT" if LxDemo.active() else "ISL1_Q3_HINT"
		if Lx.events != null and LxStrings.has_id(hint):
			Lx.events.narration_requested.emit(hint, "narration", 3.0)
		queue_redraw()
		return true
	_emit_sfx("waystone_warp")
	LxHubTravel.fast_travel_to_hub()
	queue_redraw()
	return true


func tick(dt: float) -> void:
	super.tick(dt)
	if _pulse_t > 0.0:
		_pulse_t = maxf(0.0, _pulse_t - dt)
		queue_redraw()


func get_light_pool() -> Vector4:
	if not active:
		return Vector4.ZERO
	var open_i: float = 0.72 if LxHudFx.flash_reduced() else 0.85
	return Vector4(pos.x, pos.y - 10.0, 52.0 if is_unlocked() else 24.0, open_i if is_unlocked() else 0.30)


func _draw() -> void:
	var open_now: bool = is_unlocked()
	var red: bool = LxHudFx.flash_reduced()
	var c_void: Color = PAL["void"] as Color
	var c_gold: Color = PAL["gold"] as Color
	var c_cream: Color = PAL["cream"] as Color
	LxToyDraw.draw_contact_shadow(self, Vector2(1.0, 4.0), 12.0, 4.0)
	draw_rect(Rect2(-11.0, -24.0, 22.0, 26.0), c_void)
	draw_rect(Rect2(-10.0, -23.0, 20.0, 24.0), (PAL["apricot"] if open_now else PAL["dusk"]) as Color)
	draw_rect(Rect2(-8.0, -21.0, 16.0, 22.0), PAL["night"] as Color)
	draw_rect(Rect2(-7.0, -20.0, 14.0, 20.0), (c_gold if open_now else PAL["plum"]) as Color)
	if open_now:
		draw_rect(Rect2(-5.0, -18.0, 10.0, 16.0), c_cream)
		draw_rect(Rect2(-9.0, -22.0, 2.0, 2.0), c_cream)
		draw_rect(Rect2(7.0, -22.0, 2.0, 2.0), c_cream)
	else:
		# Locked iron cross-bar & keyhole notch (greyscale-legible)
		draw_rect(Rect2(-8.0, -11.0, 16.0, 3.0), c_void)
		draw_rect(Rect2(-7.0, -10.0, 14.0, 1.0), PAL["stone"] as Color)
		draw_rect(Rect2(-1.0, -6.0, 2.0, 4.0), c_void)
	LxBubble.draw_icon(self, "home", Vector2(-4.0, -14.0), 1.0)
	if _pulse_t > 0.0:
		var u: float = 1.0 - clampf(_pulse_t / 0.45, 0.0, 1.0)
		var r_col := Color(c_gold, (1.0 - u) * (0.55 if red else 0.90))
		draw_arc(Vector2(0.0, -10.0), roundf(6.0 + u * (16.0 if red else 22.0)), 0.0, TAU, 16, r_col, 1.0)
