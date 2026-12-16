extends "res://luxel/arcade/run/kit/w_base.gd"
## LANTERN BOLT, plain Wick's first weapon: volleys of light from the lantern at one foe, held on it while it stays
## in reach. A flare in the glass warns of each volley. With QUICK WICK it evolves into SUNSTORM: rapid bursts of
## needles sweeping round the aim (or spinning free when nothing is near).

const SHOTS: Array = [1, 2, 2, 3, 3, 3, 4, 4]
const DAMAGE: Array = [10, 10, 15, 15, 15, 20, 20, 25]
const PIERCE: Array = [0, 0, 0, 0, 1, 1, 1, 1]
const COOLDOWN: Array = [0.6, 0.6, 0.6, 0.6, 0.6, 0.6, 0.6, 0.48]
const RANGE := 150.0
const HOLD_EXTRA := 20.0 ## px past the range a focused foe stays focused
const SPEED := 220.0
const LIFE := 0.8
const FAN_STEP := 0.2 ## rad between neighbours in a volley
const CAST_BEFORE := 0.03 ## s before firing the lantern lifts
const SHUN := 1.5 ## s a foe that turned a volley is passed over
const STORM_CD := 0.12
const STORM_SHOTS := 3
const STORM_DAMAGE := 30
const STORM_PIERCE := 2
const STORM_RANGE := 190.0
const STORM_SPEED_X := 1.15
const STORM_FAN_X := 0.6
const STORM_SWEEP := 0.6 ## rad either side of the aim
const STORM_SPIN := 5.0 ## rad/s
const STORM_SOUND_EVERY := 3
## A volley's colour slots by its size ("core" = the lantern's own light).
const SLOTS := {1: ["core"], 2: ["core", "rose"], 3: ["rose", "core", "lime"], 4: ["lime", "core", "rose", "sky"],
	5: ["sky", "rose", "core", "lime", "coral"]}
const EXTRA: Array[String] = ["rose", "lime", "sky", "coral", "blue"]
const STORM_KEYS: Array[String] = ["star", "rose", "lime", "sky", "coral"]

var shots: Array = []
var _cd := 0.0
var _armed := false
var _cast := false
var _focus := 0
var _shunned := 0
var _shun_t := 0.0
var _spin := 0.0
var _bursts := 0
var _near := PackedInt64Array()


func _init_weapon() -> void:
	_near.resize(64)


func clear() -> void:
	clear_shots(shots)
	_cd = 0.0
	_armed = false
	_cast = false
	_focus = 0
	_shunned = 0
	_shun_t = 0.0


## Where shot `i` of a volley sits in the fan: 0, +1, -1, +2, -2 ...
static func fan(i: int) -> float:
	if i == 0:
		return 0.0
	var k := float((i + 1) >> 1)
	return k if i % 2 == 1 else -k


func step(dt: float) -> void:
	move_shots(shots, dt, true)
	_cd -= dt
	_shun_t = maxf(_shun_t - dt, 0.0)
	if evolved:
		_storm(dt)
		return
	if _cd > 0.0:
		_wind(_cd)
		return
	var uid := _target(RANGE)
	if uid == 0:
		return
	var at: Vector2 = run.targets.centre(uid)
	if at == Vector2.INF:
		return
	_cd = cd(float(lv(COOLDOWN)))
	_armed = false
	_cast = false
	var from := lantern()
	var aim := (at - from).angle()
	var n: int = int(lv(SHOTS)) + amount()
	var pierce: int = int(lv(PIERCE))
	for i in n:
		var b := new_shot(from, Vector2.from_angle(aim + fan(i) * FAN_STEP) * SPEED, dur(LIFE), dmg(float(lv(DAMAGE))),
			pierce)
		_style(b, _slot(i, n), pierce > 0)
		b.start = i % 4
		shots.append(b)
	run.light.volley(aim, n)
	run.fx.play("shoot", 0.1)


