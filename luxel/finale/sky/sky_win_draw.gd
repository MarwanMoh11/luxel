extends RefCounted
## FINALE3 ENDING: the win's drawing (state in LxSkyWin). On the game's pixel grid: rects only, no smooth vectors.
## World layer (z 200 over the arena): the flooded mouth, the light cracking out of his face, his body as specks (one
## per pixel of his own sheet frame at the clash's 2x, so the disintegration IS him), the blast rings, the white
## swallowing the view, then his empty cloak and the fleeing eyes. Screen layer (12, over the letterbox): the white.

const Maw := preload("res://luxel/finale/sky/sky_maw.gd")

const BURST_ANIM: String = "maw_burst"
const BURST_FRAME: int = 3


static func c(key: String, a: float = 1.0) -> Color:
	var col: Color = LxPalette.color(key)
	col.a = a
	return col


static func _u(t: float, a: float, b: float) -> float:
	return clampf((t - a) / maxf(0.001, b - a), 0.0, 1.0)


static func _ease(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)


static func _h(i: int) -> float:
	return fposmod(sin(float(i) * 12.9898 + 78.233) * 43758.5453, 1.0)


static func _fred() -> bool:
	return LxHudFx.flash_reduced()


# ---- his body as specks --------------------------------------------------------------------------------------------

## One speck per opaque pixel of his maw_burst frame (as sky_maw draws it at 2x): where it sits, its colour, and when
## it lets go (the mouth first, the edges last, with a little grain).
static func build_specks(win: LxSkyWin) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var k: LxSkyKeeper = win.f.keeper
	if k == null or not is_instance_valid(k) or k._sprite_sheet == null:
		return out
	var src: Rect2 = Maw._rect(k, BURST_ANIM, BURST_FRAME)
	var img: Image = LxSpriteSheet._source_image(k._sprite_sheet.tex)
	if img == null or src.size.x <= 0.0:
		return out
	var my: float = Maw.ANCHOR.y + float((Maw.MOUTH_Y[BURST_ANIM] as Array)[BURST_FRAME])
	var sc: float = Maw.BIG
	var maxd: float = 1.0
	var tmp: Array[Dictionary] = []
	var n: int = 0
	for sy: int in int(Maw.FADE_END):
		for sx: int in int(src.size.x):
			var px: Color = img.get_pixel(int(src.position.x) + sx, int(src.position.y) + sy)
			if px.a < 0.5:
				continue
			var a: float = 1.0 if float(sy) < Maw.CUT_Y else 1.0 - (float(sy) - Maw.CUT_Y + 1.0) / (Maw.FADE_END - Maw.CUT_Y)
			if a <= 0.05:
				continue
			var home: Vector2 = (win.mouth + Vector2(float(sx) - Maw.ANCHOR.x, float(sy) - my) * sc).round()
			var d: float = home.distance_to(win.mouth)
			maxd = maxf(maxd, d)
			tmp.append({"home": home, "p": home, "v": Vector2.ZERO, "col": px, "a": a, "d": d, "h": _h(n), "age": -1.0})
			n += 1
	for s: Dictionary in tmp:
		var dn: float = float(s["d"]) / maxd
		s["rel"] = LxSkyWin.T_BOOM - 0.04 + 0.85 * (0.72 * dn + 0.28 * float(s["h"]))
		s["life"] = 0.55 + 0.7 * float(s["h"])
		out.append(s)
	return out


## The blast: three rings and a hard core out of the mouth.
static func boom(win: LxSkyWin) -> void:
	for i: int in 3:
		win.rings.append({"t": -float(i) * 0.13, "r0": 6.0 + float(i) * 4.0, "grow": 260.0 - float(i) * 50.0, "col": ["cream", "gold", "apricot"][i]})


