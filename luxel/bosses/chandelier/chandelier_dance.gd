extends RefCounted
## D4J: the Chandelier's dance, by how free she is (dance level = guy chains lost, 4 - chains left; a right verdict's
## cut chain starts her at 1). Every chain she loses frees her into a wilder figure:
##   0 Minuet     swing, wax, plunge (as before)
##   1 Waltz      + promenade (she circles the rose; the swept band is warned, it strikes as she passes); her wax
##                now leaves pools
##   2 Galop      the swing comes back on the same line (galop: two lanes warned at once) + crystal drops shaken from
##                her crown + the lean (the floor tilts with her swing; chandelier_floor.gd); pools rise as waltzers
##   3 Pirouette  + pirouette (a spin ring round her and three candle rings round Wick, in a beat)
##   4 Last Dance on the king chain alone: figure of eight (an X of lanes through the rose), lean, wax, plunge
## Big moves (Ordeal.BIG_MOVES) can tear a braked, cracked-through chain (chandelier_ordeal.gd). Static, on the brain.

const SWING_TELL: float = 0.75

static func register(b: LxChandelierBoss) -> void:
	b.register_attack("swing", {"weight": 1.3, "tell": SWING_TELL, "commit": 0.22, "recover": 1.10, "cooldown": 1.6, "damage": 1.0,
		"on_tell_start": func(_bb: LxBossBase, tgt: Vector2) -> void: _tell_swing(b, tgt, false),
		"on_commit": func(_bb: LxBossBase, _tgt: Vector2, _dt: float, el: float) -> void:
			b.pos = b._sweep_a.lerp(b._sweep_b, clampf(el / 0.22, 0.0, 1.0)); b.position = b.pos.round(),
	})
	b.register_attack("galop", {"weight": 1.3, "tell": SWING_TELL, "commit": 0.62, "recover": 1.05, "cooldown": 1.8, "damage": 1.0,
		"on_tell_start": func(_bb: LxBossBase, tgt: Vector2) -> void: _tell_swing(b, tgt, true),
		"on_commit": func(_bb: LxBossBase, _tgt: Vector2, _dt: float, el: float) -> void:
			var k: float = clampf(el / 0.22, 0.0, 1.0) if el < 0.40 else 1.0 - clampf((el - 0.40) / 0.22, 0.0, 1.0)
			b.pos = b._sweep_a.lerp(b._sweep_b, k); b.position = b.pos.round(),
	})
	b.register_attack("wax", {"weight": 1.0, "tell": 0.85, "commit": 0.20, "recover": 0.90, "cooldown": 2.0, "damage": 1.0,
		"on_tell_start": func(_bb: LxBossBase, tgt: Vector2) -> void: _tell_wax(b, tgt),
		"on_commit_start": func(_bb: LxBossBase, _tgt: Vector2) -> void: b.stage.play_sfx("chandelier_wax_splash", b.pos),
	})
	b.register_attack("plunge", {"weight": 0.9, "tell": 1.00, "commit": 0.25, "recover": 1.30, "cooldown": 3.0, "damage": 2.0,
		"on_tell_start": func(_bb: LxBossBase, tgt: Vector2) -> void:
			b._plunge_c = b.clamp_to_arena(b._clamp_swing(tgt))
			b.ground.warn_ring(b._plunge_c, 30.0, b._base_tell(), 2.0, "coral", "gold")
			b.stage.play_sfx("bell_slam_windup", b.pos),
		"on_tell": func(_bb: LxBossBase, _tgt: Vector2, dt: float, _p: float) -> void:
			if dt > 0.0: b.pos = b.pos.move_toward(b._plunge_c, 160.0 * dt); b.position = b.pos.round(),
		"on_commit_start": func(_bb: LxBossBase, _tgt: Vector2) -> void:
			b.pos = b._plunge_c; b.position = b.pos.round(); b.drop_y = 10.0
			b.stage.shake(0.30); b.stage.play_sfx("bell_slam", b.pos),
		"on_recover": func(_bb: LxBossBase, dt: float) -> void: b.drop_y = move_toward(b.drop_y, 0.0, 14.0 * dt),
	})
	b.register_attack("spin", {"weight": 1.0, "tell": 0.85, "commit": 0.45, "recover": 1.40, "cooldown": 0.6, "damage": 1.0,
		"on_tell_start": func(_bb: LxBossBase, _tgt: Vector2) -> void:
			b.ground.warn_ring(b.pos, 44.0, 0.85, 1.0, "coral", "gold")
			b.stage.play_sfx("bell_slam_windup", b.pos),
		"on_commit": func(_bb: LxBossBase, _tgt: Vector2, dt: float, _el: float) -> void: b.facing = wrapf(b.facing + 9.0 * dt, -PI, PI),
	})
	b.register_attack("promenade", {"weight": 1.1, "tell": 0.90, "commit": 0.55, "recover": 1.10, "cooldown": 3.2, "damage": 1.0,
		"on_tell_start": func(_bb: LxBossBase, tgt: Vector2) -> void: _tell_promenade(b, tgt),
		"on_commit": func(_bb: LxBossBase, _tgt: Vector2, _dt: float, el: float) -> void:
			var k: float = clampf(el / 0.55, 0.0, 1.0)
			var a: float = lerpf(b._arc_a0, b._arc_a1, k)
			b.pos = b.rose + Vector2.from_angle(a) * b._arc_r; b.position = b.pos.round()
			b.facing = a + (PI * 0.5 if b._arc_a1 > b._arc_a0 else -PI * 0.5),
	})
	b.register_attack("drops", {"weight": 0.7, "tell": 0.90, "commit": 0.20, "recover": 0.90, "cooldown": 4.5, "damage": 1.0,
		"on_tell_start": func(_bb: LxBossBase, tgt: Vector2) -> void: _tell_drops(b, tgt),
	})
	b.register_attack("lean", {"weight": 0.9, "tell": 1.00, "commit": 2.40, "recover": 0.90, "cooldown": 8.0, "damage": 1.0,
		"on_tell_start": func(_bb: LxBossBase, tgt: Vector2) -> void:
			var dir: float = -signf(tgt.x - b.rose.x) if absf(tgt.x - b.rose.x) > 8.0 else (1.0 if int(b.anim_t) % 2 == 0 else -1.0)
			b._lean_side = dir
			b.floor_fx.start_lean(b, dir, b._base_tell() * b.get_tell_scale(), 2.40),
		"on_tell": func(_bb: LxBossBase, _tgt: Vector2, dt: float, _p: float) -> void:
			if dt > 0.0:
				var want: Vector2 = b._clamp_swing(b.rose + Vector2(b._lean_side * b.swing_radius(), -10.0))
				b.pos = b.pos.move_toward(want, 90.0 * dt); b.position = b.pos.round(),
		"on_recover": func(_bb: LxBossBase, _dt: float) -> void: b.floor_fx.end_lean(),
	})
	b.register_attack("pirouette", {"weight": 1.0, "tell": 0.90, "commit": 0.60, "recover": 1.20, "cooldown": 3.6, "damage": 1.0,
		"on_tell_start": func(_bb: LxBossBase, tgt: Vector2) -> void: _tell_pirouette(b, tgt),
		"on_commit": func(_bb: LxBossBase, _tgt: Vector2, dt: float, _el: float) -> void: b.facing = wrapf(b.facing + 11.0 * dt, -PI, PI),
	})
	b.register_attack("figure8", {"weight": 1.2, "tell": 1.10, "commit": 0.70, "recover": 1.20, "cooldown": 2.6, "damage": 1.0,
		"on_tell_start": func(_bb: LxBossBase, tgt: Vector2) -> void: _tell_figure8(b, tgt),
		"on_commit": func(_bb: LxBossBase, _tgt: Vector2, _dt: float, el: float) -> void:
			var k: float = clampf(el / 0.70, 0.0, 1.0)
			var p: Vector2 = b._sweep_a.lerp(b._sweep_b, k * 2.0) if k < 0.5 else b._x2_a.lerp(b._x2_b, (k - 0.5) * 2.0)
			b.pos = p; b.position = b.pos.round(),
	})


