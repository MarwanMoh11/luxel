class_name LxNightLightSources
extends RefCounted
## Light sources that follow Wick (held / thrown lantern, bolts, beam, zip, sunflare) for LxDarknessLayer.
## Moved out of darkness_layer.gd unchanged (N3, 2026-12-04) to keep it under 600 lines.

const WICK_GLOW_R: float = 38.0 # D4L READABLE2: Wick's own glow while the lantern is out (the trailer staging's size)
const WICK_GLOW_W: float = 0.90
const WICK_GLOW_UP: float = 9.0 # centred on his body, not his feet


static func append_player_lights(lights: PackedVector4Array, flicker: float, is_dungeon: bool, demo: bool) -> void:
	if Lx.player == null or not is_instance_valid(Lx.player):
		return
	var p_pos: Vector2 = player_pos()
	if demo and Lx.player is LxWick and not (Lx.player as LxWick).has_lantern():
		return
	var lantern_out: bool = false
	var lan_pos: Vector2 = p_pos
	var custom_r: float = -1.0
	var lan_node: Variant = Lx.player.get("lantern")
	if lan_node != null and lan_node is Object and is_instance_valid(lan_node):
		var lo: Object = lan_node as Object
		lantern_out = bool(lo.call("is_out")) if lo.has_method("is_out") else (lo.get("is_held") == false)
		if lo.has_method("get_light_radius"):
			custom_r = float(lo.call("get_light_radius"))
		if lantern_out:
			lan_pos = lo.get("pos") as Vector2 if lo.get("pos") is Vector2 else ((lo as Node2D).global_position if lo is Node2D else p_pos)
	var has_lens: bool = Lx.state != null and is_instance_valid(Lx.state) and Lx.state.has_move("lens")
	var dashing: bool = Lx.player.has_method("is_dashing") and bool(Lx.player.call("is_dashing"))
	var gliding: bool = Lx.player.has_method("is_gliding") and bool(Lx.player.call("is_gliding"))
	var move_boost: float = 16.0 if dashing else (12.0 if gliding else 0.0)
	var b_boost: Vector2 = biome_light_boost()
	var lscale: float = clampf(float(Lx.player.call("get_light_scale")), 0.1, 4.0) if Lx.player.has_method("get_light_scale") else 1.0
	var iscale: float = clampf(lerpf(0.58, 1.0, lscale), 0.58, 1.25) if not is_equal_approx(lscale, 1.0) else 1.0
	if not lantern_out:
		# In the Bell Isle night the lantern is no bigger indoors than out (2026-12-04: interiors stay as dark as outdoors).
		var hand_r: float = (144.0 if has_lens else 132.0) if (is_dungeon and not demo) else (132.0 if has_lens else 118.0)
		var base_hand: float = (maxf(hand_r, custom_r) + move_boost + b_boost.x) * lscale
		if demo and Lx.player is LxWick:
			p_pos += (Lx.player as LxWick).facing * 6.0
		lights.append(Vector4(p_pos.x, p_pos.y - 8.0, base_hand * flicker, ((1.52 if dashing else 1.42) + b_boost.y) * iscale))
	else:
		var spill: float = 0.52 if demo else 1.0
		lights.append(Vector4(p_pos.x, p_pos.y - 8.0, (56.0 + move_boost + b_boost.x * 0.45) * lscale, ((1.10 if dashing else 0.85) + b_boost.y * 0.5) * iscale * spill))
		if demo and LxFoeLights.r2:
			# D4L READABLE2: Wick's own small glow while his lantern is away (a blind review: "when the lantern leaves Wick
			# ... he nearly disappears"): the moth stays readable where he stands, the floor round him barely lifts.
			lights.append(Vector4(p_pos.x, p_pos.y - WICK_GLOW_UP, WICK_GLOW_R * lscale, WICK_GLOW_W * iscale))
		var hung_r: float = (144.0 if has_lens else 116.0) if is_dungeon else (136.0 if has_lens else 104.0)
		if demo and LxFoeLights.r2:
			hung_r = 132.0 if has_lens else 118.0 # D4L READABLE2: a thrown, hanging or loose lantern lights as wide a pool as the held one
		var base_hung: float = (maxf(hung_r, custom_r) + b_boost.x) * lscale
		lights.append(Vector4(lan_pos.x, lan_pos.y - 6.0, base_hung * flicker, (1.45 + b_boost.y) * iscale))
static func biome_light_boost() -> Vector2:
	var rad_b: float = 0.0
	var int_b: float = 0.0
	if Lx.state != null and is_instance_valid(Lx.state):
		var harm_n: int = 0
		for iid: int in range(1, 9):
			if bool(Lx.state.story_flags.get("disc_all_%d" % iid, false)):
				harm_n += 1
		rad_b += float(harm_n) * 2.0
		int_b += float(harm_n) * 0.012
	var br: LxBiomeRules = LxBiomeRules.active_instance
	var bm: LxBiomeMechanics = LxBiomeMechanics.active_instance
	var empowered: bool = false
	if br != null and is_instance_valid(br):
		if br.beam_buff_t > 0.0 or br.starlight_surge_t > 0.0 or (br.island_id == 7 and br.lunar_phase > 0.72):
			empowered = true
	if not empowered and bm != null and is_instance_valid(bm):
		if bm.molten_charges > 0 or bm.tailwind_t > 0.0 or (br != null and br.island_id == 8 and bm.dawn_seals_broken > 0):
			empowered = true
	if empowered:
		rad_b += 14.0
		int_b += 0.10 * fr_scale()
	return Vector2(rad_b, int_b)


