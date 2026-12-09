extends "res://luxel/arcade/run/build/w_base.gd"
## LANTERN BOLT (ARCADE_VS_SPEC.md 3.2): the jam's volley at the nearest foe within 150 px of the lantern, its shots,
## trails, impacts and flare. Evolves with QUICK WICK into SUNSTORM: a stream of bolts every 0.12 s sweeping round
## the nearest foe (spinning when none is near), 30 damage, pierce 2: three bolts a burst (spec: one), so the
## evolution reads as a stream of light, not a faster L8. Volleys stay on their foe while it lives and is in reach
## (focus fire: retargeting the nearest each volley spread the damage over a crowd and killed nothing).

const SHOTS: Array = [1, 2, 2, 3, 3, 3, 4, 4]
const DAMAGE: Array = [10, 10, 15, 15, 15, 20, 20, 25]
const PIERCE: Array = [0, 0, 0, 0, 1, 1, 1, 1]
const COOLDOWN: Array = [0.6, 0.6, 0.6, 0.6, 0.6, 0.6, 0.6, 0.48]
const RANGE := 150.0
const SPEED := 220.0
const LIFE := 0.8
const FAN := 0.2 # rad between the shots of a volley (the first flies straight at the foe, the rest alternate out:
# a symmetric fan of an even count sent every shot past a 3 px mite)
const SUN_CD := 0.12
const SUN_DAMAGE := 30
const SUN_PIERCE := 2
const SUN_BURST := 3 # bolts a SUNSTORM burst (+ amount)
const KEEP := 20.0 # px past RANGE a volley's foe stays its target
const SUN_SWEEP := 0.6 # rad either side of the aim
const SUN_RANGE := 190.0
const SLOTS := {1: ["core"], 2: ["core", "rose"], 3: ["rose", "core", "lime"], 4: ["lime", "core", "rose", "sky"],
	5: ["sky", "rose", "core", "lime", "coral"]}
const GLASS: Array[String] = ["rose", "lime", "sky", "coral", "blue"]

var shots: Array = []
var _cd := 0.0
var _armed := false
var _cast := false
var _spin := 0.0
var _sun_k := 0
var _tgt := 0 # the foe the volleys focus on
var _shun := 0 # a foe whose parasol turned the last volley: aimed past for SHUN s (INTEGRATE)
var _shun_t := 0.0
var _near_ids := PackedInt64Array()
const SHUN := 1.5


func clear() -> void:
	clear_shots(shots)
	_cd = 0.0
	_tgt = 0
	_shun = 0


func step(dt: float) -> void:
	move_shots(shots, dt, true)
	_cd -= dt
	_shun_t -= dt
	if evolved:
		_sunstorm(dt)
		return
	var from := lantern()
	if _cd > 0.0:
		if not _armed and _cd <= run.light.lead() and run.targets.nearest(from, RANGE) != 0:
			_armed = true
			run.light.wind_up()
		if _armed and not _cast and _cd <= 0.03:
			_cast = true
			run.wick.cast()
		return
	var uid := _target(from, RANGE)
	if uid == 0:
		return
	_cd = cd(float(lv(COOLDOWN)))
	_armed = false
	_cast = false
	var aim: float = (run.targets.centre(uid) - from).angle()
	var n: int = int(lv(SHOTS)) + amount()
	var pierce: int = int(lv(PIERCE))
	for i in n:
		var b := new_shot(from, Vector2.from_angle(aim + fan(i) * FAN) * SPEED, dur(LIFE),
			dmg(float(lv(DAMAGE))), pierce)
		_style(b, i, n, pierce > 0)
		shots.append(b)
	run.light.volley(aim, n)
	run.fx.play("shoot", 0.1)


func _sunstorm(dt: float) -> void:
	_spin += dt * 5.0
	if _cd > 0.0:
		return
	_cd = cd(SUN_CD)
	var from := lantern()
	var uid := _target(from, SUN_RANGE)
	var aim := _spin
	if uid != 0:
		aim = (run.targets.centre(uid) - from).angle() + sin(_spin * 1.3) * SUN_SWEEP
	var n := SUN_BURST + amount()
	for i in n:
		var a := aim + fan(i) * FAN * 0.6
		var b := new_shot(from, Vector2.from_angle(a) * SPEED * 1.15, dur(LIFE), dmg(SUN_DAMAGE), SUN_PIERCE)
		_style(b, (_sun_k + i) % 5, 5, true)
		shots.append(b)
	_sun_k += 1
	if _sun_k % 3 == 0:
		run.light.volley(aim, 1)
		run.fx.play("shoot", 0.12, 1.15)


## Shot i's place in a volley's fan: 0, +1, -1, +2, -2 ... (the first straight at the foe).
static func fan(i: int) -> float:
	return 0.0 if i == 0 else floorf((i + 1) / 2.0) * (1.0 if i % 2 == 1 else -1.0)


## The focused foe while it lives within `r` + KEEP of `from`, else the nearest within `r`.
func _target(from: Vector2, r: float) -> int:
	if _tgt != 0 and run.targets.alive(_tgt):
		var c: Vector2 = run.targets.centre(_tgt)
		if c != Vector2.INF and from.distance_to(c) <= r + KEEP:
			return _tgt
	_tgt = run.targets.nearest(from, r)
	if _tgt != 0 and _tgt == _shun and _shun_t > 0.0: # the nearest other foe instead
		_tgt = 0
		var best := r * r
		run.targets.in_circle(from, r, _near_ids)
		for u: int in _near_ids:
			if u != _shun:
				var d2: float = from.distance_squared_to(run.targets.centre(u))
				if d2 < best:
					best = d2
					_tgt = u
	return _tgt


func _blocked(uid: int) -> void:
	_shun = uid
	_shun_t = SHUN
	if _tgt == uid:
		_tgt = 0


func _style(b: Proj, i: int, n: int, needle: bool) -> void:
	var slots: Array = SLOTS[mini(n, 5)]
	var key: String = slots[i] if i < slots.size() else GLASS[i % GLASS.size()]
	b.start = i % 4
	if needle:
		b.key = "star" if key == "core" else key
		b.look = "needle_" + b.key
	elif key == "core":
		b.key = "gold"
		b.look = "ember"
	else:
		b.key = key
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
