class_name LxUiJuice
extends Node
## HUD and menu juice (D4B_E1, 2026-12-04, Marwan: "the shards are very addictive and nice; everything else in the game
## should follow"). The shard pickups are the bar (LxShardAudio, D3_S1): notes on the D harmonic minor scale that climb
## a run, rolling numbers, short pops. This node plays those notes on the UI bus (own small voice pool, scheduled so a
## run of notes is an arpeggio) and gives menus a short settle when they open. Reuses the shard / UI samples only (no
## new sounds; their levels were measured in D3_S1 / AUD-1), quieter than the pickups so the world stays on top.
## One instance, made on first use under the scene root, always processing (menus pause the tree).
## Static API: note(), arp(), ui_sfx(), menu_in(). Drawing helpers for the HUD live in luxel/ui/hud_juice.gd.

const VOICES: int = 6
const DHM: Array[int] = [0, 2, 3, 5, 7, 8, 11]
## Sample -> its own gain on the UI bus (dB). Ticks and gems sit on D (tick D5, gem D4, crystal a D5 bell chord).
const GAIN_DB: Dictionary = {
	"shard_tick": -11.0, "shard_gem": -9.0, "shard_crystal": -9.0, "shard_cascade": -8.0, "shard_tally": -8.0,
	"ui_move": -6.5, "heart_pickup": -9.0, "key_pickup": -9.0,
}
const TAKES: Dictionary = {
	"shard_tick": ["shard_tick", "shard_tick_2", "shard_tick_3"], "shard_gem": ["shard_gem", "shard_gem_2", "shard_gem_3"],
	"shard_crystal": ["shard_crystal", "shard_crystal_2"], "shard_cascade": ["shard_cascade"], "shard_tally": ["shard_tally"],
	"ui_move": ["ui_move", "ui_move_2", "ui_move_3"], "heart_pickup": ["heart_pickup", "heart_pickup_2"],
	"key_pickup": ["key_pickup"],
}
const MOVE_WALK: Array[int] = [0, 2, 4, 2] # cursor moves in a row walk D-F-A-F (a quiet hum, never a climb to shrill)
const MOVE_GAP_S: float = 0.55

static var _inst: LxUiJuice = null

var _voices: Array[AudioStreamPlayer] = []
var _cursor: int = 0
var _queue: Array[Dictionary] = [] # {t, key, pitch, db}
var _clock: float = 0.0
var _take_idx: Dictionary = {}
var _cache: Dictionary = {}
var _move_i: int = 0
var _move_t: float = -10.0
var plays: int = 0 # for checks: notes actually started


static func inst() -> LxUiJuice:
	if is_instance_valid(_inst): return _inst
	var ml: SceneTree = Engine.get_main_loop() as SceneTree
	if ml == null or ml.root == null: return null
	_inst = LxUiJuice.new()
	_inst.name = "LxUiJuice"
	ml.root.add_child.call_deferred(_inst)
	return _inst


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	var bus: StringName = StringName(LxAudioService.BUS_UI) if AudioServer.get_bus_index(LxAudioService.BUS_UI) >= 0 else &"Master"
	for i: int in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = bus
		add_child(p)
		_voices.append(p)


func _process(delta: float) -> void:
	_clock += delta
	if _queue.is_empty() or _voices.is_empty(): return
	var started: int = 0
	var i: int = 0
	while i < _queue.size():
		var n: Dictionary = _queue[i]
		if float(n["t"]) <= _clock and started < 3:
			_play(str(n["key"]), float(n["pitch"]), float(n["db"]))
			_queue.remove_at(i); started += 1
		else:
			i += 1


## The pitch ratio for scale degree `step` of D harmonic minor counted from the sample's D (negative goes down).
static func ratio(step: int) -> float:
	var octv: int = floori(float(step) / 7.0)
	var semi: int = 12 * octv + DHM[posmod(step, 7)]
	return pow(2.0, float(semi) / 12.0)


