class_name LxMgBell
extends LxBell
## A garden service bell in the Manor gardens (1:manor_gardens). It rings like every Bell Isle bell (a bolt, a throw
## or a zip strikes it; its song is an LxRingWave that stops at hedges and walls), and the night butlers answer it:
## whoever its song reaches walks to it and keeps watch there (mg_butler, slots from props `watch`).
## Props on top of LxBell's: look "bracket" (hung from an iron scroll on a hedge or wall face, the default), "jamb"
## (on an arm from the hedge pier on its left, hanging inside a gate), "post" (a free-standing iron post); watch
## [[x, y], ...] where the answering butlers stand, watch_facing (radians; default: towards the bell), search [deg, ...]
## the directions a butler searches once he has looked at the bell (0 east, 90 south). The relay (mg_relay) tells it
## whether it counts for the clean relay: a counted bell wears a lit gold tassel, the Coral Hem arch lights its rune.

## D4M PUZZLE2 (blind round 2: "the bell board has no labels"): prop `mark` names the bell's place, drawn as a 5 x 5
## sign on a plaque above the bell (above the dark) and the same sign under its bell on the relay's board, so the board
## says which bell is which without words: walk (a clipped yew), gate (the court gate's arch), rose (a rose), door (the
## Manor's double door).
const MARKS: Dictionary = {
	"walk": [".###.", "#####", "#####", ".###.", "..#.."],
	"gate": ["#####", "#...#", "#...#", "#...#", "#...#"],
	"rose": ["#.#.#", "#####", ".###.", "..#..", "..#.."],
	"door": [".###.", "##.##", "##.##", "##.##", "##.##"],
}

var counted: bool = false
var _count_flash: float = 0.0
var mark: String = ""
var _mark_layer: CanvasLayer = null
var _mark: Node2D = null


func _toy_setup() -> void:
	super._toy_setup()
	radius = 12.0
	mark = str(props.get("mark", "")).strip_edges()
	if not mark.is_empty() and MARKS.has(mark) and _mark_layer == null:
		_mark_layer = CanvasLayer.new()
		_mark_layer.name = "GazeOverlay" # capture tools keep world overlays of this name visible
		_mark_layer.layer = 6
		_mark_layer.follow_viewport_enabled = true
		add_child(_mark_layer)
		_mark = Node2D.new()
		_mark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_mark_layer.add_child(_mark)
		_mark.draw.connect(_draw_mark)


## The board's sign for a mark, at its top-left (shared with mg_relay).
static func draw_mark_glyph(ci: CanvasItem, m: String, at: Vector2, col: Color) -> void:
	var rows: Array = MARKS.get(m, []) as Array
	for y: int in range(rows.size()):
		var row: String = str(rows[y])
		for x: int in range(row.length()):
			if row[x] == "#":
				ci.draw_rect(Rect2(at + Vector2(x, y), Vector2.ONE), col)


func _draw_mark() -> void:
	if _mark == null or not active:
		return
	var look: String = str(props.get("look", "bracket"))
	var at: Vector2 = pos.round() + (Vector2(-10.0, -26.0) if look == "jamb" else (Vector2(0.0, -30.0) if look == "post" else Vector2(-3.0, -27.0)))
	var c_rim: Color = (PAL["gold"] if counted else PAL["dusk"]) as Color
	_mark.draw_rect(Rect2(at - Vector2(2.0, 2.0), Vector2(9.0, 9.0)), Color(PAL["void"] as Color, 0.85))
	_mark.draw_rect(Rect2(at - Vector2(2.0, 2.0), Vector2(9.0, 9.0)), c_rim, false, 1.0)
	draw_mark_glyph(_mark, mark, at, (PAL["gold"] if counted else PAL["stone"]) as Color)


func set_counted(on: bool) -> void:
	if counted == on:
		return
	counted = on
	_count_flash = 0.6 if on else 0.9
	queue_redraw()


func watch_slots() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var raw: Variant = props.get("watch", [])
	if raw is Array:
		for v: Variant in (raw as Array):
			out.append(_parse_vec2(v, pos + Vector2(0.0, 18.0)))
	if out.is_empty():
		out.append(pos + Vector2(0.0, 18.0))
	return out


func watch_facing(slot: Vector2) -> float:
	if props.has("watch_facing"):
		return float(props.get("watch_facing", 0.0))
	return (pos - slot).angle()


func search_looks() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var raw: Variant = props.get("search", [])
	if raw is Array:
		for v: Variant in (raw as Array):
			out.append(deg_to_rad(float(v)))
	return out


var _gust: int = 0


func tick(dt: float) -> void:
	super.tick(dt)
	if _count_flash > 0.0:
		_count_flash = maxf(0.0, _count_flash - dt)
		queue_redraw()
	if _mark != null:
		_mark.visible = is_visible_in_tree() and active
		_mark.queue_redraw()
	var gust: int = LxSceneryLife.gust_at(pos.x, LxSceneryLife.wind_clock())
	if gust != _gust:
		_gust = gust
		queue_redraw()


