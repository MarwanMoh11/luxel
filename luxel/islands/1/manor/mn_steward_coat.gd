class_name LxMnStewardCoat
extends LxLoreStone
## Clue #3 in the Fireplace Study's closet (1:manor_r8): the Coral Steward's coat on its valet stand, brass dust on the
## coral hem and a cut rope coiled under it. Reads like a lore stone (string_id, signal, persist) but draws the coat
## (manor_study sheet, `steward_coat`) and gives off no light, so it never lights the closet door.

const STUDY_SHEET: String = "res://luxel/art/props/manor_study.json"

var _sheet: LxSpriteSheet = null


func _toy_setup() -> void:
	super._toy_setup()
	_sheet = LxSpriteSheet.load_sheet(STUDY_SHEET)
	radius = maxf(14.0, radius)


func get_light_pool() -> Vector4:
	return Vector4.ZERO


func get_solid_rect() -> Rect2:
	return Rect2(pos + Vector2(-6.0, -4.0), Vector2(12.0, 6.0)) if is_solid() else Rect2()


func _draw() -> void:
	if _sheet == null:
		super._draw()
		return
	var c_void: Color = PAL["void"] as Color
	draw_rect(Rect2(Vector2(-7.0, 0.0), Vector2(14.0, 2.0)), Color(c_void, 0.30))
	_sheet.draw_prop(self, Vector2(0.0, 2.0), "steward_coat", 0.0)
	# once read, a thin gold thread of the brass dust catches Wick's eye; before, the hem glints now and then
	var red: bool = LxHudFx.flash_reduced()
	var glint: bool = read_done or _hover or (not red and fmod(_clock, 2.6) < 0.18)
	if glint:
		var c_gold: Color = PAL["gold"] as Color
		for p: Vector2 in [Vector2(-3.0, -2.0), Vector2(1.0, -1.0), Vector2(4.0, -2.0)]:
			draw_rect(Rect2(p, Vector2.ONE), c_gold)
