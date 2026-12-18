extends RefCounted
## FINALE3 KEEPFIGHT: his dark essence, drawn on the pixel grid (Marwan: "dont make him drop bells but instead something
## else like unique idk rubble dark essence"). The Keeper's own tar (what he climbed out of in the Hollow) wrung out of
## the night: a heavy drop with one cold glint of his eye in it, a splash crown and a pool that lingers, and, for the
## answering toll in the sky, a slow whorl of his dark hanging in the air. 2 px clusters, no hairlines; the danger
## itself stays painted by the hazard (wine fill, rose / cream edge): this is the thing that falls, not the warning.

const D := preload("res://luxel/finale/sky/sky_draw.gd")


static func c(key: String, a: float = 1.0) -> Color:
	var col: Color = LxPalette.color(key)
	col.a = a
	return col


## A falling drop of tar, its tip at `tip` (the drop hangs above it); `speed` 0..1 stretches it and its tail.
static func drop(ci: CanvasItem, tip: Vector2, a: float, clk: float, speed: float) -> void:
	if a <= 0.01:
		return
	var b: Vector2 = tip.round()
	var stretch: int = int(roundf(lerpf(0.0, 8.0, clampf(speed, 0.0, 1.0))))
	var wob: float = roundf(sin(clk * 11.0))
	# the tail it leaves in the dark: stepped, thinning, a few loose beads
	for i: int in 5:
		var y: float = -18.0 - float(stretch) - float(i) * (5.0 + float(stretch) * 0.5)
		var wdt: float = maxf(2.0, 6.0 - float(i) * 1.2)
		ci.draw_rect(Rect2(b + Vector2(-roundf(wdt * 0.5) + (wob if i % 2 == 0 else 0.0), y), Vector2(roundf(wdt), 4.0)), c("void", a * (0.85 - 0.14 * float(i))))
	# the body: a heavy teardrop, round at the bottom, pulled to a point above
	var rows: Array[int] = [2, 2, 4, 4, 6, 6, 8, 8, 10, 10, 10, 10, 8, 6]
	var top: float = -float(rows.size()) * 2.0 - float(stretch)
	for i: int in rows.size():
		var wdt2: float = float(rows[i])
		var y2: float = top + float(i) * 2.0 + (float(stretch) if i > 3 else float(stretch) * float(i) / 4.0)
		ci.draw_rect(Rect2(b + Vector2(-wdt2 * 0.5, y2), Vector2(wdt2, 2.0)), c("void", a))
		if i >= 6 and i <= 11:
			ci.draw_rect(Rect2(b + Vector2(-wdt2 * 0.5 + 2.0, y2), Vector2(maxf(0.0, wdt2 - 4.0), 2.0)), c("night", a))
	# a cold sheen on its lit side and the glint of his eye deep in it
	ci.draw_rect(Rect2(b + Vector2(-4.0, -12.0), Vector2(2.0, 4.0)), c("dusk", a))
	var blink: bool = int(clk * 3.0) % 5 != 0
	if blink:
		ci.draw_rect(Rect2(b + Vector2(0.0, -8.0), Vector2(2.0, 2.0)), c("ice", a))
		ci.draw_rect(Rect2(b + Vector2(2.0, -8.0), Vector2(2.0, 2.0)), c("sky", a * 0.7))


## The landing: a crown of tar thrown up and falling back, then a pool that seeps into the floor (`t` s since landing).
static func splash(ci: CanvasItem, at: Vector2, t: float, clk: float) -> void:
	var b: Vector2 = at.round()
	var fade: float = clampf(1.0 - (t - 0.9) / 0.9, 0.0, 1.0)
	if fade <= 0.0:
		return
	# the pool: stepped ellipse rows, shrinking as it seeps away
	var rx: float = lerpf(26.0, 16.0, clampf(t / 1.8, 0.0, 1.0))
	var ry: float = rx * 0.42
	D.oval(ci, b, rx + 2.0, ry + 2.0, c("wine", 0.65 * fade)) # its rim catches the light: it reads on the night sky
	var y: float = -ry
	while y <= ry:
		var hw: float = roundf(rx * sqrt(maxf(0.0, 1.0 - (y * y) / (ry * ry))) * 0.5) * 2.0
		ci.draw_rect(Rect2(b + Vector2(-hw, roundf(y * 0.5) * 2.0), Vector2(hw * 2.0, 2.0)), c("void", 0.85 * fade))
		y += 2.0
	ci.draw_rect(Rect2(b + Vector2(-roundf(rx * 0.5), -2.0), Vector2(roundf(rx * 0.4), 2.0)), c("dusk", 0.7 * fade))
	# the crown: droplets thrown up and out, falling back by 0.6 s
	if t < 0.7:
		for i: int in 8:
			var ang: float = PI + float(i) * PI / 7.0
			var out: float = 10.0 + 18.0 * t / 0.7
			var up: float = 22.0 * sin(clampf(t / 0.7, 0.0, 1.0) * PI) * (0.6 + 0.4 * float(i % 3) / 2.0)
			var p: Vector2 = (b + Vector2(cos(ang) * out, sin(ang) * out * 0.35 - up)).round()
			ci.draw_rect(Rect2(p, Vector2(2.0, 2.0) if i % 2 else Vector2(4.0, 2.0)), c("void"))
	# a last glint of him sinking back into it
	if t < 1.2 and int(clk * 4.0) % 3 != 0:
		ci.draw_rect(Rect2(b + Vector2(2.0, -2.0), Vector2(2.0, 2.0)), c("ice", fade))


## The whorl that answers his toll across the sky: three slow arms of his dark round a black core with one cold eye.
static func whorl(ci: CanvasItem, at: Vector2, clk: float, a: float = 1.0) -> void:
	var b: Vector2 = (at + Vector2(0.0, -14.0)).round()
	for arm: int in 3:
		for s: int in 7:
			var ang: float = clk * 1.6 + float(arm) * TAU / 3.0 + float(s) * 0.42
			var r: float = 4.0 + float(s) * 2.2
			var p: Vector2 = (b + Vector2.from_angle(ang) * Vector2(r, r * 0.8)).round()
			var sz: float = 4.0 if s < 3 else 2.0
			ci.draw_rect(Rect2(p - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), c("void" if s < 5 else "plum", a * (1.0 - float(s) * 0.09)))
	D.oval(ci, b, 5.0, 4.0, c("void", a))
	ci.draw_rect(Rect2(b + Vector2(-1.0, -1.0), Vector2(2.0, 2.0)), c("ice", a))
