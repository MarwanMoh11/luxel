class_name LxMgAreaDoor
extends LxToy
## The cellar door at the head of the Manor's area steps (1:manor_gardens): the servants' tunnel up from the kitchen
## (manor_r4). It is barred from the inside, so from the garden it is a shut, flush timber door in the facade with no
## handle: solid and sight-blocking until the tunnel has been opened from the kitchen (flag manor_tunnel_open); then
## it stands open on the steps. Sits in the facade's gap (Marwan's rule: doors in their wall gaps).
## Props: flag (default manor_tunnel_open), size [w, h].

var flag: String = "manor_tunnel_open"
var is_open: bool = false
var _open_k: float = 0.0


func _toy_setup() -> void:
	kind = "mg_area_door"
	persist = false
	z_index = 0
	flag = str(props.get("flag", "manor_tunnel_open"))
	var sz: Variant = props.get("size", [32, 32])
	size = Vector2(float((sz as Array)[0]), float((sz as Array)[1])) if sz is Array and (sz as Array).size() >= 2 else Vector2(32.0, 32.0)
	radius = size.x * 0.5
	is_open = _flag_on()
	_open_k = 1.0 if is_open else 0.0
	queue_redraw()


func _flag_on() -> bool:
	return Lx.state != null and LxRegionRuntime.flag_truthy(Lx.state.story_flags.get(flag, false))


func is_solid() -> bool:
	return active and not is_open


func blocks_sight() -> bool:
	return active and not is_open


func get_solid_rect() -> Rect2:
	return Rect2(pos - size * 0.5, size) if is_solid() else Rect2()


func get_draw_rect() -> Rect2:
	return Rect2(-size * 0.5, size) if _open_k < 1.0 else Rect2()


func get_interact_prompt() -> String:
	return ""


func tick(dt: float) -> void:
	super.tick(dt)
	if not is_open and _flag_on():
		is_open = true
		_emit_sfx("door_open")
	if is_open and _open_k < 1.0:
		_open_k = minf(1.0, _open_k + dt * 2.0)
		queue_redraw()


func _draw() -> void:
	if _open_k >= 1.0:
		return
	var w: float = size.x
	var h: float = size.y
	var x0: float = -w * 0.5
	var y0: float = -h * 0.5
	var shut: float = 1.0 - _open_k
	var leaf_w: float = roundf(w * 0.5 * shut)
	var c_void: Color = PAL["void"] as Color
	var c_night: Color = PAL["night"] as Color
	var c_plum: Color = PAL["plum"] as Color
	var c_wine: Color = PAL["wine"] as Color
	var c_mauve: Color = PAL["mauve"] as Color
	# the stone frame (the facade's opening) and its lintel shadow
	draw_rect(Rect2(x0, y0, w, h), c_void)
	draw_rect(Rect2(x0, y0, w, 2.0), c_night)
	for side: int in [0, 1]:
		var lx: float = x0 + 1.0 if side == 0 else x0 + w - 1.0 - leaf_w
		if leaf_w <= 0.0:
			continue
		draw_rect(Rect2(lx, y0 + 2.0, leaf_w, h - 2.0), c_plum)
		var plank: float = lx + 3.0
		while plank < lx + leaf_w - 1.0:
			draw_rect(Rect2(plank, y0 + 2.0, 1.0, h - 2.0), c_wine if int(plank) % 2 == 0 else c_night)
			plank += 4.0
		for by: float in [y0 + 6.0, y0 + h - 8.0]:
			draw_rect(Rect2(lx, by, leaf_w, 2.0), c_night)
			draw_rect(Rect2(lx, by, leaf_w, 1.0), c_mauve)
			draw_rect(Rect2(lx + 2.0, by, 1.0, 1.0), c_void)
			draw_rect(Rect2(lx + leaf_w - 3.0, by, 1.0, 1.0), c_void)
	# the meeting stiles: shut tight, no handle on this side
	if shut > 0.99:
		draw_rect(Rect2(-1.0, y0 + 2.0, 2.0, h - 2.0), c_night)
	draw_rect(Rect2(x0, y0 + h - 1.0, w, 1.0), c_night)
