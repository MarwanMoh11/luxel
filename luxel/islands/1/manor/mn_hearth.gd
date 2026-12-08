class_name LxMnHearth
extends LxToy
## The Fireplace Study's great hearth (1:manor_r8): a fire whose light is the room's rule.
## - Light: the fire point (`fire`, on the firebox mouth) lights everything it can see out to `reach` px. Walls and every
##   sight-blocking solid (the fire screen, furniture footprints, a shut moon gate) cut it. Moon gates read it through
##   beam_illuminates_point (full strength anywhere in the firelight), so a gate in the screen's shadow goes dark.
## - Screened: a solid standing on the hearthstone (`home`, the tile in front of the fire) cuts every ray at once. The
##   firelight across the study collapses, the veil's warm pool shrinks to a glow over the screen, the flames burn low.
## - Drawn: animated flames and a bed of embers in the firebox (world). The firelight itself, a warm fan with soft
##   falloff, and the dark wedges cast by movable or furniture solids, on a world-following layer just above the
##   darkness veil, so the shadow the screen throws is visible on the floor. Rays are recomputed only when a blocker
##   moves (DDA through the tiles, slab tests against the solids).
## Props: fire [x,y] (default pos + (0,-2)), home [x,y] (default fire + (0,8)), reach (260), pool (150), rays (180),
## screened_flag (a story flag kept equal to `screened`, for scripts and the bots).

const FILL_A: float = 0.28
const DARK_A: float = 0.20      # the study without its fire: a dark wash over where the firelight was
const SHADOW_A: float = 0.42
const SCREEN_SHADOW_A: float = 0.66   # the fire screen's own shadow: darker, with drawn edges, so it reads as cast by it
const FADE_SECS: float = 0.7

var fire: Vector2 = Vector2.ZERO
var home: Vector2 = Vector2.ZERO
var reach: float = 260.0
var pool_r: float = 150.0
var ray_count: int = 240
var screened: bool = false

var _ends: PackedFloat32Array = PackedFloat32Array()      # light distance per ray
var _shadow_from: PackedFloat32Array = PackedFloat32Array()  # where a solid cut the ray (or -1)
var _shadow_to: PackedFloat32Array = PackedFloat32Array()    # where the wall / reach would have stopped it
var _sig: int = -1
var _fade_t: float = 0.0
var _fade_ends: PackedFloat32Array = PackedFloat32Array()
var _open_ends: PackedFloat32Array = PackedFloat32Array()   # walls only: where the fire's light would reach
var _dark_k: float = 0.0
var _recalc_cd: float = 0.0
var _rects: Array[Rect2] = []      # this tick's sight-blocking solids (refreshed in tick)
var _screen_rect: Rect2 = Rect2()   # the fire screen's footprint among them (empty if none)
var _by_screen: PackedByteArray = PackedByteArray()   # 1 where the ray's shadow is the screen's
var _overlay_layer: CanvasLayer = null
var _overlay: Node2D = null
var _spark_seed: float = 0.0


func _toy_setup() -> void:
	kind = "mn_hearth"
	size = Vector2(16.0, 8.0)
	radius = 10.0
	fire = LxMapFormat.to_vec2(props.get("fire", null), pos + Vector2(0.0, -2.0))
	home = LxMapFormat.to_vec2(props.get("home", null), fire + Vector2(0.0, 8.0))
	reach = maxf(32.0, float(props.get("reach", 260.0)))
	pool_r = maxf(24.0, float(props.get("pool", 150.0)))
	ray_count = clampi(int(props.get("rays", 180)), 32, 480)
	z_index = 1
	_sig = -1
	_fade_t = 0.0
	if _overlay_layer == null:
		_overlay_layer = CanvasLayer.new()
		_overlay_layer.name = "GazeOverlay"     # the world-overlay name capture tools keep visible (lying_portrait too)
		_overlay_layer.layer = 6
		_overlay_layer.follow_viewport_enabled = true
		add_child(_overlay_layer)
		_overlay = Node2D.new()
		_overlay_layer.add_child(_overlay)
		_overlay.draw.connect(_draw_firelight)
	queue_redraw()


func is_solid() -> bool:
	return false


func blocks_sight() -> bool:
	return false


## The study's firelight, for moon gates and anything else that samples light (LxToyDraw.sample_light_at).
func beam_illuminates_point(world_p: Vector2) -> bool:
	if not active or screened:
		return false
	if fire.distance_to(world_p) >= reach:
		return false
	return _clear_from_fire(world_p)


