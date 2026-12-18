class_name LxWickCombat
extends RefCounted
## Damage, mercy frames, lethal void falls, and hit-landed ember/juice handling extracted from LxWick.


const VOID_RETRY_S: float = 0.45
const VOID_FALL_HEART_COST: int = 1
## FEEL-1: a blocked bolt is lighter than a landed one (no world stop); blocked heavy hits keep HS_BLOCK.
const SHAKE_BLOCK_BOLT: float = 0.02
## FEEL-2 / FEEL-10: resisted chips and glanced hits say "not this move": a dull tink, no stop, no ember.
const SHAKE_RESISTED: float = 0.012
## D4H HITS (2026-12-04, "Heavier hits"): a landed bolt gets weight from a short world stop, a shove (land_push) and a
## deeper sound, never squash or flash. The first bolt of a burst (BOLT_HS_GAP since the last landed bolt) stops
## BOLT_HS_FIRST (3 frames at 60 fps), a kill BOLT_HS_KILL (4); a held stream, open foe or not, keeps the stop every landed
## bolt already had (moves.json 0.025 s, 2 frames), so rapid fire stutters no more than before. Gaps use Wick's sim clock.
const BOLT_HS_FIRST: float = 0.045
const BOLT_HS_KILL: float = 0.065
const BOLT_HS_GAP: float = 0.40
const HEAVY_KILL_HS: float = 0.035 # added to a heavy move's own stop on a kill (was 0.025)
const PUSH_V: float = 66.0 # D4H: landed-bolt shove, px/s (land_push)
const PUSH_STATES: Array[int] = [LxEnemyBrain.State.ROUTINE, LxEnemyBrain.State.RECOVER]
static var _bolt_hs_t: float = -10.0
## D4I 4.3 (Marwan, blind review: holding fire slid Wick away from his target in a crowd): a shot's base recoil (moves.json
## 60 px/s, ~2.6 px a shot, ~14 px/s of drift while held) now applies RECOIL_FIRST of it on the first shot of a burst
## (RECOIL_GAP since the last shot) and RECOIL_HELD on held shots. Pane bonuses to recoil (Bellows Vent, Belfry Weight)
## and the sprite's own recoil kick stay.
const RECOIL_FIRST: float = 0.5
const RECOIL_HELD: float = 0.0
const RECOIL_GAP: float = 0.34
static var _shot_t: float = -10.0


static func take_damage(w: LxWick, amount: float, from_pos: Vector2, knock_dir: Vector2, source: String = "hazard") -> void:
	if w.dead:
		return
	if w.move_dash != null and w.move_dash.has_iframes():
		w.move_dash.on_perfect_dodge()
		return
	if w.is_gliding() and source == "shockwave" and (w.move_wings == null or w.move_wings.clears_shockwave()):
		if w.move_wings != null:
			w.move_wings.on_shockwave_cleared()
		return
	if w.is_invulnerable():
		return
	if amount > 0.0 and LxFinale.playing() and LxChainParry.intercept(w, source, from_pos):
		return
	apply_damage_internal(w, amount, from_pos, knock_dir, source)


static func on_lantern_lost(w: LxWick, at_pos: Vector2, reason: String) -> void:
	w.spawn_ring(at_pos, 3.0, 20.0, 0.28, LxWick.PAL_CORAL, 1.5)
	w.spawn_sparks(at_pos, Vector2.UP, 10, LxWick.PAL_CORAL, 30.0, 95.0, 0.25)
	if not w.dead and w.mercy_t <= 0.0:
		apply_damage_internal(w, 1.0, at_pos, Vector2.ZERO, reason)


