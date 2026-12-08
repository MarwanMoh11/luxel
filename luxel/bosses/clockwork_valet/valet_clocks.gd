class_name LxValetClocks
extends RefCounted
## The Clockwork Valet's staff (1:manor_r5): his spare tick clocks stand still on the workshop's three benches
## (room toys `ws_bench_clock`, luxel/islands/1/workshop/). At set points of his wind he turns his back on Wick to wind
## one: his rule shown again (he faces what he attends, here his work, and the key on his back glows): the wind is an
## opening, and a hit on his key unwinds him as always. A clock once started winds itself the rest of the way, then hops
## down to the floor in front of its bench and wakes as a `tick_clock` (luxel/enemies/tick_clock/) that keeps to its side
## of the workshop. While Wick stands within 75 px of its landing it waits; after HOLD_MAX it runs back down.
## Beats (D4J): at 80 % wind one clock (one alive at most); at 50 % one more (two alive at most). Two a fight. Spawned through the boss kit (LxBossAdds) on the room's attack director: boss and
## clocks share one attack token, and the kit clears them on his death and on a reset. Never woken within 75 px of Wick.
## Driven from the brain's tick; read by tests/luxel/manor_r5_check through `events` and `stats`.

const BEATS: Array[float] = [0.80, 0.50] # D4J: phase III (33%) winds no clocks; it has the hand and the footmen
const WIND_S: float = 1.2          # Assist-scaled
const TURN: float = 5.2
const WAKE_MIN_D: float = 75.0     # never woken this close to Wick
const PICK_MIN_D: float = 96.0     # a bench is picked only this far from Wick
const RETRY_S: float = 4.0
const HOLD_MAX: float = 2.5        # wound but Wick stands by it: he holds the clock this long, then gives up
const WIND_LURE: int = 4           # LxClockworkValetBoss.Lure.WIND
const BENCH_KIND: String = "ws_bench_clock"

var v: LxBossBase = null
var events: Array[Dictionary] = []
var stats: Dictionary = {"winds": 0, "wakes": 0, "run_downs": 0}
var _t: float = 0.0
var _retry_at: float = 0.0
var _bench: Object = null
var _wind_t: float = 0.0
var _wind_dur: float = WIND_S
var _landed: Array[Object] = []
var _solo: bool = false            # he was knocked out of the wind: the clock winds on by itself
var _serial: int = 0


func _init(p_boss: LxBossBase) -> void:
	v = p_boss


func reset() -> void:
	_t = 0.0
	_retry_at = 0.0
	_bench = null
	_landed.clear()
	stats = {"winds": 0, "wakes": 0, "run_downs": 0}
	for b: Object in _benches():
		b.call("rest")


## His death: a clock still on its way down goes back to its bench; live ones the kit clears.
func stop() -> void:
	if _bench != null and is_instance_valid(_bench):
		_bench.call("run_down")
	_bench = null
	for b: Object in _landed:
		if is_instance_valid(b): b.call("rest")
	_landed.clear()


func winding() -> bool:
	return _bench != null


## His live tick clocks (his footmen are adds too; they never count here).
func alive() -> int:
	var n: int = 0
	if v.adds != null:
		for a: LxEnemyBrain in v.adds.get_adds():
			if is_instance_valid(a) and a.kind == "tick_clock" and a.is_alive():
				n += 1
	return n


func tick(dt: float) -> void:
	_t += dt
	if not v.engaged or v.boss_state == LxBossBase.BossState.DEATH:
		return
	_tick_landed()
	if _bench != null:
		_tick_wind(dt)
	elif _due():
		_start()


func _frac() -> float:
	return v.hp / maxf(v.max_hp, 0.01)


func _cap() -> int:
	return 1 if _frac() > 0.5 else 2


func _due() -> bool:
	if v.boss_state != LxBossBase.BossState.READY or int(v.get("lure")) != 0 or _t < _retry_at:
		return false
	var used: int = int(stats["wakes"]) + _landed.size()
	if used >= BEATS.size() or _frac() > BEATS[used]:
		return false
	if bool(v.call("_is_lantern_out")) or v.call("_fresh_lamp") != null:
		return false # the light comes first: he attends the lantern or a relit lamp
	return alive() + _landed.size() < _cap() and _room_clocks() < 2


## Every live tick clock in the room, his or not (a staged scene may bring its own).
func _room_clocks() -> int:
	var n: int = 0
	var w: Node = v.world_ctx
	if w != null and is_instance_valid(w) and w.has_method("get_enemies"):
		for e_v: Variant in (w.call("get_enemies") as Array):
			if e_v is LxEnemyBrain and is_instance_valid(e_v) and (e_v as LxEnemyBrain).kind == "tick_clock" and (e_v as LxEnemyBrain).is_alive():
				n += 1
	return n


