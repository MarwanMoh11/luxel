class_name LxLantern
extends Node2D
## Wick's lantern entity: IN_HAND, FLYING, HANGING (LURE anchor), RECALLING, CARRIED (stolen by Snatcher).
## Renders in the 20-colour Last Light palette with smooth glow and zip guide line when out.

enum State { IN_HAND, FLYING, HANGING, RECALLING, CARRIED }

const AUTO_RECALL_DISTANCE: float = 192.0
const AUTO_RECALL_THROW_MARGIN: float = 48.0
const DEFAULT_HANG_TIME: float = 2.0
## FEEL-13: the thrown or recalled lantern's hit pad around a target's body (was 3.5; a size, not aim assist).
const HIT_PAD: float = 5.5

const PAL_NIGHT: Color = Color("211a3b")
const PAL_DUSK: Color = Color("3d2c5c")
const PAL_CORAL: Color = Color("e2725b")
const PAL_APRICOT: Color = Color("f5a96a")
const PAL_GOLD: Color = Color("ffd98c")
const PAL_CREAM: Color = Color("fff4dc")

var state: State = State.IN_HAND
var pos: Vector2 = Vector2.ZERO
var prev_pos: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var dir: Vector2 = Vector2.RIGHT
var dist_traveled: float = 0.0
var max_range: float = 108.0
var hang_timer: float = 0.0
var hang_max: float = DEFAULT_HANG_TIME
var throw_speed: float = 360.0
var recall_speed: float = 440.0
var throw_damage: float = 2.0
var recall_damage: float = 2.0
var shield_wear: float = 2.0
var lure_radius: float = 135.0
var harmless_recall: bool = false

var carrier: Object = null
var hit_ids: Array[int] = []

var _owner_wick: LxWick = null
var _anim_t: float = 0.0
var _recall_start_dist: float = 0.0
var _recall_curve_sign: float = 1.0

func _ready() -> void: top_level = true; z_index = 2

func setup(p_wick: LxWick) -> void:
	_owner_wick = p_wick
	reset_to_hand(p_wick.global_position if p_wick != null else Vector2.ZERO)

func reset_to_hand(at_pos: Vector2) -> void:
	state = State.IN_HAND; pos = at_pos; prev_pos = at_pos; global_position = at_pos.round()
	vel = Vector2.ZERO; dist_traveled = 0.0; hang_timer = 0.0; harmless_recall = false
	_recall_start_dist = 0.0; carrier = null; hit_ids.clear(); queue_redraw()


func _has_lantern() -> bool: return Lx.state == null or Lx.state.has_lantern()
func is_in_hand() -> bool: return _has_lantern() and state == State.IN_HAND
func is_hanging() -> bool: return _has_lantern() and state == State.HANGING
func is_out() -> bool: return (not _has_lantern()) or state != State.IN_HAND
func is_lure_active() -> bool: return _has_lantern() and (state == State.FLYING or state == State.HANGING)


func get_light_radius() -> float:
	var scale_m: float = _owner_wick.light_scale if _owner_wick != null else 1.0
	if not _has_lantern():
		return 40.0 * scale_m
	var base_r: float = 96.0 if state == State.IN_HAND else (48.0 if state == State.CARRIED else 82.0)
	if state != State.CARRIED and _owner_wick != null and _owner_wick.move_lens != null and _owner_wick.move_lens.is_pulse_active():
		base_r = maxf(96.0, _owner_wick.move_lens.pulse_radius)
	elif state != State.CARRIED and is_lure_active():
		var has_lens: bool = (_owner_wick != null and _owner_wick.move_lens != null and _owner_wick.move_lens.unlocked) or (Lx.state != null and Lx.state.has_move("lens"))
		base_r = maxf(92.0, float(Lx.get_move_data("lens").get("hung_radius", 78.0))) if has_lens else 82.0
	var panes: LxPanes = LxPanes.current()
	if panes != null and not panes.equipped_ids().is_empty():
		base_r = panes.modify_stat("light_radius", base_r, {"wick": _owner_wick})
	return base_r * scale_m * float(get_meta(&"lx_pin_light", 1.0)) # D10: pinned / snuffed by the Keeper's pounce


