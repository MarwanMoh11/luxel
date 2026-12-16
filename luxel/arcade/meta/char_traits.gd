extends RefCounted
## The signature traits of the cast beyond Wick's hats (characters.gd `trait`), run by the Arcade's player
## (arcade_player.gd): it calls begin() each night, step() each tick, blocks() before a heart goes, on_dash() and
## might_factor(); kills come from the run's foe_killed event. Drawn over the character by paint() (view.wick_painters).
##   umbrella     THE DOORMAN: his umbrella turns one blow, then folds for UMBRELLA_SECS.
##   wind_up      THE CLOCKWORK VALET: walking winds him (up to +WIND_MIGHT damage); standing still runs him down.
##   shadow_echo  HOLLOW WICK: every ECHO_SECS his dark mirror self steps out where he stood and bursts.
##   quick_wings  PIP: every dash scatters sparks that burn what is close.
##   light_eater  THE LITTLE KEEPER: every EAT_KILLS lights put out, he swallows one and mends a heart.

const PAL: Dictionary = LxPalette.PAL
const UMBRELLA_SECS := 7.0
const WIND_FULL_SECS := 6.0
const WIND_DOWN_SECS := 1.2
const WIND_MIGHT := 0.6
const MOVING := 10.0
const ECHO_SECS := 2.2
const ECHO_LAG := 0.8 ## s behind him the echo steps out
const ECHO_LIFE := 0.5
const ECHO_R := 26.0
const ECHO_DAMAGE := 14
const SPARK_R := 22.0
const SPARK_DAMAGE := 10
const SPARK_LIFE := 0.3
const EAT_KILLS := 40
const GULP_LIFE := 0.4

var run ## arcade_run.gd
var id := "" ## the trait running ("" = none)
var umbrella_t := 0.0 ## s until the umbrella opens again (0 = open)
var wind := 0.0 ## 0..1
var eaten := 0 ## kills toward the next swallow
var swallows := 0
var echoes := 0
var blocks_used := 0
var sparks_fired := 0
var _echo_t := 0.0
var _trail: Array[Vector2] = [] ## his feet, one a tick, newest last
var _echo := {} ## {"pos", "age", "dir", "flip"} while one shows
var _sparks := {} ## {"pos", "age"} while they fly
var _gulp_t := -1.0
var _ids := PackedInt64Array()


func setup(owner_run) -> void:
	run = owner_run
	_ids.resize(512)
	var ev = run.get("events")
	if ev != null and ev.has_signal("foe_killed"):
		ev.foe_killed.connect(_on_kill)


func begin(trait_id: String) -> void:
	id = trait_id
	umbrella_t = 0.0
	wind = 0.0
	eaten = 0
	swallows = 0
	echoes = 0
	blocks_used = 0
	sparks_fired = 0
	_echo_t = ECHO_SECS
	_trail.clear()
	_echo = {}
	_sparks = {}
	_gulp_t = -1.0


func step(dt: float, feet: Vector2, vel: Vector2) -> void:
	match id:
		"umbrella":
			if umbrella_t > 0.0:
				umbrella_t = maxf(umbrella_t - dt, 0.0)
				if umbrella_t <= 0.0:
					run.fx.play("star_chime", 0.0, 1.2)
		"wind_up":
			if vel.length() >= MOVING:
				wind = minf(wind + dt / WIND_FULL_SECS, 1.0)
			else:
				wind = maxf(wind - dt / WIND_DOWN_SECS, 0.0)
		"shadow_echo":
			_trail.append(feet)
			var keep := int(ECHO_LAG * 60.0) + 1
			while _trail.size() > keep:
				_trail.pop_front()
			_echo_t -= dt
			if _echo_t <= 0.0 and _trail.size() >= keep:
				_echo_t = ECHO_SECS
				_step_out(_trail[0])
	if not _echo.is_empty():
		_echo["age"] = float(_echo["age"]) + dt
		if float(_echo["age"]) >= ECHO_LIFE:
			_echo = {}
	if not _sparks.is_empty():
		_sparks["age"] = float(_sparks["age"]) + dt
		if float(_sparks["age"]) >= SPARK_LIFE:
			_sparks = {}
	if _gulp_t >= 0.0:
		_gulp_t += dt
		if _gulp_t >= GULP_LIFE:
			_gulp_t = -1.0


## The doorman's umbrella turns a blow (true) if it is open; it folds.
func blocks() -> bool:
	if id != "umbrella" or umbrella_t > 0.0:
		return false
	umbrella_t = UMBRELLA_SECS
	blocks_used += 1
	run.fx.play("toad_block", 0.05, 0.8)
	return true


