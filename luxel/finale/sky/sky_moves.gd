extends RefCounted
## The finale Keeper's ground moves (LxSkyKeeper, mode "ground": the Hollow's last room, after the fusion).
## Each move: a tell that draws exactly where it will hurt, a commit, a recover that is the punish window.
##   rush    a lane painted from him through Wick, then a sprint down it (body contact); a long recover
##   toll    he rings his own bell: rings with gaps roll out (dash through a gap, or through the band)
##   inhale  the maw opens and pulls light and Wick in; a lantern thrown into the pull is swallowed and BURSTS
##           inside him (the big stagger); too close is a bite; ignored, it ends in a chomp in front of him
##   snuff   (hurt) a sheet of dark sweeps the room: dash through it, or stand in the thrown lantern's pool
## Assist scales every tell (LxEnemyBrain._scaled_tell). Shared by the sky moves: toll, snuff.

const RUSH_TELL: float = 0.72
const RUSH_SPEED: float = 300.0
const RUSH_LEN: float = 190.0
const RUSH_W: float = 34.0
const RUSH_RECOVER: float = 1.05
const RUSH_CHAIN_GAP: float = 0.3   # FINALE3: phase 2 on the ground, a second rush after this much of the recover
const RUSH_CHAIN_TELL: float = 0.55
const TOLL_TELL: float = 0.85
const TOLL_GAP: float = 0.6 # rad either side of a gap's centre (2026-12-18: 0.36 was undodgeable, Marwan: wider, slower)
const TOLL_EVERY: float = 0.8 # s between rings (was 0.5: the next gap, PI/3 round, needed ~125 px/s of running)
const TOLL_TURN: float = PI / 4.0 # how far each ring's gaps turn from the last (was PI / 3)
const INHALE_TELL: float = 0.6
const INHALE_HOLD: float = 2.2 # FINALE3: 3.0 read as a lull
const PULL: float = 34.0
const PULL_R: float = 170.0
const BITE_R: float = 20.0
const CHOMP_WARN: float = 0.5
const BOMB_STAGGER: float = 3.2
const BOMB_DMG: float = 0.075 # of the stretch's HP
const SNUFF_TELL: float = 1.25
const SNUFF_V: float = 135.0


static func begin(k: LxSkyKeeper, pick: String) -> void:
	k.step_id = "tell"
	k.mt = 0.0
	match pick:
		"rush":
			_aim_rush(k)
			k.emit("keeper_rush_tell")
			k.body_anim = "vault_tell"
		"toll", "toll_x":
			k.mv["rings"] = 4 if k.phase2 else 3
			k.mv["gap0"] = randf() * TAU
			k.body_anim = "toll_tell"
			k.emit("keeper_toll_tell")
		"inhale":
			k.body_anim = "eat_p2"
		"snuff":
			k.body_anim = "snuff_tell"
			_aim_snuff(k)
	k.body_t = 0.0


static func step(k: LxSkyKeeper, dt: float) -> void:
	match k.atk:
		"rush": _rush(k, dt)
		"toll", "toll_x": _toll(k, dt)
		"inhale": _inhale(k, dt)
		"snuff": _snuff(k, dt)
		_: k.after_attack()


# ---- rush ---------------------------------------------------------------------------------------------------

static func _aim_rush(k: LxSkyKeeper) -> void:
	var wp: Vector2 = k.wpos()
	var dir: Vector2 = (wp - k.pos).normalized() if wp.distance_to(k.pos) > 1.0 else Vector2.from_angle(k.facing)
	var len: float = clampf(k.pos.distance_to(wp) + 56.0, 90.0, RUSH_LEN)
	var end: Vector2 = k.clamp_arena(k.pos + dir * len, 16.0)
	k.mv["a"] = k.pos
	k.mv["b"] = end
	k.facing = dir.angle()


