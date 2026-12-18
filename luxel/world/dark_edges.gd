class_name LxDarkEdges
extends Node2D
## D6 DARKEDGE (2026-12-06, Marwan's pick "Faint rim always", after blind round 4: "dark bodies and edges vanish
## outside Wick's light ... walkable rails and stairs, and Wick himself when the lantern leaves"). Two thin, dim lines
## of moonlight drawn above the night by LxFoeLights' overlay; nothing lifts the floor round them:
##  - Fall edges: every edge Wick can fall off (a walkable tile, rails, stairs and bridges included, next to a pit, the
##    void or a phantom tile) keeps a 1 px moon lip. It follows the PAINTED lip, not the tile grid (DEMO_STANDARDS:
##    edge FX follow the painted edge): along each such tile side, each pixel column is scanned from the floor out
##    over the drop and the lip sits on the strongest light-to-dark step of the ground art (the floor's top edge against
##    the cliff face or the sky); a column with no clear step keeps its neighbour's line. Water and tide are not falls
##    (their shores have their own foam). Built once per region and tile layout (a phantom tile appearing rebuilds it).
##  - Wick while he has no light of his own (his lantern thrown, hung, carried off, or not yet picked up): his own
##    frame's outer pixel in gold (his colour), the top whole, the sides broken (edge light, not an outline), blended
##    in over WICK_FADE s.
## Visual only. `on` = false switches both off (comparison captures).

const WALK: Dictionary = {"ground": true, "path": true, "bridge": true, "stairs": true, "rail": true, "carpet": true,
	"grate": true, "foliage": true}
const FALL: Dictionary = {"pit": true, "void": true, "phantom": true}
const LIP_COL: String = "sky"
const LIP_A: float = 0.30 # the lip's strength: a thin dim line, never a lit border (DARKFIX: 0.42 read as a pale bar on big screens)
const SCAN_IN: int = 20 # px scanned on the floor side of the tile boundary (a 3/4 cliff face sits there)
const SCAN_OUT: int = 6 # and over the drop
const JUMP_MAX: int = 3 # px a column's lip may stray from its tile side's median
const STEP_MIN: float = 0.07 # the least luminance drop (0..1, two-pixel means) that counts as the painted lip
const DROP_MAX: float = 0.30 # DARKFIX: the drop side of a lip is dark (cliff face, sky); a step down onto mid-tone paving
                             # or grass (mortar, a kerb) is not the lip: those drew pale lines across lit paving
const WICK_COL: String = "gold"
const WICK_A: float = 0.62
const WICK_FADE: float = 0.25
const REBUILD_S: float = 0.5 # how often the tile layout is compared (phantom tiles, set_tiles)

static var on: bool = true
static var _cache: Dictionary = {} # "island:region|grid hash" -> {"tex": ImageTexture, "at": Vector2, "lips": int}
static var last_build_ms: float = 0.0 # the last region's build time (tests and perf notes read it)
const CACHE_MAX: int = 12

var lips: int = 0 # lip pixels in the current region (tests read it)
var wick_a: float = 0.0 # Wick's edge strength drawn this frame (tests read it)
var _wick_k: float = 0.0 # 0..1: how far his no-light look has blended in
var _key: String = ""
var _tex: ImageTexture = null
var _at: Vector2 = Vector2.ZERO
var _check_t: float = 0.0
var _wick_node: Node2D = null
var _wick_rec: Array = []
var _wick_hx: Transform2D = Transform2D.IDENTITY


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## Made by LxFoeLights on its overlay (the lips under the foes' rims, Wick's edge over them).
func setup_wick(mat_shader: Shader, layer: CanvasLayer) -> void:
	var m := ShaderMaterial.new()
	m.shader = mat_shader
	m.set_shader_parameter("c_faint", LxPalette.PAL[WICK_COL] as Color)
	m.set_shader_parameter("c_edge", LxPalette.PAL[WICK_COL] as Color)
	m.set_shader_parameter("c_rim", LxPalette.PAL[WICK_COL] as Color)
	m.set_shader_parameter("c_top", LxPalette.PAL[WICK_COL] as Color)
	_wick_node = Node2D.new()
	_wick_node.name = "WickEdge"
	_wick_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_wick_node.material = m
	_wick_node.draw.connect(_draw_wick)
	layer.add_child(_wick_node)


func tick(region: LxRegionLoader, night: bool, away_k: float, dt: float) -> void:
	var live: bool = on and night and region != null and is_instance_valid(region)
	visible = live and _tex != null
	_tick_wick(live, dt)
	if not live:
		return
	_check_t -= dt
	if _check_t > 0.0 and not _key.is_empty():
		return
	_check_t = REBUILD_S
	var k: String = "%s:%s|%d" % [str(region.get("current_island_id")), str(region.get("current_region_id")), region.grid.hash()]
	if k == _key:
		return
	_key = k
	if not _cache.has(k):
		if _cache.size() >= CACHE_MAX:
			_cache.clear()
		var t0: int = Time.get_ticks_usec()
		_cache[k] = _build(region)
		last_build_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	var c: Dictionary = _cache[k] as Dictionary
	_tex = c.get("tex") as ImageTexture
	_at = c.get("at", Vector2.ZERO) as Vector2
	lips = int(c.get("lips", 0))
	visible = _tex != null
	queue_redraw()


