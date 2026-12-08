class_name LxPipMeeting
extends Node2D
## Pip's first meeting on 2:overworld (docs/fullgame/epic/PIP_MEETING.md, PIP_INTRO_PLAN.md).
## The arrival scene (LxPipIntro) scripts Pip out from behind the crates (Beat.SCRIPT); a light-eating
## gull snatches Pip and perches on the barnacle piling; the thrown lantern lures it off (too hot to
## swallow) and Pip chooses to follow Wick. The gull is scripted scenery, never an enemy: no arena
## lock, no damage, no drops. The companion calls drive_pip() once per sim tick while Pip is in State.MEET.

signal snatched()
signal lantern_bitten()
signal joined()

enum Beat { SCRIPT, CAUGHT, FALL, DAZED, CHOOSE, DONE }
enum Gull { AWAY, DIVE, CLIMB, PERCH, LUNGE, BURN, FLEE }

const REGION_KEY: String = "2:overworld"
const GULL_SHEET: String = "res://luxel/art/enemies/gull_thief.json"
const FLAG_STAGE: String = "pip_meet_stage" # 0 not met yet, 1 the gull has Pip
const FLAG_SPOT: String = "pip_meet_spot" # retired hide-and-seek spot; erased when the intro starts

const CRATES: Vector2 = Vector2(240.0, 302.0) # Pip hides behind the wooden crates (252, 308)
const PILING: Vector2 = Vector2(240.0, 344.0) # gull stands on the barnacle_piling prop (240, 356)
const SHORE: Vector2 = Vector2(212.0, 352.0) # where Pip tumbles onto the quay
const BAIT_FALLBACK: Vector2 = Vector2(206.0, 330.0)
const GULL_ENTRY: Vector2 = Vector2(150.0, -120.0)
const GULL_EXIT_DIR: Vector2 = Vector2(0.86, -0.51)

const LURE_R: float = 84.0
const GULP_R: float = 9.0
const BAIT_DIST: float = 44.0
const DAZE_S: float = 1.0

static var active: LxPipMeeting = null

var beat: Beat = Beat.SCRIPT
var gull: Gull = Gull.AWAY
var gulps: int = 0
var lure_enabled: bool = true ## off during the intro's opening: no lure (and no double rescue) there
var fall_spot: Vector2 = SHORE ## where Pip lands after the bite (safe ground near it, toward Wick)

# Set by LxPipIntro while the beat is SCRIPT; drive_pip copies them onto Pip.
var script_pip_pos: Vector2 = CRATES
var script_pip_visible: bool = false
var script_pip_pose: LxFireflyCompanion.Pose = LxFireflyCompanion.Pose.NORMAL
var script_light_r: float = 18.0

var _t: float = 0.0
var _beat_t: float = 0.0
var _gull_t: float = 0.0
var _dive_s: float = 0.75
var _snatch_p: Vector2 = Vector2.ZERO
var _pip_pos: Vector2 = CRATES
var _gull_pos: Vector2 = Vector2.ZERO
var _gull_from: Vector2 = Vector2.ZERO
var _gull_face: Vector2 = Vector2.LEFT
var _gull_anim: String = "routine"
var _lean_cd: float = 3.0
var _lean_t: float = 0.0
var _gulp_t: float = 0.0
var _cry_cd: float = 2.0
var _fall_from: Vector2 = Vector2.ZERO
var _choose_from: Vector2 = Vector2.ZERO
var _shadow_from: Vector2 = Vector2.ZERO
var _shadow_to: Vector2 = Vector2.ZERO
var _shadow_s: float = 0.0
var _shadow_t: float = -1.0
var _sheet: LxSpriteSheet = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _fx: Array[Dictionary] = []


func _ready() -> void:
	top_level = true
	global_position = Vector2.ZERO
	z_index = 3
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rng.randomize()
	if ResourceLoader.exists(GULL_SHEET):
		_sheet = LxSpriteSheet.load_sheet(GULL_SHEET)


func _exit_tree() -> void:
	if active == self:
		active = null


