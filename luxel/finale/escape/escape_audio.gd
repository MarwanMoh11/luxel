class_name LxEscapeAudio
extends Node
## Self-contained pooled SFX + rushing-wind loop player for Finale2: ESCAPE.
## Plays generated E-harmonic-minor WAVs from res://luxel/finale/escape/audio/ on LxSfx
## without touching sfx_map.gd or audio_service.gd.

const AUDIO_DIR: String = "res://luxel/finale/escape/audio/"
const POOL_SIZE: int = 8

static var _cache: Dictionary = {}

var _pool: Array[AudioStreamPlayer] = []
var _wind: AudioStreamPlayer = null
var _cursor: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bus_name: String = "LxSfx" if AudioServer.get_bus_index("LxSfx") >= 0 else "Master"
	for _i: int in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = bus_name
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_pool.append(p)
	_wind = AudioStreamPlayer.new()
	_wind.bus = bus_name
	_wind.volume_db = -80.0
	_wind.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_wind)


func play_sfx(sfx_id: String, db_off: float = 0.0, pitch: float = 1.0) -> void:
	var st: AudioStream = _load_stream(sfx_id, false)
	if st == null or _pool.is_empty():
		return
	var p: AudioStreamPlayer = _pool[_cursor % _pool.size()]
	_cursor += 1
	p.stream = st
	p.volume_db = db_off
	p.pitch_scale = pitch
	p.play()


func set_wind(level: float, pitch: float = 1.0) -> void:
	if _wind == null or not is_instance_valid(_wind):
		return
	var lv: float = clampf(level, 0.0, 1.0)
	if lv <= 0.01:
		if _wind.playing:
			_wind.stop()
		return
	if _wind.stream == null:
		_wind.stream = _load_stream("escape_wind_loop", true)
	if _wind.stream == null:
		return
	_wind.volume_db = lerpf(-26.0, -3.5, lv)
	_wind.pitch_scale = clampf(pitch, 0.7, 1.45)
	if not _wind.playing:
		_wind.play()


func stop_all() -> void:
	for p: AudioStreamPlayer in _pool:
		if is_instance_valid(p) and p.playing:
			p.stop()
	if is_instance_valid(_wind) and _wind.playing:
		_wind.stop()


func _load_stream(sfx_id: String, loop_wav: bool) -> AudioStream:
	var key: String = "%s|%s" % [sfx_id, "L" if loop_wav else "1"]
	if _cache.has(key):
		return _cache[key] as AudioStream
	var path: String = AUDIO_DIR + sfx_id + ".wav"
	var st: AudioStream = null
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is AudioStream:
			st = (res as AudioStream).duplicate() if loop_wav else (res as AudioStream)
	if st == null and FileAccess.file_exists(path):
		st = _load_wav_raw(path)
	if st is AudioStreamWAV and loop_wav:
		var wav := st as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		if wav.format == AudioStreamWAV.FORMAT_16_BITS:
			wav.loop_end = wav.data.size() / (4 if wav.stereo else 2)
		else:
			wav.loop_end = wav.data.size()
	_cache[key] = st
	return st


## Fallback PCM16 WAV parser if an audio clip hasn't been editor-imported yet.
func _load_wav_raw(path: String) -> AudioStreamWAV:
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if bytes.size() < 44:
		return null
	var channels: int = bytes.decode_u16(22)
	var rate: int = bytes.decode_u32(24)
	var bits: int = bytes.decode_u16(34)
	var pos: int = 12
	var pcm := PackedByteArray()
	while pos + 8 <= bytes.size():
		var cid: String = bytes.slice(pos, pos + 4).get_string_from_ascii()
		var csz: int = bytes.decode_u32(pos + 4)
		pos += 8
		if cid == "data":
			pcm = bytes.slice(pos, mini(bytes.size(), pos + csz))
			break
		pos += csz + (csz & 1)
	if pcm.is_empty():
		return null
	var wav := AudioStreamWAV.new()
	wav.data = pcm
	wav.mix_rate = rate if rate > 0 else 44100
	wav.stereo = channels > 1
	wav.format = AudioStreamWAV.FORMAT_16_BITS if bits == 16 else AudioStreamWAV.FORMAT_8_BITS
	return wav
