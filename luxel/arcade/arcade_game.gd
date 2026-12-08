extends Node2D
## The arcade's root inside its SubViewport (arcade_host.gd): the jam's Last Light island (scenes/world/island.tscn),
## the arcade run, its sound, HUD and cards, and the flow between them: START -> PLAY <-> PICK / PAUSE -> OVER ->
## again or leave. Input comes from the host (handle_event): keys, the pad and the mouse, never the main game's.

signal leave_requested()

enum Flow { START, PLAY, PICK, PAUSE, OVER }

const ISLAND_SCENE := "res://scenes/world/island.tscn"
const RUN := preload("res://luxel/arcade/run/arcade_run.gd")
const FX := preload("res://luxel/arcade/arcade_fx.gd")
const SHARD_AUDIO := preload("res://scripts/game/fx/shard_audio.gd")
const HUD := preload("res://luxel/arcade/arcade_hud.gd")
const SCREENS := preload("res://luxel/arcade/arcade_screens.gd")
const Modes := SCREENS.Mode
const PICK_GUARD := 0.35 # s a fresh pick ignores presses (no card taken by a dash or move key in flight)
const OVER_GUARD := 0.8 # s the results ignore AGAIN

var flow: int = Flow.START
var run: RUN
var fx: FX
var hud: HUD
var screens: SCREENS
var quiet := false ## checks: no music or sound
var _guard := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var island: Island = (load(ISLAND_SCENE) as PackedScene).instantiate() as Island
	add_child(island)
	fx = FX.new()
	fx.name = "ArcadeFx"
	add_child(fx)
	fx.muted = quiet
	fx.setup()
	var shard_audio: Node = SHARD_AUDIO.new()
	shard_audio.name = "ShardAudio"
	add_child(shard_audio)
	shard_audio.setup(fx)
	for n in shard_audio.get_children(): # its chimes follow the game's sound volume, like every arcade sound
		if n is AudioStreamPlayer:
			(n as AudioStreamPlayer).bus = FX.BUS_SFX
			if quiet:
				(n as AudioStreamPlayer).volume_db = -80.0
	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 4
	add_child(hud_layer)
	hud = HUD.new()
	hud_layer.add_child(hud)
	var top_layer := CanvasLayer.new()
	top_layer.layer = 10
	add_child(top_layer)
	screens = SCREENS.new()
	top_layer.add_child(screens)
	run = RUN.new()
	run.name = "ArcadeRun"
	add_child(run)
	run.setup(island, fx, shard_audio, hud)
	hud.setup(run)
	screens.setup(run)
	run.picks_ready.connect(_on_picks)
	run.died.connect(_on_died)
	to_start()


## The start card over the still island.
func to_start() -> void:
	flow = Flow.START
	run.idle()
	fx.stop_music()
	screens.record = LxArcade.record()
	screens.open(Modes.START)


## A new night at once (START, AGAIN, RESTART, R).
func start() -> void:
	flow = Flow.PLAY
	screens.open(Modes.NONE)
	hud.reset(int(LxArcade.record().get("best_score", 0)))
	run.set_paused(false)
	fx.set_paused(false)
	run.start_run(randi())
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


