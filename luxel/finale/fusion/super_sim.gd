class_name LxSuperSim
extends RefCounted
## Core combat simulation for LxSuperLantern (bolts, comets, fire trail, nova, pickups, FX pools).
## Delegates Sun Bomb / Solar Orbit / Maw Swallow to LxSuperBomb (super_bomb.gd).

enum BombState { NONE, FLYING, SWALLOWED, ORBITING }

const SuperBombScript := preload("res://luxel/finale/fusion/super_bomb.gd")
const BOMB_SWALLOW_HOLD_S: float = 0.45
const BOMB_ORBIT_S: float = 2.45

const MAX_BOLTS: int = 48
const MAX_COMETS: int = 18
const MAX_FIRES: int = 24
const MAX_BURSTS: int = 28
const MAX_RINGS: int = 32
const MAX_SPARKS: int = 96
const MAX_PICKUPS: int = 16

const SPREAD_ANGLES_DEG: Array[float] = [0.0, -15.0, 15.0, -32.0, 32.0]
const BOLT_SPEED: float = 365.0
const BOLT_RANGE: float = 178.0
const COMET_SPEED: float = 250.0
const COMET_TURN_RATE: float = 7.2
const FIRE_LIFE: float = 1.85
const FIRE_RADIUS: float = 11.0
const FIRE_TICK_S: float = 0.28
const NOVA_WINDUP_S: float = 0.18
const NOVA_RADIUS: float = 88.0

var ctrl: LxSuperLantern = null
var bomb: LxSuperBomb = SuperBombScript.new()
var bolts: Array[Dictionary] = []
var comets: Array[Dictionary] = []
var fires: Array[Dictionary] = []
var pickups: Array[Dictionary] = []
var bursts: Array[Dictionary] = []
var rings: Array[Dictionary] = []
var sparks: Array[Dictionary] = []

var bomb_state: int:
	get: return bomb.state
	set(v): bomb.state = v
var bomb_pos: Vector2:
	get: return bomb.pos
var bomb_timer: float:
	get: return bomb.timer

var nova_windup_t: float = 0.0
var nova_power: float = 1.0
var nova_rays_t: float = 0.0
var nova_rays_origin: Vector2 = Vector2.ZERO
var _hitstop_cd: float = 0.0
var _light_tick_n: int = 0

var volley_count: int = 0
var stats: Dictionary = {
	"volleys": 0, "bolt_blasts": 0, "sun_throws": 0, "sun_detonations": 0,
	"sun_swallows": 0, "fire_patches": 0, "comets": 0, "novas": 0, "pickups_collected": 0,
}


func clear() -> void:
	bolts.clear()
	comets.clear()
	fires.clear()
	pickups.clear()
	bursts.clear()
	rings.clear()
	sparks.clear()
	bomb.clear()
	nova_windup_t = 0.0
	nova_rays_t = 0.0


func fire_spread(wick: LxWick) -> bool:
	var aim: Vector2 = wick.facing.normalized() if wick.facing.length_squared() > 0.0001 else Vector2.RIGHT
	var hand: Vector2 = ctrl.get_hand_world()
	volley_count += 1
	stats["volleys"] = int(stats["volleys"]) + 1
	for idx: int in range(SPREAD_ANGLES_DEG.size()):
		var deg: float = SPREAD_ANGLES_DEG[idx]
		var d: Vector2 = aim.rotated(deg_to_rad(deg)).normalized()
		var is_center: bool = idx == 0
		var is_outer: bool = absi(int(deg)) > 20
		if bolts.size() >= MAX_BOLTS:
			bolts.pop_front()
		bolts.append({
			"pos": hand + d * 4.0,
			"prev": hand + d * 4.0,
			"dir": d,
			"speed": BOLT_SPEED * (1.06 if is_center else (0.98 if not is_outer else 0.92)),
			"dist": 0.0,
			"max_range": BOLT_RANGE * (1.08 if is_center else 0.96),
			"dmg": 1.15 if is_center else (0.90 if not is_outer else 0.80),
			"splash_dmg": 0.65 if is_center else 0.50,
			"splash_r": 22.0 if is_center else 18.0,
			"frame": 0 if is_center else 1,
			"trail": [],
		})
	wick.shots_fired += 1
	wick.muzzle_t = 0.075
	wick.shoot_anim_t = 0.18
	wick.recoil_vis = 0.65
	wick.fired.emit(aim, "bolt")
	add_sparks(hand, aim, 5, LxFusionArt.C_LIME, 40.0, 105.0, 0.14)
	add_sparks(hand, aim, 3, LxFusionArt.C_CREAM, 52.0, 118.0, 0.11)
	burst_light(hand, 44.0, 0.85, 0.12)
	LxFusionAudio.play("super_bolt", hand, false, -1.0)
	if volley_count % 4 == 0:
		launch_comets(wick, 3, aim)
	return true


