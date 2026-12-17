class_name LxMnFoyerPortrait
extends LxLyingPortrait
## One of the three suspects hung on the front of the Grand Foyer's gallery (1:manor_r1), looking down into the hall:
## it hangs from the balustrade's handrail on two brass rail hooks (LxMnRailHang; HANGFIX 2026-12-17).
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


## HANGFIX (2026-12-17): the frame hangs from the gallery's handrail on two rail hooks and chains (LxMnRailHang),
## in front of the balusters and the face, its top under the rail, its foot above the moulding; the evidence plaque is
## screwed to the face's moulding below it. Local rects (the portrait's pos is its read point at the face's foot).
const FRAME_W: float = 18.0
const FRAME_H: float = 16.0
const HOOK_XS: Array[float] = [-7.0, 6.0]
const PLAQUE_W: float = 16.0
const PLAQUE_H: float = 5.0


func _frame_rect() -> Rect2:
	return Rect2(-FRAME_W * 0.5, LxMnRailHang.top_local(pos.y), FRAME_W, FRAME_H)


func _plaque_rect() -> Rect2:
	return Rect2(-PLAQUE_W * 0.5, LxMnRailHang.MOULD_Y - roundf(pos.y), PLAQUE_W, PLAQUE_H)


## The sitter's eye row (local), shared by the painted eyes and their copy above the dark.
func _eye_y() -> float:
	return _frame_rect().position.y + 6.0


func _compute_verdict_eye_offset() -> Vector2:
	if _case_done and look_at.is_finite():
		var eye_pt: Vector2 = pos + Vector2(0.0, _eye_y())
		var d: Vector2 = look_at - eye_pt
		return Vector2(clampf(d.x / 20.0, -2.0, 2.0), clampf(d.y / 20.0, -2.0, 2.0)).round()
	return super._compute_verdict_eye_offset()


func get_light_pool() -> Vector4:
	if state != State.EXPOSED:
		return Vector4.ZERO
	return Vector4(pos.x, pos.y + _frame_rect().get_center().y, 34.0, 0.8)


## Art box for tests/luxel/demo_overlap_check: hooks, frame and plaque (local).
func get_draw_rect() -> Rect2:
	var top: float = LxMnRailHang.RAIL_Y - roundf(pos.y) - 2.0
	return Rect2(Vector2(-FRAME_W * 0.5, top), Vector2(FRAME_W + 1.0, _plaque_rect().end.y + 1.0 - top))


func _draw() -> void:
	var exposed: bool = state == State.EXPOSED
	var c_void: Color = PAL["void"] as Color
	var c_night: Color = PAL["night"] as Color
	var c_gold: Color = PAL["gold"] as Color
	var c_ap: Color = PAL["apricot"] as Color
	var c_cream: Color = PAL["cream"] as Color
	var c_wine: Color = PAL["wine"] as Color
	var r: Rect2 = _frame_rect()
	var x0: float = r.position.x
	var y0: float = r.position.y
	LxMnRailHang.draw_shadow(self, r)
	# the gilt frame: void outline, gold lit top and left, apricot bottom and right, a wine inner shadow
	draw_rect(r, c_void)
	draw_rect(r.grow(-1.0), c_ap)
	draw_rect(Rect2(x0 + 1.0, y0 + 1.0, FRAME_W - 2.0, 1.0), c_gold)
	draw_rect(Rect2(x0 + 1.0, y0 + 1.0, 1.0, FRAME_H - 2.0), c_gold)
	for cp: Vector2 in [Vector2(x0 + 1.0, y0 + 1.0), Vector2(r.end.x - 2.0, y0 + 1.0)]:
		draw_rect(Rect2(cp, Vector2.ONE), c_cream)
	# the canvas: a dark liner, the varnished ground, the backdrop lighter round the sitter (lit once its clue is in)
	draw_rect(Rect2(x0 + 2.0, y0 + 2.0, FRAME_W - 4.0, FRAME_H - 4.0), c_wine)
	var cv := Rect2(x0 + 3.0, y0 + 3.0, FRAME_W - 6.0, FRAME_H - 6.0)
	draw_rect(cv, c_night)
	draw_rect(Rect2(cv.position + Vector2(1.0, 1.0), Vector2(cv.size.x - 2.0, 4.0)), PAL["dusk"] as Color)
	if exposed:
		draw_rect(Rect2(cv.position + Vector2(1.0, 0.0), Vector2(cv.size.x - 2.0, 1.0)), c_ap)
	# the sitter: shoulders in their colour, the collar, the head, its hair
	var coat_c: Color = PAL["coral"] as Color if suspect == "steward" else (PAL["blue"] as Color if suspect == "choir" else PAL["plum"] as Color)
	var coat_hi: Color = c_ap if suspect == "steward" else (PAL["sky"] as Color if suspect == "choir" else PAL["mauve"] as Color)
	var cy: float = cv.position.y
	draw_rect(Rect2(-5.0, cy + 6.0, 10.0, 4.0), coat_c)
	draw_rect(Rect2(-4.0, cy + 6.0, 8.0, 1.0), coat_hi)
	draw_rect(Rect2(-1.0, cy + 6.0, 2.0, 3.0), c_cream if suspect == "choir" else c_gold)
	draw_rect(Rect2(-3.0, cy + 1.0, 6.0, 5.0), PAL["mauve"] as Color)
	draw_rect(Rect2(-3.0, cy + 1.0, 1.0, 5.0), PAL["stone"] as Color)
	draw_rect(Rect2(-3.0, cy, 6.0, 1.0), c_void)
	draw_rect(Rect2(-2.0, cy, 4.0, 1.0), c_night)
	# the painted eyes (their copy above the dark is _draw_eyes_over)
	var ex: float = roundf(_eye_offset.x * 0.5)
	var ey: float = roundf(_eye_offset.y * 0.5)
	var eye_y: float = _eye_y()
	for bx: float in [-3.0, 1.0]:
		draw_rect(Rect2(bx, eye_y, 2.0, 2.0), c_night)
		draw_rect(Rect2(bx + ex, eye_y + ey, 2.0, 2.0), c_cream)
		draw_rect(Rect2(bx + 1.0 + ex, eye_y + 1.0 + ey, 1.0, 1.0), c_void if state == State.IDLE else c_gold)
	# the picture light: a brass hood on the frame's top rail, between the chains, lit once the clue is in
	draw_rect(Rect2(-3.0, y0 - 1.0, 6.0, 2.0), c_void)
	draw_rect(Rect2(-2.0, y0 - 1.0, 4.0, 1.0), c_ap if exposed else PAL["plum"] as Color)
	if exposed:
		draw_rect(Rect2(-2.0, y0, 4.0, 1.0), c_cream)
	LxMnRailHang.draw_hooks(self, pos.y, HOOK_XS)
	_draw_plaque(exposed)
	_draw_signal_pulses()


