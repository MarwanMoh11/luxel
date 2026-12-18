class_name LxSuperLantern
extends Node
## The Super Lantern controller for the final Keeper fight (ground and sky).
## Public API published in docs/fullgame/opengame/notes/FINALE_FUSION.md.
## Plugs into LxWick cleanly via LxSuperMoves without editing wick.gd, hides Pip inside
## the reborn lantern via LxFusionPipHide, and exposes boss-fight hooks for SKYFALL:
##   - Sun Bomb Maw Swallow (meta `swallows_sun_bomb`, signals `sun_bomb_swallowed` / `sun_bomb_detonated`)
##   - Swallowed-Light Pickup Knock-Out (`super_hit_landed`, `spawn_light_pickup`, `add_charge`, `drain_charge`)
##   - Sustained Beam Clash (`set_beam_clash_mode`, `get_beam_push`, `set_clash_point`)
##   - Snuff-Wave Safe Light Pools (`get_safe_light_pools`)

signal sun_bomb_swallowed(enemy: Object, bomb_pos: Vector2)
signal sun_bomb_detonated(pos: Vector2, radius: float, inside_enemy: Object)
signal super_hit_landed(enemy: Object, hit: LxHit, result: int, contact: Vector2)
signal light_pickup_collected(pos: Vector2, charge_gain: float)
signal beam_clash_pulse(push_power: float)

const DrawScript := preload("res://luxel/finale/fusion/super_draw.gd")

static var _inst: LxSuperLantern = null

var super_bolts_pierce: bool = true
var sky_mode: bool = false
var super_charge: float = 100.0
var sim: LxSuperSim = LxSuperSim.new()

var _wick: LxWick = null
var _clock: float = 0.0
var _orig_moves: Dictionary = {}
var _orig_light_scale: float = 1.0
var _layer: CanvasLayer = null
var _draw_node: Node2D = null

var _beam_clash_on: bool = false
var _clash_point: Vector2 = Vector2.ZERO
var _clash_advantage: float = 0.5
var _clash_mash_bonus: float = 0.0
var _clash_hold_t: float = 0.0
var _clash_spark_cd: float = 0.0


static func enable(wick: LxWick) -> LxSuperLantern:
	if wick == null or not is_instance_valid(wick):
		return null
	if _inst != null and is_instance_valid(_inst) and _inst._wick == wick:
		return _inst
	if _inst != null and is_instance_valid(_inst):
		disable(_inst._wick)
	var ctrl := LxSuperLantern.new()
	ctrl.name = "LxSuperLantern"
	ctrl._wick = wick
	_inst = ctrl
	wick.add_child(ctrl)
	ctrl._attach()
	return ctrl


static func disable(wick: LxWick = null) -> void:
	var target: LxSuperLantern = _inst
	if target == null or not is_instance_valid(target):
		_inst = null
		return
	if wick != null and target._wick != wick:
		return
	target._detach()
	_inst = null
	target.queue_free()


static func is_enabled(wick: LxWick = null) -> bool:
	if _inst == null or not is_instance_valid(_inst):
		return false
	return wick == null or _inst._wick == wick


static func current() -> LxSuperLantern:
	return _inst if (_inst != null and is_instance_valid(_inst)) else null


func _attach() -> void:
	if _wick == null or not is_instance_valid(_wick):
		return
	sim.ctrl = self
	sim.clear()
	super_charge = 100.0
	sky_mode = LxFinale.flag(LxFinale.FLAG_SKY)
	LxFusionAudio.ensure(self)
	if _wick.lantern != null:
		_wick.lantern.reset_to_hand(_wick.global_position)
	_orig_light_scale = _wick.light_scale
	_wick.set_light_scale(maxf(_orig_light_scale, 1.28))
	LxFusionPipHide.hide_for(_wick)

	# Save originals & install Super Lantern move overrides
	_orig_moves = {
		"bolt": _wick.move_bolt,
		"throw": _wick.move_throw,
		"dash": _wick.move_dash,
		"beam": _wick.move_beam,
		"sunflare": _wick.move_sunflare,
	}
	var sb := LxSuperMoves.SuperBolt.new()
	sb.ctrl = self
	_wick.move_bolt = sb
	_wick.register_move(sb, "bolt")
	sb.unlocked = true

	var st := LxSuperMoves.SuperThrow.new()
	st.ctrl = self
	st.set_world_ctx(_wick._world_ctx)
	_wick.move_throw = st
	_wick.move_zip = st
	_wick.register_move(st, "throw")
	st.unlocked = true

	var sd := LxSuperMoves.SuperDash.new()
	sd.ctrl = self
	_wick.move_dash = sd
	_wick.register_move(sd, "dash")
	sd.unlocked = true
	sd.charges_left = 2

	var sbm := LxSuperMoves.SuperBeam.new()
	sbm.ctrl = self
	sbm.set_world_ctx(_wick._world_ctx)
	_wick.move_beam = sbm
	_wick.register_move(sbm, "beam")
	sbm.unlocked = true

	var sn := LxSuperMoves.SuperNova.new()
	sn.ctrl = self
	sn.set_world_ctx(_wick._world_ctx)
	_wick.move_sunflare = sn
	_wick.register_move(sn, "sunflare")
	sn.unlocked = true

	# World-space pixel-grid overlay above night veil
	_layer = CanvasLayer.new()
	_layer.name = "LxSuperLanternLayer"
	_layer.layer = 7
	_layer.follow_viewport_enabled = true
	add_child(_layer)
	_draw_node = DrawScript.new() as Node2D
	_draw_node.name = "SuperDraw"
	_draw_node.set("ctrl", self)
	_layer.add_child(_draw_node)