## One note of `key` (a TAKES key) on scale degree `step`, `delay` s from now, `db` added to its gain.
static func note(key: String, step: int = 0, delay: float = 0.0, db: float = 0.0) -> void:
	var j: LxUiJuice = inst()
	if j == null or j._queue.size() >= 24: return
	j._queue.append({"t": j._clock + maxf(0.0, delay), "key": key, "pitch": ratio(step), "db": db})


## An arpeggio: one note per step, `gap` s apart.
static func arp(key: String, steps: Array, gap: float = 0.06, delay: float = 0.0, db: float = 0.0) -> void:
	for i: int in steps.size():
		note(key, int(steps[i]), delay + gap * float(i), db)


## The menus' sound helper: `ui_move` walks the scale (a run of cursor moves hums D-F-A-F), the rest play as before
## through LxAudioService with a quiet layer under the big ones; opening sounds also settle `menu` in (menu_in).
static func ui_sfx(sfx_id: String, menu: CanvasItem = null) -> void:
	var j: LxUiJuice = inst()
	if sfx_id == "ui_move" and j != null:
		j._move_i = (j._move_i + 1) if (j._clock - j._move_t) <= MOVE_GAP_S else 0
		j._move_t = j._clock
		note("ui_move", MOVE_WALK[j._move_i % MOVE_WALK.size()])
		return
	if Lx.audio != null: Lx.audio.play_sfx(sfx_id, Vector2.ZERO, false, true)
	match sfx_id:
		"menu_open", "ui_pause":
			arp("shard_tick", [0, 2, 4], 0.05, 0.03, -2.0)
			if menu != null: menu_in(menu)
		"map_open":
			arp("shard_gem", [0, 4], 0.09, 0.02, -2.0)
			if menu != null: menu_in(menu, 6.0)
		"menu_close", "ui_back":
			arp("shard_tick", [4, 2], 0.05, 0.0, -4.0)
		"ui_confirm":
			note("shard_tick", 7, 0.02, -3.0)
		"denied":
			note("shard_tick", -3, 0.0, -5.0)


## A menu settles in when it opens: from `drop` px below and half faded to its place in ~0.16 s, whole pixels only,
## with a 1 px overshoot. Runs while the tree is paused. Reduced motion (flash reduction) skips it.
static func menu_in(menu: CanvasItem, drop: float = 4.0) -> void:
	if not (menu is Node2D) or not menu.is_inside_tree(): return
	var n2: Node2D = menu as Node2D
	if not n2.has_meta("_juice_base"): n2.set_meta("_juice_base", n2.position)
	var base: Vector2 = n2.get_meta("_juice_base") as Vector2
	if n2.has_meta("_juice_tw"):
		var old: Variant = n2.get_meta("_juice_tw")
		if old is Tween and (old as Tween).is_valid(): (old as Tween).kill()
	n2.position = base; n2.modulate.a = 1.0
	if LxHudFx.flash_reduced(): return
	var tw: Tween = n2.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_method(func(v: float) -> void: n2.position = base + Vector2(0.0, roundf(v)), drop, 0.0, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	n2.modulate.a = 0.55
	tw.tween_property(n2, "modulate:a", 1.0, 0.1)
	n2.set_meta("_juice_tw", tw)


func _play(key: String, pitch: float, extra_db: float) -> void:
	var takes: Array = TAKES.get(key, [key]) as Array
	var idx: int = int(_take_idx.get(key, 0))
	_take_idx[key] = (idx + 1) % maxi(1, takes.size())
	var st: AudioStream = _stream(str(takes[idx % maxi(1, takes.size())]))
	if st == null: return
	var p: AudioStreamPlayer = _voices[_cursor]
	_cursor = (_cursor + 1) % _voices.size()
	p.stop(); p.stream = st; p.pitch_scale = clampf(pitch, 0.25, 4.0)
	p.volume_db = float(GAIN_DB.get(key, -9.0)) + extra_db
	p.play(); plays += 1


func _stream(id: String) -> AudioStream:
	if _cache.has(id): return _cache[id] as AudioStream
	var path: String = "res://luxel/audio/sfx/%s.ogg" % id
	var st: AudioStream = load(path) as AudioStream if ResourceLoader.exists(path) else null
	_cache[id] = st
	return st
