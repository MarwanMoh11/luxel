extends RefCounted
## The way into and out of the Arcade at the booth (ARCWALK, Marwan 2026-12-17: "make it obvious that when you go to the
## arcade, you're basically entering an arcade and that you can leave at any time"; "its own cool animation going
## into Arcade World ... and out of Arcade World"). Driven by arcade_booth.gd's tick; the cutscene rule
## (DEMO_STANDARDS 2026-12-08): letterbox, no HUD, Wick held, the camera eased.
##   IN   0.00  E: bars in, HUD out, Wick steps to the counter facing it, the camera eases onto the booth
##        0.45  the booth's little screen powers on (a dot, a line, the picture opens) and the lamps race
##        1.30  hand-over: the frame is kept (the host dives into that screen with it) and the arcade opens
##   BACK 0.00  the host has collapsed the picture and pulled back out of the screen (same frame, same bars)
##        0.25  the screen's afterglow fades; the camera eases back to Wick at the counter
##        0.70  the night's shards burst out of the booth (LxArcadePayout, as before)
##        1.00  bars out, Wick free; the HUD returns once they have left
## After the first time (LxArcade.door_seen) E, Space or Enter skips the way in.

const T_SCREEN := 0.45
const T_HAND := 1.3
const STEP_S := 0.24
const B_CAM := 0.25
const B_PAY := 0.7
const B_BARS := 1.0
const B_DONE := 1.4
const BAR_S := 0.35
const STAND := Vector2(0.0, 10.0) ## where Wick stands, local to the booth (in front of the counter)
const FOCUS := Vector2(0.0, -26.0) ## the camera's aim, local to the booth (the screen near the view's middle)
const SKIP_ACTIONS: Array[String] = ["lx_interact", "ui_accept", "lx_dash"]

var booth: Node2D
var phase := "" ## "", "in", "away", "back"
var t := 0.0
var screen := 0.0 ## the little screen's power: 0 off, 0..1 turning on, 1 on (the booth draws it)
var _step_from := Vector2.INF
var _step_to := Vector2.INF
var _hid: Array[Object] = []
var _paid := false
var _bars_off := false


func _init(b: Node2D) -> void:
	booth = b


func busy() -> bool:
	return phase != ""


## E at the booth: the walk up and the power-on, then the arcade.
func start_in() -> void:
	phase = "in"
	t = 0.0
	screen = 0.0
	_paid = false
	_bars_off = false
	_hold(true)
	_hide_hud()
	_letterbox(true, BAR_S)
	var w := _wick()
	if w != null:
		_step_from = w.global_position
		_step_to = _stand_point(w)
	if _cam_ok():
		Lx.camera.set_cinematic_focus((booth.global_position + FOCUS).round(), 0.7)


## The arcade has closed (the host played the power-off and the pull-back): the way back to Wick.
func start_back() -> void:
	phase = "back"
	t = 0.0
	screen = 1.0
	_paid = false
	_bars_off = false
	_hold(true)
	_hide_hud()
	_letterbox(true, 0.0) # the host's last frame had the bars: they are already in


## The arcade never opened: everything back at once.
func abort() -> void:
	phase = ""
	screen = 0.0
	_letterbox(false, 0.0)
	_release()
	_show_hud()


func tick(dt: float) -> void:
	if phase == "" or phase == "away":
		return
	t += dt
	_keep_hidden()
	if phase == "in":
		_tick_in()
	elif phase == "back":
		_tick_back()


func _tick_in() -> void:
	var w := _wick()
	if w != null and _step_to.is_finite() and t <= STEP_S + 0.02:
		var u := clampf(t / STEP_S, 0.0, 1.0)
		var p := _step_from.lerp(_step_to, u * u * (3.0 - 2.0 * u))
		w.global_position = p
		w.set("last_pos", p)
		w.set("facing", Vector2.UP)
	if t >= T_SCREEN:
		screen = clampf((t - T_SCREEN) / (T_HAND - T_SCREEN - 0.2), 0.0, 1.0)
	if LxArcade.door_seen() and t > 0.12 and _skip_pressed():
		t = T_HAND
		screen = 1.0
	if t >= T_HAND:
		_hand_over()


func _tick_back() -> void:
	screen = clampf(1.0 - t / 0.5, 0.0, 1.0)
	if t >= B_CAM and _cam_ok() and Lx.camera.is_cinematic():
		Lx.camera.clear_cinematic_focus(0.6)
	if t >= B_PAY and not _paid:
		_paid = true
		booth.call("pay_out")
	if t >= B_BARS and not _bars_off:
		_bars_off = true
		_letterbox(false, BAR_S)
		_release()
	if t >= B_DONE:
		phase = ""
		_show_hud()


