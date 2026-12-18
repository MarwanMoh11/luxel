extends RefCounted
## FINALE3 ENDING: the win's drawing (state in LxSkyWin). On the game's pixel grid: rects only, no smooth vectors.
## World layer (z 200 over the arena): his empty cloak and the fleeing eyes (BEAM2: the flood, the burst and the white
## swelling out of his mouth are beam_clash.gd's; he no longer comes apart). Screen layer (12, over the letterbox): the white.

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
	# BEAM2: FLOOD and BOOM (the flood, the burst, the swelling white) are beam_clash.gd's; he never comes apart
	if t >= LxSkyWin.T_WHITE:
		_draw_cloak(win, ci, t)
	if t >= LxSkyWin.T_EYES and t < LxSkyWin.T_GONE + 0.3:
		_draw_eyes(win, ci, t)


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
