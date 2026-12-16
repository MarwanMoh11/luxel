extends RefCounted
## Wick's sprite in the Arcade, drawn from the main game's Wick sheet (luxel/art/wick/wick.json): idle or the hop
## walk by velocity, the shoot clip laid over them for a volley, and the run's beats (spawn, hurt, level-up, sell,
## death) staged from those frames with movement and tints. Also answers where his lantern glass is.

const SHEET := "res://luxel/art/wick/wick.json"
const MOVING := 10.0 ## px/s that counts as walking
const TOUCHDOWN := 5 ## the walk frame whose foot lands
const SPAWN_DROP := 24.0 ## px he falls in from
const SPAWN_SECS := 0.3
const HURT_FLASH := 0.08
const HURT_SECS := 0.3
const DEATH_FADE := 1.0
const DEFAULT_EMIT := Vector2(6.0, -8.0)
const PAL: Dictionary = LxPalette.PAL
const BEATS: Array[String] = ["spawn", "hurt", "levelup", "sell", "death"]

var tier := 0 ## lantern glow 0..2
var still := false ## true: frame 0, nothing moves (the start card)
var landed := false ## true for the one step a hop lands
var dir := "front"
var flip := false

var _tex: Texture2D
var _anims := {}
var _anchor := Vector2(22.0, 36.0)
var _frame_size := Vector2(44.0, 40.0)
var _loop := "idle"
var _loop_t := 0.0
var _beat := "" ## spawn / hurt / levelup / sell / death, "" for none
var _beat_t := 0.0
var _lift_t := -1.0 ## s into the shoot overlay, < 0 when none
var _held_frame := -1 ## death: the frame he stopped on


func _init() -> void:
	if not FileAccess.file_exists(SHEET):
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SHEET))
	_tex = load(SHEET.get_base_dir() + "/" + str(data.get("sheet", "wick.png"))) as Texture2D
	_anims = data.get("animations", {})
	var a: Array = data.get("anchor", [22, 36])
	_anchor = Vector2(a[0], a[1])
	var f: Array = data.get("frame", [44, 40])
	_frame_size = Vector2(f[0], f[1])


func reset() -> void:
	tier = 0
	still = false
	landed = false
	dir = "front"
	flip = false
	_loop = "idle"
	_loop_t = 0.0
	_beat = ""
	_beat_t = 0.0
	_lift_t = -1.0
	_held_frame = -1


## A beat the run asks for. Unknown names do nothing; a new beat replaces the last (death stays).
func play(beat: String) -> void:
	if not BEATS.has(beat) or _beat == "death":
		return
	match beat:
		"death":
			_held_frame = _frame_index(_clip_name(), _clip_time())
		"spawn":
			dir = "front"
			flip = false
	_beat = beat
	_beat_t = 0.0


## The lantern lifts for a volley: the shoot clip over the walk for its length.
func cast() -> void:
	if _beat != "death":
		_lift_t = 0.0


func step(tick: float, motion: Vector2) -> void:
	landed = false
	if still:
		return
	if _beat != "death" and motion.length() >= MOVING:
		if motion.y > 0.0 and absf(motion.y) > 1.2 * absf(motion.x):
			dir = "front"
		elif motion.y < 0.0 and absf(motion.y) > 1.2 * absf(motion.x):
			dir = "back"
		else:
			dir = "side"
			flip = motion.x < 0.0
	var want := "walk" if motion.length() >= MOVING and _beat != "death" else "idle"
	var before := _frame_index(_loop, _loop_t)
	if want != _loop:
		_loop = want
		_loop_t = 0.0
		before = -1
	else:
		_loop_t += tick
	if _loop == "walk" and _beat == "" and _lift_t < 0.0:
		var now := _frame_index("walk", _loop_t)
		landed = now == TOUCHDOWN and before != TOUCHDOWN
	if _beat != "":
		_beat_t += tick
		if _beat_t >= _beat_len(_beat) and _beat != "levelup" and _beat != "death":
			_beat = ""
	if _lift_t >= 0.0:
		_lift_t += tick
		if _lift_t >= _clip_len("shoot"):
			_lift_t = -1.0


## The lantern glass's offset from his feet this frame.
func emit() -> Vector2:
	var name := _clip_name()
	var d := _dir_data(name)
	var e: Array = d.get("emit", [])
	var i := _shown_frame(name)
	var v := DEFAULT_EMIT
	if i >= 0 and i < e.size() and e[i] is Array and (e[i] as Array).size() >= 2:
		v = Vector2(e[i][0], e[i][1])
	if flip and dir == "side":
		v.x = -v.x
	return v + _offset()


## True when the lantern is behind his body (seen from behind).
func lantern_behind() -> bool:
	return dir == "back"


