extends RefCounted
## The minute bosses (ARCADE_VS_SPEC.md 2.8): elites with a HUD bar (horde.bosses()) and a tier-2 chest, and THE
## GLOAM TIDE (a timed storm of rings, its bar the time left). Walker bosses draw at x2 (node scale about the feet,
## meta `lx_scale`); targets and contact() use the scaled body, the jam's own x1 touches() still counts too.
## A boss kill: +KILL_SCORE score, a banner, its id in `killed` (META pays the gold from the summary); JUICE plays its
## fall (seal_break, sparks, a 0.3 s shake) from the kill info (INTEGRATE).
## Owned by HORDE.

const KINDS := preload("res://luxel/arcade/run/horde/horde_kinds.gd")
const ELITES := preload("res://luxel/arcade/run/horde/elites.gd")
const REAPER := preload("res://luxel/arcade/run/horde/reaper.gd")

## body = the jam brain, count of them sharing one bar, hp each (x10), scale (walkers x2), name = string id.
const BOSSES := {
	"great_toad": {"name": "ARCADE_H_BOSS_TOAD", "body": "toad", "count": 1, "hp": 2400, "scale": 2.0},
	"spore_mother": {"name": "ARCADE_H_BOSS_MOTHER", "body": "sporecap", "count": 1, "hp": 4500, "scale": 2.0},
	"parliament": {"name": "ARCADE_H_BOSS_PARLIAMENT", "body": "owl", "count": 3, "hp": 2000, "scale": 1.0},
	"magpie_king": {"name": "ARCADE_H_BOSS_KING", "body": "magpie", "count": 1, "hp": 9000, "scale": 1.0},
	"gloam_tide": {"name": "ARCADE_H_BOSS_TIDE", "tide": true},
}
const ESCORT := 12 ## the toad's ring of swarm Snuffers
const BUD_EVERY := 8.0 ## s: the Spore Mother buds a sporecap
const BUDS := 3
const STORM := 60 ## the Parliament's mite storm
const TIDE_RINGS := 10
const TIDE_EVERY := 5.0
const TIDE_N := 30
const TIDE_HP := 1.5
const TIDE_LEN := 50.0
const KING_TIER := 3 ## BUILDS' build_chest.gd: a 5-item chest
const STEAL_R := 10.0 ## px round the King's body: floor gems it touches are his (pickups.steal_gems)
const PAY_BACK := 2.0 ## x the stolen light, dropped as gems on his death
const PAY_GEMS := 8 ## at most, in a ring round him
const KILL_SCORE := 2000
const SHAKE_ARRIVE := 0.2

signal boss_changed(id: String, alive: bool) ## a boss arrived (alive) or fell / ended

var horde ## arcade_horde.gd
var run
var active: Array[Dictionary] = [] ## {"id", "brains": [], "max_hp", "t", "rings"}
var killed: Array[String] = [] ## boss ids killed this night
var reaper: REAPER


func setup(h) -> void:
	horde = h
	run = h.run
	reaper = REAPER.new()
	reaper.setup(self)


func reset() -> void:
	clear()
	killed.clear()


func clear() -> void:
	active.clear()
	reaper.clear()


## Boss `id` arrives (the director, at its minute).
func start(id: String) -> void:
	if not BOSSES.has(id):
		return
	var b: Dictionary = BOSSES[id]
	var entry := {"id": id, "brains": [], "max_hp": 0, "t": 0.0, "rings": 0, "buds": []}
	if b.has("tide"):
		entry["max_hp"] = int(TIDE_LEN * 10.0)
	else:
		var hp := ceili(float(b["hp"]) * horde.hp_mult)
		for k in int(b["count"]):
			var e: RefCounted = horde.elites.special(str(b["body"]))
			if e == null:
				continue
			e.hp = hp
			var s := float(b["scale"])
			if s != 1.0:
				e.set_meta("lx_scale", s)
				if e.node != null:
					e.node.scale = Vector2(s, s)
			if id == "magpie_king":
				e.set("leave_after", 1.0e9) # the King never flies off
				e.set_meta("lx_chest_tier", KING_TIER)
			horde.elites.mark(e, true, k == int(b["count"]) - 1, str(b["name"]))
			(entry["brains"] as Array).append(e)
			entry["max_hp"] = int(entry["max_hp"]) + hp
		if (entry["brains"] as Array).is_empty():
			return
	active.append(entry)
	match id:
		"great_toad":
			horde.spawns.ring(KINDS.SNUFF, ESCORT, 120.0)
		"parliament":
			horde.spawns.blob(KINDS.MITE, STORM)
	_banner(str(b["name"]), "ARCADE_H_BOSS_SUB", "coral")
	run.fx.play("formation", 0.0, 0.8)
	_shake(SHAKE_ARRIVE)
	run.stat("boss_" + id)
	boss_changed.emit(id, true)


## THE LAST DARK (MOONLESS at 15:00).
func start_reaper() -> void:
	reaper.start()
	_banner("ARCADE_H_LAST_DARK", "ARCADE_H_LAST_DARK_SUB", "ice")


