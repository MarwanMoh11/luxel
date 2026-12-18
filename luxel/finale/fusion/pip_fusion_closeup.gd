class_name LxPipFusionCloseup
extends Node2D
## Screen-space 320x180 pixel-grid close-up renderer (CanvasLayer 9, under letterbox)
## for Beat 7 of LxPipFusion: brass shutters opening, Pip entering, 2 heat throws,
## folding wings round the flame until their pulses match, and Rebirth (wings fused to lantern).

var owner_fusion: Node = null
var _shards: Array[Dictionary] = []
var _embers: Array[Dictionary] = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var rng := RandomNumberGenerator.new()
	rng.seed = 202612172
	for i: int in range(38):
		_embers.append({
			"x": rng.randf_range(-41.0, 41.0),
			"p": rng.randf(),
			"h": rng.randf_range(1.0, 3.5),
			"lime": (i % 3 == 0),
		})
	for i: int in range(56):
		var ang: float = rng.randf() * TAU
		_shards.append({
			"ang": ang,
			"rad": rng.randf_range(32.0, 156.0),
			"cream": (i % 3 == 0),
			"sz": rng.randf_range(1.0, 3.0),
		})


static func _sm(a: float, b: float, x: float) -> float:
	var v: float = clampf((x - a) / maxf(0.0001, b - a), 0.0, 1.0)
	return v * v * (3.0 - 2.0 * v)


func _draw() -> void:
	if owner_fusion == null or not is_instance_valid(owner_fusion):
		return
	var t: float = float(owner_fusion.get("t"))
	var fred: bool = LxHudFx.flash_reduced()
	var flash_a: float = float(owner_fusion.get("_flash_a"))

	var fade_in: float = _sm(LxPipFusion.T_CLOSEUP_IN, LxPipFusion.T_CLOSEUP_IN + 0.55, t)
	var fade_out: float = 1.0 - _sm(LxPipFusion.T_CLOSEUP_OUT, LxPipFusion.T_BURST, t)
	var vis_a: float = fade_in * fade_out

	if vis_a > 0.008:
		_draw_lantern_closeup(t, vis_a, fred)

	# Full-frame rebirth/burst flash veil (additive luminous bloom, capped under Reduced Flashes)
	if flash_a > 0.005:
		var blend_col: Color = LxFusionArt.C_CREAM.lerp(LxFusionArt.C_LIME, clampf(1.0 - flash_a * 1.45, 0.0, 1.0))
		# SKYFIX: no disc (a 150 px bloom at a fixed screen point read as a flat grey dome over the burst): one short
		# whole-frame flash in its first frames; the world burst's own rays, ring and shards carry the light.
		if flash_a > 0.30:
			draw_rect(LxView.screen_rect(self).grow(4.0), Color(blend_col, (flash_a - 0.30) * 0.55))


