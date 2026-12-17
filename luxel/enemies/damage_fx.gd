class_name LxDamageFx
extends RefCounted
## Death's Door-inspired progressive enemy wear, strained shield fissures,
## and non-blocking boss arena awakening entrance beats (strictly 20 Last Light colours).


static func _flash_reduced() -> bool:
	return Lx.save != null and bool(Lx.save.settings.get("flash_reduction", false))


static func draw_phase_sigil(enemy: LxEnemyBrain, off: Vector2) -> void:
	if enemy == null or not enemy.is_boss or enemy.phase < 2:
		return
	if enemy.has_meta(&"no_phase_sigil"): # a boss whose damage states carry the phase (the Valet, the Chandelier)
		return
	var pal: Dictionary = LxEnemyBrain.PAL
	var r: float = enemy.body_radius
	var ph: int = enemy.phase
	var t: float = enemy.anim_t
	var fred: bool = _flash_reduced()
	var rx: float = r + 6.5
	var ry: float = rx * 0.48
	var base_y: float = r * 0.45
	var isl: int = Lx.state.island_id if Lx.state != null else 1
	var ring_col: Color = (pal["sky"] if ph >= 4 else (pal["coral"] if ph >= 3 else LxBiomePalette.col(isl, "hi"))) as Color
	var hi_col: Color = (pal["cream"] if ph >= 4 else (pal["gold"] if ph >= 3 else LxBiomePalette.col(isl, "glow"))) as Color
	var spin: float = t * (0.45 if fred else (0.75 + float(ph) * 0.25))
	# Pixel-snapped gothic ground rune dashes beneath the boss's feet
	var segs: int = 8 if ph == 2 else (10 if ph == 3 else 12)
	for si: int in range(segs):
		var a0: float = spin + float(si) * (TAU / float(segs))
		var p0: Vector2 = (off + Vector2(cos(a0) * rx, base_y + sin(a0) * ry)).round()
		var col_s: Color = hi_col if (ph >= 3 and si % 3 == 0) else ring_col
		enemy.draw_rect(Rect2(p0, Vector2(2.0 if si % 2 == 0 else 1.0, 1.0)), col_s)
	# Inner cardinal spokes for Phase 3 & 4 bosses
	if ph >= 3:
		for ci: int in range(4):
			var ca: float = -spin * 0.7 + float(ci) * (PI * 0.5)
			var cp: Vector2 = (off + Vector2(cos(ca) * (rx + 2.5), base_y + sin(ca) * (ry + 1.5))).round()
			enemy.draw_rect(Rect2(cp, Vector2(2.0, 2.0)), hi_col)
	# Orbiting phase motes
	var pn: int = mini(ph * 2, 8)
	var orb_spd: float = (1.1 if fred else (1.8 + float(ph) * 0.55))
	for pi: int in range(pn):
		var pa: float = t * orb_spd + float(pi) * (TAU / float(pn))
		var mp: Vector2 = (off + Vector2(cos(pa) * (r + 5.0), base_y + sin(pa) * (r * 0.48 + 2.0))).round()
		enemy.draw_rect(Rect2(mp, Vector2(2.0, 1.0)), hi_col if (pi % 2 == 0) else (pal["gold"] as Color))


