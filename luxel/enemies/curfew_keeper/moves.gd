extends RefCounted
## The Curfew Keeper's moves, Round 3 "Violence" (FRONTIER_GUARDIAN.md R3): the Rush (a straight charge, chained
## 2x, 3x in phase 2, +1 in a frenzy) whose chain always ends in a Bell Slam; the Bell Slam (a core blast and a
## shockwave ring that runs out across the yard); the Leap Smash (it vaults onto the spot Wick stood on); the
## Bell Whirl (a spinning pole sweep that drifts at Wick in phase 2); the Toll Counter. Phase 2 follows a landing
## with a slam. Each attack: tell (tracking, then locked), commit, recover (the punish window). Every tell goes
## through the brain's _scaled_tell (floors, Assist x1.0-1.5, Hard x0.88); lock points are fractions of the
## scaled tell, so Assist lengthens the escape time too. Each commit records the zone its tell showed and each
## hit logs whether Wick stood inside it (curfew_keeper_check's fairness gate).

const S_TELL: int = LxEnemyBrain.State.TELL
const S_COMMIT: int = LxEnemyBrain.State.COMMIT
const S_RECOVER: int = LxEnemyBrain.State.RECOVER
const AoeScript := preload("res://luxel/enemies/curfew_keeper/aoe.gd")
const SnuffScript := preload("res://luxel/enemies/curfew_keeper/snuff.gd") # D10: the Snuffer's Pounce (hunt phase 2 only)

## tell / commit / recover in seconds (_p2 = phase 2), cd = cooldown from the tell start (cd2 in phase 2), dmg in
## hearts (x the brain's damage scale), lock = the fraction of the tell after which the aim is frozen, r = hit
## radius, tg = the telegraph its tell draws (lane / ring), ctr = counter tell floor.
const ATTACKS: Dictionary = {
	"rush": {"tell": 0.50, "recover": 0.95, "recover_p2": 0.85, "cd": 1.7, "cd2": 1.3, "dmg": 2.0, "lock": 0.65, "r": 15.0, "tg": "lane"},
	"slam": {"tell": 0.55, "tell_p2": 0.50, "commit": 0.14, "recover": 1.30, "recover_p2": 1.10, "cd": 2.2, "cd2": 1.6, "dmg": 2.0, "lock": 1.0, "r": 46.0, "ring": 100.0, "tg": "ring"},
	"leap": {"tell": 0.55, "tell_p2": 0.50, "air": 0.42, "air_p2": 0.36, "recover": 1.00, "recover_p2": 0.85, "cd": 3.0, "cd2": 2.2, "dmg": 2.0, "lock": 0.7, "r": 44.0, "tg": "ring"},
	"whirl": {"tell": 0.50, "commit": 0.70, "recover": 1.10, "recover_p2": 0.95, "cd": 2.6, "cd2": 2.0, "dmg": 2.0, "lock": 0.8, "r": 54.0, "tg": "ring"},
	"toll": {"tell": 0.30, "commit": 0.16, "recover": 0.70, "cd": 2.2, "cd2": 1.6, "dmg": 1.0, "lock": 1.0, "r": 44.0, "ctr": true, "tg": "ring"},
	"snuff": {"tell": 0.90, "air": 0.36, "recover": 0.85, "cd": 8.0, "cd2": 8.0, "dmg": 2.0, "lock": 0.8, "r": 44.0, "tg": "ring"},
}
const TELL_SFX: Dictionary = {"rush": "keeper_rush_tell", "slam": "keeper_lightsout_tell", "leap": "keeper_vault_tell", "whirl": "keeper_sweep_tell", "toll": "keeper_toll_tell", "snuff": "keeper_snuff_tell"}
const RING_DMG: float = 1.0 # the slam's shockwave: one heart
const RING_SPEED: float = 200.0
const WHIRL_PICK: float = 44.0 # Wick closer than this: the Whirl (or a Slam)
const FAR_PICK: float = 104.0 # further than this: the Leap or the Rush; between: the Slam or the Rush
const COMBO_R: float = 112.0 # phase 2: a landing with Wick this close is followed by a Slam
const LEAP_H: float = 46.0
const LAND_HOLD: float = 0.12
const WHIRL_SPIN: float = 19.0
const WHIRL_DRIFT: float = 70.0
const RUSH_SPEED: Array[float] = [290.0, 330.0]
const RUSH_CHAIN: Array[int] = [2, 3]
const RUSH_OVERSHOOT: float = 64.0 # past the lock point: backing straight away along the lane is not enough
const RUSH_MIN: float = 60.0
const RUSH_MAX: float = 260.0
const RUSH_SKID: float = 0.14
const RUSH_STEP: float = 0.11 # footfall cadence (keeper_rush_step)
const RUSH_MAX_T: float = 1.6 # safety: a run never lasts longer than this
## D7 (blind round 5, clip 22: the finale's fatal lane drawn as a stub on the paving while he ran on up the grass and hit
## Wick): the run follows its painted lane exactly. The old run slid along whatever its collision pushed it off by more
## than half a pixel, missed its stop point and ran on past the lane's end until blocked (up to 1.6 s). Now the lane ends
## at the first wall, solid or lethal tile on its line, he runs straight along it and stops on it if something steps
## into it (a door, a block); the skid stays on it too. On open floor every position is the same as before. Everywhere:
## the hunt and the Foundry post (Marwan, 2026-12-06: "fix it, retune Assist only"; D7_INTEGRATE.md).
const LANE_SLIP: float = 1.5 # px a collision may nudge him before the lane counts as blocked (= _floor_reach's)
const BODY_LEAD: float = 32.0 # px his flat run pose reaches past the lane's round end, side on (run frames: 47 px ahead of his feet)
const TURN_RUSH_TELL: float = 6.0
const TURN_CHAIN: float = 12.0
const TURN_HEAVY: float = 5.0
const GHOST_EVERY: float = 0.035
const GHOST_LIFE: float = 0.20
const DUST_LIFE: float = 0.36
## Impact power (screen shake trauma before settings): heavy impacts are meant to rattle the screen.
const POW_SLAM: Array[float] = [0.85, 0.95]
const POW_LAND: float = 0.80
const POW_HIT: float = 0.60

