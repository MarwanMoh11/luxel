class_name LxInputService
extends Node
## Runtime InputMap actions (prefix lx_), full keyboard/mouse/gamepad rebinding,
## hold/toggle modes, last-device glyph tracking, and 100% manual aim (ZERO aim assist).

signal device_changed(device_kind: String)
signal bindings_changed()

const ACTIONS: PackedStringArray = [
	"lx_move_up",
	"lx_move_down",
	"lx_move_left",
	"lx_move_right",
	"lx_fire",
	"lx_throw",
	"lx_dash",
	"lx_beam",
	"lx_lens",
	"lx_sunflare",
	"lx_interact",
	"lx_pause",
	"lx_map",
	"lx_ui_accept",
	"lx_ui_cancel",
]

const STICK_DEADZONE: float = 0.22
## Options "STICK DEADZONE" steps (pad_deadzone 0-2; 1 = STICK_DEADZONE).
const DEADZONES: Array[float] = [0.14, 0.22, 0.30]
## D6 / FEEL-6: after the aim stick is let go, its last aim holds this long before aim falls back to the move stick.
const STICK_AIM_HOLD_MS: int = 250
## FEEL-7: on a pad, this much real mouse travel (screen px) is needed before the mouse takes the aim back.
const MOUSE_SWITCH_PX: float = 12.0
const AIM_ASSIST_ENABLED: bool = false # Locked non-negotiable: never true.
## Actions that still work during a cinematic hold (pause, map and menu navigation).
const CINE_FREE: PackedStringArray = ["lx_pause", "lx_map", "lx_ui_accept", "lx_ui_cancel"]
## Gameplay actions the touch overlay drives (luxel/ui/touch_controls.gd); on touch they ignore Input,
## so the mouse clicks iOS emulates from taps (kept for menus) never fire bolts.
const TOUCH_ACTIONS: PackedStringArray = ["lx_fire", "lx_throw", "lx_dash", "lx_beam", "lx_lens", "lx_sunflare", "lx_interact"]
const PS_GLYPHS: Dictionary = {
	"A": "X", "B": "O", "X": "SQ", "Y": "TRI", "LB": "L1", "RB": "R1", "LT": "L2", "RT": "R2",
	"START": "OPT", "SELECT": "SHARE",
}
const TOUCH_GLYPHS: Dictionary = {
	"lx_fire": "AIM", "lx_throw": "THROW", "lx_dash": "DASH", "lx_beam": "BEAM", "lx_lens": "LENS",
	"lx_sunflare": "FLARE", "lx_interact": "USE", "lx_pause": "II", "lx_map": "TAP",
	"lx_ui_accept": "TAP", "lx_ui_cancel": "BACK", "zip": "ZIP",
}

var last_device: String = "kbm" # "kbm", "gamepad" or "touch"
var last_aim_dir: Vector2 = Vector2.RIGHT
var _active_joy_id: int = 0
var hold_modes: Dictionary = {"lx_fire": "hold", "lx_beam": "hold", "lx_wings": "hold"}
var _toggle_states: Dictionary = {}
var _synthetic_move: Vector2 = Vector2.ZERO
var _synthetic_aim: Vector2 = Vector2.ZERO
var _use_synthetic: bool = false
# Cinematic hold (Pip's arrival scene): gameplay input is ignored, bot synthetic input included.
var _cine_hold: bool = false
var _cine_aim: Vector2 = Vector2.ZERO
# Touch overlay state: held actions, one-tick pulses (action -> physics frame), stick vectors.
var _touch_held: Dictionary = {}
var _touch_pulse: Dictionary = {}
var _touch_move: Vector2 = Vector2.ZERO
var _touch_aim: Vector2 = Vector2.ZERO
var _last_stick_ms: int = -100000
var _mouse_travel: float = 0.0
## FEEL-3: gameplay presses that arrived while the hit-stop froze the sim (consumed by LxWick._poll_inputs).
var _press_latch: Dictionary = {}


func setup() -> void:
	register_default_actions()
	if OS.has_feature("mobile") or OS.has_feature("web_ios") or OS.has_feature("web_android") or OS.get_cmdline_user_args().has("touch"):
		last_device = "touch"
		if OS.get_cmdline_user_args().has("touch") and not OS.has_feature("mobile"):
			Input.emulate_touch_from_mouse = true # desktop testing: `-- touch`


