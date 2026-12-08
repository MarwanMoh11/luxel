class_name LxCcBelt
extends LxPhysConveyor
## The Coal-Chute Cellar (1:manor_r10b): a coal belt feeding the boiler's firebox at its downstream end.
## - Running, it carries Wick (the conveyor's own push) and the coal toward the fire. Wick carried into the firebox
##   loses a heart and is thrown back (`burn_cd` apart). Enemies won't step onto a running belt: one that tries is held at
##   the edge it came from.
## - Dusk throws its brake: a Dusk ring that reaches a running belt stops it, and it stays still (a blue rim) until the
##   next Dusk ring lets the brake go; then `creep_s` at a quarter speed with the rim flashing coral (the tell), then full
##   speed. `stop_s` > 0 makes the brake let go by itself after that long instead (unused in the cellar).
##   While it is still, anyone may walk on it.
## - When it starts again, every enemy standing on it is caught (feet in the coal: it can't attack or walk off) and is
##   carried into the firebox, where it burns. That is the room's aha (review: docs/fullgame/level_qa/manor_r10b_review.md).
## Props as conveyor (dir, size, speed), plus stop_s (0 = hold until rung again), creep_s, burn_cd.

const CATCH_ROOT_S: float = 0.2

var stop_s: float = 0.0
var creep_s: float = 0.6
var burn_cd: float = 0.9
var _stop_t: float = 0.0
var _creep_t: float = 0.0
var _burn_cd_t: float = 0.0
var _caught: Dictionary = {}       # instance id -> enemy
var _outside: Dictionary = {}      # instance id -> last position off the belt
var _coal_off: float = 0.0
var _burn_fx_t: float = 0.0
var burned: int = 0                # enemies this belt has fed to the fire (tests read it)
var rings: int = 0                 # Dusk rings heard (tests read it)


func _toy_setup() -> void:
	super._toy_setup()
	flip_on_signal = false
	stop_s = maxf(0.0, float(props.get("stop_s", 0.0)))
	creep_s = maxf(0.0, float(props.get("creep_s", 0.6)))
	burn_cd = maxf(0.2, float(props.get("burn_cd", 0.9)))
	_stop_t = 0.0
	_creep_t = 0.0
	_caught.clear()
	_outside.clear()
	burned = 0


func is_stopped() -> bool:
	return _stop_t > 0.0


func is_creeping() -> bool:
	return _stop_t <= 0.0 and _creep_t > 0.0


## Read only (Pip's room data, luxel/companion/pip_rooms/1_manor_r10b.json): a live, grounded enemy stands on the belt.
func has_rider() -> bool:
	if region == null or not region.has_method("get_enemies"):
		return false
	var r: Rect2 = _rect()
	for e_v: Variant in region.call("get_enemies") as Array:
		if e_v is LxEnemyBrain and is_instance_valid(e_v as Object):
			var e: LxEnemyBrain = e_v as LxEnemyBrain
			if e.is_alive() and not e.is_flying() and r.has_point(e.pos):
				return true
	return false


func effective_speed() -> float:
	if _stop_t > 0.0:
		return 0.0
	var s: float = super.effective_speed()
	return s * 0.25 if _creep_t > 0.0 else s


func on_ring(in_tone: String, _dir: Vector2) -> void:
	if in_tone.strip_edges().to_lower() != "dusk" or not active:
		return
	rings += 1
	if _stop_t > 0.0:
		release_brake()
		return
	_stop_t = stop_s if stop_s > 0.0 else INF
	_creep_t = creep_s
	_caught.clear()
	_emit_sfx("dusk_clock_chime")
	queue_redraw()


func release_brake() -> void:
	if _stop_t <= 0.0:
		return
	_stop_t = 0.0
	_creep_t = creep_s
	_catch_riders()
	queue_redraw()


func _rect() -> Rect2:
	return Rect2(pos - size * 0.5, size)


## How far along the belt (0 at the upstream end, 1 at the firebox) a point is.
func _along(p: Vector2) -> float:
	var r: Rect2 = _rect()
	var d: Vector2 = belt_dir
	if absf(d.x) >= absf(d.y):
		return (p.x - r.position.x) / r.size.x if d.x > 0.0 else (r.end.x - p.x) / r.size.x
	return (p.y - r.position.y) / r.size.y if d.y > 0.0 else (r.end.y - p.y) / r.size.y


