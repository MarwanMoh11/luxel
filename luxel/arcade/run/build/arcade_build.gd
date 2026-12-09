extends RefCounted
## Wick's build for one night (BUILDS, ARCADE_VS_SPEC.md section 3): up to 6 weapons and 6 passives, their levels,
## the stat block they add up to, evolutions and chests. Weapons find and hurt foes only through run.targets and
## draw on the view's GROUND / ABOVE layers (and Wick's flies through run.light.draw_flies).
## `active` from the first night's reset on (the start card's idle island has no build).

const ITEMS := preload("res://luxel/arcade/run/build/build_items.gd")
const PASSIVES := preload("res://luxel/arcade/run/build/passives.gd")
const CHEST := preload("res://luxel/arcade/run/build/build_chest.gd")
const VIEW := preload("res://luxel/arcade/run/arcade_view.gd")
const PAL: Dictionary = preload("res://scripts/game/ui/palette.gd").PAL

## The stat block every stream reads (run.build.stats; conventions in passives.gd). "dash" is BUILDS' own key.
const BASE_STATS := {
	"might": 1.0, "area": 1.0, "cooldown": 1.0, "amount": 0, "duration": 1.0, "speed": 1.0, "magnet": 1.0,
	"luck": 1.0, "greed": 1.0, "growth": 1.0, "curse": 1.0, "armor": 0, "regen": 0.0, "max_hearts": 0,
	"revival": 0, "reroll": 0, "skip": 0, "banish": 0, "dash": 1.0,
}
const MAX_WEAPONS := 6
const MAX_PASSIVES := 6
const EVOLVE_AFTER := 360.0 # s: evolutions come from chests opened from 6:00
const START_WEAPON := "bolt"

var run ## arcade_run.gd, duck-typed
var active := false ## a night has started (reset): the build fires
var stats := BASE_STATS.duplicate() ## base (META's loadout) + passives, recomputed on every change
var base := BASE_STATS.duplicate()
var weapons: Array = [] ## weapon objects (w_*.gd) in slot order
var passive_ranks := {} ## passive id -> rank
var passive_order: Array[String] = []
var pool: Array[String] = [] ## item ids that may be offered this night (start pool + META's unlocks)
var evolved: Array[String] = [] ## weapon ids evolved this night, in order
var extra := {} ## META's quirk extras for this night ("flies": the moth keeper's +1 fly)
var gold_given := 0 ## gold this stream handed out (chests, SKIP, the GOLD card)
var chests := 0


func setup(r) -> void:
	run = r
	run.view.add_layer(VIEW.Slot.GROUND, _paint_ground)
	run.view.add_layer(VIEW.Slot.ABOVE, _paint_above)


## A new night with META's `loadout` ({} = plain Wick): the starting weapon, the stat ranks bought, the pool.
func reset(loadout: Dictionary) -> void:
	for w in weapons:
		w.clear()
	weapons.clear()
	passive_ranks.clear()
	passive_order.clear()
	evolved.clear()
	gold_given = 0
	chests = 0
	active = true
	base = BASE_STATS.duplicate()
	var given: Dictionary = loadout.get("stats", {})
	for k: String in given:
		if base.has(k):
			base[k] = given[k]
	# META hands regen as a period in seconds (THE STALL: 120 / 100 s); the stat block holds hearts a second, so
	# EMBER HEART's rate adds to it (two sources heal faster than either).
	var period := float(given.get("regen", 0.0))
	base["regen"] = 1.0 / period if period > 0.0 else 0.0
	extra = (loadout.get("extra", {}) as Dictionary).duplicate()
	pool = ITEMS.start_pool()
	for id in loadout.get("unlocked", []):
		if (ITEMS.is_weapon(str(id)) or ITEMS.is_passive(str(id))) and not pool.has(str(id)):
			pool.append(str(id))
	if active:
		var first := str(loadout.get("weapon", START_WEAPON))
		add_item(first if ITEMS.is_weapon(first) else START_WEAPON)
	recompute()


## Recomputes the stat block from the base and the passives; hands Wick his share (hearts, speed, ward, regen).
func recompute() -> void:
	stats = base.duplicate()
	for id: String in passive_order:
		PASSIVES.apply(stats, id, int(passive_ranks[id]))
	if run.player != null and run.player.has_method("apply_stats"):
		run.player.apply_stats(stats, active)


## World seconds: every weapon's cooldown, fire, projectiles, hits.
func step(dt: float) -> void:
	if not active:
		return
	for w in weapons:
		w.step(dt)


## The night ends (the start card): nothing left in flight.
func clear() -> void:
	for w in weapons:
		w.clear()


# ---- owning and levelling --------------------------------------------------------------------------------------

func weapon(id: String):
	for w in weapons:
		if w.id == id:
			return w
	return null


## The current level of item `id` (0 = not owned; an evolved weapon counts as its max).
func level_of(id: String) -> int:
	var w = weapon(id)
	if w != null:
		return int(w.level)
	return int(passive_ranks.get(id, 0))


func max_of(id: String) -> int:
	if ITEMS.is_weapon(id):
		return 8
	if ITEMS.is_passive(id):
		return int(ITEMS.PASSIVES[id]["ranks"])
	return 1


