extends "res://luxel/arcade/run/build/w_base.gd"
## RIVER WAKE (ARCADE_VS_SPEC.md 3.2): a ripple spreads round Wick's feet every cooldown, hurting and pushing foes
## out at 140 px/s. Evolves with SWIFT WINGS into FLOODTIDE: radius 48, 24 damage, and every dash also sends a
## 120 px wave forward for 40 damage.

const DAMAGE: Array = [6, 6, 8, 8, 8, 11, 11, 16]
const RADIUS: Array = [22, 25, 25, 25, 28, 28, 28, 32]
const COOLDOWN: Array = [1.0, 1.0, 1.0, 0.9, 0.9, 0.9, 0.8, 0.8]
const PUSH := 140.0
const GROW := 0.25 # s for a ripple to reach its radius
const FLOOD_RADIUS := 48.0
const FLOOD_DAMAGE := 24
const WAVE_LEN := 120.0
const WAVE_TIME := 0.3
const WAVE_DAMAGE := 40
const WAVE_HALF := 10.0 # px either side of the wave's path

var ripples: Array = [] # {c, t, r}
var waves: Array = [] # {from, dir, t, memo}
var _cd := 0.5
var _dashes := -1


func clear() -> void:
	ripples.clear()
	waves.clear()
	_dashes = -1


func step(dt: float) -> void:
	_cd -= dt
	if _cd <= 0.0:
		_cd = cd(float(lv(COOLDOWN)))
		var c := feet()
		var r := (FLOOD_RADIUS if evolved else float(lv(RADIUS))) * area()
		ripples.append({"c": c, "t": 0.0, "r": r})
		hit_circle(c + Vector2(0, -3), r, dmg(FLOOD_DAMAGE if evolved else float(lv(DAMAGE))), PUSH)
	for i in range(ripples.size() - 1, -1, -1):
		ripples[i]["t"] = float(ripples[i]["t"]) + dt
		if float(ripples[i]["t"]) >= GROW + 0.1:
			ripples.remove_at(i)
	var n: int = int(run.player.dashes)
	if _dashes < 0:
		_dashes = n
	if evolved and n > _dashes:
		waves.append({"from": feet(), "dir": run.player.dash_dir, "t": 0.0, "memo": {}})
		run.fx.play("toll", 0.0, 1.5)
	_dashes = n
	for i in range(waves.size() - 1, -1, -1):
		var w: Dictionary = waves[i]
		var t0 := float(w["t"])
		w["t"] = t0 + dt
		var from: Vector2 = w["from"]
		var dir: Vector2 = w["dir"]
		var a := from + dir * WAVE_LEN * clampf(t0 / WAVE_TIME, 0.0, 1.0)
		var b := from + dir * WAVE_LEN * clampf(float(w["t"]) / WAVE_TIME, 0.0, 1.0)
		var k: int = run.targets.in_segment(a, b, WAVE_HALF * area(), _found)
		var memo: Dictionary = w["memo"]
		for j in k:
			var uid := int(_found[j])
			if not memo.has(uid):
				memo[uid] = true
				hit(uid, dmg(WAVE_DAMAGE), dir * PUSH)
		if float(w["t"]) >= WAVE_TIME:
			waves.remove_at(i)


func draw_ground(ci: CanvasItem) -> void:
	for rp: Dictionary in ripples:
		var u := clampf(float(rp["t"]) / GROW, 0.0, 1.0)
		var r := roundf(lerpf(4.0, float(rp["r"]), u))
		var c: Vector2 = (rp["c"] as Vector2).round()
		var steps := clampi(int(r), 10, 48)
		var colour := col("ice" if u < 0.6 else "sky" if u < 1.0 else "blue")
		for s in steps:
			if s % 2 == 1 and u >= 1.0:
				continue
			var a := s * TAU / steps
			ci.draw_rect(Rect2((c + Vector2(cos(a) * r, sin(a) * r * 0.5)).round(), Vector2(2, 1)), colour)
	for w: Dictionary in waves:
		var dir: Vector2 = w["dir"]
		var u := clampf(float(w["t"]) / WAVE_TIME, 0.0, 1.0)
		var p: Vector2 = (w["from"] as Vector2) + dir * WAVE_LEN * u
		var side := Vector2(-dir.y, dir.x)
		for s in range(-5, 6):
			var q := p + side * s * 2.0 - dir * absf(s) * 1.5
			ci.draw_rect(Rect2(q.round(), Vector2(2, 2)), col("ice" if absi(s) < 3 else "sky"))


func up_lines(to: int) -> Array[String]:
	match to:
		2, 5:
			return [line("ARCADE_B_U_RADIUS", [3])]
		3:
			return [line("ARCADE_B_U_DMG", [units(2)])]
		6:
			return [line("ARCADE_B_U_DMG", [units(3)])]
		4, 7:
			return [line("ARCADE_B_U_FASTER")]
		8:
			return [line("ARCADE_B_U_DMG", [units(5)]), line("ARCADE_B_U_RADIUS", [4])]
	return []
