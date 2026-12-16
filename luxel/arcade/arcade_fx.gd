extends Node
## The Arcade's sound desk. Every effect, the level-up stings and the night's music play on two buses of the Arcade's
## own, so the main game's pause filter never reaches them. A crowded night is thinned three ways: a minimum gap per
## sound id, a cap on starts inside a short window (priority ids skip it), and a duck on any id that fires very fast.

const MUSIC := preload("res://luxel/arcade/world/arcade_music.gd")

const BUS_MUSIC := "LxArcadeMusic"
const BUS_SFX := "LxArcadeSfx"
const SFX_DIR := "res://luxel/audio/sfx/"
const COIN_DIR := "res://luxel/arcade/audio/"
const ARCADE_MUSIC_DIR := "res://luxel/arcade/audio/music/"
const MUSIC_STINGS := {
	"boss": "arcade_sting_boss",
	"dawn": "arcade_sting_dawn",
	"gameover": "arcade_sting_gameover",
}
const MUSIC_STING_DB := -4.5
const LIMIT_STARTS := 10 ## starts allowed inside one LIMIT_WINDOW
const LIMIT_WINDOW := 0.1 ## s
const CROWD_MAX_DB := 9.0
const CROWD_FREE_RATE := 3.0 ## starts a second one id may make before it ducks
const CROWD_DECAY := 2.0 ## the rate meter's fall per second (exponential)
const CROWD_STEP := 2.0 ## each start adds this to the meter
const CROWD_DB_PER_DOUBLE := 3.0
const VOICES := 4
const STING_DB := -5.0

## id -> [luxel stem, dB]. Levels are starting points to set by ear.
const SOUNDS := {
	"shoot": ["bolt_fire", -16.0], "hit": ["d4h_bolt_hit", -8.0], "kill": ["e5_kill_pop", -6.0],
	"hurt": ["wick_hurt", -2.0], "pick": ["ui_confirm_2", -8.0], "tab": ["ui_move_2", -10.0],
	"crack": ["crystal_clank_2", -14.0], "pause": ["ui_pause_2", -16.0], "snuff": ["star_snuff", -18.0],
	"snuffer_spawn": ["snuffer_gulp", -25.0], "snuffer_pop": ["cuckoo_pop", -17.0],
	"snuffer_clatter": ["toll_coin_clink", -21.0],
	"owl_hoot": ["owl_lock", -15.0], "owl_whoosh": ["owl_dive", -12.5], "owl_wingbeat": ["wings_glide", -14.5],
	"owl_thud": ["lantern_land", -22.0], "owl_ruffle": ["wing_gale", -22.0], "owl_puff": ["spore_pop_2", -17.0],
	"owl_squawk": ["owl_lock_2", -26.0],
	"magpie_chatter": ["magpie_grab", -10.0], "magpie_alarm": ["magpie_drop", -7.5],
	"magpie_squawk": ["magpie_gulp", -22.0], "magpie_laugh": ["magpie_gulp_2", -12.0],
	"star_chime": ["star_ignite", -11.0], "star_home": ["star_constellation", -12.0],
	"toad_block": ["shield_clang", -11.5], "toad_croak": ["marsh_croak", -28.5], "toad_hop": ["lantern_land_2", -17.5],
	"toad_turn": ["folk_chirp_croak", -24.5], "toad_death": ["shield_shatter", -22.0], "toad_whoosh": ["gust_whoosh", -15.0],
	"sporecap_land": ["lantern_land_3", -12.5], "sporecap_swell": ["shield_strain", -22.0],
	"sporecap_puff": ["spore_pop", -16.5], "spore_pop": ["spore_pop_2", -29.5], "sporecap_death": ["e5_kill_pop_2", -19.0],
	"gloam_open": ["hush_pulse", -16.5], "gloam_hush": ["void_hum", -20.5], "gloam_tick": ["e4_roll_tick", -19.5],
	"gloam_hiss": ["hush_pulse_2", -21.0], "gloam_unravel": ["hush_shatter", -16.5],
	"formation": ["bell_war_ring", -7.5], "toll": ["bell_dawn_ring", -21.0], "sting": ["e5_catch_snap", -19.5],
	"ui_move": ["ui_move", -14.0], "ui_confirm": ["ui_confirm", -10.0], "ui_back": ["ui_back", -12.0],
	"ui_pause": ["ui_pause", -12.0], "dash_whoosh": ["dash_whoosh", -13.0], "heart_pickup": ["heart_pickup", -9.0],
	"hub_medal_gold": ["hub_medal_gold", -8.0], "seal_break": ["seal_break", -8.0], "shard_tally": ["shard_tally", -12.0],
	"shard_cascade": ["shard_cascade", -12.0], "crystal_clank": ["crystal_clank", -16.0],
}
const COINS := {"coin": -16.0, "coin_hi": -18.0, "coin_bag": -13.0}
## Level-up stings: one sample climbing a step each time (pitch ratios), taking turns.
const STING_STEM := "e5_learn"
const STING_PITCHES: Array[float] = [1.0, 1.1225, 1.1892]
## Seconds an id must wait after its last start.
const MIN_GAP := {
	"coin": 0.05, "coin_hi": 0.05, "coin_bag": 0.08, "hit": 0.05, "snuffer_pop": 0.1, "kill": 0.06, "shoot": 0.08,
	"toll": 0.1, "sting": 0.1, "crack": 0.1, "ui_move": 0.03, "star_chime": 0.05, "crystal_clank": 0.12,
	"spore_pop": 0.08, "toad_block": 0.08, "owl_puff": 0.08, "snuffer_clatter": 0.1,
}
## Ids that are never held by the start cap and never count toward it.
const PRIORITY := {
	"hurt": true, "seal_break": true, "hub_medal_gold": true, "formation": true, "heart_pickup": true,
	"star_home": true, "shard_tally": true, "shard_cascade": true, "ui_confirm": true, "ui_back": true,
	"ui_pause": true, "dash_whoosh": true,
}

