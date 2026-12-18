extends "res://luxel/arcade/ui/arcade_page.gd"
## The start card (META, ARCADE_VS_SPEC.md 4.6): LUXEL in luxels, the best record, the bank, and the menu PLAY,
## CHARACTER < name >, NIGHT < TO DAWN / MOONLESS > (once the dawn is seen), NUMBERS < ON / OFF >, STALL, RECORDS,
## LEAVE, and the high-score table at the right. Enter on CHARACTER opens the character picker (meta_chars.gd);
## left/right there step through the open ones. Space (dash) always plays at once (the checks press it here); Enter acts on the chosen row; Esc leaves (or
## goes back from a sub-page). CHARACTERS, STALL and RECORDS are sub-pages (meta_stall.gd, meta_records.gd) this page shows
## itself, so the screens host needs no new mode. The night watcher (meta/meta_watch.gd) is attached to the run here,
## once, since setup is the first time META sees the run.

const META := preload("res://luxel/arcade/meta/arcade_meta.gd")
const SHOP := preload("res://luxel/arcade/meta/meta_shop.gd")
const ACH := preload("res://luxel/arcade/meta/achievements.gd")
const CHARS := preload("res://luxel/arcade/meta/characters.gd")
const WATCH := preload("res://luxel/arcade/meta/meta_watch.gd")
const DRAW := preload("res://luxel/arcade/ui/meta_draw.gd")
const STALL_PAGE := preload("res://luxel/arcade/ui/meta_stall.gd")
const RECORDS_PAGE := preload("res://luxel/arcade/ui/meta_records.gd")
const CHARS_PAGE := preload("res://luxel/arcade/ui/meta_chars.gd")
const HS := preload("res://luxel/arcade/ui/hs_draw.gd")
const TABLE_X := 238.0
const TABLE_Y := 62.0

const VIEW := Vector2(320.0, 180.0)
const MENU_Y := 68.0
const ROW_H := 11.0
const LABELS := {"play": "ARCADE_M_PLAY", "character": "ARCADE_M_CHARACTER", "night": "ARCADE_M_NIGHT",
	"numbers": "ARCADE_M_NUMBERS", "stall": "ARCADE_M_STALL", "records": "ARCADE_M_RECORDS", "leave": "ARCADE_LEAVE"}

var watch: WATCH
var rows: Array[String] = []
var _sub = null # the sub-page showing (STALL or RECORDS), null = the menu
var _stall
var _records
var _chars
var _menu_sel := 0


func setup(s, g, r) -> void:
	super.setup(s, g, r)
	watch = WATCH.new()
	watch.attach(r)
	_stall = STALL_PAGE.new()
	_stall.setup(s, g, r)
	_stall.start_page = self
	_records = RECORDS_PAGE.new()
	_records.setup(s, g, r)
	_records.start_page = self
	_chars = CHARS_PAGE.new()
	_chars.setup(s, g, r)
	_chars.start_page = self


func open() -> void:
	_sub = null
	CHARS.sync_main_game() # a save that has seen the ending opens the Little Keeper for good
	_rows()
	watch.character_preview = META.character()


func _rows() -> void:
	rows = ["play", "character"]
	if META.moonless_open():
		rows.append("night")
	rows.append_array(["numbers", "stall", "records", "leave"])


func step(delta: float) -> void:
	if _sub != null:
		_sub.step(delta)


func hit(p: Vector2) -> int:
	if _sub != null:
		return _sub.hit(p)
	for i in rows.size():
		if _row_rect(i).has_point(p):
			return i
	return -1


func _row_rect(i: int) -> Rect2:
	return Rect2(60.0, MENU_Y + float(i) * ROW_H - 3.0, 200.0, ROW_H)


func key(k: String, mouse: Vector2) -> void:
	if _sub != null:
		_sub.key(k, mouse)
		return
	match k:
		"dash":
			game.start()
		"back":
			game.leave()
		"up", "down":
			screens.sel = (screens.sel + (1 if k == "down" else -1) + rows.size()) % rows.size()
			run.fx.play("ui_move", 0.0)
		"left", "right":
			_cycle(rows[screens.sel], -1 if k == "left" else 1)
		"accept":
			_act(screens.sel, 1)
		"click":
			var h := hit(mouse)
			if h >= 0:
				screens.sel = h
				_act(h, -1 if mouse.x < VIEW.x * 0.5 - 20.0 else 1)


func _act(i: int, dir: int) -> void:
	match rows[i]:
		"play":
			game.start()
		"stall":
			_open_sub(_stall)
		"records":
			_open_sub(_records)
		"character":
			_open_sub(_chars)
		"leave":
			game.leave()
		_:
			_cycle(rows[i], dir)


## Steps a value row (CHARACTER, NIGHT, NUMBERS) by `dir`.
func _cycle(row: String, dir: int) -> void:
	match row:
		"character":
			var ids := CHARS.ids_open()
			if ids.size() <= 1:
				run.fx.play("ui_back", 0.0)
				return
			var at := maxi(ids.find(META.character()), 0)
			META.set_character(ids[(at + dir + ids.size()) % ids.size()])
			watch.character_preview = META.character()
		"night":
			META.set_night("night" if META.night() == "moonless" else "moonless")
		"numbers":
			META.set_damage_numbers(not META.damage_numbers())
		_:
			return
	run.fx.play("ui_move", 0.0)


func _open_sub(page) -> void:
	_menu_sel = screens.sel
	screens.sel = 0
	_sub = page
	_sub.open()
	run.fx.play("ui_confirm", 0.0)


## A sub-page is done: back to the menu.
func close_sub() -> void:
	_sub = null
	screens.sel = _menu_sel


