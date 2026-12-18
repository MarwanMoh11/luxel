extends "res://luxel/arcade/ui/arcade_page.gd"
## THE STALL, a sub-page of the start card (META, ARCADE_VS_SPEC.md 4.2): the stat ranks bought with the bank's gold.
## Enter or a click on the chosen row buys its next rank; R asks, R again refunds everything; Esc goes back to the
## menu; Space plays at once. page_start.gd opens and closes it (no screen mode of its own).

const SHOP := preload("res://luxel/arcade/meta/meta_shop.gd")
const ACH := preload("res://luxel/arcade/meta/achievements.gd")
const DRAW := preload("res://luxel/arcade/ui/meta_draw.gd")

const VIEW := Vector2(320.0, 180.0)
const TOP_Y := 26.0
const ROW_H := 9.0
const SHOWN := 12 # rows on screen
const REFUND_WINDOW := 2.5 # s the second R has to come in
const MSG_SECS := 2.0

var start_page ## page_start.gd: close_sub()
var _top := 0
var _refund_t := 0.0
var _msg := ""
var _msg_t := 0.0
var _msg_good := false
var _bought_t := 0.0 # the bought row's flash


func open() -> void:
	_top = 0
	_refund_t = 0.0
	_msg = ""
	_msg_t = 0.0


func step(delta: float) -> void:
	_refund_t = maxf(_refund_t - delta, 0.0)
	_msg_t = maxf(_msg_t - delta, 0.0)
	_bought_t = maxf(_bought_t - delta, 0.0)


func hit(p: Vector2) -> int:
	if p.x < 14.0 or p.x > 306.0:
		return -1
	var i := int(floorf((p.y - TOP_Y + 2.0) / ROW_H))
	if i < 0 or i >= SHOWN or _top + i >= SHOP.STALL.size():
		return -1
	return _top + i


func key(k: String, mouse: Vector2) -> void:
	var n := SHOP.STALL.size()
	match k:
		"dash":
			game.start()
		"back":
			run.fx.play("ui_back", 0.0)
			start_page.close_sub()
		"up", "down":
			screens.sel = (screens.sel + (1 if k == "down" else -1) + n) % n
			_scroll()
			run.fx.play("ui_move", 0.0)
		"accept":
			_buy(screens.sel)
		"click":
			var h := hit(mouse)
			if h >= 0:
				if h == screens.sel:
					_buy(h)
				else:
					screens.sel = h
					run.fx.play("ui_move", 0.0)
		"restart":
			_refund()


func _scroll() -> void:
	if screens.sel < _top:
		_top = screens.sel
	elif screens.sel >= _top + SHOWN:
		_top = screens.sel - SHOWN + 1


func _say(text: String, good: bool) -> void:
	_msg = text
	_msg_good = good
	_msg_t = MSG_SECS


func _buy(i: int) -> void:
	var id: String = SHOP.STALL[i]["id"]
	if not SHOP.open(id) or SHOP.rank(id) >= SHOP.max_rank(id):
		run.fx.play("ui_back", 0.0)
		return
	if SHOP.buy(id):
		_bought_t = 0.3
		run.fx.play("shard_tally", 0.0)
		_msg_t = 0.0
	else:
		run.fx.play("ui_back", 0.0)
		_say(LxStrings.fmt("ARCADE_M_STALL_NEED", [SHOP.price(id) - SHOP.gold()]), false)


func _refund() -> void:
	if SHOP.spent() <= 0:
		run.fx.play("ui_back", 0.0)
		return
	if _refund_t <= 0.0:
		_refund_t = REFUND_WINDOW
		_say(LxStrings.fmt("ARCADE_M_STALL_REFUND_ASK", [SHOP.spent()]), false)
		run.fx.play("ui_move", 0.0)
		return
	_refund_t = 0.0
	var back := SHOP.refund_all()
	_say(LxStrings.fmt("ARCADE_M_STALL_REFUNDED", [back]), true)
	run.fx.play("ui_confirm", 0.0)


func draw(ci: Node2D) -> void:
	screens.dim(0.78)
	LxPixelFont.draw_centered(ci, LxStrings.text("ARCADE_M_STALL_TITLE"), VIEW.x * 0.5, 6.0, c("gold"), 2)
	DRAW.bank(ci, SHOP.gold(), 314.0 + (LxView.pad() if LxView.look else 0.0), 4.0 - LxView.pad_y())
	var n := SHOP.STALL.size()
	for i in range(_top, mini(_top + SHOWN, n)):
		_row(ci, i, TOP_Y + float(i - _top) * ROW_H)
	if _top > 0:
		DRAW.vert(ci, VIEW.x * 0.5, TOP_Y - 6.0, -1)
	if _top + SHOWN < n:
		DRAW.vert(ci, VIEW.x * 0.5, TOP_Y + float(SHOWN) * ROW_H, 1)
	var id: String = SHOP.STALL[screens.sel]["id"]
	var line := LxStrings.text(SHOP.LINES[id])
	var col := "cream"
	if not SHOP.open(id):
		line = LxStrings.fmt("ARCADE_M_STALL_LOCKED_L", [ACH.cond_text(SHOP.row(id)["unlock"])])
		col = "stone"
	LxPixelFont.draw_centered(ci, line, VIEW.x * 0.5, 140.0, c(col))
	var status := LxStrings.fmt("ARCADE_M_STALL_SPENT", [SHOP.spent()])
	var scol := "stone"
	if _msg_t > 0.0:
		status = _msg
		scol = "gold" if _msg_good else "coral"
	LxPixelFont.draw_centered(ci, status, VIEW.x * 0.5, 151.0, c(scol))
	LxPixelFont.draw_centered(ci, LxStrings.text("ARCADE_M_STALL_HINT"), VIEW.x * 0.5, 166.0, c("mauve"))


func _row(ci: Node2D, i: int, y: float) -> void:
	var id: String = SHOP.STALL[i]["id"]
	var on: bool = i == screens.sel
	var open_now := SHOP.open(id)
	if on:
		var fill := "plum" if _bought_t > 0.0 else "dusk"
		ci.draw_rect(Rect2(14.0, y - 2.0, 292.0, 9.0), c(fill))
		ci.draw_rect(Rect2(14.0, y - 2.0, 1.0, 9.0), c("gold"))
	if not open_now:
		DRAW.lock(ci, Vector2(18.0, y))
		LxPixelFont.draw(ci, LxStrings.text(SHOP.NAMES[id]), Vector2(26.0, y), c("mauve"))
		return
	LxPixelFont.draw(ci, LxStrings.text(SHOP.NAMES[id]), Vector2(26.0, y), c("gold" if on else "cream"))
	var r := SHOP.rank(id)
	var mx := SHOP.max_rank(id)
	DRAW.pips(ci, Vector2(150.0, y), r, mx)
	if r >= mx:
		LxPixelFont.draw_right(ci, LxStrings.text("ARCADE_M_STALL_MAX"), 302.0, y, c("lime"))
		return
	var p := SHOP.price(id)
	LxPixelFont.draw_right(ci, str(p), 294.0, y, c("cream" if SHOP.gold() >= p else "mauve"))
	DRAW.coin(ci, Vector2(297.0, y))
