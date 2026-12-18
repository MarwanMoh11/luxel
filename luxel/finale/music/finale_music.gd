class_name LxFinaleMusic
extends Node
## Original anime-climax soundtrack controller for "The Hollow under the Bell" (FINALE2).
## Manages all finale Ogg Vorbis cues on a dedicated LxFinaleMusic bus at 160 BPM (1 bar = 1.500 s),
## supports sample-accurate native loops, bar-locked crossfades (with phrase-locked carry for
## battle <-> sky/first_flight), one-shot chaining, silent holds, and clean LxMusic suspension.

signal bar_hit(bar_index: int, cue: String)
signal beat_hit(beat_in_bar: int, bar_index: int, cue: String)
signal cue_changed(from_cue: String, to_cue: String, at_bar: int)
signal cue_finished(cue: String)

const DIR: String = LxFinaleCues.DIR
const BUS_FINALE: String = "LxFinaleMusic"
const BUS_GAME_MUSIC: String = "LxMusic"

const BPM: float = LxFinaleCues.BPM
const BEAT_S: float = LxFinaleCues.BEAT_S
const BAR_S: float = LxFinaleCues.BAR_S
const PULL_HANG_S: float = LxFinaleCues.PULL_HANG_S
const PULL_SNAP_S: float = LxFinaleCues.PULL_SNAP_S
const REUNITE_LOCK_S: float = LxFinaleCues.REUNITE_LOCK_S
const REUNITE_LIFT_S: float = LxFinaleCues.REUNITE_LIFT_S
const FUSION_HIT_S: float = LxFinaleCues.FUSION_HIT_S
const FUSION_BURST_S: float = LxFinaleCues.FUSION_BURST_S
const ESCAPE_LAUNCH_S: float = LxFinaleCues.ESCAPE_LAUNCH_S
const ESCAPE_SKY_S: float = LxFinaleCues.ESCAPE_SKY_S
const ESCAPE_COUGH_S: float = LxFinaleCues.ESCAPE_COUGH_S
const ESCAPE_WINGBEAT_S: float = LxFinaleCues.ESCAPE_WINGBEAT_S
const COST_CATCH_S: float = LxFinaleCues.COST_CATCH_S
const COST_PULSE_S: float = LxFinaleCues.COST_PULSE_S
const AFTERIMAGE_TOLL_S: float = LxFinaleCues.AFTERIMAGE_TOLL_S
const HOME_DAWN_S: float = LxFinaleCues.HOME_DAWN_S

const BASE_DB: float = -5.0               # matches LxAudioService.BASE_MUSIC_DB
const SILENT_DB: float = -80.0
const PAUSE_DUCK_DB: float = -6.0
const LIFT_DB: float = 3.0                 # his ask: the finale music over the gunshots (LxFinale.SHOT_TRIM_DB)
const OPEN_LP_HZ: float = 20000.0
const PAUSE_LP_HZ: float = 520.0
const DEFAULT_XFADE_LOOP_S: float = BEAT_S # 0.375 s (1 beat) equal-power crossfade
const DEFAULT_XFADE_HIT_S: float = 0.08    # crisp downbeat transition into one-shots/hits

const CUES: PackedStringArray = LxFinaleCues.CUES
const CUE_META: Dictionary = LxFinaleCues.CUE_META
const PHRASE_LOCKED_PAIRS: Array = LxFinaleCues.PHRASE_LOCKED_PAIRS

static var current: LxFinaleMusic = null

var _bus_idx: int = -1
var _lowpass: AudioEffectLowPassFilter = null
var _decks: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _deck: int = 0

var _cue: String = ""
var _pending: String = ""
var _pending_xfade_s: float = -1.0
var _active: bool = false
var _stopping: bool = false
var _silencing: bool = false
var _master_gain: float = 1.0
var _fade_rate: float = 10.0

var _xfade: float = 1.0
var _xfade_dur: float = DEFAULT_XFADE_LOOP_S
var _out_trim_db: float = 0.0

