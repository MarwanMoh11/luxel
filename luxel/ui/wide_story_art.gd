extends RefCounted
## Half-unit story panels. The eight distant silhouettes return in the credits
## in the same order, with their biome lamps lit.
const Art := preload("res://luxel/ui/wide_screen_art.gd")
const PAL := LxPalette.PAL
const SKYLINE := [
	[[-12, -9, 28, 9], [-6, -11, 16, 2], [-2, -14, 5, 3], [-1, -15, 3, 1]],
	[[-15, -7, 6, 7], [-7, -7, 6, 7], [1, -7, 6, 7], [9, -7, 6, 7], [-2, -13, 5, 6], [-3, -13.5, 7, 0.5]],
	[[-13, -7, 28, 7], [-9, -10, 20, 3], [-6, -12, 14, 2], [-3, -14, 8, 2]],
	[[-13, -7, 28, 7], [-7, -10, 16, 3], [-6, -11, 14, 1], [-4, -13, 10, 2], [-2, -14, 6, 1]],
	[[-14, -8, 30, 8], [-10, -10, 22, 2], [-5, -13, 12, 3], [-2, -15, 6, 2]],
	[[-14, -8, 12, 8], [3, -8, 12, 8], [-3, -13, 6, 6], [-3.5, -14, 7, 1]],
	[[-13, -7, 10, 7], [5, -7, 10, 7], [-1, -14, 4, 7], [0, -15, 2, 1]],
	[[-15, -7, 32, 7], [-10, -9, 22, 2], [-5, -14, 3, 6], [4, -14, 3, 6], [-2, -13, 6, 2]],
]


static func intro(ci: CanvasItem, t: float) -> void:
	var b := Art.frame(ci)
	var offset := roundf(Art.extra(ci).y * 0.6)
	var fr := LxHudFx.flash_reduced()
	ci.draw_rect(b, PAL["void"])
	if t >= 7.5:
		LxIntroArt.draw_arrival_beat(ci, t, t - 7.5)
		return
	Art.stars(ci, t, 123 + offset, 30, 73)
	Art.band(ci, 138 + offset, b.end.y - 16, PAL["night"], 2)
	Art.band(ci, b.end.y - 16, b.end.y, PAL["void"], 3)
	if t < 2.5:
		Art.band(ci, 130 + offset, 138 + offset, PAL["plum" if t < 1.125 else "dusk"], 3)
		var p := Vector2(160, 126 + offset)
		for i: int in 2:
			var u := fmod(t * (0.42 if fr else 0.72) + i * 0.5, 1.0)
			var r := Art.snap(lerpf(8, 52 + offset, 1.0 - (1.0 - u) * (1.0 - u)))
			LxEndingArt._draw_pixel_ring(ci, p, r, 28, LxPalette.fade_step(1.0 - u * 0.85, "gold" if u < 0.42 else "apricot"))
		Art.boxes(ci, p, "night", [[-18, 12, 36, 5], [-12, 9, 24, 4], [-7, -2, 14, 14], [-9, -3, 18, 2],
			[-6, -6, 12, 3], [-5, -8, 10, 2], [-4, -10, 8, 2], [-3, -11.5, 6, 1.5], [-2, -14, 4, 2.5], [-1, -17, 2, 3]])
		Art.boxes(ci, p, "dusk", [[-8, -3, 16, 0.5], [-5, -7, 10, 0.5], [-6, 10, 12, 0.5], [-7, -1, 0.5, 9]])
		Art.boxes(ci, p, "void", [[-3, -1, 6, 6], [-2.5, -1.5, 5, 0.5], [-2, -2, 4, 0.5]])
		var bell := p + Vector2(0 if fr else Art.snap(sin(t * 7)), 0)
		Art.boxes(ci, bell, "apricot", [[-1, -1, 2, 0.5], [-1.5, -0.5, 3, 2.5], [-2, 1.5, 4, 1], [-2.5, 2, 5, 0.5]])
		Art.boxes(ci, bell, "gold", [[-1, 0, 0.5, 1.5], [-0.5, 2.5, 1, 0.5]])
	elif t < 5.0:
		skyline(ci, 148 + offset, t, false)
	else:
		var p := Vector2(160, 128 + offset)
		var u := clampf((t - 5) / 1.5, 0.0, 1.0)
		if u < 0.94:
			var r := Art.snap(lerpf(6, 44 + offset, 1.0 - pow(1.0 - u, 2.0)))
			LxEndingArt._draw_pixel_ring(ci, p, r, 30, LxPalette.fade_step(1.0 - u * 0.85, "cream" if u < 0.25 else "gold"))
			if r > 12: LxEndingArt._draw_pixel_ring(ci, p, r - 6, 22, LxPalette.fade_step(1.0 - u, "apricot"))
		var bright := fr or fmod(t * 2.8, 1.0) < 0.58
		var drift := 0.0 if fr else Art.snap(sin(t * 2.2))
		Art.lamp(ci, p, bright, drift * 0.5)
		Art.boxes(ci, p, "plum", [[-4 + drift, 10, 9, 0.5], [-2 - drift, 13, 5, 0.5]])
		Art.boxes(ci, p, "apricot", [[-1 + drift, 10, 3, 0.5]])
		LxEndingArt._draw_pixel_ring(ci, p, 6, 8, PAL["coral" if bright else "wine"])
		for i: int in 6:
			var age := fmod((t - 5.0) * (0.45 if fr else 0.70) + i * 0.19, 1.0)
			var d := Vector2(sin(t * 2.1 + i * 1.4) * (10 + age * 12), -4 - age * 34)
			ci.draw_rect(Rect2(p + d.snapped(Art.DOT), Art.DOT), PAL["gold" if i % 2 else "cream"])


