class_name LxValetOpening
extends RefCounted
## The Clockwork Valet's opening (Marwan, 2026-12-05: "when you enter the room, he's going to give you his back, and his
## back is going to be glowing. Make the hitbox very big, and then when you hit him in the back, that's when the fight
## starts, so the user knows straight away that hitting him in the back is what works."). Notes:
## docs/fullgame/compete/work/D4J_VALET.md "Opening: hit his back".
## - Waiting (every fresh fight: the first visit and every retry after a death, reset_encounter): he stands with his
##   back to Wick, gazing at the workshop lamp that turns his back most squarely to the way Wick came in, his key big,
##   gold and pulsing, a warm light on it. No attack, no timer: the fight has not started (LxBossBase.engage not called),
##   so no boss bar, card or boss music (`lx_boss_dormant`: LxBossHud leaves him out) and the dial is still. Wick walks
##   where he likes.
## - His back is a big hit area while he waits (LxHurtShape.EXTRA): his whole body and a margin, pushed to his back. A
##   blow from behind or beside him (bolt, throw, zip, dash, recall) is the blow that starts the fight: a real chunk off
##   his wind (at least CHUNK), his hurt jolt, the key sparks and slips back a few teeth, the hit flash and sound. Then
##   he snaps round with the clack; the bar (showing the chunk it lost: `lx_bar_from`), the card and his music come up.
## - A blow on his front glances off his trays (the clang) and changes nothing: he keeps his back to Wick.
## - Anything else that starts the fight (a test's engage()) wakes him as the old opening did, without the blow.

const BS := LxBossBase.BossState
const HR := LxEnemyBrain.HitResult
const DORMANT: StringName = &"lx_boss_dormant"
const BAR_FROM: StringName = &"lx_bar_from"
const DRAW := preload("res://luxel/bosses/clockwork_valet/valet_draw.gd")
const BACK_DOT: float = -0.26  # a blow travelling within ~105 deg of his facing came from behind or beside him
const CHUNK: float = 6.0       # the opening blow takes at least this much wind (7.5 % of 80: a chunk the bar shows)
const HURT_S: float = 0.34     # his hurt jolt (the sheet's `hurt`), the key slipping back
const SNAP_AT: float = 0.46    # then he snaps round to Wick with the clack
const INTRO_S: float = 1.7     # the whole wake (jolt, snap, trays up), under the boss card (fairness.gd lets an intro play)
const MARGIN: float = 9.0      # round his drawn body (36 x 64, hitbox_check), not over his head
const PUSH: float = 10.0       # the hit area leans this far to his back
const BODY: Rect2 = Rect2(-18.0, -56.0, 36.0, 56.0)
const ARENA_PAD: float = 8.0
const GLOW_EVERY: float = 0.3

var v: LxClockworkValetBoss = null
var waiting: bool = true
var gaze: Vector2 = Vector2.INF
var t: float = 0.0              # draw clock while he waits (his own _clock starts with the fight)
var woke_t: float = -1.0        # seconds since the blow (-1: none yet)
var stats: Dictionary = {}
var chunk: float = CHUNK        # tests may change it (manor_r5_seeds.gd `chunk=`, to weigh the opening blow's share)
var _glow_t: float = 0.0


func _init(p_v: LxClockworkValetBoss) -> void:
	v = p_v
	_clear_stats()


func _clear_stats() -> void:
	stats = {"front": 0, "out": 0, "src": "", "dmg": 0.0, "at": -1.0, "quiet": false}


func reset() -> void:
	waiting = true
	gaze = Vector2.INF
	t = 0.0
	woke_t = -1.0
	_glow_t = 0.0
	_clear_stats()
	v._intro_show = true
	v.set_meta(DORMANT, true)
	if v.has_meta(BAR_FROM): v.remove_meta(BAR_FROM)
	if v.has_meta(LxHurtShape.EXTRA): v.remove_meta(LxHurtShape.EXTRA)
	# his pose is set here, not on his first tick: a room's title card holds every foe still for its first seconds, and
	# Wick is not in the room yet while it loads; the room's spawn is the way in (every way into the workshop is west)
	var ref: Vector2 = v.world_ctx.call("get_spawn_pos") as Vector2 if (v.world_ctx != null and is_instance_valid(v.world_ctx) and v.world_ctx.has_method("get_spawn_pos")) else v._get_wick_pos()
	_pick_gaze(ref)
	_pose()


## His key glows gold and pulses (valet_draw.gd draws it bigger) and the hurt jolt after the blow.
func hurt_on() -> bool:
	return woke_t >= 0.0 and woke_t < HURT_S


## One tick while he waits (LxBossBase._step_brain is skipped: nothing engages him but the blow).
func tick(dt: float) -> void:
	t += dt
	if gaze == Vector2.INF:
		_pick_gaze(v._get_wick_pos())
	_pose()
	v._key_spin += dt * 6.0
	v.art.tick(dt)
	_glow(dt)


## Back turned to the lamp, the big hit area on his back (LxHurtShape.EXTRA, local to his feet).
func _pose() -> void:
	v._intro_show = true
	v._intro_at = gaze
	v.facing = (gaze - v.pos).angle()
	if not v.has_meta(LxHurtShape.EXTRA):
		var r: Rect2 = BODY.grow_individual(MARGIN, 0.0, MARGIN, MARGIN)
		r.position -= Vector2.from_angle(v.facing) * PUSH
		v.set_meta(LxHurtShape.EXTRA, [r])