var _duck_t: float = 0.0
var _duck_target_db: float = 0.0
var _duck_cur_db: float = 0.0

var _cue_pos_s: float = 0.0
var _use_audio_clock: bool = false
var _last_driver_pos: float = -1.0
var _last_bar: int = -1
var _last_beat_total: int = -1
var _last_switch_bar: int = -1
var _finished_emitted: bool = false

# Game music suspension state
var _suspended: bool = false
var _saved_music_mute: bool = false
var _saved_music_db: float = 0.0
var _last_seen_music_db: float = 0.0
var _paused_players: Array[Node] = []


static func has_cue(cue: String) -> bool:
	return LxFinaleCues.has_cue(cue)


static func ensure(parent: Node = null) -> LxFinaleMusic:
	if current != null and is_instance_valid(current):
		return current
	var host: Node = parent
	if host == null and Lx.root != null and is_instance_valid(Lx.root):
		host = Lx.root
	if host == null and Lx.world != null and is_instance_valid(Lx.world):
		host = Lx.world
	var inst := LxFinaleMusic.new()
	inst.name = "LxFinaleMusic"
	if host != null:
		host.add_child(inst)
	current = inst
	return inst


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if current == null or not is_instance_valid(current):
		current = self
	_setup_bus()
	_setup_decks()
	preload_all()


func _exit_tree() -> void:
	_restore_game_music()
	if current == self:
		current = null


func preload_all() -> void:
	for cue_id: String in CUES:
		_load_cue_stream(cue_id)


func play(cue: String, fade_in_s: float = 0.08) -> void:
	var cid: String = LxFinaleCues.resolve(cue)
	if cid.is_empty():
		push_warning("LxFinaleMusic: unknown cue '%s'" % cue)
		return
	var st: AudioStream = _load_cue_stream(cid)
	if st == null:
		push_warning("LxFinaleMusic: missing stream for cue '%s'" % cid)
		return
	_suspend_game_music()
	var prev_cue: String = _cue
	_cue = cid
	_pending = ""
	_pending_xfade_s = -1.0
	_active = true
	_stopping = false
	_silencing = false
	_finished_emitted = false
	_cue_pos_s = 0.0
	_use_audio_clock = false
	_last_driver_pos = -1.0
	_last_bar = 0
	_last_beat_total = 0

	if prev_cue.is_empty() or fade_in_s <= 0.01:
		for d: AudioStreamPlayer in _decks:
			if d.playing:
				d.stop()
		_deck = 0
		_xfade = 1.0
		_master_gain = 0.0 if fade_in_s > 0.005 else 1.0
		_fade_rate = 1.0 / maxf(fade_in_s, 0.005)
		_start_deck(_deck, st, 0.0)
	else:
		_out_trim_db = LxFinaleCues.trim_db(prev_cue)
		_deck = 1 - _deck
		_xfade = 0.0
		_xfade_dur = maxf(fade_in_s, 0.02)
		_master_gain = 1.0
		_start_deck(_deck, st, 0.0)

	_apply_volumes()
	cue_changed.emit(prev_cue, _cue, 0)
	bar_hit.emit(0, _cue)
	beat_hit.emit(0, 0, _cue)


func to(cue: String, xfade_s: float = -1.0) -> void:
	var cid: String = LxFinaleCues.resolve(cue)
	if cid.is_empty():
		push_warning("LxFinaleMusic: unknown cue '%s'" % cue)
		return
	if not _active or _stopping or _silencing or _cue.is_empty():
		play(cid, xfade_s if xfade_s > 0.0 else 0.08)
		return
	if cid == _cue and _pending.is_empty():
		return
	_load_cue_stream(cid)
	_pending = cid
	_pending_xfade_s = xfade_s


func silence(fade_s: float = 0.5) -> void:
	## Fades the active finale cue to silence while KEEPING normal LxMusic suspended.
	_suspend_game_music()
	_pending = ""
	_pending_xfade_s = -1.0
	if not _active or _cue.is_empty():
		_finish_silence()
		return
	if fade_s <= 0.01:
		_finish_silence()
		return
	_stopping = false
	_silencing = true
	_fade_rate = 1.0 / maxf(fade_s, 0.02)


