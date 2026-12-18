extends RefCounted
## The lantern's light effects in the Arcade. The weapons own their shots and their logic; they call in here for
## looks: the flare before a volley, the smear as it leaves the glass, motes behind shots, impacts, bell chimes,
## firefly trails and stings, the heal glow. One-shot effects live in six layers under and over Wick, and the flying
## shots are drawn from the same atlas (luxel/arcade/art/light.png, drawn by tools/arcade/light_gen.py).

const GROUND := 0
const MOON := 1
const TRAIL := 2
const UNDER_HERO := 3
const OVER_HERO := 4
const OVER := 5

const ATLAS := "res://luxel/arcade/art/light.png"
const TABLE := "res://luxel/arcade/art/light.json"
const LAYERS := 6
const LAYER_CAP := 360
const LEAD := 0.11 ## s the flare shows before a volley leaves
const TRAIL_GAP := 3.0 ## px between motes behind a shot
const NEAR := 16.0 ## px from its start where a shot still counts as leaving the lantern
const TRAIL_KEYS: Array[String] = ["gold", "star", "rose", "lime", "sky", "coral", "blue"]
const SHARD_KEYS: Array[String] = ["rose", "lime", "sky", "coral", "blue"]
enum Anchor { FREE, LANTERN, FEET }


## One sheet in the atlas: `size` per frame, `origin` inside a frame, frames left to right, rows top to bottom.
class LightSheet extends RefCounted:
	var tex: Texture2D = null
	var size := Vector2.ZERO
	var origin := Vector2.ZERO
	var total := 0.0 ## ms of one play
	var loop := false
	var last := 0
	var ends := PackedFloat32Array() ## cumulative ms at the end of each frame
	var rows := 1
	var dirs := false ## rows are 16 headings

	## The frame showing `ms` into the sheet.
	func frame(ms: float) -> int:
		if total <= 0.0:
			return 0
		var t := fposmod(ms, total) if loop else clampf(ms, 0.0, total)
		for i in ends.size():
			if t < ends[i]:
				return i
		return last


var run ## arcade_run.gd
var sheets := {} ## name -> LightSheet
var orbits := {} ## "1".."6" -> per fly 24 ticks of {dx, dy, behind, frame}

var _fx: Array = [] ## per layer: Array of one-shots [sheet, row, pos, anchor, age_ms]


func setup(owner_run) -> void:
	run = owner_run
	_read_table()
	reset()


func reset() -> void:
	_fx.clear()
	for i in LAYERS:
		_fx.append([])


func _read_table() -> void:
	if not sheets.is_empty() or not FileAccess.file_exists(TABLE):
		return
	var atlas := LxHdArt.wrap(ATLAS, load(ATLAS) as Texture2D)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	var table: Dictionary = data.get("sheets", {})
	for name: String in table:
		var e: Dictionary = table[name]
		var s := LightSheet.new()
		s.size = Vector2(e["frame_size"][0], e["frame_size"][1])
		s.origin = Vector2(e["origin"][0], e["origin"][1])
		s.loop = bool(e["loop"])
		s.rows = int(e["rows"])
		s.dirs = bool(e.get("dirs", false))
		var frames := int(e["frames"])
		var at := 0.0
		for ms in e["ms"]:
			at += float(ms)
			s.ends.append(at)
		s.total = at
		s.last = frames - 1
		var sub := AtlasTexture.new()
		sub.atlas = atlas
		sub.region = Rect2(float(e["x"]), float(e["y"]), s.size.x * frames, s.size.y * s.rows)
		s.tex = sub
		sheets[name] = s
	orbits = (data.get("fireflies", {}) as Dictionary).get("orbits", {})


## 0, 1 or 2: how strong the build is (weapons, evolutions counting double).
func glow_tier() -> int:
	if run == null or run.build == null:
		return 0
	var owned: int = run.build.weapons.size() + 2 * run.build.evolved.size()
	return 0 if owned <= 1 else (1 if owned < 5 else 2)


func lead() -> float:
	return LEAD


## The tell before a volley: a spark swelling in the glass.
func wind_up() -> void:
	_add(OVER_HERO, "flare", 0, Vector2.ZERO, Anchor.LANTERN)


## A volley left the lantern toward `aim` (radians) with `n` shots.
func volley(toward: float, count: int) -> void:
	_add(UNDER_HERO, "smear", heading_row(Vector2.from_angle(toward)), Vector2.ZERO, Anchor.LANTERN)
	if count >= 2:
		_add(UNDER_HERO, "prism_glint", 0, Vector2.ZERO, Anchor.LANTERN)


