class_name LxEpilogueSky
extends RefCounted
## EPIFIX (FINALE2 EPILOGUE review): Beat 11 (Afterimage) and Beat 12a (the way home) skies, and the Keeper's empty
## cloak drawn as one cloth everywhere it appears (adrift in the night, falling like a leaf, lying on the plaza, the
## reward card). Row-by-row 1 px spans on the 320x180 grid, only the 20 Last Light colours, Reduced Flashes aware.
## The island is far below and small (half scale, under a cloud rim) so the shot reads as sky, not as a map.

const D := preload("res://luxel/finale/epilogue/epilogue_draw.gd")

# Where the eye goes once it slips free (screen units from the 320x180 origin), and where the far toll answers.
const EYE_TO: Vector2 = Vector2(262.0, 46.0)
const TOLL_AT: Vector2 = Vector2(276.0, 118.0)


static func _c(n: String, a: float = 1.0) -> Color:
	return Color(LxPalette.color(n), a)


## The cloak as cloth: an empty hood with the snuffer point, shoulders, a body that flares to a ragged coral hem.
## `top` is the hood tip; `sc` 1.0 is 30 px tall. `sway` bends the cloth more toward the hem (wind, a falling leaf).
static func draw_cloth(ci: CanvasItem, top: Vector2, sc: float, t: float, reduced: bool, sway: float = 0.0, alpha: float = 1.0) -> void:
	var h: int = maxi(8, int(roundf(30.0 * sc)))
	var x0: float = roundf(top.x)
	var y0: float = roundf(top.y)
	var wind: float = 0.0 if reduced else 1.0
	var dd: float = LxSkyDraw.fine() # WIDE LOOK: 2 = the cloth on the 2x art grid (half world px); 1 = as before
	var u: float = 1.0 / dd
	var rows: int = int(float(h) * dd)
	for j: int in rows:
		var v: float = float(j) / float(rows - 1)        # 0 = hood tip, 1 = hem
		var hw: float
		if v < 0.08:
			hw = lerpf(0.5, 2.5, v / 0.08)                  # snuffer point
		elif v < 0.30:
			hw = 2.5 + 4.5 * sin((v - 0.08) / 0.22 * PI * 0.5)  # rounded hood
		elif v < 0.36:
			hw = lerpf(7.0, 5.5, (v - 0.30) / 0.06)         # the neck pulls in under the hood
		elif v < 0.46:
			hw = lerpf(5.5, 11.0, (v - 0.36) / 0.10)        # shoulders
		elif v < 0.70:
			hw = 11.0 + 1.5 * sin((v - 0.46) / 0.24 * PI)   # empty sleeves hanging at the sides
		else:
			hw = lerpf(10.5, 13.5, (v - 0.70) / 0.30)       # the skirt flares to the hem
		hw *= sc
		var bend: float = (sway * 7.0 * sc + wind * sin(t * 2.3 + float(j) * u * 0.21) * 1.6 * sc) * v * v
		var cx: float = x0 + roundf(bend * dd) * u
		var l: float = roundf((cx - hw) * dd) * u
		var r: float = roundf((cx + hw) * dd) * u
		var ragged: bool = v > 0.93
		var yj: float = y0 + float(j) * u
		for xi: int in range(int(l * dd), int(r * dd) + 1):
			var x: float = float(xi) * u
			var fx: float = (x - cx) / maxf(1.0, hw)  # -1 .. 1 across the cloth
			if ragged and int(absf(floorf(x) * 1.7 + roundf(t * 3.0 * wind))) % 4 == 0 and j == rows - 1:
				continue                                    # a tattered hem
			var col: String = "night"
			var fold: float = sin(fx * 6.5 + v * 1.5 + wind * t * 0.9)
			if v > 0.40 and fold > 0.55:
				col = "dusk"                                # long folds catch a little light
			elif v > 0.40 and fold < -0.8:
				col = "void"                                # and the creases between them
			if v > 0.46 and v < 0.70 and absf(absf(fx) - 0.72) < 0.07:
				col = "void"                                # where the empty sleeves part from the body
			if fx < -0.78:
				col = "mauve" if v > 0.36 else "plum"       # lit west rim
			elif fx > 0.84:
				col = "void"                                # shadow side
			if v > 0.90:
				col = "coral" if fold > 0.0 else "wine"     # the Keeper's coral-rose hem
			elif v > 0.86:
				col = "rose" if fx < -0.2 else "plum"
			ci.draw_rect(Rect2(x, yj, u, u), _c(col, alpha))
		# the outline keeps it one shape against stars and paving
		ci.draw_rect(Rect2(l - u, yj, u, u), _c("void", alpha * 0.9))
		ci.draw_rect(Rect2(r + u, yj, u, u), _c("void", alpha * 0.9))
	# the empty hood: a dark opening under the brim, and the brass clasp at the throat
	var ho_y: float = y0 + roundf(float(h) * 0.15)
	var ho_h: float = maxf(2.0, roundf(float(h) * 0.15))
	var ho_w: float = maxf(2.0, roundf(7.0 * sc))
	ci.draw_rect(Rect2(x0 - ho_w * 0.5, ho_y, ho_w, ho_h), _c("void", alpha))
	ci.draw_rect(Rect2(x0 - ho_w * 0.5, ho_y - u, ho_w, u), _c("mauve", alpha)) # the brim's lit edge: one art px
	var clasp_y: float = y0 + roundf(float(h) * 0.34)
	ci.draw_rect(Rect2(x0 - 2.0, clasp_y, 4.0, 1.0), _c("gold", alpha))
	ci.draw_rect(Rect2(x0 - 1.0, clasp_y + 1.0, 2.0, 1.0), _c("apricot", alpha))


