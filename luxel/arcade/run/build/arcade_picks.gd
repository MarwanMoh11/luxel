extends RefCounted
## The level-up offer (BUILDS, ARCADE_VS_SPEC.md 3.6) and what the pick page shows on each card.
## 3 cards (a 4th by luck) of weapons and passives, weighted by rarity, at least one upgrading an owned item, and one
## new weapon while Wick owns fewer than 3; GOLD / MEND / STARDUST once nothing can level; REROLL, SKIP and BANISH
## charges from the stat block.

const ITEMS := preload("res://luxel/arcade/run/build/build_items.gd")
const PASSIVES := preload("res://luxel/arcade/run/build/passives.gd")
const MAX_FOURTH := 0.5
const EARLY_WEAPONS := 3 # while Wick owns fewer weapons, every offer holds a new one (a build needs its guns early)

var run ## arcade_run.gd, duck-typed
var rng := RandomNumberGenerator.new()
var banished := {} ## item id -> true (this night)
var _charges := {"reroll": 0, "skip": 0, "banish": 0}
var banish_mode := false ## BANISH armed: the next card chosen is banished instead of taken
var _charges_loaded := false # the stat block's charges are read at the night's first offer (after build.reset)


func setup(r) -> void:
	run = r


func reset(seed_val: int) -> void:
	rng.seed = seed_val
	banished.clear()
	banish_mode = false
	_charges = {"reroll": 0, "skip": 0, "banish": 0}
	_charges_loaded = false


## The cards for a level-up (empty = nothing to choose: any automatic reward is already given).
func offer() -> Array[String]:
	banish_mode = false
	_load_charges()
	var cards := _draw(3 + int(rng.randf() < clampf(float(run.build.stats["luck"]) - 1.0, 0.0, MAX_FOURTH)))
	if cards.is_empty():
		cards = _fallback()
	if cards.size() == 1 and cards[0] == "stardust":
		take("stardust")
		run.popped.emit(line("stardust"), run.player_pos + Vector2(0, -22), "gold")
		run.fx.play("star_chime", 0.0, 1.2)
		run.stat("stardust_auto")
		cards.clear()
	return cards


func _load_charges() -> void:
	if _charges_loaded:
		return
	_charges_loaded = true
	for k: String in _charges:
		_charges[k] = int(run.build.stats.get(k, 0))


## Up to `n` different cards from the pool by weight; at least one upgrades an owned item when one can level.
func _draw(n: int, exclude := {}) -> Array[String]:
	var b = run.build
	var pool: Array[String] = []
	var weights: Array[float] = []
	var owned_up: Array[String] = []
	var new_weapons: Array[String] = []
	for id: String in b.pool:
		if banished.has(id) or exclude.has(id) or not b.can_take(id):
			continue
		pool.append(id)
		var w: float = ITEMS.WEIGHT[ITEMS.rarity(id)]
		if b.owned(id):
			w *= ITEMS.OWNED_WEIGHT
			owned_up.append(id)
		elif ITEMS.is_weapon(id):
			new_weapons.append(id)
		weights.append(w)
	var out: Array[String] = []
	while out.size() < n and not pool.is_empty():
		var k := _roll(weights)
		out.append(pool[k])
		pool.remove_at(k)
		weights.remove_at(k)
	if not owned_up.is_empty() and not out.is_empty():
		var has_up := false
		for id in out:
			has_up = has_up or owned_up.has(id)
		if not has_up:
			out[out.size() - 1] = owned_up[rng.randi() % owned_up.size()]
	if b.weapons.size() < EARLY_WEAPONS and not new_weapons.is_empty() and out.size() >= 2:
		var has_new := false
		for id in out:
			has_new = has_new or new_weapons.has(id)
		if not has_new: # the first card that isn't the owned upgrade makes way
			var at := 0 if not owned_up.has(out[0]) else 1
			var nw: String = new_weapons[rng.randi() % new_weapons.size()]
			if not out.has(nw):
				out[at] = nw
	return out


func _roll(weights: Array[float]) -> int:
	var total := 0.0
	for w in weights:
		total += w
	var roll := rng.randf() * total
	var k := 0
	while k < weights.size() - 1 and roll > weights[k]:
		roll -= weights[k]
		k += 1
	return k