static func apply_damage_internal(w: LxWick, amount: float, from_pos: Vector2, knock_dir: Vector2, source: String) -> void:
	if w.is_grabbing(): w.release_grab(w._world_ctx)
	if w.is_carrying(): w.drop_carried()
	w._interact_held = false
	w._interact_cand = null
	var mult: float = clampf(float(Lx.save.settings.get("assist_damage_mult", 1.0)), 0.0, 1.0) if Lx.save != null else 1.0
	var dmg: float = 0.0 if w.god else maxf(0.0, amount * mult)
	if Lx.state != null:
		Lx.state.hearts = maxf(0.0, Lx.state.hearts - dmg)
		if dmg > 0.0:
			Lx.state.hits_taken += 1
		w._local_hearts = Lx.state.hearts
		w._local_max_hearts = Lx.state.max_hearts
	else:
		w._local_hearts = maxf(0.0, w._local_hearts - dmg)

	var kdir: Vector2 = knock_dir.normalized() if knock_dir.length_squared() > 0.0001 else ((w.global_position - from_pos).normalized() if w.global_position.distance_to(from_pos) > 0.1 else Vector2.ZERO)
	w.mercy_t = LxWick.MERCY_TIME
	if mult <= 0.0:
		# Invincible Assist (assist_damage_mult == 0): calm ice ward feedback instead of harsh hurt flash.
		w.hurt_flash = 0.0
		w.knock = kdir * 75.0
		w.spawn_ring(w.global_position, 2.0, 14.0, 0.22, LxWick.PAL_ICE, 1.3)
		w.spawn_sparks(w.global_position, kdir, 5, LxWick.PAL_ICE, 24.0, 68.0, 0.20)
		w.emit_sfx("shield_clang", w.global_position, false)
	else:
		w.hurt_flash = 1.0
		w.knock = kdir * 170.0
		w.trigger_hitstop(LxWick.HS_HURT)
		w.trigger_shake(LxWick.SHAKE_HURT)
		if Lx.input != null: Lx.input.rumble(0.35, 0.55, 0.18)
		if Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("add_kick") and kdir.length_squared() > 0.0001:
			Lx.camera.call("add_kick", kdir, 2.2)
		if not LxTellReach.enabled(): # D10 INTEGRATE: with TELLS2 on, LxWickContact draws this ring and sparks above the foes
			w.spawn_ring(w.global_position, 2.0, 16.0, 0.24, LxWick.PAL_CORAL, 1.5)
			w.spawn_sparks(w.global_position, kdir, 10, LxWick.PAL_CORAL, 35.0, 100.0, 0.26)
		w.emit_sfx("wick_hurt", w.global_position, false)
		LxWickContact.on_hurt(w, from_pos, kdir) # D10 TELLS2: recoil, flash and contact above the foe
	if Lx.events != null:
		Lx.events.player_damaged.emit(dmg, from_pos, kdir, source)

	if w.get_hearts() <= 0.0 and not w.god and dmg > 0.0:
		if LxDemoHunt.spare_wick(w): # the demo's hunt: the Keeper takes the light instead (demo_hunt.gd)
			return
		w.dead = true
		if w.is_mounted(): w.dismount()
		if w.move_dash != null: w.move_dash.cancel()
		if w.move_wings != null: w.move_wings.stop_glide()
		if w.move_beam != null: w.move_beam.cancel()
		if w.move_throw != null: w.move_throw.cancel_zip()
		if Lx.state != null: Lx.state.deaths += 1
		if Lx.events != null: Lx.events.player_died.emit()


static func check_void_fall(w: LxWick, world_ctx: Node) -> void:
	if w.dead or w.is_dashing() or w.is_gliding() or w.is_zipping() or w.is_launched() or w.is_mounted():
		return
	var ctx: Node = world_ctx if world_ctx != null else w._world_ctx
	if ctx == null:
		return
	var lethal: bool = false
	if ctx.has_method("is_lethal_void_at"):
		lethal = bool(ctx.call("is_lethal_void_at", w.global_position))
	elif ctx.has_method("tile_at"):
		lethal = str(ctx.call("tile_at", w.global_position)) in ["pit", "void"]
	if not lethal:
		if is_safe_ground(ctx, w.global_position):
			w._last_safe_pos = w.global_position
		return
	kill_by_void(w, w.global_position)