func throw_out(
	from_pos: Vector2,
	p_dir: Vector2,
	p_speed: float,
	p_range: float,
	p_hang: float,
	p_recall_speed: float,
	p_throw_dmg: float,
	p_recall_dmg: float,
	p_wear: float,
	p_lure_r: float
) -> void:
	state = State.FLYING
	pos = from_pos
	prev_pos = from_pos
	global_position = from_pos.round()
	dir = p_dir.normalized() if p_dir.length_squared() > 0.0001 else Vector2.RIGHT
	throw_speed = p_speed
	vel = dir * throw_speed
	dist_traveled = 0.0
	max_range = p_range
	hang_max = p_hang
	hang_timer = p_hang
	recall_speed = p_recall_speed
	throw_damage = p_throw_dmg
	recall_damage = p_recall_dmg
	shield_wear = p_wear
	lure_radius = p_lure_r
	harmless_recall = false
	carrier = null
	hit_ids.clear()
	if Lx.events != null:
		Lx.events.lantern_thrown.emit(pos, dir)
	queue_redraw()


func _begin_recall_arc(wick: LxWick) -> void:
	_recall_start_dist = maxf(24.0, pos.distance_to(wick.global_position)) if wick != null else 64.0
	_recall_curve_sign = 1.0 if (dir.x + dir.y * 0.5 >= 0.0) else -1.0


func start_recall(wick: LxWick, world_ctx: Node, slam_radius: float = 18.0, hs: float = 0.085, sh: float = 0.14) -> void:
	if state != State.FLYING and state != State.HANGING:
		return
	state = State.RECALLING
	harmless_recall = false
	_begin_recall_arc(wick)
	hit_ids.clear()
	if Lx.events != null:
		Lx.events.lantern_recalled.emit(pos)
	if wick != null:
		wick.emit_sfx("lantern_recall", pos, true)
		wick.spawn_ring(pos, 2.0, slam_radius, 0.20, PAL_GOLD, 1.0)
		_emit_gust(pos, 52.0, 68.0)
		_burst_light(pos, 56.0, 1.20, 0.22)
		# Immediate 18 px recall-on-grab slam (catches diving/wrestling Snatchers and nearby foes)
		var enemies: Array = wick.world_get_enemies(world_ctx)
		for e_var: Variant in enemies:
			if not is_instance_valid(e_var) or not (e_var is Object):
				continue
			var enemy: Object = e_var as Object
			if not wick.is_entity_alive(enemy):
				continue
			var epos: Vector2 = wick.get_entity_pos(enemy)
			if LxHurtShape.dist(enemy, epos, 0.0, pos) <= slam_radius: # the slam reaches the drawn body
				var eid: int = enemy.get_instance_id()
				hit_ids.append(eid)
				var kdir: Vector2 = (epos - pos).normalized() if epos.distance_to(pos) > 0.1 else (wick.global_position - pos).normalized()
				var hit: LxHit = LxHit.make(
					LxHit.SOURCE_RECALL, recall_damage, kdir, pos,
					shield_wear, true, false, wick, false
				)
				hit.set_meta(&"lx_contact", LxHurtShape.nearest(enemy, epos, pos))
				var res: int = wick.apply_hit_to_entity(enemy, hit)
				wick.on_hit_landed(hit, res, hit.get_meta(&"lx_contact") as Vector2, hs, sh)
		# Pull-ring / recall-sensitive interactables at lantern anchor position
		var r_inters: Array = wick.world_get_interactables(world_ctx)
		var pull_dir: Vector2 = (wick.global_position - pos).normalized() if wick.global_position.distance_to(pos) > 0.5 else -dir
		for it_v: Variant in r_inters:
			if is_instance_valid(it_v) and it_v is Object and (it_v as Object).has_method("on_lantern_pull"):
				var item_p: Object = it_v as Object
				if wick.get_entity_pos(item_p).distance_to(pos) <= wick.get_entity_radius(item_p, 10.0) + slam_radius:
					item_p.call("on_lantern_pull", pull_dir, "recall")


