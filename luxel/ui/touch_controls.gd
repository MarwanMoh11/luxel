class_name LxTouchControls
extends Node2D
## On-screen touch controls (iPhone/iPad, or desktop with `-- touch`). Left: a floating move stick that
## appears under the thumb (the black side bar counts). Right: a floating twin-stick (drag = aim and fire
## bolts while held; a tap turns into ZIP while the lantern is out), drag-to-aim THROW and BEAM (release
## to use, drag back onto the button to cancel, a tap uses the current facing), tap DASH / LENS / FLARE,
## USE and HOOD, MAP and pause top-right. The same positions serve the chain and flight kits.
## Crawl only accepts the move stick. During beam clash the whole play area holds PUSH.
## Feeds LxInputService's touch_* API and never aims for the player (no aim assist, per DIRECTION.md).
## Drawn as hollow rings in palette colours (no alpha, per palette.gd), so the world shows through.
## Wide mode (LxView): this node cancels the UI layer's centring, so its local space is the real screen;
## the right cluster, MAP and pause hug the right safe edge, the move stick the left one.

const STICK_R: float = 20.0 # knob travel in view pixels (1 px = 2 pt on an iPhone at 6x)
const DEAD: float = 3.0
## DASH sits by the move stick for the left thumb (the right thumb keeps aiming) and works like THROW:
## drag from it to aim (release dashes that way, drag back onto it to cancel); a tap dashes the way Wick faces.
const DASH_LINE: float = 56.0
const MOVE_ZONE_X: float = 150.0
const AIM_ZONE_X: float = 170.0
const TOP_ZONE_Y: float = 26.0
const MOVE_HOME: Vector2 = Vector2(40.0, 126.0) # above the HUD kit icons
const AIM_HOME: Vector2 = Vector2(286.0, 126.0) # above the objective line
## Tapping the corner minimap opens the map too.
const MINIMAP_ZONE: Rect2 = Rect2(256.0, -40.0, 120.0, 98.0)
const CANCEL_R: float = 7.0
const AIM_LINE: float = 44.0
const THROW_LINE: float = 64.0
## id -> position, radius, action, required move ("" = always), label, kind (hold, tap, drag, emit).
const BUTTONS: Dictionary = {
	"dash": {"pos": Vector2(80.0, 104.0), "r": 11.0, "act": "lx_dash", "move": "dash", "label": "DASH", "kind": "drag", "corner": "bl"},
	"cloak": {"pos": Vector2(104.0, 124.0), "r": 9.0, "act": "", "move": "", "label": "HOOD", "kind": "cloak", "corner": "bl"},
	"throw": {"pos": Vector2(246.0, 118.0), "r": 11.0, "act": "lx_throw", "move": "throw", "label": "THROW", "kind": "drag"},
	"use": {"pos": Vector2(216.0, 140.0), "r": 11.0, "act": "lx_interact", "move": "", "label": "USE", "kind": "hold"},
	"beam": {"pos": Vector2(262.0, 94.0), "r": 9.0, "act": "lx_beam", "move": "beam", "label": "BEAM", "kind": "drag"},
	"lens": {"pos": Vector2(288.0, 86.0), "r": 9.0, "act": "lx_lens", "move": "lens", "label": "LENS", "kind": "tap"},
	"flare": {"pos": Vector2(311.0, 98.0), "r": 9.0, "act": "lx_sunflare", "move": "sunflare", "label": "FLARE", "kind": "tap"},
	"map": {"pos": Vector2(226.0, 11.0), "r": 8.0, "act": "lx_map", "move": "", "label": "MAP", "kind": "emit"},
	"pause": {"pos": Vector2(246.0, 11.0), "r": 8.0, "act": "lx_pause", "move": "", "label": "II", "kind": "emit"},
}

