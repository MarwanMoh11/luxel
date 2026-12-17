class_name LxTellPaint
extends RefCounted
## Paints LxTellFx's danger-shape commands with one GPU primitive per row (D4L WARNSTYLE): tell_perf_probe measured the
## old per-pixel painter (a draw_rect per pixel in GDScript) at ~11 ms a frame for the Keeper's slam and four foes.
##   - discs and rings come from cached unit polygons (scaled natively), an annulus is one triangle array;
##   - 1 px rows are primitive lines through pixel centres, on a target one pixel per game pixel (the classic 320x180
##     canvas, or LxTellPix's SubViewport under the big canvas: PIXTELLS), so they step like pixel art;
##   - dithered rows (F_DOT) go to the overlay's dither item, whose shader keeps only the world checker's even pixels
##     (tell_clip.gdshader `dither`), so two neighbouring rows still make a clean ordered dither.
## Palette colours only; nothing here reads a timer, a hitbox or a hit.

const MAX_SEGS: int = 160

static var _unit: Dictionary = {} ## segments -> unit circle (not closed)
static var _ring_idx: Dictionary = {} ## segments -> the triangles of an annulus between two such circles
static var _half := Transform2D(0.0, Vector2.ONE, 0.0, Vector2(0.5, 0.5)) ## onto pixel centres


static func segs(r: float) -> int:
	return clampi(int(ceilf(TAU * r / 4.0)), 12, MAX_SEGS)


static func unit(n: int) -> PackedVector2Array:
	if not _unit.has(n):
		var u := PackedVector2Array()
		u.resize(n)
		for i: int in range(n):
			u[i] = Vector2.from_angle(TAU * float(i) / float(n))
		_unit[n] = u
	return _unit[n] as PackedVector2Array


## A circle of radius `r` round `c` (already on a pixel centre), `n` points.
static func circle(c: Vector2, r: float, n: int) -> PackedVector2Array:
	return Transform2D(0.0, Vector2(r, r), 0.0, c) * unit(n)


static func _annulus_idx(n: int) -> PackedInt32Array:
	if not _ring_idx.has(n):
		var idx := PackedInt32Array()
		idx.resize(n * 6)
		for i: int in range(n):
			var j: int = (i + 1) % n
			idx[i * 6] = i; idx[i * 6 + 1] = j; idx[i * 6 + 2] = n + i
			idx[i * 6 + 3] = j; idx[i * 6 + 4] = n + j; idx[i * 6 + 5] = n + i
		_ring_idx[n] = idx
	return _ring_idx[n] as PackedInt32Array


## One command onto `ci` (in `ci`'s own drawing space). `dither`: the overlay's dither item for F_DOT rows; without
## one (a shape painted straight onto its owner) a dithered row is drawn solid at half strength.
static func paint(ci: CanvasItem, cmd: Array, dither: RID = RID()) -> void:
	match int(cmd[0]):
		LxTellFx.K_POLY, LxTellFx.K_GPOLY:
			_poly(ci, cmd[1] as PackedVector2Array, cmd[2] as Color)
		LxTellFx.K_DISC, LxTellFx.K_GDISC:
			_disc(ci, (cmd[1] as Vector2).round() + Vector2(0.5, 0.5), float(cmd[2]), float(cmd[3]), cmd[4] as Color)
		LxTellFx.K_LINE: # its owner's origin is on a whole pixel already (LxTellFx._emit): no per-point rounding
			var pts: PackedVector2Array = _half * (cmd[1] as PackedVector2Array)
			if bool(cmd[2]) and pts.size() > 2:
				pts.append(pts[0])
			_row(ci, pts, int(cmd[3]), cmd[4] as Color, dither)
		LxTellFx.K_CIRC:
			var r: float = roundf(float(cmd[2]))
			if r < 1.0 or r > LxTellFx.MAX_SPAN * 0.5:
				return
			var pts: PackedVector2Array = circle((cmd[1] as Vector2).round() + Vector2(0.5, 0.5), r, segs(r))
			pts.append(pts[0])
			_row(ci, pts, int(cmd[3]), cmd[4] as Color, dither)


static func _row(ci: CanvasItem, pts: PackedVector2Array, flags: int, col: Color, dither: RID) -> void:
	if pts.size() < 2:
		return
	if (flags & LxTellFx.F_DOT) == 0:
		ci.draw_polyline(pts, col, -1.0)
	elif dither.is_valid():
		RenderingServer.canvas_item_add_polyline(dither, pts, PackedColorArray([col]), -1.0)
	else:
		ci.draw_polyline(pts, Color(col, col.a * 0.5), -1.0)


static func _poly(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	if pts.size() >= 3 and not Geometry2D.triangulate_polygon(pts).is_empty():
		ci.draw_colored_polygon(pts, col)


## A filled disc of radius `r` round `c` (a pixel centre), or an annulus when `hole` >= 1: one triangle array.
static func _disc(ci: CanvasItem, c: Vector2, r: float, hole: float, col: Color) -> void:
	if r < 1.0:
		return
	r = minf(r, LxTellFx.MAX_SPAN * 0.5)
	var n: int = segs(r)
	if hole < 1.0 or hole >= r:
		if hole < 1.0:
			ci.draw_colored_polygon(circle(c, r, n), col)
		return
	var pts: PackedVector2Array = circle(c, r, n)
	pts.append_array(circle(c, hole, n))
	var cols := PackedColorArray()
	cols.resize(pts.size())
	cols.fill(col)
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), _annulus_idx(n), pts, cols)
