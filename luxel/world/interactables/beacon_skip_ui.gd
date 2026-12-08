class_name LxBeaconSkipUi
extends CanvasLayer
## D10 BEACON: the hold-to-skip mark in the bottom letterbox bar while a beacon's lighting plays (beacons after the
## first in a save). Three chevrons that fill gold as E / Space / Enter is held (LxBeaconCeremony counts the hold).
## Hidden under any modal (pause, map) and outside play.

const AT: Vector2 = Vector2(296.0, 169.0)
const ROWS: Array[int] = [0, 1, 2, 1, 0]

var cer: LxBeaconCeremony = null
var _node: Node2D = null


func _ready() -> void:
	layer = 11
	_node = Node2D.new()
	_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_node.draw.connect(_draw_ui)
	add_child(_node)


func _process(_dt: float) -> void:
	var modal: bool = Lx.ui != null and Lx.ui.has_method("is_modal_open") and bool(Lx.ui.call("is_modal_open"))
	visible = cer != null and cer.skip_visible() and not modal
	if visible:
		_node.queue_redraw()


func _draw_ui() -> void:
	if cer == null:
		return
	var fill: float = cer.skip_ratio()
	for k: int in range(3):
		var lit: bool = fill * 3.0 > float(k)
		var col: Color = LxPalette.PAL["gold" if lit else "mauve"] as Color
		for r: int in range(ROWS.size()):
			_node.draw_rect(Rect2(AT + Vector2(float(k * 5 + ROWS[r]), float(r - 2)), Vector2(2.0, 1.0)), col)
