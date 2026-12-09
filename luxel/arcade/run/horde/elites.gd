extends RefCounted
## Specials, elites and the magpie chest carrier (ARCADE_VS_SPEC.md 2.6-2.7): the jam's brains spawned by the
## director through run.spawn(). Every brain HORDE spawns carries metas for the run's kill info (INTEGRATE reads them
## in on_kill): `lx_xp` (its kind's gem), and for elites `lx_elite` (+ `lx_boss`, `lx_scale` for minute bosses,
## `lx_chest_tier` when not the default). An elite has ELITE_HP x its hp, a gold ring under its feet with a slow
## apricot pulse and a 3x2 gold crown pip over its head; its death (seen here as `e.dead`) drops a chest (tier 1,
## bosses tier 2, the Magpie King 3) through run.pickups.drop_chest and an ELITE_XP gem (pickups.drop_gem, once the
## jam's shards are off). A brain that leaves the field alive (the magpie flying off) drops nothing.
## Owned by HORDE.

const XP := {"owl": 3.0, "toad": 6.0, "sporecap": 4.0, "gloam": 2.0, "magpie": 0.0, "snuffer": 1.0}
const ELITE_XP := 25.0 ## the elite's gem, on top of its kind's
const ELITE_HP := 5.0 ## x the brain's hp at the clock ... (INTEGRATE: was 8 + 0.5 a minute; few elites ever fell)
const ELITE_HP_MIN := 0.4 ## ... + this per minute
const RING := Vector2(9.0, 3.0) ## the elite ring's half-width, half-height under the feet (x the body scale)
const PULSE := 1.6 ## s per apricot pulse
const CHEST_TIER := 1
const BOSS_CHEST_TIER := 2
const WARM: Array[String] = ["owl", "toad", "sporecap", "gloam", "magpie", "snuffer"]

var horde ## arcade_horde.gd
var run
var list: Array = [] ## live elites and bosses (brains), oldest first
var killed := 0 ## elites killed this night (bosses included)
var warm_ms := 0.0 ## what warm() took at setup
var _ground: Node2D
var _above: Node2D
var _t := 0.0


func setup(h) -> void:
	horde = h
	run = h.run
	_ground = run.view.add_layer(run.view.Slot.GROUND, _paint_ground)
	_above = run.view.add_layer(run.view.Slot.ABOVE, _paint_above)
	warm()


## Loads every clip of the brains the director sends (enemy_kit builds a clip, loading its sheets, on first use), so a
## kind's first spawn in a night doesn't stall a step (6-20 ms each, measured). Once per arcade launch.
func warm() -> void:
	var t0 := Time.get_ticks_usec()
	for id: String in WARM:
		var kit = run.enemies_host.kit(id)
		for anim: String in kit.data["animations"]:
			for dir: String in kit.dirs(anim):
				for look: String in kit.looks:
					kit.clip(anim, dir, look)
	warm_ms = (Time.get_ticks_usec() - t0) / 1000.0


func reset() -> void:
	clear()
	killed = 0


func clear() -> void:
	list.clear()


## A plain special of kind `id` (a jam brain at the clock's hp, its gem in `lx_xp`); null when the run said no.
func special(id: String) -> RefCounted:
	var anchor: Vector2 = horde.spawns.edge_point(true)
	if anchor == Vector2.INF:
		anchor = run.edge_point()
	var e: RefCounted = run.spawn(id, anchor)
	if e != null:
		e.set_meta("lx_xp", float(XP.get(id, 1.0)))
	return e


## An elite of kind `id`: a special marked, tougher, ringed and crowned; its death drops a chest.
func elite(id: String, chest := true) -> RefCounted:
	var e: RefCounted = special(id)
	if e == null:
		return null
	var m: float = run.director.time() / 60.0
	e.hp = ceili(float(e.hp) * (ELITE_HP + ELITE_HP_MIN * m))
	mark(e, false, chest)
	return e


## Marks brain `e` elite (and boss): its metas, the list, the event.
func mark(e: RefCounted, boss: bool, chest := true, name := "") -> void:
	e.set_meta("lx_elite", true)
	e.set_meta("lx_boss", boss)
	e.set_meta("lx_chest", chest)
	e.set_meta("lx_xp", float(XP.get(e.id, 1.0))) # its kind's gem (on_kill); the ELITE_XP gem drops on its death here
	e.set_meta("lx_max_hp", int(e.hp))
	list.append(e)
	if run.events != null:
		run.events.elite_spawned.emit({"id": e.id, "pos": e.pos, "boss": boss, "name": name})
	run.stat("elites_spawned")


