extends RefCounted
## FINALE3 ENDING: the win's drawing (state in LxSkyWin). On the game's pixel grid: rects only, no smooth vectors.
## World layer (z 200 over the arena): his empty cloak and the blue light that wells out of it (BEAM2: the flood, the burst and the white
## swelling out of his mouth are beam_clash.gd's; he no longer comes apart). Screen layer (12, over the letterbox): the white.

const Maw := preload("res://luxel/finale/sky/sky_maw.gd")

const BURST_ANIM: String = "maw_burst"
const BURST_FRAME: int = 3
const CLOAK_SC: float = 1.3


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
	while i >= 0: # blue motes: they drift a little and fade into the dark
		var w: Dictionary = win.wisps[i]
		w["age"] = float(w["age"]) + dt
		w["p"] = (w["p"] as Vector2) + (w["v"] as Vector2) * dt
		if float(w["age"]) > float(w["life"]):
			win.wisps.remove_at(i)
		i -= 1
	var g: float = glow(t)
	if g > 0.05 and int(t * 9.0) != int((t - dt) * 9.0):
		var k: int = int(t * 9.0)
		var sc: float = CLOAK_SC
		# out of the hood's dark opening, or from between the folds lower down
		var off: Vector2 = Vector2((_h(k) - 0.5) * 8.0 * sc, 9.0 * sc) if _h(k + 7) < 0.5 \
			else Vector2((_h(k + 1) - 0.5) * 18.0 * sc, (14.0 + 14.0 * _h(k + 2)) * sc)
		win.wisps.append({"p": win.cloak_top + off, "age": 0.0, "life": 1.6 + 1.2 * _h(k + 3),
			"v": Vector2((_h(k + 4) - 0.5) * 6.0, -3.0 - 4.0 * _h(k + 5)), "a": g})


# ---- world ---------------------------------------------------------------------------------------------------------

static func draw_world(win: LxSkyWin, ci: CanvasItem) -> void:
	var t: float = win.t
	# BEAM2: FLOOD and BOOM (the flood, the burst, the swelling white) are beam_clash.gd's; he never comes apart
	if t >= LxSkyWin.T_WHITE:
		_draw_glow_halo(win, ci, t)
		_draw_cloak(win, ci, t)
		_draw_glow_inside(win, ci, t)


## His cloak, empty, where he was: floating down slowly, swaying like a leaf; gold and mauve ash drifting off it.
static func _draw_cloak(win: LxSkyWin, ci: CanvasItem, t: float) -> void:
	var sway: float = sin((t - LxSkyWin.T_FALL) * 0.9 + 0.5) * 0.3 * _u(t, LxSkyWin.T_FALL - 0.4, LxSkyWin.T_FALL + 1.0)
	LxEpilogueSky.draw_cloth(ci, win.cloak_top.round(), CLOAK_SC, t * 0.6, true, sway) # one slow sway, no ripple
	for i: int in 10:
		var age: float = fposmod(t * 0.35 + _h(i + 3), 1.0)
		var p: Vector2 = win.cloak_top + Vector2(-18.0 + 36.0 * _h(i + 11) + sin(t + float(i)) * 3.0, 10.0 + 40.0 * _h(i + 5) - age * 30.0)
		ci.draw_rect(Rect2(p.round(), Vector2.ONE), c("gold" if i % 2 == 0 else "mauve", 0.8 * (1.0 - age)))


## How strong the blue light out of the cloak is (0..1): it wells up, breathes slowly while the cloak hangs, then
## thins into the night as the cloak falls. Never a flash; Reduced Flashes only stills the breathing.
static func glow(t: float) -> float:
	var up: float = _ease(_u(t, LxSkyWin.T_GLOW, LxSkyWin.T_GLOW + 1.8))
	var down: float = 1.0 - _ease(_u(t, LxSkyWin.T_FALL + 0.6, LxSkyWin.T_GONE))
	var breath: float = 1.0 if _fred() else 0.82 + 0.18 * sin((t - LxSkyWin.T_GLOW) * 1.6)
	return up * down * breath


static func _hood(win: LxSkyWin) -> Vector2: # the centre of the empty hood's opening (draw_cloth's numbers)
	var h: float = roundf(30.0 * CLOAK_SC)
	return win.cloak_top.round() + Vector2(0.0, roundf(h * 0.15) + roundf(h * 0.075))