func register_default_actions() -> void:
	if InputMap.has_action("lx_firefly"):
		InputMap.erase_action("lx_firefly")
	for act: String in ACTIONS:
		if not InputMap.has_action(act):
			InputMap.add_action(act, STICK_DEADZONE)
		else:
			InputMap.action_erase_events(act)

	_add_key("lx_move_up", KEY_W)
	_add_key("lx_move_up", KEY_UP)
	_add_joy_axis("lx_move_up", JOY_AXIS_LEFT_Y, -1.0)
	_add_joy_btn("lx_move_up", JOY_BUTTON_DPAD_UP)

	_add_key("lx_move_down", KEY_S)
	_add_key("lx_move_down", KEY_DOWN)
	_add_joy_axis("lx_move_down", JOY_AXIS_LEFT_Y, 1.0)
	_add_joy_btn("lx_move_down", JOY_BUTTON_DPAD_DOWN)

	_add_key("lx_move_left", KEY_A)
	_add_key("lx_move_left", KEY_LEFT)
	_add_joy_axis("lx_move_left", JOY_AXIS_LEFT_X, -1.0)
	_add_joy_btn("lx_move_left", JOY_BUTTON_DPAD_LEFT)

	_add_key("lx_move_right", KEY_D)
	_add_key("lx_move_right", KEY_RIGHT)
	_add_joy_axis("lx_move_right", JOY_AXIS_LEFT_X, 1.0)
	_add_joy_btn("lx_move_right", JOY_BUTTON_DPAD_RIGHT)

	_add_mouse("lx_fire", MOUSE_BUTTON_LEFT)
	_add_key("lx_fire", KEY_SPACE)
	_add_key("lx_fire", KEY_J)
	_add_joy_axis("lx_fire", JOY_AXIS_TRIGGER_RIGHT, 1.0)

	_add_mouse("lx_throw", MOUSE_BUTTON_RIGHT)
	_add_joy_axis("lx_throw", JOY_AXIS_TRIGGER_LEFT, 1.0)

	_add_key("lx_dash", KEY_SHIFT)
	_add_key("lx_dash", KEY_K)
	_add_joy_btn("lx_dash", JOY_BUTTON_A)
	_add_joy_btn("lx_dash", JOY_BUTTON_RIGHT_SHOULDER) # D6: dash without leaving the aim stick

	_add_key("lx_beam", KEY_F)
	_add_joy_btn("lx_beam", JOY_BUTTON_X)

	_add_key("lx_lens", KEY_R)
	_add_key("lx_lens", KEY_C)
	_add_joy_btn("lx_lens", JOY_BUTTON_LEFT_SHOULDER)

	_add_key("lx_sunflare", KEY_Q)
	_add_joy_btn("lx_sunflare", JOY_BUTTON_Y)

	_add_key("lx_interact", KEY_E)
	_add_joy_btn("lx_interact", JOY_BUTTON_B)

	_add_key("lx_pause", KEY_ESCAPE)
	_add_key("lx_pause", KEY_P)
	_add_joy_btn("lx_pause", JOY_BUTTON_START)

	_add_key("lx_map", KEY_TAB)
	_add_joy_btn("lx_map", JOY_BUTTON_BACK)

	_add_key("lx_ui_accept", KEY_ENTER)
	_add_key("lx_ui_accept", KEY_SPACE)
	_add_joy_btn("lx_ui_accept", JOY_BUTTON_A)

	_add_key("lx_ui_cancel", KEY_ESCAPE)
	_add_joy_btn("lx_ui_cancel", JOY_BUTTON_B)

	bindings_changed.emit()


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > stick_deadzone()):
		_active_joy_id = maxi(0, event.device)
		_mouse_travel = 0.0
		_set_device("gamepad")
	elif event is InputEventScreenTouch or event is InputEventScreenDrag:
		_set_device("touch")
	elif event is InputEventKey or ((event is InputEventMouseButton or event is InputEventMouseMotion) and event.device != InputEvent.DEVICE_ID_EMULATION):
		if not (last_device == "touch" and OS.get_cmdline_user_args().has("touch")) and _mouse_takes_over(event):
			_set_device("kbm")
	_latch_press(event)

	if not _cine_hold and (Lx.root == null or Lx.root.get("flow") == null or int(Lx.root.get("flow")) == 2):
		for act: String in hold_modes.keys():
			if str(hold_modes[act]) == "toggle" and InputMap.has_action(act) and event.is_action_pressed(act):
				_toggle_states[act] = not bool(_toggle_states.get(act, false))


