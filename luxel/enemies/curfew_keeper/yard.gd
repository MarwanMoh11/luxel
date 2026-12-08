extends RefCounted
## The Curfew Keeper's yard rules (FRONTIER_GUARDIAN.md 2.4): the curfew rope nobody crosses while it stands,
## road enemies past the rope kept out of the duel, and the phase-shift push. Static helpers on the brain.


## First tick: the side Wick starts on is the side he stays on; a Wick who starts past the rope is never held.
static func first_tick(k: LxCurfewKeeperBrain) -> void:
	if not k.has_line:
		return
	var wp: Vector2 = k._get_real_wick_pos()
	var yard_side: int = 1 if k.home.y > k.line_y else -1
	k.line_side = yard_side
	if k._has_player() and wp.x > -9000.0 and wp.x < 9000.0 and (1 if wp.y > k.line_y else -1) != yard_side:
		k.line_side = 0 # Wick starts past the rope (e.g. a save in the grotto): never strand him there
	_clamp_other_leashes(k, -yard_side)


## Road enemies whose home is past the rope keep out of the duel.
static func _clamp_other_leashes(k: LxCurfewKeeperBrain, onward_side: int) -> void:
	var ctx: Node = k.world_ctx if k.world_ctx != null else Lx.world
	if ctx == null or not is_instance_valid(ctx) or not ctx.has_method("get_enemies"):
		return
	for e_v: Variant in (ctx.call("get_enemies") as Array):
		if e_v is LxEnemyBrain and is_instance_valid(e_v) and e_v != k:
			var e: LxEnemyBrain = e_v as LxEnemyBrain
			var side: int = 1 if e.home.y > k.line_y else -1
			if side == onward_side and e.home.x >= k.line_x0 - 32.0 and e.home.x <= k.line_x1 + 32.0:
				e.leash_radius = maxf(16.0, minf(e.leash_radius, absf(e.home.y - k.line_y) - 14.0))


static func enforce_line(k: LxCurfewKeeperBrain) -> void:
	if not k.has_line or k.line_side == 0:
		return
	var w: LxWick = k.real_wick()
	if w == null:
		return
	var p: Vector2 = w.global_position
	if p.x < k.line_x0 or p.x > k.line_x1:
		return
	var lim: float = k.line_y + 5.0 * float(k.line_side)
	if (k.line_side > 0 and p.y < lim) or (k.line_side < 0 and p.y > lim):
		var dest := Vector2(p.x, lim)
		var ctx: Node = k.world_ctx if k.world_ctx != null else Lx.world
		if not LxWickCombat.is_safe_ground(ctx, dest):
			return
		w.global_position = dest; w.last_pos = dest
		if k.line_bump_t <= 0.0:
			k.line_bump_t = 0.2; k.line_bump_at = dest; k.stats["line_bumps"] = int(k.stats["line_bumps"]) + 1
			k.emit_sfx("keeper_line_bump")


## Phase shift: Wick within 40 px is pushed out to 40 px (no damage), never over the rope or onto unsafe ground.
static func shift_push(k: LxCurfewKeeperBrain) -> void:
	var w: LxWick = k.real_wick()
	var wp: Vector2 = k._get_real_wick_pos()
	if w == null or wp.distance_to(k.pos) >= 40.0:
		return
	var away: Vector2 = (wp - k.pos).normalized() if wp.distance_to(k.pos) > 0.5 else Vector2.from_angle(k.home_facing)
	var dest: Vector2 = k.pos + away * 40.0
	if k.territory.size != Vector2.ZERO:
		dest = dest.clamp(k.territory.position + Vector2(6.0, 6.0), k.territory.end - Vector2(6.0, 6.0))
	if k.has_line and k.line_side != 0:
		dest.y = maxf(dest.y, k.line_y + 8.0) if k.line_side > 0 else minf(dest.y, k.line_y - 8.0)
	var ctx: Node = k.world_ctx if k.world_ctx != null else Lx.world
	if ctx != null and ctx.has_method("collide"): dest = ctx.call("collide", dest, 5.0) as Vector2
	if LxWickCombat.is_safe_ground(ctx, dest):
		w.global_position = dest; w.last_pos = dest
