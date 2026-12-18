class_name LxQuality
extends Node
## AUTO picture (PERF 2026-12-18, Marwan: "make it work on any device. At the end of the day, it's a pixel art game").
## The art reads the same at any canvas size; what a weak GPU pays for is the big canvas (LxPresent): every light,
## veil and overlay shader runs per canvas pixel, 16x the work at x4 than at x1. AUTO picks how big that canvas may be
## for this device and keeps it there:
##   - a starting cap from the device: x4 desktop, x2 web and phones, x1 (the classic pixel canvas) on a software
##     renderer (SwiftShader, llvmpipe, Microsoft Basic Render); never above what this device settled on before
##     (setting "auto_tier", remembered per device in its own settings file);
##   - while playing it watches real frame times: when more than SLOW_SHARE of the frames in a WINDOW_S window take
##     longer than a 60 Hz frame (SLOW_MS), the cap steps down one rung (x4 -> x2 -> x1; the wide look's 2x art needs
##     x2, so x2 is its floor) and the new cap is saved. A CPU-bound slowdown doesn't step down (a smaller canvas would
##     not help): the GPU's own timer says so on desktop GL; elsewhere (web) the frame's own CPU work filling the frame
##     does. A GPU with lots of room (GPU timer) steps back up, to x4 at most (x2 web and phones).
##   - integrated GPUs (Intel, AMD APUs) start at x2, so the first heavy room is never sluggish before AUTO steps.
## Off (FULL / BALANCED / PIXEL picked by hand, `hires=`/`mult=` on the command line, tests, captures, Movie Maker,
## `--fixed-fps`, headless; governable()): AUTO reads as FULL and LxPresent lays out exactly as before. Debug: `-- auto_log` prints every decision;
## `-- auto_sim_ms=N` adds N ms to every measured frame (a slow device, for checks; works headless with present_win).

const SETTING_TIER: String = "auto_tier"
const LADDER: Array[int] = [4, 2, 1]
const WINDOW_S: float = 2.5
const MIN_FRAMES: int = 60
const SLOW_MS: float = 24.0        # a frame this long missed a 60 Hz vsync
const SLOW_SHARE: float = 0.2
const SETTLE_S: float = 2.0        # after a layout change, a room load or a stall: wait before judging
const HITCH_MS: float = 250.0      # longer frames are loads or a hidden tab, never counted
const GPU_BUSY_MS: float = 11.0    # GPU timer: a slow window with the GPU under this is CPU-bound (no step down)
const GPU_ROOM_MS: float = 3.2     # GPU timer: under this for UP_S, the next rung up (4x the pixels) still fits
const UP_S: float = 8.0
const MAX_TICKS: int = 4
const SOFTWARE: Array[String] = ["swiftshader", "llvmpipe", "softpipe", "lavapipe", "basic render", "software", "mesa offscreen"]
## Integrated GPUs that share the laptop's memory: they start at x2 (no first seconds of slow frames before the first
## step down) and may still step up to x4 when the GPU timer shows room.
const INTEGRATED: Array[String] = ["intel", "radeon(tm) graphics", "radeon graphics", "vega", "adreno", "mali", "powervr"]
const CPU_SHARE: float = 0.7       # no GPU timer: a slow frame whose own CPU work fills this much of it is CPU-bound

## AUTO is the picture mode now (LxPresent.set_picture).
static var active: bool = false
## The canvas cap AUTO holds now (0 = none: AUTO off).
static var cap: int = 4
static var _inst: LxQuality = null
static var _sim_ms: float = -1.0
static var _log: int = -1

var _frames: PackedFloat32Array = PackedFloat32Array()
var _gpu: PackedFloat32Array = PackedFloat32Array()
var _win_t: float = 0.0
var _settle: float = SETTLE_S
var _room_t: float = 0.0
var _gpu_on: bool = false
var _cpu: PackedFloat32Array = PackedFloat32Array() # each frame's own CPU work: its first tick -> frame_pre_draw
var _frame_us: int = 0
var _gpu_seen: bool = false
var _last_key: String = ""


## LxPresent.set_picture("auto"): AUTO on (installs this node under LxPresent) or off.
static func set_active(v: bool) -> void:
	active = v and governable()
	if active:
		cap = start_cap()
		# A device that can't keep up runs a little slower instead of catching up with more ticks per frame (each tick
		# costs CPU too, so the catch-up itself makes the next frame later: a spiral). Godot's default is 8.
		Engine.max_physics_steps_per_frame = mini(Engine.max_physics_steps_per_frame, MAX_TICKS)
		var p: LxPresent = LxPresent.instance()
		if p != null and (_inst == null or not is_instance_valid(_inst)):
			var q := LxQuality.new()
			q.name = "LxQuality"
			q.process_mode = Node.PROCESS_MODE_ALWAYS
			_inst = q
			p.add_child(q)
		_say("AUTO on: start x%d (device x%d, saved x%d, adapter '%s')" % [cap, device_cap(), saved_cap(), _adapter()])


