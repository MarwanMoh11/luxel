class_name LxBossDeathBeat
extends Node2D
## D11 HITLAND (blind round 7 cost #2: "the Valet's death is abrupt", 10 01:17-01:18): a boss's death is a beat, not a
## cut. Started by LxDamageFx.spawn_boss_defeat_burst (every boss but the Curfew Keeper, whose death is his own,
## keeper_death.gd); `-- hitland=0` keeps the D10 cut. Timing and drawing only: the kill, HP, rewards and flags happen
## exactly when they did (LxBossBase._begin_death / _finalize_death are untouched).
## D11 DEATHWAIT: what the fall SHOWS waits for the beat's end (one hook, every boss): the boss's shard jackpot is
## credited at the kill but held here (defer_shards, from LxShardDrops.drop) and bursts from the body when the beat
## ends; a reward drop spawned while a beat runs (the Valet's Hood, the Clapper, a half lantern) waits unseen
## (LxRewardDrop St.WAIT, on running()) and then pops exactly as before. No beat (`-- hitland=0`, the Keeper) = no wait.
##   HOLD    the killing blow freezes the world (Lx.hitstop) while the body shudders in its last drawn pose, lit warm;
##   STAGGER the world runs slow (SLOW, easing back) while it staggers back along the blow, its light going out
##           (the Clockwork Valet: his stumble, then he kneels);
##   FALL    it sinks and fades in steps, and the defeat burst (rings, sparks, the floor star) goes off there.
## The body is drawn by this node, a sibling of the boss (its last LxSpriteSheet draws, `lx_rec_draws`, or its sheet):
## the boss's own _draw shows nothing once it is DEAD. While the beat runs it is in the reward card's overlay group, so a
## card (the half lantern, the Hood) opens after it, never over it. Its dying light: a copy of the body drawn above the
## night (GLOW_LAYER, as LxHitVisible's flash) fades from GLOW_A to nothing over the beat, so the dark body reads at 1x.

const HOLD_S: float = 0.30
const STAGGER_S: float = 0.50
const KNEEL_S: float = 0.40
const FALL_S: float = 0.45
const SLOW: float = 0.35 ## world time scale as the stagger starts (eases back to 1 over STAGGER_S + KNEEL_S)
const BACK_PX: float = 6.0 ## px the body staggers back along the killing blow
const SINK_PX: float = 4.0 ## px it sinks as it falls
const CARD_GROUP: StringName = &"lx_card_overlay" ## LxRewardCard waits while a node of this group is in the tree
const META: StringName = &"lx_death_beat"
## Bosses whose sheet carries a crumple: [the stagger anim, the kneel anim]. Others keep their last drawn pose.
const POSES: Dictionary = {"clockwork_valet": ["stumble", "kneel_fix"]}
const GLOW_LAYER: int = 6 ## above the darkness (5), under the foe rims (7), Wick's contact (8) and the HUD (10)
const GLOW_A: float = 0.8


class Glow extends Node2D: # the body's own dying light, above the night
	var beat: LxBossDeathBeat = null
	func _draw() -> void:
		if beat != null and is_instance_valid(beat): beat._draw_glow(self)

static var beats: int = 0 ## beats started (checks read it)
static var _live: Array[LxBossDeathBeat] = []
static var _after: Array[Callable] = [] ## celebrations a kill fired, run when the beats end (after)

var kind: String = ""
var isl: int = 1
var dir: Vector2 = Vector2.ZERO ## the killing blow's travel (the body staggers along it)
var facing: Vector2 = Vector2.RIGHT
var sheet: LxSpriteSheet = null
var sc: Vector2 = Vector2.ONE
var vis_off: Vector2 = Vector2.ZERO
var last: Array = [] ## the boss's last drawn frame: LxSpriteSheet._rec_draw entries [tex, dst, src, origin, scale]
var rebase: Vector2 = Vector2.ZERO ## the boss canvas's origin relative to this node (a hit nudge it was drawn with)
var t: float = 0.0 ## the beat's clock: the later of its own process time and the HUD's (sim) time
var _t_real: float = 0.0
var _t_hud: float = 0.0
var burst_done: bool = false
var glow: Glow = null
var _shards: Array = [] ## held jackpots: [at, total, tier], credited at the kill, burst when the beat ends


