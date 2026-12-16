class_name LxContactShadows
extends Node2D
## D11 LIGHTDIR-REFINE (the default look, off with `-- look=today`; docs/fullgame/compete/work/LIGHT_DIR_REFINE.md, fix 5): a contact
## shadow under every grounded foe and walking boss, drawn in the world canvas just under the actors (z -1) so the night
## grades it like the floor: it reads where light falls and melts into the dark where none does. The same soft palette
## AO the grounding pass gives movers and NPCs (a solid void core, a dithered edge), sized by the foe's body. Wick
## already draws his own; flying foes, the hanging Chandelier and a leaping Keeper get none. Visual only.

const NODE_NAME := &"LxContactShadows"
const Z: int = -1 ## over the painted ground (-10), floor toys and decals; under the y-sorted actors (0)
const CORE_A: float = 0.50
const EDGE_A: float = 0.30
const SKIP_KINDS: Array[String] = ["chandelier"]

static var _node: LxContactShadows = null
var _region: LxRegionLoader = null
var _soft: bool = false # big screens D2: the soft path drew last (LxSoftShadows, `-- softshadow=1`)


static func tick(region: LxRegionLoader) -> void:
	if region == null or not is_instance_valid(region):
		if _node != null and is_instance_valid(_node):
			_node.visible = false
		return
	if _node == null or not is_instance_valid(_node) or _node.get_parent() != region:
		_node = LxContactShadows.new()
		_node.name = NODE_NAME
		_node.z_index = Z
		region.add_child(_node)
	_node._region = region
	_node.visible = true
	_node.queue_redraw()


## Big screens D2: the contact layer is up in a room (LxSoftShadows.claim_wick asks before Wick skips his own shadow).
static func live() -> bool:
	return _node != null and is_instance_valid(_node) and _node.visible and _node.is_inside_tree() and _node._region != null


## Big screens A2: with render interpolation on it redraws every rendered frame, under the foes where they are drawn.
func _process(_d: float) -> void:
	LxInterpDraw.redraw_if_on(self)
	if LxFxHi.shadows_on() != _soft:
		queue_redraw()


func _exit_tree() -> void:
	if _soft:
		LxSoftShadows.restore(_region)


func _draw() -> void:
	if _region == null or not is_instance_valid(_region):
		return
	if LxFxHi.shadows_on() or _soft: # big screens D2: soft shadows at screen resolution; off = today's dither below
		_soft = LxFxHi.shadows_on()
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if _soft else CanvasItem.TEXTURE_FILTER_PARENT_NODE
		if _soft:
			LxSoftShadows.draw(self, _region)
			return
		LxSoftShadows.restore(_region)
	var core := Color(LxPalette.PAL["void"] as Color, CORE_A)
	var edge := Color(LxPalette.PAL["void"] as Color, EDGE_A)
	for e: LxEnemyBrain in _region.get_enemies():
		if e == null or not is_instance_valid(e) or not e.is_alive() or not e.is_visible_in_tree():
			continue
		if SKIP_KINDS.has(e.kind) or e.is_flying() or (e.has_method("is_airborne") and bool(e.call("is_airborne"))):
			continue
		var half: float = clampf(roundf(e.body_radius * 0.85), 4.0, 16.0)
		var at: Vector2 = LxInterp.snap(to_local(e.global_position) + Vector2(0.0, 1.0))
		for yy: int in range(-1, 2):
			var hw: float = half * sqrt(maxf(0.0, 1.0 - pow(float(yy) / 2.0, 2.0)))
			for xx: int in range(-int(hw), int(hw) + 1):
				var d: float = absf(float(xx)) / maxf(hw, 1.0)
				var is_core: bool = yy <= 0 and d < (0.75 if yy == 0 else 0.45)
				if not is_core and (xx + yy) % 2 != 0:
					continue
				draw_rect(Rect2(at + Vector2(float(xx), float(yy)), Vector2.ONE), core if is_core else edge)
