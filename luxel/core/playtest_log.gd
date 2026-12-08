class_name LxPlaytestLog
extends Node
## Demo-only local play log for the stranger test (docs/fullgame/compete/work/WP1.md; SHIP-1, ONB-1, NAV-11, MNR-2,
## BOSS-2/11/12, FEEL-15). Created by LxDemo in demo mode; nothing leaves the machine (the FEEDBACK button sends a
## short summary only when the tester presses it, LxDemoFeedback).
## One JSON object per line in user://luxel1/demo_playlog.jsonl (debug runs: demo_playlog_debug.jsonl), capped at
## MAX_BYTES (the oldest half is dropped). Every line: t (unix s), sid (session), slot, pt (play time s), room, ev.
## Events: session, run, room_enter, room_exit (secs, deaths, hits, pip looks/acts, moves, frame ms p50/p95/max),
## hit (src, amt, told), death (src, boss), milestone, pip_look, pip_act, pip_step (key, acted before it was done),
## caught, boss_engage / boss_down / boss_left (keeper_* for the Curfew Keeper), sealed_bump, pause, settings,
## feedback, end_card, hb (every HEARTBEAT_S: the last one marks where a tester quit or crashed), quit.
## Per-room totals and the first-time milestones live in the save (Lx.vars scope "demo"), so the feedback summary
## covers the whole save, not one sitting.

const PATH: String = "user://luxel1/demo_playlog.jsonl"
const PATH_DEBUG: String = "user://luxel1/demo_playlog_debug.jsonl"
const SUMMARY_PATH: String = "user://luxel1/demo_summary.txt"
const MAX_BYTES: int = 256 * 1024
const HEARTBEAT_S: float = 30.0
const POLL_S: float = 0.25
const TOLD_MS: int = 3000            # a hit counts as told when its source showed a tell this recently
const FRAME_CAP: int = 36000         # frame samples kept per room visit (10 min at 60 fps); max keeps counting
const SCOPE: String = "demo"         # Lx.vars scope in the save
const MILESTONES: Array[String] = [
	"lantern", "first_shot", "first_kill", "first_told_hit", "first_open", "first_dash", "first_throw", "first_zip",
	"pip_joined", "first_beacon", "first_death",
]
const NO_TELL_SOURCES: Array[String] = ["void", "hazard", "fall", "water", "lantern_lost", "stolen"]

static var current: LxPlaytestLog = null
static var path_override: String = ""   # tests

var path: String = PATH
var session_id: String = ""
var lines_written: int = 0
var _bytes: int = -1
var _room: String = ""
var _room_pt: float = 0.0
var _visit: Dictionary = {}
var _frames: PackedFloat32Array = PackedFloat32Array()
var _frame_max: float = 0.0
var _poll: float = 0.0
var _hb: float = 0.0
var _flow: int = -1
var _slot: String = ""
var _last_src: String = ""
var _tell_ms: Dictionary = {}       # enemy kind -> last tell (ms)
var _engaged: Dictionary = {}       # boss instance id -> {id, kind, pt, obj}
var _pip_key: String = ""
var _pip_looked: bool = false
var _pip_shows: int = -1
var _pip_acted: bool = false
var _pip_pt: float = 0.0
var _setbacks: int = -1
var _bolts: int = 0
var _dashing: bool = false
var _zipping: bool = false
var _settings_snap: Dictionary = {}