## The evidence plaque screwed to the face's moulding under the frame: empty until its clue is found, then the clue.
func _draw_plaque(exposed: bool) -> void:
	var c_gold: Color = PAL["gold"] as Color
	var c_ap: Color = PAL["apricot"] as Color
	var c_cream: Color = PAL["cream"] as Color
	var pr: Rect2 = _plaque_rect()
	var py: float = pr.position.y
	draw_rect(pr.grow_individual(1.0, 0.0, 1.0, 0.0), PAL["void"] as Color)
	draw_rect(pr.grow_individual(0.0, 0.0, 0.0, -1.0), PAL["plum"] as Color if exposed else PAL["mauve"] as Color)
	draw_rect(Rect2(pr.position.x + 1.0, py + 1.0, pr.size.x - 2.0, 3.0), PAL["night"] as Color)
	draw_rect(Rect2(pr.position.x, py, 1.0, 1.0), c_gold)          # its two screws in the moulding
	draw_rect(Rect2(pr.end.x - 1.0, py, 1.0, 1.0), c_gold)
	if not exposed:
		# empty: a dashed slot waits for the evidence
		for dx: float in [-4.0, -1.0, 2.0]:
			draw_rect(Rect2(dx, py + 2.0, 2.0, 1.0), PAL["mauve"] as Color)
		return
	var y: float = py + 1.0
	match suspect:
		"butler":
			# clean gloves, a pair laid side by side
			for gx: float in [-5.0, 1.0]:
				draw_rect(Rect2(gx, y + 1.0, 4.0, 2.0), c_cream)
				draw_rect(Rect2(gx, y, 1.0, 1.0), c_cream)
				draw_rect(Rect2(gx + 2.0, y, 1.0, 1.0), c_cream)
				draw_rect(Rect2(gx + 3.0, y + 2.0, 1.0, 1.0), PAL["stone"] as Color)
		"choir":
			# the snapped tuning fork laid on its side: the handle, one whole tine, one broken short, the piece apart
			draw_rect(Rect2(-5.0, y + 1.0, 5.0, 1.0), c_gold)
			draw_rect(Rect2(0.0, y, 1.0, 3.0), c_gold)
			draw_rect(Rect2(1.0, y, 3.0, 1.0), c_gold)
			draw_rect(Rect2(1.0, y + 2.0, 1.0, 1.0), c_ap)
			draw_rect(Rect2(4.0, y + 2.0, 2.0, 1.0), c_ap)
		_:
			# the cut rope, coiled, its frayed end out, in a scatter of brass dust
			draw_rect(Rect2(-5.0, y, 5.0, 3.0), c_ap)
			draw_rect(Rect2(-4.0, y + 1.0, 3.0, 1.0), PAL["coral"] as Color)
			draw_rect(Rect2(0.0, y + 1.0, 2.0, 1.0), c_ap)
			draw_rect(Rect2(2.0, y, 1.0, 1.0), c_cream)
			for dp: Vector2 in [Vector2(3.0, 2.0), Vector2(5.0, 1.0), Vector2(4.0, 0.0)]:
				draw_rect(Rect2(Vector2(0.0, y) + dp, Vector2.ONE), c_gold)


func _draw_eyes_over() -> void:
	if state not in [State.IDLE, State.EXPOSED]:
		return
	var ex: float = roundf(_eye_offset.x * 0.5)
	var ey: float = roundf(_eye_offset.y * 0.5) + _eye_y()
	var c_eye: Color = PAL["cream"] as Color
	for bx: float in [-3.0, 1.0]:
		_eye_node.draw_rect(Rect2(bx + ex, ey, 2.0, 2.0), c_eye)
		_eye_node.draw_rect(Rect2(bx + 1.0 + ex, ey + 1.0, 1.0, 1.0), PAL["void"] as Color if state == State.IDLE else PAL["gold"] as Color)
