class_name LxWickFx
extends RefCounted
## Particle pools, sprite loading, and Last Light 20-colour rendering for LxWick and his 8-move kit.

const PAL_MAUVE: Color = Color("8a6e91")
const MAX_MOTES: int = 48
const MAX_AFTERIMAGES: int = 24
const MAX_RINGS: int = 32
const MAX_SPARKS: int = 96
const MAX_WEDGES: int = 16
const DUST_INTERVAL: float = 0.22
const MOTE_INTERVAL: float = 0.18
const STREAK_DASH_INTERVAL: float = 0.036
const STREAK_WING_INTERVAL: float = 0.055

var afterimages: Array[Dictionary] = []
var rings: Array[Dictionary] = []
var sparks: Array[Dictionary] = []
var motes: Array[Dictionary] = []
var streaks: Array[Dictionary] = []
var wedges: Array[Dictionary] = []
var sprite_sheet: LxSpriteSheet = null

var _last_clock_t: float = -1.0
var _dust_cd: float = 0.0
var _mote_cd: float = 0.0
var _streak_cd: float = 0.0
var _ripple_cd: float = 0.0
var _step_parity: int = 0
var _was_airborne: bool = false
var _prev_move_dir: Vector2 = Vector2.ZERO
var _skid_cd: float = 0.0
var _idle_t: float = 0.0
var _lantern_ignite_t: float = 0.0
var _land_squash_t: float = 0.0
var _turn_squash_t: float = 0.0
var _squash_vec: Vector2 = Vector2.ONE
var _prev_face_quad: int = 0
var _was_moving: bool = false

func clear() -> void:
	afterimages.clear(); rings.clear(); sparks.clear(); motes.clear(); streaks.clear(); wedges.clear()
	_last_clock_t = -1.0; _dust_cd = 0.0; _mote_cd = 0.0; _streak_cd = 0.0; _ripple_cd = 0.0
	_step_parity = 0; _was_airborne = false; _prev_move_dir = Vector2.ZERO
	_skid_cd = 0.0; _idle_t = 0.0; _lantern_ignite_t = 0.0; _land_squash_t = 0.0
	_turn_squash_t = 0.0; _squash_vec = Vector2.ONE; _prev_face_quad = 0; _was_moving = false

func trigger_lantern_ignite(wick: LxWick) -> void:
	_lantern_ignite_t = 0.48
	spawn_ring(wick.global_position + Vector2(0.0, -6.0), 3.0, 22.0, 0.36, LxPalette.color("gold"), 1.8)
	spawn_ring(wick.global_position + Vector2(0.0, -6.0), 2.0, 15.0, 0.28, LxPalette.color("cream"), 1.2)
	spawn_sparks(wick.global_position + Vector2(0.0, -6.0), Vector2.UP, 10, LxPalette.color("gold"), 24.0, 88.0, 0.30)
	spawn_sparks(wick.global_position + Vector2(0.0, -6.0), Vector2.DOWN, 6, LxPalette.color("cream"), 20.0, 72.0, 0.26)
	if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
		var sc: float = 0.65 if LxHudFx.flash_reduced() else 1.0
		LxDarknessLayer.active_instance.add_burst_light(wick.global_position, 108.0, 1.55 * sc, 0.46)

func spawn_afterimage(at_pos: Vector2, col: Color, dir: Vector2 = Vector2.RIGHT, anim: String = "dash", life: float = 0.20) -> void:
	if afterimages.size() >= MAX_AFTERIMAGES: afterimages.remove_at(0)
	afterimages.append({"pos": at_pos, "age": 0.0, "life": maxf(0.04, life), "col": col, "dir": dir, "anim": anim})

func spawn_prism_wedge(at_pos: Vector2, base_dir: Vector2, angle_deg: float = 18.0, length_px: float = 16.0, life: float = 0.14) -> void:
	var dn: Vector2 = base_dir.normalized() if base_dir.length_squared() > 0.0001 else Vector2.RIGHT
	if wedges.size() >= MAX_WEDGES: wedges.remove_at(0)
	wedges.append({"pos": at_pos, "dir": dn, "ang": deg_to_rad(angle_deg), "len": length_px, "age": 0.0, "life": maxf(0.04, life)})

func spawn_ring(at_pos: Vector2, r0: float, r1: float, life: float, col: Color, width: float = 1.0) -> void:
	if rings.size() >= MAX_RINGS: rings.remove_at(0)
	rings.append({"pos": at_pos, "r0": r0, "r1": r1, "age": 0.0, "life": maxf(0.02, life), "col": col, "w": width})

func spawn_sparks(at_pos: Vector2, base_dir: Vector2, count: int, col: Color, min_spd: float, max_spd: float, life: float) -> void:
	var dn: Vector2 = base_dir.normalized() if base_dir.length_squared() > 0.0001 else Vector2.RIGHT
	for _i: int in range(count):
		if sparks.size() >= MAX_SPARKS: sparks.remove_at(0)
		sparks.append({
			"pos": at_pos,
			"vel": dn.rotated(randf_range(-0.65, 0.65)) * randf_range(min_spd, max_spd),
			"age": 0.0, "life": life, "col": col,
		})

func _spawn_mote(at_pos: Vector2, vel: Vector2, life: float, col: Color, size_px: float, shrink: bool, drag: float, fg: bool, alpha: float) -> void:
	if motes.size() + streaks.size() >= MAX_MOTES:
		if not motes.is_empty():
			motes.remove_at(0)
		elif not streaks.is_empty():
			streaks.remove_at(0)
	motes.append({
		"pos": at_pos, "vel": vel, "age": 0.0, "life": maxf(0.04, life),
		"col": col, "size": size_px, "shrink": shrink, "drag": drag, "fg": fg, "alpha": alpha,
	})

func _spawn_streak(p0: Vector2, p1: Vector2, life: float, col: Color, width: float = 1.0) -> void:
	if motes.size() + streaks.size() >= MAX_MOTES:
		if not streaks.is_empty():
			streaks.remove_at(0)
		elif not motes.is_empty():
			motes.remove_at(0)
	streaks.append({"p0": p0, "p1": p1, "age": 0.0, "life": maxf(0.04, life), "col": col, "w": width})