var muted := false
var started_n := 0 ## sounds started since setup
var held_n := 0 ## starts refused by the gap or the cap
var started_by := {} ## id -> starts
var db_by := {} ## id -> summed volume_db of its starts
var asked_n := 0 ## play() calls for a known id while unmuted
var clock_override := -1.0 ## >= 0: the limiter's clock in seconds (checks)

var _players := {} ## id -> AudioStreamPlayer
var _levels := {} ## id -> dB
var _last_start := {} ## id -> usec
var _window := PackedInt64Array() ## start times inside the cap window
var _meter := {} ## id -> [rate, usec of the last update]
var _sting: AudioStreamPlayer
var _sting_turn := 0
var _music_sting: AudioStreamPlayer
var _music_stings := {} ## id -> AudioStream
var _bound_run: Node = null
var _end_sting_played := false
var _music: Node
var _music_on := false
var _run_time := 0.0


func setup() -> void:
	_make_bus(BUS_MUSIC, "LxMusic")
	_make_bus(BUS_SFX, "LxSfx")
	for id: String in SOUNDS:
		var row: Array = SOUNDS[id]
		_add_sound(id, _load(SFX_DIR + str(row[0])), float(row[1]))
	register(COINS, COIN_DIR)
	_sting = AudioStreamPlayer.new()
	_sting.name = "Sting"
	_sting.bus = BUS_MUSIC
	_sting.volume_db = STING_DB
	_sting.stream = _load(SFX_DIR + STING_STEM)
	add_child(_sting)
	_music_sting = AudioStreamPlayer.new()
	_music_sting.name = "MusicSting"
	_music_sting.bus = BUS_MUSIC
	_music_sting.volume_db = MUSIC_STING_DB
	_music_sting.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(_music_sting)
	for sid: String in MUSIC_STINGS:
		var st := _load_music_sting(ARCADE_MUSIC_DIR + str(MUSIC_STINGS[sid]) + ".ogg")
		if st != null:
			_music_stings[sid] = st
	_music = MUSIC.new()
	_music.name = "Music"
	add_child(_music)
	_music.setup(BUS_MUSIC)


## Adds sounds from `dir`: stem -> dB. A stem with no file is skipped.
func register(table: Dictionary, dir: String) -> void:
	for stem: String in table:
		var s := _load(dir.trim_suffix("/") + "/" + stem)
		if s != null:
			_add_sound(stem, s, float(table[stem]))


func has_sound(sfx: String) -> bool:
	return _players.has(sfx)


## Starts `sfx` unless muted, unknown, too soon or over the cap. `jitter` spreads the pitch both ways.
func play(sfx: String, jitter := 0.06, pitch := 1.0, db := 0.0) -> bool:
	if muted or not _players.has(sfx):
		return false
	asked_n += 1
	var now := _now()
	if not _admit(sfx, now):
		held_n += 1
		return false
	var p: AudioStreamPlayer = _players[sfx]
	p.volume_db = float(_levels[sfx]) + db - _crowd(sfx, now)
	p.pitch_scale = maxf(pitch * (1.0 + randf_range(-jitter, jitter)), 0.05)
	p.play()
	started_n += 1
	started_by[sfx] = int(started_by.get(sfx, 0)) + 1
	db_by[sfx] = float(db_by.get(sfx, 0.0)) + p.volume_db
	return true


func level_up() -> void:
	if muted or _sting == null or _sting.stream == null:
		return
	_sting.pitch_scale = STING_PITCHES[_sting_turn % STING_PITCHES.size()]
	_sting_turn += 1
	_sting.play()


func start_music() -> void:
	_bind_run()
	_run_time = 0.0
	_sting_turn = 0
	_end_sting_played = false
	if _music_sting != null:
		_music_sting.stop()
	if muted:
		return
	_music.stop()
	_music.play()
	_music_on = true


func stop_music() -> void:
	_bind_run()
	var was_on := _music_on
	if _music != null:
		_music.stop()
	_music_on = false
	if was_on and not _end_sting_played and _bound_run != null and _bound_run.has_method("dead") and bool(_bound_run.call("dead")):
		_end_sting_played = true
		play_music_sting("dawn" if bool(_bound_run.get("won")) else "gameover")
	elif _music_sting != null:
		_music_sting.stop()


