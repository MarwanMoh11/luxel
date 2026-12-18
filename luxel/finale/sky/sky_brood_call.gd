extends RefCounted
## FINALE3 KEEPFIGHT: the Keeper's minions are part of the fight (Marwan: "the minions for the boss dont attack?").
## Three causes, measured (notes/FINALE3_KEEPFIGHT.md): the Keeper took the director's token the instant it freed
## (ignoring the gap), the brood stretch's Keeper never yielded at all, and a minion's post stayed where it was first
## placed, so once Wick moved it never had him in reach again. Now:
##   turns   after each of his attacks a minion that is ready gets the next turn (he holds off up to TURN_WAIT s); after a
##           minion attacks, he goes again. Still one attacker at a time (the director's token).
##   posts   a minion that has lost Wick (out of its reach or sight) picks a new post on his flank at a measured walk.
##           It never chases: it walks to a fixed spot and holds it, like every brood post.
##   rise    his toll calls the brood up out of pools of his own tar on Wick's flanks: the pool spreads for RISE_T s
##           (harmless, warned) and the brood climbs out of it. No walking in from nowhere, no bell on the floor.

const Flow := preload("res://luxel/finale/sky/sky_flow.gd")

const TURN_WAIT: float = 1.4
const RISE_T: float = 0.85
const POOL_LIFE: float = 1.6
const REPOST_EVERY: float = 0.5
const POST_MIN: float = 30.0
const SPEED_UP: float = 1.5      # their measured walk is quicker in the finale (they were left behind)
## Against the super lantern (after the fusion) the brood were tuned for fists: a wisp died in a tenth of a second,
## before its first tell. In play these are its hit points while the super lantern is lit (measured, notes).
const TOUGH: Dictionary = {"brood_wisp": 55.0, "brood_husk": 70.0, "brood_maw": 120.0, "sky_thornwing": 60.0, "sky_toll_jelly": 80.0}


## A minion called after the fusion: tough enough to take its turn, and only a dash, a parry or its own recover
## staggers it (brood_base.gd reads `fin_poise`), so a held stream of bolts can't stagger-lock it.
static func toughen(f: LxSkyFinale, e: LxEnemyBrain) -> void:
	if f.kit == null or not is_instance_valid(f.kit) or not TOUGH.has(e.kind):
		return
	e.max_hp = float(TOUGH[e.kind])
	e.hp = e.max_hp
	e.set_meta(&"fin_poise", true)


static func c(key: String, a: float = 1.0) -> Color:
	var col: Color = LxPalette.color(key)
	col.a = a
	return col


static func boss_of(f: LxSkyFinale) -> LxEnemyBrain:
	if f.stage in ["hurts", "sky"] and f.keeper != null and is_instance_valid(f.keeper):
		return f.keeper
	if f.stage == "hopeless" and f.old_keeper != null and is_instance_valid(f.old_keeper):
		return f.old_keeper
	return null


static func busy(e: LxEnemyBrain) -> bool:
	return e.state in [LxEnemyBrain.State.TELL, LxEnemyBrain.State.COMMIT, LxEnemyBrain.State.RECOVER]


# ---- turns --------------------------------------------------------------------------------------------------------