func _benches() -> Array[Object]:
	var out: Array[Object] = []
	var w: Node = v.world_ctx
	if w != null and is_instance_valid(w) and w.has_method("get_interactables"):
		for it_v: Variant in (w.call("get_interactables") as Array):
			if it_v is Object and is_instance_valid(it_v) and str((it_v as Object).get("kind")) == BENCH_KIND:
				out.append(it_v as Object)
	return out


func _wick() -> Vector2:
	return v.call("_get_wick_pos") as Vector2


## The clock on Wick's side of him: it lands where it presses Wick, and he winds it half facing Wick, so the key on
## his back is an opening only for a Wick who gets round him while he winds (no free hit from where Wick stands).
func _start() -> void:
	var wp: Vector2 = _wick()
	var to_w: Vector2 = (wp - v.pos).normalized() if wp.distance_to(v.pos) > 1.0 else Vector2.DOWN
	var best: Object = null
	var bs: float = -INF
	var bd: float = 0.0
	for b: Object in _benches():
		var d: float = (b.call("land_pos") as Vector2).distance_to(wp)
		if not bool(b.call("is_ready")) or d < PICK_MIN_D:
			continue
		var sc: float = ((b.get("pos") as Vector2) - v.pos).normalized().dot(to_w)
		if sc > bs:
			bs = sc
			bd = d
			best = b
	if best == null:
		_retry_at = _t + 1.0
		return
	_bench = best
	_solo = false
	_wind_t = 0.0
	_wind_dur = WIND_S * v.get_tell_scale()
	v.call("_begin_lure", WIND_LURE, best) # his back to Wick, key out, gaze on the clock
	best.call("begin_wind")
	stats["winds"] = int(stats["winds"]) + 1
	events.append({"ev": "wind", "t": _t, "id": str(best.get("id")), "frac": _frac(), "dur": _wind_dur, "wick_d": bd})


func _tick_wind(dt: float) -> void:
	if not is_instance_valid(_bench):
		_bench = null
		return
	if not _solo and (int(v.get("lure")) != WIND_LURE or v.boss_state != LxBossBase.BossState.RECOVER):
		_solo = true # knocked out of it (his key was hit, or the lantern came at his trays): the clock winds on
		events.append({"ev": "solo", "t": _t, "id": str(_bench.get("id")), "wound_s": _wind_t})
	if not _solo:
		v.call("_face_point", _bench.get("pos") as Vector2, TURN, dt)
	_wind_t += dt
	_bench.call("set_wind", _wind_t / maxf(_wind_dur, 0.05))
	if _wind_t < _wind_dur:
		return
	if (_bench.call("land_pos") as Vector2).distance_to(_wick()) >= WAKE_MIN_D:
		_bench.call("hop")
		_landed.append(_bench)
		events.append({"ev": "hop", "t": _t, "id": str(_bench.get("id")), "wound_s": _wind_t})
		_bench = null
		if not _solo: v.call("_end_lure")
	elif _wind_t > _wind_dur + HOLD_MAX:
		_cancel(not _solo)


func _cancel(end_lure: bool) -> void:
	if _bench != null and is_instance_valid(_bench):
		_bench.call("run_down")
		events.append({"ev": "run_down", "t": _t, "id": str(_bench.get("id")), "wound_s": _wind_t})
	_bench = null
	stats["run_downs"] = int(stats["run_downs"]) + 1
	_retry_at = _t + RETRY_S
	if end_lure: v.call("_end_lure")


func _tick_landed() -> void:
	for i: int in range(_landed.size() - 1, -1, -1):
		var b: Object = _landed[i]
		if not is_instance_valid(b):
			_landed.remove_at(i)
			continue
		if not bool(b.call("is_landed")):
			continue
		var lp: Vector2 = b.call("land_pos") as Vector2
		var wd: float = lp.distance_to(_wick())
		if wd < WAKE_MIN_D or alive() >= _cap():
			continue # it stands ticking at the bench until Wick steps back
		_serial += 1
		var face: float = (_wick() - lp).angle()
		var spec: Dictionary = {"id": "valet_clock_%d" % _serial, "kind": "tick_clock", "zone": v.zone, "pos": [lp.x, lp.y],
			"home": [lp.x, lp.y], "facing": face, "notice_radius": 240.0}
		v.adds.call("_spawn_now", spec, v.world_ctx)
		b.call("take_away")
		_landed.remove_at(i)
		stats["wakes"] = int(stats["wakes"]) + 1
		events.append({"ev": "wake", "t": _t, "id": str(b.get("id")), "frac": _frac(), "wick_d": wd, "alive": alive()})
