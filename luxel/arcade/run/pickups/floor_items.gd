extends RefCounted
## Everything else on the floor (JUICE, ARCADE_VS_SPEC.md 5.2): coins, coin bags, hearts, the MOON PULL (vacuum),
## the BELL BURST (bomb), the STILL NIGHT (freeze) and chests, as packed arrays. Coins and bags come in on the
## magnet like gems (a coin left in the grass is no fun); the rest are walked onto (TOUCH_R from Wick's body).
## Each kind has a floor cap and a lifetime (blinking its last BLINK s); chests and vacuums never expire. A pickup
## that falls where Wick can't stand (a flyer died over water) is moved to the nearest open ground. Collection is
## handed back to arcade_pickups.gd (collect), which applies it.

const ART := preload("res://luxel/arcade/run/pickups/pickup_art.gd")
const K := ART.Kind
const GEMS := preload("res://luxel/arcade/run/pickups/gems.gd")
const TOUCH_R := 14.0
const LIFE := 60.0
const BLINK := 5.0
const FLY_START := 60.0
const FLY_ACCEL := 900.0
const FLY_MAX := 300.0
## Floor caps per kind (ARCADE_VS_SPEC.md 5.2); chests have none.
const CAPS := {K.COIN: 40, K.BAG: 10, K.HEART: 3, K.VACUUM: 1, K.BOMB: 2, K.FREEZE: 2}
const MAGNETIC := {K.COIN: true, K.BAG: true}
const UNTIMED := {K.VACUUM: true, K.CHEST: true}
const OPEN_TRIES := 24 ## spiral steps (4 px) looking for open ground

var run ## arcade_run.gd, duck-typed
var art: ART
var pos := PackedVector2Array()
var kind := PackedInt32Array()
var life := PackedFloat32Array() ## s left (untimed kinds: ignored)
var data := PackedInt32Array() ## a chest's tier
var fly := PackedFloat32Array() ## px/s while flying in; 0 = lying
var counts := {} ## kind -> on the floor now
var on_collect: Callable ## func(kind: int, data: int, at: Vector2)


func setup(r, a: ART, collect: Callable) -> void:
	run = r
	art = a
	on_collect = collect


func reset() -> void:
	pos.clear()
	kind.clear()
	life.clear()
	data.clear()
	fly.clear()
	counts.clear()


## A pickup of `k` at `at` (`d` = a chest's tier); false if its floor cap is full.
func add(k: int, at: Vector2, d := 0) -> bool:
	var n: int = int(counts.get(k, 0))
	if CAPS.has(k) and n >= int(CAPS[k]):
		return false
	if not MAGNETIC.has(k):
		at = _open_near(at)
	pos.append(at.round())
	kind.append(k)
	life.append(LIFE)
	data.append(d)
	fly.append(0.0)
	counts[k] = n + 1
	return true


func count(k: int) -> int:
	return int(counts.get(k, 0))


## World positions of every lying chest (the HUD's edge pips).
func chests(out: PackedVector2Array) -> void:
	out.clear()
	for i in pos.size():
		if kind[i] == K.CHEST:
			out.append(pos[i])


func step(dt: float) -> void:
	var body: Vector2 = run.player.body_centre()
	var target: Vector2 = run.lantern()
	var mag := GEMS.PICK_R * (float(run.build.stats.get("magnet", 1.0)) if run.build != null else 1.0)
	var mag2 := mag * mag
	var touch2 := TOUCH_R * TOUCH_R
	var i := 0
	while i < pos.size():
		var k := kind[i]
		if not UNTIMED.has(k):
			life[i] -= dt
			if life[i] <= 0.0:
				_remove(i)
				continue
		if MAGNETIC.has(k):
			if fly[i] <= 0.0 and body.distance_squared_to(pos[i]) <= mag2:
				fly[i] = FLY_START
			if fly[i] > 0.0:
				var v := minf(fly[i] + FLY_ACCEL * dt, FLY_MAX)
				fly[i] = v
				var d := target - pos[i]
				var dist := d.length()
				if dist <= 6.0 + v * dt:
					_take(i)
					continue
				pos[i] += d / dist * v * dt
		elif body.distance_squared_to(pos[i]) <= touch2:
			_take(i)
			continue
		i += 1


func _take(i: int) -> void:
	var k := kind[i]
	var d := data[i]
	var at := pos[i]
	_remove(i)
	on_collect.call(k, d, at)


func _remove(i: int) -> void:
	var k := kind[i]
	counts[k] = maxi(int(counts.get(k, 1)) - 1, 0)
	var last := pos.size() - 1
	if i != last:
		pos[i] = pos[last]
		kind[i] = kind[last]
		life[i] = life[last]
		data[i] = data[last]
		fly[i] = fly[last]
	pos.resize(last)
	kind.resize(last)
	life.resize(last)
	data.resize(last)
	fly.resize(last)


## The nearest point Wick can stand on, spiralling out from `at` (at itself if open, or if nothing is found).
func _open_near(at: Vector2) -> Vector2:
	if run.view == null or not run.view.blocked_fast(at):
		return at
	for s in OPEN_TRIES:
		var p := at + Vector2.from_angle(s * 2.4) * (4.0 + s * 4.0)
		if not run.view.blocked_fast(p):
			return p
	return at


## Floor items inside `rect` (GROUND layer for lying ones, ABOVE for coins flying in).
func draw(ci: CanvasItem, rect: Rect2, flying: bool) -> void:
	var t: float = run.anim_time
	for i in pos.size():
		if (fly[i] > 0.0) != flying:
			continue
		var p := pos[i]
		if not rect.has_point(p):
			continue
		var k := kind[i]
		if not UNTIMED.has(k) and life[i] < BLINK and fmod(t, 0.25) < 0.1:
			continue
		var f := int(t / 0.3 + float(i % 5) * 0.4) % 2
		if k == K.CHEST:
			_draw_chest(ci, p, t, data[i])
			continue
		if k != K.COIN and not flying:
			ci.draw_rect(Rect2((p + Vector2(-2, art.size(k).y * 0.5)).round(), Vector2(5, 1)), LxPalette.PAL["night"])
		art.draw(ci, k, f, p)


## A chest: a soft bob, a gleam every 1.2 s, a gold rim on elite (1) and boss (2) chests.
func _draw_chest(ci: CanvasItem, p: Vector2, t: float, tier: int) -> void:
	var bob := Vector2(0, -1) if fmod(t, 0.8) < 0.4 else Vector2.ZERO
	ci.draw_rect(Rect2((p + Vector2(-5, 4)).round(), Vector2(10, 1)), LxPalette.PAL["void"])
	if tier >= 1:
		var c: Color = LxPalette.PAL["gold" if tier >= 2 else "apricot"]
		ci.draw_rect(Rect2((p + bob - Vector2(6, 5)).round(), Vector2(12, 10)), c, false, 1.0)
	art.draw(ci, K.CHEST, 1 if fmod(t, 1.2) < 0.15 else 0, p + bob)