func _draw_lantern_closeup(t: float, alpha: float, fred: bool) -> void:
	# Derived continuous curves matching the approved Beat 7 timing grid
	var open_u: float = _sm(LxPipFusion.T_SHUTTERS_OPEN, LxPipFusion.T_SHUTTERS_OPEN + 0.72, t) \
		* (1.0 - _sm(LxPipFusion.T_SHUTTERS_CLOSE, LxPipFusion.T_SHUTTERS_CLOSE + 0.45, t))
	var hit1: float = _sm(LxPipFusion.T_HEAT1, LxPipFusion.T_HEAT1 + 0.28, t) \
		* (1.0 - _sm(LxPipFusion.T_HEAT1 + 0.28, LxPipFusion.T_HEAT1 + 0.90, t))
	var hit2: float = 0.86 * _sm(LxPipFusion.T_HEAT2, LxPipFusion.T_HEAT2 + 0.24, t) \
		* (1.0 - _sm(LxPipFusion.T_HEAT2 + 0.24, LxPipFusion.T_HEAT2 + 0.88, t))
	var hit: float = hit1 + hit2
	var fold_in: float = _sm(LxPipFusion.T_FOLD, LxPipFusion.T_PULSE1 + 0.20, t)
	var merge: float = _sm(LxPipFusion.T_PULSE1, LxPipFusion.T_VACUUM + 0.12, t)
	var vac_u: float = _sm(LxPipFusion.T_VACUUM, LxPipFusion.T_REBIRTH, t)
	var burst: float = _sm(LxPipFusion.T_REBIRTH - 0.03, LxPipFusion.T_REBIRTH + 0.24, t)

	# Framing zoom: stays cleanly inside the 16 px top/bottom letterbox bars (y=16..164)
	var sc: float = 0.84 \
		+ 0.14 * _sm(LxPipFusion.T_CLOSEUP_IN, LxPipFusion.T_SHUTTERS_OPEN + 0.40, t) \
		+ 0.08 * _sm(LxPipFusion.T_SHUTTERS_CLOSE, LxPipFusion.T_HEAT1 + 0.60, t) \
		- 0.18 * _sm(LxPipFusion.T_CLOSEUP_OUT, LxPipFusion.T_BURST, t)

	var shake_sc: float = Lx.camera.shake_scale if (Lx.camera != null and is_instance_valid(Lx.camera)) else 1.0
	var jx: float = 0.0
	var jy: float = 0.0
	if not fred and shake_sc > 0.05:
		var j_amp: float = (hit * 2.2 + (1.6 if t >= LxPipFusion.T_REBIRTH and t < LxPipFusion.T_REBIRTH + 0.35 else 0.0)) * shake_sc
		jx = roundf(sin(t * 78.0) * j_amp)
		jy = roundf(cos(t * 64.0) * j_amp * 0.7)

	# Void backdrop (covers ultrawide gutters cleanly)
	draw_rect(Rect2(-96.0, -24.0, 512.0, 228.0), Color(LxFusionArt.C_VOID, alpha))
	var bg_glow_col: Color = LxFusionArt.C_TEAL if burst > 0.25 else LxFusionArt.C_WINE
	LxFusionArt.px_disc(self, Vector2(160.0, 92.0), 82.0, Color(bg_glow_col, (0.20 if fred else 0.32) * alpha), true)
	LxFusionArt.px_disc(self, Vector2(160.0, 92.0), 50.0, Color(bg_glow_col, (0.14 if fred else 0.22) * alpha), false)

	draw_set_transform(Vector2(160.0 + jx, 96.0 + jy), 0.0, Vector2(sc, sc))
	_draw_lantern_body(t, alpha, open_u, hit1, hit2, fold_in, merge, vac_u, burst, fred)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Full-screen rebirth shards exploding across the close-up frame at T_REBIRTH
	if t >= LxPipFusion.T_REBIRTH and t < LxPipFusion.T_REBIRTH + 1.25:
		_draw_rebirth_shards(t, alpha)


