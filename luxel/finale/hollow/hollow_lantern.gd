class_name LxHollowLantern
extends LxInteractable
## The lantern, where it bounced into the side passage (1:hollow_r5): tipped on its side in the hoard, the glass
## cracked, the flame down to a coal that still beats, its broken chain beside it. It can't be taken while any of the
## brood in the room lives (or a wave is still to come). FINALE2 HOLLOW2 beat 5, REUNITED (sketch `rejoin`): E kneels
## him beside it, he threads the split link at the end of the chain in his fist through the lantern's handle (LOCK, a
## click and a gold spark), pulls it tight, and the light comes back to his hand as he rises (LIFT). Then
## LxFinale.FLAG_FOUND and the room goes to SKY2 (LxSkyFinale.begin(Lx.world, wick)). Times = SCORE2's "reunite" cue.

const KNEEL_AT: float = 0.8   # knelt; the threading starts
const LOCK_AT: float = 2.25   # the link closes on the handle
const LIFT_AT: float = 2.25   # it is lifted as the chain draws tight...
const CATCH_AT: float = 3.0   # ...and the light is back in his hand
const END_AT: float = 3.8
const SKY_PATH: String = "res://luxel/finale/sky/sky_finale.gd"
const ATLAS_PATH: String = "res://luxel/art/props/hollow.json"

var taken: bool = false
var beat_t: float = -1.0      # time into the pickup beat (-1 = not playing)
var handed: bool = false      # LxSkyFinale.begin has been called
var _flare: float = 0.0
var _pulse_in := 1.4
var _wick_ref: LxWick = null
var _sheet: LxSpriteSheet = null


func setup(spec: Dictionary) -> void:
	super.setup(spec)
	kind = "hollow_lantern"
	radius = 10.0
	if LxFinale.flag(LxFinale.FLAG_FOUND):
		taken = true
	z_index = -4 # it lies on the floor: under Wick and the brood when they walk over it (Marwan, 2026-12-18: it drew on top of him)
	_sheet = LxSpriteSheet.load_sheet(ATLAS_PATH)


func save_state() -> Dictionary:
	return {"active": active, "taken": taken}


func load_state(d: Dictionary) -> void:
	super.load_state(d)
	taken = taken or bool(d.get("taken", false))


func get_draw_rect() -> Rect2:
	return Rect2(Vector2(-12.0, -11.0), Vector2(26.0, 16.0))


## Any of the brood alive in the room, or a wave still to drop (FINALE2: the whole fight, not only the Maw).
func guarded() -> bool:
	if region == null or not region.has_method("get_enemies"):
		return false
	for e: LxEnemyBrain in region.call("get_enemies") as Array[LxEnemyBrain]:
		if is_instance_valid(e) and e.is_alive() and e.kind.begins_with("brood_"):
			return true
	if region.has_method("get_interactables"):
		for it: Variant in region.call("get_interactables") as Array:
			if it is LxHollowWave and is_instance_valid(it) and (it as LxHollowWave).blocking():
				return true
	return false


func get_interact_prompt() -> String:
	return "" if (taken or beat_t >= 0.0 or guarded()) else "PROMPT_FIN_TAKE"


func interact(actor: Node = null) -> bool:
	if taken or beat_t >= 0.0 or guarded():
		return false
	var w: LxWick = actor as LxWick if actor is LxWick else (Lx.player as LxWick if Lx.player is LxWick else null)
	if w == null:
		return false
	begin_pickup(w)
	return true