## finger index -> {"kind": "move"|"aim"|"zip"|button id, "origin": Vector2, "pos": Vector2, "aimed": bool}
var _fingers: Dictionary = {}
var _mode: String = ""
var _hold_aim: Vector2 = Vector2.ZERO # a released aimed skill keeps its direction until the next physics tick
var _hold_aim_frame: int = -9
var _lit: Dictionary = {} # control id -> seconds since last use (bright while recent)
var _dash_dir: Vector2 = Vector2.ZERO # a released DASH steers the dash this way for two ticks
var _dash_move_frame: int = -9
var _auto_glide: bool = false # Wings learned: lx_dash stays held while the dash or a glide is over a gap


## Button size (Options > Controls): rings scale out from the corner they belong to.
func _s() -> float: return LxTouchOptions.size_scale()
func _sr() -> float: return STICK_R * _s()
## The corners the clusters scale from: the real safe screen corners (320x180 on desktop).
func _br() -> Vector2: return Vector2(LxView.ui_width() - LxView.safe_r, LxView.ui_height() - LxView.safe_b)
func _bl() -> Vector2: return Vector2(LxView.safe_l, LxView.ui_height() - LxView.safe_b)
func _bpos(id: String) -> Vector2:
	var p: Vector2 = BUTTONS[id]["pos"] as Vector2
	if id == "map" or id == "pause": return p + Vector2(_br().x - 320.0, LxView.safe_t)
	if str(BUTTONS[id].get("corner", "br")) == "bl": return _bl() + (p - Vector2(0.0, 180.0)) * _s()
	return _br() + (p - Vector2(320.0, 180.0)) * _s()
func _brad(id: String) -> float: return float(BUTTONS[id]["r"]) * _s()
func _home(kind: String) -> Vector2:
	if kind == "move": return _bl() + (MOVE_HOME - Vector2(0.0, 180.0)) * _s()
	return _br() + (AIM_HOME - Vector2(320.0, 180.0)) * _s()


func _ready() -> void:
	z_index = 5
	if Lx.events != null:
		Lx.events.player_damaged.connect(_on_player_damaged)


## The crawl holds normal gameplay input but reads the raw movement stick itself.
func _crawl() -> bool:
	var h := LxHollow.current()
	return h != null and is_instance_valid(h.fall) and h.fall is LxHollowCrawl \
		and (h.fall as LxHollowCrawl).stage in ["wait", "crawl", "try"]


func _clash() -> bool:
	return LxSuperLantern.is_enabled() and LxSuperLantern.current().is_beam_clash_active()


func _active() -> bool:
	if not LxTouchUi.on() or (Lx.input.is_cinematic_hold() and not _crawl()): return false
	if get_tree().paused: return false
	if Lx.root == null or int(Lx.root.get("flow")) != 2: return false
	var ui: Node = get_parent()
	if ui != null and ui.has_method("is_modal_open") and bool(ui.call("is_modal_open")): return false
	if LxHubMenuHost.is_any_open(): return false
	if is_instance_valid(LxTollMenu.active_instance) and LxTollMenu.active_instance.is_open(): return false
	return Lx.player != null and is_instance_valid(Lx.player)


func _process(delta: float) -> void:
	var on: bool = _active()
	var mode := ""
	if on:
		mode = "crawl" if _crawl() else ("push" if _clash() else "play")
	if mode != _mode:
		_mode = mode
		_auto_glide = false
		_dash_move_frame = -9
		_hold_aim_frame = -9
		_fingers.clear()
		if Lx.input != null: Lx.input.touch_release_all()
	visible = on
	if not on: return
	position = -Vector2(LxView.ui_pad(), LxView.ui_pad_y()) # local space = the real screen
	for k: String in _lit.keys(): _lit[k] = float(_lit[k]) + delta
	_update_sticks()
	_tick_auto_glide()
	queue_redraw()


# ---- state of the player ----

func _lantern() -> Object:
	var l: Variant = Lx.player.get("lantern")
	return l as Object if is_instance_valid(l) else null

func _lure() -> bool:
	var l: Object = _lantern()
	return l != null and l.has_method("is_lure_active") and bool(l.call("is_lure_active"))

func _has_lantern() -> bool:
	return not Lx.player.has_method("has_lantern") or bool(Lx.player.call("has_lantern"))

