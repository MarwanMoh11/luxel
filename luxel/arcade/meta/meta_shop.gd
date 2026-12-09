extends RefCounted
## THE STALL (META, ARCADE_VS_SPEC.md 4.2): permanent stat ranks bought with the bank's gold between nights. The next
## rank costs base x (rank + 1) x (1 + 0.02 x every rank owned), rounded to 5. REFUND ALL gives back every coin spent
## and sets every rank to 0 (free, any time). Ranks live in arcade.cfg [ranks]; gold and spent in [meta].
## stats() turns the ranks into the stat block BUILDS merges over its BASE_STATS (multipliers 1.0 = none).

const ACH := preload("res://luxel/arcade/meta/achievements.gd")

const INFLATION := 0.02 # +2% on every price per rank owned
## In the order the stall shows them. `unlock` = the achievement that puts it on the stall ("" = from the start).
const STALL: Array[Dictionary] = [
	{"id": "might", "ranks": 5, "base": 50, "unlock": ""},
	{"id": "max_hearts", "ranks": 2, "base": 200, "unlock": ""},
	{"id": "regen", "ranks": 2, "base": 150, "unlock": ""},
	{"id": "cooldown", "ranks": 3, "base": 100, "unlock": ""},
	{"id": "area", "ranks": 3, "base": 75, "unlock": ""},
	{"id": "speed", "ranks": 3, "base": 60, "unlock": ""},
	{"id": "duration", "ranks": 2, "base": 75, "unlock": ""},
	{"id": "magnet", "ranks": 3, "base": 50, "unlock": ""},
	{"id": "growth", "ranks": 5, "base": 60, "unlock": ""},
	{"id": "greed", "ranks": 5, "base": 40, "unlock": "a_gold_1k"},
	{"id": "luck", "ranks": 3, "base": 125, "unlock": "a_chest_5"},
	{"id": "amount", "ranks": 1, "base": 800, "unlock": "a_level_40"},
	{"id": "revival", "ranks": 1, "base": 1000, "unlock": "a_combo_500"},
	{"id": "reroll", "ranks": 3, "base": 150, "unlock": "a_kills_1k"},
	{"id": "skip", "ranks": 3, "base": 50, "unlock": "a_evolve_1"},
	{"id": "banish", "ranks": 3, "base": 100, "unlock": "a_kills_10k"},
	{"id": "curse", "ranks": 5, "base": 25, "unlock": "a_moonless"},
]
## The stall's names and per-rank lines (i1_arcade_meta.json).
const NAMES := {
	"might": "ARCADE_M_STALL_MIGHT", "max_hearts": "ARCADE_M_STALL_HEARTS", "regen": "ARCADE_M_STALL_REGEN",
	"cooldown": "ARCADE_M_STALL_COOLDOWN", "area": "ARCADE_M_STALL_AREA", "speed": "ARCADE_M_STALL_SPEED",
	"duration": "ARCADE_M_STALL_DURATION", "magnet": "ARCADE_M_STALL_MAGNET", "growth": "ARCADE_M_STALL_GROWTH",
	"greed": "ARCADE_M_STALL_GREED", "luck": "ARCADE_M_STALL_LUCK", "amount": "ARCADE_M_STALL_AMOUNT",
	"revival": "ARCADE_M_STALL_REVIVAL", "reroll": "ARCADE_M_STALL_REROLL", "skip": "ARCADE_M_STALL_SKIP",
	"banish": "ARCADE_M_STALL_BANISH", "curse": "ARCADE_M_STALL_CURSE",
}
const LINES := {
	"might": "ARCADE_M_STALL_MIGHT_L", "max_hearts": "ARCADE_M_STALL_HEARTS_L", "regen": "ARCADE_M_STALL_REGEN_L",
	"cooldown": "ARCADE_M_STALL_COOLDOWN_L", "area": "ARCADE_M_STALL_AREA_L", "speed": "ARCADE_M_STALL_SPEED_L",
	"duration": "ARCADE_M_STALL_DURATION_L", "magnet": "ARCADE_M_STALL_MAGNET_L",
	"growth": "ARCADE_M_STALL_GROWTH_L", "greed": "ARCADE_M_STALL_GREED_L", "luck": "ARCADE_M_STALL_LUCK_L",
	"amount": "ARCADE_M_STALL_AMOUNT_L", "revival": "ARCADE_M_STALL_REVIVAL_L",
	"reroll": "ARCADE_M_STALL_REROLL_L", "skip": "ARCADE_M_STALL_SKIP_L", "banish": "ARCADE_M_STALL_BANISH_L",
	"curse": "ARCADE_M_STALL_CURSE_L",
}
const REGEN_PERIOD := 120.0 # s for the first regen rank
const REGEN_STEP := 20.0 # s less per further rank


