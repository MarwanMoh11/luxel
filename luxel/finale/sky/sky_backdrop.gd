extends Node2D
## The sky under the finale's last fight (world space, under everything). Bell Isle floats in the night below (its
## own painted ground, quartered: tools/finale/sky_art.py), stars beyond it, two drifting layers of cloud, chunks of
## the Hollow's floor torn loose and drifting at several depths, and the bank of cloud that is the arena's edge.
## Parallax: a far thing at depth p sits at cam + (anchor - cam) * p, so it slides less than the fight above it.
## `rise` (0..1) streams the clouds past while the fight climbs (skyfall); `dawn` (0..1) warms everything; `lit`
## points on the island below catch as the lights he ate come home.

const CLOUDS := preload("res://luxel/finale/sky/art/clouds.png")
const NIGHT_TEX: String = "res://luxel/finale/sky/art/bell_isle_far_night.png"
const DAWN_TEX: String = "res://luxel/finale/sky/art/bell_isle_far_dawn.png"
const ISLAND_P: float = 0.32
const CLOUD_FAR_P: float = 0.55
const CLOUD_NEAR_P: float = 0.82

var fin: Node = null
var rise_v: float = 0.0       # cloud stream speed (px/s) during the climb
var dawn: float = 0.0
var lit: Array[Vector2] = []  # island-local points already lit (0..320, 0..180)
var chunks: Array[Dictionary] = []
var floor_tex: Texture2D = null
var cells: Array[Dictionary] = [] # skyfall: the room's floor cut into tiles: {src, at, t0 (fall start, -1 = still), vy, dy}
var cell_t: float = 0.0
var bank_on: bool = false
var night_tint: Color = Color(0.62, 0.62, 0.8)
var _night: Texture2D = null
var _day: Texture2D = null
var _clock: float = 0.0
var clearing := 0.0
var clash_push := 0.0 # BEAM2: the clash's blast pushes the clouds and the floating chunks out left and right
var _scroll: float = 0.0
var _clouds_far: Array[Vector4] = []  # x, y, w, seed (island space)
var _clouds_near: Array[Vector4] = []


func _ready() -> void:
	_night = LxHdArt.wrap(NIGHT_TEX, load(NIGHT_TEX) as Texture2D) # the wide look's 2x twins (off: as loaded)
	_day = LxHdArt.wrap(DAWN_TEX, load(DAWN_TEX) as Texture2D)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for i: int in 14:
		_clouds_far.append(Vector4(rng.randf_range(-260.0, 260.0), rng.randf_range(-170.0, 170.0), rng.randf_range(40.0, 90.0), float(i)))
	for i: int in 10:
		_clouds_near.append(Vector4(rng.randf_range(-260.0, 260.0), rng.randf_range(-170.0, 170.0), rng.randf_range(50.0, 110.0), float(i + 20)))


## Floor pieces of the room for the drifting rubble (taken before the room is hidden).
func take_floor(tex: Texture2D, rect: Rect2, n: int, depth_lo: float, depth_hi: float) -> void:
	floor_tex = tex
	var rng := RandomNumberGenerator.new()
	rng.seed = 909 + chunks.size()
	for i: int in n:
		var w: float = float(rng.randi_range(2, 4) * 8)
		var h: float = float(rng.randi_range(2, 3) * 6)
		var src := Rect2(Vector2(rng.randf_range(rect.position.x, rect.end.x - w), rng.randf_range(rect.position.y, rect.end.y - h)).round(), Vector2(w, h))
		var d: float = rng.randf_range(depth_lo, depth_hi)
		var at := Vector2(rng.randf_range(rect.position.x - 140.0, rect.end.x + 140.0), rng.randf_range(rect.position.y - 90.0, rect.end.y + 90.0))
		chunks.append({"src": src, "at": at, "d": d, "bob": rng.randf() * TAU, "vx": rng.randf_range(-3.0, 3.0), "vy": rng.randf_range(-2.0, 2.0)})


func _process(dt: float) -> void:
	if not visible or get_tree().paused:
		return
	_clock += dt
	if fin.stage in ["burst", "dawn"]:
		clearing = minf(1.0, clearing + dt / 4.0)
	_scroll += rise_v * dt
	for c: Dictionary in chunks:
		c["at"] = (c["at"] as Vector2) + Vector2(float(c["vx"]), float(c["vy"])) * dt


func _cam() -> Vector2:
	return Lx.camera.global_position if (Lx.camera != null and is_instance_valid(Lx.camera)) else global_position


func _anchor() -> Vector2:
	var fr: Rect2 = fin.get("floor_rect") as Rect2 if fin != null else Rect2(0, 0, 320, 180)
	return fr.get_center()


func _par(anchor: Vector2, p: float) -> Vector2:
	var cam: Vector2 = _cam()
	return (cam + (anchor - cam) * p).round()


static func c(key: String, a: float = 1.0) -> Color:
	var col: Color = LxPalette.color(key)
	col.a = a
	return col


