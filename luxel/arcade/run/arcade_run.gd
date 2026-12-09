extends "res://luxel/arcade/run/arcade_run_api.gd"
## The arcade's run: a 15-minute Vampire-Survivors night on the jam's Last Light island (ARCADE_VS_SPEC.md). The
## horde (HORDE) swarms Wick, the build's weapons (BUILDS) fire by themselves through run.targets, kills leave XP gems
## and pickups on the floor (JUICE), a full lantern opens a pick of 3-4 cards, chests open with a fanfare, the dawn at
## 15:00 wins the night. On top: a combo that multiplies every kill's score, and a dash. The brain facade and the
## shared state live in arcade_run_api.gd; this owns the simulation, the phases and the hook points where each
## stream's module is called (6.2). Owned by INTEGRATE.

signal killed(id: String, pos: Vector2)
signal debut(id: String)
signal formation_coming(anchor: Vector2)
signal picks_ready(cards: Array)
signal chest_ready(items: Array) ## a chest opened: the game shows the CHEST card until close_chest()
signal died(summary: Dictionary)
signal hurt(hp: int)
signal popped(text: String, pos: Vector2, colour: String) ## a score pop-up at a world point

enum Phase { IDLE, PLAY, PICK, DEAD, CHEST }

const STEP := 1.0 / 60.0
const MAX_STEPS := 6
const OWL := preload("res://scripts/cast/enemies/owl.gd")
const EVENTS := preload("res://luxel/arcade/run/arcade_events.gd")
const SCORE := preload("res://luxel/arcade/run/arcade_score.gd")
const HORDE := preload("res://luxel/arcade/run/horde/arcade_horde.gd")
const TARGETS := preload("res://luxel/arcade/run/horde/arcade_targets.gd")
const BUILD := preload("res://luxel/arcade/run/build/arcade_build.gd")
const PICKS := preload("res://luxel/arcade/run/build/arcade_picks.gd")
const PICKUPS := preload("res://luxel/arcade/run/pickups/arcade_pickups.gd")
const JUICE := preload("res://luxel/arcade/run/juice/arcade_juice.gd")
const KIND_OWL := 1
const KIND_MAGPIE := 5
const LEVELUP_DELAY := 0.25 # s the world runs on after the lantern fills (Wick can't be hurt meanwhile)
const HIT_STOP := 0.07
const SHAKE_TIME := 0.25
const DEATH_HOLD := 1.4 # s from the last heart to the results (the death pose plays)
const STAGE_BONUS := 1000 # x the acts passed (director.stage: 1-4 at 3:00, 6:00, 9:00, 12:00)
const DAWN_BONUS := 5000 # the night won at 15:00 (end_night)

var phase: int = Phase.IDLE
var cards: Array[String] = [] ## the pick on offer
var chest_items: Array = [] ## the open chest's items (Phase.CHEST)
var picks := 0 ## cards taken this run
var won := false ## the night ended in the dawn (end_night), not a death
var seed_val := 0
## Score layer forwards (arcade_score.gd): the HUD, the cards and the checks read these on the run.
var score: int:
	get:
		return scoring.score
	set(v):
		scoring.score = v
var combo: int:
	get:
		return scoring.combo
var combo_t: float:
	get:
		return scoring.combo_t
var best_combo: int:
	get:
		return scoring.best_combo

var _levelup_t := -1.0
var _hitstop := 0.0
var _last_hp := 0
var _dead_t := -1.0
var _minute := 0


func setup(island_node: Island, fx_node: Node, audio_node: Node, hud_node: Node2D) -> void:
	island = island_node
	fx = fx_node
	shard_audio = audio_node
	hud = hud_node
	events = EVENTS.new()
	scoring = SCORE.new()
	scoring.setup(self)
	wick = WICK.new()
	shard_fx = SHARD_FX.new()
	shard_fx.setup()
	view = VIEW.new()
	view.setup(self)
	prog = PROGRESSION.new()
	prog.setup(self)
	player = PLAYER.new()
	player.setup(self)
	enemies_host = ENEMIES.new()
	enemies_host.setup(self)
	director = DIRECTOR.new()
	director.setup(self, PackedStringArray())
	light = LIGHT.new()
	light.setup(self)
	view.build()
	enemies_host.read_sfx()
	enemies = enemies_host.list
	remnants = enemies_host.remnants
	hazards = enemies_host.hazards
	_setup_streams()
	island.apply({})
	prog.reset()
	player.reset()
	view.step(0.0)
	view.sync()


