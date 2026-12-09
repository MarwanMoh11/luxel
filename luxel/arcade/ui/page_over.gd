extends "res://luxel/arcade/ui/arcade_page.gd"
## The results (META, ARCADE_VS_SPEC.md 4.7): THE NIGHT TOOK YOU or YOU SAW THE DAWN, the score rolls up, NEW BEST
## or the best, then the gold earned counts up into the bank (a coin tick per 5 gold, 0.8 s at most), then each new
## achievement slides in, one per 0.6 s, with what it unlocked, then the next goal. Rows: TIME, LEVEL, KILLS, BEST
## COMBO, CHESTS. Space/Enter/R = again, Esc = leave. The meta numbers come from arcade_meta.gd end_run
## (screens.result["meta"]: gold, bank, unlocked, next).

const ACH := preload("res://luxel/arcade/meta/achievements.gd")
const DRAW := preload("res://luxel/arcade/ui/meta_draw.gd")

const VIEW := Vector2(320.0, 180.0)
const GOLD_MAX_SECS := 0.8 # the count-up never takes longer
const GOLD_MIN_SECS := 0.25
const TICK_GOLD := 5 # a coin tick per this much gold
const TICK_GAP := 0.05 # s between ticks at most (a long count ticks less often)
const UNLOCK_GAP := 0.6 # s between unlocks sliding in
const UNLOCK_SLIDE := 0.25 # s one takes to slide in
const UNLOCK_LINES := 3 # lines shown; more read "+N MORE IN RECORDS"
const PANEL_X := 172.0
const PANEL_R := 306.0

var _roll := 0.0
var _gold_t := -1.0 # s since the gold count began (-1 = not yet)
var _gold_shown := 0.0
var _last_tick := -1
var _tick_gap := 0.0
var _unlock_t := -1.0 # s since the unlocks began (-1 = not yet)
var _shown_unlocks := 0


func open() -> void:
	_roll = 0.0
	_gold_t = -1.0
	_gold_shown = 0.0
	_last_tick = 0
	_tick_gap = 0.0
	_unlock_t = -1.0
	_shown_unlocks = 0


func _meta() -> Dictionary:
	return screens.result.get("meta", {})


func _earned() -> int:
	return int(_meta().get("gold", 0))


func _unlocks() -> Array:
	return _meta().get("unlocked", [])


func step(delta: float) -> void:
	var target := float(screens.result.get("score", 0))
	_roll = minf(target, _roll + maxf((target - _roll) * 6.0 * delta, target * delta * 0.6) + 1.0)
	if _roll < target:
		return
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


func key(k: String, _mouse: Vector2) -> void:
	if k == "accept" or k == "restart" or k == "dash":
		game.start()
	elif k == "back":
		game.leave()


func draw(ci: Node2D) -> void:
	var result: Dictionary = screens.result
	screens.dim(0.6)
	var won := bool(result.get("won", false))
	LxPixelFont.draw_centered(ci, LxStrings.text("ARCADE_M_DAWN" if won else "ARCADE_OVER"), VIEW.x * 0.5, 12.0,
		c("gold" if won else "coral"), 2)
	LxPixelFont.draw_centered(ci, str(int(_roll)), VIEW.x * 0.5, 28.0, c("cream"), 4)
	var done := _roll >= float(result.get("score", 0))
	if bool(result.get("new_best", false)) and done:
		if screens.blink():
			LxPixelFont.draw_centered(ci, LxStrings.text("ARCADE_NEW_BEST"), VIEW.x * 0.5, 54.0, c("gold"), 2)
	else:
		LxPixelFont.draw_centered(ci, LxStrings.fmt("ARCADE_BEST", [int(screens.record.get("best_score", 0))]),
			VIEW.x * 0.5, 56.0, c("stone"))
	_rows(ci, result)
	ci.draw_rect(Rect2(160.0, 72.0, 1.0, 54.0), c("dusk"))
	_gold(ci)
	_unlock_lines(ci)
	if screens.elapsed > 0.8 and screens.blink():
		LxPixelFont.draw_centered(ci, LxStrings.text("ARCADE_AGAIN"), VIEW.x * 0.5, 146.0, c("gold"), 2)
	LxPixelFont.draw_centered(ci, LxStrings.text("ARCADE_LEAVE_HINT"), VIEW.x * 0.5, 166.0, c("mauve"))


func _rows(ci: Node2D, result: Dictionary) -> void:
	var chests: Variant = result.get("chests", 0)
	var rows := [
		[LxStrings.text("ARCADE_ROW_TIME"), LxStrings.format_time(float(result.get("time", 0.0)))],
		[LxStrings.text("ARCADE_ROW_LEVEL"), str(int(result.get("level", 1)))],
		[LxStrings.text("ARCADE_ROW_KILLS"), str(int(result.get("kills", 0)))],
		[LxStrings.text("ARCADE_ROW_COMBO"), str(int(result.get("combo", 0)))],
		[LxStrings.text("ARCADE_M_ROW_CHESTS"), str((chests as Array).size() if chests is Array else int(chests))],
	]
	var y := 74.0
	for row: Array in rows:
		LxPixelFont.draw(ci, str(row[0]), Vector2(24.0, y), c("stone"))
		LxPixelFont.draw_right(ci, str(row[1]), 148.0, y, c("cream"))
		y += 10.0


func _gold(ci: Node2D) -> void:
	var meta := _meta()
	if meta.is_empty():
		return
	LxPixelFont.draw(ci, LxStrings.text("ARCADE_M_GOLD"), Vector2(PANEL_X, 74.0), c("stone"))
	var plus := "+" + str(int(_gold_shown))
	LxPixelFont.draw_right(ci, plus, PANEL_R, 72.0, c("gold"), 2)
	var bank := int(meta.get("bank", 0)) - _earned() + int(_gold_shown)
	var text := LxStrings.fmt("ARCADE_M_BANK", [bank])
	LxPixelFont.draw_right(ci, text, PANEL_R, 86.0, c("cream"))
	DRAW.coin(ci, Vector2(PANEL_R - float(LxPixelFont.width(text)) - 7.0, 86.0))


func _unlock_lines(ci: Node2D) -> void:
	var list := _unlocks()
	if _unlock_t < 0.0:
		return
	if not list.is_empty():
		LxPixelFont.draw(ci, LxStrings.text("ARCADE_M_UNLOCKED"), Vector2(PANEL_X, 98.0), c("mauve"))
	var lines := mini(_shown_unlocks, UNLOCK_LINES)
	var more := list.size() - UNLOCK_LINES + 1 if list.size() > UNLOCK_LINES else 0
	for i in lines:
		var y := 107.0 + float(i) * 9.0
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
		LxPixelFont.draw_centered(ci, LxStrings.fmt("ARCADE_M_NEXT", [ACH.cond_text(nxt)]), VIEW.x * 0.5, 134.0,
			c("stone"))