func draw_shadow(canvas: CanvasItem, at: Vector2, mark: Color) -> void:
	var f := at.round()
	for r: Rect2 in [Rect2(-4, -2, 8, 1), Rect2(-6, -1, 12, 2), Rect2(-4, 1, 8, 1)]:
		canvas.draw_rect(Rect2(f + r.position, r.size), mark)


func draw(ci: CanvasItem, feet: Vector2) -> void:
	if _tex == null:
		return
	var name := _clip_name()
	var d := _dir_data(name)
	var rects: Array = d.get("rects", [])
	if rects.is_empty():
		return
	var i := clampi(_shown_frame(name), 0, rects.size() - 1)
	var r: Array = rects[i]
	var src := Rect2(r[0], r[1], r[2], r[3])
	var at := (feet + _offset()).round()
	var mirror := flip and dir == "side"
	ci.draw_set_transform(at, 0.0, Vector2(-1.0 if mirror else 1.0, 1.0))
	ci.draw_texture_rect_region(_tex, Rect2(-_anchor, src.size), src, _tint())
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_glow(ci, feet)


# ---- clips ---------------------------------------------------------------------------------------------------

## The clip on screen now: a beat's own clip, the shoot overlay, else the ground loop.
func _clip_name() -> String:
	if _beat == "spawn":
		return "zip"
	if _beat == "sell":
		return "throw"
	if _lift_t >= 0.0 and _beat != "death":
		return "shoot"
	return _loop


func _clip_time() -> float:
	match _clip_name():
		"zip", "throw":
			return _beat_t
		"shoot":
			return _lift_t
	return _loop_t


func _shown_frame(name: String) -> int:
	if still:
		return 0
	if _beat == "death" and _held_frame >= 0:
		return _held_frame
	return _frame_index(name, _clip_time())


func _dir_data(name: String) -> Dictionary:
	var a: Dictionary = _anims.get(name, _anims.get("idle", {}))
	var dirs: Dictionary = a.get("dirs", {})
	return dirs.get(dir, dirs.get("front", {}))


func _frame_index(name: String, t: float) -> int:
	var a: Dictionary = _anims.get(name, {})
	var lens: Array = _dir_data(name).get("ms", [])
	if lens.is_empty():
		return 0
	var total := 0.0
	for m in lens:
		total += float(m)
	var at := t * 1000.0
	at = fposmod(at, total) if bool(a.get("loop", false)) else minf(at, total - 0.001)
	var acc := 0.0
	for k in lens.size():
		acc += float(lens[k])
		if at < acc:
			return k
	return lens.size() - 1


func _clip_len(name: String) -> float:
	var total := 0.0
	for m in _dir_data(name).get("ms", []):
		total += float(m)
	return total / 1000.0


func _beat_len(name: String) -> float:
	match name:
		"spawn":
			return maxf(SPAWN_SECS, _clip_len("zip"))
		"sell":
			return _clip_len("throw")
		"hurt":
			return HURT_SECS
	return INF


# ---- staging -------------------------------------------------------------------------------------------------

## How far the beat lifts him off his feet.
func _offset() -> Vector2:
	var lift := 0.0
	if _beat == "spawn" and _beat_t < SPAWN_SECS:
		var u := _beat_t / SPAWN_SECS
		lift = SPAWN_DROP * (1.0 - u * u)
	return Vector2(0.0, -lift)


func _tint() -> Color:
	match _beat:
		"hurt":
			return Color(2.2, 2.1, 1.9) if _beat_t < HURT_FLASH else Color(1.0, 0.62, 0.55)
		"levelup":
			var k := 0.5 + 0.5 * sin(_beat_t * TAU * 4.0)
			return Color.WHITE.lerp(Color(1.3, 1.12, 0.72), k)
		"death":
			var u := clampf(_beat_t / DEATH_FADE, 0.0, 1.0)
			var c: Color = Color.WHITE.lerp(PAL["void"], u * 0.8)
			c.a = lerpf(1.0, 0.35, u)
			return c
	return Color.WHITE


## The lantern's glow round the glass: a gold ring from tier 1, a cream core too at tier 2.
func _draw_glow(ci: CanvasItem, feet: Vector2) -> void:
	if tier <= 0 or _beat == "death":
		return
	var c := (feet + emit()).round()
	for o: Vector2 in [Vector2(-3, 0), Vector2(3, 0), Vector2(0, -3), Vector2(0, 3), Vector2(-2, -2), Vector2(2, -2),
			Vector2(-2, 2), Vector2(2, 2)]:
		ci.draw_rect(Rect2(c + o, Vector2.ONE), PAL["gold"])
	if tier >= 2:
		ci.draw_rect(Rect2(c, Vector2.ONE), PAL["cream"])
