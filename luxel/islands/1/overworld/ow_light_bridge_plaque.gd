class_name LxOwLightBridgePlaque
extends Node2D
## Bell Isle demo: why the compass floor's blue gate stays shut (D4I LEGIBLE, blind review 5.2: "a glowing blue lattice
## gate ... No text says why"). The bridge of light east (bridge_of_light_1) waits on the Belfry's great lamp
## (`great_lamp_1`), which the demo never reaches. Wordless, as DEMO_STANDARDS asks of a gate ("the gate wears the emblem
## of what opens it"): a small iron plaque hangs on the lattice with the bell tower's bell on it, cold and dark, above the
## night. The objective line already says FOLLOW THE BELL TO THE BELL TOWER, so the emblem points the same way. Drawing
## only; mounted by LxOwManorGate (demo only); gone once the gate's flag is set.

const AT := Vector2(1192.0, 158.0)
const FLAG: String = "great_lamp_1"

var _layer: CanvasLayer = null
var _ov: Node2D = null


func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "GazeOverlay" # capture tools keep world overlays of this name visible
	_layer.layer = 6
	_layer.follow_viewport_enabled = true
	add_child(_layer)
	_ov = Node2D.new()
	_ov.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_layer.add_child(_ov)
	_ov.draw.connect(_draw_plaque)


func shown() -> bool:
	return LxDemo.active() and Lx.state != null and not bool(Lx.state.story_flags.get(FLAG, false))


func _draw_plaque() -> void:
	if not shown():
		return
	var o: Vector2 = AT.round()
	var P: Dictionary = LxPalette.PAL
	# the iron plaque on two short chains from the lattice's top bar
	_ov.draw_rect(Rect2(o + Vector2(-4.0, -9.0), Vector2(1.0, 3.0)), P["stone"] as Color)
	_ov.draw_rect(Rect2(o + Vector2(4.0, -9.0), Vector2(1.0, 3.0)), P["stone"] as Color)
	_ov.draw_rect(Rect2(o + Vector2(-6.0, -6.0), Vector2(13.0, 13.0)), P["void"] as Color)
	_ov.draw_rect(Rect2(o + Vector2(-5.0, -5.0), Vector2(11.0, 11.0)), P["night"] as Color)
	_ov.draw_rect(Rect2(o + Vector2(-5.0, -5.0), Vector2(11.0, 1.0)), P["mauve"] as Color)
	# the tower's bell, cold: a crown, the dome, the flared lip, the clapper; no light in it
	_ov.draw_rect(Rect2(o + Vector2(0.0, -4.0), Vector2(1.0, 1.0)), P["stone"] as Color)
	_ov.draw_rect(Rect2(o + Vector2(-1.0, -3.0), Vector2(3.0, 1.0)), P["stone"] as Color)
	_ov.draw_rect(Rect2(o + Vector2(-2.0, -2.0), Vector2(5.0, 3.0)), P["dusk"] as Color)
	_ov.draw_rect(Rect2(o + Vector2(-2.0, -2.0), Vector2(1.0, 3.0)), P["stone"] as Color)
	_ov.draw_rect(Rect2(o + Vector2(-3.0, 1.0), Vector2(7.0, 1.0)), P["stone"] as Color)
	_ov.draw_rect(Rect2(o + Vector2(-3.0, 2.0), Vector2(7.0, 1.0)), P["dusk"] as Color)
	_ov.draw_rect(Rect2(o + Vector2(0.0, 3.0), Vector2(1.0, 1.0)), P["plum"] as Color)
