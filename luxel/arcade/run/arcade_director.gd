extends "res://scripts/game/run/director.gd"
## The arcade's night (HORDE, ARCADE_VS_SPEC.md 2.6): the minute table in run/horde/wave_table.gd to 15:00, then the
## dawn (run.end_night()) or, on MOONLESS NIGHT, THE LAST DARK. Steady pressure works like VS's minimum enemies: the
## swarm is topped up to the row's `min_alive` (at most MAX_SHORT a step, in packs), else `per_tick` come every
## `every` s; timed events add streams, rings, swarms, elites, the chest-carrying magpie, minute bosses and the
## vacuums. Specials (the jam brains) come under their row's caps. `stage` = the acts passed (1-4 at 3:00, 6:00,
## 9:00, 12:00). Keeps what the run and the brains call on it: step, reset, time, stage, hp(id), drops(id), paused,
## lab, history. Extends the jam's director for its ROSTER (brain base hp, sizes, shard drops).

const TABLE := preload("res://luxel/arcade/run/horde/wave_table.gd")
const SWARM := preload("res://luxel/arcade/run/horde/horde_kinds.gd")
const MAX_SHORT := 40 ## swarm foes a step may add toward min_alive
const REFILL_S := 8.0 ## s to refill the whole min_alive from nothing (INTEGRATE: an unbounded refill fed a strong build
## 85,000 kills and level 87 in a night; this keeps the top-up to min_alive / REFILL_S foes a second)
const REFILL_LATE := 4.0 ## ... and from REFILL_FROM to REFILL_TO minutes it falls to this (a full build clears the late swarm)
const REFILL_FROM := 5.0
const REFILL_TO := 10.0
const PACK := Vector2i(3, 8)
const WEB_SCALE := 0.7 ## min_alive and per_tick on the web
const MOONLESS_ALIVE := 1.25
const MOONLESS_HP := 1.5
const MOONLESS_SPEED := 1.1
const BRAIN_CAP := 24 ## specials (jam brains) alive at most
const TEMPO_PER_MIN := 0.01 ## the brains' tempo x (1 + this m), at most TEMPO_MAX
const TEMPO_MAX := 1.15
const CARRIER_HP := 2.0 ## the chest magpie's hp x (it must be catchable before it flies off)
const CARRIER_STAY := 20.0 ## s the chest magpie stays before it flies off with the chest (the jam's magpie: 9)
const CARRIER_GAP := 150.0 ## s from one chest magpie to the next the specials may bring (the 8:20 one is timed)

var stage := 0 ## acts passed (0-4)
var web := OS.has_feature("web") ## the web's smaller night (min_alive and per_tick x WEB_SCALE); checks may set it
var moonless := false
var curse := 1.0
var dawn_done := false
var row := 0 ## the minute row in use
var _ev := 0 # next EVENTS entry
var _tick := 0.0
var _refill := 0.0 # foes the top-up may add now
var _special_t := 0.0
var _carrier_at := -INF # clock of the last chest magpie
var _night_read := false
var _alive_x := 1.0 # min_alive and per_tick factor (web, moonless, curse)


func reset() -> void:
	super.reset()
	stage = 0
	dawn_done = false
	row = 0
	_ev = 0
	_tick = 0.0
	_refill = 0.0
	_special_t = TABLE.SPECIAL_EVERY
	_carrier_at = -INF
	for ev: Dictionary in TABLE.EVENTS: # the specials' carriers wait out CARRIER_GAP after the timed one
		if ev["do"] == "carrier":
			_carrier_at = float(ev["at"])
			break
	_night_read = false


