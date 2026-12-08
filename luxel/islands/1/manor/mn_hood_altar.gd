class_name LxMnHoodAltar
extends LxToy
## Manor Dungeon Power Pedestal: awards `item_shutter_hood` and `manor_parlor_key`
## after defeating The Clockwork Valet in `manor_r5`. The Hood hangs on its mannequin in the workshop's niche from the
## start, dark and clasped shut while the Valet stands. When he falls the Hood pops OUT of him, rises gathering light,
## hangs turning, flies home in a long arc and clasps itself back onto its stand with a pillar of light (a seated
## LxRewardDrop; Marwan, 2026-12-03: boss drops are shown; 2026-12-04: "a cool animation where it goes on the pedestal,
## and you can't leave the room until you pick it up": the workshop's doors are held by ws_exit_hold until it is
## taken). Wick takes it at the stand's foot (prop drop_at) or by the altar's prompt once it has seated; a reload shows
## it seated. A half lantern his fall paid pops out beside the stand's foot.

var claimed: bool = false
var requires_flag: String = "manor_miniboss_done"
var _unlocked: bool = false
var _claim_t: float = 0.0
var drop_at: Vector2 = Vector2.ZERO
var _drop: LxRewardDrop = null
var _half_drop: LxRewardDrop = null
var _boss_at: Vector2 = Vector2.ZERO
var _sig: Vector2i = Vector2i.ZERO
var _sig_watch: float = 0.0


func _toy_setup() -> void:
	kind = "mn_hood_altar"
	radius = 16.0
	requires_flag = str(props.get("requires_flag", "manor_miniboss_done")).strip_edges()
	claimed = Lx.state != null and bool(Lx.state.story_flags.get("item_shutter_hood", false))
	_unlocked = _flag_ok()
	active = _unlocked
	visible = true
	_claim_t = 0.0
	drop_at = LxMapFormat.to_vec2(props.get("drop_at", null), pos + Vector2(0.0, 30.0))
	_boss_at = pos + Vector2(0.0, 88.0)
	_sig = LxRewardDrop.heart_sig()
	if _unlocked and not claimed:
		_spawn_drop(true)
	queue_redraw()


func _spawn_drop(landed: bool) -> void:
	if _drop != null and is_instance_valid(_drop):
		return
	_drop = LxRewardDrop.spawn(self, LxRewardDrop.Look.HOOD, _boss_at + Vector2(0.0, -16.0), drop_at, {"on_take": _take_drop, "landed": landed, "seat": seat_at()})


## Where the Hood hangs on its stand (the cloak's hem on the mannequin).
func seat_at() -> Vector2:
	return pos + Vector2(0.0, -5.0)


## The Hood is out and not yet back on its stand (flying home): the altar can't be used yet.
func _drop_flying() -> bool:
	return _drop != null and is_instance_valid(_drop) and not _drop.is_resting() and not _drop.is_done() and _drop.state != LxRewardDrop.St.HOLD


func _take_drop() -> void:
	if not claimed:
		interact(Lx.player)


func _track_boss() -> void:
	if region == null or not is_instance_valid(region) or not region.has_method("get_enemies"):
		return
	for e: Variant in (region.call("get_enemies") as Array):
		if e is LxEnemyBrain and is_instance_valid(e) and (e as LxEnemyBrain).kind == "clockwork_valet":
			_boss_at = (e as LxEnemyBrain).pos
			return


func _flag_ok() -> bool:
	if requires_flag.is_empty():
		return true
	if region != null and region.has_method("is_flag_set"):
		return bool(region.call("is_flag_set", requires_flag))
	return Lx.state != null and bool(Lx.state.story_flags.get(requires_flag, false))


func tick(dt: float) -> void:
	super.tick(dt)
	if not _unlocked:
		_track_boss()
		_sig = LxRewardDrop.heart_sig()
	if _drop != null and is_instance_valid(_drop):
		_drop.tick(dt)
	if _half_drop != null and is_instance_valid(_half_drop):
		_half_drop.tick(dt)
	if _sig_watch > 0.0:
		_sig_watch -= dt
		if LxRewardDrop.heart_sig() != _sig and _half_drop == null:
			_sig_watch = 0.0
			var av2: Array[Vector2] = [drop_at, _boss_at]
			var hl: Vector2 = LxRewardDrop.pick_land(region, drop_at, drop_at + Vector2(40.0, 0.0), av2, 30.0) # beside the Hood
			_half_drop = LxRewardDrop.spawn(self, LxRewardDrop.Look.HALF_LANTERN, _boss_at + Vector2(0.0, -16.0), hl, {"on_take": _take_half})
	if _claim_t > 0.0:
		_claim_t = maxf(0.0, _claim_t - dt)
		queue_redraw()
	if not _unlocked and _flag_ok():
		_unlocked = true
		active = true
		visible = true
		if not LxBossDeathBeat.running() or claimed: # D11 DEATHWAIT: during his death beat the Hood's pop plays it, once
			_emit_sfx("shrine_unlock")
		LxBossDeathBeat.after(_unlock_star) # and the stand's star after his fall
		if not claimed:
			_spawn_drop(false)
		_sig_watch = 1.2
		queue_redraw()
	elif _unlocked and not claimed and not LxHudFx.flash_reduced():
		queue_redraw()


