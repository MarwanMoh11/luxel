extends "res://luxel/arcade/run/build/w_base.gd"
## EMBER RAIN (an unlock, ARCADE_VS_SPEC.md 3.2): embers fall on random foes on screen; each leaves a burning patch
## that hurts what stands in it every 0.4 s. Code-drawn: a falling apricot mote, then a coral / apricot flicker.
## Evolves with MOTH CALL into WILDFIRE: patches of radius 24, 14 a tick, that spread once to a neighbouring foe.

const COUNT: Array = [2, 3, 3, 3, 4, 4, 4, 6]
const RADIUS: Array = [14, 14, 17, 17, 17, 17, 20, 20]
const DAMAGE: Array = [5, 5, 5, 7, 7, 7, 7, 10] # spec 6..12 a 0.4 s tick: lowered, an L1-L2 patch in the swarm
# outkilled a level-3 bolt (pace part: 463 kills to the bolt's 350 by 4:00)
const LIFE: Array = [2.0, 2.0, 2.0, 2.0, 2.0, 3.0, 3.0, 3.0]
const COOLDOWN := 2.5
const FALL := 0.35 # s from the sky to the ground
const FALL_H := 50.0 # px the ember falls
const TICK := 0.5
const WILD_DAMAGE := 14
const WILD_RADIUS := 24.0
const SPREAD_REACH := 60.0 # px: a wildfire patch spreads to the nearest foe this far beyond its edge
const MAX_PATCHES := 24

var falling: Array = [] # {p, t}
var patches: Array = [] # {p, t, life, r, tick, spread: bool, seed}
var _cd := 1.0


func clear() -> void:
	falling.clear()
	patches.clear()


func step(dt: float) -> void:
	_cd -= dt
	if _cd <= 0.0:
		_cd = cd(COOLDOWN)
		var n: int = int(lv(COUNT)) + amount()
		for i in n:
			var uid: int = run.targets.random_on_screen(-8.0)
			var p: Vector2 = run.targets.centre(uid) if uid != 0 else feet() + Vector2.from_angle(randf() * TAU) * randf_range(30.0, 80.0)
			falling.append({"p": p + Vector2(randf_range(-4.0, 4.0), randf_range(-3.0, 3.0)), "t": -i * 0.06})
	for i in range(falling.size() - 1, -1, -1):
		var f: Dictionary = falling[i]
		f["t"] = float(f["t"]) + dt
		if float(f["t"]) >= FALL:
			falling.remove_at(i)
			_land(f["p"], evolved)
	for i in range(patches.size() - 1, -1, -1):
		var pa: Dictionary = patches[i]
		pa["t"] = float(pa["t"]) + dt
		pa["tick"] = float(pa["tick"]) - dt
		if float(pa["tick"]) <= 0.0:
			pa["tick"] = TICK
			hit_circle(pa["p"], float(pa["r"]), dmg(float(WILD_DAMAGE if evolved else lv(DAMAGE))), 0.0)
		if float(pa["t"]) >= float(pa["life"]):
			patches.remove_at(i)


func _land(p: Vector2, may_spread: bool) -> void:
	if patches.size() >= MAX_PATCHES:
		patches.pop_front()
	var r := (WILD_RADIUS if evolved else float(lv(RADIUS))) * area()
	patches.append({"p": p, "t": 0.0, "life": dur(float(lv(LIFE))), "r": r, "tick": 0.0, "seed": randi() % 997})
	run.fx.play("crack", 0.15, 1.3)
	if not may_spread:
		return
	var n: int = run.targets.in_circle(p, r + SPREAD_REACH, _found)
	var best := Vector2.INF
	var best_d := INF
	for i in n:
		var c: Vector2 = run.targets.centre(int(_found[i]))
		var d := c.distance_to(p)
		if d > r and d < best_d:
			best_d = d
			best = c
	if best != Vector2.INF:
		_land(best, false)


func draw_ground(ci: CanvasItem) -> void:
	var tick := int(run.anim_time * 10.0)
	for pa: Dictionary in patches:
		var c: Vector2 = (pa["p"] as Vector2).round()
		var r := float(pa["r"])
		var left := float(pa["life"]) - float(pa["t"])
		var dots := clampi(int(r * 1.2), 10, 32)
		var s := int(pa["seed"])
		for k in dots:
			var h := (s * 31 + k * 17) % 97
			var a := h * 0.37 + k
			var rr := r * float((h * 13) % 100) / 100.0
			var p := c + Vector2(cos(a) * rr, sin(a) * rr * 0.55)
			var hot := (k + tick + s) % 3 == 0
			if left < 0.4 and (k + tick) % 2 == 0:
				continue
			ci.draw_rect(Rect2(p.round(), Vector2(1, 1) if not hot else Vector2(1, 2)),
				col("apricot" if hot else "coral" if k % 2 == 0 else "wine"))


func draw_above(ci: CanvasItem) -> void:
	for f: Dictionary in falling:
		var u := clampf(float(f["t"]) / FALL, 0.0, 1.0)
		if u <= 0.0:
			continue
		var p: Vector2 = (f["p"] as Vector2) + Vector2(-FALL_H * 0.3, -FALL_H) * (1.0 - u)
		ci.draw_rect(Rect2(p.round() - Vector2(1, 1), Vector2(2, 2)), col("apricot"))
		ci.draw_rect(Rect2((p + Vector2(-2, -4)).round(), Vector2.ONE), col("gold"))
		ci.draw_rect(Rect2((p + Vector2(-3, -7)).round(), Vector2.ONE), col("coral"))


func up_lines(to: int) -> Array[String]:
	match to:
		2, 5:
			return [line("ARCADE_B_U_EMBER", [1])]
		3, 7:
			return [line("ARCADE_B_U_RADIUS", [3])]
		4:
			return [line("ARCADE_B_U_DMG", [units(2)])]
		6:
			return [line("ARCADE_B_U_LIFE", ["1"])]
		8:
			return [line("ARCADE_B_U_EMBER", [2]), line("ARCADE_B_U_DMG", [units(3)])] # 7 -> 10
	return []
