class_name LxWorldJuiceAudio
extends Node
## Sound layer for LxWorldJuice (D4B E4, 2026-12-04). Own small voice pool on the SFX bus, so a chain of world
## events (lamps lit along a road, steps of a room's puzzle) climbs the D harmonic minor scale exactly, the same
## ladder as the shard pickups (LxShardAudio.ratio_for). These play ON TOP of each event's own sound, quieter.
## Samples by docs/fullgame/compete/work/d4b_e4/gen_world_sfx.py; notes sit on D so pitch_scale lands in key.

const VOICES: int = 6
const GAIN_DB: Dictionary = {"lamp": -2.0, "step": -3.0, "bloom": -4.0, "solve": -3.0, "unlatch": -4.0,
	"thunk": -6.0, "chest": -3.0, "clack": -5.0, "fly": -4.0, "land": -4.0, "roll": -8.0}
const TAKES: Dictionary = {
	"lamp": ["e4_lamp_note", "e4_lamp_note_2"], "step": ["e4_step_note", "e4_step_note_2"],
	"bloom": ["e4_bloom"], "solve": ["e4_solve"], "unlatch": ["e4_unlatch"], "thunk": ["e4_door_thunk", "e4_door_thunk_2"],
	"chest": ["e4_chest_arp"], "clack": ["e4_hook_clack"], "fly": ["e4_reward_fly"], "land": ["e4_reward_land"],
	"roll": ["e4_roll_tick", "e4_roll_tick_2"],
}

var _voices: Array[AudioStreamPlayer] = []
var _cursor: int = 0
var _take_idx: Dictionary = {}
var _cache: Dictionary = {}
var _frame_keys: Dictionary = {}     # one start per sound per frame (a room loading many lamps plays once)
var plays: int = 0                    # for checks: voices actually started


func _ready() -> void:
	for _i: int in VOICES:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = LxAudioService.BUS_SFX if AudioServer.get_bus_index(LxAudioService.BUS_SFX) >= 0 else &"Master"
		add_child(p)
		_voices.append(p)


func _process(_delta: float) -> void:
	_frame_keys.clear()


## A chain note: `key` lamp or step, `step_i` how far up the ladder this event is.
func note(key: String, step_i: int) -> void:
	_play(key, LxShardAudio.ratio_for(step_i) * randf_range(0.998, 1.002), 0.0)


func play(key: String, extra_db: float) -> void:
	_play(key, randf_range(0.99, 1.01), extra_db)


func _play(key: String, pitch: float, extra_db: float) -> void:
	if _frame_keys.has(key): return
	_frame_keys[key] = true
	var takes: Array = TAKES.get(key, []) as Array
	if takes.is_empty() or _voices.is_empty(): return
	var idx: int = int(_take_idx.get(key, 0))
	_take_idx[key] = (idx + 1) % takes.size()
	var st: AudioStream = _stream(str(takes[idx]))
	if st == null: return
	var p: AudioStreamPlayer = _voices[_cursor]
	_cursor = (_cursor + 1) % _voices.size()
	p.stop(); p.stream = st; p.pitch_scale = pitch
	p.volume_db = float(GAIN_DB.get(key, -8.0)) + extra_db
	p.play(); plays += 1


func _stream(id: String) -> AudioStream:
	if _cache.has(id): return _cache[id] as AudioStream
	var path: String = "res://luxel/audio/sfx/%s.ogg" % id
	var st: AudioStream = load(path) as AudioStream if ResourceLoader.exists(path) else null
	_cache[id] = st
	return st