func stop(fade_s: float = 0.6) -> void:
	_pending = ""
	_pending_xfade_s = -1.0
	_silencing = false
	if not _active:
		_restore_game_music()
		return
	if fade_s <= 0.01:
		_finish_stop()
		return
	_stopping = true
	_fade_rate = 1.0 / maxf(fade_s, 0.02)


func duck(secs: float, db: float = -5.5) -> void:
	_duck_t = maxf(_duck_t, secs)
	_duck_target_db = minf(_duck_target_db, db)


func current_cue() -> String:
	return _cue if _active and not _stopping and not _silencing else ""

func pending_cue() -> String:
	return _pending

func is_active() -> bool:
	return _active

func current_bar() -> int:
	if not _active or _cue.is_empty():
		return 0
	var bars: int = cue_bars(_cue)
	var b: int = int(floor(_cue_pos_s / BAR_S))
	return posmod(b, bars) if LxFinaleCues.is_loop(_cue) else clampi(b, 0, maxi(bars - 1, 0))

func current_beat() -> float:
	return fposmod(_cue_pos_s / BEAT_S, 4.0) if _active and not _cue.is_empty() else 0.0

func total_beats() -> float:
	return _cue_pos_s / BEAT_S if _active and not _cue.is_empty() else 0.0

func bar_progress() -> float:
	return fposmod(_cue_pos_s, BAR_S) / BAR_S if _active and not _cue.is_empty() else 0.0

func cue_length_s(cue: String) -> float:
	return LxFinaleCues.length_s(cue)

func cue_bars(cue: String) -> int:
	return LxFinaleCues.bars(cue)

func last_switch_bar() -> int:
	return _last_switch_bar

func is_game_music_suspended() -> bool:
	return _suspended


func _process(delta: float) -> void:
	if _suspended and not _active:
		_sync_bus_and_guard()
		return
	if not _active:
		return
	_sync_bus_and_guard()
	var dt: float = clampf(delta, 0.0, 0.1)

	if _duck_t > 0.0:
		_duck_t = maxf(_duck_t - dt, 0.0)
		if _duck_t <= 0.0:
			_duck_target_db = 0.0
	var duck_rate: float = 36.0 if _duck_target_db < _duck_cur_db else 8.0
	_duck_cur_db = move_toward(_duck_cur_db, _duck_target_db, dt * duck_rate)

	if _stopping:
		_master_gain = move_toward(_master_gain, 0.0, dt * _fade_rate)
		if _master_gain <= 0.001:
			_finish_stop()
			return
	elif _silencing:
		_master_gain = move_toward(_master_gain, 0.0, dt * _fade_rate)
		if _master_gain <= 0.001:
			_finish_silence()
			return
	elif _master_gain < 1.0:
		_master_gain = move_toward(_master_gain, 1.0, dt * _fade_rate)

	if _xfade < 1.0:
		_xfade = minf(_xfade + dt / maxf(_xfade_dur, 0.01), 1.0)
		if _xfade >= 1.0:
			var prev_d: AudioStreamPlayer = _decks[1 - _deck]
			if prev_d.playing:
				prev_d.stop()

	_advance_clock(dt)
	_apply_volumes()


