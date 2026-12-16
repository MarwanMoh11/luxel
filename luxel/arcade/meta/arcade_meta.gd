extends RefCounted
## What lasts between nights (META, ARCADE_VS_SPEC.md section 4): gold, the stall's stat ranks (meta_shop.gd),
## achievements and what they unlock (achievements.gd), characters (characters.gd), the start card's choices.
## Saved in LxArcade's file (arcade.cfg v2, arcade.gd). Static, like LxArcade: the game asks loadout() before a night
## and hands end_run() the summary after.

const SHOP := preload("res://luxel/arcade/meta/meta_shop.gd")
const ACH := preload("res://luxel/arcade/meta/achievements.gd")
const CHARS := preload("res://luxel/arcade/meta/characters.gd")

## Gold (4.1) META adds at the end of a night; floor gold (coins, chests) comes in summary["gold"] from PICKUPS.
const GOLD_PER_MINUTE := 4
const GOLD_PER_BOSS := 25
const GOLD_DAWN := 100
const MOONLESS_GOLD := 1.5
## The pool from the start (BUILDS' ids); the rest join through achievements.
const START_WEAPONS: Array[String] = ["bolt", "toll", "flies", "moon", "wake", "prism", "needle"]
const START_PASSIVES: Array[String] = ["might", "area", "cooldown", "amount", "duration", "speed", "magnet",
	"max_hearts", "regen"]
const LOCKED_ITEMS := {"embers": "weapon:embers", "beam": "weapon:beam", "luck": "passive:luck",
	"growth": "passive:growth", "greed": "passive:greed", "armor": "passive:armor"}

static var night_extra := {} ## extra numbers for the night just ended (checks set it; the watcher adds its own)
static var _last := {} # the loadout of the night running
static var _watch: WeakRef = null # meta_watch.gd of the open arcade


## The open arcade's watcher (meta_watch.gd) hands end_run its numbers: the biggest chest, the longest no-hit stretch.
static func set_watch(w: Object) -> void:
	_watch = weakref(w) if w != null else null


static func gold() -> int:
	return SHOP.gold()


# ---- the start card's choices ([opts]) ----

static func character() -> String:
	var id := str(LxArcade.value("opts", "character", "wick"))
	return id if CHARS.open(id) else "wick"


static func set_character(id: String) -> void:
	if CHARS.open(id):
		LxArcade.put("opts", "character", id)
		LxArcade.flush()


static func moonless_open() -> bool:
	return ACH.has_unlock("night:moonless")


static func night() -> String:
	var n := str(LxArcade.value("opts", "night", "night"))
	return n if n == "moonless" and moonless_open() else "night"


static func set_night(n: String) -> void:
	LxArcade.put("opts", "night", "moonless" if n == "moonless" and moonless_open() else "night")
	LxArcade.flush()


static func damage_numbers() -> bool:
	return bool(LxArcade.value("opts", "damage_numbers", true))


static func set_damage_numbers(on: bool) -> void:
	LxArcade.put("opts", "damage_numbers", on)
	LxArcade.flush()


static func lamplighter() -> bool:
	return ACH.has_unlock("title:lamplighter")


## Weapon and passive ids in the night's pool.
static func pool() -> Array[String]:
	var out: Array[String] = []
	out.append_array(START_WEAPONS)
	out.append_array(START_PASSIVES)
	for id: String in LOCKED_ITEMS:
		if ACH.has_unlock(LOCKED_ITEMS[id]):
			out.append(id)
	return out


## What the next night starts with: {"character", "weapon", "stats" (merged over BUILDS' BASE_STATS), "night",
## "unlocked" (the pool), "locked" (unlockable items not yet in it), "extra" (quirk extras: "flies"),
## "damage_numbers"}.
static func loadout() -> Dictionary:
	var ch := character()
	var stats := SHOP.stats()
	var extra := {}
	CHARS.apply(ch, stats, extra)
	var pool_ids := pool()
	var first := str(CHARS.entry(ch)["weapon"])
	if not pool_ids.has(first): # a character's own weapon levels even before its achievement opens it
		pool_ids.append(first)
	var locked: Array[String] = []
	for id: String in LOCKED_ITEMS:
		if not pool_ids.has(id):
			locked.append(id)
	_last = {"character": ch, "weapon": first, "stats": stats, "night": night(),
		"unlocked": pool_ids, "locked": locked, "extra": extra, "damage_numbers": damage_numbers()}
	return _last.duplicate(true)


