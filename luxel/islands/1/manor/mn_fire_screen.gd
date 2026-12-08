class_name LxMnFireScreen
extends LxPhysPushBlock
## The Fireplace Study's iron fire screen (1:manor_r8): a stone push block (grab, push, pull; kind stays "push_block",
## so the moon gates' cues still thread to it) drawn as a three-leaf folding fire screen with an open lattice on scroll
## feet (manor_study sheet), so it reads as the thing that throws the shadow (mn_hearth draws that shadow darker).
## - On its hearthstone (`home`) the fire shows through its mesh: the dots glow and flicker, the brass catches the light.
## - Remembered only there: leave it on the hearthstone and the study stays dark when you come back; leave it anywhere
##   else and it is back where the steward left it (its start) next time the room loads, so it can never be stranded
##   on the far side of a door it was holding open.
## Props: home [x,y] (the hearthstone centre), sprite (default "fire_screen").

const STUDY_SHEET: String = "res://luxel/art/props/manor_study.json"
const HOME_TOL: float = 3.0

var home: Vector2 = Vector2.INF
var sprite_key: String = "fire_screen"
var _sheet: LxSpriteSheet = null


func _toy_setup() -> void:
	super._toy_setup()
	persist = true
	home = LxMapFormat.to_vec2(props.get("home", null), Vector2.INF) if props.has("home") else Vector2.INF
	sprite_key = str(props.get("sprite", "fire_screen"))
	_sheet = LxSpriteSheet.load_sheet(STUDY_SHEET)
	z_index = 0


func at_home() -> bool:
	return home.is_finite() and pos.distance_to(home) <= HOME_TOL


## Its castors drop into the worn grooves on the hearthstone: pushed west along the hearth row it stops there, even
## when the closet door beyond it opens in the dark (an open moon gate isn't solid, so nothing else would stop it).
func get_push_rect_at(target_pos: Vector2) -> Rect2:
	if home.is_finite() and absf(target_pos.y - home.y) < 12.0 and target_pos.x < home.x - 0.25 and pos.x >= home.x - 0.25:
		return Rect2(target_pos - Vector2(2048.0, 2048.0), Vector2(4096.0, 4096.0))   # refused: overlaps the walls
	return super.get_push_rect_at(target_pos)


## D4B E4: its castors dropping into the hearthstone grooves land with a thunk and dust.
func move_to(new_pos: Vector2) -> void:
	var was_home: bool = at_home()
	var dist: float = pos.distance_to(new_pos)
	super.move_to(new_pos)
	if not was_home and at_home() and dist <= 12.0: LxWorldJuice.settled(pos + Vector2(0.0, 6.0))


func reset_toy() -> void:
	if at_home():
		return
	slide_vel = Vector2.ZERO
	move_to(origin_pos)


func save_state() -> Dictionary:
	var d: Dictionary = super.save_state()
	if not at_home():
		d.erase("pos")
	return d


func tick(dt: float) -> void:
	super.tick(dt)
	if at_home():
		queue_redraw()


func _draw() -> void:
	if _sheet == null:
		super._draw()
		return
	var c_void: Color = PAL["void"] as Color
	# soft contact shadow under the castors (the screen stands on its own footprint)
	draw_rect(Rect2(Vector2(-10.0, 6.0), Vector2(21.0, 2.0)), Color(c_void, 0.0 if LxGrounding.is_grounded(self) else 0.32)) # D5_GROUNDED
	draw_rect(Rect2(Vector2(-7.0, 8.0), Vector2(15.0, 1.0)), Color(c_void, 0.22))
	_sheet.draw_prop(self, Vector2(0.0, 8.0), sprite_key, 0.0)
	if not at_home():
		return
	# the fire behind the mesh: a lattice of glowing dots that breathes, brighter at the bottom where the embers are
	var red: bool = LxHudFx.flash_reduced()
	var tt: float = 0.0 if red else _clock
	var c_coral: Color = PAL["coral"] as Color
	var c_apr: Color = PAL["apricot"] as Color
	var c_gold: Color = PAL["gold"] as Color
	for yy: int in range(-12, 3, 2):
		for xx: int in range(-4, 4, 2):
			var lowness: float = float(yy + 12) / 14.0
			var w: float = 0.5 + 0.5 * sin(tt * 5.3 + float(xx) * 1.7 + float(yy) * 0.9)
			var col: Color = c_gold if lowness > 0.7 and w > 0.55 else (c_apr if lowness > 0.35 or w > 0.7 else c_coral)
			var a: float = clampf(0.35 + lowness * 0.45 + (0.0 if red else w * 0.2), 0.0, 1.0)
			draw_rect(Rect2(Vector2(float(xx), float(yy)), Vector2.ONE), Color(col, a))
