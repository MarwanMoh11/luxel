class_name LxSuperBomb
extends RefCounted
## Sun Bomb, Solar Orbit, Recall Slam, and Boss Maw Swallow counter for LxSuperLantern.
## Extracted from LxSuperSim to keep every script cleanly under 600 lines.

enum State { NONE, FLYING, SWALLOWED, ORBITING }

const SPEED: float = 285.0
const MAX_RANGE: float = 128.0
const BLAST_R: float = 48.0
const SWALLOW_HOLD_S: float = 0.45
const ORBIT_S: float = 2.45
const ORBIT_R: float = 28.0

var state: int = State.NONE
var pos: Vector2 = Vector2.ZERO
var prev: Vector2 = Vector2.ZERO
var dir: Vector2 = Vector2.RIGHT
var dist: float = 0.0
var timer: float = 0.0
var orbit_ang: float = 0.0
var orbit_shot_t: float = 0.0
var hit_ids: Array[int] = []
var swallower: Object = null
var orbit_cd: Dictionary = {}


func clear() -> void:
	state = State.NONE
	swallower = null
	hit_ids.clear()
	orbit_cd.clear()


func press(sim: LxSuperSim, wick: LxWick, world_ctx: Node) -> bool:
	if state == State.SWALLOWED:
		return false
	if state == State.NONE:
		var aim: Vector2 = wick.facing.normalized() if wick.facing.length_squared() > 0.0001 else Vector2.RIGHT
		var hand: Vector2 = sim.ctrl.get_hand_world()
		state = State.FLYING
		pos = hand
		prev = hand
		dir = aim
		dist = 0.0
		timer = 0.0
		hit_ids.clear()
		swallower = null
		sim.stats["sun_throws"] = int(sim.stats["sun_throws"]) + 1
		wick.throw_anim_t = 0.24
		wick.fired.emit(aim, "throw")
		sim.add_ring(hand, 3.0, 18.0, 0.20, LxFusionArt.C_GOLD, 2)
		sim.add_sparks(hand, aim, 9, LxFusionArt.C_LIME, 42.0, 110.0, 0.22)
		LxFusionAudio.play("sun_throw", hand, false, 0.0)
		return true
	if state == State.FLYING:
		detonate(sim, wick, world_ctx, false)
		return true
	if state == State.ORBITING:
		_recall_slam(sim, wick, world_ctx)
		return true
	return false


