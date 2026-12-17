class_name LxMnRailHang
extends RefCounted
## What holds up the things hung on the front of the Grand Foyer's gallery (1:manor_r1): the servants' bell board and
## the three suspects' portraits hang from the balustrade's handrail on brass rail hooks and short chains, in front of the
## balusters and the gallery's face, and cast a soft shadow on them (HANGFIX, 2026-12-17: Marwan, "What are they hanging
## on?": they floated half over the railing with nothing holding them). Their evidence plaques are screwed to the face's
## moulding below. Rows read from manor_r1_ground.png: handrail 69-71, balusters 72-76, bottom rail 77-78, gold edge 80,
## dark face 81-88, moulding 89-93, floor shadow from 94. Drawing only; positions in the hung thing's local space.

const PAL: Dictionary = LxPalette.PAL
const RAIL_Y: float = 69.0      ## world y of the handrail's top row
const TOP_Y: float = 73.0       ## world y of a hung thing's top edge: the rail, one chain link (72), then the thing
const MOULD_Y: float = 89.0     ## world y of the gallery face's moulding (a plaque screws on here, 89-93)
const FACE_END_Y: float = 94.0  ## first world row below the face (the floor's contact shadow)


## The hung thing's top edge in the local space of a node whose position is at world y `origin_y`.
static func top_local(origin_y: float) -> float:
	return TOP_Y - roundf(origin_y)


## Its soft shadow on the balustrade and face behind it (1 px right, 1 px down: it hangs just in front of them).
static func draw_shadow(ci: CanvasItem, body: Rect2) -> void:
	ci.draw_rect(Rect2(body.position + Vector2.ONE, body.size), Color(PAL["void"] as Color, 0.45))


## A brass rail clip over the handrail at each x (local): its bend on the rail's top row, its front leg down the rail,
## then a chain link down to the thing's top edge.
static func draw_hooks(ci: CanvasItem, origin_y: float, xs: Array[float]) -> void:
	var ry: float = RAIL_Y - roundf(origin_y)
	var top: float = top_local(origin_y)
	var c_void: Color = PAL["void"] as Color
	var c_gold: Color = PAL["gold"] as Color
	var c_ap: Color = PAL["apricot"] as Color
	for x: float in xs:
		var hx: float = roundf(x)
		# the clip's bend lies on the rail's top (its back leg drops behind the rail, out of sight; nothing above the rail)
		ci.draw_rect(Rect2(hx - 2.0, ry, 4.0, 1.0), c_void)
		ci.draw_rect(Rect2(hx - 1.0, ry, 2.0, 1.0), c_gold)
		# the front leg down the rail's face
		ci.draw_rect(Rect2(hx + 1.0, ry + 1.0, 1.0, 2.0), c_void)
		ci.draw_rect(Rect2(hx, ry + 1.0, 1.0, 2.0), c_ap)
		# the chain link down to the thing's top edge
		var y: float = ry + 3.0
		var i: int = 0
		while y < top:
			ci.draw_rect(Rect2(hx, y, 1.0, 1.0), c_gold if i % 2 == 0 else c_ap)
			y += 1.0
			i += 1
