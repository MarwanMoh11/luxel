extends "res://luxel/arcade/ui/arcade_page.gd"
## The results (META, ARCADE_VS_SPEC.md 4.7): THE NIGHT TOOK YOU or YOU SAW THE DAWN, the score rolls up, NEW BEST
## or the best. A night that makes the high-score table then shows NEW HIGH SCORE with its rank and asks for three
## initials (typed on a keyboard, or up/down and left/right on keys and pads, or the arrows and OK by mouse and
## finger); the night is already in the table under the last initials (arcade_game.gd), so leaving or playing again
## keeps it with the initials as they stand. Then the gold earned counts up into the bank, each new achievement
## slides in, and the right panel turns to the table, this night's row lit (left/right flip the panel). Left: TIME,
## LEVEL, KILLS, BEST COMBO, CHESTS, and +N SHARDS FOR BELL ISLE for a night started from the island's booth.
## A death ends the visit (ARCWALK, Marwan 2026-12-17: "after the person dies within the arcade, it exits them out of
## the arcade, and then they get their shards. If they want to play, they have to stand up next to the arcade and play
## again"): no AGAIN here. After the guard any confirm (Space, Enter, R, Esc, a click off the panel) leaves, back to
## Bell Isle's booth (the shards burst out there) or to the title; left alone the card leaves by itself after AUTO_LEAVE
## s once the count is done (a draining line shows it), never while initials are being entered.
## screens.result: run.summary() + "meta" (gold, bank, unlocked, next), "hs" (rank, id), "payout" (shards, full),
## "character", "origin".

const ACH := preload("res://luxel/arcade/meta/achievements.gd")
const SCORES := preload("res://luxel/arcade/meta/high_scores.gd")
const DRAW := preload("res://luxel/arcade/ui/meta_draw.gd")
const HS := preload("res://luxel/arcade/ui/hs_draw.gd")

const VIEW := Vector2(320.0, 180.0)
const GOLD_MAX_SECS := 0.8 # the count-up never takes longer
const GOLD_MIN_SECS := 0.25
const TICK_GOLD := 5 # a coin tick per this much gold
const TICK_GAP := 0.05 # s between ticks at most (a long count ticks less often)
const UNLOCK_GAP := 0.6 # s between unlocks sliding in
const UNLOCK_SLIDE := 0.25 # s one takes to slide in
const UNLOCK_LINES := 3 # lines shown; more read "+N MORE IN RECORDS"
const TABLE_AFTER := 1.6 # s after the last unlock the panel turns to the table
const PANEL_X := 172.0
const PANEL_R := 306.0
const LETTER_X: Array[float] = [222.0, 236.0, 250.0] # the initials' left edges (scale 3)
const LETTER_Y := 92.0
const OK_RECT := Rect2(225.0, 121.0, 30.0, 11.0)
const BURST_SECS := 1.1
const AUTO_LEAVE := 14.0 # s after the count is done (initials entered) the card leaves by itself
const INPUT := preload("res://luxel/arcade/arcade_input.gd")

var entering := false ## the initials are being entered
var letters := "AAA"
var slot := 0 ## the initial being changed
var panel := "gold" ## the right panel: "gold" (bank and unlocks) or "table"
var _roll := 0.0
var _gold_t := -1.0 # s since the gold count began (-1 = not yet)
var _gold_shown := 0.0
var _last_tick := -1
var _tick_gap := 0.0
var _unlock_t := -1.0 # s since the unlocks began (-1 = not yet)
var _shown_unlocks := 0
var _burst_t := -1.0 # s since the high score's burst began
var _flipped := false # the player turned the panel themselves
var _done_t := 0.0 # s since the initials were done (or since the score settled with none to enter)


func open() -> void:
	_roll = 0.0
	_gold_t = -1.0
	_gold_shown = 0.0
	_last_tick = 0
	_tick_gap = 0.0
	_unlock_t = -1.0
	_shown_unlocks = 0
	_burst_t = -1.0
	_flipped = false
	_done_t = 0.0
	panel = "gold"
	entering = _rank() > 0
	letters = SCORES.last_initials()
	slot = 0