static func draw_wear(enemy: LxEnemyBrain, off: Vector2) -> void:
	if enemy == null or enemy.state == LxEnemyBrain.State.DEAD:
		return
	var pal: Dictionary = LxEnemyBrain.PAL
	var r: float = enemy.body_radius
	var t: float = enemy.anim_t
	var fred: bool = _flash_reduced()

	# 1. Boss Awakening Entrance Ring (0.55 s non-blocking gothic aura pulse)
	if enemy.awaken_t > 0.0:
		var prog: float = 1.0 - clampf(enemy.awaken_t / 0.55, 0.0, 1.0)
		var ease_p: float = 1.0 - pow(1.0 - prog, 2.0)
		var outer_r: float = roundf(lerpf(r + 3.0, r + 34.0, ease_p))
		var inner_r: float = roundf(lerpf(r + 1.0, r + 20.0, ease_p))
		var a_out: float = (1.0 - prog) * (0.55 if fred else 0.90)
		var isl_a: int = Lx.state.island_id if Lx.state != null else 1
		var c_off: Vector2 = off.round()
		enemy.draw_arc(c_off, outer_r, 0.0, TAU, 24, Color(pal["void"] as Color, a_out * 0.85), 4.0)
		enemy.draw_arc(c_off, outer_r, 0.0, TAU, 24, Color(LxBiomePalette.col(isl_a, "glow"), a_out), 2.0)
		enemy.draw_arc(c_off, inner_r, 0.0, TAU, 18, Color(pal["cream"] as Color, a_out * 0.85), 1.0)
		for ci: int in range(4):
			var ang: float = float(ci) * (PI * 0.5) + prog * (0.20 if fred else 0.45)
			var p0: Vector2 = (c_off + Vector2.from_angle(ang) * (r + 4.0 + ease_p * 10.0)).round()
			var p1: Vector2 = (c_off + Vector2.from_angle(ang) * (r + 8.0 + ease_p * 16.0)).round()
			enemy.draw_line(p0, p1, Color(pal["void"] as Color, a_out * 0.8), 3.0)
			enemy.draw_line(p0, p1, Color(LxBiomePalette.col(isl_a, "hi"), a_out), 1.0)
			if enemy.is_boss and enemy.phase >= 2:
				var da: float = float(ci) * (PI * 0.5) + PI * 0.25 - prog * (0.15 if fred else 0.35)
				var q0: Vector2 = (c_off + Vector2.from_angle(da) * (r + 6.0 + ease_p * 14.0)).round()
				var q1: Vector2 = (c_off + Vector2.from_angle(da) * (r + 12.0 + ease_p * 22.0)).round()
				enemy.draw_line(q0, q1, Color(pal["void"] as Color, a_out * 0.75), 3.0)
				enemy.draw_line(q0, q1, Color(pal["gold"] as Color, a_out * 0.90), 1.0)

	if enemy.max_hp <= 0.01 or enemy.hp <= 0.0:
		return
	if enemy.alert_t > 0.0:
		_draw_alert_ring(enemy, off, r, fred)
	_draw_biome_aura(enemy, off, r, t, fred)
	if enemy.state == LxEnemyBrain.State.STAGGER:
		_draw_stagger_halo(enemy, off, r, t, fred)
	var hp_ratio: float = clampf(enemy.hp / enemy.max_hp, 0.0, 1.0)
	if LxHitReact.damage_mode(enemy) != 0: hp_ratio = 1.0 # its own damage art, or none by design (LxHitReact)

	# 2. Wear (D4_W2: quiet, static): a hairline fracture at <= 65% HP on bosses and heavy foes, a second one at
	# <= 35%. No drifting sparks, blinking embers or orbiting arcs: the wear reads on the body, it doesn't sparkle.
	if hp_ratio <= 0.65 and (enemy.is_boss or enemy.max_hp >= 5.0):
		var c1: Vector2 = (off + Vector2(-r * 0.35, -r * 0.25)).round()
		enemy.draw_line(c1, c1 + Vector2(2.0, 3.0), pal["void"] as Color, 1.0)
		enemy.draw_rect(Rect2(c1 + Vector2(1.0, 1.0), Vector2.ONE), pal["apricot"] as Color)
	if hp_ratio <= 0.35:
		var c2: Vector2 = (off + Vector2(r * 0.25, -r * 0.10)).round()
		enemy.draw_line(c2, c2 + Vector2(-3.0, 2.0), pal["night"] as Color, 1.0)
		enemy.draw_rect(Rect2(c2 + Vector2(-1.0, 1.0), Vector2.ONE), pal["coral"] as Color)


