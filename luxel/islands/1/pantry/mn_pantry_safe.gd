class_name LxMnPantrySafe
extends LxToy
## The pantry safe behind the Bellmaker's portrait (1:manor_r3). Review: docs/fullgame/level_qa/manor_r3_review.md;
## the contraption's redesign: docs/fullgame/compete/work/D4M_PUZZLE2.md "Portrait safe redesign".
## One contraption on the cupboard wall's face (sheet `manor_pantry`: pantry_portrait, pantry_swing, pantry_safe_open,
## pantry_wheel): a lock bonnet (the moon window the eye lights while it sleeps, the safe's combination wheel, the
## Bellmaker's bell), a rail of six tumbler studs, and the portrait itself as the safe's door. The wheel turns while
## Wick stands at it (a full turn of its 12 frames a tumbler, a ratchet tick each quarter, a tumbler per need/6 s, each
## creaking the portrait a step off the wall) and keeps its tumblers when he steps away. If the portrait's eye
## (mn_pantry_eye) sees him, the wheel spins back and the studs go dark. Six: the portrait swings back on its left hinge,
## the eye with it, and the safe stands open: the butler's gloves (mn_butler_gloves, Clue #1) and Key 1 on its shelf.
## Props: need (s, default 3.0), open_flag (default manor_r3_safe_open), key_id (manor_key_1), gloves_id (clue_r3_butler).
## No clipping (Marwan, 2026-12-05): the whole sprite sits on the wall face above the floor line (its anchor is the toy's
## point + ART_OFS: world (80, 79) for the room's (65, 85)) and draws at z -1, under Wick and every foe; the parts that
## must read in the dark (the wheel, the studs, the latch seam) draw on LxMnPantryOverlay, cut out under every body. Wick
## turns at the wheel (TURN_SPOT, hand on its rim). Jam fix (Marwan 2026-12-17: "should be on other side and easier to
## click"): the wheel is left of the frame (hinge side), E works from further off and the step onto the spot is walked.
## Nothing to miss (Marwan, 2026-12-05: "sometimes I miss the key when I finish turning and run away fast"): once the
## portrait has swung, Key 1 rises out of the safe, hovers a beat over it, and flies to Wick wherever he is in the room
## (a homing LxRewardDrop: the WICK KEY card and the spark to the HUD's key count on arrival); then the gloves follow it
## and are read on arrival (the clue line, clue_butler). Leaving the room before either lands credits both as it
## unloads; a later visit with either still owed sends it to him at once.