func tick(sim: LxSuperSim, dt: float, wick: LxWick, world_ctx: Node, enemies: Array, inters: Array) -> void:
	if state == State.NONE:
		return
	prev = pos
	timer += dt

	if state == State.FLYING:
		var maw: Dictionary = _find_maw_swallower(wick, enemies, pos)
		if not maw.is_empty():
			var mpos: Vector2 = maw["pos"] as Vector2
			var mdist: float = pos.distance_to(mpos)
			if mdist <= float(maw["maw_r"]):
				_begin_swallow(sim, maw["enemy"] as Object, mpos)
				return
			var pull_dir: Vector2 = (mpos - pos).normalized()
			var pull_rate: float = 15.0 if mdist < 64.0 else 10.5
			dir = dir.lerp(pull_dir, clampf(dt * pull_rate, 0.0, 1.0)).normalized()

		var step: float = SPEED * dt
		var nxt: Vector2 = pos + dir * step
		if not sim.ctrl.sky_mode and wick.world_lantern_blocked(world_ctx, pos, nxt):
			detonate(sim, wick, world_ctx, false)
			return
		pos = nxt
		dist += step
		sim.add_sparks(pos, -dir, 1, LxFusionArt.C_GOLD, 12.0, 32.0, 0.18)

		for e_var: Variant in enemies:
			if not is_instance_valid(e_var) or not (e_var is Object):
				continue
			var enemy: Object = e_var as Object
			if not wick.is_entity_alive(enemy):
				continue
			var eid: int = enemy.get_instance_id()
			if hit_ids.has(eid):
				continue
			var epos: Vector2 = wick.get_entity_pos(enemy)
			var erad: float = wick.get_entity_radius(enemy, 8.0)
			if _enemy_swallows(enemy):
				var mp: Vector2 = _get_maw_pos(wick, enemy)
				var mr: float = float(enemy.get_meta(&"maw_radius", 24.0))
				if Geometry2D.get_closest_point_to_segment(mp, prev, pos).distance_to(mp) <= mr or LxHurtShape.seg_t(enemy, epos, erad + 7.5, prev, pos, 6.0) >= 0.0:
					_begin_swallow(sim, enemy, mp)
					return
				continue
			if LxHurtShape.seg_t(enemy, epos, erad + 7.5, prev, pos, 6.0) >= 0.0:
				hit_ids.append(eid)
				var hit: LxHit = sim.make_hit(LxHit.SOURCE_THROW, 2.2, dir, prev, 2.0, true, true, wick, true, "sun_bomb")
				hit.set_meta(&"lx_contact", epos)
				sim.deliver_hit(wick, enemy, hit, epos, 0.045, 0.10)
				detonate(sim, wick, world_ctx, false)
				return

		for it_var: Variant in inters:
			if not is_instance_valid(it_var) or not (it_var is Object):
				continue
			var item: Object = it_var as Object
			if item.has_method("on_hit") and wick.get_entity_pos(item).distance_to(pos) <= wick.get_entity_radius(item, 8.0) + 7.0:
				item.call("on_hit", sim.make_hit(LxHit.SOURCE_THROW, 2.5, dir, pos, 2.0, true, true, wick, true, "sun_bomb"))

		if dist >= MAX_RANGE:
			detonate(sim, wick, world_ctx, false)

	elif state == State.SWALLOWED:
		if swallower == null or not is_instance_valid(swallower) or not wick.is_entity_alive(swallower):
			detonate(sim, wick, world_ctx, false)
			return
		pos = _get_maw_pos(wick, swallower)
		if timer >= SWALLOW_HOLD_S:
			detonate(sim, wick, world_ctx, true)

	elif state == State.ORBITING:
		orbit_ang += dt * 5.8
		pos = wick.global_position + Vector2(0.0, -5.0) + Vector2(cos(orbit_ang), sin(orbit_ang)) * ORBIT_R
		var maw: Dictionary = _find_maw_swallower(wick, enemies, pos)
		if not maw.is_empty() and pos.distance_to(maw["pos"] as Vector2) <= float(maw["maw_r"]) + 8.0:
			_begin_swallow(sim, maw["enemy"] as Object, maw["pos"] as Vector2)
			return
		for k_v: Variant in orbit_cd.keys():
			orbit_cd[k_v] = float(orbit_cd[k_v]) - dt
			if float(orbit_cd[k_v]) <= 0.0:
				orbit_cd.erase(k_v)
		for e_var: Variant in enemies:
			if not is_instance_valid(e_var) or not (e_var is Object):
				continue
			var enemy: Object = e_var as Object
			if not wick.is_entity_alive(enemy):
				continue
			var eid: int = enemy.get_instance_id()
			if orbit_cd.has(eid):
				continue
			var epos: Vector2 = wick.get_entity_pos(enemy)
			if LxHurtShape.dist(enemy, epos, wick.get_entity_radius(enemy, 8.0), pos) <= 13.0:
				orbit_cd[eid] = 0.32
				var kdir: Vector2 = (epos - pos).normalized() if epos.distance_to(pos) > 0.1 else Vector2.RIGHT
				var hit: LxHit = sim.make_hit(LxHit.SOURCE_RECALL, 1.4, kdir, pos, 1.5, true, true, wick, false, "sun_orbit")
				sim.deliver_hit(wick, enemy, hit, epos, 0.03, 0.06)
				sim.add_burst(epos, 0.18, 0.9)
				LxFusionAudio.play("super_explode", epos, true, -1.5, true)
		orbit_shot_t += dt
		if orbit_shot_t >= 0.48:
			orbit_shot_t = 0.0
			var out_d := Vector2(cos(orbit_ang), sin(orbit_ang))
			sim.spawn_orbit_boltlet(pos, out_d)
		if timer >= ORBIT_S:
			state = State.NONE
			sim.add_ring(sim.ctrl.get_hand_world(), 2.0, 12.0, 0.18, LxFusionArt.C_LIME, 1)
			wick.catch_anim_t = 0.18
			wick.emit_sfx("lantern_catch", wick.global_position, false)