## The VS streams' modules, after the view is built (each may add draw layers) and before the first reset.
func _setup_streams() -> void:
	targets = TARGETS.new()
	targets.setup(self)
	horde = HORDE.new()
	horde.setup(self)
	build = BUILD.new()
	build.setup(self)
	picker = PICKS.new()
	picker.setup(self)
	pickups = PICKUPS.new()
	pickups.setup(self)
	juice = JUICE.new()
	juice.setup(self)


## A full reset and a new night (`s` seeds the picks and the world's RNG for the bots; `start_loadout` = META's loadout).
func start_run(s: int, start_loadout := {}) -> void:
	seed_val = s
	loadout = start_loadout
	seed(s)
	started = true
	paused = false
	won = false
	run_time = 0.0
	stats.clear()
	scoring.reset()
	picks = 0
	cards.clear()
	chest_items = []
	_minute = 0
	_levelup_t = -1.0
	_hitstop = 0.0
	_dead_t = -1.0
	prog.reset()
	director.reset()
	enemy_tempo = 1.0
	enemies_host.reset()
	shard_fx.reset()
	shard_audio.reset()
	light.reset()
	bullets.clear()
	view.reset()
	player.reset()
	picker.reset(s)
	targets.reset()
	horde.reset()
	build.reset(loadout)
	pickups.reset()
	juice.reset()
	_last_hp = player.hp
	wick.reset()
	wick.play("spawn")
	fx.start_music()
	_set_phase(Phase.PLAY)
	events.run_started.emit(s, loadout)


## No run: the island empty and still, Wick at the sundial (the start card shows over it).
func idle() -> void:
	started = false
	enemies_host.reset()
	light.reset()
	bullets.clear()
	view.reset()
	player.reset()
	horde.clear()
	pickups.reset()
	juice.reset()
	wick.reset()
	_set_phase(Phase.IDLE)


func set_paused(on: bool) -> void:
	paused = on
	_update_frozen()


## The pick on offer is answered: card `i` (0-2) applies; more level-ups waiting open the next pick.
func choose(i: int) -> void:
	if phase != Phase.PICK or i < 0 or i >= cards.size():
		return
	var id: String = cards[i]
	picker.take(id)
	picks += 1
	stat("picked_" + id)
	events.pick_taken.emit(id)
	cards.clear()
	if prog.pending > 0:
		_open_pick()
		return
	wick.play("sell")
	_set_phase(Phase.PLAY)


## The pick on offer goes away without a card (SKIP, BUILDS' arcade_picks.gd decides when it may).
func skip_pick() -> void:
	if phase != Phase.PICK:
		return
	cards.clear()
	if prog.pending > 0:
		_open_pick()
		return
	_set_phase(Phase.PLAY)


## A chest opens with `items` (already applied by build.open_chest): the world holds until close_chest().
func open_chest(items: Array) -> void:
	if not started or phase == Phase.DEAD:
		return
	chest_items = items
	_set_phase(Phase.CHEST)
	events.chest_opened.emit(items)
	chest_ready.emit(items)


## The chest card was dismissed: back to the night (a level-up waiting opens its pick next step).
func close_chest() -> void:
	if phase != Phase.CHEST:
		return
	chest_items = []
	_set_phase(Phase.PLAY)


## A summary for the results card and the best record, plus each stream's own keys (ARCADE_VS_SPEC.md 6.6;
## a stream never overwrites a key already there).
func summary() -> Dictionary:
	var s := {"score": score, "time": run_time, "level": prog.level, "kills": kills(), "combo": best_combo,
		"picks": picks, "stage": director.stage, "dashes": player.dashes, "won": won}
	for m in [horde, build, pickups, juice]:
		if m != null:
			s.merge(m.summary())
	return s


## Foes killed this night: the brains and the swarm.
func kills() -> int:
	return enemies_host.kills + (int(horde.kills) if horde != null else 0)


## The dawn (HORDE's director at 15:00): the night is won. Like a death for the flow (results after DEATH_HOLD),
## without the death pose.
func end_night() -> void:
	if not started or phase == Phase.DEAD:
		return
	won = true
	scoring.score += director.stage * STAGE_BONUS + DAWN_BONUS
	_set_phase(Phase.DEAD)
	wick.play("levelup")
	fx.stop_music()
	_dead_t = DEATH_HOLD
	stat("dawns")


func multiplier() -> int:
	return scoring.multiplier()


## Seconds a kill keeps the combo alive now.
func combo_window() -> float:
	return scoring.combo_window()


## The lantern's drink of a collected gem or star (shard_fx), drawn by the view over the cast.
func paint_shards(ci: CanvasItem, origin: Vector2) -> void:
	if origin != Vector2.ZERO:
		ci.draw_set_transform(-origin)
	shard_fx.draw(ci, lantern())
	if origin != Vector2.ZERO:
		ci.draw_set_transform(Vector2.ZERO)