static func wants_region(island_id: int, region_id: String) -> bool:
	return island_id == 2 and region_id == "overworld" and Lx.state != null and not LxFireflyState.is_joined()


static func saved_stage() -> int:
	return int(Lx.state.story_flags.get(FLAG_STAGE, 0)) if Lx.state != null else 0


## Restores the saved stage: Pip hidden behind the crates (the intro plays), or already in the gull's beak.
func begin() -> void:
	active = self
	_t = 0.0
	_fx.clear()
	if saved_stage() >= 1:
		_set_gull(Gull.PERCH)
		_gull_pos = PILING
		_set_beat(Beat.CAUGHT)
		_pip_pos = _beak_pos()
	else:
		_set_gull(Gull.AWAY)
		_set_beat(Beat.SCRIPT)
		script_pip_pos = CRATES
		script_pip_visible = false
		script_pip_pose = LxFireflyCompanion.Pose.NORMAL
		script_light_r = 18.0
		_pip_pos = CRATES
	queue_redraw()


func is_finished() -> bool:
	return beat == Beat.DONE


func gull_pos() -> Vector2:
	return _gull_pos


func pip_pos() -> Vector2:
	return _pip_pos


func beat_time() -> float:
	return _beat_t


# ---- Driven by LxFireflyCompanion._tick_meet ----

func drive_pip(pip: LxFireflyCompanion, dt: float, wick: LxWick) -> void:
	_t += dt
	_beat_t += dt
	_gull_t += dt
	_gulp_t = maxf(0.0, _gulp_t - dt)
	if _shadow_t >= 0.0:
		_shadow_t += dt
		if _shadow_t >= _shadow_s:
			_shadow_t = -1.0
	_age_fx(dt)
	if wick == null or not is_instance_valid(wick):
		return
	match beat:
		Beat.SCRIPT:
			_pip_pos = script_pip_pos
			pip.visible = script_pip_visible
			pip.pose = script_pip_pose
		Beat.CAUGHT: _tick_caught(dt, pip, wick)
		Beat.FALL: _tick_fall(pip)
		Beat.DAZED: _tick_dazed(pip)
		Beat.CHOOSE: _tick_choose(pip, wick)
	_tick_gull(dt, wick)
	pip.pos = _pip_pos
	queue_redraw()


func pip_light() -> Vector4:
	match beat:
		Beat.SCRIPT:
			var fl: float = 0.0
			if not script_pip_visible and not LxHudFx.flash_reduced():
				fl = _noise(_t * 3.1) * 4.0
			return Vector4(_pip_pos.x, _pip_pos.y - 3.0, roundf(script_light_r + fl), 0.46)
		Beat.CAUGHT:
			if gull == Gull.DIVE:
				return Vector4(_pip_pos.x, _pip_pos.y - 3.0, 26.0, 0.42)
			var blink: bool = LxHudFx.flash_reduced() or int(floorf(_t * 3.0)) % 3 != 0
			return Vector4(_pip_pos.x, _pip_pos.y, 14.0 if blink else 8.0, 0.36)
		Beat.DAZED:
			return Vector4(_pip_pos.x, _pip_pos.y - 2.0, 16.0, 0.34)
	return Vector4(_pip_pos.x, _pip_pos.y - 3.0, 26.0, 0.42)


# ---- Scripted beats (called by LxPipIntro) ----

## The gull dives on Pip at `p`, arriving after `secs`; FLAG_STAGE = 1 is saved at the snatch.
func start_snatch_at(p: Vector2, secs: float = 0.6) -> void:
	_snatch_p = p
	_pip_pos = p
	_dive_s = maxf(0.1, secs)
	_set_beat(Beat.CAUGHT)
	_set_gull(Gull.DIVE)
	var dir: Vector2 = (-GULL_ENTRY).normalized()
	_gull_face = dir
	_gull_from = p + GULL_ENTRY
	_gull_pos = _gull_from
	_sfx("gull_dive", p)


