class_name LxSpookyLook
extends RefCounted
## D5 spooky night (2026-12-05, Marwan's trial after the D5 dark test; docs/fullgame/compete/work/D5_DARKTEST.md).
## Bell Isle's night look only (the darkness layer's demo lighting: demo and full game). ONE switch to revert:
## luxel/data/look.json "enabled": false (or `-- spooky=0` at launch) and the shader is exactly the old look.
## Levels: outdoors exploring `spooky_outdoor` (2), interiors `spooky_indoor` (1), the Curfew Keeper's moments
## `spooky_keeper` (3: a Keeper awake in the room, or the demo's finale hunt). `-- spooky=N` forces one level.
## Foes keep their rims and eye glints at full strength (accent 1.0); near an engaged foe the dark eases (fight_*).
## The Keeper never eases the dark and never changes the level by distance: the look must not ease or harden him.

const DATA_PATH: String = "res://luxel/data/look.json"
const BLEND_PER_S: float = 1.2      # level change per second (a door into a lit room eases over ~1 s)
const FIGHT_R: float = 100.0        # px round an engaged foe where the dark eases
const FIGHT_NEAR: float = 220.0     # foes engaged within this of Wick count
const FIGHT_EASE_PER_S: float = 1.6
const MAX_FOES: int = 4

static var force_level: int = -1 # a capture sets 0..3; -1 = data / command line
static var fight_off: bool = false # a capture compares the fight easing off/on
static var _arg_level: int = -2  # -2 unread, -1 none, 0..3 forced by `-- spooky=N`
static var _data: Dictionary = {}
static var _data_read: bool = false
static var _cur: float = -1.0     # the blended level now
static var _fight: float = 0.0
static var _foes: PackedVector4Array = PackedVector4Array()

# Per level: pool (lantern radius x), soft (extra falloff power), ragged (edge wobble), flick (radius flicker),
# ambient (shadow brightness x), accent (how much tells/rims/eyes keep their old floor, 1 = all), cold (blue-black
# grade outside), fog (drifting fog through the pool edge), vig (vignette), lamp (other lights' strength x),
# shade (the least darkness anywhere outside a light pool, lit places 85% of it). Level 0 = no change.
const KEYS: Array[String] = ["pool", "soft", "ragged", "flick", "ambient", "accent", "cold", "fog", "vig", "lamp", "shade"]
const LEVELS: Array[Dictionary] = [
	{"pool": 1.00, "soft": 0.00, "ragged": 0.000, "flick": 0.000, "ambient": 1.00, "accent": 1.0, "cold": 0.00, "fog": 0.00, "vig": 0.00, "lamp": 1.00, "shade": 0.00},
	{"pool": 0.88, "soft": 0.35, "ragged": 0.020, "flick": 0.015, "ambient": 0.70, "accent": 1.0, "cold": 0.15, "fog": 0.22, "vig": 0.14, "lamp": 0.90, "shade": 0.55},
	{"pool": 0.76, "soft": 0.70, "ragged": 0.045, "flick": 0.035, "ambient": 0.40, "accent": 1.0, "cold": 0.38, "fog": 0.42, "vig": 0.28, "lamp": 0.75, "shade": 0.85},
	{"pool": 0.64, "soft": 1.00, "ragged": 0.060, "flick": 0.050, "ambient": 0.14, "accent": 1.0, "cold": 0.58, "fog": 0.58, "vig": 0.42, "lamp": 0.60, "shade": 0.97},
]


static func _cfg(key: String, fb: Variant) -> Variant:
	if not _data_read:
		_data_read = true
		if FileAccess.file_exists(DATA_PATH):
			var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
			if v is Dictionary: _data = v as Dictionary
	return _data.get(key, fb)


static func _forced() -> int:
	if force_level >= 0:
		return clampi(force_level, 0, 3)
	if _arg_level == -2:
		_arg_level = -1
		for raw: String in OS.get_cmdline_user_args():
			if raw.begins_with("spooky="):
				_arg_level = clampi(int(raw.get_slice("=", 1)), 0, 3)
	return _arg_level