func _shown(id: String) -> bool:
	if _crawl(): return false # the cinematic layer has II and the replay skip
	if _clash(): return id == "pause"
	var b: Dictionary = BUTTONS[id]
	if id == "use":
		var hud: Variant = get_parent().get("hud") if get_parent() != null else null
		var w := Lx.player as LxWick
		if w == null: return false
		if w.is_carrying() or w.is_mounted() or w.is_grabbing() or Lx.input.is_action_active("lx_interact"): return true
		# Reuse the HUD reach check unless it was skipped (hidden HUD or ceremony).
		if hud is LxHud and Engine.get_process_frames() - LxHudPrompt.reach_frame <= 1:
			return (hud as LxHud).touch_prompt
		return LxWickGrab.prompt_target(w, Lx.world) != null
	if LxFists.active() and id in ["throw", "lens", "beam", "flare"]:
		return id in ["throw", "lens"]
	if LxSuperLantern.is_enabled() and id in ["throw", "beam", "flare", "dash"]:
		return true
	if id == "cloak": # the Shutter Hood (lantern out of hand) or the Keeper's cloak: Space on a keyboard
		return LxHoodCloak.has_keeper_cloak() or (LxHoodCloak.has_hood() and LxHoodCloak.lantern_out(Lx.player as LxWick))
	if id in ["throw", "beam"] and not _has_lantern(): return false
	var mv: String = str(b["move"])
	return mv.is_empty() or (Lx.state != null and Lx.state.has_move(mv))


# ---- touches ----

func _input(event: InputEvent) -> void:
	if not _active(): return
	event = LxView.local_event(self, event)
	if event is InputEventScreenTouch:
		var t: InputEventScreenTouch = event as InputEventScreenTouch
		if t.pressed: _touch_down(t.index, t.position)
		else: _touch_up(t.index)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var d: InputEventScreenDrag = event as InputEventScreenDrag
		if _fingers.has(d.index):
			var f: Dictionary = _fingers[d.index]
			f["pos"] = d.position
			if f["kind"] in ["throw", "dash", "beam"] and d.position.distance_to(f["origin"]) > CANCEL_R:
				f["aimed"] = true
		get_viewport().set_input_as_handled()


func _touch_down(idx: int, p: Vector2) -> void:
	var f: Dictionary = {"kind": "", "origin": p, "pos": p, "aimed": false}
	var hit: String = _hit_button(p)
	if not hit.is_empty():
		f["kind"] = hit
		f["origin"] = _bpos(hit)
		_lit[hit] = 0.0
		var act: String = str(BUTTONS[hit]["act"])
		match str(BUTTONS[hit]["kind"]):
			"hold":
				Lx.input.touch_set_held(act, true)
				Lx.input.touch_pulse(act) # both edges can arrive before the next physics tick
			"tap":
				Lx.input.touch_pulse(act)
				# The chain guard listens for its own press during hit-stop, before Wick consumes the latch.
				if hit == "lens" and LxFists.active(): Lx.input.touch_emit_action(act)
			"emit": Lx.input.touch_emit_action(act)
			"cloak":
				var w: LxWick = Lx.player as LxWick
				if LxHoodCloak.has_keeper_cloak(): LxHoodCloak.toggle_keeper_cloak(w)
				else: LxHoodCloak.try_start(w)
				f["kind"] = "done"
			"drag":
				if hit == "throw" and not LxFists.active() and (_lure() or _recalling()):
					Lx.input.touch_pulse(act) # RECALL: no aim needed
					f["kind"] = "done"
				elif hit == "beam" and not LxSuperLantern.is_enabled():
					var toggle := Lx.input.is_toggle_mode(act)
					Lx.input.touch_set_held(act, not toggle or not Lx.input.is_action_active(act))
	elif _clash():
		f["kind"] = "push"
		Lx.input.touch_set_held("lx_fire", true)
		Lx.input.touch_pulse("lx_fire")
	elif not _crawl() and Rect2(MINIMAP_ZONE.position + Vector2(_br().x - 320.0, 0.0), MINIMAP_ZONE.size).has_point(p):
		Lx.input.touch_emit_action("lx_map")
		f["kind"] = "done"
	elif p.x < MOVE_ZONE_X + LxView.ui_pad() and p.y > TOP_ZONE_Y:
		f["kind"] = "move"
		if LxTouchOptions.fixed_sticks(): f["origin"] = _home("move")
		_lit["move"] = 0.0
	elif p.x > AIM_ZONE_X + LxView.ui_pad() and p.y > TOP_ZONE_Y and not _crawl() and (_has_lantern() or LxFists.active()):
		_lit["aim"] = 0.0
		if not LxFists.active() and _lure():
			Lx.input.touch_pulse("lx_fire") # ZIP to the hung lantern
			f["kind"] = "zip"
		else:
			f["kind"] = "aim"
			if LxTouchOptions.fixed_sticks(): f["origin"] = _home("aim")
	else:
		return
	_fingers[idx] = f


