extends RefCounted
## Base of one card page over the night (ARCADE_VS_SPEC.md 6.4). The screens host (arcade_screens.gd) makes one of
## each, opens it with its mode, steps it, asks it to draw on the host and hands it input words. A page reads
## `run` and `screens` (sel, elapsed, record, result, c(), dim(), blink()) and acts through `game`'s public API.

var screens ## arcade_screens.gd: the draw target and the shared state
var game ## arcade_game.gd
var run ## arcade_run.gd


func setup(s, g, r) -> void:
	screens = s
	game = g
	run = r


## The mode just opened (screens.sel is 0, screens.elapsed 0).
func open() -> void:
	pass


## Real seconds while showing.
func step(_delta: float) -> void:
	pass


## Draws on `ci` (the screens host, 320x180).
func draw(_ci: Node2D) -> void:
	pass


## The card or item under screen point `p`; -1 = none.
func hit(_p: Vector2) -> int:
	return -1


## An input word (arcade_input.gd); `mouse` in arcade pixels.
func key(_k: String, _mouse: Vector2) -> void:
	pass


func c(name: String) -> Color:
	return LxPalette.PAL[name]
