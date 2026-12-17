class_name LxMnCoralArch
extends LxToy
## The Coral Hem portico of the Manor (1:manor_gardens, over door_mg_manor): the Manor opens only to a clean relay.
## - Four bell runes on the lintel mirror the relay (mg_relay, prop relay_id): one lights for each garden bell that
##   counts; when a butler sees Wick they gutter out in coral.
## - The relay's win calls open_portico(): the drapes part, the door opens and stays open (flag manor_portico_open,
##   save/reload, re-entry). Walking up to the sealed arch rattles the lock.
## No floating markers, pips or arrows: the bells' own tassels say which ones count.

const DEFAULT_BELLS: Array[String] = ["mg_bell_walk", "mg_bell_gate", "mg_bell_rose", "mg_bell_door"]
const OPEN_FLAG: String = "manor_portico_open"
const OPEN_ANIM_DUR: float = 0.75

var door_id: String = "door_mg_manor"
var relay_id: String = "mg_relay"
var bell_ids: Array[String] = []
var rung_flags: Array[bool] = []
var rune_flash: Array[float] = []
var is_open: bool = false

var _open_anim: float = 0.0
var _rattle_t: float = 0.0
var _floor_spill: Node2D = null
var _fail_t: float = 0.0
var _faded: Array[bool] = []
var _near: bool = false


func _toy_setup() -> void:
	kind = "mn_coral_arch"
	size = Vector2(64.0, 28.0)
	radius = 28.0
	persist = true
	z_index = 0                               # y-sorted: Wick in front of the door is drawn over the arch, never under
	door_id = str(props.get("door_id", "door_mg_manor")).strip_edges()
	relay_id = str(props.get("relay_id", "mg_relay")).strip_edges()
	bell_ids.clear()
	var raw_b: Variant = props.get("bells", DEFAULT_BELLS)
	if raw_b is Array:
		for v: Variant in (raw_b as Array):
			bell_ids.append(str(v))
	if bell_ids.is_empty():
		bell_ids.assign(DEFAULT_BELLS)
	rung_flags.resize(bell_ids.size())
	rune_flash.resize(bell_ids.size())
	_faded.resize(bell_ids.size())
	for i: int in range(bell_ids.size()):
		rung_flags[i] = false
		rune_flash[i] = 0.0
		_faded[i] = false
	_fail_t = 0.0
	_near = false
	_rattle_t = 0.0
	_hydrate_progress()
	_ensure_overlays()
	queue_redraw()


func _exit_tree() -> void:
	if _floor_spill != null and is_instance_valid(_floor_spill):
		_floor_spill.queue_free()
	_floor_spill = null


func _ensure_overlays() -> void:
	if region == null or not is_instance_valid(region):
		return
	if _floor_spill == null or not is_instance_valid(_floor_spill):
		_floor_spill = Node2D.new()
		_floor_spill.name = "MnCoralArchFloorSpill"
		_floor_spill.z_index = -3
		_floor_spill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_floor_spill.draw.connect(_draw_floor_spill)
		region.add_child(_floor_spill)


func _hydrate_progress() -> void:
	var already_open: bool = false
	if Lx.state != null:
		if bool(Lx.state.story_flags.get(OPEN_FLAG, false)) \
				or bool(Lx.state.story_flags.get("trial_relay_rewarded", false)) \
				or bool(Lx.state.story_flags.get("manor_entered", false)):
			already_open = true
	var door: LxDoor = _find_door()
	if door != null and door.opened:
		already_open = true
	if already_open:
		is_open = true
		_open_anim = 1.0
		for i: int in range(rung_flags.size()):
			rung_flags[i] = true
		set_powered(true)
		_sync_door_signals(true)
	else:
		is_open = false
		_open_anim = 0.0
		_sync_door_signals(false)


func _find_door() -> LxDoor:
	if region != null and is_instance_valid(region) and region.has_method("find_interactable"):
		var d: Variant = region.call("find_interactable", door_id)
		if d is LxDoor and is_instance_valid(d):
			return d as LxDoor
	return null


func _sync_door_signals(force_open: bool) -> void:
	var door: LxDoor = _find_door()
	if door == null:
		return
	# the arch is the door's look (frame, drapes, lock, gold opening): the door keeps its collision and logic but draws
	# nothing, or its own jambs show inside the arch's opening as a second door (Marwan, 2026-12-17)
	door.self_modulate.a = 0.0
	if force_open and not door.opened:
		door.on_signal(relay_id, true)