static func row(id: String) -> Dictionary:
	for r: Dictionary in STALL:
		if r["id"] == id:
			return r
	return {}


static func rank(id: String) -> int:
	return int(LxArcade.value("ranks", id, 0))


static func max_rank(id: String) -> int:
	return int(row(id).get("ranks", 0))


static func total_ranks() -> int:
	var n := 0
	for r: Dictionary in STALL:
		n += rank(r["id"])
	return n


static func gold() -> int:
	return int(LxArcade.value("meta", "gold", 0))


static func spent() -> int:
	return int(LxArcade.value("meta", "spent", 0))


## On the stall: its achievement is done (or it needs none).
static func open(id: String) -> bool:
	var u: String = row(id).get("unlock", "")
	return u == "" or ACH.done(u)


## What the next rank of `id` costs (0 once maxed).
static func price(id: String) -> int:
	var r := row(id)
	if r.is_empty() or rank(id) >= int(r["ranks"]):
		return 0
	return price_at(int(r["base"]), rank(id), total_ranks())


## base x (rank + 1) x (1 + 0.02 x owned), rounded to the nearest 5 (at least 5).
static func price_at(base: int, at_rank: int, owned: int) -> int:
	var raw := float(base) * float(at_rank + 1) * (1.0 + INFLATION * float(owned))
	return maxi(int(roundf(raw / 5.0)) * 5, 5)


static func can_buy(id: String) -> bool:
	return open(id) and rank(id) < max_rank(id) and gold() >= price(id)


## Buys the next rank of `id`; false if it can't (locked, maxed or too dear).
static func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	var p := price(id)
	LxArcade.put("meta", "gold", gold() - p)
	LxArcade.put("meta", "spent", spent() + p)
	LxArcade.put("ranks", id, rank(id) + 1)
	LxArcade.flush()
	return true


## Every coin spent comes back, every rank goes to 0. Returns the gold returned.
static func refund_all() -> int:
	var back := spent()
	LxArcade.put("meta", "gold", gold() + back)
	LxArcade.put("meta", "spent", 0)
	LxArcade.clear("ranks")
	LxArcade.flush()
	return back


## The whole stall bought in order of cheapest next rank, from nothing (the notes' "about 15,000" figure).
static func full_cost() -> int:
	var ranks := {}
	var owned := 0
	var total := 0
	while true:
		var best := ""
		var best_p := 0
		for r: Dictionary in STALL:
			var at: int = ranks.get(r["id"], 0)
			if at >= int(r["ranks"]):
				continue
			var p := price_at(int(r["base"]), at, owned)
			if best == "" or p < best_p:
				best = r["id"]
				best_p = p
		if best == "":
			break
		ranks[best] = int(ranks.get(best, 0)) + 1
		owned += 1
		total += best_p
	return total


## The stall's ranks as stats (BUILDS' BASE_STATS keys). `regen` is the heal period in seconds (0 = none).
static func stats() -> Dictionary:
	var regen_r := rank("regen")
	return {
		"might": 1.0 + 0.05 * rank("might"),
		"max_hearts": rank("max_hearts"),
		"regen": 0.0 if regen_r <= 0 else REGEN_PERIOD - REGEN_STEP * float(regen_r - 1),
		"cooldown": 1.0 - 0.03 * rank("cooldown"),
		"area": 1.0 + 0.05 * rank("area"),
		"speed": 1.0 + 0.05 * rank("speed"),
		"duration": 1.0 + 0.10 * rank("duration"),
		"magnet": 1.0 + 0.20 * rank("magnet"),
		"growth": 1.0 + 0.03 * rank("growth"),
		"greed": 1.0 + 0.10 * rank("greed"),
		"luck": 1.0 + 0.10 * rank("luck"),
		"amount": rank("amount"),
		"revival": rank("revival"),
		"reroll": rank("reroll"),
		"skip": rank("skip"),
		"banish": rank("banish"),
		"curse": 1.0 + 0.10 * rank("curse"),
	}