## The lamp that turns his back most squarely to `wp` (the way Wick comes in), else away from it.
func _pick_gaze(wp: Vector2) -> void:
	var away: Vector2 = (v.pos - wp).normalized() if v.pos.distance_to(wp) > 1.0 else Vector2.UP
	gaze = v.pos + away * 60.0
	var best: float = -2.0
	for l: Object in v._lamps():
		var lp: Vector2 = l.get("pos") as Vector2
		var d: float = (lp - v.pos).normalized().dot(away)
		if d > best and lp.distance_to(v.pos) > 8.0:
			best = d; gaze = lp


## A warm light on his key: his back glows in the dark workshop (a pulse every GLOW_EVERY).
func _glow(dt: float) -> void:
	_glow_t -= dt
	if _glow_t > 0.0 or LxDarknessLayer.active_instance == null or not is_instance_valid(LxDarknessLayer.active_instance):
		return
	_glow_t = GLOW_EVERY
	var k: float = 0.5 + 0.5 * sin(t * TAU * 0.6)
	var fred: bool = LxHudFx.flash_reduced()
	LxDarknessLayer.active_instance.add_burst_light(v.pos + DRAW.key_at(v, Vector2.ZERO), 24.0 + 8.0 * k, (0.5 if fred else 0.62) + 0.22 * k, GLOW_EVERY + 0.14)


func _from_back(h: Dictionary) -> bool:
	var d: Vector2 = h["dir"] as Vector2
	if d.length_squared() < 0.001:
		var o: Vector2 = h["origin"] as Vector2
		d = (v.pos - o) if o.distance_to(v.pos) > 1.0 else Vector2.ZERO
	return d.length_squared() > 0.001 and d.normalized().dot(Vector2.from_angle(v.facing)) >= BACK_DOT


## A blow while he waits: on his back it starts the fight; on his trays it glances.
func take_hit(hit: LxHit) -> int:
	var h: Dictionary = v._read_hit(hit)
	if not v.arena_rect.grow(ARENA_PAD).has_point(v._get_wick_pos()): # from the doorway: out of his workshop
		v.clank_t = 0.12
		stats["out"] = int(stats["out"]) + 1
		v._emit_enemy_hit(hit, HR.GLANCED)
		return HR.GLANCED
	if not _from_back(h):
		v.clank_t = 0.14
		stats["front"] = int(stats["front"]) + 1
		v.stage.play_sfx("shield_clang", v.pos)
		v._emit_enemy_hit(hit, HR.BLOCKED)
		return HR.BLOCKED
	var before: float = v.hp
	v.hp = maxf(1.0, v.hp - maxf(chunk, float(h["damage"]) * LxClockworkValetBoss.KEY_MULT))
	v.flash_t = 0.14
	var rel: Vector2 = (h["origin"] as Vector2) - v.pos
	if rel.length() > 0.01: v.knock = -rel.normalized() * 14.0
	stats["src"] = str(h["source"]); stats["dmg"] = before - v.hp
	v.set_meta(BAR_FROM, before)
	_wake(false)
	v.stage.play_sfx("d4j_valet_chip", v.pos)
	v.stage.play_sfx("d4j_valet_ratchet", v.pos)
	v._emit_enemy_hit(hit, HR.OPENED)
	return HR.OPENED


## The fight starts: from the blow (woke_t 0: the jolt, then the snap), or quietly (an engage() call: he turns at once).
func _wake(quiet: bool) -> void:
	waiting = false
	woke_t = SNAP_AT if quiet else 0.0
	stats["quiet"] = quiet
	stats["at"] = t
	if v.has_meta(DORMANT): v.remove_meta(DORMANT)
	if v.has_meta(LxHurtShape.EXTRA): v.remove_meta(LxHurtShape.EXTRA)
	v.intro_duration = INTRO_S
	if not quiet:
		v.engage()


## Called by the brain's engage() override: anything that starts the fight while he waits wakes him quietly.
func wake_quiet() -> void:
	if waiting:
		_wake(true)


## In the fight's intro (LxBossBase INTRO), every tick: the jolt with his back still turned, then the snap round.
func intro_tick(dt: float) -> void:
	if woke_t < 0.0:
		return
	woke_t += dt
	if v._intro_show:
		if v.boss_state == BS.INTRO and woke_t < SNAP_AT:
			v.facing = (gaze - v.pos).angle() if gaze != Vector2.INF else v.facing # held (the kit turns him a little a tick)
			v._key_spin -= dt * 14.0 # the key slips back a few teeth
		else:
			v._intro_show = false # he snaps round to the light in Wick's hand: trays up, key sheathed
			var wp: Vector2 = v._get_wick_pos()
			if wp.distance_to(v.pos) > 1.0: v.facing = (wp - v.pos).angle()
			v.stage.play_sfx("shield_clang", v.pos)
	if woke_t > 1.4 and v.has_meta(BAR_FROM):
		v.remove_meta(BAR_FROM)