func _advance_clock(dt: float) -> void:
	var cue_len: float = cue_length_s(_cue)
	if cue_len <= 0.0:
		return
	var is_loop: bool = LxFinaleCues.is_loop(_cue)
	var prev_pos: float = _cue_pos_s
	var active_p: AudioStreamPlayer = _decks[_deck]
	var driver_is_live: bool = AudioServer.get_driver_name() != "Dummy" and active_p != null and active_p.playing

	if driver_is_live:
		var raw_pos: float = active_p.get_playback_position()
		if _last_driver_pos >= 0.0 and absf(raw_pos - _last_driver_pos) > 0.0001:
			_use_audio_clock = true
		_last_driver_pos = raw_pos
		if _use_audio_clock:
			var mix_t: float = AudioServer.get_time_since_last_mix()
			var lat_t: float = AudioServer.get_output_latency()
			var adj: float = maxf(0.0, raw_pos + mix_t - lat_t)
			_cue_pos_s = fposmod(adj, cue_len) if is_loop else minf(adj, cue_len)
		else:
			_cue_pos_s = _cue_pos_s + dt if is_loop else minf(_cue_pos_s + dt, cue_len)
	else:
		_cue_pos_s = _cue_pos_s + dt if is_loop else minf(_cue_pos_s + dt, cue_len)

	var bars: int = cue_bars(_cue)
	var prev_bar_raw: int = int(floor(prev_pos / BAR_S))
	var cur_bar_raw: int = int(floor(_cue_pos_s / BAR_S))
	var wrapped: bool = is_loop and (_cue_pos_s + BAR_S * 0.5 < prev_pos or _cue_pos_s >= cue_len)
	if is_loop and _cue_pos_s >= cue_len:
		_cue_pos_s = fposmod(_cue_pos_s, cue_len)
		cur_bar_raw = int(floor(_cue_pos_s / BAR_S))

	var crossed_bar: bool = wrapped or (cur_bar_raw > prev_bar_raw)
	var one_shot_done: bool = (not is_loop) and (_cue_pos_s >= cue_len - 0.0001 or (driver_is_live and not active_p.playing and prev_pos > BAR_S * 0.5))

	if not _pending.is_empty() and not _stopping and not _silencing:
		var ready_to_switch: bool = crossed_bar if is_loop else one_shot_done
		if ready_to_switch:
			var next_bar_idx: int = cur_bar_raw % bars if is_loop else bars
			var overshoot: float = fposmod(_cue_pos_s, BAR_S) if is_loop else clampf(_cue_pos_s - cue_len, 0.0, 0.05)
			_execute_bar_switch(next_bar_idx, overshoot)
			return

	if one_shot_done and not _finished_emitted:
		_finished_emitted = true
		var done_cue: String = _cue
		cue_finished.emit(done_cue)
		return

	var now_bar: int = current_bar()
	var now_beat_in_bar: int = int(floor(current_beat())) % 4
	var now_beat_total: int = now_bar * 4 + now_beat_in_bar
	if now_bar != _last_bar:
		_last_bar = now_bar
		bar_hit.emit(now_bar, _cue)
	if now_beat_total != _last_beat_total:
		_last_beat_total = now_beat_total
		beat_hit.emit(now_beat_in_bar, now_bar, _cue)


func _execute_bar_switch(at_bar: int, overshoot_s: float) -> void:
	var prev_cue: String = _cue
	var next_cue: String = _pending
	var req_xfade: float = _pending_xfade_s
	_pending = ""
	_pending_xfade_s = -1.0

	var st: AudioStream = _load_cue_stream(next_cue)
	if st == null:
		return

	var carry: bool = LxFinaleCues.is_phrase_locked(prev_cue, next_cue)
	var next_len: float = cue_length_s(next_cue)
	var start_pos: float = fposmod(float(at_bar) * BAR_S + overshoot_s, next_len) if carry else clampf(overshoot_s, 0.0, maxf(next_len - 0.01, 0.0))

	_out_trim_db = LxFinaleCues.trim_db(prev_cue)
	_cue = next_cue
	_deck = 1 - _deck
	_xfade = 0.0
	if req_xfade >= 0.0:
		_xfade_dur = maxf(req_xfade, 0.02)
	elif carry or (LxFinaleCues.is_loop(prev_cue) and LxFinaleCues.is_loop(next_cue)):
		_xfade_dur = DEFAULT_XFADE_LOOP_S
	else:
		_xfade_dur = DEFAULT_XFADE_HIT_S

	_cue_pos_s = start_pos
	_use_audio_clock = false
	_last_driver_pos = -1.0
	_finished_emitted = false
	_last_switch_bar = at_bar

	_start_deck(_deck, st, start_pos)
	_apply_volumes()

	var new_bar: int = current_bar()
	_last_bar = new_bar
	_last_beat_total = new_bar * 4
	cue_changed.emit(prev_cue, next_cue, at_bar)
	bar_hit.emit(new_bar, next_cue)
	beat_hit.emit(0, new_bar, next_cue)