func _detach() -> void:
	LxFusionAudio.set_beam_loop(false, 0.0)
	_beam_clash_on = false
	sim.clear()
	if _wick != null and is_instance_valid(_wick):
		if _orig_moves.has("bolt") and _orig_moves["bolt"] is LxMoveBolt:
			_wick.move_bolt = _orig_moves["bolt"] as LxMoveBolt
			_wick.register_move(_wick.move_bolt, "bolt")
		if _orig_moves.has("throw") and _orig_moves["throw"] is LxMoveThrow:
			_wick.move_throw = _orig_moves["throw"] as LxMoveThrow
			_wick.move_zip = _wick.move_throw
			_wick.register_move(_wick.move_throw, "throw")
		if _orig_moves.has("dash") and _orig_moves["dash"] is LxMoveDash:
			_wick.move_dash = _orig_moves["dash"] as LxMoveDash
			_wick.register_move(_wick.move_dash, "dash")
		if _orig_moves.has("beam") and _orig_moves["beam"] is LxMoveBeam:
			_wick.move_beam = _orig_moves["beam"] as LxMoveBeam
			_wick.register_move(_wick.move_beam, "beam")
		if _orig_moves.has("sunflare") and _orig_moves["sunflare"] is LxMoveSunflare:
			_wick.move_sunflare = _orig_moves["sunflare"] as LxMoveSunflare
			_wick.register_move(_wick.move_sunflare, "sunflare")
		_wick.set_light_scale(_orig_light_scale)
		LxFusionPipHide.restore_for(_wick)
	_orig_moves.clear()
	if _layer != null and is_instance_valid(_layer):
		_layer.queue_free()
	_layer = null
	_draw_node = null


func _exit_tree() -> void:
	LxFusionAudio.set_beam_loop(false, 0.0)
	if _inst == self:
		_inst = null


# ---- Public API (SKYFALL & tests) ---------------------------------------------------------------

func set_sky_mode(on: bool) -> void:
	sky_mode = on


func set_beam_clash_mode(active: bool, target_pos: Vector2 = Vector2.ZERO) -> void:
	_beam_clash_on = active
	_clash_mash_bonus = 0.0
	_clash_hold_t = 0.0
	if active:
		_clash_point = target_pos if target_pos != Vector2.ZERO else (get_hand_world() + Vector2(0.0, -48.0))
		if _wick != null and is_instance_valid(_wick):
			var d: Vector2 = (_clash_point - _wick.global_position).normalized()
			if d.length_squared() > 0.01:
				_wick.facing = d
	else:
		LxFusionAudio.set_beam_loop(false, 0.0)


func is_beam_clash_active() -> bool:
	return _beam_clash_on


func set_clash_point(world_pos: Vector2, advantage_01: float = 0.5) -> void:
	_clash_point = world_pos
	_clash_advantage = clampf(advantage_01, 0.0, 1.0)


func get_beam_push() -> float:
	if not _beam_clash_on or _wick == null or not is_instance_valid(_wick) or _wick.dead:
		return 0.0
	var holding: bool = _is_fire_held()
	if not holding and _clash_mash_bonus <= 0.05:
		return 0.0
	return (1.0 if holding else 0.0) + _clash_mash_bonus


func on_beam_clash_tap() -> void:
	if not _beam_clash_on:
		return
	_clash_mash_bonus = minf(0.65, _clash_mash_bonus + 0.24)
	var hand: Vector2 = get_hand_world()
	sim.add_ring(hand, 3.0, 16.0, 0.18, LxFusionArt.C_LIME, 1)
	sim.add_sparks(_clash_point, (_clash_point - hand).normalized(), 5, LxFusionArt.C_LIME, 35.0, 98.0, 0.18)
	LxFusionAudio.play("super_bolt", hand, false, 0.5, true)
	beam_clash_pulse.emit(get_beam_push())


func add_charge(amount: float) -> void:
	var was_ready: bool = super_charge >= 100.0
	super_charge = clampf(super_charge + maxf(0.0, amount), 0.0, 100.0)
	if not was_ready and super_charge >= 100.0 and _wick != null and is_instance_valid(_wick):
		sim.add_ring(_wick.global_position + Vector2(0.0, -6.0), 4.0, 22.0, 0.28, LxFusionArt.C_LIME, 2)
		LxFusionAudio.play("pickup_knock", _wick.global_position, false, 0.0, false)


func drain_charge(amount: float) -> void:
	super_charge = clampf(super_charge - maxf(0.0, amount), 0.0, 100.0)