## The gull's shadow sweeps across the quay (drawn as a night ellipse 8x3).
func shadow_pass(from: Vector2, to: Vector2, secs: float) -> void:
	_shadow_from = from
	_shadow_to = to
	_shadow_s = maxf(0.05, secs)
	_shadow_t = 0.0


## The perched gull leans toward Wick's lantern once (it wants the bigger light).
func lean_now() -> void:
	if gull == Gull.PERCH:
		_lean_t = 0.6
		_lean_cd = _rng.randf_range(3.0, 4.2)


## No-throw fallback: the gull can't resist the flaring lantern in Wick's hand.
func staged_lure() -> void:
	if beat == Beat.CAUGHT and gull == Gull.PERCH:
		_lure()


## Skip in the opening: the gull is on the piling with Pip in its beak, as after the snatch.
func force_caught() -> void:
	_fx.clear()
	_shadow_t = -1.0
	_set_gull(Gull.PERCH)
	_gull_pos = PILING
	_gull_face = Vector2.LEFT
	_set_beat(Beat.CAUGHT)
	_pip_pos = _beak_pos()
	_cry_cd = 1.2
	_store(FLAG_STAGE, 1)
	queue_redraw()


## Skip in the rescue: the gull is gone and Pip joins Wick now.
func force_join(pip: LxFireflyCompanion, wick: LxWick) -> void:
	_fx.clear()
	_shadow_t = -1.0
	_set_gull(Gull.AWAY)
	_set_beat(Beat.DONE)
	_clear_flags()
	if pip != null and is_instance_valid(pip) and wick != null and is_instance_valid(wick):
		pip.pos = wick.global_position + Vector2(-10.0, -10.0)
		pip.prev_pos = pip.pos
		pip.complete_meeting(wick)
	joined.emit()
	queue_redraw()


## Where a throw lures the gull: BAIT_DIST from the piling toward Wick, snapped onto land.
func bait_point(wick: LxWick) -> Vector2:
	var from: Vector2 = wick.global_position if (wick != null and is_instance_valid(wick)) else BAIT_FALLBACK
	var dir: Vector2 = (from - PILING).normalized()
	if dir.length_squared() < 0.5:
		return BAIT_FALLBACK
	var w: Node = Lx.world
	var can_check: bool = w != null and is_instance_valid(w) and w.has_method("is_point_safe")
	for i: int in range(8):
		var p: Vector2 = (PILING + dir * (BAIT_DIST + float(i) * 6.0)).round()
		if not can_check or bool(w.call("is_point_safe", p)):
			return p
	return BAIT_FALLBACK


func burst(p: Vector2, n: int, col: String, spd: float) -> void:
	_burst(p, n, col, spd)


# ---- Beats ----

func _tick_caught(dt: float, pip: LxFireflyCompanion, wick: LxWick) -> void:
	pip.visible = true
	if gull == Gull.DIVE:
		_pip_pos = _snatch_p # hovering, looking up as the gull comes down
		pip.pose = LxFireflyCompanion.Pose.NORMAL
		return
	_pip_pos = _pip_pos.move_toward(_beak_pos(), 160.0 * dt)
	pip.pose = LxFireflyCompanion.Pose.BEAK
	if gull == Gull.PERCH:
		if _beat_t >= _cry_cd and wick.global_position.distance_to(PILING) < 170.0:
			_cry_cd = _beat_t + _rng.randf_range(2.6, 3.8)
			_sfx("pip_whisper", _pip_pos)


## Pip stays in the beak while the gull lunges; it lets go at the bite and Pip tumbles onto fall_spot.
func _tick_fall(pip: LxFireflyCompanion) -> void:
	pip.visible = true
	if gull == Gull.LUNGE:
		_pip_pos = _beak_pos()
		_fall_from = _pip_pos
		_beat_t = 0.0
		pip.pose = LxFireflyCompanion.Pose.BEAK
		return
	var u: float = clampf(_beat_t / 0.7, 0.0, 1.0)
	_pip_pos = _fall_from.lerp(fall_spot, u) + Vector2(0.0, -sin(u * PI) * 16.0)
	pip.pose = LxFireflyCompanion.Pose.DAZED if u >= 1.0 else LxFireflyCompanion.Pose.BEAK
	if u >= 1.0:
		_sfx("pip_curious", fall_spot)
		_burst(fall_spot, 4, "stone", 12.0)
		_set_beat(Beat.DAZED)