func _finish_silence() -> void:
	_active = false
	_stopping = false
	_silencing = false
	_cue = ""
	_pending = ""
	_master_gain = 0.0
	_xfade = 1.0
	for d: AudioStreamPlayer in _decks:
		if d.playing:
			d.stop()
		d.volume_db = SILENT_DB


func _finish_stop() -> void:
	_finish_silence()
	_duck_t = 0.0
	_duck_target_db = 0.0
	_duck_cur_db = 0.0
	_restore_game_music()


func _setup_bus() -> void:
	_bus_idx = AudioServer.get_bus_index(BUS_FINALE)
	if _bus_idx < 0:
		AudioServer.add_bus()
		_bus_idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_bus_idx, BUS_FINALE)
		AudioServer.set_bus_send(_bus_idx, "Master")
	_lowpass = null
	for i: int in range(AudioServer.get_bus_effect_count(_bus_idx)):
		var fx: AudioEffect = AudioServer.get_bus_effect(_bus_idx, i)
		if fx is AudioEffectLowPassFilter:
			_lowpass = fx as AudioEffectLowPassFilter
			break
	if _lowpass == null:
		_lowpass = AudioEffectLowPassFilter.new()
		_lowpass.cutoff_hz = OPEN_LP_HZ
		AudioServer.add_bus_effect(_bus_idx, _lowpass)
	LxAudioMix.ensure_limiter(_bus_idx, -1.2, -1.2, 2.0)


func _setup_decks() -> void:
	for i: int in range(2):
		var d := AudioStreamPlayer.new()
		d.name = "FinaleDeck%d" % i
		d.bus = BUS_FINALE
		d.volume_db = SILENT_DB
		d.process_mode = Node.PROCESS_MODE_ALWAYS
		d.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		add_child(d)
		_decks.append(d)


func _start_deck(idx: int, st: AudioStream, at_s: float) -> void:
	if idx < 0 or idx >= _decks.size():
		return
	var p: AudioStreamPlayer = _decks[idx]
	p.stream = st
	p.play(maxf(at_s, 0.0))


func _apply_volumes() -> void:
	if _decks.size() < 2:
		return
	var paused_now: bool = Lx.audio != null and bool(Lx.audio.is_paused)
	if _lowpass != null:
		_lowpass.cutoff_hz = PAUSE_LP_HZ if paused_now else OPEN_LP_HZ
	var pause_db: float = PAUSE_DUCK_DB if paused_now else 0.0
	var master_w: float = sin(clampf(_master_gain, 0.0, 1.0) * PI * 0.5)
	var in_w: float = sin(clampf(_xfade, 0.0, 1.0) * PI * 0.5) * master_w
	var out_w: float = cos(clampf(_xfade, 0.0, 1.0) * PI * 0.5) * master_w

	var in_p: AudioStreamPlayer = _decks[_deck]
	var out_p: AudioStreamPlayer = _decks[1 - _deck]
	var in_base: float = BASE_DB + LIFT_DB + LxFinaleCues.trim_db(_cue) + _duck_cur_db + pause_db
	var out_base: float = BASE_DB + LIFT_DB + _out_trim_db + _duck_cur_db + pause_db
	in_p.volume_db = in_base + linear_to_db(maxf(in_w, 0.0001)) if in_w > 0.001 else SILENT_DB
	out_p.volume_db = out_base + linear_to_db(maxf(out_w, 0.0001)) if out_w > 0.001 else SILENT_DB