func catch_by_wick(wick: LxWick) -> void:
	state = State.IN_HAND
	vel = Vector2.ZERO
	carrier = null
	harmless_recall = false
	hit_ids.clear()
	if wick != null:
		pos = wick.global_position
		prev_pos = pos
		global_position = pos.round()
		wick.catch_anim_t = 0.22
		var isl_c: int = Lx.state.island_id if Lx.state != null else 1
		var c_gl: Color = LxBiomePalette.col(isl_c, "glow")
		wick.spawn_ring(pos, 2.0, 9.0, 0.16, PAL_CREAM, 1.0)
		wick.spawn_ring(pos, 3.0, 12.0, 0.19, c_gl, 1.0)
		wick.spawn_sparks(pos, Vector2.UP, 4, PAL_CREAM, 14.0, 42.0, 0.18)
		wick.spawn_sparks(pos, Vector2.UP, 3, c_gl, 18.0, 48.0, 0.20)
		_emit_gust(pos, 32.0, 38.0)
		if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("add_kick"):
			var kdir_c: Vector2 = -dir if dir.length_squared() > 0.0001 else Vector2.LEFT
			Lx.camera.call("add_kick", kdir_c, 1.0)
		wick.emit_sfx("lantern_catch", pos, false)
	if Lx.events != null:
		Lx.events.lantern_caught.emit(pos)
	queue_redraw()


func on_grabbed(thief: Object) -> void:
	state = State.CARRIED
	carrier = thief
	vel = Vector2.ZERO
	hit_ids.clear()
	if thief != null and is_instance_valid(thief):
		if _owner_wick != null:
			pos = _owner_wick.get_entity_pos(thief)
		elif thief is Node2D:
			pos = (thief as Node2D).global_position
		else:
			var pv: Variant = thief.get("pos")
			if pv is Vector2:
				pos = pv as Vector2
		global_position = pos.round()
	if _owner_wick != null:
		_owner_wick.spawn_ring(pos, 2.0, 18.0, 0.28, PAL_CORAL, 1.5)
		_owner_wick.spawn_sparks(pos, Vector2.UP, 8, PAL_GOLD, 25.0, 85.0, 0.24)
		_owner_wick.emit_sfx("magpie_grab", pos, true)
	if Lx.events != null:
		Lx.events.lantern_stolen.emit(thief, pos)
	queue_redraw()


func on_dropped(at_pos: Vector2) -> void:
	carrier = null
	state = State.HANGING
	pos = at_pos
	prev_pos = at_pos
	global_position = at_pos.round()
	vel = Vector2.ZERO
	var tdata: Dictionary = Lx.get_move_data("throw")
	hang_max = float(tdata.get("hang_time", DEFAULT_HANG_TIME))
	hang_timer = hang_max
	harmless_recall = false
	hit_ids.clear()
	if _owner_wick != null:
		var isl_dr: int = Lx.state.island_id if Lx.state != null else 1
		_owner_wick.spawn_ring(pos, 3.0, 22.0, 0.30, PAL_GOLD, 2.0)
		_owner_wick.spawn_ring(pos, 5.0, 28.0, 0.34, LxBiomePalette.col(isl_dr, "glow"), 1.0)
		_owner_wick.spawn_sparks(pos, Vector2.UP, 12, PAL_GOLD, 30.0, 95.0, 0.28)
		_owner_wick.trigger_hitstop(0.085)
		_owner_wick.trigger_shake(0.12)
		_emit_gust(pos, 56.0, 72.0)
		_burst_light(pos, 68.0, 1.38, 0.30)
		_owner_wick.emit_sfx("magpie_drop", pos, true)
	if Lx.events != null:
		Lx.events.lantern_dropped.emit(pos)
	queue_redraw()


func on_perched_loss() -> void:
	if state != State.CARRIED: return
	carrier = null; state = State.RECALLING; harmless_recall = true; _begin_recall_arc(_owner_wick); hit_ids.clear()
	if Lx.events != null: Lx.events.lantern_perched_loss.emit(pos)
	if _owner_wick != null:
		_owner_wick.emit_sfx("magpie_perch_loss", pos, false)
		_owner_wick.on_lantern_lost(pos, "perched_loss")
	queue_redraw()

func on_struck() -> void:
	if state != State.FLYING and state != State.HANGING: return
	state = State.RECALLING; harmless_recall = true; _begin_recall_arc(_owner_wick); hit_ids.clear()
	if Lx.events != null: Lx.events.lantern_struck.emit(pos)
	if _owner_wick != null: _owner_wick.on_lantern_lost(pos, "struck")
	queue_redraw()