const SHEET: String = "res://luxel/art/props/manor_pantry.json"
const PIPS: int = 6
# Rounds 2-3 (Marwan, 2026-12-17: "the wheel should be next to the pantry"; "look where he is turning from far from the
# wheel"): the wheel is on its own mount beside the portrait, low at Wick's hand height, a rod up to the lock barrel. It
# works only with his hand on it: he turns at TURN_SPOT facing it; E within APPROACH_R steps him there first; leaving
# TURN_ZONE stops it. The toy's point is the spot (E, the prompt and Pip's hint find it).
const TURN_SPOT: Vector2 = Vector2(65.0, 85.0) # world: his feet when his lantern side touches the rim's lower right
const TURN_ZONE: Rect2 = Rect2(63.5, 84.0, 3.0, 4.0) # his feet while turning: the spot, give or take a pixel or two
const APPROACH_R: float = 22.0 # E within this of the spot (on the floor) steps him onto it (the reach is 24)
const STEP_SECS: float = 0.12 # the shortest step; a longer one goes at STEP_SPEED, about his walking pace
const STEP_SPEED: float = 110.0
const SWING_SECS: float = 0.7
const KEY_DELAY: float = 0.15
const GLOVE_DELAY: float = 0.35
const ART_OFS: Vector2 = Vector2(15.0, -6.0) # toy point (65, 85) -> the sprite's anchor, world (80, 79) on the wall
const WHEEL_OFS: Vector2 = Vector2(-26.0, -6.0) # the wheel's centre from the anchor: world (54, 73), low left of the frame
const LOCK_OFS: Vector2 = Vector2(0.0, -25.0) # the lock barrel in the bonnet the rod turns
const STUD_DX: Array[float] = [-9.0, -6.0, -3.0, 2.0, 5.0, 8.0] # the six studs' left columns from the anchor
const STUD_DY: float = -19.0
const DOOR: Rect2 = Rect2(-10.0, -16.0, 21.0, 17.0) # the portrait door, from the anchor
const SHELF_KEY: Vector2 = Vector2(4.0, -6.0) # where Key 1 comes out (the lower shelf), from the anchor
const SHELF_GLOVES: Vector2 = Vector2(-2.0, -6.0)
const WHEEL_FRAMES: int = 12 # pantry_wheel: 30 degrees a frame, one full turn of the wheel per tumbler
const RATCHET_EVERY: int = 3 # a ratchet tick every quarter turn
const SPIN_SECS: float = 0.45
const HOVER_S: float = 0.35
# PANTRY_WHEEL (notes docs/fullgame/compete/work/PANTRY_WHEEL.md): each seated tumbler creaks the portrait a step off the
# wall (frames pantry_creak 0..6: front, gilt side, dark gap) with a creak, a click and dust; a spin-back shuts it a step
# at a time. Near the wheel and not turning, a small rocking nudge every INVITE_EVERY s (no arrows, no words).
const CREAK_FRONT: Array[int] = [21, 20, 19, 18, 17, 16, 15]
const CREAK_SIDE: Array[int] = [0, 1, 1, 2, 2, 2, 2]
const CREAK_GAP: Array[int] = [0, 0, 1, 1, 2, 3, 4]
const GAP_LIGHT_H: Array[int] = [0, 0, 7, 10, 13, 15, 15]
const LEAK_H: Array[int] = [0, 4, 7, 9, 11, 13, 15] # the light round the latch edge, on the wall beside the frame
const INVITE_EVERY: float = 1.8
const INVITE_SECS: float = 0.5
const INVITE_NEAR: float = 46.0
# Marwan, 2026-12-16: "highlight it slightly more like in video games you can interact with": near the wheel and not
# turning, a thin cream outline fades in round it and breathes (HL_PERIOD), as games mark what can be used.
const HL_RING_R: float = 5.6
const HL_PERIOD: float = 1.2
const KEY_FORCE_S: float = 5.0 # a key still owed this long after the swing is put straight in Wick's hands

var need: float = 3.0
var progress: float = 0.0
var turning: bool = false
var opened: bool = false
var resets: int = 0
var clicks: int = 0 ## ratchet clicks turned (look only; checks read it)
var creak: int = 0 ## the stage the portrait is drawn ajar (0 flush .. 6), look only; checks read it
var creaks: int = 0 ## creak steps opened (checks)
var creak_backs: int = 0 ## creak steps shut again by a spin-back (checks)
var invites: int = 0 ## the wheel's idle nudges shown (checks)
var highlight: float = 0.0 ## the wheel's use outline, 0..1 (look only; checks read it)
var key_forced: bool = false ## the watchdog put the key in Wick's hands (checks)
var stepping: bool = false ## E from beside the spot: he steps onto it, then turns
var _step_t: float = 0.0
var _step_secs: float = STEP_SECS
var _step_from: Vector2 = Vector2.ZERO
var open_flag: String = "manor_r3_safe_open"
var key_id: String = "manor_key_1"
var gloves_id: String = "clue_r3_butler"
var _sheet: LxSpriteSheet = null
var _swing: float = 0.0
var _spin_t: float = 0.0
var _spin_from: float = 0.0
var _wheel_f: int = 0
var _wheel_total: int = 0 # frames turned since the wheel last stood at the start
var _spin_from_total: float = 0.0
var _invite_t: float = 0.0
var _creak_flash: float = 0.0
var _owed_t: float = 0.0
var _dust_p: PackedVector2Array = PackedVector2Array()
var _dust_v: PackedVector2Array = PackedVector2Array()
var _dust_l: PackedFloat32Array = PackedFloat32Array()
var _click_t: float = 0.0
var _key: Object = null
var _gloves: Object = null
var _key_wait: float = KEY_DELAY
var _drop: LxRewardDrop = null
var _glove_wait: float = GLOVE_DELAY
var _glove_t: float = -1.0 # < 0: not flying
var _glove_s: float = 0.8
var _glove_pos: Vector2 = Vector2.ZERO
var _ov: LxMnPantryOverlay = null
var _fly: Node2D = null
var _pip_flash: float = 0.0
# D7 PUZZLE3 (a solved step's hint fades for good): after the swing the strip holds STRIP_HOLD_S, fades STRIP_FADE_S.
const STRIP_HOLD_S: float = 0.8
const STRIP_FADE_S: float = 1.0
var strip_a: float = 1.0
var _strip_hold: float = STRIP_HOLD_S