func _find_relay() -> Node:
	if region != null and is_instance_valid(region) and region.has_method("find_interactable"):
		var r: Variant = region.call("find_interactable", relay_id)
		if r is Node and is_instance_valid(r) and (r as Node).has_method("is_rung"):
			return r as Node
	return null


func _lit_count() -> int:
	var c: int = 0
	for b: bool in rung_flags:
		if b:
			c += 1
	return c


func is_solid() -> bool:
	return false


## No prompt: the arch is read, not used. Walking up to it while sealed rattles the lock.
func get_interact_prompt() -> String:
	return ""


func interact(_actor: Node = null) -> bool:
	if not active or is_open:
		return false
	_point_to_relay()
	return true


## The relay was voided (a butler caught Wick): the lock clangs shut and rattles, the runes gutter.
func lock_shut() -> void:
	if is_open:
		return
	_rattle_t = 0.9
	_fail_t = 0.9
	for i: int in range(_faded.size()):
		_faded[i] = true
	_emit_sfx("door_locked")
	queue_redraw()


func _point_to_relay() -> void:
	_rattle_t = 0.30
	_emit_sfx("door_locked")
	queue_redraw()


## Runes mirror the live run; when a run ends without a win, the lit ones gutter out in coral.
func _sync_runes(dt: float) -> void:
	if _fail_t > 0.0:
		_fail_t = maxf(0.0, _fail_t - dt)
	var relay: Node = _find_relay()
	var dropped: bool = false
	for i: int in range(bell_ids.size()):
		var now_lit: bool = relay != null and bool(relay.call("is_rung", bell_ids[i]))
		if rung_flags[i] and not now_lit:
			dropped = true
		elif now_lit and not rung_flags[i]:
			rune_flash[i] = 0.75
			_emit_sfx("prop_chime")
			if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
				LxDarknessLayer.active_instance.add_burst_light(pos + Vector2(0.0, -8.0), 48.0, 0.70 if LxHudFx.flash_reduced() else 0.95, 0.35)
		rung_flags[i] = now_lit
	if dropped and not is_open:
		for i2: int in range(bell_ids.size()):
			_faded[i2] = true
		_fail_t = 0.9
	elif _fail_t <= 0.0:
		for i3: int in range(_faded.size()):
			_faded[i3] = false


func open_portico(_emit_narration: bool = true) -> void:
	if is_open:
		return
	is_open = true
	_open_anim = 0.0
	for i: int in range(rung_flags.size()):
		rung_flags[i] = true
		rune_flash[i] = 0.85
	set_powered(true)
	if Lx.state != null:
		Lx.state.story_flags[OPEN_FLAG] = true
	_sync_door_signals(true)
	_emit_sfx("shrine_unlock")
	_emit_gust(64.0, 56.0, Vector2(0.0, 4.0))
	if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
		LxDarknessLayer.active_instance.add_burst_light(pos, 104.0, 0.95 if LxHudFx.flash_reduced() else 1.45, 0.55)
	if Lx.events != null:
		Lx.events.shake_requested.emit(0.10 if LxHudFx.flash_reduced() else 0.22)
		Lx.events.save_requested.emit("manor_portico_open")
	if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("trigger_room_hint"):
		Lx.camera.call("trigger_room_hint", pos + Vector2(0.0, 4.0), "manor_portico_open", 1.35)
	queue_redraw()


func tick(dt: float) -> void:
	super.tick(dt)
	_ensure_overlays()
	if not is_open:
		var door: LxDoor = _find_door()
		if (door != null and door.opened) or (Lx.state != null and bool(Lx.state.story_flags.get(OPEN_FLAG, false))):
			open_portico(false)
	if not is_open:
		_sync_runes(dt)
		var near_now: bool = wick_pos().distance_to(pos + Vector2(0.0, 12.0)) <= 30.0
		if near_now and not _near:
			_point_to_relay()
		_near = near_now
	if is_open and _open_anim < 1.0:
		_open_anim = minf(1.0, _open_anim + dt / OPEN_ANIM_DUR)
	if _rattle_t > 0.0:
		_rattle_t = maxf(0.0, _rattle_t - dt)
	for i: int in range(rune_flash.size()):
		if rune_flash[i] > 0.0:
			rune_flash[i] = maxf(0.0, rune_flash[i] - dt)
	queue_redraw()
	if _floor_spill != null and is_instance_valid(_floor_spill):
		_floor_spill.queue_redraw()