func spawn_orbit_boltlet(at_pos: Vector2, out_dir: Vector2) -> void:
	if bolts.size() >= MAX_BOLTS:
		return
	bolts.append({
		"pos": at_pos, "prev": at_pos, "dir": out_dir, "speed": 310.0,
		"dist": 0.0, "max_range": 120.0, "dmg": 0.75, "splash_dmg": 0.45,
		"splash_r": 16.0, "frame": 1, "trail": [],
	})


func launch_comets(wick: LxWick, count: int, base_dir: Vector2) -> bool:
	var aim: Vector2 = base_dir.normalized() if base_dir.length_squared() > 0.0001 else Vector2.RIGHT
	var origin: Vector2 = ctrl.get_hand_world()
	for i: int in range(count):
		if comets.size() >= MAX_COMETS:
			comets.pop_front()
		var fan_ang: float = 0.0
		if count > 1:
			fan_ang = lerpf(-1.35, 1.35, float(i) / float(count - 1))
			if count >= 6:
				fan_ang = float(i) * (TAU / float(count))
		var d: Vector2 = aim.rotated(fan_ang).normalized()
		comets.append({
			"pos": origin + d * 4.0,
			"prev": origin + d * 4.0,
			"dir": d,
			"speed": COMET_SPEED * randf_range(0.92, 1.08),
			"age": 0.0,
			"life": 2.4,
			"dmg": 1.45,
			"splash_r": 18.0,
			"trail": [],
		})
		stats["comets"] = int(stats["comets"]) + 1
	add_ring(origin, 3.0, 16.0, 0.20, LxFusionArt.C_LIME, 1)
	LxFusionAudio.play("comet_launch", origin, false, -0.5)
	return true


func press_sun_bomb(wick: LxWick, world_ctx: Node) -> bool:
	return bomb.press(self, wick, world_ctx)


func spawn_fire_patch(pos: Vector2, dash_dir: Vector2) -> void:
	if fires.size() >= MAX_FIRES:
		fires.pop_front()
	fires.append({
		"pos": pos + Vector2(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0)),
		"age": 0.0,
		"life": FIRE_LIFE,
		"tick_cd": 0.0,
		"seed": randf() * 10.0,
	})
	stats["fire_patches"] = int(stats["fire_patches"]) + 1
	add_sparks(pos, -dash_dir, 2, LxFusionArt.C_APRICOT, 16.0, 48.0, 0.22)


func trigger_nova(wick: LxWick) -> bool:
	if nova_windup_t > 0.0:
		return false
	nova_power = clampf(ctrl.super_charge / 100.0, 0.5, 1.0)
	ctrl.super_charge = 0.0
	nova_windup_t = NOVA_WINDUP_S
	var c: Vector2 = wick.global_position + Vector2(0.0, -6.0)
	add_ring(c, 34.0, 4.0, NOVA_WINDUP_S, LxFusionArt.C_LIME, 2)
	LxFusionAudio.play("nova_charge", c, false, 0.5)
	return true