static func skyline(ci: CanvasItem, y: float, t: float, credits: bool) -> void:
	var b := Art.frame(ci)
	var fr := LxHudFx.flash_reduced()
	if credits:
		Art.band(ci, y, b.end.y, PAL["void"], 4)
	else:
		Art.band(ci, y, y + 0.5, PAL["deep"])
		Art.band(ci, y + 3, y + 3.5, PAL["dusk"], 5)
		Art.band(ci, y + 5, y + 5.5, PAL["deep"], 9)
	for i: int in 8:
		var p := Vector2(Art.snap(b.position.x + b.size.x * (i + 0.5) / 8), y)
		var h := float([15, 14, 14, 14, 15, 14, 15, 14][i])
		var lamp := p - Vector2(0, h)
		var age := t - 2.75 - i * 0.24
		var lit := credits or age < 0
		Art.boxes(ci, p, "dusk", SKYLINE[i])
		Art.boxes(ci, lamp, "plum", [[-1.5, 0, 3, 0.5], [-1.5, 0.5, 0.5, 2]])
		if i == 5: Art.boxes(ci, p, "coral" if lit else "wine", [[-2, -6, 5, 5]])
		if i == 6: Art.boxes(ci, p, "deep", [[-3, -5, 8, 4]])
		if lit:
			var bright := fr or fmod(t * (1.6 if credits else 3.0) + i * 0.4, 1.0) < 0.6
			var glow: Color = LxBiomePalette.col(i + 1, "glow") if credits else PAL["gold" if bright else "apricot"]
			if credits:
				ci.draw_rect(Rect2(lamp - Vector2(0, 5), Vector2(0.5, 5)), LxBiomePalette.col(i + 1, "hi"))
				if Lx.state != null and bool(Lx.state.story_flags.get("disc_all_%d" % (i + 1), false)):
					Art.spark(ci, lamp - Vector2(0, 9), PAL["cream"], glow)
			else:
				ci.draw_rect(Rect2(lamp - Vector2(0.5, 1), Vector2(1.5, 1.5)), glow)
			ci.draw_rect(Rect2(lamp - Vector2(0, 0.5), Art.DOT), PAL["cream"] if bright else glow)
			var drift := 0.0 if fr else Art.snap(sin(t * 2.4 + i * 1.1))
			ci.draw_rect(Rect2(p.x - 1 + drift, y + 2, 3, 0.5), glow)
			if not credits: ci.draw_rect(Rect2(p.x - drift, y + 4 + i % 2 * 2, 2, 0.5), PAL["apricot" if bright else "wine"])
		elif age < 0.3:
			ci.draw_rect(Rect2(lamp, Vector2.ONE), PAL["coral" if age < 0.15 else "wine"])
			ci.draw_rect(Rect2(lamp - Vector2(0, Art.snap(3 + age * 20)), Art.DOT), PAL["mauve"])
		else:
			ci.draw_rect(Rect2(lamp, Vector2.ONE), PAL["void"])


