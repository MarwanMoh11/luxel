extends Node2D
## The arcade's run: the jam's survivor night (scripts/game/run/run.gd) as a pure arcade. Wick auto-fires at the
## nearest foe as in the jam, kills drop light shards, a full lantern opens a pick of three powers; no settings, no
## selling, no finale story. On top: a combo that multiplies every kill's score, overtime rings that end the run, a
## dash. Keeps the brain facade the six enemies call (scripts/cast/enemies/README.md), so the jam's cast, director,
## combat, shards and lantern forms run unchanged.

signal killed(id: String, pos: Vector2)
signal shard_landed(light: float, fill: float)
signal gauge_full()
signal debut(id: String)
signal formation_coming(anchor: Vector2)
signal picks_ready(cards: Array)
signal died(summary: Dictionary)
signal stage_changed(stage: int)
signal hurt(hp: int)
signal popped(text: String, pos: Vector2, colour: String) ## a score pop-up at a world point

enum Phase { IDLE, PLAY, PICK, DEAD }

const STEP := 1.0 / 60.0
const MAX_STEPS := 6
const WICK := preload("res://scripts/cast/wick.gd")
const SHARD_FX := preload("res://scripts/cast/shard_fx.gd")
const LIGHT := preload("res://luxel/arcade/run/arcade_light.gd")
const COMBAT := preload("res://scripts/game/run/combat.gd")
const ENEMIES := preload("res://scripts/game/run/enemies.gd")
const SHARDS := preload("res://scripts/game/run/shards.gd")
const OWL := preload("res://scripts/cast/enemies/owl.gd")
const PLAYER := preload("res://luxel/arcade/run/arcade_player.gd")
const VIEW := preload("res://luxel/arcade/run/arcade_view.gd")
const PROGRESSION := preload("res://luxel/arcade/run/arcade_progression.gd")
const DIRECTOR := preload("res://luxel/arcade/run/arcade_director.gd")
const POWERS := preload("res://luxel/arcade/arcade_powers.gd")
const KIND_OWL := 1
const KIND_MAGPIE := 5
const LEVELUP_DELAY := 0.25 # s the world runs on after the lantern fills (Wick can't be hurt meanwhile)
const HIT_STOP := 0.07
const SHAKE_TIME := 0.25
const DEATH_HOLD := 1.4 # s from the last heart to the results (the death pose plays)
## Score per kill by kind, x the combo multiplier.
const KILL_POINTS := {"snuffer": 10, "owl": 40, "toad": 80, "sporecap": 50, "gloam": 20, "magpie": 150}
const SHARD_POINTS := 3.0 # x a shard's light, x the multiplier
const COMBO_TIME := 2.6 # s a kill keeps the combo alive
const COMBO_TIME_LATE := 1.8 # ...from minute 5 on (it shrinks over minutes 2-5)
const COMBO_STEP := 10 # kills per multiplier step
const MULT_MAX := 8
const COMBO_MARKS: Array[int] = [25, 50, 100, 150, 200, 300, 400, 500, 750, 1000]
const STAGE_BONUS := 1000 # x the overtime stage reached
const PICK_HEAL := 1 # hearts a pick mends (before overtime)

var island: Island
var fx ## arcade_fx.gd
var shard_audio ## scripts/game/fx/shard_audio.gd
var hud ## arcade_hud.gd (warn pips)
var phase: int = Phase.IDLE
var run_time := 0.0
var frozen := true
var paused := false
var started := false
var safe := false
var wick: WICK
var player: PLAYER
var combat: COMBAT
var enemies_host: ENEMIES
var director: DIRECTOR
var shards: SHARDS
var prog: PROGRESSION
var view: VIEW
var light: LIGHT
var shard_fx: SHARD_FX
var powers: POWERS
var anim_time := 0.0
var enemy_tempo := 1.0
var gamer := false ## the jam's GAMER MODE: never in the arcade
var bot = null ## tests/luxel/arcade_check.gd's bot
var world_speed := 1.0
var enemies: Array = []
var remnants: Array = []
var hazards: Array = []
var player_pos := Vector2.ZERO
var player_vel := Vector2.ZERO
var bullets: Array = []
var bullet_speed := 220.0
var level: int:
	get:
		return 1 if prog == null else prog.level + (int(shards.stars_pending()) if shards != null else 0)
var immortal := false
var autopilot := false
var stats := {}
var score := 0
var combo := 0 ## kills in the current chain
var combo_t := 0.0 ## seconds left before the chain breaks
var best_combo := 0
var cards: Array[String] = [] ## the pick on offer
var picks := 0 ## cards taken this run
var seed_val := 0