func _toy_setup() -> void:
	kind = "mn_pantry_safe"
	radius = 10.0
	need = maxf(0.5, float(props.get("need", 3.0)))
	open_flag = str(props.get("open_flag", "manor_r3_safe_open")).strip_edges()
	key_id = str(props.get("key_id", "manor_key_1")).strip_edges()
	gloves_id = str(props.get("gloves_id", "clue_r3_butler")).strip_edges()
	_sheet = LxSpriteSheet.load_sheet(SHEET)
	opened = Lx.state != null and bool(Lx.state.story_flags.get(open_flag, false))
	_swing = 1.0 if opened else 0.0
	progress = need if opened else 0.0
	strip_a = 0.0 if opened else 1.0
	_strip_hold = STRIP_HOLD_S
	turning = false
	z_index = -1 # on the wall: under Wick and every foe (the y-sorted world is z 0)
	creak = PIPS if opened else 0
	_wheel_total = 0
	_wheel_f = 0
	_owed_t = 0.0
	_dust_p.clear(); _dust_v.clear(); _dust_l.clear()
	if _ov == null:
		_ov = LxMnPantryOverlay.make(self, Rect2(anchor() + Vector2(-31.0, -31.0), Vector2(46.0, 32.0)), _draw_glow)
		_fly = Node2D.new() # the gloves' flight: above the dark and never cut out (it lands on Wick)
		_fly.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_ov.get_parent().add_child(_fly)
		_fly.draw.connect(_draw_flight)
	queue_redraw()


func is_solid() -> bool:
	return false


func is_open() -> bool:
	return opened


func pips() -> int:
	return clampi(int(floorf(progress / (need / float(PIPS)) + 0.0001)), 0, PIPS)


## Where the art is drawn, from the toy's point (overlap tools): the mount on the left, the bonnet, the door.
func get_draw_rect() -> Rect2:
	return Rect2(ART_OFS + Vector2(-31.0, -30.0), Vector2(44.0, 31.0))


func anchor() -> Vector2: # the sprite's anchor in the world (its bottom row on the wall, the portrait's foot centre)
	return (pos + ART_OFS).round()


func wheel_at() -> Vector2: # the wheel's centre in the world
	return anchor() + WHEEL_OFS


## True when Wick standing with his feet at p can turn the wheel (at it, his hand on its rim).
func can_turn_from(p: Vector2) -> bool:
	return TURN_ZONE.has_point(p)


## True when E from feet at p steps him onto the spot (on the floor, a step or two from it).
func can_reach_from(p: Vector2) -> bool:
	return p.y > 81.0 and p.distance_to(pos) <= APPROACH_R


## The world rect of what draws above the dark (wheel, studs, seam): checks keep it on the wall, and while shut the
## E: TURN plate steps off it (hud_keep_clear: the plate used to sit right on the small wheel it names).
func glow_rect() -> Rect2:
	return Rect2(anchor() + Vector2(-31.0, -30.0), Vector2(44.0, 31.0))

func hud_keep_clear() -> Rect2: return Rect2() if opened else glow_rect()


func overlay() -> LxMnPantryOverlay:
	return _ov


func get_interact_prompt() -> String:
	if opened or not _wick_near():
		return ""
	return "" if (turning or stepping) else "PROMPT_MN_TURN"