## Starts the beat for `boss` (just killed). False when off or not for this boss: the caller fires the burst at once.
static func start(boss: LxEnemyBrain) -> bool:
	if not LxHitLand.enabled() or boss == null or not is_instance_valid(boss) or boss.kind == "curfew_keeper":
		return false
	var par: Node = boss.get_parent()
	if par == null or not boss.is_inside_tree():
		return false
	if boss.has_meta(META) and is_instance_valid(boss.get_meta(META)):
		return true
	var b := LxBossDeathBeat.new()
	b.name = "LxBossDeathBeat"
	b._take(boss)
	par.add_child(b)
	var cl := CanvasLayer.new()
	cl.layer = GLOW_LAYER
	cl.follow_viewport_enabled = true
	b.add_child(cl)
	b.glow = Glow.new()
	b.glow.beat = b
	b.glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cl.add_child(b.glow)
	boss.set_meta(META, b)
	b.add_to_group(CARD_GROUP)
	_live.append(b)
	beats += 1
	if Lx.hitstop != null and is_instance_valid(Lx.hitstop):
		Lx.hitstop.trigger(HOLD_S)
		Lx.hitstop.trigger_slowmo(SLOW, STAGGER_S + KNEEL_S)
	return true


## True while any boss's death beat runs: a reward drop spawned now waits for it (LxRewardDrop St.WAIT).
static func running() -> bool:
	for b: LxBossDeathBeat in _live:
		if is_instance_valid(b) and b.is_inside_tree() and not b.is_queued_for_deletion():
			return true
	return false


## True while `e` (a boss just killed) has its death beat running: an enemy_killed listener defers its fx with after().
static func holds(e: Object) -> bool:
	if e == null or not is_instance_valid(e) or not e.has_meta(META):
		return false
	var b: Variant = e.get_meta(META)
	return b is LxBossDeathBeat and is_instance_valid(b) and _live.has(b as LxBossDeathBeat)


## D11 DEATHWAIT round 2, the one hook for "nothing celebratory on the kill frame": runs `cb` once every running death
## beat has ended, or at once when none runs (`-- hitland=0`, the Curfew Keeper, any ordinary kill). Bursts, pillars,
## rings, decals, Pip's cheer, a room's relight wave: the fall reads alone, then they all play. A room left before the
## beat ends drops the queue (its effects belonged to that room).
static func after(cb: Callable) -> void:
	if not running():
		cb.call()
		return
	_after.append(cb)


## D11 DEATHWAIT round 3 (Marwan: "drop the pillar on bosses"): runs `cb` only when no death beat runs. A boss whose
## beat runs keeps its own rings at the fall, then the jackpot and the reward; a generic boss-kill burst (a pillar,
## rings, a floor star, a big kill light) is skipped for it. `-- hitland=0`, the Keeper and ordinary kills: as before.
static func unless_beat(cb: Callable) -> void:
	if not running(): cb.call()


static func _flush_after() -> void:
	if running():
		return
	var q: Array[Callable] = _after.duplicate()
	_after.clear()
	for cb: Callable in q:
		if cb.is_valid(): cb.call()


## LxShardDrops.drop for a boss whose beat runs: credits `total` now (saves and checks see it at the kill, as before),
## keeps it back from the HUD counter and bursts it from the body when the beat ends. False = no beat: drop at once.
static func defer_shards(enemy: Object, at: Vector2, total: int, tier: int) -> bool:
	if enemy == null or not is_instance_valid(enemy) or not (enemy as Object).has_meta(META) or Lx.state == null:
		return false
	var b: Variant = (enemy as Object).get_meta(META)
	if not (b is LxBossDeathBeat) or not is_instance_valid(b) or (b as LxBossDeathBeat).is_queued_for_deletion():
		return false
	Lx.state.shards = maxi(0, Lx.state.shards + total)
	LxShardDrops.hold(total)
	(b as LxBossDeathBeat)._shards.append([at, total, tier])
	return true