static func note(ev: String, data: Dictionary = {}) -> void:
	if current != null and is_instance_valid(current):
		current.log_event(ev, data)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	current = self
	var dbg: bool = Lx.debug != null and Lx.debug.has_method("is_debug_run") and bool(Lx.debug.call("is_debug_run"))
	path = path_override if not path_override.is_empty() else (PATH_DEBUG if dbg else PATH)
	session_id = "%d-%04d" % [int(Time.get_unix_time_from_system()), randi() % 10000]
	log_event("session", {
		"build": LxDemoFeedback.version(), "os": OS.get_name(), "gpu": RenderingServer.get_video_adapter_name(),
		"screen": _v2i(DisplayServer.screen_get_size()) if DisplayServer.get_name() != "headless" else [0, 0],
		"web": OS.has_feature("web"), "mobile": OS.has_feature("mobile"), "lang": OS.get_locale_language(),
		"saves_persist": OS.is_userfs_persistent(),
	})
	var ev: LxEventBus = Lx.events
	if ev == null:
		return
	ev.region_entered.connect(_on_region_entered)
	ev.player_damaged.connect(_on_damaged)
	ev.player_died.connect(_on_died)
	ev.enemy_hit.connect(_on_enemy_hit)
	ev.enemy_killed.connect(func(_e: Object, _k: String, _p: Vector2, _o: bool) -> void: milestone("first_kill"))
	ev.enemy_attack_started.connect(func(_e: Object, k: String, _p: Vector2) -> void: _tell_ms[k] = Time.get_ticks_msec())
	ev.beacon_lit.connect(_on_beacon)
	ev.lantern_picked_up.connect(func(_id: String, _p: Vector2) -> void: milestone("lantern"))
	ev.lantern_thrown.connect(_on_thrown)
	ev.pause_toggled.connect(_on_pause)


func _exit_tree() -> void:
	if current == self:
		current = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_close_room()
		log_event("quit", {"why": "window_close"})
		write_summary_file()


# ---------------------------------------------------------------------------------------------- writing

func log_event(ev: String, data: Dictionary = {}) -> void:
	var line: Dictionary = {
		"t": snappedf(Time.get_unix_time_from_system(), 0.01), "sid": session_id, "ev": ev,
		"slot": _slot, "pt": snappedf(_pt(), 0.1), "room": _room,
	}
	line.merge(data, true)
	_append(JSON.stringify(line) + "\n")