## The warm pool the darkness veil draws (and a light like any other for the logic, with the same occlusion).
func get_light_pool() -> Vector4:
	if not active:
		return Vector4.ZERO
	if screened:
		return Vector4(home.x, home.y - 6.0, 26.0, 0.42)
	var fl: float = 0.0 if LxHudFx.flash_reduced() else sin(_clock * 7.3) * 0.03 + sin(_clock * 12.1) * 0.02
	return Vector4(fire.x, fire.y, pool_r, 1.05 + fl)


## Same sampling as LxToyDraw._clear_light_view, ignoring the solid the target point sits in (the gate asking).
func _clear_from_fire(p: Vector2) -> bool:
	var dist: float = fire.distance_to(p)
	if dist <= 1.0 or region == null or not (region is LxRegionLoader):
		return true
	var rl: LxRegionLoader = region as LxRegionLoader
	if _sig < 0:
		_rects = _blockers()
	var steps: int = maxi(1, int(ceil(dist / 4.0)))
	for i: int in range(1, steps):
		var pt: Vector2 = fire.lerp(p, float(i) / float(steps))
		if LxMapFormat.blocks_sight_tile(rl.tile_at(pt)):
			return false
		for r: Rect2 in _rects:
			if r.has_point(pt) and not r.has_point(p):
				return false
	return true


func _blockers() -> Array[Rect2]:
	var out: Array[Rect2] = []
	_screen_rect = Rect2()
	if region == null or not region.has_method("get_interactables"):
		return out
	for it_v: Variant in (region.call("get_interactables") as Array):
		if not is_instance_valid(it_v) or not (it_v is LxInteractable) or it_v == self:
			continue
		var it: LxInteractable = it_v as LxInteractable
		if not it.active or not it.blocks_sight():
			continue
		var r: Rect2 = it.get_solid_rect()
		if r.has_area() and r.get_center().distance_to(fire) < reach + 64.0:
			out.append(r)
			if it is LxMnFireScreen:
				_screen_rect = r
	return out


func tick(dt: float) -> void:
	super.tick(dt)
	if not active:
		return
	var rects: Array[Rect2] = _blockers()
	_rects = rects
	var sig: int = rects.size()
	var now_screened: bool = false
	for r: Rect2 in rects:
		sig = (sig * 31 + int(r.position.x) * 7919 + int(r.position.y) * 104729 + int(r.size.x) * 13 + int(r.size.y)) % 2147483647
		# screened only when the whole firebox mouth is covered (a screen half off the hearthstone leaks light)
		if r.has_point(fire + Vector2(-6.0, 3.0)) and r.has_point(fire + Vector2(6.0, 3.0)):
			now_screened = true
	if now_screened != screened:
		if now_screened:
			_fade_ends = _ends.duplicate()
			_fade_t = FADE_SECS
			_emit_sfx("star_snuff")
		else:
			_emit_sfx("brazier_lit")
		screened = now_screened
		_sync_flag()
	_recalc_cd = maxf(0.0, _recalc_cd - dt)
	if sig != _sig and (_recalc_cd <= 0.0 or _sig < 0 or now_screened != screened):
		_sig = sig
		_recalc_cd = 0.05            # a screen being pushed recomputes the fan at most 20 times a second
		_recompute(rects)
	if _fade_t > 0.0:
		_fade_t = maxf(0.0, _fade_t - dt)
	_dark_k = move_toward(_dark_k, 1.0 if screened else 0.0, dt / FADE_SECS)
	queue_redraw()
	if _overlay != null:
		_overlay.position = fire.round()
		_overlay.visible = is_visible_in_tree()
		_overlay.queue_redraw()


func _sync_flag() -> void:
	var f: String = str(props.get("screened_flag", "")).strip_edges()
	if not f.is_empty() and Lx.state != null:
		Lx.state.story_flags[f] = screened


func _recompute(rects: Array[Rect2]) -> void:
	var walls_only: bool = _open_ends.size() != ray_count + 1
	if walls_only:
		_open_ends.resize(ray_count + 1)
	_ends.resize(ray_count + 1)
	_shadow_from.resize(ray_count + 1)
	_shadow_to.resize(ray_count + 1)
	_by_screen.resize(ray_count + 1)
	for i: int in range(ray_count + 1):
		var a: float = PI * float(i) / float(ray_count)
		var d := Vector2(cos(a), sin(a))
		var t_wall: float = minf(_march_walls(d), reach)
		if walls_only:
			_open_ends[i] = t_wall
		var t_solid: float = INF
		var scr: int = 0
		for r: Rect2 in rects:
			var t: float = _slab(d, r)
			if t < t_solid:
				t_solid = t
				scr = 1 if (_screen_rect.has_area() and r == _screen_rect) else 0
		_by_screen[i] = scr if t_solid < t_wall else 0
		if t_solid < t_wall:
			_ends[i] = t_solid
			_shadow_from[i] = t_solid
			_shadow_to[i] = t_wall
		else:
			_ends[i] = t_wall
			_shadow_from[i] = -1.0
			_shadow_to[i] = -1.0


