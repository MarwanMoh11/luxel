class_name LxPipFusionDraw
extends Node2D
## World-space pixel-grid renderer (CanvasLayer 8, above darkness) for Beat 7 of LxPipFusion.
## Draws:
##   0.000 - 2.100s : Flame gutters coral-red, Pip hovers & flashes twice, lantern answers with warm pulse.
##   8.400 - 10.500s: Winged reborn lantern shines in Wick's hand, massive brood-scattering burst at T_BURST
##                    (9.000s), hearts refill & rising pixel hearts.

var owner_fusion: Node = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _draw() -> void:
	if owner_fusion == null or not is_instance_valid(owner_fusion):
		return
	var t: float = float(owner_fusion.get("t"))
	var wick: LxWick = owner_fusion.get("_wick") as LxWick
	if wick == null or not is_instance_valid(wick):
		return
	var fred: bool = LxHudFx.flash_reduced()
	var hand: Vector2 = owner_fusion.call("get_hand_world") as Vector2
	var pip_pos: Vector2 = owner_fusion.get("_pip_pos") as Vector2

	_draw_particles(owner_fusion.get("_particles") as Array)
	_draw_rings(owner_fusion.get("_rings") as Array)

	# Act 1 (world view before close-up takes over): guttering flame + Pip's 2 flashes + lantern answer
	if t < LxPipFusion.T_CLOSEUP_IN + 0.65:
		_draw_gutter_and_flashes(t, pip_pos, hand, fred)

	# Act 3 (after close-up crossfades out): winged super lantern + brood-scatter shockwave + heal hearts
	if t >= LxPipFusion.T_CLOSEUP_OUT:
		if t >= LxPipFusion.T_BURST and t < LxPipFusion.T_BURST + 1.15:
			_draw_scatter_burst(t, hand, fred)
		_draw_winged_lantern(t, wick, hand, fred)


func _draw_gutter_and_flashes(t: float, pip_pos: Vector2, hand: Vector2, fred: bool) -> void:
	# Guttering coral-red lantern glow (flickering weak before lantern answers at T_FLASH2)
	var answer_u: float = clampf((t - LxPipFusion.T_FLASH2) / 0.55, 0.0, 1.0)
	var flick: float = 0.72 if fred else (0.45 + 0.45 * absf(sin(t * 24.0)) * (1.0 - answer_u) + answer_u * 0.55)
	var lamp_col: Color = LxFusionArt.C_CORAL.lerp(LxFusionArt.C_GOLD, answer_u)
	LxFusionArt.px_disc(self, hand, lerpf(6.0, 11.0, answer_u) * flick, Color(lamp_col, 0.28 if fred else 0.40), true)
	LxFusionArt.px_rect(self, hand.x - 2.0, hand.y - 2.0, 4.0, 4.0, Color(lamp_col, 0.85))
	if answer_u > 0.15:
		LxFusionArt.px_spark(self, hand, Color(LxFusionArt.C_CREAM, answer_u), 4)
		LxFusionArt.px_disc(self, hand, 13.0 * answer_u, Color(LxFusionArt.C_LIME, (0.18 if fred else 0.28) * answer_u), true)

	# Pip's 2 decision flashes (0.450s & 1.050s)
	var f1: float = exp(-pow((t - (LxPipFusion.T_FLASH1 + 0.06)) / 0.16, 2.0))
	var f2: float = exp(-pow((t - (LxPipFusion.T_FLASH2 + 0.06)) / 0.20, 2.0))
	var flash_p: float = maxf(f1 * 0.85, f2 * 1.15)
	var halo_r: float = 8.0 + flash_p * (5.0 if fred else 10.0)
	LxFusionArt.px_disc(self, pip_pos, halo_r, Color(LxFusionArt.C_LIME, (0.18 if fred else 0.30) + flash_p * 0.24), true)
	if flash_p > 0.25:
		LxFusionArt.px_spark(self, pip_pos, Color(LxFusionArt.C_CREAM, flash_p * 0.9), roundi(3.0 + flash_p * 4.0))

	var frame: int = 3 if flash_p > 0.30 else (2 if t >= LxPipFusion.T_FLASH1 else (int(floorf(t * 9.0)) % 2))
	LxFusionArt.draw_frame(self, "pip_fusion.png", frame, 16, 16, pip_pos, true, Color.WHITE)


