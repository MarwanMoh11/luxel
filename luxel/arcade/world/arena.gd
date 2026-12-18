extends Node2D
## The Arcade's arena for the OpenGame jam: an open island in Bell Isle's night, its ground painted by the Bell Isle
## painter and laid out by tools/arcade/arena_gen.py (arena_ground.png, arena.json: never edit those by hand).
## Children, bottom to top: Ground (the painted map), the view's under layers, Night (the night pass over the ground),
## Sort (props, lamps and every actor, y-sorted by their feet), Over, then the view's above layers.
## The walk grid: per CELL px square, LAND (on the island), BLOCK (walkers can't stand there), SHOT (shots stop).
## The lamps' state lives in arena_lamps.gd (run.lamps); this only draws their posts.

const DATA := "res://luxel/arcade/world/arena.json"
const GROUND := "res://luxel/arcade/world/arena_ground.png"
const NIGHT := preload("res://luxel/arcade/world/arena_night.gdshader")
const NIGHT_MUL := preload("res://luxel/arcade/world/arena_night_mul.gdshader")
const SHEETS := "res://luxel/art/props/"
const LAMP_SHEET := "island1_props"
const LAND := 1
const BLOCK := 2
const SHOT := 4
const MAX_LIGHTS := 24

var map_size := Vector2(1344, 960)
var spawn := Vector2(672, 536)
var cell := 4
var cols := 0
var rows := 0
var cells := PackedByteArray()
var lamp_points: Array[Vector2] = []
var night_material: ShaderMaterial ## the props' and lamps' material (the dim outside the pools)
var overlay_material: ShaderMaterial ## the Night node's: a multiply pass over the ground

var _sort: Node2D
var _night: Node2D
var _anim: Array[Sprite2D] = [] # props with more than one frame
var _anim_frames: Array[PackedInt32Array] = [] # per animated prop: [x, y, w, h, frames, ms per frame]
var _lamps: Array[Sprite2D] = []
var _lamp_lit: Array[bool] = []
var _sheet_data := {} # sheet -> props dictionary
var _lights := PackedVector4Array()
var _t := 0.0


## True if the arena's files are there (LxArcade.available()).
static func present() -> bool:
	return ResourceLoader.exists(GROUND) and FileAccess.file_exists(DATA)


func _ready() -> void:
	name = "Arena"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	map_size = Vector2(data["map_size"][0], data["map_size"][1])
	spawn = Vector2(data["spawn"][0], data["spawn"][1])
	cell = int(data["cell"])
	cols = int(data["cols"])
	rows = int(data["rows"])
	cells = Marshalls.base64_to_raw(str(data["cells"]))
	night_material = ShaderMaterial.new()
	night_material.shader = NIGHT
	overlay_material = ShaderMaterial.new()
	overlay_material.shader = NIGHT_MUL
	var ground := Sprite2D.new()
	ground.name = "Ground"
	ground.texture = LxHdArt.wrap(GROUND, load(GROUND) as Texture2D)
	ground.centered = false
	add_child(ground)
	_night = Node2D.new()
	_night.name = "Night"
	_night.material = overlay_material
	_night.draw.connect(_paint_night)
	add_child(_night)
	_sort = Node2D.new()
	_sort.name = "Sort"
	_sort.y_sort_enabled = true
	add_child(_sort)
	var over := Node2D.new()
	over.name = "Over"
	add_child(over)
	for p: Dictionary in data["props"]:
		_add_prop(str(p["sheet"]), str(p["name"]), Vector2(p["pos"][0], p["pos"][1]))
	for l: Dictionary in data["lamps"]:
		var at := Vector2(l["pos"][0], l["pos"][1])
		lamp_points.append(at)
		var lamp := _add_prop(LAMP_SHEET, "road_lamp_unlit", at)
		lamp.material = null # the posts read in the dark: they are where Wick goes
		_lamps.append(lamp)
		_lamp_lit.append(false)


