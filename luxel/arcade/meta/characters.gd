extends RefCounted
## The characters (META, ARCADE_VS_SPEC.md 4.4): each has a starting weapon, a quirk on the stat block, a look and,
## for the cast beyond Wick's hats, a signature trait (char_traits.gd). Wick, the bell ringer, the moth keeper and the
## night watch are Wick in a code-drawn hat (hats.gd); the rest wear their own sheets (`look`). Picked on the start
## card or the character picker (ui/meta_chars.gd).
## `unlock`: "" = from the start; an achievement id; "stall:N" = N stall ranks bought (THE STALL); "finish" = a save
## has seen the main game's ending. A character once open stays open ([chars] in arcade.cfg), so a stall refund
## never takes one back.

const ACH := preload("res://luxel/arcade/meta/achievements.gd")
const SHOP := preload("res://luxel/arcade/meta/meta_shop.gd")

const WICK_SHEET := "res://luxel/art/wick/wick.json"
const TABLE: Array[Dictionary] = [
	{"id": "wick", "weapon": "bolt", "unlock": ""},
	{"id": "bellringer", "weapon": "toll", "unlock": "a_toad"},
	{"id": "mothkeeper", "weapon": "flies", "unlock": "a_level_20"},
	{"id": "nightwatch", "weapon": "needle", "unlock": "a_dawn"},
	{"id": "pip", "weapon": "flies", "unlock": "a_nights_3", "trait": "quick_wings",
		"look": {"sheet": "res://luxel/arcade/art/chars/pip.json"}},
	{"id": "doorman", "weapon": "wake", "unlock": "stall:8", "trait": "umbrella",
		"look": {"sheet": "res://luxel/art/enemies/warden.json", "idle": "routine", "walk": "routine",
			"walk_speed": 2.2, "idle_speed": 0.6, "spent": "torn_routine", "emit": [6, -10]}},
	{"id": "valet", "weapon": "moon", "unlock": "a_bosses_3", "trait": "wind_up",
		"look": {"sheet": "res://luxel/arcade/art/chars/valet_mini.json"}},
	{"id": "hollow", "weapon": "prism", "unlock": "a_moon_dawn", "trait": "shadow_echo",
		"look": {"sheet": "res://luxel/art/bosses/hollow_wick_boss.json", "idle": "routine", "walk": "routine",
			"walk_speed": 1.6, "emit": [7, -12]}},
	{"id": "keeper", "weapon": "embers", "unlock": "finish", "trait": "light_eater",
		"look": {"sheet": "res://luxel/arcade/art/chars/mini_keeper.json"}},
]
## A finished main game: the flag the ending sets on the save (LxDemo.FLAG_END, the THANK YOU FOR PLAYING card) and
## the full game's own ending flag.
const FINISH_FLAGS: Array[String] = ["demo_end_seen", "ending_seen"]
const SLOTS := 3
const FINISH_RECHECK_MS := 2000 # a "not yet" answer is trusted this long (it reads the slot files)

static var _not_finished_at := -100000


static func entry(id: String) -> Dictionary:
	for c: Dictionary in TABLE:
		if c["id"] == id:
			return c
	return TABLE[0]


static func ids() -> Array[String]:
	var out: Array[String] = []
	for c: Dictionary in TABLE:
		out.append(str(c["id"]))
	return out


static func open(id: String) -> bool:
	if bool(LxArcade.value("chars", id, false)):
		return true
	var u: String = entry(id).get("unlock", "")
	var ok := false
	if u == "":
		ok = true
	elif u == "finish":
		ok = main_game_finished()
	elif u.begins_with("stall:"):
		ok = SHOP.total_ranks() >= int(u.substr(6))
	else:
		ok = ACH.done(u)
	if ok and u != "" and not ACH.TABLE.any(func(a: Dictionary) -> bool: return a["id"] == u):
		LxArcade.put("chars", id, true) # stall and finish unlocks stick (achievements already do)
	return ok


## Opens what the main game unlocks (the Little Keeper) once any save has seen the ending; saved at once. The
## start page asks when it opens.
static func sync_main_game() -> bool:
	if bool(LxArcade.value("chars", "keeper", false)):
		return false
	if not main_game_finished():
		return false
	LxArcade.put("chars", "keeper", true)
	LxArcade.flush()
	return true


static func _finish_flags() -> Array[String]:
	if LxFinale.enabled():
		var out: Array[String] = ["demo_end_seen", "ending_seen", LxFinale.FLAG_CLOAK]
		return out
	return FINISH_FLAGS


## True if the save playing, or any slot on disk, has seen the ending.
static func main_game_finished() -> bool:
	if bool(LxArcade.value("chars", "keeper", false)):
		return true
	var flags: Array[String] = _finish_flags()
	if Lx.state != null:
		for f: String in flags:
			if bool(Lx.state.story_flags.get(f, false)):
				return true
	if Lx.save == null or not Lx.save.has_method("load_slot_dict"):
		return false
	if Time.get_ticks_msec() - _not_finished_at < FINISH_RECHECK_MS:
		return false
	_not_finished_at = Time.get_ticks_msec()
	for n in range(1, SLOTS + 1):
		var d: Dictionary = Lx.save.call("load_slot_dict", n)
		var fl: Variant = d.get("story_flags", {})
		if fl is Dictionary:
			for f: String in flags:
				if bool((fl as Dictionary).get(f, false)):
					return true
	return false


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


## The signature trait's line ("" for the hat characters).
static func trait_text(id: String) -> String:
	return LxStrings.text("ARCADE_M_CHAR_" + id.to_upper() + "_T") if entry(id).has("trait") else ""


## The flavour line in the game's voice.
static func flavour_text(id: String) -> String:
	return LxStrings.text("ARCADE_M_CHAR_" + id.to_upper() + "_F")


## How to unlock it, while locked.
static func hint_text(id: String) -> String:
	return LxStrings.text("ARCADE_M_CHAR_" + id.to_upper() + "_H")


static func trait_of(id: String) -> String:
	return str(entry(id).get("trait", ""))


## The sheet and clip names the Arcade draws the character with (arcade_wick.gd set_look). Wick's for hat characters.
static func look(id: String) -> Dictionary:
	var lk: Dictionary = entry(id).get("look", {})
	if lk.is_empty():
		return {"sheet": WICK_SHEET}
	return lk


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
		"pip":
			stats["speed"] = float(stats.get("speed", 1.0)) * 1.20
			stats["max_hearts"] = int(stats.get("max_hearts", 0)) - 2
			stats["magnet"] = float(stats.get("magnet", 1.0)) * 1.30
			stats["dash"] = float(stats.get("dash", 1.0)) * 0.55
			extra["flies"] = int(extra.get("flies", 0)) + 1
		"doorman":
			stats["speed"] = float(stats.get("speed", 1.0)) * 0.85
			stats["max_hearts"] = int(stats.get("max_hearts", 0)) + 2
		"valet":
			stats["speed"] = float(stats.get("speed", 1.0)) * 0.95
			stats["cooldown"] = float(stats.get("cooldown", 1.0)) * 1.05
		"hollow":
			stats["might"] = float(stats.get("might", 1.0)) * 1.10
			stats["max_hearts"] = int(stats.get("max_hearts", 0)) - 1
		"keeper":
			stats["might"] = float(stats.get("might", 1.0)) * 1.15
			stats["speed"] = float(stats.get("speed", 1.0)) * 0.90
			stats["magnet"] = float(stats.get("magnet", 1.0)) * 0.75
