class_name LxAirMist
extends Node2D
## Big screens D2 `-- air=1` (LxFxHi.air): the mist half of the air extra. One quad over the camera view (with room for
## a cutscene zoom-out) drawn in the world under the actors (z -7, beside LxAmbientAir's old mist strips, which hide
## while this is on), shaded by air_mist.gdshader at screen resolution: slow ground mist in outdoor places, thicker over
## voids, pits and water edges, none indoors except over voids. The night veil grades it like the floor, so it stays
## dim (DEMO_STANDARDS 6: no washed night). Flash Reduction halves it; screen shake off slows the drift.
## The indoor dust half lives in LxAmbientAir._draw_marks (fine dust in lamp pools).

const SHADER: Shader = preload("res://luxel/world/fx_hi/air_mist.gdshader")
const OUT_BASE_A: float = 0.21
const OUT_VOID_A: float = 0.40
const IN_VOID_A: float = 0.30
const HALF: Vector2 = Vector2(360.0, 220.0)
const VOIDS: Dictionary = {"void": 1.0, "pit": 1.0, "water": 0.45, "tide": 0.45}

static var _noise: Texture2D = null
var _mat: ShaderMaterial = null
var _time: float = 0.0
var _cam: Vector2 = Vector2.ZERO
var _rid: String = ""
var _has_void: bool = false
var _indoor: bool = false


static func noise() -> Texture2D:
	if _noise == null:
		var fnl := FastNoiseLite.new()
		fnl.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fnl.seed = 7331
		fnl.frequency = 0.035
		fnl.fractal_octaves = 3
		_noise = ImageTexture.create_from_image(fnl.get_seamless_image(128, 128))
	return _noise


func _ready() -> void:
	top_level = true
	z_as_relative = false
	z_index = -7
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("noise_tex", noise())
	material = _mat


## Builds the void mask for the room (once per room) and sets the levels.
func configure(region: Node, indoor: bool) -> void:
	_indoor = indoor
	var rid: String = str(region.get("current_region_id")) if region != null else ""
	if rid == _rid and rid != "":
		_apply_levels()
		return
	_rid = rid
	_has_void = false
	var grid_v: Variant = region.get("grid") if region != null else null
	var ts: float = float(region.get("tile_size")) if region != null and region.get("tile_size") != null else 16.0
	var rows: int = (grid_v as Array).size() if grid_v is Array else 0
	var cols: int = ((grid_v as Array)[0] as PackedStringArray).size() if rows > 0 else 0
	if rows == 0 or cols == 0:
		_mat.set_shader_parameter("void_mask", null)
		_apply_levels()
		return
	var raw := PackedFloat32Array()
	raw.resize(rows * cols)
	for y: int in range(rows):
		var row: PackedStringArray = (grid_v as Array)[y] as PackedStringArray
		for x: int in range(mini(cols, row.size())):
			raw[y * cols + x] = float(VOIDS.get(row[x], 0.0))
	var img := Image.create_empty(cols, rows, false, Image.FORMAT_L8)
	for y: int in range(rows): # a 3x3 soften so the mist spills a little onto the edge
		for x: int in range(cols):
			var s: float = 0.0
			var n: float = 0.0
			for oy: int in range(-1, 2):
				for ox: int in range(-1, 2):
					var xx: int = clampi(x + ox, 0, cols - 1)
					var yy: int = clampi(y + oy, 0, rows - 1)
					s += raw[yy * cols + xx] * (2.0 if ox == 0 and oy == 0 else 1.0)
					n += 2.0 if ox == 0 and oy == 0 else 1.0
			var v: float = s / n
			if v > 0.02:
				_has_void = true
			img.set_pixel(x, y, Color(v, v, v))
	_mat.set_shader_parameter("void_mask", ImageTexture.create_from_image(img))
	_mat.set_shader_parameter("map_px", Vector2(float(cols) * ts, float(rows) * ts))
	_apply_levels()


func _apply_levels() -> void:
	var k: float = LxFxHi.alpha_k()
	_mat.set_shader_parameter("base_a", (0.0 if _indoor else OUT_BASE_A) * k)
	_mat.set_shader_parameter("void_a", ((IN_VOID_A if _indoor else OUT_VOID_A) * k) if _has_void else 0.0)
	visible = not _indoor or _has_void


func tick(dt: float, cam_center: Vector2) -> void:
	_cam = cam_center
	_time += dt * LxFxHi.motion_k()
	_mat.set_shader_parameter("time", _time)
	_mat.set_shader_parameter("cam", _cam)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(_cam - HALF, HALF * 2.0), Color.WHITE)