static func step(win: LxSkyWin, dt: float) -> void:
	var t: float = win.t
	for s: Dictionary in win.specks:
		if t < float(s["rel"]):
			continue
		if float(s["age"]) < 0.0:
			s["age"] = 0.0
			var dir: Vector2 = ((s["home"] as Vector2) - win.mouth).normalized()
			if dir.length_squared() < 0.1:
				dir = Vector2.from_angle(float(s["h"]) * TAU)
			s["v"] = dir * (55.0 + 140.0 * float(s["h"])) + Vector2(0.0, -30.0)
		s["age"] = float(s["age"]) + dt
		var v: Vector2 = s["v"] as Vector2
		v = v * maxf(0.0, 1.0 - 1.7 * dt) + Vector2(0.0, -26.0) * dt # light rises
		s["v"] = v
		s["p"] = (s["p"] as Vector2) + v * dt
	for r: Dictionary in win.rings:
		r["t"] = float(r["t"]) + dt
	var i: int = win.wisps.size() - 1
	while i >= 0:
		var w: Dictionary = win.wisps[i]
		w["age"] = float(w["age"]) + dt
		w["p"] = (w["p"] as Vector2) + Vector2(-3.0, -4.0) * dt
		if float(w["age"]) > 1.1:
			win.wisps.remove_at(i)
		i -= 1
	if t >= LxSkyWin.T_RUN and t < LxSkyWin.T_GONE and int(t * 14.0) != int((t - dt) * 14.0):
		win.wisps.append({"p": win.eyes + Vector2(-2.0, 0.0), "age": 0.0, "s": win.eye_scale})


# ---- world ---------------------------------------------------------------------------------------------------------

static func draw_world(win: LxSkyWin, ci: CanvasItem) -> void:
	var t: float = win.t
	if t < LxSkyWin.T_BOOM:
		_draw_flood(win, ci, t)
	if t >= LxSkyWin.T_BOOM and t < LxSkyWin.T_WHITE:
		_draw_core(win, ci, t)
	if t >= LxSkyWin.T_BOOM - 0.06 and t < LxSkyWin.T_WHITE + 0.4:
		_draw_specks(win, ci, t)
	if t >= LxSkyWin.T_BOOM:
		_draw_rings(win, ci, t)
	if t >= LxSkyWin.T_WHITE:
		_draw_cloak(win, ci, t)
	if t >= LxSkyWin.T_EYES and t < LxSkyWin.T_GONE + 0.3:
		_draw_eyes(win, ci, t)


## The beam floods his open mouth: the jaws gape wider and can't close; light splits out through his face.
static func _draw_flood(win: LxSkyWin, ci: CanvasItem, t: float) -> void:
	var k: LxSkyKeeper = win.f.keeper
	var u: float = _u(t, 0.0, LxSkyWin.T_BOOM)
	var shake: Vector2 = Vector2(roundf(sin(t * 61.0) * 2.0 * u), roundf(cos(t * 53.0) * 1.0 * u)) if not _fred() else Vector2.ZERO
	var m: Vector2 = win.mouth + shake
	var tint: Color = Color.WHITE.lerp(Color(1.6, 1.45, 1.2, 1.0), u * (0.5 if _fred() else 1.0))
	Maw.draw_mouth_frame(ci, k, m, Maw.BIG + 0.12 * u, BURST_ANIM, mini(3, int(u * 4.0)), tint)
	Maw.draw_throat(ci, m, Maw.BIG, 1.0 + 0.6 * u, t, u)
	# cracks of light breaking out of his face: dotted 2 px rays that grow, more and longer as it builds
	var n: int = 5 + int(u * 11.0)
	for i: int in n:
		var ang: float = float(i) * 2.399 + 0.6
		var len: float = (10.0 + 70.0 * u) * (0.6 + 0.4 * _h(i + 7))
		var dir: Vector2 = Vector2.from_angle(ang)
		var steps: int = int(len / 3.0)
		for s: int in steps:
			var p: Vector2 = (m + dir * (8.0 + float(s) * 3.0)).round()
			var fade: float = 1.0 - float(s) / float(maxi(1, steps))
			ci.draw_rect(Rect2(p - Vector2.ONE, Vector2(2.0, 2.0)), c("cream" if s % 3 == 0 else "gold", 0.9 * fade))


