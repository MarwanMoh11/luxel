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
	draw_rect(LxView.screen_rect(self), col)


func blink() -> bool:
	return LxHudFx.flash_reduced() or fmod(elapsed, 1.2) < 0.8