func _append(text: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	if _bytes < 0:
		_bytes = 0
		if FileAccess.file_exists(path):
			var fr: FileAccess = FileAccess.open(path, FileAccess.READ)
			if fr != null:
				_bytes = int(fr.get_length())
				fr.close()
	if _bytes + text.length() > MAX_BYTES:
		_trim()
	var f: FileAccess = FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_string(text)
	f.close()
	_bytes += text.length()
	lines_written += 1


## Keep the newest half of the file (whole lines).
func _trim() -> void:
	var fr: FileAccess = FileAccess.open(path, FileAccess.READ)
	if fr == null:
		_bytes = 0
		return
	var sz: int = int(fr.get_length())
	var from: int = maxi(0, sz - MAX_BYTES / 2)
	fr.seek(from)
	var tail: String = fr.get_buffer(sz - from).get_string_from_utf8() # get_as_text() would read from the start
	fr.close()
	var nl: int = tail.find("\n")
	tail = tail.substr(nl + 1) if nl >= 0 else ""
	var fw: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if fw != null:
		fw.store_string(tail)
		fw.close()
	_bytes = tail.length()


func write_summary_file() -> void:
	if Lx.state == null:
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SUMMARY_PATH.get_base_dir()))
	var f: FileAccess = FileAccess.open(SUMMARY_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(LxDemoFeedback.summary_text())
		f.close()


# ---------------------------------------------------------------------------------------------- save-side totals

static func demo_vars() -> Dictionary:
	if Lx.state == null:
		return {}
	var root: Dictionary = Lx.state.world_vars
	if not (root.get(SCOPE) is Dictionary):
		root[SCOPE] = {}
	return root[SCOPE] as Dictionary


static func room_totals() -> Dictionary:
	var dv: Dictionary = demo_vars()
	if not (dv.get("rooms") is Dictionary):
		dv["rooms"] = {}
	return dv["rooms"] as Dictionary


static func _bump_room(room: String, key: String, n: int = 1) -> void:
	if room.is_empty() or Lx.state == null:
		return
	var rt: Dictionary = room_totals()
	if not (rt.get(room) is Dictionary):
		rt[room] = {}
	var r: Dictionary = rt[room] as Dictionary
	r[key] = int(r.get(key, 0)) + n


func milestone(name: String) -> void:
	if Lx.state == null or not _in_play_state():
		return
	var dv: Dictionary = demo_vars()
	if not (dv.get("ms") is Dictionary):
		dv["ms"] = {}
	var ms: Dictionary = dv["ms"] as Dictionary
	if ms.has(name):
		return
	ms[name] = snappedf(_pt(), 0.1)
	log_event("milestone", {"name": name})


# ---------------------------------------------------------------------------------------------- events

func _on_region_entered(island_id: int, region_id: String) -> void:
	_close_room()
	_room = "%d:%s" % [island_id, region_id] if island_id != 1 else region_id
	_room_pt = _pt()
	_visit = {"deaths": 0, "hits": 0, "told": 0, "looks": 0, "acts": 0, "shots": 0, "dashes": 0, "throws": 0, "zips": 0, "caught": 0}
	_frames = PackedFloat32Array()
	_frame_max = 0.0
	_setbacks = -1
	_engaged.clear()
	log_event("room_enter", {})


func _close_room() -> void:
	if _room.is_empty():
		return
	var d: Dictionary = _visit.duplicate()
	d["secs"] = snappedf(maxf(0.0, _pt() - _room_pt), 0.1)
	d.merge(frame_stats(), true)
	for e: Variant in _engaged.values():
		var en: Dictionary = e as Dictionary
		log_event("keeper_left" if str(en.get("kind", "")) == "curfew_keeper" else "boss_left", {"boss": en.get("id", "")})
	_engaged.clear()
	_pip_finish(true)
	log_event("room_exit", d)
	_room = ""


func frame_stats() -> Dictionary:
	if _frames.is_empty():
		return {"ms50": 0.0, "ms95": 0.0, "msmax": 0.0, "frames": 0}
	var s: PackedFloat32Array = _frames.duplicate()
	s.sort()
	return {
		"ms50": snappedf(s[s.size() / 2], 0.01), "ms95": snappedf(s[mini(s.size() - 1, int(s.size() * 0.95))], 0.01),
		"msmax": snappedf(_frame_max, 0.01), "frames": s.size(),
	}


func _on_damaged(amount: float, _from: Vector2, _knock: Vector2, source: String) -> void:
	_last_src = source
	if not _in_play_state():
		return
	var told: Variant = null
	if not NO_TELL_SOURCES.has(source):
		told = Time.get_ticks_msec() - int(_tell_ms.get(source, -100000)) <= TOLD_MS
	_count("hits")
	_bump_room(_room, "h")
	if told == true:
		_count("told")
		milestone("first_told_hit")
	log_event("hit", {"src": source, "amt": snappedf(amount, 0.01), "told": told})


func _on_died() -> void:
	_count("deaths")
	_bump_room(_room, "d")
	milestone("first_death")
	var boss: String = ""
	for e: Variant in _engaged.values():
		boss = str((e as Dictionary).get("id", ""))
	log_event("death", {"src": _last_src, "boss": boss})


func _on_enemy_hit(_enemy: Object, _hit: Object, result: int) -> void:
	if result == LxEnemyBrain.HitResult.OPENED:
		milestone("first_open")


func _on_beacon(_isl: int, beacon_id: String) -> void:
	milestone("first_beacon")
	log_event("beacon", {"id": beacon_id})


func _on_thrown(_p: Vector2, _d: Vector2) -> void:
	_count("throws")
	milestone("first_throw")


func _on_pause(paused: bool) -> void:
	log_event("pause", {"on": paused})
	if not paused:
		_check_settings()


func _check_settings() -> void:
	if Lx.save == null:
		return
	var now: Dictionary = {}
	for k: Variant in Lx.save.settings.keys():
		var ks: String = str(k)
		if ks.begins_with("assist") or ks in ["screen_shake", "flash_reduce", "hold_mode", "aim_mode", "fullscreen", "master_volume"]:
			now[ks] = Lx.save.settings[k]
	if not _settings_snap.is_empty() and now != _settings_snap:
		var diff: Dictionary = {}
		for ks: String in now.keys():
			if str(now[ks]) != str(_settings_snap.get(ks, "")):
				diff[ks] = now[ks]
		log_event("settings", {"changed": diff})
	_settings_snap = now


func _count(key: String) -> void:
	_visit[key] = int(_visit.get(key, 0)) + 1


# ---------------------------------------------------------------------------------------------- polling

func _process(dt: float) -> void:
	var fl: int = _flow_now()
	if fl != _flow:
		_on_flow(_flow, fl)
		_flow = fl
	_hb += dt
	if _hb >= HEARTBEAT_S:
		_hb = 0.0
		log_event("hb", {"flow": fl})
	if fl != LxMain.Flow.PLAY:
		return
	if _frames.size() < FRAME_CAP:
		_frames.append(dt * 1000.0)
	_frame_max = maxf(_frame_max, dt * 1000.0)
	_poll_moves()
	_poll -= dt
	if _poll > 0.0:
		return
	_poll = POLL_S
	_poll_tells()
	_poll_bosses()
	_poll_pip()
	_poll_flags()


func _on_flow(from: int, to: int) -> void:
	if to == LxMain.Flow.TITLE:
		if from >= 0 and from != LxMain.Flow.TITLE:
			_close_room()
			log_event("run_end", {})
			write_summary_file()
		return
	if (from == LxMain.Flow.TITLE or from < 0) and to != LxMain.Flow.TITLE and Lx.state != null:
		_slot = str(Lx.state.slot_id)
		var dv: Dictionary = demo_vars()
		var prev: String = str(dv.get("build", ""))
		dv["build"] = LxDemoFeedback.version()
		log_event("run", {"new": _pt() < 1.0, "build": LxDemoFeedback.version(), "save_build": prev,
			"mismatch": not prev.is_empty() and prev != LxDemoFeedback.version()})
		_settings_snap.clear()
		_check_settings()


func _poll_moves() -> void:
	var w: Node = Lx.player
	if w == null or not is_instance_valid(w):
		return
	var b: Variant = w.get("bolts")
	var n: int = (b as Array).size() if b is Array else 0
	if n > _bolts:
		_visit["shots"] = int(_visit.get("shots", 0)) + (n - _bolts)
		milestone("first_shot")
	_bolts = n
	var dashing: bool = w.has_method("is_dashing") and bool(w.call("is_dashing"))
	if dashing and not _dashing:
		_count("dashes")
		milestone("first_dash")
	_dashing = dashing
	var zipping: bool = w.has_method("is_zipping") and bool(w.call("is_zipping"))
	if zipping and not _zipping:
		_count("zips")
		milestone("first_zip")
	_zipping = zipping


## Enemies near Wick in their TELL state mark their kind as told (some brains don't emit enemy_attack_started).
func _poll_tells() -> void:
	if Lx.world == null or not is_instance_valid(Lx.world) or not Lx.world.has_method("get_enemies"):
		return
	var now: int = Time.get_ticks_msec()
	for e_v: Variant in (Lx.world.call("get_enemies") as Array):
		if is_instance_valid(e_v) and e_v is LxEnemyBrain:
			var e: LxEnemyBrain = e_v as LxEnemyBrain
			if e.state == LxEnemyBrain.State.TELL or e.state == LxEnemyBrain.State.COMMIT:
				_tell_ms[e.kind] = now


func _poll_bosses() -> void:
	for id_v: Variant in _engaged.keys():
		var en: Dictionary = _engaged[id_v] as Dictionary
		var o: Variant = en.get("obj")
		if not is_instance_valid(o) or not (o as LxEnemyBrain).is_alive():
			var keeper: bool = str(en.get("kind", "")) == "curfew_keeper"
			log_event("keeper_down" if keeper else "boss_down", {"boss": en.get("id", ""), "secs": snappedf(_pt() - float(en.get("pt", 0.0)), 0.1)})
			_engaged.erase(id_v)
	for b: LxEnemyBrain in LxBossHud.get_live_bosses(Lx.world, 4):
		var key: int = b.get_instance_id()
		if _engaged.has(key):
			continue
		var awake: bool = not (b.state in [LxEnemyBrain.State.ROUTINE, LxEnemyBrain.State.RETURN]) or b.hp < b.max_hp - 0.001
		if not awake:
			continue
		var bid: String = b.boss_id if not b.boss_id.is_empty() else b.kind
		_engaged[key] = {"id": bid, "kind": b.kind, "pt": _pt(), "obj": b}
		var tries: int = int(Lx.state.boss_retries.get(bid, 0)) if Lx.state != null else 0
		log_event("keeper_engage" if b.kind == "curfew_keeper" else "boss_engage", {"boss": bid, "retries": tries})


func _poll_pip() -> void:
	var c: Node = Lx.companion
	var g: Variant = c.get("guide") if c != null and is_instance_valid(c) else null
	if not (g is LxPipGuide):
		return
	var guide: LxPipGuide = g as LxPipGuide
	if _pip_shows < 0:
		_pip_shows = guide.shows
	if guide.last_key != _pip_key:
		_pip_finish(false, guide.last_key.is_empty())
		_pip_key = guide.last_key
		_pip_looked = guide.looked
		_pip_acted = false
		_pip_pt = _pt()
	if guide.looked and not _pip_looked and not _pip_key.is_empty():
		_count("looks")
		_bump_room(_room, "l")
		log_event("pip_look", {"key": _pip_key})
	_pip_looked = guide.looked
	if guide.shows > _pip_shows:
		_pip_acted = true
		_count("acts")
		_bump_room(_room, "a", guide.shows - _pip_shows)
		log_event("pip_act", {"key": _pip_key, "n": guide.acts})
	_pip_shows = guide.shows
	var sb: int = LxPipHints.setbacks(Lx.world) if Lx.world != null and is_instance_valid(Lx.world) else 0
	if _setbacks >= 0 and sb > _setbacks:
		_count("caught")
		_bump_room(_room, "c")
		log_event("caught", {"n": sb})
	_setbacks = sb


## The current Pip step ended: done (the next step came up), or left (Wick left the room with it open).
## `acted` = Pip had already shown it; `last` = no step left in the room (its Ketsu was just done).
func _pip_finish(left: bool, last: bool = false) -> void:
	if _pip_key.is_empty():
		return
	log_event("pip_step", {"key": _pip_key, "done": not left, "last": last and not left, "acted": _pip_acted,
		"looked": _pip_looked, "secs": snappedf(_pt() - _pip_pt, 0.1)})
	_pip_key = ""
	_pip_acted = false
	_pip_looked = false


func _poll_flags() -> void:
	if Lx.state != null and bool(Lx.state.story_flags.get("pip_demo_rescued", false)):
		milestone("pip_joined")


# ---------------------------------------------------------------------------------------------- helpers

func _flow_now() -> int:
	var f: Variant = Lx.root.get("flow") if Lx.root != null and is_instance_valid(Lx.root) else null
	return int(f) if f is int else -1


func _in_play_state() -> bool:
	return _flow_now() in [LxMain.Flow.PLAY, LxMain.Flow.DEATH]


func _pt() -> float:
	return Lx.state.play_time_s if Lx.state != null else 0.0


static func _v2i(v: Vector2i) -> Array:
	return [v.x, v.y]