## The beats before a volley: the flare once the shot is near, then the lantern lift just before it leaves.
func _wind(left: float) -> void:
	if not _armed and left <= float(run.light.lead()) and _target(RANGE) != 0:
		_armed = true
		run.light.wind_up()
	if _armed and not _cast and left <= CAST_BEFORE:
		_cast = true
		if run.wick != null:
			run.wick.cast()


func _storm(dt: float) -> void:
	_spin = fmod(_spin + STORM_SPIN * dt, TAU)
	if _cd > 0.0:
		return
	_cd = cd(STORM_CD)
	var from := lantern()
	var aim := _spin
	var uid := _target(STORM_RANGE)
	if uid != 0:
		var at: Vector2 = run.targets.centre(uid)
		if at != Vector2.INF:
			aim = (at - from).angle() + sin(_spin * 1.3) * STORM_SWEEP
	var n := STORM_SHOTS + amount()
	var key: String = STORM_KEYS[_bursts % STORM_KEYS.size()]
	for i in n:
		var b := new_shot(from, Vector2.from_angle(aim + fan(i) * FAN_STEP * STORM_FAN_X) * SPEED * STORM_SPEED_X,
			dur(LIFE), dmg(STORM_DAMAGE), STORM_PIERCE)
		b.key = key
		b.look = "needle_" + key
		b.start = i % 4
		shots.append(b)
	_bursts += 1
	if _bursts % STORM_SOUND_EVERY == 0:
		run.light.volley(aim, 1)
		run.fx.play("shoot", 0.12, 1.15)


## The foe to shoot: the focus while it lives within reach, else the nearest (passing over a shunned one).
func _target(reach: float) -> int:
	var from := lantern()
	if _focus != 0 and run.targets.alive(_focus):
		var c: Vector2 = run.targets.centre(_focus)
		if c != Vector2.INF and c.distance_to(from) <= reach + HOLD_EXTRA:
			return _focus
	_focus = 0
	var uid: int = run.targets.nearest(from, reach)
	if uid != 0 and uid == _shunned and _shun_t > 0.0:
		uid = _other_than(_shunned, from, reach)
	_focus = uid
	return uid


func _other_than(skip: int, from: Vector2, reach: float) -> int:
	var n: int = run.targets.in_circle(from, reach, _near)
	var best := 0
	var best_d := INF
	for i in mini(n, _near.size()):
		var uid := int(_near[i])
		if uid == skip or uid == 0:
			continue
		var c: Vector2 = run.targets.centre(uid)
		if c == Vector2.INF:
			continue
		var d := c.distance_squared_to(from)
		if d < best_d:
			best_d = d
			best = uid
	return best


func _blocked(uid: int) -> void:
	_shunned = uid
	_shun_t = SHUN
	if _focus == uid:
		_focus = 0


func _slot(i: int, n: int) -> String:
	var row: Array = SLOTS[clampi(n, 1, 5)]
	return str(row[i]) if i < row.size() else EXTRA[(i - row.size()) % EXTRA.size()]


## Look and colour: piercing shots fly as needles, the plain core as the lantern's bolt, the rest as glass shards.
func _style(b: Proj, slot: String, piercing: bool) -> void:
	if piercing:
		b.key = "star" if slot == "core" else slot
		b.look = "needle_" + b.key
	elif slot == "core":
		b.key = "gold"
		b.look = "bolt"
	else:
		b.key = slot
		b.look = "shard"


func up_lines(to: int) -> Array[String]:
	match to:
		2, 4, 7:
			return [line("ARCADE_B_U_SHOT", [1])]
		3, 6:
			return [line("ARCADE_B_U_DMG", [units(5)])]
		5:
			return [line("ARCADE_B_U_PIERCE", [1])]
		8:
			return [line("ARCADE_B_U_FASTER"), line("ARCADE_B_U_DMG", [units(5)])]
	return []