func _begin_swallow(sim: LxSuperSim, enemy: Object, mpos: Vector2) -> void:
	state = State.SWALLOWED
	swallower = enemy
	pos = mpos
	timer = 0.0
	sim.stats["sun_swallows"] = int(sim.stats["sun_swallows"]) + 1
	sim.add_ring(mpos, 18.0, 3.0, 0.34, LxFusionArt.C_LIME, 2)
	LxFusionAudio.play("fusion_heartbeat", mpos, true, 1.0)
	var info: Dictionary = {"pos": mpos, "bomb_damage": 10.0, "wick": sim.ctrl._wick}
	if enemy.has_method("on_sun_bomb_swallowed"):
		enemy.call("on_sun_bomb_swallowed", info)
	sim.ctrl.sun_bomb_swallowed.emit(enemy, mpos)


func detonate(sim: LxSuperSim, wick: LxWick, world_ctx: Node, internal: bool) -> void:
	sim.stats["sun_detonations"] = int(sim.stats["sun_detonations"]) + 1
	var center: Vector2 = pos
	var rad: float = BLAST_R * (1.35 if internal else 1.0)
	var inside_e: Object = swallower if (internal and is_instance_valid(swallower)) else null
	var enemies: Array = wick.world_get_enemies(world_ctx)

	if internal and inside_e != null:
		var ihit: LxHit = sim.make_hit(LxHit.SOURCE_THROW, 10.0, Vector2.UP, center, 6.0, true, true, wick, true, "sun_bomb_internal")
		ihit.set_meta(&"lx_sun_bomb_internal", true)
		ihit.set_meta(&"lx_contact", center)
		sim.deliver_hit(wick, inside_e, ihit, center, 0.11, 0.24)
		if inside_e.has_method("on_sun_bomb_detonated"):
			inside_e.call("on_sun_bomb_detonated", {"pos": center, "radius": rad, "damage": 10.0, "wick": wick})

	for e_var: Variant in enemies:
		if not is_instance_valid(e_var) or not (e_var is Object) or e_var == inside_e:
			continue
		var enemy: Object = e_var as Object
		if not wick.is_entity_alive(enemy):
			continue
		var epos: Vector2 = wick.get_entity_pos(enemy)
		if LxHurtShape.dist(enemy, epos, wick.get_entity_radius(enemy, 8.0), center) <= rad:
			var kdir: Vector2 = (epos - center).normalized() if epos.distance_to(center) > 0.1 else Vector2.UP
			var dhit: LxHit = sim.make_hit(LxHit.SOURCE_THROW, 3.6, kdir, center, 3.0, true, true, wick, true, "sun_detonate")
			dhit.set_meta(&"lx_contact", LxHurtShape.nearest(enemy, epos, center))
			sim.deliver_hit(wick, enemy, dhit, epos, 0.06, 0.14)

	sim.add_burst(center, 0.32, 1.5 if internal else 1.2)
	sim.add_ring(center, 4.0, rad, 0.34, LxFusionArt.C_CREAM, 2)
	sim.add_ring(center, 6.0, rad * 0.85, 0.30, LxFusionArt.C_LIME, 2)
	sim.add_ring(center, 3.0, rad * 0.65, 0.26, LxFusionArt.C_GOLD, 1)
	sim.add_sparks(center, Vector2.UP, 20 if internal else 14, LxFusionArt.C_CREAM, 36.0, 128.0, 0.34)
	sim.add_sparks(center, Vector2.DOWN, 14 if internal else 10, LxFusionArt.C_LIME, 28.0, 110.0, 0.36)
	sim.burst_light(center, rad * 2.1, 1.65 if internal else 1.35, 0.36)
	sim.shake(0.24 if internal else 0.15)
	if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("add_kick"):
		Lx.camera.call("add_kick", Vector2.UP, 2.8 if internal else 1.8)
	LxFusionAudio.play("sun_swallow_boom" if internal else "sun_detonate", center, true, 1.0 if internal else 0.0)
	sim.ctrl.sun_bomb_detonated.emit(center, rad, inside_e)

	swallower = null
	if internal:
		state = State.NONE
	else:
		state = State.ORBITING
		timer = 0.0
		orbit_shot_t = 0.0
		orbit_cd.clear()
		orbit_ang = (center - wick.global_position).angle()