## The cloud atlas, or its 2x twin with the wide look (LxHdArt caches it).
static func _cloud_tex() -> Texture2D:
	return LxHdArt.wrap(CLOUDS.resource_path, CLOUDS)


func island_origin() -> Vector2:
	return _par(_anchor() + Vector2(0.0, 30.0), ISLAND_P) - _night.get_size() * 0.5


func _draw() -> void:
	var cam: Vector2 = _cam()
	var view := Rect2(cam - Vector2(330.0, 200.0), Vector2(660.0, 400.0))
	# the night beyond the island (warming toward dawn)
	var bg := c("void").lerp(c("plum"), dawn)
	draw_rect(view, bg)
	# Sunrise in the east, breaking through in terraces of apricot and reflected light.
	var east := cam.round() + Vector2(94, -42)
	if dawn > 0.0:
		for i: int in 12:
			var y := east.y - 96.0 + 8 * i
			var a := dawn * float(i + 1) / 12.0
			draw_rect(Rect2(roundf(view.position.x), y, view.size.x, 8), c("coral", a))
			draw_rect(Rect2(roundf(view.position.x), east.y + 8 * i, view.size.x, 8), c("wine", dawn * (1.0 - i / 12.0)))
		var sun := east + Vector2.DOWN * roundf(18.0 * (1.0 - dawn))
		LxSkyDraw.oval(self, sun, 20, 20, c("gold", dawn))
		LxSkyDraw.oval(self, sun, 16, 16, c("cream", dawn))
		for i: int in 19:
			var x := roundf(sin(i * 33.1 + _clock * 0.9) * 19.0)
			draw_rect(Rect2(east + Vector2(x - 12.0, 16 + 5*i), Vector2(22-i, 2)), c("apricot", dawn * 0.65))
	_stars(view, cam)
	# Bell Isle far below
	var isl := island_origin()
	if _night != null:
		draw_texture(_night, isl.round(), Color(1, 1, 1, 0.76 + 0.24 * clearing))
	if _day != null and dawn > 0.0:
		draw_texture(_day, isl.round(), Color(1, 1, 1, clampf(dawn, 0.0, 1.0)))
	for p: Vector2 in lit:
		var q := (isl + p).round()
		draw_rect(Rect2(q - Vector2(3, 1), Vector2(7, 3)), c("coral", 0.35))
		draw_rect(Rect2(q - Vector2(1, 3), Vector2(3, 7)), c("gold", 0.35))
		draw_rect(Rect2(q - Vector2.ONE, Vector2(3, 3)), c("gold"))
		draw_rect(Rect2(q, Vector2.ONE), c("cream"))
	_clouds(_clouds_far, CLOUD_FAR_P, 0.62, cam)
	_rubble(cam, 0.0, 0.8)
	_clouds(_clouds_near, CLOUD_NEAR_P, 0.5, cam)
	_rubble(cam, 0.8, 1.01)
	_cells()
	if bank_on:
		_bank()


## The room's floor, cut into tiles that drop away below as the fight climbs (skyfall).
func _cells() -> void:
	if floor_tex == null or cells.is_empty():
		return
	for ce: Dictionary in cells:
		var src: Rect2 = ce["src"] as Rect2
		var t0: float = float(ce["t0"])
		var at: Vector2 = ce["at"] as Vector2
		if t0 < 0.0 or cell_t < t0:
			draw_texture_rect_region(floor_tex, Rect2(at, src.size), src, night_tint)
			continue
		var u: float = cell_t - t0
		var dy: float = float(ce["vy"]) * u + 120.0 * u * u
		if dy > 420.0:
			continue
		var k: float = clampf(1.0 - u / 1.6, 0.2, 1.0)
		var p: Vector2 = (at + Vector2(float(ce["dx"]) * u, dy)).round()
		draw_rect(Rect2(p + Vector2(0.0, src.size.y), Vector2(src.size.x, 3.0)), c("void", k))
		draw_texture_rect_region(floor_tex, Rect2(p, src.size), src, night_tint * Color(k, k, k + 0.1, 1.0))
		if u < 0.5:
			draw_rect(Rect2(p, Vector2(src.size.x, 1.0)), c("gold", (0.5 - u) * 1.6))


func _stars(view: Rect2, cam: Vector2) -> void:
	var a: float = 1.0 - dawn * 0.8
	if a <= 0.02:
		return
	for i: int in 126:
		var h := (i * 7919 + 13) % 997
		var p := Vector2((h * 37) % 660, (h * 53) % 400) - cam * 0.15
		p.x = fposmod(p.x, view.size.x)
		p.y = fposmod(p.y + _scroll * 0.05, view.size.y)
		var tw := 0.6 + 0.3 * sin(_clock * 2.0 + i)
		draw_rect(Rect2((view.position + p).round(), Vector2.ONE), c("ice" if i % 3 else "sky", a * tw))


