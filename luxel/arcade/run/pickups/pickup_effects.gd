extends RefCounted
## What a floor item does when Wick takes it (JUICE, ARCADE_VS_SPEC.md 5.2), and the world-side look of the big
## three: the BELL BURST's ring (every swarm foe in view dies through horde.kill_in(), every brain in view takes
## BOMB_BRAIN, a shake), the STILL NIGHT (every foe holds FREEZE_SECS x duration: the swarm through
## horde.freeze_all(), the brains by holding their hit_stop; ice motes fall over the view) and the MOON PULL (every
## gem flies in). Coins and bags add gold (x greed), a heart mends one (a full Wick scores HEART_SCORE instead), a
## chest opens through build.open_chest() and the CHEST card (run.open_chest()).

const ART := preload("res://luxel/arcade/run/pickups/pickup_art.gd")
const K := ART.Kind
const BOMB_BRAIN := 200 ## x10 hp scale, every brain in view
const BOMB_PUSH := 160.0
const BOMB_SHAKE := 0.3
const BOMB_RING := 0.45 ## s the ring takes to reach the view's corners
const FREEZE_SECS := 6.0
const HEART_SCORE := 100
const SNOW := 22 ## ice motes drawn over the view while it holds

var run ## arcade_run.gd, duck-typed
var pickups ## arcade_pickups.gd
var freeze_left := 0.0 ## s the STILL NIGHT still holds
var bombed := 0 ## foes the BELL BURST killed this night
var _bomb_t := -1.0 # s since the last bomb (-1 = none showing)
var _bomb_at := Vector2.ZERO
var _coin_hi := false


func setup(r, p) -> void:
	run = r
	pickups = p


func reset() -> void:
	freeze_left = 0.0
	bombed = 0
	_bomb_t = -1.0


func step(dt: float) -> void:
	if _bomb_t >= 0.0:
		_bomb_t += dt
		if _bomb_t > BOMB_RING + 0.2:
			_bomb_t = -1.0
	if freeze_left > 0.0:
		freeze_left = maxf(freeze_left - dt, 0.0)
		for e in run.enemies:
			e.hit_stop = maxf(float(e.hit_stop), freeze_left)


## Wick took floor item `k` (`d` = a chest's tier) at `at`.
func apply(k: int, d: int, at: Vector2) -> void:
	match k:
		K.COIN:
			pickups.add_gold(_greed())
			run.fx.play("coin_hi" if _coin_hi else "coin", 0.02)
			_coin_hi = not _coin_hi
			run.events.pickup.emit("coin", 1.0, at)
		K.BAG:
			pickups.add_gold(5.0 * _greed(), at)
			run.fx.play("coin_bag", 0.03)
			run.events.pickup.emit("coin", 5.0, at)
		K.HEART:
			if run.player.hp < run.player.max_hp:
				run.player.heal(1)
			else:
				run.scoring.score += HEART_SCORE * int(run.multiplier())
				run.popped.emit("+%d" % (HEART_SCORE * int(run.multiplier())), at + Vector2(0, -8), "rose")
			run.fx.play("heart_pickup", 0.0)
			run.events.pickup.emit("heart", 1.0, at)
		K.VACUUM:
			pickups.gems.vacuum()
			run.fx.play("star_home", 0.0)
			run.popped.emit(LxStrings.text("ARCADE_J_VACUUM"), run.player_pos + Vector2(0, -20), "ice")
			run.events.pickup.emit("vacuum", 1.0, at)
		K.BOMB:
			bomb(at)
			run.events.pickup.emit("bomb", 1.0, at)
		K.FREEZE:
			freeze()
			run.events.pickup.emit("freeze", 1.0, at)
		K.CHEST:
			_open_chest(d, at)


