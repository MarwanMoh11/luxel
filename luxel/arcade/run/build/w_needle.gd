extends "res://luxel/arcade/run/build/w_base.gd"
## STAR NEEDLE (ARCADE_VS_SPEC.md 3.2): needles fly at random foes on screen and pierce everything on their line
## (the jam's needle_* sheets), cover included. Evolves with BRIGHT OIL into COMET: each needle stops just past its
## foe and bursts, radius 28, 40 damage.

const COUNT: Array = [1, 2, 2, 2, 3, 3, 3, 4]
const DAMAGE: Array = [14, 14, 20, 20, 20, 26, 26, 34]
const COOLDOWN: Array = [1.6, 1.6, 1.6, 1.4, 1.4, 1.4, 1.2, 1.2]
const SPEED := 400.0
const LIFE := 0.9
const COMET_RADIUS := 28.0
const COMET_DAMAGE := 40
const COMET_PAST := 18.0 # px past its foe where a comet needle bursts
const KEYS: Array[String] = ["star", "sky", "rose", "lime", "coral", "blue"]

var shots: Array = []
var bursts: Array = [] # {c, t, r}
var _cd := 0.8
var _k := 0


func clear() -> void:
	clear_shots(shots)
	bursts.clear()


func step(dt: float) -> void:
	move_shots(shots, dt, true)
	for i in range(bursts.size() - 1, -1, -1):
		bursts[i]["t"] = float(bursts[i]["t"]) + dt
		if float(bursts[i]["t"]) > 0.3:
			bursts.remove_at(i)
	_cd -= dt
	if _cd > 0.0:
		return
	_cd = cd(float(lv(COOLDOWN)))
	var from := lantern()
	var n: int = int(lv(COUNT)) + amount()
	var fired := 0
	for i in n:
		var uid: int = run.targets.random_on_screen(-8.0)
		if uid == 0:
			break
		var to: Vector2 = run.targets.centre(uid)
		var dir := (to - from).normalized()
		if dir == Vector2.ZERO:
			dir = Vector2.RIGHT
		var life := dur(LIFE)
		if evolved:
			life = (from.distance_to(to) + COMET_PAST) / SPEED
		var b := new_shot(from, dir * SPEED, life, dmg(float(lv(DAMAGE))), -1)
		b.key = KEYS[(_k + i) % KEYS.size()]
		b.look = "needle_" + b.key
		b.start = i % 4
		b.push = 30.0
		shots.append(b)
		fired += 1
	_k += 1
	if fired > 0:
		run.fx.play("shoot", 0.08, 1.5)


func _expired(b: Proj) -> void:
	if not evolved:
		return
	var r := COMET_RADIUS * area()
	hit_circle(b.pos, r, dmg(COMET_DAMAGE), 90.0)
	bursts.append({"c": b.pos, "t": 0.0, "r": r})
	run.light.overlay("toll_2", b.pos)
	run.fx.play("crack", 0.1, 1.2)


func draw_above(ci: CanvasItem) -> void:
	for bu: Dictionary in bursts:
		var u := clampf(float(bu["t"]) / 0.2, 0.0, 1.0)
		var r := roundf(float(bu["r"]) * u)
		var c: Vector2 = (bu["c"] as Vector2).round()
		ci.draw_arc(c, r, 0.0, TAU, 24, col("cream" if u < 0.5 else "gold"), 1.0)
		if r > 6.0:
			ci.draw_arc(c, r - 3.0, 0.0, TAU, 20, col("sky"), 1.0)


func up_lines(to: int) -> Array[String]:
	match to:
		2, 5:
			return [line("ARCADE_B_U_NEEDLE", [1])]
		3, 6:
			return [line("ARCADE_B_U_DMG", [units(6)])]
		4, 7:
			return [line("ARCADE_B_U_FASTER")]
		8:
			return [line("ARCADE_B_U_NEEDLE", [1]), line("ARCADE_B_U_DMG", [units(8)])]
	return []
