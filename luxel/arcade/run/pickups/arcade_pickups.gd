extends RefCounted
## What lies on the floor (JUICE/PICKUPS, ARCADE_VS_SPEC.md 5.1-5.2): XP gems (gems.gd: tiers, the hoard, the
## magnet, the vacuum), coins, bags, hearts, MOON PULL, BELL BURST, STILL NIGHT and chests (floor_items.gd), and what
## each does when Wick takes it (pickup_effects.gd). A kill leaves its gem where it fell and rolls the other drops
## (chances x luck, floor caps). THE MAGPIE KING steals lying gems (steal_gems) and pays them back when he falls.

const ART := preload("res://luxel/arcade/run/pickups/pickup_art.gd")
const GEMS := preload("res://luxel/arcade/run/pickups/gems.gd")
const ITEMS := preload("res://luxel/arcade/run/pickups/floor_items.gd")
const EFFECTS := preload("res://luxel/arcade/run/pickups/pickup_effects.gd")
const VIEW := preload("res://luxel/arcade/run/arcade_view.gd")
const K := ART.Kind
## xp of a brain kill whose info carries none (ARCADE_VS_SPEC.md 2.6; HORDE's kinds bring their own in info.xp).
const BRAIN_XP := {"snuffer": 1.0, "owl": 3.0, "toad": 6.0, "sporecap": 4.0, "gloam": 2.0}
## Drop chances per kill before luck (ARCADE_VS_SPEC.md 5.2); elites roll their own for bags and hearts.
## INTEGRATE: coins 0.02 -> 0.008 and bags 0.0025 -> 0.001 (a dawn night of ~10,000 kills paid ~1,500 gold; spec ~700);
## hearts 0.0012 -> 0.005 (a build that kills keeps mending: what lets a good build outlast the hits of a long night).
const DROP := {K.COIN: 0.008, K.BAG: 0.001, K.HEART: 0.005, K.VACUUM: 0.0004, K.BOMB: 0.0008, K.FREEZE: 0.0006}
const ELITE_BAG := 0.5
const ELITE_HEART := 0.4
const SCATTER := 5.0 ## px a drop lands from the gem

var run ## arcade_run.gd, duck-typed
var art: ART
var gems: GEMS
var items: ITEMS
var effects: EFFECTS
var gold := 0 ## gold picked up this night (META banks it after the night)
var chests := 0 ## chests opened this night
var drops := {} ## kind -> dropped this night (the check and the notes)
var _gold_f := 0.0 # gold with its greed fraction


func setup(r) -> void:
	run = r
	art = ART.new()
	gems = GEMS.new()
	gems.setup(r, art)
	items = ITEMS.new()
	items.setup(r, art, _collect)
	effects = EFFECTS.new()
	effects.setup(r, self)
	if run.view != null:
		run.view.add_layer(VIEW.Slot.GROUND, _paint_ground)
		run.view.add_layer(VIEW.Slot.ABOVE, _paint_above)


func reset() -> void:
	gems.reset()
	items.reset()
	effects.reset()
	gold = 0
	_gold_f = 0.0
	chests = 0
	drops.clear()


## World seconds: magnet, flight, collection, lifetimes, the freeze's hold.
func step(dt: float) -> void:
	gems.step(dt)
	items.step(dt)
	effects.step(dt)


## A kill of kind `id` at `at` dropped its reward. `info` = the events.foe_killed dictionary.
func on_kill(id: String, at: Vector2, info: Dictionary) -> void:
	if id != "magpie":
		var xp := float(info.get("xp", 0.0))
		if xp <= 0.0:
			xp = float(BRAIN_XP.get(id, 1.0))
		gems.drop(at, xp)
	var luck := _stat("luck", 1.0)
	if bool(info.get("elite", false)) or bool(info.get("boss", false)):
		if randf() < ELITE_BAG * luck:
			place("bag", at + _scatter())
		if randf() < ELITE_HEART * luck:
			place("heart", at + _scatter())
		return
	for k: int in DROP:
		if randf() < float(DROP[k]) * luck:
			_add(k, at + _scatter())
			return


## A gem of `v` xp at `pos` (HORDE's elite 25-xp gem, the magpie king's stolen gems paying back...).
func drop_gem(pos: Vector2, v: float) -> void:
	gems.drop(pos, v)


## A pickup by name at `pos`: "coin", "bag", "heart", "vacuum", "bomb", "freeze" (the director's scripted vacuums).
func place(kind_name: String, pos: Vector2) -> bool:
	var k := _kind(kind_name)
	return false if k < 0 else _add(k, pos)


## A chest of `tier` falls at `pos` (an elite or boss died, a magpie was caught).
func drop_chest(pos: Vector2, tier: int) -> void:
	_add(K.CHEST, pos, tier)
	run.events.chest_dropped.emit(pos, tier)


## A magpie's star reached the lantern at `pos`: a run up the chime ladder and one level-up, as the jam's star.
func star(pos: Vector2) -> void:
	run.shard_fx.drink(pos, true)
	run.shard_audio.star_run(run.prog.light_fill())
	var need: float = maxf(float(run.prog.need) - float(run.prog.light), 0.01)
	if run.prog.add_light(need) > 0:
		run.shard_audio.full()
	run.events.xp_gained.emit(need)


## The lying gems within `r` of `p` go (THE MAGPIE KING's theft, HORDE's bosses.gd); returns their light.
func steal_gems(p: Vector2, r: float) -> float:
	return gems.steal(p, r)


## Gold for this night from anything: a coin, a chest, a card (BUILDS' GOLD +25), a boss. `n` is added as it is
## (callers apply greed: BUILDS' chest gold already has it, a coin passes 1 x greed); a pop shows at `at` if given.
func add_gold(n: float, at := Vector2.INF) -> void:
	var before := gold
	_gold_f += n
	gold = floori(_gold_f + 0.0001)
	if gold != before:
		run.events.gold_changed.emit(gold, gold - before)
	if at != Vector2.INF and gold > before:
		run.popped.emit("+%d" % (gold - before), at + Vector2(0, -8), "gold")


## This stream's keys for run.summary().
func summary() -> Dictionary:
	return {"gold": gold, "gems": gems.taken, "chests": chests, "gem_light": snappedf(gems.light, 0.1)}


func _add(k: int, at: Vector2, d := 0) -> bool:
	if not items.add(k, at, d):
		return false
	drops[k] = int(drops.get(k, 0)) + 1
	return true


## Wick took a floor item (floor_items.gd calls this).
func _collect(k: int, d: int, at: Vector2) -> void:
	effects.apply(k, d, at)


func _kind(n: String) -> int:
	match n:
		"coin":
			return K.COIN
		"bag":
			return K.BAG
		"heart":
			return K.HEART
		"vacuum":
			return K.VACUUM
		"bomb":
			return K.BOMB
		"freeze":
			return K.FREEZE
		"chest":
			return K.CHEST
	return -1


func _scatter() -> Vector2:
	return Vector2(randf_range(-SCATTER, SCATTER), randf_range(-SCATTER, SCATTER))


func _stat(id: String, dflt: float) -> float:
	return dflt if run.build == null else float(run.build.stats.get(id, dflt))


func _paint_ground(layer: Node2D) -> void:
	if not run.started:
		return
	var rect: Rect2 = run.view_rect().grow(12.0)
	items.draw(layer, rect, false)
	gems.draw(layer, rect, false)


func _paint_above(layer: Node2D) -> void:
	if not run.started:
		return
	var rect: Rect2 = run.view_rect().grow(12.0)
	gems.draw(layer, rect, true)
	items.draw(layer, rect, true)
	effects.draw(layer, rect)