static func credits(ci: CanvasItem, t: float) -> void:
	var b := Art.frame(ci)
	ci.draw_rect(b, PAL["void"])
	Art.stars(ci, t, b.end.y - 42, 34, 73)
	Art.band(ci, b.end.y - 34, b.end.y, PAL["night"], 3)
	skyline(ci, b.end.y - 16, t, true)
	var fr := LxHudFx.flash_reduced()
	for i: int in 14:
		var left := i % 2 == 0
		var x := b.position.x + 8 + (i * 13) % 38 if left else b.end.x - 46 + (i * 17) % 38
		var y := b.end.y - 28 - fmod((0.0 if fr else t * (7 + i % 3 * 2.5)) + i * 23, b.size.y - 32)
		var p := Vector2(Art.snap(x + (0.0 if fr else sin(t * 1.15 + i * 1.3) * 4)), Art.snap(y))
		var cycle := 0.4 if fr else fmod(t + i * 0.47, 1.8)
		var glow := LxBiomePalette.col(i % 8 + 1, "glow" if cycle < 1.25 else "hi")
		if cycle < 0.7: Art.spark(ci, p, PAL["cream"], glow)
		else: ci.draw_rect(Rect2(p, Art.DOT), glow)


static func death(ci: CanvasItem, panel: Rect2) -> void:
	var b := Art.frame(ci)
	var top := b.position.y + 16
	var end := b.end.y - 18
	Art.band(ci, b.position.y, top, PAL["void"])
	Art.band(ci, end, b.end.y, PAL["void"], 5)
	for side: int in 2:
		var x := b.position.x if side == 0 else b.end.x - 22
		ci.draw_rect(Rect2(x, top, 22, end - top), PAL["void"])
		var edge := x + 22 if side == 0 else x - 1
		for row: int in range(0, floori(end - top), 3):
			ci.draw_rect(Rect2(edge, top + row, 1, 1), PAL["void"])
			ci.draw_rect(Rect2(edge + (2 if side == 0 else -2), top + row + 1.5, 1, 1), PAL["void"])
	ci.draw_rect(Rect2(panel.position + Vector2(3, 3), panel.size), PAL["void"])
	ci.draw_rect(panel.grow(0.5), PAL["void"])


static func results(ci: CanvasItem, panel: Rect2, t: float) -> void:
	var b := Art.frame(ci)
	ci.draw_rect(b, PAL["void"])
	Art.band(ci, b.end.y - 32, b.end.y, PAL["night"], 1)
	Art.stars(ci, t, b.end.y - 38, 32, 79)
	ci.draw_rect(Rect2(panel.position + Vector2(3, 3), panel.size), PAL["void"])


static func burst(ci: CanvasItem, p: Vector2, r: float) -> void:
	Art.disc(ci, p, r, PAL["cream"], 1.5)
	if r > 4: Art.disc(ci, p, r - 3, PAL["gold"], 1)
	if r > 9: Art.disc(ci, p, r - 7, PAL["apricot"], 0.5)


