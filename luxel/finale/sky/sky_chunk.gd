extends LxEnemyBrain
## A chunk of Bell Isle the Keeper hurls in the sky fight (sky_moves_air.gd). It flies the dotted line he showed; a
## hit on Wick costs a heart. Any shot that touches it shatters it: the shrapnel flies back into the Keeper (a real
## hit and a flinch). Not an enemy anyone counts: no shards, no token, no boss bar.

const SPEED_FADE: float = 1.4
const R: float = 9.0
const SHRAP: float = 0.035 # of the sky stretch's HP

var keeper: LxSkyKeeper = null
var vel: Vector2 = Vector2.ZERO
var z: float = 10.0
var aim: Vector2 = Vector2.ZERO
var lead := 0.0
var minimum := 0.0
var age: float = 0.0
var spin: float = 0.0
var shatter_t: float = -1.0
var shards: Array[Dictionary] = []
var hit_wick: bool = false
var seed_i: int = 0


func _init() -> void:
	kind = "sky_chunk"; max_hp = 0.5; hp = 0.5; body_radius = R; shard_drop = 0; attack_damage = 1.0
	leash_radius = 9999.0; notice_radius = 0.0
	set_meta(&"no_hit_react", true); set_meta(&"no_damage_state", true)


func is_flying() -> bool: return true


func tick(dt: float) -> void:
	age += dt
	if shatter_t >= 0.0:
		_tick_shatter(dt)
		queue_redraw()
		return
	if LxFairness.frozen(self):
		queue_redraw()
		return
	pos += vel * dt
	z = minf(z, 6.0 + maxf(0.0, (aim - pos).dot(vel.normalized()) - 15.0) * 0.5)
	set_meta(LxHurtShape.EXTRA, [Rect2(-R, -R - z, R * 2.0, R * 2.0)])
	spin += dt * 7.0
	position = pos.round()
	var w: LxWick = Lx.player as LxWick if Lx.player is LxWick else null
	if w != null and not hit_wick and not w.dead and z <= 12.0 and pos.distance_to(w.global_position) <= R + LxSkyHazards.WICK_R:
		hit_wick = true
		if keeper != null and is_instance_valid(keeper):
			keeper.deal(1.0, pos - vel.normalized() * 6.0, "hurl", lead, minimum) # its line was drawn through the tell
		_burst(false)
		return
	if keeper != null and is_instance_valid(keeper) and not keeper.arena.grow(30.0).has_point(pos):
		queue_free()
		return
	if age > 4.0:
		queue_free()
		return
	queue_redraw()


func take_hit(hit: LxHit) -> int:
	if shatter_t >= 0.0 or state == State.DEAD:
		return HitResult.GLANCED
	_emit_enemy_hit(hit, HitResult.KILLED)
	_burst(true)
	return HitResult.KILLED


func _burst(back: bool) -> void:
	shatter_t = 0.0
	state = State.DEAD
	hp = 0.0
	var tgt: Vector2 = keeper.pos + Vector2(0.0, -30.0 - keeper.lift) if (keeper != null and is_instance_valid(keeper)) else pos
	for i: int in 7:
		var dir: Vector2 = (tgt - pos).normalized().rotated(randf_range(-0.35, 0.35)) if back else Vector2.from_angle(randf() * TAU)
		shards.append({"p": pos + Vector2(0.0, -z), "v": dir * randf_range(220.0, 300.0) if back else dir * randf_range(40.0, 90.0), "back": back})
	if Lx.events != null:
		Lx.events.sfx_requested.emit("stone_break", pos, true)
		Lx.events.shake_requested.emit(0.04)
	if back and keeper != null and is_instance_valid(keeper):
		keeper.shatters += 1


func _tick_shatter(dt: float) -> void:
	shatter_t += dt
	var arrived: bool = false
	for s: Dictionary in shards:
		if bool(s["back"]) and is_instance_valid(keeper):
			var target := keeper.pos - Vector2(0, 30 + keeper.lift)
			s.p = (s.p as Vector2).move_toward(target, 390.0 * dt) + (s.v as Vector2) * dt * maxf(0.0, 0.55 - shatter_t * 2.5)
		else:
			s.p = (s.p as Vector2) + (s.v as Vector2) * dt
		if bool(s["back"]) and keeper != null and is_instance_valid(keeper) and (s["p"] as Vector2).distance_to(keeper.pos + Vector2(0.0, -30.0 - keeper.lift)) < 14.0:
			arrived = true
	if arrived and not has_meta(&"paid"):
		set_meta(&"paid", true)
		keeper.hurt(keeper.stage_hp * SHRAP, pos)
		if keeper.beaten:
			return
		keeper.flash_t = 0.034
		if keeper.state == State.POSITION or keeper.state == State.WAIT_TOKEN:
			keeper.flinch(0.7, 1.2) # rationed: a held stream can't keep him reeling
		if Lx.player is LxWick:
			(Lx.player as LxWick).spawn_sparks(keeper.pos + Vector2(0.0, -30.0 - keeper.lift), Vector2.UP, 10, LxPalette.color("apricot"), 30.0, 100.0, 0.35)
	if shatter_t > 0.9 or (has_meta(&"paid") and shatter_t > 0.35):
		queue_free()


func _draw() -> void:
	var o: Vector2 = Vector2.ZERO
	var night: Color = LxPalette.color("night")
	if shatter_t >= 0.0:
		for s: Dictionary in shards:
			var p: Vector2 = ((s["p"] as Vector2) - position).round()
			draw_rect(Rect2(p - Vector2.ONE, Vector2(3.0, 2.0)), LxPalette.color("stone"))
			draw_rect(Rect2(p - Vector2.ONE, Vector2(1.0, 1.0)), LxPalette.color("apricot" if bool(s["back"]) else "dusk"))
		return
	# its shadow on the cloud sea, then the chunk: turf on top, rock and a root beneath, turning as it flies
	draw_rect(Rect2(o + Vector2(-6.0, -1.0), Vector2(12.0, 2.0)), Color(night, 0.6))
	var top: Vector2 = (o + Vector2(0.0, -z)).round()
	var a: float = spin
	var pts := PackedVector2Array()
	for i: int in 7:
		var rr: float = R * (0.78 + 0.22 * sin(float(i) * 2.3 + float(seed_i)))
		pts.append((top + Vector2(cos(a + TAU * float(i) / 7.0) * rr, sin(a + TAU * float(i) / 7.0) * rr * 0.8)).round())
	LxSkyDraw.polygon(self, pts, LxPalette.color("dusk"))
	LxSkyDraw.outline(self, pts, LxPalette.color("void"))
	draw_rect(Rect2(top + Vector2(-4.0, -5.0), Vector2(8.0, 3.0)), LxPalette.color("jade"))
	draw_rect(Rect2(top + Vector2(-2.0, -2.0), Vector2(4.0, 2.0)), LxPalette.color("stone"))
	draw_rect(Rect2(top + Vector2(1.0, 4.0), Vector2(2.0, 4.0)), LxPalette.color("plum"))