func _fallback() -> Array[String]:
	var out: Array[String] = ["gold"]
	if int(run.player.hp) < int(run.player.max_hp):
		out.append("mend")
	out.append("stardust")
	return out


## Card `id` was chosen (or BANISH took it: see banish()).
func take(id: String) -> void:
	match id:
		"gold":
			run.build.add_gold(roundi(ITEMS.GOLD_CARD * float(run.build.stats["greed"])))
		"mend":
			run.player.heal(1)
		"stardust":
			run.score += ITEMS.STARDUST * int(run.prog.level)
		_:
			run.build.add_item(id)


## REROLL: a fresh offer in place of run.cards; false when no charge is left.
func reroll() -> bool:
	if int(_charges["reroll"]) <= 0 or run.phase != run.Phase.PICK:
		return false
	_charges["reroll"] = int(_charges["reroll"]) - 1
	var fresh := _draw(run.cards.size())
	if fresh.is_empty():
		fresh = _fallback()
	run.cards.assign(fresh)
	run.stat("rerolls")
	return true


## SKIP: no card, +1 gold; false when no charge is left.
func skip() -> bool:
	if int(_charges["skip"]) <= 0 or run.phase != run.Phase.PICK:
		return false
	_charges["skip"] = int(_charges["skip"]) - 1
	run.build.add_gold(1)
	run.stat("skips")
	return true


## BANISH card `i`: its item leaves this night's pool and that card is redrawn; false when no charge is left.
func banish(i: int) -> bool:
	if int(_charges["banish"]) <= 0 or i < 0 or i >= run.cards.size():
		return false
	var id: String = run.cards[i]
	if not (ITEMS.is_weapon(id) or ITEMS.is_passive(id)):
		return false
	_charges["banish"] = int(_charges["banish"]) - 1
	banished[id] = true
	banish_mode = false
	var keep := {}
	for c: String in run.cards:
		keep[c] = true
	var fresh := _draw(1, keep)
	if fresh.is_empty():
		run.cards.remove_at(i)
		if run.cards.is_empty():
			run.cards.assign(_fallback())
	else:
		run.cards[i] = fresh[0]
	run.stat("banished")
	return true


## Charges left of "reroll", "skip" or "banish".
func charges(kind: String) -> int:
	return int(_charges.get(kind, 0))


# ---- card faces ------------------------------------------------------------------------------------------------

## The card's title: its name and the level it brings ("BELL TOLL"; the level is level_label()).
func title(id: String) -> String:
	return ITEMS.name_of(id)


## "LV 4" (the level the card brings), "" for fallback cards.
func level_label(id: String) -> String:
	if not (ITEMS.is_weapon(id) or ITEMS.is_passive(id)):
		return ""
	var to: int = run.build.level_of(id) + 1
	return LxStrings.text("ARCADE_B_MAX") if to >= run.build.max_of(id) and to > 1 else LxStrings.fmt("ARCADE_B_LV", [to])


## The card's effect lines (1-2).
func lines(id: String) -> Array[String]:
	var b = run.build
	if ITEMS.is_weapon(id):
		var w = b.weapon(id)
		if w == null:
			return [LxStrings.text(str(ITEMS.WEAPONS[id]["desc"]))]
		return w.up_lines(int(w.level) + 1)
	if ITEMS.is_passive(id):
		var out: Array[String] = [PASSIVES.line(id, b.level_of(id))]
		var about := PASSIVES.about(id)
		if not about.is_empty():
			out.push_front(about)
		return out
	return [line(id)]


func line(id: String) -> String:
	match id:
		"gold":
			return LxStrings.fmt("ARCADE_B_L_GOLD", [roundi(ITEMS.GOLD_CARD * float(run.build.stats["greed"]))])
		"mend":
			return LxStrings.text("ARCADE_B_L_HEART")
		"stardust":
			return LxStrings.fmt("ARCADE_LINE_STARDUST", [ITEMS.STARDUST * int(run.prog.level)])
	var ls := lines(id)
	return ls[ls.size() - 1] if not ls.is_empty() else ""


func is_new(id: String) -> bool:
	return (ITEMS.is_weapon(id) or ITEMS.is_passive(id)) and not run.build.owned(id)


func is_rare(id: String) -> bool:
	return ITEMS.rarity(id) == "rare"


## The pair passive shown small on a weapon's card ("" = none).
func pair_of(id: String) -> String:
	return ITEMS.pair_of(id)