static func _draw_specks(win: LxSkyWin, ci: CanvasItem, t: float) -> void:
	for s: Dictionary in win.specks:
		var col: Color = s["col"] as Color
		var a: float = float(s["a"])
		var rel: float = float(s["rel"])
		if t < rel:
			var glow: float = _u(t, rel - 0.22, rel)  # the edge about to go flares cream
			col = col.lerp(c("cream"), glow)
			ci.draw_rect(Rect2(s["home"] as Vector2, Vector2(2.0, 2.0)), Color(col, a))
			continue
		var age: float = float(s["age"])
		var life: float = float(s["life"])
		if age > life:
			continue
		var v: float = age / life
		var heat: Color = c("cream") if v < 0.25 else c("gold").lerp(Color.WHITE, (v - 0.25) / 0.75)
		col = col.lerp(heat, clampf(v * 3.0, 0.0, 1.0))
		var sz: float = 2.0 if v < 0.55 else 1.0
		ci.draw_rect(Rect2((s["p"] as Vector2).round(), Vector2(sz, sz)), Color(col, a * (1.0 - v * v)))


static func _draw_rings(win: LxSkyWin, ci: CanvasItem, _t: float) -> void:
	for r: Dictionary in win.rings:
		var rt: float = float(r["t"])
		if rt < 0.0 or rt > 1.0:
			continue
		var rad: float = float(r["r0"]) + float(r["grow"]) * _ease(clampf(rt / 0.8, 0.0, 1.0))
		var a: float = (1.0 - rt) * (0.7 if _fred() else 1.0)
		var pts: int = int(rad * 0.9) + 12
		for i: int in pts:
			var ang: float = float(i) / float(pts) * TAU
			var p: Vector2 = (win.mouth + Vector2(cos(ang), sin(ang) * 0.8) * rad).round()
			ci.draw_rect(Rect2(p - Vector2.ONE, Vector2(2.0, 2.0)), c(str(r["col"]), a))


## The blast's core: white-hot, ragged at the edge (each pixel row its own length), spikes of light out of it; it
## swells for half a second and then sinks into the white climbing over the screen.
static func _draw_core(win: LxSkyWin, ci: CanvasItem, t: float) -> void:
	var u: float = _u(t, LxSkyWin.T_BOOM, LxSkyWin.T_BOOM + 0.5)
	var fade: float = 1.0 - _u(t, LxSkyWin.T_WHITE - 0.4, LxSkyWin.T_WHITE)
	if fade <= 0.0:
		return
	var r: float = lerpf(4.0, 30.0, _ease(u)) + 2.0 * sin(t * 30.0)
	var o: Vector2 = win.mouth.round()
	var flick: int = int(t * 20.0)
	for layer: int in 3:
		var rr: float = r * [1.0, 0.72, 0.42][layer]
		var col: Color = [c("gold", fade), c("cream", fade), Color(1.0, 1.0, 1.0, fade)][layer]
		var y: float = -rr
		while y <= rr:
			var hw: float = sqrt(maxf(0.0, rr * rr - y * y)) * 1.2
			hw = roundf(hw * (0.82 + 0.3 * _h(int(y) * 7 + flick + layer * 31)))
			ci.draw_rect(Rect2(o.x - hw, o.y + y, hw * 2.0, 2.0), col)
			y += 2.0
	for i: int in 12: # spikes
		var ang: float = float(i) / 12.0 * TAU + 0.13
		var len: float = r * (1.4 + 1.6 * _h(i + flick * 3))
		var dir: Vector2 = Vector2.from_angle(ang)
		var steps: int = int(len / 2.0)
		for s2: int in steps:
			var p: Vector2 = (o + dir * (r * 0.6 + float(s2) * 2.0)).round()
			ci.draw_rect(Rect2(p, Vector2(2.0, 2.0)), c("cream" if s2 < steps / 2 else "gold", fade * (1.0 - float(s2) / float(maxi(1, steps)))))


