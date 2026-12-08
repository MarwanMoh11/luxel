class_name LxValetDialCtl
extends RefCounted
## The Clockwork Valet's hand on his floor (D4J; docs/fullgame/compete/work/D4J_VALET.md): he drives the workshop's
## dial (luxel/islands/1/workshop/ws_dial.gd) and his tin footmen. Three movements:
##   I   Tick (100-66%): when his opening ends he turns his own key and the dial wakes; the inner ring turns.
##   II  The works open (66-33%): lights out; both rings turn, opposite ways. Every SELF_WIND_S he winds his own key
##       (0.6 s; the `self_wind` pose, key under his hand, not open): both rings reverse and the wells change: the
##       open pair shuts, the other pair opens (each after its 0.9 s tell). Two tin footmen rise on the hatches.
##   III Midnight (33-0%): the great hand rises from the hub; the rings turn faster; the 12/6 wells stay open, the 3/9
##       pair cycles with each self-wind; he keeps to his hub and strikes down the hand (valet_moves.gd).
## On his death: midnight (the rings grind to a stop, every well shuts). On a reset: still floor.

const SPEEDS: Array[Vector2] = [Vector2(0.5, 0.0), Vector2(0.45, -0.32), Vector2(0.6, -0.42)]
const SELF_WIND_S: Array[float] = [0.0, 7.0, 6.0]
const SELF_WIND_POSE: float = 0.6
const WELL_TELL: float = 0.9
const HATCHES: Array[Vector2] = [Vector2(104.0, 228.0), Vector2(376.0, 92.0)]
const FM_CAP: Array[int] = [0, 2, 3]
const FM_EVERY: float = 7.0
const HATCH_MIN_D: float = 60.0
const HUB_STAND: float = 16.0
const HAND_FROM: float = 30.0      # D10: the hand blade counts from the hub plate's edge (the hub is his own spot)
const HAND_CLEAR_PAD: float = 10.0 # D10: the blade's half width (6) + 4 px of floor between it and a lunge lane

var v: LxBossBase = null
var dial: LxWsDial = null
var woke: bool = false
var wind_t: float = 0.0
var self_winding: bool = false
var pair: int = 0                  # the pair that opens next (0: 12/6, 1: 3/9)
var fm_t: float = 0.0
var _serial: int = 0
var _sign: float = 1.0
var stats: Dictionary = {}


func _init(p_boss: LxBossBase) -> void:
	v = p_boss
	reset()


func reset() -> void:
	woke = false; wind_t = 0.0; self_winding = false; pair = 0; fm_t = 2.0; _sign = 1.0
	stats = {"self_winds": 0, "footmen": 0}
	if dial != null and is_instance_valid(dial):
		dial.rest()


func find() -> void:
	if dial != null and is_instance_valid(dial):
		return
	var w: Node = v.world_ctx
	if w != null and is_instance_valid(w) and w.has_method("get_interactables"):
		for it_v: Variant in w.call("get_interactables") as Array:
			if it_v is LxWsDial:
				dial = it_v as LxWsDial
				return


func hub() -> Vector2:
	return dial.pos if dial != null else v.home


func at_hub() -> bool:
	return dial == null or v.pos.distance_to(dial.pos) <= HUB_STAND


func tick(dt: float) -> void:
	find()
	if dial == null or not v.engaged or v.boss_state == LxBossBase.BossState.DEATH:
		return
	if not woke and v.boss_state != LxBossBase.BossState.INTRO:
		woke = true
		_apply_speeds()
		dial.wake(dial.want_in, dial.want_out)
	if self_winding and v.boss_state != LxBossBase.BossState.RECOVER:
		_finish_self_wind()
	if dial.hand_hold and not (v.active_attack_id == "tray_lunge" and (v.boss_state == LxBossBase.BossState.TELL or v.boss_state == LxBossBase.BossState.COMMIT)):
		dial.release_hand() # the lunge has run (or was dropped): the hand sweeps on from where it stood aside
	var ph: int = clampi(v.phase, 1, 3) - 1
	if ph >= 1 and woke:
		wind_t -= dt
		var b: LxClockworkValetBoss = v as LxClockworkValetBoss
		if wind_t <= 0.0 and v.boss_state == LxBossBase.BossState.READY and b.lure == LxValetLures.L_NONE and not dial.is_jammed() and not v.owes_turn and b.answers_owed <= 0:
			_begin_self_wind()
		_tick_footmen(dt, ph)


func on_phase(p: int) -> void:
	if dial == null:
		return
	_apply_speeds()
	wind_t = 2.5
	if p == 2:
		_open_pair(0)
	elif p == 3:
		dial.point_hand(dial.hand_a, false)
		for i: int in [0, 2]: # the 12/6 pair stays open from here; the 3/9 pair cycles with each self-wind
			dial.open_well(i, WELL_TELL * v.get_tell_scale())
		for i: int in [1, 3]:
			dial.close_well(i)