func tick_sim(dt: float, wick: LxWick, world_ctx: Node) -> void:
	_owner_wick = wick
	_anim_t += dt
	prev_pos = pos
	if wick == null:
		return
	if not _has_lantern():
		state = State.IN_HAND
		vel = Vector2.ZERO
		pos = _find_pickup_pos(wick, world_ctx)
		prev_pos = pos
		global_position = pos.round()
		queue_redraw()
		return

	match state:
		State.IN_HAND:
			pos = wick.global_position
			vel = Vector2.ZERO
		State.FLYING:
			if LxFields.has_fields():
				var fa: Vector2 = LxFields.accel_at(pos, "lantern")
				if fa.length_squared() > 0.01:
					var lv: Vector2 = dir * throw_speed + fa * dt
					if lv.length_squared() > 1.0:
						dir = lv.normalized()
			var step_d: float = throw_speed * dt
			var nxt: Vector2 = pos + dir * step_d
			if wick.world_lantern_blocked(world_ctx, pos, nxt):
				_land_hanging(wick)
			else:
				pos = nxt
				vel = dir * throw_speed
				dist_traveled += step_d
				_sweep_hits(wick, world_ctx, dir, LxHit.SOURCE_THROW, throw_damage)
				if state == State.FLYING and dist_traveled >= max_range:
					_land_hanging(wick)
		State.HANGING:
			vel = Vector2.ZERO
			hang_timer -= dt
			if not wick.is_zipping():
				var distance_sq: float = wick.global_position.distance_squared_to(pos)
				var recall_distance: float = maxf(AUTO_RECALL_DISTANCE, max_range + AUTO_RECALL_THROW_MARGIN)
				var beyond_recall_distance: bool = distance_sq >= recall_distance * recall_distance
				if hang_timer < hang_max - 0.15 and distance_sq <= 8.0 * 8.0:
					catch_by_wick(wick)
				elif hang_timer <= 0.0 or (beyond_recall_distance and not _is_on_hook(wick, world_ctx)):
					state = State.RECALLING
					harmless_recall = false
					_begin_recall_arc(wick)
					hit_ids.clear()
					if Lx.events != null:
						Lx.events.lantern_recalled.emit(pos)
					wick.emit_sfx("lantern_recall", pos, true)
		State.RECALLING:
			var to_w: Vector2 = wick.global_position - pos
			var dlen: float = to_w.length()
			if dlen <= 6.0:
				catch_by_wick(wick)
			else:
				var rdir: Vector2 = to_w / dlen
				var step: float = minf(recall_speed * dt, dlen)
				var u_arc: float = clampf(dlen / maxf(_recall_start_dist, 24.0), 0.0, 1.0)
				var arc_env: float = sin(u_arc * PI) * clampf((dlen - 8.0) / 18.0, 0.0, 1.0)
				var perp := Vector2(-rdir.y, rdir.x) * _recall_curve_sign
				var move_dir: Vector2 = (rdir + perp * (0.28 * arc_env)).normalized()
				pos += (rdir * step) if dlen <= step + 6.0 else (move_dir * step)
				vel = move_dir * recall_speed
				if not harmless_recall:
					_sweep_hits(wick, world_ctx, move_dir, LxHit.SOURCE_RECALL, recall_damage)
		State.CARRIED:
			vel = Vector2.ZERO
			var alive_c: bool = carrier != null and is_instance_valid(carrier) and wick.is_entity_alive(carrier)
			var still_c: bool = alive_c and (not (carrier.get("carrying_lantern") is bool) or bool(carrier.get("carrying_lantern")))
			if still_c: pos = wick.get_entity_pos(carrier)
			else: carrier = null; state = State.RECALLING; harmless_recall = false; _begin_recall_arc(wick); hit_ids.clear()

	global_position = pos.round()

	# Notify nearby interactables of lantern light (braziers, Lens phantom reveals).
	if is_out():
		var isl_s: int = Lx.state.island_id if Lx.state != null else 1
		wick.spawn_sparks(pos, Vector2.UP, 1, LxBiomePalette.col(isl_s, "hi"), 4.0, 14.0, 0.16)
	_notify_light(wick, world_ctx)
	queue_redraw()


func _is_on_hook(wick: LxWick, world_ctx: Node) -> bool:
	for item: Variant in wick.world_get_interactables(world_ctx):
		if is_instance_valid(item) and item is LxLanternHook:
			var hook: LxLanternHook = item as LxLanternHook
			if hook.active and hook.hooked and hook.pos.is_equal_approx(pos):
				return true
	return false