func _touch_up(idx: int) -> void:
	if not _fingers.has(idx): return
	var f: Dictionary = _fingers[idx]
	_fingers.erase(idx)
	var kind: String = str(f["kind"])
	match kind:
		"move":
			Lx.input.touch_set_move(Vector2.ZERO)
		"aim", "push": Lx.input.touch_set_held("lx_fire", false)
		"throw", "beam":
			if kind == "beam" and not LxSuperLantern.is_enabled():
				if not Lx.input.is_toggle_mode("lx_beam"): Lx.input.touch_set_held("lx_beam", false)
				return
			var d: Vector2 = (f["pos"] as Vector2) - (f["origin"] as Vector2)
			if bool(f["aimed"]) and d.length() < CANCEL_R:
				return # dragged back onto the button: cancelled
			if bool(f["aimed"]):
				_hold_aim = d.normalized()
				_hold_aim_frame = Engine.get_physics_frames()
				Lx.input.touch_set_aim(_hold_aim)
			Lx.input.touch_pulse(str(BUTTONS[kind]["act"]))
		"dash":
			var dd: Vector2 = (f["pos"] as Vector2) - (f["origin"] as Vector2)
			if bool(f["aimed"]) and dd.length() < CANCEL_R:
				return # dragged back onto the button: cancelled
			var fv: Variant = Lx.player.get("facing")
			_start_dash(dd.normalized() if bool(f["aimed"]) else ((fv as Vector2) if fv is Vector2 else Vector2.RIGHT))
		_:
			if BUTTONS.has(kind) and str(BUTTONS[kind]["kind"]) == "hold":
				Lx.input.touch_set_held(str(BUTTONS[kind]["act"]), false)


func _hit_button(p: Vector2) -> String:
	var best: String = ""
	var best_d: float = INF
	for id: String in BUTTONS.keys():
		if not _shown(id): continue
		var d: float = p.distance_to(_bpos(id))
		if d <= _brad(id) + 4.0 and d < best_d: # 4 px of slack around each ring
			best = id; best_d = d
	return best


func _recalling() -> bool:
	var l: Object = _lantern()
	return l != null and int(l.get("state")) == LxLantern.State.RECALLING


## Turns the fingers into a move vector, an aim and the held fire every frame.
func _update_sticks() -> void:
	var move: Vector2 = Vector2.ZERO
	var stick_aim: Vector2 = Vector2.ZERO
	var skill_aim: Vector2 = Vector2.ZERO
	var firing: bool = false
	for idx: int in _fingers.keys():
		var f: Dictionary = _fingers[idx]
		var kind: String = str(f["kind"])
		var d: Vector2 = (f["pos"] as Vector2) - (f["origin"] as Vector2)
		if kind == "push":
			firing = true
		elif kind == "move" or kind == "aim":
			if d.length() > _sr() * 1.5 and not LxTouchOptions.fixed_sticks(): # trails a thumb that slides past
				f["origin"] = (f["pos"] as Vector2) - d.normalized() * _sr() * 1.5
				d = (f["pos"] as Vector2) - (f["origin"] as Vector2)
			if d.length() < DEAD: continue
			if kind == "move":
				move = (d / _sr()).limit_length(1.0)
				_lit["move"] = 0.0
			else:
				stick_aim = d
				firing = LxFists.active() or not _lure()
				_lit["aim"] = 0.0
		elif kind == "throw" or kind == "beam" or kind == "dash":
			if d.length() > CANCEL_R: f["aimed"] = true
			if bool(f["aimed"]) and d.length() >= CANCEL_R and kind != "dash": skill_aim = d
			_lit[kind] = 0.0
	if Engine.get_physics_frames() - _dash_move_frame <= 2: move = _dash_dir
	Lx.input.touch_set_move(move)
	Lx.input.touch_set_held("lx_fire", firing)
	var aim: Vector2 = skill_aim if skill_aim != Vector2.ZERO else stick_aim
	if skill_aim == Vector2.ZERO and Engine.get_physics_frames() - _hold_aim_frame <= 2: aim = _hold_aim
	Lx.input.touch_set_aim(aim)