func _tick_dazed(pip: LxFireflyCompanion) -> void:
	_pip_pos = fall_spot
	pip.visible = true
	pip.pose = LxFireflyCompanion.Pose.DAZED
	if _beat_t >= DAZE_S: # wakes by itself; Wick doesn't have to walk over
		_sfx("pip_curious", fall_spot)
		_set_beat(Beat.CHOOSE)


## Rises, looks at Wick, looks out to sea where the gull went, flies to Wick, loops the lantern, joins.
func _tick_choose(pip: LxFireflyCompanion, wick: LxWick) -> void:
	pip.visible = true
	pip.pose = LxFireflyCompanion.Pose.NORMAL
	var up: Vector2 = fall_spot + Vector2(0.0, -9.0)
	var hand: Vector2 = wick.global_position + Vector2(0.0, -6.0)
	var to_w: float = signf(hand.x - up.x) if absf(hand.x - up.x) > 1.0 else -1.0
	var bt: float = _beat_t
	if bt < 0.5:
		var e: float = bt / 0.5
		_pip_pos = fall_spot.lerp(up, e * e * (3.0 - 2.0 * e))
	elif bt < 1.2:
		_pip_pos = up + Vector2(roundf(clampf((bt - 0.5) * 12.0, 0.0, 3.0)) * to_w, 0.0)
	elif bt < 1.7:
		var s: float = clampf((bt - 1.2) / 0.3, 0.0, 1.0)
		_pip_pos = up + (GULL_EXIT_DIR * 5.0 * s).round()
		_choose_from = _pip_pos
	elif bt < 2.6:
		var f: float = clampf((bt - 1.7) / 0.9, 0.0, 1.0)
		var goal: Vector2 = hand + Vector2(12.0, -6.0)
		_pip_pos = _choose_from.lerp(goal, f * f * (3.0 - 2.0 * f)) + Vector2(0.0, -sin(f * PI) * 10.0)
	else:
		var u: float = clampf((bt - 2.6) / 1.1, 0.0, 1.0)
		var ang: float = u * TAU * 1.25
		_pip_pos = hand + Vector2(cos(ang) * 12.0, sin(ang) * 7.0 - 6.0)
		if u >= 1.0:
			_set_beat(Beat.DONE)
			_clear_flags()
			pip.complete_meeting(wick)
			joined.emit()


func _lure() -> void:
	_sfx("gull_mark", PILING)
	_fall_from = _beak_pos()
	fall_spot = SHORE
	_set_beat(Beat.FALL)
	_set_gull(Gull.LUNGE)


# ---- The gull ----

