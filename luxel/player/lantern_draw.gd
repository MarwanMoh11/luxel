class_name LxLanternDraw
extends RefCounted
## Drawing helpers split out of lantern.gd (it passed the 600-line cap): the bead tether to Wick.


static func tether(ci: CanvasItem, a: Vector2, b: Vector2, flash_red: bool, stolen: bool, anim_t: float, origin: Vector2 = Vector2.INF) -> void:
	var delta: Vector2 = b - a
	var total: float = delta.length()
	if total <= 2.0 or not is_finite(total) or total > 4096.0: # a point at INF would bead for ever (D4I_HANG.md)
		return
	var step_dir: Vector2 = delta / total
	var isl_t: int = Lx.state.island_id if Lx.state != null else 1
	var line_c: Color = LxLantern.PAL_CORAL if stolen else LxBiomePalette.col(isl_t, "hi")
	var bead_c: Color = LxLantern.PAL_CORAL if stolen else LxBiomePalette.col(isl_t, "glow")
	var hi_c: Color = LxLantern.PAL_APRICOT if stolen else LxBiomePalette.col(isl_t, "core")
	var thread_c: Color = Color(line_c, 0.30 if stolen else 0.22)
	# D4M (blind round 2, item 10): the thread used to run straight through solid walls (r3). With `origin` (the
	# canvas's world position) it is drawn only where it crosses open floor: it passes behind a wall, not over it.
	var region: Object = Lx.world if (origin != Vector2.INF and Lx.world != null and Lx.world.has_method("tile_at")) else null
	if region == null:
		ci.draw_line(a, b, thread_c, 1.0)
	else:
		var run_from: Vector2 = a
		var open_run: bool = _open(region, origin + a)
		var d: float = 0.0
		while d < total:
			d = minf(total, d + 3.0)
			var p: Vector2 = a + step_dir * d
			var o: bool = _open(region, origin + p)
			if o != open_run:
				if open_run:
					ci.draw_line(run_from, p, thread_c, 1.0)
				run_from = p
				open_run = o
		if open_run:
			ci.draw_line(run_from, b, thread_c, 1.0)
	var cursor: float = fmod(anim_t * (20.0 if (stolen and not flash_red) else (14.0 if flash_red else 24.0)), 7.0)
	var idx: int = 0
	while cursor < total:
		var edge: float = clampf(minf(cursor, total - cursor) / 9.0, 0.28, 1.0)
		var bp: Vector2 = (a + step_dir * cursor).round()
		if region == null or _open(region, origin + bp):
			ci.draw_rect(Rect2(bp - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), Color(bead_c, (0.55 if stolen else 0.42) * edge))
			ci.draw_rect(Rect2(bp, Vector2(1.0, 1.0)), Color(hi_c if (idx % 2 == 0) else bead_c, 0.90 * edge))
		cursor += 7.0
		idx += 1


## True where the thread may show: the tile under the point doesn't block sight (walls, shelves, cliffs hide it).
static func _open(region: Object, world_p: Vector2) -> bool:
	return not LxMapFormat.blocks_sight_tile(str(region.call("tile_at", world_p)))
