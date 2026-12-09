extends Node2D
## The arcade run's shared state and the brain facade (scripts/cast/enemies/README.md; keep the names): what the
## jam's six enemies, director and lantern forms call on `game` / `run`. arcade_run.gd extends this
## and owns the simulation and the phases; the VS streams' modules hang off the vars at the bottom
## (docs/fullgame/arcade/ARCADE_VS_SPEC.md section 6). Split out of arcade_run.gd unchanged (2026-12-08).

const WICK := preload("res://scripts/cast/wick.gd")
const SHARD_FX := preload("res://scripts/cast/shard_fx.gd")
const LIGHT := preload("res://luxel/arcade/run/arcade_light.gd")
const ENEMIES := preload("res://scripts/game/run/enemies.gd")
const PLAYER := preload("res://luxel/arcade/run/arcade_player.gd")
const VIEW := preload("res://luxel/arcade/run/arcade_view.gd")
const PROGRESSION := preload("res://luxel/arcade/run/arcade_progression.gd")
const DIRECTOR := preload("res://luxel/arcade/run/arcade_director.gd")

var island: Island
var fx ## arcade_fx.gd
var shard_audio ## scripts/game/fx/shard_audio.gd
var hud ## arcade_hud.gd (warn pips)
var run_time := 0.0
var frozen := true
var paused := false
var started := false
var safe := false
var wick: WICK
var player: PLAYER
var enemies_host: ENEMIES
var director: DIRECTOR
var prog: PROGRESSION
var view: VIEW
var light: LIGHT
var shard_fx: SHARD_FX
var anim_time := 0.0
var enemy_tempo := 1.0
var gamer := false ## the jam's GAMER MODE: never in the arcade
var bot = null ## tests/luxel/arcade_check.gd's bot
var world_speed := 1.0
var enemies: Array = []
var remnants: Array = []
var hazards: Array = []
var player_pos := Vector2.ZERO
var player_vel := Vector2.ZERO
var bullets: Array = [] ## BUILDS' flying shots (Shot-like: pos, vel); the brains read them
var bullet_speed := 220.0
var level: int:
	get:
		return 1 if prog == null else prog.level
var immortal := false
var autopilot := false
var stats := {}

# ---- The VS streams' modules (ARCADE_VS_SPEC.md 6.2; each stream owns its files, the run only calls them) ----
var events ## arcade_events.gd: the bus every stream emits on and listens to
var scoring ## arcade_score.gd (JUICE): score, combo, multiplier
var horde ## horde/arcade_horde.gd (HORDE): the batched swarm
var targets ## horde/arcade_targets.gd (HORDE): one query over swarm and brains, what every weapon hits through
var build ## build/arcade_build.gd (BUILDS): weapons, passives, stats, evolutions
var picker ## build/arcade_picks.gd (BUILDS): the level-up offer, reroll / skip / banish
var pickups ## pickups/arcade_pickups.gd (JUICE): gems, coins, hearts, vacuum, bomb, freeze, chests on the floor
var juice ## juice/arcade_juice.gd (JUICE): damage numbers, death pops, shake requests, event sounds
var loadout := {} ## what META handed start_run (character, shop ranks); {} = the plain jam Wick


# ---- Brain facade (scripts/cast/enemies/README.md; keep the names) ----

func wick_feet() -> Vector2:
	return player.feet.round()


func wick_body() -> Vector2:
	return player_pos


func lantern() -> Vector2:
	return wick_feet() + wick.emit()


func glow_tier() -> int:
	return light.glow_tier()


func damage_tier() -> int:
	return light.damage_tier()


## No settings are ever sold in the arcade.
func lv(_id: String) -> int:
	return 0


func clock() -> float:
	return director.time()


func still() -> bool:
	return false


func tick() -> int:
	return int(anim_time * 12.0) % 24


func finale() -> bool:
	return false


func display_off() -> bool:
	return false


## Late overtime stops the magpies' stars, as the jam's closing did.
func closing() -> bool:
	return director.stage >= 2


func last_heart_guarded() -> bool:
	return false


func wick_visible() -> bool:
	return true


func shot_damage() -> int:
	return prog.damage()


func fire_scale() -> float:
	return 1.0


func view_rect() -> Rect2:
	return view.view_rect()


func edge_point() -> Vector2:
	return view.edge_point()


func open(p: Vector2, mask := 1) -> bool:
	return view.open(p, mask)


func shot_open(p: Vector2) -> bool:
	return view.open(p, 2, false)


func walk(e, step: Vector2, fly := false) -> Vector2:
	var mask := 0 if fly else 1
	if not fly:
		step *= view.ground_speed(e.pos)
	if view.open(e.pos + step, mask):
		return e.pos + step
	if view.open(e.pos + Vector2(step.x, 0), mask):
		return e.pos + Vector2(step.x, 0)
	if view.open(e.pos + Vector2(0, step.y), mask):
		return e.pos + Vector2(0, step.y)
	return e.pos


func separation(e) -> Vector2:
	return enemies_host.separation(e)


func light_pools() -> PackedVector3Array:
	return view.pools


func add_hazard(h: RefCounted) -> void:
	h.set("game", self)
	hazards.append(h)
	stat("hazards")


func enemy_sound(sfx: String) -> void:
	enemies_host.sound(sfx, anim_time)


## The magpie's star: one free level-up (a pick).
func free_level_up() -> void:
	if closing():
		return
	pickups.star(lantern())


func light_overlay(sheet: String, pos: Vector2) -> void:
	light.overlay(sheet, pos)


func spawn(id: String, anchor: Vector2, index := 0, count := 1) -> RefCounted:
	var e: RefCounted = enemies_host.spawn(id, anchor, index, count)
	if id == "magpie" and not view_rect().has_point(e.pos):
		hud.warn(e.pos, "magpie")
	return e


func alive(id: String) -> int:
	return enemies_host.alive(id)


func stat(key: String, n := 1) -> void:
	stats[key] = int(stats.get(key, 0)) + n


func hurt_enemy(e, dmg: int, push: Vector2, from := Vector2.INF) -> void:
	enemies_host.hurt_enemy(e, dmg, push, from)
