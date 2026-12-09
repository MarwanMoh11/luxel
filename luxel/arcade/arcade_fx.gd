extends Node
## The arcade's sound: the jam's sound effects (res://audio/sfx, levels from scripts/game/fx/settings_fx.gd SFX_DB),
## a few of Luxel's own (luxel/audio/sfx: menus, the dash, hearts), the jam's level-up stings and its run track
## (scripts/game/fx/run_music.gd: the Lantern Gothic arc in phrases, ordered by run time). Also the small part of
## settings_fx's API the jam's modules call: play(), music_clock(), key_shift(), sound_gain.
## Everything plays on two buses of its own (LxArcadeMusic, LxArcadeSfx), set from the game's music and sound
## volumes when the arcade opens, so the main game's pause filter never muffles the arcade.
## JUICE (ARCADE_VS_SPEC.md 5.7): a night of 600 foes asks for hundreds of sounds a second, so play() thins them:
## a per-id minimum gap (MIN_GAP), a global limit of LIMIT_STARTS starts per LIMIT_WINDOW (PRIORITY ids skip it),
## and a crowd duck: an id started often in the last half second plays quieter (up to CROWD_MAX_DB down), so a
## dense stream stays a texture instead of a wall. Measured numbers: docs/fullgame/arcade/JUICE.md.

const RunMusic := preload("res://scripts/game/fx/run_music.gd")
const SFX_DIR := "res://audio/sfx/"
const LX_SFX_DIR := "res://luxel/audio/sfx/"
const ARCADE_SFX_DIR := "res://luxel/arcade/audio/" ## JUICE's own (docs/fullgame/arcade/juice_sfx.py)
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
		"heart_pickup": -9.0, "hub_medal_gold": -8.0, "seal_break": -8.0, "shard_tally": -12.0,
		"shard_cascade": -12.0, "crystal_clank": -16.0}
## JUICE's coins: Kenney handleCoins tuned to D6 / A6, the bag to A5.
const ARCADE_SFX := {"coin": -16.0, "coin_hi": -18.0, "coin_bag": -13.0}
## Seconds an id waits before it may start again (ARCADE_VS_SPEC.md 5.7). Ids not listed: no gap.
const MIN_GAP := {"coin": 0.05, "coin_hi": 0.05, "coin_bag": 0.08, "hit": 0.05, "snuffer_pop": 0.1, "kill": 0.06,
		"shoot": 0.08, "toll": 0.1, "sting": 0.1, "crack": 0.1, "ui_move": 0.03, "star_chime": 0.05,
		"crystal_clank": 0.12, "spore_pop": 0.08, "toad_block": 0.08, "owl_puff": 0.08, "snuffer_clatter": 0.1}
## Never held back by the global limit (they still keep their own gap).
const PRIORITY := {"hurt": true, "seal_break": true, "hub_medal_gold": true, "formation": true, "heart_pickup": true,
		"star_home": true, "shard_tally": true, "shard_cascade": true, "ui_confirm": true, "ui_back": true,
		"ui_pause": true, "dash_whoosh": true}
const LIMIT_STARTS := 10 ## at most this many starts...
const LIMIT_WINDOW := 0.1 ## ...per this many seconds (real time), PRIORITY ids aside
const CROWD_FREE := 3.0 ## starts per second an id may make before it ducks
const CROWD_DB_PER_DOUBLING := 3.0
const CROWD_MAX_DB := 9.0
const CROWD_DECAY := 2.0 ## the rate meter's fall per second (exponential, 1/s)
const STINGS: Array[String] = ["levelup_1", "levelup_2", "levelup_3"] # climb D6, E6, F6 (the jam's)