func interact(_actor: Node = null) -> bool:
	if opened or not _wick_near():
		return false
	if not turning and not stepping:
		var w: Node2D = _wick_node()
		if w != null and not _wick_at_wheel():
			stepping = true # a step onto the spot first: the wheel turns only under his hand
			_step_t = 0.0
			_step_from = w.global_position
			_step_secs = maxf(STEP_SECS, _step_from.distance_to(pos) / STEP_SPEED)
			return true
		turning = true
		_emit_sfx("clockwork_tick")
	return true


## The eye saw Wick: the wheel spins back to the start.
func alarm() -> void:
	if opened:
		return
	turning = false
	if progress > 0.0:
		resets += 1
		_spin_from = progress
		_spin_from_total = float(_wheel_total)
		_spin_t = SPIN_SECS
		progress = 0.0
		_emit_sfx("door_locked")
		queue_redraw()


func get_light_pool() -> Vector4:
	var a: Vector2 = anchor()
	return Vector4(a.x + 6.0, a.y - 17.0, 48.0, 0.55) # the picture lamp over the frame, reaching the wheel beside it


func tick(dt: float) -> void:
	super.tick(dt)
	_spin_t = maxf(0.0, _spin_t - dt)
	_pip_flash = maxf(0.0, _pip_flash - dt)
	_click_t = maxf(0.0, _click_t - dt)
	_creak_flash = maxf(0.0, _creak_flash - dt)
	_tick_dust(dt)
	highlight = move_toward(highlight, 1.0 if _wants_highlight() else 0.0, dt * 4.0)
	if _ov != null:
		_ov.refresh(is_visible_in_tree())
	if _fly != null:
		_fly.visible = is_visible_in_tree()
		_fly.queue_redraw()
	if opened:
		if _key == null or not is_instance_valid(_key):
			_key = _find_id(key_id)
		if _key_owed() and _key is Node2D:
			(_key as Node2D).visible = false # never drawn on its own: the safe's shelf, then the drop, show it
			_key.set("active", false) # and never offered with a prompt over the swinging door: it comes to Wick
		if _gloves_owed():
			_gloves.set("delivering", true)
		if _swing < 1.0:
			_swing = minf(1.0, _swing + dt / SWING_SECS)
			queue_redraw()
		else:
			_tick_rewards(dt)
			_watch_key(dt)
			if strip_a > 0.0:
				_strip_hold -= dt
				if _strip_hold <= 0.0:
					strip_a = maxf(0.0, strip_a - dt / STRIP_FADE_S)
		return
	if stepping:
		_tick_step(dt)
	if turning:
		if not _wick_at_wheel():
			turning = false
		else:
			_face_wheel()
			var before: int = pips()
			progress = minf(need, progress + dt)
			var want: int = int(floorf(progress / (need / float(PIPS)) * float(WHEEL_FRAMES) + 0.0001))
			while _wheel_total < want:
				_click(1)
			if pips() > before:
				_pip_flash = 0.45
			if progress >= need:
				_open()
		queue_redraw()
	elif _spin_t > 0.0:
		var want_back: int = int(ceilf(_spin_from_total * _spin_t / SPIN_SECS))
		while _wheel_total > want_back:
			_click(-1)
		queue_redraw()
	else:
		if _wheel_total > 0 and progress <= 0.0:
			while _wheel_total > 0:
				_click(-1)
		_tick_invite(dt)
	_set_creak(_lit())


## How many tumbler cells show lit (a spin-back runs them out as the wheel spins back).
func _lit() -> int:
	if opened:
		return PIPS
	if _spin_t > 0.0:
		return clampi(int(floorf(_spin_from * (_spin_t / SPIN_SECS) / (need / float(PIPS)))), 0, PIPS)
	return pips()


## The portrait follows the tumblers a step at a time: each one seated creaks it further off the wall, each one lost
## shuts it a step (the last with a knock and dust along the frame).
func _set_creak(st: int) -> void:
	while creak < st:
		creak += 1
		creaks += 1
		_creak_flash = 0.3
		_emit_sfx("pantry_creak")
		_emit_sfx("pantry_tumbler")
		_puff(6, true)
		queue_redraw()
	while creak > st:
		creak -= 1
		creak_backs += 1
		_puff(8 if creak == 0 else 2, creak == 0)
		queue_redraw()