## The BELL BURST from `at`: every swarm foe in view dies (horde.kill_in), every brain in view takes BOMB_BRAIN.
## Brains are walked directly (run.enemies), not through run.targets: their target uids need no round trip here.
func bomb(at: Vector2) -> void:
	var rect: Rect2 = run.view_rect()
	if run.horde != null and run.horde.has_method("kill_in"):
		bombed += int(run.horde.kill_in(rect, "bomb"))
	var hit: Array = []
	for e in run.enemies:
		if not e.dead and e.aimable() and rect.has_point(e.pos):
			hit.append(e)
	for e in hit:
		var p: Vector2 = e.pos
		var killed: bool = int(e.hp) <= BOMB_BRAIN
		run.hurt_enemy(e, BOMB_BRAIN, (p - at).normalized() * BOMB_PUSH)
		run.events.foe_hit.emit(p, BOMB_BRAIN, killed, "bomb")
		if killed:
			bombed += 1
	_bomb_t = 0.0
	_bomb_at = at
	run.events.shake.emit(BOMB_SHAKE)
	run.fx.play("formation", 0.0)
	run.fx.play("toll", 0.0, 0.5)
	run.popped.emit(LxStrings.text("ARCADE_J_BOMB"), run.player_pos + Vector2(0, -20), "gold")


## The STILL NIGHT: every foe holds for FREEZE_SECS x duration.
func freeze() -> void:
	var secs := FREEZE_SECS * (1.0 if run.build == null else float(run.build.stats.get("duration", 1.0)))
	freeze_left = maxf(freeze_left, secs)
	if run.horde != null and run.horde.has_method("freeze_all"):
		run.horde.freeze_all(secs)
	for e in run.enemies:
		e.hit_stop = maxf(float(e.hit_stop), secs)
	run.fx.play("gloam_hush", 0.0)
	run.fx.play("crystal_clank", 0.0, 0.75)
	run.popped.emit(LxStrings.text("ARCADE_J_FREEZE"), run.player_pos + Vector2(0, -20), "ice")


func _open_chest(tier: int, at: Vector2) -> void:
	var list: Array = []
	if run.build != null:
		list = run.build.open_chest(tier)
	if list.is_empty(): # no build to roll it (BUILDS credits its own chest gold): every chest holds gold (3.7)
		var m := float(run.run_time) / 60.0
		var g := roundi(6.0 * float(mini(tier, 2) + 1) * (1.0 + m / 5.0) * _greed())
		list.append({"id": "gold", "kind": "gold", "from": 0, "to": 0, "evolved_into": "", "gold": g})
		pickups.add_gold(float(g))
	pickups.chests += 1
	run.events.pickup.emit("chest", 1.0, at)
	run.open_chest(list)


func _greed() -> float:
	return 1.0 if run.build == null else float(run.build.stats.get("greed", 1.0))


## The bomb's ring and the freeze's snow, over the world (world coordinates).
func draw(ci: CanvasItem, rect: Rect2) -> void:
	if _bomb_t >= 0.0:
		var u := clampf(_bomb_t / BOMB_RING, 0.0, 1.0)
		var r := roundf(8.0 + u * rect.size.length() * 0.6)
		var col: Color = LxPalette.PAL["cream" if u < 0.6 else "gold"]
		ci.draw_arc(_bomb_at.round(), r, 0.0, TAU, 64, col, 2.0)
		ci.draw_arc(_bomb_at.round(), maxf(r - 6.0, 1.0), 0.0, TAU, 48, LxPalette.PAL["apricot"], 1.0)
		if _bomb_t < 0.06 and not LxHudFx.flash_reduced():
			var f: Color = LxPalette.PAL["cream"]
			f.a = 0.35
			ci.draw_rect(rect, f)
	if freeze_left > 0.0:
		var t: float = run.anim_time
		var ice: Color = LxPalette.PAL["ice"]
		for k in SNOW:
			var x := fposmod(float(k) * 53.7 + sin(t * 0.7 + k) * 6.0, rect.size.x)
			var y := fposmod(float(k) * 29.3 + t * (14.0 + float(k % 5) * 3.0), rect.size.y)
			ci.draw_rect(Rect2((rect.position + Vector2(x, y)).round(), Vector2.ONE), ice)
		if freeze_left > 1.0 or fmod(t, 0.2) < 0.1:
			var edge := rect.grow(-14.0)
			ci.draw_rect(Rect2(edge.position.round(), edge.size.round()), LxPalette.PAL["sky"], false, 1.0)