var sound_gain := 1.0 ## the jam's modules read it (shard_audio)
var muted := false ## checks: no sound at all
var _sfx := {} # name -> AudioStreamPlayer
var _stings: Array[AudioStreamPlayer] = []
var _sting_i := 0
var _track: RunMusic
var _music_on := false
var _run_time := 0.0
var _extra_db := {} # name -> dB of the sounds the streams registered (register)
var _last_us := {} # name -> Time.get_ticks_usec() of its last start
var _rate := {} # name -> [starts per second (decaying), usec when last updated]
var _window: PackedInt64Array = PackedInt64Array() # start times (usec) inside the limiter's window
var started_n := 0 ## sounds started since setup (JUICE's check reads these)
var held_n := 0 ## sounds a gap or the limit held back
var started_by := {} ## id -> sounds started since setup (JUICE's check reports the busiest)
var db_by := {} ## id -> the sum of its starts' volume_db (INTEGRATE's sound measure: mean level = db_by / started_by)
var asked_n := 0 ## play() calls for a known id while unmuted (started + held)
## Checks: when >= 0, the limiter's clock (seconds) instead of real time, so a night stepped faster than real time
## is thinned as it would be live (arcade_juice_check sets it to the run time every step).
var clock_override := -1.0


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
	register(ARCADE_SFX, ARCADE_SFX_DIR)
	for s: String in STINGS:
		if ResourceLoader.exists(MUSIC_DIR + s + ".wav"):
			var p := _player(load(MUSIC_DIR + s + ".wav") as AudioStream, BUS_MUSIC)
			p.volume_db = MUSIC_DB
			_stings.append(p)
	_track = RunMusic.new()
	add_child(_track)
	_track.setup(BUS_MUSIC)


## Plays a sound effect by name at `pitch` with a random jitter; unknown names are ignored. `db` is added to its
## level. Returns false when the id's gap or the global limit held it back (or it is muted or unknown).
func play(sfx: String, jitter := 0.06, pitch := 1.0, db := 0.0) -> bool:
	if muted or not _sfx.has(sfx):
		return false
	asked_n += 1
	var now := _now()
	if not _admit(sfx, now):
		held_n += 1
		return false
	var p: AudioStreamPlayer = _sfx[sfx]
	p.volume_db = float(SFX_DB.get(sfx, LX_SFX.get(sfx, _extra_db.get(sfx, -10.0)))) + db - _crowd(sfx, now)
	p.pitch_scale = pitch * (1.0 + randf_range(-jitter, jitter))
	p.play()
	started_n += 1
	started_by[sfx] = int(started_by.get(sfx, 0)) + 1
	db_by[sfx] = float(db_by.get(sfx, 0.0)) + p.volume_db
	return true


func _now() -> int:
	return Time.get_ticks_usec() if clock_override < 0.0 else int(clock_override * 1000000.0)


## True if `sfx` may start now: its own gap has passed and (unless PRIORITY) the window has room. Counts it.
func _admit(sfx: String, now: int) -> bool:
	var gap: float = float(MIN_GAP.get(sfx, 0.0))
	if gap > 0.0 and _last_us.has(sfx):
		var since := now - int(_last_us[sfx])
		if since >= 0 and since < int(gap * 1000000.0): # a clock that went back (a new checked night) never holds
			return false
	if not _window.is_empty() and _window[_window.size() - 1] > now:
		_window.clear()
	var edge := now - int(LIMIT_WINDOW * 1000000.0)
	var k := 0
	while k < _window.size() and _window[k] < edge:
		k += 1
	if k > 0:
		_window = _window.slice(k)
	if not PRIORITY.has(sfx):
		if _window.size() >= LIMIT_STARTS:
			return false
		_window.append(now)
	_last_us[sfx] = now
	return true


## dB to take off `sfx` for how often it has started lately (counts this start).
func _crowd(sfx: String, now: int) -> float:
	var r := 0.0
	if _rate.has(sfx):
		var e: Array = _rate[sfx]
		r = float(e[0]) * exp(-CROWD_DECAY * float(maxi(now - int(e[1]), 0)) / 1000000.0)
	r += CROWD_DECAY # one start adds 1/s of rate per 1/CROWD_DECAY s of memory
	_rate[sfx] = [r, now]
	if r <= CROWD_FREE:
		return 0.0
	return minf(CROWD_DB_PER_DOUBLING * log(r / CROWD_FREE) / log(2.0), CROWD_MAX_DB)


## Adds a stream's own sounds: `table` = file stem -> dB, looked up in `dir` (.wav, then .ogg) on the arcade's sfx
## bus. Names already known keep their first file and level. Then play() takes them like any other.
func register(table: Dictionary, dir: String) -> void:
	for sfx: String in table:
		if _sfx.has(sfx):
			continue
		for ext: String in [".wav", ".ogg"]:
			if ResourceLoader.exists(dir + sfx + ext):
				_sfx[sfx] = _player(load(dir + sfx + ext) as AudioStream, BUS_SFX)
				_extra_db[sfx] = float(table[sfx])
				break


## True if a sound of that name is loaded (a stream may fall back to another one).
func has_sound(sfx: String) -> bool:
	return _sfx.has(sfx)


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
