class_name LxMn2Hall
extends LxToy
## The Banquet Screen Hall's staff rules (1:manor_r2), an invisible controller.
## - Seen: when a butler (LxMn2Butler) sees Wick, or Wick hits one, the butler raises his lamp (coral) and whistles; Wick
##   is held for ALARM_S, the screen dips to black and Wick stands at the last door he came through with his lantern in
##   his hand: the baize door on the hall side (checkpoint 1) or, once he has slipped past the server, inside the screens
##   passage (checkpoint 2). Every butler goes back to his post and the start of his sweep. Wick is not hurt: a few seconds,
##   never the run.
## - Solved: Wick leaving through the pantry door sets `flag` (manor_r2_passed): from then on the staff are off duty and
##   both moon gates hold open (their unlock_flag), so the way back from manor_r3 is free.
## Props: butlers [ids], checkpoints [[x, y], [x, y]] (1: past the baize door, 2: inside the screens passage),
## cp1_rect / cp2_rect [x, y, w, h] (Wick inside reaches that checkpoint), exit_rect [x, y, w, h], flag.

const ALARM_S: float = 0.55
const FADE_OUT_S: float = 0.25
const BLACK_S: float = 0.15
const FADE_IN_S: float = 0.35

var butler_ids: Array[String] = []
var checkpoints: Array[Vector2] = []
var cp: int = 0
var caught_count: int = 0
var flag: String = "manor_r2_passed"

var _cp_rects: Array[Rect2] = []
var _exit_rect: Rect2 = Rect2()
var _phase: int = 0            # 0 watching, 1 alarm, 2 fading out, 3 black, 4 fading in
var _phase_t: float = 0.0
var _fade_layer: CanvasLayer = null
var _fade: ColorRect = null
var _holding: bool = false


func _toy_setup() -> void:
	kind = "mn2_hall"
	size = Vector2(8.0, 8.0)
	radius = 4.0
	persist = false
	flag = str(props.get("flag", "manor_r2_passed"))
	butler_ids.clear()
	for v: Variant in (props.get("butlers", []) as Array):
		butler_ids.append(str(v))
	checkpoints.clear()
	for v2: Variant in (props.get("checkpoints", []) as Array):
		checkpoints.append(LxMapFormat.to_vec2(v2, pos))
	_cp_rects.clear()
	_cp_rects.append(_rect(props.get("cp1_rect", null)))
	_cp_rects.append(_rect(props.get("cp2_rect", null)))
	_exit_rect = _rect(props.get("exit_rect", null))
	cp = 0
	_phase = 0
	if _fade_layer == null:
		_fade_layer = CanvasLayer.new()
		_fade_layer.name = "Mn2ShownOut"
		_fade_layer.layer = 9
		add_child(_fade_layer)
		_fade = ColorRect.new()
		_fade.color = Color(PAL["void"] as Color, 0.0)
		_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
		_fade_layer.add_child(_fade)


func _rect(v: Variant) -> Rect2:
	if v is Array and (v as Array).size() >= 4:
		var a: Array = v as Array
		return Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3]))
	return Rect2()


func _exit_tree() -> void:
	_release_hold()


func is_solid() -> bool:
	return false


func blocks_sight() -> bool:
	return false


func solved() -> bool:
	return Lx.state != null and bool(Lx.state.story_flags.get(flag, false))


func butlers() -> Array[LxMn2Butler]:
	var out: Array[LxMn2Butler] = []
	if region == null or not region.has_method("get_interactables"):
		return out
	for it_v: Variant in (region.call("get_interactables") as Array):
		if is_instance_valid(it_v) and it_v is LxMn2Butler and butler_ids.has((it_v as LxMn2Butler).id):
			out.append(it_v as LxMn2Butler)
	return out


func is_showing_out() -> bool:
	return _phase != 0


func tick(dt: float) -> void:
	super.tick(dt)
	if not active or Lx.player == null or not is_instance_valid(Lx.player):
		return
	var w: Vector2 = wick_pos()
	if _phase == 0:
		for i: int in range(_cp_rects.size()):
			if _cp_rects[i].has_area() and _cp_rects[i].has_point(w):
				cp = maxi(cp, i + 1)
		if _exit_rect.has_area() and _exit_rect.has_point(w) and not solved() and Lx.state != null:
			Lx.state.story_flags[flag] = true
		if solved():
			return
		for b: LxMn2Butler in butlers():
			var hit: bool = b.struck
			b.struck = false
			if hit or b.sees_wick():
				_begin_alarm(b)
				break
		return
	_phase_t += dt
	match _phase:
		1:
			if _phase_t >= ALARM_S:
				_set_phase(2)
		2:
			_set_fade(clampf(_phase_t / FADE_OUT_S, 0.0, 1.0))
			if _phase_t >= FADE_OUT_S:
				_show_out()
				_set_phase(3)
		3:
			_set_fade(1.0)
			if _phase_t >= BLACK_S:
				_set_phase(4)
		4:
			_set_fade(1.0 - clampf(_phase_t / FADE_IN_S, 0.0, 1.0))
			if _phase_t >= FADE_IN_S:
				_set_fade(0.0)
				for b: LxMn2Butler in butlers():
					b.reset_watch()
				_release_hold()
				_set_phase(0)


func _set_phase(p: int) -> void:
	_phase = p
	_phase_t = 0.0


func _set_fade(a: float) -> void:
	if _fade != null:
		_fade.color = Color(PAL["void"] as Color, clampf(a, 0.0, 1.0))


func _begin_alarm(b: LxMn2Butler) -> void:
	caught_count += 1
	b.raise_alarm()
	if Lx.input != null and Lx.input.has_method("set_cinematic_hold"):
		Lx.input.set_cinematic_hold(true)
		_holding = true
	if Lx.player is LxWick:
		var wk: LxWick = Lx.player as LxWick
		wk.velocity = Vector2.ZERO
		if wk.is_grabbing():
			wk.release_grab(Lx.world)
		if wk.move_dash != null:
			wk.move_dash.cancel()
		if wk.move_throw != null:
			wk.move_throw.cancel_zip()
	if region != null and region.has_method("notify"):
		region.call("notify", "mn2_seen", {"by": b.id, "pos": wick_pos()})
	_set_phase(1)


## Wick back at the last door he came through, lantern in hand; the staff back at their posts.
func _show_out() -> void:
	var at: Vector2 = pos
	if cp >= 1 and checkpoints.size() >= cp:
		at = checkpoints[cp - 1]
	elif region != null and region.get("region_data") is Dictionary:
		at = LxMapFormat.to_vec2((region.get("region_data") as Dictionary).get("spawn", null), pos)
	if Lx.player is LxWick:
		var wk: LxWick = Lx.player as LxWick
		wk.global_position = at
		wk.last_pos = at
		wk.velocity = Vector2.ZERO
		wk.knock = Vector2.ZERO
		if wk.lantern != null:
			wk.lantern.reset_to_hand(at)
		wk.queue_redraw()
	if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("snap_to"):
		Lx.camera.call("snap_to", at)
	for b: LxMn2Butler in butlers():
		b.reset_watch()
	LxWorldJuice.failed()   # D4B E4: shown out is a reset, never the solve cadence
	_emit_sfx("door_open")


func _release_hold() -> void:
	if _holding and Lx.input != null and Lx.input.has_method("set_cinematic_hold"):
		Lx.input.set_cinematic_hold(false)
	_holding = false