static func player_pos() -> Vector2:
	if Lx.player != null and is_instance_valid(Lx.player):
		if Lx.player is Node2D:
			return (Lx.player as Node2D).global_position
		if Lx.player.has_method("get_pos"):
			return Lx.player.call("get_pos") as Vector2
	return Lx.camera.global_position if (Lx.camera != null and is_instance_valid(Lx.camera)) else Vector2.ZERO


static func fr_scale() -> float:
	return 0.70 if (Lx.save != null and bool(Lx.save.settings.get("flash_reduction", false))) else 1.0


static func get_f(obj: Object, prop: String, fb: float = 0.0) -> float:
	var v: Variant = obj.get(prop)
	return float(v) if (v is float or v is int) else fb


## Bolts, a charging or firing beam, a zip and a sunflare light the night around them.
static func append_move_candidates(candidates: Array[Dictionary], cam_center: Vector2) -> void:
	if Lx.player != null and is_instance_valid(Lx.player):
		var bolts_var: Variant = Lx.player.get("bolts")
		if bolts_var is Array:
			for b: Variant in (bolts_var as Array):
				var bp: Variant = b.get("pos") if (b is Dictionary or b is Object) else null
				if bp is Vector2:
					var bpos: Vector2 = bp as Vector2
					var d2_bl: float = bpos.distance_squared_to(cam_center)
					if d2_bl <= 57600.0:
						var is_p: Variant = b.get("is_prism") if (b is Dictionary or b is Object) else null
						var bounced: bool = is_p is bool and bool(is_p)
						candidates.append({"d": d2_bl + (3200.0 if bounced else 5000.0), "v": Vector4(bpos.x, bpos.y, 48.0 if bounced else 34.0, 1.18 if bounced else 0.85), "o": b}) # "o": what it rides (LxLightFrame, big screens A3)
		var beam_v: Variant = Lx.player.get("move_beam")
		if beam_v is Object and is_instance_valid(beam_v):
			var bo: Object = beam_v as Object
			if bo.get("charging") == true and bo.has_method("charge_progress"):
				var cprog: float = float(bo.call("charge_progress"))
				var ppos_c: Vector2 = player_pos()
				candidates.append({"d": ppos_c.distance_squared_to(cam_center) - 2000.0, "v": Vector4(ppos_c.x, ppos_c.y - 6.0, lerpf(46.0, 92.0, cprog), lerpf(0.70, 1.38, cprog)), "o": Lx.player})
			var bt: float = get_f(bo, "beam_vis_t", 0.0)
			if bt > 0.0:
				var bf: float = clampf(bt / maxf(0.01, get_f(bo, "beam_vis_max", 0.01)), 0.0, 1.0)
				var ba: Vector2 = bo.get("beam_start") as Vector2
				var bb: Vector2 = bo.get("beam_end") as Vector2
				var m1: Vector2 = ba.lerp(bb, 0.35)
				var m2: Vector2 = ba.lerp(bb, 0.85)
				candidates.append({"d": m1.distance_squared_to(cam_center) - 2200.0, "v": Vector4(m1.x, m1.y, 68.0 * bf, 1.55 * bf)})
				candidates.append({"d": m2.distance_squared_to(cam_center) - 2200.0, "v": Vector4(m2.x, m2.y, 62.0 * bf, 1.45 * bf)})
		if Lx.player.has_method("is_zipping") and bool(Lx.player.call("is_zipping")):
			var zp: Vector2 = player_pos()
			candidates.append({"d": zp.distance_squared_to(cam_center) - 2400.0, "v": Vector4(zp.x, zp.y - 6.0, 76.0, 1.42), "o": Lx.player})
		var flare_v: Variant = Lx.player.get("move_sunflare")
		if flare_v is Object and is_instance_valid(flare_v):
			var fo_obj: Object = flare_v as Object
			var ft: float = get_f(fo_obj, "flare_vis_t", 0.0)
			if ft > 0.0:
				var ff: float = clampf(ft / maxf(0.01, get_f(fo_obj, "flare_vis_max", 0.01)), 0.0, 1.0)
				var fo: Vector2 = fo_obj.get("flare_origin") as Vector2
				var fr: float = get_f(fo_obj, "flare_radius", 0.0)
				candidates.append({"d": fo.distance_squared_to(cam_center) - 3200.0, "v": Vector4(fo.x, fo.y, fr * 2.0 * (0.45 + 0.55 * (1.0 - ff)), 1.85 * ff)})