func _tick_gull(dt: float, wick: LxWick) -> void:
	match gull:
		Gull.DIVE:
			var target: Vector2 = _snatch_p + Vector2(-_gull_face.x * 13.0, 16.0)
			var u: float = clampf(_gull_t / _dive_s, 0.0, 1.0)
			_gull_pos = _gull_from.lerp(target, u * u)
			_gull_anim = "commit"
			if u >= 1.0:
				_sfx("gull_snatch", _gull_pos)
				_sfx("pip_yelp", _gull_pos)
				_burst(_snatch_p, 5, "ice", 20.0)
				_gull_from = _gull_pos
				_store(FLAG_STAGE, 1)
				_beat_t = 0.0
				_cry_cd = 1.25
				_set_gull(Gull.CLIMB)
				snatched.emit()
		Gull.CLIMB:
			var u2: float = clampf(_gull_t / 1.0, 0.0, 1.0)
			_gull_pos = _gull_from.lerp(PILING, u2) + Vector2(0.0, -sin(u2 * PI) * 22.0)
			if _gull_from.distance_to(PILING) > 1.0:
				_gull_face = Vector2(signf(PILING.x - _gull_from.x) if absf(PILING.x - _gull_from.x) > 1.0 else -1.0, 0.0)
			_gull_anim = "routine"
			if u2 >= 1.0:
				_set_gull(Gull.PERCH)
		Gull.PERCH:
			_tick_perch(dt, wick)
		Gull.LUNGE:
			var lp: Vector2 = _lantern_point(wick)
			var d: Vector2 = lp - _gull_pos
			_gull_face = d.normalized() if d.length() > 0.5 else _gull_face
			_gull_pos += d.limit_length(150.0 * dt)
			_gull_anim = "commit"
			if d.length() <= 7.0 or _gull_t >= 1.1:
				_sfx("gull_dodge", _gull_pos)
				_sfx("magpie_gulp", _gull_pos)
				_ring(lp, 3.0, 22.0, "gold")
				_burst(_gull_pos, 10, "ice", 34.0)
				_burst(_gull_pos, 6, "gold", 24.0)
				fall_spot = _pick_fall_spot(lp, wick.global_position)
				_set_gull(Gull.BURN)
				lantern_bitten.emit()
		Gull.BURN:
			_gull_anim = "stagger"
			if _gull_t >= 0.45:
				_set_gull(Gull.FLEE)
		Gull.FLEE:
			_gull_anim = "commit"
			_gull_face = GULL_EXIT_DIR
			_gull_pos += GULL_EXIT_DIR * 170.0 * dt
			if _gull_t >= 0.25 and int(_gull_t * 6.0) % 3 == 0 and _fx.size() < 20:
				_fx.append({"pos": _gull_pos, "vel": Vector2(-12.0, 8.0), "age": 0.0, "life": 0.6, "col": "ice"})
			if _gull_t >= 1.8:
				_set_gull(Gull.AWAY)


func _tick_perch(dt: float, wick: LxWick) -> void:
	_gull_pos = PILING
	var lp: Vector2 = _lantern_point(wick)
	var to_l: Vector2 = lp - PILING
	# The gull's eyes follow the lantern; now and then it leans toward it.
	_gull_face = Vector2(signf(to_l.x) if absf(to_l.x) > 2.0 else -1.0, 0.0)
	_lean_t = maxf(0.0, _lean_t - dt)
	if to_l.length() < 140.0:
		_lean_cd -= dt
		if _lean_cd <= 0.0:
			_lean_cd = _rng.randf_range(3.0, 4.2)
			_lean_t = 0.6
	_gull_anim = "tell" if _lean_t > 0.0 else "routine"
	if _lean_t > 0.0:
		_gull_pos += to_l.normalized() * 3.0
	_gulp_bolts(wick)
	if lure_enabled and beat == Beat.CAUGHT and _lantern_out(wick) and lp.distance_to(PILING) <= LURE_R:
		_lure()


func _gulp_bolts(wick: LxWick) -> void:
	for bi: int in range(wick.bolts.size() - 1, -1, -1):
		var bv: Variant = wick.bolts[bi]
		if not (bv is Object):
			continue
		var bp_v: Variant = (bv as Object).get("pos")
		if not (bp_v is Vector2):
			continue
		var bp: Vector2 = bp_v as Vector2
		var pp_v: Variant = (bv as Object).get("prev_pos")
		var pp: Vector2 = (pp_v as Vector2) if pp_v is Vector2 else bp
		var body: Vector2 = PILING + Vector2(0.0, -6.0)
		if Geometry2D.get_closest_point_to_segment(body, pp, bp).distance_to(body) <= GULP_R:
			wick.bolts.remove_at(bi)
			gulps = mini(gulps + 1, 9)
			_gulp_t = 0.35
			_sfx("magpie_gulp", PILING)


# ---- Helpers ----

