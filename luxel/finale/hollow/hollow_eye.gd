class_name LxHollowEye
extends LxInteractable
## His eye in the north wall (FINALE_HOLLOW / FINALE3 ROOMS, 1:hollow_r3): embedded inside the natural jagged cave
## fissure on the north rock wall. While the room's Husk lives, the Keeper's sculpted tar-lidded eye peers out, slides
## along the fissure after Wick, and casts a visible cold gaze beam down onto the floor. Stepping into its gaze turns
## the beam and iris warning rose and locks on — calling a Brood Wisp down. Once the Husk falls, the eye shrinks back
## into the rock fissure and vanishes completely (never leaving a blank box).
## Props: span [x0, x1] (world x it slides between), watch (enemy id).

const SLIDE_SPEED: float = 28.0
const ATLAS_PATH: String = "res://luxel/art/props/hollow.json"
const BEAM_FLOOR_Y: float = 122.0

var span: Vector2 = Vector2(96.0, 352.0)
var eye_x: float = 0.0          # world x of the iris
var _open: float = 0.0          # 0 shut .. 1 open
var _blink: float = 0.0
var _blink_cd: float = 3.2
var _closing: bool = false
var _lock_k: float = 0.0        # 0..1 gaze lock-on progress fed by LxHollowWave
var _layer: CanvasLayer = null
var _glow: Node2D = null
var _woke: bool = false
var _sheet: LxSpriteSheet = null


func setup(spec: Dictionary) -> void:
	super.setup(spec)
	kind = "hollow_eye"
	var sp: Array = props.get("span", [96, 352]) as Array
	span = Vector2(float(sp[0]), float(sp[1])) if sp.size() >= 2 else span
	eye_x = clampf(pos.x, span.x, span.y)
	z_index = -2
	_sheet = LxSpriteSheet.load_sheet(ATLAS_PATH)


func _ready() -> void:
	super._ready()
	_layer = CanvasLayer.new()
	_layer.layer = 6
	_layer.follow_viewport_enabled = true
	add_child(_layer)
	_glow = _Glow.new()
	_glow.set("eye", self)
	_glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_layer.add_child(_glow)


func get_draw_rect() -> Rect2:
	return Rect2(Vector2(span.x - pos.x - 24.0, -14.0), Vector2(span.y - span.x + 48.0, 140.0))


func is_watching() -> bool:
	return _open > 0.5 and not _closing


## Called by LxHollowWave each frame so the eye & floor beam telegraph lock-on cleanly.
func set_lock(k: float) -> void:
	_lock_k = clampf(k, 0.0, 1.0)


func _watched_alive() -> bool:
	var wid: String = str(props.get("watch", ""))
	if wid.is_empty() or region == null or not region.has_method("get_enemies"):
		return false
	for e: LxEnemyBrain in region.call("get_enemies") as Array[LxEnemyBrain]:
		if is_instance_valid(e) and e.enemy_id == wid and e.is_alive():
			return true
	return false


func tick(dt: float) -> void:
	super.tick(dt)
	var w: LxWick = Lx.player as LxWick if (Lx.player is LxWick and is_instance_valid(Lx.player)) else null
	if not _closing and _woke and not _watched_alive():
		_closing = true
		_lock_k = 0.0
	if not _woke and w != null and _watched_alive() and _clock > 0.2:
		_woke = true
		_emit_sfx("hollow_eye_slide")
	var target: float = 0.0 if (_closing or not _woke) else 1.0
	_open = move_toward(_open, target, dt * (0.85 if _closing else 1.8))
	if w != null and _woke and not _closing:
		eye_x = move_toward(eye_x, clampf(w.global_position.x, span.x, span.y), SLIDE_SPEED * dt)
	_blink_cd -= dt
	if _blink_cd <= 0.0:
		_blink = 0.14 if _lock_k <= 0.05 else 0.0
		_blink_cd = randf_range(3.0, 5.4)
	_blink = maxf(0.0, _blink - dt)
	queue_redraw()
	if _glow != null:
		_glow.queue_redraw()


func lid() -> float:
	return _open * (0.0 if _blink > 0.0 else 1.0)


func _c(n: String) -> Color:
	return LxPalette.color(n)


func _prop_rect(key: String, idx: int) -> Dictionary:
	if _sheet == null or _sheet.tex == null or not _sheet.props.has(key):
		return {}
	var pinfo: Dictionary = _sheet.props[key] as Dictionary
	var rects: Array = pinfo.get("rects", []) as Array
	if rects.is_empty():
		return {}
	var fi: int = clampi(idx, 0, rects.size() - 1)
	var r: Array = rects[fi] as Array
	var anc: Array = pinfo.get("anchor", [0, 0]) as Array
	return {"src": Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3])), "anchor": Vector2(float(anc[0]), float(anc[1]))}


