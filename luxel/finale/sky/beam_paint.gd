extends RefCounted
## BEAM2: the two beams, the clash ball, his mouth's cold glow and the muzzle flare (port of the approved mock,
## docs/fullgame/opengame/work/finale3/beam2/mock/beamlib.py + scene.py; Marwan Dec 18: "apply in the real game").
## Shapes only, never rectangles: each beam tapers at its source and flares toward the clash, its two edges wave on
## different phases, bulges travel along it, flame tongues peel off, bright ripples scroll, every end is a dome.
## Wick's beam is green (Pip is in it); his is dark with a flickering ice edge and wells up out of his whole mouth.
## t: the mock's frame clock (12 per second, float, for flowing motion); ti: its whole frames (for flicker).

const Px := preload("res://luxel/finale/sky/beam_px.gd")


## Half-widths (left, right) at row y and how far along (0 at the source, 1 at the clash).
static func profile(y: float, y_src: int, y_end: int, w: float, t: float, dirn: int, sd: float, dd: float = 1.0) -> Vector3:
	var L: float = maxf(1.0, absf(float(y_end - y_src)))
	var s: float = absf(y - float(y_src)) / L
	var base: float = w * (0.35 + 0.65 * pow(s, 0.6))
	var flow: float = (y - float(y_src)) * float(dirn)
	var bulge: float = 0.0
	for k: int in 2: # two bulges travel toward the clash
		var pos: float = fposmod(t * 7.0 + float(k) * L * 0.5 + sd, L + 20.0) - 10.0
		bulge += 2.2 * exp(-pow((flow - pos) / 5.0, 2.0))
	var wl: float = base + bulge + 1.3 * sin(flow * 0.45 - t * 1.9 + sd) + 0.8 * sin(flow * 0.17 - t * 0.7)
	var wr: float = base + bulge + 1.3 * sin(flow * 0.41 - t * 2.1 + sd + 2.0) + 0.8 * sin(flow * 0.21 - t * 0.9 + 1.0)
	return Vector3(maxf(1.0, roundf(wl * dd) / dd), maxf(1.0, roundf(wr * dd) / dd), s)


## 0 at the very end, 1 once L rows in: a round cap instead of a flat cut.
static func dome(dist: float, L: float) -> float:
	if dist >= L:
		return 1.0
	return sqrt(maxf(0.0, 1.0 - pow((L - dist) / L, 2.0)))


static func _row(ci: CanvasItem, x: int, y: int, wl: float, wr: float, cols: Array, fr: Array) -> void:
	for i: int in cols.size():
		var l: int = maxi(0, roundi(wl * float(fr[i])))
		var r: int = maxi(0, roundi(wr * float(fr[i])))
		ci.draw_rect(Rect2(x - l, y, l + r + 1, 1), cols[i])


## The beam's centre on row y (its source and its far end may sit at different x when one of them moves).
static func _cx(y: int, a: Vector2i, b: Vector2i) -> int:
	if a.y == b.y:
		return a.x
	return roundi(lerpf(float(a.x), float(b.x), clampf(float(y - a.y) / float(b.y - a.y), 0.0, 1.0)))


static func _tongues(ci: CanvasItem, a: Vector2i, b: Vector2i, y0: int, y1: int, src_y: int, end_y: int, w: float, t: float,
		ti: int, cols: Array, dirn: int, n: int, sd: int, psd: float, flare: bool) -> void:
	var r := Px.rng(sd * 1000 + ti / 2)
	for _i: int in n:
		var y: int = r.randi_range(mini(y0, y1), maxi(y0, y1))
		var pr: Vector3 = _dark_prof(y, src_y, end_y, w, t) if flare else profile(y, src_y, end_y, w, t, dirn, psd)
		var side: int = -1 if r.randi() % 2 == 0 else 1
		var x: int = _cx(y, a, b) + (int(pr.y) + 1 if side > 0 else -int(pr.x) - 1)
		var ln: int = r.randi_range(2, 4)
		for j: int in ln: # a little flame licking out and back along the flow
			Px.dot(ci, x + side * (j / 2), y - dirn * j, cols[0] if j < ln - 1 else cols[1])