## The wheel's nudge while Wick is near it and not turning: it rocks a click forward and back, the grip glinting.
func _tick_invite(dt: float) -> void:
	var wp: Vector2 = wick_pos()
	if wp.x < -9000.0 or wp.y <= 80.0 or wp.distance_to(pos) > INVITE_NEAR:
		_invite_t = 0.0
		_wheel_f = posmod(_wheel_total, WHEEL_FRAMES)
		return
	var was: float = _invite_t
	_invite_t += dt
	if _invite_t >= INVITE_EVERY:
		_invite_t -= INVITE_EVERY
		was = 0.0
	if was < INVITE_EVERY - INVITE_SECS and _invite_t >= INVITE_EVERY - INVITE_SECS:
		invites += 1
	var k: float = _invite_t - (INVITE_EVERY - INVITE_SECS)
	var jig: int = 0
	if k >= 0.0:
		jig = [0, 1, 0, -1, 0][clampi(int(k / INVITE_SECS * 5.0), 0, 4)]
	var f: int = posmod(_wheel_total + jig, WHEEL_FRAMES)
	if f != _wheel_f:
		_wheel_f = f
		_click_t = 0.08 if jig != 0 else _click_t
		if _ov != null:
			_ov.queue_redraw()


## Dust shaken off the frame: from its top edge over the latch side (and the gap), or all along the top on a slam.
func _puff(n: int, wide: bool) -> void:
	if LxHudFx.flash_reduced() and n > 3:
		n = 3
	var a: Vector2 = (pos + ART_OFS).round()
	var latch: float = a.x - 10.0 + float(CREAK_FRONT[creak]) + float(CREAK_SIDE[creak])
	for i: int in range(n):
		var x: float = randf_range(a.x - 10.0, a.x + 10.0) if wide else latch + randf_range(-2.0, 2.0)
		var y: float = a.y - 16.0 if (wide or i % 2 == 0) else a.y - randf_range(2.0, 14.0)
		_dust_p.append(Vector2(x, y))
		_dust_v.append(Vector2(randf_range(-6.0, 10.0), randf_range(-14.0, -3.0)))
		_dust_l.append(randf_range(0.45, 0.8))


func _tick_dust(dt: float) -> void:
	var i: int = _dust_l.size() - 1
	while i >= 0:
		_dust_l[i] -= dt
		if _dust_l[i] <= 0.0:
			_dust_p.remove_at(i); _dust_v.remove_at(i); _dust_l.remove_at(i)
		else:
			_dust_v[i] += Vector2(-_dust_v[i].x * 2.0 * dt, 42.0 * dt)
			_dust_p[i] += _dust_v[i] * dt
		i -= 1


## Nothing to miss: a key still owed KEY_FORCE_S after the swing (whatever held it up: the drop waiting on the key's
## flag, Wick away mid-flight) is put straight in his hands, with its card and the HUD spark.
func _watch_key(dt: float) -> void:
	if not _key_owed():
		_owed_t = 0.0
		return
	_owed_t += dt
	if _owed_t < KEY_FORCE_S:
		return
	_owed_t = 0.0
	key_forced = true
	_key.set("_unlocked", true)
	_take_key()
	if _drop != null and is_instance_valid(_drop) and not _drop.is_done():
		_drop.take()


func _wants_highlight() -> bool:
	if opened or turning or _spin_t > 0.0:
		return false
	var wp: Vector2 = wick_pos()
	return wp.x > -9000.0 and wp.y > 80.0 and wp.distance_to(pos) <= INVITE_NEAR


func wheel_frame() -> int:
	return _wheel_f


func _click(step: int) -> void:
	_wheel_total += step
	_wheel_f = posmod(_wheel_total, WHEEL_FRAMES)
	clicks += step
	_click_t = 0.08
	if posmod(_wheel_total, RATCHET_EVERY) == 0:
		_emit_sfx("pantry_ratchet")