func _meta() -> Dictionary:
	return screens.result.get("meta", {})


func _rank() -> int:
	return int((screens.result.get("hs", {}) as Dictionary).get("rank", 0))


func _row_id() -> int:
	return int((screens.result.get("hs", {}) as Dictionary).get("id", -1))


func _earned() -> int:
	return int(_meta().get("gold", 0))


func _unlocks() -> Array:
	return _meta().get("unlocked", [])


func step(delta: float) -> void:
	var target := float(screens.result.get("score", 0))
	_roll = minf(target, _roll + maxf((target - _roll) * 6.0 * delta, target * delta * 0.6) + 1.0)
	if _burst_t >= 0.0:
		_burst_t += delta
	if _roll < target:
		return
	if entering:
		_done_t = 0.0
		if _burst_t < 0.0:
			_burst_t = 0.0
			run.fx.play("hub_medal_gold", 0.0)
	else:
		_done_t += delta
		if _done_t >= AUTO_LEAVE and not bool(game.call("leaving")):
			game.leave() # left alone, the card goes back by itself
	var earned := _earned()
	if _gold_t < 0.0:
		_gold_t = 0.0
	_gold_t += delta
	var secs := clampf(float(earned) / 150.0, GOLD_MIN_SECS, GOLD_MAX_SECS)
	_gold_shown = float(earned) * clampf(_gold_t / secs, 0.0, 1.0)
	_tick_gap = maxf(_tick_gap - delta, 0.0)
	var ticks := int(_gold_shown) / TICK_GOLD
	if ticks > _last_tick and _tick_gap <= 0.0:
		_last_tick = ticks
		_tick_gap = TICK_GAP
		run.fx.play("coin" if run.fx.has_sound("coin") else "ui_move", 0.03, 1.0 + 0.004 * float(mini(ticks, 100)))
	if _gold_t < secs + 0.25:
		return
	if _unlock_t < 0.0:
		_unlock_t = 0.0
	_unlock_t += delta
	var due := mini(int(_unlock_t / UNLOCK_GAP) + 1, _unlocks().size())
	while _shown_unlocks < due:
		_shown_unlocks += 1
		run.fx.play("hub_medal_gold" if _shown_unlocks == 1 else "shard_tally", 0.0)
	var settled := float(_unlocks().size()) * UNLOCK_GAP + TABLE_AFTER
	if not _flipped and panel == "gold" and _unlock_t >= settled and _done_t >= TABLE_AFTER:
		panel = "table"


## Where leaving goes from this card: Bell Isle's booth (a paid origin) or the title.
func _to_isle() -> bool:
	return str(screens.result.get("origin", "title")) != "title"


# ---- input ----

func hit(p: Vector2) -> int:
	if not entering:
		return -1
	for i in 3:
		var x := LETTER_X[i]
		if LxTouchUi.on() and absf(p.x - x - 4.5) < 7.0 and p.y >= LETTER_Y - 14.0 and p.y < LETTER_Y + 27.0:
			if p.y < LETTER_Y: return i * 3
			if p.y >= LETTER_Y + 14.0: return i * 3 + 2
			return i * 3 + 1
		if Rect2(x - 2.0, LETTER_Y - 9.0, 13.0, 8.0).has_point(p):
			return i * 3
		if Rect2(x - 2.0, LETTER_Y - 1.0, 13.0, 17.0).has_point(p):
			return i * 3 + 1
		if Rect2(x - 2.0, LETTER_Y + 16.0, 13.0, 8.0).has_point(p):
			return i * 3 + 2
	if OK_RECT.grow(2.0).has_point(p):
		return 9
	return -1


func key(k: String, mouse: Vector2) -> void:
	if entering:
		_entry_key(k, mouse)
		return
	match k:
		"accept", "restart", "dash", "back":
			game.leave()
		"left", "right":
			panel = "table" if panel == "gold" else "gold"
			_flipped = true
			run.fx.play("ui_move", 0.0)
		"click":
			if Rect2(PANEL_X - 4.0, 62.0, PANEL_R - PANEL_X + 8.0, 80.0).has_point(mouse):
				panel = "table" if panel == "gold" else "gold"
				_flipped = true
				run.fx.play("ui_move", 0.0)
			else:
				game.leave()