func _firebox_point() -> Vector2:
	var r: Rect2 = _rect()
	var c: Vector2 = r.get_center()
	return c + Vector2(belt_dir.x * r.size.x * 0.5, belt_dir.y * r.size.y * 0.5)


## The fire's glow from the firebox mouth (the flames themselves sit behind the firebox sprite): roaring while the belt
## feeds it, low while it is still, flaring when something burns; it lights the mouth and its apron in the dark cellar.
func get_light_pool() -> Vector4:
	if not active:
		return Vector4.ZERO
	var hot: float = 1.6 if _burn_fx_t > 0.0 else (1.0 if effective_speed() > 0.1 else 0.55)
	var fp: Vector2 = _firebox_point() + belt_dir * 6.0
	return Vector4(fp.x, fp.y, 40.0 + 14.0 * hot, minf(1.2, 0.55 + 0.35 * hot))


func tick(dt: float) -> void:
	if _stop_t > 0.0 and _stop_t < INF:
		_stop_t = maxf(0.0, _stop_t - dt)
		if _stop_t <= 0.0:
			_creep_t = creep_s
			_catch_riders()
	elif _stop_t <= 0.0 and _creep_t > 0.0:
		_creep_t = maxf(0.0, _creep_t - dt)
	_burn_cd_t = maxf(0.0, _burn_cd_t - dt)
	_burn_fx_t = maxf(0.0, _burn_fx_t - dt)
	super.tick(dt)
	var spd: float = effective_speed()
	_coal_off = fposmod(_coal_off + spd * dt, 4096.0)
	_tick_enemies(dt, spd)
	_tick_wick_fire()


func _catch_riders() -> void:
	_emit_sfx("clockwork_chime")
	if region == null or not region.has_method("get_enemies"):
		return
	var r: Rect2 = _rect()
	for e_v: Variant in region.call("get_enemies") as Array:
		if not (e_v is LxEnemyBrain) or not is_instance_valid(e_v as Object):
			continue
		var e: LxEnemyBrain = e_v as LxEnemyBrain
		if e.is_alive() and not e.is_flying() and r.has_point(e.pos):
			_caught[e.get_instance_id()] = e


func _tick_enemies(dt: float, spd: float) -> void:
	if region == null or not region.has_method("get_enemies"):
		return
	var r: Rect2 = _rect()
	var running: bool = spd > 0.1
	for e_v: Variant in region.call("get_enemies") as Array:
		if not (e_v is LxEnemyBrain) or not is_instance_valid(e_v as Object):
			continue
		var e: LxEnemyBrain = e_v as LxEnemyBrain
		var oid: int = e.get_instance_id()
		if not e.is_alive():
			_caught.erase(oid)
			continue
		if e.is_flying():
			continue
		var inside: bool = r.has_point(e.pos)
		if not inside:
			_outside[oid] = e.pos
			_caught.erase(oid)
			continue
		if not running:
			continue
		if _caught.has(oid):
			# feet in the coal: rooted, carried at the belt's full speed (the base conveyor pushed 0.7 of it)
			if e.state != LxEnemyBrain.State.STAGGER:
				e.call("_release_token")
				e.state = LxEnemyBrain.State.STAGGER
			e.state_timer = maxf(e.state_timer, CATCH_ROOT_S)
			LxPoise.designed(e) # the coal's grip is the room's design, not a blow: poise leaves it be (D4C: no Dusk stun holds it now)
			var nxt: Vector2 = e.pos + belt_dir * spd * 0.3 * dt
			e.pos = nxt
			e.global_position = nxt
			if _along(e.pos) >= 0.955:
				_burn(e)
		elif _outside.has(oid):
			# won't step onto a moving belt: held at the edge it came from
			var back: Vector2 = _outside[oid] as Vector2
			e.pos = back
			e.global_position = back