func age(dt: float) -> void:
	_lantern_ignite_t = maxf(0.0, _lantern_ignite_t - dt)
	_land_squash_t = maxf(0.0, _land_squash_t - dt)
	_turn_squash_t = maxf(0.0, _turn_squash_t - dt)
	for arr: Array[Dictionary] in [afterimages, rings, streaks, wedges]:
		for i: int in range(arr.size() - 1, -1, -1):
			arr[i]["age"] = float(arr[i]["age"]) + dt
			if float(arr[i]["age"]) >= float(arr[i]["life"]):
				arr.remove_at(i)
	for i: int in range(sparks.size() - 1, -1, -1):
		var s: Dictionary = sparks[i]
		s["age"] = float(s["age"]) + dt
		var vel: Vector2 = s["vel"] as Vector2
		s["pos"] = (s["pos"] as Vector2) + vel * dt
		s["vel"] = vel * pow(0.08, dt)
		if float(s["age"]) >= float(s["life"]):
			sparks.remove_at(i)
	for i: int in range(motes.size() - 1, -1, -1):
		var m: Dictionary = motes[i]
		m["age"] = float(m["age"]) + dt
		var vel: Vector2 = m["vel"] as Vector2
		m["pos"] = (m["pos"] as Vector2) + vel * dt
		m["vel"] = vel * pow(float(m["drag"]), dt)
		if float(m["age"]) >= float(m["life"]):
			motes.remove_at(i)

func try_load_sprite() -> void:
	if sprite_sheet != null: return
	sprite_sheet = LxSpriteSheet.load_sheet("res://luxel/art/wick/wick.json")

func _is_near_sanctuary(world_pos: Vector2) -> bool:
	if Lx.world == null or not is_instance_valid(Lx.world) or not Lx.world.has_method("get_interactables"): return false
	var inters: Variant = Lx.world.call("get_interactables")
	if not (inters is Array): return false
	for it: Variant in (inters as Array):
		if is_instance_valid(it) and it is Node2D:
			var k: String = str((it as Object).get("kind"))
			if k in ["rest_shrine", "waystone", "great_lamp", "brazier", "beacon"]:
				if k != "rest_shrine" and not bool((it as Object).get("lit")): continue
				if (it as Node2D).global_position.distance_squared_to(world_pos) <= 4096.0: return true
	return false

func _surface_at(world_pos: Vector2) -> String:
	if Lx.world == null or not is_instance_valid(Lx.world): return "stone"
	var tile: String = str(Lx.world.call("tile_at", world_pos)) if Lx.world.has_method("tile_at") else "floor"
	if tile == "water" or tile == "tide": return "water"
	if tile == "bridge": return "wood"
	var is_dung: bool = Lx.world.get("is_dungeon") == true
	var isl_v: Variant = Lx.world.get("current_island_id")
	var isl: int = int(isl_v) if isl_v is int else (Lx.state.island_id if Lx.state != null else 1)
	if isl == 6 and tile in ["floor", "path", "ground"]: return "ash"
	if (isl == 7 and tile in ["floor", "path", "ground", "mirror", "glass"]) or tile in ["mirror", "glass"]: return "crystal"
	if not is_dung:
		if isl == 2 and tile == "path": return "wood"
		if tile in ["floor", "ground"] and isl in [1, 2, 3, 4]: return "grass"
	if isl == 8 and tile in ["floor", "ground"]: return "crystal"
	return "stone"


func _dust_color_for(surf: String) -> Color:
	if surf == "grass": return LxPalette.color("lime") if randf() < 0.45 else LxPalette.color("jade")
	if surf == "wood": return LxWick.PAL_APRICOT if randf() < 0.45 else PAL_MAUVE
	if surf == "ash": return LxWick.PAL_CORAL if randf() < 0.35 else LxWick.PAL_STONE
	if surf == "crystal" or surf == "water": return LxWick.PAL_ICE if randf() < 0.45 else LxWick.PAL_SKY
	return LxWick.PAL_STONE if randf() < 0.55 else PAL_MAUVE

func _footstep_sfx_for(surf: String) -> String:
	if surf == "ash" and Lx.state != null and bool(Lx.state.story_flags.get("item_heat_boots", false)):
		return "heat_boots_step"
	return "footstep_" + surf

