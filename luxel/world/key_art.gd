class_name LxKeyArt
extends RefCounted
## The one key look (Marwan, 2026-12-04: the key by the rest fire and the door "should be the main one"). It is the
## wick_key interactable's key: an apricot key with a round bow, a night eye holding a glowing gem, a cream lit edge,
## a gold highlight down its shank and two teeth to the right, inside a void outline. 10 x 15 px.
## Every key drawing goes through here: the wick_key pickup, the pantry key's drop (pop, flight, rest, hold), the key
## flying to the HUD, a chest's key reward; draw_mini is the same key shrunk for the HUD's key count.
## Notes: docs/fullgame/compete/work/D4C_N5.md.

const PAL: Dictionary = LxPalette.PAL
## draw()'s origin for a key whose lowest pixel sits on y = -1 (a drop's foot point).
const FOOT_ORIGIN: Vector2 = Vector2(0.0, -7.0)


## The key at `o` (the wick_key's (0, y): body x -5..4, y -8..+6). boss = the coral Keeper's Flame colours.
## `gem` (alpha 0 = gold) is the bow's stone; `alpha` fades the whole key (a chest's rising reward).
static func draw(ci: CanvasItem, o: Vector2, boss: bool = false, gem: Color = Color(0, 0, 0, 0), alpha: float = 1.0) -> void:
	var body_c: Color = _a(PAL["coral"] if boss else PAL["apricot"], alpha)
	var hi_c: Color = _a(PAL["apricot"] if boss else PAL["gold"], alpha)
	var core_c: Color = _a(PAL["cream"], alpha)
	var void_c: Color = _a(PAL["void"], alpha)
	var gem_c: Color = _a(PAL["gold"] if (boss or gem.a <= 0.0) else gem, alpha)
	var x: float = o.x
	var y: float = o.y
	ci.draw_rect(Rect2(x - 2.0, y - 8.0, 4.0, 2.0), void_c)
	ci.draw_rect(Rect2(x - 4.0, y - 6.0, 8.0, 5.0), void_c)
	ci.draw_rect(Rect2(x - 5.0, y - 5.0, 10.0, 3.0), void_c)
	ci.draw_rect(Rect2(x - 3.0, y - 1.0, 6.0, 2.0), void_c)
	ci.draw_rect(Rect2(x - 2.0, y + 1.0, 4.0, 6.0), void_c)
	ci.draw_rect(Rect2(x + 1.0, y + 2.0, 4.0, 5.0), void_c)
	ci.draw_rect(Rect2(x - 1.0, y - 7.0, 2.0, 1.0), hi_c)
	ci.draw_rect(Rect2(x - 3.0, y - 5.0, 6.0, 4.0), body_c)
	ci.draw_rect(Rect2(x - 4.0, y - 4.0, 8.0, 2.0), body_c)
	ci.draw_rect(Rect2(x - 3.0, y - 5.0, 4.0, 1.0), hi_c)
	ci.draw_rect(Rect2(x - 4.0, y - 4.0, 1.0, 2.0), core_c)
	ci.draw_rect(Rect2(x - 2.0, y - 4.0, 4.0, 2.0), _a(PAL["night"], alpha))
	ci.draw_rect(Rect2(x - 1.0, y - 4.0, 2.0, 2.0), gem_c)
	ci.draw_rect(Rect2(x - 1.0, y - 4.0, 1.0, 1.0), core_c)
	ci.draw_rect(Rect2(x - 2.0, y - 1.0, 4.0, 1.0), hi_c)
	ci.draw_rect(Rect2(x - 1.0, y, 2.0, 6.0), body_c)
	ci.draw_rect(Rect2(x - 1.0, y, 1.0, 5.0), hi_c)
	ci.draw_rect(Rect2(x + 1.0, y + 2.0, 3.0, 1.0), hi_c)
	ci.draw_rect(Rect2(x + 1.0, y + 3.0, 2.0, 1.0), body_c)
	ci.draw_rect(Rect2(x + 1.0, y + 5.0, 3.0, 1.0), hi_c)
	ci.draw_rect(Rect2(x + 2.0, y + 2.0, 1.0, 1.0), core_c)


## The same key at HUD size, 5 x 7 px from `top_left` (no outline: the HUD's count sits on a dark plate).
static func draw_mini(ci: CanvasItem, top_left: Vector2, boss: bool = false) -> void:
	var body_c: Color = (PAL["coral"] if boss else PAL["apricot"]) as Color
	var hi_c: Color = (PAL["apricot"] if boss else PAL["gold"]) as Color
	var p: Vector2 = top_left
	ci.draw_rect(Rect2(p.x + 1.0, p.y, 3.0, 1.0), hi_c)                      # the bow's lit top
	ci.draw_rect(Rect2(p.x, p.y + 1.0, 5.0, 2.0), body_c)                    # the bow
	ci.draw_rect(Rect2(p.x, p.y + 1.0, 1.0, 2.0), PAL["cream"] as Color)     # its lit edge
	ci.draw_rect(Rect2(p.x + 2.0, p.y + 1.0, 1.0, 1.0), PAL["gold"] as Color) # the gem in its eye
	ci.draw_rect(Rect2(p.x + 2.0, p.y + 2.0, 1.0, 1.0), PAL["night"] as Color)
	ci.draw_rect(Rect2(p.x + 1.0, p.y + 3.0, 2.0, 4.0), body_c)              # the shank
	ci.draw_rect(Rect2(p.x + 1.0, p.y + 3.0, 1.0, 3.0), hi_c)
	ci.draw_rect(Rect2(p.x + 3.0, p.y + 4.0, 1.0, 1.0), hi_c)                # the two teeth
	ci.draw_rect(Rect2(p.x + 3.0, p.y + 6.0, 1.0, 1.0), hi_c)


static func _a(c: Variant, alpha: float) -> Color:
	var col: Color = c as Color
	return col if alpha >= 1.0 else Color(col, col.a * alpha)
