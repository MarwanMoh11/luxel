class_name LxFusionAudio
extends Node
## Self-contained pooled D-harmonic-minor SFX player for Finale: FUSION.
## Plays generated WAVs from res://luxel/finale/fusion/audio/ on the game's LxSfx bus
## without touching sfx_map.gd or audio_service.gd. Enforces rate limits and polyphony.

const AUDIO_DIR: String = "res://luxel/finale/fusion/audio/"
const POOL_SIZE: int = 8
const POOL_2D_SIZE: int = 6
## D harmonic minor ascending combo steps (D, E, F, G, A, Bb)
const COMBO_PITCH: Array[float] = [1.0, 1.12246, 1.18921, 1.33484, 1.49831, 1.68179]

const MIN_INTERVALS: Dictionary = {
	"super_bolt": 0.08,
	"super_explode": 0.055,
	"dash_fire": 0.14,
	"sun_throw": 0.15,
	"sun_detonate": 0.12,
	"sun_swallow_boom": 0.15,
	"comet_launch": 0.14,
	"pickup_knock": 0.05,
}

static var _inst: LxFusionAudio = null
static var _cache: Dictionary = {}

var _pool: Array[AudioStreamPlayer] = []
var _pool_2d: Array[AudioStreamPlayer2D] = []
var _beam_player: AudioStreamPlayer = null
var _cursor: int = 0
var _cursor_2d: int = 0
var _last_t: Dictionary = {}
var _clock: float = 0.0
var _combo_n: int = 0
var _combo_t: float = -10.0


static func ensure(host: Node) -> LxFusionAudio:
	if _inst != null and is_instance_valid(_inst) and _inst.is_inside_tree():
		return _inst
	if host == null or not host.is_inside_tree():
		return null
	var node := LxFusionAudio.new()
	node.name = "LxFusionAudio"
	node.process_mode = Node.PROCESS_MODE_ALWAYS
	host.get_tree().root.add_child(node)
	_inst = node
	return node


static func play(sfx_id: String, at_pos: Vector2 = Vector2.ZERO, spatial: bool = false, db_off: float = 0.0, combo: bool = false) -> void:
	if _inst == null or not is_instance_valid(_inst) or not _inst.is_inside_tree():
		return
	_inst._play_internal(sfx_id, at_pos, spatial, db_off, combo)


static func set_beam_loop(active: bool, push_power: float = 1.0) -> void:
	if _inst == null or not is_instance_valid(_inst) or not _inst.is_inside_tree():
		return
	_inst._update_beam_loop(active, push_power)


func _ready() -> void:
	var bus_name: String = "LxSfx" if AudioServer.get_bus_index("LxSfx") >= 0 else "Master"
	for _i: int in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = bus_name
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_pool.append(p)
	for _i: int in range(POOL_2D_SIZE):
		var p2 := AudioStreamPlayer2D.new()
		p2.bus = bus_name
		p2.max_distance = 380.0
		p2.panning_strength = 0.65
		p2.attenuation = 0.85
		p2.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p2)
		_pool_2d.append(p2)
	_beam_player = AudioStreamPlayer.new()
	_beam_player.bus = bus_name
	_beam_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_beam_player)


func _exit_tree() -> void:
	if _inst == self:
		_inst = null


func _process(delta: float) -> void:
	_clock += minf(delta, 0.05)


func _load_stream(sfx_id: String, loop_wav: bool = false) -> AudioStream:
	var key: String = sfx_id + ("_loop" if loop_wav else "")
	if _cache.has(key):
		return _cache[key] as AudioStream
	var path: String = AUDIO_DIR + sfx_id + ".wav"
	var st: AudioStream = null
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is AudioStream:
			st = res as AudioStream
	if st == null:
		var abs_p: String = ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_p):
			st = AudioStreamWAV.load_from_file(abs_p)
	if st is AudioStreamWAV and loop_wav:
		var dup: AudioStreamWAV = (st as AudioStreamWAV).duplicate() as AudioStreamWAV
		dup.loop_mode = AudioStreamWAV.LOOP_FORWARD
		dup.loop_begin = 0
		dup.loop_end = int(dup.data.size() / 2)
		st = dup
	_cache[key] = st
	return st


func _play_internal(sfx_id: String, at_pos: Vector2, spatial: bool, db_off: float, combo: bool) -> void:
	var min_iv: float = float(MIN_INTERVALS.get(sfx_id, 0.04))
	if _last_t.has(sfx_id) and (_clock - float(_last_t[sfx_id])) < min_iv:
		return
	var st: AudioStream = _load_stream(sfx_id, false)
	if st == null:
		return
	_last_t[sfx_id] = _clock
	var pitch: float = randf_range(0.97, 1.03)
	if combo:
		_combo_n = mini(COMBO_PITCH.size() - 1, _combo_n + 1) if (_clock - _combo_t) <= 0.65 else 0
		_combo_t = _clock
		pitch = COMBO_PITCH[_combo_n]
	var gain_db: float = -3.0 + db_off + randf_range(-0.6, 0.6) + LxFinale.shot_db(sfx_id)
	if spatial and not _pool_2d.is_empty():
		var p2: AudioStreamPlayer2D = _pool_2d[_cursor_2d]
		_cursor_2d = (_cursor_2d + 1) % _pool_2d.size()
		if p2.playing:
			p2.stop()
		p2.global_position = at_pos
		p2.stream = st
		p2.volume_db = gain_db
		p2.pitch_scale = pitch
		p2.play()
	elif not _pool.is_empty():
		var p: AudioStreamPlayer = _pool[_cursor]
		_cursor = (_cursor + 1) % _pool.size()
		if p.playing:
			p.stop()
		p.stream = st
		p.volume_db = gain_db
		p.pitch_scale = pitch
		p.play()


func _update_beam_loop(active: bool, push_power: float) -> void:
	if _beam_player == null:
		return
	if not active:
		if _beam_player.playing:
			_beam_player.stop()
		return
	if _beam_player.stream == null:
		_beam_player.stream = _load_stream("beam_loop", true)
	if _beam_player.stream == null:
		return
	var p_clamped: float = clampf(push_power, 0.0, 1.8)
	_beam_player.pitch_scale = lerpf(0.92, 1.32, clampf(p_clamped / 1.65, 0.0, 1.0))
	_beam_player.volume_db = lerpf(-11.0, -3.5, clampf(p_clamped / 1.4, 0.0, 1.0))
	if not _beam_player.playing:
		_beam_player.play()