func _tick_emitters(wick: LxWick, clock_t: float, lan_in_hand: bool, hand_pos: Vector2, glide_lift: float) -> void:
	if _last_clock_t < 0.0 or clock_t < _last_clock_t:
		_last_clock_t = clock_t
		_dust_cd = 0.06
		_mote_cd = 0.08
		_streak_cd = 0.0
		return
	var step_dt: float = clampf(clock_t - _last_clock_t, 0.0, 0.1)
	_last_clock_t = clock_t
	if step_dt <= 0.0 or wick.dead:
		return

	var dashing: bool = wick.is_dashing()
	var gliding: bool = wick.is_gliding()
	var zipping: bool = wick.is_zipping()
	var airborne: bool = dashing or gliding or zipping
	if _was_airborne and not airborne:
		_land_squash_t = 0.085
		var surf_l: String = _surface_at(wick.global_position)
		var lcol: Color = _dust_color_for(surf_l)
		for side: float in [-1.0, 1.0]:
			_spawn_mote(wick.global_position + Vector2(side * 3.0, 0.0), Vector2(side * 16.0, -7.0), 0.24, lcol, 2.0, true, 0.16, false, 0.80)
		if LxWaterFx.active_instance != null and is_instance_valid(LxWaterFx.active_instance):
			LxWaterFx.active_instance.spawn_shore_spray(wick.global_position + Vector2(0.0, 1.0), wick.facing, true)
		if surf_l != "water":
			var r_col: Color = lcol
			if Lx.state != null and Lx.world != null and is_instance_valid(Lx.world):
				var isl_l: int = int(Lx.world.get("current_island_id")) if Lx.world.get("current_island_id") != null else 1
				if Lx.state.relit_islands.has(isl_l) or bool(Lx.state.story_flags.get("disc_all_%d" % isl_l, false)):
					r_col = LxBiomePalette.col(isl_l, "glow")
			spawn_ring(wick.global_position + Vector2(0.0, 1.0), 2.0, 8.5, 0.17, r_col, 1.0)
		wick.emit_sfx(_footstep_sfx_for(surf_l), wick.global_position, false)
	_was_airborne = airborne

	# Surface-aware footstep dust puffs, sharp-turn skid dust, & biome-matched footsteps (grass / wood / stone)
	_skid_cd = maxf(0.0, _skid_cd - step_dt)
	if wick.velocity.length() > 24.0 and not dashing and not gliding and not zipping:
		_idle_t = 0.0
		var mdir: Vector2 = wick.velocity.normalized()
		if _prev_move_dir.length_squared() > 0.5 and _prev_move_dir.dot(mdir) < -0.35 and _skid_cd <= 0.0:
			_skid_cd = 0.24
			var s_skid: String = _surface_at(wick.global_position)
			var c_skid: Color = _dust_color_for(s_skid)
			for sk: int in range(2):
				var sk_vel: Vector2 = _prev_move_dir * randf_range(12.0, 22.0) + Vector2(randf_range(-5.0, 5.0), randf_range(-10.0, -4.0))
				_spawn_mote(wick.global_position + Vector2(randf_range(-2.0, 2.0), 0.0), sk_vel, 0.26, c_skid, 2.0, true, 0.16, false, 0.78)
		_prev_move_dir = mdir
		_dust_cd -= step_dt
		if _dust_cd <= 0.0:
			_dust_cd = DUST_INTERVAL
			var foot: Vector2 = wick.global_position - mdir * 2.0 + Vector2(randf_range(-2.5, 2.5), randf_range(-0.5, 1.0))
			var dvel: Vector2 = Vector2(-mdir.x * randf_range(4.0, 9.0) + randf_range(-3.0, 3.0), randf_range(-11.0, -6.0))
			var surf: String = _surface_at(wick.global_position)
			var dcol: Color = _dust_color_for(surf)
			_spawn_mote(foot, dvel, randf_range(0.26, 0.36), dcol, float(randi_range(2, 3)), true, 0.18, false, 0.72)
			_step_parity = (_step_parity + 1) & 1
			if _step_parity == 1:
				if LxWaterFx.active_instance != null and is_instance_valid(LxWaterFx.active_instance):
					LxWaterFx.active_instance.spawn_shore_spray(wick.global_position + Vector2(0.0, 1.0), mdir, false)
				wick.emit_sfx(_footstep_sfx_for(surf), wick.global_position, false)
	else:
		_prev_move_dir = Vector2.ZERO
		_dust_cd = minf(_dust_cd, 0.06)
		if not dashing and not gliding and not zipping:
			_idle_t += step_dt
			var near_sanc: bool = lan_in_hand and _idle_t > 0.6 and _is_near_sanctuary(wick.global_position)
			var idle_per: float = 0.65 if near_sanc else 1.35
			if lan_in_hand and (_idle_t > 1.4 or near_sanc) and fmod(_idle_t, idle_per) < step_dt:
				var ic: Color = LxWick.PAL_GOLD if (near_sanc and randf() < 0.5) else LxWick.PAL_CREAM
				_spawn_mote(wick.global_position + hand_pos + Vector2(randf_range(-3.0, 3.0), -2.0), Vector2(randf_range(-4.0, 4.0), -13.0 if near_sanc else -11.0), 0.52, ic, 1.0, false, 0.50, true, 0.88)

	# Lantern candlelight ember motes (gold/cream, 1x1 rising around hand_pos; warm coral urgency at <= 1 heart)
	if lan_in_hand:
		var low_hp: bool = wick.get_hearts() > 0.0 and wick.get_hearts() <= 1.0
		_mote_cd -= step_dt
		if _mote_cd <= 0.0:
			_mote_cd = MOTE_INTERVAL * (0.78 if low_hp else 1.0)
			var origin: Vector2 = wick.global_position + hand_pos + Vector2(randf_range(-2.5, 2.5), randf_range(-2.0, 1.0))
			var mvel: Vector2 = Vector2(randf_range(-5.0, 5.0), randf_range(-16.0, -9.0))
			var mcol: Color = (LxWick.PAL_CORAL if randf() < 0.65 else LxWick.PAL_APRICOT) if low_hp else (LxWick.PAL_CREAM if randf() < 0.40 else LxWick.PAL_GOLD)
			if not low_hp and Lx.state != null and Lx.world != null and is_instance_valid(Lx.world):
				var cur_i: int = int(Lx.world.get("current_island_id")) if Lx.world.get("current_island_id") != null else 1
				if (Lx.state.relit_islands.has(cur_i) or bool(Lx.state.story_flags.get("disc_all_%d" % cur_i, false))) and randf() < 0.35:
					mcol = LxBiomePalette.col(cur_i, "glow")
			_spawn_mote(origin, mvel, randf_range(0.38, 0.54), mcol, 1.0, false, 0.45, true, 0.92)
	else:
		_mote_cd = minf(_mote_cd, 0.08)

	# Dash (coral/gold), Wings (ice/sky), Zip (gold/apricot) motion streaks + feather/ember trail
	if dashing or gliding or zipping:
		_streak_cd -= step_dt
		if _streak_cd <= 0.0:
			var mdir: Vector2 = wick.velocity.normalized() if wick.velocity.length_squared() > 1.0 else (
				wick.facing.normalized() if wick.facing.length_squared() > 0.0001 else Vector2.RIGHT
			)
			var perp: Vector2 = Vector2(-mdir.y, mdir.x)
			var isl_id: int = int(Lx.world.get("current_island_id")) if (Lx.world != null and is_instance_valid(Lx.world) and Lx.world.get("current_island_id") != null) else 1
			var bio_gl: Color = LxBiomePalette.col(isl_id, "glow")
			var c_a: Color = LxWick.PAL_GOLD if zipping else (LxWick.PAL_ICE if gliding else LxWick.PAL_CORAL)
			var c_b: Color = bio_gl if (isl_id != 1) else (LxWick.PAL_APRICOT if zipping else (LxWick.PAL_SKY if gliding else LxWick.PAL_GOLD))
			var pick_a: bool = randf() < 0.52
			var sc: Color = c_a if pick_a else c_b
			var tc: Color = c_b if pick_a else c_a
			_streak_cd = STREAK_WING_INTERVAL if (gliding and not zipping) else STREAK_DASH_INTERVAL
			var spread: float = 6.0 if (gliding and not zipping) else 4.5
			var c: Vector2 = wick.global_position + Vector2(0.0, -6.0 + glide_lift) + perp * randf_range(-spread, spread)
			var slen: float = randf_range(7.0, 12.0) if (gliding and not zipping) else randf_range(9.0, 16.0)
			_spawn_streak(c - mdir * slen, c, 0.20 if (gliding and not zipping) else 0.14, sc, 1.0)
			var tvel: Vector2 = -mdir * randf_range(7.0, 16.0 if (gliding and not zipping) else 26.0) + perp * randf_range(-10.0, 10.0) + Vector2(0.0, randf_range(2.0, 7.0) if (gliding and not zipping) else -4.5)
			_spawn_mote(c, tvel, 0.30 if (gliding and not zipping) else 0.21, tc, 2.0 if (gliding and not zipping) else 1.0, gliding and not zipping, 0.32 if (gliding and not zipping) else 0.19, true, 0.88)
		_ripple_cd -= step_dt
		if _ripple_cd <= 0.0 and Lx.world != null and is_instance_valid(Lx.world) and Lx.world.has_method("tile_at"):
			var under_tile: String = str(Lx.world.call("tile_at", wick.global_position))
			if under_tile == "water" or under_tile == "tide":
				_ripple_cd = 0.14
				var rcol: Color = LxWick.PAL_ICE if randf() < 0.42 else LxWick.PAL_SKY
				spawn_ring(wick.global_position + Vector2(0.0, 2.0), 2.0, 10.0, 0.34, rcol, 1.0)
				var wfx: Variant = Lx.world.get("_water_fx")
				if is_instance_valid(wfx) and wfx is Object and (wfx as Object).has_method("spawn_ripple"):
					(wfx as Object).call("spawn_ripple", wick.global_position + Vector2(0.0, 2.0), "ice")
				_step_parity = (_step_parity + 1) & 1
				if _step_parity == 0:
					wick.emit_sfx("footstep_water", wick.global_position, false)
				_spawn_mote(wick.global_position + Vector2(randf_range(-3.0, 3.0), 1.0), Vector2(randf_range(-14.0, 14.0), randf_range(-12.0, -5.0)), 0.24, LxWick.PAL_ICE, 1.0, false, 0.22, false, 0.85)
	else:
		_streak_cd = 0.0
		_ripple_cd = 0.0

