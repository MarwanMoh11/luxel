extends RefCounted
## The characters (META, ARCADE_VS_SPEC.md 4.4): each is the jam's Wick with a starting weapon, a quirk on the stat
## block and a code-drawn hat (hats.gd). Picked on the start card; unlocked by achievements.

const ACH := preload("res://luxel/arcade/meta/achievements.gd")

const TABLE: Array[Dictionary] = [
	{"id": "wick", "weapon": "bolt", "unlock": ""},
	{"id": "bellringer", "weapon": "toll", "unlock": "a_toad"},
	{"id": "mothkeeper", "weapon": "flies", "unlock": "a_level_20"},
	{"id": "nightwatch", "weapon": "needle", "unlock": "a_dawn"},
]


static func entry(id: String) -> Dictionary:
	for c: Dictionary in TABLE:
		if c["id"] == id:
			return c
	return TABLE[0]


static func open(id: String) -> bool:
	var u: String = entry(id).get("unlock", "")
	return u == "" or ACH.done(u)


## The characters the start card can pick, in order.
static func ids_open() -> Array[String]:
	var out: Array[String] = []
	for c: Dictionary in TABLE:
		if open(c["id"]):
			out.append(c["id"])
	return out


static func name_text(id: String) -> String:
	return LxStrings.text("ARCADE_M_CHAR_" + id.to_upper())


## "STARTS WITH BELL TOLL. +10% AREA -5% SPEED"
static func line_text(id: String) -> String:
	return LxStrings.text("ARCADE_M_CHAR_" + id.to_upper() + "_L")


## The quirk on the stat block (`stats` from the stall). Extra keys a quirk needs that the block has no stat for go
## in `extra` (the moth keeper's +1 fly: extra["flies"]).
static func apply(id: String, stats: Dictionary, extra: Dictionary) -> void:
	match id:
		"bellringer":
			stats["area"] = float(stats.get("area", 1.0)) * 1.10
			stats["speed"] = float(stats.get("speed", 1.0)) * 0.95
		"mothkeeper":
			stats["magnet"] = float(stats.get("magnet", 1.0)) * 1.50
			extra["flies"] = int(extra.get("flies", 0)) + 1
		"nightwatch":
			stats["max_hearts"] = int(stats.get("max_hearts", 0)) + 1
			stats["might"] = float(stats.get("might", 1.0)) * 0.90