func dead() -> bool:
	return phase == Phase.DEAD


func levelup_pending() -> bool:
	return _levelup_t >= 0.0 or phase == Phase.PICK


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
			var s := summary()
			events.run_ended.emit(s)
			died.emit(s)
		enemies_host.step(dt * 0.25) # the night closes in slowly over him
		horde.step(dt * 0.25)
		return
	if frozen:
		return
	if _hitstop > 0.0:
		_hitstop -= dt
		return
	_world(dt)
	_step_levels(dt)


## One world step. The jam's modules in the jam's order; each stream's module right after the jam one it sits on.
func _world(dt: float) -> void:
	run_time += dt
	fx.step(run_time)
	player.step(dt)
	build.step(dt)
	director.step(dt)
	enemies_host.step(dt)
	horde.step(dt)
	pickups.step(dt)
	shard_fx.step(dt)
	light.step(dt)
	juice.step(dt)
	_contact()
	_threats()
	scoring.step(dt)
	var m := int(run_time / 60.0)
	if m > _minute:
		_minute = m
		events.minute.emit(m)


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
		events.wick_healed.emit(player.hp, player.hp - _last_hp)
	_last_hp = player.hp


func _contact() -> void:
	if not player.hittable():
		return
	var src: String = enemies_host.contact()
	if src == "":
		src = horde.contact(player.body_centre(), player.BODY_RADIUS)
	if src != "":
		stat("wick_hurt_" + src)
		hurt_wick(src)


## Wick takes a hit from `source` (a foe kind, "hazard", "swarm"): a heart, the hit-stop, the shove, the combo.
func hurt_wick(source := "") -> void:
	if not player.hurt():
		return
	_hitstop = HIT_STOP
	view.shake = SHAKE_TIME
	enemies_host.shove(player_pos)
	fx.play("hurt", 0.0)
	scoring.break_combo(true)
	hurt.emit(player.hp)
	events.wick_hurt.emit(player.hp, source)
	if player.hp <= 0:
		_die()
		return
	wick.play("hurt")


## Kept for tests/luxel/arcade_check.gd and old callers.
func _hurt_wick() -> void:
	hurt_wick()


func _die() -> void:
	scoring.score += director.stage * STAGE_BONUS
	_set_phase(Phase.DEAD)
	wick.play("death")
	fx.stop_music()
	_dead_t = DEATH_HOLD
	stat("deaths")


func _step_levels(dt: float) -> void:
	if prog.pending <= 0:
		_levelup_t = -1.0
		return
	if _levelup_t < 0.0:
		_levelup_t = LEVELUP_DELAY
		events.level_up.emit(prog.level)
	_levelup_t -= dt
	if _levelup_t <= 0.0:
		_open_pick()


func _open_pick() -> void:
	_levelup_t = -1.0
	prog.take_level_up()
	cards = picker.offer()
	if cards.is_empty():
		_set_phase(Phase.PLAY)
		if prog.pending > 0:
			_levelup_t = LEVELUP_DELAY
		return
	_set_phase(Phase.PICK)
	wick.play("levelup")
	fx.level_up()
	stat("picks_opened")
	events.pick_opened.emit(cards)
	picks_ready.emit(cards)


func _set_phase(p: int) -> void:
	phase = p
	_update_frozen()


func _update_frozen() -> void:
	frozen = paused or not started or phase != Phase.PLAY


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


## Player hook: a dash began.
func on_dash(feet: Vector2, dir: Vector2) -> void:
	fx.play("dash_whoosh", 0.08)
	stat("dashes")
	events.dashed.emit(feet, dir)


## A kill (enemies_host for a brain; the horde for a swarm foe with `info`): the reward drops, the combo climbs,
## the score counts it at the multiplier. A brain's info comes from its metas (HORDE sets them on every special:
## lx_elite, lx_boss, lx_xp); enemies_host lists the dying brain in `remnants` just before it calls here.
func on_kill(id: String, at: Vector2, info := {}) -> void:
	if info.is_empty():
		info = {"id": id, "pos": at, "swarm": false, "elite": false, "boss": false, "xp": 0.0, "weapon": ""}
		var e = remnants.back() if not remnants.is_empty() else null
		if e != null and e.id == id and e.dead:
			info["elite"] = bool(e.get_meta("lx_elite", false))
			info["boss"] = bool(e.get_meta("lx_boss", false))
			info["xp"] = float(e.get_meta("lx_xp", 0.0))
			info["weapon"] = targets.last_weapon
	pickups.on_kill(id, at, info)
	scoring.on_kill(id, at)
	killed.emit(id, at)
	events.foe_killed.emit(info)
