extends RefCounted
## What META watches during a night (ARCADE_VS_SPEC.md 4.3, 4.4), attached once to the run by the start page
## (page_start.gd setup): the biggest chest opened and the longest stretch without a hit (for a_chest_5 and
## a_no_hit_3, which run.summary() doesn't carry), the character's look on the run's sprite (arcade_wick.gd set_look,
## for the night and for the start card's pick), and the hat and the trait's marks drawn over him
## (run.view.wick_painters).
## It hands its numbers to arcade_meta.gd as `night_extra` when end_run asks.

const HATS := preload("res://luxel/arcade/meta/hats.gd")
const META := preload("res://luxel/arcade/meta/arcade_meta.gd")
const CHARS := preload("res://luxel/arcade/meta/characters.gd")

var run ## arcade_run.gd, duck-typed
## The character shown on the start card before a night starts (its look and hat).
var character_preview := "wick":
	set(v):
		character_preview = v
		if run != null and not bool(run.get("started")):
			_wear(v)
var best_chest := 0
var _last_hit := 0.0
var no_hit_best := 0.0


func attach(r) -> void:
	run = r
	META.set_watch(self)
	var ev = r.get("events")
	if ev != null:
		ev.run_started.connect(_on_started)
		ev.wick_hurt.connect(_on_hurt)
		ev.chest_opened.connect(_on_chest)
	var view = r.get("view")
	if view != null:
		(view.wick_painters as Array).append(paint_hat)
		(view.wick_painters as Array).append(paint_trait)
	_wear(character_preview)


func _wear(id: String) -> void:
	var w = run.get("wick") if run != null else null
	if w != null and w.has_method("set_look"):
		w.set_look(CHARS.look(id))


## The trait's marks (the shadow echo, Pip's sparks, the Valet's wind) over the player.
func paint_trait(ci: CanvasItem, feet: Vector2) -> void:
	var p = run.get("player") if run != null else null
	if p != null and p.get("traits") != null and bool(run.get("started")):
		p.traits.paint(ci, feet)


func _on_started(_seed: int, lo: Dictionary) -> void:
	_wear(str(lo.get("character", "wick")))
	best_chest = 0
	_last_hit = 0.0
	no_hit_best = 0.0


func _on_hurt(_hp: int, _source: String) -> void:
	var t := _now()
	no_hit_best = maxf(no_hit_best, t - _last_hit)
	_last_hit = t


func _on_chest(items: Array) -> void:
	var n := 0
	for it in items:
		if it is Dictionary and str((it as Dictionary).get("kind", "")) != "gold":
			n += 1
	best_chest = maxi(best_chest, n)


func _now() -> float:
	return float(run.get("run_time")) if run != null else 0.0


## The night's numbers for end_run (the last stretch counts up to the end).
func extra() -> Dictionary:
	return {"best_chest": best_chest, "no_hit_best": maxf(no_hit_best, _now() - _last_hit)}


## view.wick_painters: the hat of the night's character (or the start card's pick while no night runs).
func paint_hat(ci: CanvasItem, feet: Vector2) -> void:
	if run == null:
		return
	var id := character_preview
	if bool(run.get("started")):
		id = str((run.get("loadout") as Dictionary).get("character", "wick"))
	if id == "wick":
		return
	var wick = run.get("wick")
	var dir := "front"
	var flip := false
	if wick != null:
		dir = str(wick.get("dir"))
		flip = bool(wick.get("flip"))
	HATS.draw(ci, id, feet, HATS.lift_of(wick), dir, flip)