func _draw_lantern_body(
	t: float, a: float, open_u: float, hit1: float, hit2: float, fold_in: float,
	merge: float, vac_u: float, burst: float, fred: bool
) -> void:
	var hit: float = hit1 + hit2
	# Top brass loop & side chains
	LxFusionArt.px_ellipse_ring(self, Vector2(0.0, -44.0), 25.0, 22.0, Color(LxFusionArt.C_DUSK, a), 5)
	LxFusionArt.px_ellipse_ring(self, Vector2(0.0, -44.0), 24.0, 21.0, Color(LxFusionArt.C_GOLD, a), 2)
	for j: int in [-1, 1]:
		var fj: float = float(j)
		LxFusionArt.px_cord(self, Vector2(fj * 43.0, -52.0), Vector2(fj * 94.0, -108.0), 5.0, Color(LxFusionArt.C_GOLD, a))
		LxFusionArt.px_disc(self, Vector2(fj * 56.0, 0.0), 26.0, Color(LxFusionArt.C_PLUM, 0.16 * a), true)

	# Outer multi-layer brass lantern casing
	var casing: Array = [
		[58.0, 56.0, LxFusionArt.C_VOID],
		[55.0, 54.0, LxFusionArt.C_WINE],
		[52.0, 52.0, LxFusionArt.C_GOLD],
		[50.0, 51.0, LxFusionArt.C_DUSK],
		[45.0, 48.0, LxFusionArt.C_VOID],
	]
	for row_v: Variant in casing:
		var row: Array = row_v as Array
		var w: float = float(row[0])
		var h: float = float(row[1])
		var col: Color = row[2] as Color
		LxFusionArt.px_rect(self, -w, -h, w * 2.0, h * 2.0, Color(col, a))

	# 4 corner brass plates + side notches
	var rivet_spark: Color = LxFusionArt.C_LIME if burst > 0.35 else LxFusionArt.C_GOLD
	for j: int in [-1, 1]:
		var fj: float = float(j)
		for k: int in [-1, 1]:
			var fk: float = float(k)
			var rx: float = fj * 50.0
			var ry: float = fk * 48.0
			LxFusionArt.px_rect(self, rx - 7.0, ry - 6.0, 14.0, 12.0, Color(LxFusionArt.C_VOID, a))
			LxFusionArt.px_rect(self, rx - 5.0, ry - 5.0, 10.0, 10.0, Color(LxFusionArt.C_APRICOT, a))
			LxFusionArt.px_rect(self, rx - 4.0, ry - 4.0, 8.0, 8.0, Color(LxFusionArt.C_PLUM, a))
			LxFusionArt.px_spark(self, Vector2(rx, ry), Color(rivet_spark, a), 3)
		for i: int in range(7):
			var ny: float = float(i) * 12.0 - 36.0
			LxFusionArt.px_rect(self, fj * 48.0 - 1.0, ny, 2.0, 2.0, Color(LxFusionArt.C_GOLD, a))
			LxFusionArt.px_line(self, Vector2(fj * 52.0, ny), Vector2(fj * 49.0, ny + 4.0), Color(LxFusionArt.C_APRICOT, a), 1)

	# Top & bottom horizontal brass caps with rivets (top cap splits cleanly when brass shutters open!)
	var gap_half: float = open_u * 24.0
	for j: int in [-1, 1]:
		var cy: float = float(j) * 55.0
		if j == -1 and gap_half > 1.0:
			for s_dir: int in [-1, 1]:
				var x_in: float = float(s_dir) * gap_half
				var x_out: float = float(s_dir) * 63.0
				var x_l: float = minf(x_in, x_out)
				var w_seg: float = absf(x_out - x_in)
				LxFusionArt.px_rect(self, x_l, cy - 3.0, w_seg, 7.0, Color(LxFusionArt.C_VOID, a))
				LxFusionArt.px_rect(self, x_l + 1.0, cy - 2.0, maxf(1.0, w_seg - 2.0), 4.0, Color(LxFusionArt.C_APRICOT, a))
				LxFusionArt.px_rect(self, x_l + 2.0, cy - 2.0, maxf(1.0, w_seg - 4.0), 1.0, Color(LxFusionArt.C_CREAM, a))
			# Warm interior glow spilling upward through the open brass shutters!
			LxFusionArt.px_rect(self, -gap_half, cy - 3.0, gap_half * 2.0, 7.0, Color(LxFusionArt.C_NIGHT, a))
			LxFusionArt.px_rect(self, -gap_half + 2.0, cy - 1.0, maxf(1.0, gap_half * 2.0 - 4.0), 4.0, Color(LxFusionArt.C_GOLD, 0.45 * open_u * a))
		else:
			LxFusionArt.px_rect(self, -63.0, cy - 3.0, 126.0, 7.0, Color(LxFusionArt.C_VOID, a))
			LxFusionArt.px_rect(self, -60.0, cy - 2.0, 120.0, 4.0, Color(LxFusionArt.C_APRICOT, a))
			LxFusionArt.px_rect(self, -56.0, cy - 2.0, 112.0, 1.0, Color(LxFusionArt.C_CREAM, a))
			for ri: int in range(-4, 5):
				LxFusionArt.px_rect(self, float(ri) * 12.0 - 1.0, cy - 1.0, 2.0, 2.0, Color(LxFusionArt.C_WINE, a))

	# Interior glass chamber
	LxFusionArt.px_rect(self, -44.0, -47.0, 88.0, 94.0, Color(LxFusionArt.C_NIGHT, a))
	var chamber_glow: Color = LxFusionArt.C_JADE if merge > 0.55 else LxFusionArt.C_CORAL
	LxFusionArt.px_disc(self, Vector2(0.0, 18.0), 42.0, Color(chamber_glow, (0.28 if fred else 0.42) * a), true)

	# Rising interior motes/embers
	for em: Dictionary in _embers:
		var f: float = fmod(float(em["p"]) + t * 0.42, 1.0)
		var ec: Color = LxFusionArt.C_LIME if (bool(em["lime"]) or merge > 0.5) else LxFusionArt.C_APRICOT
		LxFusionArt.px_rect(self, float(em["x"]), 42.0 - 84.0 * f, 1.0, float(em["h"]), Color(ec, a * 0.85))

	# Top brass shutters sliding open & closed!
	for side: int in [-1, 1]:
		var sx: float = float(side) * (11.0 + open_u * 30.0)
		LxFusionArt.px_rect(self, sx - 12.0, -52.0, 24.0, 8.0, Color(LxFusionArt.C_VOID, a))
		LxFusionArt.px_rect(self, sx - 11.0, -51.0, 22.0, 6.0, Color(LxFusionArt.C_PLUM, a))
		LxFusionArt.px_rect(self, sx - 10.0, -51.0, 20.0, 2.0, Color(LxFusionArt.C_GOLD, a))
		LxFusionArt.px_rect(self, sx - 8.0, -47.0, 16.0, 1.0, Color(LxFusionArt.C_APRICOT, a))

	# Roaring ember flame inside the lantern (flares on heat throws, calms & turns lime during merge)
	var heat: float = (1.0 - merge * 0.88) * (1.0 - burst)
	if heat > 0.02:
		for i: int in range(23):
			var frac: float = float(i) / 22.0
			var flicker: float = 0.0 if fred else sin(float(i) * 3.0 + t * 13.0) * 6.5
			var fh: float = heat * (13.0 + 34.0 * sin(frac * PI) + flicker + 13.0 * hit)
			var fx: float = float(i) * 3.0 - 33.0
			LxFusionArt.px_rect(self, fx, 40.0 - fh, 3.0, fh, Color(LxFusionArt.C_WINE, a))
			LxFusionArt.px_rect(self, fx, 42.0 - fh * 0.84, 3.0, fh * 0.84, Color(LxFusionArt.C_CORAL, a))
			LxFusionArt.px_rect(self, fx, 41.0 - fh * 0.65, 3.0, fh * 0.65, Color(LxFusionArt.C_APRICOT, a))
			LxFusionArt.px_rect(self, fx, 41.0 - fh * 0.43, 3.0, fh * 0.43, Color(LxFusionArt.C_GOLD, a))
		for j: int in range(4):
			var rr: float = fmod(t * 1.35 + float(j) * 0.25, 1.0)
			LxFusionArt.px_ellipse_ring(
				self, Vector2(0.0, 26.0 - 44.0 * rr), 16.0 + 22.0 * rr, 5.0 + 7.0 * rr,
				Color(LxFusionArt.C_GOLD, heat * (1.0 - rr) * 0.75 * a), 2
			)

	# Close-up Pip trajectory: arcs above open shutters -> drops inside -> knocked back twice -> folds around flame
	var px: float = -48.0 + 48.0 * _sm(LxPipFusion.T_CLOSEUP_IN + 0.15, LxPipFusion.T_SHUTTERS_OPEN + 0.90, t) \
		+ hit1 * 10.0 - hit2 * 8.0
	var py: float = -18.0 \
		- 44.0 * _sm(LxPipFusion.T_CLOSEUP_IN + 0.15, LxPipFusion.T_SHUTTERS_OPEN + 0.55, t) \
		+ 66.0 * _sm(LxPipFusion.T_SHUTTERS_OPEN + 0.42, LxPipFusion.T_SHUTTERS_CLOSE + 0.35, t) \
		- 18.0 * hit1 - 13.0 * hit2 \
		+ 2.0 * fold_in

	# Orbiting lime firefly motes around Pip
	if burst < 0.98:
		var m_collapse: float = 1.0 - vac_u * 0.72
		for j: int in range(8):
			var ang: float = (float(j) + t * 7.5) * 0.62
			var mx: float = px + sin(ang) * (11.0 + merge * 7.0) * m_collapse
			var my: float = py + cos(ang) * 13.0 * m_collapse
			LxFusionArt.px_rect(self, mx, my, 1.0, 1.0, Color(LxFusionArt.C_LIME, (1.0 - burst) * a))

	# Draw close-up Pip (folds wings on heat hits and tightly around the flame during merge)
	if burst < 0.98:
		var wing_fold: float = clampf(maxf(hit * 0.85, fold_in) * (1.0 - merge * 0.35), 0.0, 1.0)
		_draw_closeup_bug(Vector2(px, py), t, wing_fold, merge, (1.0 - burst) * a, fred)

	# Heat throw shock rings (3.50s, 4.65s) & synced pulse rings (6.00s, 6.75s)
	var pulse_times: Array[float] = [
		LxPipFusion.T_HEAT1, LxPipFusion.T_HEAT2, LxPipFusion.T_PULSE1, LxPipFusion.T_PULSE2
	]
	for idx: int in range(pulse_times.size()):
		var pt_t: float = pulse_times[idx]
		if t >= pt_t and t < pt_t + 0.62:
			var ru: float = _sm(pt_t, pt_t + 0.62, t)
			var rcol: Color = LxFusionArt.C_GOLD if idx < 2 else (LxFusionArt.C_LIME if idx == 2 else LxFusionArt.C_CREAM)
			LxFusionArt.px_ellipse_ring(self, Vector2(0.0, py if idx < 2 else 0.0), ru * 42.0, ru * 34.0, Color(rcol, (1.0 - ru) * a), 2)

	# Synchronized merge inward lines + vacuum pinpoint contraction
	if merge > 0.01 and burst < 0.95:
		var m_a: float = merge * (1.0 - burst) * a
		var k: float = (1.0 - merge) * (1.0 - vac_u * 0.75)
		LxFusionArt.px_disc(self, Vector2.ZERO, maxf(4.0, 34.0 * (1.0 - vac_u * 0.65)), Color(LxFusionArt.C_LIME, m_a * (0.36 if fred else 0.52)), true)
		for i: int in range(16):
			var ang: float = float(i) * TAU / 16.0
			var p1 := Vector2(36.0 * k * cos(ang), 40.0 * k * sin(ang))
			var p2 := Vector2(54.0 * k * cos(ang), 54.0 * k * sin(ang))
			LxFusionArt.px_line(self, p1, p2, Color(LxFusionArt.C_GOLD if i % 2 == 1 else LxFusionArt.C_LIME, m_a), 2)
		if vac_u > 0.05:
			var gl: float = roundf(lerpf(12.0, 4.0, vac_u))
			LxFusionArt.px_disc(self, Vector2.ZERO, lerpf(6.0, 2.5, vac_u), Color(LxFusionArt.C_CREAM, a), false)
			LxFusionArt.px_line(self, Vector2(-gl, 0.0), Vector2(gl, 0.0), Color(LxFusionArt.C_CREAM, a), 1)
			LxFusionArt.px_line(self, Vector2(0.0, -gl), Vector2(0.0, gl), Color(LxFusionArt.C_CREAM, a), 1)

	# REBIRTH: Pip's wings unfurl right out of the lantern core (matches flight_code.txt lines 195-196!)
	if burst > 0.01:
		var ba: float = burst * a
		LxFusionArt.px_disc(self, Vector2.ZERO, 54.0, Color(LxFusionArt.C_LIME, ba * (0.28 if fred else 0.42)), true)
		for j: int in [-1, 1]:
			var fj: float = float(j)
			LxFusionArt.px_wing(self, Vector2(4.0 * fj, 0.0), 36.0 * burst, 11.0, j, -25.0, Color(LxFusionArt.C_CREAM, ba), Color(LxFusionArt.C_LIME, ba))
			LxFusionArt.px_wing(self, Vector2(4.0 * fj, 1.0), 28.0 * burst, 8.0, j, 16.0, Color(LxFusionArt.C_GOLD, ba), Color(LxFusionArt.C_JADE, ba))
			LxFusionArt.px_line(self, Vector2(fj * 6.0, -5.0), Vector2(fj * 17.0, -29.0), Color(LxFusionArt.C_LIME, ba), 2)
			LxFusionArt.px_spark(self, Vector2(fj * 17.0, -29.0), Color(LxFusionArt.C_CREAM, ba), 3)
		LxFusionArt.px_oval(self, Vector2.ZERO, 8.0, 15.0, Color(LxFusionArt.C_JADE, ba))
		LxFusionArt.px_oval(self, Vector2.ZERO, 5.0, 12.0, Color(LxFusionArt.C_CREAM, ba))
		LxFusionArt.px_spark(self, Vector2.ZERO, Color(LxFusionArt.C_GOLD, ba), 11)

	# Inner glass horizontal braces (gold -> Pip-lime on rebirth)
	var bar_col: Color = LxFusionArt.C_LIME if burst > 0.35 else LxFusionArt.C_GOLD
	for j: int in [-1, 1]:
		var by: float = float(j) * 42.0
		LxFusionArt.px_rect(self, -40.0, by - 2.0, 80.0, 4.0, Color(LxFusionArt.C_PLUM, a))
		LxFusionArt.px_rect(self, -36.0, by - 2.0, 72.0, 2.0, Color(bar_col, a))


