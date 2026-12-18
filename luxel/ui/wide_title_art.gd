extends RefCounted
## The horizon and the three landmarks are placed together with their reflections.
## Keep the lighthouse and Bell Isle in the outer fifths as the screen widens.
const Art := preload("res://luxel/ui/wide_screen_art.gd")
const PAL := LxPalette.PAL


static func draw(ci: CanvasItem, t: float, flies: Array[Dictionary], wisps: Array[Dictionary]) -> void:
	var b := Art.frame(ci)
	var fr := LxHudFx.flash_reduced()
	var dy := roundf(Art.extra(ci).y * 0.55)
	var west := -roundf(Art.extra(ci).x * 0.78)
	var east := roundf(Art.extra(ci).x * 0.72)
	var dome := -roundf(Art.extra(ci).x * 0.48)
	var moon := Vector2(273 + east, 25 - dy)
	var pulse := 0.75 if fr else 0.5 + 0.5 * sin(t * 1.9)
	var sway := 0.0 if fr else Art.snap(sin(t * 1.55) * 1.2)
	ci.draw_rect(b, PAL["void"])
	Art.band(ci, 66 - dy * 0.5, 98 + dy, PAL["night"], 1)
	Art.band(ci, 98 + dy, 146 + dy, PAL["dusk"], 2)
	ci.draw_rect(Rect2(226 + east, 126 + dy, b.end.x - 226 - east, 20), PAL["deep"])
	Art.stars(ci, t, 115 + dy, 44, 17)
	_crescent(ci, moon, fr or fmod(t, 2.4) < 1.2)
	LxTitleSkyFx.draw_wide_accents(ci, t, fr, west, east, dome, dy)
	_lighthouse(ci, Vector2(38 + west, 117 + dy), pulse)
	_observatory(ci, Vector2(93 + dome, 138 + dy))
	_belfry(ci, Vector2(263 + east, 98 + dy), sway, fr or fmod(t * 2.6, 1.0) < 0.6)
	_sea(ci, t, 146 + dy, west, east, pulse, sway, fr)
	for w: Dictionary in wisps:
		var wx := Art.snap(b.position.x + float(w["x"]) * b.size.x / 320.0)
		var wy := float(w["y"]) + dy
		var ww := float(w["w"])
		ci.draw_rect(Rect2(wx + 2, wy, ww - 4, 0.5), PAL[w["col"]])
		Art.boxes(ci, Vector2(wx, wy), "dusk", [[0, 0.5, 4, 0.5], [ww - 4, 0.5, 4, 0.5]])
	for ff: Dictionary in flies:
		var off := float(ff["off"])
		var fx := b.position.x + float(ff["x"]) * b.size.x / 320.0
		var fy := b.position.y + float(ff["y"]) * b.size.y / 180.0
		var p := Vector2(Art.snap(fx + (0.0 if fr else sin(t * 1.3 + off) * 5.0)), Art.snap(fy))
		var cycle := 0.4 if fr else fmod(t + off, 1.6)
		if cycle < 1.15:
			ci.draw_rect(Rect2(p, Vector2(1.5, 1.5)), PAL["gold" if cycle < 0.65 else "apricot"])
		ci.draw_rect(Rect2(p, Art.DOT), PAL["cream" if cycle < 0.65 else "coral"])


static func _crescent(ci: CanvasItem, p: Vector2, bright: bool) -> void:
	# Two arcs, joined at the points. Blue rim on the inside of the crescent.
	for row: int in range(-13, 13):
		var y := row * 0.5
		var d := y + 0.25
		var x := 2.5 - Art.snap(sqrt(42.25 - d * d))
		var end := 5.5 - Art.snap(sqrt(42.25 - d * d))
		ci.draw_rect(Rect2(p.x + x, p.y + y, 3.0, 0.5), PAL["ice"])
		ci.draw_rect(Rect2(p.x + x, p.y + y, 1.5 if absf(d) < 5 else 1.0, 0.5), PAL["cream"])
		ci.draw_rect(Rect2(p.x + end - 0.5, p.y + y, 0.5, 0.5), PAL["sky"])
	Art.boxes(ci, p, "blue" if bright else "deep", [[-6, 0, 0.5, 0.5], [0, -8, 0.5, 0.5], [0, 8, 0.5, 0.5]])