static func draw_shield_arc(enemy: LxEnemyBrain, off: Vector2, base_col: Color) -> void:
	if enemy == null:
		return
	var pal: Dictionary = LxEnemyBrain.PAL
	var r: float = enemy.body_radius
	var rad: float = r + 3.0
	var sh_v: Variant = enemy.get("shield_hp")
	var sm_v: Variant = enemy.get("shield_max")
	var sfrac: float = 1.0
	if (sh_v is float or sh_v is int) and (sm_v is float or sm_v is int) and float(sm_v) > 0.01:
		sfrac = clampf(float(sh_v) / float(sm_v), 0.0, 1.0)

	var fred: bool = _flash_reduced()
	var col: Color = base_col
	if enemy.clank_t > 0.0:
		col = pal["cream"] as Color
	elif sfrac <= 0.45:
		col = pal["apricot"] as Color # worn: a steady warm edge, no blink (D3_CLEAN)
	# the guard's edge: a thin 1 px arc on its face (the sprite carries the shield itself)
	LxTellFx.arc(enemy, off.round(), rad, enemy.facing - 1.05, enemy.facing + 1.05, col, 0.85 if not fred else 0.75, 1.0)

	# Visible hairline fractures across the shield as it wears down
	var isl_sh: int = Lx.state.island_id if Lx.state != null else 1
	if sfrac <= 0.65:
		var a0: float = enemy.facing - 0.25
		var p_in: Vector2 = (off + Vector2.from_angle(a0) * (rad - 1.5)).round()
		var p_out: Vector2 = (off + Vector2.from_angle(a0) * (rad + 2.0)).round()
		enemy.draw_line(p_in, p_out, pal["night"] as Color, 1.0)
		enemy.draw_rect(Rect2(p_out, Vector2.ONE), LxBiomePalette.col(isl_sh, "glow"))
	if sfrac <= 0.45:
		var a1: float = enemy.facing + 0.42
		var q_in: Vector2 = (off + Vector2.from_angle(a1) * (rad - 1.5)).round()
		var q_out: Vector2 = (off + Vector2.from_angle(a1) * (rad + 2.5)).round()
		enemy.draw_line(q_in, q_out, pal["void"] as Color, 1.0)
		enemy.draw_rect(Rect2(q_out, Vector2.ONE), pal["cream"] as Color)


static func trigger_boss_awaken(boss: LxEnemyBrain) -> void:
	if boss == null or not is_instance_valid(boss) or not boss.is_alive():
		return
	if boss.has_meta("_lx_awakened"):
		return
	if boss.get("yard_guard") == true: # the Curfew Keeper stages its own silent wake
		return
	boss.set_meta("_lx_awakened", true)
	boss.awaken_t = 0.55
	if Lx.camera != null and is_instance_valid(Lx.camera):
		if Lx.camera.has_method("trigger_focus_nudge"):
			Lx.camera.call("trigger_focus_nudge", boss.pos, 0.55)
		Lx.camera.add_shake(0.20)
	if Lx.world != null and is_instance_valid(Lx.world):
		var amb: Variant = Lx.world.get("_ambient_life")
		if amb is Object and is_instance_valid(amb) and (amb as Object).has_method("_gust_particles"):
			(amb as Object).call("_gust_particles", boss.pos, 96.0, 95.0)
	if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
		LxDarknessLayer.active_instance.add_burst_light(boss.pos, 72.0, 1.35 * (0.62 if _flash_reduced() else 1.0), 0.55)
		LxDarknessLayer.active_instance.trigger_focus_flash(0.45)
	if Lx.events != null:
		Lx.events.sfx_requested.emit("boss_awaken", boss.pos, true)


