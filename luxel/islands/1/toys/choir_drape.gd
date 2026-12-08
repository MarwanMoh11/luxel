class_name LxChoirDrape
extends LxToy
## Velvet stage drape (1:manor_r6, the Draped Choir Parlour). It hangs in an arch and, while drawn, stops bell song
## (ring waves), light, sight and bolts like a wall; opened, it gathers into a tied bunch at one jamb and the arch is
## clear. A ring wave that reaches a drawn drape makes it billow with a muffled rustle: the song ends here.
## Props: size [w,h] (the arch it covers, centred on pos), gather "w"|"e" (the jamb it bunches at),
## open_when "powered" (default) | "unpowered" (open at rest, drawn while powered: a counterweighted pair),
## speed (px/s, default 96), persist, cord [[x,y],...] (world points: a gilt counterweight cord drawn from the pull ring
## over the arcade, so the player sees which drapes one ring moves).

const DRAPE_TOP: float = 12.0      # the cloth rises this far above the arch tile (3/4 view: a tall hanging)
const BUNCH_W: float = 7.0

var gather_w: bool = true
var open_when_powered: bool = true
var speed: float = 96.0
var openness: float = 0.0          # 0 drawn across the arch, 1 gathered to the jamb
var _billow_t: float = 0.0
var _draught_step: int = -1      # redraws the slow idle draught about 6 times a second (M5)
var _moving_sfx_cd: float = 0.0


func _toy_setup() -> void:
	kind = "drape"
	size = _vec(props.get("size", [32.0, 16.0]), Vector2(32.0, 16.0))
	radius = maxf(size.x, size.y) * 0.5
	gather_w = str(props.get("gather", "w")).strip_edges().to_lower() != "e"
	open_when_powered = str(props.get("open_when", "powered")).strip_edges().to_lower() != "unpowered"
	speed = maxf(16.0, float(props.get("speed", 96.0)))
	openness = 1.0 if _want_open() else 0.0
	z_index = 1
	queue_redraw()


func _vec(v: Variant, fb: Vector2) -> Vector2:
	return LxMapFormat.to_vec2(v, fb)


func _want_open() -> bool:
	return powered == open_when_powered


func _on_power_changed(_is_on: bool) -> void:
	if _moving_sfx_cd <= 0.0:
		_emit_sfx(str(props.get("move_sfx", "prop_rustle")))
		_moving_sfx_cd = 0.3
	queue_redraw()


## The part of the arch the cloth still covers (empty when fully gathered).
func covered_rect() -> Rect2:
	var r := Rect2(pos - size * 0.5, size)
	var w: float = size.x * (1.0 - openness)
	if w < 0.5:
		return Rect2()
	# gather "w": the cloth is tied at the west jamb and its free edge slides west, so it keeps covering the west part
	return Rect2(r.position.x, r.position.y, w, r.size.y) if gather_w else Rect2(r.end.x - w, r.position.y, w, r.size.y)


func is_drawn() -> bool:
	return active and covered_rect().size.x >= 0.5


func is_solid() -> bool:
	return is_drawn()


func blocks_sight() -> bool:
	return is_drawn()


func get_solid_rect() -> Rect2:
	return covered_rect() if active else Rect2()


## A ring wave reached the cloth: it billows and swallows the note.
func on_ring(_tone: String, _dir: Vector2) -> void:
	if not is_drawn():
		return
	_billow_t = 0.7
	_emit_sfx(str(props.get("billow_sfx", "prop_rustle")))
	queue_redraw()


func tick(dt: float) -> void:
	super.tick(dt)
	_moving_sfx_cd = maxf(0.0, _moving_sfx_cd - dt)
	var goal: float = 1.0 if _want_open() else 0.0
	var old: float = openness
	openness = move_toward(openness, goal, speed / maxf(8.0, size.x) * dt)
	if not is_equal_approx(old, openness) and openness < old and Lx.player is LxWick and is_instance_valid(Lx.player):
		var dx: float = (old - openness) * size.x
		LxPhysDraw.safe_eject_wick(Lx.player as Node2D, covered_rect(), region, id, Vector2(dx if gather_w else -dx, 0.0))
	if _billow_t > 0.0:
		_billow_t = maxf(0.0, _billow_t - dt)
	var draught_step: int = int(floorf(_clock * 6.0))
	if not is_equal_approx(old, openness) or _billow_t > 0.0 or draught_step != _draught_step:
		_draught_step = draught_step
		queue_redraw()


func reset_toy() -> void:
	if not persist:
		powered = bool(props.get("on", false))
		openness = 1.0 if _want_open() else 0.0
	_billow_t = 0.0
	queue_redraw()


func save_state() -> Dictionary:
	var d: Dictionary = super.save_state()
	if persist:
		d["openness"] = openness
	return d


func load_state(d: Dictionary) -> void:
	super.load_state(d)
	if persist and d.has("openness"):
		openness = clampf(float(d["openness"]), 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	LxChoirDrapeDraw.draw_drape(self, size, gather_w, openness, _billow_t, _clock, LxHudFx.flash_reduced())
	var cord_v: Variant = props.get("cord", [])
	if cord_v is Array and (cord_v as Array).size() >= 2:
		var pts: PackedVector2Array = PackedVector2Array()
		for p_v: Variant in cord_v as Array:
			pts.append((LxMapFormat.to_vec2(p_v, pos) - pos).round())
		LxChoirDrapeDraw.draw_cord(self, pts)