## His cloak, empty, where he was: floating down slowly, swaying like a leaf; gold and mauve ash drifting off it.
static func _draw_cloak(win: LxSkyWin, ci: CanvasItem, t: float) -> void:
	var sway: float = sin((t - LxSkyWin.T_REVEAL) * 0.9 + 0.5) * 0.3
	LxEpilogueSky.draw_cloth(ci, win.cloak_top.round(), 1.3, t * 0.6, true, sway) # one slow sway, no ripple
	for i: int in 10:
		var age: float = fposmod(t * 0.35 + _h(i + 3), 1.0)
		var p: Vector2 = win.cloak_top + Vector2(-18.0 + 36.0 * _h(i + 11) + sin(t + float(i)) * 3.0, 10.0 + 40.0 * _h(i + 5) - age * 30.0)
		ci.draw_rect(Rect2(p.round(), Vector2.ONE), c("gold" if i % 2 == 0 else "mauve", 0.8 * (1.0 - age)))


## Him: two cold blue eyes in a scrap of dark, then a small hunched shape on spindly legs running for the far clouds.
static func _draw_eyes(win: LxSkyWin, ci: CanvasItem, t: float) -> void:
	var s: float = win.eye_scale
	var p: Vector2 = win.eyes.round()
	var gone: float = _u(t, LxSkyWin.T_GONE - 0.6, LxSkyWin.T_GONE + 0.2)
	# the dark gathering out of the ash (eyes phase)
	var form: float = _u(t, LxSkyWin.T_EYES, LxSkyWin.T_RUN)
	if form < 1.0:
		for i: int in 14:
			var ang: float = float(i) * 2.399
			var rr: float = (1.0 - form) * (14.0 + 10.0 * _h(i)) + 2.0
			var q: Vector2 = (p + Vector2(cos(ang + t), sin(ang + t) * 0.6) * rr).round()
			ci.draw_rect(Rect2(q, Vector2.ONE), c("void", 0.4 + 0.6 * form))
	for w: Dictionary in win.wisps: # the dark he leaves behind as he runs
		var wa: float = 1.0 - float(w["age"]) / 1.1
		ci.draw_rect(Rect2((w["p"] as Vector2).round(), Vector2.ONE), c("night", 0.7 * wa * (1.0 - gone)))
	var body_a: float = form * (1.0 - _u(t, LxSkyWin.T_GONE - 0.9, LxSkyWin.T_GONE - 0.3))
	var running: bool = t >= LxSkyWin.T_RUN and not (t >= LxSkyWin.T_LOOK and t < LxSkyWin.T_LOOK + 1.3)
	var bob: float = roundf(absf(sin(t * 18.0)) * 1.0) if running else 0.0
	var body: Vector2 = p + Vector2(0.0, -bob)
	if body_a > 0.02:
		# a hunched bell of dark, the size of a thumbnail of him
		var rows: Array = [2, 4, 4, 5] if s > 0.42 else [2, 3, 3]
		if s > 0.6:
			rows = [2, 4, 6, 6, 7, 7]
		for j: int in rows.size():
			var hw: float = float(int(rows[j])) * 0.5
			var ry: float = body.y - float(rows.size() - j) + 2.0
			ci.draw_rect(Rect2(roundf(body.x - hw), ry, roundf(hw * 2.0), 1.0), c("void", body_a))
			# a moonlit edge, so the shape shows against the night sky
			var rim: Color = c("mauve" if j < 2 else "dusk", body_a * 0.9)
			ci.draw_rect(Rect2(roundf(body.x - hw) - 1.0, ry, 1.0, 1.0), rim)
			ci.draw_rect(Rect2(roundf(body.x + hw), ry, 1.0, 1.0), rim)
			if j == 0:
				ci.draw_rect(Rect2(roundf(body.x - hw), ry - 1.0, roundf(hw * 2.0), 1.0), rim)
		# spindly legs scuttling (two pairs, out of step)
		var legs: int = 2 if s > 0.42 else 1
		for l: int in legs:
			for side: int in [-1, 1]:
				var ph: float = sin(t * 22.0 + float(l) * PI * 0.5 + (0.0 if side < 0 else PI)) if running else 0.0
				var lx: float = body.x + float(side) * (2.0 + float(l)) + roundf(ph * 1.5)
				var ll: int = 3 if s > 0.6 else 2
				for q: int in ll:
					ci.draw_rect(Rect2(roundf(lx + float(side) * float(q) * 0.5), body.y + 2.0 + float(q), 1.0, 1.0), c("night", body_a))
	# the eyes: two blue points with an ice core and a cold glow; they blink, and once he stops they turn back to us
	var eye_a: float = _u(t, LxSkyWin.T_EYES + 0.15, LxSkyWin.T_EYES + 0.5) * (1.0 - _u(t, LxSkyWin.T_GONE - 0.15, LxSkyWin.T_GONE + 0.25))
	if eye_a <= 0.01:
		return
	var looking: bool = t >= LxSkyWin.T_LOOK and t < LxSkyWin.T_LOOK + 1.3
	var gap: float = 3.0 if (looking or s > 0.6) else 2.0
	var blink: bool = fposmod(t, 2.3) < 0.09 or (looking and absf(t - LxSkyWin.T_LOOK - 0.45) < 0.06)
	var ey: float = body.y - 2.0 - (1.0 if s > 0.6 else 0.0)
	var ex: float = body.x - gap * 0.5 + (0.0 if looking else 1.0) # running: the eyes lead, to the right
	for e: int in 2:
		var q: Vector2 = Vector2(roundf(ex + float(e) * gap), roundf(ey))
		ci.draw_rect(Rect2(q - Vector2.ONE, Vector2(3.0, 3.0)), c("blue", 0.55 * eye_a))
		if blink:
			ci.draw_rect(Rect2(q, Vector2(1.0, 1.0)), c("deep", eye_a))
		else:
			ci.draw_rect(Rect2(q, Vector2(1.0, 1.0)), c("ice", eye_a))
			if looking or s > 0.6:
				ci.draw_rect(Rect2(q + Vector2(0.0, 1.0), Vector2(1.0, 1.0)), c("sky", eye_a))
	if running: # a cold streak behind the eyes
		for i: int in 3:
			ci.draw_rect(Rect2(Vector2(roundf(ex - 2.0 - float(i) * 2.0), roundf(ey)), Vector2(1.0, 1.0)), c("sky", eye_a * (0.5 - 0.15 * float(i))))


