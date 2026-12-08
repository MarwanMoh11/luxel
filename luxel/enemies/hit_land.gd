class_name LxHitLand
extends RefCounted
## D11 HITLAND (blind round 7 cost #2, "hits don't land both ways"; notes docs/fullgame/compete/work/D11_HITLAND.md).
## Visual and timing only: no damage, HP, AI, tell, hurt-shape or knockback number changes anywhere.
##  - BOSS FLINCH (LxHitReact): a landed hit inside a boss's designed opening (the Clockwork Valet's unwind = his key
##    window, the Chandelier's open heart, the Curfew Keeper's recovery or posture break, any boss's recover/stagger)
##    jolts the drawn body FLINCH_PX along the hit in one frame, holds FLINCH_HOLD and is back by FLINCH_S. Drawing
##    only (LxHurtShape tests the sim position, so what can be hit never moves). Outside an opening boss hits stay
##    quiet (DEMO_STANDARDS 6); ordinary foes are untouched. The Keeper still swallows the light (no flash, no marks):
##    only his drawn body flinches.
##  - BOSS DEATH BEAT (LxBossDeathBeat): the killing blow holds the world, the body staggers and kneels, then falls
##    with the defeat burst; reward cards wait for it.
##  - WICK (LxWickHurtBeat, hud_juice.gd): a hurt pose through the hurt hit-stop, a heart breaking over him and out of
##    the HUD; his death a beat (the blow holds, he falls, the lantern gutters, the dark closes) before the card.
## `-- hitland=0` turns all of it off (the D10 look and timing) for A/B captures.

const FLINCH_PX: float = 3.0 ## px a heavy blow (throw, zip, recall, dash, back hit) jolts the boss inside an opening
const FLINCH_PX_BOLT: float = 2.0 ## px a bolt jolts it (a held stream re-jolts every FLINCH_RETRIG s at most)
const FLINCH_HOLD: float = 0.07 ## s held at full jolt (~4 frames: seen at 1x)
const FLINCH_S: float = 0.20 ## s from the hit until the body is back
const FLINCH_RETRIG: float = 0.12 ## a new jolt waits this long after the last one (a beam's ticks never buzz)

static var on: bool = true
static var _read: bool = false


static func enabled() -> bool:
	if not _read:
		_read = true
		for a: String in OS.get_cmdline_user_args():
			if a == "hitland=0": on = false
	return on


## True while `e` is in its designed opening (the punish window the fight teaches).
static func in_opening(e: LxEnemyBrain, result: int) -> bool:
	if e == null or not is_instance_valid(e) or result < LxEnemyBrain.HitResult.CHIPPED or result == LxEnemyBrain.HitResult.KILLED:
		return false
	if e is LxBossBase:
		var bs: int = (e as LxBossBase).boss_state
		if bs in [LxBossBase.BossState.DEATH, LxBossBase.BossState.INTRO, LxBossBase.BossState.TELL, LxBossBase.BossState.COMMIT]:
			return false
		if e.has_method(&"heart_open"): # the Chandelier: her open heart (grounded or staggered)
			return bool(e.call(&"heart_open"))
		return bs == LxBossBase.BossState.RECOVER or bs == LxBossBase.BossState.STAGGER or result == LxEnemyBrain.HitResult.OPENED
	if e.kind == "curfew_keeper": # his recovery (the punish window) or a posture break
		return e.state == LxEnemyBrain.State.RECOVER or e.state == LxEnemyBrain.State.STAGGER
	return false


## The jolt (px) for `hit` inside an opening.
static func flinch_px(hit: Object) -> float:
	var src: String = str(hit.get("source")) if hit != null else ""
	return FLINCH_PX_BOLT if src == "bolt" or src == "prism_bolt" or src == "beam" else FLINCH_PX