func _recall_slam(sim: LxSuperSim, wick: LxWick, world_ctx: Node) -> void:
	var c: Vector2 = wick.global_position
	var rad: float = 40.0
	state = State.NONE
	swallower = null
	for e_var: Variant in wick.world_get_enemies(world_ctx):
		if not is_instance_valid(e_var) or not (e_var is Object):
			continue
		var enemy: Object = e_var as Object
		if not wick.is_entity_alive(enemy):
			continue
		var epos: Vector2 = wick.get_entity_pos(enemy)
		if LxHurtShape.dist(enemy, epos, wick.get_entity_radius(enemy, 8.0), c) <= rad:
			var kdir: Vector2 = (epos - c).normalized() if epos.distance_to(c) > 0.1 else wick.facing
			var hit: LxHit = sim.make_hit(LxHit.SOURCE_RECALL, 2.8, kdir, c, 2.5, true, true, wick, true, "sun_detonate")
			sim.deliver_hit(wick, enemy, hit, epos, 0.055, 0.12)
	sim.add_ring(c, 4.0, rad, 0.26, LxFusionArt.C_GOLD, 2)
	sim.add_ring(c, 2.0, rad * 0.72, 0.22, LxFusionArt.C_LIME, 1)
	sim.add_sparks(c, Vector2.UP, 12, LxFusionArt.C_CREAM, 34.0, 96.0, 0.24)
	sim.burst_light(c, 74.0, 1.25, 0.24)
	LxFusionAudio.play("sun_detonate", c, false, -2.5)
	wick.catch_anim_t = 0.22


func _enemy_swallows(enemy: Object) -> bool:
	if enemy.has_meta(&"swallows_sun_bomb") and bool(enemy.get_meta(&"swallows_sun_bomb")):
		return true
	return enemy.has_method("can_swallow_sun_bomb") and bool(enemy.call("can_swallow_sun_bomb"))


func _get_maw_pos(wick: LxWick, enemy: Object) -> Vector2:
	if enemy.has_method("get_maw_pos"):
		var v: Variant = enemy.call("get_maw_pos")
		if v is Vector2:
			return v as Vector2
	if enemy.has_meta(&"maw_pos"):
		var mv: Variant = enemy.get_meta(&"maw_pos")
		if mv is Vector2:
			return mv as Vector2
	return wick.get_entity_pos(enemy) + Vector2(0.0, -24.0)


func _find_maw_swallower(wick: LxWick, enemies: Array, from_pos: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = 999999.0
	for e_var: Variant in enemies:
		if not is_instance_valid(e_var) or not (e_var is Object):
			continue
		var enemy: Object = e_var as Object
		if not wick.is_entity_alive(enemy) or not _enemy_swallows(enemy):
			continue
		var mpos: Vector2 = _get_maw_pos(wick, enemy)
		var pull_r: float = float(enemy.get_meta(&"maw_pull_radius", 125.0))
		var maw_r: float = float(enemy.get_meta(&"maw_radius", 24.0))
		var d: float = from_pos.distance_to(mpos)
		if d <= pull_r and d < best_d:
			best_d = d
			best = {"enemy": enemy, "pos": mpos, "maw_r": maw_r}
	return best
