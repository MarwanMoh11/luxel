extends Node2D
## The arcade's root inside its SubViewport (arcade_host.gd): the arena (world/arena.gd), the arcade run, its sound, HUD and cards, and the flow between them: START -> PLAY <-> PICK / CHEST / PAUSE ->
## OVER -> leave (a night's end always leaves: to play again, open the arcade again at the booth or on the title). Input comes from the host (handle_event) as words (arcade_input.gd): PLAY is handled here,
## every card's keys by its page (ui/page_*.gd) through the screens host. Owned by INTEGRATE (ARCADE_VS_SPEC.md 6).
## Pages call the public flow API below: start(), pause(), take(), skip_pick(), close_chest(), leave().

signal leave_requested()

enum Flow { START, PLAY, PICK, PAUSE, OVER, CHEST }

const DENSITY := 2.0 # art pixels per world pixel in the wide SubViewport
const ARENA := preload("res://luxel/arcade/world/arena.gd")
const RUN := preload("res://luxel/arcade/run/arcade_run.gd")
const FX := preload("res://luxel/arcade/arcade_fx.gd")
const CHIMES := preload("res://luxel/arcade/world/gem_chimes.gd")
const HUD := preload("res://luxel/arcade/arcade_hud.gd")
const SCREENS := preload("res://luxel/arcade/arcade_screens.gd")
const INPUT := preload("res://luxel/arcade/arcade_input.gd")
const META := preload("res://luxel/arcade/meta/arcade_meta.gd")
const SCORES := preload("res://luxel/arcade/meta/high_scores.gd")
const Modes := SCREENS.Mode
const PICK_GUARD := 0.35 # s a fresh pick ignores presses (no card taken by a dash or move key in flight)
const OVER_GUARD := 0.8 # s the results ignore AGAIN
const CHEST_GUARD := 0.5 # s a fresh chest ignores presses (the reveal can't be skipped by a key already in flight)

var flow: int = Flow.START
var run: RUN
var fx: FX
var hud: HUD
var screens: SCREENS
var quiet := false ## checks: no music or sound
var _guard := 0.0
var _leaving := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var island: Node2D = ARENA.new()
	add_child(island)
	fx = FX.new()
	fx.name = "ArcadeFx"
	add_child(fx)
	fx.muted = quiet
	fx.setup()
	var shard_audio: Node = CHIMES.new()
	shard_audio.name = "GemChimes"
	add_child(shard_audio)
	shard_audio.setup(fx)
	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 4
	if LxView.look: hud_layer.set_meta(LxPresent.NATIVE, true)
	add_child(hud_layer)
	hud = HUD.new()
	hud_layer.add_child(hud)
	var top_layer := CanvasLayer.new()
	top_layer.layer = 10
	if LxView.look: top_layer.set_meta(LxPresent.NATIVE, true)
	add_child(top_layer)
	screens = SCREENS.new()
	top_layer.add_child(screens)
	run = RUN.new()
	run.name = "ArcadeRun"
	add_child(run)
	run.setup(island, fx, shard_audio, hud)
	hud.setup(run)
	screens.setup(run, self)
	run.picks_ready.connect(_on_picks)
	run.chest_ready.connect(_on_chest)
	run.died.connect(_on_died)
	to_start()


## SubViewport layers have no root fill margin. Centre the cards on both axes.
func fit_layers() -> void:
	for layer: CanvasLayer in [hud.get_parent(), screens.get_parent()]:
		layer.scale = Vector2.ONE * DENSITY
		layer.offset = Vector2(LxView.pad(), LxView.pad_y()) * DENSITY
	run.view.camera.zoom = Vector2.ONE * DENSITY
	run.view.sync()


## The start card over the still arena.
func to_start() -> void:
	flow = Flow.START
	run.idle()
	fx.stop_music()
	screens.record = LxArcade.record()
	screens.open(Modes.START)


## A new night at once (START, AGAIN, RESTART, R), with META's loadout.
func start() -> void:
	flow = Flow.PLAY
	screens.open(Modes.NONE)
	hud.reset(int(LxArcade.record().get("best_score", 0)))
	run.set_paused(false)
	fx.set_paused(false)
	run.start_run(randi(), META.loadout())
	fx.play("ui_confirm", 0.0)
	LxArcade.note_run_started()