func _land_hanging(wick: LxWick) -> void:
	state = State.HANGING
	vel = Vector2.ZERO
	hang_timer = hang_max
	if Lx.events != null:
		Lx.events.lantern_hung.emit(pos)
	var isl_l: int = Lx.state.island_id if Lx.state != null else 1
	wick.spawn_ring(pos, 2.0, 12.0, 0.22, LxBiomePalette.col(isl_l, "glow"), 1.0)
	_emit_gust(pos, 44.0, 56.0)
	_burst_light(pos, 52.0, 1.12, 0.20)
	wick.emit_sfx("lantern_land", pos, true)


func _burst_light(at_pos: Vector2, rad: float, intensity: float, dur: float) -> void:
	if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
		var eff_i: float = intensity * (0.62 if LxHudFx.flash_reduced() else 1.0)
		LxDarknessLayer.active_instance.add_burst_light(at_pos, rad, eff_i, dur)


func _emit_gust(at_pos: Vector2, rad: float, strength: float) -> void:
	if Lx.world != null and is_instance_valid(Lx.world):
		var amb: Variant = Lx.world.get("_ambient_life")
		if is_instance_valid(amb) and amb is Object and (amb as Object).has_method("_gust_particles"):
			(amb as Object).call("_gust_particles", at_pos, rad, strength)


func _sweep_hits(wick: LxWick, world_ctx: Node, move_dir: Vector2, hit_source: String, dmg: float) -> void:
	var tdata: Dictionary = Lx.get_move_data("throw")
	var hs: float = float(tdata.get("hitstop", 0.085))
	var sh: float = float(tdata.get("shake", 0.14))

	var enemies: Array = wick.world_get_enemies(world_ctx)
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
		var pad: float = 8.0 if (state == State.RECALLING and wick.is_snatcher_entity(enemy)) else HIT_PAD
		var lt: float = LxHurtShape.seg_t(enemy, epos, erad + pad, prev_pos, pos, minf(pad, 5.0)) # the drawn body, not just the feet
		if lt < 0.0:
			continue

		hit_ids.append(eid)
		if state == State.FLYING and enemy.has_method("try_catch_lantern"):
			if bool(enemy.call("try_catch_lantern", self)):
				return

		var hit: LxHit = LxHit.make(
			hit_source, dmg, move_dir, epos - move_dir * 10.0,
			shield_wear, true, false, wick, false
		)
		hit.set_meta(&"lx_contact", prev_pos.lerp(pos, lt))
		var res: int = wick.apply_hit_to_entity(enemy, hit)
		wick.on_hit_landed(hit, res, prev_pos.lerp(pos, lt), hs, sh)
		if res == 0 and state == State.FLYING:
			var back: Vector2 = pos - move_dir * 6.0
			if not wick.world_lantern_blocked(world_ctx, pos, back):
				pos = back
			wick.spawn_ring(pos, 2.0, 12.0, 0.18, LxWick.PAL_STONE, 1.2)
			state = State.HANGING
			vel = Vector2.ZERO
			hang_max = 0.6
			hang_timer = 0.6
			return

	# Biome mechanics, overworld setpieces, micro-discoveries, dungeon twists & boss/mini-boss sanctum features
	if LxBiomeMechanics.active_instance != null and is_instance_valid(LxBiomeMechanics.active_instance):
		LxBiomeMechanics.active_instance.try_hit_biome_target(prev_pos, pos, move_dir, wick)

	# Interactables (distant braziers, switches, bells)
	var inters: Array = wick.world_get_interactables(world_ctx)
	for it_var: Variant in inters:
		if not is_instance_valid(it_var) or not (it_var is Object):
			continue
		var item: Object = it_var as Object
		if not item.has_method("on_hit"):
			continue
		var iid: int = item.get_instance_id()
		if hit_ids.has(iid):
			continue
		var ipos: Vector2 = wick.get_entity_pos(item)
		var irad: float = wick.get_entity_radius(item, 8.0)
		if Geometry2D.get_closest_point_to_segment(ipos, prev_pos, pos).distance_to(ipos) <= irad + 3.5:
			hit_ids.append(iid)
			var hit_i: LxHit = LxHit.make(hit_source, dmg, move_dir, pos, shield_wear, true, false, wick, false)
			var consumed: Variant = item.call("on_hit", hit_i)
			if consumed is bool and bool(consumed) and str(item.get("kind")) == "obsidian_seal" and Lx.state != null and Lx.state.has_move("sunflare"):
				var emax: float = Lx.state.get_effective_ember_max()
				var was_full: bool = wick.ember >= emax - 0.001
				wick.ember = minf(emax, wick.ember + 22.0)
				if not was_full and wick.ember >= emax - 0.001:
					wick.spawn_ring(wick.global_position, 3.0, 18.0, 0.28, PAL_GOLD, 1.5)
					wick.emit_sfx("beam_ready", wick.global_position, false)
				wick.spawn_sparks(ipos, -move_dir, 6, PAL_GOLD, 30.0, 85.0, 0.20)