## In-world draw (under the night): organic sculpted tar eyelids embedded in the north fissure + diegetic gaze cone
## swept across the floor below so the player immediately reads what the eye watches and why to dodge its beam.
func _draw() -> void:
	if _open <= 0.04:
		return # withdrawn cleanly into the painted rock fissure — zero leftover box!
	var lx: float = roundf(eye_x - pos.x)
	var o: float = lid()
	# 1. Diegetic floor searchlight gaze beam (stepped whole pixels, shifts sky -> wine/rose on lock-on)
	if o > 0.35:
		var beam_h: float = BEAM_FLOOR_Y - pos.y
		var lock: float = _lock_k
		var base_col: Color = _c("wine" if lock > 0.05 else "deep")
		var edge_col: Color = _c("rose" if lock > 0.05 else "sky")
		var alpha: float = (0.24 + 0.22 * lock) * o
		var edge_a: float = (0.48 + 0.36 * lock) * o
		# Stepped pixel rows forming a tapered searchlight shaft from eye down to the causeway floor
		for y_i: int in range(8, int(beam_h), 4):
			var u: float = float(y_i) / beam_h
			var hw: float = roundf(lerpf(5.0, 15.0 - 3.0 * lock, u))
			var fade: float = (1.0 - 0.35 * u)
			draw_rect(Rect2(Vector2(lx - hw, float(y_i)), Vector2(hw * 2.0, 4.0)), Color(base_col, alpha * fade))
			draw_rect(Rect2(Vector2(lx - hw, float(y_i)), Vector2(1.0, 4.0)), Color(edge_col, edge_a * fade))
			draw_rect(Rect2(Vector2(lx + hw - 1.0, float(y_i)), Vector2(1.0, 4.0)), Color(edge_col, edge_a * fade))
		# Stepped ground gaze-pool ellipse on the floor at BEAM_FLOOR_Y
		var gy: float = beam_h
		var rx: float = roundf(15.0 - 3.0 * lock)
		draw_rect(Rect2(Vector2(lx - rx, gy - 3.0), Vector2(rx * 2.0, 6.0)), Color(base_col, alpha * 1.15))
		draw_rect(Rect2(Vector2(lx - rx + 3.0, gy - 5.0), Vector2((rx - 3.0) * 2.0, 10.0)), Color(base_col, alpha * 0.9))
		# Crisp dotted outer ring on floor
		for i: int in 12:
			var ang: float = float(i) / 12.0 * TAU + _clock * (1.8 if lock > 0.05 else 0.5)
			var gp: Vector2 = Vector2(lx + cos(ang) * rx, gy + sin(ang) * 5.0).round()
			draw_rect(Rect2(gp, Vector2(2.0, 1.0)), Color(edge_col, edge_a))
	# 2. Sculpted organic tar eyelid socket peeking out of the fissure
	var sd: Dictionary = _prop_rect("eye_socket", int(_clock * 3.5) % 4)
	if not sd.is_empty():
		var ssrc: Rect2 = sd["src"] as Rect2
		var sanc: Vector2 = sd["anchor"] as Vector2
		var mod := Color(1.0, 1.0, 1.0, clampf(_open * 1.4, 0.0, 1.0))
		draw_texture_rect_region(_sheet.tex, Rect2(Vector2(lx, 0.0) - sanc, ssrc.size), ssrc, mod)


class _Glow extends Node2D:
	var eye: LxHollowEye = null

	func _draw() -> void:
		if eye == null or not is_instance_valid(eye):
			return
		var o: float = eye.lid()
		if o <= 0.08 or eye._sheet == null:
			return
		var c := Vector2(roundf(eye.eye_x), roundf(eye.pos.y))
		var locking: bool = eye._lock_k > 0.05
		var frame: int = (2 + int(eye._clock * 8.0) % 2) if locking else (int(eye._clock * 2.5) % 2)
		var id: Dictionary = eye._prop_rect("eye_iris", frame)
		if id.is_empty():
			return
		var isrc: Rect2 = id["src"] as Rect2
		var ianc: Vector2 = id["anchor"] as Vector2
		var mod := Color(1.0, 1.0, 1.0, clampf(o * 1.3, 0.0, 1.0))
		draw_texture_rect_region(eye._sheet.tex, Rect2(c - ianc, isrc.size), isrc, mod)
		# Tightening warning glint above the night when locking onto Wick
		if locking and eye._lock_k > 0.25:
			var r: float = roundf(lerpf(11.0, 3.0, eye._lock_k))
			var col: Color = LxPalette.color("cream" if eye._lock_k > 0.72 else "rose")
			for dx: float in [-r, r]:
				draw_rect(Rect2((c + Vector2(dx, 0.0)).round(), Vector2(2.0, 2.0)), col)
			for dy: float in [-roundf(r * 0.5), roundf(r * 0.5)]:
				draw_rect(Rect2((c + Vector2(0.0, dy)).round(), Vector2(2.0, 2.0)), col)
