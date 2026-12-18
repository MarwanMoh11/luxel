class_name LxPipReleaseDraw
extends Node2D
## World-space pixel-grid renderer (CanvasLayer 8, above darkness) for Beat 10 (The Cost / LxPipRelease).
## Renders:
##   - Soft quiet spotlight vignette framing Wick & Pip (leaves foreground crisp)
##   - Winged lantern dimming to coral then ordinary warm apricot-gold, lowering on its cord to Wick's wrist
##   - Hurt Pip tumbling out of the lantern with a damaged right wing, caught in Wick's cupped hands
##   - Fading glow -> one small living lime-cream heartbeat pulse.

var owner_release: Node = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


static func _sm(a: float, b: float, x: float) -> float:
	var v: float = clampf((x - a) / maxf(0.0001, b - a), 0.0, 1.0)
	return v * v * (3.0 - 2.0 * v)


func _draw() -> void:
	if owner_release == null or not is_instance_valid(owner_release):
		return
	var t: float = float(owner_release.get("t"))
	var wick: LxWick = owner_release.get("_wick") as LxWick
	if wick == null or not is_instance_valid(wick):
		return
	var fred: bool = LxHudFx.flash_reduced()
	var wpos: Vector2 = wick.global_position
	var focus: float = _sm(0.0, 1.40, t) * (1.0 - _sm(LxPipRelease.T_PULLBACK, LxPipRelease.TOTAL_S - 0.35, t))

	# 1. Soft dark spotlight frame around Wick (transparent center keeps Wick, lantern & Pip bright)
	if focus > 0.01:
		_draw_spotlight(wpos + Vector2(3.0, -10.0), focus * (0.44 if fred else 0.58))

	# 2. Particles & rings (dissolving wing motes, ember dim rings, tumble shards, living pulse ring)
	_draw_particles(owner_release.get("_particles") as Array)
	_draw_rings(owner_release.get("_rings") as Array)

	# 3. Lantern hanging on its cord: winged super glow -> fading ember -> ordinary warm apricot-gold
	var dim_u: float = _sm(LxPipRelease.T_DIM, LxPipRelease.T_TUMBLE, t)
	var hand_start: Vector2 = wpos + Vector2(6.0, -11.0)
	var wrist_hang: Vector2 = wpos + Vector2(-8.0, -4.0)
	var lamp_pos: Vector2 = hand_start.lerp(wrist_hang, dim_u)
	var cord_top: Vector2 = wpos + Vector2(lerpf(3.0, -5.0, dim_u), -9.0)
	LxFusionArt.px_cord(self, cord_top, lamp_pos + Vector2(0.0, -4.0), 2.0, LxFusionArt.C_APRICOT if dim_u > 0.6 else LxFusionArt.C_GOLD)
	_draw_dimming_lantern(lamp_pos, t, dim_u, fred)

	# 4. Hurt Pip tumbling out -> cradled in Wick's cupped hands -> faint -> one living pulse
	if t >= LxPipRelease.T_TUMBLE:
		_draw_hurt_pip(wpos, lamp_pos, t, fred)


