extends "res://luxel/arcade/ui/arcade_page.gd"
## The level-up pick (BUILDS, ARCADE_VS_SPEC.md 3.6): 3 cards (4 by luck) from run.cards, keys 1-4, arrows + Enter,
## or a click. Under them REROLL (R / pad Y), BANISH (B / pad LB, then a card) and SKIP (Backspace / pad Back), each
## with its charges left, clickable. Card faces: the item's icon, name, LV n or NEW, the next level's effect, and a
## weapon's evolution pair. Everything a card says comes from run.picker (the old picks too, before INTEGRATE).

const VIEW := Vector2(320.0, 180.0)
const CARD := Vector2(92.0, 96.0)
const CARD4 := Vector2(74.0, 96.0)
const CARD_Y := 44.0
const CARD_GAP := 8.0
const CARD4_GAP := 4.0
const BTN_Y := 146.0
const BTN := Vector2(64.0, 11.0)
const BTN_GAP := 6.0
const ICONS := preload("res://luxel/arcade/ui/item_icons.gd")
const BUTTONS: Array[String] = ["reroll", "banish", "skip"]


func open() -> void:
	screens.sel = mini(1, maxi(run.cards.size() - 1, 0))


func hit(p: Vector2) -> int:
	for i in run.cards.size():
		if card_rect(i).has_point(p):
			return i
	return -1


func card_rect(i: int) -> Rect2:
	var n: int = maxi(run.cards.size(), 1)
	var size := CARD4 if n >= 4 else CARD
	var gap := CARD4_GAP if n >= 4 else CARD_GAP
	var w := n * size.x + (n - 1) * gap
	return Rect2(Vector2(roundf((VIEW.x - w) * 0.5) + i * (size.x + gap), CARD_Y), size)


func button_rect(i: int) -> Rect2:
	var w := BUTTONS.size() * BTN.x + (BUTTONS.size() - 1) * BTN_GAP
	return Rect2(Vector2(roundf((VIEW.x - w) * 0.5) + i * (BTN.x + BTN_GAP), BTN_Y), BTN)


func key(k: String, mouse: Vector2) -> void:
	var picker = run.picker
	var n: int = run.cards.size()
	if k.begins_with("num"):
		_choose(int(k.substr(3)))
	elif k == "left" or k == "right":
		if n > 0:
			screens.sel = (screens.sel + (1 if k == "right" else -1) + n) % n
			run.fx.play("ui_move", 0.0)
	elif k == "accept":
		_choose(screens.sel)
	elif k == "restart":
		_press("reroll")
	elif k == "banish":
		_press("banish")
	elif k == "skip":
		_press("skip")
	elif k == "back" and picker.banish_mode:
		picker.banish_mode = false
		run.fx.play("ui_back", 0.0)
	elif k == "click":
		var h := hit(mouse)
		if h >= 0:
			_choose(h)
			return
		for i in BUTTONS.size():
			if button_rect(i).has_point(mouse):
				_press(BUTTONS[i])


func _choose(i: int) -> void:
	if i < 0 or i >= run.cards.size():
		return
	var picker = run.picker
	if picker.banish_mode:
		if picker.banish(i):
			run.fx.play("snuff", 0.0)
			screens.sel = mini(screens.sel, run.cards.size() - 1)
		return
	game.take(i)


func _press(which: String) -> void:
	var picker = run.picker
	if picker.charges(which) <= 0:
		run.fx.play("ui_back", 0.0)
		return
	match which:
		"reroll":
			if picker.reroll():
				run.fx.play("tab", 0.0)
				screens.sel = mini(screens.sel, run.cards.size() - 1)
		"banish":
			picker.banish_mode = not picker.banish_mode
			run.fx.play("ui_move", 0.0)
		"skip":
			if picker.skip():
				run.fx.play("ui_back", 0.0)
				game.skip_pick()


func draw(ci: Node2D) -> void:
	var picker = run.picker
	screens.dim(0.45)
	var banishing: bool = picker.banish_mode
	if banishing:
		LxPixelFont.draw_centered(ci, LxStrings.text("ARCADE_B_BANISH_ON"), VIEW.x * 0.5, 30.0, c("coral"), 1)
	else:
		LxPixelFont.draw_centered(ci, LxStrings.fmt("ARCADE_PICK_TITLE", [run.prog.level]), VIEW.x * 0.5, 28.0, c("gold"), 2)
	for i in run.cards.size():
		_draw_card(ci, i, banishing)
	for i in BUTTONS.size():
		_draw_button(ci, i, BUTTONS[i])
	if screens.blink():
		LxPixelFont.draw_centered(ci, LxStrings.text("ARCADE_PICK_HINT"), VIEW.x * 0.5, 166.0, c("mauve"))


func _draw_card(ci: Node2D, i: int, banishing: bool) -> void:
	var picker = run.picker
	var id: String = run.cards[i]
	var r := card_rect(i)
	var on: bool = i == screens.sel
	var rare: bool = picker.is_rare(id)
	r.position.y += -3.0 if on else 0.0
	var edge := "coral" if banishing and on else "gold" if (on or rare) else "mauve"
	LxPixelFont.draw_panel(ci, r, "plum" if on else "dusk", edge, "night")
	var mid := r.get_center().x
	LxPixelFont.draw(ci, str(i + 1), r.position + Vector2(4, 4), c("gold" if on else "stone"))
	if picker.is_new(id):
		LxPixelFont.draw_right(ci, LxStrings.text("ARCADE_NEW"), r.end.x - 4.0, r.position.y + 4.0, c("lime"))
	else:
		var lv: String = picker.level_label(id)
		if lv.is_empty() and rare:
			lv = LxStrings.text("ARCADE_RARE")
		LxPixelFont.draw_right(ci, lv, r.end.x - 4.0, r.position.y + 4.0, c("gold" if on else "apricot"))
	ICONS.draw_icon(ci, id, r.position + Vector2(r.size.x * 0.5, 31.0), on, screens.elapsed * (2.0 if on else 1.0))
	LxPixelFont.draw_centered(ci, picker.title(id), mid, r.position.y + 54.0, c("cream" if on else "stone"))
	var ls: Array[String] = picker.lines(id)
	for k in mini(ls.size(), 2):
		LxPixelFont.draw_centered(ci, ls[k], mid, r.position.y + 65.0 + k * 8.0, c("gold" if on else "apricot"))
	var pair: String = picker.pair_of(id)
	if not pair.is_empty():
		var at := Vector2(r.end.x - 15.0, r.end.y - 14.0)
		var owned: bool = run.build.owned(pair)
		LxPixelFont.draw_right(ci, "+", at.x - 2.0, at.y + 2.0, c("gold" if owned else "mauve"))
		ICONS.draw_small(ci, pair, at)
		if owned:
			ci.draw_rect(Rect2(at + Vector2(-1, -1), Vector2(11, 11)), c("gold"), false, 1.0)


func _draw_button(ci: Node2D, i: int, which: String) -> void:
	var r := button_rect(i)
	var n: int = run.picker.charges(which)
	var armed: bool = which == "banish" and run.picker.banish_mode
	var label: String = LxStrings.fmt({"reroll": "ARCADE_B_REROLL", "banish": "ARCADE_B_BANISH",
		"skip": "ARCADE_B_SKIP"}[which], [n])
	LxPixelFont.draw_panel(ci, r, "wine" if armed else "night", "coral" if armed else "gold" if n > 0 else "dusk", "void")
	LxPixelFont.draw_centered(ci, label, r.get_center().x, r.position.y + 3.0, c("cream" if n > 0 else "mauve"))