func _find_pickup_pos(wick: LxWick, world_ctx: Node) -> Vector2:
	for it_var: Variant in wick.world_get_interactables(world_ctx):
		if is_instance_valid(it_var) and it_var is Object:
			var item: Object = it_var as Object
			if str(item.get("kind")) == "lantern_pickup" and item.get("active") == true:
				return wick.get_entity_pos(item)
	return Vector2(-9999.0, -9999.0)


func _notify_light(wick: LxWick, world_ctx: Node) -> void:
	if not _has_lantern(): return
	var rad: float = get_light_radius()
	var src_tag: String = "lantern_hung" if is_lure_active() else ("lantern_recall" if state == State.RECALLING else "lantern_hand")
	var hand_tag: bool = src_tag == "lantern_hand"
	for it_var: Variant in wick.world_get_interactables(world_ctx):
		if not is_instance_valid(it_var): continue
		if it_var is LxInteractable:
			var it: LxInteractable = it_var as LxInteractable
			var max_d: float = 28.0 if (hand_tag and it.kind == "brazier") else (rad + it.radius)
			if it.pos.distance_squared_to(pos) > max_d * max_d: continue
			var pad_i: float = (it.radius + 2.0) if it.blocks_sight() else 2.0
			if not wick.world_has_clear_view(world_ctx, pos, it.pos, pad_i): continue
			it.on_light(rad, src_tag)
		elif it_var is Object and (it_var as Object).has_method("on_light"):
			var item: Object = it_var as Object
			var ipos: Vector2 = wick.get_entity_pos(item)
			var irad: float = wick.get_entity_radius(item, 0.0)
			var max_d2: float = 28.0 if (hand_tag and str(item.get("kind")) == "brazier") else (rad + irad)
			if ipos.distance_squared_to(pos) > max_d2 * max_d2: continue
			var pad_o: float = irad + 2.0 if (item.has_method("blocks_sight") and bool(item.call("blocks_sight"))) else 2.0
			if not wick.world_has_clear_view(world_ctx, pos, ipos, pad_o): continue
			item.call("on_light", rad, src_tag)

	for e_var: Variant in wick.world_get_enemies(world_ctx):
		if not is_instance_valid(e_var) or not (e_var is Object): continue
		var enemy: Object = e_var as Object
		if not enemy.has_method("on_light"): continue
		if enemy is LxEnemyBrain and not (enemy as LxEnemyBrain).is_alive(): continue
		if not (enemy is LxEnemyBrain) and enemy.has_method("is_dead") and bool(enemy.call("is_dead")): continue
		var epos: Vector2 = wick.get_entity_pos(enemy)
		var erad: float = wick.get_entity_radius(enemy, 8.0)
		var er: float = rad + erad
		if epos.distance_squared_to(pos) <= er * er and wick.world_has_clear_view(world_ctx, pos, epos, erad + 2.0):
			var arity: int = wick.get_method_arity(enemy, "on_light")
			if arity >= 3: enemy.call("on_light", rad, pos, src_tag)
			elif arity == 2: enemy.call("on_light", rad, src_tag)
			else: enemy.call("on_light", rad)


func get_flame_color() -> Color:
	if Lx.state != null:
		var cname: String = str(Lx.state.story_flags.get("cosmetic:flame", "gold")).strip_edges().to_lower()
		if not cname.is_empty() and LxPalette.is_valid_color(cname):
			return LxPalette.color(cname, "gold")
	return PAL_GOLD


