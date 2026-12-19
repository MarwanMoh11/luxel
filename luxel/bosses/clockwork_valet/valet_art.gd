extends RefCounted
## The Clockwork Valet's own hit art (2026-12-03, docs/fullgame/compete/work/D3_BOSS_VALET.md). Visual only: no
## damage, HP, tell, timer or AI number reads anything from here.
## - Damage per phase: the sheet is swapped on the fight's own beats, read from his wind left (HP), the same beats his
##   bench clocks use (valet_clocks.gd BEATS): 0 untouched, 1 <= 80% (dented hat and trays, split brass skull, a coat
##   tail torn), 2 <= 50% = P2, the lamps snuffed (face plate split, the works showing, an epaulette hanging, steam),
##   3 <= 28% (monocle cracked, hat askew, a spring sprung, oil). HP persists across re-entry, so the look does; a
##   fresh fight starts at full HP, so he starts pristine. Art: tools/epic/creatures/clockwork_valet.py (DMG 0..3).
## - Hurt: a landed hit plays the sheet's `hurt` (5 frames, 270 ms: the jolt back, the head snapped up, the trays
##   thrown high, a spring and a cog knocked loose, the key wobbling) through the base draw's `anim_override` meta.
##   Never during a tell or commit, the intro, a phase shift or death; a hit his trays turn keeps its clang.
## - Attend (D4E): while a light holds him with his key open, `attend` (see _attending).
## - Walk (D4H, the review: "the Valet glides"): while he moves he steps. `walk` along his facing, `step` (a sidestep)
##   across it, `attend_walk` when a light leads him; `_p2` with the eye hot. The frame comes from the distance he has
##   walked, not the clock (one cycle = WALK_PX / STEP_PX px, clockwork_valet.py), so a planted foot stays put on the
##   floor at any speed; walking backwards plays it backwards. Standing still he plays `routine` (now a stand).
## - Impact: at the contact point the brass strip (flash, sparks, cog, coil, steam, oil) from
##   tools/epic/creatures/boss_impacts.py, plus a cog tooth (and on big hits the coil) tumbling to the floor.

const BS := LxBossBase.BossState
const ES := LxEnemyBrain.State
const HR := LxEnemyBrain.HitResult
const SHEETS: Array[String] = [
	"res://luxel/art/bosses/clockwork_valet.json", "res://luxel/art/bosses/clockwork_valet_d1.json",
	"res://luxel/art/bosses/clockwork_valet_d2.json", "res://luxel/art/bosses/clockwork_valet_d3.json"]
const BEATS: Array[float] = [0.80, 0.50, 0.28]
const IMPACT: String = "res://luxel/art/bosses/clockwork_valet_impact.json"
const HURT_S: float = 0.27
const RESTART_AFTER: float = 0.9 # at most one hurt pose per ~second (D4_W2: a bolt stream never keeps him jolting)

var b: LxBossBase = null
var stage: int = 0
var _warmed: int = -1
var hurt_t: float = 0.0
var hurt_age: float = 9.0
var _rng := RandomNumberGenerator.new() ## own stream: the global RNG seeded runs use is never touched
const WALK_PX: float = 24.0 ## travel per `walk` cycle (tools/epic/creatures/clockwork_valet.py WALK_PX)
const STEP_PX: float = 12.0 ## travel per `step` cycle (STEP_PX)
const WALKS: Array[String] = ["walk", "walk_p2", "step", "step_p2", "attend_walk"]
const MOVING_IN: float = 10.0 ## px/s: starts stepping
const MOVING_OUT: float = 4.0 ## px/s: stops (settles into his stand)
var _last_pos: Vector2 = Vector2.INF
var _speed: float = 0.0 ## px/s, smoothed
var _gait: String = "" ## "" (standing) | walk | step
var _walk_d: float = 0.0 ## signed px walked in the current gait (the frame is picked from it)


func _init(p_boss: LxBossBase) -> void:
	b = p_boss
	_rng.seed = 7151


static func stage_for(frac: float) -> int:
	var s: int = 0
	for i: int in range(BEATS.size()):
		if frac <= BEATS[i] + 0.0001:
			s = i + 1
	return s