func _suspend_game_music() -> void:
	if _suspended:
		_sync_bus_and_guard()
		return
	_suspended = true
	var music_idx: int = AudioServer.get_bus_index(BUS_GAME_MUSIC)
	if music_idx >= 0:
		_saved_music_mute = AudioServer.is_bus_mute(music_idx)
		_saved_music_db = AudioServer.get_bus_volume_db(music_idx)
		_last_seen_music_db = _saved_music_db
		if _bus_idx >= 0:
			AudioServer.set_bus_volume_db(_bus_idx, _saved_music_db)
			AudioServer.set_bus_mute(_bus_idx, _saved_music_mute)
		AudioServer.set_bus_mute(music_idx, true)
	_pause_game_music_players()


func _sync_bus_and_guard() -> void:
	if not _suspended:
		return
	var music_idx: int = AudioServer.get_bus_index(BUS_GAME_MUSIC)
	if music_idx >= 0:
		var cur_db: float = AudioServer.get_bus_volume_db(music_idx)
		if absf(cur_db - _last_seen_music_db) > 0.01:
			_saved_music_db = cur_db
			_last_seen_music_db = cur_db
			_saved_music_mute = cur_db <= -79.0
			if _bus_idx >= 0:
				AudioServer.set_bus_volume_db(_bus_idx, _saved_music_db)
				AudioServer.set_bus_mute(_bus_idx, _saved_music_mute)
		if not AudioServer.is_bus_mute(music_idx):
			_saved_music_mute = false
			if _bus_idx >= 0:
				AudioServer.set_bus_mute(_bus_idx, false)
			AudioServer.set_bus_mute(music_idx, true)
	_pause_game_music_players(false)


func _pause_game_music_players(full_scan: bool = true) -> void:
	var targets: Array[Node] = []
	if full_scan:
		var root: Node = get_tree().root if is_inside_tree() and get_tree() != null else null
		if root == null:
			return
		for cls: String in ["AudioStreamPlayer", "AudioStreamPlayer2D"]:
			for n: Node in root.find_children("*", cls, true, false):
				targets.append(n)
	elif Lx.audio != null and is_instance_valid(Lx.audio):
		for c: Node in Lx.audio.get_children():
			if c is AudioStreamPlayer or c is AudioStreamPlayer2D:
				targets.append(c)
	for n: Node in targets:
		if n == self or is_ancestor_of(n):
			continue
		if str(n.get("bus")) != BUS_GAME_MUSIC:
			continue
		if bool(n.get("playing")) and not bool(n.get("stream_paused")):
			n.set("stream_paused", true)
			if not _paused_players.has(n):
				_paused_players.append(n)


func _restore_game_music() -> void:
	if not _suspended:
		return
	_suspended = false
	for n: Node in _paused_players:
		if is_instance_valid(n):
			n.set("stream_paused", false)
	_paused_players.clear()
	var music_idx: int = AudioServer.get_bus_index(BUS_GAME_MUSIC)
	if music_idx >= 0 and music_idx < AudioServer.bus_count:
		AudioServer.set_bus_mute(music_idx, _saved_music_mute)


func _load_cue_stream(cue: String) -> AudioStream:
	var cid: String = LxFinaleCues.resolve(cue)
	if cid.is_empty():
		return null
	if _streams.has(cid):
		return _streams[cid] as AudioStream
	var meta: Dictionary = LxFinaleCues.meta(cid)
	if meta.is_empty():
		return null
	var path: String = DIR + str(meta["file"])
	var do_loop: bool = bool(meta["loop"])
	var st: AudioStream = null
	if ResourceLoader.exists(path):
		st = ResourceLoader.load(path) as AudioStream
	if st == null:
		var abs_p: String = ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_p):
			st = AudioStreamOggVorbis.load_from_file(abs_p)
	if st is AudioStreamOggVorbis:
		st = st.duplicate()
		(st as AudioStreamOggVorbis).loop = do_loop
	if st != null:
		_streams[cid] = st
	return st
