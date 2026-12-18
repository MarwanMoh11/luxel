extends Node2D
## The arcade's cards over the night (320x180): one page per mode (ui/page_*.gd), each owned by its stream
## (ARCADE_VS_SPEC.md 6.4): START and OVER by META, PICK by BUILDS, CHEST by JUICE, PAUSE by INTEGRATE. This host
## owns which page shows, the shared selection, the clock since it opened, the record and the result, and the small
## drawing helpers every page uses. arcade_game.gd owns the flow; pages call its public API.

enum Mode { NONE, START, PICK, PAUSE, OVER, CHEST }

const PAGES := {
	Mode.START: preload("res://luxel/arcade/ui/page_start.gd"),
	Mode.PICK: preload("res://luxel/arcade/ui/page_pick.gd"),
	Mode.PAUSE: preload("res://luxel/arcade/ui/page_pause.gd"),
	Mode.OVER: preload("res://luxel/arcade/ui/page_over.gd"),
	Mode.CHEST: preload("res://luxel/arcade/ui/page_chest.gd"),
}

var run ## arcade_run.gd
var game ## arcade_game.gd
var mode: int = Mode.NONE
var sel := 0 ## the highlighted card or item
var record := {} ## the best record (LxArcade.record())
var result := {} ## the run just ended (run.summary()) + "new_best" + "meta"
var elapsed := 0.0 ## seconds since the card opened
var _pages := {} # Mode -> page instance


func setup(r, g = null) -> void:
	run = r
	game = g
	for m: int in PAGES:
		var p = PAGES[m].new()
		p.setup(self, game, run)
		_pages[m] = p


func open(m: int) -> void:
	mode = m
	sel = 0
	elapsed = 0.0
	var p = page()
	if p != null:
		p.open()
	visible = m != Mode.NONE
	queue_redraw()


## The page showing (null for NONE).
func page():
	return _pages.get(mode)


func _process(delta: float) -> void:
	if mode == Mode.NONE:
		return
	elapsed += delta
	var p = page()
	if p != null:
		p.step(delta)
	queue_redraw()


## The card or item under screen point `p` on the page showing; -1 = none.
func hit(p: Vector2) -> int:
	var pg = page()
	return -1 if pg == null else int(pg.hit(p))


## The pointer moved: the card or item under it takes the selection.
func hover(mouse: Vector2) -> void:
	var h := hit(mouse)
	if h >= 0 and h != sel:
		sel = h
		run.fx.play("ui_move", 0.0)


## An input word (arcade_input.gd) for the page showing.
func key(k: String, mouse: Vector2) -> void:
	var p = page()
	if p != null:
		p.key(k, mouse)


func _draw() -> void:
	var p = page()
	if p != null:
		p.draw(self)


# ---- helpers for the pages ----

func c(name: String) -> Color:
	return LxPalette.PAL[name]


## Darkens the whole real screen (wider than the 320 layout on a phone).
func dim(a: float) -> void:
	var col := c("void")
	col.a = a
	draw_rect(LxArcade.screen_rect(self), col)


## The arcade is a machine on the island you can walk away from (ARCWALK): a cabinet's frame round the whole screen,
## a brass plate along its foot with the way out at the left and what this is in the middle, a coin slot at the right.
func bezel(ci: CanvasItem) -> void:
	var r: Rect2 = LxArcade.screen_rect(ci)
	var col_out := c("dusk")
	var col_in := c("plum")
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 2.0)), col_out)
	ci.draw_rect(Rect2(r.position, Vector2(2.0, r.size.y)), col_out)
	ci.draw_rect(Rect2(Vector2(r.end.x - 2.0, r.position.y), Vector2(2.0, r.size.y)), col_out)
	ci.draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(r.size.x - 4.0, 1.0)), col_in)
	ci.draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(1.0, r.size.y - 12.0)), col_in)
	ci.draw_rect(Rect2(Vector2(r.end.x - 3.0, r.position.y + 2.0), Vector2(1.0, r.size.y - 12.0)), col_in)
	var plate := Rect2(Vector2(r.position.x, r.end.y - 9.0), Vector2(r.size.x, 9.0))
	ci.draw_rect(plate, col_out)
	ci.draw_rect(Rect2(plate.position, Vector2(plate.size.x, 1.0)), col_in)
	for x: float in [r.position.x + 1.0, r.end.x - 3.0]: # brass rivets in the corners
		ci.draw_rect(Rect2(Vector2(x, r.position.y + 1.0), Vector2(2, 2)), c("gold"))
		ci.draw_rect(Rect2(Vector2(x, r.end.y - 3.0), Vector2(2, 2)), c("gold"))
	var y := plate.position.y + 2.0
	leave_tag(ci, Vector2(r.position.x + 8.0, y))
	LxPixelFont.draw_centered(ci, LxStrings.text("ARCADE_CABINET"), 160.0, y, c("mauve"))
	var slot := Vector2(r.end.x - 16.0, y) # the coin slot
	ci.draw_rect(Rect2(slot, Vector2(7, 5)), c("night"))
	ci.draw_rect(Rect2(slot + Vector2(3, 1), Vector2(1, 3)), c("gold"))


## "ESC: LEAVE" (B on a pad) at `at`, a keycap look; touch shows its own LEAVE pill instead.
func leave_tag(ci: CanvasItem, at: Vector2) -> void:
	if bool(Callable(load("res://luxel/arcade/arcade_touch.gd"), "touchy").call()):
		return
	var cap := str(Callable(load("res://luxel/arcade/arcade_input.gd"), "leave_cap").call())
	var w := float(LxPixelFont.width(cap)) + 4.0
	ci.draw_rect(Rect2(at + Vector2(-2.0, -1.0), Vector2(w, 7.0)), c("cream"))
	ci.draw_rect(Rect2(at + Vector2(-2.0, 5.0), Vector2(w, 1.0)), c("stone"))
	LxPixelFont.draw(ci, cap, at, c("night"))
	LxPixelFont.draw(ci, LxStrings.text("ARCADE_LEAVE"), at + Vector2(w + 2.0, 0.0), c("cream"))


func blink() -> bool:
	return LxHudFx.flash_reduced() or fmod(elapsed, 1.2) < 0.8
