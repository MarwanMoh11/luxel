class_name LxTouchOptions
extends RefCounted
## Options rows for the touch controls (luxel/ui/touch_controls.gd), shown in place of the keyboard/mouse
## rows when the player is on touch. Settings live in Lx.save.settings (defaults in save_service.gd):
## touch_size 0-2 (small/medium/large), touch_look 0-2 (faint/soft/bright ring colours, never alpha),
## touch_stick 0-1 (the sticks float under the thumb, or stay fixed at their home spot).
## Pad rows on keyboard/mouse/pad (FEEL-11): pad_rumble 0-1 (off/on), pad_deadzone 0-2 (LxInputService.DEADZONES).

const DISPLAY_ROWS: Array[String] = ["screen_shake", "flash_reduction", "next_light_cue"]
const CONTROL_ROWS: Array[String] = ["touch_size", "touch_look", "touch_stick", "hold_beam"]
const KBM_CONTROL_ROWS: Array[String] = ["rebind", "hold_fire", "hold_beam", "pad_rumble", "pad_deadzone", "reset_controls"] # typed: see title.gd
const SIZES: Array[float] = [0.85, 1.0, 1.2]
## Idle ring colour for each look; a control in use is always gold.
const LOOKS: Array[String] = ["dusk", "mauve", "stone"]
const VALUE_KEYS: Dictionary = {
	"touch_size": ["OPT_CURSOR_SMALL", "OPT_CURSOR_MED", "OPT_CURSOR_LARGE"],
	"touch_look": ["OPT_TOUCH_FAINT", "OPT_TOUCH_SOFT", "OPT_TOUCH_BRIGHT"],
	"touch_stick": ["OPT_TOUCH_FLOAT", "OPT_TOUCH_FIXED"],
	"pad_rumble": ["OPT_OFF", "OPT_ON"],
	"pad_deadzone": ["OPT_DZ_LOW", "OPT_DZ_MED", "OPT_DZ_HIGH"],
}
const LABEL_KEYS: Dictionary = {
	"touch_size": "OPT_TOUCH_SIZE", "touch_look": "OPT_TOUCH_LOOK", "touch_stick": "OPT_TOUCH_STICK",
	"pad_rumble": "OPT_PAD_RUMBLE", "pad_deadzone": "OPT_PAD_DEADZONE",
}


static func on() -> bool:
	return Lx.input != null and Lx.input.is_touch()


static func has(row_id: String) -> bool:
	return VALUE_KEYS.has(row_id)


static func _cfg() -> Dictionary:
	return Lx.save.settings if Lx.save != null else LxSaveService.default_settings()


static func get_int(key: String) -> int:
	var n: int = (VALUE_KEYS[key] as Array).size()
	return clampi(int(_cfg().get(key, 0 if key == "touch_stick" else 1)), 0, n - 1)


static func size_scale() -> float:
	return SIZES[get_int("touch_size")]


static func idle_colour() -> String:
	return LOOKS[get_int("touch_look")]


static func fixed_sticks() -> bool:
	return get_int("touch_stick") == 1


## Steps a touch row; returns false for rows that are not touch rows.
static func adjust(cfg: Dictionary, row_id: String, dir: int) -> bool:
	if not has(row_id): return false
	var n: int = (VALUE_KEYS[row_id] as Array).size()
	cfg[row_id] = (get_int(row_id) + dir + n) % n
	return true


static func label(row_id: String) -> String:
	return LxStrings.text(str(LABEL_KEYS.get(row_id, "OPT_BACK")))


static func value(cfg: Dictionary, row_id: String) -> String:
	if not has(row_id): return ""
	var keys: Array = VALUE_KEYS[row_id]
	return LxStrings.text(str(keys[clampi(int(cfg.get(row_id, 0 if row_id == "touch_stick" else 1)), 0, keys.size() - 1)]))
