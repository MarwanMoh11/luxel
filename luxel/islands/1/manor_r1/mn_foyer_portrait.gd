class_name LxMnFoyerPortrait
extends LxLyingPortrait
## One of the three suspects hung on the front of the Grand Foyer's gallery (1:manor_r1), looking down into the hall.
## The case's progress board: each portrait has a brass evidence plaque under its frame, empty until its clue is found,
## then showing the clue itself (the Butler's clean gloves, the Choir master's snapped fork, the Steward's cut rope in
## brass dust) with its picture light lit. Once all three clues are in, all three stop eyeing each other and look up
## the stair to the balcony doors: the verdict waits there (manor_r9). The foyer never accuses: no bell rings here.
## Their eyes are drawn again on a layer above the darkness, so on a first visit three pairs of eyes follow Wick
## through the dark hall.
## Props (besides the lying_portrait verdict props): case_flags [three clue flags], look_at [x, y] (the balcony doors).

const EYE_LAYER: int = 6

var case_flags: Array[String] = []
var look_at: Vector2 = Vector2.INF
var _case_done: bool = false
var _eye_layer: CanvasLayer = null
var _eye_node: Node2D = null


func _toy_setup() -> void:
	super._toy_setup()
	hang = true
	mode = "verdict"
	verdict_bell_id = ""
	case_flags.clear()
	var raw: Variant = props.get("case_flags", [])
	if raw is Array:
		for f: Variant in raw:
			case_flags.append(str(f))
	look_at = LxMapFormat.to_vec2(props.get("look_at", null), Vector2.INF) if props.has("look_at") else Vector2.INF
	_case_done = _all_clues()
	if _eye_layer == null:
		_eye_layer = CanvasLayer.new()
		_eye_layer.name = "GazeOverlay"
		_eye_layer.layer = EYE_LAYER
		_eye_layer.follow_viewport_enabled = true
		add_child(_eye_layer)
		_eye_node = Node2D.new()
		_eye_layer.add_child(_eye_node)
		_eye_node.draw.connect(_draw_eyes_over)
	_eye_node.position = pos.round()


func _all_clues() -> bool:
	if case_flags.is_empty():
		return false
	for f: String in case_flags:
		if not LxRegionLoader.check_flag_static(f):
			return false
	return true


## The foyer's portraits never take an accusation: that is the balustrade's (manor_r9).
func on_ring(_in_tone: String, _dir: Vector2) -> void:
	return


func on_signal(_from_id: String, _is_on: bool) -> void:
	return


func accuse() -> bool:
	return false


func tick(dt: float) -> void:
	var was_done: bool = _case_done
	_case_done = _all_clues()
	super.tick(dt)
	if _case_done != was_done:
		queue_redraw()
	if _eye_node != null:
		_eye_node.position = pos.round()
		_eye_node.visible = visible and is_visible_in_tree()
		_eye_node.queue_redraw()


func _compute_verdict_eye_offset() -> Vector2:
	if _case_done and look_at.is_finite():
		var eye_pt: Vector2 = pos + Vector2(0.0, -HANG_LIFT - 4.0)
		var d: Vector2 = look_at - eye_pt
		return Vector2(clampf(d.x / 20.0, -2.0, 2.0), clampf(d.y / 20.0, -2.0, 2.0)).round()
	return super._compute_verdict_eye_offset()


func get_light_pool() -> Vector4:
	if state != State.EXPOSED:
		return Vector4.ZERO
	return Vector4(pos.x, pos.y - HANG_LIFT - 6.0, 34.0, 0.8)


