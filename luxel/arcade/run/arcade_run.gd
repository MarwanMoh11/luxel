extends "res://luxel/arcade/run/arcade_run_api.gd"
## One Arcade night: idle behind the start card, play, a card pick or a chest, then death or the dawn. The world
## steps in fixed 1/60 s ticks in a set order; Wick's hurts and death, the dawn, level-ups becoming picks, the score
## bonuses and the results summary live here. Checks drive `_step` directly.

signal picks_ready(cards: Array)
signal chest_ready(items: Array)
signal died(summary: Dictionary)
signal hurt(hp: int)
signal popped(text: String, pos: Vector2, colour: String) ## a score pop-up, raised by other parts
signal killed(id: String, pos: Vector2)

enum Phase { IDLE, PLAY, PICK, DEAD, CHEST }

const EVENTS := preload("res://luxel/arcade/run/arcade_events.gd")
const SCORE := preload("res://luxel/arcade/run/arcade_score.gd")
const WICK := preload("res://luxel/arcade/world/arcade_wick.gd")
const SIP := preload("res://luxel/arcade/world/gem_fx.gd")
const VIEW := preload("res://luxel/arcade/run/arcade_view.gd")
const PROG := preload("res://luxel/arcade/run/arcade_progression.gd")
const PLAYER := preload("res://luxel/arcade/run/arcade_player.gd")
const FOES := preload("res://luxel/arcade/foes/foe_host.gd")
const DIRECTOR := preload("res://luxel/arcade/run/arcade_director.gd")
const LIGHT := preload("res://luxel/arcade/run/arcade_light.gd")
const TARGETS := preload("res://luxel/arcade/run/horde/arcade_targets.gd")
const HORDE := preload("res://luxel/arcade/run/horde/arcade_horde.gd")
const BUILD := preload("res://luxel/arcade/run/kit/arcade_build.gd")
const PICKER := preload("res://luxel/arcade/run/kit/arcade_picks.gd")
const PICKUPS := preload("res://luxel/arcade/run/pickups/arcade_pickups.gd")
const JUICE := preload("res://luxel/arcade/run/juice/arcade_juice.gd")
const LAMPS := preload("res://luxel/arcade/world/arena_lamps.gd")

const TICK := 1.0 / 60.0
const MAX_TICKS := 6 ## per frame; a longer frame drops the rest
const LEVEL_UP_WAIT := 0.25 ## s the world runs on (Wick untouchable) before a pick opens
const HIT_STOP := 0.07
const HURT_SHAKE := 0.25
const DEATH_HOLD := 1.4 ## s from the end of the night to the results
const STAGE_POINTS := 1000
const DAWN_POINTS := 5000
const SHOVE_R := 36.0
const SHOVE_SPEED := 150.0

var phase: int = Phase.IDLE
var cards: Array[String] = []
var chest_items: Array = []
var picks := 0
var won := false
var seed_val := 0

var _ready_done := false
var _wait := -1.0 ## s left before a pick opens; < 0 when none counts down
var _stop := 0.0 ## hit-stop left
var _hold := 0.0 ## death hold left
var _ended := false
var _last_hp := 0
var _minute := 0
var _spare := 0.0 ## frame time not yet stepped


func setup(arena: Node2D, sounds: Node, chimes: Node, overlay: Node2D) -> void:
	island = arena
	fx = sounds
	shard_audio = chimes
	hud = overlay
	events = EVENTS.new()
	scoring = _made(SCORE)
	wick = _made(WICK, [])
	shard_fx = _made(SIP, [])
	view = _made(VIEW)
	prog = _made(PROG)
	player = _made(PLAYER)
	enemies_host = _made(FOES)
	director = _made(DIRECTOR, [self, PackedStringArray()])
	light = _made(LIGHT)
	view.build() # layers and camera before any part adds a layer
	enemies_host.prepare()
	for shared: String in ["list", "remnants", "hazards"]: # the very same Arrays as the host's, never copies
		set("enemies" if shared == "list" else shared, enemies_host.get(shared))
	targets = _made(TARGETS)
	horde = _made(HORDE)
	build = _made(BUILD)
	picker = _made(PICKER)
	pickups = _made(PICKUPS)
	juice = _made(JUICE)
	lamps = _made(LAMPS, [self, arena])
	for part in [prog, player]:
		part.reset()
	view.step(0.0)
	view.sync()
	_ready_done = true


## A part of the night: made, then set up with `args` (null: with this run).
func _made(script: GDScript, args = null) -> Object:
	var part: Object = script.new()
	var with: Array = [self] if args == null else args
	if part.has_method("setup") and (not with.is_empty() or args != null):
		part.callv("setup", with)
	return part


