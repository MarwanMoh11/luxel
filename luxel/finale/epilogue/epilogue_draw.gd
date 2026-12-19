class_name LxEpilogueDraw
extends RefCounted
## Pixel-grid drawing for Beats 11-12 (Afterimage, The Way Home, Cloak Relic, Reward Card, Arcade Notice).
## 100% Last Light 20-color palette, integer-snapped on the 320x180 viewport, respects Reduced Flashes.

const NIGHT_ISLAND_PATH: String = "res://luxel/finale/sky/art/bell_isle_far_night.png"
const DAWN_ISLAND_PATH: String = "res://luxel/finale/sky/art/bell_isle_far_dawn.png"
const MINI_KEEPER_PATH: String = "res://luxel/arcade/art/chars/mini_keeper.json"

static var _night_tex: Texture2D = null
static var _dawn_tex: Texture2D = null
static var _mini_keeper: LxSpriteSheet = null
static var _mini_tried: bool = false


static func _c(name: String, alpha: float = 1.0) -> Color:
	return Color(LxPalette.color(name), alpha)


static func _s(v: float) -> float:
	var x: float = clampf(v, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


static func _u(t: float, a: float, b: float) -> float:
	if b <= a:
		return 1.0 if t >= a else 0.0
	return _s((t - a) / (b - a))


static func _h(i: int) -> float:
	return fposmod(sin(float(i) * 13.471 + 18.0) * 5393.0, 1.0)


static func _night_island() -> Texture2D:
	if _night_tex == null and ResourceLoader.exists(NIGHT_ISLAND_PATH):
		_night_tex = load(NIGHT_ISLAND_PATH) as Texture2D
	return LxHdArt.wrap(NIGHT_ISLAND_PATH, _night_tex) # the wide look's 2x twin (cached by LxHdArt; off: as loaded)


static func _dawn_island() -> Texture2D:
	if _dawn_tex == null and ResourceLoader.exists(DAWN_ISLAND_PATH):
		_dawn_tex = load(DAWN_ISLAND_PATH) as Texture2D
	return LxHdArt.wrap(DAWN_ISLAND_PATH, _dawn_tex)


static func _keeper_sheet() -> LxSpriteSheet:
	if not _mini_tried:
		_mini_tried = true
		if ResourceLoader.exists(MINI_KEEPER_PATH):
			_mini_keeper = LxSpriteSheet.load_sheet(MINI_KEEPER_PATH)
	return _mini_keeper


static func _oval(ci: CanvasItem, cx: float, cy: float, rx: float, ry: float, col: Color) -> void:
	if rx <= 0.4 or ry <= 0.4 or col.a <= 0.005:
		return
	if LxSkyDraw.fine() > 1.0: # WIDE LOOK: the oval on the 2x art grid
		LxSkyDraw.oval(ci, Vector2(cx, cy), rx, ry, col)
		return
	var iy: int = int(roundf(ry))
	var rc: Vector2 = Vector2(roundf(cx), roundf(cy))
	for j: int in range(-iy, iy + 1):
		var frac: float = float(j) / maxf(1.0, ry)
		var k: float = roundf(rx * sqrt(maxf(0.0, 1.0 - frac * frac)))
		ci.draw_rect(Rect2(rc.x - k, rc.y + float(j), k * 2.0 + 1.0, 1.0), col)


static func _ring(ci: CanvasItem, cx: float, cy: float, rx: float, ry: float, col: Color, w: float = 1.0) -> void:
	var n: int = maxi(12, int(rx * 5.0))
	for i: int in n:
		var a: float = TAU * float(i) / float(n)
		var p := Vector2(roundf(cx + cos(a) * rx), roundf(cy + sin(a) * ry))
		ci.draw_rect(Rect2(p, Vector2(w, w)), col)


static func _px_line(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w: float = 1.0) -> void:
	var steps: int = maxi(1, int(maxf(absf(b.x - a.x), absf(b.y - a.y))))
	var hw: float = floorf(w * 0.5)
	for i: int in range(steps + 1):
		var p: Vector2 = a.lerp(b, float(i) / float(steps)).round()
		ci.draw_rect(Rect2(p.x - hw, p.y - hw, w, w), col)


static func _spark(ci: CanvasItem, cx: float, cy: float, col: Color, r: int = 3) -> void:
	var x: float = roundf(cx)
	var y: float = roundf(cy)
	ci.draw_rect(Rect2(x - float(r), y, float(r * 2 + 1), 1.0), col)
	ci.draw_rect(Rect2(x, y - float(r), 1.0, float(r * 2 + 1)), col)
	ci.draw_rect(Rect2(x - 1.0, y - 1.0, 3.0, 3.0), col)


static func _glow(ci: CanvasItem, cx: float, cy: float, r: float, col_name: String, alpha: float) -> void:
	if r <= 1.0 or alpha <= 0.005:
		return
	var steps: int = 4
	for i: int in range(steps, 0, -1):
		var frac: float = float(i) / float(steps)
		var a: float = alpha * (1.0 - frac * 0.72) * 0.35
		_oval(ci, cx, cy, r * frac, r * frac * 0.88, _c(col_name, a))


static func _dither_band(ci: CanvasItem, x: float, y: float, w: float, col_a: Color, col_b: Color) -> void:
	# Crisp 4-px staggered pixel dither transition between two dawn sky bands.
	var ix: int = int(floorf(x))
	var iy: int = int(floorf(y))
	var iw: int = int(ceilf(w))
	ci.draw_rect(Rect2(float(ix), float(iy), float(iw), 4.0), col_a)
	var px: int = 0
	while px < iw:
		# Row 0: sparse 25% dots
		if (px % 4) == 0:
			ci.draw_rect(Rect2(float(ix + px), float(iy), 1.0, 1.0), col_b)
		# Row 1: 50% checkerboard (even pixels)
		if (px % 2) == 0:
			ci.draw_rect(Rect2(float(ix + px), float(iy + 1), 1.0, 1.0), col_b)
		# Row 2: 50% checkerboard (odd pixels)
		if (px % 2) == 1:
			ci.draw_rect(Rect2(float(ix + px), float(iy + 2), 1.0, 1.0), col_b)
		# Row 3: 75% col_b
		if (px % 4) != 2:
			ci.draw_rect(Rect2(float(ix + px), float(iy + 3), 1.0, 1.0), col_b)
		px += 1


static func _cloud_puff(ci: CanvasItem, cx: float, cy: float, w: float, h: float, top_col: Color, mid_col: Color, bot_col: Color) -> void:
	var x: float = roundf(cx)
	var y: float = roundf(cy)
	# Layered 3-puff pixel cloud silhouette
	_oval(ci, x, y + 2.0, w, h * 0.85, bot_col)
	_oval(ci, x - w * 0.42, y + 1.0, w * 0.56, h * 0.72, mid_col)
	_oval(ci, x + w * 0.44, y + 1.0, w * 0.52, h * 0.68, mid_col)
	_oval(ci, x, y, w * 0.82, h * 0.86, mid_col)
	_oval(ci, x - w * 0.12, y - h * 0.25, w * 0.56, h * 0.55, top_col)


# Beats 11 and 12a's skies and the cloak's cloth: epilogue_sky.gd (LxEpilogueSky).
static func draw_afterimage(ci: CanvasItem, t: float, reduced: bool, wick_sheet: LxSpriteSheet = null) -> void:
	LxEpilogueSky.draw_afterimage(ci, t, reduced, wick_sheet)


static func draw_descent(ci: CanvasItem, t: float, wick_sheet: LxSpriteSheet, reduced: bool) -> void:
	LxEpilogueSky.draw_descent(ci, t, wick_sheet, reduced)


## Draws Wick drifting down on his moth wings holding hurt Pip, ordinary apricot lantern at wrist.
## Uses WICK's `descend` sheet row if present; otherwise draws clean pixel-grid moth wings + Wick + Pip.
static func draw_descend_wick(ci: CanvasItem, feet: Vector2, t: float, wick_sheet: LxSpriteSheet, reduced: bool, wing_open: float) -> void:
	var p: Vector2 = feet.round()
	var w_open: float = clampf(wing_open, 0.0, 1.0)
	if wick_sheet != null and wick_sheet.animations.has("descend") and w_open > 0.25:
		wick_sheet.draw_actor(ci, p, "descend", Vector2.DOWN, t, Color.WHITE, Vector2.ONE)
		return

	# Moth wings (dusty cream/apricot with two dark eye spots, matching brief & flight_code.txt)
	if w_open > 0.05:
		var beat: float = (sin(t * 5.2) * 0.22) if not reduced else 0.0
		var reach: float = (18.0 + beat * 4.0) * w_open
		for d: int in [-1, 1]:
			for lobe: int in 2:
				var w_len: float = reach * (0.72 if lobe == 1 else 1.0)
				var tip_y: float = (-6.0 + beat * 8.0) * w_open if lobe == 0 else (5.0 + beat * 4.0) * w_open
				var n_steps: int = maxi(2, int(roundf(w_len)))
				for i: int in range(1, n_steps + 1):
					var f: float = float(i) / float(n_steps)
					var xx: float = p.x + float(d) * (3.0 + float(i))
					var yy: float = p.y - 12.0 + tip_y * f + (3.0 if lobe == 1 else -2.0) - sin(f * PI) * 2.5
					var thick: float = (4.0 if lobe == 1 else 5.5) * pow(sin(f * PI), 0.55)
					ci.draw_rect(Rect2(roundf(xx), roundf(yy - thick), 1.0, roundf(thick * 2.0 + 1.0)), _c("void"))
					if thick > 1.2:
						ci.draw_rect(Rect2(roundf(xx), roundf(yy - thick + 1.0), 1.0, roundf(thick * 2.0 - 1.0)), _c("apricot" if lobe == 1 else "gold"))
					if thick > 2.2:
						ci.draw_rect(Rect2(roundf(xx), roundf(yy - thick + 1.0), 1.0, roundf(thick)), _c("cream"))
					if lobe == 0 and f > 0.55 and f < 0.78 and i == int(roundf(float(n_steps) * 0.66)):
						ci.draw_rect(Rect2(roundf(xx - 1.0), roundf(yy - 1.0), 3.0, 3.0), _c("plum"))
						ci.draw_rect(Rect2(roundf(xx), roundf(yy), 1.0, 1.0), _c("cream"))

	# Wick body (use sheet bare_idle/idle front if available, else pixel silhouette)
	if wick_sheet != null and wick_sheet.animations.has("bare_idle"):
		wick_sheet.draw_actor(ci, p, "bare_idle", Vector2.DOWN, t, Color.WHITE, Vector2.ONE)
	elif wick_sheet != null and wick_sheet.animations.has("idle"):
		wick_sheet.draw_actor(ci, p, "idle", Vector2.DOWN, t, Color.WHITE, Vector2.ONE)
	else:
		_oval(ci, p.x, p.y - 8.0, 5.0, 6.0, _c("void"))
		_oval(ci, p.x, p.y - 8.0, 4.0, 5.0, _c("wine"))
		_oval(ci, p.x, p.y - 16.0, 5.0, 4.0, _c("void"))
		_oval(ci, p.x, p.y - 16.0, 4.0, 3.0, _c("cream"))
		ci.draw_rect(Rect2(p.x - 2.0, p.y - 16.0, 1.0, 2.0), _c("void"))
		ci.draw_rect(Rect2(p.x + 1.0, p.y - 16.0, 1.0, 2.0), _c("void"))

	# Hurt Pip cradled gently in Wick's cupped hands (soft jade/lime pulse, drooped right wing)
	var pip_p := Vector2(p.x, p.y - 10.0)
	var pulse: float = 0.55 + 0.35 * sin(t * 3.4) if not reduced else 0.7
	_glow(ci, pip_p.x, pip_p.y, 8.0, "lime", 0.32 * pulse)
	_px_line(ci, pip_p + Vector2(-1.0, 0.0), pip_p + Vector2(-5.0, -2.0), _c("ice", 0.85), 1.0)
	_px_line(ci, pip_p + Vector2(1.0, 0.0), pip_p + Vector2(4.0, 2.0), _c("stone", 0.85), 1.0) # damaged right wing resting
	ci.draw_rect(Rect2(pip_p.x - 2.0, pip_p.y - 1.0, 4.0, 3.0), _c("void"))
	ci.draw_rect(Rect2(pip_p.x - 1.0, pip_p.y - 1.0, 2.0, 2.0), _c("lime"))
	ci.draw_rect(Rect2(pip_p.x, pip_p.y - 1.0, 1.0, 1.0), _c("cream", pulse))

	# Ordinary warm apricot lantern hanging at Wick's wrist
	_draw_wrist_lantern(ci, p + Vector2(-8.0, -7.0), t, reduced)


static func _draw_wrist_lantern(ci: CanvasItem, pos: Vector2, t: float, reduced: bool) -> void:
	var lp: Vector2 = pos.round()
	var flick: float = 0.85 + 0.15 * sin(t * 6.0) if not reduced else 0.9
	_glow(ci, lp.x, lp.y, 11.0, "apricot", 0.45 * flick)
	ci.draw_rect(Rect2(lp.x - 3.0, lp.y - 3.0, 6.0, 7.0), _c("void"))
	ci.draw_rect(Rect2(lp.x - 2.0, lp.y - 2.0, 4.0, 5.0), _c("apricot"))
	ci.draw_rect(Rect2(lp.x - 1.0, lp.y - 1.0, 2.0, 3.0), _c("gold"))
	ci.draw_rect(Rect2(lp.x, lp.y, 1.0, 1.0), _c("cream"))


# ==============================================================================
# KEEPER'S CLOAK RELIC (drifting leaf & resting on Sundial Plaza & card art)
# ==============================================================================

## The Keeper's cloak: lying on the paving (`settled`) or as cloth in the air (`pos` = its foot).
static func draw_cloak_item(ci: CanvasItem, pos: Vector2, sway: float, settled: bool, t: float, reduced: bool) -> void:
	if settled:
		LxEpilogueSky.draw_heap(ci, pos, t, reduced)
		return
	LxEpilogueSky.draw_cloth(ci, pos.round() - Vector2(0.0, 22.0), 0.75, t, reduced, sway)


# ==============================================================================
# FRAMED REWARD CARD ("THE KEEPER'S CLOAK") & ARCADE NOTICE ("THE KEEPER")
# Exact match to luxel/ui/reward_card.gd framing!
# ==============================================================================

static func draw_cloak_card(ci: CanvasItem, t: float, reduced: bool) -> void:
	var sr: Rect2 = LxView.screen_rect(ci)
	var cx: float = floorf(sr.position.x + sr.size.x * 0.5)
	var nm: String = "THE KEEPER'S CLOAK"
	var ln: String = ("TAP HOOD" if LxTouchUi.on() else "SPACE") + " TO WEAR. FOES PASS. SHOWS SECRETS."
	var well_sz: float = 38.0
	var h: float = 48.0
	var tw: float = maxf(float(LxPixelFont.width(nm, 2)), float(LxPixelFont.width(ln, 1)))
	var w: float = roundf(minf(304.0, 10.0 + well_sz + 8.0 + tw + 10.0))
	var settle: float = 0.0 if reduced else roundf(2.0 * clampf(1.0 - t / 0.12, 0.0, 1.0))
	var box := Rect2(roundf(cx - w * 0.5), 24.0 + settle, w, h)

	ci.draw_rect(Rect2(box.position + Vector2(2.0, 2.0), box.size), _c("void", 0.9))
	var border_col: String = "cream" if (t < 0.08 and not reduced) else "coral"
	LxRestShopDemoDraw.frame(ci, box, "night", border_col, "cream", "dusk")

	var well := Rect2(box.position.x + 5.0, box.position.y + 5.0, well_sz, well_sz)
	LxRestShopDemoDraw.frame(ci, well, "void", "dusk", "night", "plum")
	var wc: Vector2 = well.get_center().round()
	var bob: float = 0.0 if reduced else roundf(sin(t * 4.0))
	# Draw Keeper's cloak emblem centered inside the sunk well with crisp cream rim (matches LxRewardCard._draw_art)
	_glow(ci, wc.x, wc.y, 15.0, "blue", 0.45)
	var cp := Vector2(wc.x, wc.y + 8.0 + bob)
	var rim_poly := PackedVector2Array([
		Vector2(cp.x, cp.y - 20), Vector2(cp.x - 5, cp.y - 14), Vector2(cp.x - 7, cp.y - 9),
		Vector2(cp.x - 11, cp.y - 6), Vector2(cp.x - 12, cp.y + 3), Vector2(cp.x + 12, cp.y + 3),
		Vector2(cp.x + 11, cp.y - 6), Vector2(cp.x + 7, cp.y - 9), Vector2(cp.x + 5, cp.y - 14),
	])
	ci.draw_colored_polygon(rim_poly, _c("cream", 0.90))
	draw_cloak_item(ci, cp, 0.0, false, t, reduced)

	var tx: float = well.end.x + 8.0
	LxPixelFont.draw_left(ci, nm, Vector2(tx, box.position.y + 11.0), _c("gold"), 2)
	LxPixelFont.draw_left(ci, ln, Vector2(tx, box.position.y + 30.0), _c("cream"), 1)


static func draw_arcade_notice(ci: CanvasItem, t: float, reduced: bool) -> void:
	var sr: Rect2 = LxView.screen_rect(ci)
	var cx: float = floorf(sr.position.x + sr.size.x * 0.5)
	var tag: String = "ARCADE UNLOCK"
	var nm: String = "THE KEEPER"
	var ln: String = "NOW PLAYABLE IN LUXEL ARCADE."
	var well_sz: float = 38.0
	var h: float = 48.0
	var tw: float = maxf(float(LxPixelFont.width(nm, 2)), float(LxPixelFont.width(ln, 1)))
	var w: float = roundf(minf(300.0, 10.0 + well_sz + 8.0 + tw + 14.0))
	var settle: float = 0.0 if reduced else roundf(2.0 * clampf(1.0 - t / 0.12, 0.0, 1.0))
	var box := Rect2(roundf(cx - w * 0.5), 24.0 + settle, w, h)

	ci.draw_rect(Rect2(box.position + Vector2(2.0, 2.0), box.size), _c("void", 0.9))
	var border_col: String = "cream" if (t < 0.08 and not reduced) else "sky"
	LxRestShopDemoDraw.frame(ci, box, "night", border_col, "cream", "dusk")

	var well := Rect2(box.position.x + 5.0, box.position.y + 5.0, well_sz, well_sz)
	LxRestShopDemoDraw.frame(ci, well, "void", "dusk", "night", "plum")
	var wc: Vector2 = well.get_center().round()
	_glow(ci, wc.x, wc.y, 14.0, "blue", 0.42)
	var mk: LxSpriteSheet = _keeper_sheet()
	if mk != null and mk.animations.has("idle"):
		mk.draw_actor(ci, Vector2(wc.x, wc.y + 11.0), "idle", Vector2.DOWN, t, Color.WHITE, Vector2.ONE)
	else:
		draw_cloak_item(ci, Vector2(wc.x, wc.y + 8.0), 0.0, false, t, reduced)
		ci.draw_rect(Rect2(wc.x - 1.0, wc.y - 3.0, 2.0, 2.0), _c("ice"))

	var tx: float = well.end.x + 8.0
	LxPixelFont.draw_left(ci, tag, Vector2(tx, box.position.y + 7.0), _c("sky"), 1)
	LxPixelFont.draw_left(ci, nm, Vector2(tx, box.position.y + 16.0), _c("gold"), 2)
	LxPixelFont.draw_left(ci, ln, Vector2(tx, box.position.y + 33.0), _c("cream"), 1)


static func draw_skip_bar(ci: CanvasItem, hold_frac: float) -> void:
	if hold_frac <= 0.005:
		return
	var sr: Rect2 = LxView.screen_rect(ci)
	var x: float = floorf(sr.end.x - 66.0)
	var y: float = floorf(sr.end.y - 9.0)
	LxPixelFont.draw_left(ci, "SKIP", Vector2(x, y), _c("stone"), 1)
	var bx: float = x + 22.0
	ci.draw_rect(Rect2(bx, y + 1.0, 36.0, 4.0), _c("void"))
	ci.draw_rect(Rect2(bx + 1.0, y + 2.0, roundf(34.0 * clampf(hold_frac, 0.0, 1.0)), 2.0), _c("gold"))