## Wick's beam: from the lantern (src) up to the clash (top), green because Pip is in it.
static func gold_beam(ci: CanvasItem, src: Vector2i, top: Vector2i, w: float, t: float, ti: int) -> void:
	if top.y >= src.y:
		return
	var cols: Array = [Px.c("jade"), Px.c("lime"), Px.c("gold"), Px.c("mint"), Px.c("cream")]
	if Px.fine() > 1.0:
		_gold_fine(ci, src, top, w, t, cols, Px.fine())
		_tongues(ci, src, top, top.y, src.y - 4, src.y, top.y, w, t, ti, [Px.c("lime"), Px.c("jade")], -1, 6, 1, 0.0, false)
		return
	for y: int in range(top.y - 3, src.y + 1):
		var pr: Vector3 = profile(maxi(top.y, y), src.y, top.y, w, t, -1, 0.0)
		var k: float = dome(float(y - (top.y - 3)), 7.0) # round head at the far end
		var wl: float = roundf(pr.x * k)
		var wr: float = roundf(pr.y * k)
		if wl + wr <= 0.0:
			continue
		var ring: bool = fposmod(float(src.y - y) - t * 3.0, 9.0) < 2.0 # bright flow ripples
		_row(ci, _cx(y, src, top), y, wl, wr, cols, [1.0, 0.82, 0.6, 0.38 + (0.12 if ring else 0.0), 0.18 + (0.1 if ring else 0.0)])
	_tongues(ci, src, top, top.y, src.y - 4, src.y, top.y, w, t, ti, [Px.c("lime"), Px.c("jade")], -1, 6, 1, 0.0, false)


static func _dark_prof(y: float, mouth_y: int, bot: int, w: float, t: float, dd: float = 1.0) -> Vector3:
	var pr: Vector3 = profile(y, mouth_y, bot, w + 2.0, t, 1, 3.0, dd)
	var flare: float = maxf(0.0, 12.0 - (y - float(mouth_y))) # leaves the full width of his mouth, then gathers
	return Vector3(maxf(pr.x, roundf((pr.x + flare * 0.8) * dd) / dd), maxf(pr.y, roundf((pr.y + flare * 0.8) * dd) / dd), pr.z)


## His beam: wells up out of his throat as a dome across his whole mouth, down to the clash (bot).
static func dark_beam(ci: CanvasItem, mouth: Vector2i, bot: Vector2i, w: float, t: float, ti: int) -> void:
	if bot.y <= mouth.y:
		return
	var ice: Color = Px.c("ice")
	var D: Array = [Px.c("night"), Px.c("sky"), Px.c("blue"), Px.c("deep"), Px.c("void")]
	if Px.fine() > 1.0:
		_dark_fine(ci, mouth, bot, w, t, ti, D, ice, Px.fine())
		_tongues(ci, mouth, bot, mouth.y + 4, bot.y, mouth.y, bot.y, w, t, ti, [Px.c("sky"), Px.c("ice")], 1, 6, 2, 3.0, true)
		return
	for y: int in range(mouth.y - 6, bot.y + 1):
		var pr: Vector3 = _dark_prof(maxi(mouth.y, y), mouth.y, bot.y, w, t)
		var k: float = dome(float(y - (mouth.y - 6)), 9.0)
		var wl: float = roundf(pr.x * k)
		var wr: float = roundf(pr.y * k)
		if wl + wr <= 0.0:
			continue
		var ring: bool = fposmod(float(y - mouth.y) - t * 3.0, 9.0) < 2.0
		var x: int = _cx(y, mouth, bot)
		_row(ci, x, y, wl + 1.0, wr + 1.0, D, [1.0, 0.86, 0.7 if ring else 0.62, 0.5, 0.32])
		if (y + ti) % 3 == 0:
			Px.dot(ci, x - int(wl), y, ice)
		if (y + ti + 1) % 3 == 0:
			Px.dot(ci, x + int(wr), y, ice)
	_tongues(ci, mouth, bot, mouth.y + 4, bot.y, mouth.y, bot.y, w, t, ti, [Px.c("sky"), Px.c("ice")], 1, 6, 2, 3.0, true)


# ---- WIDE LOOK: the beams' rows on the 2x art grid (half a world px); same shapes, finer steps -------------------

