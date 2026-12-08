class_name LxMapGlyphs
extends RefCounted
## Pixel glyphs shared by every map level (MAP_OVERHAUL.md): Wick's arrow, markers, the goal ring, the cursor
## and the legend column. One shape per meaning, each with a void outline so it reads on any terrain.

## Bitmaps: "#" outline (void), "a" main colour, "b" accent, "." clear.
const SHAPES: Dictionary = {
	"dungeon": [".#####.", "#aaaaa#", "#aa#aa#", "#a###a#", "#a###a#", "#a###a#", "#######"],
	"door": ["#####", "#aaa#", "#a#a#", "#a#a#", "#####"],
	"waystone": ["..#..", ".#a#.", "#aba#", "#aba#", "#aba#", ".#a#.", "..#.."],
	"beacon": ["...#...", "..#a#..", ".#aba#.", ".#aba#.", "#abbba#", "#######", ".#aaa#."],
	"boss": ["#######", "#a#a#a#", "#aaaaa#", "#abbba#", "#######"],
	"lock": [".###.", "#a.a#", "#####", "#aaa#", "#####"],
	"key": [".###.", "#aba#", "#aaa#", ".#a#.", ".#ab#", ".#a#.", ".#ab#"], # the one key look (LxKeyArt): round bow, gem, two teeth
	"relit": ["..#..", ".#a#.", "#aba#", ".#a#.", "..#.."],
	"lift": ["#####", "#aba#", "#bbb#", "#aaa#", "#bbb#", "#aba#", "#####"],
	"stair": ["..###", "..#a#", "###a#", "#aaa#", "#####"],
	"chute": ["#####", "#aaa#", ".#a#.", "..#.."],
}
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]


static func blink(elapsed: float, period: float = 0.6) -> bool:
	return LxHudFx.flash_reduced() or fmod(elapsed, period) < period * 0.6


static func draw_shape(ci: CanvasItem, shape: String, c: Vector2, a: Color, b: Color) -> void:
	var rows: Array = SHAPES.get(shape, []) as Array
	if rows.is_empty():
		return
	var h: int = rows.size(); var w: int = (rows[0] as String).length()
	var o := Vector2(roundf(c.x) - float(w / 2), roundf(c.y) - float(h / 2))
	var v: Color = LxPalette.PAL["void"] as Color
	for y: int in range(h):
		var row: String = rows[y] as String
		for x: int in range(row.length()):
			var ch: String = row[x]
			if ch == ".":
				continue
			ci.draw_rect(Rect2(o + Vector2(float(x), float(y)), Vector2.ONE), v if ch == "#" else (a if ch == "a" else b))


## Marker colours by kind and state: lit/open things are bright, unlit/closed ones grey.
static func draw_marker(ci: CanvasItem, kind: String, c: Vector2, on: bool) -> void:
	var p: Dictionary = LxPalette.PAL
	match kind:
		"dungeon": draw_shape(ci, "dungeon", c, (p["gold"] if on else p["stone"]) as Color, p["void"] as Color)
		"door": draw_shape(ci, "door", c, p["mauve"] as Color, p["void"] as Color)
		"waystone": draw_shape(ci, "waystone", c, (p["sky"] if on else p["mauve"]) as Color, (p["ice"] if on else p["dusk"]) as Color)
		"beacon": draw_shape(ci, "beacon", c, (p["apricot"] if on else p["ice"]) as Color, (p["gold"] if on else p["night"]) as Color)
		"boss": draw_shape(ci, "boss", c, (p["lime"] if on else p["coral"]) as Color, p["gold"] as Color)
		"lock": draw_shape(ci, "lock", c, p["coral"] as Color, p["void"] as Color)
		"key": draw_shape(ci, "key", c, p["apricot"] as Color, p["gold"] as Color)
		"relit": draw_shape(ci, "relit", c, p["gold"] as Color, p["cream"] as Color)
		"lift", "stair", "chute": draw_shape(ci, kind, c, p["sky"] as Color, p["cream"] as Color)