var atk: String = ""
var dur: float = 0.0 # the scaled length of the current stage
var tell_len: float = 0.0
var tell_base: float = 0.0
var target: Vector2 = Vector2.ZERO # rush: Wick's (locked) point; leap: the landing point
var aim: float = 0.0 # locked facing (whirl drift direction)
var locked: bool = false
var hit_done: bool = false
var from_pos: Vector2 = Vector2.ZERO
var run_to: Vector2 = Vector2.ZERO # rush: where the run stops
var paint_to: Vector2 = Vector2.ZERO # rush: where its painted lane ends (run_to + his leading body, floor allowing)
var run_dir: Vector2 = Vector2.DOWN
var running: bool = false
var skid_t: float = 0.0
var chained: bool = false # the current tell follows another attack with no recovery between
var rush_left: int = 0
var land_t: float = 0.0
var air_t: float = 0.0
var serial: int = 0
var tell_end_t: float = 0.0
var clock: float = 0.0
var cds: Dictionary = {}
var motes: Array[Dictionary] = []
var ghosts: Array[Dictionary] = [] # {p, f, t}: rush after-images
var dust: Array[Dictionary] = [] # {p, v, t}
var fair: Array[Dictionary] = []
var zones: Dictionary = {} # serial -> {k: lane|ring, a, b, r}: the danger zone its tell showed
var aoe: RefCounted = AoeScript.new()
var snuff: RefCounted = SnuffScript.new()
var _stage: int = -1
var _run_t: float = 0.0
var _step_t: float = 0.0
var _ghost_t: float = 0.0
var _flips: Dictionary = {} # band -> attacks started from it (each band rotates its own moves)
var _pick_band: String = "" # the band of the last select() (counted only once the attack really begins)
var _hits: Dictionary = {} # serials that already landed (core and ring share one)
var _hit_serial: int = -1
var _hit_id: String = ""


func reset_all() -> void:
	atk = ""; cds.clear(); motes.clear(); ghosts.clear(); dust.clear(); fair.clear(); zones.clear(); _hits.clear()
	serial = 0; clock = 0.0; _flips.clear(); running = false; rush_left = 0
	aoe.call("clear"); snuff.call("reset")


func ready(id: String) -> bool:
	return float(cds.get(id, 0.0)) <= 0.0