func begin_pickup(w: LxWick) -> void:
	_wick_ref = w
	beat_t = 0.0
	w.release_fire()
	var face: Vector2 = pos - w.global_position
	w.facing = face.normalized() if face.length() > 1.0 else Vector2.DOWN
	if LxHollowPose.has_row("reunite"): # WICK's row has the lantern in it at anchor + (8..19, -12..1): kneel there
		var fx := 1.0 if face.x >= 0.0 else -1.0
		w.facing = Vector2(fx, 0.0)
		w.global_position = pos + Vector2(-13.0 * fx, 3.0)
		w.last_pos = w.global_position
	LxCinematic.begin(self, w.facing, 0.3)
	z_index = 5 # Wick is drawn here for the beat, with the lantern in front of his hands
	w.visible = false
	_emit_sfx("hollow_lantern_beat")
	_focus(pos.lerp(w.global_position, 0.5) + Vector2(0.0, -8.0), 0.5)
	var m := LxHollow.music()
	if m != null:
		m.call("play", "reunite", 0.12)
	elif Lx.audio != null:
		Lx.audio.silence_music(0.3)


func _focus(p: Vector2, blend: float) -> void:
	if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("set_cinematic_focus"):
		Lx.camera.set_cinematic_focus(p, blend)


func tick(dt: float) -> void:
	super.tick(dt)
	_flare = maxf(0.0, _flare - dt)
	if not taken and beat_t < 0.0:
		_pulse_in -= dt
		if _pulse_in <= 0.0:
			_pulse_in = TAU / 3.2 * 2.0
			_emit_sfx("hollow_lantern_beat")
	if beat_t >= 0.0:
		var was: float = beat_t
		beat_t += dt
		var w: LxWick = _wick_ref if (_wick_ref != null and is_instance_valid(_wick_ref)) else null
		if was < LOCK_AT and beat_t >= LOCK_AT:
			_emit_sfx("hollow_reunite_lock")
			if Lx.events != null:
				Lx.events.hitstop_requested.emit(0.05)
		if was < CATCH_AT and beat_t >= CATCH_AT:
			_catch(w)
		if was < END_AT and beat_t >= END_AT:
			_end_beat(w)
	queue_redraw()


## The coal catches in his hand: the light is back.
func _catch(w: LxWick) -> void:
	taken = true
	_flare = 0.9
	if Lx.state != null:
		Lx.state.story_flags[LxFinale.FLAG_FOUND] = true
	_emit_sfx("hollow_lantern_take")
	if Lx.events != null:
		Lx.events.shake_requested.emit(0.1 if LxHudFx.flash_reduced() else 0.22)
		Lx.events.hitstop_requested.emit(0.08)
	if w != null:
		if w.has_method("sync_unlocks_from_state"):
			w.call("sync_unlocks_from_state")
		if w.lantern != null:
			w.lantern.reset_to_hand(w.global_position)
			w.lantern.visible = false # the reunite row holds it until he has risen (_end_beat)
		w.spawn_ring(w.global_position + Vector2(0.0, -8.0), 4.0, 46.0, 0.45, LxPalette.color("gold"), 2.0)
	if region != null and region.has_method("save_interactables_to_state"):
		region.call("save_interactables_to_state")
	_emit_save("fin_lantern_found")


func _end_beat(w: LxWick) -> void:
	beat_t = -1.0
	if w != null:
		w.visible = true
		if w.lantern != null:
			w.lantern.visible = true
	LxCinematic.end(0.3)
	if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("clear_cinematic_focus"):
		Lx.camera.clear_cinematic_focus(0.4)
	hand_to_sky(w)


## SKYFALL takes the room from here (its own file; a missing one is only a note in the log).
func hand_to_sky(w: LxWick) -> void:
	if handed or w == null:
		return
	handed = true
	LxHollow.call_static(SKY_PATH, "begin", [Lx.world, w])


func get_light_pool() -> Vector4:
	var beat: float = 0.5 + 0.5 * sin(_clock * 3.2)
	if taken:
		if _flare > 0.0:
			var c := pos + _hand_pos()
			return Vector4(c.x, c.y, 194.0 * _flare, (1.25 if LxHudFx.flash_reduced() else 1.9) * _flare)
		return Vector4.ZERO
	var lift := smoothstep(LIFT_AT, CATCH_AT, beat_t)
	var at := pos + _hand_pos() * lift
	var r: float = 56.0 + 6.0 * beat + lift * 28.0
	return Vector4(at.x, at.y - 4.0, r, 0.95 + 0.25 * beat)


