class_name LxBfVowLamp
extends LxInteractable
## A vow lamp of the Belfry Forecourt (1:belfry_forecourt): a bronze bell-lantern that belongs to one niche of the great
## door (props.side: "west" = the Undercroft's Spade, jade; "east" = the Manor's Clapper, coral; the pip in its plinth
## says which). It burns only when its door says its dungeon is done (LxBfBelfryDoor), never from Wick's lantern, a bolt
## or a bell: it is the room's record of what is done, so nothing the player does here can fake it.
## herald(delay): a ghost flame in its dungeon's colour; with props.toward [x, y] a spark then runs down the road toward
## that dungeon. ignite(): the coming-back ceremony (a surge as it catches).

const SHEET_PATH: String = "res://luxel/art/props/belfry_forecourt.json"
const HERALD_SECS: float = 1.4
const SPARK_SECS: float = 1.6
const IGNITE_SECS: float = 0.45
## lights_point reaches (the room's foes, e.g. the thornhog's dazzle): a burning lamp, the herald's ghost flame, and the
## herald spark with a short trail behind it as it runs down the road.
const LIT_REACH: float = 40.0
const HERALD_REACH: float = 34.0
const SPARK_REACH: float = 26.0
const SPARK_TRAIL: float = 0.25

var side: String = "west"
var lit: bool = false
var toward: Vector2 = Vector2.INF
var road_y: float = 240.0
var _sheet: LxSpriteSheet = null
var _ignite_t: float = 0.0
var _herald_wait: float = -1.0
var _herald_t: float = 0.0
var _spark_t: float = -1.0


func setup(spec: Dictionary) -> void:
	super.setup(spec)
	kind = "bf_vow_lamp"
	side = str(props.get("side", "west"))
	toward = LxMapFormat.to_vec2(props["toward"], Vector2.INF) if props.has("toward") else Vector2.INF
	road_y = float(props.get("road_y", 240.0))
	radius = 8.0
	_sheet = LxSpriteSheet.load_sheet(SHEET_PATH)
	z_index = 0


func colour() -> Color:
	return PAL["jade"] as Color if side == "west" else PAL["coral"] as Color


func set_lit(on: bool) -> void:
	lit = on
	queue_redraw()


func ignite() -> void:
	if lit:
		return
	lit = true
	_ignite_t = IGNITE_SECS
	_emit_sfx("lamp_lit")
	queue_redraw()


func herald(delay: float) -> void:
	if lit:
		return
	_herald_wait = maxf(0.0, delay)


func heralding() -> bool:
	return _herald_wait >= 0.0 or _herald_t > 0.0 or _spark_t >= 0.0


var _breath: bool = false


func tick(dt: float) -> void:
	super.tick(dt)
	var busy: bool = false
	if _ignite_t > 0.0:
		_ignite_t = maxf(0.0, _ignite_t - dt)
		busy = true
	if _herald_wait >= 0.0:
		_herald_wait -= dt
		if _herald_wait < 0.0:
			_herald_wait = -1.0
			_herald_t = HERALD_SECS
			_emit_sfx("prop_chime")
			if toward.is_finite():
				_spark_t = 0.0
		busy = true
	if _herald_t > 0.0:
		_herald_t = maxf(0.0, _herald_t - dt)
		busy = true
	if _spark_t >= 0.0:
		_spark_t += dt
		if _spark_t > SPARK_SECS:
			_spark_t = -1.0
		busy = true
	var breath: bool = sin(_clock * 1.1 + pos.y * 0.05) > 0.7
	if busy or lit or breath != _breath:
		_breath = breath
		queue_redraw()


## Never lit by the world: only its door lights it.
func interact(_actor: Node = null) -> bool:
	return false


func on_hit(_hit: LxHit) -> bool:
	return false


func on_light(_light_radius: float, _source: String) -> void:
	pass


func is_solid() -> bool:
	return active


func get_solid_rect() -> Rect2:
	return Rect2(pos + Vector2(-5.0, -6.0), Vector2(10.0, 6.0)) if active else Rect2()


func get_light_pool() -> Vector4:
	if lit:
		var surge: float = sin((1.0 - _ignite_t / IGNITE_SECS) * PI) if _ignite_t > 0.0 else 0.0
		if LxHudFx.flash_reduced():
			surge *= 0.5
		return Vector4(pos.x, pos.y - 24.0, 50.0 + surge * 22.0, 0.92 + surge * 0.3)
	if _spark_t >= 0.0 and toward.is_finite():
		var sp: Vector2 = _spark_point(clampf(_spark_t / SPARK_SECS, 0.0, 1.0))
		return Vector4(sp.x, sp.y, 26.0, 0.8 * (1.0 - maxf(0.0, _spark_t / SPARK_SECS - 0.8) * 5.0))
	if _herald_t > 0.0:
		var k: float = _herald_t / HERALD_SECS
		return Vector4(pos.x, pos.y - 24.0, 30.0, 0.75 * k)
	return Vector4.ZERO