func is_rushing() -> bool: return atk == "rush" and _stage == S_COMMIT and running
func is_skidding() -> bool: return atk == "rush" and _stage == S_COMMIT and not running
func is_airborne() -> bool: return (atk == "leap" or atk == "snuff") and _stage == S_COMMIT and air_t < dur
func is_whirling() -> bool: return atk == "whirl" and _stage == S_COMMIT
func cfg() -> Dictionary: return ATTACKS.get(atk, {}) as Dictionary


## Assist only (Marwan, 2026-12-06: "retune Assist only"): the Assist slider (1.0-1.5) also spaces his attacks out
## (recoveries and cooldowns x it). Exactly 1.0 without Assist, Hard mode included: his normal fight is unchanged.
## D10 (his "Match the old Assist", 2026-12-07): 55 % of the slider's stretch (x1.275 at full Assist, was x1.5), so the
## Assist fight sits back near its difficulty before the D7 lane fix.
const ASSIST_SPACE_K: float = 0.55
static func assist_space() -> float:
	if Lx.save == null or not Lx.save.settings.has("assist_tell_scale"): return 1.0
	return 1.0 + (clampf(float(Lx.save.settings["assist_tell_scale"]), 1.0, 1.5) - 1.0) * ASSIST_SPACE_K


## Height of the leap arc above its shadow (draw).
func air_h() -> float:
	if not is_airborne():
		return 0.0
	return sin(PI * clampf(air_t / maxf(dur, 0.01), 0.0, 1.0)) * LEAP_H


## Deterministic selection (R3.2). Returns "" while it should only stalk. Each band rotates its own moves so a
## fight never settles into one attack: close = Whirl / Slam, middle = Slam / Leap / Rush, far = Leap / Rush.
func select(k: LxEnemyBrain, dist: float, counter_ok: bool) -> String:
	if counter_ok and ready("toll"):
		return "toll"
	if k.cooldown > 0.0:
		return ""
	var op: String = str(snuff.call("opening_pick", k, dist, WHIRL_PICK)) # D10: phase 2 opens with the pounce
	if not op.is_empty(): return op
	if int(k.get("lamps")) >= LxCurfewKeeperBrain.LAMPS_MAX and ready("rush"):
		return "rush" # fed six bolts: a frenzy chain even up close
	var band: String = "far" if dist > FAR_PICK else ("mid" if dist > WHIRL_PICK else "close")
	var order := PackedStringArray(["leap", "rush"] if band == "far" else (["slam", "leap", "rush"] if band == "mid" else ["whirl", "slam"]))
	var n: int = int(_flips.get(band, 0))
	for i: int in range(order.size()):
		var id: String = str(snuff.call("swap", k, self, order[(n + i) % order.size()])) # D10: the pounce takes the leap's slot
		if ready(id):
			_pick_band = band
			return id
	return ""


## The first attack straight out of the dread beat: whatever fits the range, cooldowns ignored.
func opening(dist: float) -> String:
	return "whirl" if dist <= WHIRL_PICK else ("slam" if dist <= FAR_PICK else "leap")


func begin(k: LxEnemyBrain, id: String, is_chain: bool = false) -> void:
	atk = id
	serial += 1
	locked = false; hit_done = false; chained = is_chain; running = false; air_t = 0.0
	from_pos = k.pos; aim = k.facing
	target = k.call("wick_pos") as Vector2
	var c0: Dictionary = ATTACKS[id] as Dictionary
	var p2: bool = k.phase >= 2
	var base: float = float(c0.get("tell_p2", c0["tell"])) if p2 else float(c0["tell"])
	if id == "rush":
		rush_left = RUSH_CHAIN[1 if p2 else 0] - 1 + (1 if bool(k.call("take_frenzy")) else 0)
		_plan_run(k)
	elif id == "leap":
		_plan_leap(k)
	snuff.call("on_begin", k, self, id)
	_enter_tell(k, id, base)
	cds[id] = (float(c0.get("cd2", c0["cd"])) if p2 else float(c0["cd"])) * assist_space()
	k.is_counter_attack = bool(c0.get("ctr", false))
	k.call("emit_sfx", _tell_sfx(id))
	if not is_chain:
		k._emit_attack_started()
		if not _pick_band.is_empty(): _flips[_pick_band] = int(_flips.get(_pick_band, 0)) + 1
	_pick_band = ""


