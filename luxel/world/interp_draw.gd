class_name LxInterpDraw
extends RefCounted
## Big screens A2 (docs/fullgame/bigscreen/WP_A2.md): helpers for drawers that draw at another node's position while
## render interpolation (LxInterp, A1) shows the world between sim ticks.
##   - redraw_tree(root): an overlay that reads its owners' transforms in _draw (rims, reads, edges) redraws every
##     rendered frame, not only when the tick queues it, so it sits on the drawn owner and never trails it a frame.
##   - draw_offset(node, base): a node something shoves for the eye in _process (a hit flinch) goes back to `base` once
##     the frame is drawn (at the next frame's first physics tick or process, before LxInterp's pumps), so LxInterp
##     keeps blending it and the next tick still starts from its sim position.
## Every call is a no-op while LxInterp is off (`-- interp=0`, headless, tests): today's behaviour exactly.
## `-- a2=0`: off with interpolation on too (the A/B for big screens A2: overlays redraw on ticks only, as before).

static var _undo: Array[Array] = [] # [node, base, the position written]
static var _hooked: bool = false
static var _arg_off: int = -1 # -1 = args not read yet


## True while overlays should follow drawn positions: interpolation on and not `-- a2=0`.
static func on() -> bool:
	if _arg_off < 0:
		_arg_off = 1 if OS.get_cmdline_user_args().has("a2=0") else 0
	return _arg_off == 0 and LxInterp.enabled()


## LxInterp.blend for drawers (their data's last two tick positions), the tick's position while on() is false.
static func blend(prev: Vector2, curr: Vector2) -> Vector2:
	return LxInterp.blend(prev, curr) if on() else curr


static func redraw_tree(root: Node) -> void:
	if root == null or not on():
		return
	for c: Node in root.get_children():
		var ci: CanvasItem = c as CanvasItem
		if ci != null:
			if not ci.visible:
				continue
			ci.queue_redraw()
		if c.get_child_count() > 0:
			redraw_tree(c)


## One drawer that reads positions in _draw: redraw every rendered frame while interpolation is on.
static func redraw_if_on(ci: CanvasItem) -> void:
	if ci != null and ci.visible and on():
		ci.queue_redraw()


## `node` was just set to `base + offset` for this frame only: put it back on `base` after the frame is drawn.
static func draw_offset(node: Node2D, base: Vector2) -> void:
	if node == null or not on() or node.position == base:
		return
	if not _hooked:
		var tree: SceneTree = Engine.get_main_loop() as SceneTree
		if tree == null:
			return
		_hooked = true
		tree.physics_frame.connect(_after_draw) # SceneTree emits these before any node's _physics_process / _process
		tree.process_frame.connect(_after_draw)
	_undo.append([node, base, node.position])


static func _after_draw() -> void:
	if _undo.is_empty():
		return
	for u: Array in _undo:
		var n: Variant = u[0]
		if is_instance_valid(n) and (n as Node2D).position == (u[2] as Vector2):
			(n as Node2D).position = u[1] as Vector2
	_undo.clear()
