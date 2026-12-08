extends RefCounted
## D4J (Marwan, 2026-12-05: "minions strike in her gaps"): the ballroom has one attack turn (the room's director: one
## attacker at a time), and she used to keep it from her tell to the end of her recovery and take it back 0.35 s later,
## so a brood left alone almost never attacked. Now, once her strike is over and nothing of hers can still hit (her
## floor decals, promenade bands, candle rows, the lean), she hands the turn back during her recovery and holds off
## her next claim for a moment while one of her minions is ready to take it. Still one attacker at a time: a minion
## that takes the turn runs its own full tell and strike, and she waits for it (the token) before her next move.
## Never while a braked chain waits for her to tear it (the ordeal needs her move), and at most one minion turn every
## TURN_GAP_S. Drawing nothing; the FAIR log in manor_r11_check proves no minion attack overlaps her tell or strike.

const ES := LxEnemyBrain.State
const BS := LxBossBase.BossState
const TURN_GAP_S: float = 5.0 ## at most one minion turn this often (from one minion attack's start to the next lend)
const YIELD_S: float = 1.6 ## how long she holds back her next claim for a ready minion
const READY_CD: float = 0.25 ## a minion whose own cooldown is under this counts as ready

var yield_t: float = 0.0
var since_turn: float = 99.0
var lends: int = 0 ## QA: turns handed back early
var turns: int = 0 ## QA: minion attacks started while she yielded or after a lend
var _was_tell: bool = false


func reset() -> void:
	yield_t = 0.0; since_turn = 99.0; lends = 0; turns = 0; _was_tell = false


func tick(b: LxChandelierBoss, dt: float) -> void:
	since_turn += dt
	yield_t = maxf(0.0, yield_t - dt)
	var dir: LxAttackDirector = b.director
	if dir == null or not b.engaged or b.grounded or b.chord_done:
		yield_t = 0.0
		return
	var h: LxEnemyBrain = dir.token_holder
	var minion_turn: bool = h != null and is_instance_valid(h) and h != b and _is_minion(b, h) \
			and (h.state == ES.TELL or h.state == ES.COMMIT)
	var tell_now: bool = minion_turn and h.state == ES.TELL
	if tell_now and not _was_tell: # a minion attack starts: counted once, and the next lend waits TURN_GAP_S
		turns += 1
		since_turn = 0.0
	_was_tell = tell_now
	if minion_turn:
		yield_t = 0.0
		return
	if b.boss_state == BS.RECOVER and h == b and since_turn >= TURN_GAP_S and not _hazards_live(b) \
			and not _needs_move(b) and _ready_minion(b) != null:
		b._release_token() # her strike is spent: the turn goes back to the room
		lends += 1
		yield_t = YIELD_S


## True while she should not claim the turn: a lend is open and a minion of hers is ready to use it.
func holds_back(b: LxChandelierBoss) -> bool:
	return yield_t > 0.0 and not _needs_move(b) and _ready_minion(b) != null


func _is_minion(b: LxChandelierBoss, e: LxEnemyBrain) -> bool:
	return b.brood.alive(b).has(e)


## A live minion of hers waiting for the turn, its own cooldown spent (a falling or rising one isn't).
func _ready_minion(b: LxChandelierBoss) -> LxEnemyBrain:
	for e: LxEnemyBrain in b.brood.alive(b):
		if e.wants_token() and e.cooldown <= READY_CD and not LxFairness.holds_attack(e):
			return e
	return null


## Anything of hers that can still hit after her commit: floor decals (the galop's return, drops, rings), promenade
## bands and candle rows, the lean (its rows run until the floor is level again).
func _hazards_live(b: LxChandelierBoss) -> bool:
	if b.ground != null and b.ground.active_count() > 0: return true
	if b.zones.busy(): return true
	return b.floor_fx.lean_busy()


## The ordeal needs her next big move: a braked chain waits to be torn.
func _needs_move(b: LxChandelierBoss) -> bool:
	return b.ordeal.is_braked() or b.ordeal.force_big