func spawn_pickup(at_pos: Vector2, launch_dir: Vector2, charge_val: float) -> void:
	if pickups.size() >= MAX_PICKUPS:
		pickups.pop_front()
	var dir: Vector2 = launch_dir.normalized() if launch_dir.length_squared() > 0.01 else Vector2.from_angle(randf() * TAU)
	pickups.append({
		"pos": at_pos,
		"vel": dir * randf_range(58.0, 96.0),
		"age": 0.0,
		"life": 12.0,
		"charge": charge_val,
	})
	add_ring(at_pos, 2.0, 11.0, 0.22, LxFusionArt.C_LIME, 1)
	LxFusionAudio.play("pickup_knock", at_pos, true, -1.0, true)


func tick(dt: float, wick: LxWick, world_ctx: Node) -> void:
	if wick == null or not is_instance_valid(wick):
		return
	_light_tick_n = 0
	if _hitstop_cd > 0.0:
		_hitstop_cd = maxf(0.0, _hitstop_cd - dt)
	var enemies: Array = wick.world_get_enemies(world_ctx)
	var inters: Array = wick.world_get_interactables(world_ctx)
	_tick_bolts(dt, wick, world_ctx, enemies, inters)
	_tick_comets(dt, wick, world_ctx, enemies)
	bomb.tick(self, dt, wick, world_ctx, enemies, inters)
	_tick_fires(dt, wick, enemies)
	_tick_nova(dt, wick, world_ctx, enemies, inters)
	_tick_pickups(dt, wick)
	_tick_fx(dt)


func _tick_bolts(dt: float, wick: LxWick, world_ctx: Node, enemies: Array, inters: Array) -> void:
	var i: int = bolts.size() - 1
	while i >= 0:
		var b: Dictionary = bolts[i]
		var pos: Vector2 = b["pos"] as Vector2
		var dir: Vector2 = b["dir"] as Vector2
		var step: float = float(b["speed"]) * dt
		var nxt: Vector2 = pos + dir * step
		var tr: Array = b["trail"] as Array
		tr.append(pos)
		if tr.size() > 4:
			tr.pop_front()
		b["prev"] = pos

		var explode_at: Vector2 = Vector2.INF
		var direct_enemy: Object = null
		for e_var: Variant in enemies:
			if not is_instance_valid(e_var) or not (e_var is Object):
				continue
			var enemy: Object = e_var as Object
			if not wick.is_entity_alive(enemy):
				continue
			var epos: Vector2 = wick.get_entity_pos(enemy)
			var erad: float = wick.get_entity_radius(enemy, 8.0)
			var ht: float = LxHurtShape.seg_t(enemy, epos, erad + 3.5, pos, nxt, 2.5)
			if ht >= 0.0:
				explode_at = pos.lerp(nxt, ht)
				direct_enemy = enemy
				break

		if not explode_at.is_finite():
			for it_var: Variant in inters:
				if not is_instance_valid(it_var) or not (it_var is Object):
					continue
				var item: Object = it_var as Object
				if not item.has_method("on_hit"):
					continue
				if item.get("active") is bool and not bool(item.get("active")):
					continue
				var ipos: Vector2 = wick.get_entity_pos(item)
				if Geometry2D.get_closest_point_to_segment(ipos, pos, nxt).distance_to(ipos) <= wick.get_entity_radius(item, 8.0) + 2.5:
					var ihit: LxHit = make_hit(LxHit.SOURCE_BOLT, float(b["dmg"]), dir, pos, 0.6, false, ctrl.super_bolts_pierce, wick, false, "spread_bolt")
					var consumed: Variant = item.call("on_hit", ihit)
					if consumed is bool and bool(consumed):
						explode_at = ipos
						break

		if not explode_at.is_finite():
			var hit_wall: bool = not ctrl.sky_mode and wick.world_shot_blocked(world_ctx, pos, nxt)
			b["dist"] = float(b["dist"]) + step
			if hit_wall:
				explode_at = pos
			elif float(b["dist"]) >= float(b["max_range"]):
				bolts.remove_at(i)
				i -= 1
				continue
			else:
				b["pos"] = nxt
				i -= 1
				continue

		_bolt_explode(wick, explode_at, dir, b, direct_enemy, enemies)
		bolts.remove_at(i)
		i -= 1