func _entry_key(k: String, mouse: Vector2) -> void:
	match k:
		"up", "down":
			_turn(slot, 1 if k == "up" else -1)
		"left":
			slot = maxi(slot - 1, 0)
			run.fx.play("ui_move", 0.0)
		"right":
			slot = mini(slot + 1, 2)
			run.fx.play("ui_move", 0.0)
		"skip":
			slot = maxi(slot - 1, 0)
			run.fx.play("ui_back", 0.0)
		"accept", "dash":
			if slot < 2:
				slot += 1
				run.fx.play("ui_confirm", 0.0)
			else:
				finish_entry()
		"restart":
			finish_entry()
			game.leave()
		"back":
			finish_entry()
			game.leave()
		"click":
			var h := hit(mouse)
			if h == 9:
				finish_entry()
			elif h >= 0:
				slot = h / 3
				if h % 3 != 1:
					_turn(slot, 1 if h % 3 == 0 else -1)
				else:
					run.fx.play("ui_move", 0.0)


## A typed letter (arcade_game.gd _typed): sets the initial and moves on; true if it was taken.
func type_letter(ch: String) -> bool:
	if not entering or screens.elapsed < 0.1:
		return false
	letters = letters.substr(0, slot) + ch + letters.substr(slot + 1)
	run.fx.play("ui_move", 0.0, 1.0 + 0.1 * float(slot))
	if slot < 2:
		slot += 1
	return true


func _turn(i: int, dir: int) -> void:
	var at := SCORES.LETTERS.find(letters[i])
	var ch := SCORES.LETTERS[(at + dir + SCORES.LETTERS.length()) % SCORES.LETTERS.length()]
	letters = letters.substr(0, i) + ch + letters.substr(i + 1)
	run.fx.play("ui_move", 0.0, 1.0 + 0.05 * float(dir))


## The initials are done: they go on this night's row and the results carry on.
func finish_entry() -> void:
	if not entering:
		return
	entering = false
	SCORES.set_initials(_row_id(), letters)
	_burst_t = 0.0
	run.fx.play("hub_medal_gold", 0.0)


# ---- drawing ----

func draw(ci: Node2D) -> void:
	var result: Dictionary = screens.result
	screens.dim(0.6)
	var won := bool(result.get("won", false))
	LxPixelFont.draw_centered(ci, LxStrings.text("ARCADE_M_DAWN" if won else "ARCADE_OVER"), VIEW.x * 0.5, 8.0,
		c("gold" if won else "coral"), 2)
	LxPixelFont.draw_centered(ci, str(int(_roll)), VIEW.x * 0.5, 22.0, c("cream"), 4)
	var done := _roll >= float(result.get("score", 0))
	if _rank() > 0 and done:
		_hs_banner(ci)
	elif bool(result.get("new_best", false)) and done:
		if screens.blink():
			LxPixelFont.draw_centered(ci, LxStrings.text("ARCADE_NEW_BEST"), VIEW.x * 0.5, 46.0, c("gold"), 2)
	else:
		LxPixelFont.draw_centered(ci, LxStrings.fmt("ARCADE_BEST", [int(screens.record.get("best_score", 0))]),
			VIEW.x * 0.5, 48.0, c("stone"))
	_rows(ci, result)
	ci.draw_rect(Rect2(160.0, 62.0, 1.0, 74.0), c("dusk"))
	if entering:
		_entry(ci)
	elif panel == "table":
		HS.table(ci, PANEL_X, PANEL_R, 62.0, 7.0, _row_id(), screens.elapsed)
	else:
		_gold(ci)
		_unlock_lines(ci)
	if _burst_t >= 0.0:
		HS.sparks(ci, Vector2(VIEW.x * 0.5, 50.0), _burst_t, BURST_SECS)
	if entering:
		LxPixelFont.draw_centered(ci, LxStrings.text("ARCADE_HS_ENTER_HINT"), VIEW.x * 0.5, 166.0, c("mauve"))
		return
	# the only way on: back where the arcade was opened; to play again, open it there again
	var back := LxStrings.fmt("ARCADE_TO_ISLE" if _to_isle() else "ARCADE_TO_TITLE", [INPUT.ok_cap()])
	var on: bool = screens.elapsed > 0.8
	LxPixelFont.draw_centered(ci, back, VIEW.x * 0.5, 146.0, c("gold" if on and screens.blink() else "apricot"))
	LxPixelFont.draw_centered(ci, LxStrings.text("ARCADE_AGAIN_BOOTH" if _to_isle() else "ARCADE_AGAIN_TITLE"),
		VIEW.x * 0.5, 156.0, c("stone"))
	if _done_t > 0.0: # the card leaves by itself: a line drains under the way back
		var w := roundf(120.0 * clampf(1.0 - _done_t / AUTO_LEAVE, 0.0, 1.0))
		ci.draw_rect(Rect2(VIEW.x * 0.5 - 60.0, 166.0, 120.0, 2.0), c("night"))
		ci.draw_rect(Rect2(VIEW.x * 0.5 - 60.0, 166.0, w, 2.0), c("mauve"))