var _levelup_t := -1.0
var _hitstop := 0.0
var _last_hp := 0
var _dead_t := -1.0
var _mark := 0 # the next COMBO_MARKS index


func setup(island_node: Island, fx_node: Node, audio_node: Node, hud_node: Node2D) -> void:
	island = island_node
	fx = fx_node
	shard_audio = audio_node
	hud = hud_node
	wick = WICK.new()
	shard_fx = SHARD_FX.new()
	shard_fx.setup()
	view = VIEW.new()
	view.setup(self)
	prog = PROGRESSION.new()
	prog.setup(self)
	player = PLAYER.new()
	player.setup(self)
	combat = COMBAT.new()
	combat.setup(self)
	enemies_host = ENEMIES.new()
	enemies_host.setup(self)
	director = DIRECTOR.new()
	director.setup(self, PackedStringArray())
	shards = SHARDS.new()
	shards.setup(self)
	light = LIGHT.new()
	light.setup(self)
	powers = POWERS.new()
	powers.setup(self)
	view.build()
	enemies_host.read_sfx()
	bullets = combat.bullets
	enemies = enemies_host.list
	remnants = enemies_host.remnants
	hazards = enemies_host.hazards
	shard_landed.connect(_on_shard_landed)
	island.apply({})
	prog.reset()
	player.reset()
	view.step(0.0)
	view.sync()


## A full reset and a new night (`s` seeds the picks and the world's RNG for the bots).
func start_run(s: int) -> void:
	seed_val = s
	seed(s)
	started = true
	paused = false
	run_time = 0.0
	stats.clear()
	score = 0
	combo = 0
	combo_t = 0.0
	best_combo = 0
	picks = 0
	cards.clear()
	_mark = 0
	_levelup_t = -1.0
	_hitstop = 0.0
	_dead_t = -1.0
	prog.reset()
	director.reset()
	enemy_tempo = 1.0
	enemies_host.reset()
	shards.reset()
	shard_fx.reset()
	shard_audio.reset()
	light.reset()
	combat.reset()
	view.reset()
	player.reset()
	powers.reset(s)
	_last_hp = player.hp
	wick.reset()
	wick.play("spawn")
	fx.start_music()
	_set_phase(Phase.PLAY)


## No run: the island empty and still, Wick at the sundial (the start card shows over it).
func idle() -> void:
	started = false
	enemies_host.reset()
	shards.reset()
	light.reset()
	combat.reset()
	view.reset()
	player.reset()
	wick.reset()
	_set_phase(Phase.IDLE)


func set_paused(on: bool) -> void:
	paused = on
	_update_frozen()


## The pick on offer is answered: card `i` (0-2) applies; more level-ups waiting open the next pick.
func choose(i: int) -> void:
	if phase != Phase.PICK or i < 0 or i >= cards.size():
		return
	powers.apply(cards[i])
	if director.stage == 0:
		player.heal(PICK_HEAL) # before overtime every pick mends a heart, as the jam's level-ups did
	picks += 1
	stat("picked_" + cards[i])
	cards.clear()
	if prog.pending > 0:
		_open_pick()
		return
	wick.play("sell")
	_set_phase(Phase.PLAY)


## A summary for the results card and the best record.
func summary() -> Dictionary:
	return {"score": score, "time": run_time, "level": prog.level, "kills": enemies_host.kills,
		"combo": best_combo, "picks": picks, "stage": director.stage, "dashes": player.dashes}


func multiplier() -> int:
	return mini(1 + combo / COMBO_STEP, MULT_MAX)


## Seconds a kill keeps the combo alive now.
func combo_window() -> float:
	var u := clampf((run_time - 120.0) / 180.0, 0.0, 1.0)
	return lerpf(COMBO_TIME, COMBO_TIME_LATE, u)


func paint_shards(ci: CanvasItem, origin: Vector2) -> void:
	shards.draw(ci, origin)
	if origin != Vector2.ZERO:
		ci.draw_set_transform(-origin)
	shard_fx.draw(ci, lantern())
	if origin != Vector2.ZERO:
		ci.draw_set_transform(Vector2.ZERO)


# ---- Simulation -------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if prog == null:
		return
	var left := minf(delta, STEP * MAX_STEPS)
	while left > 0.0:
		var dt := minf(left, STEP)
		left -= dt
		_step(dt)
	view.sync()