static func dawn(ci: CanvasItem, t: float, islands: Array[Vector2], motes: Array[Dictionary]) -> void:
	var b := Art.frame(ci)
	var rise := clampf(t / 4.2, 0.0, 1.0)
	var top := b.position.y + 16
	var horizon := Art.snap(122 + Art.extra(ci).y * 0.42)
	var colours := ["deep" if rise > 0.35 else "night", "blue" if rise > 0.45 else "deep",
		"sky" if rise > 0.58 else ("blue" if rise > 0.25 else "dusk"), "coral" if rise > 0.30 else "plum",
		"apricot" if rise > 0.28 else "coral", "gold" if rise > 0.42 else "apricot"]
	for i: int in 6:
		var y := Art.snap(lerpf(top, horizon, i / 6.0))
		Art.band(ci, y, Art.snap(lerpf(top, horizon, (i + 1) / 6.0)), PAL[colours[i]], i)
	Art.stars(ci, t, top + 44, 26, 67, rise * 1.15)
	var sun := Vector2(160, horizon + Art.snap(lerpf(6, -34, rise)))
	for i: int in 7:
		var angle := PI * (-0.88 + i * 0.76 / 6.0) + sin(t * 0.6 + i) * 0.03
		for d: int in range(26, int(34 + rise * 48 + (8 if i % 2 == 0 else 0)), 4):
			var ray := (sun + Vector2.from_angle(angle) * d).snapped(Art.DOT)
			ci.draw_rect(Rect2(ray, Vector2(1.5 if d < 46 else 0.5, 0.5)), PAL["gold" if rise > 0.45 else "apricot"])
	Art.disc(ci, sun, 25, PAL["apricot"])
	Art.disc(ci, sun, 18, PAL["gold"])
	Art.disc(ci, sun, 11, PAL["cream"])
	if rise > 0.35 and Lx.state != null:
		var all_lit := true
		for i: int in 8:
			if not Lx.state.story_flags.get("disc_all_%d" % (i + 1), false): all_lit = false
		if all_lit:
			for i: int in 8:
				var p := sun + Vector2.from_angle(PI * (-0.85 + i * 0.1)) * 33
				Art.spark(ci, p.snapped(Art.DOT), PAL["cream"], LxBiomePalette.col(i + 1, "glow"))
	if rise > 0.45:
		for i: int in 3:
			var x := b.position.x - 12 + fmod(24 + i * b.size.x * 0.27 + t * (10.5 + i * 2.2), b.size.x + 24)
			var y := top + 26 + i * 11 + sin(t * 2.2 + i * 1.7) * 3
			Art.bird(ci, Vector2(Art.snap(x), Art.snap(y)), -1 if fmod(t * 3.2 + i * 0.35, 1.0) < 0.5 else 1)
	for cl: Array in [[22, 54, 46, 2.2, "rose"], [214, 48, 52, 1.9, "rose"], [86, 74, 40, 2.6, "apricot"],
			[242, 78, 44, 2.3, "apricot"], [36, 94, 38, 3.0, "gold"]]:
		var x := b.position.x + float(cl[0]) * b.size.x / 320 + t * float(cl[3]) - 20
		var y := top + (float(cl[1]) - 16) * (horizon - top) / 106.0
		var p := Vector2(Art.snap(x), Art.snap(y))
		var w := float(cl[2])
		Art.boxes(ci, p, cl[4], [[8, -2, w - 16, 0.5], [6, -1.5, w - 12, 1.5]])
		Art.boxes(ci, p, "apricot", [[2, 0, w - 4, 2]])
		Art.boxes(ci, p, "gold", [[0, 2, w, 0.5]])
		Art.boxes(ci, p, "cream", [[8, 2, w - 16, 0.5]])
	_sea(ci, t, b, horizon, rise)
	for i: int in islands.size():
		var x := 160 + (islands[i].x - 160) * b.size.x / 320.0
		LxEndingArt._draw_dawn_island(ci, i, Vector2(roundf(x), roundf(horizon - 122 + islands[i].y)), t)
	var cliff := Vector2(floorf(b.position.x), floorf(b.end.y) - 180)
	_wick(ci, cliff, t)
	for m: Dictionary in motes:
		var x := b.position.x + fposmod((0.5 + cos(float(m["angle"])) * 0.44) * b.size.x + t * 8, b.size.x)
		var y := horizon - 2 - fmod(t * float(m["speed"]) * 0.4 + float(m["phase"]) * 80, horizon - top - 10)
		Art.spark(ci, Vector2(Art.snap(x), Art.snap(y)), PAL["cream"], PAL[m["color"]])
	var receipts := LxSold.current().get_dawn_receipts()
	for i: int in mini(receipts.size(), 12):
		var u := (t - 1.1 - i * 0.28) / 2.2
		if u < 0: continue
		var p := (cliff + Vector2(27, 145)).lerp(Vector2(160 + (i % 5 - 2) * 26, 59), minf(1, u))
		p.y -= sin(minf(1, u) * PI) * 18
		Art.spark(ci, p.snapped(Art.DOT), PAL["cream"], PAL["gold"])


static func _sea(ci: CanvasItem, t: float, b: Rect2, horizon: float, rise: float) -> void:
	var depth := b.end.y - 16 - horizon
	Art.band(ci, horizon, horizon + 12, PAL["deep"])
	Art.band(ci, horizon + 12, b.end.y, PAL["night"], 2)
	Art.band(ci, b.end.y - 28, b.end.y, PAL["void"], 5)
	Art.band(ci, horizon, horizon + 0.5, PAL["coral"])
	ci.draw_rect(Rect2(88, horizon, 144, 0.5), PAL["gold"])
	for i: int in roundi(b.size.x / 17):
		var y := horizon + 3 + fmod(i * 7.5, depth - 8)
		var x := b.position.x + fmod(i * 53 + 17, b.size.x - 18) + Art.snap(sin(t * (1.2 + i % 3 * 0.4) + i) * 3)
		ci.draw_rect(Rect2(x, y, 4 + i % 4 * 2, 0.5), PAL["blue" if y < horizon + 20 else "deep"])
	for i: int in 11:
		var y := horizon + 2 + Art.snap(i * (depth - 10) / 10)
		var half := Art.snap((9.0 + i * 2.3) * (0.45 + 0.55 * rise))
		var wob := Art.snap(sin(t * 2.6 + i * 0.9) * (1.5 + i * 0.35))
		ci.draw_rect(Rect2(160 - half + wob, y, half * 2, 0.5), PAL["gold" if i < 6 else "apricot"])
		if i < 7: ci.draw_rect(Rect2(160 - Art.snap(half * 0.5) - wob, y, half, 0.5), PAL["cream"])


