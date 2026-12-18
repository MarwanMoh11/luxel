class_name LxEscapeActors
extends RefCounted
## Actor rendering for Finale2: ESCAPE (Keeper, swelling radiant maw, 3 pulses,
## taut chain, winged lantern, Wick dragged/braced/first wingbeat moth wings).
## Dynamically uses WICK's new rows (`brace`, `dragged`, `fly`, `glide`) once present
## in luxel/art/wick/wick.json, with a full pixel-art fallback matching flight_code.txt.

const D := preload("res://luxel/finale/escape/escape_draw.gd")


static func draw_keeper_ribbons(ci: CanvasItem, kpos: Vector2, t: float) -> void:
	if t <= 2.61 or t >= 7.70:
		return
	var c_p: Color = D.col("plum")
	var c_w: Color = D.col("wine")
	for d: int in [-1, 1]:
		var df: float = float(d)
		for j: int in range(13):
			var yy: float = kpos.y - 29.0 + float(j) * 4.0
			var xx: float = kpos.x + df * (9.0 + float(j) * 0.74) + 3.0 * sin(t * 18.0 + float(j) * 0.39)
			D.box(ci, xx, yy, maxf(1.0, 5.0 - float(j) * 0.28), 6.0, c_p if (j % 4 != 0) else c_w)


static func draw_keeper(
	ci: CanvasItem,
	k_sheet: LxSpriteSheet,
	kpos: Vector2,
	t: float,
	swollen: float,
	hit: float,
	fred: bool,
) -> void:
	var pose: String = _keeper_pose(t)
	var anim_t: float = (0.33 + 1.15 * D.u_ease(t, 0.55, 1.99)) if pose == "eat_p2" else t
	# Background wine aura + subtle backlight behind the Keeper during Too Bright (never washes over his face!)
	D.glow_disc(ci, kpos.x, kpos.y - 43.0, 50.0, "wine", 0.18 if fred else 0.25)
	if t >= 7.85 and t < 10.48:
		var back_a: float = (0.14 + 0.16 * swollen + 0.12 * hit) * (0.65 if fred else 1.0)
		D.glow_disc(ci, kpos.x, kpos.y - 48.0, 26.0 + 10.0 * swollen + 6.0 * hit, "lime", back_a)
	var kscale := Vector2.ONE
	if t >= 7.85 and t < 10.48:
		# Subtle head/shoulder swell on each of the three pulses while keeping his sprite sharp & readable
		kscale = Vector2(1.0 + 0.08 * swollen + 0.06 * hit, 1.0 + 0.05 * swollen + 0.04 * hit)
	if k_sheet != null:
		k_sheet.draw_actor(ci, kpos, pose, Vector2.DOWN, anim_t, Color.WHITE, kscale)
	if t < 7.85:
		D.glow_disc(ci, kpos.x, kpos.y - 44.0, 11.0, "coral", 0.20 if fred else 0.28)


static func _keeper_pose(t: float) -> String:
	if t < 0.55:
		return "stagger_p2"
	if t < 2.65:
		return "eat_p2"
	if t < 10.34:
		return "float"
	if t < 10.52:
		return "rupture"
	if t < 11.63:
		return "stagger_p2"
	return "float"


