class_name LxMnPantrySafe
extends LxToy
## The pantry safe behind the Bellmaker's portrait (1:manor_r3). Review: docs/fullgame/level_qa/manor_r3_review.md;
## the contraption's redesign: docs/fullgame/compete/work/D4M_PUZZLE2.md "Portrait safe redesign".
## One contraption on the cupboard wall's face (sheet `manor_pantry`: pantry_portrait, pantry_swing, pantry_safe_open,
## pantry_wheel): a lock bonnet (the moon window the eye lights while it sleeps, the safe's combination wheel, the
## Bellmaker's bell), a rail of six tumbler studs, and the portrait itself as the safe's door. Use it from the aisle to
## start turning: the wheel turns a ratchet click at a time while Wick stands at it (two clicks a tumbler, one tumbler per
## need/6 s) and keeps its tumblers when he steps away. If the portrait's eye (mn_pantry_eye) sees him at any time, the
## wheel spins back and the studs go dark. Six tumblers: the portrait swings back on its left hinge flat against the wall,
## the eye with it, and the safe stands open: the butler's gloves (mn_butler_gloves, Clue #1) and Key 1 on its shelf.
## Props: need (s, default 3.0), open_flag (default manor_r3_safe_open), key_id (manor_key_1), gloves_id (clue_r3_butler).
## No clipping (Marwan, 2026-12-05): the whole sprite sits on the wall face above the floor line (its anchor is the toy's
## point + ART_OFS: world (80, 79) for the room's (80, 82)) and draws at z -1, under Wick and every foe; the parts that must
## read in the dark (the wheel, the studs, the latch seam) draw on LxMnPantryOverlay, cut out under every body, and all sit
## above y 62, the top of Wick's head at the nearest spot he can turn from, so turning never hides them.
## Nothing to miss (Marwan, 2026-12-05: "sometimes I miss the key when I finish turning and run away fast"): once the
## portrait has swung, Key 1 rises out of the safe, hovers a beat over it, and flies to Wick wherever he is in the room
## (a homing LxRewardDrop: the WICK KEY card and the spark to the HUD's key count on arrival); then the gloves follow it
## and are read on arrival (the clue line, clue_butler). If he leaves the room before either lands, both are credited
## anyway as the room unloads (flags, key count, saved states, the cards in the next room). A later visit with either
## still owed sends it to him at once.

const SHEET: String = "res://luxel/art/props/manor_pantry.json"
const PIPS: int = 6
const REACH: float = 22.0
const SWING_SECS: float = 0.7
const KEY_DELAY: float = 0.15
const GLOVE_DELAY: float = 0.35
const ART_OFS: Vector2 = Vector2(0.0, -3.0) # the sprite's anchor (its bottom row, on the wall just above the floor line)
const WHEEL_OFS: Vector2 = Vector2(0.0, -25.0) # the wheel's centre from the anchor (in the bonnet's socket)
const STUD_DX: Array[float] = [-9.0, -6.0, -3.0, 2.0, 5.0, 8.0] # the six studs' left columns from the anchor
const STUD_DY: float = -19.0
const DOOR: Rect2 = Rect2(-10.0, -16.0, 21.0, 17.0) # the portrait door, from the anchor
const SHELF_KEY: Vector2 = Vector2(4.0, -6.0) # where Key 1 comes out (the lower shelf), from the anchor
const SHELF_GLOVES: Vector2 = Vector2(-2.0, -6.0)
const CLICKS_PER_PIP: int = 2
const WHEEL_FRAMES: int = 8
const SPIN_SECS: float = 0.45
const SEAM_STEP: float = 2.5 # px of the latch-edge light seam per lit tumbler (6: 15 px of the 17 px door)
const HOVER_S: float = 0.35

var need: float = 3.0
var progress: float = 0.0
var turning: bool = false
var opened: bool = false
var resets: int = 0
var clicks: int = 0 ## ratchet clicks turned (look only; checks read it)
var open_flag: String = "manor_r3_safe_open"
var key_id: String = "manor_key_1"
var gloves_id: String = "clue_r3_butler"
var _sheet: LxSpriteSheet = null
var _swing: float = 0.0
var _spin_t: float = 0.0
var _spin_from: float = 0.0
var _wheel_f: int = 0
var _click_acc: float = 0.0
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
var _seam: float = 0.0
# D7 PUZZLE3 (his rule 2026-12-06: a puzzle's hint fades for good once its step is solved): once the door has swung,
# the tumbler strip holds its six gold cells for STRIP_HOLD_S (the payoff), then fades out over STRIP_FADE_S and stays
# gone; a reload into an open safe never shows it. Look only.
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
	_seam = 0.0
	if _ov == null:
		var a: Vector2 = pos + ART_OFS
		_ov = LxMnPantryOverlay.make(self, Rect2(a + Vector2(-31.0, -31.0), Vector2(46.0, 32.0)), _draw_glow)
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