## FEEL-7: a desk bump never steals the aim from the pad; a key, a mouse button or real travel does.
func _mouse_takes_over(event: InputEvent) -> bool:
	if last_device != "gamepad" or not (event is InputEventMouseMotion):
		return true
	_mouse_travel += (event as InputEventMouseMotion).relative.length() / maxf(1.0, LxView.layer_k) # game px on a big canvas too
	return _mouse_travel >= MOUSE_SWITCH_PX


func _latch_press(event: InputEvent) -> void:
	if is_touch() or _cine_hold or event.is_echo() or Lx.hitstop == null or not Lx.hitstop.is_frozen():
		return
	if Lx.root != null and Lx.root.get("flow") != null and int(Lx.root.get("flow")) != 2:
		return
	for act: String in TOUCH_ACTIONS:
		if InputMap.has_action(act) and event.is_action_pressed(act):
			_press_latch[act] = true


## True once per press that started while the hit-stop froze the sim (FEEL-3).
func consume_press(action: String) -> bool:
	if not _press_latch.has(action):
		return false
	_press_latch.erase(action)
	return true


func clear_press_latch() -> void:
	_press_latch.clear()


func stick_deadzone() -> float:
	var i: int = int(Lx.save.settings.get("pad_deadzone", 1)) if Lx.save != null else 1
	return DEADZONES[clampi(i, 0, DEADZONES.size() - 1)]


## FEEL-11: a short rumble on the active pad (hurt, shield break, heavy kill); off on other devices or in Options.
func rumble(weak: float, strong: float, secs: float) -> void:
	if last_device != "gamepad" or secs <= 0.0:
		return
	if Lx.save != null and int(Lx.save.settings.get("pad_rumble", 1)) == 0:
		return
	Input.start_joy_vibration(_active_joy_id, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), secs)


func _set_device(kind: String) -> void:
	if last_device != kind:
		last_device = kind
		device_changed.emit(kind)


func is_action_active(action: String) -> bool:
	if not InputMap.has_action(action):
		return false
	if _cine_hold and not CINE_FREE.has(action):
		return false
	if last_device == "touch" and TOUCH_ACTIONS.has(action):
		return bool(_touch_held.get(action, false)) or Engine.get_physics_frames() - int(_touch_pulse.get(action, -9)) <= 1
	if str(hold_modes.get(action, "hold")) == "toggle":
		return bool(_toggle_states.get(action, false))
	return Input.is_action_pressed(action)


func is_touch() -> bool:
	return last_device == "touch"


func touch_set_held(action: String, on: bool) -> void:
	if on and not bool(_touch_held.get(action, false)) and Lx.hitstop != null and Lx.hitstop.is_frozen():
		_press_latch[action] = true
	_touch_held[action] = on


## Presses an action for one physics tick (tap buttons: throw, zip, lens, sunflare).
func touch_pulse(action: String) -> void:
	_touch_pulse[action] = Engine.get_physics_frames()
	if Lx.hitstop != null and Lx.hitstop.is_frozen():
		_press_latch[action] = true


func touch_set_move(v: Vector2) -> void:
	_touch_move = v.limit_length(1.0)


## Zero means "not aiming": Wick then faces the way it moves, as on a gamepad.
func touch_set_aim(v: Vector2) -> void:
	_touch_aim = v.normalized() if v.length_squared() > 0.0001 else Vector2.ZERO


## Fires a real InputEventAction press and release (pause, map: main.gd reads them as events).
func touch_emit_action(action: String) -> void:
	for down: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = down
		Input.parse_input_event(ev)


func touch_release_all() -> void:
	_touch_held.clear()
	_touch_pulse.clear()
	_touch_move = Vector2.ZERO
	_touch_aim = Vector2.ZERO


func is_toggle_mode(action: String) -> bool:
	return str(hold_modes.get(action, "hold")) == "toggle"


func clear_toggle(action: String) -> void:
	_toggle_states.erase(action)
	if action == "lx_beam" and is_toggle_mode(action):
		_touch_held.erase(action)


func clear_all_toggles() -> void:
	_toggle_states.clear()


func set_synthetic(active: bool, move_vec: Vector2 = Vector2.ZERO, aim_vec: Vector2 = Vector2.RIGHT) -> void:
	_use_synthetic = active
	_synthetic_move = move_vec
	if aim_vec.length_squared() > 0.0001:
		_synthetic_aim = aim_vec.normalized()
		last_aim_dir = _synthetic_aim


## Holds gameplay input for a scripted scene; `aim` (if not zero) is where Wick looks meanwhile.
## Releasing clears toggles; the caller then primes Wick's input edges (LxWick.prime_input_edges).
func set_cinematic_hold(on: bool, aim: Vector2 = Vector2.ZERO) -> void:
	_cine_hold = on
	_cine_aim = Vector2.ZERO
	if on:
		set_cinematic_aim(aim)
	else:
		clear_all_toggles()


