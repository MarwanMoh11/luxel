class_name LxFusionArt
extends RefCounted
## Pixel-grid sprite loader and whole-game-pixel raster primitives for Finale: FUSION.
## Every pixel sits on the 320x180 world pixel grid (nearest-filtered textures & integer draw_rect calls)
## using the 20 Last Light colours (zero screen-resolution hairlines on big canvases).

const ART_DIR: String = "res://luxel/finale/fusion/art/"

const C_VOID: Color = Color("0d0b1e")
const C_NIGHT: Color = Color("211a3b")
const C_DUSK: Color = Color("3d2c5c")
const C_PLUM: Color = Color("6a3d6f")
const C_WINE: Color = Color("a0466a")
const C_CORAL: Color = Color("e2725b")
const C_APRICOT: Color = Color("f5a96a")
const C_GOLD: Color = Color("ffd98c")
const C_CREAM: Color = Color("fff4dc")
const C_PINE: Color = Color("1d3d4c")
const C_TEAL: Color = Color("2b6b68")
const C_JADE: Color = Color("4c9e78")
const C_LIME: Color = Color("a3cf7d")
const C_BLUE: Color = Color("3e6db0")
const C_SKY: Color = Color("78a9da")
const C_ICE: Color = Color("c7e5ef")
const C_MAUVE: Color = Color("8a6e91")
const C_STONE: Color = Color("c2a7ae")
const C_ROSE: Color = Color("ec9fa8")

static var _tex_cache: Dictionary = {}


static func tex(filename: String) -> Texture2D:
	if _tex_cache.has(filename):
		return LxHdArt.wrap(ART_DIR + filename, _tex_cache[filename] as Texture2D) # the wide look's 2x twin
	var path: String = ART_DIR + filename
	var loaded: Texture2D = null
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is Texture2D:
			loaded = res as Texture2D
	if loaded == null:
		var abs_p: String = ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_p):
			var img := Image.new()
			if img.load(abs_p) == OK:
				loaded = ImageTexture.create_from_image(img)
	_tex_cache[filename] = loaded
	return LxHdArt.wrap(path, loaded)


## Draws one frame of a horizontal pixel-art strip centered at `center` (whole game px).
static func draw_frame(
	ci: CanvasItem, filename: String, frame_idx: int, frame_w: int, frame_h: int,
	center: Vector2, flip_x: bool = false, mod: Color = Color.WHITE
) -> void:
	var t: Texture2D = tex(filename)
	if t == null:
		return
	var cols: int = maxi(1, int(t.get_width() / maxi(1, frame_w)))
	var fi: int = posmod(frame_idx, cols)
	var src := Rect2(float(fi * frame_w), 0.0, float(frame_w), float(frame_h))
	var dst_pos := Vector2(floorf(center.x - float(frame_w) * 0.5), floorf(center.y - float(frame_h) * 0.5))
	var dst := Rect2(dst_pos, Vector2(-float(frame_w) if flip_x else float(frame_w), float(frame_h)))
	if flip_x:
		dst.position.x += float(frame_w)
	ci.draw_texture_rect_region(t, dst, src, mod)


## Draws one frame rotated in 8-way or free steps (used for diagonal bolts/comets).
static func draw_frame_rot(
	ci: CanvasItem, filename: String, frame_idx: int, frame_w: int, frame_h: int,
	center: Vector2, angle: float, mod: Color = Color.WHITE
) -> void:
	var t: Texture2D = tex(filename)
	if t == null:
		return
	var cols: int = maxi(1, int(t.get_width() / maxi(1, frame_w)))
	var fi: int = posmod(frame_idx, cols)
	var src := Rect2(float(fi * frame_w), 0.0, float(frame_w), float(frame_h))
	var snapped_ang: float = roundf(angle / (PI * 0.125)) * (PI * 0.125) # crisp 22.5 deg steps
	ci.draw_set_transform(center.round(), snapped_ang, Vector2.ONE)
	var dst := Rect2(Vector2(-float(frame_w) * 0.5, -float(frame_h) * 0.5).floor(), Vector2(float(frame_w), float(frame_h)))
	ci.draw_texture_rect_region(t, dst, src, mod)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Whole game-pixel rect.
static func px_rect(ci: CanvasItem, x: float, y: float, w: float, h: float, col: Color) -> void:
	if col.a <= 0.005 or w <= 0.0 or h <= 0.0:
		return
	ci.draw_rect(Rect2(floorf(x), floorf(y), maxf(1.0, roundf(w)), maxf(1.0, roundf(h))), col)