func draw(ci: Node2D) -> void:
	if _sub != null:
		_sub.draw(ci)
		return
	screens.dim(0.55)
	var elapsed: float = screens.elapsed
	var record: Dictionary = screens.record
	var word := LxStrings.text("ARCADE_WORDMARK")
	LxLuxels.draw_wordmark(ci, word, VIEW.x * 0.5, 8.0, elapsed)
	var sub_p := clampf((elapsed - LxLuxels.intro_duration(word)) / 0.4, 0.0, 1.0)
	LxPixelFont.draw_faded(ci, LxStrings.text("ARCADE_SUBTITLE"), Vector2(VIEW.x * 0.5, 37.0), sub_p, "apricot", 1,
		HORIZONTAL_ALIGNMENT_CENTER)
	var best := int(record.get("best_score", 0))
	if best > 0:
		LxPixelFont.draw_centered(ci, LxStrings.fmt("ARCADE_BEST", [best]), VIEW.x * 0.5, 47.0, c("gold"))
		LxPixelFont.draw_centered(ci, LxStrings.fmt("ARCADE_BEST_LINE", [LxStrings.format_time(float(record.get("best_time", 0.0))),
			int(record.get("best_combo", 0))]), VIEW.x * 0.5, 55.0, c("stone"))
	else:
		LxPixelFont.draw_centered(ci, LxStrings.text("ARCADE_FIRST"), VIEW.x * 0.5, 51.0, c("stone"))
	DRAW.bank(ci, META.gold(), 314.0 + (LxView.pad() if LxView.look else 0.0), 4.0 - LxView.pad_y())
	if META.lamplighter():
		LxPixelFont.draw(ci, LxStrings.text("ARCADE_M_LAMPLIGHTER"), Vector2(6.0 - (LxView.pad() if LxView.look else 0.0), 4.0 - LxView.pad_y()), c("gold"))
	for i in rows.size():
		_draw_row(ci, i)
	var shift := LxView.pad() if LxView.look else 0.0
	HS.table(ci, TABLE_X + shift, 314.0 + shift, TABLE_Y, 7.0, -1, elapsed, true)
	var hint := _hint(rows[screens.sel])
	LxPixelFont.draw_centered(ci, hint[0], VIEW.x * 0.5, 148.0, c(hint[1]))
	LxPixelFont.draw_centered(ci, LxStrings.text("ARCADE_M_START_HINT"), VIEW.x * 0.5, 162.0, c("mauve"))
	screens.bezel(ci) # a machine on the island, the way out always at its foot


## The row's value ("" = a plain row).
func _value(row: String) -> String:
	match row:
		"character":
			return CHARS.name_text(META.character())
		"night":
			return LxStrings.text("ARCADE_M_NIGHT_MOONLESS" if META.night() == "moonless" else "ARCADE_M_NIGHT_PLAIN")
		"numbers":
			return LxStrings.text("ARCADE_M_ON" if META.damage_numbers() else "ARCADE_M_OFF")
	return ""


func _draw_row(ci: Node2D, i: int) -> void:
	var row := rows[i]
	var on: bool = i == screens.sel
	var y := MENU_Y + float(i) * ROW_H
	var label := LxStrings.text(LABELS[row])
	var value := _value(row)
	var lw := float(LxPixelFont.width(label))
	var vw := float(LxPixelFont.width(value)) if value != "" else 0.0
	var total := lw + (8.0 + vw if value != "" else 0.0)
	var x := roundf(VIEW.x * 0.5 - total * 0.5)
	var lcol := "gold" if on else ("cream" if value == "" else "stone")
	if row == "play" and on and not screens.blink():
		lcol = "apricot"
	LxPixelFont.draw(ci, label, Vector2(x, y), c(lcol))
	if value != "":
		LxPixelFont.draw(ci, value, Vector2(x + lw + 8.0, y), c("gold" if on else "cream"))
	if on:
		if value != "":
			DRAW.arrow(ci, x - 5.0, y, -1)
			DRAW.arrow(ci, x + total + 4.0, y, 1)
		else:
			ci.draw_rect(Rect2(x - 5.0, y + 2.0, 2.0, 1.0), c("gold"))
			ci.draw_rect(Rect2(x + total + 3.0, y + 2.0, 2.0, 1.0), c("gold"))


## [text, colour] under the menu for the chosen row.
func _hint(row: String) -> Array:
	match row:
		"play":
			if int(screens.record.get("runs", 0)) == 0:
				return [LxStrings.text("ARCADE_HOW_1"), "cream"]
			var nxt := ACH.next_goal()
			if nxt == "":
				return [LxStrings.text("ARCADE_M_ALL_DONE"), "gold"]
			return [LxStrings.fmt("ARCADE_M_PLAY_L", [ACH.cond_text(nxt)]), "stone"]
		"character":
			return [CHARS.line_text(META.character()), "stone"]
		"night":
			return [LxStrings.text("ARCADE_M_MOONLESS_L" if META.night() == "moonless" else "ARCADE_M_NIGHT_L"), "stone"]
		"numbers":
			return [LxStrings.text("ARCADE_M_NUMBERS_L"), "stone"]
		"stall":
			var n := 0
			for r: Dictionary in SHOP.STALL:
				if SHOP.can_buy(r["id"]):
					n += 1
			if n > 0:
				return [LxStrings.fmt("ARCADE_M_STALL_CAN", [n]), "gold"]
			return [LxStrings.text("ARCADE_M_STALL_L"), "stone"]
		"records":
			return [LxStrings.fmt("ARCADE_M_RECORDS_L", [ACH.count_done(), ACH.TABLE.size()]), "stone"]
		"leave":
			return [LxStrings.text("ARCADE_M_LEAVE_L"), "stone"]
	return ["", "stone"]
