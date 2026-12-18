class_name LxSuperMoves
extends RefCounted
## Lightweight LxMove subclasses plugged into LxWick by LxSuperLantern.enable(wick)
## and cleanly swapped back on disable(wick), requiring ZERO edits to wick.gd.


class SuperBolt extends LxMoveBolt:
	var ctrl: LxSuperLantern = null

	func can_use() -> bool:
		if wick == null or wick.dead or not wick.has_lantern() or locked:
			return false
		if wick.is_dashing() or wick.is_zipping() or wick.is_grabbing():
			return false
		return cooldown_left <= 0.0

	func press() -> bool:
		is_held = true
		if ctrl != null and is_instance_valid(ctrl) and ctrl.is_beam_clash_active():
			ctrl.on_beam_clash_tap()
			return true
		return _fire_super_spread() if can_use() else false

	func release() -> void:
		is_held = false

	func tick(dt: float) -> void:
		if cooldown_left > 0.0:
			cooldown_left = maxf(0.0, cooldown_left - dt)
		if ctrl != null and is_instance_valid(ctrl) and ctrl.is_beam_clash_active():
			return
		if is_held and can_use():
			_fire_super_spread()

	func tick_bolts(dt: float, world_ctx: Node) -> void:
		super.tick_bolts(dt, world_ctx)
		if ctrl != null and is_instance_valid(ctrl):
			ctrl.tick_super(dt, world_ctx)

	func reset() -> void:
		super.reset()
		is_held = false

	func _fire_super_spread() -> bool:
		if ctrl == null or not is_instance_valid(ctrl):
			return false
		var ok: bool = ctrl.fire_spread_volley()
		if ok:
			cooldown_left = 0.15
		return ok


class SuperThrow extends LxMoveThrow:
	var ctrl: LxSuperLantern = null

	func can_use() -> bool:
		if wick == null or wick.dead or not wick.has_lantern() or locked:
			return false
		return true

	func press() -> bool:
		if not can_use() or ctrl == null or not is_instance_valid(ctrl):
			return false
		if ctrl.is_beam_clash_active():
			return false
		return ctrl.press_sun_bomb()

	func try_zip() -> bool:
		return false

	func tick_zip(dt: float, world_ctx: Node) -> void:
		set_world_ctx(world_ctx)
		zip_grace_t = maxf(0.0, zip_grace_t - dt)
		zipping = false
		zip_time_left = 0.0

	func reset() -> void:
		super.reset()


class SuperDash extends LxMoveDash:
	var ctrl: LxSuperLantern = null
	var _fire_acc: float = 0.0

	func _get_max_charges() -> int:
		return 2

	func _get_effective_cooldown() -> float:
		return 0.34

	func _execute_dash() -> bool:
		var ok: bool = super._execute_dash()
		if ok and ctrl != null and is_instance_valid(ctrl):
			_fire_acc = 0.0
			ctrl.on_super_dash_start(wick.global_position, dash_dir)
		return ok

	func tick_dash(dt: float, world_ctx: Node) -> void:
		var was_active: bool = active
		super.tick_dash(dt, world_ctx)
		if (active or was_active) and ctrl != null and is_instance_valid(ctrl) and wick != null:
			_fire_acc += dt
			if _fire_acc >= 0.024 or not active:
				_fire_acc = 0.0
				ctrl.on_super_dash_step(wick.global_position, dash_dir)


class SuperBeam extends LxMoveBeam:
	var ctrl: LxSuperLantern = null

	func can_use() -> bool:
		if wick == null or wick.dead or not wick.has_lantern() or locked:
			return false
		return cooldown_left <= 0.0

	func press_beam() -> bool:
		if not can_use() or ctrl == null or not is_instance_valid(ctrl):
			return false
		if ctrl.is_beam_clash_active():
			ctrl.on_beam_clash_tap()
			return true
		var ok: bool = ctrl.launch_homing_comets(3, wick.facing)
		if ok:
			cooldown_left = 1.60
		return ok

	func release_beam() -> bool:
		return false

	func is_charging() -> bool:
		return false

	func draw_fx(_ci: CanvasItem, _off: Vector2, _hand_pos: Vector2) -> void:
		pass


class SuperNova extends LxMoveSunflare:
	var ctrl: LxSuperLantern = null

	func can_use() -> bool:
		if wick == null or wick.dead or not wick.has_lantern() or locked:
			return false
		if ctrl == null or not is_instance_valid(ctrl) or ctrl.is_beam_clash_active():
			return false
		return cooldown_left <= 0.0 and ctrl.super_charge >= 50.0

	func press() -> bool:
		return trigger_sunflare(_world_ctx)

	func trigger_sunflare(world_ctx: Node = null) -> bool:
		set_world_ctx(world_ctx)
		if not can_use() or ctrl == null or not is_instance_valid(ctrl):
			return false
		var ok: bool = ctrl.trigger_solar_nova()
		if ok:
			cooldown_left = 0.85
		return ok

	func draw_fx(_ci: CanvasItem, _off: Vector2) -> void:
		pass
