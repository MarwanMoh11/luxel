extends "res://scripts/game/run/director.gd"
## The arcade's spawns: the jam's timeline (scripts/game/run/director.gd: debuts, steady spawns, formations, hp
## growing with the clock), then OVERTIME: rings of Snuffers and Gloams close round Wick ever faster and tougher,
## so a run ends in about 5-8 minutes however strong the lantern got. Unlike the jam's finale tides, the formations
## keep coming through overtime.

## Overtime stages: from `at` s on the clock, a ring every `every` s, the first `count` strong, `grow` more each ring,
## `near` x the view's half-diagonal (1 = just off screen), `hp` x a ring enemy's hp (and x RING_HP_GROW more each
## ring), `tempo` = every enemy's speed and tells, `recycle` = foes left far off screen make room at the cap, so the
## rings keep closing round Wick however far he runs.
const OVERTIME: Array[Dictionary] = [
	{"at": 240.0, "every": 6.0, "count": 8, "grow": 2, "near": 1.0, "hp": 2.2, "tempo": 1.05},
	{"at": 315.0, "every": 3.5, "grow": 3, "near": 0.75, "hp": 5.0, "tempo": 1.2, "recycle": true},
	{"at": 390.0, "every": 2.5, "grow": 4, "near": 0.6, "hp": 8.0, "tempo": 1.3, "recycle": true},
	{"at": 450.0, "every": 1.8, "grow": 6, "near": 0.45, "hp": 12.0, "tempo": 1.45, "recycle": true},
]
const RING_HP_GROW := 1.06
const OVERTIME_HP := 0.5 ## every new enemy's hp x (1 + this per minute of overtime)

var stage := 0 ## overtime stages begun (0 = none yet)


func reset() -> void:
	super.reset()
	stage = 0


## Advances the timeline: overtime stages, rings, debuts, formations, steady spawns. World seconds.
func step(dt: float) -> void:
	if paused:
		return
	var t := time()
	if lab == "":
		while stage < OVERTIME.size() and t >= float(OVERTIME[stage]["at"]):
			_begin_stage(stage)
			stage += 1
		if tide != "":
			_tide_cd -= dt
			if _tide_cd <= 0.0:
				_tide_cd += float(_tide["every"])
				_tide_ring()
				_tide["hp"] = float(_tide["hp"]) * RING_HP_GROW
		for i in _next.size():
			if i >= EVENTS.size() and not _cued[i] and t >= _next[i] - FORMATION_QUIET[0]:
				_cue(i)
			if t >= _next[i]:
				_fire(i, t)
	_cd -= dt
	if _cd > 0.0:
		return
	if lab != "":
		_cd = float(ROSTER[lab]["lab_every"])
		_spawn_group(lab, _pack(lab), t, false)
		return
	if _quiet(t):
		_cd = 0.25
		return
	var m := t / 60.0
	var rate := minf(SPAWN_BASE + SPAWN_LINEAR * m + SPAWN_SQUARE * m * m, SPAWN_MAX)
	rate *= _rate(t) * (FINALE_RATE if stage > 0 else 1.0)
	var id := _pick(t)
	var n := _spawn_group(id, _pack(id), t, false)
	_cd = maxf(n, 1) / rate


func _begin_stage(k: int) -> void:
	var s: Dictionary = OVERTIME[k].duplicate()
	tide = "overtime"
	_tide = s
	if s.has("count"):
		_tide_n = int(s["count"])
		_tide_cd = 0.0
	else:
		_tide_cd = minf(_tide_cd, float(s["every"]))
	history.append("%s overtime %d" % [_stamp(time()), k + 1])
	run.enemy_tempo = float(s["tempo"])
	run.on_stage(k + 1)


## A new enemy's hp at the current clock (x10 scale): the jam's curve, then more for every minute of overtime.
func hp(id: String) -> int:
	var over := maxf(time() - float(OVERTIME[0]["at"]), 0.0) / 60.0
	return ceili(super.hp(id) * (1.0 + OVERTIME_HP * over))
