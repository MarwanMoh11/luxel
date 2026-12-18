extends "res://luxel/arcade/ui/arcade_page.gd"
## The pause card (owned by INTEGRATE): RESUME, RESTART, LEAVE.

const VIEW := Vector2(320.0, 180.0)
const ITEMS: Array[String] = ["ARCADE_RESUME", "ARCADE_RESTART", "ARCADE_LEAVE"]


func hit(p: Vector2) -> int:
	for i in ITEMS.size():
		if item_rect(i).has_point(p):
			return i
	return -1


func item_rect(i: int) -> Rect2:
	return Rect2(110.0, 72.0 + i * 20.0, 100.0, 15.0)


func key(k: String, mouse: Vector2) -> void:
	if k == "back" or k == "pause":
		game.pause(false)
	elif k == "restart":
		game.start()
	elif k == "up" or k == "down":
		screens.sel = (screens.sel + (1 if k == "down" else -1) + 3) % 3
		run.fx.play("ui_move", 0.0)
	elif k == "accept" or (k == "click" and hit(mouse) >= 0):
		var i: int = screens.sel if k == "accept" else hit(mouse)
		run.fx.play("ui_confirm", 0.0)
		match i:
			0:
				game.pause(false)
			1:
				game.start()
			2:
				game.leave()


func draw(ci: Node2D) -> void:
	screens.dim(0.6)
	LxPixelFont.draw_centered(ci, LxStrings.text("ARCADE_PAUSED"), VIEW.x * 0.5, 44.0, c("cream"), 2)
	for i in ITEMS.size():
		var r := item_rect(i)
		var on: bool = i == screens.sel
		LxPixelFont.draw_panel(ci, r, "plum" if on else "dusk", "gold" if on else "mauve", "night")
		LxPixelFont.draw_centered(ci, LxStrings.text(ITEMS[i]), r.get_center().x, r.position.y + 5.0,
			c("gold" if on else "cream"))
	screens.leave_tag(ci, Vector2(LxArcade.screen_rect(ci).position.x + 8.0, 168.0 + LxView.pad_y()))
