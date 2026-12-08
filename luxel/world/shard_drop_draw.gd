class_name LxShardDraw
extends RefCounted
## Looks of the shard pickups (S1). Three shapes so the tier reads at a glance, palette colours only:
## flake (tier 0): a 3x5 gold diamond with a cream core;
## gem (tier 1): a 5x7 rose gem with a coral rim and a cream facet;
## crystal (tier 2): a 7x9 ice crystal with a sky rim, a gold heart and a cross glint.
## Airborne pieces cast a small night shadow; magnetised ones leave a short streak; all glint on their own beat.

const P: Dictionary = LxPalette.PAL


static func piece(ci: CanvasItem, p: Dictionary, clock: float, fred: bool) -> void:
	var t: int = int(p["t"])
	var ground: Vector2 = (p["p"] as Vector2).round()
	var z: float = float(p["z"])
	var at: Vector2 = (ground - Vector2(0.0, roundf(z))).round()
	var ph: float = float(p["ph"])
	if z > 0.5 or not bool(p["mag"]):
		var sw: float = 2.0 + float(t) - (1.0 if z > 8.0 else 0.0)
		ci.draw_rect(Rect2(ground.x - sw, ground.y + 1.0, sw * 2.0, 1.0), Color(P["void"] as Color, 0.55))
	if bool(p["mag"]):
		var col_t: Color = (P["gold"] if t == 0 else (P["rose"] if t == 1 else P["sky"])) as Color
		var back: Vector2 = Vector2(0.0, 0.0)
		if Lx.player != null and is_instance_valid(Lx.player) and Lx.player is Node2D:
			back = (at - (Lx.player as Node2D).global_position).normalized() * minf(10.0, float(p["ms"]) * 0.03)
		if back.length() > 1.0:
			ci.draw_line(at, (at + back).round(), Color(col_t, 0.55), 1.0)
	match t:
		0: _flake(ci, at)
		1: _gem(ci, at)
		_: _crystal(ci, at)
	# glint: a short cross flash on each piece's own beat (rarer and smaller with flash reduction)
	var beat: float = fmod(clock * (1.1 + 0.25 * float(t)) + ph, TAU)
	var on: bool = beat < (0.35 if fred else 0.6)
	if on:
		var r: float = 1.0 + float(t)
		var gc: Color = Color(P["cream"] as Color, 0.6 if fred else 1.0)
		var c: Vector2 = at + Vector2(0.0, -float(t) - 1.0)
		ci.draw_rect(Rect2(c.x - r, c.y, r * 2.0 + 1.0, 1.0), gc)
		ci.draw_rect(Rect2(c.x, c.y - r, 1.0, r * 2.0 + 1.0), gc)


static func _flake(ci: CanvasItem, a: Vector2) -> void:
	ci.draw_rect(Rect2(a.x, a.y - 4.0, 1.0, 5.0), P["apricot"] as Color)
	ci.draw_rect(Rect2(a.x - 1.0, a.y - 3.0, 3.0, 3.0), P["gold"] as Color)
	ci.draw_rect(Rect2(a.x, a.y - 3.0, 1.0, 2.0), P["cream"] as Color)


static func _gem(ci: CanvasItem, a: Vector2) -> void:
	var c: Vector2 = a + Vector2(0.0, -4.0)
	var pts: PackedVector2Array = PackedVector2Array([
		c + Vector2(-1.0, -3.0), c + Vector2(2.0, -3.0), c + Vector2(3.0, 0.0), c + Vector2(0.5, 4.0), c + Vector2(-2.0, 0.0)])
	ci.draw_colored_polygon(pts, P["coral"] as Color)
	var inner: PackedVector2Array = PackedVector2Array([
		c + Vector2(-0.5, -2.0), c + Vector2(1.5, -2.0), c + Vector2(2.0, 0.0), c + Vector2(0.5, 2.5), c + Vector2(-1.0, 0.0)])
	ci.draw_colored_polygon(inner, P["rose"] as Color)
	ci.draw_rect(Rect2(c.x - 0.0, c.y - 2.0, 1.0, 2.0), P["cream"] as Color)


static func _crystal(ci: CanvasItem, a: Vector2) -> void:
	var c: Vector2 = a + Vector2(0.0, -5.0)
	var outer: PackedVector2Array = PackedVector2Array([
		c + Vector2(0.0, -5.0), c + Vector2(3.5, -1.0), c + Vector2(2.0, 4.0), c + Vector2(-2.0, 4.0), c + Vector2(-3.5, -1.0)])
	ci.draw_colored_polygon(outer, P["blue"] as Color)
	var mid: PackedVector2Array = PackedVector2Array([
		c + Vector2(0.0, -4.0), c + Vector2(2.5, -1.0), c + Vector2(1.5, 3.0), c + Vector2(-1.5, 3.0), c + Vector2(-2.5, -1.0)])
	ci.draw_colored_polygon(mid, P["sky"] as Color)
	ci.draw_rect(Rect2(c.x - 1.0, c.y - 2.0, 2.0, 3.0), P["ice"] as Color)
	ci.draw_rect(Rect2(c.x, c.y - 1.0, 1.0, 1.0), P["gold"] as Color)
	ci.draw_rect(Rect2(c.x - 1.0, c.y - 3.0, 1.0, 1.0), P["cream"] as Color)