## A follow-up with no recovery between (a rush chain's closing slam, phase 2's landing slam).
func _chain(k: LxEnemyBrain, id: String, stat: String) -> void:
	begin(k, id, true)
	var st: Dictionary = k.get("stats") as Dictionary
	var a: Dictionary = st["attacks"] as Dictionary
	a[id] = int(a.get(id, 0)) + 1
	st[stat] = int(st.get(stat, 0)) + 1


func _enter_tell(k: LxEnemyBrain, id: String, base: float) -> void:
	var c: Dictionary = ATTACKS[id] as Dictionary
	tell_base = base
	tell_len = float(k.call("scaled_tell", tell_base, bool(c.get("ctr", false)), float(c["dmg"])))
	dur = tell_len
	k.state = S_TELL; k.state_timer = tell_len; k.last_tell_duration = tell_len
	_stage = S_TELL
	fair.append({"serial": serial, "id": id, "tell": tell_len, "base": tell_base, "ctr": bool(c.get("ctr", false)),
		"dmg": float(c["dmg"]), "tg": str(c.get("tg", "")), "t": clock})
	if fair.size() > 600: fair.pop_front()


func abort(k: LxEnemyBrain) -> void:
	atk = ""; _stage = -1; running = false; rush_left = 0; air_t = 0.0
	k.is_counter_attack = false; snuff.call("abort", k)


func step(k: LxEnemyBrain, dt: float) -> void:
	k.state_timer -= dt
	match k.state:
		S_TELL: _step_tell(k, dt)
		S_COMMIT: _step_commit(k, dt)
		S_RECOVER: _step_recover(k, dt)


func progress(k: LxEnemyBrain) -> float:
	if atk == "rush" and _stage == S_COMMIT:
		return 1.0 - clampf(skid_t / RUSH_SKID, 0.0, 1.0) if not running else clampf(_run_t / maxf(dur, 0.01), 0.0, 1.0)
	if (atk == "leap" or atk == "snuff") and _stage == S_COMMIT:
		return clampf(air_t / maxf(dur, 0.01), 0.0, 1.0)
	return clampf(1.0 - k.state_timer / maxf(dur, 0.01), 0.0, 1.0)


func _step_tell(k: LxEnemyBrain, dt: float) -> void:
	var c: Dictionary = cfg()
	var wp: Vector2 = k.call("wick_pos") as Vector2
	var lock_at: float = float(c.get("lock", 1.0))
	if not locked and lock_at < 1.0 and progress(k) >= lock_at:
		locked = true
	if not locked:
		match atk:
			"rush":
				k._turn_toward((wp - k.pos).angle(), TURN_CHAIN if chained else TURN_RUSH_TELL, dt)
				target = wp
				_plan_run(k)
			"leap":
				k._turn_toward((wp - k.pos).angle(), TURN_HEAVY, dt)
				target = wp
				_plan_leap(k)
			"snuff": snuff.call("track", k, self, dt)
			_:
				k._turn_toward((wp - k.pos).angle(), TURN_HEAVY, dt)
		aim = k.facing
	if k.state_timer <= 0.0:
		_enter_commit(k)


## The run: straight at the locked point, 64 px past it, 60-260 px long, clipped to the yard.
func _plan_run(k: LxEnemyBrain) -> void:
	var to_t: Vector2 = target - k.pos
	run_dir = to_t.normalized() if to_t.length() > 1.0 else Vector2.from_angle(k.facing)
	var want: float = clampf(to_t.length() + RUSH_OVERSHOOT, RUSH_MIN, RUSH_MAX)
	var r: Rect2 = (k.get("territory") as Rect2).grow(-k.body_radius)
	var room: float = want
	if r.size.x > 0.0 and r.size.y > 0.0:
		if run_dir.x > 0.001: room = minf(room, (r.end.x - k.pos.x) / run_dir.x)
		elif run_dir.x < -0.001: room = minf(room, (r.position.x - k.pos.x) / run_dir.x)
		if run_dir.y > 0.001: room = minf(room, (r.end.y - k.pos.y) / run_dir.y)
		elif run_dir.y < -0.001: room = minf(room, (r.position.y - k.pos.y) / run_dir.y)
	room = _floor_reach(k, k.pos, room) # the lane stops where his body would (hunt and post alike)
	run_to = k.pos + run_dir * maxf(0.0, room)
	from_pos = k.pos
	paint_to = run_to + run_dir * _floor_reach(k, run_to, BODY_LEAD * absf(run_dir.x))