## NEW HIGH SCORE in cycling palette colours, the rank under it.
func _hs_banner(ci: Node2D) -> void:
	var cols := ["gold", "apricot", "coral", "rose", "cream"]
	var k := 0 if LxHudFx.flash_reduced() else int(screens.elapsed * 10.0) % cols.size()
	LxPixelFont.draw_centered(ci, LxStrings.text("ARCADE_HS_NEW"), VIEW.x * 0.5, 44.0, c(cols[k]), 2)
	LxPixelFont.draw_centered(ci, LxStrings.fmt("ARCADE_HS_RANK", [_rank()]), VIEW.x * 0.5, 55.0, c("gold"))


func _entry(ci: Node2D) -> void:
	LxPixelFont.draw_centered(ci, LxStrings.text("ARCADE_HS_INITIALS"), 240.0, 66.0, c("stone"))
	for i in 3:
		var x := LETTER_X[i]
		var on := i == slot
		var col := "gold" if on else "cream"
		if on and not screens.blink():
			col = "apricot"
		DRAW.vert(ci, x + 4.0, LETTER_Y - 7.0, -1, "gold" if on else "mauve")
		LxPixelFont.draw(ci, letters[i], Vector2(x, LETTER_Y), c(col), 3)
		DRAW.vert(ci, x + 4.0, LETTER_Y + 18.0, 1, "gold" if on else "mauve")
		if on:
			ci.draw_rect(Rect2(x - 1.0, LETTER_Y + 16.0, 11.0, 1.0), c("gold"))
	var r := OK_RECT
	ci.draw_rect(r, c("void"))
	ci.draw_rect(r.grow(-1.0), c("dusk" if slot < 2 else "plum"))
	LxPixelFont.draw_centered(ci, LxStrings.text("ARCADE_HS_OK"), r.get_center().x, r.position.y + 3.0,
		c("gold" if slot == 2 else "cream"))


func _rows(ci: Node2D, result: Dictionary) -> void:
	var chests: Variant = result.get("chests", 0)
	var rows := [
		[LxStrings.text("ARCADE_ROW_TIME"), LxStrings.format_time(float(result.get("time", 0.0)))],
		[LxStrings.text("ARCADE_ROW_LEVEL"), str(int(result.get("level", 1)))],
		[LxStrings.text("ARCADE_ROW_KILLS"), str(int(result.get("kills", 0)))],
		[LxStrings.text("ARCADE_ROW_COMBO"), str(int(result.get("combo", 0)))],
		[LxStrings.text("ARCADE_M_ROW_CHESTS"), str((chests as Array).size() if chests is Array else int(chests))],
	]
	var y := 64.0
	for row: Array in rows:
		LxPixelFont.draw(ci, str(row[0]), Vector2(24.0, y), c("stone"))
		LxPixelFont.draw_right(ci, str(row[1]), 148.0, y, c("cream"))
		y += 9.0
	_payout(ci, y + 4.0)