## Where the art is drawn, from the toy's point (overlap tools): shut, the bonnet's 25 columns over the 21 of the door;
## open, also the door lying flat on the wall to the left.
func get_draw_rect() -> Rect2:
	var w: float = 44.0 if opened else 25.0
	return Rect2(ART_OFS + Vector2(13.0 - w, -30.0), Vector2(w, 31.0))


## The world rect of what draws above the dark (wheel, studs, seam): checks keep it on the wall.
func glow_rect() -> Rect2:
	var a: Vector2 = (pos + ART_OFS).round()
	return Rect2(a + Vector2(-12.0, -30.0), Vector2(25.0, 31.0))


func overlay() -> LxMnPantryOverlay:
	return _ov


func get_interact_prompt() -> String:
	if opened or not _wick_at_wheel():
		return ""
	return "" if turning else "PROMPT_MN_TURN"


func interact(_actor: Node = null) -> bool:
	if opened or not _wick_at_wheel():
		return false
	if not turning:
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
		_spin_t = SPIN_SECS
		progress = 0.0
		_emit_sfx("door_locked")
		queue_redraw()


func get_light_pool() -> Vector4:
	# the brass picture lamp over the frame
	return Vector4(pos.x, pos.y - 20.0, 44.0, 0.55)


func tick(dt: float) -> void:
	super.tick(dt)
	_spin_t = maxf(0.0, _spin_t - dt)
	_pip_flash = maxf(0.0, _pip_flash - dt)
	_click_t = maxf(0.0, _click_t - dt)
	var seam_to: float = 0.0 if opened else float(pips()) * SEAM_STEP
	_seam = move_toward(_seam, seam_to, dt * (60.0 if seam_to < _seam else 24.0))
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
		if _swing < 1.0:
			_swing = minf(1.0, _swing + dt / SWING_SECS)
			queue_redraw()
		else:
			_tick_rewards(dt)
			if strip_a > 0.0:
				_strip_hold -= dt
				if _strip_hold <= 0.0:
					strip_a = maxf(0.0, strip_a - dt / STRIP_FADE_S)
		return
	if turning:
		if not _wick_at_wheel():
			turning = false
		else:
			var before: int = pips()
			progress = minf(need, progress + dt)
			_click_acc += dt
			var every: float = need / float(PIPS * CLICKS_PER_PIP)
			while _click_acc >= every:
				_click_acc -= every
				_click(1)
			if pips() > before:
				_emit_sfx("prop_chime")
				_pip_flash = 0.45
			if progress >= need:
				_open()
		queue_redraw()
	elif _spin_t > 0.0:
		_click_acc += dt
		while _click_acc >= 0.05:
			_click_acc -= 0.05
			_click(-1)
		queue_redraw()
	else:
		_click_acc = 0.0


func _click(step: int) -> void:
	_wheel_f = posmod(_wheel_f + step, WHEEL_FRAMES)
	clicks += step
	_click_t = 0.08


func _open() -> void:
	opened = true
	turning = false
	_swing = 0.0
	if not open_flag.is_empty() and Lx.state != null:
		Lx.state.story_flags[open_flag] = true
	_key = _find_id(key_id)
	_gloves = _find_id(gloves_id)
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
			if _key_wait <= 0.0 and bool(_key.get("active")):
				_drop = LxRewardDrop.spawn(self, LxRewardDrop.Look.KEY, (pos + ART_OFS + SHELF_KEY).round(), pos + Vector2(0.0, 12.0),
					{"on_take": _take_key, "hud_spark": true, "home": true})
		return
	if not _gloves_owed():
		_glove_t = -1.0
		return
	if _glove_t < 0.0:
		_glove_wait -= dt
		if _glove_wait <= 0.0 and Lx.player is Node2D:
			_glove_t = 0.0
			_glove_pos = (pos + ART_OFS + SHELF_GLOVES).round()
			_glove_s = clampf(0.45 + _glove_pos.distance_to((Lx.player as Node2D).global_position) / 360.0, 0.55, 1.3)
			_gloves.set("lifted", true)
			_emit_sfx("shrine_unlock")
		return
	_glove_t += dt
	if not (Lx.player is Node2D):
		return
	var from: Vector2 = (pos + ART_OFS + SHELF_GLOVES).round()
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
	return wp.y > pos.y + 2.0 and wp.distance_to(pos) <= REACH


# ------------------------------------------------------------------------------------------------ drawing
func _draw() -> void:
	if _sheet == null:
		return
	if not opened:
		_sheet.draw_prop(self, ART_OFS, "pantry_portrait", 0.0)
	elif _swing < 1.0:
		_sheet.draw_prop(self, ART_OFS, "pantry_swing", 0.0, Color.WHITE, clampi(int(_swing * 3.0), 0, 2))
	else:
		_sheet.draw_prop(self, ART_OFS, "pantry_safe_open", 0.0)


