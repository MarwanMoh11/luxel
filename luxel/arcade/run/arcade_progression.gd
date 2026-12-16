extends RefCounted
## The lantern's experience over one Arcade night. Gems pour light in; every time the light reaches this level's need
## a level is banked as `pending`, and the run turns banked levels into card picks one at a time.

const CURVE := [4.0, 4.5, 0.31, 2.6] ## need = a + b n + c n^d, n = level - 1
const EPS := 1.0e-6

var run ## arcade_run.gd
var level := 1
var light := 0.0 ## toward the next level
var need := 0.0 ## this level's requirement
var pending := 0 ## full lanterns not yet turned into picks
var total_light := 0.0 ## everything that landed this night


func setup(owner_run) -> void:
	run = owner_run


func reset() -> void:
	_at_level(1)
	light = 0.0
	pending = 0
	total_light = light


## Light needed to leave level `at_level` (rounded to a whole number).
func need_for(at_level: int) -> float:
	var n := float(maxi(at_level - 1, 0))
	return float(roundi(CURVE[0] + CURVE[1] * n + CURVE[2] * pow(n, CURVE[3])))


## Pours `amount` light in; returns the levels it completed (they join `pending`).
func add_light(amount: float) -> int:
	if amount <= 0.0:
		return 0
	total_light += amount
	light += amount
	var made := 0
	while light + EPS >= need:
		light = maxf(light - need, 0.0)
		_at_level(level + 1)
		made += 1
	pending += made
	return made


## Takes the oldest banked level-up; returns the level it stands for, 0 when none waits.
func take_level_up() -> int:
	if pending == 0:
		return 0
	pending -= 1
	var oldest := level - pending
	return oldest


## How full the gauge reads: brim-full while a level-up waits.
func fill() -> float:
	return light_fill() if pending == 0 else 1.0


func light_fill() -> float:
	return 0.0 if need <= 0.0 else clampf(light / need, 0.0, 1.0)


## The gauge's fill once `more` light has landed (capped at full).
func fill_after(more: float) -> float:
	return 1.0 if need <= 0.0 else minf((light + maxf(more, 0.0)) / need, 1.0)


func _at_level(n: int) -> void:
	level = n
	need = need_for(n)