static func kill_by_void(w: LxWick, at_pos: Vector2) -> void:
	if w.dead:
		return
	var assist_zero: bool = (Lx.save != null and float(Lx.save.settings.get("assist_damage_mult", 1.0)) <= 0.001) \
			or (Lx.state != null and Lx.state.get("assist_damage_mult") != null and float(Lx.state.get("assist_damage_mult")) <= 0.001)
	if w.god or assist_zero:
		var safe_p: Vector2 = _find_void_respawn_pos(w, w._world_ctx)
		w.global_position = safe_p
		w.last_pos = safe_p
		w._last_safe_pos = safe_p
		w.velocity = Vector2.ZERO
		w.knock = Vector2.ZERO
		w._field_vel = Vector2.ZERO
		return
	if w.is_grabbing(): w.release_grab(w._world_ctx)
	if w.is_carrying(): w.drop_carried()
	if w.is_mounted(): w.dismount()
	w._interact_held = false
	w._interact_cand = null
	var prev_hp: float = w.get_hearts()
	var dmg_mult: float = clampf(float(Lx.save.settings.get("assist_damage_mult", 1.0)), 0.0, 1.0) if Lx.save != null else 1.0
	var cost: float = maxf(0.0, float(VOID_FALL_HEART_COST) * dmg_mult)
	var remaining: float = maxf(0.0, prev_hp - cost)
	var fatal: bool = remaining <= 0.001
	if Lx.state != null:
		Lx.state.hearts = 0.0 if fatal else remaining
		Lx.state.hits_taken += 1
		Lx.state.deaths += 1
		w._local_hearts = Lx.state.hearts
		w._local_max_hearts = Lx.state.max_hearts
	else:
		w._local_hearts = 0.0 if fatal else remaining
	w.velocity = Vector2.ZERO
	w.knock = Vector2.ZERO
	w._field_vel = Vector2.ZERO
	w._launch_t = 0.0
	w._launch_vel = Vector2.ZERO
	w.hurt_flash = 1.0
	if w.move_dash != null: w.move_dash.cancel()
	if w.move_wings != null: w.move_wings.stop_glide()
	if w.move_beam != null: w.move_beam.cancel()
	if w.move_throw != null: w.move_throw.cancel_zip()
	w.trigger_hitstop(LxWick.HS_HURT)
	w.trigger_shake(LxWick.SHAKE_HURT)
	if Lx.input != null: Lx.input.rumble(0.35, 0.55, 0.18)
	w.spawn_ring(at_pos, 10.0, 2.0, 0.28, LxWick.PAL_DUSK, 2.0)
	w.spawn_ring(at_pos, 2.0, 14.0, 0.24, LxWick.PAL_CORAL, 1.2)
	w.spawn_sparks(at_pos, Vector2.UP, 10, LxWick.PAL_CORAL, 20.0, 75.0, 0.28)
	w.emit_sfx("wick_hurt", at_pos, false)
	if fatal:
		w.dead = true
		w._void_resume_hearts = 0.0
		w._void_retry_t = 0.0
		# BOSS-3: the run log's "death" line comes from main.gd's player_died handler only.
		if Lx.events != null:
			Lx.events.player_damaged.emit(maxf(cost, prev_hp), at_pos, Vector2.ZERO, "void")
			Lx.events.player_died.emit()
		return
	# Non-fatal void/water fall: deduct VOID_FALL_HEART_COST and instantly return Wick to last safe ground (keep boss damage).
	var respawn_p: Vector2 = _find_void_respawn_pos(w, w._world_ctx)
	w.dead = false
	w._void_resume_hearts = 0.0
	w._void_retry_t = 0.0
	w.global_position = respawn_p
	w.last_pos = respawn_p
	w._last_safe_pos = respawn_p
	w.mercy_t = 0.90
	if w.lantern != null:
		w.lantern.reset_to_hand(respawn_p)
	w.spawn_ring(respawn_p, 2.0, 16.0, 0.24, LxWick.PAL_GOLD, 1.5)
	w.spawn_sparks(respawn_p, Vector2.UP, 6, LxWick.PAL_CREAM, 20.0, 60.0, 0.20)
	if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
		LxDarknessLayer.active_instance.trigger_transition_fade(0.20)
	w.emit_sfx("phantom_phase", respawn_p, false)
	if Lx.events != null:
		Lx.events.player_damaged.emit(cost, at_pos, Vector2.ZERO, "void")