func _draw_scatter_burst(t: float, hand: Vector2, fred: bool) -> void:
	var u: float = clampf((t - LxPipFusion.T_BURST) / 1.05, 0.0, 1.0)
	var inv: float = 1.0 - u
	var ease_out: float = 1.0 - pow(inv, 2.2)
	var alpha_k: float = 0.58 if fred else 1.0

	# 1. Soft dithered outer radiance + short white-hot core around the reborn lantern
	var aura_r: float = lerpf(26.0, 12.0, ease_out)
	LxFusionArt.px_disc(self, hand, aura_r, Color(LxFusionArt.C_LIME, inv * 0.34 * alpha_k), true)
	if u < 0.55:
		var core_u: float = clampf(1.0 - u / 0.55, 0.0, 1.0)
		LxFusionArt.px_disc(self, hand, lerpf(15.0, 6.0, u / 0.55), Color(LxFusionArt.C_GOLD, core_u * 0.50 * alpha_k), true)
		LxFusionArt.px_disc(self, hand, lerpf(10.0, 3.0, u / 0.55), Color(LxFusionArt.C_CREAM, core_u * 0.92 * alpha_k), fred)

	# 2. Radiating light rays exploding outward (11 off-axis angles: zero cardinal cross lines)
	var ray_angles: Array[float] = [0.22, 0.73, 1.25, 1.84, 2.36, 2.88, 3.40, 3.93, 4.46, 5.04, 5.68]
	var ray_a: float = pow(inv, 1.25) * 0.92 * alpha_k
	if ray_a > 0.04:
		for ri: int in range(ray_angles.size()):
			var h0: float = fposmod(sin(float(ri) * 19.37 + 4.1) * 4129.0, 1.0)
			var ang: float = ray_angles[ri] + (0.0 if fred else u * 0.08 * (1.0 if ri % 2 == 0 else -1.0))
			var dir := Vector2(cos(ang), sin(ang))
			var r_in: float = lerpf(5.0, 22.0 + 18.0 * h0, ease_out)
			var seg_len: float = lerpf(32.0 + 22.0 * h0, 8.0, u) * (0.78 if fred else 1.0)
			var r_mid: float = r_in + seg_len * 0.48
			var r_out: float = r_in + seg_len
			var c_outer: Color = LxFusionArt.C_LIME if (ri % 2 == 0) else LxFusionArt.C_GOLD
			LxFusionArt.px_line(self, hand + dir * r_in, hand + dir * r_mid, Color(LxFusionArt.C_CREAM, ray_a), 2)
			LxFusionArt.px_line(self, hand + dir * r_mid, hand + dir * r_out, Color(c_outer, ray_a * 0.88), 2)

	# 3. Lime & gold 2-px shard clusters flying outward with short trailing embers
	var shard_a: float = clampf(inv * 1.25, 0.0, 1.0) * alpha_k
	if shard_a > 0.04:
		var shard_ease: float = 1.0 - pow(inv, 2.5)
		for si: int in range(34):
			var h1: float = fposmod(sin(float(si) * 13.71 + 7.3) * 5393.0, 1.0)
			var h2: float = fposmod(sin(float(si) * 29.13 + 2.9) * 3817.0, 1.0)
			var ang: float = (float(si) + 0.35 + (h1 - 0.5) * 0.55) * (TAU / 34.0)
			var dir := Vector2(cos(ang), sin(ang))
			var dist: float = lerpf(10.0, 42.0 + 82.0 * h2, shard_ease)
			var head: Vector2 = (hand + dir * dist).round()
			var tail: Vector2 = (hand + dir * maxf(6.0, dist - (4.0 if u < 0.45 else 2.0))).round()
			var c_head: Color = LxFusionArt.C_CREAM if (si % 4 == 0 and not fred) else (LxFusionArt.C_LIME if (si % 2 == 0) else LxFusionArt.C_GOLD)
			var c_tail: Color = LxFusionArt.C_GOLD if (si % 2 == 0) else LxFusionArt.C_APRICOT
			LxFusionArt.px_rect(self, tail.x - 1.0, tail.y - 1.0, 2.0, 2.0, Color(c_tail, shard_a * 0.72))
			LxFusionArt.px_rect(self, head.x - 1.0, head.y - 1.0, 2.0, 2.0, Color(c_head, shard_a))

	# 4. ONE expanding shock ring that breaks up into glowing 2-px arc fragments as it travels
	var ring_a: float = pow(inv, 1.1) * 0.94 * alpha_k
	if ring_a > 0.05:
		var ring_r: float = lerpf(12.0, 124.0, ease_out)
		var steps: int = clampi(int(roundf(ring_r * 1.45)), 36, 96)
		var breakup: float = clampf((u - 0.04) / 0.78, 0.0, 1.0)
		for k: int in range(steps):
			var ang: float = float(k) * (TAU / float(steps))
			# Deterministic multi-frequency wave creates irregular breaking arcs that widen over time
			var seg_wave: float = 0.5 + 0.32 * sin(ang * 7.0 + 0.6) + 0.18 * cos(ang * 13.0 - 1.1)
			var keep_cut: float = lerpf(0.14, 0.86, breakup)
			if seg_wave < keep_cut:
				continue
			var jitter: float = (sin(ang * 19.0 + float(k) * 0.7) * 2.5) * breakup
			var pt: Vector2 = (hand + Vector2(cos(ang), sin(ang)) * (ring_r + jitter)).round()
			var hot: bool = seg_wave > keep_cut + 0.24 and u < 0.42 and not fred
			var rc: Color = LxFusionArt.C_CREAM if hot else (LxFusionArt.C_LIME if (k % 3 != 0) else LxFusionArt.C_GOLD)
			LxFusionArt.px_rect(self, pt.x - 1.0, pt.y - 1.0, 2.0, 2.0, Color(rc, ring_a))
			if k % 4 == 0 and u < 0.60:
				var wake: Vector2 = (hand + Vector2(cos(ang), sin(ang)) * maxf(6.0, ring_r - 3.5 + jitter)).round()
				LxFusionArt.px_rect(self, wake.x - 1.0, wake.y - 1.0, 2.0, 2.0, Color(LxFusionArt.C_GOLD, ring_a * 0.55))