## The night's mode, read on its first step (META's loadout and BUILDS' stats are set by then).
func _night() -> void:
	_night_read = true
	var lo: Dictionary = run.loadout if run.loadout != null else {}
	moonless = str(lo.get("night", "night")) == "moonless"
	curse = float((lo.get("stats", {}) as Dictionary).get("curse", 1.0))
	if run.build != null and run.build.stats is Dictionary:
		curse = float(run.build.stats.get("curse", curse))
	_alive_x = (WEB_SCALE if web else 1.0) * (MOONLESS_ALIVE if moonless else 1.0) * curse
	while _ev < TABLE.EVENTS.size() and float(TABLE.EVENTS[_ev]["at"]) < start_at:
		_ev += 1 # a night started late (at=, checks) skips the events before its start
	var horde = run.horde
	if horde != null:
		horde.hp_mult = (MOONLESS_HP if moonless else 1.0) * curse
		horde.speed_mult = (MOONLESS_SPEED if moonless else 1.0) * curse


## The table: acts, timed events, the steady swarm, specials. World seconds.
func step(dt: float) -> void:
	if paused:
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
		_refill = minf(_refill + dt * float(want) / remap(clampf(time() / 60.0, REFILL_FROM, REFILL_TO), REFILL_FROM, REFILL_TO, REFILL_S, REFILL_LATE), float(MAX_SHORT))
		var short := mini(want - alive, int(_refill))
		if short < mini(PACK.x, want - alive): # gather a pack's worth first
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
	var mix: Dictionary = r["mix"]
	return SWARM.index(KIT.pick(mix))


## Specials under the row's caps, one try every SPECIAL_EVERY s.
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
		if id == "gloam":
			if run.alive("gloam") < cap_n * TABLE.GLOAM_PACK.x and randf() < 0.5:
				var n := randi_range(TABLE.GLOAM_PACK.x, TABLE.GLOAM_PACK.y)
				var anchor: Vector2 = run.edge_point()
				for i in n:
					var e: RefCounted = run.spawn("gloam", anchor, i, n)
					e.set_meta("lx_xp", 2.0)
				history.append("%s gloam x%d" % [_stamp(t), n])
			continue
		if run.alive(id) >= cap_n or randf() >= 0.5:
			continue
		if id == "magpie": # the magpie special is the chest carrier, one per CARRIER_GAP (about 16 chests a night)
			if t - _carrier_at < CARRIER_GAP:
				continue
			_carrier()
		else:
			run.horde.elites.special(id)
		history.append("%s %s" % [_stamp(t), id])


## The chest carrier: a magpie marked elite with a chest (hp x CARRIER_HP: it flies off when its time is up).
func _carrier() -> void:
	var e: RefCounted = run.horde.elites.special("magpie")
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


## 15:00: the night is won (every foe burns away), or MOONLESS's LAST DARK comes.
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


## Lab mode: only `lab` (a swarm kind or a brain), a pack every 2 s up to the row's min_alive.
func _lab(dt: float) -> void:
	_tick -= dt
	if _tick > 0.0:
		return
	_tick = 2.0
	var k := SWARM.index(lab)
	if k >= 0:
		run.horde.spawns.pack(k, randi_range(PACK.x, PACK.y))
	elif KINDS_JAM.has(lab):
		run.horde.elites.special(lab)


const KINDS_JAM: Array[String] = ["snuffer", "owl", "toad", "sporecap", "gloam", "magpie"]
const KIT := preload("res://scripts/cast/enemies/enemy_kit.gd")


## A new brain's hp at the clock (x10): its ROSTER base on the swarm's curve (horde_kinds.gd), x curse and moonless.
func hp(id: String) -> int:
	var m := time() / 60.0
	var base := float(ROSTER.get(id, ROSTER[FALLBACK])["hp"])
	var mult := (MOONLESS_HP if moonless else 1.0) * curse
	return maxi(ceili(base * (1.0 + SWARM.HP_LINEAR * m + SWARM.HP_SQUARE * m * m) * mult), 1)


## The jam director's drop table for a kill of `id` (kept for callers of the jam API): a swarm kind pays its gem.
func drops(id: String) -> Array:
	var k := SWARM.index(id)
	if k >= 0:
		return [[1, SWARM.xp_at(k, time())]]
	return super.drops(id)
