extends RefCounted
## THE LAST DARK (ARCADE_VS_SPEC.md 2.8): MOONLESS NIGHT has no dawn; at 15:00 this comes instead. A code-drawn void
## disc (DIAMETER px) with a ring of ice eyes, moving straight at Wick through everything at SPEED px/s. It can't be
## hurt (never a target) and its touch empties every heart: Wick is held at one heart, and the next moment he can be
## hit (after any mercy or dash) is his last. Owned by HORDE.

const DIAMETER := 48.0
const SPEED := 90.0
const EYES := 8
const EYE_RING := 17.0 ## px from the centre
const SPIN := 0.6 ## radians a second the eyes turn
const ARRIVE := 260.0 ## px from Wick it appears

var bosses ## bosses.gd
var run
var on := false
var pos := Vector2.ZERO
var _t := 0.0
var _layer: Node2D


func setup(b) -> void:
	bosses = b
	run = b.run
	_layer = run.view.add_layer(run.view.Slot.ABOVE, _paint)


func clear() -> void:
	on = false
	_t = 0.0


func start() -> void:
	on = true
	_t = 0.0
	var feet: Vector2 = run.wick_feet()
	pos = feet + Vector2.from_angle(randf() * TAU) * ARRIVE
	run.stat("last_dark")


func step(dt: float) -> void:
	if not on:
		return
	_t += dt
	var feet: Vector2 = run.wick_feet()
	pos = pos.move_toward(feet, SPEED * dt)
	var body: Vector2 = run.player.body_centre()
	var r: float = DIAMETER * 0.5 + float(run.player.BODY_RADIUS)
	if body.distance_squared_to(pos) >= r * r or run.dead():
		return
	if run.player.hp > 1:
		run.player.hp = 1
	if run.player.hittable():
		run.hurt_wick("last_dark")


func _paint(ci: Node2D) -> void:
	if not on:
		return
	var c := pos.round()
	if not run.view_rect().grow(DIAMETER).has_point(c):
		return
	var pal: Dictionary = LxPalette.PAL
	var rad := int(DIAMETER * 0.5)
	ci.draw_circle(c, float(rad + 1), pal["night"])
	ci.draw_circle(c, float(rad), pal["void"])
	var spin := _t * SPIN
	for k in EYES:
		var p := (c + Vector2.from_angle(spin + TAU * k / EYES) * EYE_RING).round()
		var open := fmod(_t * 0.7 + k * 0.37, 2.0) > 0.12 # each eye blinks now and then
		if open:
			ci.draw_rect(Rect2(p + Vector2(-1, 0), Vector2(3, 1)), pal["ice"])
			ci.draw_rect(Rect2(p, Vector2(1, 1)), pal["cream"])
