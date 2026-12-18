class_name LxFistsHit
extends RefCounted
## Where Wick's chain lands and how a landing feels (LxFists). A lash tests rays from his chest to the chain's end
## across the arc it swept this frame; the thrown end (wrap) tests the line out to its tip; the yank's strike hits
## what it hauled in. Every test is against each foe's drawn body (LxHurtShape, as bolts and the dash do) and every
## interactable's `on_hit` (Hollow jars, bells, seals: the same call a bolt makes). Lashes cleave (each foe once per
## swing). Feel: hit-stop and a camera kick that grow lash < lash C < yank, an impact star where the end met the body,
## sparks, a crack; a guarded or resisted blow is a dull knock (no freeze, a small recoil). Reduced Flashes: fewer
## sparks, no white star; the shake slider is the camera's. Sources stay round 1's ("fist", "fist_heavy").

const SRC_FIST: String = "fist"
const SRC_HEAVY: String = "fist_heavy"
const CHEST: Vector2 = Vector2(0.0, -6.0)
## [hit-stop s, shake, camera kick px, sparks] by swing; a kill adds KILL_*.
const FEEL: Dictionary = {
	LxFists.Move.LASH_A: [0.035, 0.035, 0.8, 2],
	LxFists.Move.LASH_B: [0.035, 0.035, 0.8, 2],
	LxFists.Move.LASH_C: [0.065, 0.09, 1.6, 4],
	LxFists.Move.YANK: [0.09, 0.16, 2.4, 6],
	LxFists.Move.WRAP: [0.0, 0.03, 0.6, 1],
}
## CHAIN JUICE (2026-12-18, his "the juice of the chain attacks ... still feels a bit dull"): the same order, heavier.
## A lash holds 3 frames, the finisher 6, the slam 8; the camera kicks along the blow; lashes barely shake (hits are
## quiet), the finisher and the slam do. `-- chainjuice=0` plays the old feel (FEEL) for comparisons.
const FEEL_J: Dictionary = {
	LxFists.Move.LASH_A: [0.05, 0.035, 1.4, 3],
	LxFists.Move.LASH_B: [0.055, 0.04, 1.7, 3],
	LxFists.Move.LASH_C: [0.10, 0.15, 3.0, 6],
	LxFists.Move.YANK: [0.13, 0.22, 3.8, 8],
	LxFists.Move.WRAP: [0.0, 0.03, 0.6, 1],
}
const HS_CAP_J: float = 0.17
## How long the chain stays white-hot after a blow lands (sim time, so it also holds through the hit-stop).
const HOT_S: float = 0.07
const KILL_HS: float = 0.03
const KILL_KICK: float = 1.0
const BLOCK_RECOIL: float = 80.0
## The brood's heavy kinds: the yank hauls Wick to them instead of hauling them in.
const HEAVY_KINDS: Array[String] = ["brood_maw", "curfew_keeper"]

const PAL: Dictionary = LxPalette.PAL


static var _juice: int = -1


static func juice() -> bool:
	if _juice < 0:
		_juice = 0 if OS.get_cmdline_user_args().has("chainjuice=0") else 1
	return _juice == 1


static func _feel(m: int) -> Array:
	return (FEEL_J if juice() else FEEL)[m] as Array


static func _kick(dir: Vector2, px: float) -> void:
	if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("add_kick"):
		Lx.camera.call("add_kick", dir, px)


## A mark that waits `delay` sim seconds before it draws (LxFistsDraw skips negative ages).
static func _later(s: LxFistsState, k: String, p: Vector2, d: Vector2, life: float, size: float, delay: float) -> void:
	s.add_fx(k, p, d, life, size)
	s.fx[-1]["t"] = -delay


static func _sfx(w: LxWick, id: String, at: Vector2, variants: int = 1) -> void:
	var sid: String = id
	if variants > 1:
		var k: int = randi() % variants
		if k > 0:
			sid = "%s_%d" % [id, k + 1]
	w.emit_sfx(sid, at, true)