func _draw_spotlight(center: Vector2, max_a: float) -> void:
	# Circular pixel-grid iris vignette (matches flight_code.txt `iris()` — zero boxy edges!)
	var c: Vector2 = center.round()
	var r_inner: int = 30
	var r_mid: int = 44
	var r_outer: int = 58
	var pad: float = 300.0
	var dark := Color(LxFusionArt.C_VOID, max_a)
	var mid := Color(LxFusionArt.C_VOID, max_a * 0.62)
	var soft := Color(LxFusionArt.C_VOID, max_a * 0.28)
	# Solid outer bands above and below the circular iris
	draw_rect(Rect2(c.x - pad, c.y - pad, pad * 2.0, pad - float(r_outer)), dark)
	draw_rect(Rect2(c.x - pad, c.y + float(r_outer), pad * 2.0, pad - float(r_outer)), dark)
	var r_in2: float = float(r_inner * r_inner)
	var r_mid2: float = float(r_mid * r_mid)
	var r_out2: float = float(r_outer * r_outer)
	for dy: int in range(-r_outer, r_outer + 1):
		var fy2: float = float(dy * dy)
		var y: float = c.y + float(dy)
		var sx_out: float = floorf(sqrt(maxf(0.0, r_out2 - fy2)))
		# Solid dark outside r_outer
		draw_rect(Rect2(c.x - pad, y, pad - sx_out, 1.0), dark)
		draw_rect(Rect2(c.x + sx_out, y, pad - sx_out, 1.0), dark)
		# Mid feather ring between r_mid and r_outer
		var sx_mid: float = floorf(sqrt(maxf(0.0, r_mid2 - fy2))) if fy2 < r_mid2 else 0.0
		if sx_mid <= 0.0:
			draw_rect(Rect2(c.x - sx_out, y, sx_out * 2.0, 1.0), mid)
		else:
			draw_rect(Rect2(c.x - sx_out, y, sx_out - sx_mid, 1.0), mid)
			draw_rect(Rect2(c.x + sx_mid, y, sx_out - sx_mid, 1.0), mid)
			# Soft inner feather ring between r_inner and r_mid
			var sx_in: float = floorf(sqrt(maxf(0.0, r_in2 - fy2))) if fy2 < r_in2 else 0.0
			if sx_in <= 0.0:
				draw_rect(Rect2(c.x - sx_mid, y, sx_mid * 2.0, 1.0), soft)
			else:
				draw_rect(Rect2(c.x - sx_mid, y, sx_mid - sx_in, 1.0), soft)
				draw_rect(Rect2(c.x + sx_in, y, sx_mid - sx_in, 1.0), soft)


func _draw_dimming_lantern(pos: Vector2, t: float, dim_u: float, fred: bool) -> void:
	var p: Vector2 = pos.round()
	if dim_u < 0.96:
		var wing_a: float = 1.0 - dim_u
		LxFusionArt.px_disc(self, p, lerpf(12.0, 7.0, dim_u), Color(LxFusionArt.C_LIME, (0.20 if fred else 0.28) * wing_a), true)
		var lf: int = int(floorf(t * 7.0)) % 4
		LxFusionArt.draw_frame(self, "super_lantern_hand.png", lf, 20, 16, p, false, Color(1.0, 1.0, 1.0, wing_a))
		# Transitioning coral/apricot ember glow inside
		LxFusionArt.px_disc(self, p, 7.0, Color(LxFusionArt.C_CORAL, 0.34 * dim_u), true)
		_draw_ordinary_lamp(p, LxFusionArt.C_CORAL.lerp(LxFusionArt.C_APRICOT, dim_u), dim_u)
	else:
		# Quiet ordinary apricot-gold glow
		var glow_r: float = 8.0 + (0.0 if fred else sin(t * 3.5) * 0.8)
		LxFusionArt.px_disc(self, p, glow_r, Color(LxFusionArt.C_APRICOT, 0.22), true)
		_draw_ordinary_lamp(p, LxFusionArt.C_APRICOT, 1.0)


func _draw_ordinary_lamp(p: Vector2, glass_col: Color, alpha: float) -> void:
	if alpha <= 0.01:
		return
	LxFusionArt.px_rect(self, p.x - 3.0, p.y - 4.0, 7.0, 9.0, Color(LxFusionArt.C_VOID, alpha))
	LxFusionArt.px_rect(self, p.x - 2.0, p.y - 3.0, 5.0, 7.0, Color(LxFusionArt.C_DUSK, alpha))
	LxFusionArt.px_rect(self, p.x - 2.0, p.y - 4.0, 5.0, 1.0, Color(LxFusionArt.C_GOLD, alpha))
	LxFusionArt.px_rect(self, p.x - 2.0, p.y + 4.0, 5.0, 1.0, Color(LxFusionArt.C_APRICOT, alpha))
	LxFusionArt.px_rect(self, p.x - 1.0, p.y - 2.0, 3.0, 5.0, Color(glass_col, alpha))
	LxFusionArt.px_rect(self, p.x, p.y - 1.0, 1.0, 2.0, Color(LxFusionArt.C_GOLD, alpha))