## A whole new night from seed `s`, with META's `start_loadout`.
func start_run(s: int, start_loadout := {}) -> void:
	seed(s)
	seed_val = s
	loadout = start_loadout
	started = true
	set_paused(false)
	won = false
	run_time = 0.0
	stats = {}
	picks = 0
	cards = []
	chest_items = []
	_minute = 0
	_wait = -1.0
	_stop = 0.0
	_hold = 0.0
	_ended = false
	_spare = 0.0
	enemy_tempo = 1.0
	# Order matters: the build resets after the player (it pushes its stats into him).
	for part in [scoring, prog, director, enemies_host, shard_fx, shard_audio, light, view, player]:
		part.reset()
	bullets.resize(0)
	picker.reset(s)
	for part in [targets, horde]:
		part.reset()
	build.reset(start_loadout)
	for part in [pickups, juice, lamps, wick]:
		part.reset()
	_last_hp = int(player.hp)
	_beat("spawn")
	fx.start_music()
	_to_phase(Phase.PLAY)
	events.run_started.emit(s, start_loadout)


## No night: the arena still and empty behind the start card.
func idle() -> void:
	started = false
	for part in [enemies_host, light, view, player]:
		part.reset()
	bullets.resize(0)
	horde.clear()
	for part in [pickups, juice, lamps, wick]:
		part.reset()
	_to_phase(Phase.IDLE)


func set_paused(hold: bool) -> void:
	paused = hold
	_refresh_frozen()


func choose(i: int) -> void:
	if phase != Phase.PICK or i < 0 or i >= cards.size():
		return
	var id: String = cards[i]
	picker.take(id)
	picks += 1
	stat("picked_" + id)
	events.pick_taken.emit(id)
	cards = []
	if _more_waiting():
		_open_pick()
		return
	_beat("sell")
	_to_phase(Phase.PLAY)


func skip_pick() -> void:
	if phase != Phase.PICK:
		return
	cards = []
	if _more_waiting():
		_open_pick()
	else:
		_to_phase(Phase.PLAY)


func open_chest(items: Array) -> void:
	if not started or phase == Phase.DEAD:
		return
	chest_items = items
	_to_phase(Phase.CHEST)
	events.chest_opened.emit(items)
	chest_ready.emit(items)


func close_chest() -> void:
	if phase != Phase.CHEST:
		return
	chest_items = []
	_to_phase(Phase.PLAY)


func summary() -> Dictionary:
	var s := {"score": score, "time": run_time, "level": level, "kills": kills(), "combo": best_combo, "picks": picks,
		"stage": int(director.stage), "dashes": int(player.dashes), "won": won}
	for part in [horde, build, pickups, juice, lamps]:
		if part == null:
			continue
		var more: Dictionary = part.summary()
		for k: String in more:
			if not s.has(k):
				s[k] = more[k]
	return s


func kills() -> int:
	return int(enemies_host.kills) + (int(horde.kills) if horde != null else 0)


## The dawn: the night is won.
func end_night() -> void:
	if not started or phase == Phase.DEAD:
		return
	won = true
	score += int(director.stage) * STAGE_POINTS + DAWN_POINTS
	_finish("levelup")
	stat("dawns")


func multiplier() -> int:
	return scoring.multiplier()


func combo_window() -> float:
	return scoring.combo_window()


## The lantern's sips, drawn at the glass (shifted by -origin when given).
func paint_shards(canvas: CanvasItem, shift: Vector2) -> void:
	shard_fx.draw(canvas, lantern() - shift)


func dead() -> bool:
	return phase == Phase.DEAD


func levelup_pending() -> bool:
	return _wait >= 0.0 or phase == Phase.PICK


func hurt_wick(source := "") -> void:
	if not player.hurt():
		return
	_stop = HIT_STOP
	view.shake = maxf(float(view.shake), HURT_SHAKE)
	enemies_host.shove(player.feet, SHOVE_R, SHOVE_SPEED)
	fx.play("hurt", 0.0, 1.0)
	scoring.break_combo(true)
	hurt.emit(int(player.hp))
	events.wick_hurt.emit(int(player.hp), source)
	if int(player.hp) <= 0:
		_die()
	else:
		_beat("hurt")
	_last_hp = int(player.hp)


func on_dash(feet: Vector2, dir: Vector2) -> void:
	fx.play("dash_whoosh", 0.08)
	stat("dashes")
	events.dashed.emit(feet, dir)