## Safe walkable ground near the bite, toward Wick (never under him), so the fall plays on screen.
func _pick_fall_spot(bite: Vector2, wick_pos: Vector2) -> Vector2:
	var w: Node = Lx.world
	if w == null or not is_instance_valid(w) or not w.has_method("is_point_safe"):
		return SHORE
	var dir: Vector2 = wick_pos - bite
	if dir.length() < 24.0:
		dir = PILING - bite # the lantern is at Wick's hand: drop in front of him, seaward
	dir = dir.normalized() if dir.length_squared() > 0.5 else Vector2.DOWN
	for i: int in range(8):
		var p: Vector2 = (bite + dir * (16.0 + 6.0 * float(i))).round()
		if p.distance_to(wick_pos) >= 14.0 and bool(w.call("is_point_safe", p)):
			return p
	for r: float in [16.0, 24.0, 32.0, 44.0]:
		for k: int in range(8):
			var q: Vector2 = (bite + Vector2.from_angle(dir.angle() + float(k) * TAU / 8.0) * r).round()
			if q.distance_to(wick_pos) >= 14.0 and bool(w.call("is_point_safe", q)):
				return q
	return SHORE


func _beak_pos() -> Vector2:
	var sway: float = 0.0 if LxHudFx.flash_reduced() else roundf(_noise(_t * 4.0) * 1.0)
	return _gull_pos + Vector2(_gull_face.x * 13.0, -16.0 + sway)


func _lantern_out(wick: LxWick) -> bool:
	return wick.lantern != null and is_instance_valid(wick.lantern) and wick.lantern.is_lure_active()


func _lantern_point(wick: LxWick) -> Vector2:
	if _lantern_out(wick):
		return wick.lantern.pos
	return wick.global_position + Vector2(0.0, -6.0)


func _set_beat(b: Beat) -> void:
	beat = b
	_beat_t = 0.0


func _set_gull(g: Gull) -> void:
	gull = g
	_gull_t = 0.0


func _store(key: String, val: int) -> void:
	if Lx.state != null:
		Lx.state.story_flags[key] = val


func _clear_flags() -> void:
	if Lx.state != null:
		Lx.state.story_flags.erase(FLAG_STAGE)
		Lx.state.story_flags.erase(FLAG_SPOT)


func _sfx(id: String, at: Vector2) -> void:
	if Lx.events != null:
		Lx.events.sfx_requested.emit(id, at, true)


func _noise(x: float) -> float:
	return sin(x * 1.7 + 0.3) * 0.6 + sin(x * 3.1 + 1.1) * 0.4


func _burst(p: Vector2, n: int, col: String, spd: float) -> void:
	var cnt: int = maxi(1, n / 2) if LxHudFx.flash_reduced() else n
	for i: int in range(cnt):
		if _fx.size() >= 24:
			_fx.pop_front()
		var a: float = TAU * float(i) / float(cnt) + _t
		_fx.append({"pos": p, "vel": Vector2(cos(a), sin(a) * 0.7) * spd, "age": 0.0, "life": 0.5, "col": col})


func _ring(p: Vector2, r0: float, r1: float, col: String) -> void:
	_fx.append({"pos": p, "ring": true, "r0": r0, "r1": r1, "age": 0.0, "life": 0.4, "col": col})


func _age_fx(dt: float) -> void:
	for i: int in range(_fx.size() - 1, -1, -1):
		var f: Dictionary = _fx[i]
		f["age"] = float(f["age"]) + dt
		if f.has("vel"):
			f["pos"] = (f["pos"] as Vector2) + (f["vel"] as Vector2) * dt
		if float(f["age"]) >= float(f["life"]):
			_fx.remove_at(i)


func fx_count() -> int:
	return _fx.size()


# ---- Drawing (glint behind the crates, gull shadow, gull, dazed stars, fx) ----