static func trigger_boss_phase_reset(boss: LxEnemyBrain, next_phase: int) -> void:
	if boss == null or not is_instance_valid(boss):
		return
	var fred: bool = LxHudFx.flash_reduced()
	boss.awaken_t = maxf(boss.awaken_t, 0.55)
	if Lx.events != null:
		Lx.events.sfx_requested.emit("phase_shift_crown", boss.pos, true)
	var hs: float = 0.14 if (boss.kind == "the_hush" and next_phase >= 3) else 0.11
	if Lx.hitstop != null and is_instance_valid(Lx.hitstop):
		Lx.hitstop.trigger(hs)
		Lx.hitstop.trigger_slowmo(0.42, 0.24)
	if Lx.camera != null and is_instance_valid(Lx.camera):
		Lx.camera.add_kick(Vector2.UP, 2.8)
		Lx.camera.trigger_focus_nudge(boss.pos, 0.45)
	if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
		LxDarknessLayer.active_instance.trigger_focus_flash(0.55)
		LxDarknessLayer.active_instance.add_burst_light(boss.pos, 112.0, 1.45 * (0.62 if fred else 1.0), 0.45)
	var isl: int = boss.island_id if boss.island_id > 0 else (Lx.state.island_id if Lx.state != null else 1)
	var ring_col: Color = LxBiomePalette.col(isl, "glow")
	var spark_col: Color = LxBiomePalette.col(isl, "hi")
	var cream_col: Color = LxPalette.PAL["cream"] as Color
	if Lx.player != null and is_instance_valid(Lx.player):
		if Lx.player.has_method("spawn_ring"):
			Lx.player.call("spawn_ring", boss.pos, boss.body_radius + 4.0, 68.0, 0.36, ring_col, 2.0)
			Lx.player.call("spawn_ring", boss.pos, boss.body_radius + 2.0, 44.0, 0.26, cream_col, 1.2)
		if Lx.player.has_method("spawn_sparks"):
			for di: int in range(4):
				var sdir: Vector2 = Vector2.from_angle(float(di) * (PI * 0.5) + PI * 0.25)
				Lx.player.call("spawn_sparks", boss.pos, sdir, 3, spark_col if di % 2 == 0 else cream_col, 42.0, 108.0, 0.34)
	elif Lx.world != null and is_instance_valid(Lx.world):
		var amb: Variant = Lx.world.get("_ambient_life")
		if amb is Object and is_instance_valid(amb):
			if (amb as Object).has_method("_spawn_ring"):
				(amb as Object).call("_spawn_ring", boss.pos, boss.body_radius + 4.0, 68.0, 0.36, LxBiomePalette.key(isl, "glow"), "cream", false)
			if (amb as Object).has_method("_spawn_sparks"):
				(amb as Object).call("_spawn_sparks", boss.pos, 12, 0, 42.0, 108.0, 0.26, 0.42)
	if Lx.player is Node2D and is_instance_valid(Lx.player) and Lx.player.has_method("apply_recoil"):
		var diff: Vector2 = (Lx.player as Node2D).global_position - boss.pos
		var dist: float = diff.length()
		if dist < 72.0:
			var push_dir: Vector2 = diff.normalized() if dist > 0.01 else Vector2.DOWN
			var push_mag: float = lerpf(185.0, 80.0, clampf(dist / 72.0, 0.0, 1.0))
			Lx.player.call("apply_recoil", push_dir * push_mag)


static func spawn_boss_defeat_burst(boss: LxEnemyBrain) -> void:
	if boss == null or not is_instance_valid(boss):
		return
	var isl: int = boss.island_id if boss.island_id > 0 else (Lx.state.island_id if Lx.state != null else 1)
	if LxBossDeathBeat.start(boss): # D11 HITLAND: the blow holds and the body falls first; the burst goes off at the fall
		if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
			LxDarknessLayer.active_instance.add_burst_light(boss.pos, 72.0, 0.9 * (0.62 if LxHudFx.flash_reduced() else 1.0), 0.45) # lights the held body
		return
	defeat_burst_at(boss.pos, isl, true)


