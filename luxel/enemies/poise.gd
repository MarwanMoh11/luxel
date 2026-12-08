class_name LxPoise
extends RefCounted
## No stagger lock (Marwan, 2026-12-04: "make sure no enemy can get stagger locked"). Shared by every roster foe through
## LxEnemyBrain.tick (pre_tick before the kind's brain, post_tick after it), so no kind's own hit code has to change:
## - A stagger can't be extended or re-triggered by blows while it runs (the timer never goes up between ticks).
## - When a stagger ends the foe has POISE: until it starts an attack (COMMIT) or POISE_MAX passes, a heavy blow causes
##   no stagger: the blow lands (damage, knock, flash) but the foe goes on with what it was doing, a tell included.
## - Staggers in a row without the foe attacking between them get shorter (DR).
## - Hits never reset a tell to its start (its timer never goes up between ticks).
## Designed counters are untouched: a blow on a committed attack (the hog's flip, a counter-hit) and a kind's own
## staggers inside its tick (a crash into a wall, a lamp's dazzle) are the foe's own doing. The Dusk bell's stun has its
## own cap and gap (LxDuskStunRule). Bosses (their kit's owed turn, LxBossBase), the Curfew Keeper (its posture and
## break immunity) and the thief (its own sub-states) keep their own rules.

const S := LxEnemyBrain.State
const POISE_MAX: float = 2.5 # after a stagger: at most this long before it can be staggered again without attacking
const DR: Array[float] = [1.0, 0.6, 0.35] # staggers in a row with no attack between them
const SKIP_KINDS: PackedStringArray = ["snatcher", "curfew_keeper"]


static func applies(eb: LxEnemyBrain) -> bool:
	return not eb.is_boss and eb.boss_id.is_empty() and not SKIP_KINDS.has(eb.kind)


static func _dusk_held(eb: LxEnemyBrain) -> bool:
	if eb.has_meta(&"lx_dusk_stunned"):
		return true
	var fz: Variant = eb.get(&"dusk_frozen_t") # the lamp butler answers the bell itself
	return fz is float and float(fz) > 0.0


## A designed opening set from outside the foe (a bell's crack, e.g. the War wave on a chandelet): poise leaves it be.
## Call right after setting the foe's STAGGER and its timer.
static func designed(eb: LxEnemyBrain) -> void:
	eb.pz_state = S.STAGGER
	eb.pz_timer = eb.state_timer


## Before the kind's brain: judge what blows did since the last tick.
static func pre_tick(eb: LxEnemyBrain, dt: float) -> void:
	eb.poise_t = maxf(0.0, eb.poise_t - dt)
	eb.dusk_guard_t = maxf(0.0, eb.dusk_guard_t - dt)
	if not applies(eb) or eb.state == S.DEAD:
		return
	var was: int = eb.pz_state
	if eb.state == S.STAGGER and not _dusk_held(eb):
		if was != S.STAGGER and was >= 0:
			if was == S.COMMIT:
				pass # a counter on a committed attack: the foe acted (the hog's flip); full length
			elif eb.poise_t > 0.0:
				eb.state = was # poise: the blow lands (damage, knock, flash), but it goes on with what it was doing
				eb.state_timer = eb.pz_timer
				if was == S.TELL:
					eb.call("_claim_token", true) # the attack it is owed goes on
				eb.poised_blows += 1
			else:
				eb.state_timer *= DR[mini(eb.stag_chain, DR.size() - 1)]
				eb.stag_chain += 1
		elif was == S.STAGGER and eb.state_timer > eb.pz_timer + 0.001:
			eb.state_timer = eb.pz_timer # a blow while staggered never holds it longer
	elif eb.state == S.TELL and was == S.TELL and eb.state_timer > eb.pz_timer + 0.001:
		eb.state_timer = eb.pz_timer # a blow never sends a tell back to its start
	_note(eb, was)


## After the kind's brain: what the foe did itself this tick.
static func post_tick(eb: LxEnemyBrain) -> void:
	if not applies(eb):
		return
	_note(eb, eb.pz_state)


static func _note(eb: LxEnemyBrain, was: int) -> void:
	var now: int = eb.state
	if was == S.STAGGER and now != S.STAGGER and now != S.DEAD:
		eb.poise_t = POISE_MAX # the stagger is over: its turn comes before the next one
	if now == S.COMMIT and was != S.COMMIT:
		eb.poise_t = 0.0 # it attacked: it can be punished again in full
		eb.stag_chain = 0
	eb.pz_state = now
	eb.pz_timer = eb.state_timer
