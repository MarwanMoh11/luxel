class_name LxSkyWin
extends Node
## FINALE3 ENDING: the win (Marwan, Dec 17: "when your beam wins there should be a big explosion and a cool animation
## for the Keeper, where he disintegrates and everything just goes white completely. Then, suddenly, out of that
## whiteness, you see his cloak floating down slowly, and you see him. He makes his weird, creepy noises, with blue
## eyes in the far distance, running away, escaping. The cloak falls, falls, falls, and then you get it in the end.")
##
## Started by sky_clash.gd the moment the light reaches the top (one call line). LxSkyFinale's stage stays "win" (the
## round 2 checks read it) while this node plays the beat itself (letterboxed, LxCinematic):
##   0.00  FLOOD    the green beam floods his open mouth; a burst of flame shards round a ragged hot core grows
##                  (BEAM2, beam_clash.gd; an impact frame on the final push)
##   1.40  BOOM     the explosion (an impact frame); the white swells out of his mouth with a dithered rim until the
##                  whole screen is white. He does NOT disintegrate (Marwan, Dec 18: overrides the Dec 17 speck beat)
##   3.00  WHITE    everything is white (bars too); a high ring; the arena is reset under it
##   4.60  REVEAL   the white thins to the sky: his empty cloak hangs where he was and starts to float down; beside
##                  it a dark wisp gathers in the dust and opens two blue eyes
##   6.00  FLEE     the eyes run for the far clouds on spindly legs, chittering; stop once, look back, giggle; gone
##                  at ~11.7 s with a far-off cry. The cloak sways down past Wick, falling, falling
##  12.90  RELEASE  LxPipFusion.release (Pip's cost) while the cloak keeps falling below; then LxEpilogue starts at its
##                  descent (the cloak falls with Wick to the plaza, where he takes it)
## Pauses with the pause menu (LxFinalePause). Hold Space / E / Enter to skip after the first viewing.

const Draw := preload("res://luxel/finale/sky/sky_win_draw.gd")
const Audio := preload("res://luxel/finale/sky/sky_win_audio.gd")
const Flow := preload("res://luxel/finale/sky/sky_flow.gd")
const Maw := preload("res://luxel/finale/sky/sky_maw.gd")

const T_BOOM: float = 1.40
const T_WHITE: float = 3.00       # fully white (his specks fly in the open first)
const T_REVEAL: float = 4.60      # the white starts to thin
const REVEAL_S: float = 2.20
const T_EYES: float = 5.20        # the eyes open in the dust
const T_RUN: float = 6.00
const T_LOOK: float = 8.80        # he stops, looks back, giggles
const T_GONE: float = 11.70       # into the far clouds
const T_RELEASE: float = 12.90
const PIN_T: float = 1.8          # LxSkyFinale.t is held here so round 2's burst code (sky_scenes) stays inert (Asks)
const SKIP_HOLD_S: float = 0.60

static var _inst: LxSkyWin = null
static var _seen: bool = false

var t: float = 0.0
var f: LxSkyFinale = null
var mouth: Vector2 = Vector2.ZERO        # world: his open mouth (where the beam went in)
var cloak_top: Vector2 = Vector2.ZERO    # world: the empty hood's tip
var cloak_v: float = 0.0
var eyes: Vector2 = Vector2.ZERO         # world
var eye_scale: float = 1.0
var specks: Array[Dictionary] = []      # his body, pixel by pixel
var rings: Array[Dictionary] = []
var wisps: Array[Dictionary] = []
var released: bool = false
var skip_hold: float = 0.0
var _fired: Dictionary = {}
var _done: bool = false
var _world: Node2D = null
var _screen: Node2D = null
var _screen_layer: CanvasLayer = null
var audio: Node = null


## Called by sky_clash.gd when the light wins (replaces round 2's _go("win")).
static func begin(fin: LxSkyFinale) -> LxSkyWin:
	if _inst != null and is_instance_valid(_inst):
		_inst.queue_free()
	var n := LxSkyWin.new()
	n.name = "LxSkyWin"
	n.f = fin
	_inst = n
	fin.add_child(n)
	return n


static func running() -> bool:
	return _inst != null and is_instance_valid(_inst) and not _inst._done


static func current() -> LxSkyWin:
	return _inst if running() else null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	f.stage = "win"
	f.t = PIN_T
	f.sd = {"boom": true} # round 2's sky_scenes.tick_burst: no second boom, no motes, no shakes
	f.stage_log.append("win")
	LxPlaytestLog.note("fin_sky_win", {"t": snappedf(f.total_t, 0.1), "by": "sky_win"})
	Flow.clear_adds(f)
	var k: LxSkyKeeper = f.keeper
	mouth = Maw.clash_face(f.floor_rect) if f.clash == null else f.clash.maw
	if k != null:
		k.hold(true)
		k.beaten = true
		k.hazards.clear()
		k.visible = false # the clash draws him as his mouth (sky_maw); this beat draws that mouth, then his specks
	f.kit.set_beam_clash_mode(true, mouth) # the beam pours into the mouth until the boom
	var w: LxWick = f.wick()
	if w != null:
		w.release_fire()
		w.mercy_t = maxf(w.mercy_t, 30.0)
		w.set_meta(&"lx_calm_until", Time.get_ticks_msec() + 30000)
	if not LxCinematic.on():
		LxCinematic.begin(self, Vector2.UP, 0.3, true)
	if Lx.camera != null and is_instance_valid(Lx.camera):
		Lx.camera.set_cinematic_focus(mouth.lerp(f.clash.wick_at if f.clash != null else mouth, 0.35), 0.5)
	_world = Node2D.new()
	_world.name = "SkyWinWorld"
	_world.z_index = 200
	_world.z_as_relative = false
	_world.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_world.draw.connect(func() -> void: Draw.draw_world(self, _world))
	f.region.add_child(_world)
	_screen_layer = CanvasLayer.new()
	_screen_layer.layer = 12 # above the letterbox (10): "everything just goes white completely"
	add_child(_screen_layer)
	_screen = Node2D.new()
	_screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_screen.draw.connect(func() -> void: Draw.draw_screen(self, _screen))
	_screen_layer.add_child(_screen)
	audio = Audio.new()
	add_child(audio)
	audio.call("play", "win_flood", -4.0)
	# BEAM2 (Marwan, Dec 18): he does NOT come apart; the white swallows him (beam_clash.gd draws FLOOD and BOOM)
	cloak_top = mouth + Vector2(0.0, -40.0)
	eyes = mouth + Vector2(44.0, 6.0) # in the dust beside the cloak, never on it