## Dashes along `dir` (the move vector is steered that way for two ticks; dash.gd dashes along the move input).
## With Wings learned the dash stays held, so a dash that ends over a gap carries into a glide.
func _start_dash(dir: Vector2) -> void:
	_dash_dir = dir.normalized() if dir.length_squared() > 0.0001 else Vector2.RIGHT
	_dash_move_frame = Engine.get_physics_frames()
	Lx.input.touch_set_move(_dash_dir) # now: the dash may run before the next _process
	if Lx.state != null and Lx.state.has_move("wings"):
		Lx.input.touch_set_held("lx_dash", true)
		_auto_glide = true
	else:
		Lx.input.touch_pulse("lx_dash")


## Keeps lx_dash held while the dash runs, and while a glide is over a gap; lets go on solid ground.
func _tick_auto_glide() -> void:
	if not _auto_glide: return
	var md: Variant = Lx.player.get("move_dash")
	var keep: bool = Engine.get_physics_frames() - _dash_move_frame <= 3
	if is_instance_valid(md):
		var o: Object = md as Object
		keep = keep or bool(o.get("active"))
		if bool(o.get("is_gliding")) and Lx.world != null and Lx.world.has_method("is_lethal_void_at"):
			keep = keep or bool(Lx.world.call("is_lethal_void_at", (Lx.player as Node2D).global_position))
	if not keep:
		_auto_glide = false
		Lx.input.touch_set_held("lx_dash", false)


func _on_player_damaged(_amount: float, _from: Vector2, _knock: Vector2, _source: String) -> void:
	if visible and OS.has_feature("mobile"):
		Input.vibrate_handheld(45, 0.7)


# ---- drawing ----

func _col(id: String) -> Color:
	return LxPalette.PAL["gold"] if float(_lit.get(id, 99.0)) < 1.2 else LxPalette.PAL[LxTouchOptions.idle_colour()]


func _ring(c: Vector2, r: float, col: Color) -> void:
	c = c.round()
	draw_arc(c, r, 0.0, TAU, maxi(16, int(r * 2.0)), LxPalette.PAL["night"], 3.0, false)
	draw_arc(c, r, 0.0, TAU, maxi(16, int(r * 2.0)), col, 1.0, false)


func _disc(c: Vector2, r: float, col: Color) -> void:
	c = c.round()
	draw_circle(c, r + 1.0, LxPalette.PAL["night"])
	draw_circle(c, r, col)


func _dots(from: Vector2, dir: Vector2, length: float, col: Color) -> void:
	var step: float = 6.0
	var t: float = 10.0
	while t <= length:
		var p: Vector2 = (from + dir * t).round()
		draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 3)), LxPalette.PAL["night"])
		draw_rect(Rect2(p, Vector2(1, 1)), col)
		t += step


