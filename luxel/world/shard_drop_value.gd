class_name LxShardValue
extends RefCounted
## What a kill is worth and how it splits into pickups (S1, 2026-12-03). LxShardDrops asks this; no state of its own
## except the per-session re-kill memory below.
## Tiers: COMMON (gold flakes), RICH (rose gems + flakes), JACKPOT (ice crystals + gems + flakes, mini-bosses and bosses).
## Demo amounts are tuned to U1's shop (docs/fullgame/compete/work/D3_ECONOMY.md); the full game keeps each brain's
## own shard_drop (already scaled by economy.json's island bands).

enum Tier { COMMON, RICH, JACKPOT }

## Roster kinds that take real work (a dash loop, a lantern decoy, a quench window): rich even at low hp.
const RICH_KINDS: Array[String] = ["thornhog", "firedog", "lectern_eagle", "lamp_butler", "cinder_golem", "silvered_owl"]
## Base hp (before the island's hp band) from which any other kind counts as rich.
const RICH_BASE_HP: float = 5.0
## Demo payout per tier (before the opened-kill bonus); a boss pays DEMO_BOSS_MULT x its own (island-banded) drop.
const DEMO_COMMON: int = 6
const DEMO_RICH: int = 12
const DEMO_MINION: int = 2
const DEMO_BOSS_MULT: float = 4.0
const MINION_KINDS: Array[String] = ["chandelet", "tick_clock"]
## A respawned enemy (same id, killed again after leaving and coming back) pays this share, at least 1.
const REKILL_SHARE: float = 0.34
## Piece values (what one pickup adds to the counter).
const VAL_FLAKE: int = 1
const VAL_GEM: int = 2
const VAL_GEM_RICH: int = 3
const VAL_CRYSTAL: int = 4
## Pieces on screen per burst (performance and readability).
const MAX_PIECES: Array[int] = [10, 14, 72]

static var _killed_once: Dictionary = {}  # "<region>|<enemy_id>" -> true, this session


static func reset_session() -> void:
	_killed_once.clear()


static func tier_of(enemy: Object) -> int:
	if enemy == null or not is_instance_valid(enemy): return Tier.COMMON
	if bool(enemy.get("is_boss")) or enemy is LxBossBase: return Tier.JACKPOT
	var kind: String = str(enemy.get("kind"))
	if kind == "curfew_keeper": return Tier.JACKPOT
	if MINION_KINDS.has(kind): return Tier.COMMON
	if RICH_KINDS.has(kind): return Tier.RICH
	var isl: int = int(enemy.get("island_id")) if enemy.get("island_id") != null else 1
	var hp_m: float = LxEnemyFactory.band_multipliers(kind, isl, false).x
	var base_hp: float = float(enemy.get("max_hp")) / maxf(0.1, hp_m) / LxLitIslandFoes.hp_mult(enemy) # a dimmed foe keeps its tier
	return Tier.RICH if base_hp >= RICH_BASE_HP else Tier.COMMON


## Shards this kill pays. `amount` is what the brain would have paid (shard_drop + opened bonus).
static func payout(enemy: Object, amount: int, tier: int) -> int:
	var v: int = amount
	var kind: String = str(enemy.get("kind")) if enemy != null and is_instance_valid(enemy) else ""
	if LxDemo.active():
		var bonus: int = 1 if enemy != null and is_instance_valid(enemy) and bool(enemy.get("opened_kill")) else 0
		match tier:
			Tier.JACKPOT: v = roundi(float(amount) * DEMO_BOSS_MULT) if amount > 0 else 0
			Tier.RICH: v = DEMO_RICH + bonus
			_: v = (DEMO_MINION if MINION_KINDS.has(kind) else DEMO_COMMON) + bonus
		if amount <= 0 and tier != Tier.JACKPOT: v = 0  # a kind that pays nothing on purpose keeps paying nothing
	v = LxLitIslandFoes.shards(enemy, v) # a lit island's dimmed foe pays its share (lit_islands.json)
	if v <= 0 or tier == Tier.JACKPOT or MINION_KINDS.has(kind): return maxi(0, v)
	var eid: String = str(enemy.get("enemy_id")) if enemy != null and is_instance_valid(enemy) else ""
	if eid.is_empty(): return v
	var key: String = "%d|%s|%s" % [Lx.state.island_id if Lx.state != null else 0, Lx.state.region_id if Lx.state != null else "", eid]
	if _killed_once.has(key): return maxi(1, roundi(float(v) * REKILL_SHARE))
	_killed_once[key] = true
	return v


## Splits `total` into pieces, biggest first: each Vector2i(value, look) with look 0 flake, 1 gem, 2 crystal.
## Values sum to `total`. A jackpot is mostly 1-shard flakes so it is a fountain, with a few gems and crystals on top.
static func split(total: int, tier: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if total <= 0: return out
	var left: int = total
	if tier == Tier.JACKPOT:
		for i: int in clampi(total / 25, 2, 6):
			if left >= VAL_CRYSTAL + 1: out.append(Vector2i(VAL_CRYSTAL, 2)); left -= VAL_CRYSTAL
			elif left >= 1: out.append(Vector2i(1, 2)); left -= 1
		for i: int in clampi(total / 12, 2, 12):
			if left >= VAL_GEM + 1: out.append(Vector2i(VAL_GEM, 1)); left -= VAL_GEM
	elif tier == Tier.RICH:
		for i: int in clampi(total / 6, 1, 4):
			if left >= VAL_GEM_RICH + 1: out.append(Vector2i(VAL_GEM_RICH, 1)); left -= VAL_GEM_RICH
			elif i == 0: out.append(Vector2i(left, 1)); left = 0
	if left <= 0: return out
	var room: int = maxi(1, MAX_PIECES[clampi(tier, 0, 2)] - out.size())
	var n_flake: int = mini(left, room)
	var base: int = left / n_flake
	var extra: int = left - base * n_flake
	for i: int in n_flake:
		out.append(Vector2i(base + (1 if i < extra else 0), 0))
	return out
