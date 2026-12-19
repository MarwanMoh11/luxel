extends RefCounted
## Turns one raw input event into an Arcade word ("accept", "dash", "back", ...) so the game and its pages never
## read raw events. Every binding is a row in a table below; anything unbound reads as "".

const KEY_WORDS := {
	KEY_ENTER: "accept", KEY_KP_ENTER: "accept",
	KEY_SPACE: "dash", KEY_SHIFT: "dash",
	KEY_ESCAPE: "back", KEY_P: "pause", KEY_R: "restart",
	KEY_LEFT: "left", KEY_A: "left", KEY_RIGHT: "right", KEY_D: "right",
	KEY_UP: "up", KEY_W: "up", KEY_DOWN: "down", KEY_S: "down",
	KEY_1: "num0", KEY_KP_1: "num0", KEY_2: "num1", KEY_KP_2: "num1",
	KEY_3: "num2", KEY_KP_3: "num2", KEY_4: "num3", KEY_KP_4: "num3",
	KEY_B: "banish", KEY_BACKSPACE: "skip",
}

const PAD_WORDS := {
	JOY_BUTTON_A: "accept", JOY_BUTTON_B: "back", JOY_BUTTON_START: "pause",
	JOY_BUTTON_RIGHT_SHOULDER: "dash", JOY_BUTTON_X: "dash", JOY_BUTTON_Y: "restart",
	JOY_BUTTON_DPAD_LEFT: "left", JOY_BUTTON_DPAD_RIGHT: "right",
	JOY_BUTTON_DPAD_UP: "up", JOY_BUTTON_DPAD_DOWN: "down",
	JOY_BUTTON_LEFT_SHOULDER: "banish", JOY_BUTTON_BACK: "skip",
}


## The last kind of input pressed: "kbm" or "pad" (touch: arcade_touch.gd's pills). The cards name its buttons.
static var device := "kbm"


## The key or button that leaves ("ESC" / "B").
static func leave_cap() -> String:
	return "B" if device == "pad" else "ESC"


## The key or button that confirms ("SPACE" / "A").
static func ok_cap() -> String:
	if LxTouchUi.on(): return "TAP"
	return "A" if device == "pad" else "SPACE"


## The word for `event`, or "" when it means nothing to the Arcade (releases, echoes, motion).
static func keyish(event: InputEvent) -> String:
	if event is InputEventKey or event is InputEventMouseButton:
		if event.is_pressed():
			device = "kbm"
	elif event is InputEventJoypadButton and event.is_pressed():
		device = "pad"
	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return ""
		return str(KEY_WORDS.get(k.keycode, KEY_WORDS.get(k.physical_keycode, "")))
	if event is InputEventJoypadButton:
		var j := event as InputEventJoypadButton
		return str(PAD_WORDS.get(j.button_index, "")) if j.pressed else ""
	if event is InputEventMouseButton:
		var m := event as InputEventMouseButton
		return "click" if m.pressed and m.button_index == MOUSE_BUTTON_LEFT else ""
	return ""
