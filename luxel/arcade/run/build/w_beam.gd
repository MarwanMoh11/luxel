extends "res://luxel/arcade/run/build/w_base.gd"
## LIGHTHOUSE BEAM (an unlock, ARCADE_VS_SPEC.md 3.2): a beam from the lantern sweeps round Wick and hurts what it
## crosses, a foe at most every 0.5 s. Code-drawn: a gold 3 px core, a cream centre, a dithered apricot edge.
## Evolves with LANTERN HEART into LIGHTHOUSE: 3 beams, length 124, 28 damage (spec 130, 32).

const DAMAGE: Array = [8, 8, 11, 11, 11, 14, 14, 18] # spec 8..24, length 70..106: lowered, the beam outkilled every
# other weapon 3-10x in the swarm check (a sweeping segment meets the whole crowd)
const LENGTH: Array = [64, 74, 74, 74, 84, 84, 84, 94]
const TURN: Array = [2.4, 2.4, 2.4, 2.0, 2.0, 2.0, 2.0, 2.0] # s per turn
const BEAMS: Array = [1, 1, 1, 1, 1, 1, 2, 2]
const HALF_W := 2.5 # px either side of the beam's line that hurts
const REHIT := 0.5
const HOUSE_BEAMS := 3
const HOUSE_LENGTH := 124.0
const HOUSE_DAMAGE := 28

var _angle := 0.0
var _spared := {}
var _half := false


func clear() -> void:
	_spared.clear()


func beams() -> int:
	return (HOUSE_BEAMS if evolved else int(lv(BEAMS))) + amount()


func length() -> float:
	return (HOUSE_LENGTH if evolved else float(lv(LENGTH))) * area()


func step(dt: float) -> void:
	_angle = fmod(_angle + dt * TAU / float(lv(TURN)), TAU)
	_half = not _half
	if _half:
		return
	var now: float = run.run_time
	var from := lantern()
	var n := beams()
	var d := dmg(HOUSE_DAMAGE if evolved else float(lv(DAMAGE)))
	for b in n:
		var dir := Vector2.from_angle(_angle + b * TAU / n)
		var k: int = run.targets.in_segment(from, from + dir * length(), HALF_W, _found)
		for i in k:
			var uid := int(_found[i])
			if float(_spared.get(uid, -1.0)) > now:
				continue
			_spared[uid] = now + REHIT
			hit(uid, d, dir.orthogonal() * 30.0)
	if _spared.size() > 512:
		for uid in _spared.keys():
			if float(_spared[uid]) <= now:
				_spared.erase(uid)


func draw_above(ci: CanvasItem) -> void:
	var from := lantern().round()
	var n := beams()
	var reach_px := length()
	for b in n:
		var dir := Vector2.from_angle(_angle + b * TAU / n)
		var side := Vector2(-dir.y, dir.x)
		var steps := int(reach_px)
		for s in range(2, steps):
			var p := from + dir * s
			var flick := (s + int(run.anim_time * 30.0)) % 2 == 0
			if s > steps - 6 and flick:
				continue
			ci.draw_rect(Rect2((p + side).round(), Vector2.ONE), col("gold"))
			ci.draw_rect(Rect2((p - side).round(), Vector2.ONE), col("gold"))
			ci.draw_rect(Rect2(p.round(), Vector2.ONE), col("cream"))
			if flick:
				ci.draw_rect(Rect2((p + side * 2.0).round(), Vector2.ONE), col("apricot"))
			else:
				ci.draw_rect(Rect2((p - side * 2.0).round(), Vector2.ONE), col("apricot"))


func up_lines(to: int) -> Array[String]:
	match to:
		2, 5:
			return [line("ARCADE_B_U_LENGTH", [10])]
		3, 6:
			return [line("ARCADE_B_U_DMG", [units(3)])]
		4:
			return [line("ARCADE_B_U_TURN")]
		7:
			return [line("ARCADE_B_U_BEAM")]
		8:
			return [line("ARCADE_B_U_DMG", [units(4)]), line("ARCADE_B_U_LENGTH", [10])]
	return []
