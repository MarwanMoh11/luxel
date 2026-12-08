class_name LxReticleRange
extends RefCounted
## D6 / FEEL-5: faint ticks on the line from Wick to the reticle at the throw's reach (apricot) and the bolt's
## reach (stone), drawn only while the cursor is past them (on a pad, whose reticle sits close, always).
## They show how far a move goes, never what it would hit: no snapping, no target highlight (no aim assist).

const TICK_HALF: float = 2.0


static func draw(ci: CanvasItem, cursor: Vector2, on_pad: bool) -> void:
	var w: Object = Lx.player
	if not is_instance_valid(w) or not (w is Node2D) or not is_instance_valid(Lx.camera) or Lx.input == null:
		return
	var lan_v: Variant = w.get("lantern")
	if not (is_instance_valid(lan_v) and lan_v is LxLantern and (lan_v as LxLantern).is_in_hand()):
		return
	var center: Vector2 = (w as Node2D).global_position - Lx.camera.global_position + Vector2(160.0, 90.0)
	var to_c: Vector2 = cursor - center
	var dir: Vector2 = Lx.input.last_aim_dir.normalized() if on_pad else to_c.normalized()
	if dir.length_squared() < 0.5:
		return
	var dist: float = INF if on_pad else to_c.length()
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var bolt_r: float = float(Lx.get_move_data("bolt").get("range", 118.0)) * _temper_mult(str(w.get("temper")))
	var bolt_mv: Variant = w.get("move_bolt")
	if not (bolt_mv is LxMove) or (bolt_mv as LxMove).locked:
		bolt_r = -1.0
	var throw_r: float = float(Lx.get_move_data("throw").get("throw_range", 108.0))
	var throw_mv: Variant = w.get("move_throw")
	if not (throw_mv is LxMove) or not (throw_mv as LxMove).unlocked or (throw_mv as LxMove).locked:
		throw_r = -1.0
	var panes: LxPanes = LxPanes.current()
	if panes != null and not panes.equipped_ids().is_empty():
		if bolt_r > 0.0: bolt_r = panes.modify_stat("bolt_range", bolt_r, {"wick": w})
		if throw_r > 0.0: throw_r = panes.modify_stat("throw_range", throw_r, {"wick": w})
	_tick(ci, center, dir, perp, bolt_r, dist, LxPalette.PAL["stone"] as Color)
	_tick(ci, center, dir, perp, throw_r, dist, LxPalette.PAL["apricot"] as Color)


static func _temper_mult(temper: String) -> float:
	if temper == "scatter": return 0.58
	if temper == "lance": return 1.35
	return 1.0


static func _tick(ci: CanvasItem, center: Vector2, dir: Vector2, perp: Vector2, r: float, dist: float, col: Color) -> void:
	if r <= 0.0 or dist <= r + 3.0:
		return
	var mid: Vector2 = center + dir * r
	for i: int in range(-int(TICK_HALF), int(TICK_HALF) + 1):
		ci.draw_rect(Rect2((mid + perp * float(i)).round(), Vector2.ONE), Color(col, 0.62))