static func _cxf(y: float, a: Vector2i, b: Vector2i, dd: float) -> float:
	var x: float = float(a.x)
	if a.y != b.y:
		x = lerpf(float(a.x), float(b.x), clampf((y - float(a.y)) / float(b.y - a.y), 0.0, 1.0))
	return roundf((x + 0.5) * dd) / dd # the beam's centre line (classic: the middle of pixel column x)


static func _row_fine(ci: CanvasItem, xc: float, y: float, wl: float, wr: float, cols: Array, fr: Array, dd: float) -> void:
	var u: float = 1.0 / dd
	for i: int in cols.size():
		var l: float = maxf(0.0, roundf(wl * float(fr[i]) * dd) * u)
		var r: float = maxf(0.0, roundf(wr * float(fr[i]) * dd) * u)
		ci.draw_rect(Rect2(xc - u * 0.5 - l, y, l + r + u, u), cols[i])


static func _gold_fine(ci: CanvasItem, src: Vector2i, top: Vector2i, w: float, t: float, cols: Array, dd: float) -> void:
	var u: float = 1.0 / dd
	for row: int in range(roundi(float(top.y - 3) * dd), roundi(float(src.y + 1) * dd)):
		var y: float = float(row) * u
		var pr: Vector3 = profile(maxf(float(top.y), y), src.y, top.y, w, t, -1, 0.0, dd)
		var k: float = dome(y - float(top.y - 3), 7.0)
		var wl: float = roundf(pr.x * k * dd) * u
		var wr: float = roundf(pr.y * k * dd) * u
		if wl + wr <= 0.0:
			continue
		var ring: bool = fposmod(float(src.y) - y - t * 3.0, 9.0) < 2.0
		_row_fine(ci, _cxf(y, src, top, dd), y, wl, wr, cols, [1.0, 0.82, 0.6, 0.38 + (0.12 if ring else 0.0), 0.18 + (0.1 if ring else 0.0)], dd)


static func _dark_fine(ci: CanvasItem, mouth: Vector2i, bot: Vector2i, w: float, t: float, ti: int, D: Array, ice: Color, dd: float) -> void:
	var u: float = 1.0 / dd
	for row: int in range(roundi(float(mouth.y - 6) * dd), roundi(float(bot.y + 1) * dd)):
		var y: float = float(row) * u
		var pr: Vector3 = _dark_prof(maxf(float(mouth.y), y), mouth.y, bot.y, w, t, dd)
		var k: float = dome(y - float(mouth.y - 6), 9.0)
		var wl: float = roundf(pr.x * k * dd) * u
		var wr: float = roundf(pr.y * k * dd) * u
		if wl + wr <= 0.0:
			continue
		var ring: bool = fposmod(y - float(mouth.y) - t * 3.0, 9.0) < 2.0
		var xc: float = _cxf(y, mouth, bot, dd)
		_row_fine(ci, xc, y, wl + u, wr + u, D, [1.0, 0.86, 0.7 if ring else 0.62, 0.5, 0.32], dd)
		var fy: int = floori(y)
		if (fy + ti) % 3 == 0: # the flickering ice edge: one art px inside the outer band
			ci.draw_rect(Rect2(xc - u * 0.5 - wl, y, u, u), ice)
		if (fy + ti + 1) % 3 == 0:
			ci.draw_rect(Rect2(xc + u * 0.5 + wr - u, y, u, u), ice)


## A jagged bolt of 4 steps (ice on his side, lime on Wick's).
static func _bolt(ci: CanvasItem, o: Vector2, ang: float, L: float, col: Color, r: RandomNumberGenerator) -> void:
	var pts: Array = [Vector2i(o.round())]
	for i: int in range(1, 5):
		var d: float = L * float(i) / 4.0
		var j: float = float(r.randi_range(-3, 3))
		pts.append(Vector2i(roundi(o.x + cos(ang) * d - sin(ang) * j), roundi(o.y + sin(ang) * d + cos(ang) * j)))
	Px.polyline(ci, pts, col)


static func _blob(ci: CanvasItem, o: Vector2, rr: float, col: Color, wob: float, t: float) -> void:
	var pts := PackedVector2Array()
	for i: int in 20:
		var a: float = float(i) * TAU / 20.0
		var q: float = rr + wob * sin(a * 3.0 + t * 1.3) + wob * 0.6 * sin(a * 5.0 - t * 0.9)
		pts.append(Vector2(roundf(o.x + cos(a) * q), roundf(o.y + sin(a) * q * 0.92)))
	Px.poly(ci, pts, col)


