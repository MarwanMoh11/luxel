extends "res://luxel/arcade/run/build/w_base.gd"
## MOON TRAIL (ARCADE_VS_SPEC.md 3.2): Wick leaves a moon glint every 6 px he moves (the jam's moon_t1 / moon_t2
## sheets); a glint hurts each foe that crosses it, a foe at most once per 0.5 s. Evolves with LONG BURN into MILKY
## WAY: glints live 4 s, deal 26 (a foe every 0.35 s) and slow swarm foes inside them to 60% (run.targets.slow).

const DAMAGE: Array = [6, 6, 9, 9, 9, 12, 12, 18]
const LIFE: Array = [1.2, 1.6, 1.6, 1.6, 2.0, 2.0, 2.0, 2.4]
const REACH: Array = [3, 3, 3, 4, 4, 4, 5, 5]
const GAP := 6.0 # px moved between glints
const REHIT := 0.5 # s a foe is spared after a glint hurt it
const MILKY_LIFE := 4.0
const MILKY_DAMAGE := 26 # spec 18 (= L8): raised so the evolution is a step up, not only longer glints
const MILKY_REACH := 7
const MILKY_REHIT := 0.35
const MILKY_SLOW_SECS := 0.2
const MAX_GLINTS := 160

var glints: Array = [] # {p, t, life, k}
var _spared := {} # uid -> run_time it may be hurt again
var _walked := 0.0
var _last := Vector2.INF
var _k := 0
var _half := false


func clear() -> void:
	glints.clear()
	_spared.clear()
	_last = Vector2.INF


func step(dt: float) -> void:
	var f := feet()
	if _last == Vector2.INF:
		_last = f
	_walked += f.distance_to(_last)
	_last = f
	var life := dur(MILKY_LIFE if evolved else float(lv(LIFE)))
	while _walked >= GAP:
		_walked -= GAP
		if glints.size() < MAX_GLINTS:
			glints.append({"p": f + Vector2(0, -1), "t": 0.0, "life": life, "k": _k})
			_k += 1
	for i in range(glints.size() - 1, -1, -1):
		var g: Dictionary = glints[i]
		g["t"] = float(g["t"]) + dt
		if float(g["t"]) >= float(g["life"]):
			glints.remove_at(i)
	_half = not _half
	if _half: # glints test their foes at 30 Hz
		return
	var now: float = run.run_time
	var r: float = (float(MILKY_REACH) if evolved else float(lv(REACH))) * area()
	var d := dmg(MILKY_DAMAGE if evolved else float(lv(DAMAGE)))
	for g: Dictionary in glints:
		var n: int = run.targets.in_circle(g["p"], r, _found)
		for k in n:
			var uid := int(_found[k])
			if evolved:
				run.targets.slow(uid, MILKY_SLOW_SECS) # the swarm moves at 60% inside (horde's slow factor)
			if float(_spared.get(uid, -1.0)) > now:
				continue
			_spared[uid] = now + (MILKY_REHIT if evolved else REHIT)
			hit(uid, d, Vector2.ZERO)
	if _spared.size() > 512:
		for uid in _spared.keys():
			if float(_spared[uid]) <= now:
				_spared.erase(uid)


func draw_ground(ci: CanvasItem) -> void:
	var sheet := "moon_t2" if level >= 5 or evolved else "moon_t1"
	var frames: int = int(run.light.sheets[sheet].last) + 1
	for g: Dictionary in glints:
		var u := float(g["t"]) / float(g["life"])
		var row := 0
		var k := int(g["k"])
		if sheet == "moon_t2" and k % 6 == 3:
			row = 2
		elif k % 4 == 2:
			row = 1
		var fr := clampi(int(u * frames), 0, frames - 1)
		var p: Vector2 = g["p"]
		sprite(ci, sheet, row, fr, p)
		if evolved and k % 3 == 0 and u < 0.8:
			ci.draw_rect(Rect2(p.round() + Vector2(0, -2), Vector2.ONE), col("ice"))


func up_lines(to: int) -> Array[String]:
	match to:
		2, 5:
			return [line("ARCADE_B_U_LIFE", ["0.4"])]
		3, 6:
			return [line("ARCADE_B_U_DMG", [units(3)])]
		4, 7:
			return [line("ARCADE_B_U_WIDER")]
		8:
			return [line("ARCADE_B_U_DMG", [units(6)]), line("ARCADE_B_U_LIFE", ["0.4"])]
	return []
