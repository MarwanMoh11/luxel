class_name LxOwChimeRelay
extends LxToy
## Island 1 Trial #2: Estate Chime Relay in manor_gardens. The only way into the Manor.
## Step on the pedestal to start a timed run, then ring the 4 garden bells without entering a Lamp Butler cone
## (`stealth_alert == "spotted"`). The Coral Hem arch lights one rune per bell during the run and loses them if
## the run fails; the first win opens the arch for good (target_id -> door_mg_manor, flag manor_portico_open).
## Bells rung outside a run count for nothing: the pedestal flares to say "start here". Medals: Bronze <= 45s,
## Silver <= 32s, Gold <= 22s (shards on the first win only).

const TIME_BRONZE: float = 45.0
const TIME_SILVER: float = 32.0
const TIME_GOLD: float = 22.0
const ARCH_POS := Vector2(384.0, 92.0)

enum State { READY, RUNNING, WON }

var state: int = State.READY
var bell_ids: Array[String] = []
var rung_set: Dictionary = {}
var elapsed_s: float = 0.0
var _connected_region: Node = null
var _hud_layer: CanvasLayer = null
var _hud_draw: Node2D = null
var _nudge_t: float = 0.0


func _toy_setup() -> void:
	kind = "ow_chime_relay"
	size = Vector2(22.0, 16.0)
	radius = 18.0
	persist = true
	bell_ids.clear()
	var raw_b: Variant = props.get("bells", ["bell_mg_1", "bell_mg_2", "bell_mg_3", "bell_mg_4"])
	if raw_b is Array:
		for v: Variant in (raw_b as Array):
			bell_ids.append(str(v))
	state = State.WON if _best_medal() >= 1 else State.READY
	_bind_region()
	queue_redraw()


func _exit_tree() -> void:
	_hide_hud()
	if _connected_region != null and is_instance_valid(_connected_region):
		if _connected_region.has_signal("room_notified") and _connected_region.is_connected("room_notified", _on_room_notified):
			_connected_region.disconnect("room_notified", _on_room_notified)
	_connected_region = null


func _bind_region() -> void:
	if region != null and is_instance_valid(region) and region != _connected_region:
		if region.has_signal("room_notified") and not region.is_connected("room_notified", _on_room_notified):
			region.connect("room_notified", _on_room_notified)
			_connected_region = region


func _best_medal() -> int:
	return int(Lx.state.story_flags.get("trial_relay_medal", 0)) if Lx.state != null else 0


## Bells feed the relay through room_notified; their target_id link only draws the pulse arc to the pedestal.
func on_signal(_from_id: String, _is_on: bool) -> void:
	pass


func is_running() -> bool:
	return state == State.RUNNING


func is_rung(bell_id: String) -> bool:
	return state == State.RUNNING and rung_set.has(bell_id)


## Flare the pedestal (a bell rung outside a run, or Wick at the sealed arch): "the challenge starts here".
func nudge() -> void:
	if state != State.RUNNING:
		_nudge_t = 1.2
		queue_redraw()


func interact(_actor: Node = null) -> bool:
	if not active or state == State.RUNNING:
		return false
	_bind_region()
	state = State.RUNNING
	rung_set.clear()
	elapsed_s = 0.0
	_nudge_t = 0.0
	_emit_sfx("boss_awaken")
	_ensure_hud()
	queue_redraw()
	return true


func get_interact_prompt() -> String:
	if not active or state == State.RUNNING:
		return ""
	return "ISL1_MN_RELAY_PROMPT" if LxStrings.has_id("ISL1_MN_RELAY_PROMPT") else "PROMPT_START_TRIAL"


func tick(dt: float) -> void:
	super.tick(dt)
	_bind_region()
	if _nudge_t > 0.0:
		_nudge_t = maxf(0.0, _nudge_t - dt)
	if state != State.RUNNING:
		queue_redraw()
		return
	elapsed_s += dt
	if LxIsland1Rule.active_instance != null and LxIsland1Rule.active_instance.stealth_alert == "spotted":
		_fail_trial("ISL1_MN_RELAY_SPOTTED")
		return
	if elapsed_s >= TIME_BRONZE:
		_fail_trial("ISL1_MN_RELAY_TIMEOUT")
		return
	if _hud_draw != null and is_instance_valid(_hud_draw):
		_hud_draw.queue_redraw()


func _on_room_notified(event_name: String, data: Dictionary) -> void:
	if event_name != "bell_rung":
		return
	var bid: String = str(data.get("id", ""))
	if state != State.RUNNING:
		if bell_ids.has(bid):
			nudge()
		return
	if bell_ids.has(bid) and not rung_set.has(bid):
		rung_set[bid] = true
		_emit_sfx("switch_on")
		queue_redraw()
		if _hud_draw != null and is_instance_valid(_hud_draw):
			_hud_draw.queue_redraw()
		if rung_set.size() >= bell_ids.size():
			_win_trial()