func _draw() -> void:
	if _tex != null:
		draw_texture(_tex, _at, Color(1.0, 1.0, 1.0, LIP_A))


## The lip image for a region: 1 px moon pixels on the painted lip of every walkable-to-fall tile side.
static func _build(region: LxRegionLoader) -> Dictionary:
	var ts: int = region.tile_size
	var w: int = region.width
	var h: int = region.height
	if ts <= 0 or w <= 0 or h <= 0:
		return {}
	var segs: Array[Vector4i] = [] # tx, ty, dx, dy (the fall side)
	for ty: int in range(h):
		var row: PackedStringArray = region.grid[ty]
		for tx: int in range(w):
			if not WALK.has(row[tx]):
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = tx + d.x
				var ny: int = ty + d.y
				var nt: String = "void" if (nx < 0 or ny < 0 or nx >= w or ny >= h) else (region.grid[ny] as PackedStringArray)[nx]
				if FALL.has(nt) and (d.x == 0 or _side_runs(region, tx, ty, d.x)):
					segs.append(Vector4i(tx, ty, d.x, d.y))
	if segs.is_empty():
		return {"tex": null, "lips": 0}
	var png: String = "res://luxel/art/islands/%s/%s_ground.png" % [str(region.get("current_island_id")), str(region.get("current_region_id"))]
	var ground: Image = LxPaintedShore._load_image(png)
	var out := Image.create(w * ts, h * ts, false, Image.FORMAT_RGBA8)
	var col: Color = LxPalette.PAL[LIP_COL] as Color
	var n: int = 0
	for s: Vector4i in segs:
		n += _lip(out, ground, s, ts, col)
	var used: Rect2i = out.get_used_rect() # only the part with lips is kept
	if n <= 0 or used.size.x <= 0:
		return {"tex": null, "lips": 0}
	return {"tex": ImageTexture.create_from_image(out.get_region(used)), "at": Vector2(used.position), "lips": n}


## A left or right fall side is a real edge (a stair's or a bridge's side) only where it runs on for 2+ tiles; a single
## tile's side is the grid stepping round a painted curve (the lip there is the top or bottom side's).
static func _side_runs(region: LxRegionLoader, tx: int, ty: int, dx: int) -> bool:
	for dy: int in [-1, 1]:
		var y: int = ty + dy
		if y < 0 or y >= region.height:
			continue
		var row: PackedStringArray = region.grid[y]
		var nx: int = tx + dx
		if WALK.has(row[tx]) and (nx < 0 or nx >= region.width or FALL.has(row[nx])):
			return true
	return false


## One tile side's lip: for each of its ts pixel columns (rows, on a left or right side), the offset of the strongest
## light-to-dark step from the floor out over the drop; neighbouring columns joined so the line never breaks.
static func _lip(out: Image, ground: Image, s: Vector4i, ts: int, col: Color) -> int:
	var v := Vector2i(s.z, s.w) # towards the drop
	var along := Vector2i(absi(s.w), absi(s.z)) # along the side
	# the first floor pixel row/column touching the boundary, at the side's start
	var base := Vector2i(s.x * ts, s.y * ts)
	if v.x > 0:
		base.x += ts - 1
	if v.y > 0:
		base.y += ts - 1
	var offs := PackedInt32Array()
	offs.resize(ts)
	var gw: int = ground.get_width() if ground != null else 0
	var gh: int = ground.get_height() if ground != null else 0
	for i: int in range(ts):
		var p0: Vector2i = base + along * i
		var best_t: int = -1000
		var best_d: float = STEP_MIN
		if ground != null:
			var lum := PackedFloat32Array()
			lum.resize(SCAN_IN + SCAN_OUT + 1)
			for j: int in range(lum.size()):
				var q: Vector2i = p0 + v * (j - SCAN_IN)
				if q.x < 0 or q.y < 0 or q.x >= gw or q.y >= gh:
					lum[j] = 0.0
					continue
				var c: Color = ground.get_pixelv(q)
				lum[j] = (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) * c.a
			for j: int in range(1, lum.size() - 3):
				var lo_side: float = (lum[j + 2] + lum[j + 3]) * 0.5
				var dd: float = (lum[j - 1] + lum[j]) * 0.5 - lo_side
				if dd > best_d and lo_side <= DROP_MAX:
					best_d = dd
					best_t = j - SCAN_IN
		offs[i] = best_t if best_t > -1000 else 1000
	# the side's lip is one painted edge: columns more than JUMP_MAX px off the side's median (a vine, a speck, a flower
	# in the grass), or with no clear step, sit on the median
	var found: Array[int] = []
	for i: int in range(ts):
		if offs[i] != 1000:
			found.append(offs[i])
	if found.size() * 2 < ts:
		return 0 # no painted lip along most of this side (the grid steps where the painting curves): nothing drawn
	found.sort()
	var med: int = found[found.size() / 2]
	for i: int in range(ts):
		if offs[i] == 1000 or absi(offs[i] - med) > JUMP_MAX:
			offs[i] = med
	var smooth := PackedInt32Array(offs)
	for i: int in range(ts): # a 3-wide median: a speck in the grass never kinks the line
		var a: int = offs[maxi(0, i - 1)]
		var b: int = offs[i]
		var c2: int = offs[mini(ts - 1, i + 1)]
		smooth[i] = maxi(mini(a, b), mini(maxi(a, b), c2))
	var n: int = 0
	for i: int in range(ts):
		var t0: int = smooth[i]
		var t1: int = smooth[mini(ts - 1, i + 1)]
		var lo: int = t0
		var hi: int = t0
		if absi(t1 - t0) >= 2: # a jump of 2+ px gets a joining run, so the line never breaks
			lo = mini(t0, t1 + signi(t0 - t1))
			hi = maxi(t0, t1 + signi(t0 - t1))
		for t: int in range(lo, hi + 1):
			var q: Vector2i = base + along * i + v * t
			if q.x >= 0 and q.y >= 0 and q.x < out.get_width() and q.y < out.get_height() and out.get_pixelv(q).a < 0.5:
				out.set_pixelv(q, col)
				n += 1
	return n