func _draw() -> void:
	if state == State.IN_HAND or not _has_lantern():
		return
	var flash_red: bool = Lx.save != null and bool(Lx.save.settings.get("flash_reduction", false))
	var pulse: float = (0.95 + 0.04 * sin(_anim_t * 5.0)) if flash_red else (0.90 + 0.10 * sin(_anim_t * 7.5))
	var bob_y: float = roundf(sin(_anim_t * 5.0) * 1.5) if state == State.HANGING else 0.0
	var center := Vector2(0.0, -5.0 + bob_y)

	# Soft ground contact shadow oval below the hovering/flying lantern
	if state != State.CARRIED:
		var sh_c := Vector2(0.0, 2.0)
		var sh_col := Color(LxWick.PAL_VOID, 0.34 - maxf(0.0, -bob_y) * 0.04)
		draw_rect(Rect2(sh_c + Vector2(-2.0, -1.0), Vector2(4.0, 1.0)), sh_col)
		draw_rect(Rect2(sh_c + Vector2(-3.0, 0.0), Vector2(6.0, 1.0)), sh_col)
		draw_rect(Rect2(sh_c + Vector2(-2.0, 1.0), Vector2(4.0, 1.0)), sh_col)

	# Luminous golden thread of gliding lantern beads from Wick when zippable/recalling (urgent coral when stolen)
	if (is_lure_active() or state == State.CARRIED or state == State.RECALLING) and _owner_wick != null and is_instance_valid(_owner_wick):
		var rel_wick: Vector2 = (_owner_wick.global_position - global_position).round()
		var t_a: Vector2 = center if state == State.RECALLING else rel_wick + Vector2(0.0, -5.0)
		var t_b: Vector2 = rel_wick + Vector2(0.0, -5.0) if state == State.RECALLING else center
		LxLanternDraw.tether(self, t_a, t_b, flash_red, state == State.CARRIED, _anim_t, global_position)

	var isl_id: int = Lx.state.island_id if Lx.state != null else 1
	var flame_col: Color = get_flame_color()
	var custom_flame: bool = flame_col != PAL_GOLD
	var glow_col: Color = PAL_CORAL if state == State.CARRIED else (flame_col if custom_flame else LxBiomePalette.col(isl_id, "glow"))
	var hi_col: Color = PAL_CORAL if state == State.CARRIED else (flame_col if custom_flame else LxBiomePalette.col(isl_id, "hi"))
	var glow_sc: float = 0.78 if flash_red else 1.0
	draw_circle(center, 15.0 * pulse, Color(glow_col, 0.13 * glow_sc))
	draw_circle(center, 9.0 * pulse, Color(hi_col, 0.16 * glow_sc))
	if (state == State.FLYING or state == State.RECALLING) and vel.length_squared() > 400.0:
		var v_ang: float = (-vel).angle()
		draw_arc(center, 8.5, v_ang - 0.85, v_ang + 0.85, 10, Color(glow_col, 0.62 * glow_sc), 1.0)
		draw_arc(center, 11.0, v_ang - 0.55, v_ang + 0.55, 8, Color(PAL_CREAM, 0.46 * glow_sc), 1.0)

	# Hang timer arc (shifts coral in final 1.1s before auto-recall) + 2 orbiting rising candlelight motes
	if state == State.HANGING and hang_max > 0.05:
		var frac: float = clampf(hang_timer / hang_max, 0.0, 1.0)
		var urgent_arc: bool = hang_timer <= 1.1 # the last second turns the arc coral, steady and 1 px (D3_UI.md)
		draw_arc(center, 7.5, -PI * 0.5, -PI * 0.5 + TAU * frac, 20, Color(PAL_CORAL if urgent_arc else flame_col, 0.85 if urgent_arc else 0.72), 1.0)
		for mi: int in range(2):
			var m_ph: float = fmod(_anim_t * 0.72 + float(mi) * 0.5, 1.0)
			var m_ang: float = _anim_t * 1.85 + float(mi) * PI
			var m_pos: Vector2 = (center + Vector2(cos(m_ang) * 9.0, 2.0 - m_ph * 11.0)).round()
			var m_col: Color = PAL_CREAM if mi == 0 else glow_col
			draw_rect(Rect2(m_pos, Vector2(1.0, 1.0)), Color(m_col, sin(m_ph * PI) * (0.65 if flash_red else 0.90)))
		if Lx.state != null and Lx.state.has_move("lens"):
			var l_spin: float = _anim_t * (0.55 if flash_red else 1.25)
			for li: int in range(6):
				var la: float = l_spin + float(li) * (TAU / 6.0)
				var lp: Vector2 = (center + Vector2(cos(la) * 11.5, sin(la) * 11.5)).round()
				var lkey: String = ("coral" if (li % 2 == 0) else "ice") if urgent_arc else ("ice" if li % 2 == 0 else "sky")
				draw_rect(Rect2(lp, Vector2(1.0, 1.0)), LxPalette.PAL[lkey])
	if state == State.HANGING or state == State.FLYING:
		LxWickEvolution.draw_lantern_constellation(self, center, _anim_t, flash_red)

	# Sculpted miniature Last Light Brass Lantern (curved bail, iron hood, 4 brass struts, flame, finial)
	draw_rect(Rect2(center + Vector2(-1.0, -7.0), Vector2(2.0, 1.0)), PAL_GOLD)
	draw_rect(Rect2(center + Vector2(-2.0, -6.0), Vector2(1.0, 1.0)), PAL_APRICOT)
	draw_rect(Rect2(center + Vector2(1.0, -6.0), Vector2(1.0, 1.0)), PAL_APRICOT)
	draw_rect(Rect2(center + Vector2(-2.0, -5.0), Vector2(4.0, 1.0)), PAL_NIGHT)
	draw_rect(Rect2(center + Vector2(-1.0, -5.0), Vector2(2.0, 1.0)), PAL_DUSK)
	draw_rect(Rect2(center + Vector2(-4.0, -4.0), Vector2(8.0, 1.0)), PAL_NIGHT)
	draw_rect(Rect2(center + Vector2(-3.0, -4.0), Vector2(6.0, 1.0)), PAL_DUSK)
	draw_rect(Rect2(center + Vector2(-4.0, -3.0), Vector2(8.0, 6.0)), PAL_NIGHT)
	draw_rect(Rect2(center + Vector2(-3.0, -3.0), Vector2(6.0, 6.0)), flame_col if custom_flame else PAL_APRICOT)
	draw_rect(Rect2(center + Vector2(-2.0, -2.0), Vector2(4.0, 4.0)), flame_col)
	var sway_x: float = 0.0 if flash_red else roundf(sin(_anim_t * 6.5) * 0.65)
	draw_rect(Rect2(center + Vector2(-1.0 + sway_x, -1.0), Vector2(2.0, 2.0)), PAL_CREAM)
	draw_rect(Rect2(center + Vector2(sway_x, -2.0), Vector2(1.0, 1.0)), Color(PAL_CREAM, 0.84))
	# Four thin vertical brass cage struts (outer rim + inner mullions)
	draw_rect(Rect2(center + Vector2(-4.0, -2.0), Vector2(1.0, 4.0)), PAL_APRICOT)
	draw_rect(Rect2(center + Vector2(3.0, -2.0), Vector2(1.0, 4.0)), PAL_APRICOT)
	draw_rect(Rect2(center + Vector2(-4.0, -1.0), Vector2(1.0, 2.0)), PAL_GOLD)
	draw_rect(Rect2(center + Vector2(3.0, -1.0), Vector2(1.0, 2.0)), PAL_GOLD)
	draw_rect(Rect2(center + Vector2(-2.0, -3.0), Vector2(1.0, 6.0)), Color(PAL_CORAL, 0.54))
	draw_rect(Rect2(center + Vector2(1.0, -3.0), Vector2(1.0, 6.0)), Color(PAL_CORAL, 0.54))
	# Base plinth + tiny brass finial
	draw_rect(Rect2(center + Vector2(-3.0, 3.0), Vector2(6.0, 1.0)), PAL_NIGHT)
	draw_rect(Rect2(center + Vector2(-2.0, 3.0), Vector2(4.0, 1.0)), PAL_DUSK)
	draw_rect(Rect2(center + Vector2(-1.0, 4.0), Vector2(2.0, 1.0)), PAL_APRICOT)
	draw_rect(Rect2(center + Vector2(0.0, 4.0), Vector2(1.0, 1.0)), PAL_GOLD)