static func tick_void_retry(w: LxWick, dt: float, world_ctx: Node) -> bool:
	if not w.dead or w._void_retry_t <= 0.0:
		return false
	w._void_retry_t = maxf(0.0, w._void_retry_t - dt)
	if w._void_retry_t > 0.0:
		return true
	var respawn_p: Vector2 = _find_void_respawn_pos(w, world_ctx)
	w.dead = false
	w.global_position = respawn_p
	w.last_pos = respawn_p
	w._last_safe_pos = respawn_p
	w.velocity = Vector2.ZERO
	w.knock = Vector2.ZERO
	w._field_vel = Vector2.ZERO
	w._launch_t = 0.0
	w._launch_vel = Vector2.ZERO
	w.mercy_t = 0.90
	w.hurt_flash = 0.0
	var keep_hp: float = w._void_resume_hearts if w._void_resume_hearts > 0.001 else maxf(1.0, w.get_hearts())
	w._void_resume_hearts = 0.0
	if Lx.state != null:
		Lx.state.hearts = minf(float(Lx.state.max_hearts), keep_hp)
		w._local_hearts = Lx.state.hearts
		w._local_max_hearts = Lx.state.max_hearts
	else:
		w._local_hearts = minf(float(w._local_max_hearts), keep_hp)
	if w.lantern != null:
		w.lantern.reset_to_hand(respawn_p)
	w.spawn_ring(respawn_p, 2.0, 16.0, 0.24, LxWick.PAL_GOLD, 1.5)
	w.spawn_sparks(respawn_p, Vector2.UP, 6, LxWick.PAL_CREAM, 20.0, 60.0, 0.20)
	if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
		LxDarknessLayer.active_instance.trigger_transition_fade(0.20)
	w.emit_sfx("phantom_phase", respawn_p, false)
	return true


static func is_safe_ground(ctx: Node, pt: Vector2) -> bool:
	if ctx == null or not is_instance_valid(ctx):
		return true
	if ctx.has_method("is_lethal_void_at") and bool(ctx.call("is_lethal_void_at", pt)):
		return false
	if ctx.has_method("tile_at"):
		var tname: String = str(ctx.call("tile_at", pt))
		if not ctx.has_method("is_lethal_void_at") and tname in ["pit", "void", "phantom", "water", "tide"]:
			return false
		if LxMapFormat.is_solid_tile(tname, true, true):
			return false
	return true


static func _find_void_respawn_pos(w: LxWick, world_ctx: Node) -> Vector2:
	var ctx: Node = world_ctx if world_ctx != null else w._world_ctx
	var arena_locked: bool = ctx != null and is_instance_valid(ctx) and ctx.has_method("is_arena_locked") and bool(ctx.call("is_arena_locked"))
	if arena_locked:
		var arena_rect: Rect2 = _get_locked_arena_rect(ctx)
		if arena_rect.has_area():
			if w._last_safe_pos != Vector2.ZERO and arena_rect.has_point(w._last_safe_pos) and is_safe_ground(ctx, w._last_safe_pos):
				return w._last_safe_pos
			var a_pos: Vector2 = _find_active_anchor_pos(w, ctx, arena_rect)
			if a_pos.is_finite():
				return a_pos
			var raw_origin: Vector2 = w._last_safe_pos if w._last_safe_pos != Vector2.ZERO else w.global_position
			var clamped_origin := Vector2(
				clampf(raw_origin.x, arena_rect.position.x + 8.0, maxf(arena_rect.position.x + 8.0, arena_rect.end.x - 8.0)),
				clampf(raw_origin.y, arena_rect.position.y + 8.0, maxf(arena_rect.position.y + 8.0, arena_rect.end.y - 8.0))
			)
			var in_bfs: Vector2 = _find_nearest_safe_tile(ctx, clamped_origin, arena_rect)
			if in_bfs.is_finite():
				return in_bfs
			var center_bfs: Vector2 = _find_nearest_safe_tile(ctx, arena_rect.get_center(), arena_rect)
			if center_bfs.is_finite():
				return center_bfs
			return arena_rect.get_center()
	# 1. Prefer an active room_anchor interactable if set and safe, else last safe ground, else room spawn, else BFS nearest safe tile
	var anchor_pos: Vector2 = _find_active_anchor_pos(w, ctx, Rect2())
	if anchor_pos.is_finite():
		return anchor_pos
	if w._last_safe_pos != Vector2.ZERO and is_safe_ground(ctx, w._last_safe_pos):
		return w._last_safe_pos
	var sp: Vector2 = w.global_position
	if ctx != null and is_instance_valid(ctx) and ctx.has_method("get_spawn_pos"):
		sp = ctx.call("get_spawn_pos") as Vector2
		if is_safe_ground(ctx, sp):
			return sp
	var origin: Vector2 = w._last_safe_pos if w._last_safe_pos != Vector2.ZERO else w.global_position
	var bfs_p: Vector2 = _find_nearest_safe_tile(ctx, origin)
	if bfs_p.is_finite():
		return bfs_p
	return sp