func _bolt_explode(wick: LxWick, at_pos: Vector2, dir: Vector2, b: Dictionary, direct_enemy: Object, enemies: Array) -> void:
	stats["bolt_blasts"] = int(stats["bolt_blasts"]) + 1
	var splash_r: float = float(b["splash_r"])
	var direct_id: int = -1
	if direct_enemy != null and is_instance_valid(direct_enemy):
		direct_id = direct_enemy.get_instance_id()
		var hit: LxHit = make_hit(LxHit.SOURCE_BOLT, float(b["dmg"]), dir, at_pos - dir * 8.0, 0.7, false, ctrl.super_bolts_pierce, wick, false, "spread_bolt")
		hit.set_meta(&"lx_contact", at_pos)
		deliver_hit(wick, direct_enemy, hit, at_pos, 0.0, 0.02)
	for e_var: Variant in enemies:
		if not is_instance_valid(e_var) or not (e_var is Object):
			continue
		var enemy: Object = e_var as Object
		if enemy.get_instance_id() == direct_id or not wick.is_entity_alive(enemy):
			continue
		var epos: Vector2 = wick.get_entity_pos(enemy)
		if LxHurtShape.dist(enemy, epos, wick.get_entity_radius(enemy, 8.0), at_pos) <= splash_r:
			var kdir: Vector2 = (epos - at_pos).normalized() if epos.distance_to(at_pos) > 0.1 else dir
			var shit: LxHit = make_hit(LxHit.SOURCE_BOLT, float(b["splash_dmg"]), kdir, at_pos, 0.45, false, ctrl.super_bolts_pierce, wick, false, "bolt_blast")
			shit.set_meta(&"lx_contact", LxHurtShape.nearest(enemy, epos, at_pos))
			deliver_hit(wick, enemy, shit, at_pos, 0.0, 0.015)

	add_burst(at_pos, 0.20, 1.0)
	add_ring(at_pos, 3.0, splash_r, 0.22, LxFusionArt.C_LIME if int(b["frame"]) == 1 else LxFusionArt.C_GOLD, 1)
	add_sparks(at_pos, -dir, 6, LxFusionArt.C_CREAM, 28.0, 88.0, 0.20)
	add_sparks(at_pos, dir, 4, LxFusionArt.C_LIME, 24.0, 74.0, 0.22)
	burst_light(at_pos, 46.0, 0.92, 0.16)
	LxFusionAudio.play("super_explode", at_pos, true, -2.0, true)