func _win_trial() -> void:
	var was_open: bool = Lx.state != null and bool(Lx.state.story_flags.get("manor_portico_open", false))
	state = State.WON
	_hide_hud()
	var medal: int = 3 if elapsed_s <= TIME_GOLD else (2 if elapsed_s <= TIME_SILVER else 1)
	var better: bool = false
	if Lx.state != null:
		var prev: int = _best_medal()
		if medal > prev:
			better = prev > 0
			Lx.state.story_flags["trial_relay_medal"] = medal
		if not bool(Lx.state.story_flags.get("trial_relay_rewarded", false)):
			Lx.state.story_flags["trial_relay_rewarded"] = true
			Lx.state.story_flags["clue_manor_relay"] = true
			Lx.state.add_shards(45)
		Lx.state.story_flags["manor_portico_open"] = true
		if Lx.events != null:
			Lx.events.save_requested.emit("trial_relay")
	_unlock_manor_arch()
	set_powered(true)
	emit_power(true)
	_emit_sfx("shrine_unlock")
	if better and Lx.events != null and LxStrings.has_id("ISL1_MN_RELAY_MEDAL"):
		Lx.events.narration_requested.emit("ISL1_MN_RELAY_MEDAL", "narration", 2.4)
	if not was_open and Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("trigger_room_hint"):
		Lx.camera.call("trigger_room_hint", ARCH_POS, "manor_portico_open", 1.35)
	queue_redraw()


func _unlock_manor_arch() -> void:
	if region == null or not is_instance_valid(region) or not region.has_method("find_interactable"):
		return
	var arch: Variant = region.call("find_interactable", "arch_mg_manor")
	if arch is Object and is_instance_valid(arch) and (arch as Object).has_method("open_portico"):
		(arch as Object).call("open_portico", false)
	var door: Variant = region.call("find_interactable", str(props.get("target_id", "door_mg_manor")))
	if door is LxDoor and is_instance_valid(door) and not (door as LxDoor).opened:
		(door as LxDoor).on_signal(id, true)


func _fail_trial(msg_id: String) -> void:
	state = State.READY if _best_medal() == 0 else State.WON
	rung_set.clear()
	_hide_hud()
	_emit_sfx("denied")
	if Lx.events != null and LxStrings.has_id(msg_id):
		Lx.events.narration_requested.emit(msg_id, "narration", 2.4)
	queue_redraw()


func _ensure_hud() -> void:
	_hide_hud()
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "RelayTrialHud"
	_hud_layer.layer = 25
	add_child(_hud_layer)
	_hud_draw = Node2D.new()
	_hud_draw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hud_draw.draw.connect(_draw_hud)
	_hud_layer.add_child(_hud_draw)


func _hide_hud() -> void:
	if _hud_layer != null and is_instance_valid(_hud_layer):
		_hud_layer.queue_free()
	_hud_layer = null
	_hud_draw = null


## Timer bar and k/4 bell pips at the bottom centre, clear of the arch runes on the gardens' top edge.
func _draw_hud() -> void:
	if _hud_draw == null or state != State.RUNNING:
		return
	var red: bool = LxHudFx.flash_reduced()
	var c_void: Color = PAL["void"] as Color
	var c_cream: Color = PAL["cream"] as Color
	var rem: float = maxf(0.0, TIME_BRONZE - elapsed_s)
	var frac: float = clampf(rem / TIME_BRONZE, 0.0, 1.0)
	var low_t: bool = frac <= 0.25
	_hud_draw.draw_rect(Rect2(114.0, 156.0, 92.0, 10.0), c_void)
	_hud_draw.draw_rect(Rect2(115.0, 157.0, 90.0, 8.0), PAL["night"] as Color)
	var bar_c: Color = (PAL["apricot"] if red else PAL["coral"]) as Color if low_t else PAL["ice"] as Color
	var fill_w: float = roundf(88.0 * frac)
	if fill_w > 0.0:
		_hud_draw.draw_rect(Rect2(116.0, 158.0, fill_w, 6.0), bar_c)
		_hud_draw.draw_rect(Rect2(116.0, 158.0, fill_w, 1.0), c_cream)
	var gold_x: float = roundf(116.0 + 88.0 * ((TIME_BRONZE - TIME_GOLD) / TIME_BRONZE))
	var silv_x: float = roundf(116.0 + 88.0 * ((TIME_BRONZE - TIME_SILVER) / TIME_BRONZE))
	_hud_draw.draw_rect(Rect2(gold_x, 157.0, 1.0, 8.0), PAL["gold"] as Color)
	_hud_draw.draw_rect(Rect2(silv_x, 157.0, 1.0, 8.0), PAL["stone"] as Color)
	for i: int in range(bell_ids.size()):
		var done: bool = i < rung_set.size()
		var px: float = 115.0 + float(i) * 8.0
		_hud_draw.draw_rect(Rect2(px, 167.0, 7.0, 5.0), c_void)
		if done:
			_hud_draw.draw_rect(Rect2(px + 1.0, 167.0, 5.0, 4.0), PAL["gold"] as Color)
			_hud_draw.draw_rect(Rect2(px + 1.0, 167.0, 2.0, 1.0), c_cream)
		else:
			_hud_draw.draw_rect(Rect2(px + 1.0, 169.0, 5.0, 2.0), PAL["dusk"] as Color)


