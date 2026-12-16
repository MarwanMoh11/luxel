extends Node
## The night's score: three looping parts in D harmonic minor at 144 BPM, chosen by run time (the opening until night
## falls, the night, then the last light before dawn). A part's loop is a whole number of bars, so each pass starts on
## the bar line; two players take turns so a new pass can begin while the last one's tail still rings.

const DIR := "res://luxel/audio/music/"
## [part name, run time it starts at, file]
const PARTS: Array = [
	["", 0.0, "island1_explore.ogg"],
	["night", 360.0, "island1_combat.ogg"],
	["light", 700.0, "island1_boss_p2.ogg"],
]
const BAR := 60.0 / 144.0 * 4.0 ## s
const LEVEL_DB := -5.0

var _decks: Array[AudioStreamPlayer] = []
var _streams: Array[AudioStream] = []
var _lengths: Array[float] = [] ## each part's loop, snapped to whole bars
var _deck := 0
var _part := 0
var _phrase := 0.0 ## s into the current pass
var _clock := 0.0 ## s since play()
var _run_time := 0.0
var _on := false


func setup(bus_name: String) -> void:
	for i in 2:
		var deck := AudioStreamPlayer.new()
		deck.name = "Deck%d" % i
		deck.bus = bus_name
		deck.volume_db = LEVEL_DB
		deck.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		add_child(deck)
		_decks.append(deck)
	for row: Array in PARTS:
		var s: AudioStream = load(DIR + str(row[2])) if ResourceLoader.exists(DIR + str(row[2])) else null
		if s is AudioStreamOggVorbis:
			s = s.duplicate() # a private copy: the main game's cue keeps its own loop flag
			(s as AudioStreamOggVorbis).loop = false # passes are restarted here, on the bar line
		_streams.append(s)
		var secs := s.get_length() if s != null else BAR * 16.0
		_lengths.append(maxf(roundf(secs / BAR), 1.0) * BAR)


func play(_from := 0.0) -> void:
	_part = 0
	_phrase = 0.0
	_clock = 0.0
	_on = true
	_start_pass(0.0)


func stop() -> void:
	_on = false
	for p in _decks:
		p.stop()


func step(night_time: float) -> void:
	_run_time = night_time


func clock() -> float:
	return _clock if _on else -1.0


func part() -> String:
	return str(PARTS[_part][0]) if _on else ""


func _process(delta: float) -> void:
	if not _on or _decks.is_empty() or _decks[_deck].stream_paused:
		return
	_phrase += delta
	_clock += delta
	var length: float = _lengths[_part]
	if _phrase < length:
		return
	var over := _phrase - length
	while _part + 1 < PARTS.size() and _run_time >= float(PARTS[_part + 1][1]):
		_part += 1
	_deck = 1 - _deck
	_phrase = over
	_start_pass(over)


func _start_pass(at: float) -> void:
	var s: AudioStream = _streams[_part] if _part < _streams.size() else null
	if s == null:
		return
	var p := _decks[_deck]
	p.stream = s
	p.play(at)