## Bresenham pixel-stepped line (no 1-screen-px hairlines on big canvases).
static func px_line(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, thick: int = 1) -> void:
	if col.a <= 0.005:
		return
	var x0: int = roundi(a.x)
	var y0: int = roundi(a.y)
	var x1: int = roundi(b.x)
	var y1: int = roundi(b.y)
	var dx: int = absi(x1 - x0)
	var dy: int = -absi(y1 - y0)
	var sx: int = 1 if x0 < x1 else -1
	var sy: int = 1 if y0 < y1 else -1
	var err: int = dx + dy
	var t_sz := Vector2(float(thick), float(thick))
	var off: float = -floorf(float(thick) * 0.5)
	var steps: int = 0
	while steps < 512:
		steps += 1
		ci.draw_rect(Rect2(Vector2(float(x0) + off, float(y0) + off), t_sz), col)
		if x0 == x1 and y0 == y1:
			break
		var e2: int = 2 * err
		if e2 >= dy:
			err += dy
			x0 += sx
		if e2 <= dx:
			err += dx
			y0 += sy


## Stepped pixel-art ring (midpoint circle algorithm on the 1 px game grid).
static func px_ring(
	ci: CanvasItem, center: Vector2, radius: float, col: Color,
	thick: int = 1, dashed: bool = false, phase: int = 0
) -> void:
	var r: int = roundi(radius)
	if r < 1 or col.a <= 0.005:
		return
	var cx: int = roundi(center.x)
	var cy: int = roundi(center.y)
	var t_sz := Vector2(float(thick), float(thick))
	var off: float = -floorf(float(thick) * 0.5)
	var x: int = r
	var y: int = 0
	var d: int = 1 - r
	var idx: int = 0
	while x >= y:
		if not dashed or ((idx + phase) % 3 != 0):
			ci.draw_rect(Rect2(Vector2(float(cx + x) + off, float(cy + y) + off), t_sz), col)
			ci.draw_rect(Rect2(Vector2(float(cx + y) + off, float(cy + x) + off), t_sz), col)
			ci.draw_rect(Rect2(Vector2(float(cx - y) + off, float(cy + x) + off), t_sz), col)
			ci.draw_rect(Rect2(Vector2(float(cx - x) + off, float(cy + y) + off), t_sz), col)
			ci.draw_rect(Rect2(Vector2(float(cx - x) + off, float(cy - y) + off), t_sz), col)
			ci.draw_rect(Rect2(Vector2(float(cx - y) + off, float(cy - x) + off), t_sz), col)
			ci.draw_rect(Rect2(Vector2(float(cx + y) + off, float(cy - x) + off), t_sz), col)
			ci.draw_rect(Rect2(Vector2(float(cx + x) + off, float(cy - y) + off), t_sz), col)
		y += 1
		idx += 1
		if d < 0:
			d += 2 * y + 1
		else:
			x -= 1
			d += 2 * (y - x) + 1


## Pixel-stepped filled disc (or Bayer checkerboard dithered glow) using scanline rects.
static func px_disc(ci: CanvasItem, center: Vector2, radius: float, col: Color, dither: bool = false) -> void:
	var r: int = roundi(radius)
	if r < 1 or col.a <= 0.005:
		return
	var cx: int = roundi(center.x)
	var cy: int = roundi(center.y)
	var r2: int = r * r
	for dy: int in range(-r, r + 1):
		var span_f: float = sqrt(maxf(0.0, float(r2 - dy * dy)))
		var span: int = int(floorf(span_f))
		if dither:
			var y: int = cy + dy
			var x_start: int = cx - span
			if (x_start + y) & 1 != 0:
				x_start += 1
			var x: int = x_start
			while x <= cx + span:
				ci.draw_rect(Rect2(float(x), float(y), 1.0, 1.0), col)
				x += 2
		else:
			ci.draw_rect(Rect2(float(cx - span), float(cy + dy), float(span * 2 + 1), 1.0), col)


## Jagged lime-gold crack branch drawn strictly on the game pixel grid.
static func px_crack(ci: CanvasItem, pts: PackedVector2Array, alpha: float, core_hot: bool = true) -> void:
	if pts.size() < 2 or alpha <= 0.01:
		return
	var c_out := Color(C_JADE, alpha * 0.72)
	var c_mid := Color(C_LIME, alpha * 0.95)
	var c_hot := Color(C_CREAM if core_hot else C_GOLD, alpha)
	for i: int in range(pts.size() - 1):
		px_line(ci, pts[i], pts[i + 1], c_out, 3)
	for i: int in range(pts.size() - 1):
		px_line(ci, pts[i], pts[i + 1], c_mid, 2)
	for i: int in range(pts.size() - 1):
		px_line(ci, pts[i], pts[i + 1], c_hot, 1)


