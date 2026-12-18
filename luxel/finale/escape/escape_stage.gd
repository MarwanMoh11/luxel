class_name LxEscapeStage
extends Node2D
## World-space 320x180 pixel-grid stage renderer for Finale2: ESCAPE (CanvasLayer 8).
## Draws: Hollow den -> vertical subterranean shaft (jar shelves, roots, chains, speedlines)
## -> 4 smashing barriers (ceiling slabs, glass shelves, roots, Belfry forecourt + gate planks)
## -> night sky reveal (stars, Bell Isle far night, drifting clouds) -> Keeper, chain, winged
## super lantern, and Wick (brace -> dragged -> moth wings first wingbeat).

const D := preload("res://luxel/finale/escape/escape_draw.gd")
const Actors := preload("res://luxel/finale/escape/escape_actors.gd")

const HOLLOW_PROPS_JSON: String = "res://luxel/art/props/hollow.json"
const BELFRY_PROPS_JSON: String = "res://luxel/art/props/belfry_forecourt.json"
const WICK_SHEET_JSON: String = "res://luxel/art/wick/wick.json"
const KEEPER_SHEET_JSON: String = "res://luxel/art/enemies/curfew_keeper.json"
const HOLLOW_GROUND_PATH: String = "res://luxel/art/islands/1/hollow_r5_ground.png"
const BELFRY_GROUND_PATH: String = "res://luxel/art/islands/1/belfry_forecourt__midnight_forecourt.png"
const NIGHT_ISLE_PATH: String = "res://luxel/finale/sky/art/bell_isle_far_night.png"
const CLOUDS_PATH: String = "res://luxel/finale/sky/art/clouds.png"

const BARRIER_TIMES: Array[float] = [3.79, 4.78, 5.77, 6.73]

var ctrl: Node = null
var origin: Vector2 = Vector2(240.0, 192.0)
var floor_rect: Rect2 = Rect2(80.0, 96.0, 320.0, 192.0)
var w_entry_local: Vector2 = Vector2(-77.0, 45.0)
var k_entry_local: Vector2 = Vector2(2.0, 21.0)
var room_ground_tex: Texture2D = null

var _hollow_props: LxSpriteSheet = null
var _belfry_props: LxSpriteSheet = null
var _wick_sheet: LxSpriteSheet = null
var _keeper_sheet: LxSpriteSheet = null
var _belfry_ground: Texture2D = null
var _night_isle: Texture2D = null
var _clouds: Texture2D = null

## Live local positions computed each frame (read by LxEscape to sync real Wick & Keeper).
var cur_w_local: Vector2 = Vector2.ZERO
var cur_k_local: Vector2 = Vector2.ZERO
var cur_zoom: float = 1.0
var cur_focus_local: Vector2 = Vector2.ZERO


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hollow_props = LxSpriteSheet.load_sheet(HOLLOW_PROPS_JSON)
	_belfry_props = LxSpriteSheet.load_sheet(BELFRY_PROPS_JSON)
	_wick_sheet = LxSpriteSheet.load_sheet(WICK_SHEET_JSON)
	_keeper_sheet = LxSpriteSheet.load_sheet(KEEPER_SHEET_JSON)
	if room_ground_tex == null and ResourceLoader.exists(HOLLOW_GROUND_PATH):
		room_ground_tex = LxHdArt.wrap(HOLLOW_GROUND_PATH, load(HOLLOW_GROUND_PATH) as Texture2D) # the wide look's 2x twin (off: as loaded)
	if ResourceLoader.exists(BELFRY_GROUND_PATH):
		_belfry_ground = LxHdArt.wrap(BELFRY_GROUND_PATH, load(BELFRY_GROUND_PATH) as Texture2D) # the wide look's 2x twin (off: as loaded)
	if ResourceLoader.exists(NIGHT_ISLE_PATH):
		_night_isle = LxHdArt.wrap(NIGHT_ISLE_PATH, load(NIGHT_ISLE_PATH) as Texture2D) # the wide look's 2x twin (off: as loaded)
	if ResourceLoader.exists(CLOUDS_PATH):
		_clouds = LxHdArt.wrap(CLOUDS_PATH, load(CLOUDS_PATH) as Texture2D) # the wide look's 2x twin (off: as loaded)


