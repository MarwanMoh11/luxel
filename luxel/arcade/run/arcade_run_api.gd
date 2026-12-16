extends Node2D
## One Arcade night's shared state and the small facade its parts call on `run`: the foes, the director, the weapons
## and the pickups all read the vars below and ask these methods, never each other's internals. arcade_run.gd adds
## the night's flow on top.

var island: Node2D ## the arena
var fx: Node ## arcade_fx.gd: every sound
var shard_audio: Node ## gem_chimes.gd
var hud: Node2D ## arcade_hud.gd

var run_time := 0.0
var frozen := true ## the world doesn't step (paused, a card is up, no night)
var paused := false
var started := false
var anim_time := 0.0 ## runs in every step, frozen or not
var enemy_tempo := 1.0
var bot = null ## the check bot, or null
var immortal := false
var autopilot := false
var stats := {} ## counters for the checks and the results
var loadout := {} ## META's loadout for this night

var enemies: Array = [] ## the same Array object as enemies_host.list
var remnants: Array = []
var hazards: Array = []
var player_pos := Vector2.ZERO ## Wick's body centre
var player_vel := Vector2.ZERO
var bullets: Array = [] ## the weapons' flying shots

# The night's parts (duck-typed: they and the check doubles call each other by name).
var wick ## arcade_wick.gd
var player ## arcade_player.gd
var enemies_host ## foes/foe_host.gd
var director ## arcade_director.gd
var prog ## arcade_progression.gd
var view ## arcade_view.gd
var light ## arcade_light.gd
var shard_fx ## gem_fx.gd
var lamps ## world/arena_lamps.gd
var events ## arcade_events.gd
var scoring ## arcade_score.gd
var horde
var targets
var build
var picker
var pickups
var juice

var level: int: get = _current_level
var score: int: get = _score_now, set = _score_to
var combo: int: get = _combo_now
var combo_t: float: get = _combo_left
var best_combo: int: get = _combo_best


# ---- where Wick is ------------------------------------------------------------------------------------------

## His feet, on whole pixels.
func wick_feet() -> Vector2:
	if player == null:
		return island.spawn
	return Vector2(roundf(player.feet.x), roundf(player.feet.y))


func wick_body() -> Vector2:
	return player.body_centre() if player != null else player_pos


## The lantern's glass in the world.
func lantern() -> Vector2:
	var glass: Vector2 = wick.emit() if wick != null else Vector2.ZERO
	return wick_feet() + glass


func view_rect() -> Rect2:
	return Rect2(view.origin(), LxView.size())


## Where a foe may walk in from, just off screen.
func entry_point() -> Vector2:
	return view.entry_point()


# ---- the ground -----------------------------------------------------------------------------------------------

func open(at: Vector2, layers := 1) -> bool:
	return view.open(at, layers)


## Shots stop only where the cell says shots stop (the island's rim doesn't).
func shot_open(at: Vector2) -> bool:
	return view.open(at, view.SHOT_LAYER, false)


## Where `foe` ends after trying to move by `motion`: fliers need only the island, walkers the walk grid (at the
## ground's speed); the whole move, else along x, else along y, else nowhere.
func walk(foe, motion: Vector2, flying := false) -> Vector2:
	var from: Vector2 = foe.pos
	var layers: int = 0 if flying else view.WALK_LAYER
	var move: Vector2 = motion if flying else motion * float(view.ground_speed(from))
	for tryout: Vector2 in [move, Vector2(move.x, 0.0), Vector2(0.0, move.y)]:
		if tryout != Vector2.ZERO and view.open(from + tryout, layers):
			return from + tryout
	return from


# ---- the foes -------------------------------------------------------------------------------------------------

func separation(foe) -> Vector2:
	var push: Vector2 = enemies_host.separation(foe)
	return push


func enemy_sound(sound_id: String) -> void:
	enemies_host.sound(sound_id, anim_time)


## A light-thief of `kind` near `near` (null when the host is full). A Collector arriving off screen is flagged.
func spawn(kind: String, near: Vector2, nth := 0, of := 1) -> RefCounted:
	var foe = enemies_host.spawn(kind, near, nth, of)
	if foe != null and kind == "collector" and hud != null and not view_rect().has_point(foe.pos):
		hud.warn(foe.pos, "magpie")
	return foe


func alive(kind: String) -> int:
	var n: int = enemies_host.alive(kind)
	return n


func stat(counter: String, by := 1) -> void:
	stats[counter] = by + int(stats.get(counter, 0))


func hurt_enemy(foe, amount: int, shove: Vector2, origin := Vector2.INF) -> void:
	enemies_host.hurt_enemy(foe, amount, shove, origin)


# ---- forwards --------------------------------------------------------------------------------------------------

func _current_level() -> int:
	return int(prog.level) if prog != null else 1


func _score_now() -> int:
	return int(scoring.score) if scoring != null else 0


func _score_to(v: int) -> void:
	if scoring != null:
		scoring.score = v


func _combo_now() -> int:
	return int(scoring.combo) if scoring != null else 0


func _combo_left() -> float:
	return float(scoring.combo_t) if scoring != null else 0.0


func _combo_best() -> int:
	return int(scoring.best_combo) if scoring != null else 0
