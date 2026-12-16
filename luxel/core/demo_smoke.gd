class_name LxDemoSmoke
extends Node
## Release smoke test for the Bell Isle demo (SHIP-6). Lives in luxel/core so it ships inside the demo packs:
## run it against an exported pack before an upload, e.g.
##   Godot --headless --main-pack publish/web_demo/index.pck --fixed-fps 60 res://luxel/core/demo_smoke.tscn -- demo
##   Godot --headless --path . --fixed-fps 60 res://luxel/core/demo_smoke.tscn -- demo
## Boots the real game, starts a new demo game in the debug save slot, loads each of the 17 demo rooms and plays
## 2 s in each. Counts every engine error and script error through a Logger; prints
## `LUXEL DEMO SMOKE PASS rooms=17 script_errors=0 errors=0` (or FAIL with the reasons) and exits 0 / 1.

const MAIN_SCENE_PATH: String = "res://luxel/luxel.tscn"
## The rooms a demo player can reach (docs/fullgame/DEMO_PLAN.md). tests/luxel/demo_pack_check reads this list.
const ROOMS: PackedStringArray = ["overworld", "cliff_foundry", "manor_gardens", "manor_r1", "manor_r2", "manor_r3",
	"manor_r4", "manor_r5", "manor_r6", "manor_r7", "manor_r8", "manor_r9", "manor_r10a", "manor_r10b", "manor_r11",
	"belfry_forecourt", "bell_yard"]
const ISLAND: int = 1
const STEP_SECS: float = 2.0
const MAX_FRAMES_PER_ROOM: int = 900
const TEST_SLOT: int = 3
const ARCADE_SECS: float = 60.0


## Counts errors from every thread (Godot 4.5+ Logger).
class ErrorTally:
	extends Logger
	var mutex: Mutex = Mutex.new()
	var script_errors: int = 0
	var errors: int = 0
	var first: PackedStringArray = PackedStringArray()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool,
			error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		mutex.lock()
		if error_type == ERROR_TYPE_SCRIPT:
			script_errors += 1
		else:
			errors += 1
		if first.size() < 12:
			first.append("%s %s:%d %s %s" % [function, file, line, code, rationale])
		mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass


var _tally: ErrorTally = ErrorTally.new()
var _failures: PackedStringArray = PackedStringArray()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	OS.add_logger(_tally)
	call_deferred("_run")


func _fail(msg: String) -> void:
	_failures.append(msg)
	print("DEMO SMOKE: " + msg)


func _play(secs: float, max_frames: int = MAX_FRAMES_PER_ROOM) -> void:
	var t: float = 0.0
	var frames: int = 0
	while t < secs and frames < max_frames:
		await get_tree().process_frame
		t += get_process_delta_time()
		frames += 1


func _run() -> void:
	if not LxDemo.active():
		_fail("demo mode is off (export with the demo feature, or run with -- demo)")
	var main: Node = (load(MAIN_SCENE_PATH) as PackedScene).instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	Lx.save.setup(true) # debug saves only: never touch a tester's demo slots
	if Lx.debug != null:
		Lx.debug.set("god", true)
	main.call("start_new_game", TEST_SLOT, false)
	var loaded: int = 0
	for reg: String in ROOMS:
		var t0: int = Time.get_ticks_msec()
		var e0: int = _tally.errors + _tally.script_errors
		var ok: bool = bool(main.call("load_island_region", ISLAND, reg))
		if not ok or Lx.state.region_id != reg:
			_fail("%s: did not load (now in %s)" % [reg, Lx.state.region_id])
			continue
		await _play(STEP_SECS)
		if get_tree().paused:
			get_tree().paused = false
		loaded += 1
		var e1: int = _tally.errors + _tally.script_errors
		print("DEMO SMOKE room %s ok %d ms errors %d" % [reg, Time.get_ticks_msec() - t0, e1 - e0])
	Lx.save.delete_slot(TEST_SLOT)
	if OS.get_cmdline_user_args().has("arcade"):
		await _arcade_pass()
	OS.remove_logger(_tally)
	for line: String in _tally.first:
		print("DEMO SMOKE error: " + line)
	if _tally.script_errors > 0:
		_fail("%d script errors" % _tally.script_errors)
	if _tally.errors > 0:
		_fail("%d engine errors" % _tally.errors)
	var verdict: String = "PASS" if _failures.is_empty() and loaded == ROOMS.size() else "FAIL"
	print("LUXEL DEMO SMOKE %s rooms=%d script_errors=%d errors=%d" % [verdict, loaded, _tally.script_errors, _tally.errors])
	get_tree().quit(0 if verdict == "PASS" else 1)


## `-- arcade`: opens LUXEL ARCADE from this build and plays a night (cards taken as they come) for ARCADE_SECS,
## so a pack missing anything the arcade loads fails here. Its record goes to debug_arcade.cfg (debug saves).
func _arcade_pass() -> void:
	if not LxArcade.offered():
		_fail("arcade: not offered in this build")
		return
	var e0: int = _tally.errors + _tally.script_errors
	LxArcade.launch("title")
	await _play(0.5)
	if not LxArcade.running():
		_fail("arcade: did not open")
		return
	var game: Node = LxArcade.host.get("game")
	game.call("start")
	var t: float = 0.0
	var picks: int = 0
	while t < ARCADE_SECS and LxArcade.running():
		await get_tree().process_frame
		t += get_process_delta_time()
		var flow: int = int(game.get("flow"))
		if flow == 2: # Flow.PICK
			game.call("take", 0)
			picks += 1
		elif flow == 5: # Flow.CHEST
			game.call("close_chest")
		elif flow == 4: # Flow.OVER
			break
	var e1: int = _tally.errors + _tally.script_errors
	print("DEMO SMOKE arcade ok %.0f s picks %d errors %d" % [t, picks, e1 - e0])
	if picks == 0:
		_fail("arcade: no level-up in %.0f s" % t)