## Computes choreography positions & camera zoom for time `t` (0.0..12.75 s).
func evaluate(t: float) -> Dictionary:
	var swallow: float = D.u_ease(t, 0.91, 1.70)
	var pull: float = D.u_ease(t, 1.75, 2.82)
	var lift: float = D.u_ease(t, 2.68, 3.72)
	var launch: float = D.u_ease(t, 2.92, 3.80)
	var skyward: float = D.u_ease(t, 6.95, 8.30)
	var ex: float = D.u_ease(t, 10.40, 11.35)
	var catching: float = D.u_ease(t, 11.33, 11.98)
	var spread: float = D.u_ease(t, 11.54, 11.89)
	var drift: float = D.u_ease(t, 11.90, 12.75)
	var heat: float = D.u_ease(t, 7.90, 10.33)
	var swollen: float = D.u_ease(t, 8.29, 10.17)
	var sway: float = sin((t - 3.55) * 4.1) * launch * (1.0 - skyward)

	var hit: float = 0.0
	for a: float in [8.31, 9.16, 9.90]:
		hit += D.u_ease(t, a - 0.07, a + 0.045) * (1.0 - D.u_ease(t, a + 0.045, a + 0.34))

	# Sketch screen coordinates (160, 90 = center)
	var kx_s: float = 162.0 + 26.0 * D.u_ease(t, 0.15, 1.05) - 28.0 * lift + 11.0 * sway + 23.0 * skyward + 16.0 * ex - 3.0 * drift + 4.0 * hit
	var ky_s: float = 111.0 + 17.0 * D.u_ease(t, 0.15, 0.70) + 7.0 * pull - 58.0 * lift + 16.0 * skyward + 11.0 * heat - 4.0 * hit + 7.0 * drift
	var wx_s: float = 83.0 + 19.0 * swallow + 22.0 * pull + 27.0 * launch - 17.0 * sway - 28.0 * skyward + 8.0 * drift
	var wy_s: float = 135.0 + 2.0 * pull + 10.0 * launch + 4.0 * skyward + sin(t * 8.0) * lift * 2.0 + 9.0 * ex - 7.0 * catching - 8.0 * drift

	var k_loc := Vector2(kx_s - 160.0, ky_s - 90.0)
	var w_loc := Vector2(wx_s - 160.0, wy_s - 90.0)

	# Smooth blend from live ground-fight positions at t=0..0.55 s (zero pop on entry)
	var u_in: float = D.u_ease(t, 0.0, 0.55)
	k_loc = k_entry_local.lerp(k_loc, u_in)
	w_loc = w_entry_local.lerp(w_loc, u_in)

	# Smooth settle onto SKY2's exact sky-fight start positions during drift (t=11.90..12.75 s)
	var w_end := Vector2(0.0, floor_rect.size.y * 0.24)
	var k_end := Vector2(0.0, -floor_rect.size.y * 0.16 - 10.0) # visual feet with lift = 10
	k_loc = k_loc.lerp(k_end, drift)
	w_loc = w_loc.lerp(w_end, drift)

	cur_k_local = k_loc
	cur_w_local = w_loc

	# Subtle push-in zoom during Second Bite & Too Bright; exact 1.0 on entry, shaft, and exit
	var z_bite: float = 0.24 * D.u_ease(t, 0.20, 1.05) * (1.0 - D.u_ease(t, 2.60, 3.55))
	var z_bright: float = 0.16 * D.u_ease(t, 7.95, 8.69) * (1.0 - D.u_ease(t, 10.34, 11.11))
	cur_zoom = 1.0 + z_bite + z_bright
	cur_focus_local = Vector2(-10.0 * (1.0 - lift) * u_in + 8.0 * heat, 12.0 * (1.0 - lift) * u_in - 16.0 * heat) * (1.0 - drift)

	scale = Vector2.ONE * cur_zoom
	position = (origin - cur_focus_local * (cur_zoom - 1.0)).round()

	return {
		"swallow": swallow, "pull": pull, "lift": lift, "launch": launch,
		"skyward": skyward, "ex": ex, "catching": catching, "spread": spread,
		"drift": drift, "heat": heat, "swollen": swollen, "sway": sway, "hit": hit,
		"k_loc": k_loc, "w_loc": w_loc,
	}