static func on_start(w: LxWick, s: LxFistsState) -> void:
	match s.move:
		LxFists.Move.LASH_A, LxFists.Move.LASH_B: s.stats["lash"] = int(s.stats["lash"]) + 1
		LxFists.Move.LASH_C:
			s.stats["lash_c"] = int(s.stats["lash_c"]) + 1
			_sfx(w, "fist_heavy_wind", w.global_position)
		LxFists.Move.WRAP: s.stats["wrap"] = int(s.stats["wrap"]) + 1


static func on_swing(w: LxWick, s: LxFistsState) -> void:
	var id: String = "fist_swing"
	match s.move:
		LxFists.Move.LASH_B: id = "fist_hook_swing"
		LxFists.Move.LASH_C: id = "fist_heavy_swing"
		LxFists.Move.WRAP: id = "zip_streak"
		LxFists.Move.YANK: id = "fist_heavy_swing"
	_sfx(w, id, w.global_position, 3 if id == "fist_swing" else 1)
	if s.move == LxFists.Move.LASH_C or s.move == LxFists.Move.YANK:
		s.add_fx("dust", w.global_position + Vector2(0.0, 1.0), -s.dir, 0.32)
	if juice() and s.move in [LxFists.Move.LASH_A, LxFists.Move.LASH_B, LxFists.Move.LASH_C]:
		# The whip cracks where its end turns over: past the middle of the arc, at full reach.
		var spec: Array = LxFists.MOVES[s.move] as Array
		var at: float = 0.62 if s.move != LxFists.Move.LASH_C else 0.5
		var tip: Vector2 = w.global_position + CHEST + Vector2.from_angle(LxFistsChain.sweep_angle(s, at)) * float(spec[4])
		var travel: Vector2 = Vector2.from_angle(LxFistsChain.sweep_angle(s, at + 0.1)) - Vector2.from_angle(LxFistsChain.sweep_angle(s, at))
		travel = travel.normalized() if travel.length_squared() > 0.000001 else s.dir
		_later(s, "crack", tip, travel, 0.12, 1.5 if s.move == LxFists.Move.LASH_C else 1.0, float(spec[1]) * at)
		_sfx(w, "chain_crack", tip, 3)


static func on_whiff(_w: LxWick, s: LxFistsState) -> void:
	s.stats["whiff"] = int(s.stats["whiff"]) + 1


static func on_snag(w: LxWick, s: LxFistsState) -> void:
	s.stats["snag"] = int(s.stats["snag"]) + 1
	s.add_fx("snag", s.snag_pos, s.dir, 0.22)
	w.trigger_shake(0.04)
	w.trigger_hitstop(0.023 if not juice() else 0.04)
	w.spawn_sparks(s.snag_pos, -s.dir, 1 if LxHudFx.flash_reduced() else 3, PAL["gold"], 26.0, 72.0, 0.15)
	if juice():
		# The bite: the chain snaps taut and hot, the camera tugs back toward Wick, links rattle through his hand.
		s.add_fx("hot", s.snag_pos, s.dir, 0.12)
		s.add_fx("bite", s.snag_pos, s.dir, 0.16, 1.0)
		_kick(-s.dir, 1.2)
		_sfx(w, "chain_snag", s.snag_pos)
	else:
		_sfx(w, "e5_catch_snap", s.snag_pos)


## Rays from the chest across the angles the lash's end passed through since last frame.
static func _rays(s: LxFistsState) -> Array[Vector2]:
	var u: float = clampf(s.t / maxf(0.01, float((LxFists.MOVES[s.move] as Array)[1])), 0.0, 1.0)
	var a1: float = LxFistsChain.sweep_angle(s, u)
	var a0: float = s.last_ang
	s.last_ang = a1
	var out: Array[Vector2] = []
	var n := maxi(3, 1 + ceili(absf(angle_difference(a0, a1)) / 0.13))
	for i: int in range(n):
		out.append(Vector2.from_angle(lerp_angle(a0, a1, float(i) / float(n - 1))))
	return out


## Every frame of a lash's active window: what the chain's arc touches now.
static func sweep(w: LxWick, s: LxFistsState) -> void:
	var reach: float = float((LxFists.MOVES[s.move] as Array)[4])
	var a: Vector2 = w.global_position + CHEST
	var ctx: Node = w._world_ctx
	var rays := _rays(s)
	_foes(w, s, ctx, a, reach, rays, true)
	_props(w, s, ctx, a, reach, rays)