## True while the trait shows its spent look (the folded, torn umbrella).
func spent() -> bool:
	return id == "umbrella" and umbrella_t > 0.0


func might_factor() -> float:
	return 1.0 + WIND_MIGHT * wind if id == "wind_up" else 1.0


func on_dash(feet: Vector2) -> void:
	if id != "quick_wings":
		return
	sparks_fired += 1
	_sparks = {"pos": feet, "age": 0.0}
	_burn(feet - Vector2(0.0, 4.0), SPARK_R, SPARK_DAMAGE, "pip_sparks")


func _on_kill(_data: Dictionary) -> void:
	if id != "light_eater" or not bool(run.get("started")):
		return
	eaten += 1
	if eaten < EAT_KILLS:
		return
	eaten = 0
	swallows += 1
	_gulp_t = 0.0
	var p = run.get("player")
	if p != null and int(p.hp) < int(p.max_hp):
		p.heal(1)
	run.fx.play("star_home", 0.04, 0.7)


func _step_out(at: Vector2) -> void:
	var w = run.get("wick")
	_echo = {"pos": at, "age": 0.0, "dir": str(w.dir) if w != null else "front", "flip": bool(w.flip) if w != null else false}
	echoes += 1
	run.fx.play("dash_whoosh", 0.05, 0.6)
	_burn(at - Vector2(0.0, 6.0), ECHO_R, ECHO_DAMAGE, "hollow_echo")


func _burn(at: Vector2, r: float, base: int, weapon: String) -> void:
	var targets = run.get("targets")
	if targets == null:
		return
	var might := 1.0
	var b = run.get("build")
	if b != null:
		might = float((b.stats as Dictionary).get("might", 1.0))
	var dmg := maxi(1, roundi(float(base) * might))
	var n: int = targets.in_circle(at, r, _ids)
	for i in n:
		var uid := int(_ids[i])
		if uid > 0:
			targets.damage(uid, dmg, Vector2.ZERO, at, weapon)


# ---- drawing (view.wick_painters: `feet` is his feet in the Wick node) ----

func paint(ci: CanvasItem, feet: Vector2) -> void:
	var world: Vector2 = run.wick_feet()
	if not _echo.is_empty():
		var u := float(_echo["age"]) / ECHO_LIFE
		var at := (feet + (_echo["pos"] as Vector2) - world).round()
		var w = run.get("wick")
		if w != null and w.has_method("draw_echo"):
			w.draw_echo(ci, at, str(_echo["dir"]), bool(_echo["flip"]), u)
		_ring(ci, at - Vector2(0.0, 6.0), ECHO_R * (0.4 + 0.6 * u), "deep" if u < 0.5 else "dusk")
	if not _sparks.is_empty():
		var u := float(_sparks["age"]) / SPARK_LIFE
		var at := (feet + (_sparks["pos"] as Vector2) - world - Vector2(0.0, 4.0)).round()
		for k in 8:
			var a := TAU * float(k) / 8.0 + 0.3
			var p := (at + Vector2(cos(a), sin(a) * 0.7) * SPARK_R * u).round()
			ci.draw_rect(Rect2(p, Vector2.ONE), PAL["gold" if k % 2 == 0 else "lime"])
	match id:
		"wind_up":
			if bool(run.get("started")):
				var o := (feet + Vector2(-5.0, -37.0)).round()
				ci.draw_rect(Rect2(o - Vector2.ONE, Vector2(12.0, 3.0)), PAL["void"])
				ci.draw_rect(Rect2(o, Vector2(10.0, 1.0)), PAL["dusk"])
				ci.draw_rect(Rect2(o, Vector2(roundf(10.0 * wind), 1.0)), PAL["gold" if wind >= 1.0 else "apricot"])
		"light_eater":
			if _gulp_t >= 0.0:
				var r := 3.0 + 6.0 * (_gulp_t / GULP_LIFE)
				_ring(ci, (feet + Vector2(0.0, -8.0)).round(), r, "apricot")


func _ring(ci: CanvasItem, c: Vector2, r: float, col: String) -> void:
	var n := maxi(8, int(r * 1.5))
	for k in n:
		var a := TAU * float(k) / float(n)
		ci.draw_rect(Rect2((c + Vector2(cos(a), sin(a) * 0.6) * r).round(), Vector2.ONE), PAL[col])
