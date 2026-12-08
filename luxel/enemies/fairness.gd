class_name LxFairness
extends RefCounted
## Fair starts and safe hearths (blind test 2026-12-04, FINDINGS 4.1 / 4.4, Marwan's OK):
## - arrival grace: foes spawned with a room load don't start an attack (or land a hit) for ARRIVAL_GRACE_S of their own
##   ticks, so no doorway ambush;
## - cards: while a title card, the boss name card, a reward card or a letterboxed scene is up, every foe freezes (a boss
##   still plays its intro under its name card); menus already stop the whole world (main.gd step_sim);
## - rest shrines: foes stop at a lit rest shrine's edge and start no attack while Wick stands on it.
## The Curfew Keeper is exempt from all of it (its dread entrance is its own); bosses keep their intros and arenas.
## Hooks: LxAttackDirector.clear/tick/can_claim_token, LxEnemyBrain.setup/tick/_claim_token/_emit_player_hit.

const ARRIVAL_GRACE_S: float = 1.0
const SHRINE_SAFE_R: float = 28.0 # Wick within this of a rest shrine's hearth is "on" it (hearth ring ~21 px)
const SHRINE_EDGE_PAD: float = 2.0 # a foe's body stops this far outside the safe ring
const REVERT_COOLDOWN: float = 0.25 # a held attack waits this long before the brain may try again
const EXEMPT_KINDS: Array[String] = ["curfew_keeper"]
## The door he came in by (blind round 3, 2026-12-05: the r8 firedog mauled Wick on the doorway medallion within a
## second of entering): for DOOR_SAFE_S after a room load no foe starts an attack, or lands one, while Wick is still
## within DOOR_SAFE_R of the point he arrived at. Step off it and the room is live (after the arrival grace).
const DOOR_SAFE_S: float = 2.5
const DOOR_SAFE_R: float = 40.0

static var enabled: bool = true # fairness_check `-- before` turns it off to measure the old behaviour
static var loading: bool = false # set by a region load (director.clear), cleared by the first sim tick after it
static var held_starts: int = 0 # attacks held back (fairness_check reads it)
static var _tick_no: int = 0
static var _cards_key: int = -1
static var _cards: bool = false
static var _shrine_key: String = "" # region id of the cached list ("" = none)
static var _shrine_ctx: int = 0
static var _shrine_n: int = -1
static var _shrines: PackedVector2Array = PackedVector2Array()
static var door_safe: bool = true # door_safe_check turns it off to measure the room without it
static var _door_pt: Vector2 = Vector2.INF
static var _door_t: float = 0.0
static var _door_pending: bool = false


## A room is loading: foes spawned now start with the arrival grace.
static func on_arrival() -> void:
	loading = true
	_shrine_key = ""; _shrine_ctx = 0
	_door_pending = true
	_door_t = DOOR_SAFE_S


## Once per sim step (the director's tick). The arrival point is read at the first step after a load, once the room
## has placed Wick (LxMain.load_island_region sets Lx.state.spawn_pos).
static func step(dt: float = 1.0 / 60.0) -> void:
	loading = false
	_tick_no += 1
	if _door_pending:
		_door_pending = false
		_door_pt = Lx.state.spawn_pos if Lx.state != null else Vector2.INF
	elif _door_t > 0.0 and not cards_open(): # like the arrival grace: a card up on arrival doesn't use it up
		_door_t = maxf(0.0, _door_t - dt)


## Wick still stands at the door he came in by, in the first DOOR_SAFE_S of the room.
static func wick_at_door(e: LxEnemyBrain) -> bool:
	if not door_safe or _door_t <= 0.0 or not _door_pt.is_finite() or not e._has_player():
		return false
	return e._get_real_wick_pos().distance_squared_to(_door_pt) <= DOOR_SAFE_R * DOOR_SAFE_R


static func spawn_grace() -> float:
	return ARRIVAL_GRACE_S if (loading and enabled) else 0.0


static func is_exempt(e: LxEnemyBrain) -> bool:
	return e == null or not enabled or EXEMPT_KINDS.has(e.kind)


static func _is_bossy(e: LxEnemyBrain) -> bool:
	return e.is_boss or e is LxBossBase


## A card or letterboxed scene is on screen (cached per sim step).
static func cards_open() -> bool:
	var key: int = _tick_no * 100000 + (Engine.get_physics_frames() % 100000)
	if key != _cards_key:
		_cards_key = key
		_cards = Lx.ui != null and is_instance_valid(Lx.ui) and LxHudFx.is_ceremony_active()
	return _cards


## The foe skips its whole tick (no move, no attack, no clock).
static func frozen(e: LxEnemyBrain) -> bool:
	if e != null and enabled and e.get_meta(&"lx_hunt", false) is bool and bool(e.get_meta(&"lx_hunt", false)):
		return cards_open() # the demo's hunting Keeper (demo_hunt.gd): exempt otherwise, but never attacks under a card
	if is_exempt(e) or not cards_open():
		return false
	if e is LxBossBase and int((e as LxBossBase).boss_state) == LxBossBase.BossState.INTRO:
		return false # its entrance plays under its own name card
	return true


