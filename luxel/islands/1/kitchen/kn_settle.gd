class_name LxKnSettle
extends LxInteractable
## A warming bench before the Manor Kitchen's range (1:manor_r4): a box settle with its high back to the room, turned to
## the fire. Solid, and like all heavy furniture in the house it stops bell song, light and sight. A ring that hits it
## makes it rattle on its feet, so the player sees where the song broke. Drawn as a plain oak settle (sheet
## manor_kitchen, prop "settle"), nothing like the Pew Mimic. While the room's range burns, the settle throws its real
## shadow on the floor (the lee the hearth dog can't heat in, LxKnRange.lights_point): a dark wedge from its back away
## from the firebox, with dotted edges, so the eye follows the shadow back to the bench that casts it.
## Props: size [w, h] footprint in px, with pos at the middle of its bottom edge (the sprite's anchor).

const KITCHEN_SHEET: String = "res://luxel/art/props/manor_kitchen.json"
const RATTLE_SECS: float = 0.45
const SHADOW_A: float = 0.5      # the lee's darkness at the bench, fading to nothing at the edge of the warm light

var size: Vector2 = Vector2(32.0, 12.0)
var rattle_t: float = 0.0
var last_ring_tone: String = ""
var rings_heard: int = 0
var _sheet: LxSpriteSheet = null
var _lee_on: bool = false


func setup(spec: Dictionary) -> void:
	super.setup(spec)
	size = LxMapFormat.to_vec2(props.get("size", [32, 12]), Vector2(32.0, 12.0))
	radius = maxf(size.x, size.y) * 0.5
	rattle_t = 0.0
	_sheet = LxSpriteSheet.load_sheet(KITCHEN_SHEET)
	_setup_kind()


func _setup_kind() -> void:
	kind = "kn_settle"


func engaged() -> bool:
	return active


func is_solid() -> bool:
	return engaged()


func blocks_sight() -> bool:
	return engaged()


func blocks_lantern() -> bool:
	return engaged()


func get_solid_rect() -> Rect2:
	if not engaged():
		return Rect2()
	return Rect2(Vector2(pos.x - size.x * 0.5, pos.y - size.y), size)


func on_ring(tone: String, _dir: Vector2) -> void:
	if not engaged():
		return
	last_ring_tone = tone
	rings_heard += 1
	rattle_t = RATTLE_SECS
	queue_redraw()


func on_hit(_hit: LxHit) -> bool:
	return engaged()


func tick(dt: float) -> void:
	super.tick(dt)
	if rattle_t > 0.0:
		rattle_t = maxf(0.0, rattle_t - dt)
		queue_redraw()
	var lee: bool = engaged() and _range() != null
	if lee != _lee_on:
		_lee_on = lee
		queue_redraw()


func _rattle_offset() -> Vector2:
	if rattle_t <= 0.0 or LxHudFx.flash_reduced():
		return Vector2.ZERO
	var k: float = rattle_t / RATTLE_SECS
	return Vector2(roundf(sin(rattle_t * 70.0) * 1.0 * k), -1.0 if k > 0.5 else 0.0)


## The room's lit range (look "range"), or null.
func _range() -> LxKnRange:
	if region == null or not (region is LxRegionLoader):
		return null
	for it: LxInteractable in (region as LxRegionLoader).get_interactables():
		if it is LxKnRange and it.active and (it as LxKnRange).look == "range" and (it as LxKnRange).lit:
			return it as LxKnRange
	return null


## The lee: the floor behind the settle's back that the firebox can't see (as lights_point judges it), LxKnRange.LEE_LEN
## px long (or to the edge of the warm light). Drawn local to pos, under the sprite.
func _draw_lee() -> void:
	if not engaged():
		return
	var rg: LxKnRange = _range()
	if rg == null:
		return
	var c: Vector2 = Vector2(rg.light.x, rg.light.y)
	var reach: float = rg.light.z * LxKnRange.WARM_FRAC
	var r: Rect2 = get_solid_rect()
	var corners: Array[Vector2] = [r.position, r.position + Vector2(r.size.x, 0.0), r.end, r.position + Vector2(0.0, r.size.y)]
	# the two silhouette corners as the fire sees them (smallest and largest angle round the firebox)
	var a_min: float = INF
	var a_max: float = -INF
	var p_min: Vector2 = corners[0]
	var p_max: Vector2 = corners[0]
	for q: Vector2 in corners:
		var a: float = (q - c).angle()
		if a < a_min:
			a_min = a; p_min = q
		if a > a_max:
			a_max = a; p_max = q
	var d_min: float = c.distance_to(p_min)
	var d_max: float = c.distance_to(p_max)
	if d_min >= reach or d_max >= reach:
		return
	var f_min: Vector2 = p_min + (p_min - c).normalized() * minf(LxKnRange.LEE_LEN, reach - d_min)
	var f_max: Vector2 = p_max + (p_max - c).normalized() * minf(LxKnRange.LEE_LEN, reach - d_max)
	var shade: Color = PAL["void"] as Color
	var pts := PackedVector2Array([p_min - pos, p_max - pos, f_max - pos, f_min - pos])
	var cols := PackedColorArray([Color(shade, SHADOW_A), Color(shade, SHADOW_A), Color(shade, 0.0), Color(shade, 0.0)])
	draw_primitive(pts, cols, PackedVector2Array())
	# dotted edges from the back's corners straight away from the fire
	for e: Array in [[p_min, f_min], [p_max, f_max]]:
		var a0: Vector2 = e[0] as Vector2
		var a1: Vector2 = e[1] as Vector2
		var n: float = a0.distance_to(a1)
		var t: float = 0.0
		while t < n:
			var k: float = 1.0 - t / n
			draw_rect(Rect2((a0.lerp(a1, t / n) - pos).round(), Vector2.ONE), Color(shade, 0.75 * k))
			t += 3.0


func _draw() -> void:
	if _sheet == null:
		return
	_draw_lee()
	_draw_ground_shadow(16.0, 3.0, Vector2(0.0, 0.0))
	_sheet.draw_prop(self, _rattle_offset(), "settle", 0.0)
	if rattle_t > 0.0 and not LxHudFx.flash_reduced():
		# dust shaken off the high back where the song broke on it
		var k: float = 1.0 - rattle_t / RATTLE_SECS
		for i: int in range(4):
			var x: float = -12.0 + float(i) * 8.0 + roundf(sin(float(i) * 2.3) * 2.0)
			var y: float = roundf(-24.0 - k * 6.0 - float(i % 2) * 2.0)
			draw_rect(Rect2(Vector2(x, y), Vector2(1.0, 1.0)), PAL["mauve"] as Color)