func _draw() -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	var t: float = float(ctrl.get("t"))
	var fred: bool = LxHudFx.flash_reduced()
	var st: Dictionary = evaluate(t)

	var swallow: float = float(st["swallow"])
	var pull: float = float(st["pull"])
	var lift: float = float(st["lift"])
	var ex: float = float(st["ex"])
	var spread: float = float(st["spread"])
	var drift: float = float(st["drift"])
	var heat: float = float(st["heat"])
	var swollen: float = float(st["swollen"])
	var sway: float = float(st["sway"])
	var hit: float = float(st["hit"])
	var k_loc: Vector2 = st["k_loc"] as Vector2
	var w_loc: Vector2 = st["w_loc"] as Vector2
	var m_loc: Vector2 = k_loc + Vector2(0.0, -43.0)
	var hold: float = lift * (1.0 - ex)
	var a_loc: Vector2 = w_loc + Vector2(10.0 - hold * 5.0, -9.0 - 15.0 * hold)

	# 1. Backdrop: Den -> Shaft -> Belfry forecourt -> Night Sky
	_draw_environment(t, fred)

	# 2. Second-bite inhale wind streaks (pulling toward Keeper's mouth)
	if t < 1.76:
		var ia: float = D.u_ease(t, 0.25, 0.85)
		if ia > 0.01:
			for i: int in range(26):
				var p: float = fposmod(D.rand_h(float(i)) + t * 1.85, 1.0)
				var sx: float = lerpf(w_loc.x - 18.0, m_loc.x, p)
				var sy: float = lerpf(37.0 + (D.rand_h(float(i + 44)) - 0.5) * 75.0, m_loc.y, p)
				D.px_line(self, sx, sy, sx + 7.0, sy - 3.0, D.col("mauve" if (i % 3 != 0) else "gold", ia), 1.0)

	# 3. Keeper cloak ribbons + Keeper body
	Actors.draw_keeper_ribbons(self, k_loc, t)
	Actors.draw_keeper(self, _keeper_sheet, k_loc, t, swollen, hit, fred)

	# 4. Super lantern arc + taut 2-px pixel chain (cord)
	var lx_in: float = lerpf(w_loc.x + 8.0, m_loc.x, swallow)
	var ly_in: float = lerpf(w_loc.y - 8.0, m_loc.y, swallow) - 21.0 * sin(PI * swallow)
	var lx: float = lerpf(lx_in, w_loc.x + 8.0, ex) - 21.0 * sin(ex * PI)
	var ly: float = lerpf(ly_in, w_loc.y - 7.0, ex) - 17.0 * sin(ex * PI)
	var l_loc := Vector2(lx, ly)

	if t < 11.35:
		var sag: float = (1.0 - pull) * 10.0 * sin(PI * swallow) + 5.0 * sin(ex * PI)
		D.cord(self, a_loc.x, a_loc.y, lx, ly, sag, maxf(heat, pull * 0.7))
		# Repaired link glint during taut tug (t = 1.72..2.95 s)
		if t >= 1.72 and t < 2.95:
			var mid: Vector2 = a_loc.lerp(l_loc, 0.5)
			var pulse: float = 0.5 + 0.5 * sin(t * 24.0)
			D.glow_disc(self, mid.x, mid.y, 8.0 + 4.0 * pulse, "gold", 0.35 if fred else 0.55)
			D.spark(self, mid.x, mid.y, D.col("cream"), 2.0 + (0.0 if fred else 2.0 * pulse))

	# 5. Keeper swelling maw, internal lime blaze, seams, 3 pulse rings
	Actors.draw_keeper_radiance(self, m_loc, t, heat, swollen, hit, fred)

	# 6. Winged super lantern when outside his jaws (before swallow or after cough)
	if t < 1.78 or (t >= 10.43 and t < 11.54):
		D.wing_lamp(self, lx, ly, t, fred)

	# 7. Cough burst shards & comet trail
	Actors.draw_cough_fx(self, m_loc, l_loc, t, ex, fred)

	# 8. Wick (brace -> dragged -> moth wing unfurl & first wingbeat)
	Actors.draw_wick(self, _wick_sheet, w_loc, a_loc, t, lift, hold, sway, spread, drift, fred)

	# 9. Catch sparks at t = 11.34 s
	if t >= 11.34 and t < 11.86:
		D.shards(self, w_loc.x + 8.0, w_loc.y - 6.0, t - 11.34, 32.0, "gold", 15, 0.51)

	# 10. Smashing shaft barriers & foreground debris flying past camera
	_draw_barriers(t, fred)

	# 11. Fast upward shaft speedlines (enter -> sky reveal)
	var enter: float = D.u_ease(t, 3.05, 3.89)
	var h_sky: float = D.u_ease(t, 6.60, 7.89)
	var sl_a: float = enter * (1.0 - h_sky) * (0.55 if fred else 0.90)
	if sl_a > 0.02:
		var v: float = 232.0 * maxf(0.0, t - 3.04)
		for i: int in range(58):
			var sx: float = D.rand_h(float(i)) * 340.0 - 170.0
			var sy: float = fposmod(D.rand_h(float(i + 11)) * 240.0 + v * (1.33 + D.rand_h(float(i))), 240.0) - 130.0
			var sh: float = 4.0 + D.rand_h(float(i + 7)) * 24.0
			D.box(self, sx, sy, 1.0, sh, D.col("mauve" if (i % 6 != 0) else "gold", sl_a))


