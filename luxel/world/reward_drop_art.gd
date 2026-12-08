class_name LxRewardDropArt
extends RefCounted
## The drawn look of each boss drop / key item (LxRewardDrop's Look), shared by the drop in the world and the HUD's
## named reward card (luxel/ui/reward_card.gd, D10 HUDFLOW), so the card shows the very item Wick picked up.
## Drawn about the item's foot at the canvas's current transform; `sil` (alpha > 0) paints every part in that one
## colour (the drop's cream rim pass). The clapper draws the ballroom prop sprite when given its sheet.

const PAL: Dictionary = LxPalette.PAL
## look: LxRewardDrop.Look (KEY 0, HOOD 1, CLAPPER 2, EMBER 3, HALF_LANTERN 4).
static func draw(ci: CanvasItem, look: int, sil: Color = Color(0, 0, 0, 0), sheet: LxSpriteSheet = null) -> void:
	match look:
		0: LxKeyArt.draw(ci, LxKeyArt.FOOT_ORIGIN) # the one key look (LxKeyArt), 10 x 15 px
		1: _hood(ci, sil)
		2: _clapper(ci, sil, sheet)
		3: _ember(ci, sil)
		4: _ember(ci, sil) # D11 UXBUGS item 3 (Marwan): a boss's piece is an EMBER PIECE, drawn as one


## Height (px) of the drawn look above its foot, for centring it in a frame.
static func height(look: int) -> float:
	return [15.0, 21.0, 21.0, 14.0, 16.0][clampi(look, 0, 4)]


static func _px(ci: CanvasItem, sil: Color, x: float, y: float, w: float, h: float, c: String) -> void:
	ci.draw_rect(Rect2(x, y, w, h), sil if sil.a > 0.0 else PAL[c] as Color)


static func _poly(ci: CanvasItem, sil: Color, pts: PackedVector2Array, c: String) -> void:
	ci.draw_colored_polygon(pts, sil if sil.a > 0.0 else PAL[c] as Color)


## The Shutter Hood: a cowl over a draped cloak with wide shoulders and a light hem, a brass clasp, 20 x 20 px.
static func _hood(ci: CanvasItem, s: Color) -> void:
	_poly(ci, s, PackedVector2Array([Vector2(0, -21), Vector2(-5, -17), Vector2(-6, -13), Vector2(-10, -11), Vector2(-11, -6), Vector2(-9, 1), Vector2(9, 1), Vector2(11, -6), Vector2(10, -11), Vector2(6, -13), Vector2(5, -17)]), "void")
	_poly(ci, s, PackedVector2Array([Vector2(0, -20), Vector2(-4, -17), Vector2(-5, -12), Vector2(-9, -10), Vector2(-10, -6), Vector2(-8, 0), Vector2(8, 0), Vector2(10, -6), Vector2(9, -10), Vector2(5, -12), Vector2(4, -17)]), "plum")
	_poly(ci, s, PackedVector2Array([Vector2(0, -17), Vector2(-3, -14), Vector2(-3, -10), Vector2(3, -10), Vector2(3, -14)]), "void") # the empty cowl
	_px(ci, s, -9, -9, 2, 1, "mauve"); _px(ci, s, 7, -9, 2, 1, "rose"); _px(ci, s, -5, -16, 1, 4, "mauve") # lit shoulders and cowl edge
	_px(ci, s, -4, -7, 1, 7, "wine"); _px(ci, s, 3, -7, 1, 7, "wine"); _px(ci, s, 0, -6, 1, 6, "wine") # folds
	_px(ci, s, -8, -1, 16, 1, "ice"); _px(ci, s, -7, -2, 14, 1, "sky") # the hem
	_px(ci, s, -1, -10, 2, 2, "gold"); _px(ci, s, -1, -10, 1, 1, "cream"); _px(ci, s, 2, -18, 1, 2, "ice")


static func _clapper(ci: CanvasItem, s: Color, sheet: LxSpriteSheet) -> void:
	if sheet != null and s.a <= 0.0 and sheet.draw_prop(ci, Vector2.ZERO, "stolen_clapper", 0.0):
		return
	_px(ci, s, -2, -18, 4, 12, "void"); _px(ci, s, -4, -7, 8, 7, "void")
	_px(ci, s, -1, -17, 2, 10, "gold"); _px(ci, s, -3, -6, 6, 5, "apricot"); _px(ci, s, -3, -6, 6, 1, "cream")


## An ember piece: a coral flame crystal, 9 x 13 px.
static func _ember(ci: CanvasItem, s: Color) -> void:
	_poly(ci, s, PackedVector2Array([Vector2(0, -14), Vector2(5, -6), Vector2(3, 0), Vector2(-3, 0), Vector2(-5, -6)]), "void")
	_poly(ci, s, PackedVector2Array([Vector2(0, -13), Vector2(4, -6), Vector2(2, -1), Vector2(-2, -1), Vector2(-4, -6)]), "coral")
	_poly(ci, s, PackedVector2Array([Vector2(0, -10), Vector2(2, -5), Vector2(0, -2), Vector2(-2, -5)]), "apricot")
	_px(ci, s, 0, -8, 1, 3, "cream"); _px(ci, s, -1, -5, 1, 1, "gold")