func _draw() -> void:
	var red: bool = LxHudFx.flash_reduced()
	var c_void: Color = PAL["void"] as Color
	var c_night: Color = PAL["night"] as Color
	var c_dusk: Color = PAL["dusk"] as Color
	var c_mauve: Color = PAL["mauve"] as Color
	var look: String = str(props.get("look", "bracket"))
	var sway: float = 0.0 if (red or _swing_t <= 0.0) else roundf(sin(_swing_t * 22.0) * 2.0 * (_swing_t / 0.85))
	# the hanger
	if look == "post":
		LxToyDraw.draw_contact_shadow(self, Vector2(1.0, 13.0), 6.0, 2.0)
		draw_rect(Rect2(-1.0, -16.0, 2.0, 30.0), c_night)
		draw_rect(Rect2(-1.0, -16.0, 1.0, 30.0), c_dusk)
		draw_rect(Rect2(-3.0, 12.0, 6.0, 2.0), c_night)
		draw_rect(Rect2(-1.0, -17.0, 8.0, 2.0), c_night)
		draw_rect(Rect2(-1.0, -17.0, 8.0, 1.0), c_mauve)
		draw_rect(Rect2(6.0, -15.0, 1.0, 3.0), c_dusk)
	elif look == "jamb":
		draw_rect(Rect2(-8.0, -14.0, 2.0, 6.0), c_night)                 # the plate on the pier's face
		draw_rect(Rect2(-8.0, -14.0, 1.0, 6.0), c_mauve)
		draw_rect(Rect2(-6.0, -12.0, 6.0, 1.0), c_night)                 # the arm
		draw_rect(Rect2(-6.0, -13.0, 5.0, 1.0), c_dusk)
		draw_rect(Rect2(-1.0, -11.0, 2.0, 1.0), c_night)
	else:
		draw_rect(Rect2(-3.0, -17.0, 6.0, 4.0), c_night)                 # the plate on the hedge/wall face
		draw_rect(Rect2(-3.0, -17.0, 6.0, 1.0), c_mauve)
		draw_rect(Rect2(-1.0, -13.0, 2.0, 2.0), c_night)                 # the scroll arm
		draw_rect(Rect2(1.0, -13.0, 3.0, 1.0), c_dusk)
		draw_rect(Rect2(0.0, -11.0, 1.0, 1.0), c_night)
	var ox: float = 6.0 if look == "post" else 0.0
	var oy: float = -8.0 if look == "post" else 0.0
	var b := Vector2(ox + sway, oy)
	# the bell: brass, lit from the top left (12 x 11)
	draw_rect(Rect2(b.x - 2.0, b.y - 10.0, 4.0, 1.0), c_void)
	draw_rect(Rect2(b.x - 4.0, b.y - 9.0, 8.0, 6.0), c_void)
	draw_rect(Rect2(b.x - 6.0, b.y - 3.0, 12.0, 4.0), c_void)
	draw_rect(Rect2(b.x - 1.0, b.y - 10.0, 2.0, 1.0), PAL["apricot"] as Color)
	draw_rect(Rect2(b.x - 3.0, b.y - 9.0, 6.0, 1.0), PAL["apricot"] as Color)
	draw_rect(Rect2(b.x - 3.0, b.y - 8.0, 6.0, 5.0), PAL["gold"] as Color)
	draw_rect(Rect2(b.x - 5.0, b.y - 3.0, 10.0, 2.0), PAL["gold"] as Color)
	draw_rect(Rect2(b.x - 3.0, b.y - 8.0, 1.0, 4.0), PAL["cream"] as Color)
	draw_rect(Rect2(b.x - 4.0, b.y - 3.0, 1.0, 1.0), PAL["cream"] as Color)
	draw_rect(Rect2(b.x + 2.0, b.y - 7.0, 1.0, 5.0), PAL["apricot"] as Color)
	draw_rect(Rect2(b.x + 4.0, b.y - 3.0, 1.0, 2.0), PAL["apricot"] as Color)
	draw_rect(Rect2(b.x - 5.0, b.y - 1.0, 10.0, 1.0), PAL["wine"] as Color)
	draw_rect(Rect2(b.x - 1.0 + sway * 0.5, b.y, 2.0, 2.0), (PAL["cream"] if _swing_t > 0.0 else PAL["night"]) as Color)
	# the tassel: lit gold while the bell counts for the relay, a dark cord otherwise; it gutters in coral on a reset
	var tx: float = b.x + 6.0 + (0.0 if red else float(LxSceneryLife.gust_at(pos.x, LxSceneryLife.wind_clock()))) # the night breeze
	var ty: float = b.y - 8.0
	if counted:
		var pulse: float = 0.0 if red else 0.5 + 0.5 * sin(_clock * 4.0)
		draw_rect(Rect2(tx, ty, 1.0, 3.0), PAL["gold"] as Color)
		draw_rect(Rect2(tx - 1.0, ty + 3.0, 3.0, 2.0), (PAL["cream"] if pulse > 0.6 else PAL["gold"]) as Color)
		if _count_flash > 0.0 and not red:
			draw_arc(b + Vector2(0.0, -3.0), 7.0 + (0.6 - _count_flash) * 10.0, 0.0, TAU, 16, Color(PAL["gold"] as Color, _count_flash), 1.0)
	else:
		draw_rect(Rect2(tx, ty, 1.0, 3.0), c_dusk)
		draw_rect(Rect2(tx - 1.0, ty + 3.0, 3.0, 2.0), (PAL["coral"] if _count_flash > 0.0 else PAL["plum"]) as Color)
	_draw_signal_pulses()