## Wordless speech bubble showing Wick's lantern + a lime heart glint (Pip's "Look" beat).
static func px_lantern_bubble(ci: CanvasItem, above_pos: Vector2, bob_y: float = 0.0) -> void:
	var c: Vector2 = (above_pos + Vector2(0.0, bob_y)).round()
	var r := Rect2(c + Vector2(-9.0, -14.0), Vector2(18.0, 12.0))
	ci.draw_rect(r.grow(1.0), C_VOID)
	ci.draw_rect(r, C_NIGHT)
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1.0)), C_LIME)
	ci.draw_rect(Rect2(r.position + Vector2(0.0, r.size.y - 1.0), Vector2(r.size.x, 1.0)), C_DUSK)
	# Pointer tail down toward Pip
	ci.draw_rect(Rect2(c + Vector2(-2.0, -2.0), Vector2(4.0, 2.0)), C_VOID)
	ci.draw_rect(Rect2(c + Vector2(-1.0, -2.0), Vector2(2.0, 1.0)), C_NIGHT)
	# Mini lantern on left half of bubble
	var lx: float = c.x - 4.0
	var ly: float = c.y - 8.0
	ci.draw_rect(Rect2(lx - 1.0, ly - 4.0, 3.0, 1.0), C_APRICOT)
	ci.draw_rect(Rect2(lx - 2.0, ly - 3.0, 5.0, 1.0), C_GOLD)
	ci.draw_rect(Rect2(lx - 2.0, ly - 2.0, 5.0, 5.0), C_DUSK)
	ci.draw_rect(Rect2(lx - 1.0, ly - 1.0, 3.0, 3.0), C_GOLD)
	ci.draw_rect(Rect2(lx, ly - 1.0, 1.0, 2.0), C_CREAM)
	ci.draw_rect(Rect2(lx - 2.0, ly + 3.0, 5.0, 1.0), C_APRICOT)
	# Mini Pip-lime heart / arrow spark on right half of bubble
	var hx: float = c.x + 4.0
	var hy: float = c.y - 8.0
	ci.draw_rect(Rect2(hx - 2.0, hy - 2.0, 2.0, 2.0), C_LIME)
	ci.draw_rect(Rect2(hx + 1.0, hy - 2.0, 2.0, 2.0), C_LIME)
	ci.draw_rect(Rect2(hx - 2.0, hy - 1.0, 5.0, 2.0), C_LIME)
	ci.draw_rect(Rect2(hx - 1.0, hy + 1.0, 3.0, 1.0), C_JADE)
	ci.draw_rect(Rect2(hx, hy + 2.0, 1.0, 1.0), C_JADE)
	ci.draw_rect(Rect2(hx - 1.0, hy - 1.0, 1.0, 1.0), C_CREAM)


## Filled pixel-grid ellipse (matches the sketch's `oval(x,y,rx,ry,c)`).
static func px_oval(ci: CanvasItem, center: Vector2, rx: float, ry: float, col: Color, dither: bool = false) -> void:
	var a: int = roundi(rx)
	var b: int = roundi(ry)
	if a < 1 or b < 1 or col.a <= 0.005:
		return
	var cx: int = roundi(center.x)
	var cy: int = roundi(center.y)
	var fb: float = float(b)
	for j: int in range(-b, b + 1):
		var frac: float = float(j) / fb
		var span: int = roundi(float(a) * sqrt(maxf(0.0, 1.0 - frac * frac)))
		if dither:
			var y: int = cy + j
			var xs: int = cx - span
			if (xs + y) & 1 != 0:
				xs += 1
			var x: int = xs
			while x <= cx + span:
				ci.draw_rect(Rect2(float(x), float(y), 1.0, 1.0), col)
				x += 2
		else:
			ci.draw_rect(Rect2(float(cx - span), float(cy + j), float(span * 2 + 1), 1.0), col)


## Stepped pixel-grid elliptical ring (matches the sketch's `ring(x,y,a,b,c,w)`).
static func px_ellipse_ring(
	ci: CanvasItem, center: Vector2, rx: float, ry: float, col: Color, thick: int = 1
) -> void:
	if rx < 1.0 or ry < 1.0 or col.a <= 0.005:
		return
	var steps: int = clampi(int(maxf(16.0, maxf(rx, ry) * 6.0)), 16, 180)
	var t_sz := Vector2(float(thick), float(thick))
	var off: float = -floorf(float(thick) * 0.5)
	var last := Vector2i(-99999, -99999)
	for i: int in range(steps):
		var ang: float = float(i) * TAU / float(steps)
		var pt := Vector2i(roundi(center.x + rx * cos(ang)), roundi(center.y + ry * sin(ang)))
		if pt == last:
			continue
		last = pt
		ci.draw_rect(Rect2(Vector2(float(pt.x) + off, float(pt.y) + off), t_sz), col)