## The cloak lying on the paving where it settled: a soft heap, the hood folded back at one end, the hem along the
## front. Reads as cloth on stone (not a cone). `pos` is its foot.
static func draw_heap(ci: CanvasItem, pos: Vector2, t: float, reduced: bool) -> void:
	var p: Vector2 = pos.round()
	D._oval(ci, p.x, p.y + 1.0, 14.0, 3.0, _c("void", 0.45))
	var rows: Array = [ # [dy, left, right] spans of the heap, west to east
		[-8, -4, 3], [-7, -7, 6], [-6, -9, 9], [-5, -11, 11], [-4, -12, 12], [-3, -13, 13], [-2, -13, 13], [-1, -13, 12], [0, -12, 11],
	]
	for rw: Array in rows:
		var dy: int = int(rw[0])
		for x: int in range(int(rw[1]), int(rw[2]) + 1):
			var col: String = "night"
			if absf(sin(float(x) * 0.9 + float(dy) * 0.5)) > 0.86:
				col = "dusk"
			if x <= int(rw[1]) + 1 and dy < -2:
				col = "mauve"
			if dy >= -1:
				col = "coral" if (x + dy) % 3 != 0 else "wine"
			ci.draw_rect(Rect2(p.x + float(x), p.y + float(dy), 1.0, 1.0), _c(col))
		ci.draw_rect(Rect2(p.x + float(rw[1]) - 1.0, p.y + float(dy), 1.0, 1.0), _c("void"))
		ci.draw_rect(Rect2(p.x + float(rw[2]) + 1.0, p.y + float(dy), 1.0, 1.0), _c("void"))
	ci.draw_rect(Rect2(p.x - 4.0, p.y - 9.0, 8.0, 1.0), _c("void"))
	# the hood folded back on the west end: its empty opening, the snuffer point lying flat
	ci.draw_rect(Rect2(p.x - 11.0, p.y - 6.0, 5.0, 3.0), _c("void"))
	ci.draw_rect(Rect2(p.x - 11.0, p.y - 7.0, 5.0, 1.0), _c("plum"))
	ci.draw_rect(Rect2(p.x - 16.0, p.y - 4.0, 3.0, 1.0), _c("dusk"))
	ci.draw_rect(Rect2(p.x - 17.0, p.y - 4.0, 1.0, 1.0), _c("void"))
	ci.draw_rect(Rect2(p.x - 2.0, p.y - 6.0, 2.0, 2.0), _c("gold"))   # the clasp
	if not reduced and fposmod(t, 2.4) < 0.35:
		ci.draw_rect(Rect2(p.x - 9.0, p.y - 5.0, 1.0, 1.0), _c("ice")) # a cold glint left in the hood


# ==============================================================================
# BEAT 11: AFTERIMAGE (0.000 .. 9.000 s; toll at 6.000 s)
# ==============================================================================