func _open() -> void:
	opened = true
	turning = false
	_swing = 0.0
	if not open_flag.is_empty() and Lx.state != null:
		Lx.state.story_flags[open_flag] = true
	_key = _find_id(key_id)
	_gloves = _find_id(gloves_id)
	_owed_t = 0.0
	_emit_sfx("door_open")
	_emit_save("manor_r3_safe")
	set_powered(true)
	emit_power(true)
	queue_redraw()


# ------------------------------------------------------------------------------------------------ the rewards
func _key_owed() -> bool:
	return _key != null and is_instance_valid(_key) and not bool(_key.get("collected"))


func _gloves_owed() -> bool:
	return _gloves != null and is_instance_valid(_gloves) and not bool(_gloves.get("read_done"))


## Key 1 first (it rises out of the safe, hovers, flies to Wick), then the gloves; both land on him.
func _tick_rewards(dt: float) -> void:
	if _gloves == null or not is_instance_valid(_gloves):
		_gloves = _find_id(gloves_id)
	if _drop != null and is_instance_valid(_drop):
		_drop.tick(dt)
	if _key_owed():
		if _drop == null or not is_instance_valid(_drop) or _drop.is_done():
			_key_wait -= dt
			if _key_wait <= 0.0 and bool(_key.get("_unlocked")):
				_drop = LxRewardDrop.spawn(self, LxRewardDrop.Look.KEY, (anchor() + SHELF_KEY).round(), anchor() + Vector2(0.0, 15.0),
					{"on_take": _take_key, "hud_spark": true, "home": true})
		return
	if not _gloves_owed():
		_glove_t = -1.0
		return
	if _glove_t < 0.0:
		_glove_wait -= dt
		if _glove_wait <= 0.0 and Lx.player is Node2D:
			_glove_t = 0.0
			_glove_pos = (anchor() + SHELF_GLOVES).round()
			_glove_s = clampf(0.45 + _glove_pos.distance_to((Lx.player as Node2D).global_position) / 360.0, 0.55, 1.3)
			_gloves.set("lifted", true)
			_emit_sfx("shrine_unlock")
		return
	_glove_t += dt
	if not (Lx.player is Node2D):
		return
	var from: Vector2 = (anchor() + SHELF_GLOVES).round()
	if _glove_t < HOVER_S:
		_glove_pos = from + Vector2(0.0, -8.0 * minf(1.0, _glove_t / 0.2))
		return
	var k: float = clampf((_glove_t - HOVER_S) / _glove_s, 0.0, 1.0)
	var a: Vector2 = from + Vector2(0.0, -8.0)
	var to: Vector2 = (Lx.player as Node2D).global_position + Vector2(0.0, -14.0)
	_glove_pos = a.lerp(to, k) + Vector2(0.0, -(12.0 + a.distance_to(to) * 0.12) * 4.0 * k * (1.0 - k))
	if k >= 1.0:
		_glove_t = -1.0
		_gloves.set("lifted", false)
		if _gloves.has_method("interact"):
			_gloves.call("interact", Lx.player)
		var dl: LxDarknessLayer = LxDarknessLayer.active_instance
		if dl != null and is_instance_valid(dl):
			dl.add_burst_light(to, 48.0, 1.0, 0.5)


func _take_key() -> void:
	if not _key_owed() or not _key.has_method("interact"):
		return
	_key.set("active", true)
	if Lx.player is Node2D and _key is Node2D:
		var wp: Vector2 = (Lx.player as Node2D).global_position # its gust and glint where Wick caught it, not on the shelf
		_key.set("pos", wp)
		(_key as Node2D).position = wp
	_key.call("interact", Lx.player)