## The clash: a wobbling blob in layers, rotating spikes (ice his side, lime Wick's), his dark tongues wrapping its top,
## lightning and debris. Its size and place say who is winning; lean tips the spikes' split (+ his way, - Wick's).
static func ball(ci: CanvasItem, o: Vector2, R: float, t: float, ti: int, lean: float, calm: bool) -> void:
	var r := Px.rng(ti / 2)
	var ang_set: Array = [-160, -130, -50, -20, 20, 50, 130, 160]
	for _i: int in (2 if calm else 4):
		var ang: float = deg_to_rad(float(ang_set[r.randi() % ang_set.size()]))
		_bolt(ci, o, ang, R + 14.0 + float(r.randi_range(0, 14)), Px.c("ice") if sin(ang) < 0.0 else Px.c("lime"), r)
	var n: int = 12
	var rot: float = float(ti / 2) * (PI / float(n))
	for i: int in n:
		var a: float = rot + float(i) * TAU / float(n)
		var L: float = R + 5.0 + (5.0 if i % 2 == 0 else 0.0) + float(r.randi_range(0, 2))
		var tip := Vector2(o.x + cos(a) * L, o.y + sin(a) * L)
		var b1 := Vector2(o.x + cos(a - 0.22) * (R - 1.0), o.y + sin(a - 0.22) * (R - 1.0))
		var b2 := Vector2(o.x + cos(a + 0.22) * (R - 1.0), o.y + sin(a + 0.22) * (R - 1.0))
		Px.tri(ci, b1, tip, b2, Px.c("ice") if sin(a) + lean < 0.0 else Px.c("lime"))
	_blob(ci, o, R, Px.c("lime"), 1.6, t)
	_blob(ci, o, R - 2.0, Px.c("mint"), 1.2, t)
	_blob(ci, o, R - 4.0, Px.c("cream"), 0.8, t)
	_blob(ci, o, maxf(2.0, floorf(R / 2.0) - 1.0), Px.c("white"), 0.5, t)
	for i: int in 5: # his dark energy wraps over the top of the ball
		var a: float = deg_to_rad(205.0 + float(i) * 32.0 + 8.0 * sin(t * 0.8 + float(i)))
		var L: float = R + 2.0 + float(i % 2) * 3.0
		var b1 := Vector2(o.x + cos(a - 0.35) * (R - 3.0), o.y + sin(a - 0.35) * (R - 3.0))
		var b2 := Vector2(o.x + cos(a + 0.35) * (R - 3.0), o.y + sin(a + 0.35) * (R - 3.0))
		var tip := Vector2(o.x + cos(a + 0.25) * L, o.y + sin(a + 0.25) * L)
		Px.tri(ci, b1, tip, b2, Px.c("deep"))
		Px.line(ci, Vector2i(b2.round()), Vector2i(tip.round()), Px.c("sky"))
	for i: int in 6: # debris
		var a: float = r.randf() * TAU
		var rr: float = R + 6.0 + fposmod(t * 4.0 + float(i) * 9.0, 26.0)
		var x: int = roundi(o.x + cos(a) * rr * 1.6)
		var y: int = roundi(o.y + sin(a) * rr * 0.7)
		Px.band(ci, x, x + 1, y, y + 1, Px.c("lime") if i % 2 else Px.c("ice"))


## A broken shockwave: dashes on a flat ellipse, thinner as it grows, and dust puffs.
static func ring(ci: CanvasItem, o: Vector2, rad: int) -> void:
	var n: int = 28
	for i: int in n:
		if (i + rad / 6) % 3 == 0:
			continue
		var a0: float = float(i) * TAU / float(n)
		var a1: float = a0 + TAU / float(n) * 0.7
		var p0 := Vector2i(roundi(o.x + cos(a0) * rad * 2.0), roundi(o.y + sin(a0) * rad * 0.45))
		var p1 := Vector2i(roundi(o.x + cos(a1) * rad * 2.0), roundi(o.y + sin(a1) * rad * 0.45))
		Px.line(ci, p0, p1, Px.c("cream") if rad < 18 else (Px.c("lime") if i % 2 else Px.c("stone")))
	var r := Px.rng(rad)
	for _i: int in 6:
		var a: float = r.randf() * TAU
		var x: int = roundi(o.x + cos(a) * rad * 2.1)
		var y: int = roundi(o.y + sin(a) * rad * 0.5)
		Px.band(ci, x, x + 1, y, y, Px.c("mauve"))


