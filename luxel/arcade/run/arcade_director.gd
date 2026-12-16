extends RefCounted
## The Arcade's wave director: drives wave_table.gd to 15:00, then dawn
## (run.end_night()) or MOONLESS's THE LAST DARK. Steady swarm top-up to min_alive, trickle above it, timed events,
## light-thief specials under caps, chest-carrying Collectors, minute bosses, and acts (stage 0..4).

const TABLE := preload("res://luxel/arcade/run/horde/wave_table.gd")
const SWARM := preload("res://luxel/arcade/run/horde/horde_kinds.gd")

const MAX_SHORT := 40
const REFILL_S := 8.5
const REFILL_LATE := 6.2
const REFILL_FROM := 5.0
const REFILL_TO := 10.0
const PACK := Vector2i(3, 8)
const WEB_SCALE := 0.7
const MOONLESS_ALIVE := 1.25
const MOONLESS_HP := 1.5
const MOONLESS_SPEED := 1.1
const BRAIN_CAP := 24
const TEMPO_PER_MIN := 0.01
const TEMPO_MAX := 1.15
const CARRIER_HP := 2.0
const CARRIER_STAY := 20.0
const CARRIER_GAP := 150.0

## Base HP (x10 scale) and gem XP for the five Bell Isle light-thieves.
const FOE_ROSTER := {
	"watcher": {"hp": 30, "xp": 3.0},
	"pincushion": {"hp": 52, "xp": 6.0},
	"snuffer": {"hp": 38, "xp": 3.0},
	"grate_hound": {"hp": 46, "xp": 5.0},
	"collector": {"hp": 36, "xp": 0.0},
}
const FOE_IDS: Array[String] = ["watcher", "pincushion", "snuffer", "grate_hound", "collector"]
const FALLBACK_FOE := "snuffer"

var run ## arcade_run.gd, duck-typed
var paused := false
var start_at := 0.0
var lab := ""
var history: PackedStringArray = PackedStringArray()

var stage := 0 ## acts passed (0-4)
var web := OS.has_feature("web")
var moonless := false
var curse := 1.0
var dawn_done := false
var row := 0
var _ev := 0
var _tick := 0.0
var _refill := 0.0
var _special_t := 0.0
var _carrier_at := -INF
var _night_read := false
var _alive_x := 1.0


func setup(r, args := PackedStringArray()) -> void:
	run = r
	for a: String in args:
		if a.begins_with("lab="):
			lab = a.substr(4)
		elif a.begins_with("at="):
			start_at = maxf(float(a.substr(3)), 0.0)
	reset()


func reset() -> void:
	paused = false
	history.clear()
	stage = 0
	dawn_done = false
	row = 0
	_ev = 0
	_tick = 0.0
	_refill = 0.0
	_special_t = TABLE.SPECIAL_EVERY
	_carrier_at = -INF
	for ev: Dictionary in TABLE.EVENTS:
		if ev["do"] == "carrier":
			_carrier_at = float(ev["at"])
			break
	_night_read = false


func time() -> float:
	return start_at + (float(run.run_time) if run != null else 0.0)


func _night() -> void:
	_night_read = true
	var lo: Dictionary = run.loadout if run != null and run.loadout != null else {}
	moonless = str(lo.get("night", "night")) == "moonless"
	curse = float((lo.get("stats", {}) as Dictionary).get("curse", 1.0))
	if run != null and run.build != null and run.build.stats is Dictionary:
		curse = float(run.build.stats.get("curse", curse))
	_alive_x = (WEB_SCALE if web else 1.0) * (MOONLESS_ALIVE if moonless else 1.0) * curse
	while _ev < TABLE.EVENTS.size() and float(TABLE.EVENTS[_ev]["at"]) < start_at:
		_ev += 1
	var horde = run.horde if run != null else null
	if horde != null:
		horde.hp_mult = (MOONLESS_HP if moonless else 1.0) * curse
		horde.speed_mult = (MOONLESS_SPEED if moonless else 1.0) * curse


func step(dt: float) -> void:
	if paused or run == null:
		return
	if not _night_read:
		_night()
	var t := time()
	var m := t / 60.0
	run.enemy_tempo = minf(1.0 + TEMPO_PER_MIN * m, TEMPO_MAX)
	while stage < TABLE.ACTS.size() and t >= TABLE.ACTS[stage]:
		stage += 1
	if t >= TABLE.NIGHT and not dawn_done:
		_dawn()
		if not moonless:
			return
	row = mini(int(m), TABLE.ROWS.size() - 1)
	if lab != "":
		_lab(dt)
		return
	while _ev < TABLE.EVENTS.size() and t >= float(TABLE.EVENTS[_ev]["at"]):
		_fire_event(TABLE.EVENTS[_ev])
		_ev += 1
	_steady(dt)
	_specials(dt, t)


