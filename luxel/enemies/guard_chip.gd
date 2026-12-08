class_name LxGuardChip
extends Node2D
## Blocked hits count (Marwan, 2026-12-04: "The Clockwork's front should still take damage, but negligible. Overall,
## blocked hits should do damage, incredibly weak, and still have negative effects, so the player feels he is always
## doing something."). One shared rule for every foe and boss, run from LxEnemyBrain._emit_enemy_hit on a BLOCKED or
## GLANCED result (a shield, the eagle's brass, the hog's curled thorns, the Valet's trays, the Chandelier's cage...):
##   1. CHIP: the blow takes SHARE of its own damage (8 %; 5 % on a boss). A blocked bolt (0.35) chips 0.028: an eagle
##      (9.25 hp) shot only on its brass would need ~330 bolts, about a minute of nonstop fire, so it never replaces the
##      room's answer; a blocked lantern throw (2.0) chips 0.16, the size of a scratch. A chip never takes a foe below
##      FLOOR_SHARE of its life (a blocked hit never kills: the intended blow always finishes it), never takes a boss
##      across its next phase line or below its own floor (the Chandelier's chains), and never staggers anything.
##   2. DENTS: each chip leaves a 1 px dent at the contact (a heavy blow two; up to DENT_MAX). Dents pay off later,
##      never as a stagger:
##      - a roster foe: on its next own attack, its recovery after that attack lasts DENT_BONUS longer per dent (0.08 s,
##        at most 0.24 s). It still attacks first; it is just slower out of it: a wider punish window you earned. Never
##        a tell, a stagger or poise (LxPoise).
##      - a boss: its next designed opening lasts DENT_BONUS_BOSS longer per dent (0.06 s, at most 0.18 s): the Valet's
##        unwind, the Chandelier's chain drop, a kit boss's guard break. Nothing opens it early (its owed turn holds).
##        (A longer boss recovery was tried first: it only slowed the fight, the Valet's stand-and-shoot bot lived
##        11 -> 68 s and the Chandelier's ttk went 37.7 -> 43.4 s.)
##      Dents wear off when it isn't struck (from 1.5 s after the last one: DENT_FADE per second, a boss DENT_FADE_BOSS).
##   3. FEEDBACK (quiet, D4 "Hits are quiet": no flash, no squash, no shake, the foe doesn't flinch): a small bright
##      tick over the dull rejection clank that climbs G-A-Bb (D harmonic minor) with the dent count; when the dents
##      pay off, the marks glint gold once and a soft chime rings.
## Not for: the Curfew Keeper (swallows the light: nothing eases him), the Light Thief (eats bolts: bait it), a foe that
## can't be touched (the owl high up: the bolt passes under), a foe whose ground Wick stands outside (no free wear from a
## safe strip: the eagle's r1 strip, the hog's ground), invulnerable or intro/phase-shift glances, hazards and toys.

const NODE_NAME: StringName = &"LxGuardChip"
const SHARE: float = 0.08
const SHARE_BOSS: float = 0.05
const FLOOR_SHARE: float = 0.15
const DENT_MAX: int = 3
const DENT_BONUS: float = 0.08
const DENT_BONUS_BOSS: float = 0.06
const DENT_FADE: float = 0.25
const DENT_FADE_BOSS: float = 0.1
const DENT_HOLD: float = 1.5
const PAY_LIFE: float = 0.45
const SKIP_KINDS: PackedStringArray = ["curfew_keeper", "snatcher", "gull_thief", "moonshade_snatcher"]
const WICK_SOURCES: PackedStringArray = ["bolt", "prism_bolt", "beam", "throw", "recall", "zip", "dash", "sunflare"]
const PAL: Dictionary = LxPalette.PAL
## QA switch for before/after measurements: `-- guard_chip=0` on any check turns the rule off (no chip, no dents).
static var enabled: bool = not OS.get_cmdline_user_args().has("guard_chip=0")
static var pay_on: bool = not OS.get_cmdline_user_args().has("guard_pay=0") ## `-- guard_pay=0`: chips and dents, no pay-off