## How far along run_dir he can really run on floor: up to the first wall, solid or lethal tile (blind round 3: in a hunt
## room his lane was painted across a house front he could never cross). The run itself already stops at walls.
func _floor_reach(k: LxEnemyBrain, from_p: Vector2, room: float) -> float:
	var ctx: Node = k.world_ctx
	if ctx == null or not is_instance_valid(ctx) or not ctx.has_method("collide"):
		return room
	var d: float = 4.0
	while d <= room + 3.99:
		var dd: float = minf(d, room)
		var p: Vector2 = from_p + run_dir * dd
		var c: Vector2 = ctx.call("collide", p, k.body_radius) as Vector2
		if c.distance_to(p) > LANE_SLIP or (ctx.has_method("is_lethal_void_at") and bool(ctx.call("is_lethal_void_at", p))):
			return maxf(0.0, d - 4.0)
		d += 4.0
	return room


## The furthest free point on the lane between `a` and `b` (a is free): where a blocked run stops, never off its line.
func _free_on_lane(k: LxEnemyBrain, a: Vector2, b: Vector2) -> Vector2:
	var lo: float = 0.0
	var hi: float = 1.0
	for _i: int in range(5):
		var m: float = (lo + hi) * 0.5
		var p: Vector2 = a.lerp(b, m)
		if (k.call("_collide_move", a, p, false) as Vector2).distance_to(p) > LANE_SLIP: hi = m
		else: lo = m
	return a.lerp(b, lo)


## The landing point: where Wick stands, kept inside the yard and off walls.
func _plan_leap(k: LxEnemyBrain) -> void:
	var r: Rect2 = (k.get("territory") as Rect2).grow(-k.body_radius - 2.0)
	if r.size.x > 0.0 and r.size.y > 0.0:
		target = Vector2(clampf(target.x, r.position.x, r.end.x), clampf(target.y, r.position.y, r.end.y))
	var ctx: Node = k.world_ctx
	if ctx != null and is_instance_valid(ctx) and ctx.has_method("collide"):
		target = ctx.call("collide", target, k.body_radius) as Vector2
	from_pos = k.pos


func _enter_commit(k: LxEnemyBrain) -> void:
	var c: Dictionary = cfg()
	tell_end_t = clock
	k.state = S_COMMIT; _stage = S_COMMIT
	locked = true
	var p2: bool = k.phase >= 2
	match atk:
		"rush":
			_plan_run(k)
			k.facing = run_dir.angle()
			dur = from_pos.distance_to(run_to) / RUSH_SPEED[1 if p2 else 0]
			running = true; _run_t = 0.0; _step_t = 0.0; _ghost_t = 0.0; skid_t = RUSH_SKID
			k.state_timer = dur + RUSH_SKID
			_zone("lane", from_pos, run_to, float(c["r"]))
			k.call("emit_sfx", "keeper_rush_step")
		"leap":
			_plan_leap(k)
			dur = float(c["air_p2"]) if p2 else float(c["air"])
			k.state_timer = dur + LAND_HOLD
			air_t = 0.0
			if from_pos.distance_to(target) > 1.0: k.facing = (target - from_pos).angle()
			_zone("ring", target, target, float(c["r"]))
			k.call("emit_sfx", "keeper_vault_air")
		"snuff": snuff.call("commit", k, self)
		"slam":
			dur = float(c["commit"]); k.state_timer = dur
			_zone("ring", k.pos, k.pos, float(c["ring"]))
			_slam_impact(k)
		"whirl":
			dur = float(c["commit"]); k.state_timer = dur
			var drift: float = WHIRL_DRIFT * dur if p2 else 0.0
			_zone("lane", k.pos, k.pos + Vector2.from_angle(aim) * drift, float(c["r"]))
			k.call("emit_sfx", "keeper_vault_air")
			AoeScript.impact(k.pos, 0.30, k._is_on_screen())
		"toll":
			dur = float(c["commit"]); k.state_timer = dur
			_zone("ring", k.pos, k.pos, float(c["r"]))
			k.call("emit_sfx", "keeper_toll")
			AoeScript.impact(k.pos, 0.40, k._is_on_screen())