static func _rush(k: LxSkyKeeper, dt: float) -> void:
	match k.step_id:
		"tell":
			k.body_t = k.mt * 0.9
			if k.mt >= k.tell(float(k.mv.get("tell_len", RUSH_TELL))):
				k.step_id = "commit"; k.mt = 0.0; k.state = LxEnemyBrain.State.COMMIT
				k.body_anim = "run_p2"
				k.emit("keeper_rush_step")
		"commit":
			k.body_t = k.mt
			var b: Vector2 = k.mv["b"] as Vector2
			k.pos = k.pos.move_toward(b, RUSH_SPEED * dt)
			if k.lift > 0.0: k.lift = maxf(4.0, k.lift - 40.0 * dt)
			if not bool(k.mv.get("hit", false)) and k.wpos().distance_to(k.pos) <= LxSkyKeeper.CONTACT_R + LxSkyHazards.WICK_R:
				k.mv["hit"] = true
				k.deal(2.0, k.pos - Vector2.from_angle(k.facing) * 8.0, "rush", k.clock - k.tell_start, k.tell(float(k.mv.get("tell_len", RUSH_TELL))))
			if k.pos.distance_to(b) < 1.0:
				k.step_id = "recover"; k.mt = 0.0; k.state = LxEnemyBrain.State.RECOVER
				k.body_anim = "sweep_recover"
				k.emit("keeper_rush_hit")
				if Lx.events != null: Lx.events.shake_requested.emit(0.04)
		"recover":
			k.body_t = k.mt
			# FINALE3: hurt, on the ground, he skids round and comes again down a fresh lane (its own full warning)
			if k.phase2 and not k.sky() and int(k.mv.get("chain", 0)) < 1 and k.mt >= RUSH_CHAIN_GAP and not k.yield_turn \
					and k._claim_token(true):
				_aim_rush(k)
				k.mv["chain"] = 1
				k.mv["tell_len"] = RUSH_CHAIN_TELL
				k.mv.erase("hit")
				k.step_id = "tell"; k.mt = 0.0; k.state = LxEnemyBrain.State.TELL
				k.tell_start = k.clock
				k.body_anim = "vault_tell"; k.body_t = 0.0
				k.emit("keeper_rush_tell_b")
				return
			if k.mt >= RUSH_RECOVER:
				k.after_attack(0.3)


# ---- toll rings ---------------------------------------------------------------------------------------------

static func gaps_for(k: LxSkyKeeper, i: int, c: Vector2) -> Array[Vector2]:
	var g0: float = float(k.mv.get("gap0", 0.0)) + float(i) * TOLL_TURN
	var out: Array[Vector2] = [Vector2(g0, TOLL_GAP), Vector2(g0 + PI, TOLL_GAP)]
	return out


static func _toll(k: LxSkyKeeper, _dt: float) -> void:
	match k.step_id:
		"tell":
			k.body_t = k.mt
			if k.mt >= k.tell(TOLL_TELL):
				k.step_id = "commit"; k.mt = 0.0; k.state = LxEnemyBrain.State.COMMIT
				k.body_anim = "toll_commit"
				k.mv["sent"] = 0
		"commit":
			k.body_t = fmod(k.mt, 0.45)
			var sent: int = int(k.mv["sent"])
			if sent < int(k.mv["rings"]) and k.mt >= float(sent) * TOLL_EVERY:
				var v: float = 68.0 if not k.sky() else 78.0 # slower (was 92 / 104): time to walk round to a gap
				k.hazards.ring(k.pos, v, gaps_for(k, sent, k.pos), 1.0)
				if k.atk == "toll_x": # the sky: a second bell answers from across the arena; the rings cross
					var o: Vector2 = k.arena.get_center() * 2.0 - k.pos
					o = k.clamp_arena(o, 30.0)
					k.mv["echo"] = o
					k.hazards.ring(o, v, gaps_for(k, sent + 1, o), 1.0)
				k.mv["sent"] = sent + 1
				k.emit("keeper_toll")
				if Lx.events != null: Lx.events.shake_requested.emit(0.03)
			if int(k.mv["sent"]) >= int(k.mv["rings"]) and k.mt >= float(k.mv["rings"]) * TOLL_EVERY + 0.1:
				k.step_id = "recover"; k.mt = 0.0; k.state = LxEnemyBrain.State.RECOVER
				k.body_anim = "guard_p2"
		"recover":
			k.body_t = k.mt
			if k.mt >= 0.9:
				k.after_attack(0.6)


# ---- inhale: the sun bomb -----------------------------------------------------------------------------------