func draw(wick: LxWick, walk_phase: float, clock_t: float) -> void:
	var off: Vector2 = -wick.global_position
	var flash_red: bool = Lx.save != null and bool(Lx.save.settings.get("flash_reduction", false))
	var alpha: float = 0.40 if (wick.mercy_t > 0.0 and not flash_red and not LxWickContact.solid(wick) and not LxWickHurtBeat.dying(wick) and Time.get_ticks_msec() >= int(wick.get_meta(&"lx_calm_until", 0)) and (int(wick.mercy_t * 14.0) % 2 == 0)) else 1.0
	var glide_lift: float = -3.0 if wick.is_gliding() else 0.0
	var hop_y: float = -roundf(absf(sin(walk_phase)) * 2.0)
	var base: Vector2 = (-wick.facing * clampf(wick.recoil_vis * 1.5, 0.0, 1.5)).round() + Vector2(0.0, hop_y + glide_lift) + LxWickContact.recoil(wick)
	var has_lan: bool = wick.has_lantern()
	var lan_in_hand: bool = has_lan and (wick.lantern == null or wick.lantern.is_in_hand())
	var hand_pos: Vector2 = (base + wick.facing * 6.0 + Vector2(0.0, -6.0)).round()

	_tick_emitters(wick, clock_t, lan_in_hand, hand_pos, glide_lift)
	if has_lan and wick.move_lens != null:
		wick.move_lens.draw_fx(wick, off)
	if has_lan and wick.move_sunflare != null:
		wick.move_sunflare.draw_fx(wick, off)

	var air_lift: float = absf(hop_y) + absf(glide_lift) + (2.5 if wick.is_zipping() else 0.0)
	if not LxSoftShadows.claim_wick(air_lift): _draw_shadow(wick, air_lift) # big screens D2: soft shadow (LxFxHi)
	if wick.is_gliding() and wick.move_wings != null and wick.move_wings.glide_duration > 0.05 and wick.move_wings._arc_node == null:
		var gfrac: float = clampf(wick.move_wings.glide_time_left / wick.move_wings.glide_duration, 0.0, 1.0)
		var gcol: Color = LxWick.PAL_CORAL if gfrac < 0.28 else (LxWick.PAL_GOLD if gfrac < 0.55 else LxWick.PAL_ICE)
		wick.draw_arc(Vector2(0.0, 1.0), 9.0, PI * 0.15, PI * 0.15 + PI * 0.70 * gfrac, 12, gcol, 2.0, false)
	if wick.mercy_t > 0.0 and flash_red:
		var mc: Vector2 = Vector2(0.0, -4.0)
		wick.draw_arc(mc, 9.0, 0.0, TAU, 16, Color(LxWick.PAL_VOID, 0.55), 2.0)
		wick.draw_arc(mc, 8.5, 0.0, TAU, 16, Color(LxWick.PAL_ICE, 0.62), 1.0)
	_draw_motes(wick, off, false)

	for a: Dictionary in afterimages:
		var t: float = 1.0 - clampf(float(a["age"]) / float(a["life"]), 0.0, 1.0)
		var apos: Vector2 = ((a["pos"] as Vector2) + off).round()
		var base_c: Color = a["col"] as Color
		var is_ice: bool = base_c.is_equal_approx(LxWick.PAL_ICE)
		var a_alpha: float = minf(0.92, t * 0.78 + 0.14 * minf(1.0, t * 4.0)) if is_ice else (t * 0.52)
		var acol: Color = Color(base_c, a_alpha)
		if sprite_sheet == null or not sprite_sheet.draw_actor(wick, apos, str(a.get("anim", "dash")), a.get("dir", wick.facing) as Vector2, clock_t, acol):
			wick.draw_rect(Rect2(apos + Vector2(-4.0, -10.0), Vector2(8.0, 10.0)), acol)
		if is_ice:
			wick.draw_rect(Rect2(apos + Vector2(0.0, -6.0), Vector2.ONE), Color(LxWick.PAL_CREAM, minf(1.0, t * 0.95)))
	for st: Dictionary in streaks:
		var t: float = clampf(float(st["age"]) / float(st["life"]), 0.0, 1.0)
		var p0: Vector2 = (st["p0"] as Vector2) + off
		var p1: Vector2 = (st["p1"] as Vector2) + off
		wick.draw_line(p0.lerp(p1, t * 0.65).round(), p1.round(), Color(st["col"] as Color, (1.0 - t) * 0.85), float(st["w"]))
	if wick.is_zipping() and wick.lantern != null and is_instance_valid(wick.lantern):
		var l_rel: Vector2 = ((wick.lantern.pos + off) + Vector2(0.0, -5.0)).round()
		var w_rel: Vector2 = (base + Vector2(0.0, -6.0)).round()
		wick.draw_line(w_rel + Vector2(0.0, 1.0), l_rel + Vector2(0.0, 1.0), Color(LxWick.PAL_GOLD, 0.7), 1.0) # 1 px pair, not 2 px
		wick.draw_line(w_rel, l_rel, Color(LxWick.PAL_CREAM, 0.95), 1.0)
		wick.draw_rect(Rect2(w_rel.lerp(l_rel, 0.35).round() - Vector2.ONE, Vector2(2.0, 2.0)), LxWick.PAL_CREAM)
		wick.draw_rect(Rect2(w_rel.lerp(l_rel, 0.70).round() - Vector2.ONE, Vector2(2.0, 2.0)), LxWick.PAL_GOLD)
	for r: Dictionary in rings:
		var t: float = clampf(float(r["age"]) / float(r["life"]), 0.0, 1.0)
		wick.draw_arc(((r["pos"] as Vector2) + off).round(), roundf(lerpf(float(r["r0"]), float(r["r1"]), t)), 0.0, TAU, 20, Color(r["col"] as Color, 1.0 - t), clampf(roundf(float(r["w"])), 1.0, 2.0))
	for wg: Dictionary in wedges:
		var wt: float = clampf(float(wg["age"]) / float(wg["life"]), 0.0, 1.0)
		var winv: float = 1.0 - wt
		var wp: Vector2 = ((wg["pos"] as Vector2) + off).round()
		var wdir: Vector2 = wg["dir"] as Vector2
		var wang: float = float(wg["ang"])
		var wlen: float = roundf(lerpf(6.0, float(wg["len"]), minf(1.0, wt * 2.2)))
		var wg_w: float = 2.0 if wt < 0.45 else 1.0
		for sgn: float in [-1.0, 0.0, 1.0]:
			var rdir: Vector2 = wdir.rotated(sgn * wang)
			var tip: Vector2 = (wp + rdir * wlen).round()
			wick.draw_line(wp, tip, Color(LxWick.PAL_ICE, winv * 0.92), wg_w)
			wick.draw_line(wp, (wp + rdir * roundf(wlen * 0.72)).round(), Color(LxWick.PAL_CREAM, winv), 1.0)
		wick.draw_rect(Rect2(wp - Vector2.ONE, Vector2(2.0, 2.0)), Color(LxWick.PAL_CREAM, winv))

	if not has_lan:
		var ma: float = 0.09 # steady: a pulsing glow behind him read as his sprite flickering (2026-12-18)
		var c_ice: Color = LxPalette.color("ice"); c_ice.a = ma
		wick.draw_circle(base + Vector2(0.0, -6.0), 11.0, c_ice)
	elif lan_in_hand:
		var low_hp: bool = wick.get_hearts() > 0.0 and wick.get_hearts() <= 1.0
		var beat: float = 0.0 if flash_red else sin(clock_t * (9.5 if low_hp else 7.0))
		var pulse: float = 1.0 if flash_red else ((0.86 + 0.14 * beat) if low_hp else (0.92 + 0.08 * beat))
		var swell: float = (sin((1.0 - clampf(_lantern_ignite_t / 0.48, 0.0, 1.0)) * PI) * 8.0) if _lantern_ignite_t > 0.0 else 0.0
		wick.draw_circle(hand_pos, (13.0 * pulse + swell) * wick.light_scale, Color(LxWick.PAL_CORAL if low_hp else LxWick.PAL_GOLD, 0.13 if low_hp else 0.10))
		wick.draw_circle(hand_pos, (6.5 * pulse + swell * 0.5) * wick.light_scale, Color(LxWick.PAL_APRICOT, 0.17 if low_hp else 0.15))
		if not low_hp and Lx.state != null and Lx.state.relit_islands.size() >= 8:
			var sg: float = 2.0 if flash_red else roundf(2.0 + absf(sin(clock_t * 3.0)))
			wick.draw_line(hand_pos + Vector2(-sg, 0.0), hand_pos + Vector2(sg, 0.0), Color(LxWick.PAL_GOLD, 0.55), 1.0)
			wick.draw_line(hand_pos + Vector2(0.0, -sg), hand_pos + Vector2(0.0, sg), Color(LxWick.PAL_CREAM, 0.65), 1.0)

	# D4M (blind round 2, item 10): a hit on Wick reads: a cream flash, then a coral tint while it fades (was cream only
	# for ~0.16 s, then nothing, lost in the dark).
	var hit_white: bool = LxWickHurtBeat.flash(wick) > 0.80 and not flash_red
	var hit_coral: bool = LxWickHurtBeat.flash(wick) > 0.30 and not hit_white
	# A lift above 1 (as the foes' blink in hit_react.gd): a cream modulate only multiplied and never showed.
	var mod: Color = Color(1.0, 1.0, 1.0, alpha)
	if hit_white:
		mod = Color(3.2, 3.0, 2.7, alpha)
	elif hit_coral:
		mod = Color(1.9, 1.05, 0.85, alpha) if not flash_red else Color(1.35, 1.1, 0.9, alpha)
	var anim_name: String = "idle"
	if wick.is_zipping():
		anim_name = "zip"
	elif wick.is_dashing() or wick.is_gliding():
		anim_name = "dash"
	elif wick.throw_anim_t > 0.0:
		anim_name = "throw"
	elif wick.shoot_anim_t > 0.0:
		anim_name = "shoot"
	elif wick.velocity.length() > 10.0:
		anim_name = "walk"
	var draw_base: Vector2 = base
	if not flash_red and (wick.catch_anim_t > 0.14 or _lantern_ignite_t > 0.24):
		draw_base += Vector2(0.0, -1.0)
	var cur_moving: bool = wick.velocity.length_squared() > 144.0
	var cur_quad: int = posmod(roundi(wick.facing.angle() / (PI * 0.5)), 4) if wick.facing.length_squared() > 0.01 else _prev_face_quad
	if cur_moving and not _was_moving:
		_turn_squash_t = 0.08; _squash_vec = Vector2(0.90, 1.12)
	elif cur_quad != _prev_face_quad and not flash_red:
		_turn_squash_t = 0.08; _squash_vec = Vector2(1.14, 0.88)
	_was_moving = cur_moving; _prev_face_quad = cur_quad
	var dscale: Vector2 = Vector2.ONE; var shot: Array = LxWickShotPose.pick(wick, anim_name, clock_t, flash_red) # the pose timed from each shot
	if _land_squash_t > 0.0:
		var lu: float = clampf(_land_squash_t / 0.085, 0.0, 1.0) * (0.5 if flash_red else 1.0)
		dscale = Vector2.ONE.lerp(Vector2(1.16, 0.86), lu)
	elif _turn_squash_t > 0.0 and not flash_red:
		dscale = Vector2.ONE.lerp(_squash_vec, clampf(_turn_squash_t / 0.08, 0.0, 1.0))
	var drew_sprite: bool = sprite_sheet != null and LxWickCloak.draw(sprite_sheet, wick, draw_base, str(shot[0]), has_lan, clock_t, mod, dscale * (shot[2] as Vector2), float(shot[1])) # the Shutter Hood
	if not drew_sprite:
		_draw_fallback_moth(wick, draw_base, hit_white, alpha, lan_in_hand, hand_pos)
	if wick.catch_anim_t > 0.14 and has_lan:
		var cp_u: float = 1.0 - clampf((wick.catch_anim_t - 0.14) / 0.12, 0.0, 1.0)
		wick.draw_arc(draw_base + Vector2(0.0, -6.0), roundf(lerpf(6.0, 12.0, cp_u)), 0.0, TAU, 16, Color(LxWick.PAL_GOLD, 1.0 - cp_u * 0.65), 1.0)

	_draw_motes(wick, off, true)
	if wick.move_dash != null and wick.move_dash.counter_t > 0.0:
		var ca: float = clock_t * (3.2 if flash_red else 7.2)
		wick.draw_arc(hand_pos, 5.5, ca, ca + PI * 1.1, 8, Color(LxWick.PAL_ICE, 0.65 if flash_red else 0.85), 1.0)
		for ci: int in range(2):
			var cp: Vector2 = (hand_pos + Vector2(cos(ca + float(ci) * PI) * 5.0, sin(ca + float(ci) * PI) * 4.0)).round()
			wick.draw_rect(Rect2(cp - Vector2.ONE, Vector2(3.0, 3.0)), Color(LxWick.PAL_VOID, 0.75))
			wick.draw_rect(Rect2(cp, Vector2(2.0, 2.0)), LxWick.PAL_CREAM if ci == 0 else LxWick.PAL_ICE)
	if wick.move_sunflare != null and wick.move_sunflare.unlocked and wick.get_ember_ratio() >= 0.999:
		for si: int in range(2):
			var sa: float = clock_t * 3.4 + float(si) * PI
			var sp: Vector2 = (Vector2(0.0, -7.0) + Vector2(cos(sa) * 9.0, sin(sa) * 5.0)).round()
			wick.draw_rect(Rect2(sp, Vector2.ONE), LxWick.PAL_CREAM if si == 0 else LxWick.PAL_GOLD)
	_draw_biome_buff_halo(wick, clock_t, flash_red)
	if has_lan:
		LxWickEvolution.draw_wick_evolution(wick, hand_pos, clock_t, flash_red)
	if _lantern_ignite_t > 0.0 and has_lan:
		var iu: float = clampf(_lantern_ignite_t / 0.48, 0.0, 1.0)
		var ir: float = roundf(lerpf(3.0, 12.0, iu) * (0.75 if flash_red else 1.0))
		var c_ig: Color = LxPalette.color("gold"); c_ig.a = iu * 0.90
		var c_ic: Color = LxPalette.color("cream"); c_ic.a = iu
		wick.draw_arc(draw_base + Vector2(0.0, -6.0), roundf(lerpf(14.0, 6.0, iu)), 0.0, TAU, 16, c_ig, 1.0)
		wick.draw_line(hand_pos + Vector2(-ir, 0.0), hand_pos + Vector2(ir, 0.0), c_ig, 1.0)
		wick.draw_line(hand_pos + Vector2(0.0, -ir), hand_pos + Vector2(0.0, ir), c_ig, 1.0)
		wick.draw_circle(hand_pos, maxf(1.5, ir * 0.35), c_ic)
	if wick.is_grabbing():
		var ga: Vector2 = wick.grab_axis.normalized() if wick.grab_axis.length_squared() > 0.01 else wick.facing
		var gp: Vector2 = Vector2(-ga.y, ga.x)
		var grip_c: Vector2 = (ga * 6.0 + Vector2(0.0, -5.0)).round()
		wick.draw_rect(Rect2(grip_c + gp * 3.0 - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), LxWick.PAL_ICE)
		wick.draw_rect(Rect2(grip_c - gp * 3.0 - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), LxWick.PAL_ICE)
		wick.draw_line((grip_c + gp * 3.0).round(), (grip_c - gp * 3.0).round(), Color(LxWick.PAL_SKY, 0.7), 1.0)
	if wick.move_beam != null:
		wick.move_beam.draw_fx(wick, off, hand_pos)
	for s: Dictionary in sparks:
		wick.draw_rect(Rect2(((s["pos"] as Vector2) + off).round(), Vector2(1.0, 1.0)), s["col"] as Color)
	LxBoltFx.draw_bolts(wick, off) # D4L BOLTFEEL: above the night (old look with `-- boltfeel=0`)

	if has_lan and not wick.is_grabbing():
		var pip: Vector2 = (wick.facing * 12.0 + Vector2(0.0, -6.0)).round()
		var ret_world: Vector2 = wick.global_position + pip
		var ret_sp: Vector2 = (ret_world - Lx.camera.global_position + Vector2(160.0, 90.0)) if Lx.camera != null else ret_world
		if not Rect2(0.0, 150.0, 166.0, 30.0).has_point(ret_sp) and not Rect2(242.0, 156.0, 78.0, 24.0).has_point(ret_sp):
			wick.draw_rect(Rect2(pip + Vector2(-1.0, 1.0), Vector2(3.0, 1.0)), Color(LxWick.PAL_VOID, 0.7)) # a drop, no 4x4 box
			if lan_in_hand:
				wick.draw_rect(Rect2(pip - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), _muzzle_biome_color())
				wick.draw_rect(Rect2(pip - Vector2(1.0, 1.0), Vector2(1.0, 1.0)), LxWick.PAL_CREAM)
			else:
				var lan_stolen: bool = wick.lantern != null and wick.lantern.state == LxLantern.State.CARRIED
				wick.draw_rect(Rect2(pip - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), LxWick.PAL_CORAL if lan_stolen else LxWick.PAL_APRICOT)
				wick.draw_rect(Rect2(pip, Vector2.ONE), LxWick.PAL_VOID)
	if wick.muzzle_t > 0.0 and not LxBoltFx.owns_muzzle(wick): # D4L round 2: the bolt pop is the overlay's
		_draw_muzzle_star(wick, hand_pos, flash_red)
	LxWickFxExtra.draw_overlays(wick, off, clock_t)