func _tick_comets(dt: float, wick: LxWick, world_ctx: Node, enemies: Array) -> void:
	var i: int = comets.size() - 1
	while i >= 0:
		var c: Dictionary = comets[i]
		c["age"] = float(c["age"]) + dt
		if float(c["age"]) >= float(c["life"]):
			comets.remove_at(i)
			i -= 1
			continue
		var pos: Vector2 = c["pos"] as Vector2
		var dir: Vector2 = c["dir"] as Vector2
		if float(c["age"]) >= 0.09:
			var target_pos: Vector2 = _nearest_enemy_pos(wick, pos, enemies)
			if target_pos.is_finite():
				var want: Vector2 = (target_pos - pos).normalized()
				var ang_diff: float = wrapf(want.angle() - dir.angle(), -PI, PI)
				dir = dir.rotated(clampf(ang_diff, -COMET_TURN_RATE * dt, COMET_TURN_RATE * dt)).normalized()
				c["dir"] = dir
		var nxt: Vector2 = pos + dir * float(c["speed"]) * dt
		var tr: Array = c["trail"] as Array
		tr.append(pos)
		if tr.size() > 6:
			tr.pop_front()
		c["prev"] = pos

		var hit_e: Object = null
		var contact: Vector2 = nxt
		for e_var: Variant in enemies:
			if not is_instance_valid(e_var) or not (e_var is Object):
				continue
			var enemy: Object = e_var as Object
			if not wick.is_entity_alive(enemy):
				continue
			var epos: Vector2 = wick.get_entity_pos(enemy)
			var ht: float = LxHurtShape.seg_t(enemy, epos, wick.get_entity_radius(enemy, 8.0) + 4.5, pos, nxt, 3.0)
			if ht >= 0.0:
				hit_e = enemy
				contact = pos.lerp(nxt, ht)
				break

		if hit_e != null:
			var hit: LxHit = make_hit(LxHit.SOURCE_BOLT, float(c["dmg"]), dir, pos, 0.9, true, true, wick, false, "homing_comet")
			hit.set_meta(&"lx_contact", contact)
			deliver_hit(wick, hit_e, hit, contact, 0.03, 0.05)
			var sr: float = float(c["splash_r"])
			for e_var: Variant in enemies:
				if not is_instance_valid(e_var) or not (e_var is Object) or e_var == hit_e:
					continue
				var e2: Object = e_var as Object
				if not wick.is_entity_alive(e2):
					continue
				var ep2: Vector2 = wick.get_entity_pos(e2)
				if LxHurtShape.dist(e2, ep2, wick.get_entity_radius(e2, 8.0), contact) <= sr:
					var h2: LxHit = make_hit(LxHit.SOURCE_BOLT, 0.7, (ep2 - contact).normalized(), contact, 0.5, false, true, wick, false, "homing_comet")
					deliver_hit(wick, e2, h2, ep2, 0.0, 0.02)
			add_burst(contact, 0.22, 1.0)
			add_ring(contact, 3.0, sr + 4.0, 0.24, LxFusionArt.C_LIME, 2)
			add_sparks(contact, -dir, 7, LxFusionArt.C_LIME, 32.0, 92.0, 0.22)
			burst_light(contact, 54.0, 1.05, 0.18)
			LxFusionAudio.play("super_explode", contact, true, -0.5, true)
			comets.remove_at(i)
		elif not ctrl.sky_mode and wick.world_shot_blocked(world_ctx, pos, nxt):
			add_sparks(pos, -dir, 4, LxFusionArt.C_LIME, 20.0, 56.0, 0.16)
			comets.remove_at(i)
		else:
			c["pos"] = nxt
		i -= 1


func _tick_fires(dt: float, wick: LxWick, enemies: Array) -> void:
	var i: int = fires.size() - 1
	while i >= 0:
		var f: Dictionary = fires[i]
		f["age"] = float(f["age"]) + dt
		if float(f["age"]) >= float(f["life"]):
			fires.remove_at(i)
			i -= 1
			continue
		f["tick_cd"] = maxf(0.0, float(f["tick_cd"]) - dt)
		if float(f["tick_cd"]) <= 0.0:
			var fpos: Vector2 = f["pos"] as Vector2
			var hit_any: bool = false
			for e_var: Variant in enemies:
				if not is_instance_valid(e_var) or not (e_var is Object):
					continue
				var enemy: Object = e_var as Object
				if not wick.is_entity_alive(enemy):
					continue
				var epos: Vector2 = wick.get_entity_pos(enemy)
				if LxHurtShape.dist(enemy, epos, wick.get_entity_radius(enemy, 8.0), fpos) <= FIRE_RADIUS:
					var hit: LxHit = make_hit(LxHit.SOURCE_DASH, 0.75, (epos - fpos).normalized(), fpos, 0.5, false, true, wick, false, "fire_trail")
					deliver_hit(wick, enemy, hit, epos, 0.0, 0.015)
					hit_any = true
			if hit_any:
				f["tick_cd"] = FIRE_TICK_S
				add_sparks(fpos, Vector2.UP, 3, LxFusionArt.C_GOLD, 16.0, 48.0, 0.18)
		i -= 1