func pause(on: bool) -> void:
	if on and flow == Flow.PLAY:
		flow = Flow.PAUSE
		run.set_paused(true)
		fx.set_paused(true)
		screens.open(Modes.PAUSE)
		fx.play("ui_pause", 0.0)
	elif not on and flow == Flow.PAUSE:
		flow = Flow.PLAY
		run.set_paused(false)
		fx.set_paused(false)
		screens.open(Modes.NONE)


func _process(delta: float) -> void:
	_guard = maxf(_guard - delta, 0.0)


## True while a fresh card still ignores presses.
func guarded() -> bool:
	return _guard > 0.0


## Every input the host forwards; `mouse` is the pointer in arcade pixels (320x180).
func handle_event(event: InputEvent, mouse: Vector2) -> void:
	if flow == Flow.OVER and _guard <= 0.0 and _typed(event):
		return
	var k := INPUT.keyish(event)
	if k == "":
		if event is InputEventMouseMotion:
			screens.hover(mouse)
		return
	if flow == Flow.PLAY:
		if k == "back" or k == "pause":
			pause(true)
		elif k == "restart":
			start()
		elif k == "dash" or k == "accept":
			run.player.request_dash()
		return
	if _guard > 0.0 and (flow == Flow.PICK or flow == Flow.OVER or flow == Flow.CHEST):
		return
	screens.key(k, mouse)


## A letter typed on a real keyboard goes to the results' initials while they are being entered (a key the touch
## pills or a check sends carries no letter, so R there still plays again).
func _typed(event: InputEvent) -> bool:
	if not (event is InputEventKey):
		return false
	var e := event as InputEventKey
	if not e.pressed or e.echo or e.unicode == 0:
		return false
	var ch := String.chr(e.unicode).to_upper()
	if not SCORES.LETTERS.contains(ch):
		return false
	var p = screens.page()
	if p == null or not p.has_method("type_letter"):
		return false
	return bool(p.type_letter(ch))


## Where the open arcade was launched from ("title", "booth", "island"); "title" when it can't tell.
func origin() -> String:
	var h: Object = LxArcade.host if LxArcade.running() else null
	return str(h.get("from")) if h != null and h.get("from") != null else "title"


## Focus lost (the host tells): a running night pauses.
func focus_lost() -> void:
	pause(true)


## Takes card `i` of the pick on offer.
func take(i: int) -> void:
	if i < 0 or i >= run.cards.size():
		return
	fx.play("ui_confirm", 0.0)
	run.choose(i)
	_after_pick()


## The pick goes away without a card (BUILDS' SKIP).
func skip_pick() -> void:
	run.skip_pick()
	_after_pick()


func _after_pick() -> void:
	if run.phase == RUN.Phase.PICK:
		_on_picks(run.cards)
		return
	flow = Flow.PLAY
	screens.open(Modes.NONE)


func _on_picks(_cards: Array) -> void:
	flow = Flow.PICK
	_guard = PICK_GUARD
	screens.open(Modes.PICK)


func _on_chest(_items: Array) -> void:
	flow = Flow.CHEST
	_guard = CHEST_GUARD
	screens.open(Modes.CHEST)


## The chest card is done: back to the night.
func close_chest() -> void:
	run.close_chest()
	if run.phase == RUN.Phase.CHEST:
		return
	flow = Flow.PLAY
	screens.open(Modes.NONE)


func _on_died(summary: Dictionary) -> void:
	flow = Flow.OVER
	_guard = OVER_GUARD
	var new_best := LxArcade.submit(summary)
	summary["new_best"] = new_best
	var character := str((run.loadout as Dictionary).get("character", "wick"))
	summary["character"] = character
	summary["night"] = str((run.loadout as Dictionary).get("night", "night"))
	summary["bosses_n"] = META.boss_count(summary)
	summary["meta"] = META.end_run(summary)
	summary["origin"] = origin()
	summary["payout"] = LxArcadePayout.note_night(summary, summary["origin"])
	summary["hs"] = SCORES.submit(summary, character)
	screens.result = summary
	screens.record = LxArcade.record()
	screens.open(Modes.OVER)
	fx.play("hub_medal_gold" if new_best else "shard_tally", 0.0)


func leave() -> void:
	if _leaving:
		return
	_leaving = true
	fx.play("ui_back", 0.0)
	fx.stop_music()
	leave_requested.emit()


## True once leave() has been asked (the host is powering the picture off).
func leaving() -> bool:
	return _leaving