func _unlock_star() -> void:
	if LxGroundDecals.active_instance != null and is_instance_valid(LxGroundDecals.active_instance):
		LxGroundDecals.active_instance.add_decal(LxGroundDecals.Kind.PRISM_STAR, pos, 16.0, 6.0)


func interact(_actor: Node = null) -> bool:
	if not active or not _unlocked or claimed or _drop_flying():
		return false
	claimed = true
	_claim_t = 0.65
	set_powered(true)
	if Lx.state != null:
		Lx.state.story_flags["item_shutter_hood"] = true
		Lx.state.story_flags["manor_parlor_key"] = true
	if LxIsland1Rule.active_instance != null:
		LxIsland1Rule.active_instance.sync_shutter_hood()
	if Lx.events != null:
		Lx.events.narration_requested.emit("ISL1_POW_HOOD", "title", 3.4)
	_emit_shake(0.16)
	if Lx.hitstop != null:
		Lx.hitstop.trigger(0.06)
	_emit_sfx("shrine_claimed")
	_emit_sfx("shadow_whisper")
	_emit_gust(76.0, 64.0, Vector2(0.0, -8.0))
	if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
		LxDarknessLayer.active_instance.add_burst_light(pos, 88.0, 0.90 if LxHudFx.flash_reduced() else 1.35, 0.48)
	_notify_linked_targets(true)
	_emit_save("shutter_hood")
	if _drop != null and is_instance_valid(_drop):
		_drop.take() # taken at the stand: still show it held up over Wick
	queue_redraw()
	return true


## The half lantern was already paid at the fall (LxBossHud shows its card); taking the drop is the moment it is seen.
func _take_half() -> void:
	_emit_sfx("ember_pickup")


func _emit_shake(amp: float) -> void:
	if Lx.events != null:
		Lx.events.shake_requested.emit(amp * (0.45 if LxHudFx.flash_reduced() else 1.0))


func get_interact_prompt() -> String:
	return "ISL1_PROMPT_HOOD" if (active and _unlocked and not claimed and not _drop_flying()) else ""


func get_light_pool() -> Vector4:
	if not visible or (not _unlocked and not claimed):
		return Vector4.ZERO
	if _claim_t > 0.0:
		var u: float = clampf(_claim_t / 0.65, 0.0, 1.0)
		return Vector4(pos.x, pos.y - 6.0, 68.0 * u, (0.85 if LxHudFx.flash_reduced() else 1.15) * u)
	if claimed:
		return Vector4(pos.x, pos.y - 4.0, 24.0, 0.32)
	if _drop != null and is_instance_valid(_drop) and not _drop.waiting(): # D11 DEATHWAIT: no light while it waits
		return Vector4(_drop.item_pos.x, _drop.item_pos.y - 4.0, 48.0, 0.9)
	return Vector4(pos.x, pos.y - 6.0, 48.0, 0.72 if LxHudFx.flash_reduced() else 0.85)


func save_state() -> Dictionary:
	return {"active": active, "claimed": claimed}


func load_state(d: Dictionary) -> void:
	super.load_state(d)
	claimed = bool(d.get("claimed", claimed)) or (Lx.state != null and bool(Lx.state.story_flags.get("item_shutter_hood", false)))
	_unlocked = _flag_ok()
	active = _unlocked
	visible = true
	queue_redraw()