static func share_turns(f: LxSkyFinale, dt: float) -> void:
	var boss: LxEnemyBrain = boss_of(f)
	var st: Dictionary = f.get_meta(&"kf_turn", {"owed": false, "t": 0.0, "was": false}) as Dictionary
	var ready: int = 0
	var add_busy: bool = false
	for e: LxEnemyBrain in f.adds:
		if not is_instance_valid(e) or not e.is_alive():
			continue
		if e.state == LxEnemyBrain.State.TELL or e.state == LxEnemyBrain.State.COMMIT:
			add_busy = true
		elif e.state in [LxEnemyBrain.State.POSITION, LxEnemyBrain.State.WAIT_TOKEN]:
			ready += 1
	if boss != null:
		var striking: bool = boss.state == LxEnemyBrain.State.TELL or boss.state == LxEnemyBrain.State.COMMIT
		if boss is LxSkyKeeper and not (boss as LxSkyKeeper).sky():
			striking = striking or (boss as LxSkyKeeper).hazards.busy_fresh(0.5)
		elif busy(boss) or (boss is LxSkyKeeper and (boss as LxSkyKeeper).hazards.busy()):
			striking = true
		if striking:
			st["was"] = true
		elif bool(st["was"]):
			st["was"] = false
			if ready > 0:
				st["owed"] = true
				st["t"] = 0.0
	if add_busy:
		st["owed"] = false
	if bool(st["owed"]):
		st["t"] = float(st["t"]) + dt
		if float(st["t"]) >= TURN_WAIT or ready == 0:
			st["owed"] = false
	# the owed turn goes round: the ready minion that struck longest ago takes a post right on Wick's flank (repost)
	var next_id: int = 0
	for e: LxEnemyBrain in f.adds:
		if is_instance_valid(e) and e.state == LxEnemyBrain.State.TELL and not e.has_meta(&"kf_told"):
			e.set_meta(&"kf_told", true)
			e.set_meta(&"kf_last", f.total_t)
		elif is_instance_valid(e) and e.state != LxEnemyBrain.State.TELL:
			e.remove_meta(&"kf_told")
	# always: the brood strike in rotation, never the same one over and over; one already in reach goes first
	var oldest: float = INF
	var wq: LxWick = f.wick()
	for e: LxEnemyBrain in f.adds:
		if wq != null and is_instance_valid(e) and e.is_alive() and e is LxBroodBrain \
				and e.state in [LxEnemyBrain.State.POSITION, LxEnemyBrain.State.WAIT_TOKEN]:
			var in_reach: bool = e.pos.distance_to(wq.global_position) <= (e as LxBroodBrain).attack_range
			var last: float = float(e.get_meta(&"kf_last", -1.0)) - (1000.0 if in_reach else 0.0)
			if last < oldest:
				oldest = last
				next_id = e.get_instance_id()
	st["next"] = next_id
	f.set_meta(&"kf_turn", st)
	for e: LxEnemyBrain in f.adds:
		if is_instance_valid(e):
			e.set_meta(&"fin_hold", next_id != 0 and e.get_instance_id() != next_id)
	# he waits for that minion only while it can really strike (in reach, in sight); otherwise he goes on
	var can_strike: bool = false
	var w2: LxWick = f.wick()
	for e: LxEnemyBrain in f.adds:
		if w2 != null and is_instance_valid(e) and e.get_instance_id() == next_id and e is LxBroodBrain:
			can_strike = e.pos.distance_to(w2.global_position) <= (e as LxBroodBrain).attack_range + 16.0
	var hold: bool = (bool(st["owed"]) and can_strike) or add_busy
	if f.keeper != null and is_instance_valid(f.keeper):
		f.keeper.yield_turn = hold
	if f.old_keeper != null and is_instance_valid(f.old_keeper):
		f.old_keeper.set_meta(&"fin_yield", hold)


# ---- posts: a minion that lost Wick takes a new post on his flank ------------------------------------------------

static func repost(f: LxSkyFinale, dt: float) -> void:
	var w: LxWick = f.wick()
	if w == null:
		return
	var wp: Vector2 = w.global_position
	var r: Rect2 = f.floor_rect.grow(-16.0)
	var boss: LxEnemyBrain = boss_of(f)
	for e: LxEnemyBrain in f.adds:
		if not is_instance_valid(e) or not e.is_alive() or not (e is LxBroodBrain):
			continue
		if e.state not in [LxEnemyBrain.State.POSITION, LxEnemyBrain.State.WAIT_TOKEN, LxEnemyBrain.State.ROUTINE, LxEnemyBrain.State.RETURN]:
			continue
		var turn: bool = int((f.get_meta(&"kf_turn", {}) as Dictionary).get("next", 0)) == e.get_instance_id()
		var cd: float = float(e.get_meta(&"kf_rp", 0.0)) - dt
		if cd > 0.0:
			e.set_meta(&"kf_rp", cd)
			continue
		e.set_meta(&"kf_rp", REPOST_EVERY * (0.5 if turn else 1.0))
		var b: LxBroodBrain = e as LxBroodBrain
		var reach: float = b.attack_range
		var d: float = e.pos.distance_to(wp)
		if d <= reach * (0.75 if turn else 0.9) and d >= 20.0 and b._has_clear_view(e.pos, wp):
			continue
		var want: float = clampf(reach * (0.5 if turn else 0.62), POST_MIN, 96.0)
		var dir: Vector2 = (e.pos - wp).normalized() if d > 1.0 else Vector2.RIGHT
		if boss != null and dir.dot((boss.pos - wp).normalized()) > 0.85: # never stand in his line: step to the flank
			dir = dir.rotated(1.1 * (1.0 if e.slot % 2 == 0 else -1.0))
		var post: Vector2 = wp + dir * want
		if e.is_flying(): # wings keep a high post (in the shot) above him
			post = wp + Vector2(dir.x * want * 0.6, -want * 0.8)
		post = Vector2(clampf(post.x, r.position.x, r.end.x), clampf(post.y, r.position.y, r.end.y))
		e.home = post
		b.post = post
		if e.state in [LxEnemyBrain.State.ROUTINE, LxEnemyBrain.State.RETURN]:
			e.state = LxEnemyBrain.State.POSITION


# ---- rise: his toll calls them up out of his tar -----------------------------------------------------------------

static func cap(f: LxSkyFinale) -> int:
	if f.stage == "hurts" and f.keeper != null and is_instance_valid(f.keeper):
		return 3 if f.keeper.phase2 else 2
	return 2