var host: LxEnemyBrain = null
var dents: float = 0.0
var marks: Array[Vector2] = [] ## dent spots in the host's space, stored against its facing (so they turn with it)
var since: float = 99.0 ## seconds since the last chip
var pay_t: float = 0.0 ## > 0: the dents just paid off (gold glint, then fade)
var pay_marks: Array[Vector2] = []
var chips: int = 0 ## stats for the checks
var chip_total: float = 0.0
var paid: int = 0
var bonus_total: float = 0.0
var _sfx_cd: float = 0.0


## LxEnemyBrain._emit_enemy_hit: every result a brain reports passes here; only rejections chip.
static func on_result(e: LxEnemyBrain, hit: Object, result: int) -> void:
	if not enabled or result > LxEnemyBrain.HitResult.BLOCKED or not (hit is LxHit) or not allowed(e, hit as LxHit):
		return
	var h: LxHit = hit as LxHit
	var boss: bool = e is LxBossBase
	var amt: float = h.damage * (SHARE_BOSS if boss else SHARE)
	var floor_hp: float = floor_for(e)
	var gc: LxGuardChip = _node(e, true)
	if gc == null:
		return
	var took: float = clampf(amt, 0.0, maxf(0.0, e.hp - floor_hp))
	if took > 0.0:
		e.hp -= took
	gc.chips += 1
	gc.chip_total += took
	gc._dent(h, e)


static func allowed(e: LxEnemyBrain, h: LxHit) -> bool:
	if e == null or not is_instance_valid(e) or e.state == LxEnemyBrain.State.DEAD or h.damage <= 0.0:
		return false
	if SKIP_KINDS.has(e.kind) or not WICK_SOURCES.has(h.source) or not e.is_targetable():
		return false
	if e.has_meta(&"no_guard_chip") and bool(e.get_meta(&"no_guard_chip")):
		return false
	if e.has_method("_is_hit_invulnerable") and bool(e.call("_is_hit_invulnerable")):
		return false
	if e is LxBossBase:
		var b: LxBossBase = e as LxBossBase
		if not b.engaged or b.boss_state in [LxBossBase.BossState.INTRO, LxBossBase.BossState.PHASE_SHIFT, LxBossBase.BossState.DEATH, LxBossBase.BossState.IDLE]:
			return false
	var g: Variant = e.get(&"ground") # a foe with a ground can't be worn from outside its reach
	if g is Rect2 and (g as Rect2).has_area():
		if not bool(e.call("_has_player")) or not (g as Rect2).grow(4.0).has_point(e.call("_get_wick_pos") as Vector2):
			return false
	return true


## The lowest hp a chip may leave: FLOOR_SHARE of its life; a boss also keeps above its next phase line and its own floor.
static func floor_for(e: LxEnemyBrain) -> float:
	var f: float = e.max_hp * FLOOR_SHARE
	if e is LxBossBase:
		var ratio: float = e.hp / maxf(0.01, e.max_hp)
		for th: float in (e as LxBossBase).phase_thresholds:
			if ratio > th:
				f = maxf(f, th * e.max_hp + 0.01)
		if e.has_method("_hp_floor"):
			f = maxf(f, float(e.call("_hp_floor")))
	return f


## Extra seconds its dents earned, spent on: a foe's recovery after its own attack (LxEnemyBrain.tick, COMMIT -> RECOVER);
## a boss's designed opening (LxBossBase.add_stagger's break, the Valet's unwind, the Chandelier's chain drop).
static func take_dent_bonus(e: LxEnemyBrain) -> float:
	var gc: LxGuardChip = _node(e, false)
	if gc == null or not pay_on:
		return 0.0
	var n: int = mini(DENT_MAX, floori(gc.dents + 0.001))
	if n <= 0:
		return 0.0
	var bonus: float = float(n) * (DENT_BONUS_BOSS if e is LxBossBase else DENT_BONUS)
	gc.paid += 1
	gc.bonus_total += bonus
	gc.pay_marks = gc.marks.duplicate()
	gc.marks.clear()
	gc.dents = 0.0
	gc.pay_t = PAY_LIFE
	e._emit_sfx("e3_guard_pay")
	gc.set_process(true)
	gc.queue_redraw()
	return bonus


