class_name LxWsBenchLamp
extends LxToy
## The Valet's Workshop (1:manor_r5): an oil lamp on a workbench, one of the room's three lights.
## Lit when the room loads (the house is awake). In phase 2 the Clockwork Valet closes the house and snuffs the three
## lamps in the arena; a snuffed lamp keeps a pilot ember, and a bolt (or the thrown lantern) relights it. A lamp Wick
## relights "wants trimming": the Valet walks over, turns his back on Wick, and pinches it out (then it cools 5 s).
## Never saved: every load starts lit. Props: in_arena (bool, default true), stand_dy (px, where the Valet stands to
## trim it, default 20 = south of it), light_radius (px, default 92), draw_dy (px: the toy sits on the bench's front
## edge, where a bolt from the room reaches it before the bench's solid, and draws the lamp this far up on the top).

const COOL_BY_VALET: float = 5.0
const COOL_LIGHTS_OUT: float = 0.6

var lit: bool = true
var wick_lit: bool = false
var in_arena: bool = true
var trim_t: float = 0.0
var cool_t: float = 0.0
var light_radius: float = 92.0
var _trimming: bool = false
var _trim_dur: float = 1.4
var _puff_t: float = 0.0
var _flare_t: float = 0.0
var _stand_dy: float = 20.0
var _draw_dy: float = 0.0


func _toy_setup() -> void:
	kind = "ws_bench_lamp"
	radius = 7.0
	in_arena = bool(props.get("in_arena", true))
	_stand_dy = float(props.get("stand_dy", 20.0))
	light_radius = float(props.get("light_radius", 92.0))
	_draw_dy = float(props.get("draw_dy", 0.0))
	radius = 9.0
	relight()


func stand_pos() -> Vector2:
	return pos + Vector2(0.0, _stand_dy)


func wants_trim() -> bool:
	return lit and wick_lit


func can_relight() -> bool:
	return active and in_arena and not lit and cool_t <= 0.0


func relight() -> void:
	lit = true
	wick_lit = false
	trim_t = 0.0
	cool_t = 0.0
	_trimming = false
	queue_redraw()


func snuff(by_valet: bool) -> void:
	if not lit:
		return
	lit = false
	wick_lit = false
	trim_t = 0.0
	_trimming = false
	cool_t = COOL_BY_VALET if by_valet else COOL_LIGHTS_OUT
	_puff_t = 0.6
	_emit_sfx("valet_bow_chime" if by_valet else "clockwork_chime")
	queue_redraw()


func begin_trim(dur: float) -> void:
	if not _trimming:
		_trimming = true
		_trim_dur = maxf(0.2, dur)


func on_hit(hit: LxHit) -> bool:
	if hit == null or not can_relight():
		return false
	if hit.source in [LxHit.SOURCE_BOLT, LxHit.SOURCE_THROW, LxHit.SOURCE_RECALL, LxHit.SOURCE_ZIP, "beam", "sunflare"]:
		lit = true
		wick_lit = true
		trim_t = 0.0
		_flare_t = 0.4
		_emit_sfx("brazier_lit")
		if LxDarknessLayer.active_instance != null and is_instance_valid(LxDarknessLayer.active_instance):
			LxDarknessLayer.active_instance.add_burst_light(pos + Vector2(0.0, _draw_dy - 6.0), 60.0, 0.8 if LxHudFx.flash_reduced() else 1.1, 0.3)
		queue_redraw()
		return true
	return false


func tick(dt: float) -> void:
	super.tick(dt)
	if cool_t > 0.0:
		cool_t = maxf(0.0, cool_t - dt)
	if _trimming and lit:
		trim_t += dt
	_puff_t = maxf(0.0, _puff_t - dt)
	_flare_t = maxf(0.0, _flare_t - dt)
	queue_redraw()


func get_light_pool() -> Vector4:
	if lit:
		var k: float = 1.0 - clampf(trim_t / maxf(_trim_dur, 0.05), 0.0, 1.0) * 0.6
		return Vector4(pos.x, pos.y + _draw_dy - 6.0, light_radius * k, 0.95)
	if can_relight():
		return Vector4(pos.x, pos.y + _draw_dy - 5.0, 14.0, 0.55)
	return Vector4.ZERO


func save_state() -> Dictionary:
	return {}


func load_state(_d: Dictionary) -> void:
	relight()