func _steady(dt: float) -> void:
	var r: Dictionary = TABLE.ROWS[row]
	var horde = run.horde
	if horde == null:
		return
	var want := int(float(r["min_alive"]) * _alive_x)
	var alive: int = horde.count()
	if alive < want:
		var refill_s := remap(clampf(time() / 60.0, REFILL_FROM, REFILL_TO), REFILL_FROM, REFILL_TO, REFILL_S, REFILL_LATE)
		_refill = minf(_refill + dt * float(want) / refill_s, float(MAX_SHORT))
		var short := mini(want - alive, int(_refill))
		if short < mini(PACK.x, want - alive):
			return
		_refill -= float(short)
		while short > 0:
			var n := mini(randi_range(PACK.x, PACK.y), short)
			var made: int = horde.spawns.pack(_pick_kind(r), n)
			short -= n
			if made == 0:
				break
		return
	_tick -= dt
	if _tick <= 0.0:
		_tick += float(r["every"])
		horde.spawns.pack(_pick_kind(r), maxi(int(float(r["per_tick"]) * _alive_x), 1))


func _pick_kind(r: Dictionary) -> int:
	return SWARM.index(_pick_weight(r["mix"] as Dictionary))


func _specials(dt: float, t: float) -> void:
	_special_t -= dt
	if _special_t > 0.0:
		return
	_special_t = TABLE.SPECIAL_EVERY
	var r: Dictionary = TABLE.ROWS[row]
	if t < float(r.get("specials_from", 0.0)) or run.enemies.size() >= BRAIN_CAP:
		return
	var caps: Dictionary = r["specials"]
	for id: String in caps:
		var cap_n := int(caps[id])
		if run.alive(id) >= cap_n or randf() >= 0.5:
			continue
		if id == "collector":
			if t - _carrier_at < CARRIER_GAP:
				run.horde.elites.special("collector")
			else:
				_carrier()
		else:
			run.horde.elites.special(id)
		history.append("%s %s" % [_stamp(t), id])


## The chest carrier: a Collector marked elite with a chest (leaves after CARRIER_STAY s if uncaught).
func _carrier() -> void:
	var e: RefCounted = run.horde.elites.special("collector")
	if e == null:
		return
	_carrier_at = time()
	e.hp = ceili(float(e.hp) * CARRIER_HP)
	e.set("leave_after", CARRIER_STAY)
	run.horde.elites.mark(e, false, true)


func _fire_event(ev: Dictionary) -> void:
	var horde = run.horde
	if horde == null:
		return
	var what: String = ev["do"]
	var id: String = ev.get("kind", "")
	var k := SWARM.index(id)
	var n := int(float(ev.get("n", 0)) * (_alive_x if k >= 0 else 1.0))
	match what:
		"stream":
			horde.spawns.stream(k, n)
		"cross":
			var side := randi() % 2
			horde.spawns.stream(k, n, side)
			horde.spawns.stream(k, n, 2 + randi() % 2)
		"ring":
			horde.spawns.ring(k, n, float(ev.get("radius", horde.spawns.RING_MIN)))
		"swarm":
			horde.spawns.blob(k, n)
		"elite":
			horde.elites.elite(id)
		"carrier":
			_carrier()
		"boss":
			horde.bosses_mod.start(id)
		"vacuum":
			if run.pickups != null and run.pickups.has_method("place"):
				run.pickups.place("vacuum", run.wick_feet() + Vector2.from_angle(randf() * TAU) * 60.0)
	history.append("%s %s %s x%d" % [_stamp(time()), what, id, n])


func _dawn() -> void:
	dawn_done = true
	if moonless:
		run.horde.bosses_mod.start_reaper()
		history.append("%s last dark" % _stamp(time()))
		return
	run.horde.burn_all()
	for e in run.enemies:
		e.gone = true
	if run.events != null:
		run.events.banner.emit(LxStrings.text("ARCADE_H_DAWN"), LxStrings.text("ARCADE_H_DAWN_SUB"), "gold")
	history.append("%s dawn" % _stamp(time()))
	run.end_night()


func _lab(dt: float) -> void:
	_tick -= dt
	if _tick > 0.0:
		return
	_tick = 2.0
	var k := SWARM.index(lab)
	if k >= 0:
		run.horde.spawns.pack(k, randi_range(PACK.x, PACK.y))
	elif FOE_IDS.has(lab):
		run.horde.elites.special(lab)


## A new light-thief's hp at the clock (x10 scale): FOE_ROSTER base on the swarm curve, x moonless and curse.
func hp(id: String) -> int:
	var m := time() / 60.0
	var entry: Dictionary = FOE_ROSTER.get(id, FOE_ROSTER[FALLBACK_FOE])
	var base := float(entry["hp"])
	var mult := (MOONLESS_HP if moonless else 1.0) * curse
	return maxi(ceili(base * (1.0 + SWARM.HP_LINEAR * m + SWARM.HP_SQUARE * m * m) * mult), 1)


## Gem drop table for a kill of `id` (swarm kind or light-thief).
func drops(id: String) -> Array:
	var k := SWARM.index(id)
	if k >= 0:
		return [[1, SWARM.xp_at(k, time())]]
	var entry: Dictionary = FOE_ROSTER.get(id, FOE_ROSTER[FALLBACK_FOE])
	return [[1, float(entry["xp"])]]


static func _pick_weight(weights: Dictionary) -> String:
	var total := 0.0
	for k in weights:
		total += maxf(float(weights[k]), 0.0)
	if total <= 0.0:
		return ""
	var r := randf() * total
	var acc := 0.0
	var last := ""
	for k in weights:
		last = str(k)
		acc += maxf(float(weights[k]), 0.0)
		if r <= acc:
			return last
	return last


static func _stamp(t: float) -> String:
	var s := maxi(int(t), 0)
	return "%d:%02d" % [s / 60, s % 60]