## The thrown end's flight: the first foe (or Hollow prop) on the line out to the tip is snared. True if it caught.
static func wrap_probe(w: LxWick, s: LxFistsState) -> bool:
	var spec: Array = LxFists.MOVES[s.move] as Array
	var u: float = clampf(s.t / float(spec[1]), 0.0, 1.0)
	var reach: float = float(spec[4])
	s.tip_len = reach * (1.0 - (1.0 - u) * (1.0 - u))
	var a: Vector2 = w.global_position + CHEST
	var b: Vector2 = a + s.dir * s.tip_len
	var ctx: Node = w._world_ctx
	var best: Object = null
	var best_t: float = INF
	for e: Object in w.world_get_enemies(ctx):
		if not is_instance_valid(e) or not w.is_entity_alive(e):
			continue
		var epos := w.get_entity_pos(e)
		var t := LxHurtShape.seg_t(e, epos, w.get_entity_radius(e, 7.0) + 2.0, a, b, 2.5)
		if t >= 0.0 and t < best_t and w.world_has_clear_view(ctx, w.global_position, epos):
			best_t = t
			best = e
	if best != null:
		var heavy: bool = best is LxEnemyBrain and ((best as LxEnemyBrain).is_boss or HEAVY_KINDS.has((best as LxEnemyBrain).kind) \
				or LxHitVisible.lane_live(best as LxEnemyBrain))
		LxFists.begin_yank(w, s, best, a.lerp(b, best_t), heavy)
		return true
	var before: int = int(s.stats["props"])
	_props(w, s, ctx, a, s.tip_len, [s.dir] as Array[Vector2], true)
	if int(s.stats["props"]) > before:
		s.t = float(spec[1]) # the end bounced off a prop: reel it in
	return false


## The haul (the yank's wind-up): a small foe is dragged to Wick, Wick is dragged to a heavy one. True when close.
static func haul(w: LxWick, s: LxFistsState, dt: float) -> bool:
	var e: Object = s.snag
	if e == null or not is_instance_valid(e) or not w.is_entity_alive(e):
		return true
	var epos: Vector2 = w.get_entity_pos(e)
	s.snag_pos = epos + Vector2(0.0, -4.0)
	var gap: Vector2 = epos - w.global_position
	if gap.length() <= LxFists.STRIKE_GAP:
		return true
	s.dir = gap.normalized()
	w.facing = s.dir
	if juice() and not LxHudFx.flash_reduced() and posmod(roundi(s.t / maxf(0.001, dt)), 2) == 1:
		# Whoever is dragged ploughs the floor: dust kicked up at their feet, back along the pull.
		var dragged: Vector2 = w.global_position if s.snag_heavy or not (e is LxEnemyBrain) else epos
		s.add_fx("drag", dragged + Vector2(0.0, 1.0), -s.dir if dragged == w.global_position else s.dir, 0.3)
	if s.snag_heavy or not (e is LxEnemyBrain):
		w.push_external(s.dir * LxFists.PULL_SPEED, "fist")
	else:
		var eb := e as LxEnemyBrain
		var need: float = maxf(0.0, gap.length() - LxFists.STRIKE_GAP + 4.0)
		eb.knock = -s.dir * minf(320.0, sqrt(1200.0 * need))
	if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("add_kick"):
		Lx.camera.call("add_kick", s.dir, 0.3 * dt * 60.0)
	return false


## The yank's strike: the snared foe first, then anything else in a short arc.
static func strike(w: LxWick, s: LxFistsState) -> void:
	s.stats["yank"] = int(s.stats["yank"]) + 1
	var e: Object = s.snag
	if e != null and is_instance_valid(e) and w.is_entity_alive(e) and w.get_entity_pos(e).distance_to(w.global_position) <= LxFists.STRIKE_GAP + 14.0:
		_land(w, s, e, w.get_entity_pos(e) + Vector2(0.0, -6.0))
	var spec: Array = LxFists.MOVES[s.move] as Array
	var half: float = deg_to_rad(float(spec[5]))
	var rays: Array[Vector2] = [s.dir.rotated(-half), s.dir, s.dir.rotated(half)]
	_foes(w, s, w._world_ctx, w.global_position + CHEST, float(spec[4]), rays, true)