## Whether AUTO may steer this run. Never in tests, captures, Movie Maker, `--fixed-fps` or headless runs (they must
## lay out exactly as FULL did), nor with `-- auto=0`; `-- auto_sim_ms=N` lets a check drive it anyway.
static func governable() -> bool:
	var user: PackedStringArray = OS.get_cmdline_user_args()
	if user.has("auto=0"):
		return false
	for a: String in user:
		if a.begins_with("auto_sim_ms="):
			return true
	if DisplayServer.get_name() == "headless" or LxUiRoot.harness_window() or OS.get_cmdline_args().has("--fixed-fps"):
		return false
	return true


## The cap AUTO asks of LxPresent now (0 = AUTO off).
static func cap_now() -> int:
	return cap if active else 0


## The canvas cap this kind of device starts at, before any measuring.
static func device_cap() -> int:
	var top: int = device_top()
	var a: String = _adapter().to_lower()
	for s: String in INTEGRATED:
		if a.contains(s):
			return mini(top, 2)
	return top


## The most AUTO ever asks for here (it steps back up to this when the GPU timer shows room).
static func device_top() -> int:
	var a: String = _adapter().to_lower()
	for s: String in SOFTWARE:
		if a.contains(s):
			return 1
	if OS.has_feature("web") or OS.has_feature("mobile"):
		return 2
	return 4


## What this device settled on before (0 = never measured).
static func saved_cap() -> int:
	if Lx.save == null or not (Lx.save.get("settings") is Dictionary):
		return 0
	var v: Variant = (Lx.save.settings as Dictionary).get(SETTING_TIER, 0)
	return int(v) if (v is int or v is float) else 0


static func start_cap() -> int:
	var c: int = device_cap()
	var s: int = saved_cap()
	if s > 0:
		c = mini(c, s)
	return _rung(c)


## The ladder rung at or under `c`.
static func _rung(c: int) -> int:
	for r: int in LADDER:
		if r <= c:
			return r
	return 1


static func _adapter() -> String:
	if DisplayServer.get_name() == "headless":
		return ""
	var a: String = RenderingServer.get_video_adapter_name()
	if OS.has_feature("web") and (a.is_empty() or a.to_lower().contains("webkit")):
		var js: Variant = JavaScriptBridge.eval("(function(){try{var g=document.createElement('canvas').getContext('webgl2');var e=g&&g.getExtension('WEBGL_debug_renderer_info');return e?String(g.getParameter(e.UNMASKED_RENDERER_WEBGL)):'';}catch(x){return '';}})()", true)
		if js is String and not (js as String).is_empty():
			a = js as String
	return a


static func _say(msg: String) -> void:
	if _log < 0:
		_log = 1 if OS.get_cmdline_user_args().has("auto_log") else 0
	if _log == 1:
		print("LxQuality: " + msg)


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("auto_sim_ms="):
			_sim_ms = a.substr(12).to_float()
	var vp: RID = get_viewport().get_viewport_rid()
	if DisplayServer.get_name() != "headless":
		RenderingServer.viewport_set_measure_render_time(vp, true)
		_gpu_on = true
	if Lx.events != null and not Lx.events.region_entered.is_connected(_on_region):
		Lx.events.region_entered.connect(_on_region)
	get_tree().physics_frame.connect(_frame_begins)
	get_tree().process_frame.connect(_frame_begins)
	RenderingServer.frame_pre_draw.connect(_frame_drawn)


## The frame's first tick (physics, else process) starts its CPU work; frame_pre_draw ends the game's part of it (the
## scripts and the simulation; not the swap, which waits for vsync, so a GPU-bound frame never reads as CPU work).
func _frame_begins() -> void:
	if _frame_us == 0:
		_frame_us = Time.get_ticks_usec()


func _frame_drawn() -> void:
	if _frame_us > 0 and active and _settle <= 0.0:
		_cpu.append(float(Time.get_ticks_usec() - _frame_us) / 1000.0)
	_frame_us = 0


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_frame_drawn):
		RenderingServer.frame_pre_draw.disconnect(_frame_drawn)
	if _inst == self:
		_inst = null


func _on_region(_i: int, _r: String) -> void:
	_reset(SETTLE_S)


