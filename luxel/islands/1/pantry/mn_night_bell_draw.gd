class_name LxMnNightBellDraw
extends RefCounted
## The Manor's night bell (Dusk), drawn the way every Bell Isle Dusk bell reads: a deep-blue bronze bell with a sky
## rim and the crescent crest on its waist. Used by the banquet hall's dinner bell (manor_r2, mn2_gong) and the
## pantry's bell (manor_r3, mn_pantry_bell) so both read as the same night bell Wick met outside.
## `top` is the bell's crown (it hangs from there); 14 x 13 px; `sway` shifts the whole bell; `ringing` lights it.

const PAL: Dictionary = LxToyDraw.PAL


static func draw(ci: CanvasItem, top: Vector2, sway: float, ringing: bool) -> void:
	var o: Vector2 = (top + Vector2(roundf(sway), 0.0)).round()
	var c_void: Color = PAL["void"] as Color
	var c_body: Color = PAL["blue"] as Color
	var c_lit: Color = PAL["sky"] as Color
	var c_spec: Color = PAL["ice"] as Color
	# silhouette outline
	ci.draw_rect(Rect2(o + Vector2(-2.0, -1.0), Vector2(4.0, 3.0)), c_void)
	ci.draw_rect(Rect2(o + Vector2(-4.0, 1.0), Vector2(8.0, 3.0)), c_void)
	ci.draw_rect(Rect2(o + Vector2(-5.0, 3.0), Vector2(10.0, 6.0)), c_void)
	ci.draw_rect(Rect2(o + Vector2(-7.0, 8.0), Vector2(14.0, 4.0)), c_void)
	# bronze body in night blue, lit down its left side
	ci.draw_rect(Rect2(o + Vector2(-1.0, 0.0), Vector2(2.0, 1.0)), c_lit)
	ci.draw_rect(Rect2(o + Vector2(-3.0, 2.0), Vector2(6.0, 2.0)), c_body)
	ci.draw_rect(Rect2(o + Vector2(-4.0, 4.0), Vector2(8.0, 5.0)), c_body)
	ci.draw_rect(Rect2(o + Vector2(-6.0, 9.0), Vector2(12.0, 2.0)), c_body)
	ci.draw_rect(Rect2(o + Vector2(-6.0, 10.0), Vector2(12.0, 1.0)), c_spec if ringing else c_lit)
	ci.draw_rect(Rect2(o + Vector2(-3.0, 2.0), Vector2(1.0, 7.0)), c_lit)
	ci.draw_rect(Rect2(o + Vector2(-3.0, 3.0), Vector2(1.0, 3.0)), c_spec)
	# the crescent crest on its waist: the night bell's mark
	LxToyDraw.draw_tone_crest(ci, o + Vector2(1.0, 5.0), "dusk", ringing)
	# clapper
	ci.draw_rect(Rect2(o + Vector2(-1.0 + roundf(sway * 0.5), 11.0), Vector2(2.0, 2.0)), (PAL["cream"] if ringing else PAL["night"]) as Color)