func _burn(e: LxEnemyBrain) -> void:
	_caught.erase(e.get_instance_id())
	burned += 1
	_burn_fx_t = 0.6
	_emit_sfx("bramble_burn")
	var hit: LxHit = LxHit.make(LxHit.SOURCE_SUNFLARE, 999.0, belt_dir, e.pos)
	e.hp = 0.0
	e.call("_die", hit)
	if Lx.events != null:
		Lx.events.shake_requested.emit(0.18 if LxHudFx.shake_enabled() else 0.0)


func _tick_wick_fire() -> void:
	if _burn_cd_t > 0.0 or not (Lx.player is LxWick) or not is_instance_valid(Lx.player):
		return
	var w: LxWick = Lx.player as LxWick
	if w.dead or effective_speed() <= 0.1 or not _rect().has_point(w.global_position):
		return
	if _along(w.global_position) < 0.965:
		return
	_burn_cd_t = burn_cd
	_burn_fx_t = 0.4
	_emit_sfx("magma_crack")
	w.take_damage(1.0, _firebox_point(), -belt_dir, "hazard")
	w.push_external(-belt_dir * 260.0, "firebox")


func _draw() -> void:
	super._draw()
	var r := Rect2((-size * 0.5).round(), size.round())
	var horiz: bool = absf(belt_dir.x) >= absf(belt_dir.y)
	var red: bool = LxHudFx.flash_reduced()
	var spd: float = effective_speed()
	# coal riding the belt: dark lumps that travel with it and tip into the fire
	if horiz:
		var n: int = int(r.size.x / 23.0)
		for i: int in range(n):
			var off: float = fposmod(float(i) * 23.0 + _coal_off * signf(belt_dir.x), r.size.x - 8.0)
			var lx: float = r.position.x + 4.0 + off
			var ly: float = r.position.y + 6.0 + float((i * 7) % int(maxf(1.0, r.size.y - 14.0)))
			draw_rect(Rect2(Vector2(lx, ly).round(), Vector2(3.0, 2.0)), PAL["void"] as Color)
			draw_rect(Rect2(Vector2(lx, ly).round(), Vector2.ONE), PAL["mauve"] as Color)
	# Dusk's hold: a blue rim round the still belt and a cream bar running down to the restart
	if _stop_t > 0.0:
		var c_blue: Color = PAL["blue"] as Color
		draw_rect(r, Color(c_blue, 0.9), false, 1.0)
		# the brake's shoe clamped on the end rollers, a cream glint on each
		for ex: float in [r.position.x + 1.0, r.end.x - 5.0]:
			draw_rect(Rect2(Vector2(ex, r.position.y - 2.0), Vector2(4.0, r.size.y + 4.0)), Color(c_blue, 0.95))
			draw_rect(Rect2(Vector2(ex + 1.0, r.position.y - 1.0), Vector2(2.0, 1.0)), PAL["cream"] as Color)
	elif _creep_t > 0.0:
		var on: float = 1.0 if red else 0.5 + 0.5 * sin(_creep_t * 9.0) # a warning breath (was a 5 Hz strobe)
		draw_rect(r, Color(PAL["coral"] as Color, lerpf(0.45, 0.95, on)), false, 1.0)
	# the fire at the mouth: fed while the belt runs, low while it is still
	var fb: Vector2 = Vector2(r.end.x - 3.0, 0.0) if belt_dir.x > 0.0 else Vector2(r.position.x + 3.0, 0.0)
	var hot: float = 1.0 if spd > 0.1 else 0.45
	if _burn_fx_t > 0.0:
		hot = 1.6
	var tt: float = 0.0 if red else _clock
	for i: int in range(5):
		var fy: float = -12.0 + float(i) * 6.0
		var fl: float = (3.0 + 2.0 * sin(tt * 9.0 + float(i) * 1.7)) * hot
		var col: Color = PAL["gold"] as Color if i % 2 == 0 else PAL["apricot"] as Color
		draw_rect(Rect2(Vector2(fb.x - fl * 0.5, fy).round(), Vector2(maxf(1.0, roundf(fl)), 2.0)), col)
	draw_rect(Rect2(Vector2(fb.x - 1.0, -14.0), Vector2(2.0, 28.0)), Color(PAL["coral"] as Color, 0.55 * minf(1.0, hot)))
