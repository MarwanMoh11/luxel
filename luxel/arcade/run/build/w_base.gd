extends RefCounted
## One weapon in Wick's build (BUILDS, ARCADE_VS_SPEC.md 3.2): its level (1-8), whether it evolved, and the helpers
## every weapon file (w_*.gd) shares: the stat-scaled numbers, the one hit call (run.targets, never run.enemies or
## the swarm's arrays) and a projectile mover for the weapons whose shots fly (bolt, prism, needle). Shots a brain
## may read go in run.bullets; their look and trail come from the jam's light sheets through run.light.
## Damage is x10 scale (a fresh mite has 8 hp, the base bolt deals 10).

const TARGETS := preload("res://luxel/arcade/run/horde/arcade_targets.gd")
const MAX_LEVEL := 8
const BLOCK_BACK := 8.0 # px behind a shot where its hit comes from (the toad's parasol test)

var build ## arcade_build.gd
var run ## arcade_run.gd
var id := ""
var level := 1
var evolved := false
var dealt := 0 ## damage this weapon dealt this night
var kills := 0
var fired := 0 ## shots this weapon fired this night (projectile weapons)
var walled := 0 ## shots stopped by cover
var expired := 0 ## shots that flew their life out
var _found := PackedInt64Array() # scratch for in_circle / in_segment


## A shot in flight with the fields the jam's light (draw_shots, track) and the brains read: pos, vel, look...
class Proj extends RefCounted:
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var life := 0.8
	var left := 0 ## pierce left; -1 = pierces everything
	var dmg := 10
	var hit := {} ## uid -> true: foes this shot already hit
	var look := "ember"
	var key := "gold"
	var start := 0
	var age := 0.0
	var origin := Vector2.ZERO
	var trail_at := 6.0
	var moon_at := 1.0e9 # no moon glints behind arcade shots (MOON TRAIL is its own weapon)
	var moon_k := 0
	var bounces := 0 ## RAINBOW: bounces left off cover and the rim
	var push := 60.0
	var radius := 2.0


func setup(b, weapon_id: String) -> void:
	build = b
	run = b.run
	id = weapon_id
	_init_weapon()


## Per weapon: its state for a fresh slot (level 1).
func _init_weapon() -> void:
	pass


## The night ends or the slot clears: drop anything in flight.
func clear() -> void:
	pass


## World seconds.
func step(_dt: float) -> void:
	pass


## Painters (world coordinates): under the actors / over shots.
func draw_ground(_ci: CanvasItem) -> void:
	pass


func draw_above(_ci: CanvasItem) -> void:
	pass


## The card's lines for reaching level `to` (2-8): up to two short strings.
func up_lines(_to: int) -> Array[String]:
	return []


## The weapon just evolved (its pair passive and level 8 were there, a chest opened).
func on_evolve() -> void:
	pass


# ---- numbers -------------------------------------------------------------------------------------------------

## The level table's value now (a table holds 8 entries, L1..L8).
func lv(table: Array) -> Variant:
	return table[clampi(level, 1, table.size()) - 1]


func dmg(base: float) -> int:
	return maxi(1, roundi(base * float(build.stats["might"])))


func area() -> float:
	return float(build.stats["area"])


func cd(secs: float) -> float:
	return secs * maxf(float(build.stats["cooldown"]), 0.5)


func dur(secs: float) -> float:
	return secs * float(build.stats["duration"])


func amount() -> int:
	return int(build.stats["amount"])


func lantern() -> Vector2:
	return run.lantern()


func feet() -> Vector2:
	return run.wick_feet()


## Hurts target `uid` through the targets API and counts it. Returns a TARGETS.Result.
func hit(uid: int, d: int, push: Vector2, from := Vector2.INF) -> int:
	var r: int = run.targets.damage(uid, d, push, from, id)
	if r == TARGETS.Result.HIT or r == TARGETS.Result.KILLED:
		dealt += d
		if r == TARGETS.Result.KILLED:
			kills += 1
	elif r == TARGETS.Result.BLOCKED:
		_blocked(uid)
	return r


## A blow on `uid` was blocked (a toad's parasol facing the lantern). Per weapon (aimed ones look elsewhere).
func _blocked(_uid: int) -> void:
	pass