func tick(dt: float) -> void:
	hurt_age += dt
	hurt_t = maxf(0.0, hurt_t - dt)
	_plate_light(dt)
	if b.hp > 0.001: # dying keeps the last look
		stage = stage_for(b.hp / maxf(0.01, b.max_hp))
	var want: LxSpriteSheet = LxSpriteSheet.load_sheet(SHEETS[stage])
	if stage != _warmed:
		if _warmed < 0: # the room is loading: his clocks' and footmen's sheets now, not when the first one wakes
			LxSheetWarm.now(["res://luxel/art/enemies/tick_clock.json", "res://luxel/art/enemies/footman.json"])
		_warmed = stage
		LxSheetWarm.want(b, SHEETS.slice(stage + 1, mini(stage + 3, SHEETS.size()))) # the next stages, built ahead
	if want != null and b._sprite_sheet != want and b._sprite_sheet != null:
		b._sprite_sheet = want
		b.queue_redraw()
	_track_gait(dt)
	var pose: String = _pose()
	if pose != "":
		b.set_meta(&"anim_override", pose)
	elif hurt_t > 0.0 and _may_hurt():
		b.set_meta(&"anim_override", "hurt")
	elif _attending():
		if _gait != "":
			_set_walk("attend_walk", WALK_PX)
		else:
			b.set_meta(&"anim_override", "attend")
	elif _gait != "" and _may_walk():
		var p2: String = "_p2" if b.phase >= 2 else ""
		_set_walk(_gait + p2, WALK_PX if _gait == "walk" else STEP_PX)
	elif b.has_meta(&"anim_override"):
		b.remove_meta(&"anim_override")


## D4H: how fast he is moving and which way against his facing (drawing only: reads `pos`, never moves him).
func _track_gait(dt: float) -> void:
	if dt <= 0.0:
		return # a hit-stop freeze: hold the step
	var mv: Vector2 = Vector2.ZERO if _last_pos == Vector2.INF else b.pos - _last_pos
	_last_pos = b.pos
	if mv.length() > 24.0:
		mv = Vector2.ZERO # a reset or a placement, not a step
	var raw: float = mv.length() / dt
	_speed = maxf(raw, lerpf(_speed, raw, clampf(dt * 12.0, 0.0, 1.0))) if _gait == "" else lerpf(_speed, raw, clampf(dt * 12.0, 0.0, 1.0))
	if _speed < MOVING_OUT or (_gait == "" and _speed < MOVING_IN):
		_gait = ""
		return
	var f: Vector2 = Vector2.from_angle(b.facing)
	var side: bool = absf(f.y) <= absf(f.x) * 1.15 # the view LxSpriteSheet.draw_actor picks
	var fwd: float = mv.x * signf(f.x) if side else (mv.y if f.y >= 0.0 else -mv.y)
	var lat: float = mv.y if side else mv.x # a sidestep to screen right (front, back) plays forwards
	var want: String = _gait
	if absf(fwd) > absf(lat) * (1.3 if _gait == "step" else 0.75):
		want = "walk"
	elif absf(lat) > absf(fwd) * (1.3 if _gait == "walk" else 0.75):
		want = "step"
	elif want == "":
		want = "walk" if absf(fwd) >= absf(lat) else "step"
	if want != _gait and _gait != "": # keep the phase through a change of gait
		var k: float = fposmod(_walk_d / (WALK_PX if _gait == "walk" else STEP_PX), 1.0)
		_walk_d = k * (WALK_PX if want == "walk" else STEP_PX)
	_gait = want
	_walk_d += fwd if _gait == "walk" else lat


## The base draw picks this anim's frame from the distance walked: its clock is set so `local` time = that phase.
func _set_walk(anim: String, px: float) -> void:
	b.set_meta(&"anim_override", anim)
	var sh: LxSpriteSheet = b._sprite_sheet
	if sh == null or not sh.animations.has(anim):
		return
	var cyc: float = LxBrainDraw.anim_len(sh, anim)
	if b._anim_name == anim and not b.has_meta(&"lx_pose_hold"):
		b._anim_t0 = b.anim_t - fposmod(_walk_d / px, 1.0) * cyc


## At draw time (the boss's _visual_offset, just before the base draw picks the frame): a tell or a move that began
## after this tick's pick never shows a step.
func sync_draw() -> void:
	if str(b.get_meta(&"anim_override", "")) in WALKS and not _may_walk() and not _attending():
		b.remove_meta(&"anim_override")


## Walking shows only where the base draw would play his stand (routine / phase2): never over a tell, a move, a
## recovery bow, the unwinding, the intro, a phase shift or death.
func _may_walk() -> bool:
	return b.state != ES.TELL and b.state != ES.COMMIT and b.state != ES.RECOVER and b.state != ES.STAGGER \
		and b.state != ES.DEAD and not (b.boss_state in [BS.INTRO, BS.PHASE_SHIFT, BS.DEATH])