func _draw_hurt_pip(wpos: Vector2, lamp_pos: Vector2, t: float, fred: bool) -> void:
	var fall_u: float = _sm(LxPipRelease.T_TUMBLE, LxPipRelease.T_CATCH, t)
	var hand_u: float = _sm(LxPipRelease.T_TUMBLE, LxPipRelease.T_TUMBLE + 0.80, t)
	var faint_u: float = _sm(LxPipRelease.T_FAINT, LxPipRelease.T_FAINT + 1.05, t)

	var cradle: Vector2 = wpos + Vector2(9.0, -10.0 + (0.0 if fred else sin(t * 3.2) * 0.4))
	var px: float = lerpf(lamp_pos.x + 1.0, cradle.x, hand_u)
	var py: float = lerpf(lamp_pos.y - 2.0, cradle.y, fall_u) - 21.0 * sin(PI * fall_u)
	var p := Vector2(px, py).round()

	# Living pulse at T_PULSE = 5.250s (shows Pip is weak, but alive)
	var pulse_v: float = 0.0
	if t >= LxPipRelease.T_PULSE - 0.15:
		pulse_v = exp(-pow((t - (LxPipRelease.T_PULSE + 0.14)) / 0.34, 2.0))

	var appear_a: float = _sm(LxPipRelease.T_TUMBLE, LxPipRelease.T_TUMBLE + 0.25, t)
	var glow_strength: float = clampf(1.0 - 0.80 * faint_u + pulse_v * 0.68, 0.14, 1.15)
	LxFusionArt.px_disc(self, p, 5.0 + 6.0 * glow_strength, Color(LxFusionArt.C_LIME, (0.16 + 0.26 * glow_strength) * appear_a), true)

	# Cupped hand accent under Pip once caught (helps read clearly even before WICK's catch_pip lands)
	if t >= LxPipRelease.T_CATCH - 0.08:
		var ca: float = _sm(LxPipRelease.T_CATCH - 0.08, LxPipRelease.T_CATCH + 0.18, t)
		LxFusionArt.px_rect(self, cradle.x - 4.0, cradle.y + 3.0, 9.0, 2.0, Color(LxFusionArt.C_VOID, ca))
		LxFusionArt.px_rect(self, cradle.x - 3.0, cradle.y + 3.0, 7.0, 1.0, Color(LxFusionArt.C_APRICOT, ca))

	# Hurt Pip sprite (0/1 tumbling, 2 dim cradled with drooping damaged right wing, 3 living pulse)
	var frame: int = 0
	if t < LxPipRelease.T_CATCH:
		frame = int(floorf((t - LxPipRelease.T_TUMBLE) * 7.0)) % 2
	elif pulse_v > 0.28:
		frame = 3
	else:
		frame = 2
	LxFusionArt.draw_frame(self, "pip_hurt.png", frame, 16, 16, p, false, Color(1.0, 1.0, 1.0, appear_a))

	# Extra warm glint dot on the single living heartbeat pulse
	if pulse_v > 0.22:
		LxFusionArt.px_spark(self, p + Vector2(0.0, -1.0), Color(LxFusionArt.C_CREAM, pulse_v * 0.9), 3)


func _draw_particles(parts: Array) -> void:
	for pv: Variant in parts:
		var d: Dictionary = pv as Dictionary
		var u: float = clampf(float(d["age"]) / maxf(0.01, float(d["life"])), 0.0, 1.0)
		var p: Vector2 = (d["pos"] as Vector2).round()
		var sz: float = float(d["sz"])
		var col: Color = d["col"] as Color
		LxFusionArt.px_rect(self, p.x - sz * 0.5, p.y - sz * 0.5, sz, sz, Color(col, 1.0 - u * 0.85))


func _draw_rings(rings: Array) -> void:
	for rv: Variant in rings:
		var d: Dictionary = rv as Dictionary
		var u: float = clampf(float(d["age"]) / maxf(0.01, float(d["life"])), 0.0, 1.0)
		var r: float = lerpf(float(d["r0"]), float(d["r1"]), u)
		var col: Color = d["col"] as Color
		LxFusionArt.px_ring(self, d["pos"] as Vector2, r, Color(col, 1.0 - u * 0.88), int(d["w"]))
