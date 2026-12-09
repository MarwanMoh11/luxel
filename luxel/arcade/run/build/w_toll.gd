extends "res://luxel/arcade/run/build/w_base.gd"
## BELL TOLL (ARCADE_VS_SPEC.md 3.2): a ring leaves the lantern, grows from 8 px to its radius in 0.35 s and hurts
## each foe it passes once, pushing them out. Evolves with WIDE GLASS into GREAT BELL: radius 96, 50 damage, every
## 2.0 s, and the ring freezes swarm foes for 0.8 s (run.targets.freeze).

const DAMAGE: Array = [12, 12, 18, 18, 18, 24, 24, 34]
const RADIUS: Array = [40, 48, 48, 48, 56, 56, 56, 64]
const COOLDOWN: Array = [3.0, 3.0, 3.0, 2.6, 2.6, 2.6, 2.2, 2.2]
const GROW := 0.35 # s from 8 px to the full radius
const START_R := 8.0
const PUSH := 60.0
const BELL_RADIUS := 96.0
const BELL_DAMAGE := 50
const BELL_CD := 2.0
const BELL_FREEZE := 0.8
const PITCH: Array[float] = [1.0, 0.667, 0.5]
const CHIMES_PER_RING := 6

var rings: Array = [] # {c, t, r, dmg, hit: {}, chimes}
var _cd := 1.0


func clear() -> void:
	rings.clear()
	_cd = 1.0


func radius() -> float:
	return (BELL_RADIUS if evolved else float(lv(RADIUS))) * area()


func tier() -> int:
	return 3 if evolved else 1 if level < 4 else 2 if level < 8 else 3


func step(dt: float) -> void:
	_cd -= dt
	if _cd <= 0.0:
		_cd = cd(BELL_CD if evolved else float(lv(COOLDOWN)))
		var c := lantern()
		rings.append({"c": c, "t": 0.0, "r": radius(), "dmg": dmg(BELL_DAMAGE if evolved else float(lv(DAMAGE))),
			"hit": {}, "chimes": 0})
		run.light.overlay("toll_%d" % tier(), c)
		run.fx.play("toll", 0.0, PITCH[tier() - 1])
	for i in range(rings.size() - 1, -1, -1):
		var ring: Dictionary = rings[i]
		ring["t"] = float(ring["t"]) + dt
		var u := clampf(float(ring["t"]) / GROW, 0.0, 1.0)
		var r := lerpf(START_R, float(ring["r"]), u)
		var c: Vector2 = ring["c"]
		var n: int = run.targets.in_circle(c, r, _found)
		var memo: Dictionary = ring["hit"]
		for k in n:
			var uid := int(_found[k])
			if memo.has(uid):
				continue
			memo[uid] = true
			var at: Vector2 = run.targets.centre(uid)
			hit(uid, int(ring["dmg"]), (at - c).normalized() * PUSH)
			if evolved and uid > 0: # swarm foes only: brains, elites and bosses keep their tells
				run.targets.freeze(uid, BELL_FREEZE)
			if int(ring["chimes"]) < CHIMES_PER_RING and at != Vector2.INF:
				ring["chimes"] = int(ring["chimes"]) + 1
				run.light.chime(at, tier())
		if u >= 1.0 and float(ring["t"]) > GROW + 0.12:
			rings.remove_at(i)


func draw_above(ci: CanvasItem) -> void:
	for ring: Dictionary in rings:
		var u := clampf(float(ring["t"]) / GROW, 0.0, 1.0)
		var r := roundf(lerpf(START_R, float(ring["r"]), u))
		var c: Vector2 = (ring["c"] as Vector2).round()
		var fade := float(ring["t"]) > GROW
		var seg := clampi(int(r * 0.8), 12, 64)
		ci.draw_arc(c, r, 0.0, TAU, seg, col("mauve" if fade else "gold"), 1.0)
		if r > 10.0:
			ci.draw_arc(c, r - 2.0, 0.0, TAU, seg, col("wine" if fade else "apricot"), 1.0)
		if evolved and not fade:
			ci.draw_arc(c, r + 2.0, 0.0, TAU, seg, col("ice"), 1.0)


func up_lines(to: int) -> Array[String]:
	match to:
		2, 5:
			return [line("ARCADE_B_U_RADIUS", [8])]
		3, 6:
			return [line("ARCADE_B_U_DMG", [units(6)])]
		4, 7:
			return [line("ARCADE_B_U_FASTER")]
		8:
			return [line("ARCADE_B_U_DMG", [units(10)]), line("ARCADE_B_U_RADIUS", [8])]
	return []