func _tick_nova(dt: float, wick: LxWick, _world_ctx: Node, enemies: Array, inters: Array) -> void:
	if nova_rays_t > 0.0:
		nova_rays_t = maxf(0.0, nova_rays_t - dt)
	if nova_windup_t <= 0.0:
		return
	nova_windup_t -= dt
	if nova_windup_t > 0.0:
		return
	stats["novas"] = int(stats["novas"]) + 1
	var c: Vector2 = wick.global_position + Vector2(0.0, -4.0)
	var rad: float = NOVA_RADIUS * (0.85 + 0.15 * nova_power)
	var dmg: float = 5.5 * nova_power
	nova_rays_origin = c
	nova_rays_t = 0.42
	for e_var: Variant in enemies:
		if not is_instance_valid(e_var) or not (e_var is Object):
			continue
		var enemy: Object = e_var as Object
		if not wick.is_entity_alive(enemy):
			continue
		var epos: Vector2 = wick.get_entity_pos(enemy)
		if LxHurtShape.dist(enemy, epos, wick.get_entity_radius(enemy, 8.0), c) <= rad:
			var kdir: Vector2 = (epos - c).normalized() if epos.distance_to(c) > 0.1 else wick.facing
			var hit: LxHit = make_hit(LxHit.SOURCE_SUNFLARE, dmg, kdir, c, 4.5, true, true, wick, true, "super_nova")
			deliver_hit(wick, enemy, hit, epos, 0.075, 0.18)
	for it_var: Variant in inters:
		if not is_instance_valid(it_var) or not (it_var is Object):
			continue
		var item: Object = it_var as Object
		if item.has_method("on_hit") and wick.get_entity_pos(item).distance_to(c) <= rad + wick.get_entity_radius(item, 8.0):
			item.call("on_hit", make_hit(LxHit.SOURCE_SUNFLARE, dmg, wick.facing, c, 4.0, true, true, wick, true, "super_nova"))
	add_burst(c, 0.34, 1.5)
	add_ring(c, 6.0, rad, 0.40, LxFusionArt.C_CREAM, 2)
	add_ring(c, 4.0, rad * 0.85, 0.36, LxFusionArt.C_LIME, 2)
	add_ring(c, 2.0, rad * 0.60, 0.30, LxFusionArt.C_GOLD, 2)
	add_sparks(c, Vector2.UP, 24, LxFusionArt.C_LIME, 45.0, 145.0, 0.38)
	burst_light(c, rad * 2.0, 1.70, 0.44)
	shake(0.22)
	wick.trigger_hitstop(0.075)
	LxFusionAudio.play("nova_release", c, false, 1.0)
	launch_comets(wick, 6, wick.facing)


func _tick_pickups(dt: float, wick: LxWick) -> void:
	var wpos: Vector2 = wick.global_position + Vector2(0.0, -5.0)
	var i: int = pickups.size() - 1
	while i >= 0:
		var p: Dictionary = pickups[i]
		p["age"] = float(p["age"]) + dt
		if float(p["age"]) >= float(p["life"]):
			pickups.remove_at(i)
			i -= 1
			continue
		var pos: Vector2 = p["pos"] as Vector2
		var vel: Vector2 = (p["vel"] as Vector2) * pow(0.08, dt)
		var to_w: Vector2 = wpos - pos
		var dist: float = to_w.length()
		if dist < 38.0 and float(p["age"]) > 0.14:
			vel += (to_w / maxf(dist, 0.1)) * 380.0 * dt
		pos += vel * dt
		p["pos"] = pos
		p["vel"] = vel
		if dist <= 12.0 and float(p["age"]) > 0.10:
			var gain: float = float(p["charge"])
			ctrl.add_charge(gain)
			stats["pickups_collected"] = int(stats["pickups_collected"]) + 1
			add_ring(wpos, 2.0, 14.0, 0.22, LxFusionArt.C_LIME, 1)
			add_sparks(wpos, Vector2.UP, 6, LxFusionArt.C_CREAM, 22.0, 64.0, 0.20)
			LxFusionAudio.play("pickup_knock", wpos, false, 0.5, true)
			ctrl.light_pickup_collected.emit(pos, gain)
			pickups.remove_at(i)
		i -= 1


func _tick_fx(dt: float) -> void:
	for arr: Array[Dictionary] in [bursts, rings]:
		for i: int in range(arr.size() - 1, -1, -1):
			arr[i]["age"] = float(arr[i]["age"]) + dt
			if float(arr[i]["age"]) >= float(arr[i]["life"]):
				arr.remove_at(i)
	for i: int in range(sparks.size() - 1, -1, -1):
		var s: Dictionary = sparks[i]
		s["age"] = float(s["age"]) + dt
		var v: Vector2 = s["vel"] as Vector2
		s["pos"] = (s["pos"] as Vector2) + v * dt
		s["vel"] = v * pow(0.10, dt)
		if float(s["age"]) >= float(s["life"]):
			sparks.remove_at(i)