## The frame as it is now (the host dives into the booth's screen with it), then the arcade opens.
func _hand_over() -> void:
	phase = "away"
	screen = 1.0
	LxArcade.entry = _entry() # the host marks the way as seen once its dive has played through
	LxArcade.launch("booth")


## Where the booth's screen is on the real screen (0..1 of the visible rect) and the frame now showing (null headless,
## where nothing is drawn).
func _entry() -> Dictionary:
	var vp := booth.get_viewport()
	if vp == null:
		return {}
	var vis := vp.get_visible_rect().size
	var xf := booth.get_global_transform_with_canvas()
	var r: Rect2 = booth.get("SCREEN")
	var a := xf * r.position
	var b := xf * r.end
	if LxView.look and LxPresent.enabled:
		# The saved frame already includes the sharp fill. Match its glass in output pixels.
		a = vis * 0.5 + (a - vis * 0.5) * LxPresent.k
		b = vis * 0.5 + (b - vis * 0.5) * LxPresent.k
	var out := {"uv": Rect2(a / vis, (b - a) / vis)}
	if DisplayServer.get_name() != "headless":
		var img := vp.get_texture().get_image()
		if img != null and not img.is_empty():
			out["snap"] = ImageTexture.create_from_image(img)
	return out


func _skip_pressed() -> bool:
	if LxTouchUi.skip_pressed(self, true): return true
	for a: String in SKIP_ACTIONS:
		if InputMap.has_action(a) and Input.is_action_just_pressed(a):
			return true
	return false


func _stand_point(w: Node2D) -> Vector2:
	var p := booth.global_position + STAND
	if w.global_position.distance_to(p) > 48.0:
		return w.global_position # not at the counter (a check pressing E from afar): no slide across the lawn
	if Lx.world != null and Lx.world.has_method("collide"):
		var c: Vector2 = Lx.world.call("collide", p, LxWick.BODY_RADIUS)
		if c.distance_to(p) > 0.5:
			return w.global_position # somewhere odd: he stays where he pressed E
	return p


func _wick() -> Node2D:
	return Lx.player as Node2D if Lx.player is Node2D and is_instance_valid(Lx.player) else null


func _cam_ok() -> bool:
	return Lx.camera != null and is_instance_valid(Lx.camera)


func _hold(on: bool) -> void:
	if Lx.input != null:
		Lx.input.set_cinematic_hold(on, Vector2.UP if on else Vector2.ZERO)
	var w := _wick()
	if on and w != null and w.has_method("release_fire"):
		w.call("release_fire")


func _release() -> void:
	_hold(false)
	var w := _wick()
	if w != null and w.has_method("prime_input_edges"):
		w.call("prime_input_edges")
	if _cam_ok() and Lx.camera.is_cinematic():
		Lx.camera.clear_cinematic_focus(0.4)


func _letterbox(on: bool, secs: float) -> void:
	var nar: Variant = Lx.ui.get("narration") if Lx.ui != null else null
	if nar is Object and is_instance_valid(nar) and (nar as Object).has_method("set_letterbox"):
		(nar as Object).call("set_letterbox", on, secs)


## The HUD pieces a cutscene takes away (as LxCinematic does): hearts and the rest, the objective line, the reticle.
func _pieces() -> Array[Object]:
	var out: Array[Object] = []
	if Lx.ui == null or not is_instance_valid(Lx.ui):
		return out
	var hud: Variant = Lx.ui.get("hud")
	if hud is CanvasItem and is_instance_valid(hud):
		out.append(hud as Object)
		var ol: Variant = (hud as Object).get("objective_line")
		if ol is CanvasLayer and is_instance_valid(ol):
			out.append(ol as Object)
	var cur: Variant = Lx.ui.get("_cursor_node")
	if cur is CanvasItem and is_instance_valid(cur):
		out.append(cur as Object)
	return out


func _hide_hud() -> void:
	_keep_hidden()


func _keep_hidden() -> void:
	if _bars_off and phase == "back":
		return
	for o: Object in _pieces():
		if bool(o.get("visible")):
			if not _hid.has(o):
				_hid.append(o)
			o.set("visible", false)


func _show_hud() -> void:
	var on_hud: bool = Lx.ui != null and is_instance_valid(Lx.ui) and int(Lx.ui.get("current_screen")) == LxUiRoot.Screen.HUD
	for o: Object in _hid:
		if is_instance_valid(o) and (on_hud or o is CanvasLayer):
			o.set("visible", true)
	_hid.clear()
	if on_hud and Lx.ui.has_method("_sync_overlay_state"):
		Lx.ui.call("_sync_overlay_state")