func _draw() -> void:
	var held: Dictionary = {}
	for idx: int in _fingers.keys(): held[str((_fingers[idx] as Dictionary)["kind"])] = _fingers[idx]
	if _clash():
		var at := _home("aim")
		_disc(at, _sr(), LxPalette.color("plum" if held.has("push") else "night"))
		_ring(at, _sr(), LxPalette.color("gold"))
		LxPixelFont.draw_centered(self, Lx.input.get_glyph("lx_fire"), at.x, at.y - 2.0, LxPalette.color("cream"))
	else:
		_draw_stick("move", held.get("move", {}) as Dictionary, _home("move"), "MOVE" if _crawl() else "")
		if not _crawl() and (_has_lantern() or LxFists.active()):
			var action := "zip" if _lure() and not LxFists.active() else "lx_fire"
			_draw_stick("aim", held.get("aim", {}) as Dictionary, _home("aim"), Lx.input.get_glyph(action))
	for id: String in BUTTONS.keys():
		if not _shown(id): continue
		var b: Dictionary = BUTTONS[id]
		var pos: Vector2 = _bpos(id)
		var r: float = _brad(id)
		var col: Color = _col(id)
		if held.has(id): _disc(pos, r, LxPalette.PAL["dusk"])
		_ring(pos, r, col)
		var label: String = str(b["label"])
		if id in ["throw", "beam", "lens", "flare"]: label = Lx.input.get_glyph(str(b["act"]))
		if held.has(id) and bool((held[id] as Dictionary).get("aimed", false)):
			continue # the drag shows its own cancel ring here
		if id == "pause":
			draw_rect(Rect2(pos.round() + Vector2(-2, -3), Vector2(1, 6)), col)
			draw_rect(Rect2(pos.round() + Vector2(1, -3), Vector2(1, 6)), col)
		else:
			LxPixelFont.draw_centered(self, label, pos.x, pos.y - 2.0, col, 1)
	_draw_aim_lines(held)


func _draw_stick(id: String, f: Dictionary, home: Vector2, label: String) -> void:
	if f.is_empty():
		_ring(home, _sr(), _col(id))
		if label.is_empty(): _disc(home, 3.0, _col(id))
		else: LxPixelFont.draw_centered(self, label, home.x, home.y - 2.0, LxPalette.PAL["gold"], 1)
		return
	var o: Vector2 = f["origin"] as Vector2
	var sr: float = _sr()
	var o_draw: Vector2 = Vector2(clampf(o.x, sr + 3.0 + LxView.safe_l, LxView.ui_width() - LxView.safe_r - sr - 3.0), clampf(o.y, sr + 3.0, LxView.ui_height() - sr - 3.0))
	var d: Vector2 = ((f["pos"] as Vector2) - o).limit_length(sr)
	_ring(o_draw, sr, LxPalette.PAL["gold"])
	_disc(o_draw + d, 6.0, LxPalette.PAL["cream"])


func _draw_aim_lines(held: Dictionary) -> void:
	var p: Node2D = Lx.player as Node2D
	if p == null: return
	var point := p.get_global_transform_with_canvas().origin
	if LxUiScale.in_ui(self): point = LxUiScale.magnify(point)
	var from: Vector2 = get_global_transform_with_canvas().affine_inverse() * point
	for kind: String in ["aim", "throw", "beam", "dash"]:
		if not held.has(kind): continue
		var f: Dictionary = held[kind]
		var d: Vector2 = (f["pos"] as Vector2) - (f["origin"] as Vector2)
		if d.length() < (DEAD if kind == "aim" else CANCEL_R): continue
		var dir: Vector2 = d.normalized()
		match kind:
			"aim": _dots(from, dir, AIM_LINE, LxPalette.PAL["gold"])
			"beam": _dots(from, dir, AIM_LINE * 1.5, LxPalette.PAL["ice"])
			"dash":
				if bool(f["aimed"]):
					_dots(from, dir, DASH_LINE, LxPalette.PAL["sky"])
					_ring(from + dir * DASH_LINE, 3.0, LxPalette.PAL["sky"])
			"throw":
				_dots(from, dir, THROW_LINE, LxPalette.PAL["apricot"])
				_ring(from + dir * THROW_LINE, 4.0, LxPalette.PAL["apricot"])
		if kind != "aim" and bool(f["aimed"]):
			_ring(f["origin"] as Vector2, CANCEL_R, LxPalette.PAL["coral"]) # drop here to cancel
