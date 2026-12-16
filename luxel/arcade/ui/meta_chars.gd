extends "res://luxel/arcade/ui/arcade_page.gd"
## CHARACTERS, a sub-page of the start card: every character in a 3x3 grid, each in its own look and idle (Wick's
## hat characters with their hats), a locked one as a dark silhouette with a padlock. The right side names the one
## chosen, its starting weapon and quirk, its trait and a line of flavour; a locked one shows how to open it.
## Arrows move, Enter (or a click on an open one) picks it and goes back, Esc goes back, Space plays at once.
## page_start.gd opens and closes it.

const CHARS := preload("res://luxel/arcade/meta/characters.gd")
const META := preload("res://luxel/arcade/meta/arcade_meta.gd")
const HATS := preload("res://luxel/arcade/meta/hats.gd")
const WICK := preload("res://luxel/arcade/world/arcade_wick.gd")
const DRAW := preload("res://luxel/arcade/ui/meta_draw.gd")
const HS := preload("res://luxel/arcade/ui/hs_draw.gd")

const VIEW := Vector2(320.0, 180.0)
const COLS := 3
const CELL := Vector2(44.0, 40.0)
const GRID := Vector2(10.0, 24.0)
const GAP := 2.0
const TEXT_X := 158.0
const TEXT_W := 154.0

var start_page ## page_start.gd: close_sub()
var _ids: Array[String] = []
var _sprites := {} # id -> arcade_wick.gd showing its look
var _shadows := {} # id -> silhouette texture of its first idle frame
var _time := 0.0


func open() -> void:
	_ids = CHARS.ids()
	screens.sel = maxi(_ids.find(META.character()), 0)
	_time = 0.0
	for id in _ids:
		if not _sprites.has(id):
			var w = WICK.new()
			w.set_look(CHARS.look(id))
			_sprites[id] = w


func step(delta: float) -> void:
	_time += delta
	for id in _sprites:
		_sprites[id].step(delta, Vector2.ZERO)


func _cell(i: int) -> Rect2:
	var col := i % COLS
	var row := i / COLS
	return Rect2(GRID + Vector2(float(col) * (CELL.x + GAP), float(row) * (CELL.y + GAP)), CELL)


func hit(p: Vector2) -> int:
	for i in _ids.size():
		if _cell(i).has_point(p):
			return i
	return -1


func key(k: String, mouse: Vector2) -> void:
	var n := _ids.size()
	match k:
		"dash":
			game.start()
		"back":
			run.fx.play("ui_back", 0.0)
			start_page.close_sub()
		"left", "right":
			screens.sel = (screens.sel + (1 if k == "right" else -1) + n) % n
			run.fx.play("ui_move", 0.0)
		"up", "down":
			screens.sel = (screens.sel + (COLS if k == "down" else -COLS) + n) % n
			run.fx.play("ui_move", 0.0)
		"accept":
			_pick(screens.sel)
		"click":
			var h := hit(mouse)
			if h >= 0:
				if h == screens.sel or CHARS.open(_ids[h]):
					screens.sel = h
					_pick(h)
				else:
					screens.sel = h
					run.fx.play("ui_move", 0.0)


func _pick(i: int) -> void:
	var id := _ids[i]
	if not CHARS.open(id):
		run.fx.play("ui_back", 0.0, 0.8)
		return
	META.set_character(id)
	start_page.watch.character_preview = id
	run.fx.play("ui_confirm", 0.0)
	start_page.close_sub()


func draw(ci: Node2D) -> void:
	screens.dim(0.7)
	LxPixelFont.draw_centered(ci, LxStrings.text("ARCADE_M_CHARS_TITLE"), VIEW.x * 0.5, 6.0, c("gold"), 2)
	for i in _ids.size():
		_draw_cell(ci, i)
	_draw_text(ci, _ids[clampi(screens.sel, 0, _ids.size() - 1)])
	LxPixelFont.draw_centered(ci, LxStrings.text("ARCADE_M_CHARS_HINT"), VIEW.x * 0.5, 166.0, c("mauve"))