## The moves her dance level allows while she hangs.
static func moves_for(level: int) -> PackedStringArray:
	match level:
		0: return ["swing", "wax", "plunge"]
		1: return ["swing", "wax", "plunge", "promenade"]
		2: return ["galop", "wax", "plunge", "promenade", "drops", "lean"]
		3: return ["galop", "wax", "promenade", "drops", "lean", "pirouette"]
		_: return ["figure8", "wax", "plunge", "lean"]


static func pick(b: LxChandelierBoss) -> String:
	if b.grounded:
		return "wax" if (b.last_attack_id == "spin" and float(b._attack_cds.get("wax", 0.0)) <= 0.0) else "spin"
	var lv: int = b.dance_level()
	var allowed: PackedStringArray = moves_for(lv)
	# she answers the Dusk brake at once with a big move (it is what tears the chain)
	if b.ordeal.force_big and not b.ordeal.tearable(b).is_empty():
		for id: String in ["promenade", "galop", "swing", "pirouette", "plunge"]:
			if allowed.has(id) and float(b._attack_cds.get(id, 0.0)) <= 0.0: return id
		for id: String in ["promenade", "galop", "swing", "pirouette"]:
			if allowed.has(id): return id
	var to_w: float = b._get_wick_pos().distance_to(b.rose)
	var r: float = b.swing_radius()
	var cands: Array[String] = []
	for id: String in allowed:
		if float(b._attack_cds.get(id, 0.0)) > 0.0: continue
		if id == "plunge" and to_w > r + 12.0: continue
		if (id == "swing" or id == "galop") and to_w > r + 60.0: continue
		if id == "lean" and (b.zones.busy() or b.floor_fx.lean_k > 0.0): continue
		if id == b.last_attack_id and allowed.size() > 1: continue
		cands.append(id)
	if cands.is_empty(): return "wax" if float(b._attack_cds.get("wax", 0.0)) <= 0.0 else ""
	for id: String in cands: # each move is shown once on its own before she mixes them: one read at a time
		if int(b.attack_counts.get(id, 0)) == 0: return id
	var total: float = 0.0
	for id: String in cands: total += float((b._attacks[id] as Dictionary)["weight"])
	var roll: float = b._randf_range(0.0, total)
	for id: String in cands:
		roll -= float((b._attacks[id] as Dictionary)["weight"])
		if roll <= 0.0: return id
	return cands[cands.size() - 1]