func step(dt: float) -> void:
	reaper.step(dt)
	for j in range(active.size() - 1, -1, -1):
		var entry: Dictionary = active[j]
		entry["t"] = float(entry["t"]) + dt
		var id: String = entry["id"]
		if id == "gloam_tide":
			_tide(entry)
			continue
		if id == "spore_mother":
			_bud(entry)
		elif id == "magpie_king":
			_steal(entry)


func _tide(entry: Dictionary) -> void:
	var t: float = entry["t"]
	while int(entry["rings"]) < TIDE_RINGS and t >= float(entry["rings"]) * TIDE_EVERY:
		entry["rings"] = int(entry["rings"]) + 1
		horde.spawns.ring(KINDS.CINDER, TIDE_N, 200.0, TIDE_HP, horde.TIDE)
	if t >= TIDE_LEN:
		active.erase(entry)
		_banner("ARCADE_H_TIDE_END", "", "gold")
		boss_changed.emit("gloam_tide", false)


func _bud(entry: Dictionary) -> void:
	var buds: Array = entry["buds"]
	for k in range(buds.size() - 1, -1, -1):
		if buds[k].dead or buds[k].gone or not buds[k].listed:
			buds.remove_at(k)
	var mother = null
	for e in entry["brains"]:
		if not e.dead:
			mother = e
	if mother == null or buds.size() >= BUDS:
		return
	var due := int(float(entry["t"]) / BUD_EVERY)
	if due <= int(entry.get("budded", 0)):
		return
	entry["budded"] = due
	var p: Vector2 = mother.pos + Vector2.from_angle(randf() * TAU) * 26.0
	if run.view.blocked_fast(p):
		p = mother.pos
	var bud: RefCounted = run.spawn("sporecap", p)
	if bud != null:
		bud.set_meta("lx_xp", float(ELITES.XP["sporecap"]))
		buds.append(bud)


## The King takes the floor gems he touches (paid back x PAY_BACK on his death). Needs PICKUPS'
## `steal_gems(p, r) -> float` (the lying gems within r of p taken off the floor, their light returned); without it
## he steals nothing (a request for INTEGRATE in HORDE.md).
func _steal(entry: Dictionary) -> void:
	if run.pickups == null or not run.pickups.has_method("steal_gems"):
		return
	for e in entry["brains"]:
		if not e.dead:
			entry["stolen"] = float(entry.get("stolen", 0.0)) + float(run.pickups.steal_gems(ELITES.centre_of(e), STEAL_R))


## His hoard back on the floor: PAY_BACK x the stolen light in up to PAY_GEMS gems round `at`.
func _pay_back(entry: Dictionary, at: Vector2) -> void:
	var v := float(entry.get("stolen", 0.0)) * PAY_BACK
	if v <= 0.0 or run.pickups == null:
		return
	var gems := clampi(ceili(v / 10.0), 1, PAY_GEMS)
	for k in gems:
		run.pickups.drop_gem(at + Vector2.from_angle(TAU * k / gems) * 14.0, v / gems)


## A boss brain died (elites.gd saw it): when its whole bar is down, the boss falls.
func on_boss_dead(e) -> void:
	for entry in active:
		var brains: Array = entry["brains"]
		if not brains.has(e):
			continue
		for o in brains:
			if not o.dead:
				return
		active.erase(entry)
		var id: String = entry["id"]
		if id == "magpie_king":
			_pay_back(entry, e.pos)
		killed.append(id)
		run.score += KILL_SCORE
		_banner(str(BOSSES[id]["name"]), "ARCADE_H_BOSS_DOWN", "gold") # its seal_break and shake: JUICE, on the kill info
		run.stat("boss_killed_" + id)
		boss_changed.emit(id, false)
		return


## The bars for the HUD, oldest first: {"name": string id, "hp", "max_hp"} (the tide: tenths of a second left).
func bars() -> Array:
	var out := []
	for entry in active:
		var id: String = entry["id"]
		var hp := 0
		if id == "gloam_tide":
			hp = ceili(maxf(TIDE_LEN - float(entry["t"]), 0.0) * 10.0)
		else:
			for e in entry["brains"]:
				if not e.dead:
					hp += maxi(int(e.hp), 0)
		out.append({"name": BOSSES[id]["name"], "hp": hp, "max_hp": int(entry["max_hp"])})
	return out


## A scaled boss's body touching Wick's (its kind id), or THE LAST DARK ("" = none).
func contact(body: Vector2, radius: float) -> String:
	for entry in active:
		for e in entry["brains"]:
			if e.dead or ELITES.scale_of(e) == 1.0 or not e.aimable():
				continue
			var r: float = float(e.reach()) * ELITES.scale_of(e) + radius
			if body.distance_squared_to(ELITES.centre_of(e)) < r * r:
				return e.id
	return ""


func _banner(text_id: String, sub_id: String, colour: String) -> void:
	if run.events != null:
		run.events.banner.emit(LxStrings.text(text_id), LxStrings.text(sub_id) if sub_id != "" else "", colour)


func _shake(secs: float) -> void:
	if run.events != null:
		run.events.shake.emit(secs)