func _cloud(at: Vector2, index: int, alpha: float) -> void:
	var src := Rect2(Vector2((index % 3) * 112, floori(index / 3.0) * 36), Vector2(112, 36))
	var dst := Rect2(at.round() - Vector2(56, 18), src.size)
	if dawn < 1.0:
		draw_texture_rect_region(_cloud_tex(), dst, src, Color(1, 1, 1, alpha * (1.0 - dawn)))
	if dawn > 0.0:
		src.position.y += 72
		draw_texture_rect_region(_cloud_tex(), dst, src, Color(1, 1, 1, alpha * dawn))


func _clouds(list: Array[Vector4], p: float, alpha: float, cam: Vector2) -> void:
	for cl: Vector4 in list:
		var base := _par(_anchor() + Vector2(cl.x + _clock * (3.0 + cl.w * 0.02), cl.y), p)
		base.y = fposmod(base.y + _scroll * p - (cam.y - 220.0), 440.0) + cam.y - 220.0
		base.x = fposmod(base.x - (cam.x - 340.0), 680.0) + cam.x - 340.0
		var outward := signf(base.y - cam.y)
		base.y += outward * clearing * 55.0
		base = _shove(base, cam, p)
		_cloud(base, int(cl.w) % 3, alpha * (1.0 - 0.42 * clearing))


func _rubble(cam: Vector2, lo: float, hi: float) -> void:
	if floor_tex == null or clearing >= 1.0:
		return
	for ch: Dictionary in chunks:
		var d: float = float(ch["d"])
		if d < lo or d >= hi:
			continue
		var bob: float = sin(_clock * 0.9 + float(ch["bob"])) * 2.0
		var at: Vector2 = _par(ch["at"] as Vector2, d) + Vector2(0.0, roundf(bob))
		at.y = fposmod(at.y + _scroll * d - (cam.y - 230.0), 460.0) + cam.y - 230.0
		at.y += clearing * clearing * 340.0
		var src: Rect2 = ch["src"] as Rect2
		var shade: Color = Color(1, 1, 1).lerp(c("deep"), clampf(1.0 - d, 0.0, 0.7)).lerp(c("apricot"), dawn * 0.25)
		at = _shove(at, cam, 0.6 + d * 0.4)
		_chunk(at, src, shade)
		if clash_push > 0.3: # chips crumble off it
			for j: int in 3:
				var cy: float = fposmod(_clock * 24.0 + float(j) * 5.0, 14.0)
				draw_rect(Rect2((at + Vector2(-src.size.x * 0.5 + 3.0 + float(j) * src.size.x / 3.0, src.size.y * 0.5 + 6.0 + cy)).round(), Vector2.ONE), c("mauve"))


## BEAM2: out from the clash's centre line, nearer things further, shaking while the blast is hard.
func _shove(at: Vector2, cam: Vector2, depth: float) -> Vector2:
	if clash_push <= 0.0:
		return at
	var side: float = -1.0 if at.x < cam.x else 1.0
	at.x += side * roundf(clash_push * 20.0 * depth)
	if clash_push > 0.5:
		at.x += float(int(_clock * 24.0 + at.y) % 2 * 2 - 1)
	return at


func draw_chunk(at: Vector2, src: Rect2, shade: Color) -> void:
	_chunk(at, src, shade)


## One torn piece of floor: its turf on top, a rock underside tapering below (the island's own cliff language).
func _chunk(at: Vector2, src: Rect2, shade: Color) -> void:
	var w: float = src.size.x
	var h: float = src.size.y
	var tl: Vector2 = (at - Vector2(w * 0.5, h * 0.5)).round()
	var under := PackedVector2Array([tl + Vector2(0, h), tl + Vector2(w, h), tl + Vector2(w - 4, h + 6), tl + Vector2(w * 0.6, h + 12), tl + Vector2(w * 0.3, h + 9), tl + Vector2(3, h + 5)])
	LxSkyDraw.polygon(self, under, c("night").lerp(c("plum"), dawn * 0.5))
	draw_rect(Rect2(tl + Vector2(0, h), Vector2(w, 2.0)), c("dusk").lerp(c("wine"), dawn * 0.5))
	draw_texture_rect_region(floor_tex, Rect2(tl, src.size), src, shade)
	draw_rect(Rect2(tl, Vector2(w, 1.0)), c("ice").lerp(c("gold"), dawn))


## The arena's edge: a bank of cloud all round the fight rect (Wick drifts back off it; nothing to fall from).
func _bank() -> void:
	if clearing >= 1.0:
		return
	var r: Rect2 = (fin.get("floor_rect") as Rect2).grow(7.0 + 20.0 * clearing)
	var a := 0.90 * (1.0 - clearing)
	for i: int in 13:
		var x := lerpf(r.position.x, r.end.x, i / 12.0)
		for y: float in [r.position.y, r.end.y]:
			_cloud(_shove(Vector2(x, y + 3 * sin(i * 1.7 + _clock)), _cam(), 1.0), 3 + i % 3, a)
	for i: int in 12:
		var y := lerpf(r.position.y, r.end.y, i / 11.0)
		for x: float in [r.position.x - 11.0, r.end.x + 11.0]:
			_cloud(_shove(Vector2(x + 3 * sin(i * 2.2 + _clock), y), _cam(), 1.0), 3 + i % 2, a)