static func _lighthouse(ci: CanvasItem, p: Vector2, pulse: float) -> void:
	Art.boxes(ci, p, "dusk", [[-18, 17, 50, 3], [16, 12, 2, 2], [-5, 2, 10, 1]])
	Art.boxes(ci, p, "night", [[-22, 19, 58, 6], [-16, 25, 44, 3], [-8, 28, 24, 2],
		[-25, 26, 3, 2], [37, 24, 2, 2], [15, 14, 4, 4], [22, 15, 5, 3],
		[-4, 11, 8, 7], [-3.5, 7, 7, 4], [-3, 3, 6, 4], [-2.5, -2, 5, 4], [-3, -3, 6, 1], [-1.5, -4, 3, 1]])
	Art.boxes(ci, p, "plum", [[-18, 17, 16, 0.5], [-3.5, 7, 6, 0.5], [-3, 3, 0.5, 4], [-4, 11, 0.5, 6]])
	Art.boxes(ci, p, "mauve", [[0, -5, 0.5, 1], [-2.5, -3, 3, 0.5]])
	Art.boxes(ci, p, "gold" if pulse > 0.35 else "apricot", [[-1.5, -1, 3, 2]])
	if pulse > 0.52:
		Art.boxes(ci, p, "cream" if pulse > 0.72 else "gold", [[-1, -0.5, 2, 1], [-4, 0, 2, 0.5], [2, 0, 2, 0.5]])


static func _observatory(ci: CanvasItem, p: Vector2) -> void:
	Art.boxes(ci, p, "dusk", [[-15, 0, 36, 3], [-7, -3, 14, 4]])
	Art.disc(ci, p - Vector2(0, 2), 6.5, PAL["dusk"])
	Art.boxes(ci, p, "night", [[-18, 2, 40, 5], [-10, 7, 24, 2]])
	Art.boxes(ci, p, "mauve", [[-2, -8.5, 4, 0.5], [-6, -6, 0.5, 2], [-4, -7.5, 1.5, 0.5], [2, -10, 1.5, 2]])
	Art.boxes(ci, p, "stone", [[3, -11, 2, 1]])
	Art.boxes(ci, p, "apricot", [[-3, -3, 1, 2]])


static func _belfry(ci: CanvasItem, p: Vector2, sway: float, bright: bool) -> void:
	Art.boxes(ci, p, "dusk", [[-27, 30, 62, 5], [21, 22, 7, 2], [-20, 22, 2, 3], [-13, 14, 26, 2], [-14, 0, 28, 1]])
	Art.boxes(ci, p, "night", [[-35, 34, 78, 9], [-25, 43, 58, 3], [-15, 46, 38, 2],
		[-38, 42, 3, 2], [41, 44, 2, 2], [19, 24, 11, 7], [-21, 25, 4, 6], [-11, 16, 22, 16], [-10, 1, 20, 13]])
	Art.boxes(ci, p, "dusk", [[-29, 36, 22, 2], [-11, 16, 0.5, 15], [-10, 1, 0.5, 13], [-6, 3, 12, 11], [-4, 2, 8, 1]])
	Art.boxes(ci, p, "plum", [[-27, 30, 20, 0.5], [-10, 17, 0.5, 8], [-13, 14, 6, 0.5]])
	Art.boxes(ci, p, "deep", [[21, 31, 14, 2], [13, 38, 20, 2], [10.5, 16, 0.5, 15], [7, 14, 6, 0.5], [9.5, 1, 0.5, 13]])
	Art.boxes(ci, p, "wine", [[-1.5, 21, 3, 5], [1, 7, 2, 3]])
	Art.boxes(ci, p, "apricot", [[23, 27, 2, 2], [-1, 22, 2, 3], [-1, 4, 2, 0.5], [-2, 4.5, 4, 3.5]])
	Art.boxes(ci, p, "gold", [[-2, 7, 3, 2], [-3, 9, 6, 1], [-2, 5, 0.5, 2]])
	Art.boxes(ci, p, "cream", [[-0.5, 10, 1, 1], [-1.5, 5, 0.5, 1.5]])
	for row: int in 18:
		var half := Art.snap(12.0 - row * 0.63)
		var y := p.y - 0.5 - row * 0.5
		ci.draw_rect(Rect2(p.x - half, y, 2 * half, 0.5), PAL["night"])
		ci.draw_rect(Rect2(p.x - half, y, 0.5, 0.5), PAL["mauve" if row > 8 else "dusk"])
		ci.draw_rect(Rect2(p.x + half - 0.5, y, 0.5, 0.5), PAL["deep"])
	Art.boxes(ci, p, "mauve", [[-0.5, -13, 1, 4]])
	Art.boxes(ci, p, "stone", [[-2, -12, 4, 0.5]])
	Art.boxes(ci, p, "night", [[-19, 7, 9, 0.5]])
	Art.line(ci, p + Vector2(-19, 7.5), p + Vector2(-19 + sway, 11), PAL["dusk"])
	var lamp := p + Vector2(-19 + sway, 13)
	Art.boxes(ci, lamp, "coral" if bright else "wine", [[-4, 0, 0.5, 0.5], [4, 0, 0.5, 0.5], [0, -4, 0.5, 0.5],
		[0, 4, 0.5, 0.5], [-3, -3, 0.5, 0.5], [3, 3, 0.5, 0.5], [-3, 3, 0.5, 0.5], [3, -3, 0.5, 0.5]])
	Art.boxes(ci, lamp, "night", [[-1.5, -2, 3.5, 4.5]])
	Art.boxes(ci, lamp, "gold", [[-1, -1.5, 2.5, 3.5], [-2.5, 0, 0.5, 0.5], [2.5, 0, 0.5, 0.5]])
	Art.boxes(ci, lamp, "cream", [[0, -1, 1.0 if bright else 0.5, 2]])


