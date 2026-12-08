class_name LxShardAudio
extends Node
## Pickup sounds for LxShardDrops (S1, 2026-12-03). Own small voice pool on the SFX bus so a run of pickups climbs
## the D harmonic minor scale exactly (an arpeggio), with at most one pickup voice started per frame and 6 alive.
## Samples sit on D (tick D5, gem D4, crystal a D5 minor bell chord); pitch_scale moves them up the scale.
## Sounds made by docs/fullgame/compete/work/d3_s1/gen_shard_sfx.py (run_ratio there must match _ratio here).

const VOICES: int = 6
const STREAK_GAP_S: float = 0.6       # a pause longer than this starts the arpeggio over
const CLIMB_STEPS: int = 11           # D5 .. A6, then the top arpeggio cycles
const TOP_CYCLE: Array[int] = [7, 9, 11, 14]
const DHM: Array[int] = [0, 2, 3, 5, 7, 8, 11]
const GAIN_DB: Dictionary = {"tick": -6.0, "gem": -3.0, "crystal": -2.0, "spill": -4.0, "cascade": -1.0, "tally": -2.0}
const TAKES: Dictionary = {
	"tick": ["shard_tick", "shard_tick_2", "shard_tick_3"], "gem": ["shard_gem", "shard_gem_2", "shard_gem_3"],
	"crystal": ["shard_crystal", "shard_crystal_2"], "spill": ["shard_spill", "shard_spill_2", "shard_spill_3"],
	"cascade": ["shard_cascade"], "tally": ["shard_tally"],
}

var _voices: Array[AudioStreamPlayer] = []
var _cursor: int = 0
var _streak: int = 0
var _last_pick_t: float = -10.0
var _clock: float = 0.0
var _frame_pick_played: bool = false
var _take_idx: Dictionary = {}
var _cache: Dictionary = {}
var plays: int = 0                    # for the check: voices actually started


func _ready() -> void:
	for i: int in VOICES:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = LxAudioService.BUS_SFX if AudioServer.get_bus_index(LxAudioService.BUS_SFX) >= 0 else &"Master"
		add_child(p)
		_voices.append(p)


func _process(delta: float) -> void:
	_clock += delta
	_frame_pick_played = false


static func ratio_for(step_i: int) -> float:
	var step: int = step_i if step_i < CLIMB_STEPS else TOP_CYCLE[(step_i - CLIMB_STEPS) % TOP_CYCLE.size()]
	var semi: int = 12 * (step / 7) + DHM[step % 7]
	return pow(2.0, float(semi) / 12.0)


## One pickup of tier t (0 flake, 1 gem, 2 crystal). Climbs the run; several in one frame play once (the top note).
func pickup(t: int) -> void:
	if _clock - _last_pick_t > STREAK_GAP_S: _streak = 0
	else: _streak += 1
	_last_pick_t = _clock
	if _frame_pick_played and t == 0: return
	_frame_pick_played = true
	var key: String = "crystal" if t >= 2 else ("gem" if t == 1 else "tick")
	_play(key, ratio_for(_streak) * randf_range(0.997, 1.003), randf_range(-0.8, 0.4))


func spill(big: bool) -> void:
	_play("cascade" if big else "spill", 1.0, 0.0)


func tally() -> void:
	_play("tally", 1.0, 0.0)


func reset_run() -> void:
	_streak = 0; _last_pick_t = -10.0


func _play(key: String, pitch: float, extra_db: float) -> void:
	var takes: Array = TAKES.get(key, []) as Array
	if takes.is_empty() or _voices.is_empty(): return
	var idx: int = int(_take_idx.get(key, 0))
	_take_idx[key] = (idx + 1) % takes.size()
	var st: AudioStream = _stream(str(takes[idx]))
	if st == null: return
	var p: AudioStreamPlayer = _voices[_cursor]
	_cursor = (_cursor + 1) % _voices.size()
	p.stop(); p.stream = st; p.pitch_scale = pitch
	p.volume_db = float(GAIN_DB.get(key, -4.0)) + extra_db
	p.play(); plays += 1


func _stream(id: String) -> AudioStream:
	if _cache.has(id): return _cache[id] as AudioStream
	var path: String = "res://luxel/audio/sfx/%s.ogg" % id
	var st: AudioStream = load(path) as AudioStream if ResourceLoader.exists(path) else null
	_cache[id] = st
	return st