## +N SHARDS FOR BELL ISLE (only a night started from the island's booth).
func _payout(ci: Node2D, y: float) -> void:
	var pay: Dictionary = screens.result.get("payout", {})
	if not LxArcadePayout.pays(str(screens.result.get("origin", "title"))):
		return
	var n := int(pay.get("shards", 0))
	var text := LxStrings.fmt("ARCADE_PAY_LINE", [n])
	LxPixelFont.draw(ci, text, Vector2(24.0, y), c("gold" if n > 0 else "stone"))
	_shard(ci, Vector2(17.0, y))
	if bool(pay.get("full", false)):
		LxPixelFont.draw(ci, LxStrings.text("ARCADE_PAY_FULL"), Vector2(24.0, y + 9.0), c("stone"))


## A 5x5 shard (the main game's coin of light) with its top-left at `p`.
func _shard(ci: Node2D, p: Vector2) -> void:
	var o := p.round()
	ci.draw_rect(Rect2(o + Vector2(2, 0), Vector2(1, 5)), c("night"))
	ci.draw_rect(Rect2(o + Vector2(1, 1), Vector2(3, 3)), c("night"))
	ci.draw_rect(Rect2(o + Vector2(2, 1), Vector2(1, 3)), c("ice"))
	ci.draw_rect(Rect2(o + Vector2(1, 2), Vector2(3, 1)), c("sky"))
	ci.draw_rect(Rect2(o + Vector2(2, 2), Vector2(1, 1)), c("cream"))


func _gold(ci: Node2D) -> void:
	var meta := _meta()
	if meta.is_empty():
		return
	LxPixelFont.draw(ci, LxStrings.text("ARCADE_M_GOLD"), Vector2(PANEL_X, 66.0), c("stone"))
	var plus := "+" + str(int(_gold_shown))
	LxPixelFont.draw_right(ci, plus, PANEL_R, 64.0, c("gold"), 2)
	var bank := int(meta.get("bank", 0)) - _earned() + int(_gold_shown)
	var text := LxStrings.fmt("ARCADE_M_BANK", [bank])
	LxPixelFont.draw_right(ci, text, PANEL_R, 78.0, c("cream"))
	DRAW.coin(ci, Vector2(PANEL_R - float(LxPixelFont.width(text)) - 7.0, 78.0))


func _unlock_lines(ci: Node2D) -> void:
	var list := _unlocks()
	if _unlock_t < 0.0:
		return
	if not list.is_empty():
		LxPixelFont.draw(ci, LxStrings.text("ARCADE_M_UNLOCKED"), Vector2(PANEL_X, 90.0), c("mauve"))
	var lines := mini(_shown_unlocks, UNLOCK_LINES)
	var more := list.size() - UNLOCK_LINES + 1 if list.size() > UNLOCK_LINES else 0
	for i in lines:
		var y := 99.0 + float(i) * 9.0
		var age := _unlock_t - float(i) * UNLOCK_GAP
		var slide := roundf(30.0 * (1.0 - clampf(age / UNLOCK_SLIDE, 0.0, 1.0)))
		var text := ACH.reward_text(str(list[i]))
		var col := "gold"
		if more > 0 and i == UNLOCK_LINES - 1:
			text = LxStrings.fmt("ARCADE_M_MORE", [more])
			col = "stone"
		LxPixelFont.draw(ci, text, Vector2(PANEL_X + slide, y), c(col))
	var all_in := _shown_unlocks >= list.size() and _unlock_t >= float(list.size()) * UNLOCK_GAP
	var nxt := str(_meta().get("next", ""))
	if all_in and nxt != "":
		LxPixelFont.draw_centered(ci, LxStrings.fmt("ARCADE_M_NEXT", [ACH.cond_text(nxt)]), VIEW.x * 0.5, 136.0,
			c("stone"))