func get_charge_ratio() -> float:
	return clampf(super_charge / 100.0, 0.0, 1.0)


func spawn_light_pickup(at_pos: Vector2, launch_dir: Vector2 = Vector2.ZERO, charge_val: float = 25.0) -> void:
	sim.spawn_pickup(at_pos, launch_dir, charge_val)


func get_active_sun_bomb_pos() -> Vector2:
	return sim.bomb_pos if sim.bomb_state != LxSuperSim.BombState.NONE else Vector2.INF


func get_safe_light_pools() -> Array[Dictionary]:
	var pools: Array[Dictionary] = []
	if _wick != null and is_instance_valid(_wick):
		pools.append({"pos": _wick.global_position, "radius": 112.0})
	if sim.bomb_state != LxSuperSim.BombState.NONE:
		pools.append({"pos": sim.bomb_pos, "radius": 76.0})
	if sim.nova_rays_t > 0.0:
		pools.append({"pos": sim.nova_rays_origin, "radius": LxSuperSim.NOVA_RADIUS})
	return pools


func get_hand_world() -> Vector2:
	if _wick == null or not is_instance_valid(_wick):
		return Vector2.ZERO
	var f: Vector2 = _wick.facing.normalized() if _wick.facing.length_squared() > 0.0001 else Vector2.RIGHT
	return (_wick.global_position + f * 6.0 + Vector2(0.0, -6.0)).round()


# ---- Internal move callbacks --------------------------------------------------------------------

func fire_spread_volley() -> bool:
	return sim.fire_spread(_wick) if (_wick != null and is_instance_valid(_wick)) else false


func press_sun_bomb() -> bool:
	if _wick == null or not is_instance_valid(_wick):
		return false
	return sim.press_sun_bomb(_wick, _wick._world_ctx)


func launch_homing_comets(count: int, dir: Vector2) -> bool:
	return sim.launch_comets(_wick, count, dir) if (_wick != null and is_instance_valid(_wick)) else false


func trigger_solar_nova() -> bool:
	return sim.trigger_nova(_wick) if (_wick != null and is_instance_valid(_wick)) else false


func on_super_dash_start(pos: Vector2, dir: Vector2) -> void:
	sim.spawn_fire_patch(pos, dir)
	var perp := Vector2(-dir.y, dir.x)
	sim.add_sparks(pos, perp, 4, LxFusionArt.C_LIME, 36.0, 88.0, 0.20)
	sim.add_sparks(pos, -perp, 4, LxFusionArt.C_LIME, 36.0, 88.0, 0.20)
	sim.add_ring(pos, 3.0, 16.0, 0.18, LxFusionArt.C_GOLD, 1)
	LxFusionAudio.play("dash_fire", pos, false, 0.0)


func on_super_dash_step(pos: Vector2, dir: Vector2) -> void:
	sim.spawn_fire_patch(pos, dir)


func tick_super(dt: float, world_ctx: Node) -> void:
	_clock += dt
	if not sky_mode and LxFinale.flag(LxFinale.FLAG_SKY):
		sky_mode = true
	if _wick != null and is_instance_valid(_wick) and _wick.lantern != null and _wick.lantern.state != LxLantern.State.IN_HAND:
		_wick.lantern.reset_to_hand(_wick.global_position)
	sim.tick(dt, _wick, world_ctx)
	_tick_beam_clash(dt)
	if _draw_node != null and is_instance_valid(_draw_node):
		_draw_node.queue_redraw()


func _tick_beam_clash(dt: float) -> void:
	if not _beam_clash_on:
		return
	_clash_mash_bonus = maxf(0.0, _clash_mash_bonus - dt * 1.05)
	var push: float = get_beam_push()
	LxFusionAudio.set_beam_loop(push > 0.05, push)
	if push > 0.05:
		_clash_hold_t += dt
		_clash_spark_cd -= dt
		if _clash_spark_cd <= 0.0:
			_clash_spark_cd = 0.06
			var hand: Vector2 = get_hand_world()
			var bdir: Vector2 = (_clash_point - hand).normalized() if _clash_point.distance_to(hand) > 1.0 else Vector2.UP
			sim.add_sparks(_clash_point, -bdir, 3, LxFusionArt.C_LIME, 32.0, 96.0, 0.18)
			sim.add_sparks(_clash_point, bdir.rotated(PI * 0.5), 2, LxFusionArt.C_CREAM, 24.0, 74.0, 0.16)
			if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
				LxDarknessLayer.active_instance.add_burst_light(_clash_point, 74.0, 0.9 if LxHudFx.flash_reduced() else 1.35, 0.14)
			if Lx.camera != null and is_instance_valid(Lx.camera) and not LxHudFx.flash_reduced():
				Lx.camera.add_shake(0.06 + clampf(push - 0.8, 0.0, 0.8) * 0.06)


func _is_fire_held() -> bool:
	if _wick != null and is_instance_valid(_wick) and _wick.move_bolt != null and _wick.move_bolt.is_held:
		return true
	if Lx.input != null and Lx.input.is_action_active("lx_fire"):
		return true
	return false