## Every actor node (Wick's body, the swarm's bands, the foes) goes in Sort, y-sorted with the props by its feet.
func add_actor(node: Node2D) -> void:
	_sort.add_child(node)


## The Night node: the view moves it under its layers (it must stay above the shadows and under the actors).
func night_node() -> Node2D:
	return _night


## The grid bits at `p` (0 off the map).
func bits(p: Vector2) -> int:
	var x := floori(p.x / cell)
	var y := floori(p.y / cell)
	if x < 0 or y < 0 or x >= cols or y >= rows:
		return 0
	return cells[y * cols + x]


## Draws lamp `i` lit or dark.
func set_lamp(i: int, lit: bool) -> void:
	if i < 0 or i >= _lamps.size() or _lamp_lit[i] == lit:
		return
	_lamp_lit[i] = lit
	var name_id := "road_lamp" if lit else "road_lamp_unlit"
	_set_frame_data(_lamps[i], LAMP_SHEET, name_id)


## The light pools for the night this frame: x, y, radius, strength (at most MAX_LIGHTS, first ones kept).
func set_lights(lights: PackedVector4Array, view: Rect2) -> void:
	_lights.clear()
	var grown := view.grow(96.0)
	for l in lights:
		if _lights.size() >= MAX_LIGHTS:
			break
		if grown.has_point(Vector2(l.x, l.y)):
			_lights.append(l)
	var arr: Array[Vector4] = []
	for l in _lights:
		arr.append(l)
	while arr.size() < MAX_LIGHTS:
		arr.append(Vector4.ZERO)
	for m: ShaderMaterial in [night_material, overlay_material]:
		m.set_shader_parameter("lights", arr)
		m.set_shader_parameter("light_count", _lights.size())
	_night.queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	for k in _anim.size():
		var f := _anim_frames[k]
		var frame := int(_t * 1000.0 / maxf(float(f[5]), 1.0)) % maxi(f[4], 1)
		var r := Rect2(f[0] + frame * f[2], f[1], f[2], f[3])
		if _anim[k].region_rect != r:
			_anim[k].region_rect = r


func _paint_night() -> void:
	var cam := get_viewport().get_camera_2d()
	var r := Rect2(Vector2.ZERO, map_size)
	if cam != null:
		r = Rect2(cam.position - Vector2(8, 8), LxView.size() + Vector2(16, 16))
	_night.draw_rect(r, Color.WHITE)


func _sheet(sheet: String) -> Dictionary:
	if not _sheet_data.has(sheet):
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SHEETS + sheet + ".json"))
		var path := SHEETS + str(d["sheet"])
		d["tex"] = LxHdArt.wrap(path, load(path) as Texture2D)
		_sheet_data[sheet] = d
	return _sheet_data[sheet]


func _add_prop(sheet: String, prop: String, at: Vector2) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.texture = _sheet(sheet)["tex"]
	sp.region_enabled = true
	sp.centered = false
	sp.position = at
	sp.material = night_material
	_sort.add_child(sp)
	_set_frame_data(sp, sheet, prop)
	return sp


func _set_frame_data(sp: Sprite2D, sheet: String, prop: String) -> void:
	var p: Dictionary = _sheet(sheet)["props"][prop]
	var rect: Array = p["rects"][0]
	sp.region_rect = Rect2(rect[0], rect[1], rect[2], rect[3])
	sp.offset = -Vector2(p["anchor"][0], p["anchor"][1])
	var k := _anim.find(sp)
	if int(p["frames"]) > 1:
		var ms: float = float(p["ms"][0]) if p.has("ms") else 200.0
		var data := PackedInt32Array([int(rect[0]), int(rect[1]), int(rect[2]), int(rect[3]), int(p["frames"]), int(ms)])
		if k < 0:
			_anim.append(sp)
			_anim_frames.append(data)
		else:
			_anim_frames[k] = data
	elif k >= 0:
		_anim.remove_at(k)
		_anim_frames.remove_at(k)