static func pending(f: LxSkyFinale) -> int:
	var n: int = 0
	for p: Dictionary in f.get_meta(&"kf_rises", []) as Array:
		if not bool(p["up"]):
			n += 1
	return n


static func room_for_more(f: LxSkyFinale) -> bool:
	return Flow.live_adds(f) + pending(f) < cap(f)


## The posts round Wick: his two flanks across the line to the Keeper, then behind him.
static func posts(f: LxSkyFinale, wp: Vector2) -> Array[Vector2]:
	var boss: LxEnemyBrain = boss_of(f)
	var ax: Vector2 = ((boss.pos - wp).normalized() if boss != null and boss.pos.distance_to(wp) > 1.0 else Vector2.UP)
	var r: Rect2 = f.floor_rect.grow(-22.0)
	var out: Array[Vector2] = []
	for o: Vector2 in [ax.orthogonal() * 64.0 + ax * 10.0, -ax.orthogonal() * 64.0 + ax * 10.0, -ax * 58.0]:
		var p: Vector2 = wp + o
		out.append(Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y)))
	return out


## Call `kinds` up out of the tar (as many as there is room for). Returns how many rise.
static func summon(f: LxSkyFinale, kinds: Array) -> int:
	var w: LxWick = f.wick()
	if w == null:
		return 0
	var list: Array = f.get_meta(&"kf_rises", []) as Array
	var spots: Array[Vector2] = posts(f, w.global_position)
	var n: int = 0
	for kind: Variant in kinds:
		if not room_for_more(f):
			break
		var at: Vector2 = spots[(f.add_serial + n) % spots.size()]
		list.append({"kind": str(kind), "at": at, "t": 0.0, "up": false})
		n += 1
	f.set_meta(&"kf_rises", list)
	if n > 0:
		f.set_meta(&"kf_rise", true) # the check's still label
		Flow.ring_bell(f, n > 1)
	return n


static func tick_rises(f: LxSkyFinale, dt: float) -> void:
	var list: Array = f.get_meta(&"kf_rises", []) as Array
	if list.is_empty():
		return
	for i: int in range(list.size() - 1, -1, -1):
		var p: Dictionary = list[i]
		p["t"] = float(p["t"]) + dt
		if not bool(p["up"]) and float(p["t"]) >= RISE_T:
			p["up"] = true
			var at: Vector2 = p["at"] as Vector2
			var e: LxEnemyBrain = Flow.spawn_add(f, str(p["kind"]), at, at, true)
			if e != null:
				toughen(f, e)
				e.state = LxEnemyBrain.State.NOTICE
				e.state_timer = 0.35
				var w: LxWick = f.wick()
				if w != null:
					e.facing = (w.global_position - at).angle()
					w.spawn_sparks(at + Vector2(0.0, -4.0), Vector2.UP, 8, LxPalette.color("void"), 30.0, 80.0, 0.4)
				Flow._sfx("brood_wisp_land", at)
		if float(p["t"]) >= RISE_T + POOL_LIFE:
			list.remove_at(i)
	f.set_meta(&"kf_rises", list)


## The pools (on the ground node, under the actors): his tar welling up, bubbling, then seeping away.
static func draw_rises(f: LxSkyFinale, ci: CanvasItem) -> void:
	var clk: float = f.total_t
	for p: Dictionary in f.get_meta(&"kf_rises", []) as Array:
		var t: float = float(p["t"])
		var b: Vector2 = (p["at"] as Vector2).round()
		var grow: float = clampf(t / RISE_T, 0.0, 1.0)
		var fade: float = 1.0 if t < RISE_T else clampf(1.0 - (t - RISE_T) / POOL_LIFE, 0.0, 1.0)
		var rx: float = roundf(4.0 + 12.0 * ease(grow, 0.6))
		var ry: float = maxf(2.0, roundf(rx * 0.45))
		LxSkyDraw.oval(ci, b, rx + 2.0, ry + 1.0, c("wine", 0.55 * fade)) # the warning edge: something comes up here
		LxSkyDraw.oval(ci, b, rx, ry, c("void", 0.95 * fade))
		ci.draw_rect(Rect2(b + Vector2(-rx * 0.5, -2.0).round(), Vector2(roundf(rx * 0.4), 2.0)), c("dusk", 0.7 * fade))
		if t < RISE_T: # bubbles rising and popping
			for i: int in 3:
				var ph: float = fmod(clk * 2.4 + float(i) * 0.37, 1.0)
				var q: Vector2 = (b + Vector2(float(i - 1) * rx * 0.5, -ph * 6.0)).round()
				ci.draw_rect(Rect2(q, Vector2(2.0, 2.0)), c("plum" if ph < 0.8 else "mauve", 0.9 * grow))
			if int(clk * 3.0) % 4 != 0:
				ci.draw_rect(Rect2(b + Vector2(2.0, -1.0), Vector2(2.0, 2.0)), c("ice", 0.8 * grow))