func owned(id: String) -> bool:
	return level_of(id) > 0


func is_evolved(id: String) -> bool:
	return evolved.has(id)


## True if a card for `id` could do something now (owned below max, or a free slot for a new one).
func can_take(id: String) -> bool:
	if ITEMS.is_weapon(id):
		if is_evolved(id):
			return false
		return level_of(id) < 8 if owned(id) else weapons.size() < MAX_WEAPONS
	if ITEMS.is_passive(id):
		return level_of(id) < max_of(id) if owned(id) else passive_order.size() < MAX_PASSIVES
	return false


## Adds item `id` or levels it up by one; returns the new level (0 = nothing happened).
func add_item(id: String) -> int:
	if not can_take(id):
		return 0
	if ITEMS.is_weapon(id):
		var w = weapon(id)
		if w == null:
			w = (ITEMS.WEAPONS[id]["script"] as GDScript).new()
			w.setup(self, id)
			weapons.append(w)
		else:
			w.level += 1
		return int(w.level)
	if not passive_ranks.has(id):
		passive_order.append(id)
		passive_ranks[id] = 0
	passive_ranks[id] = int(passive_ranks[id]) + 1
	recompute()
	return int(passive_ranks[id])


## Weapons whose evolution waits only for a chest (level 8, pair owned, not evolved).
func evolution_ready(id: String) -> bool:
	var w = weapon(id)
	return w != null and not w.evolved and int(w.level) >= 8 and owned(ITEMS.pair_of(id))


func can_evolve_now() -> Array[String]:
	var out: Array[String] = []
	if float(run.run_time) < EVOLVE_AFTER:
		return out
	for w in weapons:
		if evolution_ready(w.id):
			out.append(w.id)
	return out


## Turns weapon `id` into its evolution (keeps the slot). The fanfare is JUICE's (events.evolved).
func evolve(id: String) -> void:
	var w = weapon(id)
	if w == null or w.evolved:
		return
	w.evolved = true
	w.on_evolve()
	evolved.append(id)
	run.stat("evolved_" + id)
	if run.events != null:
		run.events.evolved.emit(id, ITEMS.evo_of(id))


## A chest of `tier` (0 plain, 1 elite, 2 boss, 3 the Magpie King's): rolls and applies its items, returns them for
## the fanfare (entries in build_chest.gd).
func open_chest(tier: int) -> Array:
	chests += 1
	return CHEST.roll(self, tier)


## Gold this stream hands out goes into PICKUPS' night total (add_gold if it has one, else its `gold` var).
func add_gold(n: int) -> void:
	if n <= 0:
		return
	gold_given += n
	var p = run.pickups
	if p == null:
		return
	if p.has_method("add_gold"):
		p.add_gold(n)
		return
	p.set("gold", int(p.get("gold")) + n)
	if run.events != null:
		run.events.gold_changed.emit(int(p.get("gold")), n)


# ---- what the HUD and the results read ------------------------------------------------------------------------

## [{"id", "kind": "weapon"/"passive", "level", "max", "evolved": bool, "pair": id, "ready": bool}], weapons first,
## in slot order. An evolved weapon reports its evolution's id in "icon".
func slots() -> Array:
	var out := []
	for w in weapons:
		out.append({"id": w.id, "kind": "weapon", "level": int(w.level), "max": 8, "evolved": bool(w.evolved),
			"pair": ITEMS.pair_of(w.id), "ready": evolution_ready(w.id),
			"icon": ITEMS.evo_of(w.id) if w.evolved else w.id})
	for id: String in passive_order:
		out.append({"id": id, "kind": "passive", "level": int(passive_ranks[id]), "max": max_of(id),
			"evolved": false, "pair": "", "ready": false, "icon": id})
	return out


## This stream's keys for run.summary().
func summary() -> Dictionary:
	if not active:
		return {}
	var ws := []
	var dealt := {}
	for w in weapons:
		ws.append([w.id, int(w.level)])
		dealt[w.id] = int(w.dealt)
	var ps := []
	for id: String in passive_order:
		ps.append([id, int(passive_ranks[id])])
	return {"weapons": ws, "passives": ps, "evolved": evolved.duplicate(), "weapon_damage": dealt,
		"build_gold": gold_given}


# ---- drawing ---------------------------------------------------------------------------------------------------

func _paint_ground(layer: Node2D) -> void:
	if not active or not run.started:
		return
	for w in weapons:
		w.draw_ground(layer)


func _paint_above(layer: Node2D) -> void:
	if not active or not run.started:
		return
	for w in weapons:
		w.draw_above(layer)
	if run.player.has_method("ward_ready") and run.player.ward_ready() and not run.dead():
		var c: Vector2 = run.player.body_centre().round()
		var t: float = run.anim_time
		layer.draw_arc(c, 9.0, t * 2.0, t * 2.0 + TAU * 0.8, 16, PAL["ice"], 1.0)


## Wick's fireflies (run.light.draw_flies forwards here while the build is active).
func draw_flies(ci: CanvasItem, at: Vector2, behind: bool) -> void:
	var w = weapon("flies")
	if w != null:
		w.draw_orbit(ci, at, behind)
