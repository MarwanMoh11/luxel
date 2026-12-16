extends RefCounted
## The arcade's score layer (owned by JUICE, ARCADE_VS_SPEC.md 5.8): score per kill by kind x a combo multiplier (x1 to
## x8, a step per COMBO_STEP kills in a chain; the chain breaks after combo_window() s without a kill, or on a hit),
## shards (and gems) add score, combo milestones chime, elites score x5 and bosses +2000 (from events.foe_killed, whose
## info knows them; the run's on_kill doesn't). The run keeps `score`, `combo`,
## `combo_t`, `best_combo`, multiplier() and combo_window() as forwards, so the HUD and the cards read them as before.

## Points per kill by kind: the five light-thieves, then the swarm's kinds.
const KILL_POINTS := {"snuffer": 35, "watcher": 40, "pincushion": 80, "grate_hound": 60, "collector": 150,
		"mite": 5, "snuff": 10, "moth": 5, "husk": 40, "wisp": 10, "cinder": 20}
## The kinds that show a score pop on every kill (the swarm never does: hundreds a minute would bury the screen).
const POP_KINDS := {"watcher": true, "pincushion": true, "grate_hound": true, "collector": true, "snuffer": true}
const ELITE_X := 5 ## an elite scores this many times its kind's points
const BOSS_POINTS := 2000 ## + a minute boss's fall (then x the multiplier)
const SHARD_POINTS := 3.0 # x a shard's light, x the multiplier
const COMBO_TIME := 2.6 # s a kill keeps the combo alive
const COMBO_TIME_LATE := 1.8 # ...from minute 5 on (it shrinks over minutes 2-5)
const COMBO_STEP := 10 # kills per multiplier step
const MULT_MAX := 8
const COMBO_MARKS: Array[int] = [25, 50, 100, 150, 200, 300, 400, 500, 750, 1000]

var run ## arcade_run.gd, duck-typed
var score := 0
var combo := 0 ## kills in the current chain
var combo_t := 0.0 ## seconds left before the chain breaks
var best_combo := 0
var _mark := 0 # the next COMBO_MARKS index


func setup(r) -> void:
	run = r
	if run.events != null:
		run.events.foe_killed.connect(_on_killed)


func reset() -> void:
	score = 0
	combo = 0
	combo_t = 0.0
	best_combo = 0
	_mark = 0


func multiplier() -> int:
	return mini(1 + combo / COMBO_STEP, MULT_MAX)


## Seconds a kill keeps the combo alive now.
func combo_window() -> float:
	var u := clampf((float(run.run_time) - 120.0) / 180.0, 0.0, 1.0)
	return lerpf(COMBO_TIME, COMBO_TIME_LATE, u)


## World seconds: the chain drains.
func step(dt: float) -> void:
	if combo > 0:
		combo_t -= dt
		if combo_t <= 0.0:
			break_combo(false)


## A kill of kind `id` at `at`: the combo climbs, the score counts it at the multiplier.
func on_kill(id: String, at: Vector2) -> void:
	combo += 1
	combo_t = combo_window()
	best_combo = maxi(best_combo, combo)
	var pts: int = int(KILL_POINTS.get(id, 10)) * multiplier()
	score += pts
	if POP_KINDS.has(id):
		run.popped.emit("+%d" % pts, at + Vector2(0, -10), "gold")
	if _mark < COMBO_MARKS.size() and combo >= COMBO_MARKS[_mark]:
		run.popped.emit(LxStrings.fmt("ARCADE_COMBO_MARK", [COMBO_MARKS[_mark]]), run.player_pos + Vector2(0, -22), "lime")
		_mark += 1
		run.fx.play("star_chime", 0.0, 1.0 + 0.06 * _mark)


## The bus's kill info: an elite's extra (x ELITE_X in all), with a pop. Bosses: HORDE scores them.
func _on_killed(info: Dictionary) -> void:
	if bool(info.get("boss", false)) or not bool(info.get("elite", false)):
		return
	var bonus := int(KILL_POINTS.get(str(info.get("id", "")), 10)) * (ELITE_X - 1) * multiplier()
	score += bonus
	run.popped.emit("+%d" % bonus, (info.get("pos", run.player_pos) as Vector2) + Vector2(0, -16), "gold")


## A shard of `v` light landed.
func on_shard(v: float) -> void:
	score += maxi(1, roundi(v * SHARD_POINTS)) * multiplier()


## The chain ends (`hit`: Wick was hurt, so a real chain says COMBO LOST).
func break_combo(hit: bool) -> void:
	if combo >= COMBO_STEP and hit:
		run.popped.emit(LxStrings.text("ARCADE_COMBO_LOST"), run.player_pos + Vector2(0, -18), "coral")
	combo = 0
	combo_t = 0.0
	_mark = 0