func _draw_winged_lantern(t: float, wick: LxWick, hand: Vector2, fred: bool) -> void:
	var lift: float = -2.0 * clampf(1.0 - (t - LxPipFusion.T_HEAL) / 0.85, 0.0, 1.0) if (t >= LxPipFusion.T_HEAL and t < LxPipFusion.T_END_CINE) else 0.0
	var p: Vector2 = (hand + Vector2(0.0, lift)).round()
	var pulse: float = 0.0 if fred else sin(t * 7.5) * 1.5
	LxFusionArt.px_disc(self, p, 13.0 + pulse, Color(LxFusionArt.C_LIME, 0.18 if fred else 0.28), true)
	LxFusionArt.px_disc(self, p, 8.0 + pulse * 0.5, Color(LxFusionArt.C_GOLD, 0.22 if fred else 0.32), true)
	var lf: int = int(floorf(t * 8.0)) % 4
	LxFusionArt.draw_frame(self, "super_lantern_hand.png", lf, 20, 16, p, false, Color.WHITE)

	if t >= LxPipFusion.T_HEAL and t < LxPipFusion.TOTAL_S:
		var hu: float = clampf((t - LxPipFusion.T_HEAL) / 0.85, 0.0, 1.0)
		var ha: float = sin(hu * PI)
		for hi: int in range(3):
			var h_off := Vector2(float(hi - 1) * 9.0, -14.0 - hu * 14.0 - float(hi % 2) * 3.0)
			var hp: Vector2 = (wick.global_position + h_off).round()
			var c_h := Color(LxFusionArt.C_CORAL if hi == 1 else LxFusionArt.C_LIME, ha)
			LxFusionArt.px_rect(self, hp.x - 2.0, hp.y - 1.0, 2.0, 2.0, c_h)
			LxFusionArt.px_rect(self, hp.x + 1.0, hp.y - 1.0, 2.0, 2.0, c_h)
			LxFusionArt.px_rect(self, hp.x - 2.0, hp.y, 5.0, 1.0, c_h)
			LxFusionArt.px_rect(self, hp.x - 1.0, hp.y + 1.0, 3.0, 1.0, c_h)
			LxFusionArt.px_rect(self, hp.x, hp.y + 2.0, 1.0, 1.0, c_h)


func _draw_particles(parts: Array) -> void:
	for pv: Variant in parts:
		var d: Dictionary = pv as Dictionary
		var u: float = clampf(float(d["age"]) / maxf(0.01, float(d["life"])), 0.0, 1.0)
		var p: Vector2 = (d["pos"] as Vector2).round()
		var sz: float = float(d["sz"])
		var col: Color = d["col"] as Color
		LxFusionArt.px_rect(self, p.x - sz * 0.5, p.y - sz * 0.5, sz, sz, Color(col, 1.0 - u * 0.8))


func _draw_rings(rings: Array) -> void:
	for rv: Variant in rings:
		var d: Dictionary = rv as Dictionary
		var u: float = clampf(float(d["age"]) / maxf(0.01, float(d["life"])), 0.0, 1.0)
		var r: float = lerpf(float(d["r0"]), float(d["r1"]), u)
		var col: Color = d["col"] as Color
		LxFusionArt.px_ring(self, d["pos"] as Vector2, r, Color(col, 1.0 - u * 0.85), int(d["w"]))