func _draw_shadow(wick: LxWick, air_lift: float) -> void:
	var sc: float = clampf(1.0 - air_lift * 0.09, 0.55, 1.0)
	var col: Color = Color(LxWick.PAL_VOID, 0.42 * lerpf(1.0, 0.72, clampf(air_lift / 5.0, 0.0, 1.0)))
	var widths: Array[float] = [6.0, 10.0, 10.0, 6.0]
	for idx: int in range(4):
		var row_y: float = float(idx - 1)
		var w: float = maxf(2.0, roundf(widths[idx] * sc))
		var x: float = roundf(1.0 + row_y * 0.7 - w * 0.5)
		wick.draw_rect(Rect2(Vector2(x, row_y), Vector2(w, 1.0)), col)

func _draw_motes(wick: LxWick, off: Vector2, foreground: bool) -> void:
	for m: Dictionary in motes:
		if bool(m["fg"]) != foreground:
			continue
		var t: float = clampf(float(m["age"]) / float(m["life"]), 0.0, 1.0)
		var base_sz: float = float(m["size"])
		var sz: float = maxf(1.0, roundf(lerpf(base_sz, 1.0, t))) if bool(m["shrink"]) else base_sz
		var p: Vector2 = ((m["pos"] as Vector2) + off).round() - Vector2(floorf(sz * 0.5), floorf(sz * 0.5))
		wick.draw_rect(Rect2(p, Vector2(sz, sz)), Color(m["col"] as Color, (1.0 - t) * float(m["alpha"])))