func set_cinematic_aim(aim: Vector2) -> void:
	if aim.length_squared() > 0.0001:
		_cine_aim = aim.normalized()
		last_aim_dir = _cine_aim


func is_cinematic_hold() -> bool:
	return _cine_hold


func get_move_vector() -> Vector2:
	if _cine_hold:
		return Vector2.ZERO
	if _use_synthetic:
		return _synthetic_move.limit_length(1.0)
	if last_device == "touch":
		return _touch_move
	var v: Vector2 = Input.get_vector("lx_move_left", "lx_move_right", "lx_move_up", "lx_move_down", stick_deadzone())
	return v.limit_length(1.0)


func get_aim_dir(from_world: Vector2, mouse_world: Vector2) -> Vector2:
	# Strictly manual aim: never nudges, magnetizes, or snaps onto any enemy or target.
	if _cine_hold:
		return last_aim_dir
	if _use_synthetic:
		return last_aim_dir
	if last_device == "touch":
		if _touch_aim != Vector2.ZERO:
			last_aim_dir = _touch_aim
		elif _touch_move.length() >= STICK_DEADZONE:
			last_aim_dir = _touch_move.normalized()
		return last_aim_dir
	if last_device == "gamepad":
		var rx: float = Input.get_joy_axis(_active_joy_id, JOY_AXIS_RIGHT_X)
		var ry: float = Input.get_joy_axis(_active_joy_id, JOY_AXIS_RIGHT_Y)
		var stick: Vector2 = Vector2(rx, ry)
		var dz: float = stick_deadzone()
		if stick.length() >= dz:
			last_aim_dir = stick.normalized()
			_last_stick_ms = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - _last_stick_ms >= STICK_AIM_HOLD_MS:
			var mv: Vector2 = get_move_vector()
			if mv.length() >= dz:
				last_aim_dir = mv.normalized()
		return last_aim_dir
	var delta: Vector2 = mouse_world - from_world
	if delta.length_squared() > 0.001:
		last_aim_dir = delta.normalized()
	return last_aim_dir


func rebind_action(action: String, new_event: InputEvent, device_kind: String = "kbm") -> bool:
	if not InputMap.has_action(action) or new_event == null:
		return false
	var existing: Array[InputEvent] = InputMap.action_get_events(action)
	for ev: InputEvent in existing:
		var ev_is_pad: bool = ev is InputEventJoypadButton or ev is InputEventJoypadMotion
		if (device_kind == "gamepad" and ev_is_pad) or (device_kind != "gamepad" and not ev_is_pad):
			InputMap.action_erase_event(action, ev)
	InputMap.action_add_event(action, new_event)
	bindings_changed.emit()
	return true


func export_bindings() -> Dictionary:
	var out: Dictionary = {}
	for act: String in ACTIONS:
		if not InputMap.has_action(act):
			continue
		var list: Array[Dictionary] = []
		for ev: InputEvent in InputMap.action_get_events(act):
			if ev is InputEventKey:
				list.append({"t": "key", "code": int((ev as InputEventKey).physical_keycode)})
			elif ev is InputEventMouseButton:
				list.append({"t": "mouse", "btn": int((ev as InputEventMouseButton).button_index)})
			elif ev is InputEventJoypadButton:
				list.append({"t": "jbtn", "btn": int((ev as InputEventJoypadButton).button_index)})
			elif ev is InputEventJoypadMotion:
				var jm: InputEventJoypadMotion = ev as InputEventJoypadMotion
				list.append({"t": "jaxis", "axis": int(jm.axis), "val": float(jm.axis_value)})
		out[act] = list
	return out


func import_bindings(data: Dictionary) -> void:
	if data.is_empty():
		return
	for act: String in data.keys():
		if not InputMap.has_action(act):
			continue
		var arr: Variant = data[act]
		if not (arr is Array) or (arr as Array).is_empty():
			continue
		InputMap.action_erase_events(act)
		for item: Variant in (arr as Array):
			if not (item is Dictionary):
				continue
			var d: Dictionary = item as Dictionary
			match str(d.get("t", "")):
				"key":
					_add_key(act, int(d.get("code", 0)) as Key)
				"mouse":
					_add_mouse(act, int(d.get("btn", 1)) as MouseButton)
				"jbtn":
					_add_joy_btn(act, int(d.get("btn", 0)) as JoyButton)
				"jaxis":
					_add_joy_axis(act, int(d.get("axis", 0)) as JoyAxis, float(d.get("val", 1.0)))
	bindings_changed.emit()