func make_hit(
	src: String, dmg: float, dir: Vector2, origin: Vector2,
	wear: float, stag: bool, pierce: bool, wick: LxWick, cracks: bool, super_kind: String
) -> LxHit:
	var h: LxHit = LxHit.make(src, dmg, dir, origin, wear, stag, pierce, wick, cracks)
	h.set_meta(&"lx_super_lantern", true)
	h.set_meta(&"lx_super_kind", super_kind)
	return h


func deliver_hit(wick: LxWick, enemy: Object, hit: LxHit, contact: Vector2, hs: float, sh: float) -> int:
	var res: int = wick.apply_hit_to_entity(enemy, hit)
	var eff_hs: float = 0.0
	if hs > 0.0 and (_hitstop_cd <= 0.0 or hs >= 0.05):
		eff_hs = hs
		_hitstop_cd = maxf(_hitstop_cd, 0.22)
	var eff_sh: float = sh * (0.45 if LxHudFx.flash_reduced() else 1.0)
	wick.on_hit_landed(hit, res, contact, eff_hs, eff_sh)
	if res > 0 and str(hit.get_meta(&"lx_super_kind", "")) != "super_nova":
		ctrl.add_charge(4.5 if res == LxEnemyBrain.HitResult.KILLED else 2.2)
	ctrl.super_hit_landed.emit(enemy, hit, res, contact)
	return res


func _nearest_enemy_pos(wick: LxWick, from_pos: Vector2, enemies: Array) -> Vector2:
	var best: Vector2 = Vector2.INF
	var best_sq: float = 280.0 * 280.0
	for e_var: Variant in enemies:
		if not is_instance_valid(e_var) or not (e_var is Object):
			continue
		var enemy: Object = e_var as Object
		if not wick.is_entity_alive(enemy):
			continue
		var ep: Vector2 = wick.get_entity_pos(enemy) + Vector2(0.0, -6.0)
		var dsq: float = from_pos.distance_squared_to(ep)
		if dsq < best_sq:
			best_sq = dsq
			best = ep
	return best


func add_burst(at_pos: Vector2, life: float, scale_v: float = 1.0) -> void:
	if bursts.size() >= MAX_BURSTS:
		bursts.pop_front()
	bursts.append({"pos": at_pos, "age": 0.0, "life": life, "sc": scale_v})


func add_ring(at_pos: Vector2, r0: float, r1: float, life: float, col: Color, w: int = 1) -> void:
	if rings.size() >= MAX_RINGS:
		rings.pop_front()
	rings.append({"pos": at_pos, "r0": r0, "r1": r1, "age": 0.0, "life": life, "col": col, "w": w})


func add_sparks(at_pos: Vector2, base_dir: Vector2, count: int, col: Color, min_s: float, max_s: float, life: float) -> void:
	var dn: Vector2 = base_dir.normalized() if base_dir.length_squared() > 0.0001 else Vector2.RIGHT
	for _i: int in range(count):
		if sparks.size() >= MAX_SPARKS:
			sparks.pop_front()
		sparks.append({
			"pos": at_pos,
			"vel": dn.rotated(randf_range(-1.05, 1.05)) * randf_range(min_s, max_s),
			"age": 0.0, "life": life, "col": col,
		})


func burst_light(at_pos: Vector2, rad: float, intensity: float, dur: float) -> void:
	if _light_tick_n >= 2:
		return
	if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
		_light_tick_n += 1
		var sc: float = 0.62 if LxHudFx.flash_reduced() else 1.0
		LxDarknessLayer.active_instance.add_burst_light(at_pos, rad, intensity * sc, dur)


func shake(amount: float) -> void:
	var eff: float = amount * (0.45 if LxHudFx.flash_reduced() else 1.0)
	if Lx.camera != null and is_instance_valid(Lx.camera):
		Lx.camera.add_shake(eff)