func _draw_environment(t: float, fred: bool) -> void:
	var v: float = 232.0 * maxf(0.0, t - 3.04)
	var h_sky: float = D.u_ease(t, 6.60, 7.89)

	# Base dark void fill (oversized for wide viewports & camera shake)
	D.box(self, -340.0, -220.0, 680.0, 440.0, D.col("void"))

	# Subterranean vertical shaft (t = 2.95..7.70 s)
	if t >= 2.90 and t < 7.70:
		_draw_tunnel(v, t)

	# Scrolling Hollow den dropping away below as they launch up the shaft (t < 3.88 s)
	if t < 3.88:
		_draw_den(v, t)

	# Belfry forecourt ground sweeping past right before the gate bursts (t = 5.98..7.52 s)
	if t > 5.98 and t < 7.52 and _belfry_ground != null:
		var by: float = (t - 6.71) * 232.0
		var dest := Rect2(roundf(-288.0), roundf(by - 176.0), _belfry_ground.get_width(), _belfry_ground.get_height())
		draw_texture_rect(_belfry_ground, dest, false, Color(0.72, 0.72, 0.86, 1.0))
		D.box(self, -340.0, by - 140.0, 680.0, 260.0, D.col("void", 0.36))

	# Night sky reveal wiping down from the top (t > 6.50 s)
	if t > 6.50:
		var rev: float = D.u_lin(t, 6.50, 7.38)
		var reveal_bottom: float = lerpf(-110.0, 220.0, rev)
		_draw_sky(t, h_sky, reveal_bottom, fred)
		# Painted cloud fringe riding the bottom edge of the sky reveal
		if rev < 0.98 and _clouds != null:
			for ci_idx: int in range(5):
				var fx: float = -180.0 + float(ci_idx) * 90.0 + sin(float(ci_idx) * 2.3) * 14.0
				var src_f := Rect2(Vector2(float(ci_idx % 3) * 112.0, float((ci_idx / 3) % 4) * 36.0), Vector2(112.0, 36.0))
				draw_texture_rect_region(_clouds, Rect2(roundf(fx - 56.0), roundf(reveal_bottom - 18.0), 112.0, 36.0), src_f, Color(0.75, 0.75, 0.92, 0.82))

	# Painted cloud deck rushing downward as they punch above the clouds (t = 7.19..8.61 s)
	if t > 7.19 and t < 8.61:
		var cy_base: float = -118.0 + (t - 7.19) * 145.0
		var ca: float = (1.0 - D.u_ease(t, 7.71, 8.61)) * (0.60 if fred else 0.88)
		if _clouds != null:
			for j: int in range(12):
				var cx: float = D.rand_h(float(j + 7)) * 400.0 - 200.0
				var cy: float = cy_base + D.rand_h(float(j + 32)) * 52.0
				var src_c := Rect2(Vector2(float(j % 3) * 112.0, float((j / 3) % 4) * 36.0), Vector2(112.0, 36.0))
				draw_texture_rect_region(_clouds, Rect2(roundf(cx - 56.0), roundf(cy - 18.0), 112.0, 36.0), src_c, Color(0.80, 0.82, 0.96, ca))
		else:
			for j: int in range(20):
				var cx2: float = D.rand_h(float(j)) * 380.0 - 190.0
				var cy2: float = cy_base + D.rand_h(float(j + 32)) * 38.0
				D.oval(self, cx2, cy2, 20.0, 10.0, D.col("dusk" if (j % 2 == 0) else "deep", ca))