func _draw_cell(ci: Node2D, i: int) -> void:
	var id := _ids[i]
	var r := _cell(i)
	var on: bool = i == screens.sel
	var open_now := CHARS.open(id)
	ci.draw_rect(r, c("void"))
	ci.draw_rect(r.grow(-1.0), c("night" if not on else "dusk"))
	if on:
		var edge := c("gold" if screens.blink() else "apricot")
		for side: Rect2 in [Rect2(r.position, Vector2(r.size.x, 1)), Rect2(r.position + Vector2(0, r.size.y - 1), Vector2(r.size.x, 1)),
				Rect2(r.position, Vector2(1, r.size.y)), Rect2(r.position + Vector2(r.size.x - 1, 0), Vector2(1, r.size.y))]:
			ci.draw_rect(side, edge)
	if id == META.character():
		ci.draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(3, 3)), c("gold"))
	var feet := (r.position + Vector2(22.0, 36.0)).round()
	var w = _sprites.get(id)
	if w == null:
		return
	if open_now:
		w.dir = "front"
		w.draw(ci, feet)
		var hat_id := id if not CHARS.entry(id).has("look") else ""
		if hat_id != "" and hat_id != "wick":
			HATS.draw(ci, hat_id, feet, HATS.lift_of(w), "front", false)
	else:
		var tex := _shadow(id, w)
		if tex != null:
			ci.draw_texture(tex, feet - w.feet_anchor())
		DRAW.lock(ci, r.position + Vector2(r.size.x - 8.0, 3.0), "mauve")


## The look's first idle frame as one flat dusk shape (a locked character), made once.
func _shadow(id: String, w) -> Texture2D:
	if _shadows.has(id):
		return _shadows[id]
	var img: Image = w.frame_image()
	var tex: Texture2D = null
	if img != null:
		var col: Color = c("dusk")
		var edge: Color = c("mauve")
		var out := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x, y).a <= 0.0:
					continue
				var border := false
				for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var q := Vector2i(x, y) + o
					if q.x < 0 or q.y < 0 or q.x >= img.get_width() or q.y >= img.get_height() or img.get_pixelv(q).a <= 0.0:
						border = true
				out.set_pixel(x, y, edge if border else col)
		tex = ImageTexture.create_from_image(out)
	_shadows[id] = tex
	return tex


func _draw_text(ci: Node2D, id: String) -> void:
	var y := 26.0
	var open_now := CHARS.open(id)
	if not open_now:
		LxPixelFont.draw(ci, CHARS.name_text(id), Vector2(TEXT_X, y), c("mauve"), 1)
		y += 12.0
		LxPixelFont.draw(ci, LxStrings.text("ARCADE_M_CHAR_LOCKED"), Vector2(TEXT_X, y), c("coral"))
		y += 10.0
		for line in HS.wrap(CHARS.hint_text(id), TEXT_W):
			LxPixelFont.draw(ci, line, Vector2(TEXT_X, y), c("stone"))
			y += 8.0
		return
	LxPixelFont.draw(ci, CHARS.name_text(id), Vector2(TEXT_X, y), c("gold"), 1)
	y += 12.0
	for line in HS.wrap(CHARS.line_text(id), TEXT_W):
		LxPixelFont.draw(ci, line, Vector2(TEXT_X, y), c("cream"))
		y += 8.0
	var trait_line := CHARS.trait_text(id)
	if trait_line != "":
		y += 4.0
		for line in HS.wrap(trait_line, TEXT_W):
			LxPixelFont.draw(ci, line, Vector2(TEXT_X, y), c("apricot"))
			y += 8.0
	y += 4.0
	for line in HS.wrap(CHARS.flavour_text(id), TEXT_W):
		LxPixelFont.draw(ci, line, Vector2(TEXT_X, y), c("mauve"))
		y += 8.0