func _tick_wick(live: bool, dt: float) -> void:
	if _wick_node == null:
		return
	var prev: float = wick_a
	wick_a = 0.0
	_wick_rec = []
	var w: LxWick = Lx.player as LxWick if (Lx.player != null and is_instance_valid(Lx.player)) else null
	var dark: bool = live and w != null and (not w.has_lantern() or w.lantern == null or not is_instance_valid(w.lantern) or w.lantern.is_out())
	_wick_k = move_toward(_wick_k, 1.0 if dark else 0.0, dt / WICK_FADE)
	var away_k: float = _wick_k
	if w != null and w.is_inside_tree() and w.is_visible_in_tree():
		if not w.has_meta(&"lx_rec_draws"):
			w.set_meta(&"lx_rec_draws", [])
			w.queue_redraw()
		elif away_k > 0.01:
			var rec: Array = w.get_meta(&"lx_rec_draws") as Array
			# Wick redraws once per physics tick; at 120 Hz (or with SMOOTH MOTION) a process frame often has no new
			# draw yet, and a one-frame window blinked his edge on and off (Marwan, 2026-12-18). His last frame stays valid.
			var fresh: bool = Engine.get_process_frames() - int(w.get_meta(&"lx_rec_frame", -99)) <= 8
			if fresh and not rec.is_empty():
				_wick_rec = rec[rec.size() - 1] as Array # his body: the last frame he drew (after any dash ghosts)
				_wick_hx = w.get_global_transform()
				wick_a = WICK_A * away_k
	if wick_a > 0.0 or prev > 0.0:
		_wick_node.queue_redraw()


func _draw_wick() -> void:
	if wick_a <= 0.0 or _wick_rec.size() < 5 or not (_wick_rec[0] is Texture2D):
		return
	var tex: Texture2D = _wick_rec[0] as Texture2D
	var dst: Rect2 = _wick_rec[1] as Rect2
	var src: Rect2 = _wick_rec[2] as Rect2
	var used: Rect2 = LxSpriteSheet.used_src(tex, src)
	if used.size.y <= 0.0:
		return
	var feet: float = clampf(-dst.position.y, 0.0, src.size.y) # nothing below his feet (a baked shadow is not him)
	var bot: float = minf(used.end.y, feet)
	if bot <= used.position.y:
		return
	var hx: Transform2D = (Lx.player as Node2D).get_global_transform() if (LxInterpDraw.on() and is_instance_valid(Lx.player) and Lx.player is Node2D) else _wick_hx # A2: drawn Wick
	_wick_node.draw_set_transform_matrix(hx * Transform2D(0.0, _wick_rec[4] as Vector2, 0.0, _wick_rec[3] as Vector2))
	var y0: float = used.position.y
	_wick_node.draw_texture_rect_region(tex, Rect2(dst.position + Vector2(0.0, y0), Vector2(dst.size.x, bot - y0)),
		Rect2(src.position + Vector2(0.0, y0), Vector2(src.size.x, bot - y0)), Color(0.33, 1.0, 0.0, wick_a))
	_wick_node.draw_set_transform_matrix(Transform2D.IDENTITY)
