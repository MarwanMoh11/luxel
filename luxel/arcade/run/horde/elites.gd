extends RefCounted
## Specials, elites and chest-carrying Collectors (Bell Isle light-thieves): spawned through run.spawn().
## Every foe carries metas read by on_kill: `lx_xp` (kind gem), plus for elites `lx_elite`, `lx_boss`, `lx_scale`,
## `lx_chest`, `lx_chest_tier`, `lx_max_hp`. Elites get ELITE_HP x hp, a gold feet ring with apricot pulse and a
## 3x2 gold crown pip; killing one drops a chest and an ELITE_XP gem. Leaving alive drops nothing.

const XP := {"watcher": 3.0, "pincushion": 6.0, "snuffer": 3.0, "grate_hound": 5.0, "collector": 0.0}
const ELITE_SFX := {
	"watcher": "owl_hoot",
	"pincushion": "toad_croak",
	"snuffer": "snuffer_spawn",
	"grate_hound": "gloam_open",
	"collector": "magpie_chatter",
}
const ELITE_XP := 25.0
const ELITE_HP := 5.0
const ELITE_HP_MIN := 0.4
const RING := Vector2(9.0, 3.0)
const PULSE := 1.6
const CHEST_TIER := 1
const BOSS_CHEST_TIER := 2

var horde ## arcade_horde.gd
var run
var list: Array = [] ## live elites and bosses, oldest first
var killed := 0
var warm_ms := 0.0
var _ground: Node2D
var _above: Node2D
var _t := 0.0


func setup(h) -> void:
	horde = h
	run = h.run
	_ground = run.view.add_layer(run.view.Slot.GROUND, _paint_ground)
	_above = run.view.add_layer(run.view.Slot.ABOVE, _paint_above)
	warm()


## Preloads the light-thief December sheets once at launch so first spawns never hitch a step.
func warm() -> void:
	var t0 := Time.get_ticks_usec()
	if run.enemies_host != null and run.enemies_host.has_method("warm"):
		run.enemies_host.warm()
	warm_ms = (Time.get_ticks_usec() - t0) / 1000.0


func reset() -> void:
	clear()
	killed = 0


func clear() -> void:
	list.clear()


## A plain special of kind `id` at the clock's hp, its gem in `lx_xp`; null when spawn refused.
func special(id: String) -> RefCounted:
	var anchor: Vector2 = horde.spawns.edge_point(true)
	if anchor == Vector2.INF:
		anchor = run.entry_point()
	var e: RefCounted = run.spawn(id, anchor)
	if e != null:
		e.set_meta("lx_xp", float(XP.get(id, 1.0)))
	return e


## An elite of kind `id`: tougher, ringed and crowned; its death drops a chest.
func elite(id: String, chest := true) -> RefCounted:
	var e: RefCounted = special(id)
	if e == null:
		return null
	var m: float = run.director.time() / 60.0
	e.hp = ceili(float(e.hp) * (ELITE_HP + ELITE_HP_MIN * m))
	mark(e, false, chest)
	return e


## Marks foe `e` elite (or boss): sets metas, adds to list, emits elite_spawned, plays arrival call.
func mark(e: RefCounted, boss: bool, chest := true, name := "") -> void:
	e.set_meta("lx_elite", true)
	e.set_meta("lx_boss", boss)
	e.set_meta("lx_chest", chest)
	e.set_meta("lx_xp", float(XP.get(e.id, 1.0)))
	e.set_meta("lx_max_hp", int(e.hp))
	if "max_hp" in e:
		e.max_hp = int(e.hp)
	list.append(e)
	if not boss and run.fx != null:
		var sfx := str(ELITE_SFX.get(e.id, ""))
		if sfx != "" and run.fx.has_sound(sfx):
			run.fx.play(sfx, 0.0)
	if run.events != null:
		run.events.elite_spawned.emit({"id": e.id, "pos": e.pos, "boss": boss, "name": name})
	run.stat("elites_spawned")


## Watches the list: a dead elite drops its chest and bonus gem; one that leaves alive drops nothing.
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
				if e.get_meta("lx_chest", true):
					run.pickups.drop_chest(e.pos, int(e.get_meta("lx_chest_tier", BOSS_CHEST_TIER if boss else CHEST_TIER)))
				run.pickups.drop_gem(e.pos + Vector2(6.0, 2.0), ELITE_XP)
			if boss:
				horde.bosses_mod.on_boss_dead(e)
		elif e.gone or not e.listed:
			list.remove_at(j)
			run.stat("elites_left")


static func scale_of(e) -> float:
	return float(e.get_meta("lx_scale", 1.0))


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


static func _ellipse(ci: CanvasItem, at: Vector2, r: Vector2, c: Color, a := 1.0) -> void:
	c.a = a
	var steps := clampi(int((r.x + r.y) * 1.6), 12, 48)
	var last := Vector2.INF
	for k in steps:
		var p := (at + Vector2(cos(TAU * k / steps) * r.x, sin(TAU * k / steps) * r.y)).round()
		if p != last:
			ci.draw_rect(Rect2(p, Vector2.ONE), c)
			last = p