func save_state() -> Dictionary:
	return {"active": active}


## Duck-typed light for foes that react to lamps (luxel/enemies/thornhog: frozen in its routine, dazzled in a fight).
## A burning lamp lights the floor round its post; a herald lights it briefly, and its spark lights the road it runs down.
func lights_point(p: Vector2) -> bool:
	var floor_c: Vector2 = pos + Vector2(0.0, -8.0)
	if lit:
		return p.distance_to(floor_c) <= LIT_REACH
	if _herald_t > 0.0 and p.distance_to(floor_c) <= HERALD_REACH:
		return true
	if _spark_t >= 0.0 and toward.is_finite():
		var a: Vector2 = _spark_point(clampf((_spark_t - SPARK_TRAIL) / SPARK_SECS, 0.0, 1.0))
		var b: Vector2 = _spark_point(clampf(_spark_t / SPARK_SECS, 0.0, 1.0))
		return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) <= SPARK_REACH
	return false


func _spark_point(u: float) -> Vector2:
	## The spark's way: from the lantern down onto the road, then along it to the gate.
	var a: Vector2 = pos + Vector2(0.0, -24.0)
	var b: Vector2 = Vector2(pos.x, road_y)
	var c: Vector2 = Vector2(toward.x, road_y)
	var l1: float = a.distance_to(b)
	var l2: float = b.distance_to(c)
	var d: float = u * (l1 + l2)
	if d <= l1:
		return a.lerp(b, d / maxf(1.0, l1))
	return b.lerp(c, (d - l1) / maxf(1.0, l2))


func _draw() -> void:
	var red: bool = LxHudFx.flash_reduced()
	draw_rect(Rect2(-6.0, -1.0, 12.0, 2.0), PAL["void"] as Color)
	if _sheet != null:
		_sheet.draw_prop(self, Vector2.ZERO, "vow_lamp", 0.0)
	var col: Color = colour()
	var dim: Color = PAL["pine"] as Color if side == "west" else PAL["wine"] as Color
	# the pip in the plinth: its dungeon's colour, dim until done
	draw_rect(Rect2(-2.0, -5.0, 4.0, 4.0), col if lit else dim)
	if not lit and not red and sin(_clock * 1.1 + pos.y * 0.05) > 0.7: # unlit, the pip still breathes: it waits
		draw_rect(Rect2(-1.0, -4.0, 1.0, 1.0), (PAL["teal"] if side == "west" else PAL["plum"]) as Color)
	if lit:
		var t: float = 0.0 if red else _clock
		var fl: int = int(t * 9.0) % 3
		draw_rect(Rect2(-3.0, -27.0, 6.0, 7.0), PAL["apricot"] as Color)
		draw_rect(Rect2(-2.0, -25.0 + (1.0 if fl == 1 else 0.0), 4.0, 4.0), PAL["gold"] as Color)
		draw_rect(Rect2(-1.0, -24.0, 2.0, 2.0), PAL["cream"] as Color)
		draw_rect(Rect2(-1.0, -27.0, 1.0, 1.0), col)
		if _ignite_t > 0.0 and not red:
			var u: float = 1.0 - _ignite_t / IGNITE_SECS
			draw_arc(Vector2(0.0, -24.0), roundf(4.0 + u * 14.0), 0.0, TAU, 16, Color(PAL["gold"] as Color, 1.0 - u), 1.0)
	elif _herald_t > 0.0:
		# a ghost flame in its dungeon's colour: this lamp is waiting for that road
		var k: float = _herald_t / HERALD_SECS
		var on: bool = red or k > 0.45 or sin(_herald_t * 9.0) > -0.3
		if on:
			draw_rect(Rect2(-3.0, -27.0, 6.0, 7.0), col)
			draw_rect(Rect2(-2.0, -25.0, 4.0, 4.0), Color(PAL["cream"] as Color, 0.4 + 0.5 * k))
			draw_rect(Rect2(-2.0, -5.0, 4.0, 4.0), col)
	if _spark_t >= 0.0 and toward.is_finite():
		# the spark runs down onto the road and along it toward the dungeon still to do, a trail behind it
		var u2: float = clampf(_spark_t / SPARK_SECS, 0.0, 1.0)
		var fade: float = 1.0 - maxf(0.0, u2 - 0.8) * 5.0
		for i: int in range(8, -1, -1):
			var p: Vector2 = (_spark_point(maxf(0.0, u2 - float(i) * 0.02)) - pos).round()
			var a: float = (1.0 - float(i) / 9.0) * fade
			if i == 0:
				draw_rect(Rect2(p - Vector2(1.0, 1.0), Vector2(3.0, 3.0)), Color(col, fade))
				draw_rect(Rect2(p, Vector2(1.0, 1.0)), Color(PAL["cream"] as Color, fade))
			else:
				draw_rect(Rect2(p, Vector2(2.0 if i < 4 else 1.0, 2.0 if i < 4 else 1.0)), Color(col, a))