func _draw_den(v: float, t: float) -> void:
	var dy: float = roundf(v)
	if room_ground_tex != null:
		# Drawn at exact world (0, 0) when dy == 0 (seamless continuity from hollow_r5)
		draw_texture(room_ground_tex, (-origin + Vector2(0.0, dy)).round(), Color(0.68, 0.68, 0.82, 1.0))
	else:
		D.box(self, -240.0, -140.0 + dy, 480.0, 280.0, D.col("night"))
	D.box(self, -340.0, -90.0 + dy, 680.0, 280.0, D.col("void", 0.34))

	# Hollow props framing the arena edges (matching flight_code.txt den())
	if _hollow_props != null:
		for sgn: int in [-1, 1]:
			var sf: float = float(sgn)
			for j: int in range(3):
				var px: float = sf * (62.0 + float(j) * 39.0)
				_hollow_props.draw_prop(self, Vector2(px, -38.0 + dy), "jar_shelf", t * 0.75)
				D.chain_vertical(self, px, -90.0 + dy, -73.0 + dy, "dusk")
				_hollow_props.draw_prop(self, Vector2(px + 14.0, -65.0 + dy), "root_hang", t * 0.6)
				_hollow_props.draw_prop(self, Vector2(px, 61.0 + float(j) * 6.0 + dy), "bell_shard", t)
		_hollow_props.draw_prop(self, Vector2(-119.0, 40.0 + dy), "fallen_bell", t)
		_hollow_props.draw_prop(self, Vector2(115.0, 42.0 + dy), "dead_lamp", t)

	# Organic jagged stone lip along the top edge once the den starts dropping away
	if dy > 2.0:
		for i: int in range(-10, 11):
			var ri: float = D.rand_h(float(i + 37))
			var sx: float = float(i) * 18.0 + (ri - 0.5) * 6.0
			var sw: float = 12.0 + D.rand_h(float(i + 91)) * 10.0
			var sy: float = -96.0 + dy + (D.rand_h(float(i + 15)) - 0.5) * 8.0
			D.box(self, sx - sw * 0.5, sy, sw, 10.0 + ri * 6.0, D.col("void"))
			D.box(self, sx - sw * 0.5 + 1.0, sy + 1.0, sw - 2.0, 4.0 + ri * 3.0, D.col("dusk"))
			D.box(self, sx - sw * 0.5 + 2.0, sy + 1.0, sw - 4.0, 1.0, D.col("mauve"))