## Wick: a gold body with a cream nose toward where he faces, and corner ticks that breathe (steady when flash-reduced).
static func draw_wick(ci: CanvasItem, c: Vector2, facing: Vector2, elapsed: float) -> void:
	var p: Dictionary = LxPalette.PAL
	var cc := c.round()
	var fr: bool = LxHudFx.flash_reduced()
	var r: float = 5.0 if fr else 5.0 + float(int(fmod(elapsed * 2.0, 1.0) * 3.0))
	var tick_c: Color = (p["cream"] if (fr or fmod(elapsed, 0.5) < 0.3) else p["gold"]) as Color
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var corner: Vector2 = cc + s * r
		var hx := Rect2(corner.x - (0.0 if s.x < 0.0 else 1.0), corner.y, 2.0, 1.0)
		var vy := Rect2(corner.x, corner.y - (0.0 if s.y < 0.0 else 1.0), 1.0, 2.0)
		for rr: Rect2 in [hx, vy]:
			ci.draw_rect(Rect2(rr.position + Vector2.ONE, rr.size), p["void"] as Color)
			ci.draw_rect(rr, tick_c)
	var d: Vector2i = facing_dir(facing)
	var nose := cc + Vector2(d) * 3.0
	ci.draw_rect(Rect2(cc - Vector2(2.0, 2.0), Vector2(5.0, 5.0)), p["void"] as Color)
	ci.draw_rect(Rect2(nose - Vector2.ONE, Vector2(3.0, 3.0)), p["void"] as Color)
	ci.draw_rect(Rect2(cc - Vector2.ONE, Vector2(3.0, 3.0)), (p["gold"] if blink(elapsed, 0.8) else p["apricot"]) as Color)
	ci.draw_rect(Rect2(nose, Vector2.ONE), p["cream"] as Color)
	ci.draw_rect(Rect2(cc, Vector2.ONE), p["cream"] as Color)


static func facing_dir(facing: Vector2) -> Vector2i:
	if facing.length_squared() < 0.0001:
		return Vector2i(0, 1)
	var idx: int = posmod(int(roundf(facing.angle() / (PI / 4.0))), 8)
	return DIRS[idx]


## The current goal: a coral ring (with a dot when nothing else marks the spot).
static func draw_goal(ci: CanvasItem, c: Vector2, elapsed: float, with_dot: bool) -> void:
	var p: Dictionary = LxPalette.PAL
	var cc := c.round()
	var col: Color = (p["coral"] if blink(elapsed, 0.9) else p["rose"]) as Color
	var rr: float = 6.0
	for side: Array in [[-rr, -rr, rr * 2.0 + 1.0, 1.0], [-rr, rr, rr * 2.0 + 1.0, 1.0], [-rr, -rr, 1.0, rr * 2.0 + 1.0], [rr, -rr, 1.0, rr * 2.0 + 1.0]]:
		var rect := Rect2(cc + Vector2(float(side[0]), float(side[1])), Vector2(float(side[2]), float(side[3])))
		ci.draw_rect(rect.grow(1.0), p["void"] as Color)
	for side2: Array in [[-rr, -rr, rr * 2.0 + 1.0, 1.0], [-rr, rr, rr * 2.0 + 1.0, 1.0], [-rr, -rr, 1.0, rr * 2.0 + 1.0], [rr, -rr, 1.0, rr * 2.0 + 1.0]]:
		ci.draw_rect(Rect2(cc + Vector2(float(side2[0]), float(side2[1])), Vector2(float(side2[2]), float(side2[3]))), col)
	if with_dot:
		ci.draw_rect(Rect2(cc - Vector2.ONE, Vector2(3.0, 3.0)), p["void"] as Color)
		ci.draw_rect(Rect2(cc, Vector2.ONE), col)


## The look cursor: four ice corner brackets.
static func draw_cursor(ci: CanvasItem, c: Vector2) -> void:
	var p: Dictionary = LxPalette.PAL
	var cc := c.round()
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var k: Vector2 = cc + s * 8.0
		var h := Rect2(k.x - (0.0 if s.x < 0.0 else 2.0), k.y, 3.0, 1.0)
		var v := Rect2(k.x, k.y - (0.0 if s.y < 0.0 else 2.0), 1.0, 3.0)
		for r: Rect2 in [h, v]:
			ci.draw_rect(r.grow(1.0), p["void"] as Color)
		for r2: Rect2 in [h, v]:
			ci.draw_rect(r2, p["ice"] as Color)


## Legend column: [[kind, on, label], ...]; "wick" and "goal" are drawn by their own functions.
static func draw_legend(ci: CanvasItem, col: Rect2, items: Array, elapsed: float) -> float:
	var y: float = col.position.y + 8.0
	for it: Array in items:
		var kind: String = str(it[0])
		var gc := Vector2(col.position.x + 8.0, y)
		if kind == "wick":
			draw_wick(ci, gc, Vector2.RIGHT, 0.0 if LxHudFx.flash_reduced() else elapsed)
		elif kind == "goal":
			draw_goal(ci, gc, elapsed, true)
		else:
			draw_marker(ci, kind, gc, bool(it[1]))
		LxPixelFont.draw_left(ci, str(it[2]), Vector2(col.position.x + 17.0, y - 2.0), LxPalette.PAL["cream"] as Color, 1)
		y += 15.0
	return y