func _world_bells_lit() -> int:
	if state == State.RUNNING:
		return rung_set.size()
	if Lx.state == null:
		return 0
	return bell_ids.size() if bool(Lx.state.story_flags.get("manor_portico_open", false)) else 0


func get_light_pool() -> Vector4:
	return Vector4(pos.x, pos.y - 4.0, 34.0, 0.45 if LxHudFx.flash_reduced() else 0.55) if active else Vector4.ZERO


func _draw() -> void:
	var c_void: Color = PAL["void"] as Color
	var c_cream: Color = PAL["cream"] as Color
	var c_coral: Color = PAL["coral"] as Color
	var c_gold: Color = PAL["gold"] as Color
	_draw_start_marks(c_void, c_cream)
	LxToyDraw.draw_contact_shadow(self, Vector2(1.0, 6.0), 10.0, 3.0)
	LxToyDraw.draw_bevel_box(self, Rect2(-10.0, -10.0, 20.0, 16.0), PAL["night"] as Color, PAL["dusk"] as Color, c_coral if state != State.WON else c_gold, c_void)
	if state == State.RUNNING:
		draw_rect(Rect2(-3.0, -13.0, 6.0, 3.0), c_void)
		draw_rect(Rect2(-2.0, -12.0, 4.0, 2.0), PAL["ice"] as Color)
		draw_rect(Rect2(-1.0, -12.0, 2.0, 1.0), c_cream)
	var best: int = _best_medal()
	LxToyDraw.draw_shape_glyph(self, Vector2(0.0, -4.0), 5 if best > 0 else 2, best > 0 or state == State.RUNNING, c_gold if best > 0 else c_coral, c_cream)
	# 4 diegetic bell-rune pips (k/4) on pedestal base
	var lit_n: int = _world_bells_lit()
	for i: int in range(mini(4, bell_ids.size())):
		var px: float = -8.0 + float(i) * 4.0
		draw_rect(Rect2(px, 2.0, 4.0, 4.0), c_void)
		var done: bool = i < lit_n
		draw_rect(Rect2(px + 1.0, 3.0, 2.0, 2.0), c_gold if done else PAL["night"] as Color)
		if done:
			draw_rect(Rect2(px + 1.0, 3.0, 1.0, 1.0), c_cream)


## "Start here": a pulsing stepping ring on the floor and an hourglass over the pedestal while it waits.
## A nudge (bell rung outside a run, Wick at the sealed arch) makes both flare for a moment.
func _draw_start_marks(c_void: Color, c_cream: Color) -> void:
	if state == State.RUNNING:
		return
	var red: bool = LxHudFx.flash_reduced()
	var first: bool = _best_medal() == 0
	var hot: bool = _nudge_t > 0.0 and (red or fmod(_nudge_t, 0.3) < 0.18)
	if not first and not hot:
		return
	var c_ring: Color = (PAL["gold"] if hot else PAL["ice"]) as Color
	var r: float = 15.0 if red else roundf(15.0 + sin(_clock * 3.0) * 1.0)
	draw_arc(Vector2(0.0, 3.0), r + 1.0, 0.0, TAU, 28, c_void, 1.0)
	draw_arc(Vector2(0.0, 3.0), r, 0.0, TAU, 28, c_ring, 1.0)
	# Hourglass: a timed challenge, read without words.
	var bob: float = 0.0 if red else roundf(sin(_clock * 2.4))
	var h := Vector2(0.0, -22.0 + bob)
	draw_rect(Rect2(h + Vector2(-4.0, -6.0), Vector2(9.0, 13.0)), c_void)
	draw_rect(Rect2(h + Vector2(-3.0, -5.0), Vector2(7.0, 1.0)), c_ring)
	draw_rect(Rect2(h + Vector2(-3.0, 5.0), Vector2(7.0, 1.0)), c_ring)
	draw_rect(Rect2(h + Vector2(-2.0, -4.0), Vector2(5.0, 2.0)), c_cream)
	draw_rect(Rect2(h + Vector2(-1.0, -2.0), Vector2(3.0, 1.0)), c_cream)
	draw_rect(Rect2(h + Vector2(0.0, -1.0), Vector2(1.0, 2.0)), c_cream)
	draw_rect(Rect2(h + Vector2(-1.0, 2.0), Vector2(3.0, 1.0)), PAL["stone"] as Color)
	draw_rect(Rect2(h + Vector2(-2.0, 3.0), Vector2(5.0, 2.0)), c_cream)
