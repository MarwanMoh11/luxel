extends Node
## The arcade's sound: the jam's sound effects (res://audio/sfx, levels from scripts/game/fx/settings_fx.gd SFX_DB),
## a few of Luxel's own (luxel/audio/sfx: menus, the dash, hearts), the jam's level-up stings and its run track
## (scripts/game/fx/run_music.gd: the Lantern Gothic arc in phrases, ordered by run time). Also the small part of
## settings_fx's API the jam's modules call: play(), music_clock(), key_shift(), sound_gain.
## Everything plays on two buses of its own (LxArcadeMusic, LxArcadeSfx), set from the game's music and sound
## volumes when the arcade opens, so the main game's pause filter never muffles the arcade.

const RunMusic := preload("res://scripts/game/fx/run_music.gd")
const SFX_DIR := "res://audio/sfx/"
const LX_SFX_DIR := "res://luxel/audio/sfx/"
const MUSIC_DIR := "res://audio/music/"
const BUS_MUSIC := "LxArcadeMusic"
const BUS_SFX := "LxArcadeSfx"
const MUSIC_DB := -5.0
## The jam's levels (settings_fx.gd SFX_DB), the shop's sounds left out.
const SFX_DB := {"shoot": -16.0, "hit": -8.0, "kill": -6.0, "hurt": -2.0, "pick": -8.0, "tab": -10.0,
		"crack": -14.0, "pause": -16.0, "snuff": -18.0,
		"snuffer_spawn": -25.0, "snuffer_pop": -17.0, "snuffer_clatter": -21.0,
		"owl_hoot": -15.0, "owl_whoosh": -12.5, "owl_wingbeat": -14.5, "owl_thud": -22.0, "owl_ruffle": -22.0,
		"owl_puff": -17.0, "owl_squawk": -26.0,
		"magpie_chatter": -10.0, "magpie_alarm": -7.5, "magpie_squawk": -22.0, "magpie_laugh": -12.0,
		"star_chime": -11.0, "star_home": -12.0,
		"toad_block": -11.5, "toad_croak": -28.5, "toad_hop": -17.5, "toad_turn": -24.5, "toad_death": -22.0,
		"toad_whoosh": -15.0,
		"sporecap_land": -12.5, "sporecap_swell": -22.0, "sporecap_puff": -16.5, "spore_pop": -29.5,
		"sporecap_death": -19.0,
		"gloam_open": -16.5, "gloam_hush": -20.5, "gloam_tick": -19.5, "gloam_hiss": -21.0, "gloam_unravel": -16.5,
		"formation": -7.5, "toll": -21.0, "sting": -19.5}
## Luxel's own sounds the arcade uses (file stem in luxel/audio/sfx -> dB).
const LX_SFX := {"ui_move": -14.0, "ui_confirm": -10.0, "ui_back": -12.0, "ui_pause": -12.0, "dash_whoosh": -13.0,
		"heart_pickup": -9.0, "hub_medal_gold": -8.0, "seal_break": -8.0, "shard_tally": -12.0}
const STINGS: Array[String] = ["levelup_1", "levelup_2", "levelup_3"] # climb D6, E6, F6 (the jam's)

var sound_gain := 1.0 ## the jam's modules read it (shard_audio)
var muted := false ## checks: no sound at all
var _sfx := {} # name -> AudioStreamPlayer
var _stings: Array[AudioStreamPlayer] = []
var _sting_i := 0
var _track: RunMusic
var _music_on := false
var _run_time := 0.0


## Makes the buses, loads every sound and the run track.
func setup() -> void:
	_bus(BUS_MUSIC, "LxMusic")
	_bus(BUS_SFX, "LxSfx")
	for sfx: String in SFX_DB:
		for ext: String in [".wav", ".ogg"]:
			if ResourceLoader.exists(SFX_DIR + sfx + ext):
				_sfx[sfx] = _player(load(SFX_DIR + sfx + ext) as AudioStream, BUS_SFX)
				break
	for sfx: String in LX_SFX:
		if ResourceLoader.exists(LX_SFX_DIR + sfx + ".ogg"):
			_sfx[sfx] = _player(load(LX_SFX_DIR + sfx + ".ogg") as AudioStream, BUS_SFX)
	for s: String in STINGS:
		if ResourceLoader.exists(MUSIC_DIR + s + ".wav"):
			var p := _player(load(MUSIC_DIR + s + ".wav") as AudioStream, BUS_MUSIC)
			p.volume_db = MUSIC_DB
			_stings.append(p)
	_track = RunMusic.new()
	add_child(_track)
	_track.setup(BUS_MUSIC)


## Plays a sound effect by name at `pitch` with a random jitter; unknown names are ignored.
func play(sfx: String, jitter := 0.06, pitch := 1.0) -> void:
	if muted or not _sfx.has(sfx):
		return
	var p: AudioStreamPlayer = _sfx[sfx]
	p.volume_db = float(SFX_DB.get(sfx, LX_SFX.get(sfx, -10.0)))
	p.pitch_scale = pitch * (1.0 + randf_range(-jitter, jitter))
	p.play()


## The next level-up sting (they take turns, climbing).
func level_up() -> void:
	if muted or _stings.is_empty():
		return
	_stings[_sting_i % _stings.size()].play()
	_sting_i += 1


## Starts the run track from its opening.
func start_music() -> void:
	_run_time = 0.0
	_sting_i = 0
	if muted:
		return
	_track.stop()
	_track.play(0.0)
	_music_on = true


func stop_music() -> void:
	_track.stop()
	_music_on = false


## Every step of play: the run track follows the run time (phrases hand over at its bar lines).
func step(run_time: float) -> void:
	_run_time = run_time
	if _music_on:
		_track.step(run_time)


## Pauses or resumes every sound (the arcade's pause, the pick cards keep the music).
func set_paused(on: bool) -> void:
	for n in get_children():
		if n is AudioStreamPlayer:
			(n as AudioStreamPlayer).stream_paused = on
	for n in _track.get_children():
		if n is AudioStreamPlayer:
			(n as AudioStreamPlayer).stream_paused = on


## Run track time in seconds for the shard grid (on its beats), -1 when not playing.
func music_clock() -> float:
	return _track.clock() if _music_on else -1.0


## The run track's part ("", "night", "light").
func music_part() -> String:
	return _track.part() if _music_on else ""


## Semitones that move a D harmonic minor pitch into the run track's key (settings_fx.gd key_shift).
func key_shift(midi: int) -> int:
	match music_part():
		"night":
			return -1 if midi % 12 == 4 else 0
		"light":
			return 1 if midi % 12 in [5, 10, 0] else 0
	return 0


## The arcade's bus `name`, sent to Master, at the volume and mute of the game's bus `like`.
func _bus(name: String, like: String) -> void:
	var idx := AudioServer.get_bus_index(name)
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, name)
		AudioServer.set_bus_send(idx, "Master")
	var src := AudioServer.get_bus_index(like)
	AudioServer.set_bus_volume_db(idx, AudioServer.get_bus_volume_db(src) if src >= 0 else 0.0)
	AudioServer.set_bus_mute(idx, AudioServer.is_bus_mute(src) if src >= 0 else false)


func _player(stream: AudioStream, bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = bus
	p.max_polyphony = 4
	p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(p)
	return p