static func _foes(w: LxWick, s: LxFistsState, ctx: Node, a: Vector2, reach: float, rays: Array[Vector2], cleave: bool) -> void:
	var best: Object = null
	var best_t: float = INF
	var best_pt := Vector2.ZERO
	for e: Object in w.world_get_enemies(ctx):
		if not is_instance_valid(e) or s.hit_ids.has(e.get_instance_id()) or not w.is_entity_alive(e):
			continue
		var epos := w.get_entity_pos(e)
		var erad := w.get_entity_radius(e, 7.0)
		var touch := INF
		var pt := Vector2.ZERO
		for ray: Vector2 in rays:
			var b := a + ray * reach
			var t := LxHurtShape.seg_t(e, epos, erad + 2.0, a, b, 2.5)
			if t >= 0.0 and t < touch:
				touch = t
				pt = a.lerp(b, t)
		if touch == INF or not w.world_has_clear_view(ctx, w.global_position, epos):
			continue
		if cleave:
			_land(w, s, e, pt)
		elif touch < best_t:
			best_t = touch
			best = e
			best_pt = pt
	if best != null:
		_land(w, s, best, best_pt)


## A seal's solid rectangle, a bell's body, or the column up to a hanging jar. A jar must be in
## reach on the floor as well, so aiming at the glass cannot hit it from the far side of a wall.
static func _props(w: LxWick, s: LxFistsState, ctx: Node, a: Vector2, reach: float, rays: Array[Vector2], thrown: bool = false) -> void:
	for it: LxInteractable in w.world_get_interactables(ctx):
		if not is_instance_valid(it) or not it.active or s.hit_ids.has(it.get_instance_id()):
			continue
		var rect := it.get_solid_rect() if it.is_solid() else Rect2()
		if it.kind == "hollow_jar":
			if w.global_position.distance_to(it.pos) > reach + it.radius + 3.0:
				continue
			var hang := float(it.props.get("hang", 26.0))
			rect = Rect2(it.pos - Vector2(6, hang + 6), Vector2(12, hang + 9))
		elif it.kind == "hollow_bell":
			rect = Rect2(it.pos - Vector2(11, 20), Vector2(22, 23))
		var cp := Vector2.INF
		for ray: Vector2 in rays:
			var b := a + ray * reach
			if rect.has_area():
				var t := LxHurtShape._rect_entry(rect.grow(2.0), a, b)
				if t >= 0.0:
					cp = a.lerp(b, t)
					break
			else:
				var pos := Geometry2D.get_closest_point_to_segment(it.pos, a, b)
				if pos.distance_to(it.pos) <= it.radius + 2.0:
					cp = pos
					break
		if not cp.is_finite():
			continue
		if ctx is LxRegionLoader and not LxRegionArena.clear_view_world(ctx, w.global_position, it.pos, it):
			continue
		s.hit_ids.append(it.get_instance_id())
		if it.on_hit(make_hit(w, s, cp)):
			if not s.landed:
				w.trigger_hitstop(0.03)
				w.trigger_shake(0.035)
			s.stats["props"] = int(s.stats["props"]) + 1
			s.landed = true
			s.add_fx("star", cp, s.dir, 0.12, 0.7)
			if thrown:
				s.tip_len = cp.distance_to(a)
				s.add_fx("snag", cp, s.dir, 0.2)
			_sfx(w, "chain_hit" if juice() else "fist_block", cp)
			if ctx is LxRegionLoader:
				(ctx as LxRegionLoader).save_interactables_to_state()


static func make_hit(w: LxWick, s: LxFistsState, at: Vector2) -> LxHit:
	var spec: Array = LxFists.MOVES[s.move] as Array
	var heavy: bool = s.move == LxFists.Move.YANK or s.move == LxFists.Move.WRAP
	var hit: LxHit = LxHit.make(SRC_HEAVY if heavy else SRC_FIST, maxf(float(spec[3]), 0.5), s.dir, w.global_position + CHEST - s.dir * 6.0,
			float(spec[3]) * (2.0 if heavy else 1.0), bool(spec[7]), false, w, heavy)
	hit.set_meta(&"lx_contact", at)
	hit.set_meta(&"lx_fist_move", s.move)
	return hit