func _zone(kind_s: String, a: Vector2, b: Vector2, r: float) -> void:
	zones[serial] = {"k": kind_s, "a": a, "b": b, "r": r}
	zones.erase(serial - 40)


func _step_commit(k: LxEnemyBrain, dt: float) -> void:
	var c: Dictionary = cfg()
	var wp: Vector2 = k.call("wick_pos") as Vector2
	if atk == "snuff": snuff.call("step", k, self, dt, wp); return
	match atk:
		"rush":
			_step_rush(k, dt)
			return
		"leap":
			_step_leap(k, dt, wp)
			return
		"whirl":
			k.facing = wrapf(k.facing + WHIRL_SPIN * dt, -PI, PI)
			if k.phase >= 2:
				k._move_step(Vector2.from_angle(aim) * WHIRL_DRIFT * dt, false)
				k.call("clamp_territory")
			if wp.distance_to(k.pos) <= float(c["r"]) and _hit(k, float(c["dmg"]), k.pos, serial, atk):
				k.call("emit_sfx", "keeper_sweep")
				AoeScript.impact(wp, POW_HIT, true)
		"toll":
			if wp.distance_to(k.pos) <= lerpf(12.0, float(c["r"]), progress(k)):
				_hit(k, float(c["dmg"]), k.pos, serial, atk)
	if k.state_timer > 0.0:
		return
	if atk == "whirl": k.facing = aim
	_enter_recover(k)


## The Bell Slam lands: the core blasts everything within 46 px, a shockwave ring runs out to 100 px.
func _slam_impact(k: LxEnemyBrain) -> void:
	var c: Dictionary = ATTACKS["slam"] as Dictionary
	var wp: Vector2 = k.call("wick_pos") as Vector2
	if wp.distance_to(k.pos) <= float(c["r"]):
		_hit(k, float(c["dmg"]), k.pos, serial, "slam")
	aoe.call("add_ring", k.pos, float(c["r"]) - 4.0, float(c["ring"]), RING_SPEED, serial, "slam")
	var p2: bool = k.phase >= 2
	_boom(k, k.pos, POW_SLAM[1 if p2 else 0], 14, 22.0)
	k.call("emit_sfx", "keeper_cap"); k.call("emit_sfx", "keeper_vault_land")


func _step_leap(k: LxEnemyBrain, dt: float, wp: Vector2) -> void:
	if air_t < dur:
		air_t += dt
		var f: float = clampf(air_t / maxf(dur, 0.01), 0.0, 1.0)
		k.pos = from_pos.lerp(target, f)
		k.position = k.pos.round()
		if air_t >= dur:
			_land(k, wp)
		return
	land_t += dt
	if k.state_timer > 0.0:
		return
	if k.phase >= 2 and wp.distance_to(k.pos) <= COMBO_R and bool(k.call("wick_in_territory", LxCurfewKeeperBrain.YARD_EDGE)) and k._is_on_screen():
		_chain(k, "slam", "combos")
		return
	_enter_recover(k)


func _land(k: LxEnemyBrain, wp: Vector2) -> void:
	k.pos = target; k.position = k.pos.round(); land_t = 0.0
	var c: Dictionary = ATTACKS["leap"] as Dictionary
	if wp.distance_to(k.pos) <= float(c["r"]):
		_hit(k, float(c["dmg"]), k.pos, serial, "leap")
	_boom(k, k.pos, POW_LAND, 16, 18.0)
	k.call("emit_sfx", "keeper_vault_land"); k.call("emit_sfx", "keeper_break_bell")


func _boom(k: LxEnemyBrain, at: Vector2, power: float, n: int, scar_r: float) -> void:
	AoeScript.impact(at, power, k._is_on_screen())
	aoe.call("burst", at, n, 120.0 * power, k.phase >= 2)
	aoe.call("scar", at, scar_r)
	AoeScript.kick_dust_ring(dust, at, 8)