func _c(n: String) -> Color:
	return LxPalette.color(n)


func _hand_pos() -> Vector2:
	var w: LxWick = _wick_ref if (_wick_ref != null and is_instance_valid(_wick_ref)) else null
	return (w.global_position + Vector2(signf(w.facing.x), -11.0) - pos) if w != null else Vector2(0.0, -10.0)


func _draw() -> void:
	if beat_t >= 0.0 and LxHollowPose.has_row("reunite"):
		_draw_reunite_row()
		return
	if taken and _flare <= 0.0:
		return
	var beat: float = 0.5 + 0.5 * sin(_clock * 3.2)
	if taken: # the catch: a ring and rays from his hand, then nothing (his own lantern draws from here on)
		var hp: Vector2 = _hand_pos().round()
		var r: float = roundf(lerpf(30.0, 6.0, _flare / 0.9))
		for i: int in 16:
			var a: float = float(i) / 16.0 * TAU
			draw_rect(Rect2(hp + (Vector2(cos(a), sin(a) * 0.7) * r).round(), Vector2(2.0, 2.0)), _c("gold" if i % 2 == 0 else "cream"))
		return
	var lift: float = 0.0
	if beat_t >= LIFT_AT:
		lift = clampf((beat_t - LIFT_AT) / (CATCH_AT - LIFT_AT), 0.0, 1.0)
	var at: Vector2 = Vector2.ZERO.lerp(_hand_pos(), smoothstep(0.0, 1.0, lift)).round()
	# Handcrafted pixel-art fallen lantern with coiled broken chain when resting in the hoard
	if beat_t < 0.0 and _sheet != null:
		_sheet.draw_prop(self, Vector2.ZERO, "fallen_lantern", _clock)
		return
	# shadow while it lies
	if lift <= 0.0:
		draw_rect(Rect2(Vector2(-7.0, 0.0), Vector2(14.0, 2.0)), _c("void"))
	if beat_t >= 0.0:
		_draw_reunite(at, lift)
	else: # fallback if sheet missing
		LxHollowPose.draw_chain(self, Vector2(6.0, -4.0), Vector2(17.0, 1.0), 2.0)
	_draw_lantern(at, beat, lift)


## FINALE2 with WICK's `reunite` row (8 frames, 1.64 s, the lantern in the sprite): stretched over the cue's 3.8 s so
## the link closes on LOCK and he rises with the light on LIFT; a click of gold at the handle on LOCK, the catch's ring.
func _draw_reunite_row() -> void:
	var w: LxWick = _wick_ref if (_wick_ref != null and is_instance_valid(_wick_ref)) else null
	if w == null:
		return
	var wp := w.global_position - pos
	LxHollowPose.draw_wick(self, wp, "reunite", w.facing, beat_t * 1.64 / END_AT)
	var handle := wp + Vector2(13.0 * w.facing.x, -9.0)
	if beat_t >= LOCK_AT and beat_t < LOCK_AT + 0.3:
		var r := (beat_t - LOCK_AT) / 0.3
		for i: int in 8:
			var a := float(i) / 8.0 * TAU
			draw_rect(Rect2((handle + Vector2(cos(a), sin(a)) * (2.0 + 7.0 * r)).round(), Vector2(1, 1)), _c("cream" if i % 2 else "gold"))
	if taken and _flare > 0.0:
		var hp: Vector2 = (wp + Vector2(7.0 * w.facing.x, -9.0)).round()
		var rr: float = roundf(lerpf(30.0, 6.0, _flare / 0.9))
		for i: int in 16:
			var a: float = float(i) / 16.0 * TAU
			draw_rect(Rect2(hp + (Vector2(cos(a), sin(a) * 0.7) * rr).round(), Vector2(2.0, 2.0)), _c("gold" if i % 2 == 0 else "cream"))