func _draw_muzzle_star(wick: LxWick, hand_pos: Vector2, flash_red: bool) -> void:
	var aim: Vector2 = wick.facing.normalized() if wick.facing.length_squared() > 0.0001 else Vector2.RIGHT
	var perp: Vector2 = Vector2(-aim.y, aim.x)
	var mt: float = clampf(wick.muzzle_t / 0.065, 0.0, 1.0)
	var sc: float = 0.75 if flash_red else 1.0
	var fwd: float = roundf(lerpf(3.0, 7.0, mt) * sc)
	var bck: float = roundf(lerpf(2.0, 4.0, mt) * sc)
	var side: float = roundf(lerpf(2.0, 5.0, mt) * sc)
	var ray_col: Color = _muzzle_biome_color()
	wick.draw_line((hand_pos - aim * bck).round(), (hand_pos + aim * fwd).round(), ray_col, 1.0)
	wick.draw_line((hand_pos - perp * side).round(), (hand_pos + perp * side).round(), ray_col, 1.0)
	wick.draw_line((hand_pos - aim * roundf(bck * 0.5)).round(), (hand_pos + aim * roundf(fwd * 0.65)).round(), LxWick.PAL_CREAM, 1.0)
	wick.draw_line((hand_pos - perp * roundf(side * 0.6)).round(), (hand_pos + perp * roundf(side * 0.6)).round(), LxWick.PAL_CREAM, 1.0)
	wick.draw_rect(Rect2(hand_pos - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), LxWick.PAL_CREAM)


