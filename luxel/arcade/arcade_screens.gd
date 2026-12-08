extends Node2D
## The arcade's cards over the night (320x180): the start card (LUXEL in luxels, the best record, how to play), the
## pick of three powers on a level-up, the pause card and the results with the score rolling up and NEW BEST.
## arcade_game.gd owns the flow and the input; this only draws what `mode` says, and answers where the cards are
## for the mouse.

enum Mode { NONE, START, PICK, PAUSE, OVER }

const VIEW := Vector2(320.0, 180.0)
const CARD := Vector2(92.0, 96.0)
const CARD_Y := 46.0
const CARD_GAP := 8.0
const PAUSE_ITEMS: Array[String] = ["ARCADE_RESUME", "ARCADE_RESTART", "ARCADE_LEAVE"]

var run ## arcade_run.gd
var mode: int = Mode.NONE
var sel := 0 ## the highlighted card or item
var record := {} ## the best record (LxArcade.record())
var result := {} ## the run just ended (run.summary()) + "new_best"
var elapsed := 0.0 ## seconds since the card opened
var _roll := 0.0


func setup(r) -> void:
	run = r


func open(m: int) -> void:
	mode = m
	sel = 1 if m == Mode.PICK else 0
	elapsed = 0.0
	_roll = 0.0
	visible = m != Mode.NONE
	queue_redraw()


func _process(delta: float) -> void:
	if mode == Mode.NONE:
		return
	elapsed += delta
	if mode == Mode.OVER:
		var target := float(result.get("score", 0))
		_roll = minf(target, _roll + maxf((target - _roll) * 6.0 * delta, target * delta * 0.6) + 1.0)
	queue_redraw()


## The card under screen point `p` (0-2) on the pick, else the pause item; -1 = none.
func hit(p: Vector2) -> int:
	if mode == Mode.PICK:
		for i in run.cards.size():
			if card_rect(i).has_point(p):
				return i
	elif mode == Mode.PAUSE:
		for i in PAUSE_ITEMS.size():
			if item_rect(i).has_point(p):
				return i
	return -1


func card_rect(i: int) -> Rect2:
	var n: int = maxi(run.cards.size(), 1)
	var w := n * CARD.x + (n - 1) * CARD_GAP
	return Rect2(Vector2(roundf((VIEW.x - w) * 0.5) + i * (CARD.x + CARD_GAP), CARD_Y), CARD)


func item_rect(i: int) -> Rect2:
	return Rect2(110.0, 72.0 + i * 20.0, 100.0, 15.0)


func _c(name: String) -> Color:
	return LxPalette.PAL[name]


func _draw() -> void:
	match mode:
		Mode.START:
			_draw_start()
		Mode.PICK:
			_draw_pick()
		Mode.PAUSE:
			_draw_pause()
		Mode.OVER:
			_draw_over()


func _dim(a: float) -> void:
	var c := _c("void")
	c.a = a
	draw_rect(Rect2(Vector2.ZERO, VIEW), c)


func _blink() -> bool:
	return LxHudFx.flash_reduced() or fmod(elapsed, 1.2) < 0.8


func _draw_start() -> void:
	_dim(0.55)
	var word := LxStrings.text("ARCADE_WORDMARK")
	LxLuxels.draw_wordmark(self, word, VIEW.x * 0.5, 18.0, elapsed)
	var sub_p := clampf((elapsed - LxLuxels.intro_duration(word)) / 0.4, 0.0, 1.0)
	LxPixelFont.draw_faded(self, LxStrings.text("ARCADE_SUBTITLE"), Vector2(VIEW.x * 0.5, 52.0), sub_p, "apricot", 1,
		HORIZONTAL_ALIGNMENT_CENTER)
	var best := int(record.get("best_score", 0))
	if best > 0:
		LxPixelFont.draw_centered(self, LxStrings.fmt("ARCADE_BEST", [best]), VIEW.x * 0.5, 70.0, _c("gold"), 2)
		LxPixelFont.draw_centered(self, LxStrings.fmt("ARCADE_BEST_LINE", [LxStrings.format_time(float(record.get("best_time", 0.0))),
			int(record.get("best_combo", 0))]), VIEW.x * 0.5, 84.0, _c("stone"))
	else:
		LxPixelFont.draw_centered(self, LxStrings.text("ARCADE_FIRST"), VIEW.x * 0.5, 76.0, _c("stone"))
	var y := 104.0
	for key: String in ["ARCADE_HOW_1", "ARCADE_HOW_2", "ARCADE_HOW_3"]:
		LxPixelFont.draw_centered(self, LxStrings.text(key), VIEW.x * 0.5, y, _c("cream"))
		y += 9.0
	if _blink():
		LxPixelFont.draw_centered(self, LxStrings.text("ARCADE_START"), VIEW.x * 0.5, 146.0, _c("gold"), 2)
	LxPixelFont.draw_centered(self, LxStrings.text("ARCADE_LEAVE_HINT"), VIEW.x * 0.5, 166.0, _c("mauve"))