## Keeps the Keeper's bell head & dark mouth readable while Pip's light cracks THROUGH his face
## in jagged lime/cream seams that grow longer and brighter on each of the 3 pulses.
static func draw_keeper_radiance(ci: CanvasItem, mpos: Vector2, t: float, heat: float, swollen: float, hit: float, fred: bool) -> void:
	var mx: float = mpos.x
	var my: float = mpos.y

	# 1. Dark mouth & clamped teeth (t = 0.54..10.78 s) — stays clearly dark & bounded inside his face!
	if t > 0.54 and t < 10.78:
		var close_out: float = 1.0 - D.u_ease(t, 10.40, 10.78)
		var w: float = 0.0
		var h: float = 0.0
		if t < 2.65:
			var bite: float = D.u_ease(t, 0.54, 1.11) * (1.0 - 0.76 * D.u_ease(t, 1.64, 1.99))
			w = 9.0 * close_out
			h = maxf(1.5, w * bite)
		elif t < 7.90:
			w = 8.0 * close_out
			h = 2.2 * close_out
		else:
			# Too Bright: clenched dark mouth straining shut, widening slightly on each pulse
			w = (7.5 + 3.2 * swollen + 1.4 * hit) * close_out
			h = (2.2 + 2.0 * heat + 2.2 * hit) * close_out
		if w > 0.8:
			D.oval(ci, mx, my, w + 1.5, h + 1.5, D.col("wine"))
			D.oval(ci, mx, my, w, h, D.col("void"))
			if t > 1.61:
				# Bright Pip-lime fire trapped DEEP inside his dark mouth (keeps dark void mouth rim clearly visible)
				var inner_w: float = maxf(2.0, w * (0.56 + 0.10 * hit))
				var inner_h: float = maxf(1.0, h * (0.44 + 0.14 * hit))
				D.oval(ci, mx, my, inner_w, inner_h, D.col("lime"))
				D.oval(ci, mx, my, maxf(1.0, inner_w * 0.44), maxf(1.0, inner_h * 0.45), D.col("cream"))
			var c_gold: Color = D.col("gold")
			for d: int in [-1, 1]:
				var df: float = float(d)
				for i: int in range(-2, 3):
					var fi: float = float(i)
					var tx: float = mx + fi * w * 0.30
					var ty: float = my + df * maxf(1.5, h) * (1.0 - 0.05 * fi * fi)
					D.box(ci, tx - 1.0, ty - 1.0, 2.0, 2.0, c_gold)

	# 2. Escalating jagged lime/cream seams cracking outward across his dark bell-head & face (t = 7.85..10.45 s)
	if t >= 7.85 and t < 10.45:
		var p1: float = D.u_ease(t, 8.24, 8.48)
		var p2: float = D.u_ease(t, 9.09, 9.33)
		var p3: float = D.u_ease(t, 9.83, 10.07)
		var seam_p: float = clampf(0.18 * D.u_ease(t, 7.88, 8.26) + 0.27 * p1 + 0.27 * p2 + 0.28 * p3 + 0.06 * hit, 0.0, 1.0)
		var swell_k: float = 1.0 + 0.08 * swollen + 0.05 * hit

		# 7 fissures radiating from the dark mouth across his cheeks, eyes, and dark bell-crown
		var seams: Array[Array] = [
			[Vector2(-3.0, -2.0), Vector2(-15.0, -19.0), 0.7, 0.0],   # upper-left bell cheek
			[Vector2(0.0, -3.0), Vector2(-2.0, -24.0), 1.9, 0.0],     # central crown crack
			[Vector2(3.0, -2.0), Vector2(15.0, -18.0), 3.1, 0.0],     # upper-right bell cheek
			[Vector2(-5.0, 0.0), Vector2(-18.0, -6.0), 4.4, 0.0],     # left rim fissure
			[Vector2(5.0, 0.0), Vector2(18.0, -5.0), 5.6, 0.0],       # right rim fissure
			[Vector2(-4.0, 2.0), Vector2(-12.0, 8.0), 2.5, 0.32],     # lower-left jaw crack (Pulse 1+)
			[Vector2(4.0, 2.0), Vector2(12.0, 7.0), 6.2, 0.32],       # lower-right jaw crack (Pulse 1+)
		]

		# Pass A: dark void casings cut crisp fissures into the Keeper's bell sprite
		for si: int in range(seams.size()):
			var s_def: Array = seams[si]
			var min_p: float = float(s_def[3])
			var local_p: float = clampf((seam_p - min_p) / maxf(0.01, 1.0 - min_p), 0.0, 1.0)
			if local_p <= 0.04:
				continue
			var s0: Vector2 = mpos + (s_def[0] as Vector2) * swell_k
			var s1: Vector2 = mpos + (s_def[1] as Vector2) * swell_k
			D.seam_casing(ci, s0.x, s0.y, s1.x, s1.y, local_p, 1.0, float(s_def[2]))

		# Pass B: crisp 1-px jagged lime cores + cream inner brilliance (longer & brighter on Pulse 1 -> 2 -> 3)
		for si: int in range(seams.size()):
			var s_def: Array = seams[si]
			var min_p: float = float(s_def[3])
			var local_p: float = clampf((seam_p - min_p) / maxf(0.01, 1.0 - min_p), 0.0, 1.0)
			if local_p <= 0.04:
				continue
			var s0: Vector2 = mpos + (s_def[0] as Vector2) * swell_k
			var s1: Vector2 = mpos + (s_def[1] as Vector2) * swell_k
			var seed_f: float = float(s_def[2])
			D.seam_core(ci, s0.x, s0.y, s1.x, s1.y, local_p, "lime", 1.0, seed_f)
			# Brighter cream core along each crack as pulses 2 & 3 climb
			var cream_p: float = local_p * clampf(0.22 * p1 + 0.42 * p2 + 0.36 * p3 + (0.28 if hit > 0.14 else 0.0), 0.0, 1.0)
			if cream_p > 0.08 and (not fred or p2 > 0.4):
				D.seam_core(ci, s0.x, s0.y, s1.x, s1.y, cream_p, "cream", 1.0, seed_f)

			# Light leaking out from the seam tips (escaping beams & drifting 1-2 px lime/cream motes)
			var tip: Vector2 = D.seam_tip(s0.x, s0.y, s1.x, s1.y, local_p, seed_f)
			var out_dir: Vector2 = (s1 - s0).normalized()
			if p1 > 0.25:
				var leak_len: float = (2.5 + 4.5 * p2 + 6.0 * p3 + 4.0 * hit) * (0.65 if fred else 1.0)
				var leak_a: float = clampf(0.48 + 0.32 * p2 + 0.20 * hit, 0.0, 0.95) * (0.65 if fred else 1.0)
				D.px_line(ci, tip.x, tip.y, tip.x + out_dir.x * leak_len, tip.y + out_dir.y * leak_len, D.col("lime", leak_a), 1.0)
				if p2 > 0.35 and not fred:
					D.dot(ci, tip.x + out_dir.x * 2.0, tip.y + out_dir.y * 2.0, D.col("cream", leak_a), 2.0)
				# Escaping pixel motes drifting outward from the cracking mask
				var drift_u: float = fposmod(t * 1.9 + float(si) * 0.37, 1.0)
				var mote_p: Vector2 = tip + out_dir * (3.0 + drift_u * (10.0 + 12.0 * p3)) + Vector2(0.0, -drift_u * 4.0)
				var mote_a: float = (1.0 - drift_u) * (0.45 + 0.45 * p2) * (0.65 if fred else 1.0)
				D.dot(ci, mote_p.x, mote_p.y, D.col("cream" if (si % 2 == 0 and p3 > 0.3) else "lime", mote_a), 2.0 if p3 > 0.5 else 1.0)

		# Three escalating pulse shockwave rings expanding cleanly OUTSIDE his bell-head silhouette
		var pulses: Array[Array] = [[8.31, 1.0], [9.16, 1.25], [9.90, 1.50]]
		for p_info: Array in pulses:
			var pt_at: float = float(p_info[0])
			var scale_r: float = float(p_info[1])
			var n: float = D.u_lin(t, pt_at, pt_at + 0.42)
			if n > 0.0 and n < 1.0:
				var ra: float = (1.0 - n) * (0.50 if fred else 0.76)
				D.ring(ci, mx, my - 6.0, (22.0 + n * 38.0) * scale_r, (18.0 + n * 28.0) * scale_r, D.col("lime", ra), 1.0)
				if not fred and scale_r >= 1.2:
					D.ring(ci, mx, my - 6.0, (19.0 + n * 32.0) * scale_r, (15.0 + n * 23.0) * scale_r, D.col("cream", ra * 0.55), 1.0)