## Inside his open hood: a stepped cold glow, a dithered ring edge, an ice ring round a void core, cold arcs turning
## and the stolen warm light spiralling in (a cool mix, never an orange disc).
static func mouth_glow(ci: CanvasItem, m: Vector2i, t: float, ti: int, open_k: float) -> void:
	var pul: int = (ti / 2) % 3
	var rings: Array = [[15, 12, "deep"], [12 + (1 if pul == 2 else 0), 10, "blue"], [9, 7 + (1 if pul == 1 else 0), "sky"]]
	for rg: Array in rings:
		Px.ellipse(ci, m.x, m.y, roundi(float(rg[0]) * open_k), roundi(float(rg[1]) * open_k), Px.c(str(rg[2])))
	var deep: Color = Px.c("deep")
	var ex: float = 12.5 * open_k
	var ey: float = 10.5 * open_k
	var ry: int = ceili(12.0 * maxf(1.0, open_k))
	var rx: int = ceili(15.0 * maxf(1.0, open_k))
	for y: int in range(-ry, ry + 1):
		for x: int in range(-rx, rx + 1):
			var e: float = pow(float(x) / ex, 2.0) + pow(float(y) / ey, 2.0)
			if e > 0.82 and e < 1.12 and (x + y + ti) % 2 == 0:
				Px.dot(ci, m.x + x, m.y + y, deep)
	if open_k < 0.4:
		return
	Px.ellipse(ci, m.x, m.y, roundi(5.0 * open_k), roundi(4.0 * open_k), Px.c("ice"))
	Px.ellipse(ci, m.x, m.y, roundi(3.0 * open_k), roundi(2.0 * open_k), Px.c("void"))
	for k: int in 2:
		var a0: float = t * 40.0 + float(k) * 180.0
		Px.arc(ci, m.x, m.y, roundi(11.0 * open_k), roundi(9.0 * open_k), a0, a0 + 45.0, Px.c("ice" if k == 0 else "sky"))
	for i: int in 6:
		var ang: float = t * 0.7 + float(i) * 1.05
		var rr: float = (13.0 - fposmod(t * 2.0 + float(i) * 4.0, 12.0)) * open_k
		Px.dot(ci, roundi(m.x + cos(ang) * rr), roundi(m.y + sin(ang) * rr * 0.8), Px.c("gold" if i % 2 else "apricot"))


## Where his beam leaves his mouth: dark shards and ice spikes over the lower lip (hides the seam), flecks thrown off.
static func muzzle_flare(ci: CanvasItem, m: Vector2i, t: float, ti: int) -> void:
	var r := Px.rng(ti / 2 + 13)
	for i: int in 11:
		var ang: float = deg_to_rad(20.0 + float(i) * 14.0 + float(r.randi_range(-5, 5)))
		var L: float = 9.0 + float(r.randi_range(0, 7))
		var b := Vector2(m.x + cos(ang) * 9.0, m.y + 4.0 + sin(ang) * 5.0)
		var tip := Vector2(b.x + cos(ang) * L, b.y + sin(ang) * L * 0.9)
		var perp := Vector2(-sin(ang) * 2.0, cos(ang) * 2.0)
		Px.tri(ci, b - perp, tip, b + perp, Px.c("deep") if i % 2 else Px.c("blue"))
		if i % 3 == 0: # an ice spike: the shard's last pixels catch the light (no hairline ray)
			var q: Vector2 = b.lerp(tip, 0.8)
			Px.dot(ci, roundi(q.x), roundi(q.y), Px.c("ice"))
			Px.dot(ci, roundi(tip.x), roundi(tip.y), Px.c("ice"))
	for i: int in 5:
		var ang: float = deg_to_rad(float(r.randi_range(10, 170)))
		var rr: float = 14.0 + fposmod(t * 3.0 + float(i) * 7.0, 14.0)
		Px.dot(ci, roundi(m.x + cos(ang) * rr), roundi(m.y + 6 + sin(ang) * rr * 0.7), Px.c("ice") if i % 2 else Px.c("sky"))