## Distance along d from the fire to the first sight-blocking tile (Amanatides-Woo grid walk).
func _march_walls(d: Vector2) -> float:
	if region == null or not (region is LxRegionLoader):
		return reach
	var rl: LxRegionLoader = region as LxRegionLoader
	var ts: float = float(rl.tile_size)
	var o: Vector2 = fire + d * 0.01
	var cx: int = int(floor(o.x / ts))
	var cy: int = int(floor(o.y / ts))
	var sx: int = 1 if d.x > 0.0 else -1
	var sy: int = 1 if d.y > 0.0 else -1
	var tdx: float = absf(ts / d.x) if absf(d.x) > 0.00001 else INF
	var tdy: float = absf(ts / d.y) if absf(d.y) > 0.00001 else INF
	var tmx: float = ((float(cx + 1) * ts - o.x) / d.x if d.x > 0.0 else (float(cx) * ts - o.x) / d.x) if absf(d.x) > 0.00001 else INF
	var tmy: float = ((float(cy + 1) * ts - o.y) / d.y if d.y > 0.0 else (float(cy) * ts - o.y) / d.y) if absf(d.y) > 0.00001 else INF
	var t: float = 0.0
	for _n: int in range(64):
		if t >= reach:
			return reach
		if LxMapFormat.blocks_sight_tile(rl.tile_at(Vector2((float(cx) + 0.5) * ts, (float(cy) + 0.5) * ts))):
			return t
		if tmx < tmy:
			t = tmx
			tmx += tdx
			cx += sx
		else:
			t = tmy
			tmy += tdy
			cy += sy
	return reach


## Entry distance of the ray fire + d*t into r (INF if it misses).
func _slab(d: Vector2, r: Rect2) -> float:
	var t0: float = -INF
	var t1: float = INF
	for ax: int in range(2):
		var o: float = fire.x if ax == 0 else fire.y
		var dv: float = d.x if ax == 0 else d.y
		var lo: float = r.position.x if ax == 0 else r.position.y
		var hi: float = r.end.x if ax == 0 else r.end.y
		if absf(dv) < 0.00001:
			if o < lo or o > hi:
				return INF
			continue
		var ta: float = (lo - o) / dv
		var tb: float = (hi - o) / dv
		t0 = maxf(t0, minf(ta, tb))
		t1 = minf(t1, maxf(ta, tb))
	if t1 < maxf(t0, 0.0):
		return INF
	return maxf(t0, 0.0)


func _ray_pt(i: int, t: float) -> Vector2:
	var a: float = PI * float(i) / float(ray_count)
	return Vector2(cos(a), sin(a)) * t


func _draw_firelight() -> void:
	if _overlay == null or _ends.size() != ray_count + 1:
		return
	var red: bool = LxHudFx.flash_reduced()
	var fl: float = 1.0 if red else (0.93 + 0.05 * sin(_clock * 6.1) + 0.03 * sin(_clock * 15.7))
	var c_fill: Color = PAL["apricot"] as Color
	var c_shade: Color = PAL["void"] as Color
	if _dark_k > 0.0 and _open_ends.size() == ray_count + 1:
		_fan(_open_ends, PAL["void"] as Color, DARK_A * _dark_k)
	if _fade_t > 0.0 and _fade_ends.size() == ray_count + 1:
		var k: float = _fade_t / FADE_SECS
		_fan(_fade_ends, c_fill, FILL_A * k * k * fl)
	if screened:
		return
	_fan(_ends, c_fill, FILL_A * fl)
	for i: int in range(ray_count):
		var f0: float = _shadow_from[i]
		var f1: float = _shadow_from[i + 1]
		if f0 < 0.0 or f1 < 0.0:
			continue
		var t0: float = _shadow_to[i]
		var t1: float = _shadow_to[i + 1]
		var pts := PackedVector2Array([_ray_pt(i, f0), _ray_pt(i + 1, f1), _ray_pt(i + 1, t1), _ray_pt(i, t0)])
		var sa: float = SCREEN_SHADOW_A if (_by_screen.size() > i + 1 and _by_screen[i] == 1 and _by_screen[i + 1] == 1) else SHADOW_A
		var cols := PackedColorArray([
			Color(c_shade, sa * _fall(f0)), Color(c_shade, sa * _fall(f1)),
			Color(c_shade, sa * _fall(t1) * 0.5), Color(c_shade, sa * _fall(t0) * 0.5)])
		_overlay.draw_primitive(pts, cols, PackedVector2Array())
	_draw_screen_shadow_edges()