static func _get_locked_arena_rect(ctx: Node) -> Rect2:
	for b: LxEnemyBrain in LxBossHud.get_live_bosses(ctx, 4):
		if b.has_method("get_arena_rect"):
			var r_v: Variant = b.call("get_arena_rect")
			if r_v is Rect2 and (r_v as Rect2).has_area():
				return r_v as Rect2
	var b_v: Variant = ctx.get("bounds")
	if b_v is Rect2 and (b_v as Rect2).has_area():
		return (b_v as Rect2).grow(-12.0)
	return Rect2()


static func _find_active_anchor_pos(w: LxWick, ctx: Node, restrict_rect: Rect2) -> Vector2:
	if ctx == null or not is_instance_valid(ctx):
		return Vector2.INF
	for it_v: Variant in w.world_get_interactables(ctx):
		if is_instance_valid(it_v) and it_v is Object:
			var it: Object = it_v as Object
			if str(it.get("kind")) == "room_anchor" and it.get("active") == true:
				var is_cur: bool = (it.get("activated") is bool and bool(it.get("activated"))) \
					or (it.get("lit") is bool and bool(it.get("lit"))) \
					or (it.get("powered") is bool and bool(it.get("powered")))
				if is_cur:
					var ap: Vector2 = w.get_entity_pos(it)
					if (not restrict_rect.has_area() or restrict_rect.has_point(ap)) and is_safe_ground(ctx, ap):
						return ap
	return Vector2.INF


static func _find_nearest_safe_tile(ctx: Node, from_pos: Vector2, restrict_rect: Rect2 = Rect2()) -> Vector2:
	if ctx == null or not is_instance_valid(ctx) or not ctx.has_method("tile_at"):
		return Vector2.INF
	var w_v: Variant = ctx.get("width")
	var h_v: Variant = ctx.get("height")
	var ts_v: Variant = ctx.get("tile_size")
	var gw: int = int(w_v) if w_v is int else 0
	var gh: int = int(h_v) if h_v is int else 0
	var ts: float = float(ts_v) if (ts_v is int or ts_v is float) and float(ts_v) > 0.0 else float(LxMapFormat.DEFAULT_TILE_SIZE)
	if gw <= 0 or gh <= 0:
		return Vector2.INF
	var has_restrict: bool = restrict_rect.has_area()
	var start_c := Vector2i(clampi(int(floor(from_pos.x / ts)), 0, gw - 1), clampi(int(floor(from_pos.y / ts)), 0, gh - 1))
	for pass_idx: int in range(2):
		var allow_solid_walk: bool = pass_idx == 1
		var visited: Dictionary = {start_c: true}
		var queue: Array[Vector2i] = [start_c]
		var head: int = 0
		var steps: int = 0
		while head < queue.size() and steps < 512:
			var cur: Vector2i = queue[head]
			head += 1
			steps += 1
			var center := Vector2((float(cur.x) + 0.5) * ts, (float(cur.y) + 0.5) * ts)
			if (not has_restrict or restrict_rect.has_point(center)) and is_safe_ground(ctx, center):
				return center
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nb: Vector2i = cur + d
				if nb.x < 0 or nb.x >= gw or nb.y < 0 or nb.y >= gh or visited.has(nb):
					continue
				var nc := Vector2((float(nb.x) + 0.5) * ts, (float(nb.y) + 0.5) * ts)
				if has_restrict and not restrict_rect.has_point(nc):
					continue
				if not allow_solid_walk and LxMapFormat.is_solid_tile(str(ctx.call("tile_at", nc)), true, true):
					continue
				visited[nb] = true
				queue.append(nb)
	return Vector2.INF