static func _sea(ci: CanvasItem, t: float, y: float, west: float, east: float, pulse: float, sway: float, fr: bool) -> void:
	var b := Art.frame(ci)
	var depth := b.end.y - 7.0 - y
	Art.band(ci, y, b.end.y, PAL["night"])
	Art.band(ci, y + 3, y + depth - 3, PAL["deep"], 7)
	Art.band(ci, y + depth - 3, y + depth, PAL["night"], 8)
	Art.band(ci, y + depth, b.end.y, PAL["void"])
	Art.band(ci, y, y + 0.5, PAL["dusk"])
	ci.draw_rect(Rect2(b.position.x, y, 120 - b.position.x, 0.5), PAL["plum"])
	ci.draw_rect(Rect2(236, y, b.end.x - 236, 0.5), PAL["blue"])
	for i: int in roundi(b.size.x / 16.0):
		var wy := y + 3.0 + fmod(i * 5.5, depth - 6)
		var bx := b.position.x + fmod(i * 53.5 + 11, b.size.x - 14.0)
		var drift := 0.0 if fr else Art.snap(sin(t * (0.9 + i % 3 * 0.35) + i * 1.1) * 3.0)
		if absf(bx - 160.0) > 70:
			ci.draw_rect(Rect2(bx + drift, wy, 5 + i % 4 * 2, 0.5), PAL["blue" if bx > 175 or i % 3 == 0 else "dusk"])
	for i: int in 11:
		var ry := y + 2.0 + Art.snap(i * (depth - 4.0) / 10.0)
		var wob := 0.0 if fr else Art.snap(sin(t * 2.9 + i * 0.95) * (1.2 + i * 0.2))
		var half := Art.snap(4.5 - i * 0.3)
		var col: Color = PAL["cream" if i == 0 else ("gold" if i < 4 else ("apricot" if i < 7 else "coral"))]
		ci.draw_rect(Rect2(244 + east + sway + wob - half, ry, half * 2, 0.5), col)
		if i < 10:
			var drift := 0.0 if fr else Art.snap(sin(t * 2.1 + i * 0.8) * (1.4 + i * 0.22))
			ci.draw_rect(Rect2(273 + east + drift - half, ry + 1, half * 2, 0.5), PAL["ice" if i < 3 else ("sky" if i < 6 else "blue")])
		if i < 4 and pulse > 0.42:
			ci.draw_rect(Rect2(36 + west + wob, ry, 5 - i, 0.5), PAL["gold" if i == 0 and pulse > 0.72 else "apricot"])
