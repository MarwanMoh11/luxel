class_name LxValetNudge
extends RefCounted
## The Clockwork Valet's stall nudge (Marwan, D7 / BOSS-7): a player who keeps the lantern in hand and shoots his
## trays survives but never wins (he returns the bolts, nothing else happens). After STALL_S seconds, or STALL_RETURNS
## Return Services, with no progress (no bow, fetch, lamp lure, unwind or key hit), the world nudges, wordless: his gaze
## line flicks off Wick for GLANCE_S to the light he would turn to (a floor hook on his far side, or before lights-out
## the nearest bench lamp; after lights-out a cold lamp on his far side), with a gold ring and a soft chime there; it
## repeats every REPEAT_S while the stall lasts. His facing, tells, damage and Wick's hearts are untouched (draw only).
## Pip reads `stalled()` (valet_pip.gd): its bait beat comes up at once and repeats sooner. Driven from the brain's tick.

const STALL_S: float = 40.0
const STALL_RETURNS: int = 3
const GLANCE_S: float = 1.6
const REPEAT_S: float = 12.0
const BS := LxBossBase.BossState

var v: LxBossBase = null
var stall_t: float = 0.0
var glances: int = 0           # nudges fired this fight (tests read it)
var _glance_t: float = 0.0
var _cd: float = 0.0
var _at: Vector2 = Vector2.INF
var _progress: int = -1
var _base_returns: int = 0


func _init(boss: LxBossBase) -> void:
	v = boss


func reset() -> void:
	stall_t = 0.0; glances = 0; _glance_t = 0.0; _cd = 0.0; _at = Vector2.INF; _progress = -1; _base_returns = 0


func stalled() -> bool:
	var st: Dictionary = v.get("stats") as Dictionary
	return stall_t >= STALL_S or int(st.get("returns", 0)) - _base_returns >= STALL_RETURNS


## The glance's target while it shows (world coords), else Vector2.INF.
func glance_at() -> Vector2:
	return _at if _glance_t > 0.0 else Vector2.INF


func glance_k() -> float:
	return clampf(_glance_t / 0.35, 0.0, 1.0) * clampf((GLANCE_S - _glance_t) / 0.2 + 0.3, 0.0, 1.0)


func tick(dt: float) -> void:
	_glance_t = maxf(0.0, _glance_t - dt)
	_cd = maxf(0.0, _cd - dt)
	if not v.engaged or v.boss_state in [BS.INTRO, BS.DEATH, BS.IDLE]:
		return
	var st: Dictionary = v.get("stats") as Dictionary
	var prog: int = 0
	for k: String in ["bows", "fetches", "lamp_lures", "unwinds", "key_hits"]:
		prog += int(st.get(k, 0))
	if prog != _progress:
		_progress = prog; stall_t = 0.0; _base_returns = int(st.get("returns", 0)); _glance_t = 0.0; _cd = 0.0
		return
	stall_t += dt
	if not stalled() or _cd > 0.0 or int(v.get("lure")) != 0 or v.boss_state == BS.STAGGER:
		return
	var tgt: Object = _target()
	if tgt == null:
		return
	_at = (tgt as Node2D).global_position if tgt is Node2D else tgt.get("pos") as Vector2
	if tgt.get("kind") == "ws_bench_lamp" and tgt.has_method("get_light_pool"):
		var lp: Vector4 = tgt.call("get_light_pool") as Vector4
		if lp != Vector4.ZERO: _at = Vector2(lp.x, lp.y)
	_glance_t = GLANCE_S; _cd = REPEAT_S; glances += 1
	v.stage.play_sfx("prop_chime", _at)


## Before lights-out: a floor hook on his far side from Wick (it holds his bow), else the nearest lit bench lamp.
## After lights-out: a cold lamp on his far side (shoot it; he turns his back to trim it).
func _target() -> Object:
	var world: Node = v.world_ctx if v.world_ctx != null and is_instance_valid(v.world_ctx) else Lx.world
	if world == null or not world.has_method("get_interactables"):
		return null
	var wp: Vector2 = (Lx.player as Node2D).global_position if is_instance_valid(Lx.player) else v.pos
	var away: Vector2 = (v.pos - wp).normalized() if v.pos.distance_to(wp) > 1.0 else Vector2.UP
	var lights_out: bool = bool(v.get("lights_out"))
	var best: Object = null
	var bs: float = -INF
	for it_v: Variant in (world.call("get_interactables") as Array):
		if not (it_v is Object) or not is_instance_valid(it_v):
			continue
		var it: Object = it_v as Object
		var p: Vector2 = it.get("pos") as Vector2 if it.get("pos") is Vector2 else Vector2.INF
		if p == Vector2.INF:
			continue
		var s: float = -INF
		if not lights_out and it is LxLanternHook and (it as LxLanternHook).active:
			s = 10.0 + (p - v.pos).normalized().dot(away) * 4.0 - p.distance_to(v.pos) / 200.0
		elif str(it.get("kind")) == "ws_bench_lamp" and bool(it.get("in_arena")):
			if lights_out and bool(it.call("can_relight")):
				s = 10.0 + (p - v.pos).normalized().dot(away) * 4.0 - p.distance_to(v.pos) / 200.0
			elif not lights_out and bool(it.get("lit")):
				s = -p.distance_to(v.pos) / 100.0
		if s > bs:
			bs = s; best = it
	return best