## The held jackpots go out (`show`: from the body as a burst; false = the room was left: the counter just rolls up).
func _release_shards(show: bool) -> void:
	for en: Variant in _shards:
		var e: Array = en as Array
		var total: int = int(e[1])
		LxShardDrops.release_held(total)
		var sd: LxShardDrops = LxShardDrops.instance() if show else null
		if sd != null: sd._spawn(e[0] as Vector2, total, int(e[2]))
		elif Lx.events != null: Lx.events.shard_collected.emit(total)
	_shards.clear()


## The killing blow's direction, once LxHitReact knows it (after the burst call).
static func aim(boss: LxEnemyBrain, d: Vector2) -> void:
	if boss == null or not boss.has_meta(META):
		return
	var b: Variant = boss.get_meta(META)
	if b is LxBossDeathBeat and is_instance_valid(b) and d.length_squared() > 0.001:
		(b as LxBossDeathBeat).dir = d.normalized()


func _take(boss: LxEnemyBrain) -> void:
	position = boss.pos.round()
	z_index = boss.z_index
	z_as_relative = boss.z_as_relative
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS # real time: it runs through the hit-stop it asks for
	kind = boss.kind
	isl = boss.island_id if boss.island_id > 0 else (Lx.state.island_id if Lx.state != null else 1)
	facing = Vector2.from_angle(boss.facing)
	sheet = boss._sprite_sheet
	sc = boss._sprite_scale
	vis_off = boss._visual_offset()
	rebase = (boss.position - position).round()
	var rec: Variant = boss.get_meta(&"lx_rec_draws", null)
	if rec is Array and Engine.get_process_frames() - int(boss.get_meta(&"lx_rec_frame", -99)) <= 3:
		for en: Variant in rec as Array:
			if en is Array and (en as Array).size() >= 5 and (en as Array)[0] is Texture2D:
				last.append((en as Array).duplicate())
	if Lx.player is Node2D and is_instance_valid(Lx.player):
		var away: Vector2 = boss.pos - (Lx.player as Node2D).global_position
		if away.length_squared() > 0.01:
			dir = away.normalized()


## The HUD's clock (hud_juice.gd, ticked by the sim's tick_sim in checks that step it): a beat never outlives the frames
## that hold the reward cards and the exits, even where no process frame runs.
static func tick_hud(delta: float) -> void:
	for b: LxBossDeathBeat in _live.duplicate():
		if is_instance_valid(b) and b.is_inside_tree():
			b._t_hud += minf(delta, 0.05); b._advance()
		else:
			_live.erase(b)


func _process(delta: float) -> void:
	_t_real += minf(delta, 0.05)
	_advance()


func _exit_tree() -> void:
	_live.erase(self)
	_release_shards(false) # cut short (the room was left): what it held is paid without the show
	if not running(): _after.clear() # ended normally: already run; cut short: that room's celebrations are gone


func _advance() -> void:
	t = maxf(_t_real, _t_hud)
	if is_queued_for_deletion(): return
	if not burst_done and t >= HOLD_S + STAGGER_S + KNEEL_S:
		burst_done = true
		LxDamageFx.defeat_burst_at(global_position, isl, false)
	if t >= HOLD_S + STAGGER_S + KNEEL_S + FALL_S:
		remove_from_group(CARD_GROUP)
		_live.erase(self)
		_release_shards(true) # D11 DEATHWAIT: the jackpot bursts once the body has gone
		_flush_after() # and every celebration the kill fired (after)
		queue_free()
		return
	queue_redraw()
	if glow != null:
		glow.global_position = global_position
		glow.queue_redraw()