func _reset(settle: float) -> void:
	_frames.clear()
	_gpu.clear()
	_cpu.clear()
	_win_t = 0.0
	_settle = maxf(_settle, settle)


func _process(delta: float) -> void:
	if not active:
		return
	var key: String = "%s|%s|%d" % [str(LxPresent.canvas), str(LxView.size()), LxPresent.scale]
	if key != _last_key: # a layout change (window, look, our own step): its first frames are no measure
		_last_key = key
		_reset(SETTLE_S)
	var ms: float = delta * 1000.0 + maxf(0.0, _sim_ms)
	if not _counts(ms):
		_settle = maxf(_settle, 0.5)
		return
	if _settle > 0.0:
		_settle -= delta
		return
	_frames.append(ms)
	if _gpu_on:
		var g: float = RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
		if g > 0.0:
			_gpu_seen = true
			_gpu.append(g)
	_win_t += delta
	if _win_t < WINDOW_S or _frames.size() < MIN_FRAMES:
		return
	_judge()
	_frames.clear()
	_gpu.clear()
	_cpu.clear()
	_win_t = 0.0


## Whether this frame says anything about the device: playing, focused, no cutscene canvas, no load or hidden tab.
func _counts(ms: float) -> bool:
	if ms > HITCH_MS or LxCinematic.on() or not (Lx.root is LxMain) or (Lx.root as LxMain).flow != LxMain.Flow.PLAY:
		return false
	if _sim_ms < 0.0 and DisplayServer.get_name() != "headless" and not get_window().has_focus():
		return false
	return true


func _judge() -> void:
	var slow: int = 0
	var budget: float = SLOW_MS
	if Engine.max_fps > 0 and Engine.max_fps < 60: # FRAME CAP 30 etc.: their own frames are long on purpose
		budget = 1400.0 / float(Engine.max_fps)
	for f: float in _frames:
		if f > budget:
			slow += 1
	var share: float = float(slow) / float(_frames.size())
	var g75: float = _pct(_gpu, 0.75)
	var g90: float = _pct(_gpu, 0.9)
	var c75: float = _pct(_cpu, 0.75)
	var f50: float = _pct(_frames, 0.5)
	_say("window %d frames, %.0f%% slow, frame p50 %.2f, cpu p75 %.2f, gpu p75 %.2f p90 %.2f ms, cap x%d" % [
		_frames.size(), share * 100.0, f50, c75, g75, g90, cap])
	if share > SLOW_SHARE:
		_room_t = 0.0
		if _gpu_seen and g75 > 0.0 and g75 < GPU_BUSY_MS:
			_say("slow but the GPU is idle (%.2f ms): CPU-bound, the canvas stays x%d" % [g75, cap])
			return
		if not _gpu_seen and _sim_ms < 0.0 and _cpu.size() >= MIN_FRAMES / 2 and c75 > CPU_SHARE * f50:
			_say("slow and the frame's own CPU work fills it (%.2f of %.2f ms): CPU-bound, the canvas stays x%d" % [c75, f50, cap])
			return
		_step(-1)
		return
	if _gpu_seen and g90 > 0.0 and g90 < GPU_ROOM_MS and share < 0.02:
		_room_t += _win_t
		if _room_t >= UP_S:
			_room_t = 0.0
			_step(1)
	else:
		_room_t = 0.0


## One rung down (-1) or up (+1); the floor is x2 in the wide look (its 2x art), the top this device's start cap.
func _step(dir: int) -> void:
	var i: int = LADDER.find(cap)
	if i < 0:
		i = LADDER.find(_rung(cap))
	var floor_cap: int = 2 if LxView.look else 1
	var top: int = device_top()
	var ni: int = clampi(i - dir, 0, LADDER.size() - 1)
	var nc: int = LADDER[ni]
	if nc < floor_cap or nc > top or nc == cap:
		_say("no rung %s from x%d (floor x%d, top x%d)" % ["down" if dir < 0 else "up", cap, floor_cap, top])
		return
	_say("x%d -> x%d" % [cap, nc])
	cap = nc
	if Lx.save != null and Lx.save.get("settings") is Dictionary:
		(Lx.save.settings as Dictionary)[SETTING_TIER] = cap
		Lx.save.save_settings()
	LxPresent.relayout()
	_reset(SETTLE_S)


static func _pct(a: PackedFloat32Array, q: float) -> float:
	if a.is_empty():
		return 0.0
	var s: PackedFloat32Array = a.duplicate()
	s.sort()
	return s[clampi(int(float(s.size()) * q), 0, s.size() - 1)]
