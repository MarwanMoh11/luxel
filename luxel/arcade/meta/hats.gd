extends RefCounted
## The characters' hats (META, ARCADE_VS_SPEC.md 4.4): a few code-drawn palette pixels over the jam's Wick, drawn
## through run.view.wick_painters. Offsets are from Wick's feet, measured on his sheets (art/cast/hero): the top of
## his head (between the antennae) is 19 px above the feet at rest, the antenna tips 24 px up at x -8 / +7. The hop
## lifts the head as much as it lifts the lantern's emit point (6.5 px at the top of a hop).

const CROWN_Y := -19 # the head's top row at rest, from the feet
const TIP_Y := -24 # the antenna tips
const TIP_L := -8
const TIP_R := 7
const REST_EMIT_Y := -4.5 # the lantern's emit point at rest (hero.json idle frame_data)


## Draws hat `id` on `ci` over Wick standing at `feet`. `lift` (<= 0) is how far the hop raised him, `dir` his
## view ("front", "side", "back"), `flip` true when the side view faces left.
static func draw(ci: CanvasItem, id: String, feet: Vector2, lift: int, dir: String, flip: bool) -> void:
	var o := Vector2(roundf(feet.x), roundf(feet.y) + float(lift))
	match id:
		"bellringer":
			_bell(ci, o)
		"mothkeeper":
			_curls(ci, o, dir, flip)
		"nightwatch":
			_brim(ci, o, dir, flip)


## The lift of Wick's current frame from the run's Wick (duck-typed: emit() is his lantern's offset from the feet).
static func lift_of(wick: Object) -> int:
	if wick == null or not wick.has_method("emit"):
		return 0
	var e: Vector2 = wick.call("emit")
	return clampi(int(roundf(e.y - REST_EMIT_Y)), -10, 2)


static func _px(ci: CanvasItem, o: Vector2, x: int, y: int, w: int, h: int, col: String) -> void:
	ci.draw_rect(Rect2(o + Vector2(x, y), Vector2(w, h)), LxPalette.PAL[col])


## THE BELL RINGER: a 4x3 brass bell cap with an apricot clapper pixel, on a void outline.
static func _bell(ci: CanvasItem, o: Vector2) -> void:
	_px(ci, o, -2, CROWN_Y - 4, 4, 1, "void")
	_px(ci, o, -3, CROWN_Y - 3, 6, 3, "void")
	_px(ci, o, -1, CROWN_Y - 3, 2, 1, "gold")
	_px(ci, o, -2, CROWN_Y - 2, 4, 2, "gold")
	_px(ci, o, 1, CROWN_Y - 2, 1, 2, "apricot") # the shaded side
	_px(ci, o, -1, CROWN_Y, 1, 1, "apricot") # the clapper


## THE MOTH KEEPER: two lime curls on the antenna tips (one in the side view).
static func _curls(ci: CanvasItem, o: Vector2, dir: String, flip: bool) -> void:
	var left := dir != "side" or not flip
	var right := dir != "side" or flip
	if left:
		_px(ci, o, TIP_L, TIP_Y, 1, 1, "lime")
		_px(ci, o, TIP_L - 2, TIP_Y - 1, 2, 1, "lime")
		_px(ci, o, TIP_L - 2, TIP_Y, 1, 1, "jade")
	if right:
		_px(ci, o, TIP_R, TIP_Y, 1, 1, "lime")
		_px(ci, o, TIP_R + 1, TIP_Y - 1, 2, 1, "lime")
		_px(ci, o, TIP_R + 2, TIP_Y, 1, 1, "jade")


## THE NIGHT WATCH: a dusk cap with a cream brim and a sky lens pixel on its front (none from the back).
static func _brim(ci: CanvasItem, o: Vector2, dir: String, flip: bool) -> void:
	_px(ci, o, -5, CROWN_Y - 2, 10, 2, "void")
	_px(ci, o, -3, CROWN_Y - 4, 6, 2, "void")
	_px(ci, o, -2, CROWN_Y - 3, 4, 2, "dusk")
	_px(ci, o, -4, CROWN_Y - 1, 8, 1, "cream")
	if dir == "back":
		return
	var lx := -1
	if dir == "side":
		lx = -2 if flip else 1
	_px(ci, o, lx, CROWN_Y - 2, 1, 1, "sky")
