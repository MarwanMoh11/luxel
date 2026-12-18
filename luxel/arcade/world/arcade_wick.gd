extends RefCounted
## The player's sprite in the Arcade, drawn from the main game's Wick sheet (luxel/art/wick/wick.json) or another
## character's (set_look, from characters.gd look()): idle or the walk by velocity, the shoot clip laid over them for
## a volley, and the run's beats (spawn, hurt, level-up, sell, death) staged from those frames with movement and tints.
## A sheet without Wick's clips maps them onto its own (`idle`, `walk`, `spent` names, clip speeds). Also answers where
## the lantern glass (the light's source) is.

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
var alt := false ## the look's `spent` clip replaces idle and walk (the doorman's folded umbrella)
var look_sheet := SHEET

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
var _look := {} ## characters.gd look(): sheet, idle, walk, spent, walk_speed, idle_speed, emit
var _emit_default := DEFAULT_EMIT
static var _cache := {} # sheet path -> [texture, animations, anchor, frame size]


func _init() -> void:
	set_look({"sheet": SHEET})


## Wears another sheet (`look` from characters.gd); the same look again changes nothing.
func set_look(look: Dictionary) -> void:
	var path := str(look.get("sheet", SHEET))
	if not FileAccess.file_exists(path):
		path = SHEET
	if path == look_sheet and _tex != null and look == _look:
		return
	if not _cache.has(path):
		if not FileAccess.file_exists(path):
			return
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		var png := path.get_base_dir() + "/" + str(data.get("sheet", path.get_file().get_basename() + ".png"))
		var tex := load(png) as Texture2D
		var a: Array = data.get("anchor", [22, 36])
		var f: Array = data.get("frame", [44, 40])
		_cache[path] = [tex, data.get("animations", {}), Vector2(a[0], a[1]), Vector2(f[0], f[1])]
	var c: Array = _cache[path]
	_tex = LxHdArt.wrap((c[0] as Texture2D).resource_path, c[0]) if LxView.look else c[0]
	_anims = c[1]
	_anchor = c[2]
	_frame_size = c[3]
	look_sheet = path
	_look = look.duplicate()
	var e: Array = look.get("emit", [])
	_emit_default = Vector2(e[0], e[1]) if e.size() >= 2 else DEFAULT_EMIT


func reset() -> void:
	tier = 0
	still = false
	landed = false
	dir = "front"
	flip = false
	alt = false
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
	var v := _emit_default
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


## The frame's anchor (its feet) in the look's sheet.
func feet_anchor() -> Vector2:
	return _anchor


## The look's first idle frame from the front, as an Image (the character picker's silhouette); null without one.
func frame_image() -> Image:
	if _tex == null:
		return null
	var keep := dir
	dir = "front"
	var rects: Array = _dir_data("idle").get("rects", [])
	dir = keep
	if rects.is_empty():
		return null
	var r: Array = rects[0]
	var img := LxHdArt.image_1x(_tex)
	if img == null:
		return null
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img.get_region(Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])))



## A dark copy of the shown frame at `feet` facing `d` (the shadow echo), fading as `u` goes 0 -> 1.
func draw_echo(ci: CanvasItem, feet: Vector2, d: String, mirror_left: bool, u: float) -> void:
	if _tex == null:
		return
	var keep_dir := dir
	var keep_flip := flip
	dir = d
	flip = mirror_left
	var rects: Array = _dir_data(_loop).get("rects", [])
	if not rects.is_empty():
		var r: Array = rects[clampi(_frame_index(_loop, _loop_t), 0, rects.size() - 1)]
		var src := Rect2(r[0], r[1], r[2], r[3])
		var mirror := flip and dir == "side"
		var tint: Color = PAL["deep"]
		tint.a = lerpf(0.85, 0.0, u)
		ci.draw_set_transform(feet.round(), 0.0, Vector2(-1.0 if mirror else 1.0, 1.0))
		ci.draw_texture_rect_region(_tex, Rect2(-_anchor, src.size), src, tint)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	dir = keep_dir
	flip = keep_flip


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


## Wick's clip name -> the sheet's own (a look may name its idle, walk and spent clips; missing clips fall back to
## the walk or idle).
func _real(name: String) -> String:
	var n := name
	if alt and (name == "idle" or name == "walk") and _look.has("spent"):
		n = str(_look["spent"])
	elif _look.has(name):
		n = str(_look[name])
	if _anims.has(n):
		return n
	for alt_name: String in [str(_look.get("walk", "walk")) if name == "shoot" else "", str(_look.get("idle", "idle")),
			"idle", "routine"]:
		if alt_name != "" and _anims.has(alt_name):
			return alt_name
	return n


## How fast a clip plays on this look (walk_speed / idle_speed).
func _speed(name: String) -> float:
	match name:
		"walk":
			return float(_look.get("walk_speed", 1.0))
		"idle":
			return float(_look.get("idle_speed", 1.0))
	return 1.0


func _dir_data(name: String) -> Dictionary:
	var a: Dictionary = _anims.get(_real(name), _anims.get("idle", {}))
	var dirs: Dictionary = a.get("dirs", {})
	return dirs.get(dir, dirs.get("front", {}))


func _frame_index(name: String, t: float) -> int:
	var a: Dictionary = _anims.get(_real(name), {})
	var lens: Array = _dir_data(name).get("ms", [])
	if lens.is_empty():
		return 0
	var total := 0.0
	for m in lens:
		total += float(m)
	var at := t * 1000.0 * _speed(name)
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
	return total / 1000.0 / _speed(name)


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