## The defeat burst at `at` (rings, sparks, the floor star, a flash of light); `hold` adds its 0.14 s hit-stop.
static func defeat_burst_at(at: Vector2, isl: int, hold: bool) -> void:
	var fred: bool = LxHudFx.flash_reduced()
	if hold and Lx.hitstop != null and is_instance_valid(Lx.hitstop):
		Lx.hitstop.trigger(0.14)
	if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("trigger_focus_nudge"):
		Lx.camera.call("trigger_focus_nudge", at, 0.85)
	if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
		LxDarknessLayer.active_instance.trigger_focus_flash(0.75)
		LxDarknessLayer.active_instance.add_burst_light(at, 136.0, 1.65 * (0.62 if fred else 1.0), 0.65)
	var cream_col: Color = LxPalette.PAL["cream"] as Color
	var gold_col: Color = LxPalette.PAL["gold"] as Color
	var bio_col: Color = LxBiomePalette.col(isl, "glow")
	var bio_hi: Color = LxBiomePalette.col(isl, "hi")
	if Lx.player != null and is_instance_valid(Lx.player):
		if Lx.player.has_method("spawn_ring"):
			Lx.player.call("spawn_ring", at, 4.0, 42.0, 0.32, cream_col, 2.2)
			Lx.player.call("spawn_ring", at, 8.0, 66.0, 0.46, gold_col, 2.0)
			Lx.player.call("spawn_ring", at, 12.0, 92.0, 0.58, bio_col, 1.8)
		if Lx.player.has_method("spawn_sparks"):
			for si: int in range(5):
				var sdir: Vector2 = Vector2.from_angle(float(si) * (TAU / 5.0))
				var scol: Color = cream_col if si % 3 == 0 else (gold_col if si % 3 == 1 else bio_hi)
				Lx.player.call("spawn_sparks", at, sdir, 4, scol, 36.0, 128.0, 0.55)
	elif Lx.world != null and is_instance_valid(Lx.world):
		var amb: Variant = Lx.world.get("_ambient_life")
		if amb is Object and is_instance_valid(amb):
			if (amb as Object).has_method("_spawn_ring"):
				(amb as Object).call("_spawn_ring", at, 4.0, 42.0, 0.32, "cream", "gold", false)
				(amb as Object).call("_spawn_ring", at, 8.0, 66.0, 0.46, "gold", LxBiomePalette.key(isl, "glow"), false)
				(amb as Object).call("_spawn_ring", at, 12.0, 92.0, 0.58, LxBiomePalette.key(isl, "glow"), LxBiomePalette.key(isl, "hi"), true)
			if (amb as Object).has_method("_spawn_sparks"):
				(amb as Object).call("_spawn_sparks", at, 20, 0, 36.0, 128.0, 0.38, 0.60)
	if LxGroundDecals.active_instance != null and is_instance_valid(LxGroundDecals.active_instance):
		LxGroundDecals.active_instance.add_kill_mark(LxGroundDecals.Kind.PRISM_STAR, at, 24.0, true) # 2026-12-17: no defeat star left on the floor


## D4B E5: the kill pop's parts, drawn by LxWickJuice (Wick's kill payoff; bosses keep spawn_boss_defeat_burst).
## A 0.05 s cream core (within the 0.06 s flash rule), one thin gold ring, spokes flying out where the shards go;
## `grow` 0..4 = the kill streak (ring +2 px, one spoke more per step). An opened kill gets a cream inner ring.
static func kill_burst_parts(c: Vector2, grow: float, opened: bool, fred: bool) -> Array[Dictionary]:
	var gold: Color = LxPalette.PAL["gold"] as Color
	var cream: Color = LxPalette.PAL["cream"] as Color
	var apricot: Color = LxPalette.PAL["apricot"] as Color
	var out: Array[Dictionary] = []
	out.append({"k": "core", "p": c, "t": 0.0, "life": 0.04 if fred else 0.05, "d": Vector2.ZERO, "s": 3.0, "c": cream})
	out.append({"k": "ring", "p": c, "t": 0.0, "life": 0.2, "d": Vector2.UP, "s": 11.0 + grow * 2.0, "c": gold})
	if opened: out.append({"k": "ring", "p": c, "t": 0.0, "life": 0.14, "d": Vector2.UP, "s": 7.0, "c": cream})
	var n: int = 6 + int(grow)
	var rot: float = randf() * TAU
	for i: int in n:
		var a: float = rot + TAU * float(i) / float(n) + randf_range(-0.15, 0.15)
		out.append({"k": "spoke", "p": c, "t": 0.0, "life": randf_range(0.16, 0.22), "d": Vector2.from_angle(a),
			"s": randf_range(12.0, 16.0) + grow, "c": cream if i % 3 == 0 else (gold if i % 3 == 1 else apricot)})
	return out