func _draw_pick() -> void:
	_dim(0.45)
	LxPixelFont.draw_centered(self, LxStrings.fmt("ARCADE_PICK_TITLE", [run.prog.level]), VIEW.x * 0.5, 30.0, _c("gold"), 2)
	var powers = run.powers
	for i in run.cards.size():
		var id: String = run.cards[i]
		var r := card_rect(i)
		var on: bool = i == sel
		var rare: bool = powers.is_rare(id)
		var lift := -3.0 if on else 0.0
		r.position.y += lift
		LxPixelFont.draw_panel(self, r, "plum" if on else "dusk", "gold" if (on or rare) else "mauve", "night")
		LxPixelFont.draw(self, str(i + 1), r.position + Vector2(4, 4), _c("gold" if on else "stone"))
		if powers.is_new(id):
			LxPixelFont.draw_right(self, LxStrings.text("ARCADE_NEW"), r.end.x - 4.0, r.position.y + 4.0, _c("lime"))
		elif rare:
			LxPixelFont.draw_right(self, LxStrings.text("ARCADE_RARE"), r.end.x - 4.0, r.position.y + 4.0, _c("gold"))
		_icon(id, r.position + Vector2(r.size.x * 0.5, 34.0), on)
		LxPixelFont.draw_centered(self, powers.title(id), r.get_center().x, r.position.y + 60.0, _c("cream" if on else "stone"))
		LxPixelFont.draw_centered(self, powers.line(id), r.get_center().x, r.position.y + 72.0, _c("gold" if on else "apricot"))
	if _blink():
		LxPixelFont.draw_centered(self, LxStrings.text("ARCADE_PICK_HINT"), VIEW.x * 0.5, 156.0, _c("mauve"))


func _draw_pause() -> void:
	_dim(0.6)
	LxPixelFont.draw_centered(self, LxStrings.text("ARCADE_PAUSED"), VIEW.x * 0.5, 44.0, _c("cream"), 2)
	for i in PAUSE_ITEMS.size():
		var r := item_rect(i)
		var on: bool = i == sel
		LxPixelFont.draw_panel(self, r, "plum" if on else "dusk", "gold" if on else "mauve", "night")
		LxPixelFont.draw_centered(self, LxStrings.text(PAUSE_ITEMS[i]), r.get_center().x, r.position.y + 5.0,
			_c("gold" if on else "cream"))


func _draw_over() -> void:
	_dim(0.6)
	LxPixelFont.draw_centered(self, LxStrings.text("ARCADE_OVER"), VIEW.x * 0.5, 20.0, _c("coral"), 2)
	LxPixelFont.draw_centered(self, str(int(_roll)), VIEW.x * 0.5, 40.0, _c("cream"), 4)
	var done := _roll >= float(result.get("score", 0))
	if bool(result.get("new_best", false)) and done:
		if _blink():
			LxPixelFont.draw_centered(self, LxStrings.text("ARCADE_NEW_BEST"), VIEW.x * 0.5, 66.0, _c("gold"), 2)
	else:
		LxPixelFont.draw_centered(self, LxStrings.fmt("ARCADE_BEST", [int(record.get("best_score", 0))]), VIEW.x * 0.5, 68.0,
			_c("stone"))
	var rows := [
		[LxStrings.text("ARCADE_ROW_TIME"), LxStrings.format_time(float(result.get("time", 0.0)))],
		[LxStrings.text("ARCADE_ROW_LEVEL"), str(int(result.get("level", 1)))],
		[LxStrings.text("ARCADE_ROW_KILLS"), str(int(result.get("kills", 0)))],
		[LxStrings.text("ARCADE_ROW_COMBO"), str(int(result.get("combo", 0)))],
	]
	var y := 88.0
	for row: Array in rows:
		LxPixelFont.draw(self, str(row[0]), Vector2(100.0, y), _c("stone"))
		LxPixelFont.draw_right(self, str(row[1]), 220.0, y, _c("cream"))
		y += 10.0
	if elapsed > 0.8 and _blink():
		LxPixelFont.draw_centered(self, LxStrings.text("ARCADE_AGAIN"), VIEW.x * 0.5, 140.0, _c("gold"), 2)
	LxPixelFont.draw_centered(self, LxStrings.text("ARCADE_LEAVE_HINT"), VIEW.x * 0.5, 162.0, _c("mauve"))