## Ages `shot` by `ms` and lays a mote every TRAIL_GAP px it has flown since its last one.
func track(shot, elapsed_ms: float) -> void:
	shot.age = float(shot.age) + elapsed_ms
	var flown: float = (shot.pos as Vector2).distance_to(shot.origin)
	if flown < float(shot.trail_at):
		return
	var look := str(shot.look)
	var name := "trail_needle" if look.begins_with("needle") else "trail_t0"
	var row := maxi(TRAIL_KEYS.find(str(shot.key)), 0)
	var dir: Vector2 = (shot.pos - shot.origin) / maxf(flown, 0.001)
	var guard := 0
	while flown >= float(shot.trail_at) and guard < 32:
		_add(TRAIL, name, row, shot.origin + dir * float(shot.trail_at), Anchor.FREE)
		shot.trail_at = float(shot.trail_at) + TRAIL_GAP
		guard += 1
	if flown >= float(shot.trail_at):
		shot.trail_at = flown + TRAIL_GAP


func hit(where: Vector2, went_through: bool) -> void:
	_add(OVER, "impact", 0, where, Anchor.FREE)
	if went_through:
		_add(OVER, "twinkle", 0, where, Anchor.FREE)


func chime(where: Vector2, size_tier: int) -> void:
	_add(OVER, "chime", clampi(size_tier - 1, 0, 2), where, Anchor.FREE)


func fly_trail(where: Vector2) -> void:
	_add(OVER, "fly_trail", 0, where, Anchor.FREE)


func sting_hit(where: Vector2) -> void:
	_add(OVER, "sting", 0, where, Anchor.FREE)


func overlay(sheet_name: String, where: Vector2) -> void:
	_add(OVER, sheet_name, 0, where, Anchor.FREE)


func heal() -> void:
	_add(GROUND, "heal", 0, Vector2.ZERO, Anchor.FEET)


func step(tick: float) -> void:
	var ms := tick * 1000.0
	for layer: Array in _fx:
		var i := 0
		while i < layer.size():
			var e: Array = layer[i]
			e[4] = float(e[4]) + ms
			if float(e[4]) >= (sheets[e[0]] as LightSheet).total:
				layer.remove_at(i)
			else:
				i += 1


## Draws layer `layer`'s one-shots; `feet` and `emit` (the glass offset) place the ones that follow Wick.
func draw_layer(canvas: CanvasItem, which: int, at_feet: Vector2, glass: Vector2) -> void:
	if which < 0 or which >= _fx.size():
		return
	for e: Array in _fx[which]:
		var s: LightSheet = sheets[e[0]]
		var at: Vector2 = e[2]
		match int(e[3]):
			Anchor.LANTERN:
				at = at_feet + glass
			Anchor.FEET:
				at = at_feet
		_blit(canvas, s, int(e[1]), s.frame(float(e[4])), at)


## The flying shots of `bullets`: only those still by the lantern when `near`, the rest otherwise.
func draw_shots(canvas: CanvasItem, shots: Array, by_lantern: bool) -> void:
	for b in shots:
		var close: bool = (b.pos as Vector2).distance_squared_to(b.origin) < NEAR * NEAR
		if close != by_lantern:
			continue
		var s: LightSheet = sheets.get(str(b.look))
		if s == null:
			continue
		var row := 0
		if s.dirs:
			row = heading_row(b.vel)
		elif str(b.look) == "shard":
			row = maxi(SHARD_KEYS.find(str(b.key)), 0)
		var fr := (int(b.start) + int(float(b.age) / 60.0)) % (s.last + 1)
		_blit(canvas, s, mini(row, s.rows - 1), fr, b.pos)


func draw_flies(canvas: CanvasItem, at_feet: Vector2, far_side: bool) -> void:
	if run != null and run.build != null:
		run.build.draw_flies(canvas, at_feet, far_side)


## Which of 16 headings `v` points along: 0 = east, counting clockwise on screen.
static func heading_row(v: Vector2) -> int:
	if v == Vector2.ZERO:
		return 0
	return posmod(roundi(v.angle() / (TAU / 16.0)), 16)


func _add(layer: int, sheet: String, row: int, pos: Vector2, anchor: int) -> void:
	if not sheets.has(sheet):
		return
	var list: Array = _fx[layer]
	if list.size() >= LAYER_CAP:
		list.remove_at(0)
	list.append([sheet, row, pos.round(), anchor, 0.0])


func _blit(ci: CanvasItem, s: LightSheet, row: int, fr: int, at: Vector2) -> void:
	var src := Rect2(fr * s.size.x, row * s.size.y, s.size.x, s.size.y)
	ci.draw_texture_rect_region(s.tex, Rect2(at.round() - s.origin, s.size), src)
