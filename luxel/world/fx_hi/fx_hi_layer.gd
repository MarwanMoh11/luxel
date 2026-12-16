class_name LxFxHiLayer
extends Node2D
## Big screens D2: a child canvas item with linear filtering that redraws every rendered frame and draws through a
## callable (`painter.call(self)`). Used by the fine particles and the indoor dust; created only while a flag needs it.

var painter: Callable = Callable()


static func ensure(owner: Node, layer_name: String, want: bool, p: Callable, z: int = 0, z_rel: bool = true) -> LxFxHiLayer:
	var n: LxFxHiLayer = owner.get_node_or_null(layer_name) as LxFxHiLayer
	if not want:
		if n != null: # detached at once, so the owner's own drawing (which checks for this child) is back this frame
			owner.remove_child(n)
			n.queue_free()
			(owner as CanvasItem).queue_redraw()
		return null
	if n == null:
		n = LxFxHiLayer.new()
		n.name = layer_name
		n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		n.z_index = z
		n.z_as_relative = z_rel
		owner.add_child(n)
		(owner as CanvasItem).queue_redraw()
	n.painter = p
	return n


func _process(_d: float) -> void:
	queue_redraw()


func _draw() -> void:
	if painter.is_valid():
		painter.call(self)