## D10 VALET3 (blind round 6, B #1: in phase III "the hand, the Valet's lunge and Wick occupy the same strip"): a tray
## lunge gets the floor to itself. The hand swings (unlit, HAND_CLEAR_RATE) to the nearest angle where its blade, from
## the hub plate's edge to its tip, stays clear of the lunge's whole lane, and holds there until the lunge has run.
func park_hand_off(a: Vector2, b: Vector2, hw: float) -> void:
	if dial == null or not dial.hand_on or not LxClockworkValetBoss.v3():
		return
	var clear_r: float = hw + HAND_CLEAR_PAD
	var best_a: float = dial.hand_a
	var best_turn: float = INF
	for i: int in range(-1, 72): # -1: where it already points (it stays put if that is clear)
		var ang: float = dial.hand_a if i < 0 else -PI + TAU * float(i) / 72.0
		var u: Vector2 = Vector2.from_angle(ang)
		var pq: PackedVector2Array = Geometry2D.get_closest_points_between_segments(dial.pos + u * HAND_FROM, dial.pos + u * (LxWsDial.OUTER_R - 2.0), a, b)
		if pq[0].distance_to(pq[1]) < clear_r:
			continue
		var turn: float = absf(angle_difference(dial.hand_a, ang))
		if turn < best_turn:
			best_turn = turn
			best_a = ang
		if i < 0:
			break
	dial.park_hand(best_a)


func on_death() -> void:
	self_winding = false
	if dial != null:
		dial.midnight()
	v.stage.play_sfx("d4j_valet_midnight", v.pos)


## The movement's speeds, keeping whichever way the rings turn now (a self-wind or a jam reverses them).
func _apply_speeds() -> void:
	var s: Vector2 = SPEEDS[clampi(v.phase, 1, 3) - 1]
	if dial.want_in != 0.0:
		_sign = signf(dial.want_in)
	dial.set_speeds(s.x * _sign, s.y * _sign)


func _begin_self_wind() -> void:
	var b: LxClockworkValetBoss = v as LxClockworkValetBoss
	self_winding = true
	v._release_token()
	v.active_attack_id = ""
	v._set_boss_state(LxBossBase.BossState.RECOVER, SELF_WIND_POSE)
	v.last_recover_duration = SELF_WIND_POSE
	b.stats["self_winds"] = int(b.stats.get("self_winds", 0)) + 1
	stats["self_winds"] = int(stats["self_winds"]) + 1
	v.stage.play_sfx("d4j_valet_self_wind", v.pos)


## The turn of his key lands: the rings reverse, the wells change pair.
func _finish_self_wind() -> void:
	self_winding = false
	wind_t = SELF_WIND_S[clampi(v.phase, 1, 3) - 1]
	dial.reverse()
	if v.phase == 2:
		_open_pair(1 - pair)
	elif v.phase >= 3:
		if dial.well_state(1) == LxWsDial.Well.CLOSED:
			for i: int in [1, 3]: dial.open_well(i, WELL_TELL * v.get_tell_scale())
		else:
			for i: int in [1, 3]: dial.close_well(i)


func _open_pair(p: int) -> void:
	var o0: int = 0 if p == 0 else 1 # the pair opening: 12/6 (0, 2) or 3/9 (1, 3); the other pair shuts
	for i: int in [1 - o0, 3 - o0]:
		dial.close_well(i)
	for i: int in [o0, o0 + 2]:
		dial.open_well(i, WELL_TELL * v.get_tell_scale())
	pair = p


func _footmen_alive() -> int:
	var n: int = 0
	if v.adds != null:
		for a: LxEnemyBrain in v.adds.get_adds():
			if is_instance_valid(a) and a.kind == "footman" and a.is_alive():
				n += 1
	return n


func _tick_footmen(dt: float, ph: int) -> void:
	fm_t -= dt
	if fm_t > 0.0 or _footmen_alive() >= FM_CAP[ph]:
		return
	var wp: Vector2 = v._get_wick_pos()
	var best: Vector2 = Vector2.INF
	for h: Vector2 in HATCHES:
		if h.distance_to(wp) >= HATCH_MIN_D and (best == Vector2.INF or h.distance_to(wp) > best.distance_to(wp)):
			best = h
	if best == Vector2.INF:
		fm_t = 1.0
		return
	fm_t = FM_EVERY
	_serial += 1
	var face: float = (hub() - best).angle()
	var spec: Dictionary = {"id": "valet_footman_%d" % _serial, "kind": "footman", "zone": v.zone, "pos": [best.x, best.y],
		"home": [best.x, best.y], "facing": face, "rise": 0.48}
	v.adds.call("_spawn_now", spec, v.world_ctx)
	stats["footmen"] = int(stats["footmen"]) + 1
	v.stage.play_sfx("d4j_valet_hatch", best)
	if dial != null:
		dial.pop_hatch(best)