static func on_hit_landed(w: LxWick, hit: LxHit, result: int, target_pos: Vector2, hitstop_s: float, shake_i: float) -> void:
	var fx: bool = not hit.has_meta(&"swallowed") # the Curfew Keeper drinks it: its swallow is the only mark
	if result < 0 or (result == LxEnemyBrain.HitResult.CHIPPED and hit.resisted):
		w.trigger_shake(SHAKE_RESISTED)
		if fx: _reject(w, hit, result, target_pos)
		return
	if result == 0:
		var bolt_block: bool = not hit.is_heavy()
		if not bolt_block: w.trigger_hitstop(LxWick.HS_BLOCK)
		w.trigger_shake(SHAKE_BLOCK_BOLT if bolt_block else LxWick.SHAKE_BLOCK) # D4B E5: no camera kick on a foe hit
		if fx: _reject(w, hit, result, target_pos)
		return
	var heavy: bool = hit.is_heavy()
	var is_opened: bool = result == LxEnemyBrain.HitResult.OPENED
	var is_killed: bool = result == LxEnemyBrain.HitResult.KILLED
	# D4 quieter hits (W2 via W1): heavy hits stop 0.055-0.06 s (moves.json), a heavy opener tops up to ~0.08, a kill ~0.09.
	var eff_hs: float = hitstop_s + ((HEAVY_KILL_HS if heavy else 0.025) if is_killed else (0.025 if (is_opened and heavy) else 0.0))
	var bolt_first: bool = true
	if fx and hit.is_bolt(): # D4H: bolt_stop (the Keeper's swallowed bolts keep the old flat stop)
		var bs: Vector2 = bolt_stop(w, hitstop_s, is_killed)
		eff_hs = bs.x; bolt_first = bs.y > 0.5
	var eff_sh: float = shake_i + (0.04 if is_killed else (0.02 if is_opened else 0.0))
	w.trigger_hitstop(eff_hs)
	w.trigger_shake(eff_sh)
	if Lx.input != null and heavy and (is_opened or is_killed): Lx.input.rumble(0.25, 0.45 if is_killed else 0.3, 0.12)
	if is_killed and Lx.camera != null and is_instance_valid(Lx.camera) and Lx.camera.has_method("add_kick"):
		Lx.camera.call("add_kick", hit.dir, 1.1) # D4B E5: the camera answers the kill only, never a foe hit
	var sp_cnt: int = 3 if is_killed else (2 if (heavy or is_opened) else 1) # the foe's LxHitReact adds its glint (D4 quieter hits)
	var sp_col: Color = LxWick.PAL_ICE if (heavy or is_opened or is_killed) else LxWick.PAL_CREAM # D6 HITFEEL: impacts never the bolt's gold
	if fx: w.spawn_sparks(target_pos, hit.dir, sp_cnt, sp_col, 30.0, 102.0 if is_killed else 95.0, 0.22 if is_killed else 0.20)
	if is_killed:
		var isl_h: int = Lx.state.island_id if Lx.state != null else 1
		if fx: w.spawn_sparks(target_pos, -hit.dir, 1, LxBiomePalette.col(isl_h, "glow"), 24.0, 78.0, 0.20)
	if fx: w.emit_sfx("hit_kill_land" if is_killed else ("hit_heavy_land" if (heavy or is_opened) else ("bolt_chip" if not hit.is_bolt() else ("bolt_land" if bolt_first else "bolt_land_stream"))), target_pos, true) # D4H: d4h_* impacts
	if hit.source != LxHit.SOURCE_SUNFLARE:
		var sd: Dictionary = Lx.get_move_data("sunflare")
		var gain: float = float(sd.get("ember_per_kill", 20.0)) if result == LxEnemyBrain.HitResult.KILLED else (float(sd.get("ember_per_heavy", 18.0)) if heavy else float(sd.get("ember_per_bolt", 6.0)))
		var panes_e: LxPanes = LxPanes.current()
		if panes_e != null and not panes_e.equipped_ids().is_empty():
			gain *= panes_e.modify_stat("ember_gain", 1.0, {"wick": w, "hit": hit, "result": result})
		var emax: float = w.move_sunflare.get_ember_max() if w.move_sunflare != null else (Lx.state.get_effective_ember_max() if Lx.state != null else float(sd.get("ember_max", 100.0)))
		var was_full: bool = w.ember >= emax - 0.001
		w.ember = minf(emax, w.ember + gain)
		if not was_full and w.ember >= emax - 0.001 and w.move_sunflare != null and w.move_sunflare.unlocked:
			w.spawn_ring(w.global_position, 3.0, 18.0, 0.28, LxWick.PAL_GOLD, 1.5)
			w.emit_sfx("beam_ready", w.global_position, false)