func _draw_tunnel(v: float, t: float) -> void:
	var c_n: Color = D.col("night")
	var c_d: Color = D.col("dusk")
	var c_p: Color = D.col("plum")
	var c_a: Color = D.col("apricot")
	var wrap48: float = fposmod(v, 48.0)

	# Left and right subterranean shaft walls with alcoves, shelves, roots, and hanging chains
	for sgn: int in [-1, 1]:
		var sf: float = float(sgn)
		var wx: float = sf * 112.0
		# Solid outer rock fill beyond shaft walls (covers wide viewports)
		if sgn < 0:
			D.box(self, -340.0, -220.0, 188.0, 440.0, c_n)
		else:
			D.box(self, 152.0, -220.0, 188.0, 440.0, c_n)
		for j: int in range(-2, 6):
			var h: float = -90.0 + float(j) * 48.0 + wrap48
			D.box(self, wx - 40.0, h, 80.0, 45.0, c_n)
			D.box(self, wx - 40.0, h, 80.0, 2.0, c_d)
			if _hollow_props != null:
				_hollow_props.draw_prop(self, Vector2(wx, h + 39.0), "jar_shelf", t * 0.85)
				_hollow_props.draw_prop(self, Vector2(wx + sf * 32.0, h + 32.0), "root_hang", t * 0.7)
			D.glow_disc(self, wx, h + 24.0, 28.0, "wine", 0.22)
		for k: int in range(2):
			var cx: float = sf * (145.0 - float(k) * 65.0)
			var y_off: float = fposmod(v, 12.0) - 105.0
			D.chain_vertical(self, cx, y_off, 120.0, "plum" if k == 1 else "dusk")

	# Drifting vertical shaft dust & sparks
	for i: int in range(85):
		var px: float = D.rand_h(float(i + 10)) * 340.0 - 170.0
		var py: float = fposmod(D.rand_h(float(i)) * 240.0 + v * (0.55 + D.rand_h(float(i + 22)) * 0.75), 240.0) - 120.0
		D.box(self, px, py, 1.0, 2.0 if (i % 4 != 0) else 8.0, c_p if (i % 4 != 0) else c_a)


