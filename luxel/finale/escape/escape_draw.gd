class_name LxEscapeDraw
extends RefCounted
## Pure integer-pixel-grid drawing primitives for Finale2: ESCAPE.
## Strictly uses the 20 Last Light colours (LxPalette.PAL); every primitive snaps to whole pixels.


static func col(key: String, a: float = 1.0) -> Color:
	var c: Color = LxPalette.PAL[key] as Color
	c.a = a
	return c


static func rand_h(i: float) -> float:
	return fposmod(sin(i * 13.471 + 18.0) * 5393.0, 1.0)


static func smooth01(v: float) -> float:
	var x: float = clampf(v, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


static func u_ease(t: float, a: float, b: float) -> float:
	return smooth01((t - a) / maxf(0.0001, b - a))


static func u_lin(t: float, a: float, b: float) -> float:
	return clampf((t - a) / maxf(0.0001, b - a), 0.0, 1.0)


static func box(ci: CanvasItem, x: float, y: float, w: float, h: float, c: Color) -> void:
	if c.a <= 0.005 or w <= 0.0 or h <= 0.0:
		return
	ci.draw_rect(Rect2(roundf(x), roundf(y), maxf(1.0, roundf(w)), maxf(1.0, roundf(h))), c)


static func dot(ci: CanvasItem, x: float, y: float, c: Color, b: float = 1.0) -> void:
	var s: float = maxf(1.0, roundf(b))
	box(ci, x - s * 0.5, y - s * 0.5, s, s, c)


static func px_line(ci: CanvasItem, x0: float, y0: float, x1: float, y1: float, c: Color, w: float = 1.0) -> void:
	if c.a <= 0.005:
		return
	var steps: int = maxi(1, int(ceilf(maxf(absf(x1 - x0), absf(y1 - y0)))))
	var sz: float = maxf(1.0, roundf(w))
	var half: float = sz * 0.5
	for i: int in range(steps + 1):
		var k: float = float(i) / float(steps)
		var px: float = roundf(lerpf(x0, x1, k) - half)
		var py: float = roundf(lerpf(y0, y1, k) - half)
		ci.draw_rect(Rect2(px, py, sz, sz), c)


static func oval(ci: CanvasItem, cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	if c.a <= 0.005 or rx < 0.5 or ry < 0.5:
		return
	if LxSkyDraw.fine() > 1.0: # WIDE LOOK: the oval on the 2x art grid
		LxSkyDraw.oval(ci, Vector2(cx, cy), rx, ry, c)
		return
	var iy_max: int = int(roundf(ry))
	var rxf: float = maxf(1.0, rx)
	var ryf: float = maxf(1.0, ry)
	var ox: float = roundf(cx)
	var oy: float = roundf(cy)
	for j: int in range(-iy_max, iy_max + 1):
		var frac: float = float(j) / ryf
		var k: float = roundf(rxf * sqrt(maxf(0.0, 1.0 - frac * frac)))
		ci.draw_rect(Rect2(ox - k, oy + float(j), k * 2.0 + 1.0, 1.0), c)


## Concentric pixel-grid glow halo (soft radial feel without blurring sprites).
static func glow_disc(ci: CanvasItem, cx: float, cy: float, r: float, key: String, alpha: float = 0.55) -> void:
	if r < 1.5 or alpha <= 0.01:
		return
	var steps: int = 4
	for i: int in range(steps):
		var frac: float = 1.0 - float(i) / float(steps)
		var rr: float = r * frac
		var a: float = alpha * (0.14 + 0.16 * float(i)) / float(steps) * 2.4
		oval(ci, cx, cy, rr, rr, col(key, clampf(a, 0.0, 0.72)))


static func ring(ci: CanvasItem, cx: float, cy: float, rx: float, ry: float, c: Color, w: float = 1.0) -> void:
	if c.a <= 0.005 or rx < 1.0 or ry < 1.0:
		return
	var n: int = clampi(int(maxf(18.0, rx * 4.5)), 18, 96)
	var sz: float = maxf(1.0, roundf(w))
	var half: float = sz * 0.5
	for i: int in range(n):
		var ang: float = float(i) * TAU / float(n)
		var px: float = roundf(cx + rx * cos(ang) - half)
		var py: float = roundf(cy + ry * sin(ang) - half)
		ci.draw_rect(Rect2(px, py, sz, sz), c)


static func spark(ci: CanvasItem, x: float, y: float, c: Color, r: float = 3.0) -> void:
	px_line(ci, x - r, y, x + r, y, c, 1.0)
	px_line(ci, x, y - r, x, y + r, c, 1.0)
	dot(ci, x, y, c, 3.0)


static func cloth(ci: CanvasItem, x0: float, y0: float, x1: float, y1: float, c: Color, w: float) -> void:
	px_line(ci, x0, y0, x1, y1, col("void"), w + 2.0)
	px_line(ci, x0, y0, x1, y1, c, w)


## Vertical hanging shaft chain (alternating 2 px links on integer grid).
static func chain_vertical(ci: CanvasItem, x: float, y0: float, y1: float, col_key: String) -> void:
	var n: int = maxi(2, int(ceilf(absf(y1 - y0) / 6.0)))
	var c_void: Color = col("void")
	var c_main: Color = col(col_key)
	var c_hi: Color = col("stone")
	var c_gold: Color = col("gold")
	for i: int in range(n):
		var yy: float = lerpf(y0, y1, float(i) / float(n))
		var rx: float = 1.0 if (i % 2 == 1) else 3.0
		oval(ci, x, yy, rx, 4.0, c_void)
		ring(ci, x, yy, 1.0 if (i % 2 == 1) else 2.0, 3.0, c_main, 1.0)
		dot(ci, x - 1.0, yy - 2.0, c_hi if (i % 3 != 0) else c_gold, 1.0)


## Taut/sagging pixel-grid chain between Wick's hands and the super lantern (2 px links, dark casing).
static func cord(ci: CanvasItem, x0: float, y0: float, x1: float, y1: float, sag: float = 0.0, tension: float = 0.0) -> void:
	var dist: float = Vector2(x1 - x0, y1 - y0).length()
	var n: int = maxi(2, int(roundf(dist / 5.0)))
	var last := Vector2(x0, y0)
	var c_void: Color = col("void")
	var c_m: Color = col("mauve")
	var c_o: Color = col("stone")
	var c_link: Color = col("apricot") if tension > 0.65 else col("gold")
	var c_h: Color = col("cream")
	for i: int in range(1, n + 1):
		var k: float = float(i) / float(n)
		var px: float = lerpf(x0, x1, k)
		var py: float = lerpf(y0, y1, k) + sin(k * PI) * sag
		px_line(ci, last.x, last.y, px, py, c_void, 4.0)
		px_line(ci, last.x, last.y, px, py, c_m if (i % 2 == 1) else c_o, 2.0)
		if i % 2 == 1:
			ring(ci, px, py, 2.0, 2.0, c_link, 1.0)
			dot(ci, px, py, c_void, 2.0)
		else:
			dot(ci, px, py - 1.0, c_h, 1.0)
		last = Vector2(px, py)


## Jagged glowing crack seam helpers (perpendicular zig-zag so cracks work cleanly at every angle).
static func _seam_point(x0: float, y0: float, x1: float, y1: float, idx: int, total: int, seed_f: float) -> Vector2:
	var k: float = float(idx) / float(maxi(1, total))
	var base := Vector2(lerpf(x0, x1, k), lerpf(y0, y1, k))
	if idx <= 0 or idx >= total:
		return base
	var dir := Vector2(x1 - x0, y1 - y0)
	var perp := Vector2(-dir.y, dir.x).normalized() if dir.length_squared() > 0.01 else Vector2.RIGHT
	var taper: float = sin(k * PI)
	var jag: float = sin(float(idx) * 1.95 + seed_f) * 2.2 * taper
	return base + perp * jag


static func seam_casing(ci: CanvasItem, x0: float, y0: float, x1: float, y1: float, p: float, w: float = 1.0, seed_f: float = 0.0) -> void:
	var total: int = 12
	var steps: int = int(floorf(float(total) * clampf(p, 0.0, 1.0)))
	if steps <= 0:
		return
	var c_void: Color = col("void", 0.96)
	for j: int in range(steps):
		var p0: Vector2 = _seam_point(x0, y0, x1, y1, j, total, seed_f)
		var p1: Vector2 = _seam_point(x0, y0, x1, y1, j + 1, total, seed_f)
		px_line(ci, p0.x, p0.y, p1.x, p1.y, c_void, w + 2.0)


static func seam_core(ci: CanvasItem, x0: float, y0: float, x1: float, y1: float, p: float, core_key: String, w: float = 1.0, seed_f: float = 0.0) -> void:
	var total: int = 12
	var steps: int = int(floorf(float(total) * clampf(p, 0.0, 1.0)))
	if steps <= 0:
		return
	var c_core: Color = col(core_key)
	for j: int in range(steps):
		var p0: Vector2 = _seam_point(x0, y0, x1, y1, j, total, seed_f)
		var p1: Vector2 = _seam_point(x0, y0, x1, y1, j + 1, total, seed_f)
		px_line(ci, p0.x, p0.y, p1.x, p1.y, c_core, w)


static func seam_tip(x0: float, y0: float, x1: float, y1: float, p: float, seed_f: float = 0.0) -> Vector2:
	var total: int = 12
	var steps: int = clampi(int(floorf(float(total) * clampf(p, 0.0, 1.0))), 1, total)
	return _seam_point(x0, y0, x1, y1, steps, total, seed_f)


static func seam(ci: CanvasItem, x0: float, y0: float, x1: float, y1: float, p: float, core_key: String, w: float = 1.0, seed_f: float = 0.0) -> void:
	seam_casing(ci, x0, y0, x1, y1, p, w, seed_f)
	seam_core(ci, x0, y0, x1, y1, p, core_key, w, seed_f)


## Chipped stone slab chunk (used for tumbling ceiling/shaft rubble).
static func slab(ci: CanvasItem, x: float, y: float, w: float) -> void:
	var c_v: Color = col("void")
	var c_d: Color = col("dusk")
	var c_p: Color = col("plum")
	var c_m: Color = col("mauve")
	var c_o: Color = col("stone")
	var j: int = 0
	var wi: int = int(roundf(w))
	while j < wi:
		var a: float = x - w * 0.5 + float(j)
		var rj: float = rand_h(float(j))
		box(ci, a, y, 6.0, 7.0 + rj * 12.0, c_v)
		box(ci, a, y, 6.0, 3.0 + rj * 6.0, c_d)
		box(ci, a, y, 6.0, 2.0, c_o if (j % 4 != 0) else c_m)
		box(ci, a, y + 2.0, 1.0, 4.0, c_p)
		j += 6


## Radial bursting pixel shards (cough eruption, lantern catch sparks).
static func shards(ci: CanvasItem, cx: float, cy: float, elapsed: float, radius: float, col_key: String, num: int, dur: float) -> void:
	var a: float = elapsed / maxf(0.01, dur)
	if a < 0.0 or a > 1.0:
		return
	var c_main: Color = col(col_key)
	var c_hi: Color = col("cream")
	var ease_out: float = 1.0 - pow(1.0 - a, 3.0)
	for i: int in range(num):
		var ang: float = rand_h(float(i)) * TAU
		var k: float = radius * (0.2 + rand_h(float(i + 12))) * ease_out
		var k2: float = k + 5.0 * (1.0 - a)
		var drop: float = 26.0 * a * a
		var px0: float = cx + cos(ang) * k
		var py0: float = cy + sin(ang) * k * 0.7 + drop
		var px1: float = cx + cos(ang) * k2
		var py1: float = cy + sin(ang) * k2 * 0.7 + drop
		var w: float = 1.0 + floorf(3.0 * (1.0 - a) * rand_h(float(i + 53)))
		px_line(ci, px0, py0, px1, py1, c_main if (i % 3 != 0) else c_hi, w)


## The reborn Pip-winged super lantern (lime core, gold brass caps, fluttering wing fins).
static func wing_lamp(ci: CanvasItem, x: float, y: float, t_sec: float, fred: bool) -> void:
	var gx: float = roundf(x)
	var gy: float = roundf(y)
	glow_disc(ci, gx, gy, 20.0 if fred else 24.0, "lime", 0.36 if fred else 0.52)
	# Brass bail & body
	oval(ci, gx, gy - 4.0, 3.0, 4.0, col("void"))
	box(ci, gx - 5.0, gy - 5.0, 11.0, 11.0, col("void"))
	box(ci, gx - 4.0, gy - 4.0, 9.0, 9.0, col("apricot"))
	box(ci, gx - 3.0, gy - 3.0, 7.0, 7.0, col("lime"))
	dot(ci, gx, gy, col("cream"), 4.0)
	box(ci, gx - 2.0, gy - 7.0, 5.0, 1.0, col("gold"))
	box(ci, gx - 3.0, gy + 5.0, 7.0, 1.0, col("gold"))
	# Pip's folded lantern wings
	var flap: float = 0.0 if fred else sin(t_sec * 18.0) * 1.2
	for d: int in [-1, 1]:
		var df: float = float(d)
		px_line(ci, gx + df * 2.0, gy, gx + df * 7.0, gy - 4.0 + flap, col("gold"), 2.0)
		px_line(ci, gx + df * 3.0, gy + 1.0, gx + df * 6.0, gy + 3.0 - flap * 0.5, col("lime"), 2.0)
	spark(ci, gx, gy, col("cream"), 2.0)