## FINALE2 (fallback rows): Wick knelt beside it, the chain in his fist; the split link carried to the handle, closed, drawn tight.
func _draw_reunite(at: Vector2, lift: float) -> void:
	var w: LxWick = _wick_ref if (_wick_ref != null and is_instance_valid(_wick_ref)) else null
	if w == null:
		return
	var wp := w.global_position - pos
	var fx := 1.0 if -wp.x >= 0.0 else -1.0
	LxHollowPose.draw_wick(self, wp, "reunite", Vector2(fx, 0.0), beat_t)
	var hand := wp + LxHollowPose.hands("reunite", fx)
	var handle := at + (Vector2(6.0, -4.0) if lift < 0.5 else Vector2(0.0, -12.0))
	var k := smoothstep(KNEEL_AT, LOCK_AT, beat_t)
	var link := hand.lerp(handle, k)
	var sag := lerpf(7.0, 0.0, smoothstep(LOCK_AT, CATCH_AT, beat_t))
	LxHollowPose.draw_chain(self, hand, link, sag, 0.0, smoothstep(LOCK_AT, CATCH_AT, beat_t), beat_t)
	if beat_t < LOCK_AT: # the split link, open, carried to the handle
		var o := link.round()
		draw_rect(Rect2(o + Vector2(-2, -1), Vector2(1, 3)), _c("apricot"))
		draw_rect(Rect2(o + Vector2(-1, -2), Vector2(2, 1)), _c("apricot"))
		draw_rect(Rect2(o + Vector2(-1, 2), Vector2(2, 1)), _c("apricot"))
	elif beat_t < LOCK_AT + 0.3: # closed: a click of gold
		var r := (beat_t - LOCK_AT) / 0.3
		for i: int in 8:
			var a := float(i) / 8.0 * TAU
			draw_rect(Rect2((handle + Vector2(cos(a), sin(a)) * (2.0 + 7.0 * r)).round(), Vector2(1, 1)), _c("cream" if i % 2 else "gold"))


## Wick's lantern tipped on its side (upright again once lifted): a brass frame, cracked glass, a coal for a flame.
func _draw_lantern(o: Vector2, beat: float, lift: float) -> void:
	if lift < 0.5:
		# on its side, top to the east: frame 11 x 7
		var p := o + Vector2(-6.0, -7.0)
		draw_rect(Rect2(p, Vector2(11, 7)), _c("night"))
		draw_rect(Rect2(p + Vector2(1, 1), Vector2(9, 5)), _c("apricot"))
		draw_rect(Rect2(p + Vector2(2, 1), Vector2(6, 5)), _c("deep"))                 # the glass
		draw_rect(Rect2(p + Vector2(3, 2), Vector2(3, 3)), _c("coral" if beat < 0.5 else "apricot"))  # the coal
		if beat > 0.65:
			draw_rect(Rect2(p + Vector2(4, 3), Vector2(1, 1)), _c("gold"))
		draw_rect(Rect2(p + Vector2(2, 1), Vector2(1, 2)), _c("ice"))                 # a glint
		draw_rect(Rect2(p + Vector2(6, 4), Vector2(2, 1)), _c("night"))               # the crack in the glass
		draw_rect(Rect2(p + Vector2(10, 2), Vector2(2, 3)), _c("gold"))               # the cap
		draw_rect(Rect2(p + Vector2(12, 3), Vector2(1, 1)), _c("apricot"))            # the ring of the handle
		draw_rect(Rect2(p + Vector2(-1, 2), Vector2(1, 3)), _c("gold"))               # the base
	else:
		var q := o + Vector2(-3.0, -10.0)
		draw_rect(Rect2(q, Vector2(7, 10)), _c("night"))
		draw_rect(Rect2(q + Vector2(1, 1), Vector2(5, 8)), _c("apricot"))
		draw_rect(Rect2(q + Vector2(1, 2), Vector2(5, 6)), _c("deep"))
		draw_rect(Rect2(q + Vector2(2, 3), Vector2(3, 3)), _c("gold" if beat_t < CATCH_AT - 0.1 else "cream"))
		draw_rect(Rect2(q + Vector2(2, -2), Vector2(3, 2)), _c("gold"))
