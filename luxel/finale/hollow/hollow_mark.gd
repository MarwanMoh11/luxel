class_name LxHollowMark
extends LxInteractable
## An inert marker in a Hollow room (FINALE_HOLLOW): a named spot another session reads (r5's `sky_climb`, where
## SKYFALL's Keeper climbs up). Draws nothing, holds nothing.


func setup(spec: Dictionary) -> void:
	super.setup(spec)
	kind = "hollow_mark"
	radius = 2.0


func get_draw_rect() -> Rect2:
	return Rect2()
