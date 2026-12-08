class_name LxAmbientSounds
extends Node
## Bell Isle's night in sound (N3, 2026-12-04: "make the atmosphere way more ambient").
## - The exploring music sits lower (EXPLORE_DB) and rests: after PLAY_S of music it fades out for REST_S, so the room's
##   ambience bed carries the quiet; a foe within DANGER_R of Wick (or the overworld's combat layer) brings it straight
##   back. Boss and Keeper cues are never touched. No stream is stopped or restarted (volume only).
## - The ambience bed is lifted (AMB_LIFT_OUT / AMB_LIFT_IN dB) so it is heard under the music.
## - Now and then a distant one-shot on the ambience bus (so the Ambience slider and the indoor muffle apply): a far
##   bell, an owl, a gust outdoors; floorboards indoors; drips in the cellar and vault (stereo baked into the files).
## Applies on island 1 only, in the demo and the full game. Writes LxAudioMix.explore_bed_db / ambience_bed_db, which
## LxAudioService adds to its music and ambience volumes; both go back to 0 the moment this is inactive.
## Knobs: EXPLORE_DB, PLAY_S, REST_S, AMB_LIFT_OUT, AMB_LIFT_IN, ONESHOT_DB, the GAP_* intervals.

const EXPLORE_DB: float = -4.0
const PLAY_S: Vector2 = Vector2(75.0, 110.0)
const REST_S: Vector2 = Vector2(35.0, 60.0)
const FADE_OUT_S: float = 8.0
const FADE_IN_S: float = 6.0
const DANGER_R: float = 150.0
const AMB_LIFT_OUT: float = 3.0
const AMB_LIFT_IN: float = 4.0
const ONESHOT_DB: float = 6.0
const BASE_AMBIENCE_DB: float = -12.0 # LxAudioService.BASE_AMBIENCE_DB
const ARRIVE_QUIET_S: float = 6.0
const GAP_OUT: Vector2 = Vector2(20.0, 45.0)
const GAP_HOUSE: Vector2 = Vector2(18.0, 40.0)
const GAP_CELLAR: Vector2 = Vector2(10.0, 25.0)
const DIR: String = "res://luxel/audio/ambience/"
const SET_OUT: Array[String] = ["n3_far_bell", "n3_owl_1", "n3_owl_2", "n3_wind_gust_1", "n3_wind_gust_2", "n3_owl_1", "n3_wind_gust_1"]
const SET_HOUSE: Array[String] = ["n3_creak_1", "n3_creak_2", "n3_creak_3", "n3_creak_1", "n3_far_bell", "n3_wind_gust_2"]
const SET_CELLAR: Array[String] = ["n3_drip_1", "n3_drip_2", "n3_drip_1", "n3_creak_3"]
const CELLARS: Array[String] = ["manor_r10a", "manor_r10b", "manor_r3"]

var _rng := RandomNumberGenerator.new()
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _cursor: int = 0
var _region_key: String = ""
var _group: String = ""
var _since_arrive: float = 0.0
var _gap: float = 12.0
var _last_shot: String = ""
var _music_gain: float = 1.0
var _phase: int = 0 # 0 playing, 1 resting
var _phase_t: float = 0.0
var _phase_len: float = 90.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	for i: int in range(2):
		var p := AudioStreamPlayer.new() # plain player: this node lives under a CanvasLayer; the files carry their own pan
		p.bus = "LxAmbience"
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_players.append(p)


func _exit_tree() -> void:
	LxAudioMix.explore_bed_db = 0.0
	LxAudioMix.ambience_bed_db = 0.0


func _process(delta: float) -> void:
	var host: CanvasLayer = get_parent() as CanvasLayer
	var active: bool = host != null and host.visible and Lx.state != null and is_instance_valid(Lx.state) \
		and Lx.state.island_id == 1 and Lx.audio != null and is_instance_valid(Lx.audio)
	if not active:
		LxAudioMix.explore_bed_db = 0.0
		LxAudioMix.ambience_bed_db = 0.0
		_region_key = ""
		_group = ""
		return
	var key: String = "%d:%s" % [Lx.state.island_id, Lx.state.region_id]
	var indoor: bool = Lx.world != null and is_instance_valid(Lx.world) and bool(Lx.world.get("is_dungeon"))
	if key != _region_key:
		_region_key = key
		_since_arrive = 0.0
		_gap = _rng.randf_range(ARRIVE_QUIET_S + 4.0, ARRIVE_QUIET_S + 16.0)
	if Lx.audio.current_track_group != _group: # a new cue (overworld -> Manor) starts with its music; room to room doesn't
		_group = Lx.audio.current_track_group
		_phase = 0
		_phase_t = 0.0
		_phase_len = _rng.randf_range(PLAY_S.x, PLAY_S.y)
	if Lx.audio.is_paused:
		_apply(indoor)
		return
	_since_arrive += delta
	_tick_music(delta)
	_apply(indoor)
	_tick_oneshots(delta, indoor)