static func _land(w: LxWick, s: LxFistsState, e: Object, at: Vector2) -> void:
	var first: bool = not s.struck_foe
	s.hit_ids.append(e.get_instance_id())
	s.struck_foe = true
	var hit: LxHit = make_hit(w, s, at)
	var res: int = w.apply_hit_to_entity(e, hit)
	var feel: Array = _feel(s.move)
	var fred: bool = LxHudFx.flash_reduced()
	var contact: Vector2 = hit.get_meta(&"lx_contact", at) as Vector2
	var j: bool = juice()
	if res <= LxEnemyBrain.HitResult.BLOCKED or hit.resisted:
		s.stats["blocked"] = int(s.stats["blocked"]) + 1
		s.landed = true
		w.knock += -s.dir * BLOCK_RECOIL
		w.recoil_vis = 1.0
		if s.move == LxFists.Move.YANK or s.move == LxFists.Move.LASH_C:
			w.trigger_hitstop(0.04)
		w.trigger_shake(0.03)
		s.add_fx("clank", contact, -s.dir, 0.16)
		w.spawn_sparks(contact, -s.dir, 1 if fred else 2, PAL["stone"] as Color, 20.0, 60.0, 0.14)
		_sfx(w, "chain_block" if j else "fist_block", contact)
		return
	s.landed = true
	s.stats["landed"] = int(s.stats["landed"]) + 1
	var killed: bool = res == LxEnemyBrain.HitResult.KILLED
	if killed:
		s.stats["kills"] = int(s.stats["kills"]) + 1
	var knock: float = float((LxFists.MOVES[s.move] as Array)[8])
	var feet: Vector2 = w.get_entity_pos(e)
	if e is LxEnemyBrain:
		var eb := e as LxEnemyBrain
		if not killed and not eb.is_boss and not LxHitVisible.lane_live(eb):
			# A lash leaves the target in reach of the next one; lash C and the yank send it away.
			eb.knock = s.dir * knock
		# Fists carry their own source ids outside the original kit's LxHitVisible allowlist.
		if not fred and LxHitVisible.enabled() and not LxHitVisible.WICK_SOURCES.has(hit.source):
			var react := eb.get_node_or_null(String(LxHitReact.NODE_NAME))
			if react != null:
				LxHitVisible._make(react, eb)._start_flash(eb.is_boss)
	var big: bool = s.move == LxFists.Move.YANK or s.move == LxFists.Move.LASH_C
	var hs: float = float(feel[0]) + (KILL_HS if killed else 0.0)
	if j and not first:
		hs *= 0.35 # a cleave's second body adds a beat, not a second full freeze
	w.trigger_hitstop(minf(0.04 if fred else (HS_CAP_J if j else 0.105), hs))
	w.trigger_shake(float(feel[1]) + (0.04 if killed else 0.0))
	_kick(s.dir, float(feel[2]) + (KILL_KICK if killed else 0.0))
	if Lx.input != null and (s.move == LxFists.Move.YANK or killed or (j and s.move == LxFists.Move.LASH_C)):
		Lx.input.rumble(0.3, 0.5 if killed else 0.35, 0.12)
	if j:
		_land_juice(w, s, contact, feet, big, killed, first, fred)
		return
	s.add_fx("star", contact, s.dir, 0.14 if not big else 0.2, 1.4 if s.move == LxFists.Move.YANK else (1.0 if big else 0.7))
	if big:
		s.add_fx("shock", contact, s.dir, 0.24, 1.0)
	var n: int = int(feel[3]) + (2 if killed else 0)
	w.spawn_sparks(contact, s.dir, maxi(1, n / 2) if fred else n, PAL["apricot" if fred else "cream"] as Color, 40.0, 120.0 if big else 90.0, 0.18)
	w.spawn_sparks(contact, s.dir.rotated(0.6), 1 if fred else 2, PAL["lime"] as Color, 20.0, 60.0, 0.22) # Pip's glow on his knuckles
	var sid: String = "fist_land"
	if killed:
		sid = "fist_kill"
	elif s.move == LxFists.Move.LASH_C:
		sid = "fist_hook_land"
	elif s.move == LxFists.Move.YANK:
		sid = "fist_heavy_land"
	_sfx(w, sid, contact, 3 if sid == "fist_land" else 1)
	if big:
		_sfx(w, "crystal_clank", contact)
	if not fred and LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance) and big:
		LxDarknessLayer.active_instance.add_burst_light(contact, 22.0 if s.move == LxFists.Move.LASH_C else 30.0, 1.2, 0.14)


