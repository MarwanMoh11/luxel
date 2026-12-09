extends "res://luxel/arcade/run/build/w_base.gd"
## PRISM (ARCADE_VS_SPEC.md 3.2): a fan of glass shards the way Wick faces (the jam's "shard" shot look), piercing.
## Evolves with STAR CHARM into RAINBOW: 16 shards all round every 0.6 s that bounce once off cover and the rim, 26
## damage, pierce 3 (spec: 12, 20, 1.0 s).

const SHARDS: Array = [3, 4, 4, 5, 5, 6, 6, 6]
const DAMAGE: Array = [10, 10, 15, 15, 15, 15, 20, 20] # spec 8..16: raised, prism trailed the others
const PIERCE: Array = [1, 1, 1, 1, 2, 2, 2, 2]
const COOLDOWN: Array = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.8]
const SPREAD := 0.35 # rad between neighbouring shards
const MAX_FAN := 2.2 # rad: the whole fan at most
const SPEED := 240.0
const LIFE := 0.55
const RAINBOW_N := 16 # spec 12 / 20 / 1.0 s: raised so RAINBOW clears a ring round Wick
const RAINBOW_DAMAGE := 26
const RAINBOW_CD := 0.6
const RAINBOW_PIERCE := 3
const GLASS: Array[String] = ["rose", "lime", "sky", "coral", "blue"]

var shots: Array = []
var _cd := 0.4
var _face := Vector2.RIGHT
var _turn := 0.0


func clear() -> void:
	clear_shots(shots)


func step(dt: float) -> void:
	move_shots(shots, dt, true)
	var v: Vector2 = run.player_vel
	if v.length_squared() > 4.0:
		_face = v.normalized()
	_cd -= dt
	if _cd > 0.0:
		return
	var from := lantern()
	if evolved:
		_cd = cd(RAINBOW_CD)
		_turn += 0.13
		var n := RAINBOW_N + amount()
		for i in n:
			_shard(from, _turn + i * TAU / n, dmg(RAINBOW_DAMAGE), RAINBOW_PIERCE, i, 1)
		run.light.volley(_turn, 2)
		run.fx.play("shoot", 0.1, 1.25)
		return
	_cd = cd(float(lv(COOLDOWN)))
	var n2: int = int(lv(SHARDS)) + amount()
	var gap := minf(SPREAD, MAX_FAN / maxf(n2 - 1, 1))
	var aim := _face.angle()
	for i in n2:
		_shard(from, aim + (i - (n2 - 1) / 2.0) * gap, dmg(float(lv(DAMAGE))), int(lv(PIERCE)), i, 0)
	run.light.volley(aim, n2)
	run.fx.play("shoot", 0.1, 1.1)


func _shard(from: Vector2, a: float, d: int, pierce: int, i: int, bounces: int) -> void:
	var b := new_shot(from, Vector2.from_angle(a) * SPEED, dur(LIFE), d, pierce)
	b.look = "shard"
	b.key = GLASS[i % GLASS.size()]
	b.start = i % 4
	b.bounces = bounces
	b.push = 40.0
	shots.append(b)


func up_lines(to: int) -> Array[String]:
	match to:
		2, 4, 6:
			return [line("ARCADE_B_U_SHARD", [1])]
		3, 7:
			return [line("ARCADE_B_U_DMG", [units(5)])]
		5:
			return [line("ARCADE_B_U_PIERCE", [1])]
		8:
			return [line("ARCADE_B_U_FASTER")]
	return []