func _muzzle_biome_color() -> Color:
	var br: LxBiomeRules = LxBiomeRules.active_instance
	var bm: LxBiomeMechanics = LxBiomeMechanics.active_instance
	if bm != null and is_instance_valid(bm) and bm.molten_charges > 0: return LxWick.PAL_CORAL
	if bm != null and is_instance_valid(bm) and bm.tailwind_t > 0.0: return LxPalette.PAL["rose"] as Color
	if br != null and is_instance_valid(br):
		if br.island_id == 2 and br.beam_buff_t > 0.0: return LxWick.PAL_ICE
		if br.island_id == 5 and br.starlight_surge_t > 0.0: return LxWick.PAL_SKY
		if br.island_id == 7 and br.lunar_phase > 0.65: return LxWick.PAL_ICE
		if br.island_id == 8 and bm != null and is_instance_valid(bm) and bm.dawn_seals_broken > 0 and bm.dawn_seals_broken < 3: return LxPalette.PAL["rose"] as Color
	return LxWick.PAL_GOLD


func _draw_biome_buff_halo(wick: LxWick, clock_t: float, flash_red: bool) -> void:
	# Sleek inner body halo arcs framing Wick during live biome empowerments (layers cleanly beneath orbiting pips)
	var br: LxBiomeRules = LxBiomeRules.active_instance
	var bm: LxBiomeMechanics = LxBiomeMechanics.active_instance
	var center := Vector2(0.0, -6.0)
	var spd: float = 1.2 if flash_red else 2.8
	var a_hi: float = 0.45 if flash_red else 0.68
	if br != null and is_instance_valid(br):
		if br.island_id == 2 and br.beam_buff_t > 0.0: # Fresnel Focus
			var a2: float = clock_t * spd
			wick.draw_arc(center, 8.5, a2, a2 + 1.3, 8, Color(LxWick.PAL_GOLD, a_hi), 1.0)
			wick.draw_arc(center, 8.5, a2 + PI, a2 + PI + 1.3, 8, Color(LxWick.PAL_ICE, a_hi), 1.0)
		elif br.island_id == 5 and br.starlight_surge_t > 0.0: # Starlight Surge
			var a5: float = -clock_t * spd
			wick.draw_arc(center, 8.5, a5, a5 + 1.5, 8, Color(LxWick.PAL_GOLD, a_hi), 1.0)
			wick.draw_arc(center, 8.5, a5 + PI, a5 + PI + 1.5, 8, Color(LxWick.PAL_SKY, a_hi), 1.0)
		elif br.island_id == 7 and br.lunar_phase > 0.65: # Full Silver Moon
			wick.draw_arc(center + Vector2(0.0, -3.0), 7.5, PI * 1.15, PI * 1.85, 8, Color(LxWick.PAL_ICE, a_hi), 1.0)
	if bm != null and is_instance_valid(bm):
		if bm.tailwind_t > 0.0: # Island 4 Rose Tailwind
			var a4: float = clock_t * spd
			wick.draw_arc(center, 8.5, a4, a4 + 1.4, 8, Color(LxPalette.PAL["rose"] as Color, a_hi), 1.0)
			wick.draw_arc(center, 8.5, a4 + PI, a4 + PI + 1.2, 8, Color(LxWick.PAL_ICE, a_hi), 1.0)
		if bm.molten_charges > 0: # Island 6 Molten Overdrive
			var a6: float = clock_t * spd
			wick.draw_arc(center, 8.0, a6, a6 + 1.1, 8, Color(LxWick.PAL_CORAL, a_hi), 1.0)
			wick.draw_arc(center, 8.0, a6 + PI, a6 + PI + 1.1, 8, Color(LxWick.PAL_GOLD, a_hi), 1.0)