## A small picture of the power (Last Light colours, drawn in pixels), centred on `c`.
func _icon(id: String, c: Vector2, on: bool) -> void:
	c = c.round()
	var t := elapsed * (2.0 if on else 1.0)
	match id:
		"toll":
			draw_arc(c, 9.0, 0.0, TAU, 20, _c("gold"), 2.0)
			draw_arc(c, 13.0 + fmod(t * 6.0, 4.0), 0.0, TAU, 24, _c("apricot"), 1.0)
			draw_rect(Rect2(c - Vector2(2, 2), Vector2(4, 4)), _c("cream"))
		"flies":
			for k in 3:
				var p := c + Vector2.from_angle(t + k * TAU / 3.0) * 10.0
				draw_rect(Rect2(p.round() - Vector2(2, 2), Vector2(4, 4)), _c("lime"))
				draw_rect(Rect2(p.round() - Vector2(1, 1), Vector2(2, 2)), _c("cream"))
		"moon":
			draw_circle(c, 10.0, _c("sky"))
			draw_circle(c + Vector2(4, -3), 9.0, _c("dusk") if not on else _c("plum"))
		"wake":
			for k in 3:
				var y := c.y - 6.0 + k * 6.0
				for x in range(-12, 13, 2):
					draw_rect(Rect2(c.x + x, y + roundf(sin(x * 0.5 + t * 4.0 + k) * 2.0), 2, 1), _c("ice"))
		"prism":
			for k in 3:
				var a := -PI * 0.5 + (k - 1) * 0.45
				draw_line(c + Vector2(0, 10), c + Vector2(0, 10) + Vector2.from_angle(a) * 20.0,
					_c(["rose", "cream", "lime"][k]), 2.0)
		"needle":
			draw_line(c + Vector2(-14, 8), c + Vector2(14, -8), _c("cream"), 1.0)
			draw_rect(Rect2(c + Vector2(10, -11), Vector2(5, 5)), _c("gold"))
			draw_rect(Rect2(c + Vector2(-2, -2), Vector2(4, 4)), _c("sky"))
		"heart", "mend":
			for y in 6:
				for x in 7:
					if [".XX.XX.", "XXXXXXX", "XXXXXXX", ".XXXXX.", "..XXX..", "...X..."][y][x] == "X":
						draw_rect(Rect2(c + Vector2(x * 2 - 7, y * 2 - 6), Vector2(2, 2)), _c("coral"))
			if id == "mend":
				draw_rect(Rect2(c + Vector2(7, -10), Vector2(7, 2)), _c("lime"))
				draw_rect(Rect2(c + Vector2(9.5, -12.5), Vector2(2, 7)), _c("lime"))
		"wings":
			for k in 2:
				var x := c.x - 8.0 + k * 8.0
				draw_line(Vector2(x, c.y - 8), Vector2(x + 7, c.y), _c("apricot"), 2.0)
				draw_line(Vector2(x + 7, c.y), Vector2(x, c.y + 8), _c("apricot"), 2.0)
		"nova":
			for k in 8:
				var a := k * TAU / 8.0 + t * 0.5
				draw_line(c, c + Vector2.from_angle(a) * (8.0 if k % 2 else 14.0), _c("gold"), 1.0)
			draw_rect(Rect2(c - Vector2(3, 3), Vector2(6, 6)), _c("cream"))