## CHAIN JUICE marks and sounds for a landed blow: the chain white-hot through the freeze, a star with a solid core
## on the contact frame, a whip-mark across the body along the swing, iron filings; the finisher and the slam add a
## ground ring and a skid at the foe's feet. All whole game pixels (LxFistsDraw), the 20 colours, no squash.
static func _land_juice(w: LxWick, s: LxFistsState, contact: Vector2, feet: Vector2, big: bool, killed: bool, first: bool, fred: bool) -> void:
	var yank: bool = s.move == LxFists.Move.YANK
	s.add_fx("hot", contact, s.dir, HOT_S + (0.04 if big else 0.0))
	var size: float = 1.0
	match s.move:
		LxFists.Move.LASH_B: size = 1.15
		LxFists.Move.LASH_C: size = 1.6
		LxFists.Move.YANK: size = 1.9
	if killed:
		size += 0.3
	s.add_fx("star", contact, s.dir, 0.16 if not big else 0.22, size)
	if not yank:
		# The whip's mark: the swing's own direction of travel across the contact.
		var u: float = clampf(s.t / maxf(0.01, float((LxFists.MOVES[s.move] as Array)[1])), 0.0, 1.0)
		var trav: Vector2 = (Vector2.from_angle(LxFistsChain.sweep_angle(s, minf(1.0, u + 0.08))) - Vector2.from_angle(LxFistsChain.sweep_angle(s, maxf(0.0, u - 0.08))))
		s.add_fx("slash", contact, trav.normalized() if trav.length_squared() > 0.0001 else s.dir.orthogonal(), 0.14 if not big else 0.2, size)
	if big:
		s.add_fx("shock", contact, s.dir, 0.26, 1.2 if yank else 1.0)
		s.add_fx("ring", feet + Vector2(0.0, 1.0), s.dir, 0.3 if yank else 0.24, 1.3 if yank else 1.0)
		s.add_fx("skid", feet + Vector2(0.0, 1.0), s.dir, 0.34, 1.0)
	if killed:
		s.add_fx("pop", contact, s.dir, 0.3, 1.0)
	var n: int = int(_feel(s.move)[3]) + (2 if killed else 0)
	w.spawn_sparks(contact, s.dir, maxi(1, n / 2) if fred else n, PAL["apricot" if fred else "cream"] as Color, 50.0, 150.0 if big else 110.0, 0.2)
	w.spawn_sparks(contact, -s.dir.rotated(0.9), 1 if fred else 2, PAL["stone"] as Color, 30.0, 70.0, 0.2) # iron filings back off the link
	w.spawn_sparks(contact, s.dir.rotated(0.6), 1 if fred else 2, PAL["lime"] as Color, 20.0, 60.0, 0.22) # Pip's glow on his knuckles
	var sid: String = "chain_hit"
	if killed:
		sid = "chain_kill"
	elif yank:
		sid = "chain_slam"
	elif s.move == LxFists.Move.LASH_C:
		sid = "chain_heavy"
	elif not first:
		sid = "chain_hit_3" # a cleave's second body climbs on
	elif s.move == LxFists.Move.LASH_B:
		sid = "chain_hit_2"
	_sfx(w, sid, contact)
	if killed and big:
		_sfx(w, "chain_heavy" if not yank else "chain_slam", contact)
	if not fred and LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance) and first:
		# A hit lights the foe up, subtly (DEMO_STANDARDS 6): small and short on a lash, wider on the heavy two.
		LxDarknessLayer.active_instance.add_burst_light(contact, 14.0 if not big else (24.0 if not yank else 32.0), 1.0 if not big else 1.25, 0.1 if not big else 0.16)