static func draw_afterimage(ci: CanvasItem, t: float, reduced: bool, wick_sheet: LxSpriteSheet = null) -> void:
	var sr: Rect2 = LxView.screen_rect(ci)
	var ox: float = floorf(sr.position.x + sr.size.x * 0.5) - 160.0
	var oy: float = floorf(sr.position.y + sr.size.y * 0.5) - 90.0
	var dawn_hint: float = D._u(t, 7.4, 9.0)
	ci.draw_rect(sr.grow(2.0), _c("void"))
	D._dither_band(ci, sr.position.x, oy + 120.0, sr.size.x, _c("void"), _c("night"))
	ci.draw_rect(Rect2(sr.position.x, oy + 124.0, sr.size.x, sr.size.y), _c("night"))
	D._glow(ci, ox + 160.0, oy + 160.0, 120.0, "deep", 0.45)
	if dawn_hint > 0.01:
		ci.draw_rect(Rect2(sr.position.x, oy + 140.0, sr.size.x, 50.0), _c("plum", 0.40 * dawn_hint))
	# stars
	for i: int in 110:
		var sx: float = ox + D._h(i) * 320.0
		var sy: float = oy + D._h(i + 45) * 150.0
		var tw: float = (0.55 + 0.45 * sin(t * 2.0 + float(i) * 1.7)) if not reduced else 0.75
		var sz: float = 2.0 if i % 19 == 0 else 1.0
		ci.draw_rect(Rect2(roundf(sx), roundf(sy), sz, sz), _c("sky" if i % 4 == 0 else ("cream" if i % 7 == 0 else "mauve"), tw * (1.0 - dawn_hint * 0.5)))
	# thin night clouds drifting behind the cloak
	for i: int in 5:
		var cx: float = ox + fposmod(D._h(i + 61) * 380.0 + t * (5.0 + float(i)), 380.0) - 30.0
		var cy: float = oy + 22.0 + D._h(i + 66) * 70.0
		var w: float = 26.0 + D._h(i + 70) * 22.0
		ci.draw_rect(Rect2(roundf(cx - w), roundf(cy), roundf(w * 2.0), 2.0), _c("dusk", 0.55))
		ci.draw_rect(Rect2(roundf(cx - w * 0.6), roundf(cy - 1.0), roundf(w * 1.2), 1.0), _c("plum", 0.45))
	# Bell Isle, far below and small, sinking into the cloud rim
	var isl: Texture2D = D._night_island()
	if isl != null:
		var ia: float = (0.45 + 0.30 * D._u(t, 0.4, 2.6))
		ci.draw_texture_rect(isl, Rect2(roundf(ox + 80.0), roundf(oy + 118.0), 160.0, 90.0), false, Color(0.72, 0.72, 0.86, ia))
	for i: int in 26:
		var bx: float = ox + D._h(i + 1) * 360.0 - 20.0
		var by: float = oy + 160.0 + D._h(i + 6) * 18.0
		D._oval(ci, bx, by, 22.0 + D._h(i + 8) * 10.0, 7.0 + D._h(i + 7) * 7.0, _c("dusk" if i % 2 == 0 else "night", 0.95))
	# Wick, small and far, drifting down out of frame with Pip and the ordinary lantern
	if t < 3.6:
		var drift: float = D._u(t, 1.5, 3.5)
		var wa: float = 1.0 - drift
		var wp := Vector2(ox + 150.0, oy + 132.0 + drift * 40.0)
		if wick_sheet != null and wick_sheet.animations.has("descend"):
			wick_sheet.draw_actor(ci, wp.round(), "descend", Vector2.DOWN, t, Color(1.0, 1.0, 1.0, wa), Vector2(0.5, 0.5))
		D._glow(ci, wp.x - 4.0, wp.y - 4.0, 6.0, "apricot", 0.6 * wa)
	# falling ash and the last embers of the clash
	for i: int in 26:
		var f: float = fposmod(t * 0.14 + D._h(i + 3), 1.0)
		var px: float = ox + 40.0 + D._h(i + 9) * 240.0 + sin(f * 6.0 + float(i)) * 6.0
		var py: float = oy + 10.0 + 150.0 * f
		ci.draw_rect(Rect2(roundf(px), roundf(py), 1.0, 1.0), _c("gold" if i % 3 == 0 else "mauve", 0.8 * (1.0 - f)))
	# The empty cloak, hanging in the sky and swaying: cloth adrift, about twice Wick's height
	var kx: float = ox + 128.0 + (sin(t * 0.7) * 6.0 if not reduced else 0.0)
	var ky: float = oy + 34.0 + (sin(t * 1.1) * 2.0 if not reduced else 0.0)
	var sway: float = sin(t * 1.3) * 0.8 if not reduced else 0.0
	draw_cloth(ci, Vector2(kx, ky), 1.55, t, reduced, sway)
	# The eye: wakes in the empty hood (3.375 s), slips free (4.125 s), dwindles into the far sky by 5.8 s
	var hood := Vector2(roundf(kx), roundf(ky + 11.0))
	var wake: float = D._u(t, 3.375, 4.0)
	var move: float = D._u(t, 4.125, 5.6)
	var fade: float = 1.0 - D._u(t, 5.3, 5.85)
	if wake > 0.01 and fade > 0.01:
		var a: float = wake * fade
		var to := Vector2(ox + EYE_TO.x, oy + EYE_TO.y)
		var ep: Vector2 = hood.lerp(to, move) - Vector2(0.0, sin(move * PI) * 16.0)
		for i: int in 12:
			var k: float = maxf(0.0, move - float(i) * 0.018)
			var tp: Vector2 = hood.lerp(to, k) - Vector2(0.0, sin(k * PI) * 16.0)
			if move > 0.02:
				ci.draw_rect(Rect2(tp.round(), Vector2.ONE), _c("sky" if i % 2 == 0 else "blue", a * (1.0 - float(i) / 12.0)))
		var s: float = 1.0 - 0.6 * move
		D._glow(ci, ep.x, ep.y, 14.0 * s, "blue", 0.75 * a)
		D._oval(ci, ep.x, ep.y, maxf(1.0, 4.0 * s), maxf(1.0, 1.5 * s), _c("sky", a))
		ci.draw_rect(Rect2(roundf(ep.x), roundf(ep.y - 1.0), 1.0, 2.0 if s > 0.6 else 1.0), _c("ice", a))
	# The far toll (6.000 s): a small flare low on the horizon and its sound spreading as rings
	if t >= 5.95:
		var u: float = clampf((t - 5.95) / 2.6, 0.0, 1.0)
		var fl: float = D._u(t, 5.95, 6.12) * (1.0 - D._u(t, 6.3, 7.2))
		var fp := Vector2(ox + TOLL_AT.x, oy + TOLL_AT.y)
		if fl > 0.01:
			D._spark(ci, fp.x, fp.y, _c("cream", fl), 2)
		for k: int in 3:
			var uk: float = clampf(u * 1.3 - float(k) * 0.18, 0.0, 1.0)
			if uk <= 0.0 or uk >= 1.0:
				continue
			var rr: float = 4.0 + uk * 38.0
			D._ring(ci, fp.x, fp.y, rr, rr * 0.8, _c("gold" if k == 0 else "apricot", (1.0 - uk) * 0.6), 1.0)
	var fade_in: float = 1.0 - D._u(t, 0.0, 0.55)
	if fade_in > 0.01:
		ci.draw_rect(sr.grow(2.0), _c("void", fade_in * 0.75))
	var fade_out: float = D._u(t, 8.25, 9.0)
	if fade_out > 0.01:
		ci.draw_rect(sr.grow(2.0), _c("night", fade_out * 0.75))