## Above the dark, cut out under bodies (world coordinates): the wheel, the six studs and the latch seam.
func _draw_glow() -> void:
	if _ov == null or _sheet == null:
		return
	var a: Vector2 = (pos + ART_OFS).round()
	var red: bool = LxHudFx.flash_reduced()
	var wc: Vector2 = a + WHEEL_OFS
	_sheet.draw_prop(_ov, wc, "pantry_wheel", 0.0, Color.WHITE, _wheel_f)
	if _click_t > 0.0 and not red: # the ratchet's click: a glint on the bezel's top
		_ov.draw_rect(Rect2(wc + Vector2(-1.0, -6.0), Vector2(3.0, 1.0)), PAL["cream"] as Color)
	var lit: int = PIPS if opened else pips()
	if _spin_t > 0.0:
		lit = clampi(int(floorf(_spin_from * (_spin_t / SPIN_SECS) / (need / float(PIPS)))), 0, PIPS)
	# D6 (blind round 4, item 7: "give each successful turn a persistent, visibly seated latch"): a dark backing strip
	# behind the rail, and each seated tumbler is a 2 x 4 brass bolt shot up into its keeper (it drops into place as it
	# seats), so progress kept reads at 1x as six slots filling, not specks.
	# D6 POLISH (Codex r2: "the pips are still hard to count"): six 3 x 4 cells with 1 px void walls in one 25 px slot
	# strip (the studs' 3 px pitch ran together at 1x): an empty cell is a dark socket with a stone floor, a seated
	# tumbler fills its cell gold (dropping in as it seats), a spin-back runs coral through the lit ones.
	var sa: float = strip_a
	if sa > 0.0:
		_ov.draw_rect(Rect2(a + Vector2(-12.0, STUD_DY - 3.0), Vector2(25.0, 6.0)), Color(PAL["void"] as Color, sa))
	for i: int in range(PIPS if sa > 0.0 else 0):
		var cx: float = -11.0 + float(i) * 4.0
		var cell := Rect2(a + Vector2(cx, STUD_DY - 2.0), Vector2(3.0, 4.0))
		if i < lit:
			var seat: float = 0.0
			if i == lit - 1 and _pip_flash > 0.0 and not opened:
				seat = roundf(2.0 * clampf((_pip_flash - 0.3) / 0.15, 0.0, 1.0)) # drops into its seat
			var fill := Rect2(cell.position + Vector2(0.0, seat), Vector2(3.0, 4.0 - seat))
			_ov.draw_rect(fill, Color((PAL["coral"] if _spin_t > 0.0 else PAL["gold"]) as Color, sa))
			_ov.draw_rect(Rect2(fill.position, Vector2(3.0, 1.0)), Color(PAL["cream"] as Color, sa))
		else:
			_ov.draw_rect(cell, Color(PAL["night"] as Color, sa))
			_ov.draw_rect(Rect2(cell.position + Vector2(0.0, 3.0), Vector2(3.0, 1.0)), Color(PAL["stone"] as Color, sa))
	if _pip_flash > 0.0 and lit > 0 and not opened and not red:
		var k: float = _pip_flash / 0.45
		var sp: Vector2 = a + Vector2(-11.0 + float(lit - 1) * 4.0 + 1.5, STUD_DY)
		LxCueFx.ring(_ov, sp, 3.0 + 4.0 * (1.0 - k), PAL["cream"] as Color, k, 1.0)
	# the latch edge lifted off the wall: the safe's light down the door's right side, from the bottom up
	var sh: float = roundf(_seam)
	if sh >= 1.0 and not opened:
		var x: float = a.x + DOOR.end.x
		var y0: float = a.y + 1.0 - sh
		_ov.draw_rect(Rect2(Vector2(x, y0), Vector2(1.0, sh)), PAL["gold"] as Color)
		_ov.draw_rect(Rect2(Vector2(x, y0), Vector2.ONE), PAL["cream"] as Color)
		_ov.draw_rect(Rect2(Vector2(x + 1.0, y0 + 1.0), Vector2(1.0, maxf(0.0, sh - 1.0))), Color(PAL["apricot"] as Color, 0.5))


## The gloves on their way to Wick (above the dark, never cut out: they land on him).
func _draw_flight() -> void:
	if _glove_t < 0.0 or _sheet == null:
		return
	var p: Vector2 = _glove_pos.round()
	if not LxHudFx.flash_reduced():
		for i: int in range(4):
			var q: Vector2 = p + Vector2(-3.0 + float(i) * 2.0, 2.0 + float((i * 3) % 4))
			_fly.draw_rect(Rect2(q, Vector2.ONE), Color(PAL["cream"] as Color, 0.4 + 0.15 * float(i)))
	_fly.draw_rect(Rect2(p + Vector2(-7.0, -8.0), Vector2(13.0, 9.0)), Color(PAL["void"] as Color, 0.45))
	_sheet.draw_prop(_fly, p, "butler_gloves", 0.0)
