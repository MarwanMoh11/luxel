extends "res://luxel/arcade/ui/arcade_page.gd"
## RECORDS, a sub-page of the start card (META, ARCADE_VS_SPEC.md 4.3): the lifetime counts and every achievement.
## Done ones read in gold with what they unlocked; the rest show their condition and only the kind of reward.
## Esc goes back to the menu; Space plays at once. page_start.gd opens and closes it.

const ACH := preload("res://luxel/arcade/meta/achievements.gd")
const DRAW := preload("res://luxel/arcade/ui/meta_draw.gd")

const VIEW := Vector2(320.0, 180.0)
const TOP_Y := 42.0
const ROW_H := 9.0
const SHOWN := 10

var start_page ## page_start.gd: close_sub()
var _top := 0


func open() -> void:
	_top = 0


func hit(p: Vector2) -> int:
	if p.x < 14.0 or p.x > 306.0:
		return -1
	var i := int(floorf((p.y - TOP_Y + 2.0) / ROW_H))
	if i < 0 or i >= SHOWN or _top + i >= ACH.TABLE.size():
		return -1
	return _top + i


func key(k: String, mouse: Vector2) -> void:
	var n := ACH.TABLE.size()
	match k:
		"dash":
			game.start()
		"back":
			run.fx.play("ui_back", 0.0)
			start_page.close_sub()
		"up", "down":
			screens.sel = (screens.sel + (1 if k == "down" else -1) + n) % n
			if screens.sel < _top:
				_top = screens.sel
			elif screens.sel >= _top + SHOWN:
				_top = screens.sel - SHOWN + 1
			run.fx.play("ui_move", 0.0)
		"click":
			var h := hit(mouse)
			if h >= 0 and h != screens.sel:
				screens.sel = h
				run.fx.play("ui_move", 0.0)


func draw(ci: Node2D) -> void:
	screens.dim(0.78)
	LxPixelFont.draw_centered(ci, LxStrings.text("ARCADE_M_REC_TITLE"), VIEW.x * 0.5, 6.0, c("gold"), 2)
	LxPixelFont.draw_centered(ci, LxStrings.fmt("ARCADE_M_REC_LIFE", [int(LxArcade.value("life", "nights", 0)),
		int(LxArcade.value("life", "dawns", 0)), int(LxArcade.value("life", "kills", 0))]), VIEW.x * 0.5, 20.0,
		c("stone"))
	LxPixelFont.draw_centered(ci, LxStrings.fmt("ARCADE_M_REC_LIFE2", [int(LxArcade.value("meta", "gold_earned", 0)),
		ACH.count_done(), ACH.TABLE.size()]), VIEW.x * 0.5, 28.0, c("stone"))
	var n := ACH.TABLE.size()
	for i in range(_top, mini(_top + SHOWN, n)):
		_row(ci, i, TOP_Y + float(i - _top) * ROW_H)
	if _top > 0:
		DRAW.vert(ci, VIEW.x * 0.5, TOP_Y - 6.0, -1)
	if _top + SHOWN < n:
		DRAW.vert(ci, VIEW.x * 0.5, TOP_Y + float(SHOWN) * ROW_H, 1)
	var a: Dictionary = ACH.TABLE[screens.sel]
	var id: String = a["id"]
	if ACH.done(id):
		LxPixelFont.draw_centered(ci, ACH.reward_text(id), VIEW.x * 0.5, 140.0, c("gold"))
	else:
		LxPixelFont.draw_centered(ci, LxStrings.fmt("ARCADE_M_REC_UNLOCKS", [LxStrings.text(a["kind"])]), VIEW.x * 0.5,
			140.0, c("stone"))
	LxPixelFont.draw_centered(ci, LxStrings.text("ARCADE_M_REC_HINT"), VIEW.x * 0.5, 166.0, c("mauve"))


func _row(ci: Node2D, i: int, y: float) -> void:
	var id: String = ACH.TABLE[i]["id"]
	var on: bool = i == screens.sel
	var is_done := ACH.done(id)
	if on:
		ci.draw_rect(Rect2(14.0, y - 2.0, 292.0, 9.0), c("dusk"))
		ci.draw_rect(Rect2(14.0, y - 2.0, 1.0, 9.0), c("gold"))
	var box := Rect2(18.0, y, 5.0, 5.0)
	ci.draw_rect(box, c("gold" if is_done else "mauve"))
	if not is_done:
		ci.draw_rect(box.grow(-1.0), c("night"))
	LxPixelFont.draw(ci, ACH.cond_text(id), Vector2(28.0, y), c("gold" if is_done else "cream"))
	if is_done:
		LxPixelFont.draw_right(ci, ACH.reward_short(id), 302.0, y, c("lime"))
	else:
		LxPixelFont.draw_right(ci, LxStrings.text("ARCADE_M_REC_HIDDEN"), 302.0, y, c("mauve"))