## D4H HITS: a landed bolt shoves the foe ~3.6 px (PUSH_V px/s under the brain's 600 px/s/s knock decay), up from D4_W1's
## ~2 px nudge (LxWickWorld.bolt_nudge: never mid-tell or mid-attack, never a boss, the Keeper or a slag slime, only
## topped up). Only on an unaware or recovering foe (PUSH_STATES): a bigger shove on a foe walking up to attack let a
## stand-and-shoot Wick hold it off (the plaza frog never lunged), and on a staggered one it cut the thornhog's dash loop
## to one flip, so those keep the 2 px nudge. Called by LxMoveBolt.tick_bolts.
static func land_push(entity: Object, hit: LxHit, res: int) -> void:
	if hit == null or not hit.is_bolt() or not (entity is LxEnemyBrain) or not is_instance_valid(entity):
		return
	if not (res == LxEnemyBrain.HitResult.OPENED or (res == LxEnemyBrain.HitResult.CHIPPED and not hit.resisted)):
		return
	var e: LxEnemyBrain = entity as LxEnemyBrain
	if e.is_boss or e.kind == "curfew_keeper" or LxWickWorld.NUDGE_SKIP_KINDS.has(e.kind) \
			or not (e.state in PUSH_STATES):
		return
	var d: Vector2 = hit.dir.normalized()
	var along: float = e.knock.dot(d)
	if along < PUSH_V:
		e.knock += d * (PUSH_V - along)


## D4I 4.3: the share of the base recoil this shot gets (first of a burst or held), on Wick's sim clock.
static func recoil_share(w: LxWick) -> float:
	var gap: float = w._clock_t - _shot_t
	_shot_t = w._clock_t
	return RECOIL_FIRST if (gap < 0.0 or gap > RECOIL_GAP) else RECOIL_HELD


## D4H: the world stop for a landed bolt and whether it is a first contact (Vector2(stop_s, 1 or 0)); see BOLT_HS_*.
static func bolt_stop(w: LxWick, stream_s: float, killed: bool) -> Vector2:
	var gap: float = w._clock_t - _bolt_hs_t
	_bolt_hs_t = w._clock_t
	var first: bool = gap < 0.0 or gap >= BOLT_HS_GAP # a stream into an open foe keeps the stream's stop too (no stutter)
	var s: float = BOLT_HS_KILL if killed else (BOLT_HS_FIRST if first else stream_s)
	return Vector2(s, 1.0 if (first or killed) else 0.0)


## A hit that did no harm reads as a rejection (LxDeflectFx; D3_CLEAN.md "Rejected hits"): grey ricochet, Zelda star,
## stone sparks and a dull pitched-down clank; a bolt the Light Thief eats is drawn into its beak with a gulp.
static func _reject(w: LxWick, hit: LxHit, result: int, target_pos: Vector2) -> void:
	var r: float = float(hit.get_meta(&"lx_target_r", 7.0))
	var body: Vector2 = hit.get_meta(&"lx_centre", target_pos + Vector2(0.0, -5.0)) as Vector2
	var contact: Vector2 = hit.get_meta(&"lx_contact", body - hit.dir.normalized() * maxf(3.0, r * 0.75)) as Vector2 # where it touched the drawn body (LxHurtShape), else the face it came at
	if result == 0 and bool(hit.get_meta(&"lx_eater", false)) and hit.is_bolt():
		LxDeflectFx.spawn(contact, hit.dir, LxDeflectFx.Mode.GULP, false, body) # its own gulp sfx plays from the brain
		return
	var heavy: bool = hit.is_heavy()
	LxDeflectFx.spawn(contact, hit.dir, LxDeflectFx.Mode.RICOCHET, heavy, hit.get_meta(&"lx_ward_c", Vector2.INF) as Vector2, true, hit.get_meta(&"lx_face_n", Vector2.ZERO) as Vector2,
		hit.get_meta(&"lx_lead_from", Vector2.INF) as Vector2, bool(hit.get_meta(&"lx_ward", false))) # CHAND_DEFLECT: at the drawn face
	w.emit_sfx("hit_deflect_heavy" if heavy else "hit_deflect", contact, true)