func _draw() -> void:
	_pose(self, 1.0)


## The light leaving the body: alpha over the beat (0 once fallen).
func _glow_a() -> float:
	var hold_end: float = HOLD_S
	if t < hold_end: return GLOW_A
	var u: float = clampf((t - hold_end) / (STAGGER_S + KNEEL_S + FALL_S * 0.5), 0.0, 1.0)
	return GLOW_A * (1.0 - u) * (1.0 - u)


func _draw_glow(ci: CanvasItem) -> void:
	var a: float = _glow_a() * (0.6 if LxHudFx.flash_reduced() else 1.0)
	if a > 0.02: _pose(ci, a)


## The body this frame on `ci` (this node, or the glow above the night at alpha `ga`).
func _pose(ci: CanvasItem, ga: float) -> void:
	var fred: bool = LxHudFx.flash_reduced()
	var d: Vector2 = dir if dir != Vector2.ZERO else Vector2.RIGHT
	var poses: Array = POSES.get(kind, []) as Array
	if t < HOLD_S: # the blow holds: a warm lift fading over 0.1 s, a 1 px shudder
		var k: float = 1.0 + (0.5 if fred else 0.9) * clampf(1.0 - t / 0.10, 0.0, 1.0)
		var j: float = 0.0 if (t < 0.05 or fred) else (1.0 if (int(t * 60.0) / 2) % 2 == 0 else -1.0)
		_body(ci, (d * 2.0 + Vector2(j, 0.0)).round(), Color(k, k * 0.92, k * 0.80, ga), "", 0.0)
		return
	var u_st: float = clampf((t - HOLD_S) / STAGGER_S, 0.0, 1.0)
	var back: Vector2 = d * lerpf(2.0, BACK_PX, 1.0 - (1.0 - u_st) * (1.0 - u_st))
	if t < HOLD_S + STAGGER_S:
		var dim: float = 1.0 - 0.18 * u_st
		_body(ci, back.round(), Color(dim, dim, dim * 0.96, ga), str(poses[0]) if poses.size() > 0 else "", t - HOLD_S)
		return
	var kneel: String = str(poses[1]) if poses.size() > 1 else ""
	if t < HOLD_S + STAGGER_S + KNEEL_S:
		var u_kn: float = (t - HOLD_S - STAGGER_S) / KNEEL_S
		var dim2: float = 0.82 - 0.12 * u_kn
		_body(ci, (back + Vector2(0.0, 1.0)).round(), Color(dim2, dim2, dim2 * 0.95, ga), kneel, t - HOLD_S - STAGGER_S)
		return
	var u_f: float = clampf((t - HOLD_S - STAGGER_S - KNEEL_S) / FALL_S, 0.0, 1.0)
	var a: float = 1.0 - floorf(u_f * 4.0) / 4.0 # fades in four steps, as the night takes it
	_body(ci, (back + Vector2(0.0, 1.0 + roundf(u_f * SINK_PX))).round(), Color(0.7, 0.7, 0.67, a * ga), kneel, KNEEL_S)


## Draws the body offset by `off` (whole px): `anim` from its sheet at `at_s`, or its last drawn frame when "".
func _body(ci: CanvasItem, off: Vector2, mod: Color, anim: String, at_s: float) -> void:
	if not anim.is_empty() and sheet != null and sheet.draw_actor(ci, vis_off + off, anim, facing, at_s, mod, sc):
		return
	if last.is_empty():
		if sheet != null:
			sheet.draw_actor(ci, vis_off + off, "stagger", facing, 0.0, mod, sc)
		return
	for en: Variant in last:
		var e: Array = en as Array
		ci.draw_set_transform_matrix(Transform2D(0.0, off + rebase) * Transform2D(0.0, e[4] as Vector2, 0.0, e[3] as Vector2))
		ci.draw_texture_rect_region(e[0] as Texture2D, e[1] as Rect2, e[2] as Rect2, mod)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
