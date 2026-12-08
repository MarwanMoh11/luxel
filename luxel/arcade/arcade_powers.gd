extends RefCounted
## The arcade's level-up picks: three cards from this pool, pick one. Every card is a power the jam's progression
## takes (damage, fire, range, speed compound; shots, pierce, hearts add), so the jam's lantern forms light up as
## they did after a sale (light_fx.gd forms_of: BELL TOLL, FIREFLIES, MOON TRAIL, RIVER WAKE, PRISM, STAR NEEDLE),
## plus the arcade's own: MEND (hearts back), SWIFT WINGS (the dash's cooldown), the rare SUPERNOVA, and STARDUST
## (score), always there once the rest are maxed. Every power stops at its `max` picks, so the lantern's growth
## levels off by about minute five and overtime can end the night.
## Names and lines are LxStrings ids in luxel/islands/1/packs/i1_arcade.json.

const LIGHT := preload("res://luxel/arcade/run/arcade_light.gd")
## id -> {"power": progression powers, "name", "line": string ids, "w": weight, "form": light_fx form key or "",
## "max": optional cap check name}
const CARDS := {
	"toll": {"power": {"damage": 0.25}, "name": "ARCADE_CARD_TOLL", "line": "ARCADE_LINE_TOLL", "w": 10.0, "form": "toll", "max": 6},
	"flies": {"power": {"fire": 0.15}, "name": "ARCADE_CARD_FLIES", "line": "ARCADE_LINE_FLIES", "w": 10.0, "form": "flies", "max": 6},
	"moon": {"power": {"range": 0.15}, "name": "ARCADE_CARD_MOON", "line": "ARCADE_LINE_MOON", "w": 8.0, "form": "moon", "max": 4},
	"wake": {"power": {"speed": 0.1}, "name": "ARCADE_CARD_WAKE", "line": "ARCADE_LINE_WAKE", "w": 7.0, "form": "wake", "max": 4},
	"prism": {"power": {"shots": 1}, "name": "ARCADE_CARD_PRISM", "line": "ARCADE_LINE_PRISM", "w": 7.0, "form": "prism", "max": 4},
	"needle": {"power": {"pierce": 1}, "name": "ARCADE_CARD_NEEDLE", "line": "ARCADE_LINE_NEEDLE", "w": 6.0, "form": "needle", "max": 3},
	"heart": {"power": {"hearts": 1}, "name": "ARCADE_CARD_HEART", "line": "ARCADE_LINE_HEART", "w": 5.0, "form": "", "max": 5},
	"mend": {"power": {}, "name": "ARCADE_CARD_MEND", "line": "ARCADE_LINE_MEND", "w": 6.0, "form": "", "max": 3},
	"wings": {"power": {}, "name": "ARCADE_CARD_WINGS", "line": "ARCADE_LINE_WINGS", "w": 5.0, "form": "", "max": 4},
	"nova": {"power": {"damage": 0.5, "fire": 0.2}, "name": "ARCADE_CARD_NOVA", "line": "ARCADE_LINE_NOVA", "w": 1.5, "form": "", "rare": true, "max": 2},
	"stardust": {"power": {}, "name": "ARCADE_CARD_STARDUST", "line": "ARCADE_LINE_STARDUST", "w": 0.5, "form": ""},
}
const WINGS_STEP := 0.8 # x the dash cooldown per SWIFT WINGS
const STARDUST := 100 # score x the level per STARDUST
const ROMAN: Array[String] = ["", "I", "II", "III", "IV", "V"]

var run ## the arcade run (arcade_run.gd), duck-typed
var taken := {} ## card id -> times picked this run
var rng := RandomNumberGenerator.new()


func setup(r) -> void:
	run = r


func reset(seed_val: int) -> void:
	taken.clear()
	rng.seed = seed_val


## Three different cards that can still do something, drawn by weight.
func offer() -> Array[String]:
	var pool: Array[String] = []
	var weights: Array[float] = []
	for id: String in CARDS:
		if available(id):
			pool.append(id)
			weights.append(float(CARDS[id]["w"]))
	var out: Array[String] = []
	while out.size() < 3 and not pool.is_empty():
		var total := 0.0
		for w in weights:
			total += w
		var roll := rng.randf() * total
		var k := 0
		while k < weights.size() - 1 and roll > weights[k]:
			roll -= weights[k]
			k += 1
		out.append(pool[k])
		pool.remove_at(k)
		weights.remove_at(k)
	return out


## True if picking `id` would still change something.
func available(id: String) -> bool:
	if CARDS[id].has("max") and int(taken.get(id, 0)) >= int(CARDS[id]["max"]):
		return false
	match id:
		"heart":
			return int(run.player.max_hp) < int(run.player.MAX_HP)
		"mend":
			return int(run.player.hp) < int(run.player.max_hp)
	return true


## Applies card `id`: its powers (new hearts come full), MEND's heal, SWIFT WINGS' cooldown.
func apply(id: String) -> void:
	var card: Dictionary = CARDS[id]
	taken[id] = int(taken.get(id, 0)) + 1
	var power: Dictionary = card["power"]
	if not power.is_empty():
		run.prog.gain(power, true)
	match id:
		"mend":
			run.player.heal(run.player.max_hp)
		"wings":
			run.player.dash_factor *= WINGS_STEP
		"stardust":
			run.score += STARDUST * int(run.prog.level)


## The card's title for the screen: its name, and the form's tier after the pick (BELL TOLL II).
func title(id: String) -> String:
	var card: Dictionary = CARDS[id]
	var name := LxStrings.text(str(card["name"]))
	var tier := tier_after(id) if str(card["form"]) in ["toll", "flies", "moon"] else 0
	return name if tier <= 0 else "%s %s" % [name, ROMAN[mini(tier, ROMAN.size() - 1)]]


func line(id: String) -> String:
	if id == "stardust":
		return LxStrings.fmt("ARCADE_LINE_STARDUST", [STARDUST * int(run.prog.level)])
	return LxStrings.text(str(CARDS[id]["line"]))


## True if the pick lights a form that is off now (the card's NEW tag).
func is_new(id: String) -> bool:
	var form: String = str(CARDS[id]["form"])
	if form.is_empty():
		return int(taken.get(id, 0)) == 0 and id not in ["mend", "stardust"]
	return int(_forms_now()[form]) == 0


func is_rare(id: String) -> bool:
	return bool(CARDS[id].get("rare", false))


## The form tier the pick leaves (0 for cards that aren't a form).
func tier_after(id: String) -> int:
	var form: String = str(CARDS[id]["form"])
	if form.is_empty():
		return 0
	var after: Dictionary = run.prog.preview(CARDS[id]["power"])
	var forms: Dictionary = LIGHT.forms_of(after["mult"], after["shots"], after["pierce"])
	return int(forms[form])


func _forms_now() -> Dictionary:
	return LIGHT.forms_of(run.prog.mult, run.prog.shots, run.prog.pierce)
