extends RefCounted
## What a chest holds (BUILDS, ARCADE_VS_SPEC.md 3.7; the fanfare is JUICE's page_chest.gd). Static: roll() picks,
## applies and returns the items.
## Item entry: {"id", "kind": "weapon" / "passive" / "evolution" / "gold", "from", "to", "evolved_into", "gold"}.
## The last entry is always the chest's gold ({"kind": "gold"}), for the fountain; "gold" items before it are the
## 50-gold consolation when nothing could level.

const ITEMS := preload("res://luxel/arcade/run/build/build_items.gd")
const CONSOLATION := 25 # gold an item gives when nothing can level (INTEGRATE: was 50)
const GOLD_BASE := 6.0 # a chest's gold: GOLD_BASE x (tier + 1) x (1 + minutes / 5) x greed (INTEGRATE: was 10)
const P5 := 0.03 # x luck
const P3 := 0.15 # x luck
const KING_TIER := 3 # the Magpie King's chest: 5 items


static func count_for(tier: int, luck: float, minutes: float) -> int:
	if tier >= KING_TIER:
		return 5
	var r := randf()
	var n := 1
	if r < P5 * luck:
		n = 5
	elif r < (P5 + P3) * luck:
		n = 3
	if tier == 2 and minutes >= 9.0:
		n = maxi(n, 3)
	return n


## Rolls a chest of `tier` for `build` (arcade_build.gd): count by luck, evolutions first, else +1 level to a random
## owned item below max, else CONSOLATION gold; then the chest's gold. Applies everything (levels, evolutions, gold).
static func roll(build, tier: int) -> Array:
	var run = build.run
	var minutes: float = float(run.run_time) / 60.0
	var luck: float = float(build.stats["luck"])
	var greed: float = float(build.stats["greed"])
	var items := []
	for i in count_for(tier, luck, minutes):
		var evo: Array[String] = build.can_evolve_now()
		if not evo.is_empty():
			var wid: String = evo[0]
			build.evolve(wid)
			items.append({"id": wid, "kind": "evolution", "from": 8, "to": 8, "evolved_into": ITEMS.evo_of(wid), "gold": 0})
			continue
		var up := _levelable(build)
		if not up.is_empty():
			var id: String = up[randi() % up.size()]
			var from: int = build.level_of(id)
			var to: int = build.add_item(id)
			items.append({"id": id, "kind": "weapon" if ITEMS.is_weapon(id) else "passive", "from": from, "to": to,
				"evolved_into": "", "gold": 0})
			continue
		var g := roundi(CONSOLATION * greed)
		build.add_gold(g)
		items.append({"id": "gold", "kind": "gold", "from": 0, "to": 0, "evolved_into": "", "gold": g})
	var gold := roundi(GOLD_BASE * (mini(tier, 2) + 1) * (1.0 + minutes / 5.0) * greed)
	build.add_gold(gold)
	items.append({"id": "gold", "kind": "gold", "from": 0, "to": 0, "evolved_into": "", "gold": gold})
	return items


## Owned items that can still level (chests never bring new items).
static func _levelable(build) -> Array[String]:
	var out: Array[String] = []
	for w in build.weapons:
		if not w.evolved and int(w.level) < 8:
			out.append(str(w.id))
	for id: String in build.passive_order:
		if build.level_of(id) < build.max_of(id):
			out.append(id)
	return out