## The room is unloading (Wick left, died, or the game reloads it) with a reward still owed: credit it now, quietly
## (no world effects: the world is going), and show its card in whatever comes next.
## (As it leaves the tree: the region removes its toys one by one before freeing any, so the key and gloves are still
## there to read.)
func _exit_tree() -> void:
	if not opened or Lx.state == null:
		return
	if open_flag.is_empty() or not bool(Lx.state.story_flags.get(open_flag, false)):
		return # the safe was shut again (a reset or a check's fresh start): nothing is owed
	if _key_owed():
		_key.set("collected", true)
		_key.set("active", false)
		Lx.state.add_key(str(_key.get("dungeon_id")), str(_key.get("key_kind")), 1)
		var kp: Dictionary = _key.get("props") as Dictionary if _key.get("props") is Dictionary else {}
		var kf: String = str(kp.get("flag_id", kp.get("sets_flag", ""))).strip_edges()
		if not kf.is_empty():
			Lx.state.story_flags[kf] = true
		Lx.state.interactable_states[(_key as LxInteractable).get_state_key()] = (_key as LxInteractable).save_state()
		if Lx.events != null:
			Lx.events.narration_requested.emit("CUE_KEY_FOUND", "title", 2.4)
	if _gloves_owed():
		_gloves.set("read_done", true)
		_gloves.set("lifted", false)
		(_gloves as LxInteractable).raise_flag_prop()
		Lx.state.interactable_states[(_gloves as LxInteractable).get_state_key()] = (_gloves as LxInteractable).save_state()
		var sid: String = str(_gloves.get("string_id"))
		if Lx.events != null and not sid.is_empty():
			Lx.events.narration_requested.emit(sid, str(_gloves.get("style")), float(_gloves.get("duration")))


func _find_id(iid: String) -> Object:
	if iid.is_empty() or region == null or not is_instance_valid(region) or not region.has_method("get_interactables"):
		return null
	for it: Variant in (region.call("get_interactables") as Array):
		if it is Object and is_instance_valid(it) and str((it as Object).get("id")) == iid:
			return it as Object
	return null


func _wick_at_wheel() -> bool:
	var wp: Vector2 = wick_pos()
	if wp.x < -9000.0:
		return false
	return can_turn_from(wp)


func _wick_near() -> bool:
	var wp: Vector2 = wick_pos()
	return wp.x > -9000.0 and (can_turn_from(wp) or can_reach_from(wp))


func _wick_node() -> LxWick:
	return Lx.player as LxWick if (Lx.player != null and is_instance_valid(Lx.player) and Lx.player is LxWick) else null


func _tick_step(dt: float) -> void: # the step onto the spot (eased), facing the wheel; any move of his own cancels it
	var w: LxWick = _wick_node()
	if w == null or opened or w.get_move_input().length_squared() > 0.04 or w.is_dashing() or w.dead:
		stepping = false
		return
	_step_t = minf(_step_secs, _step_t + dt)
	var u: float = _step_t / _step_secs
	var p: Vector2 = _step_from.lerp(pos, u * u * (3.0 - 2.0 * u))
	w.global_position = p
	w.last_pos = p
	_face_wheel()
	if _step_t >= _step_secs:
		stepping = false
		turning = true
		_emit_sfx("clockwork_tick")


func _face_wheel() -> void: # he faces the wheel while turning; his own aim takes over as soon as he walks off
	var w: LxWick = _wick_node()
	if w != null and w.get_move_input().length_squared() <= 0.04:
		w.facing = Vector2.LEFT


func _process(_d: float) -> void:
	if turning or stepping:
		_face_wheel() # after his tick's aim: the drawn frame faces the wheel
	if stepping and _wick_node() != null:
		_wick_node()._walk_phase = _step_t * 13.0 # he walks the step (his own tick saw no input and stood him still)


# ------------------------------------------------------------------------------------------------ drawing
func _draw() -> void:
	if _sheet == null:
		return
	if not opened:
		_sheet.draw_prop(self, ART_OFS, "pantry_creak", 0.0, Color.WHITE, clampi(creak, 0, PIPS))
	elif _swing < 1.0:
		_sheet.draw_prop(self, ART_OFS, "pantry_swing", 0.0, Color.WHITE, clampi(int(_swing * 3.0), 0, 2))
	else:
		_sheet.draw_prop(self, ART_OFS, "pantry_safe_open", 0.0)


## Above the dark, cut out under bodies: the wheel, the studs, the door's gap light, the dust (mn_pantry_safe_fx.gd).
func _draw_glow() -> void:
	LxMnPantrySafeFx.draw_glow(self)


## The gloves on their way to Wick (above the dark, never cut out: they land on him).
func _draw_flight() -> void:
	LxMnPantrySafeFx.draw_flight(self)