static func _inhale(k: LxSkyKeeper, dt: float) -> void:
	var w: LxWick = k.wick()
	match k.step_id:
		"tell":
			k.body_t = minf(k.mt, 0.35) # the bell opening into the maw (eat frames 0-3), held open
			if k.mt >= k.tell(INHALE_TELL):
				k.step_id = "pull"; k.mt = 0.0; k.state = LxEnemyBrain.State.COMMIT
				k.emit("keeper_drink")
		"pull":
			k.body_t = 0.32 + sin(k.mt * 18.0) * 0.02
			if w != null and not w.dead and not w.is_dashing():
				var to_m: Vector2 = k.pos - w.global_position
				if to_m.length() < PULL_R and to_m.length() > 2.0:
					w.push_external(to_m.normalized() * PULL * (1.0 - to_m.length() / PULL_R * 0.4), "inhale")
			if not bool(k.mv.get("bit", false)) and k.wpos().distance_to(k.pos) <= BITE_R + LxSkyHazards.WICK_R and k.mt > 0.35:
				k.mv["bit"] = true
				k.deal(2.0, k.pos, "bite", k.clock - k.tell_start, k.tell(INHALE_TELL))
				_end_inhale(k)
				return
			if k.mt >= INHALE_HOLD:
				k.step_id = "chomp"; k.mt = 0.0
				k.hazards.clear()
				k.hazards.cone(k.pos, k.facing, 0.62, 48.0, k.tell(CHOMP_WARN), 2.0)
		"swallow":
			k.body_t = 0.35 + k.mt * 0.4
			# SuperSim owns the internal explosion and delivers it as a real hit.
			if k.mt > 1.2:
				_end_inhale(k)
		"chomp":
			k.body_t = 0.9 + k.mt
			if not k.hazards.busy("cone"):
				k.step_id = "recover"; k.mt = 0.0; k.state = LxEnemyBrain.State.RECOVER
				k.body_anim = "sweep_recover"
		"recover":
			k.body_t = k.mt
			if k.mt >= 1.0:
				k.after_attack(0.5)


static func _end_inhale(k: LxSkyKeeper) -> void:
	k.hazards.clear()
	k.step_id = "recover"; k.mt = 0.0; k.state = LxEnemyBrain.State.RECOVER
	k.body_anim = "sweep_recover"


## The sun bomb: the light he swallowed bursts out of him. The lantern comes home to Wick's hand.
static func detonate(k: LxSkyKeeper) -> void:
	k.detonations += 1
	var w := k.wick()
	k.emit("keeper_break_bell")
	k.emit("sunflare_burst")
	if Lx.events != null:
		Lx.events.shake_requested.emit(0.10 if LxHudFx.flash_reduced() else 0.22)
	if w != null:
		w.trigger_hitstop(0.12)
		for i: int in 3:
			w.spawn_ring(k.maw_point(), 4.0 + i * 6.0, 46.0 + i * 22.0, 0.4 + i * 0.1, LxPalette.color("gold" if i != 1 else "lime"), 2.0)
		w.spawn_sparks(k.maw_point(), Vector2.UP, 24, LxPalette.color("cream"), 60.0, 180.0, 0.6)
	if LxDarknessLayer.active_instance != null:
		LxDarknessLayer.active_instance.add_burst_light(k.maw_point(), 120.0, 1.6, 0.6)
	var dmg: float = k.stage_hp * BOMB_DMG
	k.reel(BOMB_STAGGER, 1.6)
	k.hurt(dmg, k.pos + Vector2(0.0, 10.0))
	if not k.beaten:
		k._pop_mote(k.pos)


# ---- the snuff wave -----------------------------------------------------------------------------------------

static func _aim_snuff(k: LxSkyKeeper) -> void:
	var wp: Vector2 = k.wpos()
	var c: Vector2 = k.arena.get_center()
	# sweep from the side Wick is farthest from, so he sees it coming across the room
	var ax: Vector2 = Vector2.RIGHT if wp.x > c.x else Vector2.LEFT
	if absf(wp.y - c.y) * 1.6 > absf(wp.x - c.x):
		ax = Vector2.DOWN if wp.y > c.y else Vector2.UP
	var start: float = minf(k.arena.position.dot(ax), k.arena.end.dot(ax))
	k.mv["axis"] = ax
	k.mv["start"] = start


static func _snuff(k: LxSkyKeeper, _dt: float) -> void:
	match k.step_id:
		"tell":
			k.body_t = k.mt
			if not k.mv.has("sheet"):
				k.mv["sheet"] = k.hazards.sheet(k.mv["axis"] as Vector2, float(k.mv["start"]) - 4.0, SNUFF_V, k.tell(SNUFF_TELL), k.arena, 1.0)
				k.emit("keeper_snuff")
			if k.mt >= k.tell(SNUFF_TELL):
				k.step_id = "commit"; k.mt = 0.0; k.state = LxEnemyBrain.State.COMMIT
				k.body_anim = "snuff_hold_p2"
		"commit":
			k.body_t = k.mt
			if not k.hazards.busy("sheet") or k.mt > 4.0:
				k.step_id = "recover"; k.mt = 0.0; k.state = LxEnemyBrain.State.RECOVER
				k.body_anim = "guard_p2"
		"recover":
			k.body_t = k.mt
			if k.mt >= 0.7:
				k.after_attack(0.5)