## Hurts every target within `r` of `p` once; `memo` (uid -> true) skips foes already hit by this blow.
## Pushes outward at `push` px/s. Returns how many it hit.
func hit_circle(p: Vector2, r: float, d: int, push: float, memo = null) -> int:
	var n: int = run.targets.in_circle(p, r, _found)
	var hits := 0
	for i in n:
		var uid := int(_found[i])
		if memo != null:
			if memo.has(uid):
				continue
			memo[uid] = true
		var c: Vector2 = run.targets.centre(uid)
		var away: Vector2 = (c - p).normalized() if c != Vector2.INF and c != p else Vector2.ZERO
		if hit(uid, d, away * push) != TARGETS.Result.NONE:
			hits += 1
	return hits


## Moves `shots`, hits through targets, stops on cover (unless `through_cover`: light flies over props, as the jam's
## bolts did), bounces off cover while Proj.bounces is left.
func move_shots(shots: Array, dt: float, through_cover := false) -> void:
	var ms := dt * 1000.0
	for i in range(shots.size() - 1, -1, -1):
		var b: Proj = shots[i]
		var next: Vector2 = b.pos + b.vel * dt
		if (b.bounces > 0 or not through_cover) and not run.shot_open(next):
			if b.bounces > 0:
				b.bounces -= 1
				var flip_x: Vector2 = Vector2(-b.vel.x, b.vel.y)
				b.vel = flip_x if run.shot_open(b.pos + flip_x * dt) else Vector2(b.vel.x, -b.vel.y)
				b.origin = b.pos
				b.trail_at = 0.0
				continue
			run.light.hit(b.pos, false)
			walled += 1
			_drop(shots, i)
			continue
		b.pos = next
		b.life -= dt
		run.light.track(b, ms)
		var uid: int = run.targets.first_hit(b.pos, b.radius, b.hit)
		if uid != 0:
			var heading: Vector2 = b.vel.normalized()
			var r := hit(uid, b.dmg, heading * b.push, b.pos - heading * BLOCK_BACK)
			b.hit[uid] = true
			if r == TARGETS.Result.BLOCKED:
				_drop(shots, i)
				continue
			run.light.hit(b.pos, b.left != 0)
			_struck(b)
			if b.left == 0:
				_drop(shots, i)
				continue
			if b.left > 0:
				b.left -= 1
		if b.life <= 0.0:
			expired += 1
			_expired(b)
			_drop(shots, i)


## A shot landed a hit (before it goes on or stops). Per weapon.
func _struck(_b: Proj) -> void:
	pass


## A shot's life ran out in the air. Per weapon (COMET bursts).
func _expired(_b: Proj) -> void:
	pass


func new_shot(from: Vector2, vel: Vector2, life: float, d: int, pierce: int) -> Proj:
	var b := Proj.new()
	b.pos = from
	b.origin = from
	b.vel = vel
	b.life = life
	b.dmg = d
	b.left = pierce
	fired += 1
	run.bullets.append(b)
	return b


func _drop(shots: Array, i: int) -> void:
	run.bullets.erase(shots[i])
	shots.remove_at(i)


func clear_shots(shots: Array) -> void:
	for b in shots:
		run.bullets.erase(b)
	shots.clear()


## A one-decimal number in the game's damage units (x10 scale -> 1.5).
static func units(v: float) -> String:
	var t := v / 10.0
	return str(int(t)) if is_equal_approx(t, roundf(t)) else "%.1f" % t


func line(sid: String, args := []) -> String:
	return LxStrings.fmt(sid, args) if not args.is_empty() else LxStrings.text(sid)


static func col(name: String) -> Color:
	return LxPalette.PAL[name]


## Draws frame `frame` of the jam light sheet `name` (art/cast/light) with its origin at `at`.
func sprite(ci: CanvasItem, name: String, row: int, frame: int, at: Vector2) -> void:
	var s = run.light.sheets[name]
	var size: Vector2 = s.size
	ci.draw_texture_rect_region(s.tex, Rect2(at.round() - s.origin, size), Rect2(frame * size.x, row * size.y, size.x, size.y))


## The frame of sheet `name` `t_ms` into it (looping sheets wrap).
func frame_at(name: String, t_ms: float) -> int:
	return run.light.sheets[name].frame(t_ms)