func get_glyph(action: String) -> String:
	if is_touch():
		if LxFists.active():
			match action:
				"lx_fire": return "LASH"
				"lx_throw": return "WRAP"
				"lx_lens": return "PARRY"
		if LxSuperLantern.is_enabled():
			match action:
				"lx_fire": return "PUSH" if LxSuperLantern.current().is_beam_clash_active() else "AIM"
				"lx_throw": return "BOMB"
				"lx_beam": return "COMET"
				"lx_sunflare": return "NOVA"
		if action == "lx_throw" and Lx.player is LxWick:
			var lamp := (Lx.player as LxWick).lantern
			if is_instance_valid(lamp) and (lamp.is_lure_active() or lamp.state == LxLantern.State.RECALLING): return "CALL"
		if TOUCH_GLYPHS.has(action):
			return str(TOUCH_GLYPHS[action])
	if not InputMap.has_action(action):
		return "-"
	var want_pad: bool = last_device == "gamepad"
	for ev: InputEvent in InputMap.action_get_events(action):
		var is_pad: bool = ev is InputEventJoypadButton or ev is InputEventJoypadMotion
		if is_pad != want_pad:
			continue
		var g: String = event_to_glyph(ev)
		return str(PS_GLYPHS.get(g, g)) if (want_pad and is_playstation_pad()) else g
	return "-"


## FEEL-11: PlayStation pads show their own face and shoulder names (from the joypad's name).
func is_playstation_pad() -> bool:
	var n: String = Input.get_joy_name(_active_joy_id).to_lower()
	for tag: String in ["playstation", "dualsense", "dualshock", "ps3", "ps4", "ps5", "sony"]:
		if n.contains(tag):
			return true
	return false


static func event_to_glyph(ev: InputEvent) -> String:
	if ev is InputEventMouseButton:
		match (ev as InputEventMouseButton).button_index:
			MOUSE_BUTTON_LEFT:
				return "LMB"
			MOUSE_BUTTON_RIGHT:
				return "RMB"
			MOUSE_BUTTON_MIDDLE:
				return "MMB"
			_:
				return "MB" + str(int((ev as InputEventMouseButton).button_index))
	if ev is InputEventKey:
		var kc: Key = (ev as InputEventKey).physical_keycode
		if kc == KEY_NONE:
			kc = (ev as InputEventKey).keycode
		var s: String = OS.get_keycode_string(kc).to_upper()
		return s.replace(" ", "-")
	if ev is InputEventJoypadButton:
		match (ev as InputEventJoypadButton).button_index:
			JOY_BUTTON_A:
				return "A"
			JOY_BUTTON_B:
				return "B"
			JOY_BUTTON_X:
				return "X"
			JOY_BUTTON_Y:
				return "Y"
			JOY_BUTTON_START:
				return "START"
			JOY_BUTTON_BACK:
				return "SELECT"
			JOY_BUTTON_LEFT_SHOULDER:
				return "LB"
			JOY_BUTTON_RIGHT_SHOULDER:
				return "RB"
			JOY_BUTTON_LEFT_STICK:
				return "L3"
			JOY_BUTTON_RIGHT_STICK:
				return "R3"
			JOY_BUTTON_DPAD_UP:
				return "DPAD-U"
			JOY_BUTTON_DPAD_DOWN:
				return "DPAD-D"
			JOY_BUTTON_DPAD_LEFT:
				return "DPAD-L"
			JOY_BUTTON_DPAD_RIGHT:
				return "DPAD-R"
			_:
				return "PAD" + str(int((ev as InputEventJoypadButton).button_index))
	if ev is InputEventJoypadMotion:
		var jm: InputEventJoypadMotion = ev as InputEventJoypadMotion
		if jm.axis == JOY_AXIS_TRIGGER_RIGHT:
			return "RT"
		if jm.axis == JOY_AXIS_TRIGGER_LEFT:
			return "LT"
		return "STICK"
	return "-"


func _add_key(action: String, code: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	InputMap.action_add_event(action, ev)


func _add_mouse(action: String, btn: MouseButton) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = btn
	InputMap.action_add_event(action, ev)


func _add_joy_btn(action: String, btn: JoyButton) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = btn
	InputMap.action_add_event(action, ev)


func _add_joy_axis(action: String, axis: JoyAxis, val: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = val
	InputMap.action_add_event(action, ev)