static func shrines_for(e: LxEnemyBrain) -> PackedVector2Array:
	var ctx: Node = e.world_ctx if (e.world_ctx != null and is_instance_valid(e.world_ctx)) else Lx.world
	if ctx == null or not is_instance_valid(ctx) or not ctx.has_method("get_interactables"):
		return PackedVector2Array()
	var items: Array = ctx.call("get_interactables") as Array
	# D6 BUGS3 (perf): compared field by field; formatting a string key cost ~2 us a call, several calls a foe a frame.
	var cid: int = ctx.get_instance_id()
	var rid: String = str(ctx.get("current_region_id"))
	if cid == _shrine_ctx and items.size() == _shrine_n and rid == _shrine_key and not _shrine_key.is_empty():
		return _shrines
	_shrine_ctx = cid; _shrine_n = items.size(); _shrine_key = rid if not rid.is_empty() else "?"
	_shrines = PackedVector2Array()
	for it_v: Variant in items:
		if it_v is LxInteractable and is_instance_valid(it_v) and (it_v as LxInteractable).kind == "rest_shrine":
			_shrines.append((it_v as LxInteractable).pos)
	return _shrines


## A Bell Isle shrine sleeps until Wick has the lantern (LxRestShrine._is_dormant): no sanctuary before that.
static func _shrines_live() -> bool:
	return Lx.state == null or not (Lx.state.island_id == 1 and Lx.state.has_method("has_lantern") and not Lx.state.has_lantern())


static func wick_on_shrine(e: LxEnemyBrain) -> bool:
	if not e._has_player() or not _shrines_live():
		return false
	var w: Vector2 = e._get_real_wick_pos()
	for sp: Vector2 in shrines_for(e):
		if w.distance_squared_to(sp) <= SHRINE_SAFE_R * SHRINE_SAFE_R:
			return true
	return false


## No new attack may start (token claims refuse, a bypassing TELL/COMMIT is undone).
static func holds_attack(e: LxEnemyBrain) -> bool:
	if is_exempt(e) or _is_bossy(e):
		return false
	return e.fair_grace_t > 0.0 or cards_open() or wick_on_shrine(e) or wick_at_door(e)


## A hit that would land on Wick is dropped (arrival grace, or Wick on a shrine).
static func blocks_hit(e: LxEnemyBrain) -> bool:
	if is_exempt(e) or _is_bossy(e):
		return false
	return e.fair_grace_t > 0.0 or wick_on_shrine(e) or wick_at_door(e)


static func _attacking(s: int) -> bool:
	return s == LxEnemyBrain.State.TELL or s == LxEnemyBrain.State.COMMIT


## After the brain stepped: count the grace down, undo an attack start the brain made without the token.
static func after_step(e: LxEnemyBrain, prev_state: int, dt: float) -> void:
	if is_exempt(e):
		return
	var g: float = e.fair_grace_t
	if g > 0.0:
		e.fair_grace_t = maxf(0.0, g - dt)
	if _is_bossy(e):
		return
	if not _attacking(prev_state) and _attacking(e.state) and holds_attack(e):
		held_starts += 1
		e.state = prev_state
		e.state_timer = 0.0
		e.cooldown = maxf(e.cooldown, REVERT_COOLDOWN)
		e._release_token()


## After the leash clamp (brain.tick): a foe's body never stands inside a live rest shrine's ring.
static func keep_off_shrines(e: LxEnemyBrain) -> void:
	if is_exempt(e) or _is_bossy(e) or not _shrines_live():
		return
	# D6 INTEGRATE: the Light Thief's scripted flight with Pip (snatch loop round Wick's head on the plaza, the carry
	# west) is a story beat, not an approach: pushed off the plaza shrine's ring every tick it never reached its first
	# waypoint, so the rescue stalled on its first leg.
	if e is LxSnatcherBrain and (e as LxSnatcherBrain).is_pip_rescue():
		return
	for sp: Vector2 in shrines_for(e):
		var r: float = SHRINE_SAFE_R + e.body_radius + SHRINE_EDGE_PAD
		var d: Vector2 = e.pos - sp
		if d.length_squared() >= r * r:
			continue
		var a0: float = d.angle() if d.length_squared() > 0.01 else PI * 0.5
		for k: int in range(12): # straight out first, then round the ring (a wall or prop may block that side)
			var ang: float = a0 + (PI / 6.0) * float((k + 1) / 2) * (1.0 if k % 2 == 1 else -1.0)
			var p: Vector2 = e._collide_move(e.pos, sp + Vector2.from_angle(ang) * r, e.is_flying())
			if p.distance_squared_to(sp) >= (r - 2.5) * (r - 2.5):
				e.pos = p
				break
		e.position = e.pos.round()