func _draw_sky(t: float, h_sky: float, reveal_bottom: float, fred: bool) -> void:
	# Deep night sky fill clipped to reveal_bottom
	var sky_h: float = reveal_bottom - (-220.0)
	if sky_h <= 1.0:
		return
	D.box(self, -340.0, -220.0, 680.0, sky_h, D.col("void"))
	if reveal_bottom > -40.0:
		D.glow_disc(self, -7.0, minf(18.0, reveal_bottom - 40.0), 150.0, "deep", 0.42 if fred else 0.56)

	# Stars matching LxSkyBackdrop's starfield palette
	var y_scroll: float = -75.0 * (1.0 - h_sky)
	var c_ice: Color = D.col("ice")
	var c_sky: Color = D.col("sky")
	var c_m: Color = D.col("mauve")
	for j: int in range(138):
		var sx: float = D.rand_h(float(j)) * 420.0 - 210.0
		var sy: float = fposmod(D.rand_h(float(j + 45)) * 220.0 + y_scroll * 0.17, 220.0) - 110.0
		if sy > reveal_bottom:
			continue
		var tw: float = 0.65 + 0.30 * sin(t * 2.2 + float(j))
		var sc: Color = c_ice if (j % 5 == 0) else (c_sky if (j % 3 == 0) else c_m)
		sc.a = tw
		D.dot(self, sx, sy, sc, 2.0 if (j % 14 == 0) else 1.0)

	# Bell Isle far below: settles at EXACT (-160, -80) to match LxSkyBackdrop.island_origin()!
	if _night_isle != null:
		var iw: float = float(_night_isle.get_width())
		var ih: float = float(_night_isle.get_height())
		var isle_top: float = roundf(-80.0 + y_scroll * 0.55)
		var vis_h: float = clampf(reveal_bottom - isle_top, 0.0, ih)
		if vis_h > 1.0:
			var src := Rect2(0.0, 0.0, iw, vis_h)
			var dst := Rect2(-160.0, isle_top, iw, vis_h)
			draw_texture_rect_region(_night_isle, dst, src, Color(1.0, 1.0, 1.0, 0.78))

	# Drifting clouds (matching LxSkyBackdrop clouds.png sprites + lower cloud horizon)
	if _clouds != null:
		for i: int in range(10):
			var cx: float = fposmod(D.rand_h(float(i + 3)) * 480.0 + t * (4.0 + float(i % 3) * 2.5), 480.0) - 240.0
			var cy: float = -70.0 + D.rand_h(float(i + 19)) * 160.0 + y_scroll * 0.35
			if cy + 18.0 > reveal_bottom:
				continue
			var src := Rect2(Vector2(float(i % 3) * 112.0, float((i / 3) % 4) * 36.0), Vector2(112.0, 36.0))
			draw_texture_rect_region(_clouds, Rect2(roundf(cx - 56.0), roundf(cy - 18.0), 112.0, 36.0), src, Color(0.84, 0.84, 0.96, 0.45))

	# Lower cloud horizon rim (fades softly as we hand off to LxSkyBackdrop's bank)
	var rim_a: float = 1.0 - D.u_ease(t, 11.80, 12.75) * 0.65
	if rim_a > 0.05:
		for i: int in range(28):
			var rx: float = D.rand_h(float(i + 1)) * 380.0 - 190.0
			var ry: float = 82.0 + D.rand_h(float(i + 6)) * 22.0 + y_scroll * 0.5
			if ry > reveal_bottom + 8.0:
				continue
			D.oval(self, rx, ry, 25.0, 12.0 + D.rand_h(float(i + 7)) * 16.0, D.col("dusk" if (i % 2 == 0) else "night", rim_a))


func _draw_barriers(t: float, fred: bool) -> void:
	for idx: int in range(BARRIER_TIMES.size()):
		var at: float = BARRIER_TIMES[idx]
		var d: float = t - at
		if d < -0.73 or d > 1.05:
			continue
		var y: float = -32.0 + d * 232.0
		_draw_one_barrier(idx, d, y, t, fred)