static func dents_of(e: LxEnemyBrain) -> float:
	var gc: LxGuardChip = _node(e, false)
	return gc.dents if gc != null else 0.0


static func _node(e: LxEnemyBrain, make: bool) -> LxGuardChip:
	if e == null or not is_instance_valid(e):
		return null
	var gc: LxGuardChip = e.get_node_or_null(NodePath(String(NODE_NAME))) as LxGuardChip
	if gc == null and make and e.is_inside_tree():
		gc = LxGuardChip.new()
		gc.name = NODE_NAME
		gc.host = e
		e.add_child(gc)
	return gc


func _dent(h: LxHit, e: LxEnemyBrain) -> void:
	since = 0.0
	var add: float = 2.0 if h.is_heavy() else 1.0
	var before: int = floori(dents + 0.001)
	dents = minf(float(DENT_MAX), dents + add)
	var now: int = floori(dents + 0.001)
	var d: Vector2 = h.dir.normalized() if h.dir.length_squared() > 0.001 else Vector2.RIGHT
	var local: Vector2 = ((h.get_meta(&"lx_contact") as Vector2) - e.global_position) if h.has_meta(&"lx_contact") else -d * maxf(3.0, e.body_radius)
	if h.is_bolt() and h.has_meta(&"lx_contact"): # CHAND_DEFLECT: the dent on the drawn face the bolt reached
		local = (LxGuardContact.find(e, h.get_meta(&"lx_contact") as Vector2, d)["at"] as Vector2) - e.global_position
	var mark: Vector2 = local.rotated(-e.facing)
	if now > before or marks.size() < now:
		marks.append(mark)
		while marks.size() > DENT_MAX:
			marks.remove_at(0)
	if _sfx_cd <= 0.0:
		_sfx_cd = 0.07
		e._emit_sfx("e3_guard_chip_%d" % clampi(now, 1, DENT_MAX))
	set_process(true)
	queue_redraw()


func _ready() -> void:
	if host == null:
		host = get_parent() as LxEnemyBrain


func _process(delta: float) -> void:
	if host == null or not is_instance_valid(host):
		return
	var dt: float = minf(delta, 0.05)
	since += dt
	_sfx_cd = maxf(0.0, _sfx_cd - dt)
	if since > DENT_HOLD and dents > 0.0:
		dents = maxf(0.0, dents - (DENT_FADE_BOSS if host is LxBossBase else DENT_FADE) * dt)
		while marks.size() > ceili(dents - 0.001):
			marks.remove_at(0)
	pay_t = maxf(0.0, pay_t - dt)
	if pay_t <= 0.0:
		pay_marks.clear()
	if dents <= 0.0 and pay_t <= 0.0:
		set_process(false)
	queue_redraw()


func _draw() -> void:
	if host == null or not is_instance_valid(host) or host.state == LxEnemyBrain.State.DEAD:
		return
	var rot: float = host.facing
	var a: float = clampf(dents - float(marks.size()) + 1.0, 0.4, 1.0) # the oldest dent fades out first
	for i: int in marks.size():
		_draw_dent(marks[i].rotated(rot), PAL["cream"] as Color, (a if i == 0 else 1.0) * 0.85)
	if pay_t > 0.0:
		var k: float = pay_t / PAY_LIFE
		var fred: bool = LxHudFx.flash_reduced()
		var col: Color = PAL["gold"] as Color if (k > 0.8 and not fred) else PAL["apricot"] as Color
		for m: Vector2 in pay_marks:
			_draw_dent(m.rotated(rot), col, k)


## A dent: a 2 px scratch across the face with a 1 px dark pit under it (reads on light and dark bodies alike).
func _draw_dent(p: Vector2, col: Color, alpha: float) -> void:
	var q: Vector2 = p.round()
	draw_rect(Rect2(q + Vector2(0, 1), Vector2(1, 1)), Color(PAL["void"] as Color, 0.7 * alpha))
	draw_rect(Rect2(q + Vector2(-1, 0), Vector2(2, 1)), Color(col, alpha))