## Every input the host forwards; `mouse` is the pointer in arcade pixels (320x180).
func handle_event(event: InputEvent, mouse: Vector2) -> void:
	var k := _keyish(event)
	if k == "":
		if event is InputEventMouseMotion:
			var h := screens.hit(mouse)
			if h >= 0 and h != screens.sel:
				screens.sel = h
				fx.play("ui_move", 0.0)
		return
	match flow:
		Flow.START:
			if k == "accept" or k == "dash":
				start()
			elif k == "back":
				_leave()
		Flow.PLAY:
			if k == "back" or k == "pause":
				pause(true)
			elif k == "restart":
				start()
			elif k == "dash" or k == "accept":
				run.player.request_dash()
		Flow.PICK:
			if _guard > 0.0:
				return
			if k.begins_with("num"):
				_take(int(k.substr(3)))
			elif k == "left" or k == "right":
				var n: int = run.cards.size()
				screens.sel = (screens.sel + (1 if k == "right" else -1) + n) % n
				fx.play("ui_move", 0.0)
			elif k == "accept":
				_take(screens.sel)
			elif k == "click":
				var h := screens.hit(mouse)
				if h >= 0:
					_take(h)
		Flow.PAUSE:
			if k == "back" or k == "pause":
				pause(false)
			elif k == "restart":
				start()
			elif k == "up" or k == "down":
				screens.sel = (screens.sel + (1 if k == "down" else -1) + 3) % 3
				fx.play("ui_move", 0.0)
			elif k == "accept" or (k == "click" and screens.hit(mouse) >= 0):
				var i := screens.sel if k == "accept" else screens.hit(mouse)
				fx.play("ui_confirm", 0.0)
				match i:
					0:
						pause(false)
					1:
						start()
					2:
						_leave()
		Flow.OVER:
			if _guard > 0.0:
				return
			if k == "accept" or k == "restart" or k == "dash":
				start()
			elif k == "back":
				_leave()


## Focus lost (the host tells): a running night pauses.
func focus_lost() -> void:
	pause(true)


func _take(i: int) -> void:
	if i < 0 or i >= run.cards.size():
		return
	fx.play("ui_confirm", 0.0)
	run.choose(i)
	if run.phase == RUN.Phase.PICK:
		_on_picks(run.cards)
		return
	flow = Flow.PLAY
	screens.open(Modes.NONE)


func _on_picks(_cards: Array) -> void:
	flow = Flow.PICK
	_guard = PICK_GUARD
	screens.open(Modes.PICK)


func _on_died(summary: Dictionary) -> void:
	flow = Flow.OVER
	_guard = OVER_GUARD
	var new_best := LxArcade.submit(summary)
	summary["new_best"] = new_best
	screens.result = summary
	screens.record = LxArcade.record()
	screens.open(Modes.OVER)
	fx.play("hub_medal_gold" if new_best else "shard_tally", 0.0)


func _leave() -> void:
	fx.play("ui_back", 0.0)
	fx.stop_music()
	leave_requested.emit()


## The press an event means here ("" = none): accept, back, pause, dash, restart, left/right/up/down, num1-3, click.
static func _keyish(event: InputEvent) -> String:
	if event is InputEventKey:
		var e := event as InputEventKey
		if not e.pressed or e.echo:
			return ""
		match e.keycode:
			KEY_ENTER, KEY_KP_ENTER:
				return "accept"
			KEY_SPACE, KEY_SHIFT:
				return "dash"
			KEY_ESCAPE:
				return "back"
			KEY_P:
				return "pause"
			KEY_R:
				return "restart"
			KEY_LEFT, KEY_A:
				return "left"
			KEY_RIGHT, KEY_D:
				return "right"
			KEY_UP, KEY_W:
				return "up"
			KEY_DOWN, KEY_S:
				return "down"
			KEY_1, KEY_KP_1:
				return "num0"
			KEY_2, KEY_KP_2:
				return "num1"
			KEY_3, KEY_KP_3:
				return "num2"
		return ""
	if event is InputEventJoypadButton:
		var j := event as InputEventJoypadButton
		if not j.pressed:
			return ""
		match j.button_index:
			JOY_BUTTON_A:
				return "accept"
			JOY_BUTTON_B:
				return "back"
			JOY_BUTTON_START:
				return "pause"
			JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_X:
				return "dash"
			JOY_BUTTON_Y:
				return "restart"
			JOY_BUTTON_DPAD_LEFT:
				return "left"
			JOY_BUTTON_DPAD_RIGHT:
				return "right"
			JOY_BUTTON_DPAD_UP:
				return "up"
			JOY_BUTTON_DPAD_DOWN:
				return "down"
		return ""
	if event is InputEventMouseButton:
		var m := event as InputEventMouseButton
		if m.pressed and m.button_index == MOUSE_BUTTON_LEFT:
			return "click"
	return ""