func _draw() -> void:
	if not visible:
		return
	var c_void: Color = PAL["void"] as Color
	var c_night: Color = PAL["night"] as Color
	var c_wine: Color = PAL["wine"] as Color
	var c_gold: Color = PAL["gold"] as Color
	var c_ice: Color = PAL["ice"] as Color
	var c_cream: Color = PAL["cream"] as Color
	var red: bool = LxHudFx.flash_reduced()
	LxToyDraw.draw_contact_shadow(self, Vector2(1.0, 7.0), 10.0, 3.0)
	# Velvet tailor mannequin plinth
	LxToyDraw.draw_bevel_box(self, Rect2(-9.0, -2.0, 18.0, 9.0), c_night, PAL["dusk"] as Color, PAL["stone"] as Color, c_void)
	draw_rect(Rect2(-6.0, 1.0, 12.0, 2.0), c_wine if not claimed else PAL["mauve"] as Color)
	if not claimed and not _unlocked:
		# locked: the Hood hangs dark on the mannequin's stand, cowl up, its brass clasp shut (a slow glint)
		draw_rect(Rect2(-1.0, -5.0, 2.0, 3.0), PAL["stone"] as Color)
		_draw_cloak(-5.0, false)
		if not red and fmod(_clock, 2.6) < 0.25:
			draw_rect(Rect2(0.0, -14.0, 1.0, 1.0), c_cream)
	elif not claimed and _drop != null and is_instance_valid(_drop):
		# the Hood is out (the drop draws it): the stand waits empty, its clasp cradle open, calling while it flies home
		draw_rect(Rect2(-1.0, -5.0, 2.0, 3.0), PAL["stone"] as Color)
		draw_rect(Rect2(-4.0, -3.0, 8.0, 3.0), c_void)
		draw_rect(Rect2(-3.0, -2.0, 6.0, 1.0), c_ice if (_drop.is_resting() or red or fmod(_clock, 0.4) < 0.2) else c_cream)
		if _drop_flying():
			var cu: float = fmod(_clock, 0.5) / 0.5
			draw_arc(Vector2(0.0, -2.0), roundf(lerpf(16.0, 4.0, cu)), 0.0, TAU, 16, Color(c_ice, (0.4 if red else 0.8) * cu), 1.0, false)
	elif not claimed:
		var bob: float = 0.0 if red else roundf(sin(_clock * 3.2) * 2.0)
		var cy: float = -12.0 + bob
		# Soft dusk stealth aura behind the Shutter Hood
		var r1: float = 8.0 + (0.0 if red else fmod(_clock * 12.0, 9.0))
		draw_arc(Vector2(0.0, cy), roundf(r1), 0.0, TAU, 16, Color(c_ice, 0.38 if red else 0.55), 1.0, false)
		# The hooded velvet cloak lifts off its stand, brass shutter clasp glowing, a crescent stitch on the cowl
		draw_rect(Rect2(-1.0, -5.0, 2.0, 3.0), PAL["stone"] as Color)
		_draw_cloak(cy + 6.0, true)
		draw_rect(Rect2(-1.0, cy - 4.0, 1.0, 1.0), c_cream)
		draw_rect(Rect2(2.0, cy - 8.0, 1.0, 2.0), c_ice)
	else:
		# Recessed empty clasp cradle once claimed (greyscale-legible)
		draw_rect(Rect2(-4.0, -3.0, 8.0, 3.0), c_void)
		draw_rect(Rect2(-3.0, -2.0, 6.0, 1.0), PAL["mauve"] as Color)
		if _claim_t > 0.0:
			var u: float = 1.0 - clampf(_claim_t / 0.65, 0.0, 1.0)
			var a_ring: float = (1.0 - u) * (0.55 if red else 0.92)
			draw_arc(Vector2(0.0, -10.0), roundf(lerpf(6.0, 24.0 if red else 32.0, u)), 0.0, TAU, 20, Color(c_ice, a_ring), 1.0 if red else 2.0, false)
			draw_arc(Vector2(0.0, -10.0), roundf(lerpf(4.0, 18.0 if red else 22.0, u)), 0.0, TAU, 16, Color(c_gold, a_ring), 1.0, false)
	_draw_signal_pulses()


## The Shutter Hood as a cowled cloak, hem at `hem_y`: a void outline, plum velvet (wine folds when lit), a mauve rim on
## the lit (west) side, the cowl's dark opening and the brass clasp at the throat. 16 px wide, 20 px tall.
func _draw_cloak(hem_y: float, lit: bool) -> void:
	var y: float = hem_y
	var outline := PackedVector2Array([Vector2(0, y - 20), Vector2(-5, y - 16), Vector2(-6, y - 11), Vector2(-8, y - 9),
		Vector2(-9, y + 1), Vector2(9, y + 1), Vector2(8, y - 9), Vector2(6, y - 11), Vector2(5, y - 16)])
	draw_colored_polygon(outline, PAL["void"] as Color)
	var body := PackedVector2Array([Vector2(0, y - 19), Vector2(-4, y - 16), Vector2(-5, y - 11), Vector2(-7, y - 9),
		Vector2(-8, y), Vector2(8, y), Vector2(7, y - 9), Vector2(5, y - 11), Vector2(4, y - 16)])
	draw_colored_polygon(body, (PAL["plum"] if lit else PAL["dusk"]) as Color)
	var rim: Color = (PAL["stone"] if lit else PAL["mauve"]) as Color
	for i: int in 4: # lit west edge of the cowl and shoulder
		draw_rect(Rect2(-4.0 - float(i), y - 16.0 + float(i) * 2.0, 1.0, 2.0), rim)
	draw_rect(Rect2(-7.0, y - 8.0, 1.0, 7.0), rim)
	var fold: Color = (PAL["wine"] if lit else PAL["plum"]) as Color
	draw_rect(Rect2(-3.0, y - 7.0, 1.0, 6.0), fold)
	draw_rect(Rect2(3.0, y - 7.0, 1.0, 6.0), fold)
	draw_colored_polygon(PackedVector2Array([Vector2(0, y - 16), Vector2(-2, y - 14), Vector2(-2, y - 11), Vector2(2, y - 11),
		Vector2(2, y - 14)]), PAL["void"] as Color) # the empty cowl
	draw_rect(Rect2(-1.0, y - 10.0, 2.0, 2.0), (PAL["gold"] if lit else PAL["stone"]) as Color) # the clasp
	draw_rect(Rect2(-8.0, y, 16.0, 1.0), PAL["void"] as Color)