func _draw_one_barrier(kind: int, d: float, y: float, t: float, fred: bool) -> void:
	var is_gate: bool = kind == 3
	if d < 0.0:
		# Incoming intact barrier rushing down from the top
		if is_gate and _belfry_props != null:
			_draw_belfry_door_2x(Vector2(0.0, y + 3.0))
			for k: int in [-1, 1]:
				var kf: float = float(k)
				_belfry_props.draw_prop(self, Vector2(kf * 87.0, y + 2.0), "estate_pier", t)
				_belfry_props.draw_prop(self, Vector2(kf * 87.0, y - 22.0), "vow_lamp", t)
				D.glow_disc(self, kf * 87.0, y - 34.0, 18.0, "apricot", 0.30)
		for j: int in range(-7, 8):
			var bx: float = float(j) * 19.0
			if not is_gate and abs(j) < 6:
				D.box(self, bx - 10.0, y - 13.0, 19.0, 14.0, D.col("void"))
				D.box(self, bx - 9.0, y - 12.0, 17.0, 10.0, D.col("dusk"))
				D.box(self, bx - 8.0, y - 3.0, 16.0, 2.0, D.col("mauve"))
				D.box(self, bx - 8.0, y - 5.0, 6.0, 1.0, D.col("plum"))
			if kind == 1 and j % 2 == 0 and _hollow_props != null:
				_hollow_props.draw_prop(self, Vector2(bx, y - 9.0), "jar_shelf", t * 0.7)
			if kind == 2 and j % 3 == 0 and _hollow_props != null:
				_hollow_props.draw_prop(self, Vector2(bx, y + 21.0), "root_hang", t * 0.8)
		if d > -0.13:
			for sgn: int in [-1, 1]:
				D.px_line(self, 0.0, y, float(sgn) * 35.0, y - 10.0, D.col("gold"), 2.0)
		return

	# Shattering outward into spinning slabs, broken jars, roots, or Belfry door planks!
	var hit: float = clampf(d / 0.65, 0.0, 1.0)
	var ease_out: float = 1.0 - pow(1.0 - hit, 3.0)
	for j: int in range(-7, 8):
		var r: float = D.rand_h(float(j + 71 + kind * 19))
		var dx: float = float(j) * 19.0
		var side: float = -1.0 if j < 0 else 1.0
		var px: float = dx + side * (42.0 + 63.0 * r) * ease_out
		var py: float = y - 9.0 - (22.0 + 89.0 * r) * sin(hit * PI * 0.93) + 40.0 * hit * hit
		var ang: float = side * hit * (2.0 + 6.0 * r)
		draw_set_transform(Vector2(roundf(px), roundf(py)), ang, Vector2.ONE)
		if is_gate and abs(j) < 5 and _belfry_props != null and _belfry_props.tex != null:
			var slice_src := Rect2(float(j + 4) * 8.0, 0.0, 8.0, 48.0)
			draw_texture_rect_region(_belfry_props.tex, Rect2(-8.0, -46.0, 16.0, 96.0), slice_src, Color.WHITE)
		else:
			D.slab(self, -1.0, -6.0, 15.0)
			if kind == 1 and j % 2 == 0 and _hollow_props != null:
				_hollow_props.draw_prop(self, Vector2(0.0, -6.0), "jar_broken", t)
			if kind == 2 and _hollow_props != null:
				_hollow_props.draw_prop(self, Vector2(0.0, 18.0), "root_hang", t * 0.7)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Flying rubble & amber/gold sparks
	for j: int in range(34):
		var d1: float = (D.rand_h(float(j + 4)) - 0.5) * 2.0
		var rx: float = d1 * (25.0 + hit * 177.0)
		var ry: float = y - D.rand_h(float(j + 46)) * 104.0 * ease_out + hit * hit * 66.0
		var col_key: String = "gold" if (kind == 1 and j % 2 == 0) else ("dusk" if (j % 4 != 0) else "apricot")
		D.box(self, rx, ry, float(2 + (j % 4)), 3.0, D.col(col_key))

	# Impact shockwave ring & flash glow
	var ra: float = (1.0 - hit) * (0.60 if fred else 1.0)
	if ra > 0.02:
		D.ring(self, 0.0, -36.0, 100.0 * hit, 35.0 * hit, D.col("gold" if is_gate else "mauve", ra), 2.0)
		D.glow_disc(self, 0.0, -34.0, 74.0, "gold" if is_gate else "coral", ra * 0.68)


func _draw_belfry_door_2x(at: Vector2) -> void:
	if _belfry_props == null or _belfry_props.tex == null:
		return
	var src := Rect2(0.0, 0.0, 80.0, 48.0)
	var dst := Rect2(roundf(at.x - 80.0), roundf(at.y - 94.0), 160.0, 96.0)
	draw_texture_rect_region(_belfry_props.tex, dst, src, Color.WHITE)
