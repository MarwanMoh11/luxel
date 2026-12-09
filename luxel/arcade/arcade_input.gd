extends RefCounted
## The arcade's input words (owned by INTEGRATE): what a key, pad button or mouse press means here, whatever the
## flow. arcade_game.gd and the pages (ui/page_*.gd) only ever see these words, never raw events. A stream that needs
## a new word (e.g. META's "tab") adds it here through INTEGRATE.

## The press an event means here ("" = none): accept, back, pause, dash, restart, left/right/up/down, num0-num3 (the
## keys 1-4), banish (B, pad LB), skip (Backspace, pad Back), click. In a pick, "restart" (R, pad Y) means REROLL.
static func keyish(event: InputEvent) -> String:
	if event is InputEventKey:
		var e := event as InputEventKey
		if not e.pressed or e.echo:
			return ""
		match e.keycode:
			KEY_ENTER, KEY_KP_ENTER:
				return "accept"
			KEY_SPACE, KEY_SHIFT:
				return "dash"
			KEY_ESCAPE:
				return "back"
			KEY_P:
				return "pause"
			KEY_R:
				return "restart"
			KEY_LEFT, KEY_A:
				return "left"
			KEY_RIGHT, KEY_D:
				return "right"
			KEY_UP, KEY_W:
				return "up"
			KEY_DOWN, KEY_S:
				return "down"
			KEY_1, KEY_KP_1:
				return "num0"
			KEY_2, KEY_KP_2:
				return "num1"
			KEY_3, KEY_KP_3:
				return "num2"
			KEY_4, KEY_KP_4:
				return "num3"
			KEY_B:
				return "banish"
			KEY_BACKSPACE:
				return "skip"
		return ""
	if event is InputEventJoypadButton:
		var j := event as InputEventJoypadButton
		if not j.pressed:
			return ""
		match j.button_index:
			JOY_BUTTON_A:
				return "accept"
			JOY_BUTTON_B:
				return "back"
			JOY_BUTTON_START:
				return "pause"
			JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_X:
				return "dash"
			JOY_BUTTON_Y:
				return "restart"
			JOY_BUTTON_DPAD_LEFT:
				return "left"
			JOY_BUTTON_DPAD_RIGHT:
				return "right"
			JOY_BUTTON_DPAD_UP:
				return "up"
			JOY_BUTTON_DPAD_DOWN:
				return "down"
			JOY_BUTTON_LEFT_SHOULDER:
				return "banish"
			JOY_BUTTON_BACK:
				return "skip"
		return ""
	if event is InputEventMouseButton:
		var m := event as InputEventMouseButton
		if m.pressed and m.button_index == MOUSE_BUTTON_LEFT:
			return "click"
	return ""