## The level this place asks for now (no blending).
static func target_level(region: LxRegionLoader, is_dungeon: bool) -> int:
	var f: int = _forced()
	if f >= 0:
		return f
	if not bool(_cfg("enabled", true)):
		return 0
	if keeper_moment(region):
		return int(_cfg("spooky_keeper", 3))
	return int(_cfg("spooky_indoor", 1)) if is_dungeon else int(_cfg("spooky_outdoor", 2))


static func keeper_moment(region: LxRegionLoader) -> bool:
	if LxDemoHunt.hunting():
		return true
	if region == null or not is_instance_valid(region):
		return false
	for e: LxEnemyBrain in region.get_enemies():
		if e is LxCurfewKeeperBrain and is_instance_valid(e) and e.state != LxEnemyBrain.State.ROUTINE and e.state != LxEnemyBrain.State.DEAD:
			return true
	return false


## The blended level now (0 = the old look); LxFoeLights' dark-read boosts (D5 DARKREAD) key off it.
static func level_now() -> float:
	return maxf(_cur, 0.0)


## Called every frame by LxDarknessLayer.sync. `night` = Bell Isle's night look is on (the only place this applies).
static func send(mat: ShaderMaterial, dt: float, region: LxRegionLoader, is_dungeon: bool, night: bool) -> void:
	var tgt: float = float(target_level(region, is_dungeon)) if night else 0.0
	if _cur < 0.0 or dt <= 0.0 or force_level >= 0:
		_cur = tgt
	else:
		_cur = move_toward(_cur, tgt, dt * BLEND_PER_S)
	mat.set_shader_parameter("spooky_on", _cur > 0.001)
	if _cur <= 0.001:
		_fight = 0.0
		return
	var lo: int = clampi(int(floorf(_cur)), 0, 3)
	var hi: int = mini(lo + 1, 3)
	var t: float = _cur - float(lo)
	for k: String in KEYS:
		mat.set_shader_parameter("sp_" + k, lerpf(float(LEVELS[lo][k]), float(LEVELS[hi][k]), t))
	_send_fight(mat, dt, region)


## Engaged foes near Wick (noticed him, positioning, attacking, recovering, staggered): the dark eases round them.
static func _send_fight(mat: ShaderMaterial, dt: float, region: LxRegionLoader) -> void:
	var found := PackedVector4Array()
	var wp: Vector2 = (Lx.player as Node2D).global_position if (Lx.player != null and is_instance_valid(Lx.player) and Lx.player is Node2D) else Vector2.INF
	if region != null and is_instance_valid(region) and wp != Vector2.INF:
		for e: LxEnemyBrain in region.get_enemies():
			if not is_instance_valid(e) or e is LxCurfewKeeperBrain:
				continue
			if e.state == LxEnemyBrain.State.ROUTINE or e.state == LxEnemyBrain.State.RETURN or e.state == LxEnemyBrain.State.DEAD:
				continue
			if e.pos.distance_to(wp) > FIGHT_NEAR:
				continue
			found.append(Vector4(e.pos.x, e.pos.y, FIGHT_R, 1.0))
			if found.size() >= MAX_FOES:
				break
	if fight_off:
		found.clear()
	if not found.is_empty():
		_foes = found
	_fight = move_toward(_fight, 1.0 if not found.is_empty() else 0.0, maxf(dt, 0.0) * FIGHT_EASE_PER_S)
	var arr := PackedVector4Array()
	for i: int in MAX_FOES:
		var v: Vector4 = _foes[i] if i < _foes.size() else Vector4.ZERO
		arr.append(Vector4(v.x, v.y, v.z, v.w * _fight))
	mat.set_shader_parameter("sp_foes", arr)
	mat.set_shader_parameter("sp_foe_count", mini(_foes.size(), MAX_FOES) if _fight > 0.001 else 0)
