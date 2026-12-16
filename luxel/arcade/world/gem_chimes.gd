extends Node
## The gems' music. Each gem the lantern drinks rings one glass note on a two-octave D-harmonic-minor ladder, as high
## as the gauge is full, so filling a level climbs a scale. Notes land on the next sixteenth of a 144 BPM grid; a full
## gauge rings a chord, and a star runs the rest of the ladder quickly.

const SFX := "res://luxel/audio/sfx/"
const SIXTEENTH := 60.0 / 144.0 / 4.0
const QUEUE_MAX := 8
const PLAYERS := 6
const RUN_STEP := 0.052 ## s between a star's notes
const TOP := 14 ## the ladder's last degree
## Semitones above D5 for each degree: D E F G A Bb C# over two octaves, D7 on top.
const LADDER: Array[int] = [0, 2, 3, 5, 7, 8, 11, 12, 14, 15, 17, 19, 20, 23, 24]
const BASE_MIDI := 74 ## D5
const CHIME_DB := -18.0
const CHIME_FILL_DB := 4.0
const BELL_DB := -20.0
const CHORD_DB := -12.0

var fx ## arcade_fx.gd

var _chime: AudioStream
var _bell: AudioStream
var _chord: AudioStream
var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _due: Array[Dictionary] = [] ## {at, kind: "note"/"chord", degree, fill, bell}
var _clock := 0.0
var _last_slot := -1.0


func setup(desk: Node) -> void:
	fx = desk
	_chime = _load("shard_tick")
	_bell = _load("shard_crystal")
	_chord = _load("e4_chest_arp")
	var bus: String = fx.BUS_SFX if fx != null else "Master"
	for i in PLAYERS:
		var voice := AudioStreamPlayer.new()
		voice.name = "Chime%d" % i
		voice.bus = bus
		voice.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		add_child(voice)
		_voices.append(voice)


func reset() -> void:
	_due = []
	_last_slot = -1.0
	for voice in _voices:
		voice.stop()


## The ladder step for a gauge `fill` of 0..1.
func degree(level_fill: float) -> int:
	return clampi(ceili(level_fill * float(TOP)), 0, TOP)


## A gem arrived with the gauge at `fill`; `big` adds the low bell under the note.
func arrive(level_fill: float, heavy: bool) -> void:
	_queue_item({"at": _slot(), "kind": "note", "degree": degree(level_fill), "fill": level_fill, "bell": heavy})


## The gauge just filled: its chord, a sixteenth after the next free slot.
func full() -> void:
	_queue_item({"at": _slot() + SIXTEENTH, "kind": "chord", "degree": 0, "fill": 1.0, "bell": false})


## A star: the ladder from `from_fill` to the top, one note every RUN_STEP, the top one with the bell.
func star_run(start_fill: float) -> void:
	var d := degree(start_fill)
	var t := _clock
	while d <= TOP:
		_due.append({"at": t, "kind": "note", "degree": d, "fill": float(d) / float(TOP), "bell": d == TOP})
		t += RUN_STEP
		d += 1


func _process(delta: float) -> void:
	_clock += delta
	var i := 0
	while i < _due.size():
		var q: Dictionary = _due[i]
		if float(q["at"]) > _clock:
			i += 1
			continue
		_due.remove_at(i)
		if fx == null or bool(fx.muted):
			continue
		_ring(q)


## The next free sixteenth: the grid line just after now, or one sixteenth past the last one used.
func _slot() -> float:
	var t := ceilf((_clock + 0.001) / SIXTEENTH) * SIXTEENTH
	if t <= _last_slot:
		t = _last_slot + SIXTEENTH
	_last_slot = t
	return t


func _queue_item(q: Dictionary) -> void:
	if _due.size() >= QUEUE_MAX:
		return
	_due.append(q)


func _ring(q: Dictionary) -> void:
	if str(q["kind"]) == "chord":
		_voice(_chord, CHORD_DB, 1.0)
		return
	var semis: int = LADDER[int(q["degree"])]
	var shift: int = int(fx.key_shift(BASE_MIDI + semis)) if fx != null else 0
	var pitch := pow(2.0, float(semis + shift) / 12.0)
	_voice(_chime, CHIME_DB + CHIME_FILL_DB * float(q["fill"]), pitch)
	if bool(q["bell"]):
		_voice(_bell, BELL_DB, pitch)


func _voice(sample: AudioStream, gain_db: float, rate: float) -> void:
	if sample == null or _voices.is_empty():
		return
	var voice := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	voice.stream = sample
	voice.volume_db = gain_db
	voice.pitch_scale = rate
	voice.play()


func _load(stem: String) -> AudioStream:
	var path := SFX + stem + ".ogg"
	return load(path) as AudioStream if ResourceLoader.exists(path) else null
