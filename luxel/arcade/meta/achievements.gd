extends RefCounted
## Achievements and what each unlocks (META, ARCADE_VS_SPEC.md 4.3). Checked at the end of every night against the
## night's summary and the lifetime counts; done ones live in arcade.cfg [ach]. An unlock is "kind:id": weapon and
## passive ids join BUILDS' pool, character ids the start card, night:moonless the NIGHT row, stall ids the stall,
## title:lamplighter the start card's title line.

## In the order RECORDS lists them. `cond` / `reward` are string ids (i1_arcade_meta.json); `kind` is the reward's
## kind word shown while it is still locked.
const TABLE: Array[Dictionary] = [
	{"id": "a_survive_5", "unlocks": ["weapon:embers"], "kind": "ARCADE_M_KIND_WEAPON"},
	{"id": "a_survive_10", "unlocks": ["passive:luck"], "kind": "ARCADE_M_KIND_PASSIVE"},
	{"id": "a_dawn", "unlocks": ["character:nightwatch", "night:moonless"], "kind": "ARCADE_M_KIND_CHAR_NIGHT"},
	{"id": "a_moonless", "unlocks": ["stall:curse"], "kind": "ARCADE_M_KIND_STALL"},
	{"id": "a_toad", "unlocks": ["character:bellringer"], "kind": "ARCADE_M_KIND_CHARACTER"},
	{"id": "a_mother", "unlocks": ["passive:growth"], "kind": "ARCADE_M_KIND_PASSIVE"},
	{"id": "a_parliament", "unlocks": ["weapon:beam"], "kind": "ARCADE_M_KIND_WEAPON"},
	{"id": "a_king", "unlocks": ["passive:greed"], "kind": "ARCADE_M_KIND_PASSIVE"},
	{"id": "a_level_20", "unlocks": ["character:mothkeeper"], "kind": "ARCADE_M_KIND_CHARACTER"},
	{"id": "a_level_40", "unlocks": ["stall:amount"], "kind": "ARCADE_M_KIND_STALL"},
	{"id": "a_kills_1k", "unlocks": ["stall:reroll"], "kind": "ARCADE_M_KIND_STALL"},
	{"id": "a_kills_10k", "unlocks": ["stall:banish"], "kind": "ARCADE_M_KIND_STALL"},
	{"id": "a_evolve_1", "unlocks": ["stall:skip"], "kind": "ARCADE_M_KIND_STALL"},
	{"id": "a_evolve_all", "unlocks": ["title:lamplighter"], "kind": "ARCADE_M_KIND_TITLE"},
	{"id": "a_chest_5", "unlocks": ["stall:luck"], "kind": "ARCADE_M_KIND_STALL"},
	{"id": "a_combo_500", "unlocks": ["stall:revival"], "kind": "ARCADE_M_KIND_STALL"},
	{"id": "a_no_hit_3", "unlocks": ["passive:armor"], "kind": "ARCADE_M_KIND_PASSIVE"},
	{"id": "a_gold_1k", "unlocks": ["stall:greed"], "kind": "ARCADE_M_KIND_STALL"},
	{"id": "a_nights_3", "unlocks": ["character:pip"], "kind": "ARCADE_M_KIND_CHARACTER"},
	{"id": "a_bosses_3", "unlocks": ["character:valet"], "kind": "ARCADE_M_KIND_CHARACTER"},
	{"id": "a_moon_dawn", "unlocks": ["character:hollow"], "kind": "ARCADE_M_KIND_CHARACTER"},
]
## HORDE's minute-boss ids (summary "bosses_killed") for the boss achievements.
const BOSS_ACH := {"iron_quill": "a_toad", "furnace_hound": "a_mother", "belfry_watch": "a_parliament",
	"grand_collector": "a_king"}
const EVOLVE_ALL := 9
const NO_HIT_SECS := 180.0


static func done(id: String) -> bool:
	return bool(LxArcade.value("ach", id, false))


static func count_done() -> int:
	var n := 0
	for a: Dictionary in TABLE:
		if done(a["id"]):
			n += 1
	return n


static func entry(id: String) -> Dictionary:
	for a: Dictionary in TABLE:
		if a["id"] == id:
			return a
	return {}


## The condition line ("SURVIVE 5:00").
static func cond_text(id: String) -> String:
	return LxStrings.text("ARCADE_M_ACH_" + id.substr(2).to_upper())


## What it unlocked, by name ("NEW WEAPON: EMBER RAIN").
static func reward_text(id: String) -> String:
	return LxStrings.text("ARCADE_M_REW_" + id.substr(2).to_upper())


## The short name of the reward for the RECORDS column ("EMBER RAIN").
static func reward_short(id: String) -> String:
	return LxStrings.text("ARCADE_M_RWS_" + id.substr(2).to_upper())


## True if `unlock` ("kind:id") is open: given from the start, or its achievement is done.
static func has_unlock(unlock: String) -> bool:
	for a: Dictionary in TABLE:
		if (a["unlocks"] as Array).has(unlock):
			return done(a["id"])
	return true


## The first achievement not done yet, in table order ("" when all are done): the results' NEXT GOAL.
static func next_goal() -> String:
	for a: Dictionary in TABLE:
		if not done(a["id"]):
			return a["id"]
	return ""


## Which achievements this night earns (not done before), from the night's summary `s` and the lifetime counts
## `life` (already updated with this night). Marks them done in memory; the caller flushes.
static func check(s: Dictionary, life: Dictionary) -> Array[String]:
	var met: Array[String] = []
	var t := float(s.get("time", 0.0))
	var moonless := str(s.get("night", "night")) == "moonless"
	var bosses: Array = s.get("boss_ids", [])
	var want := {
		"a_survive_5": t >= 300.0,
		"a_survive_10": t >= 600.0,
		"a_dawn": bool(s.get("won", false)),
		"a_moonless": moonless and t >= 600.0,
		"a_level_20": int(s.get("level", 0)) >= 20,
		"a_level_40": int(s.get("level", 0)) >= 40,
		"a_kills_1k": int(life.get("kills", 0)) >= 1000,
		"a_kills_10k": int(life.get("kills", 0)) >= 10000,
		"a_evolve_1": (life.get("evolved", {}) as Dictionary).size() >= 1,
		"a_evolve_all": (life.get("evolved", {}) as Dictionary).size() >= EVOLVE_ALL,
		"a_chest_5": int(s.get("best_chest", 0)) >= 5,
		"a_combo_500": int(s.get("combo", 0)) >= 500,
		"a_no_hit_3": float(s.get("no_hit_best", 0.0)) >= NO_HIT_SECS,
		"a_gold_1k": int(life.get("gold_earned", 0)) >= 1000,
		"a_nights_3": int(life.get("nights", 0)) >= 3,
		"a_bosses_3": bosses.size() >= 3 or int(s.get("bosses_n", 0)) >= 3,
		"a_moon_dawn": moonless and bool(s.get("won", false)),
	}
	for boss: String in BOSS_ACH:
		want[BOSS_ACH[boss]] = bosses.has(boss)
	for a: Dictionary in TABLE:
		var id: String = a["id"]
		if bool(want.get(id, false)) and not done(id):
			LxArcade.put("ach", id, true)
			met.append(id)
	return met