## One step of the given seconds (the check bots call it straight, many to a frame).
func _step(dt: float) -> void:
	anim_time += dt
	view.step(dt)
	if not started or paused:
		return
	_step_cast(dt)
	if phase == Phase.DEAD:
		_dead_t -= dt
		if _dead_t <= 0.0 and _dead_t > -1.0:
			_dead_t = -2.0
			died.emit(summary())
		enemies_host.step(dt * 0.25) # the night closes in slowly over him
		return
	if frozen:
		return
	if _hitstop > 0.0:
		_hitstop -= dt
		return
	_world(dt)
	_step_levels(dt)


func _world(dt: float) -> void:
	run_time += dt
	fx.step(run_time)
	player.step(dt)
	combat.step(dt)
	director.step(dt)
	enemies_host.step(dt)
	shards.step(dt)
	shard_fx.step(dt)
	light.step(dt)
	_contact()
	_threats()
	if combo > 0:
		combo_t -= dt
		if combo_t <= 0.0:
			_break_combo(false)


func _step_cast(dt: float) -> void:
	wick.still = false
	wick.tier = light.glow_tier()
	wick.step(dt, player_vel if not frozen else Vector2.ZERO)
	if wick.landed:
		light.land(wick_feet())
		if view.ground_speed(wick_feet()) < 1.0:
			view.kick_soil(wick_feet())
	if player.hp > _last_hp:
		light.heal()
	_last_hp = player.hp


func _contact() -> void:
	if not player.hittable():
		return
	var src: String = enemies_host.contact()
	if src != "":
		stat("wick_hurt_" + src)
		_hurt_wick()


func _hurt_wick() -> void:
	if not player.hurt():
		return
	_hitstop = HIT_STOP
	view.shake = SHAKE_TIME
	enemies_host.shove(player_pos)
	fx.play("hurt", 0.0)
	_break_combo(true)
	hurt.emit(player.hp)
	if player.hp <= 0:
		_die()
		return
	wick.play("hurt")


func _die() -> void:
	score += director.stage * STAGE_BONUS
	_set_phase(Phase.DEAD)
	wick.play("death")
	fx.stop_music()
	_dead_t = DEATH_HOLD
	stat("deaths")


func _break_combo(hit: bool) -> void:
	if combo >= COMBO_STEP and hit:
		popped.emit(LxStrings.text("ARCADE_COMBO_LOST"), player_pos + Vector2(0, -18), "coral")
	combo = 0
	combo_t = 0.0
	_mark = 0


func _step_levels(dt: float) -> void:
	if prog.pending <= 0:
		_levelup_t = -1.0
		return
	if _levelup_t < 0.0:
		_levelup_t = LEVELUP_DELAY
	_levelup_t -= dt
	if _levelup_t <= 0.0:
		_open_pick()


func _open_pick() -> void:
	_levelup_t = -1.0
	prog.take_level_up()
	cards = powers.offer()
	if cards.size() == 1 and cards[0] == "stardust": # every power maxed: no card to choose, the score just grows
		powers.apply("stardust")
		popped.emit(powers.line("stardust"), player_pos + Vector2(0, -22), "gold")
		fx.play("star_chime", 0.0, 1.2)
		cards.clear()
		stat("stardust_auto")
	if cards.is_empty():
		_set_phase(Phase.PLAY)
		if prog.pending > 0:
			_levelup_t = LEVELUP_DELAY
		return
	_set_phase(Phase.PICK)
	wick.play("levelup")
	fx.level_up()
	stat("picks_opened")
	picks_ready.emit(cards)


func _set_phase(p: int) -> void:
	phase = p
	_update_frozen()


func _update_frozen() -> void:
	var was := frozen
	frozen = paused or not started or phase != Phase.PLAY
	if frozen and not was:
		shards.freeze()
	elif was and not frozen:
		shards.thaw()


func _on_shard_landed(v: float, _fill: float) -> void:
	score += maxi(1, roundi(v * SHARD_POINTS)) * multiplier()


func _threats() -> void:
	view.warn.clear()
	var rect := view_rect()
	for e in enemies:
		if rect.has_point(e.pos):
			continue
		var kind: int = e.kind
		if kind == KIND_OWL and e.phase == OWL.Phase.LOCK:
			view.warn.append({"pos": e.pos, "kind": "owl"})
			hud.warn(e.pos, "owl")
		elif kind == KIND_MAGPIE:
			view.warn.append({"pos": e.pos, "kind": "magpie"})
			hud.warn(e.pos, "magpie")