## 4-point pixel star spark (matches the sketch's `spark(x,y,c,r)`).
static func px_spark(ci: CanvasItem, center: Vector2, col: Color, r: int = 3) -> void:
	if col.a <= 0.005 or r < 1:
		return
	var cx: float = roundf(center.x)
	var cy: float = roundf(center.y)
	px_rect(ci, cx - float(r), cy, float(r * 2 + 1), 1.0, col)
	px_rect(ci, cx, cy - float(r), 1.0, float(r * 2 + 1), col)
	px_rect(ci, cx - 1.0, cy - 1.0, 3.0, 3.0, col)


## Pixel-grid lantern chain/cord between two points (matches the sketch's `cord()`).
static func px_cord(
	ci: CanvasItem, a: Vector2, b: Vector2, sag: float = 0.0, col_hi: Color = C_GOLD
) -> void:
	var n: int = maxi(2, roundi(a.distance_to(b) / 5.0))
	var prev: Vector2 = a
	for i: int in range(1, n + 1):
		var k: float = float(i) / float(n)
		var pt := Vector2(lerpf(a.x, b.x, k), lerpf(a.y, b.y, k) + sin(k * PI) * sag)
		px_line(ci, prev, pt, C_VOID, 3)
		px_line(ci, prev, pt, C_MAUVE if i % 2 == 1 else C_STONE, 1)
		if i % 2 == 1:
			px_ring(ci, pt, 2.0, col_hi, 1)
		else:
			px_rect(ci, pt.x, pt.y - 1.0, 1.0, 1.0, C_CREAM)
		prev = pt


## Pixel-grid curved moth/firefly wing (matches `wing(x,y,w,h,d,up,c,fill)` in flight_code.txt).
static func px_wing(
	ci: CanvasItem, origin: Vector2, width_px: float, height_px: float, dir_x: int,
	lift_y: float, edge_col: Color, fill_col: Color
) -> void:
	var w_i: int = maxi(1, roundi(width_px))
	var fd: float = float(dir_x)
	for i: int in range(w_i):
		var p: float = float(i) / float(w_i)
		var b: float = height_px * pow(maxf(0.0, sin(PI * p)), 0.56) * (0.48 + p * 0.72)
		var vy: float = origin.y + lift_y * p
		var px_x: float = origin.x + float(i) * fd
		px_rect(ci, px_x, vy - b, 1.0, 2.0 * b + 1.0, edge_col)
		if b > 2.0:
			px_rect(ci, px_x, vy - b + 2.0, 1.0, maxf(1.0, 2.0 * b - 3.0), fill_col)
		if (i % 7) < 2 and p > 0.4:
			px_rect(ci, px_x, vy + 2.0, 1.0, 1.0, edge_col)
	px_line(ci, origin, origin + Vector2(width_px * fd * 0.81, lift_y * 0.81), edge_col, 1)


## Clean pixel-grid "HOLD TO SKIP" bar tucked in the bottom 16 px letterbox (320x180 space).
static func px_skip_bar(ci: CanvasItem, hold_01: float, hint_alpha: float = 0.72) -> void:
	var a: float = clampf(hint_alpha, 0.0, 1.0)
	if a <= 0.01:
		return
	var x0: float = 264.0
	var y0: float = 170.0
	var w: float = 46.0
	var h: float = 4.0
	# Subtle >> icon left of bar
	var c_ic := Color(C_CREAM if hold_01 > 0.05 else C_STONE, a)
	for k: int in range(2):
		var ix: float = x0 - 11.0 + float(k) * 4.0
		px_rect(ci, ix, y0, 1.0, 1.0, c_ic)
		px_rect(ci, ix + 1.0, y0 + 1.0, 1.0, 2.0, c_ic)
		px_rect(ci, ix, y0 + 3.0, 1.0, 1.0, c_ic)
	# Bar frame
	px_rect(ci, x0 - 1.0, y0 - 1.0, w + 2.0, h + 2.0, Color(C_DUSK, a))
	px_rect(ci, x0, y0, w, h, Color(C_NIGHT, a))
	var fill_w: float = roundf(w * clampf(hold_01, 0.0, 1.0))
	if fill_w >= 1.0:
		px_rect(ci, x0, y0, fill_w, h, Color(C_GOLD, 0.95))
		px_rect(ci, x0, y0, fill_w, 1.0, Color(C_CREAM, 0.95))
