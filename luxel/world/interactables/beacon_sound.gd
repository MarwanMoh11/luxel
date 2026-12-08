class_name LxBeaconSound
extends Node
## A beacon's own voices (D5_BEACON): notes pitched in semitones off D from the world-juice samples (which sit on D),
## so the ceremony's climb and the finale's chords land in D harmonic minor (and its D major resolve) exactly.

const VOICES: int = 8
var _voices: Array[AudioStreamPlayer] = []
var _cursor: int = 0
var _cache: Dictionary = {}
var _later: Array[Dictionary] = []   # {at, id, semi, db}
var _clock: float = 0.0
var plays: int = 0                    # for checks


func _ready() -> void:
	for _i: int in VOICES:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = LxAudioService.BUS_SFX if AudioServer.get_bus_index(LxAudioService.BUS_SFX) >= 0 else &"Master"
		add_child(p)
		_voices.append(p)


## Plays sample `id` (luxel/audio/sfx/<id>.ogg) `semi` semitones up from its pitch, `delay` s from now.
func play(id: String, semi: float, db: float, delay: float = 0.0) -> void:
	if delay > 0.0:
		_later.append({"at": _clock + delay, "id": id, "semi": semi, "db": db})
		return
	var st: AudioStream = _stream(id)
	if st == null or _voices.is_empty():
		return
	var p: AudioStreamPlayer = _voices[_cursor]
	_cursor = (_cursor + 1) % _voices.size()
	p.stop()
	p.stream = st
	p.pitch_scale = pow(2.0, semi / 12.0)
	p.volume_db = db
	p.play()
	plays += 1


func chord(id: String, semis: Array, db: float, delay: float = 0.0, spread: float = 0.05) -> void:
	for i: int in semis.size():
		play(id, float(semis[i]), db - float(i) * 0.8, delay + spread * float(i))


func tick(dt: float) -> void:
	_clock += dt
	for i: int in range(_later.size() - 1, -1, -1):
		var e: Dictionary = _later[i]
		if _clock >= float(e["at"]):
			_later.remove_at(i)
			play(str(e["id"]), float(e["semi"]), float(e["db"]))


func _stream(id: String) -> AudioStream:
	if _cache.has(id):
		return _cache[id] as AudioStream
	var path: String = "res://luxel/audio/sfx/%s.ogg" % id
	var st: AudioStream = load(path) as AudioStream if ResourceLoader.exists(path) else null
	_cache[id] = st
	return st