func _draw() -> void:
	var pal: Dictionary = LxPalette.PAL
	var void_c: Color = pal["void"] as Color
	var fred: bool = LxHudFx.flash_reduced()
	if beat == Beat.SCRIPT and not script_pip_visible and _pip_pos.distance_to(CRATES) < 2.0:
		# A glint of light leaking from behind the crates.
		var sp: Vector2 = CRATES.round()
		var on: bool = fred or _noise(_t * 5.0) > -0.35
		draw_rect(Rect2(sp + Vector2(-2.0, -5.0), Vector2(5.0, 5.0)), void_c)
		if on:
			draw_rect(Rect2(sp + Vector2(-1.0, -3.0), Vector2(3.0, 1.0)), pal["lime"] as Color)
			draw_rect(Rect2(sp + Vector2(0.0, -4.0), Vector2(1.0, 3.0)), pal["lime"] as Color)
		draw_rect(Rect2(sp + Vector2(0.0, -3.0), Vector2.ONE), (pal["cream"] if on else pal["jade"]) as Color)
	if _shadow_t >= 0.0:
		var su: float = clampf(_shadow_t / _shadow_s, 0.0, 1.0)
		var shp: Vector2 = _shadow_from.lerp(_shadow_to, su * su * (3.0 - 2.0 * su)).round()
		draw_rect(Rect2(shp + Vector2(-4.0, -1.0), Vector2(8.0, 3.0)), pal["night"] as Color)
		draw_rect(Rect2(shp + Vector2(-3.0, -2.0), Vector2(6.0, 1.0)), pal["night"] as Color)
		draw_rect(Rect2(shp + Vector2(-3.0, 2.0), Vector2(6.0, 1.0)), pal["night"] as Color)
	if beat == Beat.DAZED:
		for i: int in range(3):
			var a: float = (float(i) * TAU / 3.0) + (0.0 if fred else _t * 3.2)
			var sp2: Vector2 = (fall_spot + Vector2(cos(a) * 5.0, sin(a) * 2.0 - 9.0)).round()
			draw_rect(Rect2(sp2 - Vector2.ONE, Vector2(3.0, 3.0)), void_c)
			draw_rect(Rect2(sp2, Vector2.ONE), pal["gold"] as Color)
	if gull != Gull.AWAY:
		_draw_gull(pal, void_c)
	for f: Dictionary in _fx:
		var u: float = clampf(float(f["age"]) / maxf(0.01, float(f["life"])), 0.0, 1.0)
		var col: Color = LxPalette.color(str(f["col"]), "cream")
		var fp: Vector2 = (f["pos"] as Vector2).round()
		if f.has("ring"):
			var r: float = roundf(lerpf(float(f["r0"]), float(f["r1"]), u))
			draw_arc(fp, r, 0.0, TAU, 20, void_c, 3.0)
			draw_arc(fp, r, 0.0, TAU, 20, col, 1.0)
		else:
			draw_rect(Rect2(fp - Vector2.ONE, Vector2(3.0, 3.0)), void_c)
			draw_rect(Rect2(fp, Vector2.ONE), col)


func _draw_gull(pal: Dictionary, void_c: Color) -> void:
	var gp: Vector2 = _gull_pos.round()
	if gull != Gull.PERCH:
		draw_rect(Rect2(gp + Vector2(-4.0, 10.0), Vector2(8.0, 1.0)), pal["night"] as Color) # shadow on the water
	var sq: Vector2 = Vector2(1.12, 0.9) if _gulp_t > 0.0 else Vector2.ONE
	var drew: bool = false
	if _sheet != null:
		drew = _sheet.draw_actor(self, gp, _gull_anim, _gull_face, _t, (pal["cream"] as Color).lightened(1.0), sq) # unmodulated
	if not drew:
		draw_rect(Rect2(gp + Vector2(-5.0, -10.0), Vector2(10.0, 7.0)), void_c)
		draw_rect(Rect2(gp + Vector2(-4.0, -9.0), Vector2(8.0, 5.0)), pal["ice"] as Color)
		draw_rect(Rect2(gp + Vector2(_gull_face.x * 5.0 - 1.0, -8.0), Vector2(3.0, 1.0)), pal["apricot"] as Color)
	# Swallowed bolts glow in its belly.
	for i: int in range(mini(gulps, 3)):
		draw_rect(Rect2(gp + Vector2(-3.0 + float(i) * 2.0, -4.0), Vector2.ONE), pal["gold"] as Color)