## Deals once per attack serial (a slam's core and its ring share one): logs which attack and serial landed it.
func _hit(k: LxEnemyBrain, dmg: float, from_p: Vector2, s: int, id: String) -> bool:
	if _hits.has(s):
		return false
	_hit_serial = s; _hit_id = id
	var ok: bool = bool(k.call("deal", dmg, from_p))
	if ok:
		_hits[s] = true
		_hits.erase(s - 40)
	return ok


func _step_rush(k: LxEnemyBrain, dt: float) -> void:
	var spd: float = RUSH_SPEED[1 if k.phase >= 2 else 0]
	var wp: Vector2 = k.call("wick_pos") as Vector2
	if running:
		_run_t += dt
		var before: Vector2 = k.pos
		var want: float = minf(spd * dt, k.pos.distance_to(run_to))
		# D7: along the painted lane, never slid off it
		var nxt: Vector2 = k.pos.move_toward(run_to, want)
		var blocked: bool = (k.call("_collide_move", before, nxt, false) as Vector2).distance_to(nxt) > LANE_SLIP
		k.pos = _free_on_lane(k, before, nxt) if blocked else nxt
		k.call("clamp_territory")
		if wp.distance_to(Geometry2D.get_closest_point_to_segment(wp, before, k.pos)) <= float(cfg()["r"]):
			if _hit(k, float(cfg()["dmg"]), k.pos - run_dir * 8.0, serial, "rush"):
				k.call("emit_sfx", "keeper_rush_hit")
				AoeScript.impact(wp, POW_HIT, true)
				aoe.call("burst", wp, 6, 70.0, k.phase >= 2)
		_step_t += dt
		if _step_t >= RUSH_STEP:
			_step_t -= RUSH_STEP
			k.call("emit_sfx", "keeper_rush_step")
			AoeScript.kick_dust(dust, run_dir, k.pos, 3)
			if Lx.events != null and k._is_on_screen(): Lx.events.shake_requested.emit(0.22)
		_ghost_t += dt
		if _ghost_t >= GHOST_EVERY:
			_ghost_t -= GHOST_EVERY
			ghosts.append({"p": before, "f": k.facing, "t": 0.0})
			if ghosts.size() > 6: ghosts.pop_front()
		if k.pos.distance_to(run_to) < 0.5 or blocked or _run_t >= RUSH_MAX_T:
			running = false; skid_t = RUSH_SKID
			AoeScript.kick_dust(dust, run_dir, k.pos, 5)
		return
	skid_t -= dt
	var sk: Vector2 = k.pos + run_dir * spd * 0.22 * clampf(skid_t / RUSH_SKID, 0.0, 1.0) * dt
	if (k.get("territory") as Rect2).grow(-k.body_radius).has_point(sk) and (k.call("_collide_move", k.pos, sk, false) as Vector2).distance_to(sk) <= LANE_SLIP:
		k.pos = sk # D7: the skid stays on the lane too (into a solid its push-out threw him up to ~50 px sideways)
	k.call("clamp_territory")
	if skid_t > 0.0:
		return
	var go_on: bool = bool(k.call("wick_in_territory", LxCurfewKeeperBrain.YARD_EDGE)) and k._is_on_screen()
	if rush_left > 0 and go_on:
		rush_left -= 1
		serial += 1
		locked = false; hit_done = false; chained = true
		target = wp
		_plan_run(k)
		_enter_tell(k, "rush", float((ATTACKS["rush"] as Dictionary)["tell"]))
		k.call("emit_sfx", _tell_sfx("rush"))
		return
	if go_on:
		_chain(k, "slam", "finishers") # every chain ends in a Bell Slam where it stops
		return
	_enter_recover(k)


func _kick_dust(at: Vector2, n: int) -> void: AoeScript.kick_dust(dust, run_dir, at, n) # demo_steal.gd and the trailer call it


func _enter_recover(k: LxEnemyBrain) -> void:
	var c: Dictionary = cfg()
	dur = (float(c.get("recover_p2", c["recover"])) if k.phase >= 2 else float(c["recover"])) * assist_space()
	land_t = 0.0; running = false; air_t = 0.0
	k.state = S_RECOVER; k.state_timer = dur; k.last_recover_duration = dur; _stage = S_RECOVER
	k.is_counter_attack = bool(c.get("ctr", false))


