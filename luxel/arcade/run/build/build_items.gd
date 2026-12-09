extends RefCounted
## Every item of the VS build (BUILDS, ARCADE_VS_SPEC.md 3.2-3.4): the nine weapons with their pair passive and
## evolution, the thirteen passives, the fallback cards. Data only; the numbers per level live in each weapon's own
## file (w_*.gd) and in passives.gd. Names and lines are LxStrings ids in i1_arcade_build.json.

const WEAPONS := {
	"bolt": {"script": preload("res://luxel/arcade/run/build/w_bolt.gd"), "name": "ARCADE_B_W_BOLT",
		"desc": "ARCADE_B_D_BOLT", "pair": "cooldown", "evo": "sunstorm", "evo_name": "ARCADE_B_E_SUNSTORM",
		"rarity": "common", "unlock": ""},
	"toll": {"script": preload("res://luxel/arcade/run/build/w_toll.gd"), "name": "ARCADE_B_W_TOLL",
		"desc": "ARCADE_B_D_TOLL", "pair": "area", "evo": "great_bell", "evo_name": "ARCADE_B_E_GREAT_BELL",
		"rarity": "common", "unlock": ""},
	"flies": {"script": preload("res://luxel/arcade/run/build/w_flies.gd"), "name": "ARCADE_B_W_FLIES",
		"desc": "ARCADE_B_D_FLIES", "pair": "amount", "evo": "starflies", "evo_name": "ARCADE_B_E_STARFLIES",
		"rarity": "common", "unlock": ""},
	"moon": {"script": preload("res://luxel/arcade/run/build/w_moon.gd"), "name": "ARCADE_B_W_MOON",
		"desc": "ARCADE_B_D_MOON", "pair": "duration", "evo": "milky_way", "evo_name": "ARCADE_B_E_MILKY_WAY",
		"rarity": "common", "unlock": ""},
	"wake": {"script": preload("res://luxel/arcade/run/build/w_wake.gd"), "name": "ARCADE_B_W_WAKE",
		"desc": "ARCADE_B_D_WAKE", "pair": "speed", "evo": "floodtide", "evo_name": "ARCADE_B_E_FLOODTIDE",
		"rarity": "common", "unlock": ""},
	"prism": {"script": preload("res://luxel/arcade/run/build/w_prism.gd"), "name": "ARCADE_B_W_PRISM",
		"desc": "ARCADE_B_D_PRISM", "pair": "luck", "evo": "rainbow", "evo_name": "ARCADE_B_E_RAINBOW",
		"rarity": "uncommon", "unlock": ""},
	"needle": {"script": preload("res://luxel/arcade/run/build/w_needle.gd"), "name": "ARCADE_B_W_NEEDLE",
		"desc": "ARCADE_B_D_NEEDLE", "pair": "might", "evo": "comet", "evo_name": "ARCADE_B_E_COMET",
		"rarity": "uncommon", "unlock": ""},
	"beam": {"script": preload("res://luxel/arcade/run/build/w_beam.gd"), "name": "ARCADE_B_W_BEAM",
		"desc": "ARCADE_B_D_BEAM", "pair": "max_hearts", "evo": "lighthouse", "evo_name": "ARCADE_B_E_LIGHTHOUSE",
		"rarity": "rare", "unlock": "a_parliament"},
	"embers": {"script": preload("res://luxel/arcade/run/build/w_embers.gd"), "name": "ARCADE_B_W_EMBERS",
		"desc": "ARCADE_B_D_EMBERS", "pair": "magnet", "evo": "wildfire", "evo_name": "ARCADE_B_E_WILDFIRE",
		"rarity": "rare", "unlock": "a_survive_5"},
}
## Passives: name / line ids, ranks, rarity, the achievement that adds it to the pool ("" = from the start).
const PASSIVES := {
	"might": {"name": "ARCADE_B_P_MIGHT", "ranks": 5, "rarity": "common", "unlock": ""},
	"area": {"name": "ARCADE_B_P_AREA", "ranks": 5, "rarity": "common", "unlock": ""},
	"cooldown": {"name": "ARCADE_B_P_COOLDOWN", "ranks": 5, "rarity": "common", "unlock": ""},
	"amount": {"name": "ARCADE_B_P_AMOUNT", "ranks": 2, "rarity": "rare", "unlock": ""},
	"duration": {"name": "ARCADE_B_P_DURATION", "ranks": 5, "rarity": "uncommon", "unlock": ""},
	"speed": {"name": "ARCADE_B_P_SPEED", "ranks": 5, "rarity": "common", "unlock": ""},
	"magnet": {"name": "ARCADE_B_P_MAGNET", "ranks": 5, "rarity": "common", "unlock": ""},
	"max_hearts": {"name": "ARCADE_B_P_MAX_HEARTS", "ranks": 4, "rarity": "common", "unlock": ""},
	"regen": {"name": "ARCADE_B_P_REGEN", "ranks": 5, "rarity": "uncommon", "unlock": ""},
	"luck": {"name": "ARCADE_B_P_LUCK", "ranks": 5, "rarity": "rare", "unlock": "a_survive_10"},
	"growth": {"name": "ARCADE_B_P_GROWTH", "ranks": 5, "rarity": "uncommon", "unlock": "a_mother"},
	"greed": {"name": "ARCADE_B_P_GREED", "ranks": 5, "rarity": "uncommon", "unlock": "a_king"},
	"armor": {"name": "ARCADE_B_P_ARMOR", "ranks": 5, "rarity": "rare", "unlock": "a_no_hit_3"},
}
const WEIGHT := {"common": 100.0, "uncommon": 70.0, "rare": 40.0}
const OWNED_WEIGHT := 1.5
## Fallback cards once nothing can level (3.6).
const FALLBACK: Array[String] = ["gold", "mend", "stardust"]
const GOLD_CARD := 25
const STARDUST := 100 # score x the level


