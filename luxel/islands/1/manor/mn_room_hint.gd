class_name LxMnRoomHint
extends LxToy
## Invisible, non-blocking helper toy. It used to pan the camera toward a room's key
## objective on first entry; the camera now always stays on Wick (Marwan, 2026-11-28),
## so the toy is inert and only kept so rooms that place it still load unchanged.

var hint_target: Vector2 = Vector2.ZERO
var hint_key: String = ""
var hint_duration: float = 1.35
var _delay_left: float = 0.25
var _fired: bool = false


func _toy_setup() -> void:
	kind = "mn_room_hint"
	radius = 1.0
	visible = false
	hint_target = LxMapFormat.to_vec2(props.get("target", [pos.x, pos.y]), pos)
	hint_key = str(props.get("hint_key", id)).strip_edges()
	hint_duration = clampf(float(props.get("duration", 1.35)), 0.75, 1.45)
	_delay_left = maxf(0.05, float(props.get("delay", 0.25)))
	_fired = false


func is_solid() -> bool:
	return false


func get_interact_prompt() -> String:
	return ""


func tick(dt: float) -> void:
	super.tick(dt)
	if _fired or not active:
		return
	_delay_left -= dt
	if _delay_left <= 0.0:
		_fired = true