func _exit_tree() -> void:
	if is_instance_valid(_world):
		_world.queue_free()
	if _inst == self:
		_inst = null


func _physics_process(dt: float) -> void:
	if _done or f == null or not is_instance_valid(f):
		return
	if f.stage == "win":
		f.t = PIN_T
	var paused: bool = LxFinalePause.on()
	audio.call("set_paused", paused)
	if paused:
		return
	t += dt
	_tick_skip(dt)
	if t < T_BOOM and f.kit != null:
		f.kit.set("_clash_mash_bonus", 0.65) # keeps the clash beam (BEAM's drawing) pouring into the mouth
	_beats()
	Draw.step(self, dt)
	var w: LxWick = f.wick()
	if w != null and not released:
		w.velocity = Vector2.ZERO
		w.facing = Vector2.UP
		Flow.keep_in_band(w)
	if t >= T_REVEAL:
		# the cloak: an empty thing, floating down slowly, swaying like a leaf (a little faster once past Wick)
		cloak_v = move_toward(cloak_v, 12.0 if t < T_RELEASE else 16.0, dt * 2.0)
		cloak_top.y += cloak_v * dt
		cloak_top.x = mouth.x + sin((t - T_REVEAL) * 0.9) * 10.0
	if t >= T_RUN and t < T_GONE:
		var u: float = clampf((t - T_RUN) / (T_GONE - T_RUN), 0.0, 1.0)
		var stop: bool = t >= T_LOOK and t < T_LOOK + 1.3
		if not stop:
			eyes += Vector2(34.0, -7.0) * dt * (1.0 - 0.5 * u) # running for the far clouds
		eye_scale = lerpf(1.0, 0.35, u)
	if released and LxEpilogue.running():
		_finish()
	_world.queue_redraw()
	_screen.queue_redraw()
	LxView.centre_layer(_screen_layer)


func _beats() -> void:
	if _at("boom", T_BOOM):
		f.kit.set_beam_clash_mode(false)
		f.music.silence(0.4)
		audio.call("play", "win_boom", 0.0)
		audio.call("play", "win_crumble", -3.0)
		_shake(0.45)
		if Lx.input != null:
			Lx.input.rumble(0.8, 1.0, 0.6)
	if _at("white", T_WHITE):
		audio.call("play", "win_white", -6.0)
		if Lx.camera != null and is_instance_valid(Lx.camera):
			Lx.camera.set_cinematic_focus(mouth + Vector2(0.0, 26.0), 0.0) # under the white: the wide shot
		LxCinematic.zoom(1.0, 0.0)
	if _at("reveal", T_REVEAL):
		f.music.play("afterimage", 0.6)
	if _at("eyes", T_EYES):
		audio.call("play", "keeper_flee_whisper", -8.0)
	if _at("run", T_RUN):
		audio.call("play", "keeper_flee_skitter", -7.0)
	for i: int in 5: # the skitter as he runs, further each time
		if _at("sk%d" % i, T_RUN + 0.55 + float(i) * 0.5 + (1.3 if T_RUN + 0.55 + float(i) * 0.5 >= T_LOOK else 0.0)):
			audio.call("play", "keeper_flee_skitter", -8.0 - float(i) * 2.0, 0.92 + 0.05 * float(i % 3))
	if _at("look", T_LOOK + 0.2):
		audio.call("play", "keeper_flee_giggle", -7.0)
	if _at("cry", T_GONE - 0.5):
		audio.call("play", "keeper_flee_cry", -9.0)
	if _at("follow", T_GONE):
		if Lx.camera != null and is_instance_valid(Lx.camera): # the camera goes down with the cloak
			Lx.camera.set_cinematic_focus(Vector2(mouth.x, cloak_top.y + 40.0), 1.4)
	if _at("release", T_RELEASE):
		_release()


func _release() -> void:
	if released:
		return
	released = true
	_seen = true
	LxEpilogue.from_white = true # its afterimage was this beat: it starts at the descent
	f._go("release")


func _tick_skip(dt: float) -> void:
	if not (_seen or LxEpilogue.can_skip()) or released:
		skip_hold = 0.0
		return
	var held: bool = Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_E)
	skip_hold = skip_hold + dt if held else maxf(0.0, skip_hold - dt * 2.5)
	if skip_hold >= SKIP_HOLD_S:
		skip_hold = 0.0
		if t < T_BOOM:
			_beats_to(T_BOOM)
		t = maxf(t, T_RELEASE)
		_release()


func _beats_to(at: float) -> void:
	t = at
	_beats()


func _finish() -> void:
	if _done:
		return
	_done = true
	queue_free()


func _at(key: String, at: float) -> bool:
	if _fired.has(key) or t < at:
		return false
	_fired[key] = true
	return true


func _shake(v: float) -> void:
	if Lx.events != null:
		Lx.events.shake_requested.emit(v * (0.4 if LxHudFx.flash_reduced() else 1.0))