## Watches the list: a dead elite drops its chest, a gone one (left alive) drops nothing.
func step(dt: float) -> void:
	_t += dt
	for j in range(list.size() - 1, -1, -1):
		var e = list[j]
		if e.dead:
			list.remove_at(j)
			killed += 1
			run.stat("elites_killed")
			var boss: bool = e.get_meta("lx_boss", false)
			if run.pickups != null:
				if e.get_meta("lx_chest", true): # PICKUPS emits chest_dropped
					run.pickups.drop_chest(e.pos, int(e.get_meta("lx_chest_tier", BOSS_CHEST_TIER if boss else CHEST_TIER)))
				run.pickups.drop_gem(e.pos + Vector2(6.0, 2.0), ELITE_XP) # its kind's gem comes through on_kill (lx_xp)
			if boss:
				horde.bosses_mod.on_boss_dead(e)
		elif e.gone or not e.listed:
			list.remove_at(j)
			run.stat("elites_left")


## The scale a brain is drawn at (x2 walker bosses).
static func scale_of(e) -> float:
	return float(e.get_meta("lx_scale", 1.0))


## The hit centre of a (maybe scaled) brain: its x1 centre's offset from the feet, scaled about the feet.
static func centre_of(e) -> Vector2:
	var s := scale_of(e)
	var c: Vector2 = e.centre()
	return c if s == 1.0 else e.pos + (c - e.pos) * s


# ---- Drawing ------------------------------------------------------------------------------------------------------

func _paint_ground(ci: Node2D) -> void:
	if list.is_empty():
		return
	var gold: Color = LxPalette.PAL["gold"]
	var apricot: Color = LxPalette.PAL["apricot"]
	var rect: Rect2 = run.view_rect().grow(24.0)
	var pulse := fmod(_t, PULSE) / PULSE
	for e in list:
		if e.dead or not rect.has_point(e.pos) or e.flyer():
			continue
		var s := scale_of(e)
		var feet: Vector2 = (e.pos as Vector2).round()
		_ellipse(ci, feet, RING * s, gold)
		_ellipse(ci, feet, (RING + Vector2(4.0, 1.5) * pulse * 2.0) * s, apricot if pulse < 0.7 else gold, 0.5)


## The crown pip over every elite's head (and the flyers' ring, drawn here since their bodies are above the props).
func _paint_above(ci: Node2D) -> void:
	if list.is_empty():
		return
	var gold: Color = LxPalette.PAL["gold"]
	var apricot: Color = LxPalette.PAL["apricot"]
	var rect: Rect2 = run.view_rect().grow(24.0)
	for e in list:
		if e.dead or not rect.has_point(e.pos):
			continue
		var s := scale_of(e)
		var c := centre_of(e)
		var top := (c - Vector2(0.0, float(e.reach()) * s + 5.0)).round()
		ci.draw_rect(Rect2(top + Vector2(-1, 0), Vector2(3, 1)), gold)
		ci.draw_rect(Rect2(top + Vector2(-1, -1), Vector2(1, 1)), gold)
		ci.draw_rect(Rect2(top + Vector2(1, -1), Vector2(1, 1)), gold)
		ci.draw_rect(Rect2(top + Vector2(0, -1), Vector2(1, 1)), apricot)
		if e.flyer():
			_ellipse(ci, c.round(), Vector2(8.0, 8.0) * s, gold, 0.8)


## A 1 px pixel ellipse outline (`a` = alpha); integer points only.
static func _ellipse(ci: CanvasItem, at: Vector2, r: Vector2, c: Color, a := 1.0) -> void:
	c.a = a
	var steps := clampi(int((r.x + r.y) * 1.6), 12, 48)
	var last := Vector2.INF
	for k in steps:
		var p := (at + Vector2(cos(TAU * k / steps) * r.x, sin(TAU * k / steps) * r.y)).round()
		if p != last:
			ci.draw_rect(Rect2(p, Vector2.ONE), c)
			last = p