func _draw() -> void:
	var c_void: Color = PAL["void"] as Color
	var red: bool = LxHudFx.flash_reduced()
	draw_set_transform(Vector2(0.0, _draw_dy))
	# a brass font on a foot, a big glass globe and a chimney: big enough to read as a lamp beside the bench clocks
	# (compete scan batch C: the old 7 x 14 lamp read as a dark peg). The bench itself is scenery.
	var lit_k: float = 1.0 - clampf(trim_t / maxf(_trim_dur, 0.05), 0.0, 1.0) if lit else 0.0
	if lit and not red: # a warm halo round the globe
		draw_circle(Vector2(0.5, -8.0), 9.0, Color(PAL["apricot"] as Color, 0.16 * lit_k))
	draw_rect(Rect2(-5.0, 1.0, 11.0, 4.0), c_void)
	draw_rect(Rect2(-4.0, 1.0, 9.0, 3.0), PAL["apricot"] as Color)
	draw_rect(Rect2(-4.0, 1.0, 9.0, 1.0), PAL["gold"] as Color)
	draw_rect(Rect2(-3.0, -3.0, 7.0, 5.0), c_void)
	draw_rect(Rect2(-2.0, -2.0, 5.0, 3.0), PAL["wine"] as Color)
	draw_rect(Rect2(-2.0, -2.0, 5.0, 1.0), PAL["apricot"] as Color)
	# the globe: 9 x 10, corners cut
	draw_rect(Rect2(-5.0, -13.0, 11.0, 11.0), c_void)
	var glass: Color = (PAL["apricot"] if lit else PAL["night"]) as Color
	var rim: Color = (PAL["gold"] if lit else PAL["dusk"]) as Color
	draw_rect(Rect2(-4.0, -12.0, 9.0, 9.0), rim)
	draw_rect(Rect2(-3.0, -11.0, 7.0, 7.0), glass)
	for cx: float in [-4.0, 4.0]:
		for cy: float in [-12.0, -4.0]:
			draw_rect(Rect2(cx, cy, 1.0, 1.0), c_void)
	draw_rect(Rect2(-3.0, -11.0, 1.0, 5.0), (PAL["cream"] if lit else PAL["mauve"]) as Color)
	draw_rect(Rect2(-1.0, -16.0, 3.0, 4.0), c_void)
	draw_rect(Rect2(0.0, -16.0, 1.0, 3.0), PAL["wine"] as Color)
	if lit:
		var tw: float = 0.0 if red else float(int(_clock * 9.0 + pos.x) % 2)
		var fh: float = roundf(lerpf(1.0, 5.0, lit_k)) + tw
		draw_rect(Rect2(-1.0, -4.0 - fh, 3.0, fh), PAL["gold"] as Color)
		draw_rect(Rect2(0.0, -4.0 - fh, 1.0, maxf(1.0, fh - 1.0)), PAL["cream"] as Color)
		if _flare_t > 0.0 and not red:
			draw_arc(Vector2(0.5, -8.0), roundf(8.0 + (0.4 - _flare_t) * 30.0), 0.0, TAU, 12, Color(PAL["gold"] as Color, _flare_t * 2.0), 1.0)
	elif can_relight():
		# the pilot ember: a coral spark in the dark globe, and a ring breathing round it (shoot me)
		var on: bool = red or int(_clock * 2.0) % 2 == 0
		draw_rect(Rect2(0.0, -6.0, 2.0, 2.0), (PAL["coral"] if on else PAL["wine"]) as Color)
		draw_rect(Rect2(0.0, -6.0, 1.0, 1.0), PAL["cream"] as Color if on else PAL["coral"] as Color)
		var rr: float = 9.0 if red else roundf(9.0 + fmod(_clock * 4.0, 3.0))
		for i: int in range(8):
			if i % 2 != 0: continue
			var a0: float = float(i) * TAU / 8.0 + (0.0 if red else _clock * 0.8)
			draw_arc(Vector2(0.5, -8.0), rr, a0, a0 + TAU / 8.0, 3, Color(PAL["coral"] as Color, 0.8), 1.0)
	if _puff_t > 0.0:
		var u: float = 1.0 - _puff_t / 0.6
		for i: int in range(3):
			var pp: Vector2 = Vector2(roundf(-2.0 + float(i) * 2.0 + (0.0 if red else sin(u * 6.0 + float(i)) * 2.0)), roundf(-18.0 - u * 10.0 - float(i) * 3.0))
			draw_rect(Rect2(pp, Vector2(2.0, 2.0)), Color(PAL["stone"] as Color, (1.0 - u) * 0.8))
		if not red and u < 0.5: # snuffed: a coral spark jumps off the wick, so the snuffing is seen
			for i2: int in range(4):
				var sa: float = -PI * 0.5 + (float(i2) - 1.5) * 0.5
				var sp: Vector2 = (Vector2(0.5, -9.0) + Vector2.from_angle(sa) * (4.0 + u * 16.0)).round()
				draw_rect(Rect2(sp, Vector2.ONE), PAL["coral"] as Color)