# ---- screen --------------------------------------------------------------------------------------------------------

## How white the whole screen is at win time t (0..1).
static func white_alpha(t: float) -> float:
	var a: float = 0.0
	if t >= LxSkyWin.T_BOOM and t < LxSkyWin.T_BOOM + 0.1 and not _fred():
		a = 0.6 # the rip of the blast (Reduced Flashes: no spike, the white only grows)
	var climb: float = _u(t, LxSkyWin.T_BOOM + 0.55, LxSkyWin.T_WHITE)
	a = maxf(a, climb * climb * climb)
	if t >= LxSkyWin.T_REVEAL:
		a = 1.0 - _ease(_u(t, LxSkyWin.T_REVEAL, LxSkyWin.T_REVEAL + LxSkyWin.REVEAL_S))
	return a


static func draw_screen(win: LxSkyWin, ci: CanvasItem) -> void:
	var t: float = win.t
	var sr: Rect2 = LxView.screen_rect(ci).grow(4.0)
	var a: float = white_alpha(t)
	if a > 0.0:
		ci.draw_rect(sr, Color(1.0, 1.0, 1.0, a))
	if win.skip_hold > 0.01:
		LxEpilogueDraw.draw_skip_bar(ci, win.skip_hold / LxSkyWin.SKIP_HOLD_S)