static func trigger_boss_phase_burst(boss_id: String, at_pos: Vector2) -> void:
	gust_arena(at_pos, 118.0, 125.0)
	if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
		LxDarknessLayer.active_instance.add_burst_light(at_pos, 96.0, 0.85 if _flash_reduced() else 1.38, 0.46)
	if Lx.world == null or not is_instance_valid(Lx.world) or not Lx.world.has_method("get_enemies"):
		return
	var enemies: Variant = Lx.world.call("get_enemies")
	if not (enemies is Array):
		return
	for e: Variant in (enemies as Array):
		if e is LxEnemyBrain and is_instance_valid(e):
			var b: LxEnemyBrain = e as LxEnemyBrain
			if b.is_alive() and (b.boss_id == boss_id or b.kind == boss_id or b.is_boss):
				b.awaken_t = 0.55
				break


static func gust_arena(at_pos: Vector2, radius: float, strength: float) -> void:
	if Lx.world != null and is_instance_valid(Lx.world):
		var amb: Variant = Lx.world.get("_ambient_life")
		if amb is Object and is_instance_valid(amb) and (amb as Object).has_method("_gust_particles"):
			(amb as Object).call("_gust_particles", at_pos, radius, strength)


static func boss_impact(at_pos: Vector2, shake: float, gust_r: float, gust_s: float, light_r: float = 0.0, light_i: float = 1.38, light_dur: float = 0.38, ripple_col: String = "") -> void:
	if Lx.events != null and shake > 0.0:
		Lx.events.shake_requested.emit(shake)
	if gust_r > 0.0:
		gust_arena(at_pos, gust_r, gust_s)
	if light_r > 0.0 and LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
		var eff_i: float = light_i * (0.62 if _flash_reduced() else 1.0)
		LxDarknessLayer.active_instance.add_burst_light(at_pos, light_r, eff_i, light_dur)
	if not ripple_col.is_empty() and Lx.world != null and is_instance_valid(Lx.world):
		var wfx: Variant = Lx.world.get("_water_fx")
		if wfx is Object and is_instance_valid(wfx) and (wfx as Object).has_method("spawn_ripple"):
			(wfx as Object).call("spawn_ripple", at_pos, ripple_col)
	if shake >= 0.16 and LxGroundDecals.active_instance != null and is_instance_valid(LxGroundDecals.active_instance):
		var isl_b: int = Lx.state.island_id if Lx.state != null else 1
		if isl_b in [2, 5, 7]:
			LxGroundDecals.active_instance.add_kill_mark(LxGroundDecals.Kind.PRISM_STAR, at_pos, 15.0, true)
		elif isl_b == 3:
			LxGroundDecals.active_instance.add_kill_mark(LxGroundDecals.Kind.BLOSSOM, at_pos, 15.0, true)
		elif isl_b == 6:
			LxGroundDecals.active_instance.add_kill_mark(LxGroundDecals.Kind.CRATER, at_pos, 14.0, true)
			LxGroundDecals.active_instance.add_kill_mark(LxGroundDecals.Kind.SCORCH, at_pos, 16.0, true)
		else:
			LxGroundDecals.active_instance.add_kill_mark(LxGroundDecals.Kind.CRATER, at_pos, 14.0, true)


