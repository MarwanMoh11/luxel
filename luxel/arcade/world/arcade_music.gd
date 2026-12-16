extends Node
## The Arcade's original driving gothic soundtrack: three seamless 32-bar loops in D harmonic minor at 160 BPM
## (Opening 0:00-6:00, Night 6:00-11:40, Last Light 11:40-15:00). Same-part loops run sample-accurately inside the
## Ogg decoder (never cut mid-phrase); part switches lock to 4-bar phrase boundaries with a 1-beat equal-power
## crossfade across two decks.

const DIR := "res://luxel/arcade/audio/music/"
## [part name, run time it starts at, file]
const PARTS: Array = [
	["", 0.0, "arcade_opening.ogg"],
	["night", 360.0, "arcade_night.ogg"],
	["light", 700.0, "arcade_last_light.ogg"],
]
const BPM := 160.0
const BAR := 60.0 / BPM * 4.0 ## 1.500 s exact
const PHRASE_BARS := 4
const PHRASE_S := BAR * float(PHRASE_BARS) ## 6.000 s phrase boundary for part transitions
const XFADE_S := 60.0 / BPM ## 0.375 s (1 beat) equal-power crossfade on part change
const LEVEL_DB := -5.0
const SILENT_DB := -80.0

var _decks: Array[AudioStreamPlayer] = []
var _streams: Array[AudioStream] = []
var _lengths: Array[float] = [] ## each part's real whole-bar length (s)
var _deck := 0
var _part := 0
var _phrase := 0.0 ## s into the current 4-bar phrase
var _clock := 0.0 ## s since play()
var _run_time := 0.0
var _on := false
var _xfade := 1.0 ## 0..1 crossfade progress into _decks[_deck]
var _duck_t := 0.0
var _duck_target_db := 0.0
var _duck_cur_db := 0.0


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
		var s := _load_loop(DIR + str(row[2]))
		_streams.append(s)
		var secs := s.get_length() if s != null else BAR * 32.0
		_lengths.append(maxf(roundf(secs / BAR), 1.0) * BAR)


func play(_from := 0.0) -> void:
	_run_time = maxf(_from, 0.0)
	_part = _wanted_part()
	_phrase = 0.0
	_clock = 0.0
	_xfade = 1.0
	_duck_t = 0.0
	_duck_target_db = 0.0
	_duck_cur_db = 0.0
	_on = true
	for p in _decks:
		p.stop()
	_deck = 0
	_start_deck(_deck, _part, 0.0)
	_apply_volumes()


func stop() -> void:
	_on = false
	_xfade = 1.0
	_duck_t = 0.0
	_duck_target_db = 0.0
	_duck_cur_db = 0.0
	for p in _decks:
		p.stop()


func step(night_time: float) -> void:
	_run_time = night_time


## Temporarily dips the music bed (e.g. while the boss arrival sting lands), then rides back smoothly.
func duck(secs: float, db := -5.5) -> void:
	_duck_t = maxf(_duck_t, secs)
	_duck_target_db = minf(_duck_target_db, db)


func clock() -> float:
	return _clock if _on else -1.0


func part() -> String:
	return str(PARTS[_part][0]) if _on else ""


func _process(delta: float) -> void:
	if not _on or _decks.is_empty() or _decks[_deck].stream_paused:
		return
	_clock += delta
	_phrase += delta
	if _duck_t > 0.0:
		_duck_t = maxf(_duck_t - delta, 0.0)
		if _duck_t <= 0.0:
			_duck_target_db = 0.0
	var duck_rate := 36.0 if _duck_target_db < _duck_cur_db else 8.0
	_duck_cur_db = move_toward(_duck_cur_db, _duck_target_db, delta * duck_rate)

	if _xfade < 1.0:
		_xfade = minf(_xfade + delta / XFADE_S, 1.0)
		if _xfade >= 1.0:
			var prev := _decks[1 - _deck]
			if prev.playing:
				prev.stop()
	_apply_volumes()

	if _phrase < PHRASE_S:
		return
	var over := fmod(_phrase, PHRASE_S)
	_phrase = over
	var want := _wanted_part()
	if want == _part:
		return
	_part = want
	_deck = 1 - _deck
	_xfade = 0.0
	_start_deck(_deck, _part, over)
	_apply_volumes()


func _wanted_part() -> int:
	var idx := 0
	for i in range(1, PARTS.size()):
		if _run_time >= float(PARTS[i][1]):
			idx = i
	return idx


func _start_deck(deck_idx: int, part_idx: int, at: float) -> void:
	var s: AudioStream = _streams[part_idx] if part_idx < _streams.size() else null
	if s == null or deck_idx >= _decks.size():
		return
	var p := _decks[deck_idx]
	p.stream = s
	p.play(at)


func _apply_volumes() -> void:
	if _decks.size() < 2:
		return
	var in_p := _decks[_deck]
	var out_p := _decks[1 - _deck]
	var base := LEVEL_DB + _duck_cur_db
	var in_gain := sin(clampf(_xfade, 0.0, 1.0) * PI * 0.5)
	var out_gain := cos(clampf(_xfade, 0.0, 1.0) * PI * 0.5)
	in_p.volume_db = base + linear_to_db(maxf(in_gain, 0.0001)) if in_gain > 0.001 else SILENT_DB
	out_p.volume_db = base + linear_to_db(maxf(out_gain, 0.0001)) if out_gain > 0.001 else SILENT_DB


static func _load_loop(path: String) -> AudioStream:
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path) as AudioStream
	else:
		var abs_p := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_p):
			s = AudioStreamOggVorbis.load_from_file(abs_p)
	if s is AudioStreamOggVorbis:
		s = s.duplicate()
		(s as AudioStreamOggVorbis).loop = true
	return s
