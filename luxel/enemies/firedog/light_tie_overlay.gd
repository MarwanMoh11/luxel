class_name LxLightTieOverlay
extends CanvasLayer
## D10 ENCOUNTERS round 2: what ties a foe to Wick's light, drawn ABOVE the night (a foe's own _draw sits under the
## darkness, which crushed 1-2 px warm dots to nothing at 1x). The firedog's flames, heat thread and cool-down
## (LxFiredogHeatDraw) and the owl's lure thread and ring (LxOwlLureDraw), for every live one in the region. A
## world-following layer like the shards' (LxShardDrops.LAYER). Drawing only: it reads the foes, never writes their
## state (the firedog's look keeps two metas of its own). Created on demand by the foes' draw (ensure()).

const LAYER: int = 6
static var _inst: LxLightTieOverlay = null
var _canvas: Node2D = null


static func ensure() -> void:
	if _inst != null and is_instance_valid(_inst):
		return
	var host: Node = Lx.world if Lx.world != null and is_instance_valid(Lx.world) else null
	if host == null:
		return
	_inst = LxLightTieOverlay.new()
	_inst.name = "LightTie"
	host.add_child(_inst)


func _ready() -> void:
	layer = LAYER
	follow_viewport_enabled = true
	_canvas = Node2D.new()
	_canvas.name = "Ties"
	add_child(_canvas)
	_canvas.draw.connect(_draw_ties)


func _exit_tree() -> void:
	if _inst == self:
		_inst = null


func _process(_dt: float) -> void:
	_canvas.queue_redraw()


func _draw_ties() -> void:
	var w: LxRegionLoader = Lx.world as LxRegionLoader
	if w == null:
		return
	for e: LxEnemyBrain in w.get_enemies():
		if not is_instance_valid(e) or not e.is_alive() or not e.visible:
			continue
		var at: Vector2 = LxInterp.snap(e.global_position) # A2: the drawn foe (whole px; 1/S on package B's big canvas)
		if e is LxFiredogBrain:
			var f: LxFiredogBrain = e as LxFiredogBrain
			if f.andiron != null and f.andiron.morph < 0.5:
				continue
			_canvas.draw_set_transform(at)
			LxFiredogHeatDraw.draw(f, _canvas, f._visual_offset().round())
		elif e.kind == "owl":
			_canvas.draw_set_transform(at)
			LxOwlLureDraw.draw(e, _canvas)
	_canvas.draw_set_transform(Vector2.ZERO)
