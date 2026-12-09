extends RefCounted
## META's small code-drawn pictures for the start card, the stall, the records and the results (palette only, whole
## pixels): the coin, the bank, a lock, the menu arrows, rank pips.


static func c(name: String) -> Color:
	return LxPalette.PAL[name]


## A 5x5 coin with its top-left at `p`.
static func coin(ci: CanvasItem, p: Vector2) -> void:
	var o := p.round()
	ci.draw_rect(Rect2(o + Vector2(1, 0), Vector2(3, 5)), c("night"))
	ci.draw_rect(Rect2(o + Vector2(0, 1), Vector2(5, 3)), c("night"))
	ci.draw_rect(Rect2(o + Vector2(1, 1), Vector2(3, 3)), c("gold"))
	ci.draw_rect(Rect2(o + Vector2(3, 2), Vector2(1, 2)), c("apricot"))
	ci.draw_rect(Rect2(o + Vector2(1, 1), Vector2(1, 1)), c("cream"))


## "<coin> 1234" with the number ending at `right_x`.
static func bank(ci: CanvasItem, amount: int, right_x: float, y: float, colour := "gold") -> void:
	var s := str(amount)
	LxPixelFont.draw_right(ci, s, right_x, y, c(colour))
	coin(ci, Vector2(right_x - LxPixelFont.width(s) - 7.0, y))


## A 5x5 padlock with its top-left at `p`.
static func lock(ci: CanvasItem, p: Vector2, colour := "mauve") -> void:
	var o := p.round()
	ci.draw_rect(Rect2(o + Vector2(1, 0), Vector2(3, 1)), c(colour))
	ci.draw_rect(Rect2(o + Vector2(1, 1), Vector2(1, 1)), c(colour))
	ci.draw_rect(Rect2(o + Vector2(3, 1), Vector2(1, 1)), c(colour))
	ci.draw_rect(Rect2(o + Vector2(0, 2), Vector2(5, 3)), c(colour))
	ci.draw_rect(Rect2(o + Vector2(2, 3), Vector2(1, 1)), c("night"))


## A 3x5 arrow pointing left (dir -1) or right (dir 1), its middle row at y + 2, its tip at x.
static func arrow(ci: CanvasItem, x: float, y: float, dir: int, colour := "gold") -> void:
	var o := Vector2(roundf(x), roundf(y))
	for i in 3:
		var h := 1 + 2 * i
		var col := o.x + float(dir * -i)
		ci.draw_rect(Rect2(Vector2(col, o.y + 2.0 - float(i)), Vector2(1, h)), c(colour))


## A 5x3 arrow pointing up (dir -1) or down (dir 1), centred on x.
static func vert(ci: CanvasItem, x: float, y: float, dir: int, colour := "mauve") -> void:
	var o := Vector2(roundf(x), roundf(y))
	for i in 3:
		var w := 1 + 2 * i
		var row := o.y + (float(i) if dir < 0 else float(2 - i))
		ci.draw_rect(Rect2(Vector2(o.x - float(i), row), Vector2(w, 1)), c(colour))


## `n` of `of` rank pips (4x4, 2 px apart) from `p`.
static func pips(ci: CanvasItem, p: Vector2, n: int, of: int) -> void:
	var o := p.round()
	for i in of:
		var r := Rect2(o + Vector2(i * 6, 0), Vector2(4, 4))
		if i < n:
			ci.draw_rect(r, c("gold"))
			ci.draw_rect(Rect2(r.position + Vector2(3, 1), Vector2(1, 3)), c("apricot"))
		else:
			ci.draw_rect(r, c("mauve"))
			ci.draw_rect(r.grow(-1.0), c("night"))
