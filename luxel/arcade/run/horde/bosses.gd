extends RefCounted
## The minute bosses (big light-thieves with a HUD bar and a tier-2/3 chest), plus THE BLACK TIDE (timed swarm rings)
## and THE LAST DARK (MOONLESS at 15:00). Walker bosses draw at x2 (`lx_scale` + node.scale); targets and contact()
## scale to match. Boss kill: +KILL_SCORE, banner, id recorded in `killed`.

const KINDS := preload("res://luxel/arcade/run/horde/horde_kinds.gd")
const ELITES := preload("res://luxel/arcade/run/horde/elites.gd")
const REAPER := preload("res://luxel/arcade/run/horde/reaper.gd")

const BOSSES := {
	"iron_quill": {"name": "ARCADE_F_BOSS_QUILL", "body": "pincushion", "count": 1, "hp": 2400, "scale": 2.0},
	"furnace_hound": {"name": "ARCADE_F_BOSS_HOUND", "body": "grate_hound", "count": 1, "hp": 2800, "scale": 2.0},
	"belfry_watch": {"name": "ARCADE_F_BOSS_WATCH", "body": "watcher", "count": 3, "hp": 2200, "scale": 1.0},
	"grand_collector": {"name": "ARCADE_F_BOSS_COLLECTOR", "body": "collector", "count": 1, "hp": 5000, "scale": 2.0},
	"gloam_tide": {"name": "ARCADE_F_BOSS_TIDE", "tide": true},
}
const ESCORT := 12 ## the Iron Quill's ring of swarm Snuffers
const BUD_EVERY := 8.0 ## s: the Furnace Hound summons a Snuffer
const BUDS := 3
const STORM := 60 ## the Belfry Watch's mite storm
const TIDE_RINGS := 10
const TIDE_EVERY := 5.0
const TIDE_N := 30
const TIDE_HP := 1.5
const TIDE_LEN := 50.0
const KING_TIER := 3 ## tier-3 chest (5 items) for the Grand Collector
const STEAL_R := 18.0 ## px round the Grand Collector's body
const PAY_BONUS_CAP := 200.0 ## returns 100% stolen + up to this bonus (avoids exponential hoard doubling)
const PAY_GEMS := 8
const KILL_SCORE := 2000
const SHAKE_ARRIVE := 0.2

signal boss_changed(id: String, alive: bool)

var horde ## arcade_horde.gd
var run
var active: Array[Dictionary] = []
var killed: Array[String] = []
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
			if id == "grand_collector":
				e.set("leave_after", 1.0e9)
				e.set_meta("lx_chest_tier", KING_TIER)
			horde.elites.mark(e, true, k == int(b["count"]) - 1, str(b["name"]))
			(entry["brains"] as Array).append(e)
			entry["max_hp"] = int(entry["max_hp"]) + hp
		if (entry["brains"] as Array).is_empty():
			return
	active.append(entry)
	match id:
		"iron_quill":
			horde.spawns.ring(KINDS.SNUFF, ESCORT, 120.0)
		"belfry_watch":
			horde.spawns.blob(KINDS.MITE, STORM)
	_banner(str(b["name"]), "ARCADE_H_BOSS_SUB", "coral")
	run.fx.play("formation", 0.0, 0.8)
	_shake(SHAKE_ARRIVE)
	run.stat("boss_" + id)
	boss_changed.emit(id, true)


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
		if id == "furnace_hound":
			_summon(entry)
		elif id == "grand_collector":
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


func _summon(entry: Dictionary) -> void:
	var buds: Array = entry["buds"]
	for k in range(buds.size() - 1, -1, -1):
		if buds[k].dead or buds[k].gone or not buds[k].listed:
			buds.remove_at(k)
	var leader = null
	for e in entry["brains"]:
		if not e.dead:
			leader = e
	if leader == null or buds.size() >= BUDS:
		return
	var due := int(float(entry["t"]) / BUD_EVERY)
	if due <= int(entry.get("budded", 0)):
		return
	entry["budded"] = due
	var p: Vector2 = leader.pos + Vector2.from_angle(randf() * TAU) * 28.0
	if run.view.blocked_fast(p):
		p = leader.pos
	var helper: RefCounted = run.spawn("snuffer", p)
	if helper != null:
		helper.set_meta("lx_xp", float(ELITES.XP["snuffer"]))
		buds.append(helper)


func _steal(entry: Dictionary) -> void:
	if run.pickups == null or not run.pickups.has_method("steal_gems"):
		return
	for e in entry["brains"]:
		if not e.dead:
			var took := float(run.pickups.steal_gems(ELITES.centre_of(e), STEAL_R))
			if took > 0.0:
				entry["stolen"] = float(entry.get("stolen", 0.0)) + took
				if "stolen_xp" in e:
					e.stolen_xp = float(entry["stolen"])


func _pay_back(entry: Dictionary, at: Vector2) -> void:
	var stolen := float(entry.get("stolen", 0.0))
	var v := stolen + minf(stolen, PAY_BONUS_CAP)
	if v <= 0.0 or run.pickups == null:
		return
	var gems := clampi(ceili(v / 10.0), 1, PAY_GEMS)
	for k in gems:
		run.pickups.drop_gem(at + Vector2.from_angle(TAU * k / gems) * 14.0, v / gems)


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
		if id == "grand_collector":
			_pay_back(entry, e.pos)
		killed.append(id)
		run.score += KILL_SCORE
		_banner(str(BOSSES[id]["name"]), "ARCADE_H_BOSS_DOWN", "gold")
		run.stat("boss_killed_" + id)
		boss_changed.emit(id, false)
		return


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


func contact(body: Vector2, radius: float) -> String:
	for entry in active:
		for e in entry["brains"]:
			if e.dead or ELITES.scale_of(e) == 1.0 or not e.aimable():
				continue
			if e.has_method("touches") and bool(e.touches(body, radius)):
				return e.id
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