static func draw_armour_plates(enemy: LxEnemyBrain, off: Vector2, ar: float, width: float, armour_hp: float, armour_max: float) -> void:
	if enemy == null:
		return
	var pal: Dictionary = LxEnemyBrain.PAL
	var frac: float = clampf(armour_hp / maxf(armour_max, 0.01), 0.0, 1.0)
	var fred: bool = _flash_reduced()
	var plate_col: Color = pal["mauve"] as Color
	if enemy.clank_t > 0.0:
		plate_col = pal["cream"] as Color
	elif frac <= 0.45:
		if fred:
			plate_col = pal["apricot"] as Color
		else:
			plate_col = (pal["coral"] if int(enemy.anim_t * 10.0) % 2 == 0 else pal["apricot"]) as Color
	for i: int in range(4):
		var a: float = PI * 0.25 + float(i) * (PI * 0.5)
		enemy.draw_arc(off, ar, a - 0.38, a + 0.38, 4, plate_col, width)
		if frac <= 0.65:
			var p_in: Vector2 = (off + Vector2.from_angle(a) * (ar - 1.5)).round()
			var p_out: Vector2 = (off + Vector2.from_angle(a) * (ar + 1.8)).round()
			enemy.draw_line(p_in, p_out, pal["night"] as Color, 1.0)
			enemy.draw_rect(Rect2(p_out, Vector2.ONE), (pal["coral"] if frac <= 0.45 else pal["gold"]) as Color)
		if frac <= 0.45 and (i % 2 == 0):
			var sa: float = a + 0.22
			var sp: Vector2 = (off + Vector2.from_angle(sa) * (ar + 2.2)).round()
			enemy.draw_rect(Rect2(sp, Vector2.ONE), pal["cream"] as Color)


static func _draw_alert_ring(enemy: LxEnemyBrain, off: Vector2, r: float, fred: bool) -> void:
	var u: float = clampf(1.0 - (enemy.alert_t / 0.55), 0.0, 1.0)
	if u >= 0.98:
		return
	var isl: int = Lx.state.island_id if Lx.state != null else 1
	var ac: Color = LxBiomePalette.col(isl, "glow")
	var top: Vector2 = (off + Vector2(0.0, -r - 11.0)).round()
	var rad: float = roundf(lerpf(3.0, 11.0, u))
	var alpha: float = (1.0 - u) * (0.42 if fred else 0.72)
	enemy.draw_arc(top, rad, 0.0, TAU, 14, Color(ac, alpha), 1.0)