func on_kill(kind: String, where: Vector2, info := {}) -> void:
	var data := info
	if data.is_empty():
		data = {"id": kind, "pos": where, "swarm": false, "elite": false, "boss": false, "xp": 1.0,
			"weapon": str(targets.last_weapon) if targets != null else ""}
		if not remnants.is_empty():
			var e = remnants[remnants.size() - 1]
			if e.id == kind and e.dead:
				data["elite"] = bool(e.get_meta("lx_elite", false))
				data["boss"] = bool(e.get_meta("lx_boss", false))
				data["xp"] = float(e.get_meta("lx_xp", 1.0))
	pickups.on_kill(kind, where, data)
	scoring.on_kill(kind, where)
	killed.emit(kind, where)
	events.foe_killed.emit(data)


func _process(delta: float) -> void:
	if not _ready_done:
		return
	_spare = minf(_spare + delta, TICK * MAX_TICKS)
	while _spare >= TICK:
		_spare -= TICK
		_step(TICK)
	view.sync()


## One fixed tick.
func _step(tick: float) -> void:
	anim_time += tick
	view.step(tick)
	if paused or not started:
		return
	_tick_wick(tick)
	if phase == Phase.DEAD:
		_tick_dead(tick)
		return
	if frozen:
		return
	if _stop > 0.0:
		_stop = maxf(_stop - tick, 0.0)
		return
	run_time += tick
	fx.step(run_time)
	for part in [player, build, director, enemies_host, horde, pickups, lamps, shard_fx, light, juice]:
		part.step(tick)
	_touch()
	_flag_offscreen()
	scoring.step(tick)
	var m := int(run_time / 60.0)
	if m > _minute:
		_minute = m
		events.minute.emit(m)
	_tick_level_ups(tick)


func _tick_wick(dt: float) -> void:
	wick.still = false
	wick.tier = light.glow_tier()
	wick.step(dt, Vector2.ZERO if frozen else player_vel)
	if wick.landed:
		view.puff(wick_feet())
	var hp := int(player.hp)
	if hp > _last_hp:
		light.heal()
		events.wick_healed.emit(hp, hp - _last_hp)
	_last_hp = hp


func _tick_dead(dt: float) -> void:
	if _hold > 0.0:
		_hold -= dt
		if _hold <= 0.0 and not _ended:
			_ended = true
			var s := summary()
			events.run_ended.emit(s)
			died.emit(s)
	enemies_host.step(dt * 0.25)
	horde.step(dt * 0.25)


func _tick_level_ups(dt: float) -> void:
	if not _more_waiting():
		_wait = -1.0
		return
	if _wait < 0.0:
		_wait = LEVEL_UP_WAIT
		events.level_up.emit(int(prog.level))
		return
	_wait -= dt
	if _wait <= 0.0:
		_open_pick()


## Turns one banked level into a pick (or straight back to play when nothing can be offered).
func _open_pick() -> void:
	_wait = -1.0
	prog.take_level_up()
	var offer: Array[String] = picker.offer()
	if offer.is_empty():
		_to_phase(Phase.PLAY)
		_wait = LEVEL_UP_WAIT if _more_waiting() else -1.0
		return
	cards = offer
	_to_phase(Phase.PICK)
	_beat("levelup")
	fx.level_up()
	stat("picks_opened")
	events.pick_opened.emit(cards)
	picks_ready.emit(cards)


func _touch() -> void:
	if player.hittable():
		var by: String = enemies_host.contact()
		if by.is_empty():
			by = horde.contact(player.body_centre(), player.BODY_RADIUS)
		if not by.is_empty():
			stat("wick_hurt_%s" % by)
			hurt_wick(by)


func _flag_offscreen() -> void:
	var flags: Array = view.warn
	flags.clear()
	var seen := view_rect()
	for foe in enemies:
		if seen.has_point(foe.pos):
			continue
		var kind := "owl" if bool(foe.get_meta("lx_wick_lock", false)) else (
			"magpie" if bool(foe.get_meta("lx_chest", false)) else "")
		if kind.is_empty():
			continue
		flags.append({"pos": foe.pos, "kind": kind})
		if hud != null:
			hud.warn(foe.pos, kind)


func _die() -> void:
	if phase == Phase.DEAD:
		return
	score += int(director.stage) * STAGE_POINTS
	_finish("death")
	stat("deaths")


func _finish(pose: String) -> void:
	_to_phase(Phase.DEAD)
	_beat(pose)
	fx.stop_music()
	_hold = DEATH_HOLD


func _to_phase(next: int) -> void:
	phase = next
	_refresh_frozen()


## Another banked level-up waits for its pick.
func _more_waiting() -> bool:
	return int(prog.pending) > 0


## A beat on Wick's sprite (spawn, hurt, levelup, sell, death).
func _beat(name: String) -> void:
	wick.play(name)


func _refresh_frozen() -> void:
	frozen = paused or not started or phase != Phase.PLAY