## Behind the cloth: a dim cold halo, dithered so its edge melts into the dark instead of ending in a ring.
static func _draw_glow_halo(win: LxSkyWin, ci: CanvasItem, t: float) -> void:
	var g: float = glow(t)
	if g <= 0.01:
		return
	var c0: Vector2 = _hood(win)
	var c1: Vector2 = win.cloak_top.round() + Vector2(0.0, roundf(30.0 * CLOAK_SC * 0.55)) # the body, lower and fainter
	var r: int = 26
	var ph: int = int(t * 2.0) % 2 # the dither crawls a little, like breath on cold glass
	for y: int in range(-r, r + 18):
		for x: int in range(-r, r + 1):
			if (x + y + ph) % 2 != 0:
				continue
			var q: Vector2 = c0 + Vector2(x, y)
			var d0: float = q.distance_to(c0) / float(r)
			var d1: float = q.distance_to(c1) / float(r + 4)
			var k: float = maxf(pow(maxf(0.0, 1.0 - d0), 2.2), 0.55 * pow(maxf(0.0, 1.0 - d1), 2.4))
			if k <= 0.04:
				continue
			# a sparse outer fringe (only every fourth pixel) so the last of it is specks of blue in the dark
			if k < 0.18 and (x * 3 + y * 5 + ph) % 4 != 0:
				continue
			ci.draw_rect(Rect2(q, Vector2.ONE), c("blue" if k > 0.45 else "deep", g * minf(0.55, k * 0.75)))


## On the cloth: the light inside the empty hood, cold edges on the brim and folds, and the motes it lets go of.
static func _draw_glow_inside(win: LxSkyWin, ci: CanvasItem, t: float) -> void:
	var g: float = glow(t)
	for w: Dictionary in win.wisps:
		var wa: float = float(w["a"]) * (1.0 - float(w["age"]) / float(w["life"]))
		ci.draw_rect(Rect2((w["p"] as Vector2).round(), Vector2.ONE), c("blue" if wa > 0.35 else "deep", 0.85 * wa))
	if g <= 0.01:
		return
	var top: Vector2 = win.cloak_top.round()
	var h: float = roundf(30.0 * CLOAK_SC)
	var ho_y: float = top.y + roundf(h * 0.15)
	var ho_h: float = maxf(2.0, roundf(h * 0.15))
	var ho_w: float = maxf(2.0, roundf(7.0 * CLOAK_SC))
	# the empty hood fills with it: deep at the edges, blue in, one soft pale core (one light, never a pair of eyes)
	ci.draw_rect(Rect2(top.x - ho_w * 0.5, ho_y, ho_w, ho_h), c("deep", 0.9 * g))
	ci.draw_rect(Rect2(top.x - ho_w * 0.5 + 1.0, ho_y + 1.0, ho_w - 2.0, ho_h - 2.0), c("blue", 0.85 * g))
	var core: Vector2 = Vector2(top.x - 1.0, ho_y + roundf(ho_h * 0.5) - 1.0)
	ci.draw_rect(Rect2(core, Vector2(2.0, 2.0)), c("sky", 0.75 * g))
	ci.draw_rect(Rect2(core + Vector2(0.0, 0.0), Vector2.ONE), c("ice", 0.55 * g))
	# it spills on the inside of the brim and runs down the seam under the hood
	ci.draw_rect(Rect2(top.x - ho_w * 0.5, ho_y + ho_h, ho_w, 1.0), c("blue", 0.45 * g))
	for j: int in 10:
		var yy: float = ho_y + ho_h + 2.0 + float(j) * 2.0
		ci.draw_rect(Rect2(top.x + roundf(sin(float(j) * 1.3 + t * 0.7) * 1.0), yy, 1.0, 1.0), c("blue", g * 0.5 * (1.0 - float(j) / 10.0)))
	# cold light catching a few fold crests lower down (seen through, not lit up: it stays a dark thing)
	for i: int in 8:
		var fy: float = top.y + roundf(h * (0.48 + 0.05 * float(i)))
		var fx: float = top.x + roundf((_h(i + 21) - 0.5) * 20.0 * CLOAK_SC)
		var fa: float = g * (0.35 + 0.2 * sin(t * 1.1 + float(i)))
		ci.draw_rect(Rect2(fx, fy, 1.0, 2.0), c("deep", fa))


# ---- screen --------------------------------------------------------------------------------------------------------

## How white the whole screen is at win time t (0..1).
static func white_alpha(t: float) -> float:
	var a: float = 0.0
	if t >= LxSkyWin.T_BOOM and t < LxSkyWin.T_BOOM + 0.1 and not _fred():
		a = 0.6 # the rip of the blast (Reduced Flashes: no spike, the white only grows)
	if LxBeamClash.current() == null: # BEAM2 swells its own dithered white out of his mouth; this is the fallback
		var climb: float = _u(t, LxSkyWin.T_BOOM + 0.55, LxSkyWin.T_WHITE)
		a = maxf(a, climb * climb * climb)
	elif t >= LxSkyWin.T_WHITE:
		a = 1.0
	else:
		a = 0.0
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