func _draw_closeup_bug(pos: Vector2, t: float, fold: float, blend: float, a: float, fred: bool) -> void:
	var beat: float = 0.0 if fred else sin(t * 28.0) * (1.0 - fold) * (1.0 - blend)
	var w: float = maxf(4.0, 17.0 - 11.0 * fold + 10.0 * blend + 3.5 * beat)
	LxFusionArt.px_disc(self, pos + Vector2(0.0, 4.0), 22.0, Color(LxFusionArt.C_LIME, (0.28 if fred else 0.42) * a), true)
	for d: int in [-1, 1]:
		var fd: float = float(d)
		var fill_u: Color = LxFusionArt.C_LIME if blend > 0.4 else LxFusionArt.C_TEAL
		LxFusionArt.px_wing(self, pos + Vector2(fd * 3.0, 0.0), w, 6.0 + 3.0 * blend, d, -12.0 + 20.0 * fold - 4.0 * blend + beat * 5.0, Color(LxFusionArt.C_ICE, a), Color(fill_u, a))
		LxFusionArt.px_wing(self, pos + Vector2(fd * 3.0, 3.0), w * 0.7, 4.0, d, 7.0 + 5.0 * fold + beat * 2.0, Color(LxFusionArt.C_LIME, a), Color(LxFusionArt.C_JADE, a))
		LxFusionArt.px_line(self, pos + Vector2(fd * 2.0, -7.0), pos + Vector2(fd * 6.0, -12.0), Color(LxFusionArt.C_LIME, a), 1)
		LxFusionArt.px_rect(self, pos.x + fd * 6.0 - 1.0, pos.y - 13.0, 2.0, 2.0, Color(LxFusionArt.C_GOLD, a))
		LxFusionArt.px_line(self, pos + Vector2(fd * 3.0, 1.0), pos + Vector2(fd * (7.0 - fold * 4.0), 5.0), Color(LxFusionArt.C_STONE, a), 2)
	# Abdomen & lantern glow tail
	LxFusionArt.px_oval(self, pos + Vector2(0.0, 4.0), 6.0, 9.0, Color(LxFusionArt.C_VOID, a))
	LxFusionArt.px_oval(self, pos + Vector2(0.0, 5.0), 4.0, 7.0, Color(LxFusionArt.C_LIME, a))
	LxFusionArt.px_rect(self, pos.x - 3.0, pos.y + 4.0, 7.0, 2.0, Color(LxFusionArt.C_JADE, a))
	LxFusionArt.px_oval(self, pos + Vector2(0.0, 8.0), 3.0, 3.0, Color(LxFusionArt.C_CREAM, a))
	# Head & eyes (open cream eyes -> peaceful closed gold lashes when folded)
	LxFusionArt.px_oval(self, pos + Vector2(0.0, -4.0), 7.0, 6.0, Color(LxFusionArt.C_VOID, a))
	LxFusionArt.px_oval(self, pos + Vector2(0.0, -5.0), 5.0, 4.0, Color(LxFusionArt.C_PINE, a))
	for d: int in [-1, 1]:
		var fd: float = float(d)
		if fold < 0.55:
			LxFusionArt.px_rect(self, pos.x + 3.0 * fd - 1.0, pos.y - 6.0, 2.0, 3.0, Color(LxFusionArt.C_CREAM, a))
		else:
			LxFusionArt.px_line(self, pos + Vector2(2.0 * fd, -5.0), pos + Vector2(4.0 * fd, -4.0), Color(LxFusionArt.C_GOLD, a), 1)


func _draw_rebirth_shards(t: float, alpha: float) -> void:
	var u: float = clampf((t - LxPipFusion.T_REBIRTH) / 1.22, 0.0, 1.0)
	var ease_r: float = 1.0 - pow(1.0 - u, 3.0)
	var inv: float = 1.0 - u
	for sh: Dictionary in _shards:
		var ang: float = float(sh["ang"])
		var k: float = float(sh["rad"]) * ease_r
		var gx: float = 160.0 + cos(ang) * k
		var gy: float = 92.0 + sin(ang) * k * 0.72 + 22.0 * u * u
		var tx: float = gx + cos(ang) * 5.0 * inv
		var ty: float = gy + sin(ang) * 5.0 * inv * 0.72
		var col: Color = LxFusionArt.C_CREAM if bool(sh["cream"]) else LxFusionArt.C_LIME
		var w: int = maxi(1, roundi(float(sh["sz"]) * inv))
		LxFusionArt.px_line(self, Vector2(gx, gy), Vector2(tx, ty), Color(col, alpha * inv), w)