## Cough burst glow, shards, and glowing lime comet trail as lantern flies back to Wick.
static func draw_cough_fx(ci: CanvasItem, mpos: Vector2, lpos: Vector2, t: float, ex: float, fred: bool) -> void:
	if t < 10.37 or t >= 11.63:
		return
	D.glow_disc(ci, mpos.x, mpos.y, 46.0, "lime", (1.0 - ex) * (0.55 if fred else 0.85))
	D.shards(ci, mpos.x, mpos.y, t - 10.43, 68.0, "lime", 36, 0.81)
	var arc_a: float = sin(ex * PI)
	if arc_a > 0.02:
		for i: int in range(1, 14):
			var a: float = float(i) / 14.0
			var alpha: float = (1.0 - a) * arc_a
			var px: float = lerpf(lpos.x, mpos.x, a)
			var py: float = lerpf(lpos.y, mpos.y, a) - 10.0 * sin(PI * a)
			D.dot(ci, px, py, D.col("lime", alpha), 3.0)


## Draws Wick through every beat: brace -> dragged -> moth wing unfurl -> first wingbeat & glide.
static func draw_wick(
	ci: CanvasItem,
	w_sheet: LxSpriteSheet,
	wpos: Vector2,
	apos: Vector2,
	t: float,
	lift: float,
	hold: float,
	sway: float,
	spread: float,
	drift: float,
	fred: bool,
) -> void:
	var wx: float = wpos.x
	var wy: float = wpos.y

	# Pre-flight: second bite brace & shaft drag (t < 11.54 s)
	if t < 11.54:
		var use_brace: bool = lift <= 0.53 and w_sheet != null and w_sheet.animations.has("brace")
		var use_dragged: bool = lift > 0.53 and w_sheet != null and w_sheet.animations.has("dragged")
		if use_brace:
			w_sheet.draw_actor(ci, wpos, "brace", Vector2.RIGHT, t, Color.WHITE, Vector2.ONE)
			_draw_scarf(ci, wx, wy, -0.25 * lift, t)
		elif use_dragged:
			w_sheet.draw_actor(ci, wpos, "dragged", Vector2.UP, t, Color.WHITE, Vector2.ONE)
			_draw_scarf(ci, wx, wy, -0.86 * hold, t)
		else:
			# Crisp fallback matching flight_code.txt breakaway()
			var kick: float = sin(t * 14.0) * lift
			for i: int in [-1, 1]:
				var fi: float = float(i)
				D.cloth(ci, wx, wy - 6.0, wx + fi * 4.0 + 3.0 * sway, wy + 1.0 + fi * kick * 4.0, D.col("plum"), 3.0)
			# When hauled upward, raised arms reach up BEHIND head/ears cleanly to the chain grip
			if lift > 0.53:
				for i: int in [-1, 1]:
					var fi: float = float(i)
					D.px_line(ci, wx + fi * 5.0, wy - 11.0, apos.x + fi * 2.0, apos.y, D.col("void"), 3.0)
					D.px_line(ci, wx + fi * 5.0, wy - 11.0, apos.x + fi * 2.0, apos.y, D.col("coral"), 2.0)
					D.dot(ci, apos.x + fi * 2.0, apos.y, D.col("apricot"), 3.0)
				_draw_scarf(ci, wx, wy, -0.86 * hold, t)
			if w_sheet != null:
				var dir_v: Vector2 = Vector2.UP if lift > 0.53 else Vector2.RIGHT
				var row: String = "bare_idle" if w_sheet.animations.has("bare_idle") else "idle"
				w_sheet.draw_actor(ci, wpos, row, dir_v, t * 0.85, Color.WHITE, Vector2.ONE)
			# When braced on the ground, arms reach forward cleanly to the taut chain
			if lift <= 0.53:
				for i: int in [-1, 1]:
					var fi: float = float(i)
					D.px_line(ci, wx + 3.0, wy - 8.0 + fi * 1.5, apos.x + fi * 1.5, apos.y + fi * 0.5, D.col("void"), 3.0)
					D.px_line(ci, wx + 3.0, wy - 8.0 + fi * 1.5, apos.x + fi * 1.5, apos.y + fi * 0.5, D.col("coral"), 2.0)
					D.dot(ci, apos.x + fi * 1.5, apos.y, D.col("apricot"), 2.0)
				_draw_scarf(ci, wx, wy, -0.25 * hold, t)
		return

	# First flight: Wick catches the super lantern and spreads his moth wings (t >= 11.54 s)
	# Prefer WICK's real `fly`/`glide` sprite rows as soon as they exist in wick.json.
	var bank: float = -0.32 * (1.0 - drift)
	var has_fly: bool = w_sheet != null and w_sheet.animations.has("fly")
	var has_glide: bool = w_sheet != null and w_sheet.animations.has("glide")
	if (has_fly or has_glide) and spread >= 0.45:
		var row_f: String = "glide" if (has_glide and (t >= 12.22 or not has_fly)) else "fly"
		var face_f: Vector2 = Vector2.UP if drift > 0.55 else Vector2.RIGHT
		w_sheet.draw_actor(ci, wpos, row_f, face_f, t - 11.54, Color.WHITE, Vector2.ONE)
		D.wing_lamp(ci, wx + lerpf(10.0, 7.0, drift), wy - 7.0, t, fred)
	else:
		_draw_moth_wick(ci, w_sheet, wpos, t, bank, spread, drift > 0.65)
		D.wing_lamp(ci, wx + lerpf(11.0, 8.0, drift), wy - 7.0, t, fred)

	# First wingbeat pulse ring (t = 11.70..12.43 s)
	if t > 11.70 and t < 12.43:
		var a: float = D.u_lin(t, 11.70, 12.43)
		var ra: float = (1.0 - a) * (0.65 if fred else 1.0)
		D.ring(ci, wx, wy + 2.0, 44.0 * a, 12.0 * a, D.col("lime", ra), 2.0)
		D.ring(ci, wx, wy + 2.0, 32.0 * a, 8.0 * a, D.col("gold", ra * 0.7), 1.0)