func _draw() -> void:
	super._draw()
	var r := Rect2((-size * 0.5).round(), size.round())
	draw_set_transform(Vector2(0.0, -HANG_LIFT))
	var exposed: bool = state == State.EXPOSED
	var c_void: Color = PAL["void"] as Color
	var c_night: Color = PAL["night"] as Color
	var c_gold: Color = PAL["gold"] as Color
	var c_ap: Color = PAL["apricot"] as Color
	var c_cream: Color = PAL["cream"] as Color
	# the picture light over the frame: a brass hood, lit once the clue is in
	var ly: float = r.position.y - 3.0
	draw_rect(Rect2(-4.0, ly, 8.0, 2.0), c_void)
	draw_rect(Rect2(-3.0, ly, 6.0, 1.0), c_ap if exposed else PAL["plum"] as Color)
	if exposed:
		draw_rect(Rect2(-3.0, ly + 1.0, 6.0, 1.0), c_cream)
	# the evidence plaque under the frame (covers the base's lectern pip)
	var py: float = r.end.y + 1.0
	draw_rect(Rect2(-8.0, py, 16.0, 8.0), c_void)
	draw_rect(Rect2(-7.0, py, 14.0, 7.0), PAL["plum"] as Color if exposed else PAL["mauve"] as Color)
	draw_rect(Rect2(-6.0, py + 1.0, 12.0, 5.0), c_night)
	if not exposed:
		# an empty brass plaque: its two screw heads catch the light, a dashed slot waits for the evidence
		draw_rect(Rect2(-7.0, py, 1.0, 1.0), c_gold)
		draw_rect(Rect2(6.0, py, 1.0, 1.0), c_gold)
		for dx: float in [-4.0, -1.0, 2.0]:
			draw_rect(Rect2(dx, py + 3.0, 2.0, 1.0), PAL["mauve"] as Color)
	else:
		var o: Vector2 = Vector2(0.0, py + 1.0)
		match suspect:
			"butler":
				# clean gloves, a pair laid side by side
				for gx: float in [-5.0, 1.0]:
					draw_rect(Rect2(o + Vector2(gx, 2.0), Vector2(4.0, 3.0)), c_cream)
					draw_rect(Rect2(o + Vector2(gx, 0.0), Vector2(1.0, 2.0)), c_cream)
					draw_rect(Rect2(o + Vector2(gx + 2.0, 0.0), Vector2(1.0, 2.0)), c_cream)
					draw_rect(Rect2(o + Vector2(gx + 3.0, 4.0), Vector2(1.0, 1.0)), PAL["stone"] as Color)
			"choir":
				# the snapped tuning fork: stem, one whole tine, one broken short, the piece beside it
				draw_rect(Rect2(o + Vector2(-1.0, 3.0), Vector2(1.0, 2.0)), c_gold)
				draw_rect(Rect2(o + Vector2(-3.0, 2.0), Vector2(4.0, 1.0)), c_gold)
				draw_rect(Rect2(o + Vector2(-3.0, 0.0), Vector2(1.0, 2.0)), c_gold)
				draw_rect(Rect2(o + Vector2(0.0, 1.0), Vector2(1.0, 1.0)), c_ap)
				draw_rect(Rect2(o + Vector2(3.0, 3.0), Vector2(2.0, 1.0)), c_ap)
			_:
				# the cut rope, coiled, its frayed end out, in a scatter of brass dust
				draw_rect(Rect2(o + Vector2(-5.0, 1.0), Vector2(5.0, 3.0)), c_ap)
				draw_rect(Rect2(o + Vector2(-4.0, 2.0), Vector2(3.0, 1.0)), PAL["coral"] as Color)
				draw_rect(Rect2(o + Vector2(0.0, 2.0), Vector2(2.0, 1.0)), c_ap)
				draw_rect(Rect2(o + Vector2(2.0, 1.0), Vector2(1.0, 1.0)), c_cream)
				for dp: Vector2 in [Vector2(3.0, 3.0), Vector2(5.0, 2.0), Vector2(4.0, 4.0), Vector2(-2.0, 4.0)]:
					draw_rect(Rect2(o + dp, Vector2.ONE), c_gold)
	draw_set_transform(Vector2.ZERO)


func _draw_eyes_over() -> void:
	if state not in [State.IDLE, State.EXPOSED]:
		return
	var ex: float = roundf(_eye_offset.x * 0.5)
	var ey: float = roundf(_eye_offset.y * 0.5) - HANG_LIFT
	var c_eye: Color = PAL["cream"] as Color
	for bx: float in [-3.0, 1.0]:
		_eye_node.draw_rect(Rect2(bx + ex, -4.0 + ey, 2.0, 2.0), c_eye)
		_eye_node.draw_rect(Rect2(bx + 1.0 + ex, -3.0 + ey, 1.0, 1.0), PAL["void"] as Color if state == State.IDLE else PAL["gold"] as Color)