# ---- the tells ------------------------------------------------------------------------------------------------------

static func _tell_swing(b: LxChandelierBoss, tgt: Vector2, galop: bool) -> void:
	var a: Vector2 = b.pos
	var dir: Vector2 = (tgt - a).normalized() if tgt.distance_to(a) > 1.0 else Vector2.DOWN
	var reach: float = maxf(tgt.distance_to(a) + 28.0, 60.0)
	var e: Vector2 = b.clamp_to_arena(b._clamp_swing(a + dir * reach))
	b._sweep_a = a; b._sweep_b = e
	b.facing = dir.angle()
	b.ground.warn_lane(a, e, 12.0, b._base_tell(), 1.0, "coral", "gold")
	if galop: # the swing comes back on the same line 0.4 s later: warned with the first, drawn under it
		b.ground.warn_lane(e, a, 12.0, b._base_tell() + 0.40 / maxf(0.01, b.get_tell_scale()), 1.0, "coral", "gold")
	b.stage.play_sfx("harbor_creak", b.pos)


static func _tell_wax(b: LxChandelierBoss, tgt: Vector2) -> void:
	var lv: int = b.dance_level()
	var n: int = 3 if lv <= 1 else 5
	var offs: Array[Vector2] = [Vector2.ZERO, Vector2(30, -14), Vector2(-30, 14), Vector2(-14, -30), Vector2(14, 30)]
	for i: int in range(n):
		var c: Vector2 = clear_spot(b, b.clamp_to_arena(tgt + offs[i]), 13.0)
		if not c.is_finite(): continue
		var cb: Callable = func(d: Dictionary) -> void: b.floor_fx.add_pool(b, d["pos"] as Vector2)
		b.ground.warn_ring(c, 13.0, b._base_tell(), 1.0, "coral", "apricot", 0.0, cb if (lv >= 1 and i == 0) else Callable()) # one pool a pour
	b.stage.play_sfx("harbor_creak", b.pos)


static func _tell_promenade(b: LxChandelierBoss, tgt: Vector2) -> void:
	var rr: float = clampf(b.swing_radius() * 0.85, 48.0, 120.0)
	var a_start: float = (b.pos - b.rose).angle() if b.pos.distance_to(b.rose) > 4.0 else (tgt - b.rose).angle() + PI
	var a_w: float = (tgt - b.rose).angle()
	var dd: float = angle_difference(a_start, a_w)
	var sgn: float = 1.0 if dd >= 0.0 else -1.0
	var a_end: float = a_w + sgn * 0.55 # she sweeps through Wick's angle and on past it
	if absf(a_end - a_start) > 2.4: a_end = a_start + sgn * 2.4
	if absf(a_end - a_start) < 1.0: a_end = a_start + sgn * 1.2
	b._arc_r = rr; b._arc_a0 = a_start; b._arc_a1 = a_end
	b.zones.add_band(b.rose, rr - 15.0, rr + 15.0, a_start, a_end, b._base_tell() * b.get_tell_scale(), 0.55)
	b.stage.play_sfx("harbor_creak", b.pos)