static func _draw_scarf(ci: CanvasItem, wx: float, wy: float, v: float, t: float) -> void:
	var c_w: Color = D.col("wine")
	var c_y: Color = D.col("rose")
	for i: int in range(1, 18):
		var fi: float = float(i)
		var h: float = wy - 11.0 + sin(fi * 0.4 + t * 10.0) * fi * 0.15 - v * fi
		D.box(ci, wx - 5.0 - fi, h, 2.0, maxf(1.0, 3.0 - fi * 0.08), c_w)
		D.dot(ci, wx - 5.0 - fi, h, c_y, 1.0)


## Fallback pixel-art moth wings (long thin swept-back forewings + lower hindwing lobe each side,
## dark leading edge, dusty cream/apricot fill, one small eye spot near each tip, crisp pixel grid).
static func _draw_moth_wick(
	ci: CanvasItem,
	w_sheet: LxSpriteSheet,
	wpos: Vector2,
	t: float,
	bank: float,
	spread: float,
	back_view: bool,
) -> void:
	var beat: float = sin((t - 11.70) * TAU * 2.4)
	var wind: float = sin(t * 12.0)
	var wing_down: float = beat * 0.62 + 0.08
	var sh := (wpos + Vector2(0.0, -10.0)).round()

	var c_v: Color = D.col("void")
	var c_d: Color = D.col("dusk")
	var c_p: Color = D.col("plum")
	var c_m: Color = D.col("mauve")
	var c_w: Color = D.col("wine")
	var c_r: Color = D.col("coral")
	var c_a: Color = D.col("apricot")
	var c_g: Color = D.col("gold")
	var c_h: Color = D.col("cream")
	var c_l: Color = D.col("lime")
	var c_t: Color = D.col("pine")

	# Draw BOTH sides on pure integer pixel coordinates (no blurry rotated rects)
	for d: int in [-1, 1]:
		var df: float = float(d)
		var bank_scale: float = 1.0 - df * bank * 0.16
		var reach: float = (31.0 - absf(beat) * 3.5) * bank_scale * spread
		var fore_tip_y: float = (-9.0 + wing_down * 10.0 + bank * 3.0 * df) * spread
		var hind_reach: float = reach * 0.54
		var hind_tip_y: float = (fore_tip_y * 0.30 + 6.5) * spread

		# 1. Lower hindwing lobe (tucked behind & below the forewing, warm dusty apricot/mauve)
		var hi_max: int = int(floorf(hind_reach))
		for i: int in range(1, hi_max + 1):
			var f: float = float(i) / maxf(1.0, hind_reach)
			var xx: float = sh.x + df * (2.0 + float(i))
			var yy: float = sh.y + 3.0 + hind_tip_y * f + sin(f * PI) * 1.2
			var hh: float = 2.8 * pow(maxf(0.0, sin(f * PI)), 0.65)
			var top_y: float = floorf(yy - hh * 0.45)
			var bot_y: float = ceilf(yy + hh * 1.05)
			var span_h: float = maxf(1.0, bot_y - top_y + 1.0)
			D.box(ci, xx, top_y - 1.0, 1.0, span_h + 2.0, c_v)
			D.box(ci, xx, top_y, 1.0, span_h, c_a if f > 0.28 else c_m)
			if span_h >= 3.0:
				D.box(ci, xx, top_y, 1.0, maxf(1.0, floorf(span_h * 0.45)), c_g)
			D.dot(ci, xx, bot_y, c_p, 1.0)

		# 2. Long thin swept-back forewing (pointed tip, dark leading edge, dusty cream/apricot)
		var fi_max: int = int(floorf(reach))
		for i: int in range(1, fi_max + 1):
			var f: float = float(i) / maxf(1.0, reach)
			var xx: float = sh.x + df * (2.0 + float(i))
			# Swept arc: rises smoothly from shoulder and sweeps back toward pointed tip
			var sweep_y: float = fore_tip_y * pow(f, 0.90) - sin(f * PI) * 1.8
			# Thin sleek chord: narrow at shoulder, gentle taper to a crisp pointed tip
			var chord: float = (1.5 + 4.4 * pow(maxf(0.0, sin(f * PI)), 0.72) * (1.0 - 0.36 * f)) * (0.93 + 0.07 * beat)
			var top_y: float = floorf(sh.y - 1.0 + sweep_y)
			var bot_y: float = floorf(top_y + maxf(1.0, chord))
			var body_h: float = maxf(1.0, bot_y - top_y)
			# Outer void border + trailing edge
			D.box(ci, xx, top_y - 1.0, 1.0, body_h + 2.0, c_v)
			# Dusty cream upper band -> warm apricot trailing edge
			D.box(ci, xx, top_y + 1.0, 1.0, maxf(1.0, body_h - 1.0), c_a)
			if body_h >= 3.0:
				var upper_h: float = maxf(1.0, floorf((body_h - 1.0) * 0.56))
				D.box(ci, xx, top_y + 1.0, 1.0, upper_h, c_h if f > 0.25 else c_g)
			elif f > 0.35:
				D.dot(ci, xx, top_y + 1.0, c_h, 1.0)
			# Crisp dark leading edge along top of the forewing
			D.dot(ci, xx, top_y, c_d if f < 0.72 else c_p, 1.0)
			# Subtle trailing moth-scale scallop ticks
			if i % 4 == 0 and f > 0.25 and f < 0.88:
				D.dot(ci, xx, bot_y, c_m, 1.0)

		# 3. ONE small crisp eye spot near each forewing tip (f = 0.76)
		if reach >= 14.0:
			var ef: float = 0.76
			var ex_p: float = roundf(sh.x + df * (2.0 + reach * ef))
			var e_sweep: float = fore_tip_y * pow(ef, 0.90) - sin(ef * PI) * 1.8
			var ey_p: float = roundf(sh.y + 1.5 + e_sweep)
			D.box(ci, ex_p - 1.0, ey_p - 1.0, 3.0, 2.0, c_t)
			D.dot(ci, ex_p, ey_p, c_h, 1.0)

		# Wingtip moth-dust sparkles on full spread
		if spread > 0.80:
			var tip_x: float = sh.x + df * (reach + 3.0)
			var tip_y: float = sh.y - 1.0 + fore_tip_y
			D.dot(ci, tip_x, tip_y, c_h, 1.0)
			D.dot(ci, tip_x + df * 2.0, tip_y + 2.0, c_l, 1.0)

	# Trailing legs & fluttering scarf behind Wick
	for i: int in range(2):
		var lx_off: float = (2.0 if i == 1 else -2.0) - bank * 2.0
		D.cloth(ci, wpos.x + (2.0 if i == 1 else -2.0), wpos.y - 4.0, wpos.x + lx_off, wpos.y + 1.0 + float(i) + wind * (1.0 if i == 1 else -1.0), c_p, 2.0)
	for j: int in range(14):
		var fj: float = float(j)
		D.box(ci, wpos.x - 4.0 - fj * (0.55 if back_view else 0.95), wpos.y - 9.0 + fj * 0.36 + sin(fj * 0.49 + t * 14.0) * fj * 0.14, 2.0, 2.0, c_w if (j % 3 != 0) else c_r)

	# Wick body centered cleanly in front of his moth wings
	if w_sheet != null:
		var dir_v: Vector2 = Vector2.UP if back_view else Vector2.RIGHT
		var row: String = "bare_idle" if w_sheet.animations.has("bare_idle") else "idle"
		w_sheet.draw_actor(ci, wpos, row, dir_v, t, Color.WHITE, Vector2.ONE)
	if not back_view:
		D.px_line(ci, wpos.x + 2.0, wpos.y - 7.0, wpos.x + 8.0, wpos.y - 8.0, c_v, 3.0)
		D.px_line(ci, wpos.x + 2.0, wpos.y - 7.0, wpos.x + 8.0, wpos.y - 8.0, c_r, 2.0)