func get_light_pool() -> Vector4:
	if not active:
		return Vector4.ZERO
	if is_open:
		return Vector4(pos.x, pos.y + 4.0, 66.0, 0.88 if LxHudFx.flash_reduced() else 1.02)
	var lit_n: int = _lit_count()
	return Vector4(pos.x, pos.y - 20.0, 18.0 + float(lit_n) * 3.0, 0.30 + float(lit_n) * 0.08)


func save_state() -> Dictionary:
	return {"active": active, "powered": is_open, "is_open": is_open}


func load_state(d: Dictionary) -> void:
	super.load_state(d)
	if bool(d.get("is_open", false)) or bool(d.get("powered", false)):
		is_open = true
		_open_anim = 1.0
	_hydrate_progress()
	queue_redraw()


func _draw() -> void:
	var c_void: Color = PAL["void"] as Color
	var c_night: Color = PAL["night"] as Color
	var c_dusk: Color = PAL["dusk"] as Color
	var c_stone: Color = PAL["stone"] as Color
	var c_mauve: Color = PAL["mauve"] as Color
	var c_wine: Color = PAL["wine"] as Color
	var c_coral: Color = PAL["coral"] as Color
	var c_apricot: Color = PAL["apricot"] as Color
	var c_gold: Color = PAL["gold"] as Color
	var c_cream: Color = PAL["cream"] as Color
	var red: bool = LxHudFx.flash_reduced()
	var shake_x: float = 0.0 if (red or _rattle_t <= 0.0) else roundf(sin(_rattle_t * 48.0) * 1.5)
	var open_u: float = _open_anim * _open_anim * (3.0 - 2.0 * _open_anim) if is_open else 0.0
	var pulse: float = 0.80 if red else (0.72 + 0.28 * sin(_clock * 3.2))

	# Twin carved Gothic stone pilasters framing the 64px portico opening
	LxToyDraw.draw_bevel_box(self, Rect2(-38.0, -24.0, 8.0, 36.0), c_night, c_dusk, c_stone, c_void)
	LxToyDraw.draw_bevel_box(self, Rect2(30.0, -24.0, 8.0, 36.0), c_night, c_dusk, c_stone, c_void)
	# Ornate lintel & pitched bellmaker gable above the doorway
	LxToyDraw.draw_bevel_box(self, Rect2(-40.0, -32.0, 80.0, 12.0), c_night, c_dusk, c_mauve, c_void)
	draw_rect(Rect2(-24.0, -36.0, 48.0, 5.0), c_void)
	draw_rect(Rect2(-23.0, -35.0, 46.0, 3.0), c_dusk)
	draw_rect(Rect2(-12.0, -39.0, 24.0, 4.0), c_void)
	draw_rect(Rect2(-11.0, -38.0, 22.0, 2.0), c_stone)
	# Crest finial bell at apex
	var apex_c: Color = c_gold if is_open else (c_coral if _lit_count() > 0 else c_mauve)
	draw_rect(Rect2(-3.0, -43.0, 6.0, 5.0), c_void)
	draw_rect(Rect2(-2.0, -42.0, 4.0, 3.0), apex_c)
	draw_rect(Rect2(-1.0, -42.0, 2.0, 1.0), c_cream if is_open else c_apricot)

	# Closed wrought-iron & draped Coral Hem curtain (parts smoothly left/right when opened!)
	var half_span: float = 30.0
	var part_px: float = roundf(open_u * 23.0)
	var cur_w: float = maxf(7.0, half_span - part_px)
	# Warm glowing manor interior visible behind the parting drapes
	if open_u > 0.05:
		var inner_w: float = roundf(open_u * 46.0)
		var ix: float = roundf(-inner_w * 0.5)
		draw_rect(Rect2(ix, -20.0, inner_w, 28.0), c_void)
		draw_rect(Rect2(ix + 1.0, -19.0, maxf(2.0, inner_w - 2.0), 26.0), Color(c_gold, (0.30 + 0.42 * open_u) * pulse))
		draw_rect(Rect2(ix + 3.0, -17.0, maxf(2.0, inner_w - 6.0), 22.0), Color(c_cream, 0.35 * open_u * pulse))
	# Left & right Coral Hem velvet drapes + golden tassel hem
	for side: int in [-1, 1]:
		var dx: float = (-half_span + shake_x) if side < 0 else (half_span - cur_w + shake_x)
		draw_rect(Rect2(dx, -20.0, cur_w, 28.0), c_void)
		draw_rect(Rect2(dx + 1.0, -19.0, maxf(1.0, cur_w - 2.0), 24.0), c_wine)
		# Vertical coral folds
		var fold_x: float = dx + 3.0
		while fold_x < dx + cur_w - 3.0:
			draw_rect(Rect2(roundf(fold_x), -18.0, 2.0, 22.0), c_coral)
			fold_x += 5.0
		# Bright gold & apricot "coral hem" fringe along the bottom edge
		draw_rect(Rect2(dx + 1.0, 4.0, maxf(1.0, cur_w - 2.0), 2.0), c_coral)
		draw_rect(Rect2(dx + 1.0, 6.0, maxf(1.0, cur_w - 2.0), 2.0), c_gold if (is_open or _lit_count() > 0) else c_apricot)
		# Gold tie-back clasp when parted
		if open_u > 0.35:
			var clasp_x: float = (dx + cur_w - 2.0) if side < 0 else dx
			draw_rect(Rect2(roundf(clasp_x), -7.0, 2.0, 3.0), c_gold)

	# Central wrought seal lock when closed
	if not is_open:
		var lock_c: Color = c_coral if _rattle_t > 0.0 else (c_apricot if _lit_count() > 0 else c_mauve)
		draw_rect(Rect2(-6.0 + shake_x, -12.0, 12.0, 12.0), c_void)
		draw_rect(Rect2(-5.0 + shake_x, -11.0, 10.0, 10.0), c_night)
		draw_rect(Rect2(-3.0 + shake_x, -9.0, 6.0, 6.0), lock_c)
		draw_rect(Rect2(-1.0 + shake_x, -7.0, 2.0, 3.0), c_void)

	# 4 Inlaid Bell-Rune Medallions across the stone lintel (k/4 diegetic count)
	var xs: Array[float] = [-27.0, -9.0, 9.0, 27.0]
	for i: int in range(mini(bell_ids.size(), xs.size())):
		var rx: float = xs[i]
		var ry: float = -26.0
		var lit: bool = rung_flags[i] or is_open
		var fl: float = rune_flash[i]
		var gutter: bool = not lit and _fail_t > 0.0 and i < _faded.size() and _faded[i]
		draw_rect(Rect2(rx - 5.0, ry - 4.0, 10.0, 9.0), c_void)
		draw_rect(Rect2(rx - 4.0, ry - 3.0, 8.0, 7.0), c_wine if (lit or gutter) else c_night)
		# Miniature bell icon inside socket (a failed run: the lit ones gutter out in coral)
		var bc: Color = c_cream if (fl > 0.25 and not red) else (c_gold if lit else c_dusk)
		if gutter:
			bc = c_coral if (red or fmod(_fail_t, 0.24) < 0.14) else c_dusk
		var bh: Color = c_cream if lit else c_mauve
		draw_rect(Rect2(rx - 2.0, ry - 2.0, 4.0, 4.0), bc)
		draw_rect(Rect2(rx - 3.0, ry + 1.0, 6.0, 2.0), bc)
		draw_rect(Rect2(rx - 1.0, ry - 2.0, 2.0, 1.0), bh)
		if lit:
			draw_rect(Rect2(rx - 1.0, ry + 3.0, 2.0, 1.0), c_coral)
			if fl > 0.0 and not red:
				var ru: float = 1.0 - clampf(fl / 0.75, 0.0, 1.0)
				draw_arc(Vector2(rx, ry), roundf(lerpf(4.0, 12.0, ru)), 0.0, TAU, 14, Color(c_gold, (1.0 - ru) * 0.85), 1.0)


func _draw_floor_spill() -> void:
	if _floor_spill == null or not is_open:
		return
	# the open door's light falling on the steps
	var red: bool = LxHudFx.flash_reduced()
	var pulse: float = 0.8 if red else (0.72 + 0.28 * sin(_clock * 2.4))
	var u: float = clampf(_open_anim, 0.0, 1.0)
	var p: Vector2 = pos.round()
	_floor_spill.draw_rect(Rect2(p.x - 20.0, p.y + 4.0, 40.0, 16.0), Color(PAL["gold"] as Color, 0.20 * u * pulse))
	_floor_spill.draw_rect(Rect2(p.x - 14.0, p.y + 4.0, 28.0, 10.0), Color(PAL["cream"] as Color, 0.16 * u * pulse))