func play_music_sting(id: String) -> bool:
	if muted or _music_sting == null or not _music_stings.has(id):
		return false
	_music_sting.stop()
	_music_sting.stream = _music_stings[id] as AudioStream
	_music_sting.volume_db = MUSIC_STING_DB
	_music_sting.play()
	if id == "boss" and _music != null and _music.has_method("duck"):
		_music.call("duck", 2.6, -5.5)
	return true


func _bind_run() -> void:
	if _bound_run != null and is_instance_valid(_bound_run):
		return
	var p := get_parent()
	if p == null:
		return
	var r := p.get_node_or_null("ArcadeRun")
	if r == null:
		return
	_bound_run = r
	var horde: Variant = r.get("horde")
	if horde != null:
		var bosses_mod: Variant = horde.get("bosses_mod")
		if bosses_mod != null and bosses_mod.has_signal("boss_changed"):
			var sig: Signal = bosses_mod.get("boss_changed")
			if not sig.is_connected(_on_boss_changed):
				sig.connect(_on_boss_changed)


func _on_boss_changed(_id: String, alive: bool) -> void:
	if alive:
		play_music_sting("boss")


func step(run_time: float) -> void:
	_run_time = run_time
	if _music_on:
		_music.step(run_time)


## Pauses or resumes every player the desk owns, the music's included.
func set_paused(on: bool) -> void:
	for c in get_children():
		if c is AudioStreamPlayer:
			(c as AudioStreamPlayer).stream_paused = on
	if _music != null:
		for c in _music.get_children():
			if c is AudioStreamPlayer:
				(c as AudioStreamPlayer).stream_paused = on


func music_clock() -> float:
	return _music.clock() if _music != null and _music_on else -1.0


func music_part() -> String:
	return _music.part() if _music != null and _music_on else ""


## Semitones to move a D-harmonic-minor note into the playing part's scale. Every part the music plays is in D
## harmonic minor, so this is 0; it stays a call so a part in another key can answer here later.
func key_shift(_midi: int) -> int:
	return 0


## The limiter's clock in microseconds.
func _now() -> int:
	return roundi(clock_override * 1.0e6) if clock_override >= 0.0 else Time.get_ticks_usec()


## The duck in dB for one more start of `sfx` at `now` (this start counted).
func _crowd(sfx: String, now: int) -> float:
	var m: Array = _meter.get(sfx, [0.0, now])
	var dt := maxf(float(now - int(m[1])) / 1.0e6, 0.0)
	var rate := float(m[0]) * exp(-CROWD_DECAY * dt) + CROWD_STEP
	_meter[sfx] = [rate, now]
	if rate <= CROWD_FREE_RATE:
		return 0.0
	return minf(CROWD_DB_PER_DOUBLE * log(rate / CROWD_FREE_RATE) / log(2.0), CROWD_MAX_DB)


func _admit(sfx: String, now: int) -> bool:
	var gap := float(MIN_GAP.get(sfx, 0.0))
	if gap > 0.0 and _last_start.has(sfx):
		var since := now - int(_last_start[sfx])
		if since >= 0 and since < roundi(gap * 1.0e6):
			return false
	if not PRIORITY.has(sfx):
		if not _window.is_empty() and _window[_window.size() - 1] > now:
			_window.clear()
		var edge := now - roundi(LIMIT_WINDOW * 1.0e6)
		var keep := PackedInt64Array()
		for t in _window:
			if t > edge:
				keep.append(t)
		_window = keep
		if _window.size() >= LIMIT_STARTS:
			return false
		_window.append(now)
	_last_start[sfx] = now
	return true


func _add_sound(id: String, s: AudioStream, db: float) -> void:
	if s == null:
		return
	var p := AudioStreamPlayer.new()
	p.name = "Sfx_" + id
	p.bus = BUS_SFX
	p.stream = s
	p.max_polyphony = VOICES
	p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(p)
	_players[id] = p
	_levels[id] = db


static func _load(base: String) -> AudioStream:
	for ext in [".ogg", ".wav"]:
		if ResourceLoader.exists(base + ext):
			return load(base + ext) as AudioStream
	return null


static func _load_music_sting(path: String) -> AudioStream:
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path) as AudioStream
	else:
		var abs_p := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_p):
			s = AudioStreamOggVorbis.load_from_file(abs_p)
	if s is AudioStreamOggVorbis:
		s = s.duplicate()
		(s as AudioStreamOggVorbis).loop = false
	return s


static func _make_bus(bus_name: String, copy_from: String) -> void:
	var i := AudioServer.get_bus_index(bus_name)
	if i < 0:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, bus_name)
		AudioServer.set_bus_send(i, "Master")
	var src := AudioServer.get_bus_index(copy_from)
	AudioServer.set_bus_volume_db(i, AudioServer.get_bus_volume_db(src) if src >= 0 else 0.0)
	AudioServer.set_bus_mute(i, AudioServer.is_bus_mute(src) if src >= 0 else false)
