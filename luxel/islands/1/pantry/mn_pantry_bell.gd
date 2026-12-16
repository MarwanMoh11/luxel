class_name LxMnPantryBell
extends LxBell
## The pantry's Dusk bell (1:manor_r3): the night bell (blue bronze, crescent crest, LxMnNightBellDraw) hung high on a sprung iron bracket off the cupboard wall, its
## clapper tied up. Wick's bolts, thrown lantern and zip all pass beneath it and there is no pull: the only thing in
## the pantry that reaches it is the portrait's glare (mn_pantry_eye calls glare_strike), which rings it like any bell
## (an occluded Dusk wave from its floor point, `pos`). Its bracket is the `manor_pantry` sheet; it hangs above that point,
## with a dim shadow under it on the floor and a faint dotted drop line down to it, so you can see where it hangs and
## how high. A bolt or thrown lantern that passes under it sets it swaying (no ring): it is up there, out of reach.
## Review: docs/fullgame/level_qa/manor_r3_review.md.

const SHEET: String = "res://luxel/art/props/manor_pantry.json"
const HANG: float = 30.0            # how far above its floor point the bell is drawn (up on the cupboard wall)
const UNDER_CD: float = 0.6

var glare_r: float = 10.0           # how close the glare's line must pass the floor point to strike it
var _sheet: LxSpriteSheet = null
var _ping_t: float = 0.0
var _under_t: float = 0.0           # the draught of a bolt passing under it: a small sway, no ring
var _under_cd: float = 0.0


func _toy_setup() -> void:
	super._toy_setup()
	glare_r = maxf(4.0, float(props.get("glare_r", 10.0)))
	_sheet = LxSpriteSheet.load_sheet(SHEET)
	z_index = 1


func is_solid() -> bool:
	return false


func blocks_sight() -> bool:
	return false


func on_hit(hit: LxHit) -> bool:
	# too high: bolts and the lantern fly under it, and only stir it
	if hit != null and active and _under_cd <= 0.0 and hit.source in ["bolt", "prism_bolt", "throw", "zip", "recall"]:
		_under_cd = UNDER_CD
		_under_t = 0.45
		queue_redraw()
	return false


func interact(_actor: Node = null) -> bool:
	return false


func get_interact_prompt() -> String:
	return ""


## The portrait's glare struck it. Rings unless it is still swinging from the last strike.
func glare_strike() -> bool:
	if not active or _cd_left > 0.0:
		return false
	_ping_t = 0.3
	ring(false)
	return true


func tick(dt: float) -> void:
	super.tick(dt)
	if _ping_t > 0.0:
		_ping_t = maxf(0.0, _ping_t - dt)
		queue_redraw()
	if _under_cd > 0.0:
		_under_cd = maxf(0.0, _under_cd - dt)
	if _under_t > 0.0:
		_under_t = maxf(0.0, _under_t - dt)
		queue_redraw()
	elif not LxHudFx.flash_reduced() and fmod(_clock, 2.6) < 0.2:
		queue_redraw()   # the rim's slow glint


## Its art up on the wall (bracket and bell, HANG above its floor point), for the overlap tools and the eye's danger
## layer (PANTRY_WHEEL round 2: the floor bells' rect about the floor point cut a hole in the gaze band under it).
func get_draw_rect() -> Rect2:
	return Rect2(-7.0, -HANG - 16.0, 15.0, 29.0)


func _draw() -> void:
	if _sheet == null:
		super._draw()
		return
	var c_void: Color = PAL["void"] as Color
	# its shadow on the floor, straight below it: the spot the glare must cross
	draw_rect(Rect2(Vector2(-6.0, -1.0), Vector2(12.0, 3.0)), Color(c_void, 0.32))
	draw_rect(Rect2(Vector2(-4.0, -2.0), Vector2(8.0, 5.0)), Color(c_void, 0.18))
	var red: bool = LxHudFx.flash_reduced()
	# a faint dotted drop line from its mouth to that spot: how high it hangs
	var c_ice: Color = PAL["ice"] as Color
	var y: float = -HANG + 15.0
	while y < -2.0:
		draw_rect(Rect2(Vector2(0.0, y), Vector2.ONE), Color(c_ice, 0.28))
		y += 3.0
	var sw: float = 0.0
	if _swing_t > 0.0 and not red:
		sw = sin(_swing_t * 22.0) * _swing_t * 2.2
	elif _swing_t > 0.0:
		sw = sin(_swing_t * 22.0) * _swing_t * 0.8
	elif _under_t > 0.0:
		sw = sin(_under_t * 18.0) * _under_t * (1.2 if red else 2.4)
	_sheet.draw_prop(self, Vector2(0.0, -HANG), "pantry_bracket", 0.0)
	LxMnNightBellDraw.draw(self, Vector2(0.0, -HANG), sw, _swing_t > 0.0 or _ping_t > 0.0)
	# the ice rim along its lip, glinting now and then, so the blue bronze reads against the dark cupboard wall
	var lip: Vector2 = Vector2(roundf(sw), -HANG + 11.0)
	draw_rect(Rect2(lip + Vector2(-6.0, 0.0), Vector2(12.0, 1.0)), Color(c_ice, 0.85))
	if not red and fmod(_clock, 2.6) < 0.2:
		draw_rect(Rect2(lip + Vector2(-4.0, -9.0), Vector2(1.0, 2.0)), PAL["cream"] as Color)
	if _ping_t > 0.0:
		var k: float = _ping_t / 0.3
		draw_arc(Vector2(roundf(sw), -HANG - 4.0), 6.0 + 6.0 * (1.0 - k), 0.0, TAU, 14, Color(PAL["ice"] as Color, 0.7 * k), 1.0)