## The minute bosses killed this night as ids, whatever shape HORDE's "bosses_killed" takes (an Array of ids, a
## Dictionary id -> true, or only a count).
static func boss_ids(s: Dictionary) -> Array:
	var b: Variant = s.get("bosses_killed", [])
	if b is Array:
		return b
	if b is Dictionary:
		return (b as Dictionary).keys()
	return []


static func boss_count(s: Dictionary) -> int:
	var b: Variant = s.get("bosses_killed", 0)
	if b is Array:
		return (b as Array).size()
	if b is Dictionary:
		return (b as Dictionary).size()
	return int(b)


## The gold a night earns: floor gold x curse (x MOONLESS 1.5), plus 4 a whole minute, 25 a boss and 100 for the
## dawn, those x greed x curse (x MOONLESS). PICKUPS applies greed to the floor gold itself.
static func night_gold(s: Dictionary, stats: Dictionary, moonless: bool) -> int:
	var curse := float(stats.get("curse", 1.0))
	var moon := MOONLESS_GOLD if moonless else 1.0
	var floor_gold := float(s.get("gold", 0)) * curse * moon
	var bonus := GOLD_PER_MINUTE * int(float(s.get("time", 0.0)) / 60.0) + GOLD_PER_BOSS * boss_count(s)
	if bool(s.get("won", false)):
		bonus += GOLD_DAWN
	return int(roundf(floor_gold + float(bonus) * float(stats.get("greed", 1.0)) * curse * moon))


## A night ended with `summary` (run.summary()): banks the gold, counts the lifetime stats, checks achievements.
## Returns what the results card shows: {"gold": earned, "bank": total, "unlocked": [achievement ids just earned],
## "next": the next goal's achievement id}.
static func end_run(summary: Dictionary) -> Dictionary:
	var lo: Dictionary = _last if not _last.is_empty() else loadout()
	var s := summary.duplicate()
	var w: Object = _watch.get_ref() if _watch != null else null
	if w != null:
		var we: Dictionary = w.call("extra")
		for k: String in we:
			if not night_extra.has(k):
				night_extra[k] = we[k]
	for k: String in night_extra:
		if not s.has(k):
			s[k] = night_extra[k]
	s["night"] = str(lo.get("night", "night"))
	s["boss_ids"] = boss_ids(summary)
	s["bosses_n"] = boss_count(summary)
	var earned := night_gold(s, lo.get("stats", {}), s["night"] == "moonless")
	var bank := SHOP.gold() + earned
	LxArcade.put("meta", "gold", bank)
	LxArcade.put("meta", "gold_earned", int(LxArcade.value("meta", "gold_earned", 0)) + earned)
	var life := _count_life(s)
	life["gold_earned"] = int(LxArcade.value("meta", "gold_earned", 0))
	var met := ACH.check(s, life)
	LxArcade.flush()
	_last = {}
	night_extra = {}
	return {"gold": earned, "bank": bank, "unlocked": met, "next": ACH.next_goal()}


## Adds the night to [life] and returns the lifetime numbers.
static func _count_life(s: Dictionary) -> Dictionary:
	var life := {}
	for k: String in ["kills", "chests", "nights", "dawns", "bosses_n"]:
		life[k] = int(LxArcade.value("life", k, 0))
	life["kills"] += int(s.get("kills", 0))
	var chests: Variant = s.get("chests", 0)
	life["chests"] += (chests as Array).size() if chests is Array else int(chests)
	life["nights"] += 1
	life["bosses_n"] += boss_count(s)
	if bool(s.get("won", false)):
		life["dawns"] += 1
	life["time"] = float(LxArcade.value("life", "time", 0.0)) + float(s.get("time", 0.0))
	var evolved: Dictionary = (LxArcade.value("life", "evolved", {}) as Dictionary).duplicate()
	var ev: Variant = s.get("evolved", [])
	if ev is Array:
		for id in ev:
			evolved[str(id)] = true
	life["evolved"] = evolved
	var bosses: Dictionary = (LxArcade.value("life", "bosses", {}) as Dictionary).duplicate()
	for id in s.get("boss_ids", []):
		bosses[str(id)] = true
	life["bosses"] = bosses
	for k: String in life:
		LxArcade.put("life", k, life[k])
	return life