func _boss_cue() -> bool:
	var g: String = Lx.audio.current_track_group
	return g.is_empty() or g == "silence" or bool(Lx.audio.call("_is_boss_cue", g))


func _danger_near() -> bool:
	if Lx.audio.combat_blend > 0.02:
		return true
	if Lx.world == null or not is_instance_valid(Lx.world) or not Lx.world.has_method("get_enemies") or Lx.player == null:
		return false
	var wp: Vector2 = (Lx.player as Node2D).global_position if Lx.player is Node2D else Vector2(-1e6, -1e6)
	for e: Variant in (Lx.world.call("get_enemies") as Array):
		if e is LxEnemyBrain and is_instance_valid(e) and (e as LxEnemyBrain).is_alive():
			if (e as Node2D).global_position.distance_squared_to(wp) < DANGER_R * DANGER_R:
				return true
	return false


func _tick_music(dt: float) -> void:
	if _danger_near() or _boss_cue():
		_phase = 0
		_phase_t = 0.0
		_music_gain = move_toward(_music_gain, 1.0, dt / 1.5)
		return
	_phase_t += dt
	if _phase_t >= _phase_len:
		_phase = 1 - _phase
		_phase_t = 0.0
		_phase_len = _rng.randf_range(REST_S.x, REST_S.y) if _phase == 1 else _rng.randf_range(PLAY_S.x, PLAY_S.y)
	_music_gain = move_toward(_music_gain, 0.0 if _phase == 1 else 1.0, dt / (FADE_OUT_S if _phase == 1 else FADE_IN_S))


func _apply(indoor: bool) -> void:
	if _boss_cue():
		LxAudioMix.explore_bed_db = 0.0
	else:
		var g: float = sin(clampf(_music_gain, 0.0, 1.0) * PI * 0.5)
		var rest_db: float = linear_to_db(maxf(g, 0.0001))
		LxAudioMix.explore_bed_db = lerpf(EXPLORE_DB + rest_db, 0.0, clampf(Lx.audio.combat_blend, 0.0, 1.0))
	LxAudioMix.ambience_bed_db = AMB_LIFT_IN if indoor else AMB_LIFT_OUT


func _tick_oneshots(dt: float, indoor: bool) -> void:
	if _since_arrive < ARRIVE_QUIET_S or _boss_cue() or _danger_near():
		return
	if Lx.ui != null and Lx.ui.has_method("is_modal_open") and bool(Lx.ui.call("is_modal_open")):
		return
	_gap -= dt
	if _gap > 0.0:
		return
	var cellar: bool = CELLARS.has(Lx.state.region_id)
	var pool: Array[String] = SET_CELLAR if cellar else (SET_HOUSE if indoor else SET_OUT)
	var gaps: Vector2 = GAP_CELLAR if cellar else (GAP_HOUSE if indoor else GAP_OUT)
	_gap = _rng.randf_range(gaps.x, gaps.y)
	var id: String = pool[_rng.randi_range(0, pool.size() - 1)]
	if id == _last_shot:
		id = pool[(pool.find(id) + 1) % pool.size()]
	_last_shot = id
	var st: AudioStream = _stream(id)
	if st == null:
		return
	var p: AudioStreamPlayer = _players[_cursor]
	_cursor = (_cursor + 1) % _players.size()
	p.stream = st
	p.pitch_scale = _rng.randf_range(0.96, 1.03)
	p.volume_db = BASE_AMBIENCE_DB + LxAudioMix.ambience_bed_db + ONESHOT_DB + _rng.randf_range(-1.5, 0.5)
	p.play()


func _stream(id: String) -> AudioStream:
	if _streams.has(id):
		return _streams[id] as AudioStream
	var path: String = DIR + id + ".ogg"
	var st: AudioStream = load(path) as AudioStream if ResourceLoader.exists(path) else null
	_streams[id] = st
	return st