static func _draw_biome_aura(enemy: LxEnemyBrain, off: Vector2, r: float, t: float, fred: bool) -> void:
	var isl: int = Lx.state.island_id if Lx.state != null else 1
	var pal: Dictionary = LxEnemyBrain.PAL
	var ph: float = float(enemy.get_instance_id() & 63) * 0.17
	var u: float = fposmod(t * (0.45 if fred else 0.72) + ph, 1.0)
	match isl:
		2: # Tidewater sea-mist droplet near feet
			if u < 0.65:
				var px: float = roundf(off.x + sin(t * 2.1 + ph) * (r + 1.0))
				enemy.draw_rect(Rect2(px, roundf(off.y + r * 0.45 - u * 4.0), 1.0, 1.0), Color(pal["ice"] as Color, (1.0 - u / 0.65) * 0.62))
		3: # Thornwood emerald spore drifting upward
			var sx: float = roundf(off.x + sin(t * 2.4 + ph) * (r * 0.85))
			var sy: float = roundf(off.y - r * 0.2 - u * 9.0)
			enemy.draw_rect(Rect2(sx, sy, 1.0, 1.0), Color((pal["lime"] if u < 0.5 else pal["jade"]) as Color, sin(u * PI) * 0.75))
		4: # Mirefen rose-ice dew mote
			var mx: float = roundf(off.x + cos(t * 2.0 + ph) * (r + 1.5))
			var my: float = roundf(off.y - r * 0.1 - u * 7.0)
			enemy.draw_rect(Rect2(mx, my, 1.0, 1.0), Color((pal["rose"] if u < 0.5 else pal["ice"]) as Color, sin(u * PI) * 0.68))
		5: # Starfall tiny orbiting gold-sky starlight spark
			var ang: float = t * (1.2 if fred else 2.2) + ph
			var gx: float = roundf(off.x + cos(ang) * (r + 2.5))
			var gy: float = roundf(off.y - r * 0.35 + sin(ang) * 3.0)
			enemy.draw_rect(Rect2(gx, gy, 1.0, 1.0), Color((pal["gold"] if sin(ang) >= 0.0 else pal["sky"]) as Color, 0.72))
		6: # Ashen Kiln rising forge cinder
			var kx: float = roundf(off.x + sin(t * 3.0 + ph) * (r * 0.75))
			var ky: float = roundf(off.y - u * 11.0)
			enemy.draw_rect(Rect2(kx, ky, 1.0, 1.0), Color((pal["gold"] if u < 0.35 else pal["coral"]) as Color, (1.0 - u) * 0.80))
		7: # Moon Shoals crisp silver reflection bar beneath feet
			var rw: float = roundf(maxf(4.0, r * 1.1))
			enemy.draw_rect(Rect2(roundf(off.x - rw * 0.5), roundf(off.y + r * 0.75 + 2.0), rw, 1.0), Color(pal["ice"] as Color, 0.38))
		8: # Long Night dark plum/rose eclipse mote
			var ex: float = roundf(off.x + cos(t * 1.8 + ph) * (r + 2.0))
			var ey: float = roundf(off.y - r * 0.25 + sin(t * 2.4 + ph) * 3.5)
			enemy.draw_rect(Rect2(ex, ey, 1.0, 1.0), Color((pal["rose"] if u < 0.45 else pal["plum"]) as Color, 0.75))
		_:
			var bx: float = roundf(off.x + sin(t * 1.8 + ph) * (r + 1.5))
			var by: float = roundf(off.y - r * 0.2 - u * 8.0)
			var b1_col: Color = (pal["gold"] if (enemy.is_boss or enemy.max_hp >= 5.0) else pal["apricot"]) as Color
			enemy.draw_rect(Rect2(bx, by, 1.0, 1.0), Color(b1_col, sin(u * PI) * (0.60 if (enemy.is_boss or enemy.max_hp >= 5.0) else 0.42)))


static func _draw_stagger_halo(enemy: LxEnemyBrain, off: Vector2, r: float, t: float, fred: bool) -> void:
	var pal: Dictionary = LxEnemyBrain.PAL
	var isl: int = Lx.state.island_id if Lx.state != null else 1
	var bio_g: Color = LxBiomePalette.col(isl, "glow")
	var rx: float = r + 4.5
	var ry: float = rx * 0.48
	var by: float = r * 0.48
	var spin: float = t * (1.2 if fred else 3.4)
	for k: int in range(6):
		var a: float = spin + float(k) * (TAU / 6.0)
		var pt: Vector2 = (off + Vector2(cos(a) * rx, by + sin(a) * ry)).round()
		var col: Color = (pal["cream"] if (k % 3 == 0 and (fred or int(t * 8.0) % 2 == 0)) else (bio_g if k % 2 == 0 else (pal["gold"] as Color))) as Color
		enemy.draw_rect(Rect2(pt, Vector2(2.0, 1.0)), col)
	var top: Vector2 = (off + Vector2(0.0, -r - 8.0)).round()
	enemy.draw_rect(Rect2(top + Vector2(-3.0, -1.0), Vector2(7.0, 3.0)), pal["void"] as Color)
	enemy.draw_rect(Rect2(top + Vector2(-1.0, -3.0), Vector2(3.0, 7.0)), pal["void"] as Color)
	enemy.draw_rect(Rect2(top + Vector2(-2.0, 0.0), Vector2(5.0, 1.0)), bio_g)
	enemy.draw_rect(Rect2(top + Vector2(0.0, -2.0), Vector2(1.0, 5.0)), bio_g)
	enemy.draw_rect(Rect2(top, Vector2.ONE), pal["cream"] as Color)