func _draw_fallback_moth(wick: LxWick, base: Vector2, hit_white: bool, alpha: float, lan_in_hand: bool, hand_pos: Vector2) -> void:
	var c_out := Color(LxWick.PAL_NIGHT, alpha)
	var base_cl: Color = LxWick.PAL_CREAM if hit_white else (LxWick.PAL_ICE if wick.is_dashing() else (LxWick.PAL_SKY if wick.is_gliding() else (LxWick.PAL_GOLD if wick.is_zipping() else LxWick.PAL_DUSK)))
	var c_cloak := Color(base_cl, alpha)
	var c_wing := Color(LxWick.PAL_CREAM if hit_white else (LxWick.PAL_ICE if wick.is_gliding() else LxWick.PAL_PLUM), alpha)
	var wing_w: float = 14.0 if wick.is_gliding() else 10.0
	wick.draw_rect(Rect2(base + Vector2(-wing_w * 0.5, -10.0), Vector2(wing_w, 6.0)), c_out)
	wick.draw_rect(Rect2(base + Vector2(-wing_w * 0.5 + 1.0, -9.0), Vector2(wing_w - 2.0, 4.0)), c_wing)
	wick.draw_rect(Rect2(base + Vector2(-4.0, -11.0), Vector2(8.0, 10.0)), c_out)
	wick.draw_rect(Rect2(base + Vector2(-3.0, -10.0), Vector2(6.0, 8.0)), c_cloak)
	wick.draw_rect(Rect2(base + Vector2(-3.0, -15.0), Vector2(6.0, 5.0)), c_out)
	wick.draw_rect(Rect2(base + Vector2(-2.0, -14.0), Vector2(4.0, 3.0)), Color(LxWick.PAL_CREAM, alpha))
	wick.draw_rect(Rect2(base + Vector2(-2.0, -17.0), Vector2(1.0, 2.0)), Color(LxWick.PAL_GOLD, alpha))
	wick.draw_rect(Rect2(base + Vector2(1.0, -17.0), Vector2(1.0, 2.0)), Color(LxWick.PAL_GOLD, alpha))
	if lan_in_hand:
		wick.draw_rect(Rect2(hand_pos + Vector2(-2.0, -2.0), Vector2(4.0, 5.0)), c_out)
		wick.draw_rect(Rect2(hand_pos + Vector2(-1.0, -1.0), Vector2(2.0, 3.0)), Color(LxWick.PAL_GOLD, alpha))
		wick.draw_rect(Rect2(hand_pos + Vector2(-1.0, 0.0), Vector2(2.0, 1.0)), Color(LxWick.PAL_CREAM, alpha))


static func collide_with_corner_slide(ctx: Node, from_p: Vector2, to_p: Vector2, rad: float, cross_pit: bool, cross_water: bool) -> Vector2:
	var res: Vector2 = ctx.call("collide", to_p, rad, cross_pit, cross_water) as Vector2
	var delta: Vector2 = to_p - from_p
	var dist: float = delta.length()
	if dist < 0.25:
		return res
	var mdir: Vector2 = delta / dist
	if absf(mdir.x) < 0.92 and absf(mdir.y) < 0.92:
		return res
	if (res - from_p).dot(mdir) >= dist * 0.45:
		return res
	var perp := Vector2(-mdir.y, mdir.x)
	var step_p: float = maxf(dist, 2.0)
	var probe_fwd: Vector2 = from_p + mdir * step_p
	var plus_ok: bool = ((ctx.call("collide", probe_fwd + perp * 5.0, rad, cross_pit, cross_water) as Vector2) - (from_p + perp * 5.0)).dot(mdir) > step_p * 0.65
	var minus_ok: bool = ((ctx.call("collide", probe_fwd - perp * 5.0, rad, cross_pit, cross_water) as Vector2) - (from_p - perp * 5.0)).dot(mdir) > step_p * 0.65
	if plus_ok != minus_ok:
		var nudge: Vector2 = perp * (1.0 if plus_ok else -1.0) * minf(dist * 0.85, 2.2)
		return ctx.call("collide", from_p + nudge, rad, cross_pit, cross_water) as Vector2
	return res