func _step_recover(k: LxEnemyBrain, dt: float) -> void:
	land_t += dt
	if k.state_timer <= 0.0:
		atk = ""; _stage = -1
		k.is_counter_attack = false
		k.call("after_attack")


## The rush's bark (the intake through iron) at most once per BARK_GAP_S of fight, the two takes in turn; the rushes
## between keep a quiet foot-plant as their sound cue (blind round 3: the same "HWAH!" 40+ times in one fight).
## Fight time, not wall time, and shared by every Keeper (the hunt's follow him from room to room).
const BARK_GAP_S: float = 6.5
const BARK_TAKES: Array[String] = ["keeper_rush_tell", "keeper_rush_tell_b"]
static var _bark_clock: float = 100.0
static var _bark_at: float = -100.0
static var _bark_take: int = -1


func _tell_sfx(id: String) -> String:
	if id != "rush":
		return str(TELL_SFX.get(id, ""))
	if _bark_clock - _bark_at < BARK_GAP_S:
		return "keeper_rush_tell_soft"
	_bark_at = _bark_clock
	_bark_take = (_bark_take + 1) % BARK_TAKES.size()
	return BARK_TAKES[_bark_take]


## Called every tick by the brain: cooldowns, the fairness clock, motes, after-images, dust, the violence (rings,
## debris, scars) and the shockwave hit test.
func tick_fx(k: LxEnemyBrain, dt: float) -> void:
	clock += dt
	_bark_clock += dt; snuff.call("tick", k, dt)
	for id: String in cds.keys():
		cds[id] = maxf(0.0, float(cds[id]) - dt)
	for m: Dictionary in motes:
		m["t"] = float(m["t"]) + dt
	while not motes.is_empty() and float(motes[0]["t"]) > 0.45:
		motes.pop_front()
	for g: Dictionary in ghosts:
		g["t"] = float(g["t"]) + dt
	while not ghosts.is_empty() and float(ghosts[0]["t"]) > GHOST_LIFE:
		ghosts.pop_front()
	for d: Dictionary in dust:
		d["t"] = float(d["t"]) + dt
		d["p"] = (d["p"] as Vector2) + (d["v"] as Vector2) * dt
		d["v"] = (d["v"] as Vector2) * maxf(0.0, 1.0 - 5.0 * dt)
	while not dust.is_empty() and float(dust[0]["t"]) > DUST_LIFE:
		dust.pop_front()
	aoe.call("tick", dt)
	if k.state == LxEnemyBrain.State.DEAD or not k._has_player():
		return
	for r: Dictionary in (aoe.call("ring_hits", k.call("wick_pos") as Vector2) as Array):
		if _hit(k, RING_DMG, r["c"] as Vector2, int(r["serial"]), str(r["id"]) + "_ring"):
			k.call("emit_sfx", "keeper_rush_hit")
			AoeScript.impact(k.call("wick_pos") as Vector2, 0.45, true)


## The brain's deal() reports each landed hit here: which attack, how long after its tell ended, and whether Wick
## stood inside the zone that tell showed (8 px for his body and a frame of motion).
func log_damage(k: LxEnemyBrain, dmg: float) -> void:
	var st: Dictionary = k.get("stats") as Dictionary
	var arr: Array = st.get("fair", []) as Array
	var wp: Vector2 = k.call("wick_pos") as Vector2
	arr.append({"serial": _hit_serial, "id": _hit_id, "dmg": dmg, "since_tell_end": clock - tell_end_t, "t": clock,
		"inside": in_zone(_hit_serial, wp, 8.0), "inside0": in_zone(_hit_serial, wp, 0.5)}) # D7: no pad (keeper_lane_probe)
	if arr.size() > 400: arr.pop_front()


func in_zone(s: int, p: Vector2, pad: float) -> bool:
	var z: Dictionary = zones.get(s, {}) as Dictionary
	if z.is_empty():
		return false
	var a: Vector2 = z["a"] as Vector2
	var b: Vector2 = z["b"] as Vector2
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) <= float(z["r"]) + pad


func spawn_mote(k: LxEnemyBrain, from_p: Vector2) -> void:
	motes.append({"from": from_p, "to": k.pos + Vector2(0.0, -20.0), "t": 0.0})
	if motes.size() > 12: motes.pop_front()