static func is_weapon(id: String) -> bool:
	return WEAPONS.has(id)


static func is_passive(id: String) -> bool:
	return PASSIVES.has(id)


## Ids in the pool from the start (no achievement needed).
static func start_pool() -> Array[String]:
	var out: Array[String] = []
	for id: String in WEAPONS:
		if str(WEAPONS[id]["unlock"]).is_empty():
			out.append(id)
	for id: String in PASSIVES:
		if str(PASSIVES[id]["unlock"]).is_empty():
			out.append(id)
	return out


static func every_id() -> Array[String]:
	var out: Array[String] = []
	for id: String in WEAPONS:
		out.append(id)
	for id: String in PASSIVES:
		out.append(id)
	return out


static func rarity(id: String) -> String:
	if WEAPONS.has(id):
		return str(WEAPONS[id]["rarity"])
	if PASSIVES.has(id):
		return str(PASSIVES[id]["rarity"])
	return "common"


## The evolution item id a weapon becomes ("" for anything else).
static func evo_of(id: String) -> String:
	return str(WEAPONS[id]["evo"]) if WEAPONS.has(id) else ""


static func pair_of(id: String) -> String:
	return str(WEAPONS[id]["pair"]) if WEAPONS.has(id) else ""


## The display name of an item id (weapon, evolution, passive, fallback).
static func name_of(id: String) -> String:
	if WEAPONS.has(id):
		return LxStrings.text(str(WEAPONS[id]["name"]))
	if PASSIVES.has(id):
		return LxStrings.text(str(PASSIVES[id]["name"]))
	for w: String in WEAPONS:
		if str(WEAPONS[w]["evo"]) == id:
			return LxStrings.text(str(WEAPONS[w]["evo_name"]))
	match id:
		"gold":
			return LxStrings.text("ARCADE_B_C_GOLD")
		"mend":
			return LxStrings.text("ARCADE_B_C_MEND")
		"stardust":
			return LxStrings.text("ARCADE_CARD_STARDUST")
	return id