## D4J: a beat with its own pose (brain.pose_anim): the sheet's, or a stand-in until VALET-ART draws it
## (docs/fullgame/compete/work/D4J_VALET.md ART_CONTRACT A).
const POSE_STAND_IN: Dictionary = {"self_wind": "attend", "kneel_fix": "attend", "stumble": "stagger", "strike_tell": "tell", "strike": "lunge"}
func _pose() -> String:
	if not b.has_method(&"pose_anim"):
		return ""
	var want: String = str(b.call(&"pose_anim"))
	if want == "" or b._sprite_sheet == null:
		return ""
	if b._sprite_sheet.animations.has(want):
		return want
	var alt: String = str(POSE_STAND_IN.get(want, ""))
	return alt if b._sprite_sheet.animations.has(alt) else ""


## D4E: turned to a light with his key open (a lure, the intro's lamp): the sheet's `attend` pose (trays lowered, the
## key warm and turning). Same rule as the gold key mark (valet_draw.gd), so the sprite and the mark always agree.
func _attending() -> bool:
	return b.boss_state != BS.STAGGER and b.boss_state != BS.DEATH and b.has_method(&"is_key_exposed") \
		and bool(b.call(&"is_key_exposed"))


func _may_hurt() -> bool:
	return b.state != ES.TELL and b.state != ES.COMMIT and b.state != ES.DEAD \
		and not (b.boss_state in [BS.INTRO, BS.PHASE_SHIFT, BS.DEATH, BS.TELL, BS.COMMIT])


func on_hit(hit: Object, result: int) -> void:
	var resisted: bool = hit != null and hit.get("resisted") == true
	if result <= HR.BLOCKED or (result == HR.CHIPPED and resisted):
		return # his trays turned it: the clang is the reaction
	var heavy: bool = hit != null and hit.has_method("is_heavy") and bool(hit.call("is_heavy"))
	if not (heavy or result >= HR.OPENED): # quiet chip hits (D4_W2): the hurt pose is for real blows only
		return
	if _may_hurt() and hurt_age >= RESTART_AFTER:
		hurt_t = HURT_S
		hurt_age = 0.0
		b.set_meta(&"anim_override", "hurt")
		b._anim_name = "" # the pose starts on its first frame
		b.queue_redraw() # the hit-stop freezes his ticks: draw the impact frame now so it holds through the freeze


## LxHitReact hook: the brass impact replaces the generic star, ring, sparks and chips.
func impact(hr: LxHitReact, at: Vector2, _c: Vector2, d: Vector2, _power: float, big: bool, killed: bool) -> bool:
	## Quiet (D4_W2): a light hit gets the standard small glint; a heavy one, an opener or the kill gets the brass
	## strip and one cog tooth (two on the kill). No oil spray.
	if not (big or killed):
		hr.small_mark(at, false, LxHudFx.flash_reduced())
		return true
	var out: Vector2 = -d if d.length_squared() > 0.001 else Vector2.LEFT
	hr.add_anim(IMPACT, at, out.x < 0.0)
	for i: int in range(2 if killed else 1):
		var v: Vector2 = out.rotated(_rng.randf_range(-1.0, 1.0)) * _rng.randf_range(25.0, 50.0)
		hr.add_bit(IMPACT, i, Vector2(at.x, _rng.randf_range(-1.0, 2.0)), v, maxf(2.0, -at.y), _rng.randf_range(30.0, 55.0), _rng.randf_range(0.5, 0.7))
	return true


## D10 VALET3: a small steady warm pool on the lit back plate (valet_draw.gd _back_plate) for as long as his key is open,
## so the plate reads in the dark workshop (the opening's glow does the same, pulsing, valet_opening.gd).
var _plate_t: float = 0.0
const PLATE_EVERY: float = 0.25
func _plate_light(dt: float) -> void:
	var vb: LxClockworkValetBoss = b as LxClockworkValetBoss
	_plate_t -= dt
	if vb == null or not LxClockworkValetBoss.v3() or not vb.is_key_exposed() or vb.opening.waiting or vb.boss_state == BS.DEATH:
		_plate_t = 0.0
		return
	if _plate_t > 0.0 or LxDarknessLayer.active_instance == null or not is_instance_valid(LxDarknessLayer.active_instance):
		return
	_plate_t = PLATE_EVERY
	var kp: Vector2 = vb.pos + preload("res://luxel/bosses/clockwork_valet/valet_draw.gd").key_at(vb, Vector2.ZERO)
	LxDarknessLayer.active_instance.add_burst_light(kp, 20.0, 0.5, PLATE_EVERY + 0.12)


func reset() -> void:
	hurt_t = 0.0
	hurt_age = 9.0
	_last_pos = Vector2.INF; _speed = 0.0; _gait = ""; _walk_d = 0.0
	if b.has_meta(&"anim_override"):
		b.remove_meta(&"anim_override")
