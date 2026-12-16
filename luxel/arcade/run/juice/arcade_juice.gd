extends RefCounted
## What makes the night feel good without changing its rules (JUICE, ARCADE_VS_SPEC.md 5.3-5.4, 5.7): damage
## numbers (damage_numbers.gd, the META option damage_numbers), bursts (bursts.gd: the level-up ring, an evolution's
## column, a chest's sparks), the shake requests (events.shake: clamped to SHAKE_MAX, dropped with reduced flashes or
## shake off), and the sounds of the events no single stream owns: hits and swarm deaths (their density thinned by
## arcade_fx.gd's gaps, limit and crowd duck), an elite's and a boss's arrival, a boss's fall, a chest dropping, an
## evolution. Listens to run.events; draws on one ABOVE layer.

const NUMBERS := preload("res://luxel/arcade/run/juice/damage_numbers.gd")
const BURSTS := preload("res://luxel/arcade/run/juice/bursts.gd")
const VIEW := preload("res://luxel/arcade/run/arcade_view.gd")
const SHAKE_MAX := 0.35
const BOSS_SHAKE := 0.2
const LEVEL_RING := 26.0
## An elite's arrival plays its kind's own call (its own sounds).
const ELITE_CALL := {"owl": "owl_hoot", "toad": "toad_croak", "sporecap": "sporecap_swell", "gloam": "gloam_open",
		"magpie": "magpie_chatter", "snuffer": "snuffer_spawn"}
## Swarm deaths: the code-drawn kinds pop, the Snuffer-clip ones (snuff, husk) clatter.
const DEATH_SOUND := {"snuff": "snuffer_pop", "husk": "snuffer_clatter", "snuffer": "snuffer_pop"}

var run ## arcade_run.gd, duck-typed
var numbers: NUMBERS
var bursts: BURSTS
var shakes := 0 ## shake requests honoured this night
var _layer: Node2D


func setup(r) -> void:
	run = r
	numbers = NUMBERS.new()
	bursts = BURSTS.new()
	var ev = run.events
	ev.foe_hit.connect(_on_hit)
	ev.foe_killed.connect(_on_killed)
	ev.level_up.connect(_on_level_up)
	ev.evolved.connect(_on_evolved)
	ev.shake.connect(_on_shake)
	ev.elite_spawned.connect(_on_elite)
	ev.chest_dropped.connect(_on_chest_dropped)
	ev.pickup.connect(_on_pickup)
	if run.view != null:
		_layer = run.view.add_layer(VIEW.Slot.ABOVE, _paint)


func reset() -> void:
	numbers.reset()
	bursts.reset()
	shakes = 0
	numbers.on = bool(run.loadout.get("damage_numbers", true))


## World seconds (numbers and bursts age only while the world runs).
func step(dt: float) -> void:
	numbers.step(dt)
	bursts.step(dt)


## This stream's keys for run.summary().
func summary() -> Dictionary:
	return {"numbers_shown": numbers.shown}


func _on_hit(pos: Vector2, dmg: int, killed: bool, weapon: String) -> void:
	numbers.add(pos, dmg, killed, weapon)
	if not killed:
		run.fx.play("hit", 0.08)


func _on_killed(info: Dictionary) -> void:
	var at: Vector2 = info.get("pos", run.player_pos)
	if bool(info.get("boss", false)):
		run.fx.play("seal_break", 0.0)
		bursts.sparks(at, "gold")
		bursts.ring(at, 40.0, 0.6, "gold")
		_on_shake(0.3)
		return
	if bool(info.get("elite", false)):
		bursts.sparks(at, "apricot")
	if bool(info.get("swarm", false)):
		var id := str(info.get("id", ""))
		run.fx.play(str(DEATH_SOUND.get(id, "spore_pop")), 0.12, 1.0 + randf_range(-0.05, 0.08))
		run.fx.play("kill", 0.06, 1.0, -8.0)


func _on_level_up(_level: int) -> void:
	bursts.ring(run.player.body_centre(), LEVEL_RING, 0.4, "cream", true)
	bursts.sparks(run.lantern(), "gold")


func _on_evolved(_weapon_id: String, _into: String) -> void:
	bursts.column(run.player.body_centre())
	run.fx.play("hub_medal_gold", 0.0)
	run.fx.play("toll", 0.0, 0.667)


func _on_shake(secs: float) -> void:
	if LxHudFx.flash_reduced() or not LxHudFx.shake_enabled():
		return
	shakes += 1
	run.view.shake = maxf(float(run.view.shake), minf(secs, SHAKE_MAX))


func _on_elite(info: Dictionary) -> void:
	if bool(info.get("boss", false)):
		run.fx.play("formation", 0.0)
		_on_shake(BOSS_SHAKE)
		return
	var call := str(ELITE_CALL.get(str(info.get("id", "")), ""))
	if call != "":
		run.fx.play(call, 0.0)


func _on_chest_dropped(pos: Vector2, tier: int) -> void:
	bursts.sparks(pos, "gold" if tier >= 1 else "apricot")
	bursts.ring(pos, 14.0, 0.5, "gold")
	run.fx.play("star_chime", 0.0, 1.5)


func _on_pickup(kind: String, _value: float, pos: Vector2) -> void:
	match kind:
		"heart":
			bursts.ring(pos, 10.0, 0.3, "rose")
		"vacuum":
			bursts.ring(run.player.body_centre(), 60.0, 0.5, "ice", true)
		"freeze":
			bursts.ring(pos, 30.0, 0.4, "ice")
		"chest":
			bursts.sparks(pos, "gold")


func _paint(layer: Node2D) -> void:
	if not run.started:
		return
	var rect: Rect2 = run.view_rect()
	bursts.draw(layer, run.player.body_centre(), rect.position.y)
	numbers.draw(layer, rect.grow(8.0))