## The screen's shadow edges: two dotted lines running from its corners straight away from the fire, so the eye
## follows the shadow back to the screen that throws it.
func _draw_screen_shadow_edges() -> void:
	if _by_screen.size() != ray_count + 1 or not _screen_rect.has_area():
		return
	var c_edge := Color(PAL["void"] as Color, 0.7)
	for i: int in range(ray_count):
		if _by_screen[i] == _by_screen[i + 1]:
			continue
		var j: int = i if _by_screen[i] == 1 else i + 1
		var f0: float = _shadow_from[j]
		var t0: float = _shadow_to[j]
		if f0 < 0.0 or t0 <= f0:
			continue
		var s: float = f0
		while s < t0:
			_overlay.draw_rect(Rect2(_ray_pt(j, s).round(), Vector2.ONE), Color(c_edge, c_edge.a * _fall(s)))
			s += 3.0


func _fall(t: float) -> float:
	return clampf(1.0 - t / reach, 0.0, 1.0)


func _fan(ends: PackedFloat32Array, c: Color, a: float) -> void:
	if a <= 0.002:
		return
	var c0 := Color(c, a)
	for i: int in range(ray_count):
		var e0: float = ends[i]
		var e1: float = ends[i + 1]
		if e0 < 1.0 and e1 < 1.0:
			continue
		_overlay.draw_primitive(PackedVector2Array([Vector2.ZERO, _ray_pt(i, e0), _ray_pt(i + 1, e1)]),
			PackedColorArray([c0, Color(c, a * _fall(e0)), Color(c, a * _fall(e1))]), PackedVector2Array())


## Flames and embers in the firebox (local to pos). Low and red behind the screen when screened.
func _draw() -> void:
	var f: Vector2 = (fire - pos).round()
	var red: bool = LxHudFx.flash_reduced()
	var tt: float = 0.0 if red else _clock
	var c_void: Color = PAL["void"] as Color
	var c_wine: Color = PAL["wine"] as Color
	var c_coral: Color = PAL["coral"] as Color
	var c_apr: Color = PAL["apricot"] as Color
	var c_gold: Color = PAL["gold"] as Color
	var c_cream: Color = PAL["cream"] as Color
	# ember bed on the grate
	draw_rect(Rect2(f + Vector2(-6.0, -3.0), Vector2(12.0, 2.0)), c_wine)
	for k: int in range(6):
		var on: bool = fmod(tt * 1.7 + float(k) * 0.37, 1.0) < 0.6
		draw_rect(Rect2(f + Vector2(-6.0 + float(k) * 2.0, -3.0), Vector2.ONE), c_coral if on else c_apr)
	var scale_h: float = 0.45 if screened else 1.0
	# five flame tongues, each a column of stepped pixels that sways and pulses
	for j: int in range(5):
		var x: float = -5.0 + float(j) * 2.5
		var ph: float = float(j) * 1.9
		var h: float = (5.0 + 3.0 * absf(sin(tt * 3.1 + ph)) + (2.0 if j == 2 else 0.0)) * scale_h
		var sway: float = 0.0 if red else roundf(sin(tt * 4.3 + ph) * 0.8)
		for y: int in range(int(h)):
			var u: float = float(y) / maxf(1.0, h)
			var col: Color = c_coral if u > 0.66 else (c_apr if u > 0.33 else c_gold)
			if u < 0.18 and j in [1, 2, 3] and not screened:
				col = c_cream
			var xx: float = roundf(x + (sway if y > 2 else 0.0))
			draw_rect(Rect2(f + Vector2(xx, -4.0 - float(y)), Vector2(1.0 if u > 0.5 else 2.0, 1.0)), col)
	# sparks drifting up the flue
	if not screened and not red:
		for s: int in range(3):
			var cyc: float = fmod(tt * 0.6 + float(s) * 0.33, 1.0)
			var sp := Vector2(roundf(sin(tt * 2.0 + float(s) * 2.1) * 3.0), -6.0 - cyc * 10.0)
			draw_rect(Rect2(f + sp, Vector2.ONE), Color(c_gold if cyc < 0.5 else c_coral, 1.0 - cyc))
	# the firebox's dark throat above the flames keeps the opening readable
	draw_rect(Rect2(f + Vector2(-7.0, -15.0), Vector2(14.0, 1.0)), Color(c_void, 0.55))


func save_state() -> Dictionary:
	return super.save_state()