## Draw the cliff at the left edge, with Pip and the returned lights attached to Wick.
static func _wick(ci: CanvasItem, offset: Vector2, t: float) -> void:
	ci.draw_set_transform(offset)
	var p := Vector2(0, 149)
	Art.boxes(ci, p, "void", [[0, 3, 32, 12], [0, 0, 26, 4], [10, -1, 12, 2], [15, -13, 2, 3], [20, -13, 2, 3],
		[16, -10, 6, 4], [15, -6, 8, 6], [13, -3, 2, 4], [22, -5, 3, 2]])
	Art.boxes(ci, p, "night", [[0, 1, 25, 2], [26, 4, 5, 2], [14, -1, 8, 1], [16, -4, 3, 3], [25, -5, 4, 5]])
	Art.boxes(ci, p, "plum", [[0, 0, 13, 0.5], [14, -3, 0.5, 3], [15, -6, 0.5, 3], [16, -10, 0.5, 4]])
	Art.boxes(ci, p, "apricot", [[13, 0, 13, 0.5], [26, 3, 6, 0.5], [31.5, 3, 0.5, 5],
		[16.5, -12, 0.5, 2], [17, -10, 4, 0.5], [22.5, -4, 0.5, 4], [25, -4, 4, 3]])
	Art.boxes(ci, p, "gold", [[16, -13, 1, 0.5], [21.5, -12, 0.5, 6], [22.5, -6, 0.5, 2],
		[23, -5, 2, 0.5], [25.5, 0, 0.5, 3], [26, -4, 2, 2]])
	Art.boxes(ci, p, "cream", [[21, -13, 1, 0.5], [26, -3, 1, 1]])
	if LxHudFx.flash_reduced() or fmod(t * 2.8, 1.0) < 0.55:
		Art.boxes(ci, p, "gold", [[24, -3, 0.5, 0.5], [29, -3, 0.5, 0.5], [27, -6, 0.5, 0.5]])
	LxPipStoryFx.draw_ending_pip(ci, t)
	ci.draw_set_transform(Vector2.ZERO)


static func landmark(ci: CanvasItem, p: Vector2, i: int) -> void:
	# Narrow sunward rims and the foot of each building down to its own islet.
	match i:
		0: Art.boxes(ci, p, "dusk", [[-4, -13, 7.5, 0.5], [-3, -12, 0.5, 8], [-1, -15.5, 2, 0.5]])
		1: Art.boxes(ci, p, "night", [[-2, -4, 5, 3], [-2.5, -2, 6, 1]])
		2: Art.boxes(ci, p, "teal", [[-5, -16, 8, 0.5], [-6, -14, 1, 1], [-7, -13, 0.5, 3]])
		3: Art.boxes(ci, p, "night", [[-6, -4, 12, 2], [-4, -12, 8, 0.5]])
		4: Art.boxes(ci, p, "deep", [[-5, -4, 10, 1], [-3, -13, 1, 1], [-4, -12, 0.5, 3]])
		5: Art.boxes(ci, p, "night", [[-5, -4, 10, 3], [-5, -1, 3, 1], [2, -1, 3, 1]])
		6: Art.boxes(ci, p, "deep", [[-3, -4, 6, 3], [-5, -1, 10, 1], [-2, -13, 0.5, 5]])
		7: Art.boxes(ci, p, "night", [[-6, -4, 3, 3], [3, -4, 3, 3], [-3, -16, 6, 0.5]])


static func death_crest(ci: CanvasItem) -> void:
	Art.panel(ci, Rect2(152, 27, 17, 15), "void", "coral", "night")
	var p := Vector2(160, 34)
	Art.boxes(ci, p, "night", [[-2, -2, 5, 5]])
	Art.boxes(ci, p, "mauve", [[-1, -4, 3, 0.5], [-1.5, -3.5, 0.5, 1], [2, -3.5, 0.5, 1],
		[-3, -2.5, 7, 0.5], [-2, -2, 0.5, 5], [2.5, -2, 0.5, 5], [-3, 3, 7, 0.5], [-2, 3.5, 5, 0.5]])


static func rank_ribbon(ci: CanvasItem, style: Array) -> void:
	Art.panel(ci, Rect2(104, 44, 112, 8), style[1], style[0], "night")
	Art.panel(ci, Rect2(122, 39, 76, 17), style[1], style[0], "night")
	Art.boxes(ci, Vector2(104, 44), "dusk", [[0, 3, 1, 2], [111, 3, 1, 2]])
	Art.boxes(ci, Vector2(123, 40), style[2], [[0, 0, 1, 0.5], [73, 0, 1, 0.5], [0, 14.5, 1, 0.5], [73, 14.5, 1, 0.5]])