# ==============================================================================
# BEAT 12a: THE WAY HOME (0.000 .. 7.500 s)
# ==============================================================================

static func draw_descent(ci: CanvasItem, t: float, wick_sheet: LxSpriteSheet, reduced: bool) -> void:
	var sr: Rect2 = LxView.screen_rect(ci)
	var cx: float = floorf(sr.position.x + sr.size.x * 0.5)
	var ox: float = cx - 160.0
	var oy: float = floorf(sr.position.y + sr.size.y * 0.5) - 90.0
	var dawn: float = D._u(t, 0.0, 2.2)
	var approach: float = D._u(t, 2.4, 7.4)
	# dawn sky bands (deep -> plum -> coral -> apricot -> gold -> cream) with dithered seams
	ci.draw_rect(sr.grow(2.0), _c("night" if dawn < 0.35 else "deep"))
	var bands: Array = [["deep", 0.0, 38.0], ["plum", 40.0, 30.0], ["coral", 72.0, 28.0], ["apricot", 102.0, 28.0], ["gold", 132.0, 24.0], ["cream", 158.0, 40.0]]
	for i: int in bands.size():
		var b: Array = bands[i]
		var ca: Color = _c(str(b[0]), 0.35 + 0.65 * dawn)
		ci.draw_rect(Rect2(sr.position.x, oy + float(b[1]), sr.size.x, float(b[2])), ca)
		if i + 1 < bands.size():
			var nb: Array = bands[i + 1]
			D._dither_band(ci, sr.position.x, oy + float(nb[1]) - 4.0, sr.size.x, ca, _c(str(nb[0]), 0.35 + 0.65 * dawn))
	var sun_u: float = D._u(t, 1.0, 3.0)
	if sun_u > 0.01:
		var sun_y: float = oy + 156.0 - 16.0 * sun_u
		D._glow(ci, cx + 60.0, sun_y, 80.0 * sun_u, "gold", 0.5 * sun_u)
		D._oval(ci, cx + 60.0, sun_y, 22.0 * sun_u, 11.0 * sun_u, _c("cream", 0.75 * sun_u))
	# Bell Isle below in dawn light, growing as Wick comes down (never past its own size: no scaled-up edges)
	var isl: Texture2D = D._dawn_island()
	if isl != null:
		var isc: float = lerpf(0.5, 1.0, approach)
		var iw: float = roundf(320.0 * isc)
		var ih: float = roundf(180.0 * isc)
		var iy: float = oy + lerpf(118.0, 40.0, approach)
		ci.draw_texture_rect(isl, Rect2(roundf(cx - iw * 0.5), roundf(iy), iw, ih), false, Color(1.0, 1.0, 1.0, 0.35 + 0.65 * dawn))
		# cloud banks on both ends of the island hide its far edges
		for d: int in [-1, 1]:
			for k: int in 3:
				var bx: float = cx + float(d) * (iw * (0.30 + 0.07 * float(k)))
				var by: float = iy + ih * (0.30 + 0.16 * float(k)) + sin(t * 0.8 + float(k)) * 2.0
				D._cloud_puff(ci, bx, by, 30.0 * isc + 8.0, 9.0 * isc + 3.0, _c("cream", 0.95 * dawn), _c("gold", 0.92 * dawn), _c("rose", 0.88 * dawn))
	# clouds drifting up past Wick
	for i: int in 12:
		var cxp: float = ox + D._h(i + 21) * 350.0 - 15.0
		var cyp: float = oy + fposmod(D._h(i + 37) * 230.0 - t * (16.0 + D._h(i + 9) * 14.0), 230.0) - 25.0
		D._cloud_puff(ci, cxp, cyp, 18.0 + D._h(i + 12) * 18.0, 6.0 + D._h(i + 15) * 5.0, _c("cream", 0.8 * dawn), _c("gold" if i % 2 == 0 else "apricot", 0.78 * dawn), _c("rose", 0.68 * dawn))
	var enter: float = D._u(t, 1.2, 2.5)
	if enter > 0.01:
		# the same cloth as in the night sky, coming down behind Wick like a dark leaf
		var st: float = t * 1.45
		var cl := Vector2(cx + 46.0 + sin(st) * 20.0 - approach * 14.0, oy - 30.0 + enter * 52.0 + sin(st * 2.0) * 4.0 + approach * 10.0)
		draw_cloth(ci, cl, 0.8, t, reduced, cos(st) * 1.2)
		var wp := Vector2(cx - 14.0 + (sin(t * 1.15) * 10.0 if not reduced else 0.0), oy - 22.0 + enter * 104.0 + (sin(t * 2.2) * 3.0 if not reduced else 0.0) + approach * 14.0)
		D.draw_descend_wick(ci, wp, t, wick_sheet, reduced, 1.0)
	for i: int in 7:
		var fxp: float = ox + D._h(i + 71) * 360.0 - 20.0
		var fyp: float = oy + fposmod(D._h(i + 83) * 240.0 - t * (34.0 + D._h(i + 5) * 18.0), 240.0) - 30.0
		D._cloud_puff(ci, fxp, fyp, 20.0 + D._h(i + 44) * 16.0, 6.0 + D._h(i + 48) * 4.0, _c("cream", 0.42 * dawn), _c("cream", 0.3 * dawn), _c("gold", 0.24 * dawn))
	for i: int in 22:
		var mx: float = ox + D._h(i + 101) * 320.0
		var my: float = oy + fposmod(D._h(i + 107) * 190.0 - t * 24.0, 190.0)
		ci.draw_rect(Rect2(roundf(mx), roundf(my), 1.0, 1.0), _c("cream" if i % 2 == 0 else "gold", 0.7 * dawn))
	var xfade: float = D._u(t, 6.7, 7.5)
	if xfade > 0.01:
		ci.draw_rect(sr.grow(2.0), _c("apricot" if not reduced else "gold", xfade))