static func _tell_drops(b: LxChandelierBoss, tgt: Vector2) -> void:
	var n: int = 3 if b.dance_level() <= 2 else 4
	var offs: Array[Vector2] = [Vector2.ZERO, Vector2(26, 18), Vector2(-24, 20), Vector2(4, -28)]
	for i: int in range(n):
		var c: Vector2 = clear_spot(b, b.clamp_to_arena(tgt + offs[i]), 11.0)
		if not c.is_finite(): continue
		var cb: Callable = func(d: Dictionary) -> void: b.stage.play_sfx("d4j_chand_crystal_fall", d["pos"] as Vector2)
		b.ground.warn_ring(c, 11.0, b._base_tell() + 0.12 * float(i), 1.0, "coral", "gold", 0.0, cb)
		b.zones.add_crystal(c, (b._base_tell() + 0.12 * float(i)) * b.get_tell_scale())
	b.stage.play_sfx("prop_chime", b.hook_point())


static func _tell_pirouette(b: LxChandelierBoss, tgt: Vector2) -> void:
	b.ground.warn_ring(b.pos, 40.0, b._base_tell(), 1.0, "coral", "gold")
	var offs: Array[Vector2] = [Vector2(0, -20), Vector2(18, 12), Vector2(-18, 12)]
	for i: int in range(offs.size()):
		var c: Vector2 = clear_spot(b, b.clamp_to_arena(tgt + offs[i]), 12.0) # D6: was any spot 46 px out, half inside her 40 px ring
		if not c.is_finite(): continue
		b.ground.warn_ring(c, 12.0, b._base_tell() + 0.25 * float(i + 1), 1.0, "coral", "apricot")
	b.stage.play_sfx("bell_slam_windup", b.pos)


static func _tell_figure8(b: LxChandelierBoss, tgt: Vector2) -> void:
	var r: float = b.swing_radius() * 0.95
	var d1: Vector2 = (tgt - b.rose).normalized() if tgt.distance_to(b.rose) > 4.0 else Vector2.RIGHT
	var d2: Vector2 = d1.orthogonal()
	b._sweep_a = b.clamp_to_arena(b.rose - d1 * r); b._sweep_b = b.clamp_to_arena(b.rose + d1 * r)
	b._x2_a = b.clamp_to_arena(b.rose - d2 * r); b._x2_b = b.clamp_to_arena(b.rose + d2 * r)
	b.ground.warn_lane(b._sweep_a, b._sweep_b, 12.0, b._base_tell(), 1.0, "coral", "gold")
	b.ground.warn_lane(b._x2_a, b._x2_b, 12.0, b._base_tell() + 0.35 / maxf(0.01, b.get_tell_scale()), 1.0, "coral", "gold")
	b.stage.play_sfx("harbor_creak", b.pos)


## D6 (blind round 4, 17 1:09: "overlapping circles muddy which hit landed"): a new warned ring never overlaps a live
## one (hers included): it slides out from what it touches until it stands GAP px clear (rims and spills apart); with no room it is dropped (INF).
const GAP: float = 10.0


static func clear_spot(b: LxChandelierBoss, c: Vector2, r: float) -> Vector2:
	var others: Array = []
	for d: Dictionary in b.ground._decals:
		if str(d.get("kind", "")) == "ring" and float(d["dur"]) - float(d["elapsed"]) > 0.0:
			others.append([d["pos"] as Vector2, float(d["radius"])])
	var p: Vector2 = c
	for it: int in range(8):
		var moved: bool = false
		for o: Array in others:
			var oc: Vector2 = o[0] as Vector2
			var need: float = float(o[1]) + r + GAP
			var dv: Vector2 = p - oc
			if dv.length() < need - 0.01:
				var dir: Vector2 = dv.normalized() if dv.length() > 0.5 else Vector2.RIGHT.rotated(float(it) * 2.4)
				p = b.clamp_to_arena(oc + dir * need)
				moved = true
		if not moved:
			return p
	return Vector2.INF