## Director hook: overtime stage `k` began.
func on_stage(k: int) -> void:
	stage_changed.emit(k)
	fx.play("formation", 0.0, 0.8)


## Player hook: a dash began.
func on_dash(_feet: Vector2, _dir: Vector2) -> void:
	fx.play("dash_whoosh", 0.08)
	stat("dashes")


# ---- Brain facade (scripts/cast/enemies/README.md; keep the names) ----

func wick_feet() -> Vector2:
	return player.feet.round()


func wick_body() -> Vector2:
	return player_pos


func lantern() -> Vector2:
	return wick_feet() + wick.emit()


func glow_tier() -> int:
	return light.glow_tier()


func damage_tier() -> int:
	return light.damage_tier()


## No settings are ever sold in the arcade.
func lv(_id: String) -> int:
	return 0


func clock() -> float:
	return director.time()


func still() -> bool:
	return false


func tick() -> int:
	return int(anim_time * 12.0) % 24


func finale() -> bool:
	return false


func display_off() -> bool:
	return false


## Late overtime stops the magpies' stars, as the jam's closing did.
func closing() -> bool:
	return director.stage >= 2


func last_heart_guarded() -> bool:
	return false


func dead() -> bool:
	return phase == Phase.DEAD


func levelup_pending() -> bool:
	return _levelup_t >= 0.0 or phase == Phase.PICK


func wick_visible() -> bool:
	return true


func shot_damage() -> int:
	return prog.damage()


func fire_scale() -> float:
	return 1.0


func view_rect() -> Rect2:
	return view.view_rect()


func edge_point() -> Vector2:
	return view.edge_point()


func open(p: Vector2, mask := 1) -> bool:
	return view.open(p, mask)


func shot_open(p: Vector2) -> bool:
	return view.open(p, 2, false)


func walk(e, step: Vector2, fly := false) -> Vector2:
	var mask := 0 if fly else 1
	if not fly:
		step *= view.ground_speed(e.pos)
	if view.open(e.pos + step, mask):
		return e.pos + step
	if view.open(e.pos + Vector2(step.x, 0), mask):
		return e.pos + Vector2(step.x, 0)
	if view.open(e.pos + Vector2(0, step.y), mask):
		return e.pos + Vector2(0, step.y)
	return e.pos


func separation(e) -> Vector2:
	return enemies_host.separation(e)


func light_pools() -> PackedVector3Array:
	return view.pools


func add_hazard(h: RefCounted) -> void:
	h.set("game", self)
	hazards.append(h)
	stat("hazards")


func enemy_sound(sfx: String) -> void:
	enemies_host.sound(sfx, anim_time)


## The magpie's star: one free level-up (a pick).
func free_level_up() -> void:
	if closing():
		return
	shards.star(lantern())


func light_overlay(sheet: String, pos: Vector2) -> void:
	light.overlay(sheet, pos)


func spawn(id: String, anchor: Vector2, index := 0, count := 1) -> RefCounted:
	var e: RefCounted = enemies_host.spawn(id, anchor, index, count)
	if id == "magpie" and not view_rect().has_point(e.pos):
		hud.warn(e.pos, "magpie")
	return e


func alive(id: String) -> int:
	return enemies_host.alive(id)


func stat(key: String, n := 1) -> void:
	stats[key] = int(stats.get(key, 0)) + n


func hurt_enemy(e, dmg: int, push: Vector2, from := Vector2.INF) -> void:
	enemies_host.hurt_enemy(e, dmg, push, from)


## A kill: the shards drop, the combo climbs, the score counts it at the multiplier.
func on_kill(id: String, at: Vector2) -> void:
	if id != "magpie":
		shards.drop(at, id)
	combo += 1
	combo_t = combo_window()
	best_combo = maxi(best_combo, combo)
	var pts: int = int(KILL_POINTS.get(id, 10)) * multiplier()
	score += pts
	if id != "snuffer" and id != "gloam":
		popped.emit("+%d" % pts, at + Vector2(0, -10), "gold")
	if _mark < COMBO_MARKS.size() and combo >= COMBO_MARKS[_mark]:
		popped.emit(LxStrings.fmt("ARCADE_COMBO_MARK", [COMBO_MARKS[_mark]]), player_pos + Vector2(0, -22), "lime")
		_mark += 1
		fx.play("star_chime", 0.0, 1.0 + 0.06 * _mark)
	killed.emit(id, at)
